extends Node3D
signal joined
const Wagon=preload("res://valley/wagon.gd")
var art: RefCounted
var level:=-1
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
var path_distances:=PackedFloat32Array()
var parked: Dictionary={}
var wood:=StandardMaterial3D.new()
var hide_mat:=StandardMaterial3D.new()
var leg_mesh:=BoxMesh.new()
var reach: ImageTexture

func setup(map: Surface, march: March, clay: ShaderMaterial,workshop: RefCounted) -> void:
	art=workshop
	ground=map
	sim=march
	material=clay.duplicate() as ShaderMaterial
	material.set_shader_parameter("livestock",true)
	for i in 3: models.append(Company.new().figure(true,false,i))
	models.append(Company.new().figure(false,true,0))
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
	add_child(group)
	if u.id==0: Wagon.pair(group,ground,art)
	else: soldiers(group,u)
	var standard:=Node3D.new()
	group.add_child(standard)
	if u.id!=0:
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
	cloth.position=Vector3(fabric.size.x*.5,3.52,0)
	standard.add_child(cloth)
	columns[u.id]=group
	facing[u.id]=PI if u.foreign else 0.
	return group

func soldiers(group: Node3D,u: Dictionary) -> void:
	var count:=group_size(u)
	for i in count:
		var mounted:=count==3 or (count==5 and i<2)
		var figure:=MeshInstance3D.new()
		figure.mesh=models[i if mounted else (3 if u.foreign else 4)]
		figure.material_override=material
		group.add_child(figure)
		if mounted:
			var parts:=MultiMesh.new()
			parts.mesh=leg_mesh
			parts.transform_format=MultiMesh.TRANSFORM_3D
			parts.instance_count=12
			var limbs:=MultiMeshInstance3D.new()
			limbs.multimesh=parts
			figure.add_child(limbs)

func detail_for() -> void:
	if level==art.level: return
	level=art.level
	if columns.has(0): Wagon.detail_for(columns[0],art)

func sample_route(at: float) -> Vector2:
	if route.size()<2: return Vector2.ZERO
	var last:=clampi(path_distances.bsearch(at),1,route.size()-1)
	var dir:=route[last-1].direction_to(route[last])
	return route[last-1]+dir*(at-path_distances[last-1])

func heading_at(at: float,width:=.916) -> float:
	# Once over a crossing both wheels must remain between the rails.
	var i:=clampi(path_distances.bsearch(at),1,route.size()-1)
	var axis:=route[i]-route[i-1]
	var pt:=sample_route(at)
	if Surface.Routes.World.deck(pt)==Vector2.INF:
		axis=sample_route(at+width)-sample_route(at-width)
	else:
		var entry:=Surface.Routes.World.deck(route[i-1])
		var exit:=Surface.Routes.World.deck(route[i])
		if not entry.is_finite() or not exit.is_finite():
			axis=sample_route(at+width)-sample_route(at-width)
	return atan2(-axis.y,axis.x)

func haul(group: Node3D,p: Vector2,angle: float,moving: bool) -> void:
	var active_path:=moving and active==0 and path_distances.size()>=2
	for i in 2:
		var wagon: MeshInstance3D=group.get_child(i*2)
		var camel: Node3D=group.get_child(i*2+1)
		var back:=Wagon.SPACING*i
		var origin:=p-Vector2.from_angle(-angle)*back
		var bearing:=angle
		if active_path:
			if i>0: origin=sample_route(progress-back)
			bearing=heading_at(progress-back)
		elif not moving and parked.get("goal",Vector2.INF).is_equal_approx(p):
			if i>0: origin=parked.trailer
			bearing=parked.tail if i>0 else parked.nose
		var along:=progress-back if moving else 0.
		Wagon.position(ground,wagon,wagon.get_child(0),camel,origin,bearing,along,moving)
	var royal: MeshInstance3D=group.get_child(0)
	var banner: Node3D=group.get_child(4)
	banner.basis=Basis(Quaternion(Vector3.UP,royal.basis.y.normalized()))
	banner.position=royal.transform*(Wagon.POST+Vector3.UP*2.78)-banner.basis.y*3.52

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
	return ground.support(p)

func pose(id: int,p: Vector2,angle: float,moving:=false) -> void:
	var group: Node3D=columns[id]
	group.position=surface(p)
	facing[id]=angle
	if id==0:
		haul(group,p,angle,moving)
		return
	var count:=group.get_child_count()-1
	var turn:=Basis(Vector3.UP,angle)
	var narrow:=Surface.Routes.World.deck(p)!=Vector2.INF
	for i in count:
		var figure: MeshInstance3D=group.get_child(i)
		var offset:=Vector3.ZERO
		if count==5:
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
		if count==3 or (count==5 and i<2): legs(figure,phase,float(moving),rise)
	group.get_child(count).position=turn*Vector3(.27,0,-.21)

func refresh() -> void:
	for id: int in columns.keys():
		if id not in sim.forces and id!=active and not waiting.has(id):
			if id==0: parked.clear()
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
	path_distances=PackedFloat32Array([0.])
	for i in range(1,route.size()):
		distance+=route[i-1].distance_to(route[i])
		path_distances.append(distance)
	if active==0:
		parked={"goal":route[-1],"trailer":sample_route(distance-Wagon.SPACING),
			"nose":heading_at(distance),"tail":heading_at(distance-Wagon.SPACING)}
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
