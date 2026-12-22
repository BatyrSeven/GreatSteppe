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
	var scenarios: Array[Callable]=[allegiance,disengage,border,duelling,provisions]
	for scenario in scenarios:
		m.reset()
		expect(scenario.call()==true,"Incomplete "+scenario.get_method())
	print("Patrols: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

const State=preload("res://valley/campaign_state.gd")
const Seat=March.Frontier
const Battle=March.Battle

func post(id: int,p: Vector2,horse:=100) -> Dictionary:
	var label:=m.spawn(p,horse,0,true)
	var u: Dictionary=m.forces[label]
	u.source=id
	return u

func allegiance() -> bool:
	var land:=m.realm.lands
	var stranger:=post(12,m.forces[1].p)
	var neighbor:=post(15,Vector2(-9,10))
	m.choose(1)
	expect(m.preview(stranger.p,stranger.id).has("error"),"Cannot merge with a neutral foreigner")
	expect(land.act(m,12,"war") and m.hostile(stranger) and not m.war and not m.hostile(m.forces[2]),"Independent war")
	expect(m.preview(neighbor.p,neighbor.id).has("error"),"Another foreigner is still neutral")
	var hit:=m.contact(Vector2(-7,10),Vector2(-16,10))
	expect(hit.id==stranger.id,"Skip the closer friendly patrol")
	expect(not m.treaty(false) or m.hostile(stranger),"Akkala's passage does not cancel a separate war")
	var order:=m.commit(stranger.p,stranger.id)
	if not order.has("enemy") or not m.encounter: return false
	expect(m.encounter.enemy==stranger.id and "Тараз" in m.encounter.theirs.title,"Battle names the actual party")
	expect(m.resolve(Battle.AGGRESSIVE) and m.encounter.result.won,"Fight after contact in the same position")
	m.close_report()
	expect(m.forces.has(neighbor.id) and m.realm.lands.seats[15].losses==0,"Unrelated patrol unharmed")
	return true

func disengage() -> bool:
	var land:=m.realm.lands
	var u:=post(12,land.gate(12))
	var large:=post(15,land.gate(15),600)
	expect(m.rivals.field_force(m).id==2,"Akkala cannot commandeer another patrol")
	expect(m.treaty(true) and land.act(m,12,"war"),"Two separate wars")
	m.forces[1].share=.25
	m.choose(1)
	var route:=m.commit(u.p,u.id)
	if route.has("error") or not m.forces[1].plan: return false
	expect(m.accords.sign(m,Pact.WHITE) and m.forces[1].plan.join==u.id,"White peace only cancels related orders")
	expect(land.act(m,12,"peace") and not m.forces[1].plan,"Cancel attack when target becomes neutral")
	m.treaty(true)
	m.realm.occupied=true
	expect(m.accords.sign(m,Pact.ANNEX) and not m.forces.has(2),"Release Akkala's patrol")
	expect(m.forces.has(u.id) and m.forces.has(large.id) and large.foreign,"Local annexation does not erase distant banners")
	var state:=State.capture(m)
	expect(State.valid(state),"Two neutral patrols survive the save")
	state.core.forces[large.id].source=Homes.CAMP
	expect(not State.valid(state),"Reject foreign banner supplied by Horde")
	return true

func border() -> bool:
	var land:=m.realm.lands
	var u:=post(12,Vector2.ZERO)
	expect(not m.freight.checkpoint(m),"No bridge blockade at peace")
	m.treaty(true)
	expect(not m.freight.checkpoint(m),"Neutral patrol does not block a different war")
	expect(land.act(m,12,"war") and m.freight.checkpoint(m)=="Мост перекрыт","Blockade by the right faction")
	expect(land.act(m,12,"peace") and not m.freight.checkpoint(m) and not m.hostile(u),"Remove blockade after separate peace")
	return true

func duelling() -> bool:
	m.season=1
	var u:=post(12,m.forces[1].p)
	m.realm.lands.act(m,12,"war")
	m.defend(1,u)
	if not m.encounter or not m.encounter.duel: return false
	expect(m.encounter.incoming and "Тараз" in m.encounter.theirs.title,"Incoming battle identifies the origin")
	expect(is_same(m.encounter.duel.rival,u.captain),"Regional champion represents own army")
	var before:=m.leaders.rival_champion.duplicate()
	expect(m.challenge(0) and m.leaders.rival_champion==before,"No injury to an absent champion")
	return true

func provisions() -> bool:
	m.campaign(1114)
	var city:=m.realm.livestock[6] as int
	var treasury:=m.realm.city_treasury
	m.rivals.settle(m)
	var after:=m.realm.livestock[6] as int
	var paid:=m.realm.city_treasury
	m.campaign(1114)
	post(12,m.realm.lands.gate(12),500)
	expect(m.realm.livestock[6]==city and m.realm.city_treasury==treasury,"Identical city accounts")
	m.rivals.settle(m)
	expect(m.realm.livestock[6]==after and m.realm.city_treasury==paid,"Only Akkala's troops draw on its purse")
	return true
