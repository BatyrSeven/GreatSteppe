class_name Atlas
extends Node2D

const PAPER = preload("res://art/parchment.gdshader")
const INK := Color("382d21")
const EDGE := Color("593e28")
const CREAM := Color("ffedb1")
var show_silk := true
var blend := 0.0
var transition: Tween
var trace: Tween
var traces: Array = []
var trace_alpha := 0.0
var active_country := -1
var pixel_ratio := 1.0
var badge_rects: Array[Dictionary]=[]
var game: World
var cells: Array[Polygon2D] = []
var edges: Array[PackedVector2Array] = []
var detail := false
var scale_factor := 1.0
var selected := World.START
var hover := -1
var moving := -1
var ink := Node2D.new()
var labels := Node2D.new()
var serif: Font
var bold: Font
var sans: Font
var random := RandomNumberGenerator.new()

static func points(src: Array) -> PackedVector2Array:
	var path := PackedVector2Array()
	for pair: Array in src:
		path.append(Vector2(pair[0],pair[1]))
	return path

func setup(w: World, title: Font, strong: Font, small: Font) -> void:
	game = w
	serif = title
	bold = strong
	sans = small
	var paper := ShaderMaterial.new()
	paper.shader = PAPER
	material = paper
	for d: Dictionary in w.terrain:
		var cell := Polygon2D.new()
		cell.polygon = points(d.points)
		cell.material = paper.duplicate()
		add_child(cell)
		cells.append(cell)
	for data: Dictionary in w.scenario.edges: edges.append(points(data.path))
	add_child(ink)
	ink.draw.connect(landscape)
	add_child(labels)
	labels.draw.connect(captions)
	refresh()

func _draw() -> void:
	draw_rect(Rect2(-4000,-3000,9000,7000),Color("ddc28d"))

func center(i: int) -> Vector2:
	var d: Dictionary = game.terrain[i]
	return Vector2(d.x,d.y)

func pick(pos: Vector2) -> int:
	for i in cells.size():
		if Geometry2D.is_point_in_polygon(pos,cells[i].polygon):
			return i
	return -1

func dye(id: int) -> Color:
	return Color(game.countries[id].color)

func update_zoom(level: float) -> void:
	var before := scale_factor>=1.42
	scale_factor=level
	if before != (level>=1.42):
		detail=level>=1.42
		fade_labels()
	# Render glyphs at their on-screen resolution, including HiDPI scaling.
	var screen := get_viewport().get_final_transform()*get_global_transform_with_canvas()
	pixel_ratio=clampf(ceilf(screen.get_scale().x),1.0,12.0)
	labels.queue_redraw()

func fade_labels() -> void:
	if transition: transition.kill()
	transition=create_tween().set_trans(Tween.TRANS_SINE)
	transition.tween_method(set_blend,blend,1.0 if detail else 0.0,0.30)

func set_blend(value: float) -> void:
	blend=value
	labels.queue_redraw()

func animate(steps: Array,duration: float) -> void:
	if trace: trace.kill()
	traces=steps.duplicate(true)
	trace_alpha=1.0
	trace=create_tween()
	trace.tween_interval(duration*0.5)
	trace.tween_method(fade_trace,1.0,0.0,duration*0.5)

func fade_trace(alpha: float) -> void:
	trace_alpha=alpha
	labels.queue_redraw()

func refresh() -> void:
	for p in game.provinces:
		var cell := cells[p.id]
		var col := dye(p.owner)
		cell.color = col.lightened(0.055 * (p.id % 3))
		cell.material.set_shader_parameter("occupied",p.control != p.owner)
		cell.material.set_shader_parameter("occupying", Vector3(dye(p.control).r,dye(p.control).g,dye(p.control).b))
	ink.queue_redraw()
	labels.queue_redraw()

