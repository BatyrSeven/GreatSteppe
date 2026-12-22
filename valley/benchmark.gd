extends RefCounted
## Opt-in release measurement. This path never loads external scripts or a saved game.
const FRAMES := 240
const VIEWS := {1:"valley", 0:"near", 2:"atlas", 3:"region"}

static func run(demo: Node) -> void:
	var tree := demo.get_tree()
	var root := tree.root
	if DisplayServer.get_name() == "headless":
		push_error("The benchmark needs a rendering device")
		tree.quit(2)
		return
	await RenderingServer.frame_post_draw
	var viewport := root.get_texture().get_image().get_size()
	print("BENCH ", JSON.stringify({"version":Engine.get_version_info().string,
		"debug":OS.is_debug_build(), "device":RenderingServer.get_video_adapter_name(),
		"cpu":OS.get_processor_name(), "vsync":DisplayServer.window_get_vsync_mode(),
		"fps_limit":Engine.max_fps, "width":viewport.x, "height":viewport.y,
		"first_frame_ms":Time.get_ticks_msec()}))
	for level: int in VIEWS:
		demo.go(level)
		await tree.create_timer(1.5).timeout
		await RenderingServer.frame_post_draw
		var times := PackedFloat64Array()
		var start := Time.get_ticks_usec()
		var last := start
		for i in FRAMES:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			times.append(float(now - last) / 1000.0)
			last = now
		times.sort()
		var result := {"view":VIEWS[level], "frames":FRAMES,
			"avg":snappedf(float(last-start)/FRAMES/1000.0, .001),
			"p95":times[ceili(FRAMES * .95)-1], "p99":times[ceili(FRAMES * .99)-1],
			"worst":times[-1], "over_60":FRAMES-times.bsearch(1000.0/60.0, false),
			"over_30":FRAMES-times.bsearch(1000.0/30.0, false),
			"draws":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			"video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)}
		print("FRAME ", JSON.stringify(result))
	print("BENCH_DONE")
	tree.quit(0)
