extends SceneTree

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var game: Node=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(3840,2160)
	await process_frame
	game.selected=36
	game.pan=game.map.center(36)
	game.zoom_by(4)
	game.refresh()
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	print("4K frame ",frame.get_size()," map font scale ",game.map.pixel_ratio)
	frame.save_png("res://builds/zoom4k.png")
	frame.get_region(Rect2i(710,540,1260,1010)).save_png("res://builds/city_detail.png")
	quit(0 if frame.get_size()==Vector2i(3840,2160) and game.map.pixel_ratio>=7 else 1)
