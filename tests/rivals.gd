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
	var scenarios: Array[Callable]=[motives,provisions,aggression,relief,interception,defend_home,defend_wagon,consent,replay]
	for scenario in scenarios:
		m.reset()
		expect(scenario.call()==true,"Incomplete "+scenario.get_method())
	print("Rivals: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

const AI=March.Neighbours
const State=preload("res://valley/campaign_state.gd")
const Archive=preload("res://valley/archives.gd")

func motives() -> bool:
	var choices: Dictionary={}
	for i in 4:
		m.campaign(456)
		m.rivals.start(i,i)
		var n:=m.rivals
		var patrol: Dictionary=m.forces[2]
		var original: Vector2=patrol.p
		var moves:=m.end_season(true)
		expect(m.ending and m.season==0 and n.scene.site==Homes.CITY,"First decision is the city")
		expect(not State.safe(m),"Cannot save until all neighbours have acted")
		expect(n.city_news!="" and not n.city_news.contains("занята"),"Reachable watch for profile %d"%i)
		if i==AI.TRADER: expect(n.offer=="trade","Trader seeks extra toll income")
		if i==AI.ENVOY: expect(n.offer=="pass","Envoy seeks passage")
		if i==AI.PROTECTOR: expect(m.Squads.amount(m.realm.garrison)==400,"Secure the city before sending anyone else")
		if i==AI.CONQUEROR: expect(patrol.p==Homes.GATE,"Assemble at the gate")
		choices[patrol.p]=true
		for o: Dictionary in moves:
			expect(o.path[0]==original and o.path[-1]==patrol.p and o.cost<=60.0001,"The actual foot unit pays for its route")
			expect(is_equal_approx(m.left(patrol)+o.cost,60.),"No extra movement")
		m.continue_season()
		expect(m.season==0 and n.scene.site==Homes.TRIBE,"Second decision belongs to the clan")
		var c:=m.realm.clan
		if c.zone!=m.Homes.Clan.FOOTHILLS:
			expect(c.travel.camp and c.travel.cost+10.<=40.0001 and c.share==0.,"Family wagons must afford pitching")
		m.continue_season()
		expect(m.season==1 and not m.ending and State.safe(m),"Both neighbours end once")
		m.end_season()
		expect(not m.rivals.city_news.contains("занята"),"New watch is reachable")
		if i==AI.ENVOY: expect(c.contact and c.treasury<45,"Envoy pays for an introduction")
		if i==AI.CONQUEROR: expect(m.number(patrol)==400,"Muster foot in the city")
	expect(choices.size()==4,"Four distinctive movements")
	return true

func provisions() -> bool:
	m.campaign(567)
	m.rivals.start(AI.PROTECTOR,AI.PROTECTOR)
	var r:=m.realm
	var treasury:=r.city_treasury
	var s: int=r.population[Homes.CITY]
	var old_herd: int=r.livestock[Homes.TRIBE]
	m.end_season()
	expect(r.population[Homes.CITY]==s-200+ceili((s-200)*.009),"Recruitment comes from real people")
	expect(r.city_treasury==treasury-24+8+8+2+4-3,"Trade and city upkeep counted once")
	expect(r.livestock[Homes.TRIBE]==old_herd+240-54-36,"Family and mounted guard both eat")
	expect(m.previous_budget.troops==800 and m.total()==800,"No taxation of foreign companies")
	m.campaign(15)
	m.rivals.start(AI.PROTECTOR,AI.CONQUEROR)
	r=m.realm
	r.city_treasury=0
	r.livestock[Homes.TRIBE]=0
	r.grain_blocked=true
	r.livestock[Homes.CITY]=0
	m.end_season()
	expect(m.Squads.amount(r.garrison)==160 and m.number(m.forces[2])==160,"Starving patrol and guards pay attrition")
	expect(m.Squads.amount(r.kin)==240,"No free guards for nomads")
	expect(r.city_treasury>=0 and r.clan.treasury>=0,"Treasuries stay solvent")
	return true

func weak() -> void:
	m.campaign(547)
	m.rivals.start(AI.CONQUEROR,AI.PROTECTOR)
	m.forces.erase(1)
	m.reserve.resize(1)
	for i in 4:
		m.end_season()
		expect(not m.war and not m.encounter,"No surprise war")
	expect(m.rivals.warning==3 and m.realm.under_attack and m.message.contains("Угроза"),"Player has a whole season to react")

func aggression() -> bool:
	weak()
	m.end_season()
	expect(m.war and m.rivals.warning==-1 and not m.passage,"Attack after ignoring the warning")
	for i in 2:
		if m.encounter: break
		m.end_season()
	expect(m.encounter and m.encounter.incoming and m.encounter.actor==0,"Raid reaches the undefended camp")
	return true

func relief() -> bool:
	weak()
	expect(m.accords.act(m,"trade"),"Trade defuses the crisis")
	expect(m.rivals.warning<0 and not m.realm.under_attack,"Withdraw the threat immediately")
	m.end_season()
	expect(not m.war and not m.realm.under_attack and m.accords.deliveries==1,"Pact is respected immediately")
	m.campaign(451)
	m.rivals.start(AI.CONQUEROR,AI.ENVOY)
	m.realm.owned=true
	m.realm.clan.contact=true
	m.realm.clan.accept(m,false)
	m.forces.erase(2)
	m.end_season(true)
	expect(not m.ending and not m.rivals.city_news and not m.rivals.clan_news,"Subjects do not act as rivals")
	return true

func interception() -> bool:
	m.campaign(451)
	m.rivals.start(AI.CONQUEROR,AI.PROTECTOR)
	m.treaty(true)
	var moves:=m.end_season()
	if not m.encounter: return false
	var fight:=m.encounter
	expect(fight.incoming and fight.duel and fight.actor==1 and fight.enemy==2,"Player chooses defence and duel")
	expect(m.season==0 and m.ending and m.freight.last_delivery<0,"No settlement during a decision")
	expect(is_equal_approx(m.forces[2].p.distance_to(m.forces[1].p),m.CONTACT),"No position swap")
	expect(moves[0].path[-1]==m.forces[2].p and moves[0].cost<=60.,"March stops at first contact")
	expect(fight.forecast(0).won,"Equal strength favours our defender")
	fight.high=true
	expect(fight.forecast(0).attack==27000 and fight.forecast(0).defence==20000,"High ground belongs to defender")
	fight.high=false
	expect(m.resolve(0),"Resolve defensive battle")
	expect(m.season==0 and m.ending,"Report pauses the clock")
	m.close_report()
	expect(m.season==1 and not m.ending and m.freight.last_delivery==0,"Report resumes with clan, then ledger")
	var news:=0
	for line in m.logbook:
		if line.contains("Дозор атакует"): news+=1
	expect(news==1,"No second attack on resume")
	expect(State.valid(State.capture(m)),"Can save after a defence")
	return true

func defend_home() -> bool:
	m.campaign(7)
	m.rivals.start(AI.CONQUEROR,AI.TRADER)
	m.forces.erase(1)
	m.reserve.resize(1)
	m.treaty(true)
	m.end_season()
	if not m.encounter: return false
	expect(m.encounter.at_home and not m.realm.packed and not m.encounter.can_leave,"The pitched camp cannot evade capture")
	expect(not m.forces.has(0) and m.guard==100,"Camp guard is not a second force")
	m.resolve(0)
	m.close_report()
	expect(m.realm.defeated and m.realm.captive and not m.ending and not m.rivals.clan_news,"Defeat immediately stops turn")
	expect(m.season==0 and not m.previous_budget and m.end_season().is_empty(),"No settlement or further play on loss")
	var t:=m.ambitions.totals(m)
	print("Defeat before settlement ",t.season," seasons, ",t.hunger," crises, ",t.trade," trade")
	expect(t.hunger==0 and t.trade==0 and t.winters==0,"No phantom budget in defeat by capture")
	m.campaign(7)
	m.rivals.start(AI.CONQUEROR,AI.TRADER)
	m.forces.erase(1)
	m.reserve.resize(2)
	m.treaty(true)
	m.end_season()
	m.resolve(0)
	m.close_report()
	expect(m.guard==110 and not m.realm.packed and not m.forces.has(0),"A victorious home guard stays in camp")
	expect(State.valid(State.capture(m)),"Camp survivors restored to a valid state")
	return true

func defend_wagon() -> bool:
	m.campaign(78)
	m.rivals.start(AI.CONQUEROR,AI.ENVOY)
	m.forces.erase(1)
	m.reserve.resize(1)
	m.pack()
	var p:=m.realm.camp
	m.treaty(true)
	m.end_season()
	if not m.encounter: return false
	expect(not m.encounter.at_home and m.encounter.can_leave and m.encounter.actor==0,"A wagon has a retreat")
	m.withdraw()
	expect(m.realm.packed and m.realm.camp!=p and m.forces[0].p==m.realm.camp and m.guard==100,"Wagon and guard escape together")
	expect(m.season==1 and State.valid(State.capture(m)),"Clean post-retreat save")
	return true

func consent() -> bool:
	m.campaign(440)
	m.rivals.start(AI.TRADER,AI.ENVOY)
	var c:=m.realm.clan
	c.contact=true
	c.act(m,"protect")
	m.end_season()
	expect(c.zone==Homes.Clan.FOOTHILLS,"Respect a protected camp")
	expect(m.migration.set_out(m,0),"Agree on new grounds")
	var p:=c.p
	m.end_season()
	expect(c.p==p,"An envoy cannot spend a second move")
	expect(c.local_stock<=Homes.Clan.LOCAL_CAP,"Capacity bounded")
	return true

func replay() -> bool:
	m.campaign(546)
	m.rivals.start(AI.TRADER,AI.ENVOY)
	m.accords.act(m,"trade")
	var copy:=March.new()
	copy.start(m.nav.fixed,m.road)
	for i in 16:
		var source:=State.capture(m)
		expect(State.restore(copy,source),"Reload season %d"%i)
		var moves:=m.end_season(true)
		expect(m.ending and m.rivals.scene.site==Homes.CITY,"First observable order")
		if i%2: m.rivals.observing=false
		while m.ending and not m.encounter: moves.append_array(m.continue_season())
		var fast:=copy.end_season()
		expect(moves==fast and m.season==i+1,"Same movement orders on skip at %d"%i)
		expect(State.capture(copy)==State.capture(m),"World, RNG and journal identical at %d"%i)
		expect(m.freight.total_deliveries==i+1 and m.accords.deliveries==i+1,"Exactly one delivery per season")
		expect(State.valid(State.capture(m)) and not m.realm.defeated,"Save after each season")
	return true
