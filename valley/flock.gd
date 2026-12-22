extends Node3D
## One shared skin per level. Each animal keeps its place and its own rhythm.
const FLOCK=preload("res://valley/art/workshop/grazing.glb")
const Workshop=preload("res://valley/workshop.gd")
const GRADES:=["Near","Village","Far"]
# Same order as the A channel in tools/art/grazing.py, adult ram first.
const PRIORITY:=[4,1,7,8,0,3,5,2,6,9]
var player: AnimationPlayer
var bones: Skeleton3D
var skins: Array[MeshInstance3D]=[]
var wool: ShaderMaterial
var level:=-1
var head_count:=-1
var transit:=false
var pulse:=.0
var tempo:=1.
var bounds:=AABB()
var local_ink: Array[Vector4]=[]

func dress(art: Workshop,id: int) -> void:
	name="Herd"
	var group:=FLOCK.instantiate()
	add_child(group)
	player=group.get_node("AnimationPlayer")
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.get_animation(&"Graze").loop_mode=Animation.LOOP_LINEAR
	bones=group.find_children("*","Skeleton3D",true,false)[0]
	wool=art.livestock.duplicate()
	for suffix: String in GRADES:
		var skin: MeshInstance3D=bones.get_node("Flock"+suffix)
		skin.material_override=wool
		skin.extra_cull_margin=.31
		skins.append(skin)
		art.library["Flock"+suffix]=skin.mesh
	detail_for(art.level)
	populate(3000)
	tempo=.922+.143*fposmod(id*.4614,1.)
	player.play(&"Graze")
	player.seek(fposmod(id*.613,1.)*player.current_animation_length,true)

func detail_for(lod: int) -> void:
	if lod==level: return
	level=lod
	for i in skins.size(): skins[i].visible=i==level
	set_process(level<2)

func pack(moving: bool) -> void:
	transit=moving
	visible=head_count>0 and not transit

func populate(count: int) -> void:
	# A sparse flock signals scarcity. The ledger remains the source of exact counts.
	var n:=clampi(ceili(count/300.),0,10)
	if n==head_count: return
	head_count=n
	visible=n>0 and not transit
	wool.set_shader_parameter("flock",.1*n)
	local_ink.clear()
	bounds=AABB()
	for i in PRIORITY.size():
		if PRIORITY[i]>=n: continue
		var hoof: Vector4=Workshop.GROUND[10+i]
		var box:=AABB(Vector3(hoof.x-.69,0.,hoof.y-.67),Vector3(1.38,.853,1.34))
		bounds=box if local_ink.is_empty() else bounds.merge(box)
		local_ink.append(hoof)

func _process(dt: float) -> void:
	if not is_visible_in_tree(): return
	pulse+=dt
	if pulse<(.033 if level==0 else .105): return
	var eye:=get_viewport().get_camera_3d()
	if eye and eye.is_position_in_frustum(to_global(Vector3(6.7,.35,3.199))):
		player.advance(pulse*tempo)
	pulse=0.
