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
	var scenarios: Array[Callable]=[expiration,exit_wagon,agreements,peace_terms,unification]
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
		if terms==Pact.ANNEX: continue
		var q:=m.forecast()
		var before:=m.realm.city_treasury
		expect(q.tribute==Pact.PAYMENTS[terms] and q.gold==143+q.tribute,"Payment forecast")
		m.end_season()
		expect(m.previous_budget==q and m.realm.city_treasury==before-q.tribute,"Debit the payer exactly once")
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
	expect(not a.act(m,"union"),"Early accession prevented")
	a.deliveries=4
	m.realm.authority=59
	expect(not a.act(m,"union"),"Accession requires authority")
	m.realm.authority=60
	expect(a.act(m,"union") and m.realm.owned and a.governor and not a.trade,"Civil accession")
	expect(m.total()==1200 and m.realm.city_share==0 and m.realm.total(m.realm.livestock)==8000,"Retained garrison and patrol")
	expect(not a.act(m,"union") and not m.treaty(true),"No second annexation")
	return true
