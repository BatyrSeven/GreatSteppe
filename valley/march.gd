extends RefCounted
## V3.3.1 valley exercise.
const Homes=preload("res://valley/households.gd")
var realm:=Homes.new()
var station:=-1
const Routes=preload("res://valley/routes.gd")
const RALLY:=Vector2(-15,6)
const CONTACT:=3.
const SEASONS:=["Весна","Лето","Осень","Зима"]
var nav:=Routes.new()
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

func start(data: PackedByteArray) -> void:
	nav.prepare(data)
	reset()

func reset() -> void:
	realm=Homes.new()
	rolls.serial=0
	guard_share=1.
	serial=0
	season=0
	war=false
	passage=false
	forces.clear()
	meetings.clear()
	spawn(Vector2(-11,10),200,0)
	reserve=rolls.muster(600,0)
	spawn(Vector2(13,-7),0,200,true)
	realm.garrison=rolls.muster(0,200)
	realm.kin=rolls.muster(300,0)
	footprint()
	logbook.clear()
	note("Две сотни в поле. Ещё шесть охраняют ставку.")
	nav.access(false)
	choose(-1)

func spawn(p: Vector2, horse: int, foot: int, foreign:=false, share:=1.) -> int:
	return deploy(p,rolls.muster(horse,foot),foreign,share)

func deploy(p: Vector2,rows: Array,foreign: bool,share: float) -> int:
	serial+=1
	var unit:={"id":serial,"p":p,"foreign":foreign,"share":share,"plan":{},"source":Homes.CITY if foreign else Homes.CAMP}
	Squads.assign_rows(unit,rows)
	forces[serial]=unit
	return serial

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
	if (not own() and not realm.controls(station)) or not meetings.is_empty(): return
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
	if own():
		var unit:=movers()
		nav.spread(unit.p,left(unit),season%4==3)
		if not unit.plan.is_empty() and not partial():
			var plan: Dictionary=unit.plan
			var dest: Vector2=forces[plan.join].p if forces.has(plan.join) else plan.p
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

func date() -> String:
	return "%s %d"%[SEASONS[season%4],1465+floori(season/4.)]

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
	return in_field()+(guard if not realm.captive else 0)+(Squads.amount(realm.garrison) if realm.owned else 0)

func own() -> bool:
	return not realm.defeated and (dispatching() or (selected in forces and not forces[selected].foreign))

func choose(which: int) -> void:
	selected=which if which in forces else -1
	station=Homes.CAMP if selected==0 else -1
	marked.clear()
	measure()

func treaty(declare: bool) -> void:
	if war or realm.owned or realm.defeated: return
	war=declare
	passage=not war
	nav.access(true)
	note("Объявлена война владениям Аккалы." if war else "Получено право прохода через владения Аккалы.")
	measure()

func end_season() -> Array:
	if not meetings.is_empty() or realm.defeated: return []
	# Give the player the entire next season to redirect an army. Consume
	# that season's remaining budget before restoring points for the new one.
	var focus:=selected
	var motions: Array=[]
	for id: int in forces.keys():
		if not forces.has(id) or meetings.has(id) or meetings.values().has(id): continue
		var plan: Dictionary=forces[id].plan
		if plan.is_empty() or plan.due>season: continue
		choose(id)
		# If the target is itself approaching another banner, rendezvous at
		# its destination. Arrival redirects all remaining joins to the survivor.
		var target: int=plan.join
		while meetings.has(target): target=meetings[target]
		var order:=commit(plan.p,target,plan.back,plan.get("site",-1),plan.get("supply",-1))
		if realm.defeated: return [order]
		if order.has("error"):
			forces[id].plan={}
			note("Переход отменён. "+order.error)
		else:
			motions.append(order)
			if focus==id and not forces.has(id): focus=selected
	var result:=message
	season+=1
	for unit: Dictionary in forces.values(): unit.share=1.
	guard_share=1.
	realm.city_share=1.
	note("Новый сезон. Движение стоит на 25 % дороже." if season%4==3 else "Новый сезон. Очки движения восстановлены.")
	if not motions.is_empty(): message=result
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
	meetings.erase(id)
	forces.erase(target)
	# Other armies converging on this banner must find the surviving unit.
	for key: int in meetings:
		if meetings[key]==target: meetings[key]=id
	for u: Dictionary in forces.values():
		if u.plan.get("join",-1)==target: u.plan.join=id
	note("Войска соединились. В строю %d."%number(unit))
	choose(id if selected==target else selected)
	return true

