extends SceneTree
## Alternate all four window sizes over a fixed, close view of Akkala.
## GREAT_STEPPE_BASE=1 permits native font scaling on an older package.
const Frames=preload("res://valley/archives.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or args.size()!=1 or not DirAccess.dir_exists_absolute(args[0]):
		push_error("Expected an isolated output directory after -- and a windowed GPU run")
		quit(1)
		return
	var folder:=args[0]
	var game: Node=load("res://valley/valley.tscn").instantiate()
	game.session.saves=Frames.new(folder.path_join("menu"))
	root.add_child(game)
	current_scene=game
	await process_frame
	root.mode=Window.MODE_WINDOWED
	for i in 5: await process_frame
	game.march.campaign(1223)
	game.session.return_to_map({},"")
	game.guide.stop()
	game.select(-1)
	game.sync()
	var cam: Camera3D=game.view
	cam.goal=Vector2(26,-14)
	cam.preset(0,true)
	cam.scale_height=13.
	cam.zoom_goal=13.
	cam.aim()
	var snapshots: Dictionary={}
	for pass_id in 10:
		for v in [Vector2i(3840,2160),Vector2i(1920,1080),Vector2i(2560,1080),Vector2i(1280,720)]:
			root.size=v
			for i in 12: await RenderingServer.frame_post_draw
			var labels: Dictionary=game.map_text.targets
			var density:=3.75 if v.y==2160 else 1.25 if v.y==720 else 2.
			if root.size!=v or not labels.has(6) or (OS.get_environment("GREAT_STEPPE_BASE")!="1" and not is_equal_approx(root.get_oversampling(),density)):
				push_error("Akkala "+str(v)+" labels "+str(labels)+" density "+str(root.get_oversampling()))
				quit(2)
				return
			var entry: Dictionary={"pass":pass_id+1,"width":v.x,"height":v.y,"density":root.get_oversampling(),"label":str(labels[6]),"scale":root.get_final_transform().x.x,
				"texture_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),"video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
				"nodes":get_node_count(),"mem":OS.get_static_memory_usage()}
			print("ATLAS ",JSON.stringify(entry))
			var state: Array=[entry.density,entry.texture_bytes,entry.nodes,entry.label]
			if pass_id==2: snapshots[v]=state
			if pass_id>2 and snapshots[v]!=state:
				push_error("Layout or texture allocation changed after warmup at "+str(v))
				quit(3)
				return
			if pass_id==0 or pass_id==9:
				var img:=root.get_texture().get_image()
				var rect: Rect2=root.get_final_transform()*labels[6]
				var part:=img.get_region(Rect2i(rect.grow(3.)))
				if img.get_size()!=v or part.save_png(folder.path_join("town-%d-%d.png"%[v.x,pass_id]))!=OK:
					quit(2)
					return
	game.shutdown()
