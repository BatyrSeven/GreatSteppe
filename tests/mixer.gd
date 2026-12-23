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
var contact_level:=0.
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
	scene.life.enabled=false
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

func inhabited() -> void:
	var life: RefCounted=scene.life
	var trail: Node=game.flight
	var camels: Node=game.places.caravan
	camels.playing=false
	trail.locked=true
	life.rng.seed=89
	scene.weather.active=true
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Ambience"),false)
	# Shorten only the wait for a cue, not its envelope or its spatial rules.
	for place in [
			["lamb",&"flock",Vector2(-18.,7.),3.8],
			["tents",&"banner",Vector2(-24.,4.9),3.2],
			["horse",&"horse",Vector2(-11.,8.),4.6],
			["potter",&"wheel",Vector2(48.,-6.),3.4],
			["smithy",&"smith",Vector2(23.,-9.),4.3],
			["grove",&"song",Vector2(-4.,26.),3.9]]:
		var label: String=place[0]
		var key: StringName=place[1]
		life.quiet=INF
		aim(place[2],16.)
		await create_timer(.75).timeout
		start()
		expect(life.scores.has(key),label+" in view "+str(life.points))
		for k: StringName in life.INTERVALS: life.after[k]=INF
		life.after[key]=.0
		life.due[key]=life.elapsed+.42
		life.quiet=.0
		await create_timer(place[3]).timeout
		save(label)
		if key==&"flock": expect(events.has("bleat") or events.has("flock"),"Sheep heard")
		elif key==&"horse": expect(events.has("whinny") or events.has("snort"),"Idle horse heard")
		else: expect(events.get(key,0)==1,label+" once")
	life.quiet=INF
	var farm:=game.places.center(7) as Vector3
	aim(Vector2(farm.x,farm.z-1.),15.)
	await create_timer(.76).timeout
	for figure: Node3D in game.places.life.people:
		if figure.site==7 and figure.job==&"Grain": figure.pose(.08)
	start()
	await create_timer(3.66).timeout
	save("bread")
	expect(events.get("sandal",0)>=4,"Baker walks across field")
	for group: bool in [true,false]:
		var which:="cranes" if group else "eagle"
		trail.seconds=29.
		trail.north=true
		trail.migration=1.
		var p: Vector3=trail.passage(0,0,29.,true).origin if group else trail.soar(0,29.).origin
		aim(Vector2(p.x,p.z-p.y/tan(deg_to_rad(53.))),21.)
		await create_timer(.73).timeout
		start()
		trail.calls=.29
		trail.locked=false
		await create_timer(.89).timeout
		var follows:=false
		for voice: AudioStreamPlayer3D in scene.voices:
			if voice.playing and is_instance_valid(voice.follow) and voice.follow.is_visible_in_tree():
				follows=voice.location.distance_to(voice.follow.global_position)<1.
		expect(follows,"Source moves with "+which)
		await create_timer(3.21 if group else 2.63).timeout
		save(which)
		trail.locked=true
		expect(events.get(which,0)==1,which+" overhead")
	life.after.clear()
	aim(Vector2(-7.,.0),17.)
	camels.distance=game.field.trail.get_closest_offset(Vector2(-14.,0.))
	camels.pose()
	await create_timer(.81).timeout
	start()
	camels.playing=true
	await create_timer(4.31).timeout
	camels.playing=false
	save("camel")
	expect(events.get("merchant",0)>=2 and called>8,"Trading caravan bell with feet")
	aim(Vector2(-16.,7.),16.)
	expect(game.march.pack(),"Packed")
	game.places.update_camp(game.march.realm,game.field,game.scenery)
	game.columns.refresh()
	await create_timer(.74).timeout
	start()
	var haul: Dictionary=game.march.commit(Vector2(-11.,7.))
	game.columns.play_orders([haul])
	await create_timer(2.68).timeout
	save("axle")
	expect(events.has("yoke") and called>=3,"Wagon turns with draught animals")
	expect(not events.has("bleat") and not events.has("flock"),"Packed camp")
	game.march.choose(1)
	game.columns.refresh()
	await create_timer(.4).timeout
	start()
	var charge: Dictionary=game.march.commit(Vector2(-23.,8.))
	game.columns.play_orders([charge])
	await create_timer(1.91).timeout
	save("bridle")
	expect(events.has("bridle") and called>=3,"Tack with hooves")
	scene.silence()

