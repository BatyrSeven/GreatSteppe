extends Node3D
signal joined
const Wagon=preload("res://valley/wagon.gd")
var art: RefCounted
var level:=-1
const Soldier=preload("res://valley/soldier.gd")
const March=preload("res://valley/march.gd")
const Surface=preload("res://valley/surface.gd")
var ground: Surface
var sim: March
var fabrics: Dictionary={}
var last_atlas:=0.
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
var decks:=PackedVector2Array()
var elapsed:=0.
var reach: ImageTexture
var footpaths:=PackedByteArray()
var footprints:=PackedInt32Array()
var landings: ImageTexture

func setup(map: Surface, march: March,workshop: RefCounted) -> void:
	art=workshop
	ground=map
	sim=march
	# Build the invariant terrain channels before the first interactive frame.
	show_surface()
	refresh()

func colors(portrait: int,horse: int) -> ShaderMaterial:
	var key:=Vector2i(portrait,horse%Soldier.HIDES.size())
	if not fabrics.has(key):
		fabrics[key]=Soldier.appearance(art.livestock,portrait,horse)
		fabrics[key].set_shader_parameter("atlas",last_atlas)
	return fabrics[key]

func palette(atlas: float) -> void:
	if is_equal_approx(atlas,last_atlas): return
	last_atlas=atlas
	for cloth: ShaderMaterial in fabrics.values(): cloth.set_shader_parameter("atlas",atlas)

func identity(u: Dictionary) -> Array:
	var portrait:=4 if u.foreign else 3
	if u.has("captain") and u.id!=0: portrait=int(sim.leaders.leading(u).portrait)
	return [u.foreign,banner_id(u),portrait]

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
	var standard:=Node3D.new()
	standard.name="Banner"
	group.add_child(standard)
	var marks:=identity(u)
	if u.id==0: Wagon.pair(group,ground,art)
	else: soldiers(group,u,marks[2],standard)
	group.move_child(standard,-1)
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
	group.set_meta("standard",marks)
	silk.set_shader_parameter("phase",float(u.id))
	cloth.material_override=silk
	cloth.position=Vector3(fabric.size.x*.5,3.52 if u.id==0 else (1.852 if u.horse else 2.379),0)
	standard.add_child(cloth)
	columns[u.id]=group
	facing[u.id]=PI if u.foreign else 0.
	return group

func soldiers(group: Node3D,u: Dictionary,portrait: int,standard: Node3D) -> void:
	var count:=group_size(u)
	for i in count:
		var mounted:=count==3 or (count==5 and i<2)
		var figure:=Soldier.new()
		figure.name=("Rider" if mounted else "Guard")+str(i)
		group.add_child(figure)
		var officer:=portrait if i==0 else (4 if u.foreign else 3)
		var steed: int=Soldier.STEEDS[portrait]+i*2 if mounted else 0
		var fabric:=colors(officer,steed)
		var armament: String="Standard" if i==0 else ("Bow" if mounted and i==1 else ("Pike" if i<3 else "Saber"))
		figure.enlist(art,ground,fabric,u.id*7+i,mounted,armament,standard if i==0 else null)

func detail_for() -> void:
	if level==art.level: return
	level=art.level
	for id: int in columns:
		var group: Node3D=columns[id]
		if id==0: Wagon.detail_for(group,art)
		else:
			for i in group.get_child_count()-1: group.get_child(i).detail_for(level)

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
		Wagon.position(ground,wagon,wagon.get_child(0),camel,origin,bearing,along,moving,
			minf(progress,elapsed*3.72)-back if active_path else along)
	var royal: MeshInstance3D=group.get_child(0)
	var banner: Node3D=group.get_child(4)
	banner.basis=Basis(Quaternion(Vector3.UP,royal.basis.y.normalized()))
	banner.position=royal.transform*(Wagon.POST+Vector3.UP*2.78)-banner.basis.y*3.52

func file_distance(count: int,i: int) -> float:
	if count==3: return i*3.025
	if count==5: return i*3.025 if i<2 else 5.31+(i-2)*1.131
	return i*1.068

