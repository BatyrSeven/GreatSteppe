class_name Icons
extends RefCounted

# Drawn on a 32-unit grid, rasterized once at high resolution.
const GLYPHS := {
	"war":'<path d="M5 4l5 2 14 17m-6 1 7-7m-3 5 5 6m0-24-5 2-14 17m6 1-7-7m3 5-5 6M4 4l1 6 14 12M28 4l-1 6-8 7M13 16l-6 6" stroke-width="2.4"/>',
	"shield":'<path d="M16 3Q21 7 27 7l-1 10q-1 6-10 12Q7 23 6 17L5 7q6 0 11-4zM10 15l5 5 8-10" stroke-width="2.7"/>',
	"horse":'<path fill="#ffffff" stroke="none" d="M6 29l3-7 6-5 1-4-7 5-6-2 1-4 8-6-1-5 5 3 5-2-1 4q9 5 9 23z"/><path stroke="#173634" d="M12 10l1 0m5-2q6 6 6 14"/>',
	"foot":'<circle cx="17" cy="5" r="3" fill="white"/><path d="M14 10l-5 7-5 2m11-8 1 8-5 10m7-18 5 5 5-1M16 18l7 5 2 6" stroke-width="4"/>',
	"mixed":'<path d="M2 26l9-13-6 3-3-3 9-9 5 4v18z" fill="white"/><circle cx="24" cy="7" r="3" fill="white"/><path d="M20 16l4-4 5 4m-5-4v8l-4 8m4-8 5 8" stroke-width="3"/>',
	"trade":'<path d="M4 11h23l-6-6M28 21H5l6 6" stroke-width="3"/>',
	"sound":'<path d="M4 12h5l8-7v22l-8-7H4zM21 11q5 5 0 10M25 6q10 10 0 20"/>',
	"split":'<path d="M3 16h6q6 0 8-9h11m-5-5 5 5-5 5M9 16q6 0 8 9h11m-5-5 5 5-5 5"/>',
	"merge":'<path d="M3 6h6q6 0 8 10h11m-6-6 6 6-6 6M3 26h6q6 0 8-10"/>',
	"gold":'<ellipse cx="12" cy="10" rx="9" ry="4"/><path d="M3 10v10q0 4 9 4M3 15q1 4 10 4M21 10v3"/><circle cx="22" cy="21" r="8" fill="#182d2b"/><path d="M22 17l3 4-3 4-3-4z" fill="currentColor"/>',
	"herd":'<path d="M9 12C3 12 1 6 4 3q2 6 9 5h6q7 1 9-5c3 4 1 9-5 9M9 13Q1 11 3 15q2 3 7 2m13-4q8-2 6 2-2 3-7 2M8 10l3 14q5 6 10 0l3-14M11 22q5-4 10 0M12 14l1 1m7-1-1 1M14 24h.1m3.9 0h.1"/>',
	"people":'<circle cx="16" cy="10" r="4"/><circle cx="6" cy="13" r="3"/><circle cx="26" cy="13" r="3"/><path d="M9 26v-3a7 7 0 0114 0v3zM6 25H2v-3q0-5 5-4m19 7h4v-3q0-5-5-4"/>',
	"flag":'<path d="M7 29V4m0 2q6-4 12 0 5 2 10 0l-4 6 4 5q-5 3-11 0-6-3-11 0M4 29h7"/><circle cx="7" cy="3" r="1.6" fill="currentColor"/>',
	"authority":'<path d="M4 10l3 13h18l3-13-7 6-5-10-5 10zM8 27h16M16 2v1M2 6l1 1m27-1-1 1"/><path d="M16 14l2 3-2 3-2-3z" fill="currentColor"/>',
	"season":'<circle cx="16" cy="16" r="7"/><path d="M16 2v4m0 20v4M2 16h4m20 0h4M6 6l3 3m14 14 3 3M6 26l3-3M23 9l3-3"/><circle cx="16" cy="16" r="4" fill="currentColor"/>',
	"spring":'<path d="M16 29V13M16 28Q15 17 3 16q2 11 13 12zm0 0q1-11 13-12-2 11-13 12zM16 15Q7 15 8 4l5 3 3-5 3 5 5-3q1 11-8 11z"/>',
	"autumn":'<path d="M5 28L21 12M9 23C-1 5 22 8 27 3q1 27-18 20M14 19l-1-6M14 19h6"/>',
	"winter":'<path d="M16 2v28M4 9l24 14M4 23L28 9M12 5l4 4 4-4m-8 22 4-4 4 4M5 14l5-2-1-5m14 0-1 5 5 2M5 18l5 2-1 5m14 0-1-5 5-2"/>',
	"menu":'<path d="M5 8h22M5 16h22M5 24h22"/>',
	"help":'<circle cx="16" cy="16" r="12"/><path d="M12 12a4 4 0 118 1q0 2-3 4l-1 2m0 4h.1"/>',
	"plus":'<path d="M6 16h20M16 6v20"/>',"minus":'<path d="M6 16h20"/>',
	"center":'<circle cx="16" cy="16" r="9"/><circle cx="16" cy="16" r="2"/><path d="M16 2v8m0 12v8M2 16h8m12 0h8"/>',
	"map":'<path d="M3 8l9-4 8 4 9-4v20l-9 4-8-4-9 4zM12 4v20m8 4V8"/>',
	"book":'<path d="M16 9Q10 5 3 6v18q7-1 13 3 6-4 13-3V6q-7-1-13 3zM16 9v18M7 12l5 1m-5 4 5 1m8-5 5-1m-5 6 5-1"/>',
	"rise":'<path d="M5 26h22M8 21v-4m7 4v-7m7 7V9M4 13l7-6 3 2 8-7m-6 0h6v5"/>',
	"move":'<path d="M4 28l7-14 17-10-10 18-14 6 12-12"/>',
	"dip":'<path d="M4 28L24 5q7-3 5 5L12 24l-8 4M8 10L22 25M5 5q-4 5-1 10m3 0q4-3 6-1M23 27q-3-1-4-5"/>',
	"next":'<path d="M7 7l9 9-9 9m10-18 9 9-9 9" stroke-width="3"/>',
	"up":'<path d="M6 20l10-10 10 10"/>',"close":'<path d="M7 7l18 18M7 25L25 7"/>',
	"tent":'<path d="M3 17q13-19 26 0v10H3zM3 17h26M13 27v-7h6v7M12 8V5h8v3M3 21h7m12 0h7"/>',
	"city":'<path d="M3 27h26M5 27V7h5v20m12 0V7h5v20M10 14Q16 3 22 14v3H10m4 10v-6h4v6M5 7l2-4 3 4m12 0 2-4 3 4"/>',
	"mount":'<path d="M2 26l12-21 12 21zM19 14l4-5 8 17h-7M9 14l3 2 2-3 3 3 2-2"/>',
	"save":'<path d="M4 4h20l4 4v20H4zM9 4v9h14V4M9 28V17h14v11"/>',
	"load":'<path d="M6 10a12 12 0 11-1 10M4 4v8h8M16 9v8l6 3"/>'
}

