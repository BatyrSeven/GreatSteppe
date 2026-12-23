extends Node3D
## A handful of thermals above open terrain, one migrating flock per flyway.
## A decorative clock, deliberately independent from campaign RNG and saves.
const Bird=preload("res://valley/bird.gd")
const Surface=preload("res://valley/surface.gd")
const Orbit=preload("res://valley/orbit.gd")
const RANGE:=448.
const TRACKS:=[7.,-150.,164.]
const JOURNEY:=112.
const AIRSPEED:=2.*RANGE/JOURNEY
const THERMALS:=[Vector2(33.,-42.),Vector2(-144.,-37.),Vector2(199.,-96.),
	Vector2(-283.,158.),Vector2(47.,112.),Vector2(176.,33.)]
const GROUP:=7
var heights:=PackedFloat32Array()
var passes: Array[PackedFloat32Array]=[]
var eagles: Array[Bird]=[]
var cranes: Array[Bird]=[]
var adults:=ShaderMaterial.new()
var migrants:=ShaderMaterial.new()
var seconds:=0.
var migration:=1.
var north:=true
var enabled:=true
var near:=true
var calls:=0.
var locked:=false
signal overhead(point: Vector3,flock: bool,lead: Node3D)

func prepare(field: Surface,fabric: ShaderMaterial) -> void:
	name="Migrants"
	for material: ShaderMaterial in [adults,migrants]:
		material.shader=preload("res://valley/plumage.gdshader")
		for key in ["pigment","weave","orm"]:
			material.set_shader_parameter(key,fabric.get_shader_parameter(key))
	for i in THERMALS.size():
		var eagle:=Bird.new()
		add_child(eagle)
		eagle.prepare("Eagle",adults,i)
		eagles.append(eagle)
		var top:=0.
		for j in 120:
			var p:=thermal(i,TAU*j/120.)
			top=maxf(top,field.altitude(p.x,p.y))
		heights.append(top+6.82)
	for lane: float in TRACKS:
		passes.append(ceiling(field,lane))
	for i in TRACKS.size()*GROUP:
		var crane:=Bird.new()
		add_child(crane)
		crane.prepare("Crane",migrants,i)
		cranes.append(crane)

static func thermal(i: int,a: float) -> Vector2:
	return THERMALS[i]+Vector2(17.*cos(a)+2.1*cos(a*2.),13.*sin(a)+1.61*cos(a*3.))

static func track(lane: float,z: float) -> Vector2:
	return Vector2(lane+.135*z+12.*sin(.021*z),z)

static func ceiling(field: Surface,lane: float) -> PackedFloat32Array:
	# Sight the ridge ahead. Limit climb and descent rate before blending the
	# envelope so the flock crosses a saddle in one slow rise without bouncing.
	var h:=PackedFloat32Array()
	var n:=int(RANGE*.5)+1
	h.resize(n)
	for i in n:
		var z:=-RANGE+i*4.
		var p:=track(lane,z)
		var top:=1.
		for dx in range(-10,11,2):
			top=maxf(top,field.altitude(p.x+dx,z))
		h[i]=top+9.6
	for i in range(1,n):
		h[i]=maxf(h[i],h[i-1]-.925)
	for i in range(n-2,-1,-1):
		h[i]=maxf(h[i],h[i+1]-.925)
	for k in 4:
		var next:=h.duplicate()
		for i in range(1,n-1): next[i]=.25*(h[i-1]+2.*h[i]+h[i+1])
		h=next
	return h

static func heading(at: Vector3,velocity: Vector3,bank: float) -> Transform3D:
	var forward:=velocity.normalized()
	var side:=forward.cross(Vector3.UP).normalized()
	var basis:=Basis(forward,side.cross(forward),side).rotated(forward,bank)
	return Transform3D(basis,at)

func soar(i: int,t: float) -> Transform3D:
	var rate:=(1. if i%2==0 else -1.)*TAU/(19.27+1.27*i)
	var a:=t*rate+i*2.31
	var p:=thermal(i,a)
	var v:=Vector2(-17.*sin(a)-4.2*sin(2.*a),13.*cos(a)-4.83*sin(3.*a))*rate
	var acc:=Vector2(-17.*cos(a)-8.4*cos(2.*a),-13.*sin(a)-14.49*cos(3.*a))*rate*rate
	var bank:=atan(v.cross(acc)/v.length()/9.81)
	var y:=heights[i]+1.147*sin(a+.6)+.869*sin(a*2.)
	var vy:=(1.147*cos(a+.6)+1.738*cos(a*2.))*rate
	return heading(Vector3(p.x,y,p.y),Vector3(v.x,vy,v.y),bank)

