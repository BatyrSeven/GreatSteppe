extends RefCounted
## Hidden routing mesh, continuous start and destination. The masks are baked
## with the rendered valley by tools/shu.py. A bank-to-bank link is indivisible.
const Guide=preload("res://valley/route_guide.gd")
const World=preload("res://valley/geography.gd")
const HALF:=336
const N:=2*HALF+1
const COUNT:=N*N
const WATER:=1
const SITE:=2
const FOREIGN:=16
const HIGH:=32
const BRIDGE:=[Vector2(-5,0),Vector2(5,0)]
const FORD:=[Vector2(-12,26),Vector2(4,26)]
const STEPS:=[1,-1,N,-N,N+1,N-1,1-N,-1-N]

var guide:=Guide.new()
var accelerated:=false
var point_query:=false
var itineraries: Array[Dictionary]=[]
var terrain: PackedByteArray
var fixed: PackedByteArray
var weights:=PackedByteArray()
var open_weights:=PackedByteArray()
var closed_weights:=PackedByteArray()
var occupied:=PackedInt32Array()
var parent:=PackedInt32Array()
var price:=PackedFloat64Array()
var reachable:=PackedByteArray()
var links: Dictionary={}
var fords: Dictionary={}
var source:=Vector2.ZERO
var allowed:=false
var limit:=0.
var bins: Array[Array]=[]
var next_bin:=0
var season_frontier:=-1
var season:=1.

func add_link(a: Vector2,b: Vector2,ford: bool) -> void:
	season_frontier=-1
	links[cell(a)]=cell(b)
	links[cell(b)]=cell(a)
	if ford:
		fords[cell(a)]=true
		fords[cell(b)]=true

func prepare(data: PackedByteArray) -> void:
	itineraries.clear()
	accelerated=Guide.load_tables(data,N)
	terrain=data.duplicate()
	for i in N:
		for idx: int in [i,COUNT-i-1,i*N,(i+1)*N-1]:
			terrain[idx]=0
	fixed=terrain.duplicate()
	add_link(BRIDGE[0],BRIDGE[1],false)
	add_link(FORD[0],FORD[1],true)
	for span: Dictionary in World.crossings: add_link(span.a,span.b,span.ford)
	price.resize(COUNT)
	parent.resize(COUNT)
	open_weights.resize(COUNT)
	closed_weights.resize(COUNT)
	occupied.clear()
	for i in COUNT:
		var raw:=fixed[i]
		var weight:=raw&15
		open_weights[i]=weight if weight>=3 else 0
		closed_weights[i]=open_weights[i] if not (raw&FOREIGN) else 0
	reachable.resize(COUNT)
	access(false)

static func cell(p: Vector2) -> int:
	var x:=roundi(p.x)+HALF
	var z:=roundi(p.y)+HALF
	if x<0 or x>=N or z<0 or z>=N: return 0
	return x+z*N

static func center(i: int) -> Vector2:
	@warning_ignore("integer_division")
	return Vector2(i%N-HALF,i/N-HALF)

func reserve_site(p: Vector2,size: Vector2) -> void:
	for z in range(ceili(p.y-size.y),floori(p.y+size.y)+1):
		for x in range(ceili(p.x-size.x),floori(p.x+size.x)+1):
			var i:=cell(Vector2(x,z))
			terrain[i]=(terrain[i]&0xf0)|SITE
			occupied.append(i)

func camp_at(p: Vector2,standing: bool,initial: bool,other:=Vector2.INF,home:=false) -> void:
	terrain=fixed.duplicate()
	occupied.clear()
	if standing:
		reserve_site(p,Vector2(8.05,5.117) if initial else Vector2(5.65,3.6))
	if other!=Vector2.INF:
		reserve_site(other,Vector2(5.41,3.84) if home else Vector2(4.1,3.))
	access(allowed)

func access(open: bool) -> void:
	season_frontier=-1
	allowed=open
	# Fixed terrain never moves. Only the two footprints change between seasons.
	weights=(open_weights if open else closed_weights).duplicate()
	for i in occupied: weights[i]=0

func reason(p: Vector2) -> String:
	var i:=cell(p)
	if i==0 or not World.inside(p): return "За пределами карты"
	match terrain[i]&15:
		0: return "Непроходимый склон"
		WATER: return "Река · выберите мост или брод"
		SITE: return "Занято поселением"
	if not allowed and terrain[i]&FOREIGN: return "Нужен проход через округ Аккалы"
	return ""

static func cost(road: float, plain: float, slope: float, pass_length: float, fords: int, winter: bool) -> float:
	return (.75*road+plain+1.5*slope+2.*pass_length+8.*fords)*(1.25 if winter else 1.)

func crossing_cost(a: int,b: int) -> float:
	var is_ford:=fords.has(a)
	var length:=center(a).distance_to(center(b))
	return cost(0. if is_ford else length,length if is_ford else 0.,0.,0.,int(is_ford),false)

