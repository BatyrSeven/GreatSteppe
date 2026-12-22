extends SceneTree
## Capture a named segment of the mix, before the device volume. In this test
## process only, lower the final output fader after the recording point.
var game: Node
var scene: Node
var tap:=AudioEffectCapture.new()
var out: String
var checks:=0
var errors:=0
var events: Dictionary={}
var called:=0
var wet_steps:=0
var rate:=0
var index:=0
var eye: Camera3D
var labels: Array[String]=[]

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool,msg: String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(msg)

func cue(key: StringName,_voice: AudioStreamPlayer3D) -> void:
	events[key]=events.get(key,0)+1

func contact(_p: Vector3,_d: Vector3,_w: StringName,kind: int) -> void:
	called+=1
	if kind==game.field.Terrain.WATER: wet_steps+=1

func start() -> void:
	tap.clear_buffer()
	events.clear()
	called=0
	wet_steps=0

func save(label: String,quiet:=false) -> Vector2:
	var data:=tap.get_buffer(tap.get_frames_available())
	var total:=Vector2.ZERO
	var peak:=.0
	var stream:=AudioStreamWAV.new()
	var pcm:=PackedByteArray()
	pcm.resize(data.size()*4)
	for i in data.size():
		var value:=data[i]
		peak=maxf(peak,maxf(absf(value.x),absf(value.y)))
		total+=value*value
		pcm.encode_s16(i*4,clampi(roundi(value.x*32767.),-32767,32767))
		pcm.encode_s16(i*4+2,clampi(roundi(value.y*32767.),-32767,32767))
	stream.stereo=true
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=rate
	stream.data=pcm
	expect(data.size()>rate*.18,label+" captured device frames")
	expect(peak<.86 and (peak<.0002 if quiet else peak>.0002),label+" silent or outside peak limit")
	expect(stream.save_to_wav(out+"/"+label+".wav")==OK,label+" stored audio")
	labels.append(label)
	total/=maxi(1,data.size())
	var rms:=Vector2(sqrt(total.x),sqrt(total.y))
	print("AUDIO ",label," frames ",data.size()," peak ",snappedf(peak,.00001)," RMS ",rms," contacts ",called," played ",events)
	return rms

func aim(center: Vector2,zoom: float,angle:=.0) -> void:
	eye.lock_zoom=false
	eye.scale_height=zoom
	eye.zoom_goal=zoom
	eye.yaw_goal=angle
	eye.bearing=angle
	eye.focus=center
	eye.goal=center
	eye.tilt=53.
	eye.tilt_goal=53.
	eye.aim()

func ear() -> void:
	var mark:=Vector2(-18.,-6.)
	var point: Vector3=game.field.support(mark)
	# Same input sample, same location, reverse the view. Also test the
	# centre and an offscreen sound source. The menu is closed throughout.
	for i in 4:
		aim(mark+Vector2([11.,11.,.0,61.][i],0.),16.,PI if i==1 else 0.)
		await create_timer(.17).timeout
		start()
		scene.bank.rng.seed=71
		scene.bank.previous.clear()
		var in_range: bool=scene.nearby(&"rider_timber",point,-3.,1.,true)
		expect(in_range==(i!=3),"Cull "+str(i))
		await create_timer(.58).timeout
		var pair:=save(["left","right","centre","distant"][i],i==3)
		if i==0: expect(pair.x>1.85*pair.y,"Left source")
		if i==1: expect(pair.y>1.85*pair.x,"Right source after half-turn")
		if i==2: expect(absf(pair.x-pair.y)<.01*pair.x,"Centred source")
		if i==3: expect(not events,"No off-screen trigger")

func march() -> void:
	game.places.caravan.playing=false
	var army: Node=game.columns
	game.march.nav.access(true)
	for case in [["timber",1,Vector2(-6.,0.)],["ford",1,Vector2(-12.,26.)],["foot",2,Vector2(-27.,0.)],
			["winter",2,Vector2(-35.,14.)],["mixed",1,Vector2(-6.,0.)]]:
		var label: String=case[0]
		var who: int=case[1]
		var a: Vector2=case[2]
		var b:=a+Vector2(16.,0.)
		game.winter=label=="winter"
		game.march.season=3 if game.winter else 0
		game.frost=float(game.winter)
		if label=="mixed": game.march.forces[who].foot=200
		game.march.forces[who].p=a
		army.refresh()
		aim((a+b)*.5,18.)
		await create_timer(.25).timeout
		start()
		game.march.forces[who].p=b
		var route: Dictionary=game.march.nav.travel(a,b,90.,game.winter)
		expect(route.has("path") and route.future.is_empty(),label+" calculated route")
		if not route.has("path"): continue
		print("AUDIO Route ",label," ",route.path)
		army.play_orders([{"actor":who,"path":route.path}])
		await create_timer(1.61).timeout
		save(label)
		var played:=0
		for key in events: played+=events[key]
		expect(army.active<0 and called>=9 and played<=17 and played>=4 and played<called,"Cadence "+label)
		if label in ["timber","mixed"]: expect(wet_steps==0,label+" stayed on bridge")
		match label:
			"timber": expect(events.has("rider_timber"),"Hooves on the bridge")
			"ford": expect(events.has("rider_water"),"Crossing the ford")
			"winter": expect(events.has("guard_snow"),"Snow step")
			"mixed":
				expect(army.columns[1].get_child_count()>=5,"Mixed company")
				var both:=[false,false]
				for key: String in events:
					if key.begins_with("guard_"): both[0]=true
					if key.begins_with("rider_"): both[1]=true
				expect(both[0] and both[1],"Both actors in mixed march")

