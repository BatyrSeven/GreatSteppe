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
	var scenarios: Array[Callable]=[profits,detours,archive,repeated,traffic,interdiction,pick_banner,relief_orders,council_and_checkpoint,projection_matrix]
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

func pick_banner() -> bool:
	var foe:=ambush()
	var leg: Dictionary=m.forecast().links[0]
	var source:=State.capture(m)
	expect(Markets.reinforcement(m,leg)==1,"Recommend a free company, not the household guard")
	expect(State.capture(m)==source and m.selected<0,"Recommendation spends nothing")
	var small:=m.spawn(Vector2(-68,11),40,0)
	expect(Markets.reinforcement(m,leg)==1,"Prefer enough men over a smaller close escort")
	var strong:=m.spawn(Vector2(-68,15),100,0)
	expect(Markets.reinforcement(m,leg)==strong,"Closest sufficient banner")
	m.forces[strong].share=0.
	m.forces[1].plan={"due":1}
	expect(Markets.reinforcement(m,leg)==small,"Allow a contribution without overwriting orders")
	m.freight.guard=small
	expect(Markets.reinforcement(m,leg)<0,"Never commandeer an existing escort")
	m.forces[strong].share=1.
	m.forces[strong].p=leg.where+Vector2(0.,6.)
	var safe: Dictionary=m.forecast().links[0]
	expect(not safe.why and Markets.reinforcement(m,safe)<0,"No missing guard")
	m.forces.erase(foe)
	return true

func relief_orders() -> bool:
	var foe:=ambush()
	var routes: Array=m.forecast().links
	var cost:=Markets.tally(routes)
	expect(cost.amount==5 and cost.face==12 and cost.opened==2 and cost.total==5,"Cost across the whole network")
	m.choose(1)
	var state:=State.capture(m)
	var before:=m.generation
	var markets: Markets=m.realm.lands.markets
	var price:=markets.projection(m,routes,m.preview(Vector2(-63.,3.)),12)
	print("Arrive ",price)
	expect(price.amount==12 and price.opened==5 and price.guard==200 and price.shortage==0,"Recover all three shipments")
	var too_far:=markets.projection(m,routes,m.preview(Vector2(-63.,13.)),12)
	expect(too_far.amount==5 and too_far.guard==0 and too_far.shortage==100,"Outside the escort area")
	var assault:=m.preview(m.forces[foe].p,foe)
	expect(assault.enemy==foe and not markets.projection(m,routes,assault,12),"Combat is not a guaranteed delivery")
	expect(not markets.projection(m,routes,{"error":"Нет пути"},12),"No projection without an order")
	expect(state==State.capture(m) and before==m.generation and routes==m.forecast().links,"Projection must not change the campaign")
	m.forces[1].share=.06
	m.choose(1)
	var far:=m.preview(Vector2(-63.,3.))
	expect(not far.future.is_empty() and markets.projection(m,routes,far,12).amount==5,"Only count the current leg")
	m.forces[1].share=1.
	m.choose(1)
	m.toggle_row(m.forces[1].rows[0].id)
	var split:=markets.projection(m,routes,m.preview(Vector2(-63.,3.)),12)
	expect(split.guard==100 and split.amount==12 and m.forces.size()==3,"Preview one company")
	var order:=m.commit(Vector2(-63.,3.))
	if order.has("error"): return false
	var paid:=m.forecast()
	expect(paid.regional_trade==split.amount and paid.links[0].guard==split.guard,"Projecting agrees with dispatch")
	var leave:=markets.projection(m,paid.links,m.preview(Vector2(-44,9)),12)
	expect(leave.guard==0 and leave.amount==5 and leave.shortage==100,"Leaving puts deliveries back at risk")
	m.forces[foe].p=Vector2(-90.,0.)
	var next:=m.forecast()
	expect(m.previous_budget.is_empty() and paid.links[0].guard==100 and next.links[0].guard==0,"Keep the last report immutable")
	return true

func council_and_checkpoint() -> bool:
	ambush()
	var markets: Markets=m.realm.lands.markets
	m.station=Homes.CAMP
	m.toggle_row(m.reserve[0].id)
	var routes: Array=m.forecast().links
	var relief:=m.preview(Vector2(-63.,3.))
	if relief.has("error") or not m.dispatching(): return false
	var preview:=markets.projection(m,routes,relief,12)
	expect(preview.guard==100 and preview.amount==12,"Leaving camp to defend a route")
	var order:=m.commit(Vector2(-63.,3.))
	if order.has("error"): return false
	expect(m.forecast().regional_trade==preview.amount and m.guard==500,"The dispatched company is counted once")
	m.reset()
	ambush()
	m.treaty(true)
	m.forces[2].p=Vector2(12.,-15.)
	m.choose(1)
	routes=m.forecast().links
	var bridge:=m.preview(Vector2(-5.,0.))
	if bridge.has("error"): return false
	expect(routes[0].enemy==100 and Markets.tally(routes).amount>0,"Some routes initially open")
	preview=m.realm.lands.markets.projection(m,routes,bridge,12)
	expect(preview.amount==0 and preview.opened==0,"The whole caravan road shuts at the crossing")
	m.commit(Vector2(-5.,0.))
	expect(m.forecast().regional_trade==preview.amount,"Projected customs closure matched the actual order")
	return true

func projection_matrix() -> bool:
	# A second enemy guards the same trunk road. The worst gap can switch
	# between patrols after the player protects a different section.
	ambush()
	var other:=m.spawn(Vector2(-37,0),200,0,true)
	m.forces[other].source=21
	m.realm.lands.seats[21].known=true
	if not m.realm.lands.act(m,21,"war"): return false
	for id: int in [28,29,30,32]: expect(sign_with(id),"Border contract "+str(id))
	var orders:=0
	var times: Array[int]=[]
	var sample:=State.capture(m)
	for n in 3:
		if n>0 and not State.restore(m,sample): return false
		m.choose(1)
		if n==1: m.toggle_row(m.forces[1].rows[0].id)
		if n==2: m.forces[1].share=.15
		m.measure()
		var network: Array=m.forecast().links
		var snapshot:=State.capture(m)
		var market: Markets=m.realm.lands.markets
		expect(network.size()==9 and network[0].blocked_by==other,"Dominant threat on the Taraz road")
		for x: int in [-105,-73,-66,-59,-44,-37,-32,-25]:
			for z: int in [4,8,12]:
				var point:=Vector2(x,z)
				var order:=m.preview(point)
				if order.has("error") or order.enemy>=0: continue
				var start:=Time.get_ticks_usec()
				var projection:=market.projection(m,network,order,12)
				times.append(Time.get_ticks_usec()-start)
				if projection.is_empty(): return false
				var committed:=m.commit(point)
				if committed.has("error") or m.encounter: return false
				var actual: Array=m.forecast().links
				var report:=Markets.tally(actual)
				var focus: Dictionary=actual[0]
				expect(projection.amount==report.amount and projection.opened==report.opened,"All routes at "+str(point))
				expect(projection.open==(focus.amount>0) and projection.shortage==maxi(0,focus.enemy-focus.guard),"Current threat at "+str(point))
				orders+=1
				if not State.restore(m,snapshot): return false
				market=m.realm.lands.markets
				network=m.forecast().links
	expect(orders>32,"Order coverage")
	if times:
		times.sort()
		print("Projection over nine contracts, ",orders," orders / median ",times[times.size()>>1]," us / worst ",times[-1]," us")
	return true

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
