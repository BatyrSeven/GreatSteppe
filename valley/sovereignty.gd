extends RefCounted
## A seat belongs to a political authority. Only households under the player's
## direct command are attached to the simulation's account and order book.
const Homes=preload("res://valley/households.gd")
const Frontier=Homes.Frontier
const World=Frontier.World
const Squads=preload("res://valley/squads.gd")
const KAZAKH:=100
const MOGHUL:=101
const STEPPE:=102
const STATES:=[KAZAKH,MOGHUL,STEPPE]
const SEATS:=[6,10,12,15,18,21,24,27,28,29,30,31,32]
const ACTORS:=STATES+SEATS
const NATIONS:={
	100:{"name":"Казахское ханство","short":"Ханство","colour":"388f91","areas":[12,29],
		"court":["Керей","Жанибек","Бурундук","Касым"],"camp":Vector2(-24,6.4),
		"challenge":"Сохранить единство родов на Шу. Договориться о зимовке до холодов."},
	101:{"name":"Могулистан","short":"Могулистан","colour":"b27642","areas":[24,27,28],
		"court":["Юнус","Дост-Мухаммад","Ахмад","Махмуд"],"camp":Vector2(122,-27),
		"challenge":"Удержать кочевья Семиречья. Заручиться поддержкой ещё одного рода."},
	102:{"name":"Ханство Абулхаира","short":"Дешт-и-Кыпчак","colour":"9d4852","areas":[15,31,32],
		"court":["Абулхаир","Шейх-Хайдар","Мухаммад","Махмуд-Султан"],"camp":Vector2(-240,-73),
		"challenge":"Обеспечить Сыгнак припасами. Найти два рынка для торговли до смены власти."}
}
const LEADERS:={6:"Бекзат",10:"Арыстан"}
const DEFAULT_GOAL:="Сохранить союз после смены власти"
var active:=false
var state:=KAZAKH
var office:=KAZAKH
var seed:=0
var owners: Dictionary={}
var purses: Dictionary={}
var rulers: Dictionary={}
var relations: Dictionary={}
var causes: Dictionary={}
var ledger: Array=[]
var inbox: Array=[]
var votes: Array=[]
var coalitions: Array=[]
var wars: Array=[]
var journal: Array=[]
var goods: Dictionary={}
var offers: Dictionary={}
var changes: Dictionary={}
var attackers: Dictionary={}
var next_vote:=0
var serial:=0
var cash_delta:=0
var progress:=0
var won:=-1
var last_news:=""
var mandate: Dictionary={}
var local: bool:
	get: return office in SEATS
var personal: bool:
	get: return active and origin()!=KAZAKH

func origin() -> int:
	return changes.get("origin",office)

static func title(id: int) -> String:
	if id in STATES: return NATIONS[id].name
	if id==Homes.CITY: return "Аккала"
	if id==Homes.TRIBE: return "Бозтау"
	if id in Frontier.SEATS: return Frontier.name_of(id)
	return "Свободные земли"

static func tribe(id: int) -> bool:
	return id==Homes.TRIBE or id in World.KIN

static func rank_of(id: int) -> String:
	if id in STATES: return "Хан"
	return "Глава рода" if tribe(id) else "Глава города"

static func first_leader(id: int) -> String:
	if id in STATES: return NATIONS[id].court[0]
	if id in LEADERS: return LEADERS[id]
	return Frontier.leader(id) if id in Frontier.SEATS else ""

func leader(m: RefCounted,id: int) -> String:
	if id==state: return m.court.title
	if id==Homes.TRIBE: return m.realm.clan.leader
	if id==Homes.CITY and m.accords.governor: return m.accords.governor
	return rulers.get(id,first_leader(id))

func owner(id: int) -> int:
	if id==Homes.CAMP: return state
	return owners.get(id,id)

func loss_reason() -> String:
	if not local: return "Не осталось ни городов, ни семей."
	if tribe(office): return "Кочевье рода "+title(office)+" утрачено."
	if owner(office)!=state: return "Вы сложили полномочия главы города."
	return "Вы утратили власть в городе "+title(office)+"."

