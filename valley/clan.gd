extends RefCounted
## One oath binds households, not land. No army or family is copied on admission.
const Count=preload("res://valley/counts.gd")
const Squads=preload("res://valley/squads.gd")
const Routes=preload("res://valley/routes.gd")
const ID:=10
const TITLE:="Род Бозтау"
const HOME:=Vector2(-51,-14)
const PITCHES:=[Vector2(-38,-2),Vector2(-42,-21),Vector2(54,-16),HOME]
const GROUNDS:=["Открытый луг","Жайлау","Зимовка","Предгорья"]
const FOOTHILLS:=3
const LOCAL_CAP:=4400
const DUES:=2
const GIFT:=16
const SERVICE:=35
const PAY:=45
const BREAK:=25
const CAMP_COST:=10.
const BUDGET:=40.
var treasury:=45
var spent:=0
var authority:=52
var leader:="Арыстан"
var standing:=20
var patronage:=10
var contact:=false
var joined:=false
var other_lord:=false
var hostile:=false
var defeated:=false
var coerced:=false
var loyalty:=0
var protection:=-1
var gift_turn:=-1
var oath_turn:=-1
var aid_turn:=-1
var joining_turn:=-1
var grazing_gift:=false
var call_turn:=-1
var ultimatum:=-1
var grievance:=""
var motion_turn:=-1
var p:=HOME
var zone:=FOOTHILLS
var goal:=-1
var share:=1.
var local_stock:=LOCAL_CAP
var winter_until:=-1
var travel: Dictionary={}
var last_text:=""
var gate: Vector2:
	get: return p if zone<0 else (Vector2(-50,-9) if zone==FOOTHILLS else p+Vector2(5,0))
var service: bool:
	get: return joined and loyalty>=SERVICE and zone>=0
var dues: int:
	get: return dues_at(zone)

func dues_at(index: int) -> int:
	return DUES if loyalty>=PAY and joined and index>=0 else 0

func site_name() -> String:
	return GROUNDS[zone] if zone>=0 else "Обоз в пути"

func status() -> String:
	if joined: return "Преданность   ·   %d / 100"%loyalty
	if defeated: return "Совет ждёт условий"
	if hostile: return "Война"
	if other_lord: return "У Аккалы   ·   %+d"%standing
	if not contact: return "Ещё не встречались"
	return "Мир   ·   %+d"%standing

func chance(m: RefCounted) -> int:
	return clampi(standing+m.realm.authority-40,5,100)

func initial(m: RefCounted,force:=false) -> int:
	if force: return 31
	return clampi(35+floori(standing*.35)+(8 if protection>m.season else 0)+(5 if zone in [0,1,2] else 0)-(7 if other_lord else 0),20,95)

func nearby(m: RefCounted) -> bool:
	if not m.realm.lost_camp and zone in [0,1,2] and m.realm.pasture(m.realm.camp)==zone: return true
	for u: Dictionary in m.forces.values():
		if not u.foreign and u.p.distance_to(gate)<=9.: return true
	return false

func visit(m: RefCounted) -> bool:
	if contact or not nearby(m): return false
	contact=true
	m.note("Встреча с родом Бозтау. В F2 открыт совет.")
	return true

func kin_count(m: RefCounted) -> int:
	var count:=0
	for rows: Array in [m.realm.kin,m.reserve,m.realm.garrison]:
		for row: Dictionary in rows:
			if row.get("clan",-1)==ID: count+=row.size_now
	for u: Dictionary in m.forces.values():
		if u.id==0 or u.foreign: continue
		for row: Dictionary in u.rows:
			if row.get("clan",-1)==ID: count+=row.size_now
	return count

