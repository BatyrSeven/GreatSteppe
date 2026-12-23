extends SceneTree
## Repeated live-scene visits. Compare like with like after icon, panel and
## mesh resources have been used. Read counters after queued frees are drained.
var game: Node
var errors:=0
var checks:=0
var tracks: Dictionary={}
var rounds:=80

func expect(ok: bool,what: String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(what)

func _initialize() -> void:
	call_deferred("run")

func measure(stage: String,cycle: int) -> void:
	await process_frame
	await process_frame
	await process_frame
	var nodes:=int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans:=int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var ram:=OS.get_static_memory_usage()
	var resource_count:=int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	var objects:=int(Performance.get_monitor(Performance.OBJECT_COUNT))
	if cycle in [0,1,3,10,20,40,60,rounds]:
		print("VISIT ",cycle," ",stage," nodes ",nodes," orphan ",orphans," RAM ",ram,
			" resources ",resource_count," objects ",objects)
	if cycle==3: tracks[stage]=[nodes,orphans,ram,resource_count,objects]
	if cycle<4: return
	var warm: Array=tracks[stage]
	expect(nodes==warm[0],stage+" node growth in cycle "+str(cycle))
	expect(orphans==0,stage+" orphan")
	expect(ram<warm[2]+1048576,stage+" engine memory growth")
	expect(resource_count<=warm[3]+10,stage+" resource growth")
	expect(objects<=warm[4]+60,stage+" object growth")

func run() -> void:
	AudioServer.set_bus_volume_db(0,-48.)
	game=load("res://valley/valley.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	var m: RefCounted=game.march
	var camels: Node=game.places.caravan
	game.sounds.enabled=true
	game.soundscape.weather.active=true
	game.soundscape.score.active=true
	print("VISIT ",AudioServer.get_driver_name()," ",RenderingServer.get_video_adapter_name())
	for i in rounds+1:
		m.campaign(1465)
		game.session.return_to_map({},"")
		camels.playing=false
		await measure("spring",i)
		expect(m.accords.act(m,"trade") and m.ambitions.track(m,2),"Trade")
		camels.distance=game.field.trail.get_closest_offset(Vector2(-14.,0.))
		camels.pose()
		game.orders.updated()
		await measure("trade",i)
		expect(m.treaty(true),"War")
		game.orders.choose(1)
		game.command_window.open()
		expect(game.command_window.visible,"Can appoint")
		game.command_window.appoint(0)
		expect(not game.command_window.visible and m.forces[1].leader==0,"Appointed")
		await measure("command",i)
	await game.sounds.drain()
	print("Visits ",checks," checks, ",errors," failed")
	quit(1 if errors else 0)