func cancel_plan() -> void:
	if selected<0 or not own() or forces[selected].plan.is_empty(): return
	forces[selected].plan={}
	note("Дальнейший переход отменён.")
	generation+=1

func stationed(site: int) -> Array:
	match site:
		Homes.CAMP: return reserve
		Homes.CITY: return realm.garrison
		Homes.TRIBE: return realm.kin
	return []

func dispatching() -> bool:
	return station>=0 and not marked.is_empty() and realm.controls(station)

func station_force() -> Dictionary:
	var city:=station==Homes.CITY
	var u:={"id":-1,"foreign":false,"p":Homes.GATE if city else (realm.camp if realm.packed else realm.rally),
		"source":station,"share":realm.city_share if city else guard_share,"plan":{}}
	Squads.assign_rows(u,Squads.chosen(stationed(station),marked,true))
	return u

func dispatch() -> void:
	var u:=station_force()
	var rest:=Squads.chosen(stationed(station),marked,false)
	if station==Homes.CAMP:
		reserve=rest
		if realm.packed: Squads.assign_rows(forces[0],reserve)
	else: realm.garrison=rest
	selected=deploy(u.p,u.rows,false,u.share)
	forces[selected].source=station
	marked.clear()
	station=-1

func purchase(site: int,action: int) -> bool:
	var why:=realm.unavailable(site,action,season)
	if why or not meetings.is_empty():
		message=why
		return false
	var price:=realm.cost(action)
	realm.gold-=price
	if site==Homes.CAMP: realm.lock_turn=season
	var hiring:=action in [Homes.HORSE,Homes.FOOT]
	if hiring:
		var count: int=Homes.RECRUITS[action]
		realm.recruitment_cost+=price
		if site==Homes.CAMP and action==Homes.FOOT: realm.infantry_season=season
		realm.population[site]-=count
		var rows:=rolls.muster(count,0) if action==Homes.HORSE else rolls.muster(0,count)
		for row: Dictionary in rows: row.ready=season+1
		stationed(site).append_array(rows)
	else:
		realm.construction_cost+=price
		if action==Homes.UPGRADE: realm.level+=1
		else: realm.buildings[action]=season+1
	note("%s   ·   −%d золота%s"%[Homes.ACTIONS[action],price,"   ·   в строю со следующего сезона" if hiring else ""])
	measure()
	return true

func footprint() -> void:
	nav.camp_at(realm.camp,not realm.packed,realm.camp.distance_to(Homes.START)<.01)

func pack() -> bool:
	if realm.packed or realm.captive or not meetings.is_empty(): return false
	if realm.lock_turn==season:
		message="Свернуть ставку можно со следующего сезона."
		return false
	realm.packed=true
	footprint()
	var wagon:={"id":0,"foreign":false,"share":minf(1.,guard_share),"p":realm.camp,
		"source":Homes.CAMP,"plan":{},"wagon":true}
	Squads.assign_rows(wagon,reserve)
	forces[0]=wagon
	choose(0)
	note("Орда в пути. Для новой стоянки оставьте 10 ОД.")
	return true

func pitch_reason() -> String:
	if not realm.packed: return "Орда на стоянке"
	return realm.pitch_error(realm.camp,left(forces[0]),nav,forces)

