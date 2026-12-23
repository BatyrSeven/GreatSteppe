extends SceneTree
## Capture the private viewport at native resolution, including the fast pass.
const Stage=preload("res://valley/duel_stage.gd")

func _initialize() -> void:
	call_deferred("shoot")

func shoot() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()<2 or not args[0].is_valid_filename() or args[0].begins_with("."):
		quit(1)
		return
	var output:="res://builds/"+args[0]
	if DirAccess.make_dir_recursive_absolute(output)!=OK:
		quit(1)
		return
	var game: Node=load("res://valley/valley.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.get_node("HUD").hide()
	game.hidden_ui=true
	for key in args.slice(1):
		var stage:=Stage.new()
		root.add_child(stage)
		stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		var won: bool=key!="loss"
		stage.build(won,6 if key=="snow" else 0,8 if key=="loss" else 4,game.places.art,game.field.detail,float(key=="snow"),key!="win")
		if key=="gallop":
			if not await cycle_study(stage,output):
				quit(1)
				return
			stage.queue_free()
			await process_frame
			continue
		var list: Array=[0.,.78,1.33,1.53,1.591,1.682,1.879,2.38,2.87,3.60] if key=="win" else [.5,1.53,2.1,2.435,2.865,3.1]
		for rest: float in list:
			stage.pose(rest)
			for frame in 3: await RenderingServer.frame_post_draw
			var img:=stage.get_texture().get_image()
			if img.get_size()!=stage.size or img.save_png(output+"/%s-%04d.png"%[key,roundi(rest*1000)])!=OK:
				quit(1)
				return
			print("LOOK ",key," at ",rest," ",img.get_size()," draws ",stage.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
		stage.queue_free()
		await process_frame
	print("STUDIO COMPLETE")
	quit()

## Orthographic side study for the animation team. The same skin and
## lights as the campaign, with the crowd and the other contestant hidden.
func cycle_study(stage: Stage,output: String) -> bool:
	const SIZE:=Vector2i(448,288)
	var figure:=stage.riders[0]
	stage.size=SIZE
	stage.riders[1].hide()
	for part in stage.field.get_children():
		if not part is Light3D: part.hide()
	stage.lens.environment.background_mode=Environment.BG_COLOR
	stage.lens.environment.background_color=Color("908474")
	stage.lens.projection=Camera3D.PROJECTION_ORTHOGONAL
	stage.lens.size=3.084
	figure.position=Vector3.ZERO
	stage.lens.position=Vector3(-.247,1.419,5.)
	stage.lens.rotation=Vector3.ZERO
	var sheet:=Image.create_empty(SIZE.x*4,SIZE.y*4,false,Image.FORMAT_RGB8)
	for i in 16:
		# First frame just before the hind pair comes down.
		var d: float=figure.STRIDE*(.746+float(i)/16.-figure.offset)
		figure.sample(d,-.19)
		figure.present(-.19)
		for frame in 2: await RenderingServer.frame_post_draw
		var picture:=stage.get_texture().get_image()
		if picture.get_size()!=SIZE: return false
		picture.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(picture,Rect2(Vector2i.ZERO,SIZE),Vector2i(i%4,i>>2)*SIZE)
	return sheet.save_png(output+"/gallop.png")==OK