func landscape() -> void:
	random.seed = 531
	for i in range(-8,19):
		ink.draw_line(Vector2(i*110,-800),Vector2(i*110,1400),Color("184e391e"),0.7,true)
		ink.draw_line(Vector2(-800,i*110),Vector2(2000,i*110),Color("184e391e"),0.7,true)
	# Lakes and waterways, hand-placed on the simplified map.
	water([[32,345],[61,360],[98,388],[138,395],[132,424],[98,459],[107,473],[99,506],[133,501],[122,520],[145,556],[140,598],[105,619],[47,606],[15,573],[-4,523],[-38,485],[-16,450],[7,429],[-8,374]])
	water([[346,367],[367,378],[372,409],[358,436],[345,422],[336,428],[329,406],[347,402],[338,393]])
	water([[695,401],[717,384],[735,380],[749,392],[769,388],[798,374],[831,374],[819,380],[799,382],[767,397],[744,399],[728,395],[713,410]])
	water([[783,525],[805,520],[852,521],[866,526],[830,533],[792,532]])
	river([[971,315],[910,303],[891,251],[850,221],[795,206],[757,170],[732,109],[657,72],[687,-12]])
	river([[161,13],[178,124],[153,153],[158,191],[119,214],[111,281],[87,320],[83,386]])
	river([[765,543],[681,536],[644,579],[574,585],[513,546],[448,497],[416,431],[371,410]])
	river([[795,488],[741,464],[687,476],[603,469],[586,442],[526,419],[486,421]])
	river([[1003,410],[943,407],[911,442],[865,434],[826,395],[791,388]])
	river([[583,697],[464,648],[403,606],[318,563],[305,513],[347,435]])
	for i in 2200:
		var at := Vector2(random.randf_range(-120,1220),random.randf_range(-140,840))
		var color := Color("62462238")
		if i%7==0:
			for j in 3:
				var base := at + Vector2(3*j,random.randf_range(-2,2))
				ink.draw_line(base,base+Vector2(-2,-3-random.randf()*2),color,1.1,true)
		else:
			ink.draw_line(at,at+Vector2(random.randf_range(0.5,5),0),color,0.85,true)
	for group: Array in [[915,116,11],[1009,217,8],[821,284,6],[756,552,16],[835,583,17],[946,604,15],[525,354,4],[598,307,4],[175,74,5],[335,37,4],[1134,331,8],[595,726,12],[80,647,5]]:
		for j in group[2]:
			var at := Vector2(group[0]+(j-group[2]*0.5)*14,group[1]+sin(j*0.8)*11+random.randf_range(-9,8))
			peak(at,random.randf_range(10,26))
	for i in edges.size():
		var e: Dictionary = game.scenario.edges[i]
		var outside: bool = e.right < 0
		var border: bool = outside or game.provinces[e.left].owner != game.provinces[e.right].owner
		var path := edges[i]
		if border:
			ink.draw_polyline(path,Color("48210f29"),10 if outside else 6,true)
			ink.draw_polyline(path,Color("fce4aaad"),4.5 if outside else 3.8,true)
		ink.draw_polyline(path,Color("543321") if border else Color("473221ac"),2.1 if border else 1.05,true)
	if show_silk: roads()
	compass(Vector2(54,72))
	for i in range(25,1100,33):
		var off := Vector2(i,713)
		ink.draw_line(off,off+Vector2(0,-7 if i%3==1 else -4),Color("6e48287a"),0.9,true)

func peak(at: Vector2,h: float) -> void:
	var path := PackedVector2Array([at+Vector2(-h,5),at+Vector2(-h*0.25,-h*0.64),at+Vector2(0,-h),at+Vector2(h*0.5,-h*0.35),at+Vector2(h*0.66,-h*0.33),at+Vector2(h,3)])
	ink.draw_colored_polygon(path,Color("efdbab96"))
	ink.draw_colored_polygon(PackedVector2Array([path[2],path[3],path[4],path[5],at+Vector2(0,-h*0.36),at+Vector2(h*0.2,-h*0.29)]),Color("66492f85"))
	for j in range(1,6):
		var p := path[2].lerp(path[0],j*0.14)
		ink.draw_line(p,p+Vector2(h*0.18,h*0.19),Color("63452c80"),0.85,true)
	ink.draw_polyline(path,Color("503820bb"),1.1,true)