# A shallow wedge leaves the officer and the two flank riders legible even
# on the low camera preset. Keep every saddle inside the selection ring.
const CAVALRY:=[Vector2(1.03,.0),Vector2(-1.17,1.765),Vector2(-1.413,-1.607)]
const ESCORT:=[Vector2(1.08,1.058),Vector2(.765,-1.094),
	Vector2(-1.579,-1.392),Vector2(-1.68,.028),Vector2(-1.534,1.482)]

func formation(count: int,i: int) -> Vector2:
	if count==5: return ESCORT[i]
	if count==3: return CAVALRY[i]
	return Vector2(.689 if i<3 else -1.138,[0.,1.334,-1.334][i%3])

func crossing_width(p: Vector2) -> float:
	var distance_sq:=p.distance_squared_to(Vector2(clampf(p.x,-5.,5.),0.))
	for span: Dictionary in Surface.Routes.World.crossings:
		if span.ford: continue
		distance_sq=minf(distance_sq,p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p,span.a,span.b)))
	return 1.-smoothstep(.1,3.9,sqrt(distance_sq))

func surface(p: Vector2) -> Vector3:
	return ground.support(p)

# Keep the whole file on the road until the last man has cleared the far ramp.
# A column travelling along a riverbank must not collapse just for being near a bridge.
func narrow_file(tail: float) -> float:
	var factor:=0.
	for interval in decks:
		var outside:=maxf(interval.x-progress,progress-interval.y-tail)
		factor=maxf(factor,1.-smoothstep(.13,4.25,outside))
	return factor

const TURN_ORDER:=[0,1,-1,2,-2,3,-3,4,-4,5,-5,6,-6,7,-7,8]
const STANCES:=[Vector2(1.,0.),Vector2(.813,0.),Vector2(.82,-.88),Vector2(.815,1.09),
	Vector2(.787,-1.58),Vector2(.79,1.84)]
func firm(p: Vector2) -> bool:
	return (sim.nav.terrain[Surface.Routes.cell(p)]&15)>=3 and ground.altitude(p.x,p.y)>=.025

class Stance:
	var angle: float
	var slots: PackedVector2Array
	func _init(direction: float,points: PackedVector2Array) -> void:
		angle=direction
		slots=points

# The campaign anchor never moves. Allow the rear rank to close up or
# dress to the other side of it beside a wall, a bank or a steep slope.
func standing(p: Vector2,count: int,angle: float) -> Stance:
	var best:=Transform2D(-angle,Vector2.ZERO)
	var least:=count+1
	var points:=PackedVector2Array()
	points.resize(count)
	for shape: Vector2 in STANCES:
		for step: int in TURN_ORDER:
			var rotation: float=-angle-float(step)*PI/8.
			var stance:=Transform2D(rotation,Vector2.ONE*shape.x,0.,Vector2.from_angle(rotation)*shape.y)
			var invalid:=0
			for i in count:
				points[i]=p+stance*formation(count,i)
				if not firm(points[i]):
					invalid+=1
					if invalid>=least: break
			if invalid==0: return Stance.new(-rotation,points)
			if invalid<least:
				least=invalid
				best=stance
	if count==3:
		# A long, one-cell mountain pass may fit a staggered file but no wedge.
		for shift: float in [0.,-1.,1.,-1.88,1.88]:
			for step: int in TURN_ORDER:
				var rotation: float=-angle-float(step)*PI/8.
				var axis:=Vector2.from_angle(rotation)
				for side: float in [.439,-.439]:
					var first:=p+axis*shift+axis.orthogonal()*side
					points[0]=first+axis*2.3
					points[1]=first-axis.orthogonal()*(2.*side)
					points[2]=first-axis*2.3
					if firm(points[0]) and firm(points[1]) and firm(points[2]):
						return Stance.new(-rotation,points)
	# A bend may leave no room for a complete rank. Keep the standard in
	# the middle and place the mounts first, then the foot soldiers. Try
	# another bearing if a nose or rump would block the last opening.
	var candidates:=PackedVector2Array()
	for band in range(13):
		for sample in maxi(1,band*8):
			var q:=p+Vector2.from_angle(TAU*sample/maxf(1.,band*8.))*float(band)*.352
			if firm(q): candidates.append(q)
	var largest:=PackedVector2Array()
	var turn:=best.get_rotation()
	for step: int in TURN_ORDER:
		var rotation: float=best.get_rotation()-float(step)*PI/8.
		var slots:=ranks(count,rotation,candidates)
		if slots.size()==count: return Stance.new(-rotation,slots)
		if slots.size()>largest.size():
			largest=slots
			turn=rotation
	# An approach beside a lake can be exactly one routing cell wide.
	# Sample both shoulders too, so two guards can stand side by side.
	for z in range(-5,6):
		for x in range(-5,6):
			var centre:=p.round()+Vector2(x,z)
			for offset: Vector2 in [Vector2(-.448,-.448),Vector2(-.448,.448),Vector2(.448,-.448),Vector2(.448,.448)]:
				var q:=centre+offset
				if q.distance_squared_to(p)<=18. and firm(q): candidates.append(q)
	for step: int in TURN_ORDER:
		var rotation: float=snappedf(turn,PI/8.)-float(step)*PI/8.
		var slots:=ranks(count,rotation,candidates)
		if slots.size()==count: return Stance.new(-rotation,slots)
		if slots.size()>largest.size():
			largest=slots
			turn=rotation
	# No fit within four metres. Leave room along the bank behind the unit.
	for band in range(13,20):
		for sample in band*8:
			var q:=p+Vector2.from_angle(TAU*sample/(band*8.))*float(band)*.352
			if firm(q): candidates.append(q)
	var file:=ranks(count,turn,candidates)
	if file.size()==count: return Stance.new(-turn,file)
	# Last resort for an invalid order inside a settlement.
	for i in range(largest.size(),count): largest.append(p+best*formation(count,i))
	return Stance.new(-turn,largest)

