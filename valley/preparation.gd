extends Control
## Render progress from real resource completion. No fixed minimum time.
const PLATE=preload("res://valley/art/opening.png")
const Type=preload("res://valley/typefaces.gd")
const MATTE:=Color("060e12")
const LEAF:=Color("e8be7c")
const TEXT:=Color("ffe9bc")

var message:="Готовим карту"
var done:=0
var steps:=1
var limit:=-1

func _ready() -> void:
	name="Preparation"
	limit=Engine.max_fps
	if not limit or limit>60: Engine.max_fps=60
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	resized.connect(queue_redraw)

func release_limit() -> void:
	if limit<0: return
	Engine.max_fps=limit
	limit=-1

func _exit_tree() -> void:
	release_limit()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),MATTE)
	var h:=minf(size.y,size.x*9./16.)
	var box:=Vector2(h*16./9.,h)
	var top:=(size-box)*.5
	draw_texture_rect(PLATE,Rect2(top,box),false)
	var span:=box.x*.414
	var c:=Vector2(size.x*.5,top.y+h*.872).round()
	var font_size:=roundi(clampf(h*.025,15.,26.))
	draw_string(Type.STRONG,c-Vector2(span*.5,h*.023),message,HORIZONTAL_ALIGNMENT_CENTER,span,font_size,TEXT)
	var a:=c-Vector2(span*.5,0.)
	var b:=c+Vector2(span*.5,0.)
	draw_line(a,b,Color("907047"),1.5,true)
	var target:=a.lerp(b,float(done)/steps)
	draw_line(a,target,LEAF,3.,true)
	for p: Vector2 in [a,b,target]:
		var distance:=6. if p==target else 3.
		var u:=Vector2.RIGHT*distance
		var v:=Vector2.DOWN*distance
		draw_colored_polygon(PackedVector2Array([p-u,p-v,p+u,p+v]),TEXT if p==target else LEAF)

func track(waiting: Array[String]) -> void:
	steps=maxi(1,waiting.size())
	var remaining:=waiting.duplicate()
	while done<steps:
		for path: String in remaining.duplicate():
			if ResourceLoader.load_threaded_get_status(path)!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				remaining.erase(path)
		if done!=steps-remaining.size():
			done=steps-remaining.size()
			if remaining.is_empty(): message="Открываем долину"
			elif remaining.any(func(path: String): return "/workshop/" in path): message="Города и поля"
			else: message="Летопись и портреты"
			queue_redraw()
		await get_tree().process_frame
	await get_tree().process_frame

func prime(game: Node) -> void:
	# These three transparent effects normally appear only on the first
	# close camera pass, winter or march. Submit their real mesh variants
	# once at zero opacity. Never create a step or advance the simulation.
	var veil: MeshInstance3D=game.places.art.wisps[0]
	var snow: MultiMeshInstance3D=game.air
	var marks: MultiMeshInstance3D=game.traces
	await RenderingServer.frame_pre_draw
	var prior:=veil.visible
	var margin:=veil.extra_cull_margin
	var flakes:=snow.visible
	var tracks:=marks.visible
	var count:=marks.multimesh.visible_instance_count
	veil.extra_cull_margin=1000.
	veil.show()
	snow.show()
	if count==0:
		marks.multimesh.set_instance_transform(0,Transform3D.IDENTITY)
		marks.multimesh.set_instance_custom_data(0,Color(0.,0.,0.,0.))
		marks.multimesh.visible_instance_count=1
		marks.show()
	await RenderingServer.frame_post_draw
	veil.extra_cull_margin=margin
	veil.visible=prior
	snow.visible=flakes
	marks.multimesh.visible_instance_count=count
	marks.visible=tracks
