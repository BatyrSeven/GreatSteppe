extends Node3D
signal joined
const Nomads=preload("res://valley/nomads.gd")
const Company=preload("res://valley/company.gd")
const March=preload("res://valley/march.gd")
const Surface=preload("res://valley/surface.gd")
var ground: Surface
var sim: March
var models: Array[ArrayMesh]=[]
var material: ShaderMaterial
var columns: Dictionary={}
var facing: Dictionary={}
var active:=-1
var waiting: Dictionary={}
var delivery:=-1
var progress:=0.
var distance:=0.
var route:=PackedVector2Array()
var wood:=StandardMaterial3D.new()
var hide_mat:=StandardMaterial3D.new()
var leg_mesh:=BoxMesh.new()
var reach: ImageTexture

func setup(map: Surface, march: March, clay: ShaderMaterial) -> void:
	ground=map
	sim=march
	material=clay.duplicate() as ShaderMaterial
	material.set_shader_parameter("livestock",true)
	for i in 3: models.append(Company.new().figure(true,false,i))
	models.append(Company.new().figure(false,true,0))
	models.append(Nomads.new().cart(true))
	models.append(Nomads.new().camel(0))
	models.append(Nomads.new().cart(false))
	models.append(Nomads.new().camel(3))
	models.append(Nomads.new().axle())
	models.append(Company.new().figure(false,false,0))
	wood.albedo_color=Color("5a3720")
	hide_mat.albedo_color=Color("633a29")
	leg_mesh.material=hide_mat
	refresh()

static func group_size(u: Dictionary) -> int:
	if u.id==0: return 4
	if not u.horse: return 6
	return 5 if u.get("foot",0)>0 else 3

static func banner_id(u: Dictionary) -> int:
	if u.id==0 or u.get("rows",[]).is_empty(): return 0
	if u.foreign: return u.get("source",0)
	var site: int=u.rows[0].get("clan",-1)
	if site!=10 and site not in March.World.KIN: return 0
	for row: Dictionary in u.rows:
		if row.get("clan",-1)!=site: return 0
	return site

func make(u: Dictionary) -> Node3D:
	var group:=Node3D.new()
	group.name="Company%d"%u.id
	var count:=group_size(u)
	for i in count:
		var mounted:=count==3 or (count==5 and i<2)
		var figure:=MeshInstance3D.new()
		figure.mesh=models[4+i if u.id==0 else (i if mounted else (3 if u.foreign else 9))]
		figure.material_override=material
		group.add_child(figure)
		if u.id==0 and i%2==0:
			var wheels:=MeshInstance3D.new()
			wheels.mesh=models[8]
			wheels.material_override=material
			wheels.position.y=.57
			figure.add_child(wheels)
		elif mounted or u.id==0:
			var parts:=MultiMesh.new()
			parts.mesh=leg_mesh
			parts.transform_format=MultiMesh.TRANSFORM_3D
			parts.instance_count=12
			var limbs:=MultiMeshInstance3D.new()
			limbs.multimesh=parts
			figure.add_child(limbs)
	var standard:=Node3D.new()
	group.add_child(standard)
	var pole:=MeshInstance3D.new()
	var mast:=CylinderMesh.new()
	mast.top_radius=.045
	mast.bottom_radius=.061
	mast.height=3.34
	pole.mesh=mast
	pole.position.y=2.49
	pole.material_override=wood
	standard.add_child(pole)
	var cloth:=MeshInstance3D.new()
	var fabric:=PlaneMesh.new()
	fabric.orientation=PlaneMesh.FACE_Z
	fabric.size=Vector2(2.03,1.093)
	fabric.subdivide_width=20
	fabric.subdivide_depth=6
	cloth.mesh=fabric
	var silk:=ShaderMaterial.new()
	silk.shader=preload("res://valley/silk.gdshader")
	silk.set_shader_parameter("ochre",u.foreign)
	silk.set_shader_parameter("boztau",banner_id(u)==10)
	silk.set_shader_parameter("crest",March.World.KIN.find(banner_id(u))+1)
	group.set_meta("standard",[u.foreign,banner_id(u)])
	silk.set_shader_parameter("phase",float(u.id))
	cloth.material_override=silk
	cloth.position=Vector3(1.013,3.52,0)
	standard.add_child(cloth)
	add_child(group)
	columns[u.id]=group
	facing[u.id]=PI if u.foreign else 0.
	return group

static func bone(m: MultiMesh,id: int,a: Vector3,b: Vector3,d: float) -> void:
	var basis:=Basis.looking_at(b-a,Vector3.BACK)
	m.set_instance_transform(id,Transform3D(basis*Basis.from_scale(Vector3(d,d,a.distance_to(b))),a.lerp(b,.5)))

func legs(figure: MeshInstance3D,phase: float,pace: float,rise: float) -> void:
	var limbs: MultiMeshInstance3D=figure.get_child(0)
	for i in 4:
		var x:=1. if i<2 else -1.
		var s:=1. if i%2 else -1.
		var beat:=phase+(PI if x*s<0 else 0.)
		var start:=Vector3(.51*x,.89,s*.178)
		var foot:=Vector3(.53*x+.343*cos(beat)*pace,.059+.244*maxf(0,sin(beat))*pace-rise,s*.178)
		var knee:=start.lerp(foot,.51)+Vector3.RIGHT*x*(.081+.094*pace*maxf(0,sin(beat)))
		bone(limbs.multimesh,3*i,start,knee,.134)
		bone(limbs.multimesh,3*i+1,knee,foot,.086)
		bone(limbs.multimesh,3*i+2,foot-Vector3.RIGHT*.068,foot+Vector3.RIGHT*.109,.127)

