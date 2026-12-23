extends RefCounted
# A single set of authored models serves all settlements, regardless of ownership.
# Bodies, flags and rotating axles are independent. The camera never resets a journey.
const Villages=preload("res://valley/villages.gd")
const ORDA=preload("res://valley/art/workshop/ordas.glb")
const TOWNS=preload("res://valley/art/workshop/towns.glb")
const COURT:={6:"Akkala",12:"Taraz",15:"Sygnak",18:"Sauran",21:"Otyrar",24:"Koksu"}
const SWING:=1.28
const ARMS=preload("res://valley/art/workshop/arms.glb")
const WHEELS=preload("res://valley/art/workshop/wagons.glb")
const FARMS=preload("res://valley/art/workshop/villages.glb")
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
	Vector4(5.88,1.85,.54,.31),Vector4(6.92,2.31,.33,.51),Vector4(7.827,1.96,.41,.25),
	Vector4(5.68,2.68,.25,.39),Vector4(7.86,2.86,.52,.36),Vector4(6.53,3.07,.31,.47),
	Vector4(5.88,3.89,.48,.37),Vector4(7.16,3.92,.30,.52),Vector4(7.91,4.23,.35,.31),
	Vector4(6.45,4.59,.28,.25)]
var duel_sky: Sky
var duel_hills: PlaneMesh
var fabric:=ShaderMaterial.new()
var livestock: ShaderMaterial
var cold: ShaderMaterial
var turntables: Dictionary[MeshInstance3D,MeshInstance3D]={}
var smoke_sources: Dictionary[MeshInstance3D,MeshInstance3D]={}
var kilns: Dictionary[int,MeshInstance3D]={}
var library: Dictionary[String,ArrayMesh]={}
var level:=1
var towns: Dictionary[int,MeshInstance3D]={}
var palaces: Dictionary[int,MeshInstance3D]={}
var gates: Dictionary[int,Array]={}
var annexes: Array[MeshInstance3D]=[]
var last_tier:=-1
var ears:=ShaderMaterial.new()
var steam:=ShaderMaterial.new()
var hearth:=ShaderMaterial.new()
var fields: Array[MeshInstance3D]=[]
var workshops: Array[MeshInstance3D]=[]
var planks: Array[MeshInstance3D]=[]
var wisps: Array[MeshInstance3D]=[]
var crops: Array[MeshInstance3D]=[]
var crop_phase:=-1
var growth:=.61
var ripe:=.0

func _init() -> void:
	fabric.shader=COAT
	fabric.set_shader_parameter("pigment",preload("res://valley/art/workshop/pigment.png"))
	fabric.set_shader_parameter("weave",preload("res://valley/art/workshop/normal.png"))
	fabric.set_shader_parameter("orm",preload("res://valley/art/workshop/orm.png"))
	cold=fabric.duplicate()
	cold.set_shader_parameter("firing",false)
	livestock=fabric.duplicate()
	livestock.set_shader_parameter("sheltered",true)
	register(ORDA)
	register(TOWNS)
	register(FARMS)
	register(WHEELS)
	register(ARMS)
	ears.shader=preload("res://valley/crops.gdshader")
	steam.shader=preload("res://valley/smoke.gdshader")
	hearth.shader=steam.shader
	hearth.set_shader_parameter("opacity",.239)
	var enclosure: Array[Vector4]=[Vector4(0.,0.,8.94,6.52)]
	for x in [-7.95,7.95]:
		for z in [-5.59,0.,5.59]:
			enclosure.append(Vector4(x,z,1.07,1.07))
	for i in range(-7,8):
		for z in [-5.59,5.59]:
			enclosure.append(Vector4(i,z,1.55,.68))
	var fewer:=GROUND.slice(0,10)
	fewer.remove_at(3)
	fewer.remove_at(1)
	for lod: String in LEVELS:
		library["Royal"+lod].set_meta("footprints",GROUND.slice(0,10))
		library["ClanCart"+lod].set_meta("footprints",[Vector4(.0,.0,1.124,.843),Vector4(2.47,.0,.775,.447)])
		library["Clan"+lod].set_meta("footprints",fewer)
		library["Pottery"+lod].set_meta("footprints",[Vector4(-3.226,.009,1.181,1.043),
			Vector4(-.466,1.289,1.312,1.226),Vector4(3.039,1.384,1.533,1.376),
			Vector4(-2.862,-2.557,1.811,1.37),Vector4(.129,-2.806,1.48,1.261),
			Vector4(2.847,-2.096,1.631,1.64),Vector4(-3.44,3.22,1.256,.56),Vector4(-1.531,3.367,.736,.451)])
		library["Farm"+lod].set_meta("footprints",[Vector4(-2.923,-2.579,1.712,1.425),
			Vector4(-.158,-2.726,1.51,1.221),Vector4(2.446,-2.341,1.527,1.47),
			Vector4(4.288,-1.507,.84,.84),Vector4(-5.205,-1.76,1.144,1.44)])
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
	for bridge: MeshInstance3D in planks: bridge.mesh=model("Bridge")
	for farm: MeshInstance3D in fields: farm.mesh=model("Farm")
	for kiln: MeshInstance3D in workshops:
		kiln.mesh=model("Pottery")
		turntables[kiln].mesh=model("Wheel")
		turntables[kiln].visible=level!=2
	for corn: MeshInstance3D in crops: corn.mesh=model("Wheat")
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

