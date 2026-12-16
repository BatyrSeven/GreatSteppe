extends SceneTree

var checks := 0
var failed := 0
const FILE := "user://test_steppe.json"

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("FAIL " + label)

func _initialize() -> void:
	for test: String in ["geography","actions","formations","trade","legacy","combat","diplomacy","economy","persistence","campaigns","sandbox","playthrough"]:
		check(call(test) == true, test + " finished")
	if "--negative" in OS.get_cmdline_user_args(): check(false, "deliberate failure")
	print("CHECKS ", checks, "  FAILED ",failed)
	quit(1 if failed else 0)

func geography() -> bool:
	var w := World.new()
	check(w.provinces.size()==40 and w.date()=="Весна 1465","start")
	var types := [0,0,0]
	for i in w.terrain.size():
		var d: Dictionary = w.terrain[i]
		types[int(d.type)] += 1
		var poly := PackedVector2Array()
		for pair: Array in d.points: poly.append(Vector2(pair[0],pair[1]))
		check(Geometry2D.is_point_in_polygon(Vector2(d.x,d.y),poly),"selectable %d" % i)
		check(Geometry2D.triangulate_polygon(poly).size()>0,"polygon %d" % i)
		for j: int in w.neighbors(i):
			check(w.neighbors(j).has(float(i)) and j!=i,"undirected")
	check(types==[28,6,6],"terrain counts")
	for i in 4: w.advance()
	check(w.date()=="Весна 1466","calendar")
	return true

func actions() -> bool:
	var w := World.new()
	var gold: int = w.countries[0].gold
	var people: int = w.provinces[26].people
	var income := w.income(26)
	check(w.act(0,"develop",26) and w.income(26)>income,"development")
	check(w.act(0,"recruit",26) and w.countries[0].gold<gold and w.provinces[26].people==people-100,"recruit")
	check(not w.act(0,"recruit",0),"no foreign levy")
	w.countries[0].gold = 0
	check(not w.act(0,"develop",26) and not w.act(0,"recruit",26),"no spending")
	check(not w.act(0,"move",1,0) and not w.act(0,"move",1,25),"illegal moves")
	check(w.act(0,"move",1,27) and w.act(0,"move",1,19),"two immediate steps")
	check(w.army(1).at == 19 and w.army(1).left==0 and not w.act(0,"move",1,26),"third step blocked")
	return true

func combat() -> bool:
	var w := World.new()
	w.spawn(10,25,300)
	check(w.act(0,"war",10) and w.act(0,"move",1,25),"declare")
	check(w.strength(0)==665 and w.strength(10)==0,"casualties")
	check(w.provinces[25].control==0 and w.provinces[25].owner==10,"control")
	check(w.totals(10).income==0 and w.lands(0).size()==6,"no double tax")
	check(w.act(0,"white",10) and w.provinces[25].control==10 and w.army(1).at!=25,"white peace")
	check(not w.act(0,"war",10),"truce")
	w.turn+=4
	w.act(0,"war",10)
	w.provinces[25].control=0
	check(w.act(0,"annex",10) and not w.countries[10].alive,"annex")
	w.act(0,"war",3)
	w.spawn(0,18,250)
	w.provinces[18].control=0
	check(not w.act(0,"annex",3) and w.act(0,"cede",3) and w.provinces[18].owner==0,"partial cession")
	w.act(0,"war",4)
	for i in w.lands(0): w.provinces[i].control=4
	check(w.act(4,"annex",0) and w.over and not w.act(0,"recruit",26),"defeat")
	w = World.new()
	w.spawn(8,21,700)
	w.act(0,"war",8)
	w.army(1).at=20
	w.act(0,"move",1,21)
	check(w.strength(0)==0 and w.strength(8)>0,"mountain defense")
	return true

func diplomacy() -> bool:
	var w := World.new()
	check(w.act(0,"gift",10) and not w.act(0,"gift",10),"gifts")
	w.countries[0].authority=95
	check(w.act(0,"join",10) and w.provinces[25].owner==0,"voluntary")
	check(w.act(0,"gift",4) and w.act(0,"ally",4),"alliance")
	check(w.access(0,35),"allied passage")
	w.act(3,"war",0)
	check(w.war(4,3),"defensive war")
	return true

func economy() -> bool:
	var w := World.new()
	for i in w.lands(0): w.provinces[i].herd=0
	w.countries[0].gold=0
	w.spawn(0,26,8000)
	w.economy(0)
	check(w.countries[0].crisis and w.countries[0].authority<60 and w.strength(0)<8800,"shortage")
	w.countries[0].authority=0
	for t in 20:
		w.turn=t*4+3
		w.secession(0)
		if w.countries.size()>12: break
	w.secession(0)
	check(w.countries.size()==13 and w.lands(0).size()==5,"one annual secession")
	return true

func persistence() -> bool:
	var w := World.new(459)
	for i in 4: w.advance()
	w.act(0,"move",1,27)
	check(w.save(FILE) and w.save(FILE),"save and replace")
	var restored := World.read(FILE)
	check(restored != null,"read")
	if restored == null: return false
	for i in 10:
		check(JSON.stringify(w.snapshot())==JSON.stringify(restored.snapshot()),"determinism %d"%i)
		w.advance()
		restored.advance()
	var file := FileAccess.open(FILE,FileAccess.WRITE)
	file.store_string('{"schema":1}')
	file.close()
	check(World.read(FILE)==null,"bad save")
	DirAccess.remove_absolute(FILE)
	return true

