extends SceneTree
## Run this external QA script first with the shipped V9.7 executable as
## --main-pack, then with the editor or a later executable. Never write to
## the game's default profile or overwrite the source save.
const A=preload("res://valley/archives.gd")
const M=A.March
var checks:=0
var folder:=OS.get_environment("GREAT_STEPPE_QA_CHECKPOINT")

func require(condition: bool,title: String) -> bool:
	checks+=1
	if condition: return true
	push_error("Checkpoint · "+title)
	quit(1)
	return false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not require(folder.is_absolute_path() and folder.contains("/builds/v980-upgrade-"),"isolated directory required"): return
	var saves:=A.new(folder)
	if A.VERSION==16:
		if not require(not FileAccess.file_exists(saves.path(1)),"refuse to replace V9.7 record"): return
		var m:=M.new()
		var world:=M.Surface.new()
		if not require(world.load_fields(),"V9.7 geography"): return
		m.start(world.navigation,world.trail)
		m.campaign(128)
		for action in ["gift","pass","trade"]:
			if not require(m.accords.act(m,action),"V9.7 "+action): return
		m.end_season()
		if not require(m.season==1 and m.passage and m.accords.trade,"V9.7 first season"): return
		if not require(saves.store(1,m),"save V9.7"): return
		print("V9.7 checkpoint · season ",m.season," treasury ",m.realm.gold," troops ",m.total()," standing ",m.accords.standing)
		print("Checkpoint source: ",checks," checks, ok")
		quit()
		return
	if not require(A.VERSION==17,"V9.8 reader expected"): return
	var source:=FileAccess.get_file_as_bytes(saves.path(1))
	var original:=saves.find(1)
	if not require(original.get("version")==16 and original.has("state"),"read the original format"): return
	var game=load("res://valley/valley.tscn").instantiate()
	var menu=game.session
	menu.saves.folder=folder
	root.add_child(game)
	current_scene=game
	await process_frame
	await process_frame
	menu.load_from(1)
	await process_frame
	var sim=game.march
	var p=sim.politics
	if not require(not menu.visible and p.active and p.state==100 and p.office==100,"load via campaign menu"): return
	if not require(p.goods[p.office].grain==0 and p.gear_refund()==0,"no free provisions or refunds on import"): return
	var state=A.State.capture(sim)
	for key: String in ["centres","accords","clan","court","leaders","ambitions"]:
		if not require(state[key]==original.state[key],"historical data · "+key): return
	if not require(state.core.forces==original.state.core.forces and sim.season==1 and sim.passage and sim.accords.trade,"squads and old rights"): return
	if not require(p.attitude(6,100)==sim.accords.standing and p.history(sim,6,100).contains("На момент загрузки"),"no invented diplomatic history"): return
	print("V9.8 checkpoint · season ",sim.season," treasury ",sim.realm.gold," troops ",sim.total()," standing ",sim.accords.standing)
	game.foreign_affairs(6)
	if not require(game.diplomacy.visible and game.diplomacy.gathering.actor==6,"F2 on migrated campaign"): return
	game.diplomacy.close()
	sim.end_season()
	if not require(sim.season==2 and saves.store(2,sim),"next season in a fresh slot"): return
	menu.load_from(2)
	if not require(sim.politics.active and sim.season==2 and saves.find(2).get("version")==17,"reload new format"): return
	if not require(source==FileAccess.get_file_as_bytes(saves.path(1)),"source save remains byte for byte identical"): return
	print("Checkpoint upgrade: ",checks," checks, ok")
	quit()