func roads() -> void:
	for link: Array in World.SILK:
		var a:=center(link[0])
		var b:=center(link[1])
		var open:=game.link_open(link[0],link[1])
		ink.draw_line(a,b,Color("643514ab"),4.8,true)
		ink.draw_dashed_line(a,b,Color("ffdb79") if open else Color("b33621"),2.4,6)
		if not open:
			var p:=a.lerp(b,0.5)
			for dx in [-5,5]: ink.draw_line(p+Vector2(dx,-5),p+Vector2(-dx,5),Color("9d2d1c"),3,true)
	var nodes: Array[int]=[]
	for link: Array in World.SILK:
		for i: int in link:
			if i in nodes: continue
			nodes.append(i)
			var hub: bool=game.route_info(i).open>=3
			ink.draw_circle(center(i),7 if hub else 4,INK)
			ink.draw_circle(center(i),5 if hub else 2.4,Color("ffce4c"))
			if hub: ink.draw_circle(center(i),2.5,EDGE)

func water(src: Array) -> void:
	var path := points(src)
	for _pass in 2:
		var smooth := PackedVector2Array()
		for i in path.size():
			var a := path[i-1]
			var b := path[i]
			smooth.append(a.lerp(b,0.2))
			smooth.append(a.lerp(b,0.8))
		path = smooth
	var rippled := PackedVector2Array()
	for i in path.size():
		var a := path[i-1]
		var b := path[i]
		for j in maxi(1,ceili(a.distance_to(b)/4.5)):
			rippled.append(a.move_toward(b,j*4.5)+Vector2.from_angle(random.randf()*TAU)*0.65)
	path = rippled
	path.append(path[0])
	ink.draw_colored_polygon(path,Color("61979e"))
	ink.draw_polyline(path,Color("f7e1ac"),4,true)
	ink.draw_polyline(path,Color("32565a"),1.4,true)
	for i in 500:
		var at := path[0]+Vector2(random.randf_range(-100,150),random.randf_range(-20,280))
		if Geometry2D.is_point_in_polygon(at,path):
			ink.draw_line(at,at+Vector2(6,-0.4),Color("d9f1c897"),1,true)

func river(src: Array) -> void:
	var path := points(src)
	for j in 3:
		var out := PackedVector2Array([path[0]])
		for i in range(1,path.size()):
			var a := path[i-1]
			var b := path[i]
			out.append(a.lerp(b,0.26)+Vector2.from_angle(random.randf()*TAU)*2.4)
			out.append(a.lerp(b,0.74))
		out.append(path[-1])
		path = out
	ink.draw_polyline(path,Color("ffefc69a"),4,true)
	ink.draw_polyline(path,Color("428595"),1.9,true)

func compass(at: Vector2) -> void:
	for radius: float in [20,23,28]:
		ink.draw_arc(at,radius,0,TAU,60,EDGE,0.85,true)
	for j in 32:
		var d := Vector2.from_angle(TAU*j/32)
		ink.draw_line(at+d*24,at+d*28,EDGE,0.8,true)
		if j%4==0:
			var tip := at+d*(37 if j%8==0 else 21)
			for m in [-1,1]:
				var path := PackedVector2Array([at,at+d*6+d.orthogonal()*m*5,tip,at])
				ink.draw_colored_polygon(path,EDGE if m==1 else CREAM)
				ink.draw_polyline(path,EDGE,0.8,true)
	ink.draw_circle(at,3,CREAM)
	ink.draw_string(bold,at+Vector2(-5,-40),"С",0,-1,14,EDGE)

func outline(i: int,col: Color,width: float) -> void:
	var poly := cells[i].polygon
	poly.append(poly[0])
	labels.draw_polyline(poly,col,width,true)

