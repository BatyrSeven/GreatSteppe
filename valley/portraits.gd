extends RefCounted
## Garment colours are indices in old save files. Portraits share one square
## texture per cast and a circular shader independent of physical resolution.
const PALETTES:=[
	["#174c50","#4e9f91","#9b3730","#2d1a1b","#e9a766"],
	["#752e2c","#bd5441","#323c44","#55372d","#e0a163"],
	["#28496b","#53859b","#51332a","#918479","#d8985e"],
	["#174d50","#429186","#7a4026","#321f1b","#e9a664"],
	["#813c2c","#c36436","#5c3826","#301e1b","#d58d4e"],
	["#683831","#a04834","#284858","#52352a","#e6a868"],
	["#263c52","#407caa","#3d2a1e","#392421","#da8c50"],
	["#225547","#4baf8d","#994a2f","#321916","#eaa964"],
	["#843924","#bd672f","#583521","#322020","#e49960"]]

const MINIATURE=preload("res://valley/medallion.gdshader")
const LEADERS=preload("res://valley/art/batyrs.png")
const CAPTAINS=preload("res://valley/art/captains.png")
const Commanders=preload("res://valley/commanders.gd")
const ESTATES=preload("res://valley/art/estates.png")
const World=preload("res://valley/geography.gd")
static var frames: Dictionary={}

static func estate(person: Dictionary) -> int:
	var id: Variant=person.get("post",-1)
	if id in World.CAPITALS: return World.CAPITALS.find(id)
	if id in World.KIN: return 5+World.KIN.find(id)
	if person.name=="Арыстан": return 11
	if person.name=="Олжас": return 12
	return -1

static func regular(person: Dictionary) -> int:
	# Officers in older saves carry a name and a tunic palette only.
	# Reserve Asan's original tile for the starting player formation.
	if person.portrait not in [3,4] or person.has("post"): return -1
	if person.portrait==3 and person.name==Commanders.OFFICERS[0]: return -1
	return Commanders.OFFICERS.find(person.name)

static func show(game: Node,parent: Control,person: Dictionary,x: int,y: int,side: int,tint:=Color.WHITE) -> TextureRect:
	var district:=estate(person)
	if district>=0: return medal(game,parent,ESTATES,4,district,x,y,side,tint)
	var duty:=regular(person)
	if duty>=0: return medal(game,parent,CAPTAINS,4,duty,x,y,side,tint)
	return medal(game,parent,LEADERS,3,person.portrait,x,y,side,tint)

static func medal(game: Node,parent: Control,sheet: Texture2D,columns: int,i: int,x: int,y: int,side: int,tint:=Color.WHITE) -> TextureRect:
	var rect: TextureRect=game.art(parent,sheet,x,y,side,side,tint)
	var key:=Vector2i(columns,i)
	if not key in frames:
		var n:=float(columns)
		var frame:=ShaderMaterial.new()
		frame.shader=MINIATURE
		frame.set_shader_parameter("square",Vector4(i%columns/n,floorf(i/n)/n,1./n,1./n))
		frames[key]=frame
	rect.material=frames[key]
	return rect
