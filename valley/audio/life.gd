extends RefCounted
## Source positions and clocks for occasional details. This director never
## touches campaign randomness. Re-entering a view does not reset a cooldown.
const Point=preload("res://valley/audio/point.gd")
const INTERVALS:={&"flock":24.,&"horse":28.,&"smith":34.,&"wheel":13.,&"banner":19.,&"song":22.,&"merchant":27.}
const LEVELS:={&"flock":-14.6,&"bleat":-13.7,&"snort":-12.4,&"whinny":-17.4,&"smith":-21.8,
	&"wheel":-13.5,&"banner":-17.3,&"song":-16.2,&"merchant":-18.9}
const WORK:={&"Lane":&"smith",&"Wheel":&"wheel",&"Bread":&"banner",&"Cloth":&"merchant"}
const GEAR:={&"Rider":&"bridle",&"Camel":&"merchant",&"Draught":&"yoke"}
var rng:=RandomNumberGenerator.new()
var enabled:=true
var after: Dictionary[StringName,float]={}
var due: Dictionary[StringName,float]={}
var scores: Dictionary[StringName,float]={}
var points: Dictionary[StringName,Vector3]={}
var elapsed:=0.
var poll:=.0
var quiet:=.0

func reset() -> void:
	after.clear()
	due.clear()
	scores.clear()
	points.clear()
	elapsed=.0
	poll=.0
	quiet=.0

func present(stage: Node) -> bool:
	var host: Node=stage.game
	return enabled and stage.weather.active and host.atlas<.42 and host.view.size<61. and not (
		host.session.visible or host.march.encounter or host.orders.open_book or host.turn_show.visible)

func offer(stage: Node,kind: StringName,p: Vector3) -> void:
	var eye: Camera3D=stage.game.view
	var d:=Point.screen(eye,p,stage.aspect)
	if maxf(absf(d.x),absf(d.y))>.978: return
	var score:=Point.gain(d,eye.size)
	if score>scores.get(kind,.238):
		scores[kind]=score
		points[kind]=p

func locate(stage: Node) -> void:
	scores.clear()
	points.clear()
	var host: Node=stage.game
	var farms: Node=host.places
	for id: int in farms.flocks:
		var herd: Node3D=farms.flocks[id]
		if herd.transit or herd.head_count<=0 or not herd.is_visible_in_tree(): continue
		offer(stage,&"flock",herd.to_global(herd.bounds.get_center()))
	var army: Node=host.columns
	for id: int in army.columns:
		if id<=0 or army.active==id or not host.march.forces.has(id) or not host.march.forces[id].horse: continue
		var group: Node3D=army.columns[id]
		if group.is_visible_in_tree(): offer(stage,&"horse",group.global_position)
	for worker: Node3D in farms.life.people:
		if not WORK.has(worker.job) or not worker.is_visible_in_tree(): continue
		offer(stage,WORK[worker.job],worker.global_position)
	var sky: Node=stage.weather
	if host.march.season%4 in [0,1] and sky.water>.05 and host.frost<.19 and sky.ridge<.38:
		var locus: Vector2=host.view.focus+sky.water_delta
		# From the bank and shrubs, not from a submerged point.
		for side: float in [-1.,1.]:
			var p: Vector3=host.field.support(locus+Vector2(side*5.6,-3.7))
			if p.y>.15: offer(stage,&"song",p+Vector3.UP*1.3)

func tick(dt: float,stage: Node) -> void:
	elapsed+=dt
	poll-=dt
	if poll>0.: return
	poll=.104
	if not present(stage):
		due.clear()
		return
	locate(stage)
	var best:=&""
	var high:=.0
	for key: StringName in INTERVALS:
		if not scores.has(key):
			due.erase(key)
			continue
		if not due.has(key):
			due[key]=elapsed+rng.randf_range(.85,3.42)
		if due[key]>elapsed or after.get(key,.0)>elapsed or quiet>elapsed: continue
		var value:=scores[key]*(1.+.18*(elapsed-due[key]))
		if value>high:
			high=value
			best=key
	if best==&"": return
	var sound:=best
	if best==&"flock" and rng.randf()<.47: sound=&"bleat"
	if best==&"horse": sound=&"snort" if rng.randf()<.79 else &"whinny"
	if stage.nearby(sound,points[best],LEVELS[sound]+rng.randf_range(-2.,.38),rng.randf_range(.938,1.042)):
		after[best]=elapsed+INTERVALS[best]*rng.randf_range(.77,1.49)
		due[best]=after[best]
		quiet=elapsed+rng.randf_range(2.9,6.3)

func equipment(stage: Node,p: Vector3,walker: StringName) -> void:
	if not enabled or not stage.weather.active or not GEAR.has(walker): return
	var key: StringName=GEAR[walker]
	if after.get(key,.0)>elapsed: return
	var gap:=1.22 if key==&"yoke" else (2.08 if key==&"merchant" else .78)
	var volume:=-10.6 if key==&"yoke" else (-13.4 if key==&"merchant" else -14.5)
	if stage.nearby(key,p,volume+rng.randf_range(-2.2,.42),rng.randf_range(.91,1.11),true):
		after[key]=elapsed+gap*rng.randf_range(.94,1.88)

func walk(stage: Node,p: Vector3) -> void:
	if after.get(&"sandal",.0)>elapsed or not present(stage) or stage.game.view.size>27.: return
	if stage.nearby(&"sandal",p,-21.8,rng.randf_range(.91,1.16)):
		after[&"sandal"]=elapsed+.153

func sky(stage: Node,p: Vector3,flock: bool,lead: Node3D) -> void:
	if not present(stage): return
	var key:=&"cranes" if flock else &"eagle"
	if stage.nearby(key,p,-13.6 if flock else -17.2,rng.randf_range(.938,1.055),false,lead):
		quiet=maxf(quiet,elapsed+1.74)
