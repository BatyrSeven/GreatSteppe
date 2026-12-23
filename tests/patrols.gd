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
	var scenarios: Array[Callable]=[raid_villages,allegiance,disengage,border,duelling,provisions,threat,garrison,patrol_life,charges,relief]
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

func raid_villages() -> bool:
	var land:=m.realm.lands
	var seat: Dictionary=land.seats[18]
	seat.attached=true
	seat.known=true
	seat.loyalty=66
	seat.pledged=0
	var attacker: Dictionary=land.seats[15]
	attacker.known=true
	attacker.war=true
	attacker.motive=Patrol.CONQUEROR
	var raiders:=Patrol.deploy(m,attacker)
	if not raiders: return false
	var intent:=Patrol.target(m,attacker,raiders)
	var id:=20
	var gate:=March.Villages.gates[id]
	expect(intent.seat<0 and intent.unit<0 and intent.goal==gate,"Prefer an unguarded approach to a reinforced town")
	var normal:=m.forecast()
	var motions: Array=[]
	var msg:=Patrol.move(m,attacker,raiders,motions)
	expect(not msg.is_empty() and not m.encounter and motions.size()==1,"Visible raid without a siege")
	expect(March.Villages.raider(m,id)==raiders.id and not land.holds and m.realm.controls(18),"Neither ownership nor occupation changes")
	var quote:=m.forecast()
	expect(quote.crafts==normal.crafts-2 and quote.market==normal.market and quote.taxes==normal.taxes,"Only the workshop stops")
	var outlook:=March.Councils.outlook(m,quote,18,0)
	m.end_season()
	expect(m.previous_budget.crafts==quote.crafts and seat.loyalty==outlook.after,"Raid counted once at settlement")
	var save:=State.capture(m)
	if not State.valid(save): return false
	var broken:=save.duplicate(true)
	for row: Dictionary in broken.core.previous_budget.sites:
		if row.id==18: row.cut=4
	expect(not State.valid(broken),"Invalid loss type in prior ledger")
	expect(State.restore(m,save) and March.Villages.raider(m,id)==raiders.id,"Save during a raid")
	land=m.realm.lands
	raiders=m.forces[raiders.id]
	attacker=land.seats[15]
	m.forces[1].p=gate+Vector2(0,6)
	m.forces[1].rows.append_array(m.reserve)
	m.reserve=[]
	March.Squads.assign_rows(m.forces[1],m.forces[1].rows)
	expect(Patrol.target(m,attacker,raiders).goal!=gate,"An escort discourages another attack")
	m.forces[1].p=gate
	expect(March.Villages.raider(m,id)<0 and m.forecast().crafts==normal.crafts,"A real defender can reopen the gate")
	m.forces[1].p=March.Homes.START
	expect(land.act(m,15,"peace") and March.Villages.raider(m,id)<0,"A treaty is enough to resume supplies")
	return true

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
	m.rivals.settle(m,m.forecast().pastures)
	var after:=m.realm.livestock[6] as int
	var paid:=m.realm.city_treasury
	m.campaign(1114)
	post(12,m.realm.lands.gate(12),500)
	expect(m.realm.livestock[6]==city and m.realm.city_treasury==treasury,"Identical city accounts")
	m.rivals.settle(m,m.forecast().pastures)
	expect(m.realm.livestock[6]==after and m.realm.city_treasury==paid,"Only Akkala's troops draw on its purse")
	return true

const Patrol=March.Patrols
const World=March.World
const Squads=March.Squads

func weak_camp() -> void:
	m.campaign(1465)
	m.season=3
	m.rivals.start(0,1)
	m.realm.pitch(Homes.Grazing.centers[4],1)
	m.footprint()
	m.reserve.resize(1)
	m.realm.lands.seats[12].motive=Patrol.CONQUEROR

