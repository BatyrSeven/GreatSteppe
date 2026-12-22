extends RefCounted
## Models use the axle as their pivot. Shafts run in local +X toward the collar.
const Figure=preload("res://valley/figure.gd")
const Surface=preload("res://valley/surface.gd")
const Draught=preload("res://valley/art/workshop/draught.glb")
const POST:=Vector3(-1.,.68,-.70)
const RADIUS:=.57
const HALF_TRACK:=.854
const LENGTH:=2.47
const SPACING:=5.412

static func puller(parent: Node3D,field: Surface,art: RefCounted,id: int) -> Figure:
	var camel:=Figure.new()
	camel.name="Draught"+str(id)
	parent.add_child(camel)
	camel.dress(Draught,"Draught",art.livestock,id,1.48,art.level)
	camel.stand(field)
	return camel

static func position(field: Surface,body: MeshInstance3D,wheels: MeshInstance3D,camel: Figure,
		p: Vector2,angle: float,distance: float,moving: bool,gait:=INF) -> void:
	var ahead:=Vector2.from_angle(-angle)
	var r:=Vector2(-ahead.y,ahead.x)
	var port:=field.support(p-r*HALF_TRACK)
	var starboard:=field.support(p+r*HALF_TRACK)
	var at:=(port+starboard)*.5
	var collar:=p+ahead*LENGTH
	var fore:=field.support(collar+ahead*.555)
	var rear:=field.support(collar-ahead*.597)
	var pos:=rear.lerp(fore,.519)
	var along:=Basis(Vector3.UP,angle)
	var pitch:=atan2(pos.y-at.y,LENGTH)
	var roll:=clampf(atan2(port.y-starboard.y,HALF_TRACK*2.),-.263,.263)
	var basis:=along*Basis(Vector3.BACK,pitch)*Basis(Vector3.RIGHT,roll)
	body.global_transform=Transform3D(basis,at)
	if moving or distance!=0.: wheels.rotation.z=-distance/RADIUS
	var slope:=atan2(fore.y-rear.y,1.152)
	camel.global_transform=Transform3D(along*Basis(Vector3.BACK,slope),pos)
	if moving: camel.walk(distance if is_inf(gait) else gait)
	else: camel.rest()

static func pair(parent: Node3D,field: Surface,art: RefCounted) -> void:
	for key in ["RoyalCart","Supply"]:
		var wagon: MeshInstance3D=art.part(parent,key)
		var wheels: MeshInstance3D=art.part(wagon,"Axle")
		wheels.position.y=RADIUS
		puller(parent,field,art,parent.get_child_count())

static func detail_for(parent: Node3D,art: RefCounted) -> void:
	for i in [0,2]:
		var wagon: MeshInstance3D=parent.get_child(i)
		wagon.mesh=art.model(wagon.name)
		wagon.get_child(0).mesh=art.model("Axle")
		parent.get_child(i+1).detail_for(art.level)
