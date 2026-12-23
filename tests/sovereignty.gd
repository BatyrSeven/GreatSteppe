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
	recruitment()
	surrender()
	print("Sovereignty: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func recruitment() -> void:
	m.campaign(192,100)
	var p:=m.politics
	var balance:=m.realm.gold
	expect(p.gear_refund()==6 and m.purchase(9,March.Homes.HORSE),"use the new game's one kit")
	expect(m.realm.gold==balance-12 and p.cash_delta==6 and m.realm.recruitment_cost==18,"recruitment balance and refund")
	expect(m.message.contains("итог −12") and p.gear_refund()==0,"show net price and use kit only once")
	expect(m.purchase(9,March.Homes.HORSE) and m.realm.gold==balance-30 and p.cash_delta==6,"second company pays list price")
	m.campaign(192,100,12)
	balance=m.realm.gold
	var price:=m.realm.lands.cost(12,"hire")
	expect(m.realm.lands.act(m,12,"hire") and m.realm.gold==balance-price+6,"local treasury gets the same refund")
	expect(m.message.contains("Итог −"+str(price-6)) and p!=m.politics and m.politics.gear_refund()==0,"receipt for domain recruitment")

func surrender() -> void:
	m.campaign(2018,100,12)
	var land:=m.realm.lands
	March.Covenants.change_war(m,102,100,true)
	land.seats[15].motive=m.Patrols.CONQUEROR
	var patrol: Dictionary=m.forces[m.spawn(land.gate(12),400,0,true)]
	patrol.source=15
	expect(March.Occupation.aims(m,12,patrol),"legal occupation by foreign court")
	March.Occupation.capture(m,12,patrol)
	for i in 3:
		m.end_season()
		if m.encounter:
			m.resolve(0)
			m.close_report()
	var p:=m.politics
	expect(p.mandate.get("seized",false) and p.mandate.patron==102 and not m.realm.defeated,"local leader has the choice")
	var archive:=State.capture(m)
	expect(State.valid(archive),"save with pending appointment")
	var time:=m.season
	m.end_season()
	expect(time==m.season and not m.ending and not m.encounter,"settle appointment before advancing")
	var points: Dictionary={}
	for u: Dictionary in m.forces.values():
		if not u.foreign: points[u.id]=u.share
	expect(p.inheritance(m,true) and p.state==102 and m.realm.controls(12) and p.office==12,"new sovereign keeps the city head")
	expect(p.leader(m,102)==p.rulers[102] and p.owner(12)==102,"new ruler and recipient")
	for uid: int in points: expect(m.forces[uid].share==points[uid],"no bonus movement")
	expect(m.season==time and State.valid(State.capture(m)),"acceptance save")
	var before: int=p.purses[102]
	var tax:=March.Covenants.local_due(m,m.season+1)
	m.end_season()
	expect(m.season==time+1 and tax==2 and p.purses[102]>=before+tax,"tax paid to new court")
	expect(State.valid(State.capture(m)),"season after takeover")
	expect(State.restore(m,archive),"reload decision")
	expect(m.politics.inheritance(m,false) and m.realm.defeated and not State.safe(m),"resignation ends local reign")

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
	expect(m.politics.goods[100].grain==0 and m.politics.gear_refund()==0,"migrating grants no new-game bonus")
	expect(m.accords.trade and m.passage and m.politics.attitude(6,P.KAZAKH)==35,"existing agreements")
	expect(m.politics.history(m,6,P.KAZAKH).contains("На момент загрузки"),"no invented events")
	expect(State.valid(State.capture(m)),"upgraded save valid")
	return true
