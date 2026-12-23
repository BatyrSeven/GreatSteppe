extends RefCounted
## Campaign state and turn resolution for the Shu valley.
const Count=preload("res://valley/counts.gd")
const Frontier=preload("res://valley/frontier.gd")
const World=Frontier.World
const Patrols=Frontier.Patrols
const Occupation=Frontier.Occupation
const Councils=Frontier.Councils
const Economy=preload("res://valley/economy.gd")
const Surface=preload("res://valley/surface.gd")
var road: Curve2D
var forage: Array=Economy.CAPACITY.duplicate()
var previous_budget: Dictionary={}
const Villages=preload("res://valley/villages.gd")
const Homes=preload("res://valley/households.gd")
const Battle=preload("res://valley/battle.gd")
const Commanders=preload("res://valley/commanders.gd")
const Court=preload("res://valley/court.gd")
const Sovereignty=preload("res://valley/sovereignty.gd")
const Negotiations=preload("res://valley/negotiations.gd")
const Clauses=Negotiations.T
const Covenants=Negotiations.C
var politics:=Sovereignty.new()
const Petitions=preload("res://valley/petitions.gd")
const Ambitions=preload("res://valley/ambitions.gd")
var ambitions:=Ambitions.new()
var petitions:=Petitions.new()
var court:=Court.new()
var leaders:=Commanders.new()
var council_rng:=RandomNumberGenerator.new()
var duel_rng:=RandomNumberGenerator.new()
var encounter: Battle
var ending:=false
var winter_council:=-1
var queue: Array=[]
var focus:=-1
const Migration=preload("res://valley/migration.gd")
var migration:=Migration.new()
const Neighbours=preload("res://valley/neighbours.gd")
var rivals:=Neighbours.new()
var realm:=Homes.new()
var station:=-1
const Routes=preload("res://valley/routes.gd")
const RALLY:=Vector2(-15,6)
const CONTACT:=3.
const SEASONS:=["Весна","Лето","Осень","Зима"]
var nav:=Routes.new()
# A separate pathfinder can quote a legal exit without opening the border to the cursor.
var transit:=Routes.new()
const Treaties=preload("res://valley/treaties.gd")
var accords:=Treaties.new()
const SilkRoad=preload("res://valley/silk_road.gd")
var freight:=SilkRoad.new()
var forces: Dictionary={}
var meetings: Dictionary={}
const Squads=preload("res://valley/squads.gd")
var rolls:=Squads.new()
var marked: Array=[]
var reserve: Array=[]
var guard: int:
	get: return Squads.amount(reserve)
var guard_share:=1.
var serial:=0
var selected:=-1
var season:=0
var passage:=false
var war:=false
var logbook:=PackedStringArray()
var message:=""
var generation:=0

func start(data: PackedByteArray,commercial: Curve2D=null) -> void:
	road=commercial if commercial else Surface.trade_route()
	nav.prepare(data)
	migration.mesh.prepare(data)
	transit.prepare(data)
	transit.access(true)
	reset()

func campaign(world_seed: int,nation: int=0,office: int=-1) -> void:
	reset()
	var gen:=RandomNumberGenerator.new()
	gen.seed=world_seed
	petitions.seed=absi(world_seed%1000003)
	duel_rng.seed=gen.randi()
	council_rng.seed=gen.randi()
	rivals.start(gen.randi_range(0,3),gen.randi_range(0,3))
	for id: int in Frontier.SEATS: realm.lands.seats[id].motive=gen.randi_range(0,3)
	if nation in Sovereignty.STATES: politics.begin(self,nation,office,world_seed)

func reset() -> void:
	politics=Sovereignty.new()
	rivals=Neighbours.new()
	court=Court.new()
	petitions=Petitions.new()
	ambitions=Ambitions.new()
	encounter=null
	ending=false
	winter_council=-1
	queue.clear()
	realm=Homes.new()
	accords=Treaties.new()
	freight=SilkRoad.new()
	forage=Economy.CAPACITY.duplicate()
	previous_budget={}
	leaders=Commanders.new()
	duel_rng.randomize()
	council_rng.randomize()
	rolls.serial=0
	guard_share=1.
	serial=0
	season=0
	war=false
	passage=false
	forces.clear()
	meetings.clear()
	seed_armies()
	footprint()
	logbook.clear()
	note("Две сотни в поле. Ещё шесть охраняют ставку.")
	nav.access(false)
	choose(-1)

func seed_armies() -> void:
	spawn(Vector2(-11,10),200,0)
	reserve=rolls.muster(600,0)
	spawn(Vector2(13,-7),0,200,true)
	realm.garrison=rolls.muster(0,200)
	realm.kin=rolls.muster(300,0)
	for row: Dictionary in realm.kin: row.clan=Homes.TRIBE
	realm.lands.seed_households(rolls,realm.population,realm.livestock)

static func opening_stores(office: int) -> Array:
	# A separate muster with the same rolls as reset(). No routing grids,
	# campaign seed or live household is touched by the choice of a card.
	var muster:=new()
	muster.seed_armies()
	var r: Homes=muster.realm
	if office not in Sovereignty.STATES:
		return [r.lands.seats[office].treasury,r.population[office],r.livestock[office],Squads.amount(r.lands.seats[office].rows)]
	for id: int in Sovereignty.NATIONS[office].areas:
		r.lands.seats[id].attached=true
	return [r.gold,r.total(r.population),r.total(r.livestock),muster.total()]

func spawn(p: Vector2, horse: int, foot: int, foreign:=false, share:=1.) -> int:
	return deploy(p,rolls.muster(horse,foot),foreign,share)

func deploy(p: Vector2,rows: Array,foreign: bool,share: float) -> int:
	serial+=1
	var unit:={"id":serial,"p":p,"foreign":foreign,"share":share,"plan":{},"source":Homes.CITY if foreign else Homes.CAMP}
	unit.captain=Commanders.officer(serial,foreign)
	unit.leader=Commanders.NONE
	Squads.assign_rows(unit,rows)
	forces[serial]=unit
	return serial

func appointment_error(id: int) -> String:
	if forces.has(selected) and (forces[selected].has("loan") or forces[selected].has("duty")): return "Отряд на договорной службе"
	if encounter or ending or realm.defeated or not meetings.is_empty(): return "Сначала завершите действие"
	if freight.assigned(selected): return "Отзовите охрану каравана перед назначением"
	if selected<=0 or not own() or dispatching(): return "Выберите своё войско в поле"
	if forces[selected].leader==id: return "Назначение уже действует"
	return leaders.unavailable(forces,id,season)

func appoint(id: int) -> bool:
	if appointment_error(id): return false
	var u: Dictionary=forces[selected]
	var previous: Dictionary=leaders.leading(u)
	u.leader=id
	if id==Commanders.NONE:
		note(previous.name+" вернулся в резерв. Войско ведёт "+u.captain.name+".")
	else:
		note(leaders.people[id].name+" возглавил войско. Бойцов в строю — %d."%number(u))
	return true

