extends RefCounted
## One field patrol per district or independent family. Reinforcements are
## real companies from the local reserve or the neighbouring households.
const Count=preload("res://valley/counts.gd")
const Villages=preload("res://valley/villages.gd")
const World=preload("res://valley/geography.gd")
const Squads=preload("res://valley/squads.gd")
const Routes=preload("res://valley/routes.gd")
const Commanders=preload("res://valley/commanders.gd")
const Occupation=preload("res://valley/occupation.gd")
const Markets=preload("res://valley/markets.gd")
const TRADER:=0
const ENVOY:=1
const PROTECTOR:=2
const CONQUEROR:=3
const ESCORT_RANGE:=32.
const PEACE:=6
const WATCH:=56.
const MIN_GUARD:=100

static func field(m: RefCounted,id: int) -> Dictionary:
	for u: Dictionary in m.forces.values():
		if u.foreign and u.source==id: return u
	return {}

static func local_strength(m: RefCounted,position: Vector2,radius: float) -> int:
	var count:=0
	for u: Dictionary in m.forces.values():
		if not u.foreign and u.id>0 and u.p.distance_to(position)<=radius: count+=m.number(u)
	if not m.realm.lost_camp and m.realm.camp.distance_to(position)<=radius: count+=m.guard
	return count

static func protection(m: RefCounted,id: int) -> bool:
	var land: RefCounted=m.realm.lands
	# Count actual retainers, not the presence of an unguarded wagon.
	return local_strength(m,land.gate(id),ESCORT_RANGE)>=MIN_GUARD

static func deadline(m: RefCounted,id: int) -> int:
	var post: Vector2=m.realm.lands.gate(id)
	var travel:=8
	for u: Dictionary in m.forces.values():
		if not u.foreign and u.id>0 and m.number(u)>=MIN_GUARD:
			travel=mini(travel,ceili(post.distance_to(u.p)*1.65/m.speed(u)))
	# Family camps change pasture. Leave time for at least one change.
	return m.season+maxi(3,travel+2)

static func commitments(m: RefCounted,s: Dictionary) -> String:
	if s.patron<0 or s.protect_due<0: return ""
	if protection(m,s.id):
		s.protect_due=-1
		s.standing=mini(100,s.standing+12)
		return "Обещанная охрана прибыла. Отношения +12."
	if m.season<s.protect_due: return ""
	s.protect_due=-1
	s.patron=-1
	s.standing=maxi(-100,s.standing-22)
	m.realm.authority=maxi(0,m.realm.authority-3)
	return "Защита не пришла. Отношения −22, авторитет −3."

static func can_raid(m: RefCounted,s: Dictionary) -> bool:
	if m.politics.active and m.politics.owner(s.id)==m.politics.state: return false
	if m.politics.active and m.Clauses.has(m,m.politics.state,m.politics.owner(s.id),["safe","pact","truce","defence","military","vassal"]): return false
	if s.war or s.attached or s.occupied or not s.known or s.calm>m.season: return false
	if m.realm.authority>=90: return false
	if s.trade or s.patron>=0 or s.lease>=0 or s.standing>=25: return false
	if s.motive!=CONQUEROR or m.season<3: return false
	var place: Vector2=m.realm.lands.gate(s.id)
	if not m.realm.lost_camp and m.realm.camp.distance_to(place)<WATCH:
		if local_strength(m,m.realm.camp,15.)<200: return true
	for home: int in m.realm.centres():
		if not m.realm.controls(home) or home==9 or m.realm.lands.holds.has(home): continue
		var p: Vector2=m.realm.place(home)
		if p.distance_to(place)>WATCH: continue
		if local_strength(m,p,15.)+Squads.amount(guard(m,home))<100: return true
	return false

static func guard(m: RefCounted,id: int) -> Array:
	return m.stationed(id)

static func warning(m: RefCounted) -> int:
	for s: Dictionary in m.realm.lands.seats.values():
		if s.pressure>0: return s.id
	for s: Dictionary in m.realm.lands.seats.values():
		if s.protect_due>=0 and s.protect_due<=m.season+1: return s.id
	return -1

static func relieve(m: RefCounted,s: Dictionary) -> void:
	if s.pressure>0 and not can_raid(m,s):
		s.pressure=0

