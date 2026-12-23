extends Node3D
## The reins, shoulders and plume belong to the same gallop as the horse.
## Only the recoil of the torso and the direction of the weapon depend on the roll.
const Soldier=preload("res://valley/soldier.gd")
const CHAMPION=preload("res://valley/art/workshop/champion.glb")
const TIP:=2.253
const STRIDE:=3.52
const RELEASE:=.386
const MASS_CENTER:=Vector3(.577,0.,0.)
const BOSS:=Vector3(0.,0.,-.178)
var player: AnimationPlayer
var bones: Skeleton3D
var lance: MeshInstance3D
var shield: MeshInstance3D
var chest: int
var shoulder: int
var elbow: int
var rein: int
var grip: int
var hand: Vector3
var angle:=Vector3.RIGHT
var offset:=0.
var victor:=false
var unfit:=false
var release_pose: Transform3D

func build(art: RefCounted,enemy: bool,portrait: int,winner: bool) -> void:
	var figure:=CHAMPION.instantiate()
	add_child(figure)
	bones=figure.find_children("*","Skeleton3D",true,false)[0]
	player=figure.get_node("AnimationPlayer")
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.get_animation(&"Gallop").loop_mode=Animation.LOOP_LINEAR
	player.play(&"Gallop")
	var dye:=Soldier.appearance(art.livestock,portrait,Soldier.STEEDS[portrait])
	dye.set_shader_parameter("atlas",0.)
	var skin: MeshInstance3D=bones.get_node("RiderClose")
	skin.material_override=dye
	skin.extra_cull_margin=.45
	chest=bones.find_bone("Chest")
	shoulder=bones.find_bone("UpperArm")
	elbow=bones.find_bone("Forearm")
	rein=bones.find_bone("Rein")
	grip=bones.find_bone("Grip")
	shield=MeshInstance3D.new()
	lance=MeshInstance3D.new()
	for part: MeshInstance3D in [lance,shield]:
		add_child(part)
		part.mesh=art.library["DuelLance" if part==lance else "DuelShield"]
		part.material_override=dye
	offset=.272 if enemy else .124
	victor=winner

func boss() -> Vector3:
	return shield.global_transform*BOSS

func tip() -> Vector3:
	return lance.global_transform*Vector3(TIP,0.,0.)

func sample(d: float,after: float) -> void:
	var phase:=fposmod(d/STRIDE+offset,1.)
	bones.reset_bone_pose(chest)
	bones.reset_bone_pose(shoulder)
	bones.reset_bone_pose(elbow)
	player.seek(phase*player.current_animation_length,true)
	var recoil:=smoothstep(.001,.228,after)*(1.-smoothstep(.277,.941,after))
	var lean: float
	if victor: lean=.065*recoil+.183*smoothstep(.59,1.32,after)
	else: lean=.539*recoil-(.508 if unfit else .235)*smoothstep(.46,1.03,after)
	var spine:=bones.get_bone_global_pose(chest)
	spine.basis=Basis(Vector3.BACK,lean)*Basis(Vector3.UP,(.046 if victor else .285)*recoil)*spine.basis
	bones.set_bone_global_pose(chest,spine)
	arm(after)
	hand=bones.get_bone_global_pose(grip).origin
	var wrist:=bones.get_bone_global_pose(rein).origin
	var cover:=smoothstep(-.465,-.042,after)*(1.-smoothstep(.044,.456,after))
	if victor: cover*=.31
	shield.position=wrist+Vector3(-.153,.056,-.219).lerp(Vector3(-.079,.321,-.221),cover)
	shield.basis=Basis(Vector3.UP,-.623-.337*cover+.218*recoil)*Basis(Vector3.RIGHT,.108+.19*recoil)

func arm(after: float) -> void:
	var t:=smoothstep(RELEASE,1.112,after)
	if t<=0.: return
	var upper:=Vector3(.059,-.124,.224)
	var forearm:=Vector3(.275,.156,.115)
	if not victor:
		upper=Vector3(.044,-.213,.174)
		forearm=Vector3(.169,-.294,.109) if unfit else Vector3(.323,-.055,.114)
	aim_joint(shoulder,elbow,upper,t)
	aim_joint(elbow,grip,forearm,t)

func aim_joint(joint: int,child: int,wanted: Vector3,t: float) -> void:
	var bone:=bones.get_bone_global_pose(joint)
	var to_child:=bone.origin.direction_to(bones.get_bone_global_pose(child).origin)
	var target:=to_child.slerp(wanted.normalized(),t)
	bone.basis=Basis(Quaternion(to_child,target.normalized()))*bone.basis
	bones.set_bone_global_pose(joint,bone)

func present(after: float) -> void:
	var brace:=smoothstep(-1.47,-.239,after)
	var dip:=1.02 if victor else 1.17
	var direction:=Vector3(1.,dip,-.095).normalized().slerp(angle,brace)
	if victor:
		var deflect:=smoothstep(0.,.318,after)
		var salute:=smoothstep(.349,1.16,after)
		direction=direction.slerp(Vector3(.925,.349,-.012).normalized(),deflect)
		direction=direction.slerp(Vector3(.550,.801,.068).normalized(),salute)
	else:
		var knocked:=smoothstep(-.045,.385,after)
		var lower:=smoothstep(.479,1.27,after)
		direction=direction.slerp(Vector3(.198,.967,.139).normalized(),knocked)
		direction=direction.slerp(Vector3(.928,-.278,.26).normalized(),lower)
	lance.transform=Transform3D(Basis(Quaternion(Vector3.RIGHT,direction.normalized())),hand)

func glance(other: Node3D) -> void:
	# The wood slides a few centimetres through the hand while the head
	# rides over the convex boss. Stop at its front plane before deflecting.
	var normal: Vector3=-other.shield.global_basis.z
	var depth: float=normal.dot(other.boss()-tip())
	if depth>0.:
		var pull:=clampf(depth/maxf(.6,-normal.dot(lance.global_basis.x)),0.,.112)
		lance.position-=lance.basis.x*pull

func let_fall(t: float) -> void:
	# The centre of mass continues outside the horse's lane. The lance turns
	# around that point, then makes one short bounce along the ground.
	var elapsed:=clampf(t,0.,1.184)
	var age:=minf(.817,elapsed)
	var center:=release_pose*MASS_CENTER
	center+=global_basis*Vector3(age*1.915,.237*age-4.905*age*age,1.179*age)
	var dir:=global_basis*Vector3(.994,0.,.109).normalized()
	var reach:=release_pose.basis.x.slerp(dir,smoothstep(0.,.814,age)).normalized()
	var floor_y:=.061+MASS_CENTER.x*maxf(reach.y,0.)+maxf(0.,-reach.y)*(TIP-MASS_CENTER.x)
	var bounce:=sin(PI*clampf((elapsed-.783)/.256,0.,1.))
	center.y=maxf(center.y,floor_y+.076*bounce)
	center+=global_basis*Vector3(.176,0.,.055)*smoothstep(.792,1.183,elapsed)
	lance.global_transform=Transform3D(Basis(Quaternion(Vector3.RIGHT,reach)),center-reach*MASS_CENTER.x)
