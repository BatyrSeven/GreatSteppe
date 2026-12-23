extends RefCounted
const SEASON_RANGE:=72.
## A seat is either a mobile family with its own rolls or a district with
## two productive villages. The household ledger still owns all people.
const Villages=preload("res://valley/villages.gd")
const World=preload("res://valley/geography.gd")
const Squads=preload("res://valley/squads.gd")
const Routes=preload("res://valley/routes.gd")
const Commanders=preload("res://valley/commanders.gd")
const SEATS:=[12,15,18,21,24,27,28,29,30,31,32]
const GOVERNORS:=["Баймырза","Хасан","Кайдар","Мансур","Талгат"]
const ALLIANCE:=55
const PAY:=40
const BREAK:=25
const SERVICE:=45
const THRESHOLD:=50
const Grazing=preload("res://valley/grazing.gd")
const Markets=preload("res://valley/markets.gd")
var markets:=Markets.new()
const Councils=preload("res://valley/city_councils.gd")
const Occupation=preload("res://valley/occupation.gd")
var holds: Dictionary={}
const Patrols=preload("res://valley/patrols.gd")
const Unions=preload("res://valley/unions.gd")
var seats: Dictionary={}
var unions: Dictionary={}
var season_paid:=0
var bulletin:=""
var last_raid:=-1

static func name_of(id: int) -> String:
	return World.info[id].title

static func leader(id: int) -> String:
	return World.info[id].biy if id in World.KIN else GOVERNORS[World.CAPITALS.find(id)]

static func tag(rows: Array,id: int) -> void:
	for row: Dictionary in rows: row.clan=id

func seed_households(rolls: Squads,people: Dictionary,herds: Dictionary) -> void:
	for i in SEATS.size():
		var id: int=SEATS[i]
		var town:=id in World.CAPITALS
		var level: int=[1,4,3,4,2,1,1,1,1,1,1][i]
		var rows:=rolls.muster(0,200*(1+floori(level*.5))) if town else rolls.muster(100*(2+(i%2)),0)
		if not town: tag(rows,id)
		people[id]=700+level*400 if town else 1100+(i%3)*180
		herds[id]=1100+level*250 if town else people[id]*2
		seats[id]={"id":id,"level":level,"rows":rows,"share":1.,"treasury":40+12*level,
			"standing":10+(i*13)%25,"loyalty":0,"known":id==12,"attached":false,"summer":false,
			"war":false,"occupied":false,"coerced":false,"trade":false,"deliveries":0,"gift":-1,"lease":-1,
			"visits":0,"envoy":-1,"protect_due":-1,"calm":-1,"pledged":-1,"patron":-1,"escort":-1,"muster":-1,"last_build":-1,"battle_turn":-1,
			"pasture":9800,"winter":11200,"leaving":-1,"pressure":0,"motive":i%4,"losses":0,"news":"","grievance":"","change":""}

func center(id: int) -> Vector2:
	if seats.has(id) and seats[id].has("pitch"): return Grazing.centers[seats[id].pitch]
	if id in World.KIN and seats.has(id): return World.point(id,seats[id].summer)
	return World.point(id)

func gate(id: int) -> Vector2:
	return center(id)+Vector2(0,6)

func hands(id: int) -> bool:
	return seats.has(id) and seats[id].attached

func reserve_count() -> int:
	var amount:=0
	for id: int in seats:
		if hands(id): amount+=Squads.amount(seats[id].rows)
	return amount

func occupy(nav: Routes) -> void:
	for id: int in World.KIN:
		if seats.has(id): nav.reserve_site(center(id),Vector2(5.41,3.84))
	nav.access(nav.allowed)

func nearby(m: RefCounted,id: int,distance:=18.) -> bool:
	var target:=gate(id)
	if not m.realm.lost_camp and m.realm.camp.distance_to(target)<=distance: return true
	for unit: Dictionary in m.forces.values():
		if not unit.foreign and unit.p.distance_to(target)<=distance: return true
	return false