func ranks(count: int,rotation: float,points: PackedVector2Array) -> PackedVector2Array:
	var slots:=PackedVector2Array()
	var mounts:=3 if count==3 else (2 if count==5 else 0)
	for q in points:
		var horse:=slots.size()<mounts
		var open:=true
		for j in slots.size():
			var gap:=(q-slots[j]).rotated(-rotation)
			var reach:=Vector2(.99,.846)
			if horse: reach=Vector2(2.45,1.955 if count==3 else 1.675)
			elif j<mounts: reach=Vector2(1.72,.964)
			if (gap/reach).length_squared()<1.:
				open=false
				break
		if open:
			slots.append(q)
			if slots.size()==count: break
	return slots

func pose(id: int,p: Vector2,angle: float,moving:=false) -> void:
	var group: Node3D=columns[id]
	group.position=surface(p)
	facing[id]=angle
	if id==0:
		haul(group,p,angle,moving)
		return
	var count:=group.get_child_count()-1
	var slots:=PackedVector2Array()
	if not moving:
		if p.is_equal_approx(group.get_meta("halt",Vector2.INF)):
			for i in count: group.get_child(i).rest()
			return
		var stance:=standing(p,count,angle)
		slots=stance.slots
		angle=stance.angle
		facing[id]=angle
	var following:=moving and active==id and path_distances.size()>=2
	var tail:=file_distance(count,count-1)
	var narrow:=0.
	if following:
		narrow=narrow_file(tail)
	elif moving:
		narrow=maxf(crossing_width(p),crossing_width(p-Vector2.from_angle(-angle)*tail))
	group.set_meta("halt",Vector2.INF)
	for i in count:
		var figure: Soldier=group.get_child(i)
		var back:=file_distance(count,i)
		var middle:=p-Vector2.from_angle(-angle)*back
		if following: middle=sample_route(progress-back)
		var bearing:=angle
		if following and narrow>0.: bearing=lerp_angle(angle,heading_at(progress-back),narrow)
		var point:=(p+formation(count,i).rotated(-angle)).lerp(middle,narrow) if moving else slots[i]
		var basis:=Basis(Vector3.UP,bearing)
		var axis:=Vector2.from_angle(-bearing)
		var fore:=surface(point+axis*.54)
		var rear:=surface(point-axis*.623)
		var actual:=surface(point)
		var pitch:=atan2(fore.y-rear.y,1.163)
		if figure.mounted: actual.y=lerpf(actual.y,lerpf(rear.y,fore.y,.536),.86)
		figure.transform=Transform3D(basis*Basis(Vector3.BACK,pitch),actual-group.position)
		if moving:
			# Keep the gait legible even during a season compressed into a second.
			var beats:=elapsed*(2.84 if figure.mounted else 2.38)
			var along:=minf(progress,beats*figure.step) if following else progress
			figure.walk(along+figure.step*figure.offset)
		else: figure.rest()

