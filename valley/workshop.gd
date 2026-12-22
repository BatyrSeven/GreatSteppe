extends RefCounted
# A single set of authored models serves all settlements, regardless of ownership.
# Bodies, flags and rotating axles are independent. The camera never resets a journey.
const ORDA=preload("res://valley/art/workshop/ordas.glb")
const TOWNS=preload("res://valley/art/workshop/towns.glb")
const COURT:={6:"Akkala",12:"Taraz",15:"Sygnak",18:"Sauran",21:"Otyrar",24:"Koksu"}
const SWING:=1.28
const COAT=preload("res://valley/workshop.gdshader")
const FLAGS_AT:=Vector3(-2.15,0.,-1.35)
const SIZE:=1.39
const LEVELS:=["Near","Village","Far"]
const GROUND: Array[Vector4]=[
	Vector4(0.,-.36,2.23,2.23),Vector4(-5.83,.02,1.26,1.26),
	Vector4(-4.34,-2.78,1.14,1.14),Vector4(-.54,-3.731,1.1,1.1),
	Vector4(3.03,-2.74,1.22,1.22),Vector4(5.89,-.273,1.26,1.26),
	Vector4(3.42,2.34,1.12,1.12),Vector4(-5.43,2.89,1.12,1.12),
	Vector4(-2.33,1.69,.72,.42),Vector4(-4.11,1.41,.77,.52),
	Vector4(5.88,1.85,.54,.31),Vector4(6.92,2.31,.33,.51),Vector4(7.96,1.98,.41,.25),
	Vector4(5.68,2.68,.25,.39),Vector4(7.86,2.86,.52,.36),Vector4(6.53,3.07,.31,.47),
	Vector4(5.88,3.89,.48,.37),Vector4(7.16,3.92,.30,.52),Vector4(7.91,4.23,.35,.31),
	Vector4(6.45,4.59,.28,.25)]
var fabric:=ShaderMaterial.new()
var livestock: ShaderMaterial
var library: Dictionary[String,ArrayMesh]={}
var level:=1
var towns: Dictionary[int,MeshInstance3D]={}
var palaces: Dictionary[int,MeshInstance3D]={}
var gates: Dictionary[int,Array]={}
var annexes: Array[MeshInstance3D]=[]
var last_tier:=-1

func _init() -> void:
	fabric.shader=COAT
	fabric.set_shader_parameter("pigment",preload("res://valley/art/workshop/pigment.png"))
	fabric.set_shader_parameter("weave",preload("res://valley/art/workshop/normal.png"))
	fabric.set_shader_parameter("orm",preload("res://valley/art/workshop/orm.png"))
	livestock=fabric.duplicate()
	livestock.set_shader_parameter("sheltered",true)
	register(ORDA)
	register(TOWNS)
	var enclosure: Array[Vector4]=[Vector4(0.,0.,8.94,6.52)]
	for x in [-7.95,7.95]:
		for z in [-5.59,0.,5.59]:
			enclosure.append(Vector4(x,z,1.07,1.07))
	for i in range(-7,8):
		for z in [-5.59,5.59]:
			enclosure.append(Vector4(i,z,1.55,.68))
	var fewer:=GROUND.duplicate()
	fewer.remove_at(3)
	fewer.remove_at(1)
	for lod: String in LEVELS:
		library["Royal"+lod].set_meta("footprints",GROUND)
		library["Clan"+lod].set_meta("footprints",fewer)
		library["ShuWall"+lod].set_meta("footprints",enclosure)

func register(source: PackedScene) -> void:
	var scene:=source.instantiate()
	for part: MeshInstance3D in scene.get_children():
		library[part.name]=part.mesh
	scene.free()

func model(key: String) -> ArrayMesh:
	return library[key+LEVELS[level]]

func part(parent: Node3D,key: String,animal:=false) -> MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.name=key
	node.mesh=model(key)
	node.material_override=livestock if animal else fabric
	parent.add_child(node)
	return node

func choose(pixels: float) -> bool:
	# Separate entry and exit thresholds prevent successive wheel ticks from thrashing.
	var next:=level
	if pixels>=28.: next=0
	elif pixels<=6.2: next=2
	elif pixels>7.5 and pixels<24.: next=1
	elif pixels>=24. and level==2: next=1
	elif pixels<=7.5 and level==0: next=1
	if next==level: return false
	level=next
	for id: int in towns:
		towns[id].mesh=model("ShuWall" if id==6 else "TradeWall")
		palaces[id].mesh=model(COURT[id])
		for panel: MeshInstance3D in gates[id]:
			panel.mesh=model(panel.name)
	return true

func city(node: MeshInstance3D,id: int) -> void:
	towns[id]=node
	node.mesh=model("ShuWall" if id==6 else "TradeWall")
	node.material_override=fabric
	palaces[id]=part(node,COURT[id])
	if id==6:
		for i in range(5,11):
			var annex:=MeshInstance3D.new()
			annex.name="Annex"+str(i)
			annex.mesh=library[annex.name]
			annex.material_override=fabric
			annex.hide()
			node.add_child(annex)
			annexes.append(annex)
	gates[id]=[]
	var x:=-4. if id==6 else 0.
	for side in [-1.,1.]:
		var panel:=part(node,"GateLeft" if side<0. else "GateRight")
		panel.position=Vector3(x+side*.834,.049,5.59)
		panel.rotation.y=-side*SWING
		gates[id].append(panel)

func guard(dt: float,realm: RefCounted,war: bool) -> void:
	if realm.level!=last_tier:
		last_tier=realm.level
		for i in annexes.size():
			annexes[i].visible=last_tier>=i+5
	for id: int in gates:
		var closed: bool=war or realm.under_attack
		if id!=6: closed=realm.lands.seats.has(id) and realm.lands.seats[id].war
		closed=closed or realm.lands.holds.has(id)
		var left: MeshInstance3D=gates[id][0]
		var angle:=move_toward(left.rotation.y,0. if closed else SWING,dt*2.75)
		if is_equal_approx(angle,left.rotation.y): continue
		left.rotation.y=angle
		gates[id][1].rotation.y=-angle