func partial() -> bool:
	return selected>0 and own() and not marked.is_empty() and marked.size()<forces[selected].rows.size()

func movers() -> Dictionary:
	if dispatching(): return station_force()
	var unit: Dictionary=forces[selected]
	if not partial(): return unit
	var part:=unit.duplicate()
	Squads.assign_rows(part,Squads.chosen(unit.rows,marked,true))
	return part

func toggle_row(id: int) -> void:
	if forces.has(selected) and (forces[selected].has("loan") or forces[selected].has("duty")): return
	if exit_only(selected) or freight.assigned(selected): return
	if encounter or (not own() and not realm.controls(station)) or not meetings.is_empty(): return
	if station>=0 and not realm.service(station) and id>=0: return
	if id<0: marked.clear()
	elif marked.has(id): marked.erase(id)
	else:
		var group: Array=stationed(station) if station>=0 else forces[selected].rows
		for row: Dictionary in group:
			if row.id==id and row.get("ready",0)<=season:
				marked.append(id)
				break
	measure()

func measure() -> void:
	generation+=1
	if politics.active:
		var allowed:=war or passage or realm.owned or (selected==0 and family_pass())
		if nav.allowed!=allowed: nav.access(allowed)
	if own():
		var unit:=movers()
		nav.spread(unit.p,left(unit),season%4==3)
		if not unit.plan.is_empty() and not partial():
			var plan: Dictionary=unit.plan
			var dest: Vector2=forces[plan.join].p if forces.has(plan.join) else plan.p
			if plan.site in realm.lands.seats:
				dest=realm.lands.gate(plan.site)
				plan.p=dest
			var route:=nav.plan(dest)
			if route.has("error"): return
			plan.line=route.path.duplicate()
			if not route.future.is_empty(): plan.line.append_array(route.future.slice(1))

func separate() -> void:
	var original: Dictionary=forces[selected]
	var part:=movers()
	Squads.assign_rows(original,Squads.chosen(original.rows,marked,false))
	original.plan={}
	selected=deploy(original.p,part.rows,false,original.share)
	forces[selected].source=original.source
	marked.clear()

static func calendar(turn: int) -> String:
	return "%s %d"%[SEASONS[turn%4],1465+floori(turn/4.)]

func date() -> String:
	return calendar(season)

func market_open() -> bool:
	return at_road() and not war and freight.checkpoint(self).is_empty()

func at_road() -> bool:
	return not realm.packed and not realm.lost_camp and road_near(realm.camp)

func road_near(point: Vector2) -> bool:
	if not road: return false
	return point.distance_to(road.get_closest_point(point))<=Economy.TRADE_DISTANCE or Homes.Grazing.at_road(point,Economy.TRADE_DISTANCE)

# Display only. At settlement the caravan has already moved and its fee is
# in rent_paid. Never pass this projected fee back into the posting routine.
func forecast(fair_site: int=-1,buy:=true,tax_preview: Dictionary={}) -> Dictionary:
	var change:=0 if fair_site<0 else (-Homes.BUY_PRICE if buy else Homes.SELL_PRICE)
	var arrival:=migration.arrival(self,change)
	var q:=Economy.forecast(self,fair_site,buy,arrival.get("zone",-2),arrival.get("fee",0),tax_preview)
	Covenants.forecast(self,q)
	return q

func exchange_error(site: int,buy: bool) -> String:
	if encounter or ending or realm.defeated or not meetings.is_empty(): return "Завершите текущее действие"
	if not realm.controls(site): return "Нужен собственный центр"
	if realm.lands.holds.has(site): return "Рынок занят противником"
	if site==Homes.TRIBE or site in World.KIN: return "Род ведёт собственную ярмарку"
	if realm.occupied and site not in World.CAPITALS: return "Рынок закрыт из-за оккупации"
	if site==Homes.CAMP:
		if realm.packed: return "Разбейте лагерь у торгового пути"
		if war: return "Для торговли нужен мир с Аккалой"
		if not at_road(): return "До торгового пути больше 10 единиц"
		if not market_open(): return freight.checkpoint(self)
	if realm.last_fair.get(site,{}).get("season",-1)==season: return "Сделка уже заключена"
	if buy and realm.gold<Homes.BUY_PRICE: return "Недостаточно золота"
	if not buy and realm.deserted(site): return "Для продажи нужно 100 жителей"
	if not buy and realm.livestock[site]<Homes.LOT: return "В стаде меньше %d голов"%Homes.LOT
	return ""

func exchange(site: int,buy: bool) -> bool:
	var why:=exchange_error(site,buy)
	if why:
		message=why
		return false
	var payment: int=-Homes.BUY_PRICE if buy else Homes.SELL_PRICE
	realm.livestock[site]+=Homes.LOT if buy else -Homes.LOT
	realm.gold+=payment
	realm.exchange_gold+=payment
	realm.last_fair[site]={"season":season,"buy":buy}
	note("Ярмарка · %s. %s %d голов. Казна %+d."%["Ставка" if site==Homes.CAMP else Patrols.title(site),"Куплено" if buy else "Продано",Homes.LOT,payment])
	measure()
	return true

func grazing_error() -> String:
	if encounter or ending or realm.defeated or not meetings.is_empty(): return "Завершите текущее действие"
	if realm.lost_camp: return "Некому пасти скот"
	if realm.owned: return "Зимовка уже принадлежит ханству"
	if war: return "Сначала заключите мир"
	if not passage: return "Сначала договоритесь о проходе"
	if realm.grazing_until>season: return "Выпас уже оплачен"
	if accords.standing<10: return "Для зимовки нужны отношения от +10"
	if accords.status!=Treaties.VASSAL and accords.remaining(season)<2: return "Сначала продлите проход на два сезона"
	if realm.gold<Homes.GRAZING_FEE: return "Недостаточно золота"
	return ""

func rent_winter(accepted: Dictionary={}) -> bool:
	var reason:=grazing_error()
	if reason:
		message=reason
		return false
	var offer:=Economy.winter_offer(self)
	if offer.short and accepted!=offer:
		message="Корма на два сезона не хватит. Проверьте условия зимовки."
		return false
	realm.gold-=Homes.GRAZING_FEE
	realm.rent_paid+=Homes.GRAZING_FEE
	realm.city_treasury+=Homes.GRAZING_FEE
	realm.grazing_until=season+2
	note("Зимовка оплачена. Последний сезон выпаса — %s. −%d золота."%[calendar(season+1).to_lower(),Homes.GRAZING_FEE])
	measure()
	return true

func end_lease() -> void:
	if realm.grazing_until<0: return
	realm.grazing_until=-1
	if not realm.owned and not realm.packed and not realm.lost_camp and realm.pasture(realm.camp)==2:
		fold_camp()
		note("Право выпаса истекло. Орда свернула лагерь на зимовке.")
	else: note("Право выпаса на зимовке больше не действует.")


func note(event: String) -> void:
	message=event
	logbook.append("%s   ·   %s"%[date(),event])
	if logbook.size()>80: logbook.remove_at(0)