# A natural obstruction is already visible on the map. A travel limit
# between two open stretches of ground needs its own contrasting stroke.
func show_surface() -> void:
	if footpaths.is_empty():
		# Red is potential land, green is the part that needs passage.
		footpaths.resize(sim.nav.COUNT*2)
		var terrain:=sim.nav.fixed
		for i in terrain.size():
			if (terrain[i]&15)<3: continue
			footpaths[2*i]=255
			if terrain[i]&sim.Routes.FOREIGN: footpaths[2*i+1]=255
	if landings and footprints==sim.nav.occupied: return
	footprints=sim.nav.occupied.duplicate()
	var passable:=footpaths.duplicate()
	for i in footprints:
		passable[2*i]=0
		passable[2*i+1]=0
	var data:=Image.create_from_data(sim.nav.N,sim.nav.N,false,Image.FORMAT_RG8,passable)
	if landings: landings.update(data)
	else:
		landings=ImageTexture.create_from_image(data)
		ground.land.set_shader_parameter("accessible",landings)

func refresh() -> void:
	for id: int in columns.keys():
		if id not in sim.forces and id!=active and not waiting.has(id):
			if id==0: parked.clear()
			columns[id].queue_free()
			columns.erase(id)
			facing.erase(id)
	for u: Dictionary in sim.forces.values():
		if u.id in columns and (group_size(u)+1!=columns[u.id].get_child_count() or columns[u.id].get_meta("standard")!=identity(u)):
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
		show_surface()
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
			var party: Dictionary=sim.forces.get(order.actor,{})
			if not party:
				party={"id":order.actor,"horse":int(order.mounted),"foreign":order.get("foreign",false),"rows":[]}
				if order.has("departing"): March.Squads.assign_rows(party,order.departing)
			make(party)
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
	elapsed=0.
	decks.clear()
	path_distances=PackedFloat32Array([0.])
	for i in range(1,route.size()):
		var start:=distance
		distance+=route[i-1].distance_to(route[i])
		var a:=Surface.Routes.cell(route[i-1])
		if sim.nav.links.get(a,-1)==Surface.Routes.cell(route[i]) and not sim.nav.fords.has(a):
			decks.append(Vector2(start,distance))
		path_distances.append(distance)
	if active==0:
		parked={"goal":route[-1],"trailer":sample_route(distance-Wagon.SPACING),
			"nose":heading_at(distance),"tail":heading_at(distance-Wagon.SPACING)}
	refresh()

func halt() -> void:
	if active<=0 or not columns.has(active): return
	var group: Node3D=columns[active]
	var tail:=file_distance(group.get_child_count()-1,group.get_child_count()-2)
	progress=distance
	if narrow_file(tail)>0.:
		pose(active,route[-1],heading_at(distance),true)
		group.set_meta("halt",route[-1])
	else:
		pose(active,route[-1],heading_at(distance))
	for i in group.get_child_count()-1: group.get_child(i).rest()

func restart() -> void:
	# Old poses may still be halfway across a bridge. Never apply that
	# animation to a different campaign with the same numerical army ID.
	for group: Node3D in columns.values():
		remove_child(group)
		group.queue_free()
	columns.clear()
	facing.clear()
	waiting.clear()
	parked.clear()
	decks.clear()
	path_distances.clear()
	route.clear()
	active=-1
	delivery=-1
	level=-1
	progress=0.
	distance=0.
	refresh()

func finish() -> void:
	if not sim.meetings.is_empty(): return
	if active>0 and progress<distance: halt()
	waiting.clear()
	active=-1
	delivery=-1
	refresh()

func tick(dt: float) -> void:
	if active<0: return
	elapsed+=dt
	progress+=dt*(distance/2.1 if active==delivery else clampf(distance/1.35,9.,24.) if active==0 else clampf(distance/.96,14.,65.))
	if progress>=distance:
		halt()
		var merged:=false
		if sim.meetings.has(active):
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
