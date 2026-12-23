extends RefCounted
## One manifest per season. The preview caravan only reads these values.
const Count=preload("res://valley/counts.gd")
const Homes=preload("res://valley/households.gd")
const Routes=preload("res://valley/routes.gd")
const MUSTER:=Vector2(-12,2)
const EAST_PASS:=Vector2(40.8,-47)
const MARKET:=Vector2(22,.7)
const PATH:=[MUSTER,Vector2(-5,0),Vector2(5,0),Vector2(16,-1),MARKET,Homes.GATE]
const TOLL:=4
const SHARE:=3
const FEE:=5
var guard:=-1
var reserved:=0.
var last_delivery:=-1
var total_deliveries:=0
var escorted:=0
var blocked:=0

func assigned(id: int) -> bool:
	return guard>=1 and id==guard

func checkpoint(m: RefCounted,shift: Dictionary={}) -> String:
	if not m.road: return "Нет дороги"
	var blockers:=PackedVector2Array()
	if shift and m.war and shift.field: blockers.append(shift.goal)
	for u: Dictionary in m.forces.values():
		if not u.get("raider",false) and not (m.hostile(u) if u.foreign else m.war): continue
		if not u.foreign and (u.id==0 or (shift and shift.leaves==u.id)): continue
		blockers.append(u.p)
	var pass_closed:=false
	for p in blockers:
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p,PATH[1],PATH[2]))<=m.CONTACT:
			return "Мост перекрыт"
		if p.distance_to(EAST_PASS)<=m.CONTACT: pass_closed=true
	if m.realm.occupied or m.realm.lands.holds.has(Homes.CITY): return "Рынок занят"
	if m.realm.deserted(Homes.CITY): return "Рынок опустел"
	if pass_closed: return "Перевал перекрыт"
	return ""

func quote(m: RefCounted) -> Dictionary:
	var reason:=checkpoint(m)
	var open:=reason.is_empty()
	var contracted: bool=m.accords.trade and not m.war and not m.realm.owned
	var nearby: bool=m.at_road()
	if m.politics.local:
		var market: int=m.politics.office
		nearby=m.realm.controls(market) and not m.realm.lands.holds.has(market) and not m.realm.deserted(market)
		if market in Homes.Frontier.World.KIN: nearby=nearby and m.politics.mandate.autonomy
	var u: Dictionary=m.forces.get(guard,{})
	var present: bool=not u.is_empty() and not u.foreign and m.number(u)>0 and u.p.is_equal_approx(MUSTER)
	var service: bool=open and contracted and nearby
	var fee:=FEE if open and present and not m.war else 0
	var toll: int=TOLL if open else 0
	var extra:=SHARE if service else 0
	var due: int=toll if m.realm.owned else extra
	var forecast:={"reason":reason,"open":open,"guard":guard,"present":present,"contract":contracted,
		"camp":nearby,"share":extra,"fee":fee,"toll":toll,"owned":m.realm.owned,"war":m.war,
		"status":m.accords.status,"player":due+fee,"city":0 if m.realm.owned else toll+extra,
		"deliveries":m.accords.deliveries+int(service),"season":m.season}
	return forecast

func path_order(m: RefCounted,points: PackedVector2Array) -> Dictionary:
	var nav: Routes=m.transit
	var total:=0.
	var costs:=PackedFloat64Array([0.])
	for i in range(1,points.size()):
		var a:=Routes.cell(points[i-1])
		var b:=Routes.cell(points[i])
		var link: bool=nav.links.get(a,-1)==b
		if not nav.weights[a] or not nav.weights[b]: return {"error":"Подъезд к мосту занят"}
		var length:=nav.crossing_cost(a,b) if link else nav.line_cost(points[i-1],points[i])
		if not is_finite(length): return {"error":"Путь каравана недоступен"}
		total+=length*(1.25 if m.season%4==3 else 1.)
		costs.append(total)
	return {"path":points,"cost":total,"full_cost":total,"totals":costs,"crossing":"Мост",
		"goal":points[-1],"destination":points[-1],"future":PackedVector2Array()}

