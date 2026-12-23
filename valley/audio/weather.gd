extends Node
## The seven beds have independent lengths and join points. Wind follows
## season and elevation. Locate water on the actual riverbed under the camera.
const Surface=preload("res://valley/surface.gd")
const Orbit=preload("res://valley/orbit.gd")
const Point=preload("res://valley/audio/point.gd")
enum { AIR, GRASS, GALE, RIVER, RIPPLES, FIRE, CHIRR }
const CLIPS:=[
	preload("res://valley/audio/horizon.ogg"),
	preload("res://valley/audio/grass.ogg"),
	preload("res://valley/audio/gale.ogg"),
	preload("res://valley/audio/river.ogg"),
	preload("res://valley/audio/shallows.ogg"),
	preload("res://valley/audio/hearth.ogg"),
	preload("res://valley/audio/summer.ogg")]
const BUSES:=[&"Ambience",&"Ambience",&"Ambience",&"Water",&"Water",&"Hearth",&"Ambience"]
const LEVELS:=[-15.8,-18.1,-12.1,-12.2,-15.6,-15.5,-23.9]
var beds: Array[AudioStreamPlayer]=[]
var gains:=PackedFloat32Array()
var target:=PackedFloat32Array()
var pans: Array[AudioEffectPanner]=[]
var active:=false
var refresh:=.0
var origin:=Vector2.INF
var angle:=Vector2.INF
var water:=.0
var shoal:=.0
var water_delta:=Vector2.ZERO
var fire:=.0
var fire_at:=Vector3.ZERO
var ridge:=.0
var first:=true

func prepare() -> void:
	name="Atmosphere"
	for bus in [&"Water",&"Hearth"]:
		var panner: AudioEffectPanner=AudioServer.get_bus_effect(AudioServer.get_bus_index(bus),0)
		panner.pan=.0
		pans.append(panner)
	for i in CLIPS.size():
		var node:=AudioStreamPlayer.new()
		node.stream=CLIPS[i]
		node.volume_db=-80.
		node.bus=BUSES[i]
		add_child(node)
		beds.append(node)
	gains.resize(beds.size())
	target.resize(beds.size())

func halt() -> void:
	for node in beds: node.stop()
	gains.fill(0.)
	target.fill(0.)
	first=true
	origin=Vector2.INF

func river(cam: Orbit,field: Surface) -> void:
	# A symmetric, weighted patch around the intersection with water height.
	# Sample between grid points to avoid jumping from bank to bank.
	var wet:=.0
	var mass:=.0
	var edge:=.0
	var area:=.0
	var delta:=Vector2.ZERO
	for j in range(-7,8):
		for i in range(-7,8):
			var d:=Vector2(i,j)*1.88
			var r2:=d.length_squared()
			if r2>190.: continue
			var influence:=1.-smoothstep(11.,190.,r2)
			area+=influence
			var h:=field.altitude(cam.focus.x+d.x,cam.focus.y+d.y)
			if h>.0: continue
			var part:=influence*(1.-smoothstep(-.31,.0,h))
			wet+=part
			delta+=part*d
			var close:=(1.-smoothstep(2.,64.,r2))*part
			mass+=close
			edge+=close*smoothstep(-.96,-.09,h)
	water=clampf(sqrt(wet/area)*1.591,.0,1.)
	shoal=clampf((.86*mass+edge)/23.,.0,1.)
	water_delta=delta/maxf(.01,wet)

func hearth(game: Node) -> void:
	fire=.0
	var art: RefCounted=game.places.art
	var cam: Orbit=game.view
	for id: int in game.places.flocks:
		var flock: Node3D=game.places.flocks[id]
		var camp: Node3D=flock.get_parent()
		if flock.transit or not camp.is_visible_in_tree(): continue
		near_fire(camp.to_global(Vector3(0.,1.,-.36)),cam,.8)
	for kiln: MeshInstance3D in art.kilns.values():
		if not kiln.is_visible_in_tree() or kiln.material_override==art.cold: continue
		near_fire(kiln.to_global(Vector3(-.466,1.,1.29)),cam,1.)

func near_fire(p: Vector3,cam: Orbit,strength: float) -> void:
	var offset:=Point.screen(cam,p,1.)*(cam.size*.5)
	var attenuation:=strength*(1.-smoothstep(2.4,14.,offset.length()))
	if attenuation>fire:
		fire=attenuation
		fire_at=p

func sample(game: Node) -> void:
	var cam: Orbit=game.view
	var field: Surface=game.field
	if origin!=cam.focus:
		river(cam,field)
	if origin!=cam.focus or angle!=Vector2(cam.tilt,cam.bearing):
		origin=cam.focus
		angle=Vector2(cam.tilt,cam.bearing)
		var peak:=cam.at(get_viewport().get_visible_rect().size*.5)
		ridge=smoothstep(6.5,22.,peak.y)
	hearth(game)
	refresh=.082

func advance(dt: float,game: Node,amount: float) -> void:
	if not active or not beds: return
	var cam: Orbit=game.view
	refresh-=dt
	if refresh<=.0 or origin==Vector2.INF: sample(game)
	var detail:=1.-smoothstep(20.,72.,cam.size)
	var close:=1.-smoothstep(14.,37.,cam.size)
	var coast:=1.-smoothstep(43.,117.,cam.size)
	var frost: float=game.frost
	var far_mix: float=(1.-game.atlas)*coast
	var curtain: float=.52 if game.session.visible else .67 if game.march.encounter or game.orders.open_book else 1.
	if game.battle_window.duels.stage: curtain=.211
	amount*=curtain
	var cold:=maxf(frost,.7*ridge)
	var summer: float=game.scenery.summer
	target[AIR]=(.23+.77*far_mix)*(1.-cold*.473)
	target[GRASS]=detail*(1.-.85*cold)*(1.-.73*water)
	target[GALE]=cold*far_mix
	target[RIVER]=water*(1.-frost*.65)*coast
	target[RIPPLES]=shoal*(1.-frost*.92)*close
	target[FIRE]=fire*detail
	target[CHIRR]=summer*detail*(1.-.82*water)*(1.-ridge)
	var visible: float=1.-game.atlas
	for i in beds.size():
		var wanted:=target[i]*amount*(visible if i!=AIR else 1.)
		var factor:=1.-exp(-dt*(3.4 if i in [AIR,GALE] else 5.1))
		var g:=lerpf(gains[i],wanted,factor)
		gains[i]=g
		var player:=beds[i]
		if g<.00052 and wanted<.00052:
			if player.playing: player.stop()
			continue
		player.volume_db=LEVELS[i]+linear_to_db(maxf(.00001,g))
		if not player.playing:
			# Avoid restarting the same gust on every visit to a riverbank.
			var offset:=fposmod(.001*Time.get_ticks_msec(),player.stream.get_length())
			if first: offset=.0
			player.play(offset)
	var pan: float=Vector2(cam.basis.x.x,cam.basis.x.z).dot(water_delta)/9.4
	var heat:=Point.screen(cam,fire_at,1.4).x
	var f:=1.-exp(-dt*8.7)
	pans[0].pan=lerpf(pans[0].pan,clampf(pan,-.77,.77),f)
	pans[1].pan=lerpf(pans[1].pan,clampf(heat,-.82,.82) if fire>.001 else .0,f)
	first=false
