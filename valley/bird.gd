extends Node3D
## One of a small set of flying figures. Off camera the whole pose is derived
## from the time of passage, so a turn of the camera never restarts a wingbeat.
const SOURCE=preload("res://valley/art/workshop/flight.glb")
var player: AnimationPlayer
var bones: Skeleton3D
var skins: Array[MeshInstance3D]=[]
var speed:=1.
var scale_factor:=1.
var phase:=0.
var level:=-1

func prepare(role: String,material: ShaderMaterial,id: int) -> void:
	var model:=SOURCE.instantiate()
	add_child(model)
	player=model.get_node("AnimationPlayer")
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	bones=model.find_children("*","Skeleton3D",true,false)[0]
	for part: Node in bones.get_children():
		if not part.name.begins_with(role): part.free()
	for grade: String in ["Near","Village"]:
		var mesh: MeshInstance3D=bones.get_node(role+grade)
		mesh.material_override=material
		mesh.extra_cull_margin=.78
		skins.append(mesh)
	var clip:=&"Soar" if role=="Eagle" else &"Passage"
	player.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
	player.play(clip)
	speed=.963+.102*fposmod(.473*id,1.)
	phase=fposmod(.194*id+.057*id*id,1.)*player.current_animation_length
	scale_factor=(.851 if role=="Eagle" else .727)*(.953+.08*fposmod(id*.578,1.))
	hide()

func pose(at: Transform3D,seconds: float,near: bool) -> void:
	var grade:=0 if near else 1
	if level!=grade:
		level=grade
		skins[0].visible=near
		skins[1].visible=not near
	transform=at.scaled_local(Vector3.ONE*scale_factor)
	player.seek(fposmod(seconds*speed+phase,player.current_animation_length),true)
	show()
