extends RefCounted
## State at an order boundary. The rendering graph, routes and input widgets
## are rebuilt. No value from disk is used as a property name or a resource path.
const March=preload("res://valley/march.gd")
const Homes=March.Homes
const Squads=March.Squads
const CITY=Homes.CITY
const CAMP=Homes.CAMP
const TRIBE=Homes.TRIBE
const Frontier=Homes.Frontier
const World=Frontier.World
const CENTRES:=[CAMP,CITY,TRIBE,12,15,18,21,24,27,28,29,30,31,32]
const LANDS:="holds seats unions season_paid bulletin last_raid"
const CORE:="season serial forage reserve guard_share forces selected station marked previous_budget war passage"
const POLITICS:="active state office seed owners purses rulers relations causes ledger inbox votes coalitions wars journal serial cash_delta progress won last_news mandate goods offers changes attackers next_vote"
const ECONOMY:="stockpile provision last_fair exchange_gold rent_paid grazing_until seasonal_gold accounts city_treasury city_loyalty tax_orders under_attack grain_blocked craft_blocked gold authority loot prisoners missing recruitment_cost construction_cost infantry_season camp rally packed captive lock_turn occupied owned level city_share buildings garrison kin population livestock"
const CLAN:="treasury spent authority leader standing patronage contact joined other_lord hostile defeated coerced loyalty protection gift_turn oath_turn aid_turn joining_turn grazing_gift call_turn ultimatum grievance motion_turn p zone goal share local_stock winter_until"
const ACCORDS:="standing pass_until alliance_until last_gift last_levy status trade deliveries spent governor"
const Goals=March.Ambitions
const AMBITIONS:="chosen pending earned since streak best issue began battles wins killed losses trade_income hunger winters peak"
const Stories=March.Petitions
const STORIES:="seed next_at current follow last history gold_delta wind_plot wind_until"
const COURT:="princes ruler candidates accession next_spring pending senior last_office last_feast last_betrothal nominee pledged supporters alliances marriages ties history decisions disputed spent news"
const NEIGHBOURS:="active city clan warning last_muster last_petition city_news clan_news offer"
const FREIGHT:="guard reserved last_delivery total_deliveries escorted blocked"
const PEOPLE:="people champions rival_champion posts"
const MAP:="shu"
const MAX_TURN:=1000000
const MAX_COUNT:=1000000000
const MAX_FORCES:=800

static func safe(m: March) -> bool:
	return not m.ending and not m.encounter and m.meetings.is_empty() and not m.realm.defeated

static func take(o: Object,names: String) -> Dictionary:
	var data: Dictionary={}
	for key in names.split(" "): data[key]=o.get(key)
	return data.duplicate(true)

static func put(o: Object,names: String,data: Dictionary) -> void:
	for key in names.split(" "):
		if key in ["people","champions"]:
			var list: Array=o.get(key)
			list.assign(data[key])
		else: o.set(key,data[key])

static func capture(m: March,view: Dictionary={}) -> Dictionary:
	if not safe(m): return {}
	var base:=take(m,CORE)
	# An unpitched Horde's wagon and its guard refer to the same companies.
	if base.forces.has(0): base.forces[0].erase("rows")
	return {"map":MAP,"core":base,"squad_serial":m.rolls.serial,"centres":take(m.realm,ECONOMY),
		"ambitions":take(m.ambitions,AMBITIONS),"politics":take(m.politics,POLITICS),
		"lands":take(m.realm.lands,LANDS),"petitions":take(m.petitions,STORIES),
		"court":take(m.court,COURT),"rivals":take(m.rivals,NEIGHBOURS),"clan":take(m.realm.clan,CLAN),"accords":take(m.accords,ACCORDS),"silk":take(m.freight,FREIGHT),
		"leaders":take(m.leaders,PEOPLE),"chronicle":Array(m.logbook),"view":view.duplicate(true),
		"duels":[m.duel_rng.seed,m.duel_rng.state],"councils":[m.council_rng.seed,m.council_rng.state]}

static func restore(m: March,snapshot: Dictionary) -> bool:
	if not valid(snapshot): return false
	var d:=snapshot.duplicate(true)
	m.reset()
	put(m,CORE,d.core)
	put(m.politics,POLITICS,d.politics)
	put(m.rivals,NEIGHBOURS,d.rivals)
	put(m.court,COURT,d.court)
	put(m.petitions,STORIES,d.petitions)
	put(m.ambitions,AMBITIONS,d.ambitions)
	put(m.realm,ECONOMY,d.centres)
	put(m.realm.lands,LANDS,d.lands)
	put(m.realm.clan,CLAN,d.clan)
	# Through 9.3 an early departure could leave an obsolete payment marker.
	if not (m.passage or m.family_pass()) or m.realm.clan.winter_until<=m.season: m.realm.clan.winter_until=-1
	put(m.accords,ACCORDS,d.accords)
	put(m.freight,FREIGHT,d.silk)
	put(m.leaders,PEOPLE,d.leaders)
	m.rolls.serial=d.squad_serial
	m.logbook=PackedStringArray(d.chronicle)
	m.duel_rng.seed=d.duels[0]
	m.duel_rng.state=d.duels[1]
	m.council_rng.seed=d.councils[0]
	m.council_rng.state=d.councils[1]
	if m.forces.has(0): Squads.assign_rows(m.forces[0],m.reserve)
	m.message="Поход восстановлен. "+m.date()+"."
	m.footprint()
	m.nav.access(m.war or m.passage or m.realm.owned)
	m.measure()
	return true