func status(id: int) -> String:
	if id in holds: return "Занято врагом"
	var s: Dictionary=seats[id]
	if s.occupied: return "Занято" if id in World.CAPITALS else "Охрана разбита"
	if s.war: return "Война"
	if s.attached: return "Ваш округ" if id in World.CAPITALS else "Присяга  ·  %d"%s.loyalty
	if s.envoy>=0: return "Послы в пути"
	if s.trade: return "Торговля"
	if not s.known: return "Нет связи"
	if s.pressure>0: return "Угроза набега"
	if s.patron>=0: return "Ждёт защиты" if s.protect_due>=0 else "Под защитой"
	return "Мир"

func service(id: int) -> bool:
	return hands(id) and not holds.has(id) and (id in World.CAPITALS or seats[id].loyalty>=SERVICE or unions.has(World.info[id].zone))

func relation(id: int) -> int:
	var s: Dictionary=seats[id]
	return s.loyalty if s.attached and id in World.KIN else s.standing

func envoy_time(m: RefCounted,id: int) -> int:
	var closest:=600.
	for seat: int in m.realm.centres():
		if m.realm.controls(seat): closest=minf(closest,m.realm.place(seat).distance_to(gate(id)))
	return clampi(ceili(closest/115.),1,5)

func gift_cost(id: int) -> int:
	return 9 if id in World.KIN else 12

func attach_cost(id: int) -> int:
	return 18+6*seats[id].level if id in World.CAPITALS else 0

func oath_value(id: int) -> int:
	var s: Dictionary=seats[id]
	return 32 if s.occupied else clampi(35+floori(s.standing*.5),45,85)

func has_consent(m: RefCounted,id: int) -> bool:
	var s: Dictionary=seats[id]
	return not s.war and s.known and s.standing>=ALLIANCE and m.realm.authority>=THRESHOLD

func cost(id: int,action: String) -> int:
	match action:
		"envoy": return 6
		"graze": return Grazing.LEASE
		"gift": return gift_cost(id)
		"annex": return attach_cost(id)
		"peace": return 0 if seats[id].occupied else (Occupation.RANSOM if Occupation.held_by(self,id)>=0 else 10)
		"protect": return 8
		"build": return 18+10*seats[id].level
		"hire": return 18 if id in World.KIN else 24
		"relief": return 10
	return 0

func error(m: RefCounted,id: int,action: String) -> String:
	if not seats.has(id): return "Неизвестное владение"
	if m.ending or m.encounter or m.court.pending or m.meetings or m.realm.defeated: return "Сначала завершите текущее действие"
	var r: RefCounted=m.realm
	var s: Dictionary=seats[id]
	var kin:=id in World.KIN
	var now: int=m.season
	if holds.has(id): return "Сначала освободите город"
	if action!="envoy" and not s.known: return "Отправьте послов или подведите войско"
	if s.war and action not in ["peace","annex","submit","cede"]: return "Сначала заключите мир"
	if s.attached and action not in ["gift","build","hire","relief","release","rest"]: return "Уже в составе ханства"
	match action:
		"envoy":
			if s.known: return "Связь уже установлена"
			if s.envoy>=0: return "Послы уже в пути"
		"graze":
			if not Grazing.linked.has(id): return "Здесь нет свободной стоянки"
			if s.standing<20: return "Нужны отношения 20"
			if s.lease>now+1: return "До конца сезона «"+m.calendar(s.lease-1)+"»"
		"gift":
			if s.attached and not kin: return "Округ под вашим управлением"
			if s.gift==now: return "Уже одарили в этом сезоне"
			if relation(id)>=100: return "Доверие уже наивысшее"
		"relief":
			if not kin or not s.attached: return "Нужна присяга рода"
			if s.gift==now: return "Помощь уже оказана"
		"trade":
			if s.trade: return "Торговый договор уже действует"
			if s.standing<25: return "Нужны отношения 25"
		"stop":
			if not s.trade: return "Нет договора"
		"protect":
			if not kin or s.patron>=0: return "У рода уже есть покровитель"
			if s.standing<25: return "Нужны отношения 25"
		"oath":
			if not kin: return "К присяге призывают роды"
			if not has_consent(m,id): return "Нужны отношения 55 и авторитет 50"
			if s.protect_due>=0 and not Patrols.protection(m,id): return "Пришлите 100 бойцов к ставке рода"
		"war":
			if s.war: return "Уже в состоянии войны"
		"peace":
			if not s.war: return "Мир уже заключён"
		"cede":
			if not s.war or Occupation.held_by(self,id)<0: return "Нет занятого города"
		"annex","submit":
			if not s.occupied or not s.war: return "Нужна победа у ворот"
			if (action=="submit")!=kin: return "Выберите условия для этого уклада"
			if not nearby(m,id,10.): return "Нужно удержать место войском"
		"build":
			if kin or not s.attached: return "Нужен собственный округ"
			if r.deserted(id): return "Нужно 100 мирных жителей"
			if s.level>=10: return "Наивысший уровень города"
			if s.last_build==now: return "В этом сезоне уже строили"
		"hire":
			if not service(id): return "Нужна присяга и преданность 45"
			if s.muster==now: return "Уже набрали отряд"
			if r.population[id]<(200 if kin else 300): return "Оставьте 100 мирных жителей"
		"release":
			if not kin or not s.attached: return "Нет присяги"
			if r.support(id)<0: return "Это последняя свободная Орда"
		"rest":
			if not kin or not s.attached: return "Нужна присяга рода"
			if s.escort>now: return "Передышка уже действует"
		_: return "Неизвестное действие"
	if r.gold<cost(id,action): return "Недостаточно золота"
	return ""

