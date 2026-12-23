extends "res://valley/figure.gd"
## A soldier keeps the same animation and attachments when the zoom level changes.
const HORSE=preload("res://valley/art/workshop/riders.glb")
const GUARD=preload("res://valley/art/workshop/infantry.glb")
const Faces=preload("res://valley/portraits.gd")
const HIDES:=[Vector3(1.073,.917,.653),Vector3(.753,.463,.338),Vector3(.439,.324,.295),
	Vector3(.973,1.036,1.173),Vector3(.657,.514,.371),Vector3(.898,.568,.323)]
# The leading rider and the same person in the challenge keep their horse.
# Index by the stable costume reference also used in old campaign records.
const STEEDS:=[3,5,4,3,1,2,0,4,1]
const HELMETS:=["c6d6d9","bb9567","7a9aa7","97afac","bfb5a3","9e937c","adcfe1","93aea0","c1a287"]
var mounted:=false
var equipment: MeshInstance3D
var shield: MeshInstance3D
var bearer: Node3D
var dye: ShaderMaterial
var workshop: RefCounted
var grip: int
var rein: int
var wrist: Basis
var left_wrist: Basis
var offset:=0.

static func appearance(fabric: ShaderMaterial,portrait: int,breed: int) -> ShaderMaterial:
	var cloth:=fabric.duplicate() as ShaderMaterial
	var tones: Array=Faces.PALETTES[portrait]
	cloth.set_shader_parameter("coat",Color(tones[1]))
	cloth.set_shader_parameter("facing",Color(tones[2]))
	cloth.set_shader_parameter("beard",Color(tones[3]))
	cloth.set_shader_parameter("complexion",Color(tones[4]))
	cloth.set_shader_parameter("helmet",Color(HELMETS[portrait]))
	cloth.set_shader_parameter("hair",HIDES[breed%HIDES.size()])
	return cloth

func enlist(art: RefCounted,field: RefCounted,cloth: ShaderMaterial,index: int,horse: bool,
		weapon: String,standard: Node3D) -> void:
	workshop=art
	mounted=horse
	dye=cloth
	offset=fposmod(index*.2735,1.)
	dress(HORSE if horse else GUARD,"Rider" if horse else "Guard",cloth,index,
			2.08 if horse else 1.364,art.level)
	if field: stand(field)
	grip=bones.find_bone("Grip")
	rein=bones.find_bone("Rein")
	wrist=bones.get_bone_global_rest(grip).basis.inverse()
	left_wrist=bones.get_bone_global_rest(rein).basis.inverse()
	bearer=standard
	equipment=art.part(standard if standard!=null else self,weapon,true)
	equipment.material_override=cloth
	if standard and not mounted: equipment.scale.y=1.224
	if not horse:
		shield=art.part(self,"Shield",true)
		shield.material_override=cloth
	gear()

func detail_for(lod: int) -> void:
	super.detail_for(lod)
	if equipment: equipment.mesh=workshop.model(equipment.name)
	if shield: shield.mesh=workshop.model("Shield")

func gear() -> void:
	if not equipment: return
	var hand:=bones.get_bone_global_pose(grip)
	hand.basis=hand.basis*wrist
	if bearer:
		var wanted:=global_transform*hand
		var up:=wanted.basis.y.normalized()
		bearer.global_transform=Transform3D(Basis(Quaternion(Vector3.UP,up)),wanted.origin)
	else:
		var tilt: float={"Saber":-.653,"Bow":-.399,"Pike":-.166}.get(equipment.name,0.)
		equipment.transform=hand*Transform3D(Basis(Vector3.BACK,tilt),Vector3.ZERO)
	if shield:
		var arm:=bones.get_bone_global_pose(rein)
		arm.basis=arm.basis*left_wrist*Basis(Vector3.UP,-.696)
		shield.transform=arm