var exit_cell:=-1

func escape(start: Vector2,points: float,winter: bool) -> Dictionary:
	spread(start,points,winter,true)
	if exit_cell<0: return {"error":"Нет выхода из округа"}
	return plan(center(exit_cell))

func spread(start: Vector2, points: float, winter: bool,escaping:=false,target_only:=false) -> void:
	# Reselecting the same force after closing a card can reuse a complete
	# seasonal search. Access or settlement changes reset the frontier.
	# Inspecting a distant destination may advance next_bin beyond it.
	var factor:=1.25 if winter else 1.
	if not escaping and not target_only and season_frontier==next_bin:
		if start==source and season==factor and limit==points/factor: return
	season_frontier=-1
	exit_cell=-1
	point_query=target_only
	source=start
	season=factor
	limit=points/season
	var root:=cell(start)
	bins.clear()
	next_bin=0
	parent.fill(-1)
	price.fill(INF)
	reachable.fill(0)
	if weights[root]==0: return
	price[root]=start.distance_to(center(root))*.25*weights[root]
	reachable[root]=255
	# Dijkstra buckets are narrower than the cheapest edge (0.75).
	# Bucket indices are quantized, movement costs are kept at full precision.
	bins.append([root])
	if not target_only:
		expand_to(-2 if escaping else -1)
		if not escaping: season_frontier=next_bin

# Retain the frontier. A distant order extends the same shortest-path search
# only as far as needed; inspecting a nearby point still costs just one season.
func expand_to(target: int) -> void:
	while next_bin<bins.size():
		if target==-2 and exit_cell>=0: break
		if target==-1 and next_bin>(limit+2.)*2.: break
		if target>=0 and price[target]*2.<next_bin: break
		var k:=next_bin
		next_bin+=1
		for i: int in bins[k]:
			if price[i]*2.<k: continue
			if target==-2 and not (terrain[i]&FOREIGN):
				if exit_cell<0 or price[i]<price[exit_cell]: exit_cell=i
				continue
			var effort:=price[i]
			if effort<=limit: reachable[i]=255
			var from_weight:=weights[i]
			# A road has the minimum weight of 3. Skip already cheaper paths
			# before testing the two neighbours of each diagonal.
			var threshold:=effort+.125*(from_weight+3)
			for offset: int in STEPS:
				var j:=i+offset
				var alt:=price[j]
				if alt<=threshold: continue
				var to_weight:=weights[j]
				if not to_weight: continue
				var diagonal:=absi(offset)!=1 and absi(offset)!=N
				var d:=effort+(.1767766952966369 if diagonal else .125)*(from_weight+to_weight)
				if d>=alt: continue
				if diagonal:
					var side:=offset-signi(offset)*N
					if weights[i+side]==0 or weights[j-side]==0: continue
				price[j]=d
				parent[j]=i
				var slot:=int(d*2.)
				while bins.size()<=slot: bins.append([])
				bins[slot].append(j)
			if links.has(i):
				var j: int=links[i]
				if not weights[j]: continue
				var d:=price[i]+crossing_cost(i,j)
				if d<price[j]:
					price[j]=d
					parent[j]=i
					while bins.size()<=int(d*2.): bins.append([])
					bins[int(d*2.)].append(j)

		bins[k].clear()

func crossing_target(bank_pair: Array) -> Vector2:
	var a: Vector2=bank_pair[0]
	var b: Vector2=bank_pair[1]
	if accelerated and source.distance_to(a)>45.:
		var near:=plan(a)
		var far:=plan(b)
		return b if near.get("full_cost",INF)<=far.get("full_cost",INF) else a
	expand_to(cell(a))
	expand_to(cell(b))
	return b if price[cell(a)]<=price[cell(b)] else a

# Exact intersection lengths of a line with the traversed squares. This is
# also used to remove redundant waypoints without cutting corners or costs.
func line_cost(a: Vector2,b: Vector2) -> float:
	var delta:=b-a
	var span:=delta.length()
	if span<.00001: return 0.
	var i:=cell(a)
	var end:=cell(b)
	var step_x:=signi(roundi(b.x)-roundi(a.x))
	var step_z:=signi(roundi(b.y)-roundi(a.y))
	var c:=center(i)
	var t_x: float=(c.x+.5*step_x-a.x)/delta.x if step_x else INF
	var t_z: float=(c.y+.5*step_z-a.y)/delta.y if step_z else INF
	var dx: float=absf(1./delta.x) if step_x else INF
	var dz: float=absf(1./delta.y) if step_z else INF
	var previous:=0.
	var sum:=0.
	while i!=end:
		var t:=minf(t_x,t_z)
		if not weights[i] or t>1.00002: return INF
		sum+=(t-previous)*weights[i]
		previous=t
		var take_x:=t_x<=t_z+.0000002
		var take_z:=t_z<=t_x+.0000002
		if take_x and take_z and (weights[i+step_x]==0 or weights[i+step_z*N]==0): return INF
		if take_x:
			i+=step_x
			t_x+=dx
			if i%N==end%N: t_x=INF
		if take_z:
			i+=step_z*N
			t_z+=dz
			if absi(i-end)<N and i-i%N==end-end%N: t_z=INF
	if not weights[i]: return INF
	return (sum+(1.-previous)*weights[i])*span*.25