func announce(m: RefCounted,id: int,detail: String) -> void:
	var s: Dictionary=seats[id]
	s.news=detail
	bulletin=name_of(id)+". "+detail
	m.note(bulletin)

func present(m: RefCounted,id: int) -> void:
	var s: Dictionary=seats[id]
	if s.known: return
	s.known=true
	s.envoy=-1
	s.standing=mini(100,s.standing+12)
	announce(m,id,"Установлена связь. Отношения %+d."%s.standing)

func act(m: RefCounted,id: int,action: String) -> bool:
	var why:=error(m,id,action)
	if why:
		m.message=why
		return false
	var s: Dictionary=seats[id]
	var r: RefCounted=m.realm
	var kin:=id in World.KIN
	var price:=cost(id,action)
	var now: int=m.season
	r.gold-=price
	if action not in ["build","hire","graze"]: season_paid+=price
	match action:
		"envoy":
			s.envoy=now+envoy_time(m,id)
			announce(m,id,"Послы прибудут в сезон «"+m.calendar(s.envoy)+"».")
		"graze":
			s.lease=maxi(now,s.lease)+Grazing.TERM
			r.rent_paid+=price
			s.treasury+=price
			announce(m,id,"Выпас у пастбища «%s» оплачен до конца сезона «%s»."%[Grazing.names[Grazing.linked[id]],m.calendar(s.lease-1)])
		"gift","relief":
			s.gift=now
			if action=="relief":
				r.livestock[id]+=500
				s.loyalty=mini(100,s.loyalty+12)
				announce(m,id,"Куплено 500 голов. Преданность +12.")
			else:
				s.treasury+=price
				if s.attached: s.loyalty=mini(100,s.loyalty+18)
				else: s.standing=mini(100,s.standing+18)
				announce(m,id,"Дар принят. Доверие %d."%relation(id))
			if s.loyalty>=BREAK:
				s.leaving=-1
				s.grievance=""
		"trade":
			s.trade=true
			s.standing=mini(100,s.standing+5)
			announce(m,id,"Караваны выйдут в путь после расчёта сезона.")
		"stop":
			s.trade=false
			s.standing=maxi(-100,s.standing-8)
			announce(m,id,"Торговый договор расторгнут.")
		"protect":
			s.patron=9
			s.protect_due=Patrols.deadline(m,id)
			s.standing=mini(100,s.standing+14)
			announce(m,id,"Пришлите не менее 100 бойцов в радиусе 32 от кочевья. Последний сезон — "+m.calendar(s.protect_due).to_lower()+".")
		"oath","annex","submit":
			m.cancel_attacks(id)
			Patrols.transfer(m,id)
			if action=="annex":
				# Defenders return to their households. The invader must leave a guard.
				r.population[id]+=Squads.amount(s.rows)
				s.rows=[]
			s.loyalty=oath_value(id) if kin else Councils.CONQUEST
			s.grievance=""
			s.change=""
			s.coerced=kin and s.occupied
			s.lease=-1
			s.attached=true
			s.war=false
			s.occupied=false
			s.trade=false
			s.patron=-1
			s.protect_due=-1
			s.pledged=now
			s.leaving=-1
			s.standing=maxi(s.standing,20)
			r.authority=clampi(r.authority+(2 if action=="oath" else -2),0,100)
			announce(m,id,"Род присягнул хану. Преданность %d."%s.loyalty if kin else "Мир подписан. Округ вошёл в ханство.")
		"war":
			s.war=true
			Grazing.terminate(m,id)
			s.trade=false
			s.standing=-60
			s.patron=-1
			s.protect_due=-1
			r.authority=maxi(0,r.authority-5)
			announce(m,id,"Война объявлена. Выберите войско и укажите цель ПКМ.")
		"cede":
			Occupation.release(m,Occupation.held_by(self,id))
		"peace":
			Occupation.truce(m,id)
			m.cancel_attacks(id)
			s.war=false
			s.occupied=false
			s.treasury+=price
			s.standing=0
			s.calm=now+Patrols.PEACE
			announce(m,id,"Заключён мир. Независимость сохранена.")
		"build":
			s.last_build=now
			s.level+=1
			r.construction_cost+=price
			announce(m,id,"Город расширен до уровня %d."%s.level)
		"hire":
			s.muster=now
			r.recruitment_cost+=price
			var refund: int=m.politics.equip(m)
			var rows: Array=m.rolls.muster(100,0) if kin else m.rolls.muster(0,200)
			if kin: tag(rows,id)
			for row: Dictionary in rows: row.ready=now+1
			s.rows.append_array(rows)
			r.population[id]-=100 if kin else 200
			announce(m,id,"Найм −%d, снаряжение +%d. Итог −%d золота."%[price,refund,price-refund] if refund else "Отряд будет готов в следующем сезоне.")
		"rest":
			s.escort=now+4
			s.loyalty=mini(100,s.loyalty+8)
			if s.loyalty>=BREAK:
				s.leaving=-1
				s.grievance=""
			announce(m,id,"На год освобождены от выплат. Преданность +8.")
		"release":
			release(m,id,true)
	Patrols.relieve(m,s)
	m.measure()
	return true

