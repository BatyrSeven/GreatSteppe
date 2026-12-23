extends SceneTree
## Passage expiry and trade are simulated with the real navigation grid.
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
	var scenarios: Array[Callable]=[expiration,exit_wagon,agreements,peace_terms,unification,delivery,escort_limits,closed_road,lost_escort,route_rights]
	for scenario in scenarios:
		m.reset()
		expect(scenario.call()==true,"Incomplete "+scenario.get_method())
	print("Trade: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

func expiration() -> bool:
	m.treaty(false)
	expect(m.accords.remaining(0)==4 and m.nav.allowed and m.passage,"Passage has four seasons")
	for i in 3:
		expect(m.accords.remaining(i)==4-i and not m.treaty(false),"No free extension")
		m.end_season()
	expect(m.passage and not m.rent_winter(),"Cannot lease past the deadline")
	m.choose(1)
	var order:=m.commit(Vector2(40.64,-47))
	expect(order.future.size()>0 and m.forces[1].plan and not m.exit_only(1),"Winter march with a future leg")
	m.end_season()
	expect(not m.nav.allowed and not m.passage and m.exit_only(1),"Passage expires on the first day of spring")
	expect(not m.forces[1].plan and m.preview(March.RALLY).has("error"),"Illegal plan cleared, no arbitrary movement")
	var here: Vector2=m.forces[1].p
	var out:=m.exit_order(1)
	expect(not out.has("error") and m.forces[1].p==here and not m.nav.allowed,"Preview never opens the border")
	m.toggle_row(m.forces[1].rows[0].id)
	m.divide()
	expect(m.forces.size()==2 and not m.marked,"No splitting to bypass the exit")
	var moves:=m.end_season()
	expect(moves.size()==1 and not m.exit_only(1) and m.forces[1].p==out.goal,"Automatic exit uses quoted path")
	expect(m.end_season().is_empty() and m.forces[1].p==out.goal,"Exit does not repeat")
	m.reset()
	m.treaty(false)
	for i in 3: m.end_season()
	expect(m.treaty(false) and m.accords.remaining(3)==4 and m.rent_winter(),"Renewal in the last season")
	return true

func exit_wagon() -> bool:
	m.treaty(false)
	m.rent_winter()
	m.pack()
	var u: Dictionary=m.forces[0]
	m.realm.camp=Homes.WINTER_CAMP
	u.p=m.realm.camp
	expect(m.pitch(),"Test camp at the winter site")
	expect(m.accords.act(m,"revoke") and m.realm.packed and m.exit_only(0),"Revocation folds tents before exit")
	u=m.forces[0]
	u.share=.10
	m.guard_share=.10
	var first:=m.exit_order(0)
	var remainder: float=first.full_cost
	expect(first.cost<=4.0001 and first.future.size()>0,"Short budget on compulsory departure")
	m.leave_district(0)
	expect(m.realm.camp==u.p and u.p==first.goal and m.guard_share<=.0001,"Wagon spends guard movement")
	expect(m.exit_only(0) and m.exit_order(0).full_cost<remainder and not m.pitch(),"Exit continues without grazing")
	m.end_season()
	expect(m.exit_only(0) and m.realm.packed,"No free second exit in the same season")
	m.end_season()
	expect(not m.exit_only(0) and m.realm.camp==u.p,"Next season completes compulsory departure")
	return true

func agreements() -> bool:
	var a:=m.accords
	var r:=m.realm
	expect(a.standing==10 and not a.act(m,"alliance"),"Initial relations")
	expect(a.act(m,"gift") and r.gold==129 and r.city_treasury==111 and a.standing==35,"Bilateral gift")
	expect(not a.act(m,"gift") and r.gold==129,"Once per season")
	m.end_season()
	expect(a.act(m,"gift") and a.act(m,"alliance") and m.passage,"Defensive treaty grants passage")
	expect(a.allied(m.season) and not r.can_graze(2) and not a.act(m,"levy"),"No free grazing or offensive levy")
	r.under_attack=true
	expect(a.act(m,"levy") and not a.act(m,"levy") and r.population[6]==1800,"Defensive aid consumes city manpower")
	expect(a.act(m,"trade") and m.rent_winter(),"Agreements coexist")
	expect(m.treaty(true) and not a.trade and not m.passage and not a.allied(m.season) and not r.can_graze(2),"War cancels treaties")
	expect(not a.act(m,"gift") and not a.act(m,"trade") and not m.treaty(false),"No deals at war")
	a.relation(-1000)
	expect(a.standing==-100 and m.peace(false),"Relations floor")
	a.relation(1000)
	expect(a.standing==100 and not a.act(m,"gift"),"Relations ceiling")
	return true

func peace_terms() -> bool:
	for terms in [Pact.WHITE,Pact.TRIBUTE,Pact.VASSAL,Pact.ANNEX]:
		m.reset()
		m.treaty(true)
		expect(not m.accords.sign(m,-1) and not m.accords.sign(m,Pact.TRIBUTE),"No imposition without occupation")
		m.realm.occupied=true
		m.realm.garrison.clear()
		expect(m.accords.sign(m,terms) and not m.accords.sign(m,terms),"Peace only once")
		expect(not m.war and not m.realm.occupied and m.realm.owned==(terms==Pact.ANNEX),"Title follows the terms")
		expect(m.realm.total(m.realm.population)==(5000 if terms==Pact.ANNEX else 3000),"Keep local residents separate")
		if terms==Pact.ANNEX:
			expect(m.post_force(6).captain.name=="Ораз" and m.chief_at(6).name==m.accords.governor,"Military governor on the banner")
			continue
		expect(m.chief_at(6).name=="Бекзат","Non-transfer leaves the governor in place")
		var q:=m.forecast()
		var before:=m.realm.city_treasury
		expect(q.tribute==Pact.PAYMENTS[terms] and q.gold==143+q.tribute,"Payment forecast")
		m.end_season()
		expect(m.previous_budget==q and m.realm.city_treasury==before+q.freight.city-q.tribute,"Debit the payer exactly once")
		if terms==Pact.VASSAL:
			expect(m.accords.act(m,"levy") and m.total()==1000 and m.realm.population[6]==1800,"Vassal call-up")
			expect(m.forces[m.serial].share==0 and not m.accords.act(m,"levy"),"New levy waits for next season")
			for i in 4: m.end_season()
			expect(m.passage and m.accords.act(m,"levy"),"Ongoing vassal rights")
		else: expect(not m.accords.act(m,"levy"),"Tribute is not military support")
	return true

func unification() -> bool:
	var a:=m.accords
	a.act(m,"trade")
	a.relation(85)
	for i in 4:
		expect(not a.act(m,"union"),"Early accession prevented")
		m.end_season()
	expect(a.deliveries==4,"Actual deliveries count for accession")
	m.realm.authority=59
	expect(not a.act(m,"union"),"Accession requires authority")
	m.realm.authority=60
	var expected: int=m.realm.livestock[Homes.CAMP]+m.realm.livestock[Homes.CITY]
	expect(a.act(m,"union") and m.realm.owned and a.governor and not a.trade,"Civil accession")
	expect(a.governor=="Бекзат" and m.post_force(6).captain.name==a.governor,"The council keeps its defender")
	expect(m.total()==1200 and m.realm.city_share==0 and m.realm.total(m.realm.livestock)==expected,"Retained garrison and patrol")
	expect(not a.act(m,"union") and not m.treaty(true),"No second annexation")
	return true

func delivery() -> bool:
	var route:=m.freight
	var a:=m.accords
	var r:=m.realm
	expect(m.forecast().gold==143 and m.forecast().freight.city==4,"No contract pays a city toll only")
	expect(a.act(m,"trade") and not a.act(m,"trade") and m.forecast().gold==146,"Contract alone pays three")
	m.choose(1)
	var offer:=route.offer(m)
	expect(offer.escort>29.3 and offer.escort<29.5 and offer.cost>37.4 and offer.cost<37.6,"Real costs to gate")
	var approach:=route.hire(m)
	expect(approach.goal==route.MUSTER and m.forces[1].share==0. and m.forces[1].p==route.MUSTER,"Approach then reserve")
	expect(not m.nav.allowed and m.commit(March.RALLY).has("error") and route.hire(m).has("error"),"No normal movement or second escort")
	var q:=m.forecast()
	expect(q.gold==151 and q.herd==6276 and q.trade==8 and q.freight.city==7,"First spring with contract and escort")
	for i in 12:
		expect(q==m.forecast() and r.gold==145 and r.city_treasury==95 and a.deliveries==0,"Preview cannot pay")
	var orders:=m.end_season()
	expect(orders.size()==1 and orders[0].cost==offer.escort and orders[0].path==offer.path,"Quoted itinerary used")
	expect(m.previous_budget==q and r.gold==151 and r.city_treasury==102 and a.deliveries==1,"Two treasuries match quote")
	expect(m.forces[1].p==Homes.GATE and m.exit_only(1) and route.guard==-1,"Escort stops at the city")
	expect(route.deliver(m,q.freight).is_empty() and m.continue_season().is_empty(),"Ignored replay")
	expect(a.deliveries==1 and route.escorted==1 and r.gold==151 and r.city_treasury==102,"Only one payment")
	var out:=m.leave_district(1)
	expect(out.path.size()==offer.path.size() and out.path[-1]==route.MUSTER,"Special road back")
	for i in out.path.size(): expect(out.path[i]==offer.path[-1-i],"Reverse route")
	expect(is_equal_approx(out.after,100.-offer.escort) and not m.exit_only(1),"Return spends real movement")
	expect(m.forecast().freight.fee==0 and m.previous_budget==q,"Escorts are not renewed automatically")
	return true

func escort_limits() -> bool:
	var route:=m.freight
	m.choose(1)
	var u: Dictionary=m.forces[1]
	var first:=route.offer(m)
	u.share=.33
	m.measure()
	m.toggle_row(u.rows[0].id)
	expect(route.hire(m).has("error") and m.forces.size()==2 and u.p==Vector2(-11,10),"Failed approach cannot split or move")
	u.share=.43
	m.season=3
	m.measure()
	expect(route.offer(m).has("error"),"Winter surcharge includes the bridge")
	m.season=0
	m.measure()
	expect(route.hire(m).actor==3 and m.forces[3].horse==100 and u.horse==100,"One squad can escort")
	m.choose(1)
	expect(m.commit(Vector2.ZERO,3).has("error"),"Cannot merge into convoy")
	m.choose(3)
	m.divide()
	m.toggle_row(m.forces[3].rows[0].id)
	expect(m.forces.size()==3 and m.marked.is_empty() and not m.appoint(1),"No splitting or reassignment during the order")
	expect(route.cancel(m) and not route.cancel(m),"Cancel exactly once")
	var left:=March.left(m.forces[3])
	expect(is_equal_approx(left,43.-first.approach.cost) and is_equal_approx(March.left(u),43.),"No refund for approach or drain on idle troops")
	for i in 3:
		expect(route.hire(m).actor==3 and route.cancel(m) and is_equal_approx(March.left(m.forces[3]),left),"No manufactured OD")
	expect(m.forecast().gold==143 and m.forecast().freight.fee==0,"Cancelled before departure")
	expect(route.hire(m).actor==3 and m.treaty(true) and route.guard==-1 and m.forecast().freight.fee==0,"War ends service")
	return true

func closed_road() -> bool:
	for point: Vector2 in [Vector2.ZERO,March.SilkRoad.EAST_PASS,Homes.GATE]:
		m.reset()
		var r:=m.realm
		var route:=m.freight
		m.choose(1)
		m.accords.act(m,"trade")
		route.hire(m)
		if point==Homes.GATE: r.occupied=true
		else:
			m.forces[2].raider=true
			m.forces[2].p=point
		var q:=m.forecast()
		expect(not q.freight.open and q.freight.reason and q.trade==0 and q.freight.city==0,"Interruption cancels both shares and toll")
		expect(not m.exchange(Homes.CAMP,false) and not m.market_open(),"No distant trade on closed road")
		var orders:=m.end_season()
		var stop: Vector2=route.PATH[1] if point==Vector2.ZERO else (route.PATH[3] if point==Homes.GATE else Homes.GATE)
		expect(orders.size()==1 and m.forces[1].p==stop and route.guard==-1,"Last safe stop")
		expect(r.gold==143 and r.city_treasury==95 and m.accords.deliveries==0 and route.blocked==1,"No money or delivery history")
	m.reset()
	m.treaty(true)
	m.realm.occupied=true
	m.peace(true)
	var id:=m.spawn(Vector2(-5,0),100,0,true)
	m.forces[id].raider=true
	var blocked:=m.forecast()
	expect(blocked.market==8 and blocked.trade==0 and blocked.freight.reason=="Мост перекрыт","City market survives closure")
	expect(m.exchange(Homes.CITY,false) and not m.exchange(Homes.CAMP,false),"Only local market trades during blockade")
	m.forces.erase(id)
	var reopened:=m.forecast()
	expect(reopened.trade==4 and reopened.market==8 and reopened.freight.city==0,"Direct owner gets the toll once")
	return true

func lost_escort() -> bool:
	m.choose(1)
	m.accords.act(m,"trade")
	m.freight.hire(m)
	m.forces.erase(1)
	var q:=m.forecast()
	expect(q.freight.fee==0 and q.freight.share==3,"Loss of escort does not sink a safe shipment")
	expect(m.end_season().is_empty() and m.freight.guard==-1 and m.previous_budget==q,"No phantom movement")
	m.reset()
	m.accords.act(m,"trade")
	m.pack()
	expect(m.forecast().freight.share==0 and m.forecast().freight.city==4,"Camps must stand on the road")
	m.end_season()
	expect(m.accords.deliveries==0,"No progress without a local market")
	return true

func route_rights() -> bool:
	m.treaty(false)
	m.choose(1)
	m.freight.hire(m)
	m.end_season()
	expect(m.forces[1].p==Homes.GATE and not m.exit_only(1),"General passage lets escort stay")
	expect(not m.commit(Vector2(14,-4)).has("error"),"Ordinary movement after service")
	return true