func domains(id: int) -> Array:
	var result: Array=[]
	for s: int in SEATS:
		if owner(s)==id: result.append(s)
	return result

func seat_at(index: int) -> int:
	if index in [0,1,2,6]: return Homes.CITY
	if index in [4,10]: return Homes.TRIBE
	if index==Homes.CAMP: return state
	if World.info.has(index): return World.info[index].seat
	return -1

func point(m: RefCounted,id: int) -> Vector2:
	if id==state and not m.realm.lost_camp: return m.realm.camp
	if id in STATES: return NATIONS[id].camp
	if id==Homes.CITY: return Homes.GATE
	if id==Homes.TRIBE: return m.realm.clan.p
	if id in Frontier.SEATS: return m.realm.lands.center(id)
	return m.realm.camp

static func offices(nation: int) -> Array:
	return [nation]+NATIONS[nation].areas

static func objective(id: int) -> String:
	if id==MOGHUL: return "Принять ещё один род и удержать три рода четыре сезона"
	if id==STEPPE: return "Сохранить Сыгнак и две торговые связи при смене хана"
	if id==KAZAKH: return "Объединить роды или открыть путь между городами"
	if tribe(id): return "Перезимовать на угодьях с кормом и сохранить поддержку семей"
	return "Развить город, вернуть подвоз и удержать поддержку горожан"

func title_of_goal() -> String:
	if origin()==MOGHUL: return "Союз Семиречья"
	if origin()==STEPPE: return "Рынки Сыгнака"
	return "Зимовка рода" if tribe(office) else "Достаток города"

func tribes(m: RefCounted) -> int:
	var total:=0
	for id: int in domains(state):
		if tribe(id) and m.realm.controls(id): total+=1
	return total

func trade_count(m: RefCounted) -> int:
	var total:=0
	for id: int in ACTORS:
		if owner(id)!=state and m.Clauses.trading(m,office,id) and not m.Clauses.enemy(m,office,id): total+=1
	return total

func supplied(m: RefCounted) -> bool:
	if not local or office in m.realm.lands.holds or not m.realm.controls(office): return false
	for row: Dictionary in m.previous_budget.get("sites",[]):
		if row.id==office: return not row.get("cut",0) and not row.get("shortage",0)
	return false

func begin(m: RefCounted,nation: int,role: int,world_seed: int,old:=false) -> void:
	state=nation
	office=role if role in offices(nation) else nation
	active=true
	seed=absi(world_seed%1000003)
	var r: RefCounted=m.realm
	for n: int in STATES:
		purses[n]=160
		rulers[n]=first_leader(n)
		for seat: int in NATIONS[n].areas:
			if not old or (n!=state and not r.controls(seat) and not r.lands.seats[seat].war):
				owners[seat]=n
	for seat: int in SEATS:
		if r.controls(seat): owners[seat]=state
	for id: int in ACTORS:
		goods[id]={"grain":2 if not tribe(id) else 1,"gear":1,"prisoner":0}
	if old:
		# The opening endowment is for new games only. A saved V9.7 winter
		# must keep its food shortfall and the cost of the next recruit.
		goods[office]={"grain":0,"gear":0,"prisoner":0}
		seed_contacts(m,true)
		return
	for i in 4: m.court.princes[i].name=NATIONS[state].court[i]
	if nation==STEPPE: m.court.next_spring=12
	for id: int in domains(state):
		if not local or id==office: govern(m,id,true)
	if local:
		# Local soldiers and gold come from the chosen household, not the
		# khan's reserve. His field force is represented by the AI's treasury.
		var seat: Dictionary=r.lands.seats[office]
		purses[state]=r.gold
		r.gold=seat.treasury
		seat.treasury=0
		r.authority=55
		r.population[Homes.CAMP]=0
		r.livestock[Homes.CAMP]=0
		m.reserve.clear()
		m.forces.erase(1)
		var row: Dictionary=seat.rows.pop_front()
		var serial_id: int=m.deploy(r.place(office),[row],false,1.)
		m.forces[serial_id].source=office
		mandate={"opening":r.gold,"level":seat.level,"succession":0,"autonomy":false,"aid":0,"moved":false,"choice":-1,"patron":state,"travel":-1}
	else:
		if state!=KAZAKH:
			r.pitch(NATIONS[state].camp,-1)
			m.forces[1].p=r.rally+Vector2(2,0)
	m.footprint()
	m.choose(-1)
	if personal: m.ambitions.chosen=m.Ambitions.ROLE
	m.ambitions.peak=r.total(r.population)
	m.logbook.clear()
	m.note("%s · %s %s. %s."%[title(state),rank_of(office),leader(m,office),objective(office)])
	seed_contacts(m,false)
	m.Negotiations.other_courts(m)