static func recall(rows: Array,id: int,home: Array) -> Array:
	var stay: Array=[]
	for row: Dictionary in rows:
		if row.get("clan",-1)==id: home.append(row)
		else: stay.append(row)
	return stay

func release(m: RefCounted,id: int,agreed:=false) -> bool:
	var r: RefCounted=m.realm
	var alternative: int=r.support(id)
	if alternative<0 or not hands(id) or id not in World.KIN: return false
	var s: Dictionary=seats[id]
	var home: Array=[]
	var guests:=recall(s.rows,id,home)
	s.attached=false
	Grazing.terminate(m,id)
	s.standing=25 if agreed else -10
	s.leaving=-1
	s.loyalty=0
	s.pledged=-1
	s.war=s.coerced and not agreed
	s.coerced=false
	s.escort=-1
	unions.erase(World.info[id].zone)
	for other: int in seats:
		if other!=id: seats[other].rows=recall(seats[other].rows,id,home)
	m.reserve=recall(m.reserve,id,home)
	r.kin=recall(r.kin,id,home)
	r.garrison=recall(r.garrison,id,home)
	if m.forces.has(0): Squads.assign_rows(m.forces[0],m.reserve)
	for uid: int in m.forces.keys():
		var unit: Dictionary=m.forces[uid]
		if unit.foreign or uid==0: continue
		Squads.assign_rows(unit,recall(unit.rows,id,home))
		if unit.source==id: unit.source=alternative
		if unit.plan.get("site",-1)==id: unit.plan={}
		if unit.rows.is_empty():
			if m.freight.assigned(uid): m.freight.cancel(m,true)
			m.forces.erase(uid)
	if guests:
		var group: int=m.deploy(gate(id),guests,false,0.)
		m.forces[group].source=alternative
	s.rows=home
	var reason: String="" if agreed else (s.grievance+". " if s.grievance else "Совет отказался продлевать присягу. ")
	s.grievance="" if agreed else reason+("После подчинения род восстал." if s.war else "Семьи отозвали присягу.")
	announce(m,id,s.grievance+" Отозвано бойцов — %d."%Squads.amount(home) if not agreed else "Хан разрешил уход. Отозвано бойцов — %d."%Squads.amount(home))
	m.choose(m.selected)
	return true

