extends RefCounted
## Independent households use the valley's movement mesh, companies and food.
## A turn is resumable at each faction boundary and at any player decision.
const Homes=preload("res://valley/households.gd")
const Economy=preload("res://valley/economy.gd")
const Squads=preload("res://valley/squads.gd")
const Treaties=preload("res://valley/treaties.gd")
const Routes=Homes.Routes
const Clan=Homes.Clan
const CITY=Homes.CITY
const CAMP=Homes.CAMP
const TRIBE=Homes.TRIBE
enum { TRADER, ENVOY, PROTECTOR, CONQUEROR }
const MOTIVES:=["Торговец","Дипломат","Защитник","Завоеватель"]
const TITLES:={CITY:"Аккала",TRIBE:"Род Бозтау"}
const WATCH:=[Vector2(10,0),Vector2(18,-2),Vector2(13,-7),Vector2(7,26)]
var active:=false
var city:=TRADER
var clan:=PROTECTOR
var warning:=-1
var last_muster:=-4
var last_petition:=-4
var city_news:=""
var clan_news:=""
var offer:=""
# Transient presentation. Never replay an order after a battle report.
var stage:=0
var scene: Dictionary={}
var observing:=false

func start(city_profile: int,tribe_profile: int) -> void:
	active=true
	city=city_profile
	clan=tribe_profile

func announce(m: RefCounted,id: int,line: String,where: Vector2) -> void:
	var motive: String=MOTIVES[city if id==CITY else clan]
	scene={"site":id,"title":TITLES[id],"motive":motive,"reason":line,"point":where}
	if id==CITY: city_news=line
	else: clan_news=line
	m.note("%s · %s. %s"%[TITLES[id],motive.to_lower(),line])

func begin(show: bool) -> void:
	stage=0
	scene={}
	observing=active and show

func advance(m: RefCounted,motions: Array) -> bool:
	scene={}
	while stage<2+Homes.Frontier.SEATS.size():
		stage+=1
		if stage==1:
			if active and not m.realm.owned and not m.realm.occupied:
				city_turn(m,motions)
			else:
				m.realm.under_attack=false
				warning=-1
				offer=""
		elif stage==2:
			var c: Clan=m.realm.clan
			if active and not c.joined and m.realm.population[TRIBE]>0:
				clan_turn(m)
			else: m.migration.advance(m)
		else:
			var id: int=Homes.Frontier.SEATS[stage-3]
			var news: Dictionary=m.realm.lands.advance(m,id)
			scene=Homes.Frontier.Patrols.advance(m,id,motions,news)
		if m.encounter or (observing and scene): return true
		scene={}
	return false

func field_force(m: RefCounted) -> Dictionary:
	var strongest: Dictionary={}
	for u: Dictionary in m.forces.values():
		if u.foreign and u.source==CITY and u.share>.001 and (not strongest or m.number(u)>m.number(strongest)):
			strongest=u
	return strongest

func raise_guard(m: RefCounted,patrol: Dictionary) -> String:
	var r: Homes=m.realm
	if last_muster+4>m.season or r.city_treasury<Homes.COSTS[Homes.FOOT]+8 or r.population[CITY]<300: return ""
	var target:=400 if city==PROTECTOR or m.war else 200
	var at_gate:=Squads.amount(r.garrison)<target
	var new_patrol:=not patrol
	var expand: bool=city==CONQUEROR and patrol and m.number(patrol)<400 and patrol.p.distance_to(Homes.GATE)<=4.
	if not (at_gate or new_patrol or expand): return ""
	r.city_treasury-=Homes.COSTS[Homes.FOOT]
	r.population[CITY]-=Homes.RECRUITS[Homes.FOOT]
	last_muster=m.season
	var company: Array=m.rolls.muster(0,200)
	if at_gate:
		r.garrison.append_array(company)
		return "Гарнизон усилен на 200 пеших."
	elif expand:
		Squads.assign_rows(patrol,patrol.rows+company)
		patrol.share=0.
		return "У ворот дозор принял 200 пеших."
	m.deploy(Homes.GATE,company,true,0.)
	return "Для охраны дороги собран новый дозор."

func reconsider(m: RefCounted) -> void:
	if not active: return
	var safe:=false
	if m.politics.active:
		for district: Dictionary in m.realm.lands.seats.values():
			if district.pressure: m.Patrols.relieve(m,district)
		if warning>=0: safe=not m.Covenants.raid_permitted(m,CITY)
	if safe or m.war or m.realm.owned or m.accords.active(m.season) or m.accords.trade or m.accords.standing>=30:
		if warning>=0 and not m.war: m.note("Город отозвал угрозу набега.")
		warning=-1
		m.realm.under_attack=m.war
	if m.war or m.realm.owned or (offer=="trade" and m.accords.trade) or (offer=="pass" and m.accords.active(m.season)) or (offer=="alliance" and m.accords.allied(m.season)):
		offer=""

