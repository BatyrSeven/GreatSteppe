extends RefCounted
## Stable map numbers. A city owns the next two numbers for its villages.
## Seasons, allegiance and the location of a moving camp live in the campaign.
const SOURCE:="res://valley/regions.json"
const CAPITALS:=[12,15,18,21,24]
const KIN:=[27,28,29,30,31,32]
const REGIONS:=["Семиречье","Степь","Западные кочевья"]
const BORDER:=Vector2(335,220)
const SPAN:=33
const LAST:=38
const PALETTE:=["8f4a2f","744363","365e74","91622b","526433"]
static var info: Dictionary={}
static var grazing: Array=[]
static var roads: Array=[]
static var crossings: Array=[]

static func _static_init() -> void:
	var world: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	grazing=world.grazing
	roads=world.roads
	for d: Dictionary in world.districts:
		var id:=int(d.id)
		info[id]={"title":d.name,"kind":"Столица округа","p":Vector2(d.x,d.z),
			"h":d.h,"land":d.land,"region":d.region,"seat":id,"trait":d.trait,"model":"city"}
		for i in 2:
			var village: Array=d.grain if i==0 else d.craft
			info[id+i+1]={"title":village[0],"kind":"Земледельческая деревня" if i==0 else "Ремесленная деревня",
				"p":Vector2(village[1],village[2]),"h":float(d.h)+(-.2 if i==0 else .2),
				"seat":id,"model":"grain" if i==0 else "craft"}
	for c: Dictionary in world.clans:
		info[int(c.id)]={"title":c.name,"kind":"Кочевье","biy":c.biy,"p":Vector2(c.x,c.z),
			"summer":Vector2(c.sx,c.sz),"zone":int(c.zone),"h":2.75,"seat":int(c.id),"model":"tribe"}
	for span: Array in world.crossings:
		crossings.append({"title":span[0],"a":Vector2(span[1],span[2]),"b":Vector2(span[3],span[4]),"ford":span[5]})

static func point(id: int,summer:=false) -> Vector2:
	return info[id].summer if summer and id in KIN else info[id].p

static func approach(id: int,summer:=false) -> Vector2:
	return point(id,summer)+Vector2(0,6)

static func inside(v: Vector2) -> bool:
	return absf(v.x)<BORDER.x+.5 and absf(v.y)<BORDER.y+.5

# Coordinates across the timber deck in the carpenters' local frame.
static func deck(p: Vector2) -> Vector2:
	if absf(p.x)<6. and absf(p.y)<1.8: return p
	for span: Dictionary in crossings:
		if span.ford: continue
		var delta: Vector2=span.b-span.a
		var q: Vector2=p-(span.a+span.b)*.5
		var pos:=Vector2(q.dot(delta)*10./delta.length_squared(),q.cross(delta)/delta.length())
		if absf(pos.x)<6. and absf(pos.y)<1.8: return pos
	return Vector2.INF

static func atlas_title(target: Vector2,size: float) -> String:
	if size>=282.: return "Великая степь"
	if target.y< -96. and target.x> -158. and target.x<141.: return "Сарыарка"
	if target.x>91.:
		if target.x>255. or (target.x>162. and target.y> -54. and target.y<20.): return "Отроги"
		return "Коксу" if target.y< -19. else "Семиречье"
	if target.x< -46.:
		if target.y< -42. or (target.x< -206. and target.y<7.): return "Запад степи"
		if target.y>101. and target.x> -188.: return "Отрарский путь"
		if target.y>44. or target.x< -280.: return "Сырдарья"
		if target.x< -163.: return "Каратау"
		return "Талас"
	if target.y>98.: return "Предгорья"
	return "Долина Шу"

static func build_sites(sites: Array) -> void:
	var source:={"city":0,"grain":1,"craft":2,"tribe":4}
	for id in range(12,SPAN):
		var row: Dictionary=info[id]
		var spec: Dictionary=sites[source[row.model]].duplicate(true)
		var pos:=point(id)
		var gate:=approach(id)
		spec.title=row.title
		spec.kind=row.kind
		spec.x=pos.x
		spec.y=row.h
		spec.z=pos.y
		spec.approach=[gate.x,gate.y]
		if id in KIN:
			spec.title="Род "+row.title
			spec.info=["Бий  ·  "+row.biy,REGIONS[row.zone],"Летом род уходит на жайлау"]
		elif id in CAPITALS:
			spec.info=[row.land,row.trait,"Деревни  ·  "+info[id+1].title+" и "+info[id+2].title]
			var scale: float=[.44,.60,.55,.59,.51][CAPITALS.find(id)]
			spec.top*=scale/.6
			spec.scale=scale
			if id==12: spec.kind="Торговое поселение"
		else:
			spec.info=["Округ  ·  "+info[row.seat].title,info[row.seat].land,
				"Хлеб для жителей и гарнизона" if row.model=="grain" else "Изделия для местного рынка"]
		sites.append(spec)
	for span: Dictionary in crossings:
		var p: Vector2=(span.a+span.b)*.5
		sites.append({"id":"crossing","title":span.title,"kind":"Брод" if span.ford else "Мост",
			"x":p.x,"z":p.y,"y":0. if span.ford else 1.26,"top":1.5,"w":1.,"d":1.,
			"info":["Расстояние по воде  ·  %d"%span.a.distance_to(span.b),
				"Цена  ·  длина + 8 ОД" if span.ford else "Цена  ·  0,75 ОД за единицу пути",
				"Отряд ждёт на берегу при нехватке ОД"]})

static func marker(id: int) -> bool:
	return id in [6,9,10] or id in CAPITALS or id in KIN

static func color(id: int) -> Color:
	if id==6: return Color("944529")
	if id in CAPITALS: return Color(PALETTE[CAPITALS.find(id)])
	if id in KIN: return Color(["466756","44587e","7b513c"][info[id].zone])
	return Color("10675c")