func before_orders(m: RefCounted) -> void:
	Unions.before_orders(m)
	for id: int in World.KIN:
		var s: Dictionary=seats[id]
		if s.leaving>=0 and s.leaving<=m.season and s.loyalty<BREAK: release(m,id)

func trade_due(m: RefCounted,id: int) -> int:
	return markets.quote(m,id).amount

func has_market() -> bool:
	for id: int in World.CAPITALS:
		if hands(id): return true
	return false

func quote(m: RefCounted,id: int,herd: int,line: Dictionary) -> void:
	var s: Dictionary=seats[id]
	line.title=name_of(id)
	if id in World.CAPITALS:
		Villages.quote(m,id,line)
		if m.realm.deserted(id) or Villages.occupied(m.realm,id): return
		line.taxes=1+floori(line.people/600.)+s.level
		if not Villages.stopped(line,Villages.CRAFT): line.crafts=Villages.industry(id)
		line.market=2*s.level
		line.trade=2 if m.freight.checkpoint(m).is_empty() else 0
		if Villages.stopped(line,Villages.GRAIN): return
		line.rate=2
		line.growth=mini(maxi(0,1000*s.level-herd),roundi(herd*.02))
		return
	var zone: int=World.info[id].zone
	var delegated:=unions.has(zone)
	var tax:=2 if delegated else 3
	if s.loyalty>=PAY and s.escort<=m.season: line.taxes=tax
	var seasonal: int=m.season%4
	var stock: int=s.pasture if s.summer else s.winter
	var rate: int=[8,12 if s.summer else 4,4,-8 if s.summer else 0][seasonal]
	line.rate=rate
	line.growth=m.Economy.graze(herd,rate,herd,stock)

