extends SceneTree
## Exercise the production campaign against the baked terrain.
const March=preload("res://valley/march.gd")
const Surface=preload("res://valley/surface.gd")
const Pact=March.Treaties
const Homes=March.Homes
const Routes=March.Routes
var m:=March.new()
var checks:=0
var failures:=0

func _initialize() -> void:
	var field:=Surface.new()
	if not field.load_fields():
		push_error("No terrain")
		quit(1)
		return
	m.start(field.navigation,field.trail)
	var scenarios: Array[Callable]=[round_trip,safety,winter,roll,on_the_road,corrupt,invalid,autos,roster,legacy_terrain,fixture]
	for scenario in scenarios:
		m.reset()
		expect(scenario.call()==true,"Incomplete "+scenario.get_method())
	cleanup()
	print("Saves: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

const Archive=preload("res://valley/archives.gd")
const State=Archive.State
const Codec=Archive.Codec
var saves:=Archive.new("user://qa-archive-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])

func round_trip() -> bool:
	m.choose(1)
	m.commit(Vector2(-47.7831,19.3561))
	m.toggle_row(m.forces[1].rows[0].id)
	var state:=State.capture(m,{"goal":Vector2(7.84,-2.),"zoom":24.71,"tilt":37.,"yaw":1.234,
		"site":-1,"layer":1,"borders":0,"trade":2,"labels":true})
	var codec:=Codec.new()
	var encoded:=codec.write(state)
	expect(encoded.length()>2000 and codec.read(encoded)==state,"Exact fractions, positions, string names and keys")
	var numbers:={"values":[0,1,-1,0.0,-.75,9223372036854775807,-9223372036854775807,1./3.],"line":PackedVector2Array([Vector2(.31,3.05),Vector2(-2.01,-1.33)])}
	expect(codec.read(codec.write(numbers))==numbers,"Numbers and planned route")
	expect(codec.write({"obj":m})=="" and codec.write({"x":NAN})=="","Reject runtime object and NaN")
	for bad: String in ['{"~p":[1]}','{"~d":"f"}','{"~i":"033"}','{"~d":"000000000000f87f"}','{"~p":[0,{}]}','{"~x":[]}',"[]","null",'{"bad":1.1}']:
		expect(codec.read(bad).is_empty(),"Reject malformed tag "+bad)
	expect(saves.store(1,m,state.view),saves.last_notice)
	m.end_season()
	var entry:=saves.resume(1,m)
	expect(entry.get("view")==state.view,"Camera restored")
	expect(State.capture(m,entry.view)==state,"Save after partial movement and row selection")
	expect(m.partial(),"The marked row stays selected")
	return true

func safety() -> bool:
	m.choose(1)
	m.treaty(true)
	m.commit(Vector2.ZERO,2)
	expect(m.encounter!=null and not saves.store(1,m) and saves.last_notice==Archive.BLOCKED,"No mid-fight save")
	expect(saves.resume(1,m).has("error") and m.encounter!=null,"Loading cannot abandon a battle in progress")
	m.withdraw()
	m.reset()
	m.choose(1)
	var id:=m.spawn(Vector2(-13,12),100,0)
	m.commit(Vector2.ZERO,id)
	expect(not m.meetings.is_empty() and not saves.store(1,m),"No mid-merge save")
	m.arrive(1,m.forces[id].p)
	expect(saves.store(1,m),"Save after meeting")
	m.realm.captive=true
	expect(not saves.store(2,m),"No autosave over defeat")
	return true

func winter() -> bool:
	m.duel_rng.seed=9321252
	m.council_rng.seed=944
	m.treaty(false)
	m.accords.act(m,"trade")
	m.realm.clan.act(m,"meet")
	m.realm.clan.act(m,"gift")
	m.purchase(9,Homes.PEN)
	m.end_season()
	m.end_season()
	m.realm.clan.act(m,"oath")
	m.migration.set_out(m,1)
	m.choose(1)
	m.freight.hire(m)
	m.end_season()
	expect(m.season==3 and m.accords.deliveries==3 and m.freight.escorted==1,"Winter checkpoint on the road")
	expect(m.realm.clan.joined and saves.store(0,m),"Store before winter")
	var before:=State.capture(m)
	var forecast:=m.forecast()
	m.end_season()
	var after:=State.capture(m)
	m.reset()
	expect(not saves.resume(0,m).has("error") and State.capture(m)==before,"Complete autumn history")
	expect(m.forecast()==forecast,"Forecast survives loading")
	m.end_season()
	expect(m.previous_budget==forecast and State.capture(m)==after,"Winter settlement, standing and passage match")
	return true

func roll() -> bool:
	m.duel_rng.seed=241
	m.council_rng.seed=9384
	m.realm.clan.act(m,"meet")
	m.realm.clan.act(m,"gift")
	m.choose(1)
	m.appoint(0)
	expect(saves.store(1,m),"Before duel and oath")
	for i in 2:
		expect(m.realm.clan.act(m,"oath"),"Attempt oath")
		m.treaty(true)
		m.choose(1)
		m.commit(Vector2.ZERO,2)
		expect(m.encounter and m.challenge(0),"Hero duel")
		m.resolve(1)
		m.close_report()
		if i==0:
			expect(saves.store(2,m),"Save after report")
			expect(not saves.resume(1,m).has("error"),"Return to first")
		else:
			expect(State.capture(m)==saves.find(2).state,"Replaying oath, duel and battle gives same results")
			var old:=State.capture(m)
			m.reset()
			expect(not saves.resume(2,m).has("error") and State.capture(m)==old,"Commander, losses and experience")
	return true

func on_the_road() -> bool:
	m.treaty(false)
	m.pack()
	var order:=m.commit(Vector2(58.,-18.))
	expect(not order.future.is_empty() and m.realm.packed,"Long convoy order")
	m.toggle_row(m.reserve[0].id)
	var before:=State.capture(m)
	expect(saves.store(1,m),"Save moving tent")
	m.end_season()
	m.end_season()
	var after:=State.capture(m)
	m.reset()
	expect(not saves.resume(1,m).has("error") and before==State.capture(m),"Road and guard restored")
	expect(is_same(m.forces[0].rows,m.reserve),"Convoy points to the same rows")
	m.end_season()
	m.end_season()
	expect(State.capture(m)==after,"Next orders converge")
	return true

func corrupt() -> bool:
	var file:=saves.path(3)
	var before:=State.capture(m)
	expect(saves.store(3,m),"First write")
	m.end_season()
	expect(saves.store(3,m),"Second write")
	expect(Archive.read_one(file+".bak").state==before,"Preserve old")
	expect(Archive.write_file(file,'{"version":1,"bo'),"Truncated test file")
	var entry:=saves.resume(3,m)
	expect(entry.get("backup",false) and State.capture(m)==before,"Recover from truncated primary")
	expect(saves.store(3,m) and Archive.read_one(file+".bak").state==before,"Never replace good backup with bad file")
	var text:=FileAccess.get_file_as_string(file)
	expect(Archive.write_file(file,text.replace("Арыстан","Неверно")),"Corrupt payload")
	expect(saves.find(3).get("backup",false),"Checksum detects changes")
	expect(Archive.write_file(file,Archive.document(before,99)),"Future format")
	expect(saves.find(3).get("error")==Archive.NEWER and not saves.store(3,m),"No silent rollback from later game")
	expect(Archive.read_one(file).get("error")==Archive.NEWER,"Future save remains intact")
	expect(DirAccess.remove_absolute(file)==OK,"Simulate interruption between renames")
	expect(saves.find(3).get("backup",false) and saves.store(3,m),"Missing primary repaired")
	expect(DirAccess.remove_absolute(file+".bak")==OK and DirAccess.rename_absolute(file,file+".tmp")==OK,"Leave just a staged file")
	expect(saves.find(3).get("backup",false) and saves.store(3,m),"Recover interrupted first write")
	expect(saves.path(-1)=="" and saves.path(10)=="","Only whitelisted slot ids")
	var blocked:=Archive.new(file)
	expect(not blocked.store(0,m) and Archive.read_one(file).state==before,"A file instead of directory must not clobber state")
	return true

func invalid() -> bool:
	m.end_season()
	var state:=State.capture(m)
	expect(State.valid(state),"Normal data")
	var changes: Array[Callable]=[
		func(d: Dictionary) -> void: d.erase("chronicle"),
		func(d: Dictionary) -> void: d.core.season=-1,
		func(d: Dictionary) -> void: d.core.forage[1]=999999,
		func(d: Dictionary) -> void: d.core.forces[1].rows[0].id=d.core.reserve[0].id,
		func(d: Dictionary) -> void: d.core.forces[1].rows[0].full=0,
		func(d: Dictionary) -> void: d.core.forces[1].p="none",
		func(d: Dictionary) -> void: d.core.forces[1].horse=400,
		func(d: Dictionary) -> void: d.core.forces[1].leader=18,
		func(d: Dictionary) -> void: d.core.forces[1].plan={"site":5},
		func(d: Dictionary) -> void: d.core.forces[1].share=-1.,
		func(d: Dictionary) -> void: d.core.forces[1].source=42,
		func(d: Dictionary) -> void: d.core.forces[1].captain.id=1,
		func(d: Dictionary) -> void: d.core.previous_budget.sites[0].pasture=4,
		func(d: Dictionary) -> void: d.leaders.people[0].xp=999,
		func(d: Dictionary) -> void: d.leaders.people[0].dead=42,
		func(d: Dictionary) -> void: d.leaders.champions[1].erase("name"),
		func(d: Dictionary) -> void: d.silk.guard=100,
		func(d: Dictionary) -> void: d.centres.packed=true,
		func(d: Dictionary) -> void: d.centres.buildings[3]=true,
		func(d: Dictionary) -> void: d.centres.buildings[3]=d.core.season+2,
		func(d: Dictionary) -> void: d.centres.population[9]=-10,
		func(d: Dictionary) -> void: d.centres.livestock.erase(6),
		func(d: Dictionary) -> void: d.core.station=22,
		func(d: Dictionary) -> void: d.core.passage=true,
		func(d: Dictionary) -> void: d.clan.zone=12,
		func(d: Dictionary) -> void: d.accords.status=-1,
		func(d: Dictionary) -> void: d.duels.pop_back(),
		func(d: Dictionary) -> void: d.map="elsewhere",
		func(d: Dictionary) -> void: d.view={"layer":0}]
	for change in changes:
		var broken:=state.duplicate(true)
		change.call(broken)
		expect(not State.restore(m,broken),"Reject inconsistency #"+str(checks))
		expect(state==State.capture(m),"No partial writes")
	return true

func autos() -> bool:
	var manual: Dictionary=saves.find(1).state
	for i in 8:
		m.end_season()
		expect(saves.automatic(m),"Save turn")
		var file:=saves.path(Archive.AUTO_FIRST+m.season%Archive.AUTO_COUNT)
		var text:=FileAccess.get_file_as_string(file)
		m.realm.gold+=7
		expect(saves.automatic(m) and text==FileAccess.get_file_as_string(file),"One autosave per completed turn")
	expect(saves.find(1).state==manual,"Manual save intact")
	var turns: Array=[]
	for i in range(4,7): turns.append(saves.find(i).state.core.season)
	turns.sort()
	expect(turns==[6,7,8] and saves.catalogue().size()==7,"Last three turns available")
	expect(saves.latest() in [4,5,6],"Resume most recent turn")
	return true

func roster() -> bool:
	var s: Dictionary=m.realm.lands.seats[27]
	s.standing=65
	s.known=true
	if not m.realm.lands.act(m,27,"oath") or not saves.store(3,m): return false
	expect(saves.catalogue()[3].people==m.realm.total(m.realm.population),"Save slot counts every sworn family")
	return true

func legacy_terrain() -> bool:
	var previous:=Archive.OldPasses.NEAREST
	expect(FileAccess.get_sha256("res://valley/shu.bin")==Archive.OldPasses.TERRAIN,"Regenerate previous_passes.gd after a map change")
	expect(previous.size()==110 and Archive.VERSION>=13,"Terrace map conversion")
	var before:=State.capture(m)
	var effective:=0
	var shallow:=0
	for key: int in previous:
		var source:=Routes.center(key)
		var result:=Archive.on_new_road(source)
		var id:=Routes.cell(result)
		var west:=m.nav.fixed[key]
		var east:=m.nav.fixed[id]
		var delta: Vector2=(source-result).abs()
		shallow+=int((west&15)==Routes.WATER)
		expect((west&15)<3 and (east&15)>=3 and (west&Routes.FOREIGN)==(east&Routes.FOREIGN),"Preserve access "+str(key))
		expect(delta.x+delta.y<=2. and Archive.on_new_road(result)==result,"Nearest exit "+str(key))
		m.nav.access(true)
		m.nav.spread(result,12.,false)
		for step: int in Routes.STEPS:
			if m.nav.weights[id+step] and not m.nav.plan(Routes.center(id+step)).has("error"):
				effective+=1
				break
	expect(effective==previous.size() and shallow==2,"Every replacement permits travel")
	m.nav.access(false)
	expect(State.capture(m)==before,"Navigation probe leaves campaign intact")
	var path:=ProjectSettings.globalize_path("res://tests/fixtures/valley-v12.json")
	if not FileAccess.file_exists(path):
		path=OS.get_environment("GREAT_STEPPE_FIXTURES").path_join("valley-v12.json")
	var original:=FileAccess.get_file_as_string(path)
	var file:=saves.path(2)
	expect(not original.is_empty() and Archive.write_file(file,original),"Install historical terrain fixture")
	var raw: Dictionary=Codec.new().read(JSON.parse_string(original).body)
	var horse: Dictionary=raw.core.forces[1]
	expect(horse.p==Vector2(-104,-17) and not m.nav.reason(horse.p).is_empty(),"Old position is no longer accessible")
	# A repaired path at Taraz has reopened one former exit. Keep even the
	# fractional part and avoid spurious migration notices on a V6 save.
	var reopened:=Vector2(-110.25,-17.125)
	expect(Routes.cell(reopened)==214913 and m.nav.reason(reopened).is_empty(),"Junction is open")
	horse.p=reopened
	expect(Archive.write_file(saves.path(1),Archive.document(raw,12)),"Record on old Taraz road")
	var intact:=saves.resume(1,m)
	expect(not intact.has("error") and not intact.get("notice","").contains("соседний проход"),"No adjustment on reopened road")
	expect(m.forces[1].p==reopened and m.forces[1].rows==horse.rows,"Fractional position and formation preserved")
	m.reset()
	var read:=saves.resume(2,m)
	expect(not read.has("error") and read.get("notice","").contains("соседний проход"),"Inform about the changed terrain")
	expect(m.forces[1].p==Vector2(-105,-17) and m.forces[1].share==horse.share,"Move once, no extra movement points")
	expect(m.forces[1].rows==horse.rows and m.realm.gold==raw.centres.gold and m.realm.stockpile==raw.centres.stockpile,"Preserve troops and provisions")
	expect(FileAccess.get_file_as_string(file)==original,"Loading never rewrites the old file")
	var after:=State.capture(m)
	expect(saves.store(2,m) and Archive.read_one(file).version==Archive.VERSION,"Re-save after restoring exit")
	expect(FileAccess.get_file_as_string(file+".bak")==original,"Old revision remains as backup")
	m.reset()
	read=saves.resume(2,m)
	expect(not read.has("error") and not read.notice.contains("соседний проход") and State.capture(m)==after,"No repeat adjustment")
	m.end_season()
	m.choose(1)
	var order:=m.commit(Vector2(-110,-14))
	expect(not order.has("error") and m.forces[1].p!=Vector2(-105,-17),"Real march after conversion")
	m.reset()
	m.pack()
	var wagon:=State.capture(m)
	var old:=Vector2(-335,73)
	wagon.centres.camp=old
	wagon.core.forces[0].p=old
	expect(Archive.write_file(file,Archive.document(wagon,12)),"Legacy wagon by the water")
	expect(not saves.resume(2,m).has("error") and m.realm.packed and m.realm.camp!=old,"Wagon on new shore")
	expect(m.forces[0].p==m.realm.camp and is_same(m.forces[0].rows,m.reserve),"Keep moving household and guard together")
	print("Terrain migration ",effective," exits, ",shallow," former bank cells")
	return true


func fixture() -> bool:
	var path:=ProjectSettings.globalize_path("res://tests/fixtures/valley-v1.json")
	if not FileAccess.file_exists(path):
		path=OS.get_environment("GREAT_STEPPE_FIXTURES").path_join("valley-v1.json")
	var entry:=Archive.read_one(path)
	expect(not entry.has("error") and State.restore(m,entry.state),"Real v1 fixture")
	expect(m.rivals.active and m.rivals.city==March.Neighbours.TRADER,"Old saves acquire predictable rulers")
	expect(m.season==2 and m.realm.clan.zone==1 and m.realm.clan.joined and m.freight.guard==1,"Fixture game state")
	m.end_season()
	expect(m.season==3 and m.freight.escorted==1,"Fixture can advance")
	entry=Archive.read_one(path.get_base_dir().path_join("valley-v2.json"))
	expect(not entry.has("error") and State.restore(m,entry.state),"Real v2 fixture")
	expect(m.rivals.city==March.Neighbours.PROTECTOR and m.rivals.last_muster==0 and m.realm.clan.contact,"Retain diplomatic contact and paid levies")
	m.end_season()
	expect(m.season==3 and m.accords.deliveries==3,"Existing trade survives conversion")
	expect(m.court.title=="Керей" and m.court.next_spring==20,"Earlier reign introduced without an instant interruption")
	entry=Archive.read_one(path.get_base_dir().path_join("valley-v3.json"))
	expect(not entry.has("error") and State.restore(m,entry.state),"Real v3 fixture")
	expect(m.court.pending and m.court.senior==1 and m.court.alliances[1]==1,"Retain pending vote and marriage")
	expect(m.court.elect(m,1) and m.court.title=="Жанибек","Conclude a pending vote after loading")
	entry=Archive.read_one(path.get_base_dir().path_join("valley-v4.json"))
	expect(not entry.has("error") and State.restore(m,entry.state),"Real v4 fixture")
	if not entry.has("state"): return false
	var id:=m.selected
	var n:=m.total()
	expect(m.realm.lands.unions[0].leader==27 and m.season==4 and m.forces[id].source==28,"Keep seasonal oaths and active order")
	m.end_season()
	expect(m.forces[id].rows.size()==1 and m.forces[id].plan.due==5,"Still time to cancel the march")
	m.end_season()
	m.finish_meetings()
	expect(m.forces[id].rows.size()==2 and m.forces[id].source==27 and m.total()==n,"Combined after load")
	entry=Archive.read_one(path.get_base_dir().path_join("valley-v5.json"))
	expect(not entry.has("error") and State.restore(m,entry.state),"Real v5 fixture")
	expect(m.season==4 and m.realm.lands.seats[12].lease==7 and m.forage[5]==16865,"Preserve a leased meadow and separate fodder")
	expect(m.realm.pasture(m.realm.camp)==5 and not m.realm.packed,"Winter outside Shu")
	for t in 3: m.end_season()
	expect(m.realm.packed and not m.realm.can_graze(5) and m.forces.has(0),"Expired lease after load folds the camp")
	entry=Archive.read_one(path.get_base_dir().path_join("valley-v6.json"))
	expect(not entry.has("error") and State.restore(m,entry.state),"Real v6 fixture")
	if not entry.has("state"): return false
	expect(m.previous_budget.regional_trade==5 and m.previous_budget.links.size()==5,"Preserve the ambush report")
	expect(m.realm.lands.seats[15].war and m.previous_budget.links[0].blocked_by>0,"Preserve the hostile banner")
	expect(m.realm.lands.act(m,15,"peace") and m.forecast().regional_trade==12,"Reopen all routes after loading")
	m.end_season()
	expect(m.previous_budget.regional_trade==12 and m.realm.lands.seats[12].deliveries==1,"First delivery to Taraz")
	entry=Archive.read_one(path.get_base_dir().path_join("valley-v7.json"))
	expect(not entry.has("error") and State.restore(m,entry.state),"Real v7 fixture")
	if not entry.has("state"): return false
	expect(m.previous_budget.purchase_cost==12 and m.realm.provision==24 and m.realm.lands.holds.is_empty(),"Retain reserve policy, start with no foreign occupations")
	entry=Archive.read_one(path.get_base_dir().path_join("valley-v8.json"))
	expect(not entry.has("error") and State.restore(m,entry.state),"Real v8 fixture")
	if not entry.has("state"): return false
	expect(m.realm.lands.holds[12].due==10 and m.realm.lands.act(m,15,"peace") and m.realm.controls(12),"Resolve an earlier occupation by treaty")
	entry=Archive.read_one(path.get_base_dir().path_join("valley-v9.json"))
	expect(not entry.has("error") and State.restore(m,entry.state),"Real v9 fixture")
	if not entry.has("state"): return false
	expect(m.realm.lands.seats[28].grievance.contains("Голод") and not m.petitions.current and not m.petitions.history,"Retain the cause of unrest, no retrospective petitions")
	entry=Archive.read_one(path.get_base_dir().path_join("valley-v10.json"))
	expect(not entry.has("error") and State.restore(m,entry.state),"Real v10 fixture")
	if not entry.has("state"): return false
	expect(m.ambitions.began==1 and m.ambitions.earned.is_empty() and m.petitions.follow.id=="return","No invented earlier credit")
	for i in 3: m.end_season()
	expect(m.petitions.answer(m,"return",4,"herd") and m.petitions.history.size()==2,"Honour the existing pledge after conversion")
	entry=Archive.read_one(path.get_base_dir().path_join("valley-v11.json"))
	expect(not entry.has("error") and State.restore(m,entry.state),"Real v11 fixture")
	if not entry.has("state"): return false
	expect(m.ambitions.streak==7 and m.realm.stockpile==0 and m.realm.provision==0,"Keep emergency spending and the seven seasons already earned")
	m.end_season()
	expect(m.ambitions.pending==2 and m.ambitions.earned[2].season==14,"Complete the eighth season after conversion")
	return true

func cleanup() -> void:
	for slot in Archive.FILES.size():
		for ext in ["",".bak",".tmp"]:
			var p: String=saves.path(slot)+ext
			if FileAccess.file_exists(p): DirAccess.remove_absolute(p)
	DirAccess.remove_absolute(saves.folder)
