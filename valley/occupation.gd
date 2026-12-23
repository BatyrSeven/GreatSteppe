extends RefCounted
## Owning a city and holding its gates are separate. The conqueror must keep
## an actual banner at the gate until terms are accepted or the town yields.
const World=preload("res://valley/geography.gd")
const CITY:=6
const TERM:=2
const RANSOM:=34
const CONQUEROR:=3

static func title(id: int) -> String:
	return "Аккала" if id==CITY else World.info[id].title

static func held_by(land: RefCounted,aggressor: int) -> int:
	for seat: int in land.holds:
		if land.holds[seat].source==aggressor: return seat
	return -1

static func first(land: RefCounted) -> int:
	var choice:=-1
	for seat: int in land.holds:
		if choice<0 or land.holds[seat].due<land.holds[choice].due: choice=seat
	return choice

static func garrison(land: RefCounted,uid: int) -> int:
	for seat: int in land.holds:
		if land.holds[seat].unit==uid: return seat
	return -1

static func aims(m: RefCounted,id: int,u: Dictionary) -> bool:
	var land: RefCounted=m.realm.lands
	if id!=CITY and id not in World.CAPITALS: return false
	if u.source not in World.CAPITALS or not m.realm.controls(id) or id in land.holds: return false
	var s: Dictionary=land.seats[u.source]
	return s.motive==CONQUEROR and s.war and not s.occupied and held_by(land,s.id)<0

static func capture(m: RefCounted,id: int,u: Dictionary) -> String:
	var land: RefCounted=m.realm.lands
	u.share=0.
	u.plan={}
	u.p=m.realm.place(id)
	m.leaders.posts.erase(id)
	land.holds[id]={"source":u.source,"unit":u.id,"due":m.season+TERM}
	var msg: String="Враг занял город %s. Освободите его или заключите мир до конца сезона «%s»."%[title(id),m.calendar(m.season+TERM)]
	land.announce(m,u.source,msg)
	return msg

static func lift(m: RefCounted,id: int) -> String:
	var land: RefCounted=m.realm.lands
	if not land.holds.has(id): return ""
	var front: Dictionary=land.holds[id]
	var unit: Dictionary=m.forces.get(front.unit,{})
	if unit: unit.returning=true
	land.holds.erase(id)
	var msg:=title(id)+". Город освобождён. Поставьте гарнизон у ворот."
	m.note(msg)
	return msg

static func truce(m: RefCounted,aggressor: int) -> void:
	var land: RefCounted=m.realm.lands
	var id:=held_by(land,aggressor)
	if id>=0: lift(m,id)

static func release(m: RefCounted,id: int) -> void:
	var r: RefCounted=m.realm
	var land: RefCounted=r.lands
	var front: Dictionary=land.holds[id]
	var unit: Dictionary=m.forces.get(front.unit,{})
	if unit: unit.returning=true
	land.holds.erase(id)
	var claimant: Dictionary=land.seats[front.source]
	m.cancel_attacks(front.source)
	claimant.war=false
	claimant.standing=0
	claimant.calm=m.season+m.Patrols.PEACE
	var p: RefCounted=m.politics
	var victor: int=p.owner(front.source)
	if p.active and p.local and id==p.office and victor in p.STATES and victor!=p.state:
		p.mandate.choice=id
		p.mandate.patron=victor
		p.mandate.seized=true
		r.authority=maxi(0,r.authority-6)
		p.record(m,title(id)+". "+p.title(victor)+" предлагает сохранить должность и платить подати новому хану. При отказе поход завершится.")
		return
	independence(m,id,r.support(id))
	r.authority=maxi(0,r.authority-6)
	var result:=title(id)+". По условиям мира городской совет восстановил независимость. Авторитет −6."
	if r.defeated: result+=" У ханства не осталось владений."
	land.announce(m,front.source,result)

static func independence(m: RefCounted,id: int,supplier: int) -> void:
	var r: RefCounted=m.realm
	var land: RefCounted=r.lands
	m.leaders.posts.erase(id)
	r.tax_orders.erase(id)
	if id==CITY:
		r.city_loyalty=m.Councils.ESTABLISHED
		r.owned=false
		m.accords.status=m.Treaties.WHITE
		m.accords.governor=""
		m.accords.standing=0
		m.accords.deliveries=0
		m.accords.trade=false
		m.accords.pass_until=m.season+1
		m.accords.alliance_until=-1
		if not r.lost_camp and not r.packed and r.pasture(r.camp)==2: m.fold_camp()
		m.sync_access()
	else:
		var town: Dictionary=land.seats[id]
		town.attached=false
		town.loyalty=0
		town.pledged=-1
		town.standing=0
		town.calm=m.season+m.Patrols.PEACE
		town.battle_turn=m.season
		m.Homes.Grazing.terminate(m,id)
	for u: Dictionary in m.forces.values():
		if u.foreign: continue
		if u.plan.get("site",-1)==id: u.plan={}
		if u.plan.get("supply",-1)==id: u.plan.supply=-1
		if u.get("pending_source",-1)==id: u.erase("pending_source")
		if u.source==id and supplier>=0: u.source=supplier

static func check(m: RefCounted,deadline:=false) -> void:
	var land: RefCounted=m.realm.lands
	for id: int in land.holds.keys():
		var siege: Dictionary=land.holds[id]
		var s: Dictionary=land.seats[siege.source]
		var u: Dictionary=m.forces.get(siege.unit,{})
		if not u or s.occupied or not s.war or u.p.distance_to(m.realm.place(id))>1.:
			lift(m,id)
		elif deadline and siege.due<=m.season:
			release(m,id)
