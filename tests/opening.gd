extends SceneTree
## Opens the configured main scene, not an isolated map. Run only against
## an empty, disposable profile. A blank frame is not a successful startup.
var first:=0
var frames:=0
var arrival:=0
var progress: Array[int]=[]
var steps:=0
var captured:=false
var long_frame:=0
var target: Vector2i
var prior: Array=[]

func _initialize() -> void:
	var marker:=OS.get_environment("GREAT_STEPPE_START")
	if marker.is_empty() or not OS.get_user_data_dir().simplify_path().to_lower().begins_with(marker.simplify_path().to_lower()+"/"):
		push_error("Use an isolated startup profile")
		quit(1)
		return
	if DisplayServer.get_name()=="headless":
		push_error("Measuring opening frames requires graphics")
		quit(1)
		return
	start_map.call_deferred()

func start_map() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--size="):
			var dimensions:=arg.trim_prefix("--size=").split("x")
			if dimensions.size()==2: target=Vector2i(int(dimensions[0]),int(dimensions[1]))
	# Windows may clamp the initial window to the usable desktop. Apply an
	# oversized viewport only once the window receives its actual dimensions.
	var usable:=DisplayServer.screen_get_usable_rect().size
	if target!=Vector2i.ZERO and (target!=root.size or target.x>usable.x or target.y>usable.y):
		await process_frame
		await process_frame
		root.size=target
		await process_frame
		await process_frame
		if target!=root.size:
			push_error("Could not set requested opening viewport")
			quit(1)
			return
	RenderingServer.frame_pre_draw.connect(_submitting)
	RenderingServer.frame_post_draw.connect(_rendered)
	var path: String=ProjectSettings.get_setting_with_override("application/run/main_scene")
	var scene: PackedScene=load(path)
	var start:=scene.instantiate()
	root.add_child(start)
	current_scene=start
	check_menu.call_deferred()

func effects(game: Node) -> Array:
	var veil: MeshInstance3D=game.places.art.wisps[0]
	return [veil.visible,veil.extra_cull_margin,game.air.visible,game.traces.visible,
		game.traces.multimesh.visible_instance_count,game.traces.used,game.traces.sequence]

func _submitting() -> void:
	if current_scene and current_scene.name=="ShuValley" and prior.is_empty():
		prior=effects(current_scene)

func _rendered() -> void:
	frames+=1
	var now:=Time.get_ticks_msec()
	if arrival: long_frame=maxi(long_frame,now-arrival)
	arrival=now
	if not first: first=Time.get_ticks_msec()

func check_menu() -> void:
	await RenderingServer.frame_post_draw
	while current_scene and current_scene.name=="FirstLight":
		var plate:=current_scene.get_node_or_null("Preparation")
		if not plate or not plate.visible or plate.size!=root.get_visible_rect().size or frames>4096:
			push_error("First frames must show the loading plate")
			quit(1)
			return
		if (not progress.is_empty() and plate.done<progress.back()) or plate.done>plate.steps or not plate.message:
			push_error("Invalid loading progress")
			quit(1)
			return
		steps=plate.steps
		if progress.is_empty() or plate.done!=progress.back(): progress.append(plate.done)
		if not captured and plate.done>0 and "--loading" in OS.get_cmdline_user_args():
			captured=true
			var shot:=root.get_texture().get_image()
			if (target!=Vector2i.ZERO and shot.get_size()!=target) or shot.save_png(OS.get_environment("GREAT_STEPPE_START").path_join("plate.png"))!=OK:
				push_error("Cannot archive loading plate")
				quit(1)
				return
		await RenderingServer.frame_post_draw
	var game:=current_scene
	var focus:=root.gui_get_focus_owner()
	if not game or game.name!="ShuValley" or not game.session.visible or not game.session.front or not game.session.enabled:
		push_error("No active menu when the plate is removed")
		quit(1)
		return
	if not first or (steps and progress.back()!=steps) or (not steps and frames!=1):
		push_error("The transition skipped a required frame")
		quit(1)
		return
	if not (focus is Button) or not focus.is_visible_in_tree() or focus.disabled or focus.text!="Новый поход":
		push_error("Missing focus on new campaign")
		quit(1)
		return
	var auto_size:=root.size
	var took:=arrival
	var initial_frames:=frames
	var snap:=root.get_texture().get_image()
	var first_focus: String=focus.text
	# Observe the restoration after all post-draw callbacks but before
	# a caravan can legitimately take another step in the next frame.
	await process_frame
	if prior!=effects(game):
		push_error("Preparation changed live effects %s to %s"%[prior,effects(game)])
		quit(1)
		return
	# The game maximizes to the desktop when the title bar cannot fit.
	# A separate layout check may request an oversized off-screen viewport.
	if "--oversize" in OS.get_cmdline_user_args() and target!=Vector2i.ZERO and target!=root.size:
		root.mode=Window.MODE_WINDOWED
		root.size=target
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		focus=root.gui_get_focus_owner()
		if not (focus is Button) or focus.text!="Новый поход" or not focus.is_visible_in_tree() or focus.disabled:
			push_error("Lost keyboard focus after resizing the menu")
			quit(1)
			return
		snap=root.get_texture().get_image()
	if snap.get_size()!=root.size or (target!=Vector2i.ZERO and snap.get_size()!=target) or snap.is_empty():
		push_error("Missing opening image")
		quit(1)
		return
	var test:=OS.get_cmdline_user_args()
	if "--snap" in test:
		if snap.save_png(OS.get_environment("GREAT_STEPPE_START").path_join("first.png"))!=OK:
			push_error("Cannot archive opening image")
			quit(1)
			return
	var digest:=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	var f=game.field
	for a: PackedByteArray in [f.height.to_byte_array(),f.biomes,f.routes,f.navigation,f.trail.get_baked_points().to_byte_array()]:
		digest.update(a)
	print("OPEN ",JSON.stringify({"menu_ms":took,"first_draw_ms":first,"frames":initial_frames,"initial_menu":[auto_size.x,auto_size.y],"progress":progress,"long_frame_ms":long_frame,"width":snap.get_width(),"height":snap.get_height(),
		"device":RenderingServer.get_video_adapter_name(),"grid":digest.finish().hex_encode(),
		"entry":ProjectSettings.get_setting_with_override("application/run/main_scene"),"focus":first_focus,"effects_restored":true}))
	await game.shutdown("probe")