static func number(u: Dictionary) -> int:
	return u.horse+u.foot

static func speed(u: Dictionary) -> float:
	if u.get("wagon",false): return 40.
	return 60. if u.foot>0 else 100.

static func left(u: Dictionary) -> float:
	return u.share*speed(u)

func in_field() -> int:
	var n:=0
	for u: Dictionary in forces.values():
		if not u.foreign and u.id!=0: n+=number(u)
	return n

func total() -> int:
	return in_field()+realm.lands.reserve_count()+(guard if not realm.lost_camp else 0)+(Squads.amount(realm.garrison) if realm.owned else 0)+(Squads.amount(realm.kin) if realm.controls(Homes.TRIBE) else 0)

func own() -> bool:
	return not realm.defeated and (dispatching() or (selected in forces and not forces[selected].foreign))

func choose(which: int) -> void:
	selected=which if which in forces else -1
	station=Homes.CAMP if selected==0 else -1
	marked.clear()
	measure()

func treaty(declare: bool) -> bool:
	return accords.act(self,"war" if declare else "pass")

func exit_only(id: int) -> bool:
	if war or passage or realm.owned or not forces.has(id) or forces[id].foreign or (id==0 and family_pass()): return false
	return (nav.terrain[Routes.cell(forces[id].p)]&Routes.FOREIGN)!=0

func family_pass() -> bool:
	if not politics.active: return false
	for clause: Dictionary in Clauses.contracts(self,politics.office,6,["migration"]):
		if clause.giver==6: return true
	return false

func sync_access() -> void:
	passage=accords.active(season) and not war and not realm.owned
	if ((not passage and not family_pass()) or war) and not realm.owned: Migration.fold_winter(self)
	var open:=passage or war or realm.owned
	if nav.allowed==open: return
	nav.access(open)
	for u: Dictionary in forces.values():
		if u.foreign: continue
		if open: u.erase("caravan_return")
		if exit_only(u.id):
			u.plan={}
			continue
		if not open and u.plan and nav.reason(u.plan.p):
			u.plan={}
			note("Приказ №%d отменён. Право прохода истекло."%u.id)

func exit_order(id: int) -> Dictionary:
	if not exit_only(id): return {"error":"Войску доступен обычный путь"}
	var u: Dictionary=forces[id]
	var order:=freight.return_order(self,u) if u.get("caravan_return",false) else {}
	if order.is_empty() or order.has("error"): order=transit.escape(u.p,left(u),season%4==3)
	if order.has("error"): return order
	order.actor=id
	order.mounted=u.horse>0
	order.wagon=id==0
	order.action="Выйти из округа"
	order.after=maxf(0.,left(u)-order.cost)
	return order

func leave_district(id: int) -> Dictionary:
	if realm.defeated or encounter or not meetings.is_empty(): return {"error":"Сначала завершите действие"}
	var order:=exit_order(id)
	if order.has("error"): return order
	var u: Dictionary=forces[id]
	if order.cost<.0001: return {"error":"Выход продолжится в следующем сезоне"}
	u.p=order.goal
	u.share=maxf(0.,u.share-order.cost/speed(u))
	if not exit_only(id): u.erase("caravan_return")
	u.plan={}
	if id==0:
		realm.camp=u.p
		guard_share=minf(guard_share,u.share)
	note(("Продолжается выход из округа." if exit_only(id) else "Выход из округа завершён.")+" Потрачено %.1f ОД."%order.cost)
	choose(selected)
	return order

func end_season(observe:=false) -> Array:
	if court.pending or encounter or ending or not meetings.is_empty() or realm.defeated: return []
	if politics.local and politics.mandate.choice>=0:
		message="Сначала решите вопрос о власти в своём владении."
		return []
	# Give the player the entire next season to redirect an army. Consume
	# that season's remaining budget before restoring points for the new one.
	winter_council=Councils.danger(self)
	realm.clan.leave(self)
	realm.lands.before_orders(self)
	focus=selected
	rivals.begin(observe)
	ending=true
	queue=forces.keys()
	# Resolve compulsory exits before voluntary rendezvous can lock a formation.
	queue.sort_custom(func(a: int,b: int) -> bool: return exit_only(a) and not exit_only(b))
	return continue_season()

func finish_meetings() -> void:
	while not meetings.is_empty():
		var id: int=meetings.keys()[0]
		if not arrive(id,forces[meetings[id]].p): return

func dissolve_camp() -> void:
	# A camp needs families. The remaining soldiers can still fight for a city.
	var position:=realm.camp if realm.packed else realm.rally
	realm.packed=false
	realm.grazing_until=-1
	forces.erase(0)
	footprint()
	if not reserve.is_empty():
		deploy(position,reserve,false,0.)
		reserve=[]
	for unit: Dictionary in forces.values():
		if unit.foreign: continue
		if unit.plan.get("back",false): unit.plan={}
		if unit.source==Homes.CAMP: unit.source=realm.support()
	note("Орда распалась. Ханство сохраняет Аккалу." if realm.owned else ("Хан опирается на оставшиеся владения." if not realm.defeated else "В Орде не осталось семей. Поход окончен."))

