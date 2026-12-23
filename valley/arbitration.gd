extends RefCounted
## A local pasture award is not a military pact. It assigns the same field
## to exactly one of two herds in each season, regardless of external wars.
const Land=preload("res://valley/grazing.gd")
const World=Land.World
const Unions=preload("res://valley/unions.gd")

static func parties(m: RefCounted,a: int,b: int) -> Array:
	var first:=a if a in World.KIN else b
	if first not in World.KIN: return []
	var second:=Unions.other(World.info[first].zone,first)
	var ruler: int=m.politics.owner(first)
	if ruler==first or ruler!=m.politics.owner(second): return []
	if a not in [ruler,first,second] or b not in [ruler,first,second]: return []
	return [first,second]

static func judge(m: RefCounted,kin: Array) -> String:
	if kin.size()!=2: return ""
	var council:=Unions.group(m,World.info[kin[0]].zone)
	if council and council.leader in kin:
		return "бий "+m.politics.leader(m,council.leader)
	return "хан "+m.politics.leader(m,m.politics.owner(kin[0]))

static func sites(m: RefCounted,a: int,b: int) -> Array:
	var kin:=parties(m,a,b)
	if not kin: return []
	var ids: Array=[]
	var x: Vector2=m.realm.lands.center(kin[0])
	var y: Vector2=m.realm.lands.center(kin[1])
	var mid:=x.lerp(y,.5)
	for i in range(3,Land.COUNT):
		if Land.owners[i]!=-1 and Land.owners[i] not in kin: continue
		var plot: Vector2=Land.centers[i]
		if maxf(x.distance_to(plot),y.distance_to(plot))>132.: continue
		if not m.realm.lost_camp and not m.realm.packed and m.realm.pasture(m.realm.camp)==i: continue
		ids.append(i)
	ids.sort_custom(func(u: int,v: int) -> bool: return mid.distance_squared_to(Land.centers[u])<mid.distance_squared_to(Land.centers[v]))
	return ids

static func award(m: RefCounted,id: int) -> Dictionary:
	for row: Dictionary in m.politics.ledger:
		if row.kind!="border" or row.has("end") or row.until<=m.season: continue
		if id in [row.get("first",-1),row.get("second",-1)]: return row
	return {}

static func user(m: RefCounted,row: Dictionary) -> int:
	return row.first if (m.season-row.since)%2==0 else row.second

static func plot(m: RefCounted,id: int) -> int:
	if id not in World.KIN: return -1
	var seat: Dictionary=m.realm.lands.seats[id]
	if seat.has("pitch"): return seat.pitch
	if id==m.politics.office: return -1
	var row:=award(m,id)
	if row and user(m,row)==id: return row.site
	# Only the fourth season of a spring lease consumes winter forage.
	if m.season%4==3:
		for lease: Dictionary in m.politics.ledger:
			if lease.get("drive",-1)!=id or lease.has("end") or lease.until!=m.season+1: continue
			if m.politics.owner(id)!=lease.taker or m.realm.livestock[id]>lease.amount: continue
			if not m.Clauses.enemy(m,lease.giver,lease.taker): return lease.site
	return -1

static func permission(m: RefCounted,id: int,field: int) -> String:
	var row:=award(m,id)
	if row and row.site==field:
		if user(m,row)!=id: return "Сейчас пасёт род "+m.politics.title(user(m,row))
		return ""
	if not m.realm.can_graze(field): return "Договоритесь о праве выпаса"
	if field==2 and not (m.realm.owned or m.passage or m.family_pass()): return "Сначала получите пропуск семей"
	for grant: Dictionary in m.Clauses.contracts(m,id,-1,["pasture"]):
		if grant.taker==id and grant.site==field and grant.unit!=-10 and m.realm.livestock[id]>grant.amount:
			return "Стадо превышает предел договора"
	return ""

static func settle(m: RefCounted,row: Dictionary) -> void:
	var kin:=parties(m,row.giver,row.taker)
	if kin.size()!=2: return
	if row.first!=kin.front(): kin.reverse()
	row.second=kin.back()
	row.judge=judge(m,kin)
	for id: int in kin:
		var s: Dictionary=m.realm.lands.seats[id]
		if s.attached: s.loyalty=mini(100,s.loyalty+4)
		if id!=row.first and s.get("pitch",-1)==row.site:
			s.erase("pitch")
			s.summer=false
			m.footprint()
	m.politics.change(m,row.first,row.second,8,"Раздел выпаса")
	m.politics.change(m,row.second,row.first,8,"Раздел выпаса")
	m.politics.record(m,"Спор о выпасе разрешил "+row.judge+". "+Land.names[row.site]+" · сначала "+m.politics.title(row.first)+", затем "+m.politics.title(row.second)+".")
