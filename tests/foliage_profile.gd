extends SceneTree
## Fixed 60 Hz clock. Measure temporal green-channel changes with a stationary
## player camera. A slow breeze remains active. No timed CPU or GPU claim.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game: Node=load("res://valley/valley.tscn").instantiate()
	root.add_child(game)
	game.get_node("HUD").hide()
	game.hidden_ui=true
	game.air.enabled=false
	await process_frame
	var cam: Camera3D=game.view
	root.size=Vector2i(1920,1080)
	await process_frame
	cam.tilt=35.
	cam.tilt_goal=35.
	cam.scale_height=13.
	cam.zoom_goal=13.
	cam.bearing=.94
	cam.yaw_goal=.94
	cam.focus=Vector2(-6.7,-3.7)-Vector2(0.,1.78/tan(deg_to_rad(35.))).rotated(-.94)
	cam.goal=cam.focus
	cam.aim()
	for winter in [true,false]:
		game.march.season=3 if winter else 0
		game.winter=winter
		game.frost=float(winter)
		game.scenery.weather(-1.,game.march.season)
		for i in 15: await RenderingServer.frame_post_draw
		var old:=PackedByteArray()
		var flips:=0
		var total:=0
		var squares:=0
		var darkness:=0
		for t in 46:
			await RenderingServer.frame_post_draw
			var im:=root.get_texture().get_image()
			if im.get_size()!=Vector2i(1920,1080) or not im.get_format() in [Image.FORMAT_RGB8,Image.FORMAT_RGBA8]:
				push_error("Screenshot format")
				quit(1)
				return
			var region:=im.get_region(Rect2(1031,221,362,335))
			var stride:=3 if im.get_format()==Image.FORMAT_RGB8 else 4
			var data:=region.get_data()
			if old:
				for i in range(1,data.size(),stride*3):
					var delta:=absi(data[i]-old[i])
					if delta>40: flips+=1
					if data[i]<110: darkness+=1
					squares+=delta*delta
					total+=1
			old=data
		print("FOLIAGE ",JSON.stringify({"winter":winter,"frames":46,"pixels":total,
			"large_steps":flips,"rms_green":sqrt(float(squares)/total),
			"dark_fraction":float(darkness)/total,"msaa":root.msaa_3d}))
	await game.sounds.drain()
	print("FOLIAGE DONE")
	quit()