# Isolate a specific workshop on a warm day. Only the initial placement
# is prepared. The regular F6 peace action lifts the blockade. No timers,
# attenuation or samples are altered for the workers' return.
func supply() -> void:
	const March=preload("res://valley/march.gd")
	var m: RefCounted=game.march
	m.campaign(771)
	m.accords.annex(m,true)
	m.sync_access()
	var seat: Dictionary=m.realm.lands.seats[27]
	seat.known=true
	seat.war=true
	var enemy: Dictionary=March.Patrols.deploy(m,seat)
	if enemy.is_empty():
		expect(false,"No patrol available at the test start")
		return
	enemy.p=March.Villages.gates[8]
	game.session.restore_scene({})
	game.select(-1)
	game.orders.updated()
	game.sync()
	game.flight.locked=true
	game.places.caravan.playing=false
	scene.weather.active=true
	scene.life.rng.seed=89
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Ambience"),false)
	var kiln: MeshInstance3D=game.places.art.kilns[6]
	var point: Vector3=game.places.center(8)
	aim(Vector2(point.x,point.z-1.4),16.)
	await create_timer(1.15).timeout
	expect(m.realm.controls(6) and m.number(enemy)==100 and enemy.source==27,"Shynar patrol before the kilns")
	if not March.Villages.closed(m.realm,8,m):
		expect(false,"Raiding column at the village gate")
		return
	expect(kiln.material_override==game.places.art.cold and scene.weather.fire==.0,"Cold and quiet kiln")
	expect(not scene.life.scores.has(&"wheel"),"Workshop is not an audible point")
	start()
	await create_timer(4.9).timeout
	save("interrupted")
	expect(not events.has(&"wheel"),"No potter at the closed workshop")
	expect(root.get_texture().get_image().save_png(out+"/interrupted.png")==OK,"Capture the gate")
	game.land_window.open(27)
	expect(game.land_window.visible and game.land_window.active==27,"Open F6 at the attacking clan")
	await create_timer(.36).timeout
	start()
	game.land_window.run("peace")
	await create_timer(1.36).timeout
	game.land_window.close()
	await create_timer(1.6).timeout
	save("lifted")
	expect(not seat.war and not March.Villages.closed(m.realm,8,m),"Settlement reopens after F6")
	expect(kiln.material_override!=game.places.art.cold and scene.weather.fire>.20,"Kiln glowing and audible again")
	var played: int=events.get("wheel",0)
	start()
	await create_timer(6.2).timeout
	save("resumed")
	expect(scene.life.scores.has(&"wheel"),"Workshop audible after peace")
	expect(events.get("wheel",0)+played==1,"One wheel sound after peace")
	expect(root.get_texture().get_image().save_png(out+"/resumed.png")==OK,"Capture the kiln")
	# Keep the very same lit kiln, then turn the listener through 180 degrees.
	# Measure the campaign mix, including the wind on the other side.
	scene.life.enabled=false
	var beds: Node=scene.weather
	var source: Vector3=beds.fire_at
	var edge:=Vector2(source.x-6.8,source.z)
	for i in 2:
		var label: String=["kiln_right","kiln_left"][i]
		aim(edge,14.,PI*i)
		await create_timer(1.15).timeout
		start()
		await create_timer(3.6).timeout
		var pair:=save(label)
		var pan: float=beds.pans[1].pan
		print("AUDIO Kiln ",label," position ",beds.fire_at," gain ",beds.gains[beds.FIRE]," pan ",pan)
		expect(source.is_equal_approx(beds.fire_at) and beds.gains[beds.FIRE]>.38,"Same audible kiln after camera turn")
		if i==0: expect(pan>.5 and pair.y>pair.x*1.07,"Hot coals on the right")
		else: expect(pan<-.5 and pair.x>pair.y*1.07,"Same fire on the left")
		expect(root.get_texture().get_image().save_png(out+"/"+label+".png")==OK,"Capture the camera bearing")
	scene.silence()

