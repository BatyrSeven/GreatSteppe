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

func villagers(stage: Node) -> void:
	var bank: RefCounted=stage.bank
	var life: RefCounted=stage.life
	var hashes: Dictionary={}
	var total:=0
	for key: StringName in [&"flock",&"bleat",&"snort",&"whinny",&"merchant",&"bridle",&"yoke",
			&"wheel",&"banner",&"smith",&"song",&"cranes",&"eagle",&"sandal"]:
		expect(bank.takes.has(key) and bank.takes[key].size()>=2,"Variants of "+key)
		for clip: AudioStreamWAV in bank.takes[key]:
			var data:=clip.data
			total+=data.size()
			var h:=HashingContext.new()
			h.start(HashingContext.HASH_SHA256)
			h.update(data)
			hashes[h.finish().hex_encode()]=true
			expect(clip.mix_rate==48000 and not data.decode_s16(0) and not data.decode_s16(data.size()-2),"PCM ramp "+key)
		var previous: AudioStreamWAV
		var same:=0
		for i in 32:
			var sample: AudioStreamWAV=bank.sample(key)
			if previous==sample: same+=1
			previous=sample
		expect(same==0,"No repeat "+key)
	expect(total==preload("res://valley/audio/life.wav").data.size() and hashes.size()==48,"No gaps or copies")
	print("Livelihood PCM ",hashes.size()," takes ",total," bytes")
	demo.sounds.enabled=true
	demo.places.caravan.playing=false
	demo.atlas=.0
	var eye: Camera3D=demo.view
	eye.bearing=.0
	eye.tilt=53.
	eye.scale_height=12.
	eye.focus=Vector2(-18.,7.)
	eye.aim()
	stage.aspect=1.78
	stage.weather.active=true
	stage.weather.sample(demo)
	life.tick(.5,stage)
	expect(life.present(stage) and life.due.has(&"flock"),"Inhabited camp in shot")
	life.due[&"flock"]=.0
	for k: StringName in life.INTERVALS:
		if k!=&"flock": life.after[k]=INF
	var arrivals: Array=[]
	var record:=func(k: StringName,v: AudioStreamPlayer3D) -> void: arrivals.append([k,v.bus])
	stage.emitted.connect(record)
	for i in 100: life.tick(.111,stage)
	expect(arrivals.size()==1 and arrivals[0][0] in [&"flock",&"bleat"] and arrivals[0][1]==&"Ambience","Cooldown holds through 11 seconds")
	var sheep: Node3D=demo.places.flocks[9]
	sheep.populate(0)
	life.tick(.22,stage)
	expect(not life.due.has(&"flock") and not life.points.has(&"flock"),"Empty pasture")
	sheep.populate(demo.march.realm.livestock[9])
	life.tick(.22,stage)
	expect(life.points.has(&"flock") and arrivals.size()==1,"Restoring livestock cannot bypass interval")
	sheep.pack(true)
	life.tick(.22,stage)
	expect(not life.due.has(&"flock") and not life.points.has(&"flock"),"No grazing in transit")
	sheep.pack(false)
	demo.atlas=1.
	demo.flight.overhead.emit(Vector3(-18.,3.,7.),true,null)
	expect(not life.present(stage) and arrivals.size()==1,"Atlas blocks fly-by")
	demo.atlas=.0
	demo.flight.overhead.emit(Vector3(-18.,3.,7.),true,null)
	expect(arrivals.size()==2 and arrivals.back()[0]==&"cranes","Low fly-by")
	eye.focus=Vector2(48.,-6.)
	eye.aim()
	var works: RefCounted=demo.places.life
	var potter: Node3D
	for actor: Node3D in works.people:
		if actor.site==8 and actor.job==&"Wheel": potter=actor
	for blockade: bool in [false,true]:
		demo.march.realm.craft_blocked=blockade
		potter.visible=works.at_work(potter,demo.places,demo.march.realm,.0)
		life.locate(stage)
		expect(life.points.has(&"wheel")!=blockade,"Wheel follows closure "+str(blockade))
	demo.march.realm.craft_blocked=false
	stage.emitted.disconnect(record)
	stage.silence()
	stage.weather.active=false
	expect(not life.after and not life.due,"Drain returns to quiet")

