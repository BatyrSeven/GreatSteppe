extends RefCounted
## Regional councils use the existing households, oath rolls and seasonal pathfinder.
## Keep one source of truth for contributions, political pressure and departures.
const World=preload("res://valley/geography.gd")
const Routes=preload("res://valley/routes.gd")
const NAMES:=["Старший жуз","Средний жуз","Младший жуз"]
const MEMBERS:=[[27,28],[29,30],[31,32]]
const PRICE:={"delegate":18,"levy":6,"mediate":14,"replace":10,"revoke":0}
const FRACTURE:=70
const CONSENT:=55
const AUTHORITY:=60

static func fresh(id: int,season: int) -> Dictionary:
	return {"leader":id,"established":season,"influence":25,"tension":0,"warning":-1,
		"last_levy":-4,"last_feast":-4,"last_change":season,"calls":0,"news":""}

static func other(zone: int,id: int) -> int:
	var pair: Array=MEMBERS[zone]
	return pair[1] if pair[0]==id else pair[0]

static func group(m: RefCounted,zone: int) -> Dictionary:
	return m.realm.lands.unions.get(zone,{})

static func ready(m: RefCounted,site: int) -> Dictionary:
	var seat: Dictionary=m.realm.lands.seats[site]
	if seat.share<.001: return {}
	var strongest: Dictionary={}
	for row: Dictionary in seat.rows:
		if row.get("clan",-1)!=site or row.get("ready",0)>m.season: continue
		if row.size_now>strongest.get("size_now",0): strongest=row
	return strongest

static func troops(m: RefCounted,zone: int) -> int:
	var n:=0
	for id: int in MEMBERS[zone]: n+=ready(m,id).get("size_now",0)
	return n

static func error(m: RefCounted,zone: int,action: String,id: int=-1) -> String:
	if zone<0 or zone>=MEMBERS.size() or not PRICE.has(action): return "Неизвестное решение"
	if m.ending or m.encounter or m.meetings or m.court.pending or m.realm.defeated: return "Завершите текущее действие"
	var land: RefCounted=m.realm.lands
	var g:=group(m,zone)
	if action=="delegate":
		if g: return "Совет уже избран"
		if id not in MEMBERS[zone]: return "Выберите бия"
		for site: int in MEMBERS[zone]:
			var s: Dictionary=land.seats[site]
			var title: String=World.info[site].title
			if not m.realm.controls(site): return title+" ещё не в ханстве"
			if s.coerced: return title+" подчинён силой"
			if s.loyalty<CONSENT: return title+"  ·  нужна преданность 55"
		if m.realm.authority<AUTHORITY: return "Нужен авторитет 60"
	elif not g: return "Сначала передайте полномочия"
	elif action=="levy":
		if g.warning>=0: return "Сначала уладьте спор"
		if m.season<g.last_levy+4: return "Следующий сбор  ·  "+m.calendar(g.last_levy+4)
		for site: int in MEMBERS[zone]:
			var s: Dictionary=land.seats[site]
			if s.loyalty<40: return World.info[site].title+"  ·  нужна преданность 40"
			if not ready(m,site): return World.info[site].title+"  ·  нет готовой сотни"
	elif action=="mediate":
		if m.season<g.last_feast+4: return "Следующий совет  ·  "+m.calendar(g.last_feast+4)
		if g.tension==0: return "Между родами нет спора"
	elif action=="replace":
		if m.season<g.last_change+4: return "Смена бия  ·  "+m.calendar(g.last_change+4)
		if land.seats[other(zone,g.leader)].loyalty<CONSENT: return "Преемнику нужна преданность 55"
	if m.realm.gold<PRICE[action]: return "Недостаточно золота"
	return ""

static func notify(m: RefCounted,zone: int,line: String) -> void:
	var land: RefCounted=m.realm.lands
	var g:=group(m,zone)
	if g: g.news=line
	land.bulletin=NAMES[zone]+". "+line
	m.note(land.bulletin)

static func loyalty(m: RefCounted,id: int,change: int) -> void:
	var land: RefCounted=m.realm.lands
	var s: Dictionary=land.seats[id]
	s.loyalty=clampi(s.loyalty+change,0,100)
	land.vigil(m,id,"Бий не согласен с решением хана")

static func update_warning(m: RefCounted,zone: int) -> void:
	var g:=group(m,zone)
	if g.tension<FRACTURE: g.warning=-1
	elif g.warning<0:
		g.warning=m.season+1
		notify(m,zone,"%s грозит уйти с родом %s. Срок для ответа в F6 — до конца сезона «%s»."%[
			World.info[g.leader].biy,World.info[g.leader].title,m.calendar(g.warning)])

static func adjust(m: RefCounted,zone: int,influence: int,tension: int) -> void:
	var g:=group(m,zone)
	g.influence=clampi(g.influence+influence,0,100)
	g.tension=clampi(g.tension+tension,0,100)
	update_warning(m,zone)

