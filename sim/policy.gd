class_name Policy
extends RefCounted

const WEIGHTS := [[70,10,10,10],[10,60,20,10],[10,20,60,10],[10,20,10,60]]

static func plan(w: World, a: int) -> void:
	var home := w.lands(a,true)
	var c := w.countries[a]
	var weights: Array = WEIGHTS[c.kind]
	var threats: Array[int] = []
	var borders: Array[int] = []
	for b in w.countries.size():
		if a == b or not w.countries[b].alive: continue
		if w.war(a,b): threats.append(b)
		elif w.bordering(a,b): borders.append(b)
	var budget := w.totals(a)
	var levy: bool = not home.is_empty() and budget.gold >= 3 and budget.herd > budget.food * 3
	var roll := w.rng.randi_range(0,99)
	# At most one investment, one diplomatic initiative and movement within each formation's remaining budget.
	if not home.is_empty() and not c.crisis:
		var i := home[w.rng.randi_range(0,home.size()-1)]
		if levy and (not threats.is_empty() or budget.troops == 0 or roll < weights[3] or (c.kind == 0 and roll < 42)):
			w.act(a,"foot" if w.rng.randi_range(1,100) <= 30+weights[3] else "recruit",i)
		elif c.gold >= w.price(i)+30 and (roll < 45+weights[1] or budget.stock < 0):
			w.act(a,"develop",i)
	if not borders.is_empty() and threats.is_empty() and not c.crisis:
		var target := borders[w.rng.randi_range(0,borders.size()-1)]
		var r := w.relation(a,target)
		var desire: int = weights[0] if target != 0 else weights[0] / 2
		var ready := w.turn >= (8 if target == 0 else 2)
		if w.rng.randi_range(1,100) <= desire and ready and not c.tribe and not r.ally and not r.trade and r.score < 25 and w.strength(a) >= maxi(200,w.strength(target)):
			if w.act(a,"war",target): threats.append(target)
		elif w.rng.randi_range(1,100) <= weights[2]+10:
			if not w.act(a,"join",target):
				if not r.trade and r.score>=10 and (c.kind==1 or r.score<40 or r.ally):
					offer(w,a,target,"trade")
				elif not r.ally and r.score >= 40:
					offer(w,a,target,"ally")
				elif c.gold > 40 and r.score<45:
					w.act(a,"gift",target)
	var counts := {}
	for u in w.armies:
		if u.owner==a: counts[u.at]=counts.get(u.at,0)+1
	for i: int in counts:
		if counts[i]>1: w.act(a,"merge",i)
	if threats.is_empty(): return
	for unit in w.armies.duplicate():
		if unit.owner != a: continue
		for step in unit.left:
			if unit.size<=0: break
			var destination := route(w,a,unit.at)
			if destination<0 or not w.act(a,"move",unit.id,destination): break

# Breadth-first search over legal borders, reclaim home provinces first.
static func route(w: World,a: int,start: int) -> int:
	var queue: Array[int] = [start]
	var first := {start:-1}
	var best := -1
	while not queue.is_empty():
		var at: int = queue.pop_front()
		for j: int in w.neighbors(at):
			if first.has(j) or not w.access(a,j): continue
			first[j] = j if at == start else first[at]
			var p := w.provinces[j]
			if w.war(a,p.control):
				if p.owner == a: return first[j]
				if best < 0: best = first[j]
			else:
				queue.append(j)
	return best

static func offer(w: World, a: int, b: int, what: String) -> void:
	if w.reason(a,what,b) != "": return
	if b != 0:
		w.act(a,what,b)
		return
	var r := w.relation(a,b)
	if r.offer == "" and w.turn-r.asked >= 4:
		r.offer = what
		r.asked = w.turn
		w.steps.append({"what":what,"at":-1,"other":b})
		w.note("%s предлагает %s. Ответьте в дипломатии." % [w.countries[a].name,{"ally":"союз","white":"белый мир","trade":"торговый договор"}[what]],"dip",true)

static func treaties(w: World, a: int) -> void:
	for b in w.countries.size():
		if not w.war(a,b): continue
		var age: int = w.turn - w.relation(a,b).war
		if age >= 1 and w.act(a,"annex",b): return
		if age >= 3 and w.act(a,"cede",b): return
		if age >= 5 and w.taken(a,b) == 0 and (age >= 10 or w.strength(a) < w.strength(b)):
			offer(w,a,b,"white")
			return