static func structure(data: Variant,example: Dictionary) -> bool:
	if not data is Dictionary: return false
	for key: Variant in example:
		if not data.has(key) or typeof(data[key])!=typeof(example[key]): return false
		if data[key] is int and (data[key]<-MAX_COUNT or data[key]>MAX_COUNT): return false
	return true

static func pair(data: Variant) -> bool:
	return data is Array and data.size()==2 and data[0] is int and data[1] is int

static func fraction(v: Variant) -> bool:
	return v is float and is_finite(v) and v>=0. and v<=1.000001

static func point(v: Variant) -> bool:
	return v is Vector2 and v.is_finite() and March.Routes.World.inside(v)

static func entities(rows: Variant,seen: Dictionary,serial: int) -> bool:
	if not rows is Array or rows.size()>4096: return false
	for row: Variant in rows:
		if not structure(row,{"id":1,"mounted":false,"size_now":1,"full":1}): return false
		if row.id<1 or row.id>serial or seen.has(row.id): return false
		if row.full!=(100 if row.mounted else 200) or row.size_now<=0 or row.size_now>row.full: return false
		if not row.get("ready",0) is int or row.get("ready",0)<0 or row.get("ready",0)>MAX_TURN: return false
		if row.get("clan",-1) not in [-1,TRIBE] and row.get("clan",-1) not in World.KIN: return false
		seen[row.id]=true
	return true

static func character(person: Variant) -> bool:
	if not structure(person,{"id":0,"name":"","portrait":0,"skill":0}): return false
	if person.name.is_empty() or person.name.length()>90 or not person.get("dead",false) is bool: return false
	for key in ["last_duel","duel_wins","ready"]:
		var n: Variant=person.get(key,0)
		if not n is int or n< -1 or n>MAX_TURN+2: return false
	return person.portrait in range(9) and person.skill in range(21)

static func leadership(group: Dictionary,base: RefCounted) -> bool:
	if group.people.size()!=base.people.size() or group.champions.size()!=base.champions.size(): return false
	for i in group.people.size():
		var person: Variant=group.people[i]
		if not character(person) or not structure(person,base.people[i]) or person.id!=i: return false
		if person.level not in [0,1,2] or person.xp<0 or person.xp>200 or person.level!=floori(person.xp/100.): return false
		if person.wins<0 or person.wins>person.battles or person.art not in range(10): return false
		if person.loyalty<0 or person.loyalty>100 or person.fame<0 or person.fame>100: return false
	for fighter: Variant in group.champions:
		if not character(fighter): return false
	return character(group.rival_champion)

static func itinerary(plan: Dictionary,unit: Dictionary,serial: int) -> bool:
	if not plan: return true
	if not structure(plan,{"p":Vector2.ZERO,"site":0,"join":0,"back":false,"due":0,"assault":false,"supply":0,"line":PackedVector2Array()}): return false
	if not point(plan.p) or plan.due<0 or plan.due>MAX_TURN or plan.site< -1 or plan.site>Homes.Grazing.LAST: return false
	if plan.join==unit.id or plan.join< -1 or plan.join>serial or plan.line.size()>4096: return false
	for position: Vector2 in plan.line:
		if not point(position): return false
	return true

