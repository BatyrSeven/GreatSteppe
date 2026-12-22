extends Node3D
const Wagon=preload("res://valley/wagon.gd")
var teams: Dictionary={}
var terrain: RefCounted
const Caravan=preload("res://valley/caravan.gd")
const World=preload("res://valley/geography.gd")
var outposts: Dictionary={}
var standards: Dictionary={}
var travel_wheels: Dictionary={}
var ink_key: Array=[]
var last_atlas:=-1.
const FIRST:=6
const CARAVAN:=11
var caravan:=Caravan.new()
const Workshop=preload("res://valley/workshop.gd")
var art:=Workshop.new()
const Flock=preload("res://valley/flock.gd")
var life:=preload("res://valley/bazaar.gd").new()
var flocks: Dictionary[int,Flock]={}
var stall: MeshInstance3D
var fold: MeshInstance3D
var models: Array[MeshInstance3D]=[]
var specs: Array
var camp_key: Array=[]
var clan_tents: ArrayMesh
var clan_cart: ArrayMesh
var wheels:=MeshInstance3D.new()
const Homes=preload("res://valley/households.gd")

func build(field: RefCounted,scenery: RefCounted) -> void:
	terrain=field
	specs=field.sites
	art.steam.set_shader_parameter("eddies",field.detail)
	art.hearth.set_shader_parameter("eddies",field.detail)
	for s: Dictionary in specs:
		var node:=MeshInstance3D.new()
		match s.id:
			"city": art.city(node,6)
			"grain","craft": art.village(node,s.id=="grain",6)
			"horde","tribe":
				var k:=1. if s.id=="horde" else .66
				node.mesh=art.model("Royal" if s.id=="horde" else "Clan")
				gather(node,9 if s.id=="horde" else 10)
				if s.id=="horde":
					art.smoke(node,Vector3(0.,2.54,-.36),1.223,true)
					stall=art.part(node,"Stall")
					fold=art.part(node,"Fold")
					stall.hide()
					fold.hide()
				if s.id=="tribe":
					clan_tents=node.mesh
					clan_cart=art.model("ClanCart")
					wheels.mesh=art.model("Axle")
					wheels.material_override=art.fabric
					wheels.position.y=Wagon.RADIUS
					wheels.hide()
					node.add_child(wheels)
				node.scale=Vector3.ONE*k
				standards[10 if s.id=="tribe" else 9]=scenery.pennant(node,Workshop.FLAGS_AT,Workshop.SIZE,s.id=="tribe")
			"silk":
				node.free()
				caravan.create(self,field,art.livestock)
				continue
		node.scale*=float(s.scale)
		node.name=s.id
		node.position=Vector3(s.x,s.y,s.z)
		node.material_override=art.fabric
		models.append(node)
		add_child(node)

	World.build_sites(specs)
	for id: int in World.info:
		var data: Dictionary=specs[id-FIRST]
		var base: MeshInstance3D=models[{"city":0,"grain":1,"craft":2,"tribe":4}[data.id]]
		var node:=MeshInstance3D.new()
		node.name=World.info[id].title
		node.mesh=base.mesh
		node.position=Vector3(data.x,data.y,data.z)
		node.scale=Vector3.ONE*float(data.scale)*(.66 if id in World.KIN else 1.)
		node.material_override=base.material_override
		if id in World.CAPITALS: art.city(node,id)
		elif data.id in ["grain","craft"]: art.village(node,data.id=="grain",id-(1 if data.id=="grain" else 2))
		if id in World.KIN:
			gather(node,id)
			standards[id]=scenery.pennant(node,Workshop.FLAGS_AT,Workshop.SIZE,true,World.KIN.find(id)+1)
			var axle:=MeshInstance3D.new()
			axle.mesh=wheels.mesh
			axle.material_override=art.fabric
			axle.position.y=Wagon.RADIUS
			axle.visible=false
			node.add_child(axle)
			travel_wheels[id]=axle
		outposts[id]=node
		add_child(node)
	var boundaries:=PackedVector4Array()
	var colors:=PackedVector4Array()
	for id: int in World.CAPITALS:
		var p:=World.point(id)
		var ink:=World.color(id)
		boundaries.append(Vector4(p.x,p.y,29.,25.))
		colors.append(Vector4(ink.r,ink.g,ink.b,0.))
	field.land.set_shader_parameter("districts",boundaries)
	field.land.set_shader_parameter("allegiances",colors)
	occlusion(field.land)
	life.setup(self)