func pressure(m: RefCounted,patrol: Dictionary) -> String:
	var a: Treaties=m.accords
	var vulnerable: bool=patrol and m.guard<m.number(patrol) and m.total()<=m.number(patrol)+200
	var truce: bool=a.active(m.season) or a.trade or a.standing>=30 or m.realm.lost_camp
	if m.politics.active and not truce and not m.Covenants.raid_permitted(m,CITY): truce=true
	if not m.war and city==CONQUEROR and vulnerable and not truce and m.season>=3:
		if warning>=0 and warning<m.season:
			if m.politics.active: m.Covenants.raid(m,CITY)
			else: a.declare(m)
			warning=-1
			m.realm.under_attack=true
			return "Город объявил войну ослабевшему ханству."
		warning=m.season
		m.realm.under_attack=true
		return "Угроза набега. Усильте охрану или заключите договор в F2."
	var stood_down: bool=warning>=0 and not m.war
	warning=-1
	m.realm.under_attack=m.war
	return "Дозор отозван. Угроза миновала." if stood_down else ""

func diplomacy(m: RefCounted) -> String:
	offer=""
	var a: Treaties=m.accords
	if m.war or a.status==Treaties.VASSAL: return ""
	if city==ENVOY and a.standing>=40 and a.alliance_until<=m.season+1: offer="alliance"
	elif city==ENVOY and a.standing>=0 and a.remaining(m.season)<=1: offer="pass"
	elif city==TRADER and not a.trade and a.standing>=10 and m.road and not m.realm.lost_camp: offer="trade"
	elif not m.freight.checkpoint(m) and m.freight.guard<0 and (city==TRADER or city==PROTECTOR): offer="escort"
	if not offer or last_petition+4>m.season: return ""
	last_petition=m.season
	return {"alliance":"Совет предлагает оборонительный союз в F2.","trade":"Купцы предлагают договор в F2. По 3 золота за рейс.",
		"pass":"У ворот ждут послов. Проход на четыре сезона в F2.","escort":"Нужна охрана каравана. Награда за проводку — 5 золота."}[offer]

func target(m: RefCounted,u: Dictionary) -> Dictionary:
	var result:={"goal":Homes.GATE,"text":"Дозор прикрывает подход к воротам.","enemy":-1}
	if not u: return result
	if not m.war:
		if city==CONQUEROR and m.number(u)<400: return result
		var i: int=[m.season%2,2,1,3][city]
		result.goal=WATCH[i]
		result.text=["Дозор охраняет караванный путь.","Дозор встречает посольства у дороги.",
			"Дозор прикрывает рынок.","Дозор наблюдает за бродом."][city]
		return result
	var best:=-INF
	var candidates: Array=m.forces.values()
	if not m.realm.lost_camp and not m.realm.packed: candidates.append(m.home_force())
	for foe: Dictionary in candidates:
		if foe.foreign: continue
		var d: float=foe.p.distance_to(u.p)
		var near: bool=foe.p.distance_to(Homes.GATE)<18.
		var weight: float=m.number(u)-m.number(foe)-d*1.2
		if city==PROTECTOR and not near: continue
		if near: weight+=90.
		if foe.id==0 and city==CONQUEROR: weight+=120.
		if m.number(foe)>m.number(u)*1.2 or weight<=best: continue
		best=weight
		result={"goal":foe.p,"enemy":foe.id,"text":"Дозор идёт на ставку хана." if foe.id==0 else "Дозор идёт на перехват войска №%d."%foe.id}
	return result

func city_turn(m: RefCounted,motions: Array) -> void:
	var u:=field_force(m)
	var priority:=pressure(m,u)
	var petition:=diplomacy(m)
	var levy:=raise_guard(m,u)
	var intent:=target(m,u)
	var where:=Homes.GATE
	if u and u.share>.001 and (m.war or not u.p.is_equal_approx(intent.goal)):
		var grid: Routes=m.transit
		grid.spread(u.p,m.left(u),m.season%4==3,false,true)
		var order:=grid.plan(intent.goal)
		if not order.has("error"):
			order.enemy=-1
			if m.war:
				m.intercept(order,grid,true)
				if order.enemy<0 and intent.enemy>=0 and order.future.is_empty(): order.enemy=intent.enemy
			u.p=order.goal
			u.share=maxf(0.,u.share-order.cost/m.speed(u))
			if order.path.size()>1:
				order.actor=u.id
				order.foreign=true
				order.mounted=u.horse>0
				motions.append(order)
			if order.enemy>=0:
				m.defend(order.enemy,u)
				priority="Дозор атакует ставку хана." if order.enemy==0 else "Дозор атакует войско №%d."%order.enemy
		else: intent.text="Дорога занята. Дозор остался на месте."
		where=u.p
	elif u: where=u.p
	if levy: m.note("Аккала. "+levy+" Расход 24 золота.")
	announce(m,CITY,priority if priority else petition if petition else levy if levy else intent.text,where)