static func troops(d: Dictionary) -> bool:
	var base: Dictionary=d.core
	var r: Dictionary=d.centres
	var seen: Dictionary={}
	var leading: Dictionary={}
	# A governor and a field commander draw from the same three officers.
	for town: Variant in d.leaders.posts:
		if not town is int or not March.Councils.city(town) or town in d.lands.holds: return false
		if not (r.owned if town==CITY else d.lands.seats[town].attached): return false
		var id: Variant=d.leaders.posts[town]
		if not id is int or id<0 or id>=d.leaders.people.size() or leading.has(id): return false
		if March.Commanders.Duel.health(d.leaders.people[id],base.season): return false
		leading[id]=true
	var serial: int=d.squad_serial
	for seat: Dictionary in d.lands.seats.values():
		if not entities(seat.rows,seen,serial): return false
	for rows: Variant in [base.reserve,r.garrison,r.kin]:
		if not entities(rows,seen,serial): return false
	if base.forces.size()>MAX_FORCES or base.serial<=0 or base.serial>MAX_COUNT: return false
	if base.forces.has(0)!=r.packed: return false
	for key: Variant in base.forces:
		if not key is int or key<0 or key>base.serial: return false
		var u: Variant=base.forces[key]
		if not structure(u,{"id":0,"p":Vector2.ZERO,"foreign":false,"share":0.,"source":0,"plan":{},"leader":-1,"captain":{},"horse":0,"foot":0}): return false
		if key!=u.id or not point(u.p) or not fraction(u.share) or not character(u.captain): return false
		if u.captain.id!=-1 or not itinerary(u.plan,u,base.serial) or u.source not in CENTRES: return false
		if u.foreign:
			if u.leader!=-1 or (u.source!=CITY and u.source not in Frontier.SEATS): return false
			if u.source==CITY and r.owned: return false
			if u.source!=CITY and d.lands.seats[u.source].attached: return false
		if u.has("recovering") and (not character(u.recovering) or u.recovering.id!=-1): return false
		for opt in ["caravan_return","wagon","raider","returning"]:
			if not u.get(opt,false) is bool: return false
		if u.get("wagon",false)!=(key==0): return false
		if key==0:
			if u.p!=r.camp or u.source!=CAMP or u.has("rows") or u.foreign or u.leader!=-1: return false
		elif not entities(u.get("rows"),seen,serial) or u.rows.is_empty(): return false
		var roster: Dictionary={}
		Squads.assign_rows(roster,base.reserve if key==0 else u.rows)
		if roster.horse!=u.horse or roster.foot!=u.foot: return false
		if u.leader!=-1:
			if u.leader<0 or u.leader>=d.leaders.people.size() or leading.has(u.leader): return false
			if d.leaders.people[u.leader].get("dead",false): return false
			leading[u.leader]=true
	if base.selected!=-1 and not base.forces.has(base.selected): return false
	if base.station!=-1 and base.station not in CENTRES: return false
	var remaining: Array=base.marked.duplicate()
	if remaining:
		var selected_rows: Array=[]
		if base.station in Frontier.SEATS:
			selected_rows=d.lands.seats[base.station].rows
		elif base.station in CENTRES:
			selected_rows={CAMP:base.reserve,CITY:r.garrison,TRIBE:r.kin}[base.station]
		elif base.selected>0: selected_rows=base.forces[base.selected].rows
		for row: Dictionary in selected_rows:
			if row.get("ready",0)<=base.season: remaining.erase(row.id)
		if remaining: return false
	if not fraction(d.silk.reserved): return false
	if d.silk.guard!=-1:
		var guard: Variant=base.forces.get(d.silk.guard)
		if not guard or guard.foreign or guard.id<=0 or guard.p!=March.SilkRoad.MUSTER: return false
	return true