func order_sound(key: String) -> void:
	events[key]=events.get(key,0)+1
	if key in ["rush","swing","clash","drop"]:
		var t: float=game.battle_window.duels.elapsed
		print("AUDIO Joust ",key," ",snappedf(t,.0001)," Master frame ",tap.get_frames_available())
		if key=="clash":
			expect(t>=1.53 and t<1.66,"Impact crosses contact")
			contact_level=scene.weather.gains[scene.weather.RIVER]
			print("AUDIO River under duel ",contact_level)
			expect(contact_level<.245,"Pull the river back during a duel")
		if key=="drop": expect(t>=2.699 and t<2.83,"Lance hits the ground")

func confirm_orders() -> void:
	var hub: RefCounted=game.orders.center_card
	var menu: Node=game.session
	var sim: RefCounted=game.march
	menu.saves.folder=out+"/archives"
	var caravan: Node3D=game.places.caravan
	caravan.playing=false
	aim(Vector2(-24.,4.),18.)
	await create_timer(.61).timeout
	start()
	var control: Button=game.orders.end_turn
	for i in 6:
		control.button_down.emit()
		await create_timer(.137+.022*i).timeout
	game.orders.book()
	await create_timer(.74).timeout
	game.orders.book()
	menu.quick_save()
	await create_timer(1.33).timeout
	save("paper")
	expect(events.get("tap",0)==6 and events.has("save") and events.has("page"),"Button, chronicle and save")
	expect(FileAccess.file_exists(menu.saves.path(0)),"Quick save to private capture area")
	start()
	game.select(9)
	hub.relocate()
	await create_timer(2.28).timeout
	expect(sim.realm.packed,"Pack camp")
	hub.relocate()
	await create_timer(2.35).timeout
	expect(not sim.realm.packed,"Settle camp")
	save("camp")
	expect(events.has("pack") and events.has("pitch"),"Canvas and stakes")
	start()
	hub.buy(9,sim.Homes.TENT)
	await create_timer(2.37).timeout
	hub.buy(9,sim.Homes.FOOT)
	await create_timer(2.19).timeout
	save("recruit")
	expect(events.has("build") and events.has("muster"),"Workshop and muster")
	start()
	game.diplomacy.open()
	await create_timer(.53).timeout
	game.diplomacy.negotiate("gift")
	await create_timer(1.41).timeout
	game.diplomacy.negotiate("trade")
	await create_timer(2.23).timeout
	save("deal")
	expect(sim.accords.trade and events.has("coin") and events.has("accord"),"Gift and trade")
	game.diplomacy.close()
	aim(Vector2(1.,.0),24.)
	await create_timer(.74).timeout
	start()
	game.orders.choose(1)
	game.orders.hire()
	await create_timer(2.2).timeout
	save("escort")
	expect(sim.freight.guard==1 and events.has("accord"),"Guard signed on")
	start()
	game.orders.next_season()
	await create_timer(5.68).timeout
	save("turn")
	expect(sim.season==1 and events.has("season"),"Continue to summer")
	expect(sim.previous_budget.freight.fee>0 and events.get("trade",0)==1,"Delivery pays and sounds once")