func campaigns() -> bool:
	for seed_value in [1465, 462, 18, 97, 407]:
		var w := World.new(seed_value)
		for i in 60:
			if w.over: break
			w.advance()
			for c in w.countries:
				check(c.gold>=0 and c.authority>=0 and c.authority<=100,"treasury")
			for p in w.provinces:
				check(p.people>=0 and p.herd>=0 and w.countries[p.owner].alive and (p.owner==p.control or w.war(p.owner,p.control)),"province")
			for u in w.armies: check(u.size>0 and u.left==World.speed(u) and u.foot>=0 and u.foot<=u.size and w.countries[u.owner].alive,"army")
		print("Seed ",seed_value," seasons ",w.turn," player lands ",w.lands(0).size()," countries ",w.countries.filter(func(c):return c.alive).size()," armies ",w.armies.size())
		check(w.turn >= 20 or w.over,"campaign")
	return true

func sandbox() -> bool:
	var w := World.new()
	for i in w.provinces.size(): w.transfer(i,0)
	for a in range(1,w.countries.size()): w.remove_country(a)
	for t in 25: w.advance()
	check(not w.over and w.turn==25 and w.lands(0).size()==40,"no forced victory")
	w.provinces[0].level=10
	check(not w.act(0,"develop",0),"maximum development")
	w.provinces[0].people=199
	check(not w.act(0,"recruit",0),"population reserve")
	return true

func playthrough() -> bool:
	var w := World.new(1465)
	check(w.act(0,"develop",26) and w.act(0,"recruit",26),"opening")
	check(w.act(0,"gift",4) and w.act(0,"ally",4),"defensive partner")
	check(w.act(0,"war",10) and w.act(0,"move",1,25),"opening move")
	w.advance()
	check(w.act(0,"annex",10) and w.lands(0).size()==7,"first treaty")
	var saw_ai_war:=false
	for season in 23:
		for a in range(1,w.countries.size()):
			if not w.countries[a].alive: continue
			if w.war(0,a):
				w.act(0,"white",a)
			for b in range(1,a):
				if w.war(a,b): saw_ai_war=true
		var free:=w.lands(0,true)
		if not free.is_empty() and w.countries[0].gold>=80: w.act(0,"recruit",free[season%free.size()])
		w.advance()
		for p in w.provinces: check(p.people>=0 and p.herd>=0,"player economy")
	print("PLAYER ",w.date()," provinces ",w.lands(0).size()," seasons ",w.turn," troops ",w.strength(0))
	check(w.turn==24 and not w.over and saw_ai_war,"24 active seasons with autonomous neighbors")
	return true

func formations() -> bool:
	var w := World.new()
	check(w.act(0,"foot",26) and w.act(0,"merge",26),"mixed formation")
	var u:=w.army(1)
	check(u.size==1000 and u.foot==200 and u.left==1 and w.formations(0,26).size()==1,"mixed speed")
	check(w.act(0,"move",1,19) and u.at==19 and not w.act(0,"move",1,26),"instant march")
	check(w.act(0,"split",1) and w.formations(0,19).size()==2 and u.foot==0,"separate branches")
	check(not w.act(0,"move",1,26) and not w.act(0,"move",w.armies[-1].id,26),"no movement reset")
	w.act(0,"recruit",19)
	check(w.act(0,"merge",19) and u.left==0 and u.size==1100,"fresh recruits cannot refresh")
	w.advance()
	check(u.left==1 and w.act(0,"split",1),"refresh after season")
	check(w.act(0,"move",1,26) and w.act(0,"recruit",26),"return")
	check(w.act(0,"merge",26) and u.left==0,"merge exhausted")
	var b := World.new()
	b.spawn(10,25,300)
	var enemy: int=b.armies[-1].id
	b.act(0,"war",10)
	b.act(0,"move",1,25)
	check(not b.act(10,"move",enemy,26) and b.army(enemy).is_empty(),"no swapping through battle")
	return true

func trade() -> bool:
	var w := World.new()
	for link in World.SILK:
		check(w.neighbors(link[0]).has(float(link[1])),"caravan adjacency "+str(link))
	var s:=w.totals(0)
	check(s.income==s.taxes+s.trade and s.trade>0 and s.gold==s.income-s.upkeep,"balance")
	check(not w.act(0,"trade",1) and w.act(0,"trade",4),"trade treaty")
	var n:=w.totals(0)
	check(n.deals==3 and n.silk>s.silk and w.trading(4,0),"bilateral tolls")
	check(w.act(0,"cancel_trade",4) and w.totals(0).gold==s.gold,"cancel trade")
	w.act(0,"trade",4)
	w.act(0,"war",4)
	check(not w.relation(0,4).trade and w.totals(0).trade<s.trade,"war cuts route")
	w.provinces[34].control=4
	check(w.route_info(34).tolls==0 and not w.link_open(34,26),"occupied hub")
	return true

func legacy() -> bool:
	var old:=World.new().snapshot().duplicate(true)
	old.schema=1
	for u in old.armies:
		u.erase("left")
		u.erase("foot")
		u.to=27 if u.id==1 else -1
	for r: Dictionary in old.pairs.values(): r.erase("trade")
	var f:=FileAccess.open(FILE,FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	var w:=World.read(FILE)
	check(w!=null and w.army(1).at==26 and w.army(1).left==2 and w.army(1).foot==0,"legacy")
	DirAccess.remove_absolute(FILE)
	return true