static func assets(d: Dictionary) -> bool:
	var r: Dictionary=d.centres
	if not Homes.Treasury.valid(r.accounts,d.core.season,r.seasonal_gold,MAX_COUNT): return false
	if not point(r.camp) or not point(r.rally) or not fraction(r.city_share) or not fraction(d.core.guard_share): return false
	if r.provision not in March.Economy.Provisions.MODES or r.stockpile not in March.Economy.Provisions.TARGETS: return false
	if r.gold<0 or r.authority<0 or r.authority>100 or r.city_treasury<0 or r.level<1 or r.level>10: return false
	if r.city_loyalty<0 or r.city_loyalty>100: return false
	if not r.owned and r.city_loyalty!=March.Councils.ESTABLISHED: return false
	for id: Variant in r.tax_orders:
		if not id is int or not March.Councils.city(id): return false
		if not (r.owned if id==CITY else d.lands.seats[id].attached): return false
		var law: Variant=r.tax_orders[id]
		if not law is int or law not in [March.Councils.RELIEF,March.Councils.LEVY]: return false
		if law==March.Councils.LEVY:
			var trust: int=r.city_loyalty if id==CITY else d.lands.seats[id].loyalty
			if trust<March.Councils.REQUIREMENT: return false
	if r.occupied and (r.owned or not d.core.war): return false
	if r.owned and d.core.war: return false
	if r.packed and r.captive: return false
	for store: Dictionary in [r.livestock,r.population]:
		for key in CENTRES:
			if not store.get(key) is int or store[key]<0 or store[key]>MAX_COUNT: return false
	var longest:=3 if d.politics.active else 2
	if r.grazing_until!=-1 and (r.grazing_until<=d.core.season or r.grazing_until>d.core.season+longest): return false
	if not r.packed and not r.captive and r.population[CAMP]>0:
		var index:=Homes.Grazing.meadow(r.camp)
		if index<0: return false
		var owner: int=Homes.Grazing.owners[index]
		if owner==CITY and not r.owned and r.grazing_until<0: return false
		if owner in Frontier.SEATS:
			var hold: Dictionary=d.lands.seats[owner]
			if not hold.attached and hold.lease<0: return false
	for key: Variant in r.buildings:
		if key not in [Homes.TENT,Homes.PEN] or not r.buildings[key] is int or r.buildings[key]<0 or r.buildings[key]>d.core.season+1: return false
	for key: Variant in r.last_fair:
		if key not in CENTRES or not structure(r.last_fair[key],{"season":0,"buy":false}): return false
	var c: Dictionary=d.clan
	if c.zone< -1 or c.zone>=Homes.Clan.PITCHES.size() or c.goal< -1 or c.goal>=Homes.Clan.PITCHES.size(): return false
	if not point(c.p) or not fraction(c.share) or c.loyalty<0 or c.loyalty>100 or c.standing< -100 or c.standing>100: return false
	if c.zone>=0 and c.p!=Homes.Clan.PITCHES[c.zone]: return false
	if c.winter_until< -1: return false
	if c.winter_until>d.core.season+longest:
		var booked:=false
		for row: Variant in d.politics.ledger:
			if not March.Clauses.legal_row(row): return false
			if row.kind=="pasture" and row.unit==-10 and not row.has("end") and row.get("until")==c.winter_until and row.get("delay",0)>0: booked=true
		if not booked: return false
	if c.zone==2 and not r.owned:
		var allowed: bool=d.core.passage
		for row: Variant in d.politics.ledger:
			if not March.Clauses.legal_row(row): return false
			if row.kind=="migration" and row.giver==6 and row.taker==d.politics.office and not row.has("end") and row.get("until") is int and row.until>d.core.season: allowed=true
		if not allowed or c.winter_until<=d.core.season: return false
	if c.joined and (c.hostile or c.other_lord or c.defeated or not c.contact): return false
	if c.local_stock<0 or c.local_stock>Homes.Clan.LOCAL_CAP or c.treasury<0: return false
	if (r.captive or r.population[CAMP]==0) and not r.owned and not (c.joined and r.population[TRIBE]>0):
		var valid_seat:=false
		for id: int in Frontier.SEATS:
			if d.lands.seats[id].attached and (id in World.CAPITALS or r.population[id]>0): valid_seat=true
		if not valid_seat: return false
	var a: Dictionary=d.accords
	if a.status not in range(March.Treaties.TERMS.size()) or a.standing< -100 or a.standing>100: return false
	var active: bool=a.status==March.Treaties.VASSAL or maxi(a.pass_until,a.alliance_until)>d.core.season
	if d.core.passage!=(active and not d.core.war and not r.owned): return false
	if d.core.forage.size()!=March.Economy.CAPACITY.size(): return false
	for i in d.core.forage.size():
		var amount: Variant=d.core.forage[i]
		if not amount is int or amount<0 or amount>March.Economy.CAPACITY[i]: return false
	return true

static func report(q: Dictionary,sample: March) -> bool:
	if not q: return true
	if q.has("lease_due"): return false
	if not q.get("contracts",0) is int or absi(q.get("contracts",0))>100000000: return false
	var example:=sample.forecast()
	if not structure(q,example) or not structure(q.freight,example.freight) or not structure(q.council,example.council): return false
	if q.has("departed") and (not q.departed is int or not March.Councils.city(q.departed) or q.season%4!=3): return false
	var departed:=false
	if not q.get("regional_trade",0) is int or q.get("regional_trade",0)<0: return false
	if q.has("links"):
		if not q.links is Array or q.links.size()>Frontier.SEATS.size(): return false
		var recorded: Dictionary={}
		var sum:=0
		for link: Variant in q.links:
			if not structure(link,Frontier.Markets.blank(-1)) or link.id not in Frontier.SEATS or recorded.has(link.id): return false
			if link.hub not in [-1,CITY,CAMP] and link.hub not in World.CAPITALS and link.hub not in World.KIN: return false
			if link.cost<0 or link.deliveries<0 or link.face<2 or link.face>7: return false
			if link.amount!=(0 if link.why else link.face) or link.enemy<0 or link.guard<0: return false
			if not point(link.where) or link.line.size()>4096 or link.why.length()>180: return false
			for p: Vector2 in link.line:
				if not point(p): return false
			recorded[link.id]=true
			sum+=int(link.amount)
		if sum!=q.get("regional_trade",0): return false
	if q.freight.status not in range(March.Treaties.TERMS.size()): return false
	if q.pastures.size() not in [3,Homes.Grazing.COUNT] or q.sites.size()>CENTRES.size() or q.armies.size()>MAX_FORCES+CENTRES.size(): return false
	for field: Variant in q.pastures:
		if not structure(field,example.pastures[0]) or not fraction(field.coverage) or not fraction(field.projected_coverage): return false
	var spend:=0
	var bags:=0
	for site: Variant in q.sites:
		if not structure(site,example.sites[0]) or site.id not in CENTRES or site.pasture< -1 or site.pasture>=Homes.Grazing.COUNT: return false
		if site.has("grain"):
			if not site.grain is int or site.grain<1 or site.grain>1000000000 or site.get("held",false): return false
			bags+=ceili(site.grain/25.)
		if site.has("cut") and (not March.Councils.city(site.id) or not site.cut is int or site.cut not in [1,2,3]): return false
		if site.id==q.get("departed",-1): departed=true
		if site.has("purchase"):
			if not site.purchase is int or site.purchase!=Homes.LOT or site.has("no_purchase"): return false
			spend+=Homes.BUY_PRICE
		if not site.get("no_purchase","") is String: return false
		if site.id==CAMP and site.pasture>=0:
			if site.pasture>=q.pastures.size(): return false
			var plot: Dictionary=q.pastures[site.pasture]
			if not plot.allowed or plot.projected_growth!=site.growth: return false
			if plot.demand<=plot.clan and site.herd>site.get("purchase",0): return false
		elif site.id!=CAMP and site.id not in World.KIN and site.pasture>3: return false
		elif site.pasture>=q.pastures.size(): return false
	if q.has("departed") and not departed: return false
	if not q.get("grain_used",0) is int or q.get("grain_used",0)!=bags: return false
	if not q.get("purchase_cost",0) is int or q.get("purchase_cost",0)!=spend: return false
	for unit: Variant in q.armies:
		if not structure(unit,March.Economy.formation("",0,[],[])): return false
	return true