func govern(m: RefCounted,id: int,attached: bool) -> void:
	if id not in Frontier.SEATS: return
	var s: Dictionary=m.realm.lands.seats[id]
	if s.attached==attached: return
	s.attached=attached
	s.known=true
	s.war=false
	s.occupied=false
	s.trade=false
	s.lease=-1
	s.envoy=-1
	s.patron=-1
	s.pressure=0
	s.protect_due=-1
	s.leaving=-1
	s.pledged=m.season if attached else -1
	s.loyalty=72 if attached else 0
	s.coerced=false
	if attached:
		m.cancel_attacks(id)
		Frontier.Patrols.transfer(m,id)
	else:
		m.realm.tax_orders.erase(id)
		m.leaders.posts.erase(id)
		if id in World.KIN: m.realm.lands.unions.erase(World.info[id].zone)

func seed_contacts(m: RefCounted,old: bool) -> void:
	for a: int in ACTORS:
		for b: int in ACTORS:
			if a==b: continue
			var base:=10+(a*11+b*7+seed)%20
			if owner(a)==owner(b): base=55
			if a in STATES and b in STATES:
				base=-24 if STEPPE in [a,b] else 43
			if b==office and a in SEATS:
				base=standing(m,a)
			change(m,a,b,base,"На момент загрузки" if old else "В начале похода",true)
	for id: int in SEATS:
		if old and fighting(m,id): set_war(office,owner(id),true)

func standing(m: RefCounted,id: int) -> int:
	if id==Homes.CITY: return m.accords.standing
	if id==Homes.TRIBE: return m.realm.clan.loyalty if m.realm.clan.joined else m.realm.clan.standing
	return m.realm.lands.relation(id) if id in Frontier.SEATS else 0

static func key(a: int,b: int) -> String:
	return "%d/%d"%[a,b]

func attitude(a: int,b: int) -> int:
	return relations.get(key(a,b),0) if a!=b else 100

func change(m: RefCounted,a: int,b: int,delta: int,reason: String,initial:=false) -> void:
	if a==b: return
	var code:=key(a,b)
	var before:=attitude(a,b)
	var value:=clampi(before+delta,-100,100)
	if before==value and not initial: return
	if not causes.has(code): causes[code]=[]
	var list: Array=causes[code]
	list.append([m.season,value-before,reason])
	if list.size()>16:
		var first: Array=list.pop_front()
		list[0][1]+=first[1]
		list[0][2]="Ранние события"
	relations[code]=value
	if initial or b!=office or a not in SEATS: return
	if a==Homes.CITY: m.accords.standing=value
	elif a==Homes.TRIBE:
		if not m.realm.clan.joined: m.realm.clan.standing=value
	elif not m.realm.lands.hands(a) or a in World.CAPITALS: m.realm.lands.seats[a].standing=value

func history(m: RefCounted,a: int,b: int) -> String:
	var lines:=PackedStringArray(["%s → %s   %+d"%[title(a),title(b),attitude(a,b)]])
	for row: Array in causes.get(key(a,b),[]):
		lines.append("%s   %s   %+d"%[m.calendar(row[0]),row[2],row[1]])
	return "\n".join(lines)

func reconcile(m: RefCounted,reason: String="Отношения с владением") -> void:
	if not active: return
	for id: int in SEATS:
		if id!=office:
			var diff:=standing(m,id)-attitude(id,office)
			if diff: change(m,id,office,diff,reason)
		if m.realm.controls(id): owners[id]=state
		elif owner(id)==state and not local: owners.erase(id)

