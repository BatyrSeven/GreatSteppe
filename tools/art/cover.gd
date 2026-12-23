extends SceneTree
## Record the game's opening plate using an isolated 1080p viewport.
const Plate = preload("res://valley/frontispiece.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var capture:=SubViewport.new()
	capture.size=Vector2i(1920,1080)
	capture.size_2d_override=Vector2i(1440,810)
	capture.size_2d_override_stretch=true
	capture.disable_3d=true
	capture.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(capture)
	var stage:=Control.new()
	capture.add_child(stage)
	stage.size=capture.size_2d_override
	var plate:=Plate.new()
	plate.build(stage,stage.size,stage.size/2.,742.,false)
	await process_frame
	await RenderingServer.frame_post_draw
	var img:=capture.get_texture().get_image()
	assert(img.get_size()==capture.size)
	var args:=OS.get_cmdline_user_args()
	var target:=args[0] if args else "res://valley/art/opening.png"
	var result:=img.save_png(target)
	if result==OK: print("Opening plate ",img.get_size()," at ",target)
	quit(result)