static func view_ok(v: Dictionary) -> bool:
	if not v: return true
	if v.has("theme") and (not v.theme is int or v.theme not in [0,1,2,3,4]): return false
	if not structure(v,{"goal":Vector2.ZERO,"zoom":0.,"yaw":0.,"tilt":0.,"site":-1,"layer":0,"borders":0,"trade":0,"labels":true}): return false
	if not v.goal.is_finite() or v.goal.length()>520. or v.zoom<13. or v.zoom>510. or v.tilt<34. or v.tilt>78. or absf(v.yaw)>100000.: return false
	return v.site>=-1 and v.site<=Homes.Grazing.LAST and v.layer in [0,1,2] and v.borders in [0,1,2] and v.trade in [0,1,2]

static func government(d: Dictionary,sample: March) -> bool:
	if not structure(d.get("court"),take(sample.court,COURT)): return false
	var c: Dictionary=d.court
	var n: int=c.princes.size()
	if c.decisions<0 or n!=4+c.decisions or n>MAX_TURN or c.history.size()!=c.decisions: return false
	if c.disputed<0 or c.disputed>c.decisions or c.spent<0: return false
	if c.ruler<0 or c.ruler>=n or c.candidates.size()!=3 or c.senior not in [-1,0,1,2]: return false
	if c.accession<0 or c.accession>d.core.season or c.next_spring<=c.accession: return false
	for who: Variant in c.marriages:
		if not who is int or who not in range(3): return false
	if c.supporters.size()!=3 or c.alliances.size()!=3 or c.ties.size()!=3: return false
	for i in n:
		var prince: Variant=c.princes[i]
		if not structure(prince,March.Court.DEFAULTS[0]) or prince.id!=i: return false
		if prince.branch not in [0,1] or prince.father< -1 or prince.father>=i or prince.seniority not in [1,2,3]: return false
		if prince.name.is_empty() or prince.name.length()>64: return false
	var seen: Array=[c.ruler]
	for id: Variant in c.candidates:
		if not id is int or id<0 or id>=n or seen.has(id): return false
		seen.append(id)
	if c.nominee!=-1 and c.nominee not in c.candidates: return false
	for i in 3:
		if not c.supporters[i] is int or c.supporters[i] not in c.candidates: return false
		if not c.alliances[i] is int or c.alliances[i] not in [-1,0,1]: return false
		if c.alliances[i]>=0:
			if c.princes[c.supporters[i]].branch!=c.alliances[i]: return false
			var union: Variant=c.marriages.get(i)
			if not structure(union,{"bride":"","prince":0,"turn":0}): return false
			if union.prince<1 or union.prince>=n or union.bride!=March.Court.SPOUSES[i]: return false
			if union.turn<0 or union.turn>d.core.season or c.princes[union.prince].branch!=c.alliances[i]: return false
		elif c.marriages.has(i): return false
		if not c.ties[i] is int or absi(c.ties[i])>100: return false
		var pledge: Variant=d.leaders.people[i].get("last_pledge",-4)
		if not pledge is int or pledge< -4 or pledge>d.core.season: return false
	var current:=0
	var turn:=0
	for h: Variant in c.history:
		if not structure(h,{"from":0,"to":0,"season":0,"dispute":false,"paid":0}): return false
		if h.from!=current or h.to<0 or h.to>=n or h.paid not in [0,March.Court.COST_PEACE]: return false
		if h.season<turn or h.season>d.core.season: return false
		current=h.to
		turn=h.season
	return c.ruler==current and c.accession==turn