func feed_reserve(m: RefCounted,id: int,fields: Array=[]) -> void:
	var s: Dictionary=seats[id]
	var r: RefCounted=m.realm
	var kin:=id in World.KIN
	var mouths: int=r.population[id]
	var herd: int=r.livestock[id]
	var summary:={"people":mouths,"taxes":0,"market":0,"crafts":0,"growth":0,"trade":0}
	quote(m,id,herd,summary)
	if kin and fields and m.politics.active:
		var plot: int=m.Clauses.Arbitration.plot(m,id)
		if plot>=0:
			var field: Dictionary=fields[plot]
			summary.growth=m.Economy.graze(herd,field.rate,field.demand,field.stock)
	var patrol:=Patrols.field(m,id)
	var guard: Dictionary=m.Economy.formation("",id,[],s.rows)
	if patrol:
		var cost: Dictionary=m.Economy.formation("",id,[],patrol.rows)
		guard.gold+=cost.gold
		guard.food+=cost.food
	# The independent treasury's original three coins include craft sales.
	var gain: int=0 if r.deserted(id) or s.occupied else (3+summary.market if not kin else 4)
	if gain and Villages.stopped(summary,Villages.CRAFT): gain-=Villages.industry(id)
	var farm_open:=not Villages.stopped(summary,Villages.GRAIN)
	# Bread offsets current consumption only, just as in the khan's ledger.
	var demand: int=ceili(mouths*36/1000.)+guard.food
	var harvest:=mini(demand,Villages.harvest(r,id)) if not kin and farm_open else 0
	var left: int=herd+summary.growth+harvest-demand
	var paid: bool=s.treasury+gain>=guard.gold
	s.treasury=clampi(s.treasury+gain-guard.gold,0,5000)
	if left<0 and s.treasury>=12:
		s.treasury-=12
		left+=500
	r.livestock[id]=clampi(left,0,7000 if kin else 1400*s.level)
	var growth:=ceili(mouths*.004) if not s.occupied and mouths<1900+300*s.level else 0
	if r.deserted(id):
		if farm_open and not s.occupied and paid and left>=0: r.population[id]=mini(r.MIN_RESIDENTS,mouths+r.ARRIVALS)
	else:
		r.population[id]=maxi(100,mouths+growth if left>=0 else floori(mouths*.96))
	if left<0 or (r.deserted(id) and not paid):
		m.Economy.attrition(s.rows)
		if patrol:
			m.Economy.attrition(patrol.rows)
			Squads.assign_rows(patrol,patrol.rows)
			if not patrol.rows: m.forces.erase(patrol.id)
	var size:=Squads.amount(s.rows)+(Squads.amount(patrol.rows) if patrol else 0)
	var goal:=300 if kin else (1+floori(s.level*.5))*200
	var group_size:=100 if kin else 200
	if s.occupied or size+group_size>goal or m.season<=maxi(s.muster,s.battle_turn)+2: return
	if s.treasury>=24 and r.population[id]>group_size+250 and left>200:
		var recruits: Array=m.rolls.muster(group_size,0) if kin else m.rolls.muster(0,group_size)
		if kin: tag(recruits,id)
		s.rows.append_array(recruits)
		s.treasury-=24
		r.population[id]-=group_size
		s.muster=m.season

func settle(m: RefCounted,report: Dictionary) -> void:
	var delivered: Dictionary={}
	for contract: Dictionary in report.get("links",[]):
		if contract.amount>0: delivered[contract.id]=true
	for id: int in seats:
		var s: Dictionary=seats[id]
		s.share=1.
		if not m.rivals.active and not s.attached and not s.trade and not s.war: continue
		if s.trade and delivered.has(id):
			s.deliveries+=1
			s.standing=mini(100,s.standing+3)
			s.treasury=mini(5000,s.treasury+2)
		if not s.attached:
			feed_reserve(m,id,report.pastures)
			if s.occupied and not nearby(m,id,10.):
				s.occupied=false
				announce(m,id,"Ханское войско ушло. Снята оккупация.")
		if id not in World.KIN: continue
		var replenished:=0 if m.season%4==2 else 3100
		var herd: int=m.realm.livestock[id]
		if m.politics.active and m.Clauses.Arbitration.plot(m,id)>=0: herd=0
		s.pasture=mini(9800,maxi(0,s.pasture-(herd if s.summer else 0))+replenished)
		s.winter=mini(11200,maxi(0,s.winter-(0 if s.summer else herd))+replenished)
		if not s.attached: continue
		var crisis:=false
		for line: Dictionary in report.sites:
			if line.id==id: crisis=line.crisis
		var authority: int=report.authority
		var changes:=PackedStringArray()
		var base: int=-14 if crisis else (2 if authority>=60 else -3 if authority<45 else 0)
		var zone: int=World.info[id].zone
		if base: changes.append("Голод −14" if crisis else "Авторитет %d (%+d)"%[authority,base])
		if s.coerced and m.season<s.pledged+8:
			changes.append("Подчинение −3")
			base-=3
		if s.escort>m.season:
			changes.append("Передышка +2")
			base+=2
		if unions.has(zone):
			changes.append("Жуз +1")
			base+=1
		if m.season%4==3 and s.summer:
			changes.append("Зима в горах −9")
			base-=9
		var before: int=s.loyalty
		s.loyalty=clampi(before+base,0,100)
		s.change="%d → %d"%[before,s.loyalty]+("   ·   "+"   ·   ".join(changes) if changes else "")
		vigil(m,id,s.change if changes else "Преданность ниже 25")
	Unions.season(m)

