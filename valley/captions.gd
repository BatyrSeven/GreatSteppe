extends Control

const Places=preload("res://valley/places.gd")
const Sites := [
	["Караванный мост", 0.,0.,1.42,"Торговая дорога пересекает Шу"],
	["Горный перевал",40.64,-47.,0.,"Седловина на пути через Тянь-Шань"],
	["Южный брод",-3.7,26.,0.,"Мелководье на обходной тропе"],
	["Открытый луг",-25.,-9.,0.,"Весеннее пастбище в долине"],
	["Жайлау",-34.,-20.,0.,"Летнее пастбище в предгорьях"],
	["Зимовка",53.,-20.,0.,"Укрытие у восточного склона"]
]
var game: Node
var selected: int=-1
var hovered: int=-1
var show_names:=true
var targets: Dictionary={}
var shapes: Array[Rect2]=[]
var alpha: Array[float]=[1.,1.,1.,0.,0.,0.]
var plaque:=StyleBoxFlat.new()

func setup(owner_game: Node) -> void:
	game=owner_game
	for item in game.field.sites: alpha.append(1.)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	plaque=game.box(Color("0d2525ee"),Color("d7b573"),4)

func world(id: int) -> Vector3:
	if id>=Places.FIRST: return game.places.center(id)
	var item: Array=Sites[id]
	return game.field.point(item[1],item[2])+Vector3.UP*float(item[3])

func locate(pos: Vector2) -> int:
	for index: int in targets:
		if targets[index].has_point(pos): return index
	var settlement: int=game.places.pick(game.view,pos)
	if settlement!=-1: return settlement
	for index in 3:
		if game.view.unproject_position(world(index)).distance_to(pos)<20: return index
	return -1

func _process(dt: float) -> void:
	hovered=-1
	if show_names and not game.help.visible and game.view.size<105:
		for i in range(3,6):
			var point: Vector2=game.view.unproject_position(world(i))
			if point.distance_to(get_local_mouse_position())<72.: hovered=i
	for i in alpha.size():
		var amount: float=1.0 if i<3 else 0.
		if i>=Places.FIRST: amount=1. if i==6 or i==9 else 1.-smoothstep(130.,196.,game.view.scale_height)
		if i==selected or i==hovered or (i in [3,4,5] and game.march.selected==0): amount=1.
		elif i<3:
			amount*=1.-.12*game.atlas
			if i!=1: amount*=1.-smoothstep(145.,200.,game.view.scale_height)
		alpha[i]=move_toward(alpha[i],amount if show_names else 0.,dt*4.)
	queue_redraw()

func clear_at(r: Rect2) -> bool:
	if not Rect2(9,9,size.x-18,size.y-18).encloses(r): return false
	for taken in shapes:
		if r.grow(6).intersects(taken): return false
	shapes.append(r)
	return true

func nameplate(id: int) -> void:
	if alpha[id]<.01: return
	var caption: String=Sites[id][0]
	var anchor: Vector2=game.view.unproject_position(world(id)).round()
	var active:=selected==id
	var fs:=18 if active else 16
	var font: Font=game.strong
	var width:=ceilf(font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x)+32
	var dy: float=-49 if id==0 else -31
	if game.view.size<48 and id==0: dy=-79
	var rect:=Rect2(anchor+Vector2(-width*.5,dy-27).round(),Vector2(width,31))
	if not clear_at(rect):
		rect.position.y=maxf(anchor.y+24,110)
		if not clear_at(rect): return
	if anchor.y<0 or anchor.x<0 or anchor.x>size.x or anchor.y>size.y: return
	targets[id]=rect
	var col:=Color("ffdb8f",alpha[id])
	var stem:=rect.get_center().x
	var endpoint:=Vector2(stem,rect.end.y if rect.end.y<anchor.y else rect.position.y)
	draw_line(anchor,endpoint,Color("35261d",alpha[id]),3,true)
	draw_line(anchor,endpoint,col,1.3,true)
	draw_circle(anchor,6,Color("162422",alpha[id]),true,-1,true)
	draw_circle(anchor,4.5,col,true,-1,true)
	draw_circle(anchor,2.2,Color("183735",alpha[id]),true,-1,true)
	plaque.bg_color=Color("17605b" if active else "0d2424",.92*alpha[id])
	plaque.border_color=col
	draw_style_box(plaque,rect)
	draw_string(font,rect.position+Vector2(0,21),caption,HORIZONTAL_ALIGNMENT_CENTER,width,fs,Color("fff0cc",alpha[id]))

