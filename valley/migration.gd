extends RefCounted
## The second headman's household follows agreed stops on the same roads as
## the Khan's wagon. Planning must never replace the cursor's movement grid.
const Clan=preload("res://valley/clan.gd")
const Routes=preload("res://valley/routes.gd")
var mesh:=Routes.new()

static func needs_exit(m: RefCounted) -> bool:
	var r: RefCounted=m.realm
	var c: Clan=r.clan
	return not r.owned and (not (m.passage or m.family_pass()) or m.war) and (m.nav.terrain[Routes.cell(c.p)]&Routes.FOREIGN)!=0

static func lease_error(m: RefCounted,cash_change:=0) -> String:
	if m.realm.owned: return ""
	if m.war or not m.passage: return "Нужен проход через округ Аккалы"
	if m.accords.standing<10: return "Для выпаса нужны отношения с Аккалой +10"
	if m.accords.status!=m.accords.VASSAL and m.accords.remaining(m.season)<2: return "Продлите проход ещё на два сезона"
	if m.realm.gold+cash_change<m.realm.GRAZING_FEE: return "Для второго стада нужно %d золота"%m.realm.GRAZING_FEE
	return ""

static func lease(m: RefCounted) -> void:
	m.realm.gold-=m.realm.GRAZING_FEE
	m.realm.rent_paid+=m.realm.GRAZING_FEE
	m.realm.city_treasury+=m.realm.GRAZING_FEE
	m.realm.clan.winter_until=m.season+2
	m.note("За выпас Бозтау на два сезона уплачено %d золота."%m.realm.GRAZING_FEE)

func prepare(m: RefCounted) -> void:
	var r: RefCounted=m.realm
	mesh.allowed=((m.passage or m.family_pass()) and not m.war) or r.owned or needs_exit(m)
	mesh.camp_at(r.camp,not r.packed and not r.lost_camp,r.camp.distance_to(r.START)<.01)

func order(m: RefCounted,index: int,automatic:=false,cash_change:=0) -> Dictionary:
	var r: RefCounted=m.realm
	var c: Clan=r.clan
	if not automatic and m.accords.busy(m): return {"error":"Завершите действие"}
	if not automatic and (not c.contact or c.hostile or c.other_lord): return {"error":"Сначала договоритесь с предводителем"}
	if not automatic and not c.joined and c.protection<=m.season: return {"error":"Сначала предложите защиту или присягу"}
	if index<0 or index>=Clan.PITCHES.size(): return {"error":"Нет такой стоянки"}
	if c.motion_turn==m.season or c.share<.001: return {"error":"Обоз исчерпал ход"}
	var target: Vector2=Clan.PITCHES[index]
	if c.zone==index: return {"error":"Род уже на этой стоянке"}
	if index==2 and not r.owned and (not (m.passage or m.family_pass()) or m.war): return {"error":"Сначала откройте проход"}
	if index==2 and m.politics.active and not r.owned and c.winter_until<=m.season:
		return {"error":"Согласуйте зимовку Бозтау с Аккалой"}
	if needs_exit(m) and index==2: return {"error":"Нет права прохода"}
	prepare(m)
	for z in range(int(target.y)-3,int(target.y)+4):
		for x in range(int(target.x)-4,int(target.x)+5):
			var w:=mesh.weights[Routes.cell(Vector2(x,z))]
			if w<3 or (index!=Clan.FOOTHILLS and w==3): return {"error":"Площадку занимает ставка"}
	for u: Dictionary in m.forces.values():
		var d: Vector2=(u.p-target).abs()
		if d.x<=5. and d.y<=4.: return {"error":"Площадку занимает войско"}
	mesh.spread(c.p,Clan.BUDGET*c.share,m.season%4==3,false,true)
	var route:=mesh.plan(target)
	if route.has("error"): return route
	route.camp=route.future.is_empty() and route.cost+Clan.CAMP_COST<=Clan.BUDGET*c.share+.0001
	if route.camp and index==2 and not r.owned and c.winter_until<=m.season:
		var denial:=lease_error(m,cash_change)
		if denial: return {"error":denial}
		route.fee=r.GRAZING_FEE
	elif route.camp and m.politics.active:
		var obligation: Dictionary=m.Covenants.unpaid(m,index,-10)
		if obligation:
			var refusal: String=m.Covenants.entry(m,index,-10,false,cash_change)
			if refusal: return {"error":refusal}
			route.fee=obligation.payment
			route.contract=true
	return route