func engagement(index: int) -> void:
	var fight: Control=game.battle_window
	var orders: Node=game.orders
	var leave_early:=index==2
	orders.confirm("reset")
	orders.accept()
	game.places.caravan.playing=false
	game.winter=index==1
	game.frost=float(game.winter)
	game.march.season=3 if game.winter else 0
	aim(Vector2(1.,-1.),27.)
	await create_timer(.63).timeout
	start()
	orders.choose(1)
	game.command_window.open()
	game.command_window.appoint(0)
	game.march.treaty(true)
	game.march.duel_rng.seed=[3,1,8][index]
	await create_timer(.82).timeout
	orders.join(2)
	await create_timer(2.48).timeout
	save(["rally","snow_rally","last_rally"][index])
	expect(events.has("horse") and events.has("danger") and fight.panel!=null,"Ride to encounter")
	if not fight.panel: return
	var duel: RefCounted=fight.duels
	duel.open()
	await create_timer(.45).timeout
	start()
	duel.confirm()
	expect(duel.stage!=null,"Riders on stage")
	if leave_early:
		await create_timer(.53).timeout
		fight.shortcut(KEY_SPACE)
		expect(not game.sounds.players.rush.playing,"Skip stops gallop")
		for voice: AudioStreamPlayer3D in scene.voices:
			if voice.theatre: expect(not voice.playing,"Skip stops both horses")
	await create_timer(2.89 if leave_early else 5.55).timeout
	save(["steel","snow_duel","skip"][index])
	expect(duel.mode==0 and events.has("rush"),"Duel returned to tactics")
	if leave_early:
		expect(not events.has("clash") and not events.has("swing") and not events.has("drop"),"No late jab on skip")
	else:
		expect(events.get("clash",0)==1 and events.get("swing",0)==1,"One thrust")
		expect(events.get("rider_snow" if index==1 else "rider_road",0)>=10,"Hooves in time with dust")
		expect(events.has("drop")==(index==0),"Drop only on injury")
	start()
	fight.engage()
	await create_timer(2.69).timeout
	save(["won","lost","skipped_result"][index])
	expect(events.has("victory" if index==0 else "defeat"),"Outcome theme")
	fight.finish()

func treaty_click(panel: Control,id: String) -> bool:
	await create_timer(.74).timeout
	var button:=panel.find_child(id,true,false) as Button
	if not button or not button.is_visible_in_tree() or button.disabled:
		expect(false,"No available button "+id)
		return false
	print("AUDIO Action ",id," frame ",tap.get_frames_available())
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=button.get_global_rect().get_center()
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		root.push_input(event,true)
	return true

func negotiations() -> void:
	const M=preload("res://valley/march.gd")
	var m: M=game.march
	game.session.saves.folder=out+"/archives"
	game.session.begin(M.Sovereignty.KAZAKH)
	game.guide.stop()
	scene.weather.active=true
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Ambience"),false)
	game.sounds.sounded.connect(order_sound)
	game.sounds.sounded.connect(func(key: String):
		print("AUDIO Cue ",key," frame ",tap.get_frames_available()))
	await create_timer(1.5).timeout
	start()
	await create_timer(.85).timeout
	game.foreign_affairs(6)
	var panel: Control=game.diplomacy.gathering
	await create_timer(.87).timeout
	panel.start(M.Negotiations.draft(m,6,"trade"))
	if not await treaty_click(panel,"Review") or not await treaty_click(panel,"CancelReview"): return
	expect(not m.accords.trade and events.get("page",0)>0 and not events.has("accord") and not events.has("danger"),"Cancel without a result sound")
	panel.start(M.Negotiations.draft(m,6,"trade"))
	if not await treaty_click(panel,"Review") or not await treaty_click(panel,"Sign"): return
	await create_timer(1.73).timeout
	expect(m.accords.trade and events.get("accord",0)==1 and not events.has("danger"),"One acceptance")
	game.diplomacy.close()
	await create_timer(.65).timeout
	game.foreign_affairs(101)
	panel=game.diplomacy.gathering
	await create_timer(.86).timeout
	var d:=M.Negotiations.draft(m,101,"gold",false)
	d.rows[0].amount=100
	panel.start(d)
	if not await treaty_click(panel,"Review") or not await treaty_click(panel,"Sign"): return
	await create_timer(1.85).timeout
	expect(panel.session.result.status=="refused" and events.get("danger",0)==1 and events.get("accord",0)==1,"Refusal distinct from signature")
	expect(events.get("tap",0)==6,"One button response per press")
	save("treaties")
	game.diplomacy.close()

func commands() -> void:
	game.sounds.sounded.connect(order_sound)
	scene.weather.active=true
	scene.life.enabled=false
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Ambience"),false)
	await confirm_orders()
	for n in 3: await engagement(n)

func playing(track: StringName) -> void:
	print("AUDIO Track ",track," frame ",tap.get_frames_available())
	events[track]=events.get(track,0)+1

