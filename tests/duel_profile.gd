extends SceneTree
## Measure a real challenge with the rest of the campaign still drawing.
## Warm up once, then replay the same motion at 60 sampled poses per second.
const FRAMES:=219
const REPLAYS:=5

func _initialize() -> void:
	call_deferred("measure")

func measure() -> void:
	if DisplayServer.get_name()=="headless":
		quit(1)
		return
	var game: Node=load("res://valley/valley.tscn").instantiate()
	root.add_child(game)
	Engine.max_fps=0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await create_timer(.66).timeout
	game.orders.choose(1)
	if not game.march.appoint(0):
		quit(1)
		return
	game.march.treaty(true)
	game.march.duel_rng.seed=1465
	game.orders.join(2)
	var panel: Control=game.battle_window
	var start:=Time.get_ticks_msec()
	while panel.panel==null:
		if Time.get_ticks_msec()-start>5000:
			quit(1)
			return
		await process_frame
	panel.set_process(false)
	# A tester has read the balance of forces before opening the roster.
	for i in 24: await RenderingServer.frame_post_draw
	var source_state: int=game.march.duel_rng.state
	var picking:=Time.get_ticks_usec()
	panel.duels.open()
	await RenderingServer.frame_post_draw
	var open_ms:=(Time.get_ticks_usec()-picking)/1000.
	var waiting:=PackedFloat64Array()
	var previous:=Time.get_ticks_usec()
	var preview_frames:=0 if "--immediate" in OS.get_cmdline_user_args() else 24
	for i in preview_frames:
		panel.duels.tick(1./60.)
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		waiting.append((now-previous)/1000.)
		previous=now
	if not game.march.encounter.duel.result.is_empty() or game.march.duel_rng.state!=source_state:
		push_error("Preview must not resolve the challenge")
		quit(1)
		return
	print("Selection ",JSON.stringify({"open_ms":open_ms,"frames":waiting}))
	var first:=Time.get_ticks_usec()
	panel.duels.confirm()
	var prepare_ms:=(Time.get_ticks_usec()-first)/1000.
	await RenderingServer.frame_post_draw
	var ready:=(Time.get_ticks_usec()-first)/1000.
	var stage: SubViewport=panel.duels.stage
	if not stage or root.get_texture().get_image().get_size()!=Vector2i(1920,1080):
		quit(1)
		return
	var skin: MeshInstance3D=stage.riders[0].bones.get_node("RiderClose")
	print("Duel device ",RenderingServer.get_video_adapter_name()," display ",root.size,
		" engine ",Engine.get_version_info().string," debug ",OS.is_debug_build(),
		" vsync ",DisplayServer.window_get_vsync_mode()," cap ",Engine.max_fps,
		" arena ",stage.size," rider triangles ",skin.mesh.surface_get_array_index_len(0)/3,
		" first_ms ",ready," setup_ms ",prepare_ms)
	for run in range(REPLAYS+1):
		var times:=PackedFloat64Array()
		var draws:=0
		var count:=0
		var before:=Time.get_ticks_usec()
		for i in FRAMES:
			stage.pose(float(i)/60.)
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec()
			times.append((now-before)/1000.)
			before=now
			draws=maxi(draws,stage.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
			count=maxi(count,stage.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME))
		if run==0: continue
		if draws==0 or count==0:
			quit(1)
			return
		times.sort()
		print("Duel ",JSON.stringify({"run":run,"frames":times.size(),"median":times[109],
			"p95":times[ceili(.95*FRAMES)-1],"p99":times[ceili(.99*FRAMES)-1],
			"worst":times[-1],"over_60":FRAMES-times.bsearch(1000./60.,false),
			"arena_draws":draws,"arena_primitives":count}))
	var exiting:=Time.get_ticks_usec()
	panel.duels.back()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	print("Returning two frames_ms ",(Time.get_ticks_usec()-exiting)/1000.)
	print("DUEL COMPLETE")
	quit()