func continue_season() -> Array:
	if not ending or encounter: return []
	var motions: Array=[]
	while not queue.is_empty():
		var id: int=queue.pop_front()
		if not forces.has(id) or meetings.has(id) or meetings.values().has(id): continue
		if exit_only(id):
			var order:=leave_district(id)
			if not order.has("error"): motions.append(order)
			continue
		var plan: Dictionary=forces[id].plan
		if plan.is_empty() or plan.due>season: continue
		choose(id)
		# If the target is itself approaching another banner, rendezvous at
		# its destination. Arrival redirects all remaining joins to the survivor.
		var target: int=plan.join
		while meetings.has(target): target=meetings[target]
		var order:=commit(plan.p,target,plan.back,plan.get("site",-1),plan.get("supply",-1))
		if order.has("error"):
			forces[id].plan={}
			note("Переход отменён. "+order.error)
		else:
			motions.append(order)
			if encounter: return motions
			if focus==id and not forces.has(id): focus=selected
	if rivals.active and not meetings.is_empty():
		if rivals.observing and motions:
			rivals.scene={"site":Homes.CAMP,"title":"Ханство","motive":"Переход","reason":"Войска идут на соединение.","point":forces[meetings.values()[0]].p}
			return motions
		finish_meetings()
	if rivals.advance(self,motions): return motions
	Occupation.check(self,true)
	if realm.defeated:
		ending=false
		winter_council=-1
		queue.clear()
		choose(-1)
		return motions
	var result:=message
	var had_camp:=not realm.lost_camp
	previous_budget=Economy.settle(self)
	Occupation.check(self)
	var b:=previous_budget
	var dispatch_order:=freight.deliver(self,b.freight)
	if not dispatch_order.is_empty(): motions.append(dispatch_order)
	var detail:="Казна %+d, скот %+d, жители %+d."%[b.gold_delta,b.herd_delta,b.people_delta]
	if b.crisis:
		detail+=" Кризис. Войска %d, авторитет %d."%[b.troops_delta,b.authority_delta]
	note(detail)
	if had_camp and realm.lost_camp: dissolve_camp()
	var departed:=Councils.resolve(self,winter_council)
	if departed: b.departed=winter_council
	winter_council=-1
	ending=false
	season+=1
	for unit: Dictionary in forces.values():
		unit.share=1.
		if unit.has("recovering") and not Commanders.Duel.health(unit.recovering,season):
			unit.captain=unit.recovering
			unit.erase("recovering")
			note(unit.captain.name+" вернулся к командованию дозором.")
	guard_share=1.
	realm.city_share=1.
	realm.clan.share=1.
	note("Новый сезон. Движение стоит на 25 % дороже." if season%4==3 else "Новый сезон. Очки движения восстановлены.")
	if season%4==0 and not realm.defeated:
		var winter: String="Зима позади. В ханстве %s и %s скота."
		if politics.local: winter="Зима позади. "+politics.title(politics.office)+"  ·  %s и %s скота."
		note(winter%[Count.say(realm.total(realm.population),Count.PEOPLE),Count.say(realm.total(realm.livestock),Count.HERD)])
	if realm.grazing_until==season: end_lease()
	Homes.Grazing.expire(self)
	if realm.clan.winter_until==season: Migration.fold_winter(self)
	if passage and not accords.active(season):
		sync_access()
		note("Право прохода истекло. Оставшиеся в округе войска выйдут автоматически.")
	if not motions.is_empty(): message=result
	if b.freight.present: message="Караван прибыл. Торговый доход +%d золота. Подробности в F3."%b.freight.player if b.freight.open else b.freight.reason+". Платы за рейс нет."
	if b.crisis and not realm.defeated: message="Кризис снабжения. Потеряно бойцов — %d. Итоги сезона в F3."%(-b.troops_delta)
	if realm.clan.leaving(self): message="Бозтау готовы уйти. "+realm.clan.grievance+". До конца сезона ответьте в F2."
	elif realm.clan.offers(self): message="Арыстан предлагает присягу рода Бозтау. Условия осеннего совета в F2."
	if rivals.warning>=0: message=rivals.city_news
	var warning:=realm.lands.leave_warning(self)
	if warning: message=warning
	var held:=Occupation.first(realm.lands)
	if held>=0: message=Occupation.title(held)+". До конца сезона «"+calendar(realm.lands.holds[held].due)+"» освободите город или заключите мир в F6."
	if realm.defeated: message="Поход окончен. "+politics.loss_reason()
	if rivals.active:
		court.season(self)
		Covenants.turn(self)
		politics.season(self)
		petitions.turn(self)
		ambitions.settle(self)
		Negotiations.other_courts(self)
	var council:=Councils.danger(self)
	if council>=0: message=Councils.warning(council)
	elif departed: message=departed
	choose(focus)
	return motions

func arrive(id: int,point: Vector2) -> bool:
	if not meetings.has(id): return false
	var target: int=meetings[id]
	var other: Dictionary=forces[target]
	if point.distance_to(other.p)>.03: return false
	var unit: Dictionary=forces[id]
	unit.p=other.p
	unit.source=unit.get("pending_source",unit.source)
	unit.erase("pending_source")
	var combined: Array=unit.rows+other.rows
	combined.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.id<b.id)
	Squads.assign_rows(unit,combined)
	unit.share=minf(unit.share,other.share)
	var released: String=""
	if unit.leader==Commanders.NONE: unit.leader=other.leader
	elif other.leader!=Commanders.NONE: released=leaders.leading(other).name
	meetings.erase(id)
	forces.erase(target)
	# Other armies converging on this banner must find the surviving unit.
	for key: int in meetings:
		if meetings[key]==target: meetings[key]=id
	for u: Dictionary in forces.values():
		if u.plan.get("join",-1)==target: u.plan.join=id
	if combined.is_empty() and not meetings.values().has(id):
		forces.erase(id)
		note("Оба войска рассеялись из-за нехватки припасов.")
		choose(selected)
		return true
	note("Войска соединились. В строю %d."%number(unit))
	if released: logbook[-1]+=" "+released+" вернулся в резерв."
	choose(id if selected==target else selected)
	return true

func cancel_plan() -> void:
	if forces.has(selected) and forces[selected].has("duty"): return
	if encounter or selected<0 or not own() or forces[selected].plan.is_empty(): return
	forces[selected].plan={}
	note("Дальнейший переход отменён.")
	generation+=1

func stationed(site: int) -> Array:
	if site in realm.lands.seats: return realm.lands.seats[site].rows
	match site:
		Homes.CAMP: return reserve
		Homes.CITY: return realm.garrison
		Homes.TRIBE: return realm.kin
	return []

func dispatching() -> bool:
	return station>=0 and not marked.is_empty() and realm.service(station)

func station_share(site: int) -> float:
	if site in realm.lands.seats: return realm.lands.seats[site].share
	if site==Homes.CITY: return realm.city_share
	if site==Homes.TRIBE: return realm.clan.share
	return guard_share

func station_force() -> Dictionary:
	var u:={"id":-1,"foreign":false,"p":realm.place(station),
		"source":station,"share":station_share(station),"plan":{}}
	Squads.assign_rows(u,Squads.chosen(stationed(station),marked,true))
	return u

func dispatch() -> void:
	var u:=station_force()
	var rest:=Squads.chosen(stationed(station),marked,false)
	if station==Homes.CAMP:
		reserve=rest
		if realm.packed: Squads.assign_rows(forces[0],reserve)
	elif station in realm.lands.seats: realm.lands.seats[station].rows=rest
	elif station==Homes.TRIBE: realm.kin=rest
	else: realm.garrison=rest
	selected=deploy(u.p,u.rows,false,u.share)
	forces[selected].source=station
	marked.clear()
	station=-1

func purchase(site: int,action: int) -> bool:
	var why:=realm.unavailable(site,action,season)
	if encounter: return false
	if why or not meetings.is_empty():
		message=why
		return false
	var price:=realm.cost(action)
	realm.gold-=price
	if site==Homes.CAMP: realm.lock_turn=season
	var hiring:=action in [Homes.HORSE,Homes.FOOT]
	var refund:=0
	if hiring:
		var count: int=Homes.RECRUITS[action]
		realm.recruitment_cost+=price
		refund=politics.equip(self)
		if site==Homes.CAMP and action==Homes.FOOT: realm.infantry_season=season
		realm.population[site]-=count
		var rows:=rolls.muster(count,0) if action==Homes.HORSE else rolls.muster(0,count)
		for row: Dictionary in rows: row.ready=season+1
		stationed(site).append_array(rows)
	else:
		realm.construction_cost+=price
		if action==Homes.UPGRADE: realm.level+=1
		else: realm.buildings[action]=season+1
	if refund: note("%s   ·   −%d, снаряжение +%d   ·   итог −%d золота"%[Homes.ACTIONS[action],price,refund,price-refund])
	else: note("%s   ·   −%d золота%s"%[Homes.ACTIONS[action],price,"   ·   в строю со следующего сезона" if hiring else ""])
	measure()
	return true

