extends RefCounted
## Caravans form a continuous relay. A shipment pays at a viable market each
## season, with a new itinerary when the market, pastures or roadblocks change.
const World=preload("res://valley/geography.gd")
const Routes=preload("res://valley/routes.gd")
const Squads=preload("res://valley/squads.gd")
const CITY:=6
const CAMP:=9
const ESCORT_RADIUS:=9.
const RISK_RADIUS:=3.
var corridors: Dictionary={}

static func name_of(id: int) -> String:
	if id==CAMP: return "Ставка"
	if id==CITY: return "Аккала"
	return World.info[id].title if id in World.info else "Нет рынка"

static func price(s: Dictionary) -> int:
	return 2 if s.id in World.KIN else 2+floori(s.level*.5)

static func hubs(m: RefCounted,origin: Vector2) -> Array:
	var destinations: Array=[]
	var r: RefCounted=m.realm
	if r.owned and not r.lands.holds.has(CITY) and not r.deserted(CITY): destinations.append(CITY)
	if m.politics.local and m.politics.office in World.KIN and m.politics.mandate.autonomy and r.controls(m.politics.office):
		destinations.append(m.politics.office)
	if m.at_road():
		if r.pasture(r.camp)>=3: destinations.append(CAMP)
		elif not r.owned and not r.deserted(CITY): destinations.append(CITY)
	for id: int in World.CAPITALS:
		if r.controls(id) and not r.lands.holds.has(id) and not r.deserted(id): destinations.append(id)
	destinations.sort_custom(func(a: int,b: int) -> bool:
		return r.place(a).distance_squared_to(origin)<r.place(b).distance_squared_to(origin))
	return destinations

func corridor(m: RefCounted,id: int,hub: int) -> Dictionary:
	var grid: Routes=m.transit
	var a: Vector2=m.realm.lands.gate(id)
	var b: Vector2=m.realm.place(hub)
	var key:=id*100+hub
	# The same winter and summer camps recur every year. Retain only a small
	# window of exact configurations. An order always sees the current patrols.
	var variants: Array=corridors.get(key,[])
	for i in variants.size():
		var old: Dictionary=variants[i]
		if old.a==a and old.b==b and old.footprints==grid.occupied:
			if i>0: variants.push_front(variants.pop_at(i))
			return old
	var route:={"a":a,"b":b,"footprints":grid.occupied.duplicate(),"line":PackedVector2Array(),"cost":0}
	var previous:=grid.allowed
	if not previous: grid.access(true)
	grid.spread(a,3000.,false,false,true)
	var trip:=grid.plan(b)
	if not previous: grid.access(false)
	if not trip.has("error") and not trip.future:
		route.line=trip.path
		route.cost=ceili(trip.cost)
	variants.push_front(route)
	if variants.size()>4: variants.pop_back()
	corridors[key]=variants
	return route

static func nearest(p: Vector2,line: PackedVector2Array) -> Vector2:
	var point:=line[0]
	var distance:=p.distance_squared_to(point)
	for i in range(1,line.size()):
		var q:=Geometry2D.get_closest_point_to_segment(p,line[i-1],line[i])
		var d:=q.distance_squared_to(p)
		if d<distance:
			distance=d
			point=q
	return point

static func defenders(m: RefCounted,p: Vector2,shift: Dictionary={}) -> int:
	var size:=0
	for escort: Dictionary in m.forces.values():
		if escort.foreign or escort.id<=0 or escort.p.distance_to(p)>ESCORT_RADIUS: continue
		size+=m.number(escort)
	for id: int in m.realm.centres():
		if m.realm.controls(id) and m.realm.place(id).distance_to(p)<=ESCORT_RADIUS:
			size+=Squads.amount(m.stationed(id))
	if shift:
		if shift.start.distance_to(p)<=ESCORT_RADIUS: size-=shift.count
		if shift.goal.distance_to(p)<=ESCORT_RADIUS: size+=shift.count
	return size

static func tally(legs: Array) -> Dictionary:
	var report:={"total":legs.size(),"opened":0,"amount":0,"face":0}
	for leg: Dictionary in legs:
		report.face+=leg.face
		report.amount+=leg.amount
		if leg.amount>0: report.opened+=1
	return report