func fighting(m: RefCounted,id: int) -> bool:
	if id==Homes.CITY: return m.war
	if id==Homes.TRIBE: return m.realm.clan.hostile
	return id in Frontier.SEATS and m.realm.lands.seats[id].war

func war(a: int,b: int) -> bool:
	return wars.has(key(mini(a,b),maxi(a,b)))

func set_war(a: int,b: int,on: bool) -> void:
	if a==b: return
	var pair:=key(mini(a,b),maxi(a,b))
	if on and not wars.has(pair): wars.append(pair)
	if not on:
		wars.erase(pair)
		attackers.erase(key(a,b))
		attackers.erase(key(b,a))

func gold(m: RefCounted,id: int) -> int:
	if id==office: return m.realm.gold
	if id in STATES: return purses.get(id,0)
	if id==Homes.CITY: return m.realm.city_treasury
	if id==Homes.TRIBE: return m.realm.clan.treasury
	return m.realm.lands.seats[id].treasury

func pay(m: RefCounted,id: int,amount: int) -> void:
	if id==office:
		m.realm.gold+=amount
		cash_delta+=amount
	elif id in STATES: purses[id]+=amount
	elif id==Homes.CITY: m.realm.city_treasury+=amount
	elif id==Homes.TRIBE: m.realm.clan.treasury+=amount
	else: m.realm.lands.seats[id].treasury+=amount

func record(m: RefCounted,info: String) -> void:
	last_news=info
	journal.push_front({"season":m.season,"text":info})
	if journal.size()>40: journal.pop_back()
	m.note(info)

func gear_refund() -> int:
	return 6 if active and goods[office].gear>0 else 0

func equip(m: RefCounted) -> int:
	var refund:=gear_refund()
	if not refund: return 0
	goods[office].gear-=1
	pay(m,office,refund)
	return refund

func season(m: RefCounted) -> void:
	if not active: return
	reconcile(m,"Итоги сезона и поставки")
	if local: local_season(m)
	for n: int in STATES:
		if n==office or owner(n)!=n: continue
		purses[n]=mini(2000,purses[n]+domains(n).size()*2)
		if n!=state and m.season%20==0: rulers[n]=NATIONS[n].court[floori(m.season/20.)%4]
	if local and m.court.pending:
		m.court.elect(m,m.court.ranking(m)[0].id)
		record(m,"Новый хан — "+m.court.title+". Вы сохраняете власть в своём владении.")
	if local and m.season%20==0 and mandate.choice<0:
		mandate.succession+=1
		mandate.choice=office
		record(m,"Совет выбирает преемника. Откройте свою печать, чтобы продолжить за наследника.")
	if won>=0 or m.realm.defeated or mandate.get("seized",false): return
	var success:=false
	if local:
		var seat: Dictionary=m.realm.lands.seats[office]
		if tribe(office):
			success=m.season%4==0 and not seat.summer and seat.loyalty>=55 and winter_feed(m)>0 and mandate.moved and supplied(m)
		else:
			success=seat.level>mandate.level and seat.loyalty>=55 and supplied(m)
		progress=progress+1 if success else 0
		success=progress>=(1 if tribe(office) else 4)
	elif origin()==MOGHUL:
		progress=progress+1 if tribes(m)>=3 else 0
		success=progress>=4
	elif origin()==STEPPE:
		progress=trade_count(m)
		success=m.realm.controls(15) and not m.realm.lands.holds.has(15) and m.court.decisions>0 and progress>=2
	if success:
		won=m.season

func winter_feed(m: RefCounted) -> int:
	var s: Dictionary=m.realm.lands.seats[office]
	return m.forage[s.pitch] if s.has("pitch") else s.winter