# Migrate at the original end of the squad serial, so no identity from a
# previous campaign is reused. No new household joins without consent.
static func add_regions(d: Dictionary) -> bool:
	if not d.get("centres") is Dictionary or not d.get("squad_serial") is int: return false
	if d.squad_serial<1 or d.squad_serial>MAX_COUNT-100: return false
	if not d.centres.get("population") is Dictionary or not d.centres.get("livestock") is Dictionary: return false
	var lands:=Frontier.new()
	var rolls:=Squads.new()
	rolls.serial=d.squad_serial
	lands.seed_households(rolls,d.centres.population,d.centres.livestock)
	d.squad_serial=rolls.serial
	d.lands=take(lands,LANDS)
	return true

static func add_meadows(d: Dictionary) -> bool:
	if not d.get("core") is Dictionary or not d.core.get("forage") is Array or d.core.forage.size()!=3: return false
	if not d.get("lands") is Dictionary or not d.lands.get("seats") is Dictionary: return false
	d.core.forage.append_array(Homes.Grazing.capacity.slice(3))
	for id: Variant in d.lands.seats:
		var s: Variant=d.lands.seats[id]
		if not s is Dictionary: return false
		s.lease=-1
	return true

static func add_patrols(d: Dictionary) -> bool:
	if not d.get("lands") is Dictionary or not d.lands.get("seats") is Dictionary: return false
	for s: Variant in d.lands.seats.values():
		if not s is Dictionary: return false
		s.protect_due=-1
		s.calm=-1
		s.pressure=0
	return true

static func add_steward(d: Dictionary) -> bool:
	if not d.get("centres") is Dictionary: return false
	d.centres.provision=-1
	return true

static func add_holds(d: Dictionary) -> bool:
	if not d.get("lands") is Dictionary: return false
	d.lands.holds={}
	return true

static func add_grievances(d: Dictionary) -> bool:
	if not d.get("lands") is Dictionary or not d.lands.get("seats") is Dictionary: return false
	for s: Variant in d.lands.seats.values():
		if not s is Dictionary: return false
		s.grievance=""
		s.change=""
	return true

static func occupations(d: Dictionary) -> bool:
	var land: Dictionary=d.lands
	var used:={}
	for id: Variant in land.holds:
		if not id is int or (id!=CITY and id not in World.CAPITALS): return false
		var front: Variant=land.holds[id]
		if not structure(front,{"unit":0,"source":0,"due":0}) or front.source not in World.CAPITALS: return false
		if used.has(front.source) or front.due<d.core.season or front.due>d.core.season+March.Occupation.TERM: return false
		used[front.source]=true
		var attacker: Dictionary=land.seats[front.source]
		if not attacker.war or attacker.occupied or attacker.attached: return false
		if id==CITY:
			if not d.centres.owned or d.centres.garrison: return false
		elif not land.seats[id].attached or land.seats[id].rows: return false
		var unit: Variant=d.core.forces.get(front.unit)
		if not unit or not unit.foreign or unit.source!=front.source: return false
		var expected: Vector2=Homes.GATE if id==CITY else World.info[id].p+Vector2(0.,6.)
		if unit.p.distance_to(expected)>1.: return false
	return true