func area(caption: String, p: Vector3, fs: int, opacity: float, color: Color, idx: int=-1) -> void:
	if opacity<.01: return
	var font: Font=game.bold if idx==-1 else game.serif
	var width:=ceilf(font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x)
	var anchor: Vector2=game.view.unproject_position(p).round()
	var r:=Rect2(anchor-Vector2(width,fs)*.5,Vector2(width,fs))
	if not clear_at(r): return
	if idx>=0: targets[idx]=r.grow(4)
	var baseline:=(anchor+Vector2(-width*.5,fs*.35)).round()
	var rim:=Color("2c211d",opacity*.9) if idx>=0 else Color("ffedc2",opacity*.83)
	draw_string_outline(font,baseline,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,5,rim)
	draw_string(font,baseline,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color(color,opacity))

func site(id: int) -> void:
	if id==9 and not game.places.models[3].visible: return
	if alpha[id]<.01: return
	var spec: Dictionary=game.field.sites[id-Places.FIRST]
	var name_text: String=spec.title
	if id==6 and game.march.realm.occupied: name_text+="  ·  оккупация"
	var pos:=world(id)
	var px: Vector2=game.view.unproject_position(pos).round()
	if not Rect2(Vector2.ZERO,size).has_point(px): return
	var primary:=id==6 or id==9
	var font: Font=game.bold if primary else game.strong
	var fs:=20 if primary else 16
	var width:=ceilf(font.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x)+27
	var lift: float=maxf(26.,float(spec.top)*.84*size.y/game.view.size+12.)
	if id==Places.CARAVAN: lift+=37.
	var rect:=Rect2(px-Vector2(width*.5,lift+30.).round(),Vector2(width,32))
	if not clear_at(rect):
		rect.position.y=px.y+lift
		if not clear_at(rect): return
	targets[id]=rect
	var active:=id==selected
	var fade:=alpha[id]
	var gold:=Color("f5cc82",fade)
	plaque.bg_color=Color("1a615a" if active else ("492e23" if id in [6,7,8] and not game.march.realm.owned else "0e3031"),fade*.95)
	plaque.border_color=gold if primary or active else Color("bfa77c",fade)
	draw_style_box(plaque,rect)
	var tip:=Vector2(rect.get_center().x,rect.end.y if rect.end.y<px.y else rect.position.y)
	var signum:=1.0 if tip.y<px.y else -1.0
	draw_colored_polygon([tip-Vector2(6,0),tip+Vector2(6,0),tip+Vector2(0,signum*6.)],gold)
	draw_string(font,rect.position+Vector2(0,23 if primary else 22),name_text,HORIZONTAL_ALIGNMENT_CENTER,width,fs,Color("fff0cb",fade))

func _draw() -> void:
	var w:=size.x
	var h:=size.y
	shapes.assign([Rect2(0,10,w,79),Rect2(0,h-81,w,81)])
	targets.clear()
	if game.detail.visible: shapes.append(game.detail.get_rect())
	if game.orders:
		game.orders.reserve(shapes)
	if selected>=Places.FIRST: site(selected)
	elif selected>=0: nameplate(selected)
	for i in [6,9,11,7,8,10]:
		if selected!=i: site(i)
	if show_names:
		area("СВОБОДНАЯ СТЕПЬ",game.field.point(-62,23),25,game.atlas,Color("503b30"))
		if game.borders_visible():
			area("КАЗАХСКОЕ ХАНСТВО" if game.march.realm.owned else "ГОРОДСКОЙ ОКРУГ",game.field.point(61,22),24,game.atlas,Color("68382a"))
		area("Т Я Н Ь - Ш А Н Ь",game.field.point(-30,-49),22,game.atlas,Color("483c31"))
	for i in 3:
		if i!=selected: nameplate(i)
	for i in range(3,Sites.size()):
		if i!=selected: area(Sites[i][0],world(i),20,alpha[i],Color("fff0c9"),i)

func compass(canvas: Control) -> void:
	var center:=Vector2(39,39)
	canvas.draw_circle(center,37,Color("102727ed"),true,-1,true)
	canvas.draw_arc(center,35,0,TAU,90,game.GOLD,1.3,true)
	var rot: float=game.view.bearing
	for i in 32:
		var vec:=Vector2.UP.rotated(rot+TAU*i/32)
		canvas.draw_line(center+vec*(27 if i%4==0 else 30),center+vec*33,game.GOLD,1.0,true)
	var axis:=Vector2.UP.rotated(rot)
	var side:=Vector2.RIGHT.rotated(rot)
	canvas.draw_colored_polygon([center+axis*20,center+side*6,center-axis*20,center-side*6],Color("628985"))
	canvas.draw_colored_polygon([center+axis*20,center+side*6,center-side*6],game.GOLD)
	canvas.draw_colored_polygon([center+axis*20,center+side*6,center],Color("fff4d3"))
	canvas.draw_string(game.bold,center+axis*25+Vector2(-9,5),"С",HORIZONTAL_ALIGNMENT_CENTER,18,14,game.MILK)
