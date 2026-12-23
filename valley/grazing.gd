extends RefCounted
## Pasture numbers are saved. Map handles 0..38 already denote valley landmarks,
## seasonal meadows 3..5 and settlement models. Further meadows follow at 39.
const World=preload("res://valley/geography.gd")
const FIRST:=World.LAST+1
const COUNT:=30
const LAST:=FIRST+COUNT-4
const ORIGIN:=Vector2(-24,6.4)
const WINTER_CAMP:=Vector2(46,-13)
const LOCAL:=[Vector4(-25,1,18,15),Vector4(-34,-20,14,8.5),Vector4(53,-20,12,9)]
const TITLES:=["Открытый луг","Жайлау","Зимовка"]
const LEASE:=6
const TERM:=4
const KINDS:={"steppe":"Степной выпас","summer":"Летний выпас","winter":"Укрытие от мороза"}
static var spots: Array=LOCAL.duplicate()
static var names: Array=TITLES.duplicate()
static var centers: Array=[Vector2(-25,-9),Vector2(-34,-20),WINTER_CAMP]
static var capacity: Array=[12000,16000,14000]
static var types: Array=["steppe","summer","winter"]
static var areas: Array=["Долина Шу"]
static var owners: Array=[-1,-1,6]
static var linked: Dictionary={}
static var roads: Array=[]

static func _static_init() -> void:
	for region: Dictionary in World.grazing:
		areas.append(region.area)
		for item: Array in region.sites:
			var id:=int(item[4])
			var kind: String=item[3]
			var index:=names.size()
			if id>=0: linked[id]=index
			owners.append(id)
			names.append(item[0])
			centers.append(Vector2(item[1],item[2]))
			types.append(kind)
			capacity.append({"steppe":14000,"summer":17800,"winter":13200}[kind])
			spots.append(Vector4(item[1],item[2],11.,8.) if index!=3 else Vector4(item[1],item[2],9.,6.))
	for branch: Array in World.roads:
		var path:=Curve2D.new()
		for p: Array in branch: path.add_point(Vector2(p[0],p[1]))
		roads.append(path)

static func handle(i: int) -> int:
	return i+3 if i<3 else FIRST+i-3

static func index(id: int) -> int:
	if id>=FIRST and id<=LAST: return id-FIRST+3
	return id-3 if id in [3,4,5] else -1

static func meadow(p: Vector2) -> int:
	for i in spots.size():
		var v: Vector4=spots[i]
		if absf(p.x-v.x)>v.z or absf(p.y-v.y)>v.w: continue
		if ((p-Vector2(v.x,v.y))/Vector2(v.z,v.w)).length_squared()<=1.: return i
	return -1

static func at_road(p: Vector2,reach: float) -> bool:
	if meadow(p)<3: return false
	for route: Curve2D in roads:
		if p.distance_squared_to(route.get_closest_point(p))<=reach*reach: return true
	return false

static func shelter(i: int) -> bool:
	return i>=0 and i<types.size() and types[i]=="winter"

static func summer(i: int) -> bool:
	return i>=0 and i<types.size() and types[i]=="summer"

static func allowed(r: RefCounted,i: int) -> bool:
	if i<0 or i>=owners.size(): return false
	if i==2: return r.owned or r.grazing_until>=0
	var id: int=owners[i]
	if id<0: return true
	var s: Dictionary=r.lands.seats.get(id,{})
	return s and (s.attached or (s.lease>=0 and not s.war))

static func terminate(m: RefCounted,id: int) -> void:
	var r: RefCounted=m.realm
	var seat: Dictionary=r.lands.seats[id]
	seat.lease=-1
	var field: int=linked.get(id,-1)
	if field<0 or r.lost_camp or r.packed or r.pasture(r.camp)!=field or allowed(r,field): return
	m.fold_camp()
	m.note("Право выпаса утрачено. Орда свернула лагерь у пастбища «"+names[field]+"».")

static func expire(m: RefCounted) -> void:
	for id: int in linked:
		var s: Dictionary=m.realm.lands.seats[id]
		if s.lease>=0 and s.lease<=m.season: terminate(m,id)
