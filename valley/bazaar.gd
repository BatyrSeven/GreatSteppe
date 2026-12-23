extends RefCounted
const Villages=preload("res://valley/villages.gd")
const Orbit=preload("res://valley/orbit.gd")
const Resident=preload("res://valley/resident.gd")
const World=preload("res://valley/geography.gd")
const Homes=preload("res://valley/households.gd")
const DYES:=[
	["904235","dc9456","d89867"],["236560","dfa848","d9a171"],
	["895029","f8d08c","b77a50"],["494e6d","d58643","cd8c5d"],
	["8e3736","cda869","b57950"],["aa693f","fcdf9e","df9665"]]
var people: Array[Resident]=[]
var cloth: Array[ShaderMaterial]=[]
var wheels: Dictionary[Resident,MeshInstance3D]={}
var near:=false
var last_ink:=-1.

func at(parent: Node3D,site: int,role: String,job: StringName,color: int,
		a: Vector3,b: Vector3,yaw: float,size: float) -> void:
	var figure:=Resident.new()
	figure.dress(parent,site,role,job,cloth[color%cloth.size()],a,b,yaw,size,people.size()+11)
	people.append(figure)

func setup(map: Node3D) -> void:
	for shade: Array in DYES:
		var mat: ShaderMaterial=map.art.livestock.duplicate()
		for i in 3:
			mat.set_shader_parameter(["coat","facing","complexion"][i],Color(shade[i]))
		cloth.append(mat)
	for seat: int in [6]+World.CAPITALS:
		var town: Node3D=map.art.towns[seat]
		var farm: Node3D=map.models[1] if seat==6 else map.outposts[seat+1]
		var kiln: Node3D=map.models[2] if seat==6 else map.outposts[seat+2]
		var x:=-4. if seat==6 else 0.
		at(town,seat,"Trader",&"Lane",seat+1,Vector3(x-.027,.06,5.981),
			Vector3(x-.027,.06,.697 if seat==6 else 2.071),0.,.721)
		if seat==6:
			at(town,seat,"Baker",&"Bazaar",4,Vector3(-2.841,.047,1.944),Vector3(-2.841,.047,1.944),PI,.581)
		at(farm,seat+1,"Baker",&"Grain",seat+2,Vector3(-5.41,.23,1.823),Vector3(5.52,.23,1.823),0.,.653)
		at(kiln,seat+2,"Potter",&"Wheel",seat+5,Vector3(-1.769,0.,3.4),Vector3(-1.769,0.,3.4),0.,.748)
		wheels[people.back()]=map.art.turntables[kiln]
		at(kiln,seat+2,"Trader",&"Pitcher",seat+4,Vector3(-3.623,0.,4.031),Vector3(-3.623,0.,4.031),1.143,.679)
	for id: int in [9,10]+World.KIN:
		var camp: Node3D=map.models[id-6] if id<12 else map.outposts[id]
		at(camp,id,"Baker",&"Bread",id+1,Vector3(1.094,.001,2.355),Vector3(1.094,.001,4.572),0.,.738)
	at(map.stall,9,"Trader",&"Cloth",3,Vector3(-2.854,0.,4.977),Vector3(-2.854,0.,4.977),1.132,.731)

func at_work(actor: Resident,places: Node3D,r: Homes,frost: float,m: RefCounted=null) -> bool:
	var id:=actor.site
	if actor.job==&"Bread": return not places.flocks[id].transit
	if actor.job==&"Cloth": return places.stall.visible and not r.packed and not r.lost_camp
	if actor.job==&"Lane" and places.art.gates[id][0].rotation.y<1.21: return false
	if actor.job==&"Grain":
		if frost>.45: return false
		id-=1
	elif actor.job in [&"Wheel",&"Pitcher"]: id-=2
	if id!=actor.site: return not Villages.closed(r,actor.site,m)
	if id==6: return not r.under_attack and not r.occupied
	return not r.lands.holds.has(id)

func tick(dt: float,places: Node3D,r: Homes,view: Orbit,atlas: float,frost: float,m: RefCounted=null) -> void:
	var pixels:=float(view.get_window().size.y)/view.size
	if pixels<18. or view.size>68. or atlas>.67:
		if near:
			for figure: Resident in people: figure.hide()
		near=false
		return
	near=true
	if not is_equal_approx(last_ink,atlas):
		last_ink=atlas
		for dye: ShaderMaterial in cloth: dye.set_shader_parameter("atlas",atlas)
	var extent:=view.size*1.64+15.
	for figure: Resident in people:
		var base: Vector3=figure.get_parent_node_3d().global_position
		var close:=view.focus.distance_squared_to(Vector2(base.x,base.z))<extent*extent
		var active:=close and at_work(figure,places,r,frost,m)
		var lod:=int(pixels<44.)
		figure.advance(minf(dt,.13),active,lod)
		if active and figure.job==&"Wheel":
			var wheel:=wheels[figure]
			wheel.rotation.y+=minf(dt,.13)*(4.38+.931*sin(figure.clock*2.192))
