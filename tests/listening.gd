extends SceneTree
## Offline integrity and routing tests. These do not attest to a listening session.
var demo: Node
var checks:=0
var failures:=0
var triggered:=0

func _initialize() -> void:
	call_deferred("test")

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		push_error(why)
		failures+=1

func bank_checks(stage: Node) -> void:
	var bank: RefCounted=stage.bank
	expect(stage.available and stage.voices.size()==14 and stage.ear.is_current(),"Ready listener and voice budget")
	var total:=0
	var count:=0
	for walker in ["rider","guard","camel"]:
		for floor_name: String in stage.GROUND:
			var key: StringName=walker+"_"+floor_name
			expect(bank.takes.has(key) and bank.takes[key].size()==6,"Six "+key)
			var hashes: Dictionary={}
			for clip: AudioStreamWAV in bank.takes[key]:
				expect(clip.mix_rate==48000 and clip.format==AudioStreamWAV.FORMAT_16_BITS and not clip.stereo,"Source format")
				expect(clip.get_length()>.25 and clip.get_length()<.5,"Short sample")
				var data:=clip.data
				var ctx:=HashingContext.new()
				ctx.start(HashingContext.HASH_SHA256)
				ctx.update(data)
				hashes[ctx.finish().hex_encode()]=true
				expect(not data.decode_s16(0) and not data.decode_s16(data.size()-2),"No hard start or end")
				count+=1
				total+=data.size()
			expect(hashes.size()==6,"Different recordings "+key)
			var last:=0
			var repeats:=0
			for i in 100:
				var sampled: AudioStreamWAV=bank.sample(key)
				if last==sampled.get_instance_id(): repeats+=1
				last=sampled.get_instance_id()
			expect(repeats==0,"No immediate repeat "+key)
	print("Footfall PCM ",count," variants ",total," bytes")
	expect(total==preload("res://valley/audio/footfalls.wav").data.size() and count==108,"Exact length including last sample")
	var before: int=bank.takes.size()
	expect(not bank.load_reel(AudioStreamWAV.new(),"res://valley/audio/footfalls.json") and bank.takes.size()==before,"Reject mismatch without losing valid sounds")

func valley_air(stage: Node) -> void:
	var beds: Node=stage.weather
	expect(beds.beds.size()==7,"Seven atmospheric layers")
	for i in beds.beds.size():
		var layer: AudioStreamPlayer=beds.beds[i]
		var stream: AudioStreamOggVorbis=layer.stream
		expect(stream.loop and stream.loop_offset==.0 and stream.get_length()>18.,"Long joined loop")
		expect(layer.bus==beds.BUSES[i],"Route "+str(i))
	for name in [&"Water",&"Hearth"]:
		var idx:=AudioServer.get_bus_index(name)
		expect(AudioServer.get_bus_send(idx)==&"Ambience" and AudioServer.get_bus_effect(idx,0) is AudioEffectPanner,"Shared area positioning")
	var cam: Camera3D=demo.view
	cam.preset(0,true)
	beds.active=true
	cam.focus=Vector2(-24.,4.9)
	cam.aim()
	beds.advance(1.,demo,1.)
	expect(beds.fire>.7 and beds.water<.01,"Fire at a settled camp")
	expect(demo.march.pack(),"Can pack")
	demo.places.update_camp(demo.march.realm,demo.field,demo.scenery)
	beds.advance(2.,demo,1.)
	expect(beds.fire<.001 and not beds.beds[beds.FIRE].playing,"Packed camp has no fire")
	cam.focus=Vector2(-6.,0.)
	cam.bearing=.0
	cam.aim()
	beds.advance(1.,demo,1.)
	expect(beds.water>.61 and beds.pans[0].pan>.44,"Water to the right")
	cam.bearing=PI
	cam.aim()
	beds.advance(1.,demo,1.)
	expect(beds.pans[0].pan<-.44,"Rotate over the river")
	cam.scale_height=13.
	cam.focus=Vector2(-4.,26.)
	cam.aim()
	beds.advance(2.,demo,1.)
	var unfrozen: float=beds.gains[beds.RIPPLES]
	demo.frost=1.
	beds.advance(2.,demo,1.)
	print("Open ford ",unfrozen," winter ",beds.gains[beds.RIPPLES])
	expect(unfrozen>.5 and beds.gains[beds.RIPPLES]<unfrozen*.15,"Much less water noise under ice")
	demo.frost=.0
	demo.march.campaign(1465)
	demo.places.update_camp(demo.march.realm,demo.field,demo.scenery)
	stage.silence()
	beds.active=false
	for player: AudioStreamPlayer in beds.beds: expect(not player.playing,"Ambient drain")

func cut(stage: Node) -> void:
	var cam: Camera3D=demo.view
	demo.places.caravan.playing=false
	cam.preset(0,true)
	var at: Vector3=demo.field.support(cam.focus)
	stage.emitted.connect(func(_k: StringName,_v: AudioStreamPlayer3D) -> void: triggered+=1)
	demo.sounds.enabled=true
	demo.atlas=.0
	demo.field.footfall(at,Vector3.RIGHT,&"Rider")
	expect(triggered==1,"Audible hoof")
	demo.sounds.play("horse")
	demo.sounds.play("foot")
	stage.cut_turn()
	expect(not demo.sounds.players.horse.playing and not demo.sounds.players.foot.playing,"Skip interrupts motion cues")
	for voice: AudioStreamPlayer3D in stage.voices: expect(not voice.playing,"Skip cuts active step")
	demo.field.footfall(at,Vector3.RIGHT,&"Guard")
	expect(triggered==1,"No step tail from skipped turn")
	stage.mute_until=0
	stage.next_beat=0
	demo.atlas=1.
	demo.field.footfall(at,Vector3.RIGHT,&"Guard")
	expect(triggered==1,"Atlas is quiet")
	demo.atlas=.0
	demo.sounds.enabled=false
	demo.field.footfall(at,Vector3.RIGHT,&"Guard")
	expect(triggered==1,"Muted")
	demo.sounds.enabled=true
	demo.field.footfall(at,Vector3.RIGHT,&"Guard")
	expect(triggered==2,"Resume")
	await demo.sounds.drain()
	for voice: AudioStreamPlayer3D in stage.voices: expect(not voice.playing,"Drain all voices")

func test() -> void:
	demo=load("res://valley/valley.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	await process_frame
	var master:=AudioServer.get_bus_index(&"Master")
	expect(master==0 and AudioServer.get_bus_effect_count(master)>=1,"Master effect")
	var guard: AudioEffect=AudioServer.get_bus_effect(master,0)
	expect(guard is AudioEffectHardLimiter and guard.ceiling_db<=-1.5,"Peak headroom")
	for group in [&"UI",&"SFX",&"Ambience",&"Music"]:
		var id:=AudioServer.get_bus_index(group)
		expect(id>0 and AudioServer.get_bus_send(id)==&"Mix","Bus "+str(group))
	bank_checks(demo.soundscape)
	valley_air(demo.soundscape)
	await cut(demo.soundscape)
	print("Listening: ",checks," checks, ",failures," failed")
	quit(1 if failures else 0)