func footprint() -> void:
	for mesh: Routes in [nav,transit]:
		mesh.camp_at(realm.camp,not realm.packed and not realm.lost_camp,realm.camp.distance_to(Homes.START)<.01,
			realm.clan.p if realm.clan.zone>=0 else Vector2.INF,realm.clan.zone==Homes.Clan.FOOTHILLS)
		realm.lands.occupy(mesh)

func pack() -> bool:
	if encounter or realm.packed or realm.lost_camp or not meetings.is_empty(): return false
	if realm.lock_turn==season:
		message="Свернуть ставку можно со следующего сезона."
		return false
	fold_camp()
	choose(0)
	note("Орда в пути. Для новой стоянки оставьте 10 ОД.")
	return true

func fold_camp() -> void:
	realm.packed=true
	footprint()
	var wagon:={"id":0,"foreign":false,"share":minf(1.,guard_share),"p":realm.camp,
		"source":Homes.CAMP,"plan":{},"wagon":true}
	wagon.captain=Commanders.chief(Homes.CAMP)
	wagon.leader=Commanders.NONE
	Squads.assign_rows(wagon,reserve)
	forces[0]=wagon

func pitch_reason() -> String:
	if not realm.packed: return "Орда на стоянке"
	var reason:=realm.pitch_error(realm.camp,left(forces[0]),nav,forces)
	if reason: return reason
	return Covenants.entry(self,realm.pasture(realm.camp))

func pitch() -> bool:
	var why:=pitch_reason()
	if encounter: return false
	if why or not meetings.is_empty():
		message=why
		return false
	if Covenants.entry(self,realm.pasture(forces[0].p),0,true): return false
	realm.pitch(forces[0].p,season)
	guard_share=0.
	forces.erase(0)
	footprint()
	choose(-1)
	note("Орда разбила лагерь   ·   "+Homes.Grazing.names[realm.pasture(realm.camp)])
	return true

func peace(transfer: bool) -> bool:
	return accords.sign(self,Treaties.ANNEX if transfer else Treaties.WHITE)

static func can_divide(u: Dictionary) -> bool:
	if u.has("loan") or u.has("duty"): return false
	return u.rows.size()>1

func divide() -> void:
	if encounter or not own() or selected<=0 or exit_only(selected) or freight.assigned(selected): return
	var u: Dictionary=forces[selected]
	if not can_divide(u): return
	if not partial():
		marked.clear()
		if u.foot>0 and u.horse>0:
			for row: Dictionary in u.rows:
				if not row.mounted: marked.append(row.id)
		else:
			for i in floori(u.rows.size()*.5): marked.append(u.rows[i].id)
	separate()
	note("Отделено %d. Обе части сохранили долю хода."%number(forces[selected]))
	choose(selected)

# The supply centre identifies the owner of a foreign banner. War with one
# neighbour never opens combat against another neighbour or their patrol.
func hostile(unit: Dictionary) -> bool:
	if not unit.foreign: return false
	var origin: int=unit.source
	if origin==Homes.CITY: return war
	return realm.lands.seats.has(origin) and realm.lands.seats[origin].war

func cancel_attacks(site: int) -> void:
	for u: Dictionary in forces.values():
		if u.foreign or not u.plan: continue
		var pursuit: Dictionary=forces.get(u.plan.get("join",-1),{})
		if (u.plan.get("assault",false) and u.plan.get("site",Homes.CITY)==site) or (pursuit and pursuit.foreign and pursuit.source==site):
			u.plan={}

func patrol_title(unit: Dictionary) -> String:
	return "Дозор Аккалы" if unit.source==Homes.CITY else "Дозор  ·  "+Frontier.name_of(unit.source)

func challenger(unit: Dictionary) -> Dictionary:
	# A distant captain cannot call on Akkala's champion.
	return leaders.rival_champion if unit.source==Homes.CITY else leaders.leading(unit)

func contact(a: Vector2,b: Vector2,invader:=false) -> Dictionary:
	var best:=INF
	var id:=-1
	var ab:=b-a
	var length:=ab.length()
	if length<.00001: return {}
	var candidates:=forces.values()
	if invader and not realm.lost_camp and not realm.packed:
		candidates.append({"p":realm.rally,"foreign":false,"id":0})
	for u: Dictionary in candidates:
		if u.foreign==invader or (not invader and not hostile(u)): continue
		var offset: Vector2=u.p-a
		var projection:=offset.dot(ab/length)
		var det:=CONTACT*CONTACT-(offset.length_squared()-projection*projection)
		if det<0.: continue
		var enter:=maxf(0.,projection-sqrt(det))
		if enter>length or projection+sqrt(det)<0.: continue
		if enter<best or (is_equal_approx(enter,best) and u.id<id):
			best=enter
			id=u.id
	if id<0: return {}
	return {"id":id,"t":best/length}