static func politics(m: RefCounted,s: Dictionary) -> String:
	var land: RefCounted=m.realm.lands
	var ward:=commitments(m,s)
	if ward: return ward
	if not can_raid(m,s):
		if s.pressure>0:
			s.pressure=0
			return "Опасность миновала. Дозор остался у своих земель."
		return ""
	if s.pressure==0:
		if m.season-land.last_raid<4 and land.last_raid>=0: return ""
		if warning(m)>=0 or not can_field(m,s): return ""
		s.pressure=m.season+1
		return "Угроза набега. Защитите владения или договоритесь в F6."
	if s.pressure<=m.season:
		s.pressure=0
		if not can_field(m,s): return "Набег отменён. Не хватает бойцов."
		s.war=true
		s.standing=-45
		land.last_raid=m.season
		return "Правитель объявил войну. Дозор выступил в поход."
	return ""

static func can_recruit(m: RefCounted,s: Dictionary) -> bool:
	var kin: bool=s.id in World.KIN
	if m.season<maxi(s.battle_turn,s.muster)+3 or s.occupied: return false
	return s.rows.size()>0 and s.treasury>=34 and m.realm.livestock[s.id]>300 and m.realm.population[s.id]>=(400 if kin else 500)

static func can_field(m: RefCounted,s: Dictionary) -> bool:
	return not field(m,s.id).is_empty() or (s.rows.size()>1 and s.share>0.) or can_recruit(m,s)

static func deploy(m: RefCounted,s: Dictionary) -> Dictionary:
	var land: RefCounted=m.realm.lands
	var kin: bool=s.id in World.KIN
	var post: Vector2=land.gate(s.id)
	if m.transit.reason(post): return {}
	var rows: Array=[]
	var share: float=s.share
	if s.rows.size()>=2 and s.share>0.:
		# Leave at least one company on the walls or with the families.
		var take:=2 if s.war and s.motive==CONQUEROR and s.rows.size()>=3 else 1
		for i in take:
			var row: Dictionary=s.rows.back()
			if row.get("ready",0)>m.season: break
			rows.append(s.rows.pop_back())
	elif can_recruit(m,s) and s.rows:
		var count:=100 if kin else 200
		s.treasury-=18 if kin else 24
		m.realm.population[s.id]-=count
		rows=m.rolls.muster(count,0) if kin else m.rolls.muster(0,count)
		if kin: land.tag(rows,s.id)
		s.muster=m.season
		share=0.
	if not rows: return {}
	var unit: Dictionary=m.forces[m.deploy(post,rows,true,share)]
	unit.source=s.id
	unit.captain=Commanders.officer(s.id+2,true)
	return unit

static func transfer(m: RefCounted,id: int) -> void:
	var unit:=field(m,id)
	if not unit: return
	if id in World.CAPITALS:
		m.realm.population[id]+=m.number(unit)
		m.forces.erase(unit.id)
		if m.selected==unit.id: m.choose(-1)
	else:
		unit.foreign=false
		unit.share=0.
		unit.plan={}

static func withdraw(m: RefCounted,s: Dictionary,u: Dictionary) -> void:
	s.rows.append_array(u.rows)
	s.share=0.
	m.forces.erase(u.id)
	if m.selected==u.id: m.choose(-1)

static func casualties(m: RefCounted,id: int,side: Dictionary) -> void:
	if not m.realm.lands.seats.has(id): return
	var s: Dictionary=m.realm.lands.seats[id]
	s.losses+=side.dead+side.captured
	s.battle_turn=m.season

static func watch(m: RefCounted,s: Dictionary) -> Vector2:
	var gate: Vector2=m.realm.lands.gate(s.id)
	if s.id in World.KIN:
		var sign_x:=1. if s.id%2 else -1.
		for offset: Vector2 in [Vector2(sign_x*8,6),Vector2(-sign_x*6,5),Vector2(0,8)]:
			if not m.transit.reason(gate+offset): return gate+offset
		return gate
	if s.motive==PROTECTOR: return gate+Vector2(0,3)
	return World.approach(s.id+1+(floori((m.season+s.id)*.5)%2 if s.motive==TRADER else 0))

