extends Node
## Music follows the listener, never the simulation clock. Leave room for wind
## and visible sources between songs. A turn, save or camera cut cannot restart a tune.
const ALBUM:={
	&"shu":preload("res://valley/audio/shu.ogg"),
	&"grassland":preload("res://valley/audio/grassland.ogg"),
	&"high_summer":preload("res://valley/audio/high_summer.ogg"),
	&"willows":preload("res://valley/audio/willows.ogg"),
	&"winter_star":preload("res://valley/audio/winter_star.ogg"),
	&"spice":preload("res://valley/audio/spice.ogg"),
	&"watch":preload("res://valley/audio/watch.ogg")}
const TITLE:=&"shu"
const FIELD:=[&"grassland",&"high_summer",&"willows",&"winter_star",&"spice",&"watch"]
const SEASON:=[&"grassland",&"high_summer",&"willows",&"winter_star"]
var request:=&""
var active:=false
var player:=AudioStreamPlayer.new()
var rng:=RandomNumberGenerator.new()
var waiting:=.0
var current:=&""
var intro:=false
var started:=false
var recent: Array[StringName]=[]
var absence: Dictionary={}
var previous_mood:=&""
var power:=.0
var fading:=false
var played:=0
signal entered(track: StringName)

func prepare() -> void:
	name="Music"
	player.bus=&"Music"
	player.volume_db=-80.
	add_child(player)
	player.finished.connect(finished)

func halt() -> void:
	request=&""
	player.stop()
	power=.0
	waiting=.0
	started=false
	fading=false
	current=&""
	player.volume_db=-80.

func finished() -> void:
	if not started: return
	if not fading: waiting=rng.randf_range(6.,11.) if intro else rng.randf_range(18.,47.)
	current=&""
	power=.0
	fading=false

func mood(game: Node) -> StringName:
	var sim: RefCounted=game.march
	if sim.war or sim.realm.under_attack or sim.realm.defeated: return &"watch"
	var market: bool=sim.accords.trade
	for seat: Dictionary in sim.realm.lands.seats.values():
		if seat.war: return &"watch"
		market=market or seat.trade
	if market and (game.places.caravan.playing or sim.ambitions.chosen==sim.ambitions.TRADE):
		return &"spice"
	return SEASON[sim.season%4]

func next_piece(game: Node) -> StringName:
	if intro: return TITLE
	# Give new circumstances the first say. Otherwise favour the season and
	# neglected titles. Never repeat one of the last three, even after a load.
	var preferred:=mood(game)
	var changed:=preferred!=previous_mood
	previous_mood=preferred
	var choice:=&""
	var weights:=PackedFloat32Array()
	for key: StringName in FIELD:
		var gap: int=absence.get(key,0)
		if gap>=9 and gap>int(absence.get(choice,0)): choice=key
		var weight:=1.+.1*gap
		if key==preferred: weight+=4.
		if key==SEASON[game.march.season%4]: weight+=2.
		if key==&"watch" and preferred!=key: weight*=.3
		weights.append(.0 if key in recent else weight)
	if choice: return choice
	if changed and preferred not in recent: return preferred
	return FIELD[rng.rand_weighted(weights)]

func remember(key: StringName) -> void:
	if key==TITLE: return
	for cue: StringName in FIELD: absence[cue]=0 if cue==key else int(absence.get(cue,0))+1
	recent.push_front(key)
	if recent.size()>3: recent.pop_back()

func begin(key: StringName) -> void:
	current=key
	power=.0
	fading=false
	player.volume_db=-80.
	player.stream=ALBUM[key]
	player.play()
	played+=1
	remember(key)
	entered.emit(key)

func listen(key: StringName) -> void:
	if not active or key not in ALBUM: return
	request=key if key!=current else &""
	fading=request!=&"" and player.playing
	waiting=.0

func advance(dt: float,game: Node) -> void:
	if not active: return
	var front: bool=game.session.front
	if not started:
		started=true
		intro=front
		waiting=.186 if front else .47
	if intro!=front:
		request=&""
		intro=front
		fading=player.playing
		waiting=.356 if intro else 4.231
	if current==&"":
		waiting=maxf(.0,waiting-dt)
		if waiting>.0 or (not intro and game.march.encounter): return
		begin(request if request else next_piece(game))
		request=&""
	var wanted:=.0
	if not fading:
		wanted=db_to_linear(-5.1 if intro else -10.4)
		if game.session.visible and not intro and game.session.mode!=game.session.CREDITS: wanted*=.57
		if game.march.encounter:
			wanted*=.159 if game.battle_window.duels.stage else .39
		elif game.orders.open_book or game.diplomacy.visible: wanted*=.749
	var ease:=1.-exp(-dt*(7.73 if request and fading else 2.46 if fading else 3.69 if wanted<power else 1.6))
	power=lerpf(power,wanted,ease)
	player.volume_db=linear_to_db(maxf(.0001,power))
	if fading and power<=.0014:
		player.stop()
		current=&""
		fading=false
