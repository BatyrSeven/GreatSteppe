extends Node3D
## An imported rig advances in road metres while moving and seconds at rest.
const Footing=preload("res://valley/footing.gd")
var feet: Footing
const SUFFIX:=["Near","Village","Far"]
var bones: Skeleton3D
var player: AnimationPlayer
var skins: Array[MeshInstance3D]=[]
var level:=-1
var rate:=1.
var timer:=0.
var step:=1.
var moving:=false
var walker: StringName

func dress(source: PackedScene,kind: String,fabric: ShaderMaterial,seed_id: int,stride: float,lod: int) -> void:
	walker=kind
	var scene:=source.instantiate()
	add_child(scene)
	player=scene.get_node("AnimationPlayer")
	bones=scene.find_children("*","Skeleton3D",true,false)[0]
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for key in player.get_animation_list():
		if key!=&"RESET":
			player.get_animation(key).loop_mode=Animation.LOOP_LINEAR
	for suffix: String in SUFFIX:
		var skin: MeshInstance3D=bones.get_node(kind+suffix)
		skin.material_override=fabric
		skin.extra_cull_margin=.51
		skins.append(skin)
	detail_for(lod)
	step=stride
	rate=.879+.21*fposmod(seed_id*.382,1.)
	player.play(&"Rest")
	player.seek(fposmod(seed_id*.61803,1.)*player.current_animation_length,true)

func detail_for(lod: int) -> void:
	if level==lod: return
	level=lod
	for i in skins.size(): skins[i].visible=i==level
	set_process(level<2)

func gear() -> void:
	pass

func stand(field: RefCounted) -> void:
	feet=Footing.new(bones,field)

func fade(value: float) -> void:
	for skin: MeshInstance3D in skins: skin.transparency=value

func walk(distance: float) -> void:
	if not moving:
		player.play(&"Pace",0.)
		moving=true
	if level==2:
		if feet: feet.planted=-1
		gear()
		return
	if feet: feet.clear()
	player.seek(fposmod(distance/step,1.)*player.current_animation_length,true)
	if feet: feet.adjust(global_transform,walker)
	gear()

func rest() -> void:
	gear()
	if not moving: return
	if feet: feet.planted=-1
	moving=false
	player.play(&"Rest",.19)
	timer=0.

func _process(dt: float) -> void:
	if moving or not is_visible_in_tree(): return
	timer+=dt*rate
	if timer>=(.028 if level==0 else .067):
		if feet: feet.clear()
		player.advance(timer)
		if feet: feet.adjust(global_transform)
		gear()
		timer=0.
