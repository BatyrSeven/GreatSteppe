extends Node
## Decorate visible locomotion. No input into the rules, saves or turn cursor.
const Point=preload("res://valley/audio/point.gd")
const Bank=preload("res://valley/audio/bank.gd")
const Surface=preload("res://valley/surface.gd")
const LIMIT:=14
const GROUND:=["grass","road","rock","water","timber","snow"]
const STEPS:={"Rider":"rider","Guard":"guard","Camel":"camel","Draught":"camel"}
var weather:=preload("res://valley/audio/weather.gd").new()
var game: Node
var bank:=Bank.new()
var ear:=AudioListener3D.new()
var voices: Array[Point]=[]
var next_step: Dictionary={}
var next_beat:=0
var stride:=0
var mute_until:=0
var available:=false
var aspect:=1.
var rng:=RandomNumberGenerator.new()
signal emitted(key: StringName,voice: Point)

func prepare(host: Node) -> void:
	name="ValleySound"
	game=host
	available=bank.load_reel(preload("res://valley/audio/footfalls.wav"),"res://valley/audio/footfalls.json")
	if not available:
		push_error("Cannot load footfall reel")
		return
	add_child(weather)
	weather.prepare()
	add_child(ear)
	ear.make_current()
	for i in LIMIT:
		var voice:=Point.new()
		add_child(voice)
		voices.append(voice)
	aspect=get_viewport().get_visible_rect().size.aspect()
	game.sounds.stopping.connect(silence)
	game.field.stepped.connect(footfall)

func audible() -> bool:
	return available and game.sounds.enabled and not game.sounds.closing

func silence() -> void:
	weather.halt()
	for voice in voices: voice.stop()
	next_step.clear()
	next_beat=0

func cut_turn() -> void:
	for voice in voices:
		if voice.impact: voice.stop()
	game.sounds.cut_march()
	mute_until=Time.get_ticks_msec()+100

func nearby(key: StringName,p: Vector3,db: float,pitch: float,step:=false) -> bool:
	var offset:=Point.screen(game.view,p,aspect)
	var power: float=Point.gain(offset,game.view.size)*(1.-game.atlas)
	if power<.025: return false
	for v in voices:
		if v.playing: continue
		v.stream=bank.sample(key)
		v.impact=step
		v.bus=&"SFX" if step else &"Ambience"
		v.pitch_scale=pitch
		v.level=db
		v.location=p
		v.target(offset,power)
		v.play()
		emitted.emit(key,v)
		return true
	return false

func footfall(p: Vector3,_forward: Vector3,walker: StringName,kind: int) -> void:
	if not audible() or game.view.size>87. or game.atlas>.97 or game.session.visible: return
	var now:=Time.get_ticks_msec()
	if now<mute_until or now<next_beat: return
	var actor: String=STEPS[walker]
	if now<next_step.get(actor,0): return
	if game.frost>.58 and kind<=Surface.Terrain.ROCK: kind=5
	# A strategic march compresses a long route into seconds. Sample real
	# contacts across the column, with breathing room for the next attack.
	var gap: int=[71,68,94,151][stride] if actor=="rider" else (127 if actor=="guard" else 153)
	var strength:=-6.7 if actor=="rider" else (-9.3 if actor=="guard" else -7.9)
	if nearby(actor+"_"+GROUND[kind],p,strength+rng.randf_range(-2.,.75)-(2.6 if stride==1 and actor=="rider" else 0.),rng.randf_range(.928,1.057),true):
		if actor=="rider": stride=(stride+1)%4
		next_step[actor]=now+gap+rng.randi_range(-14,21)
		next_beat=now+42

func advance(dt: float) -> void:
	if not audible(): return
	weather.advance(dt,game,1.)
	aspect=get_viewport().get_visible_rect().size.aspect()
	for voice in voices:
		if voice.playing: voice.track(game.view,aspect,1.-game.atlas)