static var cache: Dictionary = {}

static func get_icon(id: String) -> Texture2D:
	if not cache.has(id):
		var img := Image.new()
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32" width="224" height="224"><g fill="none" stroke="#ffffff" stroke-linecap="round" stroke-linejoin="round" stroke-width="2.1">' + str(GLYPHS[id]).replace("currentColor","#ffffff") + "</g></svg>"
		img.load_svg_from_string(svg)
		img.generate_mipmaps()
		cache[id] = ImageTexture.create_from_image(img)
	return cache[id]

# Distinct skyline, domes and roofs for each settlement.
static func settlement(i: int) -> Texture2D:
	var key := "city%d"%i
	if cache.has(key): return cache[key]
	var design: Array = {
		3:["#3e756a","#9f4d2f",0,2], 7:["#b64c26","#6b9492",1,1],
		25:["#14868a","#a53924",2,0],30:["#ad4a32","#448482",1,2],
		33:["#157a9a","#24596d",2,2],36:["#1765ae","#04aab2",2,1]
	}[i]
	var roof: String=design[0]
	var accent: String=design[1]
	var shape: int=design[2]
	var towers: int=design[3]
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="384" height="300" viewBox="0 0 64 50"><g stroke="#402813" stroke-linejoin="round" stroke-width="1.7">'
	svg+='<ellipse cx="32" cy="44" rx="30" ry="4.5" fill="#965025"/><path d="M5 42V25h54v17Z" fill="#de9f50"/>'
	for x in [10,54]:
		var y := 18 if towers==0 else (8 if towers==2 or x==10 else 15)
		svg+='<g transform="translate(%d %d)"><path d="M-4 25V5H4v25" fill="#e3ae62"/><path d="M-6 7 0-5 6 7Z" fill="%s"/><path d="M-5 10H5M0 12v5"/></g>' % [x,y,accent]
	for x in [17,47]:
		svg+='<g transform="translate(%d 0)"><path d="M-7 41V25H7v16" fill="#efc476"/><path d="M-7 25q-2-6 7-10 9 4 7 10Z" fill="%s"/></g>'%[x,accent]
	svg+='<path d="M19 42V19H45v23Z" fill="#ffd887"/>'
	var top: String=['M17 20 32 4 47 20Z','M17 20 23 9H41L47 20Z','M18 20Q14 10 32 4 50 10 46 20Z'][shape]
	svg+='<path d="%s" fill="%s"/><path d="M32 1v5M19 24h26M6 32h13m26 0h13"/>'%[top,roof]
	svg+='<path d="M25 43V32q7-10 14 0v11Z" fill="#453328"/><path d="M9 37h7m32 0h7M22 28v11m20-11v11" stroke-width="3"/></g></svg>'
	var img:=Image.new()
	img.load_svg_from_string(svg)
	img.generate_mipmaps()
	cache[key]=ImageTexture.create_from_image(img)
	return cache[key]
