extends SceneTree
## CPU cost of a fresh movement allowance, excluding the input loop and the GPU.
## Timed calls always start a new search. Hashes include the retained frontier.
const March=preload("res://valley/march.gd")
const Routes=March.Routes
var m:=March.new()

func _initialize() -> void:
	var field:=March.Surface.new()
	if not field.load_fields():
		quit(1)
		return
	m.start(field.navigation,field.trail)
	var start: Vector2=m.forces[1].p
	var probes: Array=[
		["home",start,100.,false,false],["treaty",start,100.,false,true],
		["overwinter",start,100.,true,true],["low",start,19.,false,false],
		["foot",start,60.,false,true],["market",m.Homes.GATE,100.,false,true],
		["taraz",Routes.World.approach(12),100.,false,true],
		["eastern",Routes.World.approach(24),100.,false,true],
		["clan",Routes.World.approach(29),100.,false,true]]
	var samples: Dictionary={}
	var traces: Dictionary={}
	var repeat_us: Dictionary={}
	for run in range(-1,13):
		for item: Array in probes:
			var id: String=item[0]
			m.nav.access(item[4])
			var before:=Time.get_ticks_usec()
			m.nav.spread(item[1],item[2],item[3])
			var duration:=Time.get_ticks_usec()-before
			if run==-1:
				traces[id]=fingerprint(m.nav)
				samples[id]=[]
				repeat_us[id]=[]
				continue
			samples[id].append(duration)
			var again:=Time.get_ticks_usec()
			m.nav.spread(item[1],item[2],item[3])
			repeat_us[id].append(Time.get_ticks_usec()-again)
			if run==12:
				if traces[id]!=fingerprint(m.nav) or m.nav.reachable.count(255)<50:
					push_error("Empty or unstable field "+id)
					quit(1)
					return
	var summary: Array=[]
	for id: String in samples:
		var times: Array=samples[id]
		times.sort()
		repeat_us[id].sort()
		summary.append({"scenario":id,"min":times[0],"median":times[6],"p90":times[11],"max":times[-1],"repeat_median":repeat_us[id][6],"field":traces[id]})
	print("Selection ",JSON.stringify({"samples_per_case":13,"unit":"us","results":summary}))
	quit()

func fingerprint(nav: Routes) -> Array:
	return [nav.reachable.count(255),hash(nav.reachable),hash(nav.parent),hash(nav.price),hash(nav.bins),nav.next_bin]