func ambient() -> void:
	var beds: Node=scene.weather
	game.places.caravan.playing=false
	beds.active=true
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Ambience"),false)
	for entry in [
		["meadow",Vector2(-35.,-29.),0,18.,.0,4.7],
		["highsummer",Vector2(-35.,-29.),1,18.,.0,5.7],
		["autumn",Vector2(-35.,-29.),2,18.,.0,3.7],
		["hearth",Vector2(-24.,4.9),2,15.,.0,4.1],
		["water_right",Vector2(-8.,0.),0,16.,.0,3.6],
		["water_left",Vector2(-8.,0.),0,16.,PI,3.6],
		["shoals",Vector2(-4.,26.),0,13.,.0,4.6],
		["frost",Vector2(-4.,26.),3,13.,.0,5.4],
		["overview",Vector2.ZERO,3,183.,.0,2.5],
		["thaw",Vector2(-4.,26.),0,19.,.0,4.1]]:
		var label: String=entry[0]
		game.winter=entry[2]==3
		game.march.season=entry[2]
		aim(entry[1],entry[3],entry[4])
		if label in ["water_left","water_right"]: await create_timer(.89).timeout
		start()
		await create_timer(entry[5]).timeout
		var pair:=save(label)
		print("AUDIO Gains ",label," ",beds.gains," water pan ",beds.pans[0].pan)
		match label:
			"meadow": expect(beds.gains[beds.GRASS]>.9 and beds.gains[beds.RIVER]<.05,"Open steppe")
			"highsummer": expect(beds.gains[beds.CHIRR]>.94,"Summer insects")
			"autumn": expect(beds.gains[beds.CHIRR]<.003,"No autumn insects")
			"hearth": expect(beds.gains[beds.FIRE]>.71,"Living camp")
			"water_right": expect(pair.y>1.15*pair.x and beds.pans[0].pan>.5,"Right bank in actual stereo mix")
			"water_left": expect(pair.x>1.15*pair.y and beds.pans[0].pan<-.5,"Left bank in actual stereo mix")
			"shoals","thaw":
				expect(beds.gains[beds.RIPPLES]>.5 and beds.gains[beds.RIVER]>.8,"Flowing water")
				expect(beds.gains[beds.GALE]<.03,"Warm wind")
			"frost": expect(beds.gains[beds.GALE]>.92 and beds.gains[beds.RIPPLES]<.12,"Cold and muffled")
			"overview":
				expect(beds.gains[beds.GALE]<.01 and beds.gains[beds.RIVER]<.01,"Overview quiet")
				for i in range(1,beds.beds.size()): expect(not beds.beds[i].playing,"Rest at high altitude "+str(i))
	scene.silence()
	for player: AudioStreamPlayer in beds.beds: expect(not player.playing,"All layers stopped")

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.is_empty() or not args[0].is_valid_identifier():
		push_error("Pass session name after --")
		quit(2)
		return
	out=OS.get_environment("GREAT_STEPPE_QA_DIR")
	if not out: out=ProjectSettings.globalize_path("res://builds/")+args[0]
	DirAccess.make_dir_recursive_absolute(out)
	AudioServer.set_bus_volume_db(0,-42.)
	rate=int(AudioServer.get_mix_rate())
	game=load("res://valley/valley.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.sounds.enabled=true
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Ambience"),true)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"),true)
	eye=game.view
	scene=game.soundscape
	scene.rng.seed=1465
	scene.bank.rng.seed=33
	scene.emitted.connect(cue)
	game.field.stepped.connect(contact)
	tap.buffer_length=32.
	index=AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0,tap)
	print("AUDIO Device ",AudioServer.get_driver_name()," ",rate," Hz latency ",AudioServer.get_output_latency()," buses ",AudioServer.bus_count," effects ",index)
	expect(index==1 and scene.available and scene.ear.is_current(),"Active limiter, reel and listener")
	await create_timer(.25).timeout
	match args[1] if args.size()>1 else "steps":
		"steps":
			await ear()
			await march()
		"ambience": await ambient()
		_: expect(false,"Unknown sequence")
	expect(tap.get_discarded_frames()==0,"No discarded samples")
	AudioServer.remove_bus_effect(0,index)
	await game.sounds.drain()
	print("Mixer ",checks," checks, ",errors," failed, ",labels.size()," clips")
	quit(0 if not errors else 1)