static func valid(d: Dictionary,turn: Variant) -> bool:
	if not turn is int or turn<0 or d.state not in STATES: return false
	if d.office!=d.state and d.office not in Frontier.SEATS: return false
	if not d.active: return d.office==KAZAKH and not d.ledger and not d.owners
	if d.serial<0 or d.next_vote<0 or d.seed<0 or d.progress<0 or d.won< -1 or d.won>turn: return false
	for n: int in STATES:
		if not d.purses.get(n) is int or d.purses[n]<0 or d.purses[n]>1000000000: return false
		if not d.rulers.get(n) is String or d.rulers[n].is_empty() or d.rulers[n].length()>64: return false
	for id: int in ACTORS:
		if not d.goods.get(id) is Dictionary: return false
		for kind: String in ["gear","grain","prisoner"]:
			if not d.goods[id].get(kind) is int or d.goods[id][kind]<0 or d.goods[id][kind]>100000000: return false
	if d.changes.has("origin") and (d.changes.origin not in STATES or d.office!=d.state or d.owners.get(d.changes.origin)!=d.state): return false
	for code: Variant in d.changes:
		if code is StringName and code==&"origin": continue
		if not code is String or not d.changes[code] is int: return false
		if code!="origin" and (d.changes[code]<0 or d.changes[code]>turn): return false
	for id: Variant in d.owners:
		if id not in ACTORS or d.owners[id] not in STATES or d.owners.has(d.owners[id]): return false
		if id in STATES and d.owners[id]!=d.state: return false
	if d.office in SEATS:
		if d.owners.get(d.office)!=d.state: return false
		if not d.mandate.get("seized",false) is bool: return false
		if not d.mandate.get("opening",0) is int or d.mandate.get("opening",0) not in range(0,501): return false
		for k: String in ["level","succession","aid","choice","patron","travel"]:
			if not d.mandate.get(k) is int: return false
		for k: String in ["autonomy","moved"]:
			if not d.mandate.get(k) is bool: return false
		if d.mandate.choice not in [-1,d.office] or d.mandate.patron not in STATES: return false
		if d.mandate.get("seized",false) and (d.office not in World.CAPITALS or d.mandate.choice!=d.office or d.mandate.patron==d.state): return false
	for a: int in ACTORS:
		for b: int in ACTORS:
			if a==b: continue
			var code:=key(a,b)
			if not d.relations.get(code) is int or absi(d.relations[code])>100: return false
			if not d.causes.get(code) is Array or d.causes[code].size()>16: return false
			var total:=0
			for row: Variant in d.causes[code]:
				if not row is Array or row.size()!=3: return false
				if not row[0] is int or row[0]<0 or row[0]>turn or not row[1] is int or absi(row[1])>200: return false
				if not row[2] is String or row[2].length()>300: return false
				total+=row[1]
			if total!=d.relations[code]: return false
	var wars_seen: Dictionary={}
	for pair: Variant in d.wars:
		if not pair is String or not d.relations.has(pair) or wars_seen.has(pair): return false
		var ids:=String(pair).split("/")
		if ids.size()!=2 or int(ids[0]) not in ACTORS or int(ids[1]) not in ACTORS or int(ids[0])>=int(ids[1]): return false
		if key(int(ids[0]),int(ids[1]))!=pair: return false
		wars_seen[pair]=true
	for pair: Variant in d.attackers:
		if not pair is String or not d.relations.has(pair) or not d.attackers[pair] is bool or not d.attackers[pair]: return false
		var ids:=String(pair).split("/")
		if ids.size()!=2 or not wars_seen.has(key(mini(int(ids[0]),int(ids[1])),maxi(int(ids[0]),int(ids[1])))): return false
		if d.attackers.has(key(int(ids[1]),int(ids[0]))): return false
	for entry: Variant in d.journal:
		if not entry is Dictionary or not entry.get("season") is int or not entry.get("text") is String: return false
		if entry.season<0 or entry.season>turn: return false
	return true

func local_season(m: RefCounted) -> void:
	var s: Dictionary=m.realm.lands.seats[office]
	if s.has("pitch") and m.Clauses.Arbitration.permission(m,office,s.pitch):
		s.erase("pitch")
		s.summer=false
		m.footprint()
		record(m,"Право выпаса закончилось. Семьи вернулись на свою зимовку.")
	if m.season%4==0 and s.loyalty>=55:
		m.realm.authority=mini(100,m.realm.authority+2)