func vigil(m: RefCounted,id: int,cause: String) -> void:
	var s: Dictionary=seats[id]
	if s.loyalty<BREAK and s.leaving<0 and m.realm.support(id)>=0:
		s.leaving=m.season+1
		s.grievance=cause
		announce(m,id,cause+". Ответьте до конца следующего сезона в F6.")
	if s.loyalty>=BREAK:
		s.leaving=-1
		s.grievance=""

func danger(m: RefCounted) -> int:
	var split:=Unions.danger(m)
	if split>=0: return split
	for id: int in World.KIN:
		var s: Dictionary=seats[id]
		if s.leaving>=0 and s.leaving<=m.season and s.loyalty<BREAK and m.realm.support(id)>=0:
			return id
	return -1

func leave_warning(m: RefCounted) -> String:
	var id:=danger(m)
	if id>=0 and id==Unions.danger(m): return "Бий "+leader(id)+" грозит расколом. Уладьте спор на вкладке «Жузы» в F6."
	return name_of(id)+" готовы уйти. Помощь или передышка до конца сезона в F6." if id>=0 else ""

func approach(m: RefCounted,id: int) -> Dictionary:
	var s: Dictionary=seats[id]
	if s.occupied or s.war: return {}
	var summer: bool=m.season%4 in [0,1]
	if s.summer==summer: return {}
	var destination:=World.point(id,summer)
	for u: Dictionary in m.forces.values():
		var diff: Vector2=(u.p-destination).abs()
		if diff.x<6. and diff.y<4.5: return {}
	if not m.realm.lost_camp and m.realm.camp.distance_to(destination)<15.: return {}
	m.migration.prepare(m)
	var nav: Routes=m.migration.mesh
	var travel:=nav.travel(center(id),destination,SEASON_RANGE,m.season%4==3)
	if travel.has("error") or travel.future.size()>0: return {}
	s.summer=summer
	m.footprint()
	return travel

func advance(m: RefCounted,id: int) -> Dictionary:
	var s: Dictionary=seats[id]
	if not m.rivals.active and s.envoy<0 and not s.attached and not s.trade: return {}
	var news:=""
	if not s.known and (nearby(m,id) or (s.envoy>=0 and s.envoy<=m.season+1)):
		present(m,id)
		news=s.news
	var shift: Dictionary={}
	if id in World.KIN:
		if not (m.politics.active and m.politics.office==id): shift=approach(m,id)
		if shift and (s.attached or nearby(m,id,54.)) and not news and not unions.has(World.info[id].zone):
			news="Род перешёл на летнее пастбище." if s.summer else "Обоз прибыл на зимнюю стоянку."
			s.news=news
	elif s.trade and s.deliveries==0 and trade_due(m,id)>0:
		news="Первый караван в пути. Ожидается +%d."%trade_due(m,id)
		s.news=news
	if not news: return {}
	return {"site":id,"point":center(id),"title":name_of(id),"motive":"Кочёвка" if shift else "Посольство",
		"reason":news,"path":shift.get("path",PackedVector2Array())}

func capture(m: RefCounted,id: int,report: Dictionary) -> String:
	var s: Dictionary=seats[id]
	s.share=0.
	s.battle_turn=m.season
	s.occupied=report.won
	if report.won: Occupation.truce(m,id)
	s.rows=report.theirs.survivors
	s.losses+=report.theirs.dead+report.theirs.captured
	var name:=name_of(id)
	if not report.won: return name+". Защитники удержали позиции."
	if id in World.KIN: return name+". Охрана отступила. Условия подчинения в F6."
	return name+". Город занят. Удерживайте ворота до подписания мира в F6."
