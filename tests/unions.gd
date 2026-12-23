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
	var scenarios: Array[Callable]=[campaign,direct,fracture,transfer,archival]
	for scenario in scenarios:
		m.reset()
		expect(scenario.call()==true,"Incomplete "+scenario.get_method())
	print("Unions: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

const U=March.Frontier.Unions
const Archive=preload("res://valley/archives.gd")
const State=Archive.State

func attach(zone: int=0) -> bool:
	var land:=m.realm.lands
	for id in U.MEMBERS[zone]:
		land.seats[id].known=true
		land.seats[id].standing=70
		if not land.act(m,id,"oath"): return false
	return true

func campaign() -> bool:
	# No scenario mutations. Meet both families by dispatching envoys at the start.
	m.campaign(1223)
	var land:=m.realm.lands
	expect(not U.act(m,0,"delegate",27) and not land.unions,"No established divisions at the start")
	for id in [27,28]: expect(land.act(m,id,"envoy"),"Send ambassadors")
	for i in 8:
		for id in [27,28]:
			if not land.seats[id].known or land.hands(id): continue
			if land.relation(id)<55: expect(land.act(m,id,"gift"),"Gift per visit")
			if land.relation(id)>=55: expect(land.act(m,id,"oath"),"Voluntary oath")
		if land.hands(27) and land.hands(28): break
		m.end_season()
	var before:=m.forecast()
	if not U.act(m,0,"delegate",27): return false
	var g: Dictionary=land.unions[0]
	expect(g.leader==27 and g.established==m.season,"Selected chief")
	var report:=m.forecast()
	expect(before.taxes==6 and report.taxes==4 and before.gold-report.gold==20,"Delegation costs 18 and 2 per season")
	var count:=m.total()
	var paid:=m.realm.gold
	var row0:=U.ready(m,27)
	var row1:=U.ready(m,28)
	expect(not U.act(m,0,"delegate",28) and m.realm.gold==paid,"No duplicate office")
	if not U.act(m,0,"levy"): return false
	var id:=m.selected
	var u: Dictionary=m.forces[id]
	var target: int=u.plan.join
	var pos: Vector2=u.p
	expect(m.realm.gold==paid-6 and g.calls==1 and g.tension==15 and g.influence==37,"Political price")
	expect(not U.act(m,0,"levy") and m.realm.gold==paid-6,"Cooldown")
	expect(u.p==land.gate(28) and m.forces[target].p==land.gate(27) and u.plan.due==m.season+1,"Assembly at gates")
	expect(m.total()==count and u.source==28 and m.forces[target].source==27 and u.rows==[row1] and m.forces[target].rows==[row0],"Two existing companies and payrolls")
	expect(not land.seats[28].rows.has(row1) and not land.seats[27].rows.has(row0),"No second reserve")
	var data:=State.capture(m)
	if not State.valid(data): return false
	for attempt in 2:
		if attempt: expect(State.restore(m,data),"Reload pending muster")
		m.end_season()
		expect(m.forces[id].p==pos and m.forces.has(target),"Season to redirect")
		if attempt:
			m.choose(id)
			m.cancel_plan()
			m.end_season()
			expect(m.forces[id].p==pos and m.forces.has(target),"Revoke rendezvous")
			break
		for j in 4:
			m.end_season()
			m.finish_meetings()
			if not m.forces.has(target): break
		expect(m.total()==count and m.forces[id].rows.size()==2 and not m.forces.has(target) and m.forces[id].source==27,"Rendezvous and supply under the chief")
		expect(m.forces[id].rows.has(row1) and m.forces[id].rows.has(row0),"Same company IDs after travel")
	return true

func direct() -> bool:
	if not attach(): return false
	var land:=m.realm.lands
	var site: Dictionary=land.seats[28]
	site.coerced=true
	expect(not U.act(m,0,"delegate",27),"Forced pledges cannot form a council")
	site.coerced=false
	site.loyalty=52
	expect(not U.act(m,0,"delegate",27),"Trust threshold")
	site.loyalty=65
	m.realm.authority=59
	expect(not U.act(m,0,"delegate",27),"Authority threshold")
	m.realm.authority=70
	m.realm.gold=17
	expect(not U.act(m,0,"delegate",27),"Gold threshold")
	m.realm.gold=120
	for i in 8:
		m.end_season()
		expect(land.unions.is_empty() and m.previous_budget.taxes==6,"Direct oaths remain viable")
	if not U.act(m,0,"delegate",28): return false
	expect(not U.act(m,0,"replace"),"Minimum mandate")
	var next: Dictionary=land.seats[27]
	next.share=0.
	expect(not U.act(m,0,"levy"),"Exhausted guard stays home")
	next.share=1.
	for row: Dictionary in next.rows: row.ready=m.season+1
	expect(not U.act(m,0,"levy"),"No untrained levies")
	for i in 4: m.end_season()
	expect(U.act(m,0,"replace") and land.unions[0].leader==27,"Rotation allowed")
	next.loyalty=34
	expect(land.service(27) and not U.act(m,0,"levy"),"Local service but no joint levy")
	expect(U.act(m,0,"revoke") and not land.unions and land.hands(28),"End federation only")
	expect(not land.service(27) and next.leaving>m.season,"Direct control has a price")
	return true

func fracture() -> bool:
	if not attach(1) or not U.act(m,1,"delegate",29): return false
	var l:=m.realm.lands
	var before:=m.total()
	if not U.act(m,1,"levy"): return false
	var departing: int=m.forces[m.selected].plan.join
	var guest: Dictionary=m.reserve.pop_front()
	m.forces[departing].rows.append(guest)
	March.Squads.assign_rows(m.forces[departing],m.forces[departing].rows)
	var g: Dictionary=l.unions[1]
	g.influence=92
	g.tension=68
	m.end_season()
	expect(g.warning==m.season and l.danger(m)==29 and l.hands(29),"One full warning season")
	var saved:=State.capture(m)
	expect(State.valid(saved),"Save with threatened schism")
	if not U.act(m,1,"mediate"): return false
	expect(g.warning<0 and g.tension<70 and not U.act(m,1,"mediate"),"Reconcile")
	m.end_season()
	m.finish_meetings()
	expect(l.hands(29) and l.unions.has(1) and m.total()==before,"Families stayed")
	if not State.restore(m,saved): return false
	l=m.realm.lands
	m.end_season()
	m.finish_meetings()
	var recalled:=March.Squads.amount(l.seats[29].rows)
	expect(not l.hands(29) and l.hands(30) and not l.unions and recalled>0,"Only the chief departs")
	expect(m.total()==before-recalled and not l.seats[29].rows.has(guest),"Guests and active companies conserved")
	expect(State.valid(State.capture(m)),"Loading after breakaway")
	return true

func transfer() -> bool:
	for zone in 3:
		if not attach(zone) or not U.act(m,zone,"delegate",U.MEMBERS[zone][0]): return false
	var land:=m.realm.lands
	expect(land.unions.size()==3 and m.forecast().taxes==12,"Three councils")
	m.court.pending=true
	var candidate: int=m.court.ranking(m)[0].id
	var f:=m.court.forecast(m,candidate)
	expect(not U.act(m,1,"levy"),"Crown settled first")
	var contested: bool=f.dispute
	for zone in 3: land.unions[zone].tension=55
	if not m.court.elect(m,candidate): return false
	for zone in 3:
		expect(land.unions[zone].tension==(75 if contested else 47),"Election affects each council")
		U.adjust(m,zone,0,55-land.unions[zone].tension)
	U.succession(m,true,true)
	expect(land.unions[1].tension==47 and U.danger(m)<0,"Peaceful accession")
	U.succession(m,true,false)
	U.succession(m,true,false)
	expect(U.danger(m)>=0,"Rival succession pressure")
	expect(land.act(m,32,"release") and land.unions.size()==2 and not land.unions.has(2),"Manual release ends council")
	return true

func archival() -> bool:
	if not attach(2) or not U.act(m,2,"delegate",32) or not U.act(m,2,"levy"): return false
	var before:=State.capture(m)
	var codec:=Archive.Codec.new()
	var saved:=codec.read(codec.write(before))
	expect(saved==before and State.restore(m,saved),"Save the levy across codec")
	var broken: Array[Callable]=[
		func(g: Dictionary)->void: g.leader=29,
		func(g: Dictionary)->void: g.tension=101,
		func(g: Dictionary)->void: g.warning=15,
		func(g: Dictionary)->void: g.influence=-1,
		func(g: Dictionary)->void: g.erase("leader"),
		func(g: Dictionary)->void: g.last_levy=m.season+1,
		func(g: Dictionary)->void: g.last_feast="0",
		func(g: Dictionary)->void: g.established=-1]
	for alter in broken:
		var data: Dictionary=saved.duplicate(true)
		alter.call(data.lands.unions[2])
		expect(not State.restore(m,data),"Reject corrupt council")
	expect(State.capture(m)==before,"Rejected files do not mutate the game")
	return true
