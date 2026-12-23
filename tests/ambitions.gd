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
	var scenarios: Array[Callable]=[nomads,cities,long_game,last_household]
	for scenario in scenarios:
		m.reset()
		expect(scenario.call()==true,"Incomplete "+scenario.get_method())
	print("Ambitions: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

const State=preload("res://valley/campaign_state.gd")
const Goals=March.Ambitions

func season() -> bool:
	var before:=m.season
	m.end_season()
	if m.encounter or m.realm.defeated or m.ending or m.season!=before+1: return false
	expect(State.valid(State.capture(m)),"Valid save at "+m.date())
	expect(m.realm.gold>=0 and m.total()>0,"Paid and defended at "+m.date())
	return true

func open_nomads() -> bool:
	m.campaign(1223)
	if not m.ambitions.track(m,Goals.OATH): return false
	var r:=m.realm
	r.provision=0
	if not m.purchase(9,Homes.TENT) or not m.accords.act(m,"trade"): return false
	for id: int in [27,28,29]:
		if not r.lands.act(m,id,"envoy"): return false
	for t in 20:
		for id: int in [27,28,29]:
			if not r.lands.seats[id].known or r.lands.hands(id): continue
			if r.lands.relation(id)<55: r.lands.act(m,id,"gift")
			if r.lands.relation(id)>=55: r.lands.act(m,id,"oath")
		if not season(): return false
		expect(not m.ambitions.earned and Goals.city(m)<0,"No city needed, no early title")
	return m.court.pending and m.ambitions.cohort(m).size()==3

func open_trade() -> bool:
	m.campaign(0)
	var r:=m.realm
	r.provision=0
	if not m.ambitions.track(m,Goals.TRADE) or not m.accords.act(m,"trade"): return false
	for id: int in [15,18]:
		if not r.lands.act(m,id,"envoy"): return false
	for t in 13:
		if m.accords.standing<85 and not r.owned: m.accords.act(m,"gift")
		if not r.owned and not m.accords.error(m,"union"): m.accords.act(m,"union")
		if r.owned and r.level<6 and not r.unavailable(6,Homes.UPGRADE,m.season): m.purchase(6,Homes.UPGRADE)
		for id: int in [12,15,18]:
			if not r.lands.seats[id].known or r.lands.seats[id].trade: continue
			if r.lands.relation(id)<25: r.lands.act(m,id,"gift")
			if r.lands.relation(id)>=25: r.lands.act(m,id,"trade")
		if not season(): return false
		expect(not m.ambitions.earned,"No early award at "+m.date())
	return m.ambitions.streak==7 and m.realm.owned

func election() -> bool:
	return m.court.elect(m,m.court.ranking(m)[0].id)

func nomads() -> bool:
	if not open_nomads(): return false
	var winter:=State.capture(m)
	expect(not m.ambitions.track(m,Goals.TRADE),"Resolve the election first")
	if not election(): return false
	for t in 4:
		if not season(): return false
		if t<3: expect(not m.ambitions.earned,"Stay bound for a full year after the succession")
	expect(m.ambitions.pending==Goals.OATH and not m.realm.owned,"Voluntary union across two reigns")
	var result:=State.capture(m)
	var award: Dictionary=m.ambitions.earned[Goals.OATH]
	expect(award.season==24 and award.clans==[27,28,29] and award.elections==1 and award.people==m.realm.total(m.realm.population),"Accurate page in the chronicle")
	print("Nomad path ",award)
	if not State.restore(m,winter) or not election(): return false
	for t in 4:
		if not season(): return false
	expect(State.capture(m)==result,"Save before election, identical after winter")
	m.ambitions.continue_reign()
	expect(m.ambitions.chosen==0 and m.ambitions.pending==0 and not m.ambitions.track(m,Goals.OATH),"One celebration")
	if not season(): return false
	expect(m.ambitions.earned[Goals.OATH]==award and m.ambitions.track(m,Goals.TRADE),"Immutable history after changing ambitions")
	var bad:=result.duplicate(true)
	bad.ambitions.earned[1].clans=[27,27,27]
	expect(not State.valid(bad),"No clone clans")
	bad=result.duplicate(true)
	bad.ambitions.earned[1].ruler=999
	expect(not State.valid(bad),"Unknown ruler")
	bad=result.duplicate(true)
	bad.ambitions.pending=2
	expect(not State.valid(bad),"Forged celebration")
	if not State.restore(m,winter) or not election(): return false
	if not m.realm.lands.act(m,28,"release"): return false
	for t in 4:
		if not season(): return false
	expect(not m.ambitions.earned,"Lost partner after election")
	if not State.restore(m,winter) or not election(): return false
	m.realm.lands.seats[28].loyalty=50
	if not season() or not m.realm.lands.act(m,28,"gift"): return false
	for i in 3:
		if not season(): return false
	expect(m.realm.lands.seats[28].loyalty>55 and not m.ambitions.earned,"Late gift cannot rewrite earlier mistrust")
	if not State.restore(m,winter) or not election(): return false
	m.realm.lands.seats[29].coerced=true
	for t in 4:
		if not season(): return false
	expect(not m.ambitions.earned,"Forced obedience is insufficient")
	return true

func cities() -> bool:
	if not open_trade(): return false
	var earlier:=State.capture(m)
	if not season(): return false
	var a:=m.ambitions
	expect(a.pending==Goals.TRADE and a.streak==8 and a.earned[2].city==6,"Two years of trade and supply")
	var result:=State.capture(m)
	print("Mixed path ",a.earned[2])
	expect(State.restore(m,result) and m.ambitions.pending==2,"Restore a pending ending")
	m.ambitions.continue_reign()
	if not season(): return false
	expect(not m.ambitions.pending and m.ambitions.earned==a.earned,"No repeated victory")
	if not State.restore(m,earlier) or not m.realm.lands.act(m,12,"stop") or not season(): return false
	expect(m.ambitions.streak==0 and m.ambitions.best==7 and m.ambitions.issue.contains("2 / 3") and not m.ambitions.earned,"Missing route resets streak")
	if not State.restore(m,earlier): return false
	m.realm.livestock[9]=0
	m.realm.provision=-1
	if not season(): return false
	expect(m.ambitions.streak==0 and m.ambitions.hunger==1 and not m.ambitions.earned,"No famine loophole")
	if not State.restore(m,earlier) or not m.ambitions.track(m,0) or not season(): return false
	expect(not m.ambitions.pending and m.ambitions.earned.has(2),"Untracked prize, uninterrupted play")
	return true

func long_game() -> bool:
	if not open_trade(): return false
	for i in range(m.season,200):
		if not season(): return false
		if m.ambitions.pending: m.ambitions.continue_reign()
		if m.court.pending and not election(): return false
		if m.season%10==0:
			var data:=State.capture(m)
			if not State.restore(m,data): return false
			expect(data==State.capture(m),"Ten-season restore")
			m.choose(1)
			expect(m.own() and m.left(m.movers())>0,"Orders available")
	expect(m.season==200 and m.court.decisions>=4 and m.ambitions.winters==50,"Fifty years")
	print("Mixed, 50 years. Trade ",m.ambitions.trade_income,", gold ",m.realm.gold,", people ",m.realm.total(m.realm.population),", herd ",m.realm.total(m.realm.livestock),", troops ",m.total(),", rulers ",m.court.decisions+1,", shortages ",m.ambitions.hunger)
	return true

func last_household() -> bool:
	m.campaign(192)
	var crises:=0
	var income:=0
	for t in 129:
		if m.court.pending and not election(): return false
		m.end_season()
		if m.encounter or m.ending or m.season!=t+1: return false
		crises+=int(m.previous_budget.crisis)
		income+=int(m.previous_budget.trade)
		if t<128 and m.realm.defeated: return false
	var report:=m.ambitions.totals(m)
	print("Defeat after settlement ",report.season," seasons, ",crises," crises, chronicle ",report.hunger)
	expect(m.realm.defeated and m.previous_budget.crisis and crises==105,"Loss was caused by the last budget")
	expect(report.hunger==crises and report.trade==income,"Show all settled budgets including the last")
	expect(report.winters==32 and not m.ambitions.pending and not m.ambitions.earned,"Survived winters and no prize")
	m.end_season()
	expect(m.ambitions.totals(m)==report,"Stopped campaign cannot charge the final budget twice")
	return true
