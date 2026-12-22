extends RefCounted
## Miniatures drawn in a common 160-unit seal. Portraits are shared by the
## army card, the roll of officers and the battle view at every UI scale.
static var cache: Dictionary={}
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
const BASE:="""<svg xmlns="http://www.w3.org/2000/svg" width="480" height="480" viewBox="0 0 160 160">
<defs>
<linearGradient id="sky" x2="0" y2="1"><stop stop-color="#14252e"/><stop offset="1" stop-color="@LIGHT"/></linearGradient>
<linearGradient id="iron"><stop stop-color="#2d3d43"/><stop offset=".3" stop-color="#a4bbb3"/><stop offset=".55" stop-color="#567076"/><stop offset=".8" stop-color="#1e343c"/><stop offset="1" stop-color="#6d7570"/></linearGradient>
<linearGradient id="gold"><stop stop-color="#a86930"/><stop offset=".33" stop-color="#ffdc85"/><stop offset=".65" stop-color="#d09951"/><stop offset="1" stop-color="#f2ce79"/></linearGradient>
<linearGradient id="skin" x2=".8" y2=".6"><stop stop-color="#ffd08e"/><stop offset=".55" stop-color="@SKIN"/><stop offset="1" stop-color="#ae5537"/></linearGradient>
</defs>
<g stroke-linejoin="round" stroke-linecap="round">
<circle cx="80" cy="80" r="78" fill="#101d22" stroke="url(#gold)" stroke-width="3"/>
<g>
<rect width="160" height="160" fill="url(#sky)"/>
<circle cx="80" cy="70" r="62" fill="none" stroke="#fdcf82" stroke-opacity=".43"/>
<path fill="#f3c774" opacity=".45" d="M1 83l23-18 9 6 16-11 38 34 28-26 11 6 12-14 28 21v29H1Z"/>
<path d="M0 101l25-17 31 13 57 4 29-19 23 13v65H0Z" fill="@DARK"/>
<path d="M33 116Q47 95 42 52h76q-4 36 9 64L80 145Z" fill="#1b1719"/>
<path d="M4 157l14-32q4-8 38-17l4-22h40l5 22q30 8 38 18l14 34Z" fill="@DARK" stroke="#17191b" stroke-width="3"/>
<path d="M60 91h40l3 21-24 27-22-28Z" fill="#8c402b"/>
<path d="M17 126l34-16 17 32-58-4m100-28 31 16 7 14-54 2Z" fill="@LIGHT"/>
<path d="M10 139l43-12 12 33H8m96-33 49 14v19H90Z" fill="url(#iron)" stroke="#15262b" stroke-width="3"/>
<path d="M16 146l40-11m-38 20 41-12m83 2-40-11m38 21-41-12" stroke="#1f2e32" stroke-width="3"/>
<path d="M43 110l11-10 29 39 24-39 14 12-22 51H66Z" fill="@DARK" stroke="url(#gold)" stroke-width="3"/>
<path d="M51 109l32 41 29-43M67 161l16-22" fill="none" stroke="@LIGHT" stroke-width="4"/>
<path d="M80 134l8 8-8 9-8-9Z" fill="url(#gold)"/>
<path d="M50 73q-13-9-8 8t12 12m56-20q14-9 9 8t-12 12" stroke="#4f2a24" stroke-width="2" fill="#c97648"/>
<path d="M49 56L61 37l31-5 19 20-2 36-8 20-16 10H73l-16-11-7-21Z" fill="url(#skin)" stroke="#422521" stroke-width="2"/>
<path d="M83 61l24 4-2 23-12 16-12-5 6-8-6-8Z" fill="#9c422d" opacity=".46"/>
<path d="M51 66l14 3 9 7-11 2-8 6m32-8 9-7 12-3-4 14-7-2Z" fill="#a14b30"/>
<path d="M53 81l17-3 4 9-9 4-9-3Z" fill="#f7bd78"/>
<path d="M90 80l14 2-8 8-8-4Z" fill="#da8750"/>
<path d="M53 69l7-3 14 5-1 4-12-5Zm53-1-8-2-13 5 1 4 12-5Z" fill="@HAIR" stroke="#442622"/>
<path d="M58 75l6-2 7 3-7 2Zm31 1 7-3 6 2-6 3Z" fill="#ffdfae"/>
<g fill="#21181b"><circle cx="65" cy="75" r="2.6"/><circle cx="95" cy="75" r="2.6"/></g>
<path d="M58 74q5-4 14 2m16 0q7-5 14-2" fill="none" stroke="#301e1c" stroke-width="1.9"/>
<path d="M80 74l-6 15 6 2 6-2" fill="#f8bd78" stroke="#884026" stroke-width="1.5"/>
<path d="M72 90l7 3 9-4-2 4-6 2Z" fill="#7a3328"/>
<path d="M72 101q7 4 16 0" fill="none" stroke="#552321" stroke-width="2"/>
"""
const HELM:="""<path d="M77 23Q68 5 102 1L90 8l12 2-16 4-5 13Z" fill="#c24830" stroke="#56232a" stroke-width="2"/>
<path d="M78 14h5l4 13H73Z" fill="url(#gold)"/>
<path d="M40 65q0-30 40-45 39 13 40 45L80 54Z" fill="url(#iron)" stroke="#19262b" stroke-width="2"/>
<path d="M80 21Q60 36 61 54M80 21q19 15 20 33" fill="none" stroke="#203844" stroke-width="3"/>
<path d="M41 60l-3 15 5 30 11 7-5-46 61-3-5 50 12-8 4-45Z" fill="url(#iron)" stroke="#172a30" stroke-width="2"/>
<path d="M39 58q40-21 82 0v11q-39-16-82 0Z" fill="url(#gold)" stroke="#593323" stroke-width="2"/>
<path d="M80 21l4 23 8 8-12 12-12-12 8-8Z" fill="url(#gold)" stroke="#654124" stroke-width="1.4"/>
<path d="M80 45l6 7-6 6-6-6Z" fill="@DARK"/>"""
const CAP:="""<path d="M40 59Q38 37 79 16q39 12 41 41" fill="@DARK" stroke="#2c2321" stroke-width="3"/>
<path d="M45 44Q67 20 79 17L62 47ZM85 19l15 27h-9Z" fill="@LIGHT"/>
<path d="M77 20Q62 34 62 46m21-25 16 24" stroke="url(#gold)" stroke-width="2" fill="none"/>
<path d="M38 76l-4-13 4 1-4-14 4 2 2-9 5 2 3-6 5 1 13-4 4 1 9-4 21 5 5-2 4 5 9 2 2 7 5-1-2 12 4-1-6 16q-42-28-83 0Z" fill="@HAT" stroke="#271b1a" stroke-width="3"/>
<path d="M39 62l4-13-1 11 10-16-4 12 12-15-5 13 11-14-5 14 11-14-4 14 11-16-3 11 10-11-3 13 9-11-1 12 5-9 3 13 3-10 3 12" fill="#ffe4be" opacity=".25"/>
<path d="M79 38l10 10-10 11-10-11Z" fill="url(#gold)"/><circle cx="79" cy="48" r="4" fill="@DARK"/>"""
const WRAP:="""<path d="M40 57q-4-29 36-37 43 3 44 38" fill="@HAT"/>
<path d="M45 73Q27 64 33 48q4-19 28-18 47-18 62 11 11 21-9 33-19-16-69-1Z" fill="#e6c38b" stroke="#493128" stroke-width="3"/>
<path d="M39 60q18-8 27-30l35 10-11 4-45 22m14-9q35 0 54-24l-7 14 17-4-10 15-15-2 15 13Z" fill="#b98557"/>
<path d="M36 52q52-40 74-16-27-9-74 16m2 7q58 1 81-23-10 22-75 30" fill="#ffe6ad"/>
<path d="M47 34l10 8-10 12-9-12Z" fill="url(#gold)"/><circle cx="47" cy="43" r="4" fill="@DARK"/>"""
const BEARD:="""<path d="M50 81q9 27 30 25t30-25l-3 23-10 17-2-5-14 14-12-10-1 4-13-17Z" fill="@HAIR"/>
<path d="M58 96l11 17-6-5 11 13-7-14 13 17-2-12 5 10 10-16-5 5 14-21-6 18 10-14" fill="#291b1d" opacity=".47"/>"""
const MOUSTACHE:="""<path d="M79 95q-6-7-16 3-6 6-11 0 4 10 16 3l11-3Zm2 0q8-7 17 3 6 6 11 0-4 10-16 3l-12-3Z" fill="@HAIR" stroke="#35211c" stroke-width="1"/>"""
const END:="""</g><circle cx="80" cy="80" r="77" fill="none" stroke="#122327" stroke-width="7"/>
<circle cx="80" cy="80" r="77" fill="none" stroke="url(#gold)" stroke-width="3"/>
<circle cx="80" cy="80" r="73" fill="none" stroke="#ffd076" stroke-width="1"/></g></svg>"""

static func get_face(id: int) -> Texture2D:
	if id in cache: return cache[id]
	var drawing:=BASE
	if id in [1,2,4,5,6,8]: drawing+=BEARD
	if id not in [3,7]: drawing+=MOUSTACHE
	if id in [0,4,6]: drawing+=HELM
	elif id==5: drawing+=WRAP
	else: drawing+=CAP
	drawing+=END
	for i in 5:
		drawing=drawing.replace(["@DARK","@LIGHT","@HAT","@HAIR","@SKIN"][i],PALETTES[id][i])
	var img:=Image.new()
	if img.load_svg_from_string(drawing)!=OK: return Icons.get_icon("flag")
	# Cut a circular silhouette even on SVG importers without clipping paths.
	for y in img.get_height():
		var half:=roundi(sqrt(maxf(0.,237.*237.-pow(y-239.5,2.))))
		img.fill_rect(Rect2i(0,y,240-half,1),Color.TRANSPARENT)
		img.fill_rect(Rect2i(240+half,y,240-half,1),Color.TRANSPARENT)
	img.generate_mipmaps()
	cache[id]=ImageTexture.create_from_image(img)
	return cache[id]