func guard(dt: float,realm: RefCounted,war: bool,m: RefCounted=null) -> void:
	if realm.level!=last_tier:
		last_tier=realm.level
		for i in annexes.size():
			annexes[i].visible=last_tier>=i+5
	for id: int in kilns:
		var lit:=not Villages.closed(realm,id+Villages.CRAFT,m)
		var finish:=fabric if lit else cold
		if kilns[id].material_override!=finish: kilns[id].material_override=finish
	for id: int in gates:
		var closed: bool=war or realm.under_attack
		if id!=6: closed=realm.lands.seats.has(id) and realm.lands.seats[id].war
		closed=closed or realm.lands.holds.has(id)
		var left: MeshInstance3D=gates[id][0]
		var angle:=move_toward(left.rotation.y,0. if closed else SWING,dt*2.75)
		if is_equal_approx(angle,left.rotation.y): continue
		left.rotation.y=angle
		gates[id][1].rotation.y=-angle

func smoke(parent: Node3D,base: Vector3,scale: float,fire:=false) -> void:
	var veil:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(1.713,2.82)
	plane.orientation=PlaneMesh.FACE_Z
	plane.subdivide_depth=15
	veil.mesh=plane
	veil.position=base
	veil.scale=Vector3.ONE*scale
	veil.material_override=hearth if fire else steam
	veil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	veil.custom_aabb=AABB(Vector3(-1.,0.,-1.),Vector3(3.62,3.,2.97))
	parent.add_child(veil)
	wisps.append(veil)
	if not fire: smoke_sources[veil]=parent

func village(node: MeshInstance3D,farm: bool,seat: int) -> void:
	node.mesh=model("Farm" if farm else "Pottery")
	node.material_override=fabric
	if farm:
		fields.append(node)
		var crop:=part(node,"Wheat")
		crop.material_override=ears
		crops.append(crop)
	else:
		workshops.append(node)
		kilns[seat]=node
		var wheel:=part(node,"Wheel",true)
		wheel.position=Vector3(-1.249,0.,3.4)
		turntables[node]=wheel
		smoke(node,Vector3(-3.226,2.632,.009),1.)
		smoke(node,Vector3(-.466,2.997,1.289),1.18)

func weather(dt: float,season: int,frost: float,atlas: float,zoom: float) -> void:
	var phase:=season%4
	var height: float=[.59,1.12,.283,.153][phase]
	var gold: float=[.04,.94,1.,.76][phase]
	if crop_phase<0 or dt<0.:
		growth=height
		ripe=gold
	else:
		growth=move_toward(growth,height,dt*1.981)
		ripe=move_toward(ripe,gold,dt*1.951)
	crop_phase=phase
	ears.set_shader_parameter("growth",growth*(1.-frost*.75))
	ears.set_shader_parameter("ripeness",ripe)
	ears.set_shader_parameter("atlas",atlas)
	ears.set_shader_parameter("frost",frost)
	var fade:=1.-smoothstep(32.,68.,zoom)
	steam.set_shader_parameter("visibility",fade)
	hearth.set_shader_parameter("visibility",fade*lerpf(.74,1.68,frost))
	for veil: MeshInstance3D in wisps:
		veil.visible=fade>0. and (not smoke_sources.has(veil) or smoke_sources[veil].material_override!=cold)