func threat() -> bool:
	weak_camp()
	var land:=m.realm.lands
	var s: Dictionary=land.seats[12]
	expect(Patrol.can_raid(m,s) and m.guard==100,"Weak camp near ambitious ruler")
	m.end_season()
	var u:=Patrol.field(m,12)
	if not u: return false
	expect(m.season==4 and Patrol.warning(m)==12 and not s.war,"One full season before attack")
	expect(u.foot==200 and u.p==land.gate(12) and m.realm.population[12]<1000,"Patrol hired from local population")
	var before:=State.capture(m)
	expect(State.valid(before) and u.source==12,"Save during warning")
	expect(land.act(m,12,"gift") and Patrol.warning(m)<0,"Gift staves off the raid")
	m.end_season()
	expect(not m.encounter and not s.war and not Patrol.field(m,12) and Squads.amount(s.rows)==400,"Demobilisation without casualties")
	if not State.restore(m,before): return false
	m.reserve.append_array(m.rolls.muster(100,0))
	m.end_season()
	expect(not m.encounter and not m.realm.lands.seats[12].war and Patrol.warning(m)<0,"Reinforce the camp instead")
	if not State.restore(m,before): return false
	var motions:=m.end_season()
	if not m.encounter: return false
	expect(m.ending and m.encounter.at_home and m.encounter.incoming and m.encounter.enemy==u.id,"Unopposed raid arrives")
	expect(not m.war and m.realm.lands.seats[12].war and m.encounter.theirs.count==200,"Regional attacker alone")
	expect(motions.any(func(order: Dictionary)->bool: return order.actor==u.id and order.cost<=60.),"Enemy follows real path")
	var first:=m.encounter.forecast(Battle.BALANCED)
	expect(m.resolve(Battle.BALANCED) and not first.won and m.realm.captive,"Weak Horde captured")
	m.close_report()
	expect(not m.ending and m.realm.defeated,"Defeat ends foreign turns")
	if not State.restore(m,before): return false
	m.end_season(true)
	var scenes: Array=[]
	while m.ending and not m.encounter:
		scenes.append(m.rivals.scene.site)
		m.continue_season()
	expect(m.encounter!=null and m.rivals.scene.site==12 and scenes.has(6),"Watch until Taraz initiates battle")
	expect(m.encounter.forecast(Battle.BALANCED)==first,"Skip cannot change the outcome")
	return true

func garrison() -> bool:
	m.campaign(2018)
	m.season=8
	var land:=m.realm.lands
	var target: Dictionary=land.seats[12]
	var s: Dictionary=land.seats[31]
	s.known=true
	s.war=true
	s.motive=Patrol.CONQUEROR
	target.attached=true
	target.pledged=0
	target.loyalty=100
	# A mobile raiding party, unlike a settled conqueror, takes goods and leaves.
	var u:=post(31,land.gate(12),400)
	var gold:=m.realm.gold
	var loot: int=s.treasury
	var herd: int=m.realm.livestock[12]
	var raised: int=m.realm.livestock[31]
	var response:=Patrol.move(m,s,u,[])
	if not m.encounter: return false
	var f:=m.encounter
	expect(response.contains("Тараз") and f.ward==12 and f.stronghold and not f.can_leave,"Garrison holds the gate")
	expect(f.ours.count==200 and f.forecast(Battle.BALANCED).attack==25000,"Walls protect defenders")
	expect(m.resolve(Battle.BALANCED) and not f.result.won and not target.rows,"Loss removes the actual garrison")
	expect(u.returning and s.losses==f.result.theirs.dead+f.result.theirs.captured,"Battle accounts and order to return")
	expect(m.realm.gold==gold-12 and s.treasury==loot+12,"Treasure transferred once")
	expect(m.realm.livestock[12]==herd-420 and m.realm.livestock[31]==raised+420,"Herd transferred once")
	m.close_report()
	expect(State.valid(State.capture(m)),"Archive after a raid")
	expect(State.capture(m).centres.get("accounts",{}).get("raids",0)==12,"Treasury should explain the 12 gold lost in the raid")
	m.realm.gold=4
	m.realm.livestock[12]=73
	u.returning=false
	u.share=1.
	Patrol.move(m,s,u,[])
	expect(not m.encounter and m.realm.gold==0 and m.realm.livestock[12]==0,"Empty gate is resolved without a fake decision")
	expect(State.capture(m).centres.get("accounts",{}).get("raids",0)==16,"Treasury should count only the four remaining coins after a second raid")
	u.share=1.
	expect(Patrol.target(m,s,u).recall,"Raiders must return before another raid")
	m.reset()
	m.realm.owned=true
	m.sync_access()
	u=post(15,Homes.GATE,200)
	land=m.realm.lands
	land.seats[15].known=true
	land.seats[15].war=true
	m.defend_seat(6,u)
	expect(m.resolve(Battle.BALANCED) and m.encounter.result.won,"Wall defence defeats equal force")
	expect(Squads.amount(m.realm.garrison)==m.encounter.result.ours.held and not m.realm.captive,"Use survivors only")
	return true