func pitch() -> bool:
	var why:=pitch_reason()
	if why or not meetings.is_empty():
		message=why
		return false
	realm.pitch(forces[0].p,season)
	guard_share=0.
	forces.erase(0)
	footprint()
	choose(-1)
	note("Орда разбила лагерь   ·   "+Homes.NAMES[realm.pasture(realm.camp)])
	return true

func peace(transfer: bool) -> bool:
	if realm.defeated or not war or (transfer and not realm.occupied) or not meetings.is_empty(): return false
	war=false
	realm.owned=transfer
	realm.occupied=false
	if transfer:
		forces.erase(2)
		realm.garrison.clear()
		note("По мирному договору Аккала и обе деревни вошли в ханство.")
	else:
		note("Белый мир. Аккала сохранила округ. Проход открыт.")
	passage=not transfer
	nav.access(true)
	for u: Dictionary in forces.values():
		if u.plan.get("assault",false) or u.plan.get("join",-1)==2: u.plan={}
	choose(selected)
	return true

func report_battle(won: bool,event: String) -> void:
	var delta:=realm.battle_authority(won)
	note(event)
	if delta:
		logbook[-1]+=" Авторитет %+d."%delta

func assault(u: Dictionary) -> void:
	var defended:=Squads.amount(realm.garrison)
	var result:=outcome(number(u),defended,false,true)
	u.share=0.
	if result.won:
		Squads.casualties(u,result.ours)
		realm.garrison.clear()
		realm.occupied=true
		report_battle(true,"Аккала занята. Потери %d. Для передачи округа откройте F2."%result.ours)
		choose(u.id)
	else:
		var defenders: Dictionary={}
		Squads.assign_rows(defenders,realm.garrison)
		Squads.casualties(defenders,result.theirs)
		realm.garrison=defenders.rows
		forces.erase(u.id)
		report_battle(false,"Штурм отбит. Наши потери %d, гарнизона %d."%[result.ours,result.theirs])
		choose(-1)

static func can_divide(u: Dictionary) -> bool:
	return u.rows.size()>1

func divide() -> void:
	if not own() or selected<=0: return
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

func contact(a: Vector2,b: Vector2) -> Dictionary:
	var best:=INF
	var id:=-1
	var ab:=b-a
	var length:=ab.length()
	if not war or length<.00001: return {}
	for u: Dictionary in forces.values():
		if not u.foreign: continue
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
	if not own(): return {"error":"Сначала выберите своё знамя"}
	if meetings.has(selected) or selected in meetings.values(): return {"error":"Войска соединяются"}
	var u:=movers()
	var wagon: bool=u.get("wagon",false)
	if wagon and (back or join>=0): return {"error":"Для обоза выберите свободную землю"}
	if dispatching() and (site==station or (back and station==Homes.CAMP)): return {"error":"Выберите другую цель"}
	if back:
		if realm.captive: return {"error":"Ставка утрачена"}
		dest=realm.camp if realm.packed else realm.rally
	if site==Homes.CITY: dest=Homes.GATE
	if join==0: return {"error":"Выберите ставку"}
	if join!=-1:
		if join==selected or join not in forces: return {"error":"Выберите другой отряд"}
		if forces[join].foreign and not war: return {"error":"Дозор нейтрален. Нужна отдельная декларация войны."}
		dest=forces[join].p
	var order:=nav.plan(dest)
	if order.has("error"): return order
	order.action="Вернуть охрану" if back else ("Объединить" if join!=-1 else "Перейти")
	order.assault=site==Homes.CITY and war and not realm.occupied and not wagon
	order.enter=site==Homes.CITY and realm.owned and not wagon
	if order.assault: order.action="Штурм Аккалы"
	elif order.enter: order.action="В гарнизон"
	elif wagon: order.action="Перекочевать"
	order.back=back
	order.join=join
	order.enemy=-1
	var path: PackedVector2Array=order.path
	if war:
		# Two parties may have met earlier under peaceful passage.
		if path.size()==1 and join>=0 and forces[join].foreign and order.future.is_empty():
			order.enemy=join
			order.action="Бой с дозором"
		for i in range(1,path.size()):
			var hit:=contact(path[i-1],path[i])
			if hit.is_empty(): continue
			order.enemy=hit.id
			order.action="Бой с дозором"
			order.goal=path[i-1].lerp(path[i],hit.t)
			order.path=path.slice(0,i)
			order.path.append(order.goal)
			order.cost=order.totals[i-1]+nav.line_cost(path[i-1],order.goal)*nav.season
			order.totals=order.totals.slice(0,i)
			order.totals.append(order.cost)
			order.future=PackedVector2Array()
			order.full_cost=order.cost
			break
	if not order.future.is_empty():
		order.after=maxf(0.,left(u)-order.cost)
		if join>=0 and forces[join].foreign: order.action="К дозору"
		return order
	if order.assault and order.cost<.001 and left(u)<.001: return {"error":"Штурм доступен со следующего сезона"}
	if order.enemy==-1 and join<0 and not back and not order.assault and not order.enter and order.cost<.001:
		return {"error":"Отряд уже здесь"}
	order.after=maxf(0.,left(u)-order.cost)
	if order.enemy!=-1 or order.assault: order.after=0.
	elif order.enter and realm.garrison: order.after=minf(order.after,realm.city_share*speed(u))
	elif join>=0:
		var other: Dictionary=forces[join]
		order.after=minf(order.after/speed(u),other.share)*minf(speed(u),speed(other))
	elif back and guard: order.after=minf(order.after,guard_share*speed(u))
	if wagon and order.enemy<0: order.pitch=realm.pitch_error(order.goal,order.after,nav,forces)
	return order

