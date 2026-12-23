extends Node
## Music follows the listener, never the simulation clock. Leave room for wind
## and visible sources between songs. A turn, save or camera cut cannot restart a tune.
const ALBUM:={
	&"shu":preload("res://valley/audio/shu.ogg"),
	&"grassland":preload("res://valley/audio/grassland.ogg")}
const TITLE:=&"shu"
const FIELD:=[&"grassland"]
var active:=false
var player:=AudioStreamPlayer.new()
var rng:=RandomNumberGenerator.new()
var waiting:=.0
var current:=&""
var intro:=false
var started:=false
var recent: Array[StringName]=[]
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
	player.stop()
	power=.0
	waiting=.0
	started=false
	fading=false
	current=&""
	player.volume_db=-80.

func finished() -> void:
	waiting=rng.randf_range(6.,11.) if intro else rng.randf_range(18.,47.)
	current=&""
	power=.0
	fading=false

func next_piece(_game: Node) -> StringName:
	if intro: return TITLE
	return FIELD[0]

func begin(key: StringName) -> void:
	current=key
	power=.0
	fading=false
	player.volume_db=-80.
	player.stream=ALBUM[key]
	player.play()
	played+=1
	if key!=TITLE:
		recent.push_front(key)
		if recent.size()>3: recent.pop_back()
	entered.emit(key)

func advance(dt: float,game: Node) -> void:
	if not active: return
	var front: bool=game.session.front
	if not started:
		started=true
		intro=front
		waiting=.186 if front else .47
	if intro!=front:
		intro=front
		fading=player.playing
		waiting=.356 if intro else 4.231
	if current==&"":
		waiting=maxf(.0,waiting-dt)
		if waiting>.0: return
		begin(next_piece(game))
	var wanted:=.0
	if not fading:
		wanted=db_to_linear(-5.1 if intro else -10.4)
		if game.session.visible and not intro: wanted*=.57
		if game.march.encounter:
			wanted*=.159 if game.battle_window.duels.stage else .39
		elif game.orders.open_book or game.diplomacy.visible: wanted*=.749
	var ease:=1.-exp(-dt*(2.46 if fading else 3.69 if wanted<power else 1.6))
	power=lerpf(power,wanted,ease)
	player.volume_db=linear_to_db(maxf(.0001,power))
	if fading and power<=.0014:
		player.stop()
		current=&""
		fading=false
