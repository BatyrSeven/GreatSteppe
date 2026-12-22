extends RefCounted
## Opt-in release measurement. This path never loads external scripts or a saved game.
const FRAMES := 240
const VIEWS := {1:"valley", 0:"near", 2:"atlas", 3:"region"}

const MOTION := ["orbit","ascend","survey","descend"]

static func camera_path(cam: Camera3D,stage: int,t: float) -> void:
	# A deterministic viewpoint per rendered frame. Exercise every LOD handoff,
	# the occupied valley, busy market road and the entire atlas on every run.
	var h:=22.
	var tilt:=36.
	var yaw:=.0
	var pos:=Vector2(0.,-4.)
	if stage==0:
		yaw=t*TAU
		pos.x=sin(t*TAU)*24.
		pos.y+=7.*cos(t*TAU)
	elif stage in [1,3]:
		var f:=t if stage==1 else 1.-t
		h=13.*pow(476./13.,f)
		tilt=lerpf(34.,73.,f)
		yaw=.327*sin(t*PI)
		pos=Vector2(26.,-12.) if stage==1 else Vector2(-24.,2.)
	else:
		h=113.
		tilt=49.+sin(t*TAU)*9.
		yaw=.62*sin(t*TAU)
		pos=Vector2(lerpf(-287.,298.,t),lerpf(87.,-94.,t)+sin(t*TAU*2.)*28.)
	cam.bearing=yaw
	cam.yaw_goal=yaw
	cam.zoom_goal=h
	cam.scale_height=h
	cam.tilt=tilt
	cam.tilt_goal=tilt
	cam.goal=pos
	cam.focus=pos
	cam.aim()

static func run(demo: Node) -> void:
	var tree := demo.get_tree()
	var root := tree.root
	if DisplayServer.get_name() == "headless":
		push_error("The benchmark needs a rendering device")
		tree.quit(2)
		return
	# The OS can clamp the initial window to the work area. Apply the requested
	# size once the window exists and verify actual rendered pixels below.
	var initial:=root.size
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--measure-size="): continue
		var dims:=arg.trim_prefix("--measure-size=").split("x")
		if dims.size()!=2 or not dims[0].is_valid_int() or not dims[1].is_valid_int():
			push_error("Invalid benchmark size")
			tree.quit(2)
			return
		var desired:=Vector2i(dims[0].to_int(),dims[1].to_int())
		if desired.x<640 or desired.y<360 or desired.x>7680 or desired.y>4320:
			push_error("Benchmark size outside the supported range")
			tree.quit(2)
			return
		if desired!=root.size:
			await tree.process_frame
			root.size=desired
			await tree.process_frame
	if OS.get_cmdline_user_args().has("--winter"):
		demo.march.season=3
		demo.winter=true
		demo.frost=1.
		demo.scenery.weather(-1.,3)
		demo.places.art.weather(-1.,3,1.,0.,demo.view.size)
		demo.show_detail()
	await RenderingServer.frame_post_draw
	var viewport := root.get_texture().get_image().get_size()
	print("BENCH ", JSON.stringify({"version":Engine.get_version_info().string,
		"debug":OS.is_debug_build(), "device":RenderingServer.get_video_adapter_name(),
		"cpu":OS.get_processor_name(), "vsync":DisplayServer.window_get_vsync_mode(),
		"fps_limit":Engine.max_fps, "width":viewport.x, "height":viewport.y,
		"first_frame_ms":Time.get_ticks_msec(),"initial_width":initial.x,"initial_height":initial.y,
		"render_scale":root.scaling_3d_scale,"msaa":root.msaa_3d,"winter":demo.winter}))
	var motion:=OS.get_cmdline_user_args().has("--motion")
	var stage:=-1
	for level: int in VIEWS:
		stage+=1
		if motion: camera_path(demo.view,stage,0.)
		else: demo.go(level)
		await tree.create_timer(1.5).timeout
		await RenderingServer.frame_post_draw
		var peaks: Array[Dictionary]=[]
		var times := PackedFloat64Array()
		var max_draws:=0
		var max_primitives:=0
		var start := Time.get_ticks_usec()
		var last := start
		for i in FRAMES:
			if motion: camera_path(demo.view,stage,float(i)/(FRAMES-1))
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			times.append(float(now - last) / 1000.0)
			last = now
			if motion:
				var triangles:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
				var calls:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
				max_draws=maxi(max_draws,calls)
				max_primitives=maxi(max_primitives,triangles)
				if peaks.size()<6 or times[-1]>peaks[-1].ms:
					peaks.append({"frame":i,"ms":times[-1],"height":snappedf(demo.view.size,.01),"draws":calls,"primitives":triangles,"terrain":demo.field.mesh_level,"woods":demo.scenery.level})
					peaks.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.ms>b.ms)
					if peaks.size()>6: peaks.pop_back()
		times.sort()
		var result := {"view":MOTION[stage] if motion else VIEWS[level], "frames":FRAMES,
			"avg":snappedf(float(last-start)/FRAMES/1000.0, .001),
			"p95":times[ceili(FRAMES * .95)-1], "p99":times[ceili(FRAMES * .99)-1],
			"worst":times[-1], "over_60":FRAMES-times.bsearch(1000.0/60.0, false),
			"over_30":FRAMES-times.bsearch(1000.0/30.0, false),
			"draws":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			"video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)}
		if motion:
			result.peaks=peaks
			result.peak_draws=max_draws
			result.peak_primitives=max_primitives
		# Keep the GPU readback outside the timed interval.
		var size:=root.get_texture().get_image().get_size()
		result.frost=demo.frost
		result.width=size.x
		result.height=size.y
		result.render_scale=root.scaling_3d_scale
		print("FRAME ", JSON.stringify(result))
	await demo.sounds.drain()
	print("BENCH_DONE")
	tree.quit(0)