# A ruler already at war can interdict a nearby caravan. Prefer a junction
# over a single target. Do not pursue a route that has adequate protection.
static func blockade(m: RefCounted,s: Dictionary,u: Dictionary,reach: float) -> Dictionary:
	var markets: Markets=m.realm.lands.markets
	var links:=markets.manifest(m)
	var anchor: Vector2=m.realm.lands.gate(s.id)
	var best:=-INF
	var pick:={}
	var size: int=m.number(u)
	for leg: Dictionary in links:
		if not leg.line or (leg.why and leg.blocked_by!=u.id): continue
		var p:=Markets.nearest(anchor,leg.line)
		var d:=p.distance_to(anchor)
		if d>reach or m.transit.reason(p): continue
		if Markets.defenders(m,p)>=size: continue
		var prize:=0
		for other: Dictionary in links:
			if not other.line or (other.why and other.blocked_by!=u.id): continue
			if p.distance_to(Markets.nearest(p,other.line))<=Markets.RISK_RADIUS: prize+=other.face
		var score: float=prize*20.-d*.6-u.p.distance_to(p)*.3
		if score>best:
			best=score
			pick={"goal":p,"text":"Дозор перехватывает караваны. "+Markets.name_of(leg.id)+".",
				"unit":-1,"seat":-1,"recall":false}
	return pick

# When a field battle or a direct assault would be wasteful, threaten an
# exposed supply road. A platoon at the entrance can deter the next raid.
static func supplies(m: RefCounted,s: Dictionary,u: Dictionary,reach: float) -> Dictionary:
	var gate: Vector2=m.realm.lands.gate(s.id)
	var best:=-INF
	var pick:={}
	var size: int=m.number(u)
	for seat: int in Villages.CENTRES:
		if not m.realm.controls(seat) or Villages.occupied(m.realm,seat): continue
		for kind: int in [Villages.GRAIN,Villages.CRAFT]:
			var id:=seat+kind
			var goal:=Villages.gates[id]
			var distance:=gate.distance_to(goal)
			if distance>reach or m.transit.reason(goal) or Markets.defenders(m,goal)>=size: continue
			var other:=Villages.raider(m,id)
			if other>0 and other!=u.id: continue
			var score: float=-distance*.35-u.p.distance_to(goal)
			if (s.motive==CONQUEROR)==(kind==Villages.GRAIN): score+=24.
			if other==u.id: score+=16.
			if score<=best: continue
			best=score
			pick={"goal":goal,"text":Villages.names[id]+". "+("Дозор прерывает подвоз зерна." if kind==Villages.GRAIN else "Дозор мешает ремесленникам."),
				"unit":-1,"seat":-1,"recall":false}
	return pick

static func target(m: RefCounted,s: Dictionary,u: Dictionary) -> Dictionary:
	var gate: Vector2=m.realm.lands.gate(s.id)
	var intent:={"goal":gate,"text":"Дозор возвращается к своим.","unit":-1,"seat":-1,"recall":true}
	var size: int=m.number(u)
	if s.occupied or u.get("returning",false) or size<(45 if s.id in World.KIN else 90): return intent
	if not s.war:
		if s.trade or s.pressure or s.patron>=0:
			intent.goal=watch(m,s)
			intent.text="Дозор охраняет окрестности."
			intent.recall=false
		return intent
	intent.recall=false
	intent.goal=watch(m,s) if s.motive==TRADER else gate
	intent.text="Дозор прикрывает подход к воротам." if s.id in World.CAPITALS else "Всадники охраняют кочевье."
	var reach: float=[60.,76.,47.,175.][s.motive]
	var best:=-INF
	var targets: Array=m.forces.values()
	if not m.realm.packed and not m.realm.lost_camp: targets.append(m.home_force())
	for foe: Dictionary in targets:
		if foe.foreign or gate.distance_to(foe.p)>reach: continue
		var strength: int=m.number(foe)
		var advantage: float=size-strength
		if strength>size*(1.15 if s.motive==CONQUEROR else 1.): continue
		var score: float=advantage-1.2*u.p.distance_to(foe.p)
		if foe.p.distance_to(gate)<18.: score+=150.
		if foe.id==0: score+=85.
		if score>best:
			best=score
			intent.goal=foe.p
			intent.unit=foe.id
			intent.text="Войско идёт на ставку хана." if foe.id==0 else "Перехват войска №%d."%foe.id
	for id: int in m.realm.centres():
		if id==9 or not m.realm.controls(id) or m.realm.lands.holds.has(id): continue
		var p: Vector2=m.realm.place(id)
		if gate.distance_to(p)>reach: continue
		var defence: float=Squads.amount(guard(m,id))*(1.25 if id==6 or id in World.CAPITALS else 1.)
		if defence>=size: continue
		var score: float=size-defence-u.p.distance_to(p)*1.3-32.
		if score>best:
			best=score
			intent.unit=-1
			intent.seat=id
			intent.goal=p
			intent.text="Поход на владение хана. "+title(id)+"."
	if intent.unit<0 and intent.seat<0 and s.motive in [TRADER,CONQUEROR]:
		var order:=blockade(m,s,u,reach)
		if order: return order
		order=supplies(m,s,u,reach)
		if order: return order
	return intent