func gather(parent: MeshInstance3D,id: int) -> void:
	var sheep:=Flock.new()
	parent.add_child(sheep)
	flocks[id]=sheep
	sheep.dress(art,id)

func palette(atlas: float) -> void:
	if is_equal_approx(atlas,last_atlas): return
	last_atlas=atlas
	caravan.palette(atlas)
	for sheep: Flock in flocks.values(): sheep.wool.set_shader_parameter("atlas",atlas)

func detail_for(pixels: float) -> void:
	if not art.choose(pixels): return
	caravan.detail_for(art.level)
	models[3].mesh=art.model("Royal")
	clan_tents=art.model("Clan")
	for sheep: Flock in flocks.values(): sheep.detail_for(art.level)
	for child: MeshInstance3D in [stall,fold]:
		child.mesh=art.model(child.name)
	clan_cart=art.model("ClanCart")
	wheels.mesh=art.model("Axle")
	models[4].mesh=clan_cart if wheels.visible else clan_tents
	for id: int in World.KIN:
		travel_wheels[id].mesh=wheels.mesh
		outposts[id].mesh=clan_cart if travel_wheels[id].visible else clan_tents
	for camel: Node3D in teams.values(): camel.detail_for(art.level)

func occlusion(material: ShaderMaterial,cart_moving:=false) -> void:
	# Soft contact under painted miniatures. Coordinates are local to the central valley.
	var width:=1536
	var data:=PackedByteArray()
	data.resize(width*width)
	for model in models:
		if not model.visible or (cart_moving and model==models[4]): continue
		var feet: Array=model.mesh.get_meta("footprints")
		if model==models[3] or model==models[4]:
			var sheep:=flocks[9 if model==models[3] else 10]
			if sheep.visible: feet=feet+sheep.local_ink
		for foot: Vector4 in feet:
			var r:=Vector2(foot.z,foot.w)*model.scale.x*12.
			var pos:=model.position+Vector3(foot.x,0,foot.y)*model.scale.x
			var c:=(Vector2(pos.x,pos.z)+Vector2(64,64))*12.
			for y in range(floori(c.y-r.y*1.65),ceili(c.y+r.y*1.65)):
				if y<0 or y>=width: continue
				for x in range(floori(c.x-r.x*1.65),ceili(c.x+r.x*1.65)):
					if x<0 or x>=width: continue
					var d:=((Vector2(x,y)-c)/r).length()
					var i:=y*width+x
					data[i]=maxi(data[i],roundi(255.*(1.-smoothstep(.61,1.22,d))))
	var tex:=Image.create_from_data(width,width,false,Image.FORMAT_R8,data)
	tex.generate_mipmaps()
	material.set_shader_parameter("contact",ImageTexture.create_from_image(tex))

func center(index: int) -> Vector3:
	if index==CARAVAN: return caravan.center()
	var s: Dictionary=specs[index-FIRST]
	return Vector3(s.x,s.y+s.top*.38,s.z)

func pick(cam: Camera3D,point: Vector2) -> int:
	var origin:=cam.project_ray_origin(point)
	var dir:=cam.project_ray_normal(point)
	if caravan.pick(origin,dir): return CARAVAN
	var nearest:=INF
	var hit:=-1
	for id in range(FIRST,World.SPAN):
		if id==CARAVAN: continue
		var node: MeshInstance3D=models[id-FIRST] if id<CARAVAN else outposts[id]
		if not node.visible: continue
		var inverse:=node.transform.affine_inverse()
		var bounds:=node.get_aabb()
		if id in teams and teams[id].visible:
			bounds=bounds.merge(inverse*teams[id].transform*AABB(Vector3(-1.1,-.055,-.48),Vector3(2.625,2.381,.96)))
		if art.palaces.has(id): bounds=bounds.merge(art.palaces[id].get_aabb())
		if flocks.has(id) and flocks[id].visible: bounds=bounds.merge(flocks[id].bounds)
		if id==Homes.CAMP:
			for part: MeshInstance3D in [stall,fold]:
				if part.visible: bounds=bounds.merge(part.get_aabb())
		var local: Variant=bounds.intersects_ray(inverse*origin,inverse.basis*dir)
		if local==null: continue
		var dist:=origin.distance_to(node.transform*local)
		if dist<nearest:
			hit=id
			nearest=dist
	return hit

