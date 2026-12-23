extends Node3D
## Small-scale figures stay within the settlement footprint. They never reserve road cells.
const SOURCE=preload("res://valley/art/workshop/bazaar.glb")
const STRIDE:=1.364
const TURN:=2.2
const WAIT:=2.637
const SPEED:=STRIDE/1.2
var player: AnimationPlayer
var bones: Skeleton3D
var skins: Array[MeshInstance3D]=[]
var role: String
var site: int
var first: Vector3
var last: Vector3
var start_angle:=.0
var step_scale:=1.
var trip:=.0
var period:=.0
var clock:=0.
var cadence:=1.
var timer:=0.
var level:=-1
var phase:=&""
var job:=&""
signal stepped(at: Vector3)

func dress(parent: Node3D,id: int,kind: String,duty: StringName,cloth: ShaderMaterial,
		a: Vector3,b: Vector3,yaw: float,size: float,seed_id: int) -> void:
	parent.add_child(self)
	name=duty
	job=duty
	role=kind
	site=id
	first=a
	last=b
	position=a
	step_scale=size
	scale=Vector3.ONE*size
	start_angle=yaw
	if first!=last:
		start_angle=atan2(a.z-b.z,b.x-a.x)
		trip=a.distance_to(b)/(SPEED*step_scale)
	period=(trip+WAIT+TURN)*2. if trip>0. else (8.6 if role=="Potter" else 6.9)
	cadence=1. if role=="Potter" else .901+.238*fposmod(seed_id*.633,1.)
	clock=period*fposmod(seed_id*.461,1.)
	var model:=SOURCE.instantiate()
	add_child(model)
	player=model.get_node("AnimationPlayer")
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	bones=model.find_children("*","Skeleton3D",true,false)[0]
	for part: Node in bones.get_children():
		if not part.name.begins_with(role): part.free()
	for detail: String in ["Near","Village"]:
		var part: MeshInstance3D=bones.get_node(role+detail)
		part.material_override=cloth
		part.extra_cull_margin=.347
		skins.append(part)
	for clip: StringName in [&"Wait",&"Carry",&"Pivot",&"Shape"]:
		player.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
	hide()

func select_mesh(lod: int) -> void:
	if lod==level: return
	level=lod
	for i in skins.size(): skins[i].visible=level==i

func pose(time: float,blend:=true) -> void:
	clock=fposmod(time,period)
	var state:=&"Wait"
	var beat:=clock
	var yaw:=start_angle
	if role=="Potter": state=&"Shape"
	elif trip>0.:
		var return_leg:=clock>=period*.5
		var t:=clock-(period*.5 if return_leg else 0.)
		if return_leg: yaw+=PI
		var progress:=minf(1.,t/trip)
		position=first.lerp(last,1.-progress if return_leg else progress)
		if t<trip:
			state=&"Carry"
			beat=t
		elif t<trip+WAIT:
			beat=t-trip
		else:
			state=&"Pivot"
			beat=t-trip-WAIT
			yaw+=PI*(beat/TURN)
	rotation.y=yaw
	var changed:=phase!=state
	if changed:
		player.play(state,.146 if blend and phase!=&"" else 0.)
		phase=state
	player.seek(fposmod(beat,player.current_animation_length),true)

func advance(dt: float,active: bool,lod: int) -> void:
	if not active:
		hide()
		return
	var fresh:=not visible
	show()
	select_mesh(lod)
	timer+=dt
	if not fresh and timer<(.031 if level==0 else .068): return
	var step:=timer*cadence
	timer=0.
	if not fresh and phase!=&"": player.advance(step)
	var foot:=floori(fposmod(clock,period*.5)/.6) if phase==&"Carry" and not fresh else -1
	pose(clock+step,not fresh)
	if foot>=0 and phase==&"Carry" and foot<floori(fposmod(clock,period*.5)/.6):
		stepped.emit(global_position)
