extends "res://ui/sounds.gd"
## Player intent and outcomes stay legible even over the overview. Physical
## impacts on the visible ground are mixed by Soundscape independently.
const LEVELS:={
	"tap":-9.3,"page":-12.8,"coin":-12.6,"save":-9.3,"accord":-8.1,
	"horse":-11.2,"foot":-12.9,"build":-10.3,"muster":-8.1,"trade":-10.3,
	"pack":-9.9,"pitch":-9.1,"season":-11.1,"low":-8.3,"danger":-6.2,
	"rush":-5.7,"swing":-4.6,"clash":-.3,"drop":-6.8,"victory":-6.2,"defeat":-6.2}
const TUNED:=["accord","trade","build","pitch","low","danger","season","victory","defeat"]
const SCENE:=["rush","swing","clash","drop"]
const SHORT:=["tap","page","save"]
var bank:=preload("res://valley/audio/bank.gd").new()
var next: Dictionary={}
signal sounded(key: String)

func build_players() -> void:
	if not bank.load_reel(preload("res://valley/audio/signals.wav"),"res://valley/audio/signals.json"):
		push_error("Cannot load command reel")
		return
	for key: String in LEVELS:
		var choices:=AudioStreamRandomizer.new()
		choices.playback_mode=AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
		choices.random_pitch=1. if key in TUNED else (1.059 if key=="tap" else 1.032)
		choices.random_volume_offset_db=.67
		for take: AudioStreamWAV in bank.takes[key]: choices.add_stream(-1,take)
		var player:=AudioStreamPlayer.new()
		player.name=key
		player.stream=choices
		player.bus=&"UI" if key in SHORT else &"SFX"
		player.volume_db=LEVELS[key]
		player.max_polyphony=2 if not key in SCENE else 1
		players[key]=player
		add_child(player)

func play(key: String) -> void:
	if closing or not enabled: return
	var now:=Time.get_ticks_msec()
	if now<next.get(key,0): return
	# Reject repeated callbacks in one frame and overlapping musical attacks.
	var wait:=41 if key=="tap" else (235 if key in TUNED else 93)
	next[key]=now+wait
	players[key].play()
	sounded.emit(key)

func end_duel() -> void:
	for key: String in SCENE:
		players[key].stop()
		next.erase(key)
