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
	var scenarios: Array[Callable]=[profits,detours,archive,repeated,traffic,interdiction]
	for scenario in scenarios:
		m.reset()
		expect(scenario.call()==true,"Incomplete "+scenario.get_method())
	print("Markets: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

const State=preload("res://valley/campaign_state.gd")
const Markets=March.Frontier.Markets
const Seats=March.Frontier.SEATS

func sign_with(id: int) -> bool:
	var s: Dictionary=m.realm.lands.seats[id]
	s.standing=40
	s.known=true
	return m.realm.lands.act(m,id,"trade")

func ambush() -> int:
	for id: int in [12,18,24,27,31]:
		expect(sign_with(id),"Treaty "+Markets.name_of(id))
	var foe:=m.spawn(Vector2(-68,0),100,0,true)
	m.forces[foe].source=15
	m.realm.lands.seats[15].known=true
	m.realm.lands.act(m,15,"war")
	return foe

func profits() -> bool:
	var foe:=ambush()
	var land:=m.realm.lands
	var loss:=m.forecast()
	expect(loss.regional_trade==5 and loss.trade==5 and loss.links.size()==5,"Three western routes lose seven gold, eastern links intact")
	for leg: Dictionary in loss.links:
		expect(leg.line.size()>=2 and leg.line[0]==land.gate(leg.id) and leg.line[-1]==Homes.GATE,"Route reaches the named market")
		if leg.id in [12,18,31]: expect(leg.blocked_by==foe and leg.amount==0,"Blockaded")
		else: expect(not leg.why and leg.amount==leg.face,"Unharmed")
	m.end_season()
	expect(m.previous_budget.trade==5 and m.previous_budget.links[0]==loss.links[0],"Taraz report matches the blocked road")
	for i in [3,4]:
		var route: Dictionary=m.previous_budget.links[i]
		expect(route.line[0]!=loss.links[i].line[0] and route.line[0]==land.gate(route.id),"Settle deliveries at the new summer camp")
	expect(land.seats[12].deliveries==0 and land.seats[24].deliveries==1,"Delivery counts for open markets only")
	m.forces[1].p=Vector2(-68,6)
	var rescued:=m.forecast()
	expect(rescued.trade==12 and not rescued.links[0].why and rescued.links[0].guard==200 and rescued.links[0].enemy==100,"Local guard reopens three routes")
	expect(m.previous_budget.links[0].blocked_by==foe,"Earlier report is immutable")
	m.forces[1].p=Vector2(-68,10)
	expect(m.forecast().trade==5,"A distant company cannot protect a caravan")
	land.act(m,15,"peace")
	expect(m.forecast().trade==12,"Peace opens all roads through the region")
	m.end_season()
	expect(land.seats[12].deliveries==1 and land.seats[24].deliveries==2,"One payment per season")
	return true

func detours() -> bool:
	var foe:=ambush()
	var land:=m.realm.lands
	m.forces[foe].p=Vector2.ZERO
	expect(m.forecast().regional_trade==0,"Akkala exchange is closed")
	var city: Dictionary=land.seats[21]
	city.known=true
	city.attached=true
	city.pledged=m.season
	var backup:=m.forecast()
	for leg: Dictionary in backup.links:
		expect(leg.hub==21 and leg.amount>0 and leg.line[-1]==land.gate(21),"Trade diverts to Otyrar")
	expect(backup.regional_trade==12,"Alternate home market while Shu is closed")
	m.reset()
	expect(sign_with(12) and m.pack(),"Caravan can start")
	var q:=m.forecast()
	expect(q.regional_trade==0 and q.links[0].hub==-1 and q.links[0].why=="Нет рынка у пути","No market in a packed camp")
	var position: Vector2=Homes.Grazing.centers[4]
	m.forces[0].p=position
	m.realm.camp=position
	m.choose(0)
	expect(m.pitch() and m.at_road(),"Roadside wintering in Talas")
	m.forces[2].p=Vector2.ZERO
	m.treaty(true)
	q=m.forecast()
	expect(q.regional_trade==2 and q.links[0].hub==9 and q.links[0].line[-1]==m.realm.rally,"Independent fair at roadside camp")
	return true

func archive() -> bool:
	ambush()
	m.end_season()
	var data:=State.capture(m)
	var before:=m.forecast()
	expect(State.restore(m,data) and m.forecast()==before,"Cold calculation after restore matches retained routes")
	data.core.previous_budget.links[0].amount=20
	expect(not State.valid(data),"Inflated earnings")
	data=State.capture(m)
	data.core.previous_budget.links[0].line=PackedVector2Array([Vector2.INF])
	expect(not State.valid(data),"Malformed map position")
	data=State.capture(m)
	data.core.previous_budget.links[1].id=12
	expect(not State.valid(data),"Duplicate market")
	return true

func repeated() -> bool:
	var a:=Vector2(-68,0)
	var b:=Vector2(-35,3)
	var grid:=m.transit
	var road:=grid.travel(a,b,100.,false)
	if road.has("error"): return false
	var cost: float=road.cost
	road.path[0]=Vector2.ZERO
	expect(grid.travel(a,b,100.,false).path[0]==a,"The caller never owns the cached order")
	expect(is_equal_approx(grid.travel(a,b,100.,true).cost,cost*1.25),"Winter cost cannot reuse the summer quote")
	expect(not grid.travel(a,b,7.,false).future.is_empty(),"Short allowance")
	grid.camp_at(Vector2(-53,2),true,false)
	var other:=grid.travel(a,b,100.,false)
	expect(not other.has("error") and other.cost>cost,"Camp blocks a cached itinerary")
	grid.camp_at(Homes.START,true,true)
	expect(is_equal_approx(grid.travel(a,b,100.,false).cost,cost),"Return to previous occupancy")
	var path:=grid.travel(a,b,100.,false)
	var threat:=m.spawn(Vector2(-53,3),100,0,true)
	m.treaty(true)
	m.intercept(path,grid,false)
	expect(path.enemy==threat and path.goal!=b,"A new enemy can stop a cached journey")
	expect(grid.travel(a,b,100.,false).goal==b,"Rerouting a battle cannot alter the following order")
	return true

func traffic() -> bool:
	m.campaign(3224)
	m.rivals.start(March.Neighbours.ENVOY,March.Neighbours.PROTECTOR)
	var l=m.realm.lands
	for id: int in l.seats:
		var s: Dictionary=l.seats[id]
		s.standing=50
		s.known=true
		l.act(m,id,"trade")
	var times: Array=[]
	var incomes: Array=[]
	for i in 16:
		var at:=Time.get_ticks_usec()
		m.end_season()
		times.append(roundi((Time.get_ticks_usec()-at)*.001))
		incomes.append(m.previous_budget.get("regional_trade",0))
	print("11 treaties / 16 end turns, ms ",times)
	for income: int in incomes: expect(income==28,"Stable revenue across the four pastures")
	expect(m.season==16 and State.valid(State.capture(m)),"Trade and patrols after four years")
	return true

func interdiction() -> bool:
	m.campaign(7788)
	m.rivals.start(March.Neighbours.ENVOY,March.Neighbours.PROTECTOR)
	var land:=m.realm.lands
	for id: int in [18,21,31]:
		var s: Dictionary=land.seats[id]
		s.known=true
		s.standing=48
		land.act(m,id,"trade")
	var seat:Dictionary=land.seats[12]
	seat.motive=March.Patrols.TRADER
	expect(land.act(m,12,"war"),"Open war with Taraz alone")
	expect(m.forecast().regional_trade==9,"Three valuable routes")
	for i in 4: m.end_season()
	var patrol:=March.Patrols.field(m,12)
	if not patrol: return false
	var report:=m.previous_budget
	expect(report.regional_trade==2 and report.links[0].blocked_by==patrol.id and report.links[1].blocked_by==patrol.id,"Taraz chose the higher-value unguarded fork")
	expect(report.links[2].amount==2 and not m.war,"Leave the third cargo and local trade alone")
	var fired:=m.spawn(patrol.p+Vector2(4.,4.),300,0,false)
	expect(m.forecast().regional_trade==9,"Send a stronger escort")
	var changed:=March.Patrols.target(m,seat,patrol)
	expect(changed.goal.distance_to(patrol.p)>9. and changed.unit<0,"Reroute away from the large guard")
	m.forces.erase(fired)
	seat.motive=March.Patrols.PROTECTOR
	expect(March.Patrols.target(m,seat,patrol).goal==land.gate(12),"A defender would stay at home")
	expect(land.act(m,12,"peace") and m.forecast().regional_trade==9,"Peace ends the embargo")
	expect(State.valid(State.capture(m)),"Trade ledger after a war")
	return true
