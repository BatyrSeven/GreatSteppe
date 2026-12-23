extends RefCounted
## Each plate retains the painted edges. A few pixels inside the cut keep
## adjacent scenes out of the lower mip levels at 720p.
const CHRONICLE=preload("res://valley/art/dispatches.png")
const CAMPAIGN=preload("res://valley/art/horizons.png")
const BATTLES=preload("res://valley/art/fronts.png")
enum { CARAVAN, PASTURE, HEARTH, COUNCIL, CITY, PASS }
const PICTURES:={
	"axle":CARAVAN, "return":CARAVAN, "spring":PASTURE, "mowing":PASTURE,
	"hungry":HEARTH, "pledge":COUNCIL, "winter":HEARTH, "saddle":PASTURE,
	"artisan":CITY, "strangers":PASS, "debt":COUNCIL, "prisoners":COUNCIL,
	"exchange":CARAVAN, "blades":PASTURE, "chief":COUNCIL, "union":COUNCIL,
	"salt":CARAVAN, "brokenroad":PASS, "warehouse":CITY, "city":CITY,
	"mill":CITY, "occupied":CITY, "reign":COUNCIL, "envoys":COUNCIL,
	"winterled":PASS, "escort":PASS, "road":PASS, "camel":CARAVAN,
	"wellrope":PASTURE, "trace":PASTURE, "felts":HEARTH, "colt":CARAVAN,
	"ditch":CITY, "scales":COUNCIL, "kiln":CITY, "haven":CARAVAN}
static var HORIZONS: Array[AtlasTexture]=[]
static var FRONTS: Array[AtlasTexture]=[]
static var STORIES: Array[AtlasTexture]=[]

static func _static_init() -> void:
	for i in 3:
		var y:=5+341*i
		HORIZONS.append(cut(CAMPAIGN,Rect2(0,y,1536,331)))
		FRONTS.append(cut(BATTLES,Rect2(0,y,1536,331)))
		for x in [4,772]:
			STORIES.append(cut(CHRONICLE,Rect2(x,y,760,331)))

static func cut(sheet: Texture2D,bounds: Rect2) -> AtlasTexture:
	var tile:=AtlasTexture.new()
	tile.atlas=sheet
	tile.region=bounds
	tile.filter_clip=true
	return tile
