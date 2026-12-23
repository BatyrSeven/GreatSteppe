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
	var scenarios: Array[Callable]=[caravans,migration,service,conquest,defence,rebellion,record]
	for scenario in scenarios:
		m.reset()
		expect(scenario.call()==true,"Incomplete "+scenario.get_method())
	print("Frontier: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

const Archive=preload("res://valley/archives.gd")
const State=Archive.State
const World=Routes.World

func caravans() -> bool:
	var lands:=m.realm.lands
	expect(m.total()==800 and m.realm.total(m.realm.population)==3000,"No double count of vassals")
	expect(lands.seats.size()==11 and lands.seats[12].known,"Talas market")
	for site: int in March.Frontier.SEATS:
		var chief: Dictionary=m.chief_at(site)
		expect(chief.post==site and chief.name==March.Frontier.leader(site) and m.post_force(site).captain==chief,"Stable governor and garrison "+str(site))
	expect(not lands.act(m,12,"trade") and not lands.act(m,15,"gift"),"Contact and confidence required")
	expect(lands.act(m,12,"gift") and not lands.act(m,12,"gift"),"Once a season")
	expect(lands.act(m,12,"trade") and not lands.act(m,12,"trade"),"Taraz trade")
	var order:=m.forecast()
	expect(order.trade==2 and order.regional_trade==2 and order.income==8,"Treaty visible on HUD")
	m.end_season()
	expect(m.previous_budget.trade==2 and lands.seats[12].deliveries==1,"First caravan")
	m.forces[2].p=Routes.BRIDGE[1]
	m.treaty(true)
	expect(m.forecast().trade==0,"Blockade closes new trade")
	m.end_season()
	expect(lands.seats[12].deliveries==1,"No imaginary delivery")
	expect(lands.act(m,12,"stop") and not lands.seats[12].trade,"Trade revoked")
	return true

func migration() -> bool:
	m.campaign(423)
	m.rivals.start(March.Neighbours.TRADER,March.Neighbours.ENVOY)
	var lands:=m.realm.lands
	for i in 8:
		m.end_season()
		for id: int in World.KIN:
			var at_high: bool=m.season%4 in [1,2]
			var current:=World.point(id,at_high)
			expect(lands.center(id)==current,"Seasonal camp %d in %d"%[id,m.season])
			expect(m.nav.reason(current)=="Занято поселением" and m.nav.reason(lands.gate(id))=="","Real footprint")
			expect(m.nav.reason(World.point(id,not at_high))=="","Old site freed")
	m.reset()
	m.campaign(423)
	m.rivals.start(March.Neighbours.TRADER,March.Neighbours.ENVOY)
	m.forces[1].p=World.point(27,true)
	m.end_season()
	expect(not m.realm.lands.seats[27].summer and m.nav.reason(m.forces[1].p)=="","No camp on top of visiting unit")
	return true

func pledge(id: int) -> bool:
	var lands:=m.realm.lands
	if not lands.seats[id].known:
		if not lands.act(m,id,"envoy"): return false
		var due: int=lands.seats[id].envoy
		while m.season<due: m.end_season()
	while lands.relation(id)<55:
		if not lands.act(m,id,"gift"): return false
		if lands.relation(id)<55: m.end_season()
	return lands.act(m,id,"oath")

func service() -> bool:
	var lands:=m.realm.lands
	expect(pledge(27),"First oath from remote family")
	var s: Dictionary=lands.seats[27]
	var own:=800+March.Squads.amount(s.rows)
	expect(m.total()==own and m.realm.service(27),"Families keep companies")
	var report:=m.forecast()
	expect(report.sites.size()==2 and report.taxes==3 and report.troops==own,"Local payroll")
	var parent_id: int=s.rows[0].id
	m.station=27
	m.toggle_row(parent_id)
	expect(m.dispatching() and m.movers().p==lands.gate(27),"Depart from current gate")
	var march:=m.commit(March.RALLY,-1,true)
	if march.has("error"): return false
	var id: int=m.selected
	expect(m.forces[id].source==27 and m.total()==own and m.forces[id].rows[0].id==parent_id,"Real dispatch, not copies")
	var guest: Dictionary=m.reserve.pop_back()
	s.rows.append(guest)
	expect(lands.act(m,27,"release") and not m.realm.controls(27),"Clan released")
	expect(m.total()==800 and not m.forces.has(id) and s.rows.has(march.departing[0]),"Every clan row recalled")
	expect(m.forces.values().any(func(u: Dictionary)->bool: return u.rows.has(guest)),"Guests remain")
	expect(State.valid(State.capture(m)),"Save after leaving")
	return true

func muster() -> void:
	m.station=Homes.CAMP
	for row: Dictionary in m.reserve: m.toggle_row(row.id)

func conquest() -> bool:
	var lands:=m.realm.lands
	expect(lands.act(m,12,"war") and not m.war,"Separate wars")
	muster()
	var order:=m.commit(Vector2.ZERO,-1,false,12)
	expect(order.assault and m.encounter and m.encounter.siege and m.encounter.region==12,"Gate battle")
	expect(m.encounter.theirs.count==200 and m.encounter.title.contains("Тараз"),"Local garrison and name")
	expect(m.resolve(0) and m.encounter.result.won,"Siege result")
	m.close_report()
	expect(lands.seats[12].occupied and not m.realm.occupied and not m.realm.controls(12),"Separate occupation")
	var survivors:=March.Squads.amount(lands.seats[12].rows)
	var sheltered: int=m.realm.population[12]+survivors
	expect(not lands.act(m,12,"submit") and lands.act(m,12,"annex"),"Hold to sign peace")
	expect(m.realm.controls(12) and not m.realm.owned and m.forecast().market==2,"City belongs to player")
	var people: int=m.realm.population[12]
	expect(survivors>0 and people==sheltered and lands.seats[12].rows.is_empty(),"Defeated troops return home instead of joining the invader")
	expect(lands.act(m,12,"hire") and not lands.act(m,12,"hire") and m.realm.population[12]==people-200,"Recruits consume people")
	expect(lands.act(m,12,"build") and not lands.act(m,12,"build"),"Expand town once")
	var count:=m.total()
	m.end_season()
	m.choose(3)
	var enter:=m.commit(Vector2.ZERO,-1,false,12)
	expect(enter.enter and m.total()==count and not m.forces.has(3),"Return to garrison")
	m.realm.captive=true
	expect(not m.realm.defeated and m.realm.support()==12,"Keep city if home falls")
	expect(State.valid(State.capture(m)),"New city can support a save")
	return true

func defence() -> bool:
	var lands:=m.realm.lands
	lands.act(m,12,"war")
	muster()
	m.commit(Vector2.ZERO,-1,false,12)
	m.withdraw()
	expect(not lands.seats[12].occupied and m.encounter==null and m.total()==800,"Aborted siege")
	m.reset()
	expect(pledge(28),"Eastern oath")
	lands=m.realm.lands
	var s: Dictionary=lands.seats[28]
	s.loyalty=20
	m.end_season()
	expect(s.leaving==m.season and m.realm.controls(28) and lands.leave_warning(m)!="","One season of warning")
	expect(lands.act(m,28,"rest") and s.leaving<0,"Defuse by cancelling dues")
	s.loyalty=5
	m.end_season()
	m.end_season()
	expect(not m.realm.controls(28),"Persistent grievance leads to departure")
	return true

func rebellion() -> bool:
	if not pledge(28): return false
	var land:=m.realm.lands
	var s: Dictionary=land.seats[28]
	s.coerced=true
	s.loyalty=29
	m.realm.livestock[28]=0
	m.end_season()
	expect(s.grievance.contains("Голод −14") and s.grievance.contains("Подчинение −3"),"Explain both contributors")
	expect(s.loyalty==12 and s.leaving==m.season,"Loyalty before response")
	var saved:=State.capture(m)
	expect(State.valid(saved),"Pending grievance saved")
	expect(land.act(m,28,"gift") and s.leaving<0 and not s.grievance,"A good enough response clears the warning")
	if not State.restore(m,saved): return false
	s=m.realm.lands.seats[28]
	m.end_season()
	expect(not s.attached and s.war and s.grievance.contains("восстал") and s.grievance.contains("Голод"),"Remember what caused the revolt")
	expect(State.valid(State.capture(m)),"Serialized after departure")
	return true

func record() -> bool:
	expect(pledge(31),"Remote grant")
	var id:=31
	m.station=id
	m.toggle_row(m.stationed(id)[0].id)
	var snapshot:=State.capture(m,{"goal":World.point(id),"zoom":476.,"tilt":70.,"yaw":.1,
		"site":id,"layer":0,"borders":0,"trade":1,"labels":true})
	expect(State.valid(snapshot),"Valid schema 4")
	var codec:=Archive.Codec.new()
	var value:=codec.read(codec.write(snapshot))
	expect(value==snapshot and State.restore(m,value),"Save with selected retinue")
	expect(m.dispatching() and m.movers().source==id and m.movers().p==m.realm.lands.gate(id),"Selection restored")
	var errors: Array[Callable]=[
		func(d: Dictionary)->void: d.lands.seats.erase(31),
		func(d: Dictionary)->void: d.lands.seats[12].level=12,
		func(d: Dictionary)->void: d.lands.seats[12].summer=true,
		func(d: Dictionary)->void: d.lands.seats[31].war=true,
		func(d: Dictionary)->void: d.lands.seats[31].rows[0].id=d.core.reserve[0].id,
		func(d: Dictionary)->void: d.lands.seats[31].loyalty=150,
		func(d: Dictionary)->void: d.lands.seats[15].occupied=true,
		func(d: Dictionary)->void: d.centres.population.erase(30),
		func(d: Dictionary)->void: d.lands.seats[30].rows[0].clan=99]
	for alter in errors:
		var copy:=snapshot.duplicate(true)
		alter.call(copy)
		expect(not State.restore(m,copy),"Reject damaged region")
	return true
