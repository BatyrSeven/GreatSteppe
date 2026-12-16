extends SceneTree

func _initialize() -> void:
	call_deferred("capture")

func shot(id: String) -> void:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := "res://builds/"+id+".png"
	if image.save_png(path)!=OK: push_error("Screenshot failed")
	print(id, " ",image.get_size())

func capture() -> void:
	var game := load("res://main.tscn").instantiate() as Node
	root.add_child(game)
	game.w=World.new()
	game.map.game=game.w
	game.show_turns=false
	game.feedback=""
	game.refresh()
	await shot("start")
	game.order("foot",26)
	await shot("group")
	game.order("merge",26)
	game.set_move(1)
	await shot("move")
	game.choose(19)
	game.show_modal("budget")
	await shot("budget")
	game.close()
	game.choose(25)
	game.show_modal("talk")
	await shot("talk")
	game.close()
	game.order("trade",10)
	game.show_turns=true
	game.advance()
	await shot("replay")
	game.skip_turns()
	while game.replaying: await process_frame
	game.show_turns=false
	game.focus_country(5)
	game.zoom_by(3)
	await create_timer(0.36).timeout
	await shot("zoom")
	game.show_modal("help")
	await shot("help")
	game.show_modal("menu")
	await shot("menu")
	game.close()
	game.home()
	for i in 20: game.advance()
	await create_timer(0.36).timeout
	await shot("late")
	await create_timer(0.95).timeout
	quit()
