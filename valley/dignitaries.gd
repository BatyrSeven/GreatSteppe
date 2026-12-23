extends RefCounted
## Static full-length figures and profile medallions use exactly the same painting.
## Each frame has its own alpha bounds, head center and crop size in source pixels.
const SHEETS:=[
	preload("res://valley/art/sovereigns.png"),
	preload("res://valley/art/governors.png"),
	preload("res://valley/art/families.png"),
	preload("res://valley/art/elders.png")]
const FRAME:={
	100:[0, 12,390,202,141,234],101:[0,396,746,570,132,231],
	102:[0,747,1147,939,144,250],6:[0,1155,1526,1335,137,245],
	12:[1,8,399,212,135,240],15:[1,403,756,566,124,233],
	18:[1,767,1142,951,137,249],21:[1,1150,1526,1337,132,232],
	24:[2,20,383,202,138,235],27:[2,386,744,563,144,243],
	28:[2,748,1151,939,141,248],29:[2,1155,1532,1351,132,240],
	30:[3,17,383,205,135,238],31:[3,389,741,563,137,246],
	32:[3,745,1133,945,141,245],10:[3,1136,1528,1330,136,246]}
static var figures: Dictionary={}
static var frames: Dictionary={}
const ACCEPT:="consent"
const REFUSE:="refusal"
const POSITIONS:={
	ACCEPT:[[8,384,739,1142,1526],[10,394,757,1145,1528],[10,373,735,1151,1531],[11,375,739,1107,1525]],
	REFUSE:[[10,388,749,1141,1526],[6,389,744,1133,1526],[12,376,736,1139,1525],[10,378,750,1122,1529]]}

static func _static_init() -> void:
	for id: int in FRAME:
		var f: Array=FRAME[id]
		var atlas:=AtlasTexture.new()
		atlas.atlas=SHEETS[f[0]]
		atlas.region=Rect2(f[1],0,f[2]-f[1],1024)
		atlas.filter_clip=true
		figures[id]=atlas
		var frame:=ShaderMaterial.new()
		frame.shader=preload("res://valley/medallion.gdshader")
		frame.set_shader_parameter("square",Vector4((f[3]-f[5]*.5)/1536.,(f[4]-f[5]*.5)/1024.,f[5]/1536.,f[5]/1024.))
		frames[id]=frame

static func face(game: Node,host: Control,id: int,x: float,y: float,side: float) -> TextureRect:
	var portrait: TextureRect=game.art(host,SHEETS[FRAME[id][0]],x,y,side,side)
	portrait.stretch_mode=TextureRect.STRETCH_SCALE
	portrait.material=frames[id]
	return portrait

static func reaction(id: int,pose: String) -> AtlasTexture:
	if pose not in POSITIONS: return figures[id]
	# Only a receipt needs the extra artwork. Godot releases the sheet when
	# the last speaker leaves the panel. The world map keeps its normal face.
	var f: Array=FRAME[id]
	var column:=floori(float(f[3])/384.)
	var limits: Array=POSITIONS[pose][f[0]]
	var atlas:=AtlasTexture.new()
	atlas.atlas=load(SHEETS[f[0]].resource_path.get_basename()+"-"+pose+".png")
	atlas.region=Rect2(limits[column],0,limits[column+1]-limits[column],1024)
	atlas.filter_clip=true
	return atlas

static func figure(game: Node,host: Control,id: int,x: float,y: float,w: float,h: float,right:=false,pose: String="") -> TextureRect:
	var image: TextureRect=game.art(host,reaction(id,pose),x,y,w,h)
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.flip_h=right
	image.name="Guest" if right else "Host"
	return image