static func outcome(attack: int, defence: int, mountain:=false, walls:=false) -> Dictionary:
	var bonus:=1.35 if mountain else (1.25 if walls else 1.)
	var won:=attack>defence*bonus
	var lost_attack:=mini(attack-1,ceili(.45*defence*bonus)) if won else attack
	var lost_defence:=defence if won else mini(defence-1,ceili(.45*attack/bonus))
	return {"won":won,"ours":lost_attack,"theirs":lost_defence}

func battle(attacker: Dictionary, defender: Dictionary) -> void:
	var high: bool=(nav.terrain[nav.cell(defender.p)]&Routes.HIGH)!=0
	var result:=outcome(number(attacker),number(defender),high)
	var survivor: Dictionary=attacker if result.won else defender
	var losses: int=result.ours if result.won else result.theirs
	Squads.casualties(survivor,losses)
	survivor.share=0.
	survivor.plan={}
	forces.erase(defender.id if result.won else attacker.id)
	report_battle(result.won,"%s. Наши потери %d, дозора %d. У победителя осталось %d."%[
		"Победа" if result.won else "Поражение",result.ours,result.theirs,number(survivor)])
	if attacker.id==0:
		if result.won:
			reserve=survivor.rows
			guard_share=0.
		else:
			reserve=[]
			realm.captive=true
			realm.packed=false
			if realm.owned:
				for unit: Dictionary in forces.values():
					if not unit.foreign: unit.source=Homes.CITY
			note("Последняя Орда пленена. Поход окончен." if realm.defeated else "Орда пленена. Ханство сохраняет Аккалу.")
	choose(survivor.id if result.won else -1)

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
	elif order.enemy!=-1:
		battle(u,forces[order.enemy])
	elif order.assault:
		assault(u)
	elif order.enter:
		realm.city_share=minf(realm.city_share,u.share) if realm.garrison else float(u.share)
		realm.garrison.append_array(u.rows)
		forces.erase(selected)
		note("В гарнизоне Аккалы теперь %d бойцов."%Squads.amount(realm.garrison))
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
		note("Переход%s. Израсходовано %s ОД."%[" через "+order.crossing.to_lower() if order.crossing else "",("%.1f"%order.cost).replace(".",",")])
		choose(selected)
	return order