static func regions(d: Dictionary) -> bool:
	var ref:=Frontier.new()
	ref.seed_households(Squads.new(),{},{})
	if not structure(d.get("lands"),take(ref,LANDS)): return false
	var lands: Dictionary=d.lands
	if lands.seats.size()!=Frontier.SEATS.size() or lands.unions.size()>3: return false
	if lands.season_paid<0 or lands.bulletin.length()>600: return false
	for id: int in Frontier.SEATS:
		var s: Variant=lands.seats.get(id)
		if not structure(s,ref.seats[id]) or s.id!=id or not fraction(s.share): return false
		var kin:=id in World.KIN
		if s.has("pitch") and (not kin or not s.pitch is int or s.pitch<0 or s.pitch>=Homes.Grazing.COUNT): return false
		if s.motive not in range(4) or s.level not in range(1,11) or s.treasury<0: return false
		if absi(s.standing)>100 or s.loyalty<0 or s.loyalty>100: return false
		if s.patron not in [-1,CAMP] or s.losses<0 or s.visits<0 or s.deliveries<0: return false
		if s.pressure<0 or s.pressure>d.core.season+1: return false
		if s.pressure and (s.war or s.trade or s.attached or not s.known): return false
		if s.calm< -1 or s.calm>d.core.season+Frontier.Patrols.PEACE: return false
		if s.protect_due!=-1 and (not kin or s.patron!=CAMP or s.protect_due<d.core.season or s.protect_due>d.core.season+10): return false
		if s.lease!=-1 and (s.war or s.attached or not s.known or s.lease<=d.core.season or s.lease>d.core.season+5): return false
		if s.occupied and not s.war: return false
		if s.trade and (not s.known or s.war or s.attached): return false
		if s.attached and (s.war or not s.known or s.pledged<0): return false
		if not s.attached and s.pledged!=-1: return false
		if not kin and (s.summer or s.coerced or s.leaving!=-1): return false
		if s.pasture<0 or s.pasture>9800 or s.winter<0 or s.winter>11200: return false
		for key in ["gift","envoy","pledged","escort","muster","last_build","battle_turn","leaving"]:
			if s[key]< -1 or s[key]>d.core.season+5: return false
		if s.news.length()>600 or s.change.length()>250 or s.grievance.length()>500: return false
	for zone: Variant in lands.unions:
		if not zone is int or zone<0 or zone>=Frontier.Unions.MEMBERS.size(): return false
		var g: Variant=lands.unions[zone]
		if not structure(g,Frontier.Unions.fresh(0,0)): return false
		if g.leader not in Frontier.Unions.MEMBERS[zone]: return false
		for id: int in Frontier.Unions.MEMBERS[zone]:
			if not lands.seats[id].attached or lands.seats[id].coerced: return false
		if g.influence<0 or g.influence>100 or g.tension<0 or g.tension>100: return false
		if g.calls<0 or g.calls>d.core.season+1 or g.news.length()>600: return false
		if g.established<0 or g.established>g.last_change or g.last_change>d.core.season: return false
		if (g.warning!=-1)!=(g.tension>=Frontier.Unions.FRACTURE): return false
		if g.warning!=-1 and (g.warning<d.core.season or g.warning>d.core.season+1): return false
		for key in ["last_levy","last_feast"]:
			if g[key]!=-4 and (g[key]<g.established or g[key]>d.core.season): return false
	return true

static func add_ambitions(d: Dictionary) -> bool:
	if not d.get("core") is Dictionary or not d.core.get("season") is int: return false
	var a:=Goals.new()
	a.began=d.core.season
	a.peak=0
	d.ambitions=take(a,AMBITIONS)
	return true

static func sound_totals(t: Dictionary) -> bool:
	for key in ["battles","wins","losses","killed","hunger","winters","peak"]:
		if t[key]<0: return false
	return t.wins<=t.battles

static func milestones(d: Dictionary,base: March) -> bool:
	if not structure(d.get("ambitions"),take(base.ambitions,AMBITIONS)): return false
	var a: Dictionary=d.ambitions
	var turn: int=d.core.season
	var personal: bool=d.politics.active and d.politics.changes.get("origin",d.politics.office)!=March.Sovereignty.KAZAKH
	var choices: Array=[0,Goals.ROLE] if personal else [0,Goals.OATH,Goals.TRADE]
	if a.began<0 or a.began>turn or a.chosen not in choices or not sound_totals(a): return false
	if (d.politics.won>=0)!=a.earned.has(Goals.ROLE): return false
	if a.pending and (a.pending!=a.chosen or not a.earned.has(a.pending)): return false
	if a.streak<0 or a.streak>a.best or a.best>turn-a.began or a.issue.length()>180: return false
	if a.trade_income<0 or a.hunger>turn-a.began or a.winters>turn: return false
	for id: Variant in a.since:
		if not id is int or not id in Goals.CLANS or not a.since[id] is int or a.since[id]<a.began or a.since[id]>turn: return false
	for tag: Variant in a.earned:
		if not tag is int or tag==0 or tag not in choices: return false
		var t: Variant=a.earned[tag]
		if not structure(t,{"season":0,"ruler":0,"people":0,"herd":0,"gold":0,"troops":0,"battles":0,
				"wins":0,"losses":0,"killed":0,"trade":0,"hunger":0,"winters":0,"peak":0,"elections":0,"clans":[],"city":-1}): return false
		if not sound_totals(t) or t.season<a.began+(1 if personal else Goals.TERM) or t.season>turn: return false
		if t.has("holder") and (not t.holder is String or t.holder.strip_edges().is_empty() or t.holder.length()>64 or "\n" in t.holder or "\r" in t.holder): return false
		if t.ruler<0 or t.ruler>=d.court.princes.size() or t.elections<0 or t.elections>d.court.decisions: return false
		if t.trade<0 or t.trade>a.trade_income or t.battles>a.battles or t.peak>a.peak: return false
		for key in ["people","herd","gold","troops"]:
			if t[key]<0: return false
		if tag==Goals.ROLE:
			if t.season!=d.politics.won or t.city!=-1 or t.clans: return false
		elif tag==Goals.TRADE:
			if a.best<Goals.TERM or (t.city!=CITY and not t.city in World.CAPITALS) or t.clans: return false
		else:
			if t.city!=-1 or t.elections==0 or t.clans.size()<Goals.PLEDGES or t.clans.size()>Goals.CLANS.size(): return false
			for id: Variant in t.clans:
				if not id is int or id not in Goals.CLANS or t.clans.count(id)!=1: return false
	return true

