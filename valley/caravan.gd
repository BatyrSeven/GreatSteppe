extends Node3D
## Both the free preview and the escorted journey sample the same commercial spline.
const Model=preload("res://valley/nomads.gd")
const Surface=preload("res://valley/surface.gd")
const INTERVAL:=2.87
const COUNT:=5
const SPEED:=4.1
var field: Surface
var distance:=0.
var start:=0.
var finish:=0.
var market:=0.
var halt:=0.
var playing:=false
var settling:=false
var fade_clock:=0.
var bodies: Array[MeshInstance3D]=[]
var legs: Array[MeshInstance3D]=[]
var animals: Array[Node3D]=[]

func create(root: Node, terrain: Surface, mat: ShaderMaterial) -> void:
	field=terrain
	root.add_child(self)
	name="Caravan"
	start=field.trail.get_closest_offset(Vector2(-26.5,0))
	finish=field.trail.get_closest_offset(Vector2(40.8,-47))
	market=field.trail.get_closest_offset(Vector2(22,.7))
	distance=start
	var bone:=BoxMesh.new()
	bone.size=Vector3.ONE
	var skin:=StandardMaterial3D.new()
	skin.albedo_color=Color("885127")
	for i in COUNT:
		var camel:=Node3D.new()
		add_child(camel)
		animals.append(camel)
		var body:=MeshInstance3D.new()
		body.mesh=Model.new().camel(i)
		body.material_override=mat
		camel.add_child(body)
		bodies.append(body)
		for k in 12:
			var part:=MeshInstance3D.new()
			part.mesh=bone
			part.material_override=skin
			camel.add_child(part)
			legs.append(part)
	pose()

func restart() -> void:
	settling=false
	fade_clock=0.
	for i in COUNT:
		bodies[i].transparency=0.
		for k in 12: legs[i*12+k].transparency=0.
	distance=start
	halt=0.
	playing=false
	pose()

func accompany(progress: float,destination: Vector2) -> void:
	var end:=field.trail.get_closest_offset(destination)
	# Riders lead on the bridge. Maintain room for the last mounted model and
	# the first fully laden camel until the riders peel away to the gate.
	distance=lerpf(start,minf(end,market)-13.25,clampf(progress,0.,1.))
	playing=false
	pose()

func arrive(dt: float,success: bool) -> bool:
	if success and not settling and distance<market:
		distance=move_toward(distance,market,dt*17.)
		pose()
		return false
	fade_clock=minf(1.,fade_clock+dt*2.35)
	var opacity:=absf(fade_clock*2.-1.)
	if fade_clock>=.5 and not settling:
		settling=true
		distance=start
		pose()
	for i in COUNT:
		bodies[i].transparency=1.-opacity
		for k in 12: legs[i*12+k].transparency=1.-opacity
	if fade_clock<1.: return false
	restart()
	return true

func toggle() -> void:
	if settling or fade_clock>0.: restart()
	if distance>=finish:
		distance=start
		halt=0.
	playing=not playing
	pose()

func advance(dt: float) -> void:
	if not playing: return
	if halt>0:
		halt=maxf(0,halt-dt)
		return
	var previous:=distance
	distance=minf(finish,distance+dt*SPEED)
	if previous<market and distance>=market:
		distance=market
		halt=1.65
	if distance>=finish: playing=false
	pose()

func road_point(d: float) -> Vector3:
	var p:=field.trail.sample_baked(d)
	var y:=field.altitude(p.x,p.y)
	if absf(p.x)<4.65 and absf(p.y)<1.2: y=maxf(y,1.256-.031*p.x*p.x)
	return Vector3(p.x,y,p.y)

func rod(i: int,a: Vector3,b: Vector3,w: float) -> void:
	var frame:=Basis.looking_at(b-a,Vector3.BACK)
	legs[i].transform=Transform3D(frame*Basis.from_scale(Vector3(w,w,a.distance_to(b))),.5*(a+b))

func pose() -> void:
	var tracks:=PackedVector4Array()
	for i in COUNT:
		var d:=distance+(2-i)*INTERVAL
		var p:=road_point(d)
		var tangent:=road_point(d+.46)-road_point(d-.46)
		var frame:=Basis(Vector3.UP,atan2(-tangent.z,tangent.x))
		animals[i].transform=Transform3D(frame,p)
		tracks.append(Vector4(p.x,p.z,frame.x.x,frame.x.z))
		var beat:=d*TAU/1.48+i*.19
		var rise:=.035*cos(beat*2.)
		bodies[i].position.y=rise
		for k in 4:
			var side:=1. if k%2==0 else -1.
			var fore:=1. if k<2 else -1.
			var phase:=beat+PI*(0. if side==1. else 1.)+.68*fore
			var hip:=Vector3(fore*.465,.972+rise,.17*side)
			var foot:=Vector3(hip.x+.288*cos(phase),.042+.21*maxf(0.,sin(phase)),hip.z)
			foot.y+=road_point(d+foot.x).y-p.y
			var knee:=(hip+foot)*.5+Vector3.RIGHT*fore*(.045+.135*maxf(0.,sin(phase)))
			var j:=(i*4+k)*3
			rod(j,hip,knee,.103)
			rod(j+1,knee,foot,.068)
			rod(j+2,foot-Vector3.RIGHT*.047,foot+Vector3.RIGHT*.127,.094)
	field.land.set_shader_parameter("herd",tracks)

func center() -> Vector3:
	return animals[2].position+Vector3.UP*1.2

func pick(origin: Vector3,direction: Vector3) -> bool:
	for camel in animals:
		var local:=camel.transform.affine_inverse()
		if AABB(Vector3(-.88,-.1,-.62),Vector3(2.54,2.35,1.24)).intersects_ray(local*origin,local.basis*direction)!=null:
			return true
	return false
