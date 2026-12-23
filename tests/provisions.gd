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
	var scenarios: Array[Callable]=[priority,limits,danger,relief,persist,years,reserves,relocation]
	for scenario in scenarios:
		m.reset()
		expect(scenario.call()==true,"Incomplete "+scenario.get_method())
	print("Provisions: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)


const State=preload("res://valley/campaign_state.gd")
const Provisions=March.Economy.Provisions
const CAMP:=Homes.CAMP

func priority() -> bool:
	var r:=m.realm
	r.livestock[CAMP]=0
	var initial:=m.forecast()
	expect(initial.crisis and initial.sites[0].shortage==204,"No order means no payment")
	expect(Provisions.cycle(m) and r.provision==24,"Keep a reserve")
	var expected:=m.forecast()
	expect(expected.herd==296 and expected.gold==131 and expected.troops==800,"Exactly one lot and no births from purchased animals")
	expect(expected.herd_delta==296 and expected.gold_delta==-14,"Summary includes purchase")
	for i in 4: expect(m.forecast()==expected and r.gold==145 and r.livestock[CAMP]==0,"No duplicate debit")
	m.end_season()
	expect(m.previous_budget==expected and r.gold==131 and r.livestock[CAMP]==296 and r.seasonal_gold==-14,"Forecast equals actual")
	expect(not m.forecast().has("purchase_cost") and Provisions.near_shortage(m.forecast().sites[0]),"Warn before next shortage")
	expect(State.valid(State.capture(m)),"Zero pasture demand before purchase is valid")
	return true

func limits() -> bool:
	var r:=m.realm
	r.provision=24
	r.livestock[CAMP]=0
	r.gold=37
	var q:=m.forecast()
	expect(q.crisis and q.gold==35 and q.sites[0].no_purchase.contains("запас"),"Preserve 24 after troops eat")
	r.gold+=1
	expect(m.forecast().gold==24 and not m.forecast().crisis,"Inclusive threshold")
	r.gold=14
	expect(Provisions.cycle(m) and r.provision==0 and m.forecast().gold==0 and not m.forecast().crisis,"Player can waive the reserve")
	r.gold=13
	expect(m.forecast().crisis and m.forecast().sites[0].no_purchase.contains("золота"),"Do not buy with soldiers' pay")
	expect(Provisions.cycle(m) and r.provision==-1,"Back to manual purchases")
	r.gold=145
	r.provision=0
	r.livestock[CAMP]=500
	var offer:=March.Economy.forecast(m,CAMP,false)
	expect(offer.crisis and not offer.has("purchase_cost"),"Selling the last animals does not trigger an automatic repurchase")
	expect(m.exchange(CAMP,false) and m.forecast().crisis,"Price lock for the rest of the season")
	return true

func danger() -> bool:
	var r:=m.realm
	r.livestock[CAMP]=0
	r.provision=0
	expect(m.treaty(true) and m.forecast().sites[0].no_purchase.contains("мир"),"Closed market in war")
	m.treaty(false)
	expect(m.pack() and m.forecast().sites[0].no_purchase.contains("стоянка"),"Packed camp cannot buy from afar")
	m.reset()
	r=m.realm
	r.livestock[CAMP]=0
	r.provision=0
	r.population[CAMP]=15000
	var q:=m.forecast()
	expect(q.purchase_cost==12 and q.crisis and q.sites[0].shortage==136,"One lot cannot erase an unlimited deficit")
	expect(March.Economy.growth(15000,6000)==0 and March.Economy.growth(4499,4500)==1,"Existing residents survive above capacity")
	return true

func relief() -> bool:
	var r:=m.realm
	r.livestock[CAMP]=0
	m.end_season()
	expect(r.population[CAMP]==2835 and m.total()==640,"Hunger in the previous report")
	r.provision=24
	m.end_season()
	expect(not m.previous_budget.crisis and r.population[CAMP]>2835 and m.total()==640,"Recovery without restoring losses")
	m.reset()
	r=m.realm
	r.provision=0
	r.clan.joined=true
	r.clan.contact=true
	r.clan.loyalty=65
	r.livestock[Homes.TRIBE]=0
	r.livestock[CAMP]=0
	r.gold=12+m.forecast().upkeep-m.forecast().income
	var q:=m.forecast()
	expect(q.gold==0 and q.sites[0].purchase==500 and q.sites[1].shortage>0,"Help the most urgent center first")
	r.gold+=12
	q=m.forecast()
	expect(q.gold==0 and q.purchase_cost==24 and q.sites[1].purchase==500 and not q.crisis,"Separate lots at separate centers")
	m.end_season()
	expect(m.previous_budget==q and r.gold==0 and r.clan.loyalty>=65,"Relief prevented a hunger penalty")
	return true

func persist() -> bool:
	m.realm.provision=24
	m.realm.livestock[CAMP]=0
	m.end_season()
	var save:=State.capture(m)
	expect(State.restore(m,save) and m.realm.provision==24 and m.previous_budget.purchase_cost==12,"Save both the policy and receipt")
	save.centres.provision=100
	expect(not State.valid(save),"Unknown policy")
	save.centres.provision=0
	save.core.previous_budget.purchase_cost=11
	expect(not State.valid(save),"Incorrect price in the receipt")
	save.core.previous_budget.purchase_cost=12
	save.core.previous_budget.sites[0].purchase=700
	expect(not State.valid(save),"Incorrect lot size")
	return true

func years() -> bool:
	m.campaign(948)
	m.rivals.start(March.Neighbours.ENVOY,March.Neighbours.PROTECTOR)
	var r:=m.realm
	r.provision=0
	expect(m.purchase(CAMP,Homes.TENT) and m.accords.act(m,"trade"),"A market and a treaty sustain the herds")
	var spend:=0
	var hunger:=0
	for n in 200:
		var gold:=r.gold
		m.end_season()
		if m.encounter or r.defeated or m.season!=n+1: return false
		var q:=m.previous_budget
		var cost: int=q.get("purchase_cost",0)
		spend+=cost
		if q.crisis: hunger+=1
		expect(gold+q.income-q.upkeep-cost==r.gold,"Exact season balance %d"%n)
		if m.court.pending:
			expect(m.court.elect(m,m.court.ranking(m).front().id),"Honor the vote")
		expect(State.valid(State.capture(m)),"Campaign save after season %d"%m.season)
	expect(hunger==0 and spend>0 and m.total()==800 and m.season==200,"Fifty years without a supply collapse")
	expect(r.population[CAMP]==5250 and r.population[Homes.CITY]<=4000,"No exponential growth")
	print("50 years, seed 948. Gold ",r.gold,", purchased ",spend," gold, herd ",r.livestock[CAMP],", households ",r.population[CAMP],", strength ",m.total(),", crises ",hunger)
	return true

func reserves() -> bool:
	var r:=m.realm
	expect(not Provisions.change_target(m),"Manual trade has no standing target")
	r.provision=24
	r.livestock[CAMP]=800
	for wanted: int in [1,4,8,0]:
		expect(Provisions.change_target(m) and r.stockpile==wanted,"Cycle through actual stockpile options")
		var q:=m.forecast()
		expect(q.has("purchase_cost")==bool(wanted>=4) and not q.crisis,"Preemptive purchase at "+str(wanted))
	r.stockpile=8
	var saved:=State.capture(m)
	expect(State.restore(m,saved) and m.realm.stockpile==8,"Persistent target")
	saved.centres.stockpile=99
	expect(not State.valid(saved),"Reject invalid target")
	r=m.realm
	r.provision=0
	r.clan.joined=true
	r.clan.contact=true
	r.clan.loyalty=65
	r.livestock[10]=0
	r.gold=12+m.forecast().upkeep-m.forecast().income
	var q:=m.forecast()
	expect(q.sites[1].purchase==500 and not q.sites[0].has("purchase"),"A small real shortage takes priority over a large reserve")
	expect(q.sites[0].no_purchase.contains("золота"),"Budget explained")
	r.gold=145
	expect(m.exchange(CAMP,false) and not m.forecast().sites[0].has("purchase"),"No repurchase after direct sale")
	return true

func relocation() -> bool:
	const Archives=preload("res://valley/archives.gd")
	var path:=OS.get_environment("GREAT_STEPPE_FIXTURES")
	if not path: path="res://tests/fixtures"
	var old:=Archives.read_one(path.path_join("valley-v11.json"))
	var seasons: Array=[]
	for target: int in Provisions.TARGETS:
		if not old.has("state") or not State.restore(m,old.state): return false
		var r:=m.realm
		r.stockpile=target
		var cost:=0
		for t in range(m.season,200):
			m.end_season()
			if m.encounter or m.realm.defeated or m.season!=t+1: return false
			cost+=m.previous_budget.get("purchase_cost",0)
			if m.ambitions.pending: m.ambitions.continue_reign()
			if m.court.pending and not m.court.elect(m,m.court.ranking(m).front().id): return false
		expect(m.ambitions.hunger==0 and m.total()==1200 and State.valid(State.capture(m)),"Healthy long-term settlement")
		var camp: int=r.livestock[CAMP]
		var city: int=r.livestock[6]
		var gold:=r.gold
		if not m.pack(): return false
		var length:=0
		for t in 10:
			m.end_season()
			if m.previous_budget.crisis: break
			length+=1
		seasons.append(length)
		print("Reserve ",target,"   seed 0 from t=13 to t=200, gold ",gold,", spent ",cost,", camp ",camp,", city ",city,", supplied seasons after packing ",length)
	expect(seasons==[1,2,5,7],"Travel time includes cattle lost to frost")
	return true