func soundtrack() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Ambience"),false)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"),false)
	var music: Node=scene.score
	var menu: Control=game.session
	music.entered.connect(playing)
	game.sounds.sounded.connect(order_sound)
	menu.saves.folder=out+"/music-test"
	current_scene=game
	start()
	menu.start()
	await create_timer(14.49).timeout
	save("curtain")
	expect(menu.front and music.active and music.current==&"shu" and music.played==1,"Shu over the title")
	expect(music.power>.49 and music.player.get_playback_position()>12.,"Open title")
	start()
	menu.new_campaign()
	menu.choice.next()
	menu.choice.next()
	await create_timer(3.94).timeout
	expect(not music.player.playing and not menu.front,"Leave space after title")
	await create_timer(12.31).timeout
	save("start")
	expect(music.played==2 and events.get("grassland",0)==1 and events.has("accord"),"New campaign score")
	aim(Vector2(-24.,5.),18.)
	var pos: float=music.player.get_playback_position()
	start()
	await create_timer(3.41).timeout
	menu.open()
	await create_timer(1.261).timeout
	var attenuated: float=music.power
	menu.close()
	await create_timer(1.31).timeout
	menu.quick_save()
	await create_timer(2.41).timeout
	save("camp_music")
	expect(music.player.get_playback_position()>pos+6. and music.played==2,"Pause and save keep the phrase")
	expect(attenuated<music.power*.68 and events.has("save"),"Duck and resume")
	await engagement(0)
	expect(music.power>.101 and music.power<.133,"Report ducks the music through its final frame")
	await create_timer(1.365).timeout
	print("AUDIO Return ",music.current," power ",music.power)
	expect(music.power>.26 and music.played==2,"Recover from challenge")
	music.player.seek(music.player.stream.get_length()-3.26)
	await create_timer(.42).timeout
	start()
	await create_timer(4.51).timeout
	save("quiet")
	expect(not music.player.playing and music.waiting>13. and music.current==&"","Quiet between phrases")
	print("AUDIO Rest ",music.waiting)
	scene.silence()
	expect(not music.player.playing and music.power==.0,"Music shutdown")

func tracking(while_playing: bool,limit: float,offset: float=-1.) -> void:
	var music: Node=scene.score
	var begin:=Time.get_ticks_msec()
	var progress:=.0
	while music.player.playing==while_playing:
		var duration: float=(Time.get_ticks_msec()-begin)*.001
		if duration>limit:
			expect(false,"Audio stall "+str([while_playing,limit,offset,progress]))
			return
		if while_playing:
			var elapsed: float=music.player.get_playback_position()
			expect(elapsed+.03>=progress,"Track moves forward")
			progress=elapsed
			if offset>=.0 and elapsed>=offset: return
		await create_timer(.243).timeout
		tap.clear_buffer()

func health(song: StringName,begin: int,seconds: float) -> void:
	var span: float=(Time.get_ticks_msec()-begin)*.001
	print("AUDIO Full ",song," real ",snappedf(span,.01)," seconds expected ",snappedf(seconds,.01),
		" at ",Time.get_ticks_msec()," ms, frames ",Engine.get_frames_drawn()," RAM ",OS.get_static_memory_usage(),
		" nodes ",int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))," orphan ",int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))
	expect(absf(span-seconds)<2.5,"Whole track within two and a half seconds "+song)
	expect(scene.score.current==&"" and scene.score.waiting>16.,"Natural end "+song)