static func title(id: int) -> String:
	if id==6: return "Аккала"
	if id==10: return "Бозтау"
	return World.info[id].title

static func move(m: RefCounted,s: Dictionary,u: Dictionary,motions: Array) -> String:
	if u.share<=.001: return ""
	if Occupation.garrison(m.realm.lands,u.id)>=0: return ""
	var intent:=target(m,s,u)
	if u.p.distance_to(intent.goal)<.01 and intent.unit<0 and intent.seat<0:
		if intent.recall:
			withdraw(m,s,u)
			return "Дозор вернулся в охрану."
		return ""
	var grid: Routes=m.transit
	# A distant patrol has no treaty with Akkala. It cannot inherit the
	# player's temporary passage merely because that player bought a permit.
	var open:=grid.allowed
	if not m.realm.owned: grid.access(false)
	var order:=grid.travel(u.p,intent.goal,m.left(u),m.season%4==3)
	if not order.has("error"):
		order.enemy=-1
		if s.war: m.intercept(order,grid,true)
	grid.access(open)
	if order.has("error"): return ""
	u.p=order.goal
	u.share=maxf(0.,u.share-order.cost/m.speed(u))
	if order.path.size()>1 and (s.war or s.pressure>0):
		order.actor=u.id
		order.foreign=true
		order.mounted=u.horse>0
		motions.append(order)
	if s.war:
		if order.enemy<0 and not order.future: order.enemy=intent.unit
		if order.enemy>=0:
			m.defend(order.enemy,u)
			return "Нападение на Орду." if order.enemy==0 else "Перехвачено войско №%d."%order.enemy
		if intent.seat>=0 and not order.future:
			m.defend_seat(intent.seat,u)
			return "Набег. "+title(intent.seat)+"."
	if not order.future and intent.recall:
		withdraw(m,s,u)
		return "Дозор вернулся в охрану."
	return intent.text if s.war else ""

static func advance(m: RefCounted,id: int,motions: Array,original: Dictionary) -> Dictionary:
	var land: RefCounted=m.realm.lands
	var s: Dictionary=land.seats[id]
	if not m.rivals.active or not s.known or s.attached: return original
	var urgent:=politics(m,s)
	var u:=field(m,id)
	var summoned:=false
	if not u and (s.war or s.pressure or s.trade or s.patron>=0) and not s.occupied:
		u=deploy(m,s)
		summoned=not u.is_empty()
	var detail:=move(m,s,u,motions) if u else ""
	if m.encounter: urgent=detail
	if not urgent and original and not s.war: return original
	if not urgent and summoned and not detail: detail="Собран дозор. Бойцов в поле — %d."%m.number(u)
	var text:=urgent if urgent else detail
	if not text: return original
	if urgent or detail!=s.news: land.announce(m,id,text)
	return {"site":id,"title":title(id),"motive":m.rivals.MOTIVES[s.motive],"reason":text,
		"point":u.p if u and not s.pressure else land.gate(id)}

static func plunder(m: RefCounted,seat: int,raiders: Dictionary) -> String:
	var r: RefCounted=m.realm
	var home: int=raiders.source
	if Occupation.aims(m,seat,raiders): return Occupation.capture(m,seat,raiders)
	var company: Dictionary=r.lands.seats[home]
	# Transfer actual stock. An empty treasury or paddock yields nothing.
	var coin:=mini(12,r.gold)
	var herd:=mini(420,r.livestock[seat])
	r.gold-=coin
	r.accounts.raids+=coin
	r.livestock[seat]-=herd
	company.treasury+=coin
	r.livestock[home]+=herd
	raiders.returning=true
	if seat in World.KIN:
		var ally: Dictionary=r.lands.seats[seat]
		ally.loyalty=maxi(0,ally.loyalty-18)
		r.lands.vigil(m,seat,"Разорено кочевье")
	elif seat==10:
		r.clan.loyalty=maxi(0,r.clan.loyalty-18)
	return "%s. Увели %s и захватили %d золота."%[title(seat),Count.say(herd,Count.HERD_OBJECT),coin]
