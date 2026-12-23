extends RefCounted
## Cities and steppe families share a treasury, never a loyalty check.
## Tax orders change the current quote. No money moves until settlement.
const World=preload("res://valley/geography.gd")
const Squads=preload("res://valley/squads.gd")
const Occupation=preload("res://valley/occupation.gd")
const CITY=Occupation.CITY
const RELIEF:=-1
const ORDINARY:=0
const LEVY:=1
const NAMES:=["Послабление","Обычная подать","Военный сбор"]
const PEACEFUL:=65
const CONQUEST:=40
const ESTABLISHED:=60
const REQUIREMENT:=45
const GUARD:=100
const BREAK:=25
const WEAK:=30
const VOTES:=2

static func city(id: int) -> bool:
	return id==CITY or id in World.CAPITALS

static func owned(r: RefCounted) -> Array[int]:
	var result: Array[int]=[]
	for id: int in [CITY]+World.CAPITALS:
		if r.controls(id): result.append(id)
	return result

static func loyalty(r: RefCounted,id: int) -> int:
	return r.city_loyalty if id==CITY else r.lands.seats[id].loyalty

static func rate(r: RefCounted,id: int) -> int:
	return r.tax_orders.get(id,ORDINARY)

static func collect(amount: int,law: int) -> int:
	return amount+floori(amount*law*.5)

static func error(m: RefCounted,id: int,law: int) -> String:
	if not city(id) or not m.realm.controls(id): return "Город вне ханства"
	if law not in [RELIEF,ORDINARY,LEVY]: return "Неизвестная ставка налога"
	if m.ending or m.encounter or m.court.pending or m.meetings or m.realm.defeated: return "Сначала завершите текущее действие"
	if id in m.realm.lands.holds: return "Сначала освободите город"
	if law==LEVY:
		if m.realm.deserted(id): return "Нужно 100 мирных жителей"
		if loyalty(m.realm,id)<REQUIREMENT: return "Нужна поддержка не ниже 45"
	return ""

static func order(m: RefCounted,id: int,law: int) -> bool:
	var why:=error(m,id,law)
	if why:
		m.message=why
		return false
	if rate(m.realm,id)==law: return true
	if law==ORDINARY: m.realm.tax_orders.erase(id)
	else: m.realm.tax_orders[id]=law
	m.message=Occupation.title(id)+"   ·   "+NAMES[law+1]
	m.measure()
	return true

static func commission_error(m: RefCounted,id: int,hero: int) -> String:
	var reason:=error(m,id,ORDINARY)
	if reason: return reason
	if m.leaders.posts.get(id,-1)==hero: return "Назначение уже действует"
	return m.leaders.unavailable(m.forces,hero,m.season)

static func commission(m: RefCounted,id: int,hero: int) -> bool:
	var why:=commission_error(m,id,hero)
	if why:
		m.message=why
		return false
	if hero==-1:
		m.leaders.posts.erase(id)
		m.note(Occupation.title(id)+". Городом снова управляет местный совет.")
	else:
		m.leaders.posts[id]=hero
		m.note(Occupation.title(id)+". Новый наместник — "+m.leaders.people[hero].name+".")
	m.measure()
	return true

static func support(person: Dictionary) -> int:
	return 3+person.level

static func guard(m: RefCounted,id: int) -> int:
	return Squads.amount(m.stationed(id))

# All effects refer to the same closing statement, including projected shortages.
static func outlook(m: RefCounted,report: Dictionary,id: int,law: int) -> Dictionary:
	var r: RefCounted=m.realm
	var before:=loyalty(r,id)
	var result:={"before":before,"after":before,"changes":[],"tax":0,"guard":guard(m,id),"held":id in r.lands.holds}
	for site: Dictionary in report.sites:
		if site.id!=id or result.held: continue
		result.tax=site.taxes
		if law==RELIEF: add(result,"Послабление",10)
		if law==LEVY: add(result,"Военный сбор",-14)
		if report.authority>=60: add(result,"Авторитет хана",2)
		elif report.authority<WEAK: add(result,"Слабая власть",-5)
		if id in m.leaders.posts:
			add(result,"Наместник",support(m.leaders.people[m.leaders.posts[id]]))
		if result.guard>=GUARD: add(result,"Гарнизон",2)
		if site.crisis: add(result,"Кризис снабжения",-10)
		if id==CITY and (r.grain_blocked or r.craft_blocked): add(result,"Набег на деревни",-3)
		result.after=clampi(result.after,0,100)
		break
	return result

static func add(result: Dictionary,what: String,value: int) -> void:
	result.changes.append({"name":what,"value":value})
	result.after+=value

static func settle(m: RefCounted,report: Dictionary) -> void:
	var r: RefCounted=m.realm
	for id: int in owned(r):
		var law:=rate(r,id)
		var summary:=outlook(m,report,id,law)
		if id==CITY: r.city_loyalty=summary.after
		else: r.lands.seats[id].loyalty=summary.after
		if law==LEVY:
			r.tax_orders.erase(id)
			if not summary.held: m.note(Occupation.title(id)+". Военный сбор завершён. С нового сезона действует обычная подать.")

# Never put the last free settlement at risk. A besieged gate or a family
# which can leave this season must not count as a guaranteed refuge.
static func refuge(r: RefCounted,id: int) -> int:
	if not r.lost_camp: return r.CAMP
	for other: int in owned(r):
		if other!=id and other not in r.lands.holds: return other
	return -1

static func exposed(m: RefCounted,id: int) -> bool:
	var r: RefCounted=m.realm
	return m.season%4==3 and r.authority<WEAK and city(id) and r.controls(id) and id not in r.lands.holds \
		and loyalty(r,id)<BREAK and rate(r,id)!=RELIEF and guard(m,id)<GUARD and refuge(r,id)>=0

static func danger(m: RefCounted) -> int:
	if m.season%4!=3 or m.realm.authority>=WEAK: return -1
	var weakest:=-1
	for id: int in owned(m.realm):
		if exposed(m,id) and (weakest<0 or loyalty(m.realm,id)<loyalty(m.realm,weakest)): weakest=id
	return weakest

static func warning(id: int) -> String:
	return Occupation.title(id)+". Зимой город может уйти. Дайте послабление в F3 или оставьте 100 бойцов в гарнизоне."

# Lock the only possible decision before queued orders and rival moves. A
# battle can save this town, but can never expose another without warning.
static func resolve(m: RefCounted,id: int) -> String:
	if id<0 or not exposed(m,id): return ""
	var r: RefCounted=m.realm
	var fallback:=refuge(r,id)
	var rows: Array=m.stationed(id)
	if rows:
		var unit: int=m.deploy(r.place(id),rows,false,0.)
		m.forces[unit].source=fallback
		if id==CITY: r.garrison=[]
		else: r.lands.seats[id].rows=[]
	Occupation.independence(m,id,fallback)
	var detail:=Occupation.title(id)+". Городской совет вышел из ханства."
	if rows: detail+=" Гарнизон отошёл за ворота."
	m.note(detail)
	return detail