# Compare forage over two seasons. An exhausted meadow in autumn cannot
# replenish before winter. Avoid a move that spends winter without a tent.
func value(m: RefCounted,index: int) -> float:
	var c: Clan=m.realm.clan
	var q:=Economy.proposal(m,index)
	var cap: int=Clan.LOCAL_CAP if index==Clan.FOOTHILLS else Economy.CAPACITY[index]
	var next_stock: int=Economy.next_stock(q.stock,q.demand,cap,m.season)
	var cover:=Economy.coverage(q.demand,next_stock)
	var next_rate:=Economy.rate_at(m.season+1,index,false)
	var gain:=Economy.graze(m.realm.livestock[TRIBE],next_rate,q.demand,next_stock)
	var score: float=q.growth+gain-400.*(1.-minf(cover,q.coverage))
	if index==c.zone: score+=125.
	if index==0 and clan==TRADER and not m.freight.checkpoint(m): score+=100.
	if index==Clan.FOOTHILLS and clan==PROTECTOR: score+=80.
	if clan==ENVOY and c.contact and index==0 and q.shared: score+=50.
	if clan==CONQUEROR and index==1: score+=80.
	return score

func clan_turn(m: RefCounted) -> void:
	var r: Homes=m.realm
	var c: Clan=r.clan
	var before:=c.p
	var reason:="Стаду достаточно корма. Род остаётся на месте."
	if c.hostile or c.other_lord or c.protection>m.season or c.goal>=0:
		m.migration.advance(m)
		if c.hostile: reason="Воины охраняют семьи во время войны."
		elif c.other_lord: reason="Под защитой Аккалы род держится своих земель."
		else: reason="Род следует договорённости с ханом."
	elif c.motion_turn!=m.season and c.zone>=0:
		var choice:=c.zone
		var best:=value(m,choice)
		for id in [0,1,Clan.FOOTHILLS]:
			if id==c.zone: continue
			var score:=value(m,id)
			if score<=best: continue
			var path: Dictionary=m.migration.order(m,id,true)
			if path.has("error") or not path.camp: continue
			best=score
			choice=id
		if choice!=c.zone: m.migration.set_out(m,choice,true)
	elif c.zone<0 and c.motion_turn!=m.season:
		m.migration.set_out(m,Clan.FOOTHILLS,true)
	if not c.p.is_equal_approx(before):
		reason="Стада перешли на лучший выпас. "+c.site_name()+"." if c.zone>=0 else "Обоз продолжает путь к пастбищу."
		c.visit(m)
	if clan==ENVOY and not c.contact and c.treasury>=3 and not c.hostile and m.season>=1:
		c.treasury-=3
		c.contact=true
		reason="Арыстан прислал послов. Совет доступен в F2."
	announce(m,TRIBE,reason,c.p)
	if not c.p.is_equal_approx(before) and c.travel.has("path"):
		scene.path=c.travel.path

func settle(m: RefCounted,fields: Array) -> void:
	if not active: return
	var r: Homes=m.realm
	for id: int in [CITY,TRIBE]:
		if r.controls(id) or (id==CITY and r.occupied) or (id==TRIBE and r.population[id]<=0): continue
		var site:=Economy.household(m,id,-1,fields,r.livestock[id])
		var rows: Array=r.kin if id==TRIBE else r.garrison
		var forces: Array=[]
		var army:=Economy.formation("",id,[],rows)
		site.upkeep=army.food
		var cost: int=army.gold
		if id==CITY:
			for unit: Dictionary in m.forces.values():
				if not unit.foreign or unit.source!=CITY: continue
				forces.append(unit)
				var line:=Economy.formation("",id,[],unit.rows)
				site.upkeep+=line.food
				cost+=line.gold
		var net: int=site.taxes+site.crafts+site.market+r.city_treasury if id==CITY else r.clan.treasury+floori(site.people/500.)
		if id==TRIBE and r.clan.zone==0 and not m.freight.checkpoint(m): net+=2
		if id==CITY: r.city_treasury=maxi(0,net-cost)
		else: r.clan.treasury=maxi(0,net-cost)
		Economy.harvest(site,r)
		var shortage: bool=Economy.Provisions.demand(site)>site.herd+site.growth
		var money: int=r.city_treasury if id==CITY else r.clan.treasury
		# The independent rulers pay for a real market lot from their own
		# treasuries. A blocked route or exhausted funds still causes hunger.
		if shortage and money>=Homes.BUY_PRICE+24 and not r.grain_blocked and not m.freight.checkpoint(m):
			if id==CITY: r.city_treasury-=Homes.BUY_PRICE
			else: r.clan.treasury-=Homes.BUY_PRICE
			site.herd+=Homes.LOT
			m.note(TITLES[id]+". На ярмарке куплено 500 голов за 12 золота.")
		Economy.feed(site,r,net<cost)
		r.population[id]=site.people
		r.livestock[id]=site.herd
		if site.crisis:
			Economy.attrition(rows)
			for u: Dictionary in forces:
				Economy.attrition(u.rows)
				Squads.assign_rows(u,u.rows)
				if not u.rows: m.forces.erase(u.id)
			m.note(TITLES[id]+". Голод ослабил охрану.")