func standard_at(id: int,moving: bool) -> void:
	flocks[id].pack(moving)
	var flag: MeshInstance3D=standards[id]
	var model: MeshInstance3D=models[4] if id==10 else outposts[id]
	model.material_override=art.fabric
	if moving and not teams.has(id):
		teams[id]=Wagon.puller(self,terrain,art,id)
	if teams.has(id):
		teams[id].visible=moving
		if not moving: teams[id].rest()
	# The cloth scales with its carrier, but mast height is in local model units.
	flag.scale=Vector3.ONE*(.66 if moving else 1.)
	var base:=Wagon.POST if moving else Workshop.FLAGS_AT
	flag.position=base+Vector3.UP*(2.78 if moving else 4.93)+flag.basis.x*(.905*Workshop.SIZE)

func update_regions(r: Homes,field: RefCounted) -> void:
	var key: Array=[]
	for id: int in World.KIN:
		var pos:=r.lands.center(id)
		var tents: MeshInstance3D=outposts[id]
		var data: Dictionary=specs[id-FIRST]
		tents.position=Vector3(pos.x,World.info[id].h,pos.y)
		tents.mesh=clan_tents
		tents.rotation=Vector3.ZERO
		tents.scale=Vector3.ONE*.561
		travel_wheels[id].visible=false
		standard_at(id,false)
		data.top=3.655
		data.x=pos.x
		data.y=tents.position.y
		data.z=pos.y
		data.title="Род "+World.info[id].title
		data.approach=[pos.x,pos.y+6]
	var colors:=PackedVector4Array()
	for id: int in World.CAPITALS:
		var seat: Dictionary=r.lands.seats[id]
		var hue:=Color("28847c") if seat.attached else (Color("b72e1c") if seat.war else World.color(id))
		var ink:=Vector4(hue.r,hue.g,hue.b,1. if seat.occupied else 0.)
		colors.append(ink)
		key.append(ink)
	if ink_key!=key:
		field.land.set_shader_parameter("allegiances",colors)
		ink_key=key

func update_camp(r: Homes,field: RefCounted,scenery: RefCounted,cart_moving:=false) -> void:
	for id: int in flocks:
		flocks[id].populate(r.livestock.get(id,0))
	flocks[9].pack(r.packed or r.lost_camp)
	if r.lands.seats: update_regions(r,field)
	var key:=[flocks[9].head_count,flocks[10].head_count,r.camp,r.packed,r.lost_camp,2 in r.buildings,3 in r.buildings,r.clan.p,r.clan.zone,cart_moving]
	if camp_key==key: return
	var node:=models[3]
	var s: Dictionary=specs[3]
	var start:=r.camp.distance_to(Homes.START)<.01
	var k:=.85 if start else .61
	var ground: float=1.85 if start else field.altitude(r.camp.x,r.camp.y)
	var standing:=not r.packed and not r.lost_camp
	camp_key=key
	stall.visible=2 in r.buildings
	fold.visible=3 in r.buildings
	node.visible=standing
	node.position=Vector3(r.camp.x,ground,r.camp.y)
	node.scale=Vector3.ONE*k
	s.x=r.camp.x
	s.y=ground
	s.z=r.camp.y
	s.top=5.9*k
	var flat:=Vector4(s.x,s.z,ground,1. if standing and not start else 0.)
	var c:=r.clan
	var home:=c.zone==Homes.Clan.FOOTHILLS
	var moving:=c.zone<0 or cart_moving
	var other:=models[4]
	other.mesh=clan_cart if moving else clan_tents
	wheels.visible=moving
	standard_at(10,moving)
	other.scale=Vector3.ONE*(1. if moving else (.561 if home else .406))
	var altitude: float=2.85 if home else field.altitude(c.p.x,c.p.y)
	other.rotation=Vector3.ZERO
	other.position=Vector3(c.p.x,altitude,c.p.y)
	if moving:
		Wagon.position(field,other,wheels,teams[10],c.p,0.,0.,false)
	var data: Dictionary=specs[4]
	data.title="Обоз Бозтау" if moving else c.TITLE
	data.x=c.p.x
	data.y=other.position.y
	data.z=c.p.y
	data.top=4. if moving else (3.655 if home else 2.65)
	data.approach=[c.gate.x,c.gate.y]
	var second:=Vector4(c.p.x,c.p.y,altitude,0. if home or moving else 1.)
	for mat: ShaderMaterial in [field.land,scenery.shader,scenery.stone]:
		mat.set_shader_parameter("encampment",flat)
		mat.set_shader_parameter("clan_camp",second)
	occlusion(field.land,cart_moving)