# Selection only. Prefer a banner that can cover the remaining shortage.
# Distances are straight-line estimates, never a promise of arrival this turn.
static func reinforcement(m: RefCounted,leg: Dictionary) -> int:
	if leg.get("blocked_by",-1)<0 or leg.enemy<=leg.guard or m.realm.defeated: return -1
	var best:=-1
	var distance:=INF
	var shortage:=INF
	for unit: Dictionary in m.forces.values():
		if unit.foreign or unit.id<=0 or unit.plan or m.left(unit)<=.001: continue
		if m.freight.assigned(unit.id) or m.exit_only(unit.id) or unit.id in m.meetings or unit.id in m.meetings.values(): continue
		var away: float=unit.p.distance_squared_to(leg.where)
		if away<=ESCORT_RADIUS*ESCORT_RADIUS: continue
		var missing:=maxi(0,leg.enemy-leg.guard-m.number(unit))
		if missing<shortage or (missing==shortage and (away<distance or (away==distance and unit.id<best))):
			shortage=missing
			distance=away
			best=unit.id
	return best

# Use the real destinations and threats. A single move can free several
# routes, leave another without an escort or force an alternate marketplace.
func projection(m: RefCounted,legs: Array,order: Dictionary,active: int) -> Dictionary:
	if not order.has("goal") or order.enemy>=0 or not m.own(): return {}
	var arriving: bool=order.future.is_empty()
	if arriving and order.assault: return {}
	var unit: Dictionary=m.movers()
	if unit.get("wagon",false): return {}
	var shift:={"start":unit.p,"goal":order.goal,"count":m.number(unit),
		"leaves":unit.id if unit.id>0 and not m.partial() else -1,
		"field":not arriving or not (order.enter or order.back)}
	var projected: Array=[]
	var focus: Dictionary={}
	for leg: Dictionary in legs:
		var next:=quote(m,leg.id,shift)
		if leg.id==active: focus=next
		projected.append(next)
	if not focus: return {}
	var report:=tally(projected)
	report.guard=focus.guard
	report.shortage=maxi(0,focus.enemy-focus.guard)
	report.open=focus.amount>0
	return report

static func blank(id: int) -> Dictionary:
	return {"id":id,"hub":-1,"amount":0,"face":0,"why":"","blocked_by":-1,"where":Vector2.ZERO,
		"line":PackedVector2Array(),"cost":0,"guard":0,"enemy":0,"deliveries":0}

static func threat(m: RefCounted,leg: Dictionary,shift: Dictionary={}) -> void:
	# A hostile banner on a local track only threatens caravans using it.
	# Central customs closures (the original Shu crossing) still apply separately.
	for unit: Dictionary in m.forces.values():
		if not m.hostile(unit) and not unit.get("raider",false): continue
		var here:=nearest(unit.p,leg.line)
		if here.distance_to(unit.p)>RISK_RADIUS: continue
		var n: int=m.number(unit)
		var guards:=defenders(m,here,shift)
		if leg.enemy>0 and leg.enemy-leg.guard>=n-guards: continue
		leg.enemy=n
		leg.guard=guards
		leg.where=here
		if guards<n:
			leg.blocked_by=unit.id
			leg.why="Засада   ·   "+name_of(unit.source)

func quote(m: RefCounted,id: int,shift: Dictionary={}) -> Dictionary:
	var s: Dictionary=m.realm.lands.seats[id]
	var first:=blank(id)
	first.deliveries=s.deliveries
	first.face=price(s)
	first.where=m.realm.lands.gate(id)
	if m.realm.deserted(id):
		first.why="Рынок опустел"
		return first
	if not s.trade or s.war or s.occupied or s.attached:
		first.why="Нет договора"
		return first
	var choices:=hubs(m,first.where)
	if not choices:
		first.why="Нет рынка у пути"
		return first
	for hub: int in choices:
		var route:=corridor(m,id,hub)
		var leg:=blank(id)
		leg.deliveries=s.deliveries
		leg.face=price(s)
		leg.hub=hub
		leg.where=route.b
		leg.line=route.line
		leg.cost=route.cost
		if leg.line.is_empty():
			leg.why="Путь занят"
		elif hub==CITY:
			leg.why=m.freight.checkpoint(m,shift)
			match leg.why:
				"Мост перекрыт": leg.where=Vector2.ZERO
				"Перевал перекрыт": leg.where=m.freight.EAST_PASS
		if not leg.why: threat(m,leg,shift)
		if not leg.why:
			leg.amount=leg.face
			leg.deliveries+=1
			return leg
		if first.hub<0: first=leg
	return first

func manifest(m: RefCounted) -> Array:
	var legs: Array=[]
	for id: int in m.realm.lands.seats:
		if m.realm.lands.seats[id].trade: legs.append(quote(m,id))
	return legs