func install_court(m: RefCounted,successor: String) -> void:
	var names: Array=NATIONS[state].court.duplicate()
	names.erase(successor)
	m.court.princes[m.court.ruler].name=successor
	for i: int in m.court.candidates:
		if names: m.court.princes[i].name=names.pop_front()

func inheritance(m: RefCounted,accept: bool) -> bool:
	if not local or mandate.choice!=office or m.encounter or m.ending: return false
	if mandate.patron!=state:
		if accept:
			var previous:=state
			rulers[state]=m.court.title
			for old: Dictionary in m.Clauses.contracts(m,office,state):
				m.Covenants.finish(m,old,"Смена покровителя")
			change(m,state,office,-25,"Смена покровителя")
			state=mandate.patron
			owners[office]=state
			mandate.autonomy=false
			inbox.clear()
			install_court(m,rulers[state])
			for site: int in Frontier.SEATS:
				var seat: Dictionary=m.realm.lands.seats[site]
				if seat.attached: continue
				var was_hostile: bool=seat.war
				seat.war=war(state,owner(site))
				if not seat.war and was_hostile:
					m.cancel_attacks(site)
					seat.calm=m.season+m.Patrols.PEACE
					seat.pressure=0
				if seat.war and not was_hostile:
					seat.known=true
					seat.trade=false
					for old: Dictionary in m.Clauses.contracts(m,office,owner(site)):
						m.Covenants.finish(m,old,"Война с прежним покровителем")
			if war(previous,state): m.rivals.reconsider(m)
			record(m,title(office)+" принимает покровительство. Новый правитель — "+leader(m,state)+".")
		elif mandate.get("seized",false):
			m.Occupation.independence(m,office,m.realm.support(office))
			owners[office]=mandate.patron
			m.choose(-1)
			record(m,title(office)+" перешёл под власть державы «"+title(mandate.patron)+"». Вы сложили полномочия. Поход окончен.")
		else:
			mandate.patron=state
			change(m,state,office,5,"Верность при смене власти")
			record(m,"Совет сохранил прежнюю присягу.")
	elif accept:
		rulers[office]=m.court.NAMES[(office+mandate.succession)%m.court.NAMES.size()]
		record(m,title(office)+" · дела принимает "+leader(m,office)+".")
	else:
		record(m,leader(m,office)+" сохраняет полномочия до следующего совета.")
	mandate.choice=-1
	mandate.erase("seized")
	return true

func journey(m: RefCounted,field: int,commit:=false) -> Dictionary:
	# -1 and -2 select the family's original winter and summer camps.
	if not local or not tribe(office) or field< -2 or field>=Homes.Grazing.COUNT: return {"error":"Нужен глава рода"}
	if mandate.travel==m.season or m.ending or m.encounter: return {"error":"Дождитесь следующего сезона"}
	var land: RefCounted=m.realm.lands
	var s: Dictionary=land.seats[office]
	var to: Vector2=World.point(office,field==-2) if field<0 else Homes.Grazing.centers[field]
	if field>=0:
		var why: String=m.Clauses.Arbitration.permission(m,office,field)
		if why: return {"error":why}
	if land.center(office)==to: return {"error":"Семьи уже здесь"}
	if s.occupied: return {"error":"Стойбище занято"}
	for u: Dictionary in m.forces.values():
		if u.p.distance_to(to)<5.: return {"error":"Стоянку занимает войско"}
	m.migration.prepare(m)
	var route: Dictionary=m.migration.mesh.travel(land.center(office),to,Frontier.SEASON_RANGE,m.season%4==3)
	if route.has("error"): return route
	if route.future.size()>0: return {"error":"Далеко. Выберите ближнюю стоянку"}
	if field>=0:
		var placement: String=m.Covenants.entry(m,field,0,commit)
		if placement: return {"error":placement}
	if commit:
		if field>=0: s.pitch=field
		else: s.erase("pitch")
		s.summer=field==-2 or Homes.Grazing.summer(field)
		mandate.moved=true
		mandate.travel=m.season
		m.footprint()
		m.measure()
		record(m,title(office)+" · семьи перешли на "+("жайлау." if s.summer else "зимовку." if field<0 else "луг «"+Homes.Grazing.names[field]+"»."))
	return route