# Follow the road with the same ford, frost and pitching costs as advance().
# Only the migration mesh is scratch space. No goal, right or order is changed.
func negotiated_arrival(m: RefCounted) -> int:
	var c: Clan=m.realm.clan
	if c.zone==2: return 0
	prepare(m)
	var allowed:=mesh.allowed
	mesh.access(true)
	var stop:=c.p
	var result:=-1
	for offset in range(0,9):
		var budget: float=Clan.BUDGET*(c.share if offset==0 else 1.)
		if offset==0 and (c.motion_turn==m.season or budget<=0.): continue
		mesh.spread(stop,budget,(m.season+offset)%4==3,false,true)
		var leg:=mesh.plan(Clan.PITCHES[2])
		if leg.has("error"): break
		if leg.future.is_empty() and leg.cost+Clan.CAMP_COST<=budget+.0001:
			result=offset
			break
		stop=leg.goal
	mesh.access(allowed)
	return result

func winter_delay(m: RefCounted,route: Dictionary) -> int:
	if route.has("error"): return -1
	if route.camp: return 0
	var stop: Vector2=route.goal
	for delay in range(1,9):
		mesh.spread(stop,Clan.BUDGET,(m.season+delay)%4==3,false,true)
		var leg:=mesh.plan(Clan.PITCHES[2])
		if leg.has("error"): return -1
		if leg.future.is_empty() and leg.cost+Clan.CAMP_COST<=Clan.BUDGET+.0001: return delay
		stop=leg.goal
	return -1

static func may_halt(m: RefCounted) -> bool:
	var c: Clan=m.realm.clan
	return c.goal>=0 and c.zone<0 and (c.joined or c.protection>m.season) and not c.hostile and not c.other_lord and not needs_exit(m)

static func halt(m: RefCounted) -> bool:
	if m.accords.busy(m) or not may_halt(m): return false
	m.realm.clan.goal=-1
	m.note("Переезд Бозтау остановлен. До новой стоянки стадо остаётся без выпаса.")
	return true

func arrival(m: RefCounted,cash_change:=0) -> Dictionary:
	var c: Clan=m.realm.clan
	if c.goal<0 or c.motion_turn==m.season or not may_halt(m) or c.leaving(m): return {}
	var route:=order(m,c.goal,false,cash_change)
	if route.has("error") or not route.camp: return {}
	return {"zone":c.goal,"fee":route.get("fee",0)}

func payment_due(m: RefCounted) -> bool:
	return arrival(m).get("fee",0)>0

func set_out(m: RefCounted,index: int,automatic:=false) -> bool:
	var c: Clan=m.realm.clan
	var route:=order(m,index,automatic)
	if route.has("error"):
		m.message=route.error
		if automatic:
			c.goal=-1
			m.note("Переезд Бозтау прерван. "+route.error+".")
		return false
	if route.get("contract",false):
		if m.Covenants.entry(m,index,-10,true): return false
	elif route.get("fee",0)>0: lease(m)
	if not automatic and not c.joined and c.zone==Clan.FOOTHILLS and index!=c.zone and not c.grazing_gift:
		c.grazing_gift=true
		c.standing=mini(100,c.standing+10)
	c.travel=route
	c.p=route.goal
	c.motion_turn=m.season
	c.share=0.
	c.goal=-1 if route.camp else index
	c.zone=index if route.camp else -1
	m.footprint()
	m.note(("Бозтау разбили лагерь. "+c.site_name()+".") if route.camp else "Бозтау в пути. Без выпаса до следующей стоянки.")
	if not automatic: m.choose(m.selected)
	return true

static func fold_winter(m: RefCounted) -> void:
	var c: Clan=m.realm.clan
	c.winter_until=-1
	if c.zone!=2 or m.realm.owned: return
	c.zone=-1
	c.goal=0
	m.footprint()
	m.note("Бозтау свернули зимнюю стоянку. Продлите выпас в F2 или обоз вернётся на луг.")

func advance(m: RefCounted) -> void:
	var c: Clan=m.realm.clan
	if c.motion_turn==m.season: return
	if c.hostile or c.other_lord: c.goal=-1
	if not c.joined and c.protection<=m.season and not c.hostile:
		if c.zone==Clan.FOOTHILLS: return
		c.goal=Clan.FOOTHILLS
	if needs_exit(m) and not c.other_lord:
		c.goal=0
	if c.goal>=0:
		set_out(m,c.goal,true)