func height_at(lane: int,z: float) -> float:
	var values:=passes[lane]
	var u:=clampf((z+RANGE)*.25,0.,values.size()-1.)
	var k:=mini(floori(u),values.size()-2)
	return lerpf(values[k],values[k+1],u-k)

func passage(lane: int,index: int,t: float,northbound: bool) -> Transform3D:
	var sign_y:=-1. if northbound else 1.
	var rank:=ceili(index*.5)
	var side:=(1. if index%2==0 else -1.)*rank
	var clock:=fposmod(t-29.-lane*JOURNEY/TRACKS.size()+JOURNEY*.5,JOURNEY)-JOURNEY*.5
	var trail:=rank*1.264+sin(index*4.35)*.252
	var z:=sign_y*(clock*AIRSPEED-trail)
	var x:=.135+.252*cos(.021*z)
	var p:=track(TRACKS[lane],z)
	var shift:=side*1.672+.208*sin(t*.793+index*2.13)
	p+=Vector2(-1.,x).normalized()*sign_y*shift
	var y:=height_at(lane,p.y)+.141*side+.162*sin(t*1.34+index*.965)
	var vy:=(height_at(lane,p.y+1.)-height_at(lane,p.y-1.))*.5
	var bank:=.0329*sign_y*sin(z*.021)+.053*sin(t*.793+index*2.13)
	return heading(Vector3(p.x,y,p.y),Vector3(x,vy,1.)*sign_y,bank)

static func in_air(cam: Orbit,p: Vector3,aspect: float,margin: float) -> bool:
	var off:=p-Vector3(cam.focus.x,.0,cam.focus.y)
	return absf(cam.basis.x.dot(off))<cam.size*.5*aspect+margin and absf(cam.basis.y.dot(off))<cam.size*.5+margin

func glimpse(camera: Orbit,p: Vector3,aspect: float,flock: bool,lead: Node3D) -> void:
	if calls>0. or locked or not in_air(camera,p,aspect,-1.5): return
	if not flock and camera.size>48.: return
	calls=24. if flock else 43.
	overhead.emit(p,flock,lead)

func advance(dt: float,camera: Orbit,season: int,atlas: float) -> void:
	if not locked: seconds+=dt
	calls=maxf(0.,calls-dt)
	var active:=season%4 in [0,2]
	var direction:=season%4==0
	if migration==.0: north=direction
	migration=move_toward(migration,float(active and north==direction),dt*1.84)
	var visibility:=1.-smoothstep(57.,86.,camera.size)
	visibility*=1.-atlas
	visible=enabled and visibility>.001
	if not visible: return
	var aspect:=camera.get_viewport().get_visible_rect().size.aspect()
	var pixels:=get_window().size.y/camera.size
	if pixels>42.: near=true
	elif pixels<36.: near=false
	adults.set_shader_parameter("visibility",visibility)
	migrants.set_shader_parameter("visibility",visibility*migration)
	for i in eagles.size():
		var point:=soar(i,seconds)
		if not in_air(camera,point.origin,aspect,2.):
			eagles[i].hide()
			continue
		eagles[i].pose(point,seconds,near)
		if visibility>.53: glimpse(camera,point.origin,aspect,false,eagles[i])
	for lane in TRACKS.size():
		var lead:=passage(lane,0,seconds,north) if migration>0. else Transform3D.IDENTITY
		var draw:=migration>.0 and in_air(camera,lead.origin,aspect,11.)
		for i in GROUP:
			var crane:=cranes[lane*GROUP+i]
			if not draw:
				crane.hide()
				continue
			var pose:=lead if i==0 else passage(lane,i,seconds,north)
			crane.pose(pose,seconds,near)
		if draw and migration>.9 and visibility>.53: glimpse(camera,lead.origin,aspect,true,cranes[lane*GROUP+3])
