extends RefCounted
## The same enamel casts appear on the map, in the roster and on the treasury.
const WORLD=preload("res://valley/geography.gd")
const ATLAS=preload("res://valley/art/insignia.png")
enum { AKKALA, TARAZ, SYGANAK, SAURAN, OTRAR, KOKSU,
	CAMP, CLAN, GRAIN, CRAFT, CARAVAN, BRIDGE,
	HORSE, FOOT, MIXED, WAGON, FLAG, PASS,
	GOLD, PEOPLE, HERD, ARMY, AUTHORITY, FORD }
const RESOURCES:=[GOLD,PEOPLE,HERD,ARMY,AUTHORITY]
const SIDE:=240
static var plates: Array[AtlasTexture]=[]

static func _static_init() -> void:
	for i in 24:
		var plate:=AtlasTexture.new()
		plate.atlas=ATLAS
		plate.region=Rect2(Vector2(i%6,floori(i/6.))*SIDE,Vector2.ONE*SIDE)
		plate.filter_clip=true
		plates.append(plate)

static func landmark(id: int) -> int:
	match id:
		0: return BRIDGE
		1: return PASS
		2: return FORD
		6: return AKKALA
		7: return GRAIN
		8: return CRAFT
		9: return CAMP
		10: return CLAN
		11: return CARAVAN
	if id in WORLD.KIN: return CLAN
	if id in WORLD.CAPITALS: return 1+WORLD.CAPITALS.find(id)
	if id>=WORLD.SPAN: return FORD if WORLD.crossings[id-WORLD.SPAN].ford else BRIDGE
	return GRAIN if id%3==1 else CRAFT

static func force(unit: Dictionary) -> int:
	if unit.id==0: return WAGON
	if unit.horse and unit.foot: return MIXED
	return HORSE if unit.horse else FOOT

static func stamp(canvas: Control,index: int,center: Vector2,side: float,fade:=1.) -> void:
	var r:=Rect2((center-Vector2.ONE*side*.5).round(),Vector2.ONE*side)
	var shade:=Rect2(r.position+Vector2(0,1.5),r.size)
	canvas.draw_texture_rect_region(ATLAS,shade,plates[index].region,Color("100d0d",fade*.77))
	canvas.draw_texture_rect_region(ATLAS,r,plates[index].region,Color(Color.WHITE,fade))