# Seasonal households and their escorts revisit the same ground. Cache only
# completed point-to-point orders. Combat is checked afresh on each leg and
# the player's live reachability map never reads these snapshots.
func travel(a: Vector2,b: Vector2,points: float,winter: bool) -> Dictionary:
	season_frontier=-1
	season=1.25 if winter else 1.
	for i in itineraries.size():
		var q: Dictionary=itineraries[i]
		if q.a!=a or q.b!=b or q.limit!=points or q.winter!=winter or q.open!=allowed or q.blocks!=occupied: continue
		if i>0: itineraries.push_front(itineraries.pop_at(i))
		return q.order.duplicate(true)
	spread(a,points,winter,false,true)
	var result:=plan(b)
	if not result.has("error") and not result.future:
		itineraries.push_front({"a":a,"b":b,"limit":points,"winter":winter,"open":allowed,
			"blocks":occupied.duplicate(),"order":result.duplicate(true)})
		if itineraries.size()>96: itineraries.pop_back()
	return result

func plan(target: Vector2) -> Dictionary:
	var explanation:=reason(target)
	if not explanation.is_empty(): return {"error":explanation}
	var cursor:=cell(target)
	var root:=cell(source)
	var directed:=accelerated and price[root]!=INF and price[cursor]*2.>=next_bin and source.distance_squared_to(target)>(14.*14. if point_query else 45.*45.)
	if directed: guide.search(self,root,cursor,price[root])
	else: expand_to(cursor)
	var prices:=guide.price if directed else price
	var parents:=guide.parent if directed else parent
	if prices[cursor]==INF: return {"error":"Нет пути к этой точке"}
	var nodes: Array[int]=[]
	while cursor!=-1:
		nodes.append(cursor)
		cursor=parents[cursor]
	nodes.reverse()
	var raw:=PackedVector2Array([source])
	var costs:=PackedFloat64Array([0.])
	var portals: Dictionary={}
	var kind:=""
	for i in nodes:
		var p:=center(i)
		if raw[-1].is_equal_approx(p): continue
		if parents[i]>=0 and links.get(parents[i],-1)==i:
			kind="Брод  +8 ОД" if fords.has(i) else "Мост"
			portals[raw.size()-1]=kind
		raw.append(p)
		costs.append(prices[i])
	if not raw[-1].is_equal_approx(target):
		costs.append(costs[-1]+raw[-1].distance_to(target)*weights[cell(target)]*.25)
		raw.append(target)
	var path:=PackedVector2Array([source])
	var totals:=PackedFloat64Array([0.])
	var i:=0
	while i<raw.size()-1:
		var next:=i+1
		var cost_here:=costs[next]-costs[i]
		if not portals.has(i):
			var last:=next
			while last<raw.size()-1 and not portals.has(last): last+=1
			# Prefer long straight stretches. Always retain the cheaper road if
			# cutting across a slope would cost more than the graph route.
			for j in range(mini(last,i+32),i+1,-1):
				var direct:=line_cost(raw[i],raw[j])
				if direct<=costs[j]-costs[i]+.00002:
					next=j
					cost_here=direct
					break
		path.append(raw[next])
		totals.append(totals[-1]+cost_here*season)
		i=next
	var order:={"path":path,"totals":totals,"cost":totals[-1],"crossing":kind,"goal":target,
		"destination":target,"full_cost":totals[-1],"future":PackedVector2Array()}
	if totals[-1]>limit*season+.00001: trim_to_season(order)
	return order

func trim_to_season(order: Dictionary) -> void:
	var path: PackedVector2Array=order.path
	var totals: PackedFloat64Array=order.totals
	var budget:=limit*season
	var i:=1
	while i<totals.size() and totals[i]<=budget: i+=1
	var a:=path[i-1]
	var b:=path[i]
	var stop:=a
	var spent:=totals[i-1]
	# The army waits on the bank when it cannot pay the entire crossing.
	if links.get(cell(a),-1)!=cell(b) and budget-spent>.0001:
		var lo:=0.
		var hi:=1.
		for step in 25:
			var mid:=(lo+hi)*.5
			var p:=a.lerp(b,mid)
			var cost_here:=totals[i-1]+line_cost(a,p)*season
			if cost_here>budget: hi=mid
			else:
				lo=mid
				stop=p
				spent=cost_here
	order.path=path.slice(0,i)
	order.totals=totals.slice(0,i)
	if stop!=a:
		order.path.append(stop)
		order.totals.append(spent)
	order.goal=stop
	order.cost=spent
	order.future=path.slice(i)
	order.future.insert(0,stop)
