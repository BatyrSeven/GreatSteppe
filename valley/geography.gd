extends RefCounted
## Stable map numbers. A city owns the next two numbers for its villages.
## Seasons, allegiance and the location of a moving camp live in the campaign.
const SOURCE:="res://valley/regions.json"
const CAPITALS:=[12,15,18,21,24]
const KIN:=[27,28,29,30,31,32]
const REGIONS:=["Семиречье","Степь","Западные кочевья"]
const BORDER:=Vector2(335,220)
static var info: Dictionary={}
static var crossings: Array=[]

static func _static_init() -> void:
	var world: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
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