func preview(dest: Vector2, join: int=-1, back:=false, site: int=-1) -> Dictionary:
	if encounter: return {"error":"Сначала завершите сражение"}
	if selected in forces:
		var party: Dictionary=forces[selected]
		if party.has("duty") and not ending: return {"error":"Отряд исполняет договор. Подробности в F2"}
		if party.has("loan") and (back or (join in forces and not forces[join].foreign) or realm.controls(site)): return {"error":"Союзная дружина служит отдельным отрядом"}
	if join in forces and (forces[join].has("loan") or forces[join].has("duty")): return {"error":"Отряд на договорной службе"}
	if not own(): return {"error":"Сначала выберите своё знамя"}
	if freight.assigned(selected) or freight.assigned(join): return {"error":"Сначала отмените сопровождение каравана"}
	if exit_only(selected) or exit_only(join): return {"error":"Сначала выйдите из округа или продлите проход"}
	if meetings.has(selected) or selected in meetings.values(): return {"error":"Войска соединяются"}
	var u:=movers()
	var wagon: bool=u.get("wagon",false)
	if wagon and (back or join>=0): return {"error":"Для обоза выберите свободную землю"}
	if dispatching() and (site==station or (back and station==Homes.CAMP)): return {"error":"Выберите другую цель"}
	if back:
		if realm.lost_camp: return {"error":"Ставка утрачена"}
		dest=realm.camp if realm.packed else realm.rally
	if site in Villages.owners: dest=Villages.gates[site]
	if site==Homes.CITY: dest=Homes.GATE
	if site==Homes.TRIBE: dest=realm.clan.gate
	if site in realm.lands.seats: dest=realm.lands.gate(site)
	if join==0: return {"error":"Выберите ставку"}
	if join!=-1:
		if join==selected or join not in forces: return {"error":"Выберите другой отряд"}
		if forces[join].foreign and not hostile(forces[join]): return {"error":"Дозор нейтрален. Нужна отдельная декларация войны."}
		dest=forces[join].p
	var order:=nav.plan(dest)
	if order.has("error"): return order
	order.action="Вернуть охрану" if back else ("Объединить" if join!=-1 else "Перейти")
	order.assault=site==Homes.CITY and war and not realm.occupied and not wagon
	order.kin=site==Homes.TRIBE and not wagon
	if order.kin and realm.clan.hostile and not realm.clan.defeated: order.assault=true
	order.enter=((site==Homes.CITY and realm.owned) or (order.kin and realm.clan.joined and realm.clan.zone>=0)) and not wagon
	order.region=site if site in realm.lands.seats and not wagon else -1
	if order.region>=0:
		var seat: Dictionary=realm.lands.seats[site]
		order.assault=seat.war and not seat.occupied
		order.enter=realm.controls(site)
		order.kin=site in World.KIN
		order.action="Атака" if order.assault else ("В охрану" if order.enter else "К воротам")
	elif order.assault: order.action="Бой за кочевье" if order.kin else "Штурм Аккалы"
	elif order.enter: order.action="В охрану рода" if order.kin else "В гарнизон"
	elif wagon: order.action="Перекочевать"
	elif site in Villages.owners and join<0:
		var owner:=Villages.owners[site]
		if realm.controls(owner): order.action="Прикрыть деревню"
		elif Villages.at_war(self,owner) and not Villages.occupied(realm,owner): order.action=Villages.reason(site)
	order.back=back
	order.join=join
	order.enemy=-1
	var path: PackedVector2Array=order.path
	# Two parties may have met earlier under peaceful passage.
	if realm.lands.holds.has(site) and not wagon:
		order.enter=false
		order.action="Освободить город"
		if not order.future: order.enemy=realm.lands.holds[site].unit
	if path.size()==1 and join>=0 and hostile(forces[join]) and order.future.is_empty():
		order.enemy=join
		order.action="Бой с дозором"
	intercept(order,nav,false)
	if not order.future.is_empty():
		order.after=maxf(0.,left(u)-order.cost)
		if join>=0 and forces[join].foreign: order.action="К дозору"
		return order
	if (order.assault or order.enemy!=-1) and left(u)<.001: return {"error":"Бой доступен со следующего сезона"}
	if order.enemy==-1 and join<0 and not back and not order.assault and not order.enter and order.cost<.001:
		return {"error":"Отряд уже здесь"}
	order.after=maxf(0.,left(u)-order.cost)
	if order.enemy!=-1 or order.assault: order.after=0.
	elif order.enter and order.region>=0:
		var seat: Dictionary=realm.lands.seats[order.region]
		if seat.rows: order.after=minf(order.after,seat.share*speed(u))
	elif order.enter and order.kin:
		if realm.kin: order.after=minf(order.after,realm.clan.share*speed(u))
	elif order.enter and realm.garrison: order.after=minf(order.after,realm.city_share*speed(u))
	elif join>=0:
		var other: Dictionary=forces[join]
		order.after=minf(order.after/speed(u),other.share)*minf(speed(u),speed(other))
	elif back and guard: order.after=minf(order.after,guard_share*speed(u))
	if wagon and order.enemy<0:
		order.pitch=realm.pitch_error(order.goal,order.after,nav,forces)
		if not order.pitch and politics.active:
			var field:=realm.pasture(order.goal)
			var lease:=Covenants.unpaid(self,field)
			if lease:
				order.rent_due=lease.payment
				order.pitch=Covenants.entry(self,field)
		if not order.pitch: order.road_near=road_near(order.goal)
	return order

# Use the same first contact and intact river links for either side.
func intercept(order: Dictionary,grid: Routes,invader: bool) -> void:
	var path: PackedVector2Array=order.path
	for i in range(1,path.size()):
		var hit:=contact(path[i-1],path[i],invader)
		if hit.is_empty(): continue
		order.enemy=hit.id
		order.action="Бой с дозором"
		# A river link can't be paused in midstream. Hold the near bank.
		var bridge: bool=grid.links.get(Routes.cell(path[i-1]),-1)==Routes.cell(path[i])
		order.goal=path[i-1] if bridge else path[i-1].lerp(path[i],hit.t)
		order.path=path.slice(0,i)
		order.path.append(order.goal)
		order.cost=order.totals[i-1]+grid.line_cost(path[i-1],order.goal)*grid.season
		order.totals=order.totals.slice(0,i)
		order.totals.append(order.cost)
		order.future=PackedVector2Array()
		order.full_cost=order.cost
		break

func safe_ground(p: Vector2,foreign: bool) -> bool:
	if nav.reason(p): return false
	if foreign and p.distance_to(Homes.GATE)<CONTACT+2.: return false
	for u: Dictionary in forces.values():
		if u.foreign!=foreign and (foreign or hostile(u)) and p.distance_to(u.p)<=CONTACT+.01: return false
	return true

func backtrack(path: PackedVector2Array) -> PackedVector2Array:
	# Retrace only the approach, aiming for six units of separation. On a
	# short approach take the last safe point. Never stop on a river link.
	var route:=PackedVector2Array([path[-1]])
	var safe:=PackedVector2Array()
	var walked:=0.
	for i in range(path.size()-1,0,-1):
		var a:=path[i]
		var b:=path[i-1]
		var length:=a.distance_to(b)
		if length<.001: continue
		var crossing: bool=nav.links.get(Routes.cell(a),-1)==Routes.cell(b)
		var steps:=1 if crossing else ceili(length*3.)
		for k in range(1,steps+1):
			var p:=a.lerp(b,float(k)/steps)
			if not safe_ground(p,false): continue
			safe=route.duplicate()
			safe.append(p)
			if walked+a.distance_to(p)>=6.: return safe
		walked+=length
		route.append(b)
	return safe

func rout_path(origin: Vector2,foreign: bool) -> PackedVector2Array:
	# Find a clear flank without crossing a wall, a river or another enemy.
	for distance: float in [9.,6.,4.]:
		for step in 16:
			var dest:=origin+Vector2.UP.rotated(step*TAU/16.)*distance
			if not safe_ground(dest,foreign) or not is_finite(nav.line_cost(origin,dest)): continue
			var clear:=true
			for u: Dictionary in forces.values():
				if u.foreign==foreign or (not foreign and not hostile(u)): continue
				var nearest:=Geometry2D.get_closest_point_to_segment(u.p,origin,dest)
				if nearest.distance_to(u.p)+.001<minf(CONTACT,origin.distance_to(u.p)):
					clear=false
					break
			if clear: return PackedVector2Array([origin,dest])
	return PackedVector2Array()

func home_force() -> Dictionary:
	var unit:={"id":0,"foreign":false,"p":realm.rally,"leader":Commanders.NONE,"captain":Commanders.chief(Homes.CAMP)}
	Squads.assign_rows(unit,reserve)
	return unit

# Garrison leaders may share a name with a patrol commander. The post
# distinguishes the two in the council, a siege and a battle report.
func chief_at(id: int) -> Dictionary:
	if id in leaders.posts: return leaders.people[leaders.posts[id]]
	return local_chief(id)