static func change(m: RefCounted,zone: int) -> Dictionary:
	var g:=group(m,zone)
	var gain:=2 if m.season%4==3 else 1
	var influence:=mini(100,g.influence+gain)
	var authority: int=m.realm.authority
	var strain: int=ceili((influence-authority)/5.) if influence>authority else -3
	var grievance:=0
	for id: int in MEMBERS[zone]:
		var s: Dictionary=m.realm.lands.seats[id]
		if s.loyalty<CONSENT: grievance+=4
	return {"influence":influence-g.influence,"tension":clampi(strain+grievance,-g.tension,100-g.tension),
		"pressure":strain,"grievance":grievance}

static func season(m: RefCounted) -> void:
	for zone: int in m.realm.lands.unions:
		var step:=change(m,zone)
		adjust(m,zone,step.influence,step.tension)

static func succession(m: RefCounted,contested: bool,reconciled: bool) -> void:
	if m.realm.lands.unions.is_empty(): return
	var penalty:=20 if contested and not reconciled else -8
	for zone: int in m.realm.lands.unions:
		adjust(m,zone,0,penalty)
	m.note("Смена хана. Недовольство в жузах %+d."%penalty)

static func danger(m: RefCounted) -> int:
	for zone: int in m.realm.lands.unions:
		var g:=group(m,zone)
		if g.warning>=0: return g.leader
	return -1

static func before_orders(m: RefCounted) -> void:
	var land: RefCounted=m.realm.lands
	for zone: int in land.unions.keys():
		var g:=group(m,zone)
		if g.warning<0 or g.warning>m.season: continue
		var id: int=g.leader
		if g.tension<FRACTURE:
			g.warning=-1
			continue
		# release() returns only that family's companies, including those abroad.
		land.unions.erase(zone)
		var left: bool=land.release(m,id)
		var loss: int=mini(6,m.realm.authority)
		m.realm.authority-=loss
		notify(m,zone,"Раскол. %s покидает ханство. Авторитет −%d."%[World.info[id].title,loss] if left else "Совет распущен. Хан принял управление.")

static func route(m: RefCounted,zone: int) -> Dictionary:
	var g:=group(m,zone)
	var land: RefCounted=m.realm.lands
	var muster_at: Vector2=land.gate(g.leader)
	var other_at: Vector2=land.gate(other(zone,g.leader))
	var nav: Routes=m.nav
	nav.spread(other_at,100.,m.season%4==3,false,true)
	var result:=nav.plan(muster_at)
	m.measure()
	if result.has("error"): return result
	var line: PackedVector2Array=result.path.duplicate()
	if result.future: line.append_array(result.future.slice(1))
	return {"p":muster_at,"join":-1,"site":-1,"supply":g.leader,"back":false,"assault":false,
		"due":m.season+1,"line":line}

static func levy(m: RefCounted,zone: int,plan: Dictionary) -> void:
	var land: RefCounted=m.realm.lands
	var g:=group(m,zone)
	var head: int=g.leader
	var rear:=other(zone,head)
	var count:=troops(m,zone)
	var last:=-1
	for id: int in [head,rear]:
		var s: Dictionary=land.seats[id]
		var row:=ready(m,id)
		s.rows.erase(row)
		last=m.deploy(land.gate(id),[row],false,s.share)
		var u: Dictionary=m.forces[last]
		u.source=id
		if id==head: plan.join=last
		else: u.plan=plan
		loyalty(m,id,-6)
	g.last_levy=m.season
	g.calls+=1
	m.choose(last)
	notify(m,zone,"Поднято бойцов — %d. Сбор у знамени рода %s. Приказ можно изменить до конца следующего сезона."%[
		count,World.info[head].title])
	adjust(m,zone,12,15)

static func act(m: RefCounted,zone: int,action: String,id: int=-1) -> bool:
	var why:=error(m,zone,action,id)
	if why:
		m.message=why
		return false
	var land: RefCounted=m.realm.lands
	var plan: Dictionary={}
	if action=="levy":
		plan=route(m,zone)
		if plan.has("error"):
			m.message=plan.error
			return false
	var g:=group(m,zone)
	m.realm.gold-=PRICE[action]
	land.season_paid+=PRICE[action]
	match action:
		"delegate":
			land.unions[zone]=fresh(id,m.season)
			notify(m,zone,"Избран бий %s. Роды платят по 2 золота и могут созвать ополчение."%World.info[id].biy)
		"mediate":
			g.last_feast=m.season
			for site: int in MEMBERS[zone]: loyalty(m,site,6)
			adjust(m,zone,-10,-40)
			notify(m,zone,"Спор разобран. Бий уступил часть полномочий, преданность обоих родов +6.")
		"replace":
			g.last_change=m.season
			var old: int=g.leader
			g.leader=other(zone,old)
			loyalty(m,old,-10)
			adjust(m,zone,-24,-12)
			notify(m,zone,"Теперь ведёт %s. Род %s потерял 10 преданности."%[World.info[g.leader].biy,World.info[old].title])
		"revoke":
			land.unions.erase(zone)
			for site: int in MEMBERS[zone]: loyalty(m,site,-14)
			m.realm.authority=maxi(0,m.realm.authority-4)
			notify(m,zone,"Договор расторгнут. Оба рода подчиняются хану напрямую.")
		"levy":
			levy(m,zone,plan)
			return true
	m.measure()
	return true