func error(m: RefCounted,action: String) -> String:
	if m.accords.busy(m): return "Сначала завершите действие"
	var r: RefCounted=m.realm
	if r.population[ID]<=0: return "У рода не осталось семей"
	if action=="meet":
		if contact: return "Вы уже знакомы"
		if r.lost_camp and not r.owned: return "Нужен посол"
		if r.gold<3: return "На посольство нужно 3 золота"
		return ""
	if not contact: return "Пришлите посла или подойдите к ставке рода"
	if action=="peace": return "" if hostile else "Войны нет"
	if action=="submit": return "" if defeated and hostile else "Нужно разбить охрану родовой ставки"
	if hostile: return "Сначала заключите мир"
	if action=="gift":
		if gift_turn==m.season: return "Дар уже вручили в этом сезоне"
		if r.gold<GIFT: return "Нужно 16 золота"
		if (loyalty if joined else standing)>=100: return "Доверие уже наивысшее"
		return ""
	if action=="aid":
		if not joined: return "Сначала нужна присяга"
		if aid_turn==m.season: return "Помощь уже отправлена"
		if r.lost_camp or r.livestock[9]<500: return "Нужно 500 голов в ставке хана"
		return ""
	if action=="call":
		if not joined or not service: return "Нужно 35 преданности и стоянка"
		if call_turn+4>m.season and call_turn>=0: return "Сотню можно собрать раз в год"
		if r.population[ID]<200: return "Нужно оставить 100 жителей"
		if r.gold<18: return "Нужно 18 золота"
		return ""
	if joined: return "Род уже принёс присягу"
	match action:
		"war": return ""
		"protect":
			if protection>m.season: return "Защита уже обещана"
			if standing<10: return "Нужны отношения от +10"
			if m.total()<300: return "Для защиты нужно 300 бойцов"
			if other_lord: return "У рода есть покровитель"
		"oath":
			if standing<45: return "Нужны отношения от +45"
			if oath_turn==m.season: return "Только одна попытка за сезон"
		"decline":
			if not offers(m): return "Сейчас нет предложения"
		_: return "Неизвестное действие"
	return ""

func offers(m: RefCounted) -> bool:
	return contact and not joined and not hostile and m.season%4==2 and standing>=45 and oath_turn!=m.season

func accept(m: RefCounted,force: bool) -> void:
	loyalty=initial(m,force)
	joined=true
	joining_turn=m.season
	coerced=force
	hostile=false
	defeated=false
	grievance=""
	ultimatum=-1
	if other_lord and not m.realm.owned: m.accords.relation(-25)
	if not force: m.realm.authority=mini(100,m.realm.authority+6)
	m.note(("Бозтау подчинились. " if force else "Бозтау принесли присягу. ")+("Отношения с Аккалой −25. " if other_lord else "")+"Преданность %d."%loyalty)
	other_lord=false

func act(m: RefCounted,action: String) -> bool:
	var why:=error(m,action)
	if why:
		m.message=why
		return false
	var r: RefCounted=m.realm
	match action:
		"meet":
			r.gold-=3
			spent+=3
			contact=true
			m.note("Послы встретились с Арыстаном. Дорога обошлась в 3 золота.")
		"gift":
			r.gold-=GIFT
			spent+=GIFT
			treasury+=GIFT
			gift_turn=m.season
			if joined: loyalty=mini(100,loyalty+20)
			else: standing=mini(100,standing+25)
			m.note("Дар роду Бозтау. "+status()+".")
		"protect":
			protection=m.season+4
			standing=mini(100,standing+15)
			m.note("На четыре сезона вы поручились за безопасность рода. Отношения %+d."%standing)
		"aid":
			aid_turn=m.season
			r.livestock[9]-=500
			r.livestock[ID]+=500
			loyalty=mini(100,loyalty+15)
			m.note("Ставка передала роду 500 голов скота. Преданность %d."%loyalty)
		"call":
			call_turn=m.season
			r.population[ID]-=100
			r.gold-=18
			r.recruitment_cost+=18
			var row: Dictionary=m.rolls.muster(100,0)[0]
			row.clan=ID
			row.ready=m.season+1
			r.kin.append(row)
			m.note("Род собирает сотню. В строю со следующего сезона.")
		"war":
			hostile=true
			standing=maxi(-100,standing-40)
			if protection>m.season: r.authority=maxi(0,r.authority-10)
			protection=-1
			m.note("Война с Бозтау. Прикажите войску атаковать родовую ставку.")
		"peace":
			hostile=false
			defeated=false
			m.note("Мир с Бозтау. Род сохраняет самостоятельность.")
		"submit": accept(m,true)
		"decline":
			oath_turn=m.season
			m.note("Совет решено отложить до следующего сезона.")
		"oath":
			var invitation:=offers(m)
			oath_turn=m.season
			if invitation or m.council_rng.randi_range(1,100)<=chance(m): accept(m,false)
			else: m.note("Арыстан отложил присягу. Новый совет возможен в следующем сезоне.")
	if joined and loyalty>=BREAK: clear_warning()
	last_text=m.message
	m.choose(m.selected)
	return true

func clear_warning() -> void:
	ultimatum=-1
	grievance=""