func commands() -> void:
	var sound: Node=demo.sounds
	var total:=0
	var hashes: Dictionary={}
	expect(sound.players.size()==21,"A player for every command")
	for key: String in sound.players:
		var node: AudioStreamPlayer=sound.players[key]
		var variations:=node.stream as AudioStreamRandomizer
		expect(variations!=null and variations.playback_mode==AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS,"No repeats "+key)
		expect(node.bus==(&"UI" if key in ["tap","page","save"] else &"SFX"),"Routes "+key)
		expect(variations.streams_count>=3,"Three takes "+key)
		if key in sound.TUNED: expect(variations.random_pitch==1.,"Fixed musical pitch "+key)
		for i in variations.streams_count:
			var sample:=variations.get_stream(i) as AudioStreamWAV
			var data:=sample.data
			expect(not sample.stereo and sample.mix_rate==48000 and data.decode_s16(0)==0 and data.decode_s16(data.size()-2)==0,"Signal format "+key)
			var h:=HashingContext.new()
			h.start(HashingContext.HASH_SHA256)
			h.update(data)
			hashes[h.finish().hex_encode()]=true
			total+=data.size()
	print("Signals PCM ",hashes.size()," takes ",total," bytes")
	expect(hashes.size()==69 and total==preload("res://valley/audio/signals.wav").data.size(),"No gap or duplicate commands")
	var commands_heard: Array=[]
	var hear:=func(key: String) -> void: commands_heard.append(key)
	sound.sounded.connect(hear)
	for n in 6: sound.play("coin")
	expect(commands_heard==["coin"],"Throttle double receives")
	sound.enabled=false
	sound.play("page")
	sound.enabled=true
	expect(not sound.players.page.playing,"Muted page turn")
	sound.sounded.disconnect(hear)

func score(stage: Node) -> void:
	var music: Node=stage.score
	expect(music.player.bus==&"Music" and not music.player.playing,"Score waits for front or campaign")
	var paths: Dictionary={}
	var total:=.0
	for key: StringName in music.ALBUM:
		var clip: AudioStreamOggVorbis=music.ALBUM[key]
		expect(not clip.loop and clip.get_length()>90.,"Complete non-looping piece "+key)
		paths[clip.resource_path]=true
		total+=clip.get_length()
	print("Album ",paths.size()," titles, ",total," seconds")
	expect(paths.size()==music.FIELD.size()+1 and not music.TITLE in music.FIELD,"Distinct title and campaign cues")
	music.active=true
	demo.session.front=true
	music.advance(.31,demo)
	expect(music.player.playing and music.current==music.TITLE,"Title cue")
	music.advance(2.,demo)
	demo.session.front=false
	music.advance(.2,demo)
	expect(music.fading and music.power>.2 and music.current==music.TITLE,"Taper opening phrase")
	music.advance(2.5,demo)
	expect(not music.player.playing and music.waiting>4.,"Leave space for a new game")
	music.advance(5.,demo)
	var opening: StringName=music.current
	expect(opening in music.FIELD and music.player.playing,"Play over new game")
	stage.cut_turn()
	expect(opening==music.current and music.player.playing,"Skip never cuts music")
	stage.silence()
	music.active=false
	expect(not music.started and not music.current and not music.player.playing,"Reset the player")
	stage.mute_until=0

func sequence(stage: Node) -> void:
	var music: Node=stage.score
	var sim: RefCounted=demo.march
	var campaign_rng: Array=[sim.duel_rng.state,sim.council_rng.state]
	var counts: Dictionary={}
	var phrases: Dictionary={}
	var repeats:=0
	var maximum:=0
	music.recent.clear()
	music.absence.clear()
	music.previous_mood=&""
	music.rng.seed=8301
	var caravan: Node=demo.places.caravan
	for season in 4:
		sim.season=season
		expect(music.next_piece(demo)==music.SEASON[season],"Season "+str(season))
	caravan.playing=true
	sim.accords.trade=true
	expect(music.next_piece(demo)==&"spice","Caravan and contract")
	sim.realm.lands.seats[12].war=true
	expect(music.next_piece(demo)==&"watch","Threat to a district")
	sim.realm.lands.seats[12].war=false
	for i in 20000:
		sim.season=i/5
		sim.war=i%29<3
		sim.accords.trade=not sim.war and (i%13)<6
		var piece: StringName=music.next_piece(demo)
		counts[piece]=counts.get(piece,0)+1
		if piece in music.recent: repeats+=1
		music.remember(piece)
		phrases[",".join(music.recent)]=true
		maximum=maxi(maximum,music.absence.values().max())
	print("Repertoire 20000 draws ",counts," longest gap ",maximum," sequences ",phrases.size())
	expect(counts.size()==6 and counts.values().min()>=1600,"Frequent changes cannot starve a cue")
	expect(not repeats and maximum<=13,"Exclude last three songs and bound gaps")
	expect(phrases.size()>100 and music.TITLE not in counts,"Variety and no title during play")
	expect([sim.duel_rng.state,sim.council_rng.state]==campaign_rng,"No effect on battle or council RNG")
	caravan.playing=false
	sim.campaign(1465)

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
	villagers(demo.soundscape)
	commands()
	score(demo.soundscape)
	sequence(demo.soundscape)
	await cut(demo.soundscape)
	print("Listening: ",checks," checks, ",failures," failed")
	quit(1 if failures else 0)
