extends SceneTree
## GPU check for world-space motion, pan and wrapping. Restrict the camera
## to the existing game's flurry layer, leave the real lighting tests to art_views.
var demo: Node
var failures:=0
const ZOOM:=14.
const OFFSET:=41
const AREA:=Rect2i(197,122,884,476)

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool,why: String) -> void:
	if ok: return
	failures+=1
	push_error(why)

func capture(t: float,x: int) -> PackedByteArray:
	var cam: Camera3D=demo.view
	cam.focus=Vector2(-16.,6.)+Vector2(x*ZOOM/720.,0.).rotated(-cam.bearing)
	cam.aim()
	demo.air.seconds=t
	demo.air.advance(.0,cam,1.,0.)
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	expect(image.get_size()==Vector2i(1280,720),"Real pixels")
	var area:=image.get_region(Rect2i(AREA.position-Vector2i(x,0),AREA.size))
	area.convert(Image.FORMAT_L8)
	return area.get_data()

func sample(heading: float) -> void:
	var cam: Camera3D=demo.view
	cam.bearing=heading
	cam.tilt=37.
	cam.scale_height=ZOOM
	var original:=await capture(0.,0)
	var shift:=await capture(0.,OFFSET)
	var first:=await capture(.016667,0)
	var last:=await capture(959.983333,0)
	var live:=0
	var strong:=0
	var flux:=0
	var pan:=0
	var step_in:=0
	var step_out:=0
	for i in original.size():
		var v:=original[i]
		flux+=v
		if v>=16: live+=1
		if v>=128: strong+=1
		pan+=absi(v-shift[i])
		step_in+=absi(v-first[i])
		step_out+=absi(v-last[i])
	var error:=float(pan)/maxi(flux,1)
	var density:=float(live)/original.size()
	var ratio:=float(step_out)/maxi(step_in,1)
	print("FLAKES ",JSON.stringify({"yaw":heading,"area":original.size(),"brightness":flux,
		"coverage":density,"strong":strong,"pan_error":error,"step":step_in,
		"loop_step":step_out,"loop_ratio":ratio}))
	expect(density>.00047 and density<.012 and strong>2,"Legible but sparse on black")
	expect(error<.012,"Moving camera moves the volume in lockstep with world points")
	expect(step_in>flux*.18 and ratio>.82 and ratio<1.22,"No perceptible discontinuity in clock at 60 Hz")

func run() -> void:
	demo=load("res://valley/valley.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	root.size=Vector2i(1280,720)
	demo.get_node("HUD").hide()
	demo.set_process(false)
	var cam: Camera3D=demo.view
	cam.environment=Environment.new()
	cam.environment.background_mode=Environment.BG_COLOR
	cam.environment.background_color=Color.BLACK
	cam.cull_mask=1<<18
	demo.air.layers=1<<18
	await process_frame
	for angle in [0.,.39,1.7,-2.9]:
		await sample(angle)
	await demo.sounds.drain()
	print("FLURRIES COMPLETE failures ",failures)
	quit(1 if failures else 0)