func patrol_life() -> bool:
	for id: int in Seat.SEATS:
		m.campaign(341+id)
		m.season=4
		var land:=m.realm.lands
		var s: Dictionary=land.seats[id]
		s.known=true
		s.standing=70
		if not land.act(m,id,"trade"): return false
		var men: int=m.realm.population[id]+Squads.amount(s.rows)
		var pocket: int=s.treasury
		var u:=Patrol.deploy(m,s)
		if not u: return false
		var position: Vector2=u.p
		expect(m.realm.population[id]+Squads.amount(s.rows)+m.number(u)==men,"No free troops at "+Seat.name_of(id))
		expect(s.rows and m.number(u)>0 and u.foreign and u.source==id,"Reserve and patrol coexist")
		expect((u.share==0. and s.treasury==pocket-24) or (u.share>0. and s.treasury==pocket),"Paid recruitment or draw existing guard")
		if not u.share:
			Patrol.move(m,s,u,[])
			expect(u.p==position,"Recruits cannot march on the turn they were raised")
		u.share=1.
		Patrol.move(m,s,u,[])
		expect(u.p!=position and u.share<1. and m.transit.allowed,"Reach assigned watch "+Seat.name_of(id))
		expect(not m.transit.reason(u.p) and State.valid(State.capture(m)),"Legal position and usable save")
		if id in World.KIN:
			var unit_id: int=u.id
			expect(land.act(m,id,"oath") and not u.foreign and u.share==0. and u.source==id,"Joining family brings its field banner")
			expect(land.act(m,id,"release") and not m.forces.has(unit_id),"Withdraw sworn patrol on secession")
			expect(m.realm.population[id]+Squads.amount(s.rows)==men,"Men return to the independent family")
		else:
			s.trade=false
			s.war=true
			s.occupied=true
			m.forces[1].p=land.gate(id)
			expect(land.act(m,id,"annex") and not m.forces.has(u.id),"Disarm local patrol on annexation")
			expect(m.realm.population[id]==men and not s.rows,"Patrol and defenders both return to civilian life")
	return true

func charges() -> bool:
	m.campaign(2533)
	m.season=4
	var land:=m.realm.lands
	var s: Dictionary=land.seats[12]
	# Use all 88 grain rations before adding patrols. At the normal
	# population 36 spare rations would feed all three companies.
	m.realm.population[12]=2100
	var snap:=State.capture(m)
	land.feed_reserve(m,12)
	var gold: int=s.treasury
	var herd: int=m.realm.livestock[12]
	if not State.restore(m,snap): return false
	land=m.realm.lands
	s=land.seats[12]
	var u:=post(12,land.gate(12),300)
	land.feed_reserve(m,12)
	expect(s.treasury==gold-3 and m.realm.livestock[12]==herd-36,"Three cavalry companies cost three gold and 36 food")
	m.realm.livestock[12]=0
	m.realm.population[12]=4000
	s.treasury=0
	land.feed_reserve(m,12)
	expect(m.number(u)==240 and Squads.amount(s.rows)==160,"Shortage affects both field and reserve")
	return true

func relief() -> bool:
	m.campaign(2102)
	m.rivals.start(0,1)
	var id:=27
	var land:=m.realm.lands
	var s: Dictionary=land.seats[id]
	s.known=true
	s.standing=43
	expect(land.act(m,id,"protect") and s.protect_due<=m.season+10 and s.protect_due>=m.season+3,"Finite guard obligation")
	expect(not land.act(m,id,"oath") and not land.act(m,id,"protect"),"No oath or repeated gift without protection")
	var saved:=State.capture(m)
	var before: int=m.realm.authority
	var due: int=s.protect_due
	while m.season<due:
		m.end_season()
		if m.ending or m.realm.defeated or m.court.pending: return false
	expect(Patrol.warning(m)==id and s.patron==Homes.CAMP and State.valid(State.capture(m)),"Final chance before obligation expires")
	m.end_season()
	expect(s.patron<0 and s.protect_due<0 and s.standing==35 and m.realm.authority==before-3,"Broken promise costs authority")
	if not State.restore(m,saved): return false
	land=m.realm.lands
	s=land.seats[id]
	m.forces[1].p=World.approach(id,true)
	m.end_season()
	expect(s.standing==69 and s.patron==Homes.CAMP and s.protect_due<0,"Provide protection at summer quarters")
	m.forces[1].p=Homes.START
	expect(land.act(m,id,"oath"),"Fulfilled obligation persists")
	return true