func repertoire(complete:=false) -> void:
	var music: Node=scene.score
	var sim: RefCounted=game.march
	var camels: Node=game.places.caravan
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Ambience"),false)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"),false)
	music.entered.connect(playing)
	game.sounds.sounded.connect(order_sound)
	camels.playing=false
	scene.weather.active=true
	music.active=true
	music.rng.seed=99
	var contexts:=[
		[&"grassland",0,Vector2(-24.,4.9),42.4],
		[&"high_summer",1,Vector2(-15.,4.),91.8],
		[&"willows",2,Vector2(-5.,26.),112.2],
		[&"winter_star",3,Vector2(-4.,26.),.0],
		[&"spice",4,Vector2(23.,-9.),98.6],
		[&"watch",5,Vector2(8.,-6.),104.]]
	for item in contexts:
		var id: StringName=item[0]
		var season: int=item[1]
		var offset: float=item[3]
		if music.player.playing and not complete:
			music.player.seek(music.player.stream.get_length()-1.264)
			await create_timer(1.89).timeout
			expect(not music.player.playing and music.waiting>16. and music.waiting<47.,"Natural rest before "+id)
			# Advance the interval only. The player must pick the next piece.
			music.waiting=.39
		sim.season=season
		game.winter=season==3
		if id==&"spice":
			expect(sim.accords.act(sim,"trade") and sim.ambitions.track(sim,2),"Caravan contract")
		elif id==&"watch":
			camels.playing=false
			expect(sim.treaty(true),"At war")
		aim(item[2],16.)
		if complete: await tracking(false,54.)
		else: await create_timer(1.71).timeout
		var began:=Time.get_ticks_msec()
		expect(music.current==id and music.player.playing and music.played==season+1,"Entered "+id)
		if not music.player.playing: return
		var length: float=music.player.stream.get_length()
		if complete:
			await tracking(true,length+5.,maxf(1.5,offset))
		elif offset:
			music.player.seek(offset)
			await create_timer(.246).timeout
		start()
		await create_timer(2.066).timeout
		match id:
			&"high_summer":
				sim.choose(1)
				game.columns.refresh()
				var ride: Dictionary=sim.commit(Vector2(-27.,.0))
				expect(ride.has("path"),"Road westward "+str(ride.get("error","")))
				if ride.has("path"): game.columns.play_orders([ride])
			&"spice":
				aim(Vector2(-7.,.0),17.)
				camels.distance=game.field.trail.get_closest_offset(Vector2(-14.,0.))
				camels.pose()
				camels.playing=true
			&"watch":
				game.orders.choose(1)
				game.command_window.open()
				game.command_window.appoint(0)
		await create_timer(8.129).timeout
		var label: String="field_"+String(id)
		save(label)
		expect(music.current==id and music.player.get_playback_position()>offset+9.,"Ten seconds "+id)
		match id:
			&"high_summer": expect(events.has(&"rider_grass") and events.has(&"rider_road") and called>=2,"Riding and strings")
			&"winter_star": expect(game.frost>.96 and scene.weather.gains[scene.weather.GALE]>.9,"Frost and winter strings")
			&"spice": expect(events.has(&"merchant") and called>=12,"Bells over music")
			&"watch": expect(events.has("tap") and events.has("accord"),"Appoint during the drums")
		if complete:
			await tracking(true,length+5.)
			health(id,began,length)
	print("AUDIO Playlist ",music.played," selections")
	scene.silence()

func volume(page: Node,name: String,n: int) -> void:
	var slider: HSlider=page.panel.get_node(name)
	slider.value=n
	expect(page.options.draft[name]==n,"Slider "+name+" "+str(n))