func captions() -> void:
	if moving >= 0:
		for i in cells.size():
			if game.reason(0,"move",moving,i) == "":
				labels.draw_colored_polygon(cells[i].polygon,Color("efffb866"))
				outline(i,Color("fffbb2"),2)
			elif i != selected:
				labels.draw_colored_polygon(cells[i].polygon,Color("28170768"))
	if hover >= 0 and hover != selected:
		labels.draw_colored_polygon(cells[hover].polygon,Color("fff7d348"))
		outline(hover,CREAM,2)
	outline(selected,Color("503510"),6.5)
	outline(selected,Color("ffdd72"),4)
	outline(selected,Color("fffac8"),1.7)
	if active_country>=0:
		for i in game.lands(active_country):
			outline(i,Color("fff2b7"),2.4)
	var reserved: Array[Rect2] = []
	for u in game.armies:
		var zone := Rect2(badge_pos(u.at)-Vector2(34,15),Vector2(68,30))
		if not reserved.has(zone): reserved.append(zone)
	for i in cells.size():
		if game.terrain[i].type==1:
			reserved.append(Rect2(center(i)-Vector2(42,13),Vector2(84,48)))
	if blend<1.0:
		country_names(reserved)
	for i in cells.size():
		if game.terrain[i].type==1:
			var pos:=center(i)+Vector2(0,4)
			labels.draw_texture_rect(Icons.settlement(i),Rect2(pos-Vector2(22,17),Vector2(44,34)),false)
			caption(game.terrain[i].name,pos+Vector2(0,24),14,bold,1.0,true)
		elif blend>0 and (i==selected or i==hover or troops(i) or (show_silk and game.route_info(i).links>=3)):
			caption(game.terrain[i].name,center(i)+Vector2(0,-25 if troops(i) else -15),14,serif,blend)
	if trace_alpha>0.01:
		for step: Dictionary in traces:
			if step.at<0: continue
			var end:=center(step.at)
			if step.has("from"):
				var start:=center(step.from)
				var dir:=start.direction_to(end)
				end-=dir*27
				var arrow:=PackedVector2Array([end-dir.rotated(0.55)*13,end,end-dir.rotated(-0.55)*13])
				for thick in [7,3]:
					var col:=INK if thick==7 else CREAM
					col.a=trace_alpha
					labels.draw_line(start,end,col,thick,true)
					labels.draw_polyline(arrow,col,thick,true)
			else:
				labels.draw_arc(end,26+12*(1-trace_alpha),0,TAU,42,Color(CREAM,trace_alpha),3,true)
	badge_rects.clear()
	for i in cells.size():
		var sides: Array[int] = []
		for unit in game.armies:
			if unit.at==i and not unit.owner in sides: sides.append(unit.owner)
		for j in sides.size():
			var a := sides[j]
			var group:=game.formations(a,i)
			var at:=badge_pos(i)+Vector2(0,j*27)
			if game.terrain[i].type==1 and j>0: at=badge_pos(i)+Vector2(j*63,0)
			badge(at,a,group)

func badge_pos(i: int) -> Vector2:
	return center(i)+Vector2(0,-29 if game.terrain[i].type==1 else 0)

func hit(pos: Vector2) -> Dictionary:
	for b in badge_rects:
		if b.rect.has_point(pos): return b
	return {}

func country_names(reserved: Array[Rect2]) -> void:
	for a in game.countries.size():
		if not game.countries[a].alive: continue
		var owned := game.lands(a)
		var at := Vector2.ZERO
		var title: String = game.countries[a].name
		if a < game.scenario.nations.size():
			var row: Array = game.scenario.nations[a]
			at = Vector2(row[4],row[5])
			title = row[1]
		if pick(at) not in owned:
			at = Vector2.ZERO
			for i in owned: at += center(i)
			at = at / owned.size()
			at = center(nearest(owned,at))
		if owned.size()==1 and game.terrain[owned[0]].type==1 and troops(owned[0]): continue
		if owned.size() == 1:
			at = center(owned[0]) + Vector2(0,-22 if troops(owned[0]) else 0)
			if a >= 12 or not game.countries[a].tribe: title = game.terrain[owned[0]].name.to_upper()
		var lines := title.split("\n")
		var fs := 13 if owned.size()==1 else (19 if a==0 else 16)
		var ext := Vector2(0,lines.size()*(fs+2))
		for line in lines: ext.x=maxf(ext.x,bold.get_string_size(line,0,-1,fs).x)
		at = clear_position(at,ext,owned,reserved)
		reserved.append(Rect2(at-ext/2,ext))
		for j in lines.size():
			caption(lines[j],at+Vector2(0,(j-(lines.size()-1)*0.5)*(fs+2)),fs,bold,1.0-blend)