func offer(m: RefCounted) -> Dictionary:
	if m.accords.busy(m) or last_delivery==m.season: return {"error":"Сначала завершите действие"}
	if not m.own() or m.selected<=0 or m.dispatching(): return {"error":"Выберите войско в поле"}
	if m.war: return {"error":"Для проводки нужен мир с Аккалой"}
	if guard>0: return {"error":"Охрана уже назначена"}
	if m.exit_only(m.selected): return {"error":"Сначала выйдите из округа"}
	var reason:=checkpoint(m)
	if reason: return {"error":reason}
	var u: Dictionary=m.movers()
	var approach:={"path":PackedVector2Array([MUSTER]),"cost":0.,"goal":MUSTER,"future":PackedVector2Array()}
	if not u.p.is_equal_approx(MUSTER):
		approach=m.nav.plan(MUSTER)
		if approach.has("error"): return approach
	var route:=path_order(m,PackedVector2Array(PATH))
	if route.has("error"): return route
	var price: float=approach.cost+route.cost
	if approach.future or price>m.left(u)+.00001:
		return {"error":"Мало ОД для подхода к каравану и проводки до ворот"}
	return {"approach":approach,"path":route.path,"cost":price,"escort":route.cost,"size":m.number(u)}

func hire(m: RefCounted) -> Dictionary:
	var proposal:=offer(m)
	if proposal.has("error"):
		m.message=proposal.error
		return proposal
	var approach: Dictionary=proposal.approach
	if approach.path.size()>1:
		approach=m.commit(MUSTER)
		if approach.has("error"): return approach
	elif m.partial(): m.separate()
	guard=m.selected
	var u: Dictionary=m.forces[guard]
	u.plan={}
	reserved=u.share
	u.share=0.
	approach.actor=guard
	approach.mounted=u.horse>0
	approach.wagon=false
	m.choose(guard)
	m.note("Охрана каравана · %s. До ворот %.1f ОД. При доставке +%d золота."%[Count.say(proposal.size,Count.TROOPS),proposal.escort,FEE])
	return approach

func cancel(m: RefCounted,forced:=false) -> bool:
	if guard<1 or (not forced and m.accords.busy(m)): return false
	if m.forces.has(guard):
		m.forces[guard].share=reserved
	guard=-1
	reserved=0.
	m.measure()
	m.note("Сопровождение отменено. Подход к каравану оплачен движением.")
	return true

func return_order(m: RefCounted,u: Dictionary) -> Dictionary:
	var points:=PackedVector2Array(PATH)
	points.reverse()
	if not u.p.is_equal_approx(Homes.GATE): return {"error":"Нужен выход из округа"}
	var order:=path_order(m,points)
	if not order.has("error") and order.cost>m.left(u)+.00001:
		m.transit.season=1.25 if m.season%4==3 else 1.
		m.transit.limit=m.left(u)/m.transit.season
		m.transit.trim_to_season(order)
	return order

func deliver(m: RefCounted,q: Dictionary) -> Dictionary:
	if last_delivery>=m.season or q.season!=m.season or not m.ending: return {}
	last_delivery=m.season
	if q.open:
		total_deliveries+=1
		if q.share:
			m.accords.deliveries+=1
			m.accords.relation(2)
		if q.fee: escorted+=1
		if q.player: m.note("Караван прибыл. Доход ханства +%d золота."%q.player)
	else:
		blocked+=1
		m.note("Караван остановлен. "+q.reason+". Платежа за рейс нет.")
	var id:=guard
	guard=-1
	reserved=0.
	if not q.present or id not in m.forces: return {}
	var u: Dictionary=m.forces[id]
	var last:=PATH.size()
	if q.reason=="Мост перекрыт": last=2
	elif q.reason in ["Рынок занят","Рынок опустел"]: last=4
	elif not q.open and q.reason!="Перевал перекрыт": return {}
	var order:=path_order(m,PackedVector2Array(PATH.slice(0,last)))
	if order.has("error"): return {}
	order.actor=id
	order.mounted=u.horse>0
	order.wagon=false
	u.p=order.goal
	if u.p==Homes.GATE and not m.nav.allowed: u.caravan_return=true
	return order