func local_chief(id: int) -> Dictionary:
	if id in Frontier.SEATS:
		var chief:=Commanders.Duel.fighter(Frontier.leader(id),3,(id*2+1)%9)
		chief.post=id
		return chief
	if id==Homes.CITY and realm.owned and accords.governor=="Ораз":
		return Commanders.Duel.fighter(accords.governor,3,3)
	return Commanders.chief(id)

func post_force(id: int) -> Dictionary:
	var unit:={"id":-id,"foreign":false,"p":realm.place(id),"leader":Commanders.NONE}
	unit.captain=local_chief(id)
	Squads.assign_rows(unit,stationed(id))
	if unit.rows and id in leaders.posts: unit.leader=leaders.posts[id]
	return unit

func defend_seat(id: int,invader: Dictionary) -> void:
	var u:=post_force(id)
	var point: Vector2=u.p
	encounter=Battle.new(u,invader.id,invader.rows,(nav.terrain[Routes.cell(point)]&Routes.HIGH)!=0,leaders.leading(u),leaders.leading(invader))
	encounter.ward=id
	encounter.incoming=true
	encounter.stronghold=id==Homes.CITY or id in World.CAPITALS
	encounter.ours.title=Patrols.title(id)
	encounter.theirs.title=patrol_title(invader)
	invader.share=0.
	encounter.rout=rout_path(invader.p,true)
	message=encounter.title
	if not u.rows:
		# No tactical decision to make at a completely undefended town.
		resolve(Battle.BALANCED)
		encounter=null

func defend(id: int,invader: Dictionary) -> void:
	var at_home:=id==0 and not realm.packed
	var u: Dictionary=home_force() if at_home else forces[id]
	var point: Vector2=u.p
	var ours:=leaders.leading(u)
	var theirs:=leaders.leading(invader)
	encounter=Battle.new(u,invader.id,invader.rows,(nav.terrain[Routes.cell(point)]&Routes.HIGH)!=0,ours,theirs)
	encounter.theirs.title=patrol_title(invader)
	encounter.incoming=true
	encounter.at_home=at_home
	if id>0:
		encounter.duel=Commanders.Duel.new(ours,leaders.champions,theirs,challenger(invader),season,number(u)>3*number(invader))
		encounter.withdrawal=rout_path(point,false)
	elif not at_home:
		encounter.withdrawal=rout_path(point,false)
	guard_share=0. if id==0 else guard_share
	u.share=0.
	u.plan={}
	invader.share=0.
	encounter.rout=rout_path(invader.p,true)
	choose(id)
	message=encounter.title

func contact_halt(u: Dictionary,order: Dictionary) -> void:
	var settlement: bool=order.enemy<0
	var kin: bool=settlement and order.get("kin",false)
	var siege:=settlement and not kin
	var region: int=order.get("region",-1) if settlement else -1
	var rows: Array=realm.kin if kin else realm.garrison if siege else forces[order.enemy].rows
	var point: Vector2=realm.clan.gate if kin else Homes.GATE if siege else forces[order.enemy].p
	var rival:=Commanders.chief(Homes.TRIBE) if kin else Commanders.chief(Homes.CITY) if siege else leaders.leading(forces[order.enemy])
	if region>=0:
		rows=realm.lands.seats[region].rows
		point=realm.lands.gate(region)
		rival=chief_at(region)
	encounter=Battle.new(u,Battle.KIN if kin else order.enemy,rows,(nav.terrain[Routes.cell(point)]&Routes.HIGH)!=0,leaders.leading(u),rival)
	if region>=0:
		encounter.region=region
		encounter.theirs.title=("Охрана " if kin else "Гарнизон ")+Frontier.name_of(region)
	if not settlement:
		encounter.theirs.title=patrol_title(forces[order.enemy])
		encounter.rescue=Occupation.garrison(realm.lands,order.enemy)
		encounter.stronghold=encounter.rescue>=0
	if not settlement and u.id>0 and not rows.is_empty():
		encounter.duel=Commanders.Duel.new(leaders.leading(u),leaders.champions,rival,challenger(forces[order.enemy]),season,number(u)>3*encounter.theirs.count)
	encounter.withdrawal=backtrack(order.path)
	# The army may already be safe on the near bank of a blocked crossing.
	if not settlement and encounter.withdrawal.is_empty() and safe_ground(u.p,false):
		encounter.withdrawal=PackedVector2Array([u.p])
	# War can be declared after peaceful arrival at the gate. There is no
	# approach to retrace in that case, but an open flank may still exist.
	if settlement and encounter.withdrawal.is_empty(): encounter.withdrawal=rout_path(point,false)
	encounter.rout=rout_path(point,true)
	u.share=0.
	if u.id==0: guard_share=0.
	choose(u.id)
	message=encounter.title

func decline_duel() -> void:
	if not encounter or encounter.result or not encounter.duel: return
	var duel:=encounter.duel
	if duel.result or not duel.incoming: return
	duel.decline()
	note(duel.result.text)

func challenge(index: int) -> bool:
	if not encounter or encounter.result or not encounter.duel: return false
	var duel:=encounter.duel
	if not duel.commit(index,season,duel_rng): return false
	var r:=duel.result
	if r.get("unfit",false):
		var u: Dictionary=forces[encounter.enemy if r.won else encounter.actor]
		var officer:=leaders.leading(u)
		var loser: Dictionary=duel.rival if r.won else duel.candidates[index]
		if is_same(loser,officer):
			if r.won:
				if not officer.get("dead",false) and not u.has("recovering"): u.recovering=officer
				u.captain=Commanders.officer(u.id+season+1,true)
				if u.captain.name==officer.name: u.captain=Commanders.officer(u.id+season+2,true)
				encounter.theirs.commander=u.captain.duplicate()
			else:
				u.leader=Commanders.NONE
				encounter.ours.commander=u.captain.duplicate()
				encounter.ours.title="Войско хана"
			r.successor=u.captain.name
	if duel.morale:
		note("Жекпе-жек. %s и %s. "%[r.name,duel.rival.name]+r.text)
		if r.has("successor"): logbook[-1]+=" Командование принял "+r.successor+"."
	else: note(r.text)
	return true

func withdraw() -> Array:
	if not encounter or not encounter.result.is_empty() or not encounter.can_leave: return []
	var u: Dictionary=forces[encounter.actor]
	var motions: Array=[]
	var path:=encounter.withdrawal
	if not path.is_empty():
		u.p=path[-1]
		if u.id==0: realm.camp=u.p
		motions.append({"actor":u.id,"path":path,"mounted":u.horse>0})
	note("Штурм отменён. Город остался у владельца." if encounter.siege else "Отступление без боя. Приказ отменён.")
	encounter=null
	choose(u.id)
	if ending: motions.append_array(continue_season())
	return motions

func apply_survivors(u: Dictionary,side: Dictionary,path: PackedVector2Array) -> void:
	u.share=0.
	u.plan={}
	Squads.assign_rows(u,side.survivors)
	if side.retreated: u.p=path[-1]
	if u.rows.is_empty(): forces.erase(u.id)

