extends Node
## Decorate visible locomotion. No input into the rules, saves or turn cursor.
const DuelStage=preload("res://valley/duel_stage.gd")
const Point=preload("res://valley/audio/point.gd")
const Bank=preload("res://valley/audio/bank.gd")
const Surface=preload("res://valley/surface.gd")
const LIMIT:=14
const GROUND:=["grass","road","rock","water","timber","snow"]
const STEPS:={"Rider":"rider","Guard":"guard","Camel":"camel","Draught":"camel"}
var weather:=preload("res://valley/audio/weather.gd").new()
var score:=preload("res://valley/audio/score.gd").new()
var life:=preload("res://valley/audio/life.gd").new()
var game: Node
var bank:=Bank.new()
var ear:=AudioListener3D.new()
var voices: Array[Point]=[]
var next_step: Dictionary={}
var next_beat:=0
var stride:=0
var amble:=0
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
	available=bank.load_reel(preload("res://valley/audio/life.wav"),"res://valley/audio/life.json")
	if not available:
		push_error("Cannot load life reel")
		return
	add_child(weather)
	weather.prepare()
	add_child(score)
	score.prepare()
	add_child(ear)
	ear.make_current()
	for i in LIMIT:
		var voice:=Point.new()
		add_child(voice)
		voices.append(voice)
	aspect=get_viewport().get_visible_rect().size.aspect()
	game.sounds.stopping.connect(silence)
	game.field.stepped.connect(footfall)
	game.flight.overhead.connect(flyover)
	for person: Node3D in game.places.life.people: person.stepped.connect(resident)

func flyover(p: Vector3,flock: bool,lead: Node3D) -> void:
	if audible(): life.sky(self,p,flock,lead)

func resident(p: Vector3) -> void:
	if audible(): life.walk(self,p)

func audible() -> bool:
	return available and game.sounds.enabled and not game.sounds.closing

func silence() -> void:
	weather.halt()
	score.halt()
	life.reset()
	for voice in voices: voice.stop()
	next_step.clear()
	next_beat=0

func cut_turn() -> void:
	for voice in voices:
		if voice.impact: voice.stop()
	game.sounds.cut_march()
	mute_until=Time.get_ticks_msec()+100

func nearby(key: StringName,p: Vector3,db: float,pitch: float,step:=false,follow: Node3D=null) -> bool:
	var offset:=Point.screen(game.view,p,aspect)
	var power: float=Point.gain(offset,game.view.size)*(1.-game.atlas)
	if power<.025: return false
	for v in voices:
		if v.playing: continue
		v.stream=bank.sample(key)
		v.theatre=false
		v.impact=step
		v.bus=&"SFX" if step else &"Ambience"
		v.pitch_scale=pitch
		v.level=db
		v.location=p
		v.follow=follow
		v.target(offset,power)
		v.play()
		emitted.emit(key,v)
		return true
	return false

func gallop(stage: DuelStage,old: float,time: float) -> void:
	if not audible() or absf(time-DuelStage.HIT)<.102: return
	# The two riders share the same stride and phase with their dust trails.
	# Never replay contacts from earlier frames after a stall.
	var first:=maxf(old,time-.09)-DuelStage.HIT
	var last:=time-DuelStage.HIT
	var key:=&"rider_snow" if game.frost>.58 else &"rider_road"
	for i in 2:
		var actor:=stage.riders[i]
		var a:=DuelStage.travel(first,actor.victor)/actor.STRIDE+actor.offset
		var b:=DuelStage.travel(last,actor.victor)/actor.STRIDE+actor.offset
		for k in 4:
			var beat:=DuelStage.Field.contact_phase(k)
			if floori(a-beat)==floori(b-beat): continue
			var x:=stage.lens.unproject_position(actor.global_position).x/stage.size.x*2.-1.
			var distance:=smoothstep(.36,1.3,absf(x))
			var level:=-3.5-rng.randf_range(.0,1.6)-distance*5.4-absf(last)*2.1
			if k%2: level-=2.6
			for voice in voices:
				if voice.playing: continue
				voice.stream=bank.sample(key)
				voice.impact=true
				voice.theatre=true
				voice.follow=null
				voice.bus=&"SFX"
				voice.pitch_scale=rng.randf_range(.82,1.057)
				voice.level=level
				voice.target(Vector2(.71*clampf(x,-1.,1.),.0),1.)
				voice.play()
				emitted.emit(key,voice)
				break
			break

func leave_duel() -> void:
	game.sounds.end_duel()
	for voice in voices:
		if voice.theatre: voice.stop()

func footfall(p: Vector3,_forward: Vector3,walker: StringName,kind: int) -> void:
	if not audible() or game.view.size>87. or game.atlas>.97 or game.session.visible: return
	var now:=Time.get_ticks_msec()
	if now<mute_until or now<next_beat: return
	var actor: String=STEPS[walker]
	if now<next_step.get(actor,0): return
	if game.frost>.58 and kind<=Surface.Terrain.ROCK: kind=5
	# A strategic march compresses a long route into seconds. Sample real
	# contacts across the column, with breathing room for the next attack.
	var gap: int=[71,68,94,151][stride] if actor=="rider" else (127 if actor=="guard" else [121,267,153,236][amble])
	var strength:=-6.7 if actor=="rider" else (-9.3 if actor=="guard" else -9.8)
	if actor=="camel" and amble%2==1: strength-=3.1
	if nearby(actor+"_"+GROUND[kind],p,strength+rng.randf_range(-2.,.75)-(2.6 if stride==1 and actor=="rider" else 0.),rng.randf_range(.928,1.057),true):
		if actor=="rider": stride=(stride+1)%4
		if actor=="camel": amble=(amble+1)%4
		next_step[actor]=now+gap+rng.randi_range(-14,21)
		next_beat=now+42
		life.equipment(self,p,walker)

func advance(dt: float) -> void:
	if not audible(): return
	weather.advance(dt,game,1.)
	score.advance(dt,game)
	aspect=get_viewport().get_visible_rect().size.aspect()
	if life.enabled and weather.active: life.tick(dt,self)
	for voice in voices:
		if voice.playing and not voice.theatre: voice.track(game.view,aspect,1.-game.atlas)
