extends SceneTree
const March=preload("res://valley/march.gd")
const Archive=preload("res://valley/archives.gd")
const State=Archive.State
const P=March.Sovereignty
var m:=March.new()
var checks:=0
var failures:=0

func expect(test: bool,why: String) -> void:
	checks+=1
	if not test:
		failures+=1
		push_error(why)

func _initialize() -> void:
	var field:=March.Surface.new()
	if not field.load_fields():
		quit(1)
		return
	m.start(field.navigation,field.trail)
	for nation: int in P.STATES:
		for role: int in P.offices(nation):
			expect(run_start(nation,role),"start %d/%d failed"%[nation,role])
	expect(migration(),"migration did not finish")
	print("Sovereignty: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func run_start(nation: int,role: int) -> bool:
	m.campaign(145763,nation,role)
	var p:=m.politics
	var r:=m.realm
	var tag:="%d / %d   "%[nation,role]
	expect(March.opening_stores(role)==[r.gold,r.total(r.population),r.total(r.livestock),m.total()],tag+"stores match choice screen")
	expect(p.office==role and p.state==nation and p.active,tag+"office")
	expect(p.leader(m,nation)==P.first_leader(nation),tag+"leader")
	expect(r.gold==March.Homes.Treasury.recorded(m),tag+"initial treasury")
	expect(r.controls(9)==(role==nation),tag+"ruler has the camp")
	for seat: int in P.SEATS:
		expect(r.controls(seat)==(p.owner(seat)==nation and (not p.local or seat==role)),tag+"commands "+str(seat))
	if p.local:
		var sovereign:=p.gold(m,nation)
		expect(m.total()>0 and not m.pack() and m.reserve.is_empty(),tag+"only local guard")
		expect(r.lands.act(m,role,"hire") and sovereign==p.gold(m,nation),tag+"independent account")
	else:
		expect(r.pasture(r.camp)>=0 and r.can_graze(r.pasture(r.camp)),tag+"camp sits on legal ground")
		expect(m.nav.reason(r.rally).is_empty() and m.nav.reason(m.forces[1].p).is_empty(),tag+"muster and banner on navigable ground")
	var captured:=State.capture(m)
	expect(State.valid(captured),tag+"valid first save")
	var before:=m.total()
	var packed: Variant=Archive.Codec.new().encode(captured)
	var read:=Archive.Codec.new().read(JSON.stringify(packed,"",false,true))
	expect(State.restore(m,read),tag+"decode")
	expect(m.total()==before and m.politics.office==role and m.realm.gold==r.gold,tag+"load cannot add soldiers or gold")
	var broken:=captured.duplicate(true)
	broken.politics.office=887
	expect(not State.restore(m,broken),tag+"unknown office rejected")
	for i in 5:
		if p.local and p.tribe(role) and i in [0,2]:
			var move:=m.politics.journey(m,-2 if i==0 else -1,true)
			expect(not move.has("error"),tag+"family route "+str(move.get("error","")))
		m.end_season()
		if m.encounter: break
		expect(State.valid(State.capture(m)),tag+"season "+str(i+1))
		expect(m.realm.gold==March.Homes.Treasury.recorded(m),tag+"treasury at "+str(i+1))
	expect(m.season>=4,tag+"winter reached")
	if p.local and p.tribe(role): expect(m.politics.won==4,tag+"winter objective")
	if p.local:
		m.court.next_spring=m.season+1
		var old:=m.court.title
		m.end_season()
		expect(m.court.title!=old and m.politics.office==role and not m.court.pending,tag+"change of ruler")
		expect(State.valid(State.capture(m)),tag+"post-election save")
	return true

func migration() -> bool:
	m.campaign(128)
	m.accords.act(m,"gift")
	m.accords.act(m,"pass")
	m.accords.act(m,"trade")
	var snapshot:=State.capture(m)
	snapshot.erase("politics")
	var file:="user://pre-v98-%d.json"%OS.get_process_id()
	expect(Archive.write_file(file,Archive.document(snapshot,16)),"write V9.7")
	var loaded:=Archive.read_one(file)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	expect(loaded.has("state") and State.restore(m,loaded.state),"read V9.7")
	m.politics.begin(m,P.KAZAKH,P.KAZAKH,1,true)
	expect(m.accords.trade and m.passage and m.politics.attitude(6,P.KAZAKH)==35,"existing agreements")
	expect(m.politics.history(m,6,P.KAZAKH).contains("На момент загрузки"),"no invented events")
	expect(State.valid(State.capture(m)),"upgraded save valid")
	return true
