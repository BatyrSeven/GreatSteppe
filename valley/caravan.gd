extends Node3D
## Both the free preview and the escorted journey sample the same commercial spline.
const Figure=preload("res://valley/figure.gd")
const BACTRIAN=preload("res://valley/art/workshop/caravan.glb")
const STRIDE:=1.48
const COATS:=[Vector3(.943,.917,.861),Vector3(1.17,1.22,1.3),Vector3(.643,.611,.578),
	Vector3(1.045,.961,.811),Vector3(.845,.901,.979)]
const COVERS:=[Vector3(1.27,.88,.811),Vector3(.591,1.34,1.369),Vector3(1.24,1.19,.822),
	Vector3(.73,.868,1.51),Vector3(.804,1.152,.916)]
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
var animals: Array[Figure]=[]
var dyes: Array[ShaderMaterial]=[]

static func dye(fabric: ShaderMaterial,variant: int) -> ShaderMaterial:
	var material:=fabric.duplicate() as ShaderMaterial
	material.set_shader_parameter("hair",COATS[variant%COUNT])
	material.set_shader_parameter("embroidery",COVERS[variant%COUNT])
	return material

static func camel(parent: Node3D,material: ShaderMaterial,index: int,lod: int) -> Figure:
	var animal:=Figure.new()
	animal.name="Bactrian"+str(index)
	parent.add_child(animal)
	animal.dress(BACTRIAN,"Camel",material,index,STRIDE,lod)
	return animal

func detail_for(lod: int) -> void:
	for animal: Figure in animals: animal.detail_for(lod)

func palette(atlas: float) -> void:
	for fabric: ShaderMaterial in dyes: fabric.set_shader_parameter("atlas",atlas)

func create(root: Node, terrain: Surface, mat: ShaderMaterial) -> void:
	field=terrain
	root.add_child(self)
	name="Caravan"
	start=field.trail.get_closest_offset(Vector2(-26.5,0))
	finish=field.trail.get_closest_offset(Vector2(40.8,-47))
	market=field.trail.get_closest_offset(Vector2(22,.7))
	distance=start
	for i in COUNT:
		dyes.append(dye(mat,i))
		animals.append(camel(self,dyes.back(),i,1))
		animals.back().stand(field)
	pose()

func restart() -> void:
	settling=false
	fade_clock=0.
	for animal: Figure in animals: animal.fade(0.)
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
	pose(true)

func arrive(dt: float,success: bool) -> bool:
	if success and not settling and distance<market:
		distance=move_toward(distance,market,dt*17.)
		pose(true)
		return false
	for animal: Figure in animals: animal.rest()
	fade_clock=minf(1.,fade_clock+dt*2.35)
	var opacity:=absf(fade_clock*2.-1.)
	if fade_clock>=.5 and not settling:
		settling=true
		distance=start
		pose()
	for animal: Figure in animals: animal.fade(1.-opacity)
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
	pose(playing and halt<=0.)

func road_point(d: float) -> Vector3:
	return field.support(field.trail.sample_baked(d))

func pose(moving:=false) -> void:
	var tracks:=PackedVector4Array()
	for i in COUNT:
		var d:=distance+(2-i)*INTERVAL
		var p:=road_point(d)
		var fore:=road_point(d+.555)
		var rear:=road_point(d-.597)
		var tangent:=fore-rear
		var pitch:=atan2(tangent.y,Vector2(tangent.x,tangent.z).length())
		var frame:=Basis(Vector3.UP,atan2(-tangent.z,tangent.x))*Basis(Vector3.BACK,pitch)
		p.y=lerpf(p.y,lerpf(rear.y,fore.y,.519),.91)
		var animal:=animals[i]
		animal.transform=Transform3D(frame,p)
		tracks.append(Vector4(p.x,p.z,frame.x.x,frame.x.z))
		if moving: animal.walk(d+i*.097)
		else: animal.rest()
	field.land.set_shader_parameter("herd",tracks)

func center() -> Vector3:
	return animals[2].position+Vector3.UP*1.2

func pick(origin: Vector3,direction: Vector3) -> bool:
	for camel in animals:
		var local:=camel.transform.affine_inverse()
		if AABB(Vector3(-1.06,-.09,-.644),Vector3(2.618,2.41,1.288)).intersects_ray(local*origin,local.basis*direction)!=null:
			return true
	return false
