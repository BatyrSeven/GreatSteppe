extends SceneTree
## Opens the configured main scene, not an isolated map. Run only against
## an empty, disposable profile. A blank frame is not a successful startup.
var first:=0
var frames:=0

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
	RenderingServer.frame_post_draw.connect(_rendered)
	var path: String=ProjectSettings.get_setting_with_override("application/run/main_scene")
	var scene: PackedScene=load(path)
	var start:=scene.instantiate()
	root.add_child(start)
	current_scene=start
	check_menu.call_deferred()

func _rendered() -> void:
	frames+=1
	if not first: first=Time.get_ticks_msec()

func check_menu() -> void:
	await RenderingServer.frame_post_draw
	var game:=current_scene
	var focus:=root.gui_get_focus_owner()
	if not game or game.name!="ShuValley" or not game.session.visible or not game.session.front or not game.session.enabled:
		push_error("No menu on the first draw")
		quit(1)
		return
	if frames!=1 or not first:
		push_error("A frame appears before the main scene")
		quit(1)
		return
	if not (focus is Button) or not focus.is_visible_in_tree() or focus.disabled or focus.text!="Новый поход":
		push_error("Missing focus on new campaign")
		quit(1)
		return
	var snap:=root.get_texture().get_image()
	if snap.get_size()!=root.size or snap.is_empty():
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
	print("OPEN ",JSON.stringify({"menu_ms":first,"width":snap.get_width(),"height":snap.get_height(),
		"device":RenderingServer.get_video_adapter_name(),"grid":digest.finish().hex_encode(),
		"entry":ProjectSettings.get_setting_with_override("application/run/main_scene"),"focus":focus.text}))
	await game.shutdown("probe")
