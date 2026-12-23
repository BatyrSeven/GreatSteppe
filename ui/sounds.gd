extends Node

const RATE:=32000
const EVENTS := {
	"tap":[[0,560,0.045,0.21,0.20],[0.014,345,0.05,0.10,0.1]],
	"horse":[[0,154,0.09,0.37,0.20],[0.059,214,0.085,0.29,0.30],[0.18,137,0.10,0.4,0.22],[0.24,190,0.09,0.29,0.25]],
	"foot":[[0,93,0.14,0.37,0.50],[0.17,112,0.16,0.33,0.55]],
	"clash":[[0,146,.21,.30,.47],[.006,1274,.28,.18,.23],[.014,2167,.36,.10,.05],[.05,534,.40,.12,.17]],
	"accord":[[0,293.66,0.55,0.20,0.02],[0.08,440,0.51,0.18,0.02],[0.17,587.33,0.65,0.21,0.01]],
	"season":[[0,220,0.51,0.21,0.02],[0.12,329.63,0.56,0.2,0.02]],
	"coin":[[0,1108,0.17,0.12,0.05],[0.06,1477,0.27,0.13,0.01]],
	"low":[[0,196,0.33,0.23,0.08],[0.095,146.83,0.45,0.25,0.04]]
}
var players: Dictionary={}
var enabled:=true
var closing:=false
var quiet:=false
signal stopping
signal drained
var rng:=RandomNumberGenerator.new()

func _ready() -> void:
	var config:=ConfigFile.new()
	if config.load("user://sound.cfg")==OK: enabled=config.get_value("audio","enabled",true)
	build_players()

func build_players() -> void:
	rng.seed=9887
	for key: String in EVENTS:
		var player:=AudioStreamPlayer.new()
		player.stream=synthesize(EVENTS[key])
		player.bus=&"UI" if key=="tap" else &"SFX"
		player.max_polyphony=2
		players[key]=player
		add_child(player)

func synthesize(notes: Array) -> AudioStreamWAV:
	var frames:=PackedFloat32Array()
	for n: Array in notes:
		var offset:=roundi(n[0]*RATE)
		var length:=roundi(n[2]*RATE)
		frames.resize(maxi(frames.size(),offset+length))
		var noise:=0.0
		for j in length:
			var phase:=float(j)/length
			var attack:=minf(1.0,j/65.0)
			var envelope:=attack*exp(-5.5*phase)*(1.0-phase)
			var t: float=TAU*n[1]*j/RATE
			noise=lerpf(noise,rng.randf_range(-1,1),0.63)
			var tone:=sin(t)+0.38*sin(2.002*t)+0.2*sin(3.01*t)
			frames[offset+j]+=n[3]*envelope*lerpf(tone,noise*1.8,n[4])
	var pcm:=PackedByteArray()
	pcm.resize(frames.size()*2)
	for i in frames.size(): pcm.encode_s16(i*2,roundi(clampf(frames[i],-0.8,0.8)*32767))
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=RATE
	stream.data=pcm
	return stream

func play(key: String) -> void:
	if closing or not enabled: return
	var player: AudioStreamPlayer=players[key]
	player.pitch_scale=rng.randf_range(0.96,1.04)
	player.play()

func cut_march() -> void:
	for key in ["horse","foot"]: players[key].stop()

func drain() -> void:
	if quiet: return
	if closing:
		await drained
		return
	closing=true
	stopping.emit()
	for p: AudioStreamPlayer in players.values(): p.stop()
	# Stop reaches the audio thread at a mix boundary. Leave time for old
	# voices to retire and the main thread to release their playback objects.
	var latency:=clampf(AudioServer.get_output_latency(),.0,.15)
	var until:=Time.get_ticks_msec()+120+ceili(latency*1000.)
	var tree:=get_tree()
	while Time.get_ticks_msec()<until: await tree.process_frame
	await tree.process_frame
	quiet=true
	drained.emit()

func toggle() -> void:
	if closing: return
	enabled=not enabled
	if not enabled:
		stopping.emit()
		for p: AudioStreamPlayer in players.values(): p.stop()
	else: play("accord")
	var config:=ConfigFile.new()
	config.set_value("audio","enabled",enabled)
	config.save("user://sound.cfg")