func outlook(m: RefCounted,q: Dictionary,index: int=-2) -> Dictionary:
	if index==-2: index=zone
	var shift:=0
	var reason:=""
	var local:=local_stock
	var reclaim:=0 if m.season%4==2 else floori(LOCAL_CAP*.25)
	if index==FOOTHILLS and (joined or m.rivals.active): local=maxi(0,local-m.realm.livestock[ID])
	local=mini(LOCAL_CAP,local+reclaim)
	if joined:
		shift=1 if q.authority>=60 else 0
		if coerced and m.season-joining_turn<4:
			shift-=3
			reason="Память о подчинении"
		if q.authority<30:
			shift-=14 if m.season%4==3 else 4
			reason="Слабая власть хана"
		if index==2 and m.season%4==3: shift+=6
		if index>=0:
			var stock: int=local_stock if index==FOOTHILLS else q.pastures[index].stock
			var need: int=m.realm.livestock[ID] if index==FOOTHILLS else q.pastures[index].demand
			if need>stock:
				shift-=ceili(12.*(need-stock)/need)
				reason="Не хватает корма"
		elif m.season%4==3:
			shift-=12
			reason="Зима без стоянки"
		for site: Dictionary in q.sites:
			if site.id==ID and site.crisis:
				shift-=20
				reason="Голод в семьях рода"
		if protection>m.season and m.total()-kin_count(m)<300:
			shift-=10
			reason="Хан не выполнил обещание защиты"
	var value:=clampi(loyalty+shift,0,100)
	if not reason and value<BREAK: reason="Совет не доверяет хану"
	return {"value":value,"change":value-loyalty,"reason":reason,"stock":local,"dues":dues_at(index),
		"warning":joined and value<BREAK and m.realm.support(ID)>=0}

func settle(m: RefCounted,q: Dictionary) -> void:
	var forecast: Dictionary=q.council
	local_stock=forecast.stock
	if not joined:
		if protection>m.season and m.total()<300:
			standing=maxi(-100,standing-20)
			protection=-1
			m.note("Защита Бозтау сорвана. У хана меньше 300 бойцов. Отношения −20.")
		return
	treasury+=maxi(0,floori(m.realm.population[ID]/500.)-forecast.dues)
	loyalty=forecast.value
	if forecast.warning:
		ultimatum=m.season+1
		grievance=forecast.reason
		m.note("Совет Бозтау. "+grievance+". На ответ есть сезон. Дар или помощь доступны в F2.")
	else: clear_warning()

func leaving(m: RefCounted) -> bool:
	return joined and ultimatum>=0 and ultimatum<=m.season and loyalty<BREAK and m.realm.support(ID)>=0

# A cohort keeps its home mark even in a mixed field army or garrison.
func separate(rows: Array,home: Array) -> Array:
	var retained: Array=[]
	for row: Dictionary in rows:
		if row.get("clan",-1)==ID: home.append(row)
		else: retained.append(row)
	return retained

func leave(m: RefCounted) -> void:
	if not leaving(m): return
	var r: RefCounted=m.realm
	var home: Array=[]
	var guests:=separate(r.kin,home)
	r.garrison=separate(r.garrison,home)
	for seat: Dictionary in r.lands.seats.values(): seat.rows=separate(seat.rows,home)
	m.reserve=separate(m.reserve,home)
	if guests:
		# Foreign companies assigned to the departing camp stay on the map.
		var id: int=m.deploy(gate,guests,false,0.)
		m.forces[id].source=r.support(ID)
	if m.forces.has(0): Squads.assign_rows(m.forces[0],m.reserve)
	for id: int in m.forces.keys():
		var u: Dictionary=m.forces[id]
		if id==0 or u.foreign: continue
		Squads.assign_rows(u,separate(u.rows,home))
		if u.source==ID: u.source=r.support(ID)
		if u.plan.get("site",-1)==ID: u.plan={}
		if u.rows.is_empty():
			if m.freight.assigned(id): m.freight.cancel(m,true)
			m.forces.erase(id)
	r.kin=home
	joined=false
	loyalty=0
	standing=-10
	protection=-1
	goal=-1
	other_lord=not r.owned and not m.war and patronage>=0
	hostile=coerced and not other_lord
	coerced=false
	var cause:=grievance
	clear_warning()
	m.note((cause+". " if cause else "")+"Род Бозтау отозвал %s. "%Count.recalled(Squads.amount(home))+("Теперь он под защитой Аккалы." if other_lord else ("Род восстал." if hostile else "Род покинул ханство.")))
	m.choose(m.selected)