static func stories(d: Dictionary,base: March) -> bool:
	if not structure(d.get("petitions"),take(base.petitions,STORIES)): return false
	var p: Dictionary=d.petitions
	var turn: int=d.core.season
	if p.seed<0 or p.seed>=1000003 or p.next_at<1 or p.next_at>turn+5: return false
	if p.wind_plot==-1:
		if p.wind_until!=-1: return false
	elif p.wind_plot<0 or p.wind_plot>=Homes.Grazing.COUNT or p.wind_until<turn or p.wind_until>turn+1 or p.wind_until%4!=3: return false
	for id: Variant in p.last:
		if not id is String or id not in Stories.nodes or not p.last[id] is int or p.last[id]<0 or p.last[id]>turn: return false
	if p.current:
		var v: Dictionary=p.current
		if p.follow or not structure(v,{"id":"","site":0,"opened":0,"expires":0,"plot":-1}): return false
		if not Stories.legal_site(v.id,v.site) or v.opened<0 or v.opened>turn or p.last.get(v.id)!=v.opened: return false
		var trigger: String=Stories.nodes[v.id].trigger
		var instant:=trigger in ["autumn","sheltered","travel","occupied"]
		if v.expires!=v.opened+int(not instant) or v.expires<turn: return false
		if v.plot< -1 or v.plot>=Homes.Grazing.COUNT or (v.plot>=0)!=(trigger in ["autumn","worn","sheltered"]): return false
		if (trigger=="autumn" and turn%4!=2) or (trigger=="sheltered" and turn%4!=3): return false
	if p.history.size()>Stories.KEEP: return false
	var previous:=turn+1
	for item: Variant in p.history:
		if not structure(item,{"id":"","site":0,"season":0,"choice":"","applied":{}}): return false
		if item.season<0 or item.season>=previous or not Stories.legal_site(item.id,item.site): return false
		previous=item.season
		var c:=Stories.choice(item.id,item.choice)
		if not c or item.applied.size()!=c.effect.size(): return false
		for k: String in c.effect:
			var a: Variant=item.applied.get(k)
			var n:=int(c.effect[k])
			if not a is int or a<mini(n,0) or a>maxi(n,0): return false
	if p.follow:
		if not structure(p.follow,{"id":"","site":0,"due":0}) or not p.history: return false
		var latest: Dictionary=p.history[0]
		var link:=Stories.choice(latest.id,latest.choice)
		if not link.next or p.follow.id!=link.next or p.follow.site!=latest.site or p.follow.due!=latest.season+int(link.delay): return false
	return true

static func valid(d: Dictionary) -> bool:
	if d.get("map")!=MAP or not pair(d.get("duels")) or not pair(d.get("councils")): return false
	if not d.get("squad_serial") is int or d.squad_serial<1 or d.squad_serial>MAX_COUNT: return false
	if not d.get("view") is Dictionary or not view_ok(d.view): return false
	if not d.get("chronicle") is Array or d.chronicle.size()>80: return false
	for entry: Variant in d.chronicle:
		if not entry is String: return false
	var base:=March.new()
	if not structure(d.get("politics"),take(base.politics,POLITICS)) or not March.Sovereignty.valid(d.politics,d.core.get("season",-1) if d.get("core") is Dictionary else -1): return false
	if not structure(d.get("rivals"),take(base.rivals,NEIGHBOURS)): return false
	if d.rivals.city not in range(4) or d.rivals.clan not in range(4): return false
	if d.rivals.offer not in ["","pass","escort","alliance","trade"]: return false
	if not structure(d.get("core"),take(base,CORE)) or d.core.season<0 or d.core.season>MAX_TURN: return false
	if not structure(d.get("centres"),take(base.realm,ECONOMY)) or not structure(d.get("clan"),take(base.realm.clan,CLAN)): return false
	if not structure(d.get("accords"),take(base.accords,ACCORDS)) or not structure(d.get("silk"),take(base.freight,FREIGHT)): return false
	if not structure(d.get("leaders"),take(base.leaders,PEOPLE)) or not leadership(d.leaders,base.leaders): return false
	if not regions(d) or not assets(d) or not troops(d) or not government(d,base) or not occupations(d): return false
	if not March.Covenants.valid(d,d.core.season): return false
	return milestones(d,base) and stories(d,base) and report(d.core.previous_budget,base)
