extends RefCounted
## Only troops still controlling the entrance at settlement deny a delivery.
## No separate claim to the village is saved. War, location and allegiance
## also determine the forecast immediately after a move or peace treaty.
const World=preload("res://valley/geography.gd")
const CITY:=6
const RADIUS:=3.
const GRAIN:=1
const CRAFT:=2
const CENTRES:=[CITY,12,15,18,21,24]
static var gates: Dictionary[int,Vector2]={}
static var names: Dictionary[int,String]={}
static var owners: Dictionary[int,int]={}

static func _static_init() -> void:
	var local: Array=JSON.parse_string(FileAccess.get_file_as_string("res://valley/sites.json"))
	for seat: int in CENTRES:
		for offset: int in [GRAIN,CRAFT]:
			var id:=seat+offset
			owners[id]=seat
			if seat==CITY:
				var entry: Array=local[offset].approach
				gates[id]=Vector2(entry[0],entry[1])
				names[id]=local[offset].title
			else:
				gates[id]=World.approach(id)
				names[id]=World.info[id].title

static func harvest(r: RefCounted,seat: int) -> int:
	return 80 if seat==CITY else 80+8*r.lands.seats[seat].level

static func industry(seat: int) -> int:
	return 3 if seat==21 else 2

static func occupied(r: RefCounted,seat: int) -> bool:
	return r.lands.holds.has(seat) or (r.occupied if seat==CITY else r.lands.seats[seat].occupied)

static func at_war(m: RefCounted,seat: int) -> bool:
	return m.war if seat==CITY else m.realm.lands.seats[seat].war

# Compare troops at the same approach. A banner at the walls, a caravan
# or a retreat through neutral land is not a claim on a field or a kiln.
static func raider(m: RefCounted,id: int) -> int:
	if not owners.has(id): return -1
	var seat:=owners[id]
	var ours: bool=m.realm.controls(seat)
	if not ours and not at_war(m,seat): return -1
	var p:=gates[id]
	var lead:=-1
	var largest:=0
	var balance:=0
	for uid: int in m.forces:
		var u: Dictionary=m.forces[uid]
		if uid==0 or u.p.distance_squared_to(p)>RADIUS*RADIUS or u.get("wagon",false): continue
		if u.foreign:
			if ours and not m.hostile(u): continue
			if not ours and u.source!=seat: continue
		var troops: int=m.number(u)
		var attacks: bool=u.foreign if ours else not u.foreign
		if attacks:
			balance+=troops
			if troops>largest:
				largest=troops
				lead=uid
		else:
			balance-=troops
	return lead if balance>0 else -1

static func closed(r: RefCounted,id: int,m: RefCounted=null) -> bool:
	var seat:=owners[id]
	if occupied(r,seat): return true
	# Earlier campaigns can also carry an explicit outage in the valley.
	if seat==CITY and (r.grain_blocked if id==7 else r.craft_blocked): return true
	return m!=null and raider(m,id)>0

static func quote(m: RefCounted,seat: int,line: Dictionary) -> void:
	var cut:=0
	for offset: int in [GRAIN,CRAFT]:
		if closed(m.realm,seat+offset,m): cut|=offset
	if cut: line.cut=cut

static func stopped(line: Dictionary,kind: int) -> bool:
	return bool(line.get("cut",0)&kind)

static func reason(id: int) -> String:
	return "Перекрыть подвоз зерна" if id-owners[id]==GRAIN else "Остановить ремесло"

static func loss(seat: int,cut: int) -> String:
	if cut==(GRAIN|CRAFT): return "Обе деревни отрезаны"
	if cut==GRAIN: return names[seat+GRAIN]+" не поставляет зерно"
	return names[seat+CRAFT]+" не приносит дохода"
