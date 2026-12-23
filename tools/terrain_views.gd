extends SceneTree
## Keep a single live view frozen, then draw it with the coarse reference
## and with the terrain limits. No world changes between paired renders.
const Bench=preload("res://valley/benchmark.gd")
var failed:=false
var game: Node
var tiles: Array[MeshInstance3D]=[]
var boxes: Array[AABB]=[]
var folder:=OS.get_environment("GREAT_STEPPE_QA_DIR")

func _initialize() -> void:
	call_deferred("run")

func apply_boxes(use_bounds: bool) -> void:
	for i in tiles.size():
		var box:=boxes[i]
		if not use_bounds:
			box.position.y=-1.
			box.size.y=40.
		tiles[i].custom_aabb=box

func draw_state(use_bounds: bool) -> Image:
	apply_boxes(use_bounds)
	for step in 3: await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

# Allow tiny rasterization differences along edges. Flag missing groups
# of pixels even if the whole frame's mean error is small.
func pixel_test(first: Image,last: Image) -> Dictionary:
	first.convert(Image.FORMAT_RGB8)
	last.convert(Image.FORMAT_RGB8)
	var a:=first.get_data()
	var b:=last.get_data()
	var count:=0
	var peak:=0
	var stronger:=0
	var horizontal:=0
	var longest:=0
	if a!=b:
		var stride:=first.get_width()*3
		for start in range(0,a.size(),stride):
			horizontal=0
			for i in range(start,start+stride,3):
				var d:=maxi(absi(a[i]-b[i]),maxi(absi(a[i+1]-b[i+1]),absi(a[i+2]-b[i+2])))
				if d>0:
					count+=1
					peak=maxi(d,peak)
				if d>2:
					stronger+=1
					horizontal+=1
					longest=maxi(longest,horizontal)
				else: horizontal=0
	return {"changed":count,"over_two":stronger,"peak":peak,"longest":longest}

func capture(id: String) -> void:
	game.atlas=smoothstep(84.,120.,game.view.size)
	game._process(.0)
	game.field.detail_for(game.view.size)
	var before:=await draw_state(false)
	var draws_before:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var after:=await draw_state(true)
	var draws_after:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var delta:=pixel_test(before,after)
	var reject: bool=delta.over_two>100 or delta.longest>6 or after.get_size()!=Vector2i(1920,1080)
	print("LIMIT ",JSON.stringify({"name":id,"coarse":draws_before,"bounded":draws_after,"delta":delta,"flagged":reject}))
	failed=failed or reject
	if reject or id in ["pitch","ridge","ascent-154","west","river-47","survey-119"]:
		if after.save_png(folder.path_join(id+".png"))!=OK: failed=true
		if before.save_png(folder.path_join(id+"-old.png"))!=OK: failed=true

func sample(trial: int,stage: int,tight: bool) -> void:
	var times:=PackedFloat64Array()
	var draws:=PackedInt32Array()
	var triangles:=PackedInt32Array()
	Bench.camera_path(game,stage,0.,false)
	for i in 22: await RenderingServer.frame_post_draw
	var last:=Time.get_ticks_usec()
	for i in Bench.FRAMES:
		Bench.camera_path(game,stage,float(i)/(Bench.FRAMES-1),false)
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		times.append(float(now-last)*.001)
		last=now
		draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		triangles.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	if trial<0: return
	print("SWEEP ",JSON.stringify({"id":trial,"stage":Bench.MOTION[stage],"tight":tight,"times":times,"draws":draws,"triangles":triangles}))

func sweeps() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps=0
	game.soundscape.weather.active=true
	game.soundscape.score.active=true
	game.march.season=3
	game.winter=true
	game.frost=1.
	game.scenery.weather(-1.,3)
	game.places.art.weather(-1.,3,1.,0.,game.view.size)
	game.show_detail()
	for trial in range(-1,4):
		for side in 2:
			var tight:=((trial+side)&1)==1
			apply_boxes(tight)
			for stage in 4: await sample(trial,stage,tight)
	print("SWEEPS_DONE")
	game.queue_free()
	await process_frame
	await process_frame
	quit(0)

func run() -> void:
	game=load("res://valley/valley.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	for layer: Node in game.field.layers:
		for child: MeshInstance3D in layer.get_children():
			tiles.append(child)
			boxes.append(child.custom_aabb)
	if tiles.size()!=756 or root.size!=Vector2i(1920,1080) or not folder.is_absolute_path():
		push_error("Expected 756 tiles, a 1920x1080 view and a private capture directory")
		quit(1)
		return
	print("Terrain ",root.size," ",RenderingServer.get_video_adapter_name()," MSAA ",root.msaa_3d)
	await create_timer(.9).timeout
	if OS.get_cmdline_user_args().has("--sweeps"):
		await sweeps()
		return
	game.hidden_ui=true
	game.get_node("HUD").hide()
	game.process_mode=Node.PROCESS_MODE_DISABLED
	Engine.time_scale=0.
	for i in [0,47,103,159]:
		Bench.camera_path(game,0,i/239.,false)
		await capture("river-"+str(i))
	for i in [0,77,130,146,151,152,153,154,180,218,239]:
		Bench.camera_path(game,1,i/239.,false)
		await capture("ascent-"+str(i))
	for i in [0,43,119,202,239]:
		Bench.camera_path(game,2,i/239.,false)
		await capture("survey-"+str(i))
	game.march.season=3
	game.march.realm.camp=game.march.Homes.WINTER_CAMP
	game.places.update_camp(game.march.realm,game.field,game.scenery)
	game.winter=true
	game.frost=1.
	game.scenery.weather(-1.,3)
	game.places.art.weather(-1.,3,1.,0.,game.view.size)
	for row in [
		["pitch",Vector2(46,-13),15.,35.,.39],
		["ridge",Vector2(40.64,-47.),32.,37.,1.31],
		["steppe",Vector2(-80.,34.),68.,38.,-1.41],
		["west",Vector2(-136,40.),133.,38.,.62],
		["corner",Vector2(282.,-113.),82.,37.,-.53]
	]:
		var cam: Camera3D=game.view
		cam.goal=row[1]
		cam.focus=cam.goal
		cam.scale_height=row[2]
		cam.zoom_goal=cam.scale_height
		cam.tilt=row[3]
		cam.tilt_goal=cam.tilt
		cam.bearing=row[4]
		cam.yaw_goal=cam.bearing
		cam.aim()
		await capture(row[0])
	Engine.time_scale=1.
	game.queue_free()
	await process_frame
	await process_frame
	print("Limits done")
	quit(1 if failed else 0)
