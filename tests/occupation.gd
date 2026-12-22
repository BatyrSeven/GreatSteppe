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
	var scenarios: Array[Callable]=[annex,recover,relieve,terms,final_town,central,invalid]
	for scenario in scenarios:
		m.reset()
		expect(scenario.call()==true,"Incomplete "+scenario.get_method())
	print("Occupation: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)


const State=preload("res://valley/campaign_state.gd")
const Hold=March.Occupation
func hold_city(camp:=true) -> bool:
	m.campaign(2018)
	m.season=8
	var r:=m.realm
	var land:=r.lands
	var post: Dictionary=land.seats[12]
	post.attached=true
	post.known=true
	post.pledged=0
	post.loyalty=100
	var s: Dictionary=land.seats[15]
	s.known=true
	s.motive=m.Patrols.CONQUEROR
	land.act(m,15,"war")
	var u: Dictionary=m.forces[m.spawn(land.gate(12),400,0,true)]
	u.source=15
	if not camp:
		r.captive=true
		m.reserve=[]
		m.forces[1].source=12
		m.footprint()
	m.end_season()
	if not m.encounter or m.encounter.ward!=12: return false
	if not m.resolve(0) or m.encounter.result.won: return false
	m.close_report()
	return land.holds.has(12) and land.holds[12].unit==u.id and m.season==9

func annex() -> bool:
	if not hold_city(): return false
	var r:=m.realm
	var land:=r.lands
	expect(r.controls(12) and not r.service(12) and land.holds[12].due==10,"Occupation preserves title without service")
	expect(not land.act(m,12,"hire") and not land.act(m,12,"build") and not m.exchange(12,true),"An occupier blocks local orders")
	var frozen:=m.forecast().sites.back() as Dictionary
	expect(frozen.held and frozen.trade+frozen.taxes+frozen.crafts+frozen.market==0 and frozen.herd_delta==0,"No income exported from an occupied town")
	var save:=State.capture(m)
	expect(State.valid(save) and State.restore(m,save),"Cold load with an active front")
	r=m.realm
	land=r.lands
	var u: Dictionary=m.forces[land.holds[12].unit]
	m.forces[1].source=12
	m.end_season()
	expect(m.season==10 and land.holds.has(12) and m.forces[1].source==9 and u.p==land.gate(12),"Support shifts to the camp while the aggressor stands at the gates")
	expect(State.valid(State.capture(m)),"Save on last day")
	m.end_season()
	expect(not land.holds and not r.controls(12) and not r.defeated and not land.seats[15].war,"The city signs a treaty at the deadline")
	expect(u.returning and r.population[12]>0 and State.valid(State.capture(m)),"The occupier leaves local families alive")
	return true

func recover() -> bool:
	if not hold_city(): return false
	var land:=m.realm.lands
	var gold:=m.realm.gold
	var money: int=land.seats[15].treasury
	var fee:=land.cost(15,"peace")
	expect(fee==34 and land.act(m,15,"peace") and not land.holds,"One negotiated price")
	expect(m.realm.gold==gold-fee and land.seats[15].treasury==money+fee,"Compensation paid once to the actual rival")
	expect(not land.act(m,15,"peace") and m.realm.gold==gold-fee,"No repeat payment")
	expect(m.realm.controls(12) and land.act(m,12,"hire"),"Reinforce at once")
	expect(State.valid(State.capture(m)),"Restored town")
	return true

func relieve() -> bool:
	if not hold_city(): return false
	m.end_season()
	var land:=m.realm.lands
	var relief:=m.spawn(land.gate(12)+Vector2(23,3),600,0)
	m.choose(relief)
	var attack:=m.commit(land.gate(12),-1,false,12)
	if not m.encounter: return false
	var f:=m.encounter
	expect(f.enemy==land.holds[12].unit and attack.enemy==f.enemy and f.rescue==12 and f.stronghold,"Right click finds the real foreign formation")
	expect(f.forecast(0).defence==f.theirs.count*125,"A relief army must overcome the walls")
	expect(m.resolve(0) and f.result.won and not land.holds,"Liberation by force")
	m.close_report()
	expect(m.realm.controls(12) and land.seats[15].war and m.forecast().sites.back().taxes>0,"No forced peace after liberation")
	m.end_season()
	expect(m.realm.controls(12) and State.valid(State.capture(m)),"Deadline void after successful counterattack")
	return true

func terms() -> bool:
	if not hold_city(): return false
	var land:=m.realm.lands
	m.realm.gold=0
	expect(not land.act(m,15,"peace") and m.realm.controls(12),"Cannot pretend to have paid")
	expect(land.act(m,15,"cede") and not m.realm.controls(12) and not land.holds and not land.seats[15].war,"Surrender the district")
	expect(m.realm.authority==44 and not m.realm.defeated,"Retain the camp after surrender")
	return true

func final_town() -> bool:
	if not hold_city(false): return false
	expect(not m.realm.defeated and m.realm.controls(12),"The last occupied city still counts")
	var save:=State.capture(m)
	expect(State.valid(save),"Army alone with a city under occupation")
	m.end_season()
	expect(not m.realm.defeated and m.realm.lands.holds,"Last chance for peace")
	m.end_season()
	expect(m.realm.defeated and not m.ending and not m.encounter and not State.safe(m),"Last treaty ends the campaign")
	expect(State.restore(m,save) and m.realm.lands.act(m,15,"peace") and not m.realm.defeated,"Earlier save offers an escape")
	expect(State.restore(m,save) and m.realm.lands.act(m,15,"cede") and m.realm.defeated,"Immediate concession also ends campaign")
	return true

func central() -> bool:
	m.campaign(802)
	m.accords.annex(m,false)
	m.sync_access()
	var r:=m.realm
	var land:=r.lands
	var s: Dictionary=land.seats[12]
	s.motive=3
	s.known=true
	land.act(m,12,"war")
	r.pitch(Homes.WINTER_CAMP,0)
	m.footprint()
	var troop:=m.spawn(Homes.GATE,0,200,true)
	m.forces[troop].source=12
	m.defend_seat(6,m.forces[troop])
	expect(not m.encounter and r.owned and land.holds.has(6),"An empty Akkala falls without tactics")
	expect(not m.purchase(6,Homes.FOOT) and not m.forecast().freight.open,"Akkala cannot levy, trade or take tolls")
	expect(State.valid(State.capture(m)) and land.act(m,12,"cede"),"Lasting treaty for a central city")
	expect(not r.owned and r.packed and m.forces.has(0) and m.passage and m.accords.status==Pact.WHITE,"Horde evacuates the lost winter camp")
	expect(State.valid(State.capture(m)),"Valid position after signing")
	m.end_season()
	expect(not m.passage and State.valid(State.capture(m)),"Permit expires and border rules return")
	return true

func invalid() -> bool:
	if not hold_city(): return false
	var save:=State.capture(m)
	var id: int=save.lands.holds[12].unit
	save.lands.holds[12].unit=1
	expect(not State.valid(save),"Player cannot be their own occupier")
	save.lands.holds[12].unit=id
	save.lands.holds[12].due=100
	expect(not State.valid(save),"Bad treaty deadline")
	save.lands.holds[12].due=10
	save.core.forces[id].p=Vector2.ZERO
	expect(not State.valid(save),"Army far from the gate")
	m.forces[id].p=Vector2.ZERO
	Hold.check(m)
	expect(not m.realm.lands.holds and m.realm.controls(12),"Neutralize a front when the army leaves")
	return true