func clear_position(pos: Vector2,extent: Vector2,owned: Array[int],reserved: Array[Rect2]) -> Vector2:
	var starts: Array[Vector2] = [pos]
	for i in owned: starts.append(center(i))
	for start in starts:
		for dy in [0,-27,27,-38,38]:
			var at := start+Vector2(0,dy)
			if pick(at) not in owned: continue
			var bounds := Rect2(at-extent/2,extent)
			var free := true
			for other in reserved:
				if bounds.intersects(other):
					free=false
					break
			if free: return at
	return pos

func nearest(owned: Array[int],pos: Vector2) -> int:
	var best := owned[0]
	for i in owned:
		if center(i).distance_to(pos)<center(best).distance_to(pos): best=i
	return best

func troops(i: int) -> bool:
	for u in game.armies:
		if u.at == i: return true
	return false

func caption(s: String,at: Vector2,fs: int,font: Font,alpha: float=1.0,city: bool=false) -> void:
	var size:=roundi(fs*pixel_ratio)
	var width:=font.get_string_size(s,0,-1,size).x
	labels.draw_set_transform(at,0,Vector2.ONE/pixel_ratio)
	var pos:=Vector2(-width/2,roundf(size*0.32))
	labels.draw_string_outline(font,pos,s,0,-1,size,roundi(3*pixel_ratio),Color("ffecc4",alpha*(0.96 if city else 0.74)))
	labels.draw_string(font,pos,s,0,-1,size,Color("2e251e",alpha))
	labels.draw_set_transform(Vector2.ZERO)

func badge(at: Vector2,a: int,group: Array[Dictionary]) -> void:
	var count:=0
	var foot:=0
	var ready:=false
	var chosen:=false
	for u in group:
		count+=u.size
		foot+=u.foot
		if u.left>0: ready=true
		if u.id==moving: chosen=true
	var kind:="horse" if not foot else ("foot" if foot==count else "mixed")
	var fs:=roundi(15*pixel_ratio)
	var value:=str(count)
	if group.size()>1 and a==0:
		value=str(game.army(moving).size)+" / "+str(count) if chosen else str(count)+" · "+str(group.size())
	var w:=30+sans.get_string_size(value,0,-1,fs).x/pixel_ratio
	var rect:=Rect2(at-Vector2(w/2,12),Vector2(w,24))
	badge_rects.append({"rect":rect.grow(2),"id":group[0].id,"at":group[0].at,"owner":a})
	labels.draw_rect(rect.grow(2.5),Color("25150999"))
	labels.draw_rect(rect.grow(2 if chosen else 1),Color("ffe29a") if a==0 else INK)
	labels.draw_rect(rect,Color("146664") if chosen else (Color("123535") if a==0 else Color("322b27")))
	labels.draw_texture_rect(Icons.get_icon(kind),Rect2(rect.position+Vector2(2,2),Vector2(20,20)),false,dye(a).lightened(0.28))
	if a==0:
		labels.draw_rect(Rect2(rect.position+Vector2(0,23),Vector2(w,2.5)),Color("80eacc") if ready else Color("9f7a67"))
	labels.draw_set_transform(rect.position+Vector2(24,17),0,Vector2.ONE/pixel_ratio)
	labels.draw_string(sans,Vector2.ZERO,value,0,-1,fs,CREAM if ready else Color("c2b4a2"))
	labels.draw_set_transform(Vector2.ZERO)