func resolve(tactic: int) -> bool:
	if not encounter or not encounter.result.is_empty() or tactic<0 or tactic>=Battle.NAMES.size(): return false
	var fight:=encounter
	var u: Dictionary=post_force(fight.ward) if fight.ward>=0 else (home_force() if fight.at_home else forces[fight.actor])
	var r:=fight.forecast(tactic)
	fight.result=r
	if politics.active and (u.has("loan") or u.has("duty")):
		var foe: int=fight.region if fight.region>=0 else (Homes.TRIBE if fight.kin else forces.get(fight.enemy,{}).get("source",Homes.CITY))
		Clauses.Service.combat(self,u,foe,r)
	ambitions.battle(r)
	apply_survivors(u,r.ours,fight.withdrawal)
	r.effect="Дозор отступил." if r.won else ("Войско отступило." if r.ours.retreated else "Войско разбито.")
	if fight.region>=0:
		r.effect=realm.lands.capture(self,fight.region,r)
	elif fight.kin:
		realm.clan.share=0.
		realm.clan.defeated=r.won
		realm.kin=r.theirs.survivors
		r.effect="Охрана отступила. Предложите роду мир или подчинение в F2." if r.won else "Охрана отстояла кочевье."
	elif fight.siege:
		realm.city_share=0.
		realm.occupied=r.won
		realm.garrison=[] if r.won else r.theirs.survivors
		if r.theirs.retreated:
			var remnant:=deploy(fight.rout[-1],r.theirs.survivors,true,0.)
			forces[remnant].captain=fight.theirs.commander.duplicate()
		r.effect="Аккала занята. Условия мира доступны в дипломатии." if r.won else "Гарнизон удержал Аккалу."
	else:
		var invader: Dictionary=forces[fight.enemy]
		Patrols.casualties(self,invader.source,r.theirs)
		apply_survivors(invader,r.theirs,fight.rout)
		if r.won and not r.theirs.retreated: r.effect="Дозор разбит."
		if fight.rescue>=0 and r.won: r.effect=Occupation.lift(self,fight.rescue)
		if fight.ward>=0:
			var rows: Array=stationed(fight.ward)
			rows.assign(u.rows)
			if fight.ward==Homes.CITY: realm.city_share=0.
			elif fight.ward==Homes.TRIBE: realm.clan.share=0.
			else: realm.lands.seats[fight.ward].share=0.
			r.effect="Набег отбит." if r.won else Patrols.plunder(self,fight.ward,invader)
	if u.id==0:
		reserve=u.rows
		if not r.won:
			realm.captive=true
			realm.packed=false
			footprint()
			if not realm.defeated:
				for unit: Dictionary in forces.values():
					if not unit.foreign and unit.source==Homes.CAMP: unit.source=realm.support()
			r.effect="Последняя Орда пленена. Поход окончен." if realm.defeated else ("Орда пленена. Ханство сохраняет Аккалу." if realm.owned else "Хан опирается на оставшиеся кочевья и города.")
	realm.prisoners+=r.theirs.captured
	realm.missing+=r.ours.captured
	realm.gold+=r.gold
	realm.loot+=r.gold
	r.authority=realm.battle_authority(r.won)
	r.gain=leaders.record(u.leader,r.won,season)
	if rivals.active: court.battle(self,u.leader,r.won)
	note(fight.journal())
	message=("Победа. " if r.won else "Поражение. ")+r.effect
	choose(u.id)
	return true

func close_report() -> Array:
	if not encounter or encounter.result.is_empty(): return []
	encounter=null
	if realm.defeated:
		ending=false
		queue.clear()
	return continue_season() if ending else []

func commit(dest: Vector2, join: int=-1, back:=false, site: int=-1,supply: int=-1) -> Dictionary:
	# Never trust a stale hover preview. Re-evaluate against the active formation.
	var order:=preview(dest,join,back,site)
	if order.has("error"):
		message=order.error
		return order
	# Split only after validation. A cancelled/invalid command cannot change
	# the roster or consume any points from the unselected companies.
	if dispatching(): dispatch()
	elif partial(): separate()
	var u: Dictionary=forces[selected]
	order.actor=u.id
	order.mounted=u.horse>0
	order.departing=u.rows.duplicate()
	order.wagon=selected==0
	u.plan={}
	u.p=order.goal
	u.share=maxf(0.,u.share-order.cost/speed(u))
	if selected==0:
		realm.camp=u.p
		guard_share=minf(guard_share,u.share)
	if not order.future.is_empty():
		u.plan={"supply":supply,"site":site,"assault":order.assault,"p":order.destination,"join":join,"back":back,"due":season+1,"line":order.future}
		note("Продолжение пути запланировано на конец следующего сезона.")
		choose(u.id)
	elif order.enemy!=-1 or order.assault:
		contact_halt(u,order)
	elif order.enter and order.region>=0:
		var seat: Dictionary=realm.lands.seats[order.region]
		seat.share=minf(seat.share,u.share) if seat.rows else float(u.share)
		seat.rows.append_array(u.rows)
		forces.erase(selected)
		note("%s. В охране %s."%[Frontier.name_of(order.region),Count.say(Squads.amount(seat.rows),Count.TROOPS)])
		choose(-1)
	elif order.enter and order.kin:
		realm.clan.share=minf(realm.clan.share,u.share) if realm.kin else float(u.share)
		realm.kin.append_array(u.rows)
		forces.erase(selected)
		note("В охране рода теперь %s."%Count.say(Squads.amount(realm.kin),Count.TROOPS))
		choose(-1)
	elif order.enter:
		realm.city_share=minf(realm.city_share,u.share) if realm.garrison else float(u.share)
		realm.garrison.append_array(u.rows)
		forces.erase(selected)
		note("В гарнизоне Аккалы теперь %s."%Count.say(Squads.amount(realm.garrison),Count.TROOPS))
		choose(-1)
	elif back:
		guard_share=minf(guard_share,u.share) if guard else float(u.share)
		reserve.append_array(u.rows)
		if realm.packed:
			Squads.assign_rows(forces[0],reserve)
			forces[0].share=minf(forces[0].share,guard_share)
		forces.erase(selected)
		note("Охрана вернулась. Теперь в ставке %d."%guard)
		choose(-1)
	elif join!=-1:
		if realm.controls(supply): u.pending_source=supply
		meetings[u.id]=join
		u.p=order.path[0]
		if not arrive(u.id,u.p):
			selected=u.id
			generation+=1
			message="Войска идут на соединение."
	else:
		if order.region>=0: realm.lands.present(self,order.region)
		note("Переход%s. Израсходовано %s ОД."%[" через "+order.crossing.to_lower() if order.crossing else "",("%.1f"%order.cost).replace(".",",")])
		if site in Villages.owners and Villages.raider(self,site)==u.id:
			note(Villages.names[site]+". Держите въезд до конца сезона, чтобы сорвать поставки.")
		choose(selected)
	if not encounter: realm.clan.visit(self)
	return order
