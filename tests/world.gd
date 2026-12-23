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
	check_terrain(field)
	m.start(field.navigation,field.trail)
	var scenarios: Array[Callable]=[links,distances,expeditions,reselection]
	for scenario in scenarios:
		m.reset()
		expect(scenario.call()==true,"Incomplete "+scenario.get_method())
	print("World: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

func check_terrain(field: Surface) -> void:
	var pages:=Surface.Pages.new()
	var task:=Thread.new()
	if task.start(pages.read)!=OK:
		expect(false,"Could not launch terrain reader")
		return
	var direct:=Surface.trade_route()
	expect(task.wait_to_finish()==true,"Independent terrain read")
	expect(pages.elevation==field.height.to_byte_array() and pages.navigation==field.navigation,"Unchanged height and navigation")
	expect(pages.biomes==field.biomes and pages.routes==field.routes,"Unchanged settlements and roads")
	expect(direct.point_count>1 and direct.get_baked_points()==field.trail.get_baked_points(),"Same caravan route without loading textures")
	var bad:=Surface.Pages.new()
	expect(not bad.read(Surface.MARKS),"Require a terrain header")
	expect(not bad.read(Surface.DATA,Surface.DATA),"Require the matching road atlas")
	var f:=FileAccess.open(Surface.DATA,FileAccess.READ)
	f.seek(f.get_length()-7)
	expect(Surface.Pages.block(f).is_empty() and Surface.Pages.points(f).is_empty(),"Truncated records must stop before decoding")
	f.seek(12)
	expect(Surface.Pages.block(f,32).is_empty(),"Wrong declared page size")
	var other:=Surface.new()
	other.prepared=bad
	bad.navigation=PackedByteArray()
	expect(not other.load_fields() and not other.prepared,"Discard invalid prepared input")

const World=Routes.World

func links() -> bool:
	var nav:=m.nav
	expect(nav.accelerated and World.info.size()==21 and World.crossings.size()==6,"All terrain, site and guide data loaded")
	expect(nav.reason(Vector2(185,0)).is_empty() and nav.reason(Vector2(336,0))!="" and nav.reason(Vector2(25,221))!="","New limits")
	for site: int in World.info:
		var p:=World.approach(site)
		expect(nav.reason(p)=="","Gate %d at %s"%[site,p])
		if site in World.KIN: expect(nav.reason(World.approach(site,true))=="","Summer gate %d"%site)
		else: expect(nav.reason(World.point(site))=="Занято поселением","Building stops patrol %d"%site)
	for span: Dictionary in World.crossings:
		var fee: float=span.a.distance_to(span.b)*(1. if span.ford else .75)+(8. if span.ford else 0.)
		for bank in [span.a,span.b]:
			var dest: Vector2=span.b if bank==span.a else span.a
			nav.spread(bank,fee-.25,false,false,true)
			var wait:=nav.plan(dest)
			expect(not wait.has("error") and wait.goal==bank and wait.cost==0. and wait.future.size()==2,"Bank wait "+span.title)
			nav.spread(bank,fee*1.25,true,false,true)
			var cross:=nav.plan(dest)
			expect(not cross.has("error") and cross.goal==dest and is_equal_approx(cross.cost,fee*1.25) and cross.crossing.contains("Брод")==span.ford,"Winter crossing "+span.title)
	return true

# Compare against a second search whose terrain is refreshed every time.
# This checks every retained price and predecessor, including beyond the tint.
func same_map(nav: Routes,fresh: Routes,p: Vector2,points: float,winter: bool,why: String) -> void:
	nav.spread(p,points,winter)
	fresh.access(nav.allowed)
	fresh.spread(p,points,winter)
	expect(nav.price==fresh.price and nav.parent==fresh.parent and nav.reachable==fresh.reachable,why+" field")
	expect(nav.bins==fresh.bins and nav.next_bin==fresh.next_bin and nav.exit_cell==-1 and not nav.point_query,why+" frontier")
	expect(nav.plan(Vector2(-5,0))==fresh.plan(Vector2(-5,0)),why+" approach")

func reselection() -> bool:
	var nav:=m.nav
	var fresh:=m.transit
	var p: Vector2=m.forces[1].p
	var nearby:=p+Vector2(.085,-.111)
	same_map(nav,fresh,p,100.,false,"Initial")
	same_map(nav,fresh,p,100.,false,"Reselect")
	same_map(nav,fresh,p,60.,false,"Mixed party")
	same_map(nav,fresh,p,60.,true,"Winter")
	same_map(nav,fresh,nearby,60.,true,"Same cell different origin")
	same_map(nav,fresh,nearby,60.,false,"Thaw")
	same_map(nav,fresh,p,20.,false,"Short budget")
	var frontier:=nav.next_bin
	nav.expand_to(Routes.cell(Vector2(-51.,-3.)))
	expect(nav.next_bin>frontier,"Preview extended the frontier")
	same_map(nav,fresh,p,20.,false,"After a long preview")
	nav.spread(p,20.,false,false,true)
	same_map(nav,fresh,p,20.,false,"After a point search")
	nav.access(true)
	nav.escape(Homes.GATE,100.,false)
	same_map(nav,fresh,Homes.GATE,100.,false,"After escaping")
	same_map(nav,fresh,p,100.,false,"Passage granted")
	expect(nav.reachable[Routes.cell(Homes.GATE)]==255,"Gate reachable")
	nav.access(false)
	same_map(nav,fresh,p,100.,false,"Passage expired")
	expect(nav.reachable[Routes.cell(Homes.GATE)]==0,"Gate closed again")
	var old:=Routes.cell(Homes.START)
	expect(nav.reachable[old]==0,"Camp occupied")
	expect(m.pack(),"Pack the original camp")
	same_map(nav,fresh,p,100.,false,"Folded")
	expect(nav.reachable[old]==255,"Camp cleared")
	return true

func distances() -> bool:
	var nav:=m.nav
	var slow:=m.transit
	var rng:=RandomNumberGenerator.new()
	rng.seed=1465
	var samples: Array[int]=[]
	var fallback: Array[int]=[]
	for open in [false,true]:
		nav.access(open)
		slow.access(open)
		var start: Vector2=m.forces[1].p
		var before:=Time.get_ticks_usec()
		slow.spread(start,1800.,false)
		fallback.append(Time.get_ticks_usec()-before)
		var picks: Array=[]
		for id: int in World.info: picks.append(World.approach(id))
		while picks.size()<100:
			var p:=Vector2(rng.randi_range(-320,320),rng.randi_range(-210,210))
			if is_finite(slow.price[Routes.cell(p)]) and start.distance_to(p)>105.: picks.append(p)
		for p: Vector2 in picks:
			var cell:=Routes.cell(p)
			before=Time.get_ticks_usec()
			nav.spread(start,100.,false,false,true)
			var order:=nav.plan(p)
			samples.append(Time.get_ticks_usec()-before)
			expect(not order.has("error"),"Remote order %s"%p)
			if order.has("error"): continue
			var exact:=slow.price[cell]
			var used:=nav.guide.price[cell]
			expect(absf(used-exact)<.0001,"Guide cost mismatch at %s under passage %s, %.5f / %.5f"%[p,open,used,exact])
			expect(order.cost<=100.0001 and order.full_cost<=exact+.001,"Route smoothing and split respect costs")
	samples.sort()
	print("Route profile ",JSON.stringify({"unit":"us","samples":samples.size(),"median":samples[100],"p95":samples[189],"max":samples.back(),"unrestricted_scan":fallback}))
	return true

func journey(start: Vector2,end: Vector2,budget: float,season: int) -> int:
	var pos:=start
	for turn in range(1,32):
		var winter:=(season+turn-1)%4==3
		m.nav.spread(pos,budget,winter,false,true)
		var route:=m.nav.plan(end)
		if route.has("error") or pos==route.goal: return -1
		if route.cost>budget+.0001 or m.nav.reason(route.goal)!="": return -1
		var cost:=0.
		for i in range(1,route.path.size()):
			var a: Vector2=route.path[i-1]
			var b: Vector2=route.path[i]
			var ia:=Routes.cell(a)
			var ib:=Routes.cell(b)
			cost+=m.nav.crossing_cost(ia,ib) if m.nav.links.get(ia,-1)==ib else m.nav.line_cost(a,b)
		if absf(cost*(1.25 if winter else 1.)-route.cost)>.001: return -1
		pos=route.goal
		if pos==end: return turn
	return -1

func expeditions() -> bool:
	var nav:=m.nav
	nav.access(false)
	var origin: Vector2=m.forces[1].p
	for id: int in World.CAPITALS+World.KIN:
		var gate:=World.approach(id)
		var lengths: Array=[]
		for budget in [100.,60.,40.]:
			var go:=journey(origin,gate,budget,0)
			var back:=journey(gate,origin,budget,go)
			expect(go>0 and back>0,"Round trip %d at %d stuck, %d / %d"%[id,budget,go,back])
			lengths.append([go,back])
		print(World.info[id].title," seasons (horse, foot, carts) ",lengths)
		expect(lengths[0][0]<=lengths[1][0] and lengths[1][0]<=lengths[2][0],"Budget order at %d"%id)
		if id in World.KIN:
			var high:=World.approach(id,true)
			expect(journey(gate,high,40.,1)>0 and journey(high,gate,40.,2)>0,"Return to winter ground")
	return true