func surface(p: Vector2) -> Vector3:
	var v:=ground.point(p.x,p.y)
	var deck:=Surface.Routes.World.deck(p)
	if absf(deck.x)<4.65 and absf(deck.y)<1.14:
		v.y=maxf(v.y,1.256-.031*deck.x*deck.x)
	return v

func pose(id: int,p: Vector2,angle: float,moving:=false) -> void:
	var group: Node3D=columns[id]
	group.position=surface(p)
	facing[id]=angle
	var count:=group.get_child_count()-1
	var turn:=Basis(Vector3.UP,angle)
	var narrow:=Surface.Routes.World.deck(p)!=Vector2.INF
	for i in count:
		var figure: MeshInstance3D=group.get_child(i)
		var offset:=Vector3.ZERO
		if id==0:
			offset.x=[0.,2.32,-4.92,-2.6][i]
			if i%2==0: figure.get_child(0).rotation.z=-progress/.525
		elif count==5:
			offset=Vector3(.42,0.,i-.5) if i<2 else Vector3(-1.1,0,(i-3)*.72)
			if narrow: offset=Vector3(-i*1.32,0,0)
		elif count==3:
			if i>0: offset=Vector3(-1.02,0,1.03 if i==1 else -1.03)
			if narrow: offset=Vector3(-i*1.81,0,0)
		else:
			offset=Vector3((i%2)*.79,0,(i%3-1)*.68)
		var pos:=turn*offset
		var actual:=surface(p+Vector2(pos.x,pos.z))
		var phase:=progress*TAU/2.05+i*.41
		var rise:=.052*absf(sin(phase)) if moving else 0.
		figure.transform=Transform3D(turn,actual-group.position+Vector3.UP*rise)
		if count==3 or (count==5 and i<2) or (id==0 and i%2==1): legs(figure,phase,float(moving),rise)
	group.get_child(count).position=turn*Vector3(.27,0,-.21)

func refresh() -> void:
	for id: int in columns.keys():
		if id not in sim.forces and id!=active and not waiting.has(id):
			columns[id].queue_free()
			columns.erase(id)
			facing.erase(id)
	for u: Dictionary in sim.forces.values():
		if u.id in columns and (group_size(u)+1!=columns[u.id].get_child_count() or columns[u.id].get_meta("standard")!=[u.foreign,banner_id(u)]):
			columns[u.id].queue_free()
			columns.erase(u.id)
		if u.id not in columns: make(u)
		if active!=u.id and not waiting.has(u.id): pose(u.id,u.p,facing[u.id])
	var enabled:=sim.own() and active<0 and not sim.encounter
	ground.land.set_shader_parameter("show_march",enabled)
	if enabled and sim.selected==0:
		var pos: Vector2=sim.realm.camp
		ground.land.set_shader_parameter("convoy_frame",Vector4(pos.x,pos.y,cos(facing[0]),-sin(facing[0])))
	ground.land.set_shader_parameter("closed",enabled and not sim.nav.allowed)
	if enabled:
		var n:=sim.nav.N
		var img:=Image.create_from_data(n,n,false,Image.FORMAT_R8,sim.nav.reachable)
		if not reach: reach=ImageTexture.create_from_image(img)
		else: reach.update(img)
		ground.land.set_shader_parameter("reachable",reach)

func play_orders(orders: Array) -> void:
	for order: Dictionary in orders:
		if order.path.size()<2: continue
		if not columns.has(order.actor):
			# A detachment can return to reserve or lose its first encounter
			# before it ever receives a field model.
			make(sim.forces.get(order.actor,{"id":order.actor,"horse":int(order.mounted),"foreign":order.get("foreign",false),"rows":order.get("departing",[])}))
			pose(order.actor,order.path[0],0.)
		waiting[order.actor]=order.path
	advance_order()

func advance_order() -> void:
	if waiting.is_empty():
		finish()
		return
	active=waiting.keys()[0]
	route=waiting[active]
	waiting.erase(active)
	distance=0.
	progress=0.
	for i in range(1,route.size()): distance+=route[i-1].distance_to(route[i])
	refresh()

func finish() -> void:
	if not sim.meetings.is_empty(): return
	waiting.clear()
	active=-1
	delivery=-1
	refresh()

func tick(dt: float) -> void:
	if active<0: return
	progress+=dt*(distance/2.1 if active==delivery else clampf(distance/1.35,9.,24.) if active==0 else clampf(distance/.96,14.,65.))
	if progress>=distance:
		var merged:=false
		if sim.meetings.has(active):
			pose(active,route[-1],facing[active])
			merged=sim.arrive(active,route[-1])
		advance_order()
		if merged: joined.emit()
		return
	var rest:=progress
	for i in range(1,route.size()):
		var seg:=route[i]-route[i-1]
		var length:=seg.length()
		if rest<length:
			var goal:=atan2(-seg.y,seg.x)
			var angle:=lerp_angle(float(facing[active]),goal,1.-exp(-dt*20.))
			pose(active,route[i-1]+seg*rest/length,angle,true)
			return
		rest-=length