func sliders() -> void:
	var menu: Control=game.session
	current_scene=game
	menu.saves.folder=out+"/settings"
	menu.start()
	game.sounds.sounded.connect(order_sound)
	var screen: RefCounted=game.presentation
	screen.focus(true)
	await create_timer(1.27).timeout
	start()
	await create_timer(2.61).timeout
	menu.options.begin(menu)
	menu.options.switch_to(1)
	await create_timer(.9).timeout
	volume(menu,"Music",42)
	await create_timer(2.25).timeout
	volume(menu,"Music",0)
	await create_timer(1.31).timeout
	save("quieter")
	start()
	await create_timer(1.66).timeout
	save("weather_only")
	volume(menu,"Ambience",0)
	await create_timer(.44).timeout
	start()
	game.sounds.play("tap")
	await create_timer(.41).timeout
	game.sounds.play("page")
	await create_timer(.89).timeout
	save("ui_only")
	volume(menu,"UI",0)
	await create_timer(.3).timeout
	start()
	game.sounds.play("tap")
	await create_timer(.4).timeout
	save("ui_off",true)
	start()
	game.sounds.play("horse")
	await create_timer(.9).timeout
	game.sounds.play("accord")
	await create_timer(2.15).timeout
	save("effects_only")
	volume(menu,"SFX",0)
	await create_timer(.33).timeout
	start()
	game.sounds.play("horse")
	await create_timer(.54).timeout
	save("effects_off",true)
	menu.options.back()
	await create_timer(.4).timeout
	start()
	expect(not AudioServer.is_bus_mute(2) and not AudioServer.is_bus_mute(4),"Esc discards levels")
	await create_timer(2.48).timeout
	menu.options.begin(menu)
	menu.options.switch_to(1)
	await create_timer(.54).timeout
	volume(menu,"Mix",0)
	await create_timer(.19).timeout
	save("discard")
	start()
	game.sounds.play("trade")
	await create_timer(.85).timeout
	save("master_off",true)
	start()
	volume(menu,"Mix",96)
	menu.options.choose("background",false)
	menu.options.save()
	await create_timer(1.93).timeout
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await create_timer(.34).timeout
	save("background")
	start()
	await create_timer(.66).timeout
	save("out_of_focus",true)
	start()
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await create_timer(3.12).timeout
	save("restored")
	expect(not AudioServer.is_bus_mute(1) and game.preferences.data.Mix==96,"Recovered game bus")
	expect(scene.score.current==&"shu" and scene.score.played==1,"Continuous title score during options")
	print("AUDIO Slider resume ",scene.score.player.get_playback_position())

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
		"life": await inhabited()
		"supply": await supply()
		"commands": await commands()
		"treaties": await negotiations()
		"music": await soundtrack()
		"album": await audition()
		"settings": await sliders()
		"repertoire": await repertoire()
		"continuous": await repertoire(true)
		_: expect(false,"Unknown sequence")
	expect(tap.get_discarded_frames()==0,"No discarded samples")
	AudioServer.remove_bus_effect(0,index)
	await game.sounds.drain()
	print("Mixer ",checks," checks, ",errors," failed, ",labels.size()," clips")
	quit(0 if not errors else 1)


func audition() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Ambience"),false)
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"),false)
	var music: Node=scene.score
	var menu: Control=game.session
	music.entered.connect(playing)
	game.sounds.sounded.connect(order_sound)
	menu.saves.folder=out+"/album-test"
	current_scene=game
	menu.start()
	start()
	await create_timer(2.181).timeout
	menu.page(menu.CREDITS)
	await create_timer(1.5).timeout
	expect(menu.album.buttons.size()==music.ALBUM.size() and music.current==&"shu","Opening song and credits")
	choose_song(&"spice")
	await create_timer(3.87).timeout
	expect(music.current==&"spice" and music.played==2 and music.power>.48,"Switch to the trade theme")
	var pos: float=music.player.get_playback_position()
	choose_song(&"spice")
	await create_timer(.66).timeout
	expect(music.current==&"spice" and music.player.get_playback_position()>pos and music.played==2,"Selecting current track must not restart")
	choose_song(&"watch")
	await create_timer(.127).timeout
	choose_song(&"winter_star")
	await create_timer(.113).timeout
	choose_song(&"willows")
	await create_timer(4.193).timeout
	expect(music.current==&"willows" and not events.has("watch") and not events.has("winter_star"),"Last click wins while fading")
	save("gallery")
	start()
	menu.back()
	await create_timer(1.18).timeout
	expect(music.played==3 and music.current==&"willows","Title keeps the selected song")
	menu.begin()
	await create_timer(3.777).timeout
	expect(not music.player.playing and not menu.visible and not music.request,"Return to automatic score")
	await create_timer(3.67).timeout
	expect(music.current==&"grassland","Spring campaign score")
	menu.open()
	menu.page(menu.CREDITS)
	choose_song(&"watch")
	await create_timer(3.883).timeout
	expect(music.power>.27 and music.current==&"watch","Listen during pause")
	menu.back()
	await create_timer(1.211).timeout
	expect(music.power<.181 and music.current==&"watch","Duck again in pause")
	save("campaign")
	start()
	menu.ask("home")
	menu.confirm()
	await create_timer(7.81).timeout
	expect(music.current==&"shu" and music.played==6 and menu.front and music.intro,"Title music after leaving campaign")
	save("reprise")

func choose_song(track: StringName) -> void:
	var b: Button=game.session.album.buttons[track]
	for down in [true,false]:
		var click:=InputEventMouseButton.new()
		click.position=b.get_global_rect().get_center()
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=down
		root.push_input(click,true)
