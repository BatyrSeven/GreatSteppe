extends Control

const Count=preload("res://valley/counts.gd")
const Crests=preload("res://valley/insignia.gd")
const Places=preload("res://valley/places.gd")
const World=Places.World
const March=preload("res://valley/march.gd")
const Homes=March.Homes
const Grazing=Homes.Grazing
var handles: Array[int]=[3,4,5]
const Sites := [
	["Караванный мост", 0.,0.,1.42,"Торговая дорога пересекает Шу"],
	["Горный перевал",40.64,-47.,0.,"Седловина на пути через Тянь-Шань"],
	["Южный брод",-3.7,26.,0.,"Мелководье на обходной тропе"],
	[Homes.NAMES[0],-25.,-9.,0.,"Весеннее пастбище в долине"],
	[Homes.NAMES[1],-34.,-20.,0.,"Летнее пастбище в предгорьях"],
	[Homes.NAMES[2],Homes.WINTER_CAMP.x,Homes.WINTER_CAMP.y,0.,"Укрытие у восточного склона"]
]
var game: Node
var selected: int=-1
var hovered: int=-1
var overview_mix:=0.
var show_names:=true
var targets: Dictionary={}
var badges: Dictionary={}
var shapes: Array[Rect2]=[]
var notice_space:=Rect2()
var alpha: Array[float]=[1.,1.,1.,0.,0.,0.]
var plaque:=StyleBoxFlat.new()
var pasture_generation:=-1
var pastures: Array=[]

func setup(owner_game: Node) -> void:
	game=owner_game
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for item in game.field.sites: alpha.append(1.)
	for i in range(3,Grazing.COUNT):
		handles.append(Grazing.handle(i))
		alpha.append(0.)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	plaque=game.box(Color("0d2525ee"),Color("d7b573"),4)

func world(id: int) -> Vector3:
	if id>=Grazing.FIRST:
		var p: Vector2=Grazing.centers[Grazing.index(id)]
		return game.field.point(p.x,p.y)
	if id>=Places.FIRST: return game.places.center(id)
	var item: Array=Sites[id]
	return game.field.point(item[1],item[2])+Vector3.UP*float(item[3])

func sign_at(pos: Vector2) -> int:
	if show_names:
		for index: int in badges:
			if badges[index].has_point(pos): return index
		for index: int in targets:
			if alpha[index]>=.36 and targets[index].has_point(pos): return index
	return -1

func locate(pos: Vector2) -> int:
	var sign_id:=sign_at(pos)
	if sign_id>=0: return sign_id
	var settlement: int=game.places.pick(game.view,pos)
	if settlement!=-1: return settlement
	for index in 3:
		if game.view.unproject_position(world(index)).distance_to(pos)<20: return index
	for index in range(World.SPAN,World.LAST+1):
		if game.view.unproject_position(world(index)).distance_to(pos)<16: return index
	return -1

# A rotation or a zoom only moves labels. Recalculate once per change of orders,
# using the same hypothetical relocation as the card, even with labels hidden.
func refresh_pastures() -> void:
	if pasture_generation==game.march.generation: return
	pastures=game.march.forecast().pastures
	pasture_generation=game.march.generation
	var cover:=PackedFloat32Array()
	cover.resize(Grazing.COUNT)
	for i in pastures.size():
		cover[i]=pastures[i].projected_coverage if pastures[i].allowed else -1.
	game.field.land.set_shader_parameter("pasture_cover",cover)

func _process(dt: float) -> void:
	hovered=-1
	var wide:=1. if game.view.size>=198. else 0.
	overview_mix=wide if game.view.calm else move_toward(overview_mix,wide,dt*4.)
	var comparing: bool=game.pastures_visible()
	if show_names and not game.help.visible and game.view.size<105:
		for i in handles:
			var point: Vector2=game.view.unproject_position(world(i))
			if point.distance_to(game.orders.cursor)<72. or (targets.has(i) and targets[i].has_point(game.orders.cursor)): hovered=i
	for i in alpha.size():
		var amount: float=1.0 if i<3 else 0.
		if i>=Places.FIRST: amount=1. if i in [6,9,10] else 1.-smoothstep(126.,178.,game.view.scale_height)
		if i in World.CAPITALS or i in World.KIN: amount=1.
		if i>=World.SPAN: amount=1.-smoothstep(104.,170.,game.view.scale_height)
		if i>=Grazing.FIRST: amount=0.
		if i==selected or i==hovered or (Grazing.index(i)>=0 and comparing): amount=1.
		elif i<3:
			amount*=1.-.12*game.atlas
			if i!=1: amount*=1.-smoothstep(136.,181.,game.view.scale_height)
		if amount<.36: amount=0.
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
	if not Rect2(Vector2.ZERO,size).has_point(anchor): return
	var active:=selected==id
	var fs:=18 if active else 16
	var font: Font=game.strong
	var width:=ceilf(font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x)+50
	var dy: float=-49 if id==0 else -31
	if game.view.size<48 and id==0: dy=-79
	# Prefer a centred title. Near the goal and inbox the pass can have
	# neither centred slot available. Slide the title along its leader.
	var rect:=Rect2(0,0,width,31)
	var placed:=false
	for fraction: float in [.5,.9,.1]:
		rect.position.x=roundf(anchor.x-width*fraction)
		for y: float in [anchor.y+dy-27,maxf(anchor.y+24,110)]:
			rect.position.y=y
			if clear_at(rect):
				placed=true
				break
		if placed: break
	if not placed: return
	targets[id]=rect
	var col:=Color("ffdb8f",alpha[id])
	var stem:=anchor.x
	var endpoint:=Vector2(stem,rect.end.y if rect.end.y<anchor.y else rect.position.y)
	draw_line(anchor,endpoint,Color("35261d",alpha[id]),3,true)
	draw_line(anchor,endpoint,col,1.3,true)
	draw_circle(anchor,6,Color("162422",alpha[id]),true,-1,true)
	draw_circle(anchor,4.5,col,true,-1,true)
	draw_circle(anchor,2.2,Color("183735",alpha[id]),true,-1,true)
	plaque.bg_color=Color("17605b" if active else "0d2424",.92*alpha[id])
	plaque.border_color=col
	draw_style_box(plaque,rect)
	Crests.stamp(self,Crests.landmark(id),rect.position+Vector2(19,15),29.,alpha[id])
	draw_string(font,rect.position+Vector2(30,21),caption,HORIZONTAL_ALIGNMENT_CENTER,width-38,fs,Color("fff0cc",alpha[id]))

func coverage(fraction: float) -> String:
	return "%d %%"%Count.percent(fraction)

func pasture_plate(id: int) -> void:
	var fade:=alpha[id]
	if fade<.01: return
	var anchor: Vector2=game.view.unproject_position(world(id)).round()
	if not Rect2(Vector2.ZERO,size).has_point(anchor): return
	var field_layer: bool=game.theme_layer==game.map_tools.FIELDS
	var rect:=Rect2(0,0,172,69) if field_layer else Rect2(0,0,152,51)
	var x:=clampf(anchor.x-rect.size.x*.5,12.,size.x-rect.size.x-12.)
	# Keep the point itself free for the destination ring and the convoy.
	var placed:=false
	var above:=-98 if id==5 else -66
	for shift: Vector2 in [Vector2(0,above),Vector2(-54,above),Vector2(54,above),Vector2(0,15),Vector2(-54,15),Vector2(54,15),Vector2(0,80),Vector2(-54,80),Vector2(54,80)]:
		rect.position=Vector2(x,anchor.y)+shift
		if clear_at(rect):
			placed=true
			break
	if not placed: return
	targets[id]=rect
	var meadow: Dictionary=pastures[Grazing.index(id)]
	var tint: Color=game.RED if not meadow.allowed else (game.GOLD if meadow.projected_coverage<1. else game.GREEN)
	var edge:=Color(game.MILK if id==selected else tint,fade)
	var tip:=Vector2(clampf(anchor.x,rect.position.x+10,rect.end.x-10),rect.end.y if rect.end.y<anchor.y else rect.position.y)
	draw_line(tip,anchor,Color(game.DEEP,fade),3,true)
	draw_line(tip,anchor,edge,1.5,true)
	draw_circle(anchor,4,Color(game.DEEP,fade),true,-1,true)
	draw_circle(anchor,2.5,edge,true,-1,true)
	plaque.bg_color=Color("17605b" if id==selected else "0d2525",fade*.95)
	plaque.border_color=edge
	draw_style_box(plaque,rect)
	draw_string(game.bold,rect.position+Vector2(0,20),meadow.title,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,16,Color(game.MILK,fade))
	var baseline:=rect.position+Vector2(0,41)
	if field_layer:
		var index:=Grazing.index(id)
		var owner: int=Grazing.owners[index]
		var r: Homes=game.march.realm
		var expiry: int=r.grazing_until if owner==6 else r.lands.seats[owner].lease if owner in r.lands.seats else -1
		var rights: String="Свободно" if meadow.allowed else "Закрыто"
		if expiry>game.march.season: rights="До "+game.march.calendar(expiry).to_lower()
		if Grazing.shelter(index):
			draw_texture_rect(Icons.get_icon("winter"),Rect2(rect.position+Vector2(5,5),Vector2(17,17)),false,edge)
		var text: String="Корм %s   /   %s"%[game.num(meadow.stock),game.num(meadow.demand)]
		draw_string(game.strong,baseline,text,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,15,Color(game.TEXT,fade))
		draw_string(game.strong,baseline+Vector2(0,20),rights,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,14,Color(tint,fade))
		return
	if not meadow.allowed or game.march.realm.lost_camp:
		var status: String="Нет права выпаса" if not meadow.allowed else "Корм  "+game.num(meadow.stock)
		draw_string(game.strong,baseline,status,HORIZONTAL_ALIGNMENT_CENTER,rect.size.x,14,Color(tint,fade))
		return
	var change: String=game.signed_num(meadow.projected_growth) if meadow.projected_growth else "0"
	var delta_color:=Color(game.RED if meadow.projected_growth<0 else game.GREEN,fade)
	draw_string(game.strong,baseline+Vector2(7,0),"Корм "+coverage(meadow.projected_coverage),HORIZONTAL_ALIGNMENT_LEFT,79,14,Color(tint,fade))
	draw_texture_rect(Icons.get_icon("herd"),Rect2(baseline+Vector2(85,-14),Vector2(17,17)),false,delta_color)
	draw_string(game.strong,baseline+Vector2(102,0),change,HORIZONTAL_ALIGNMENT_RIGHT,44,14,delta_color)

func pasture_detail(host: Panel,id: int) -> void:
	refresh_pastures()
	var meadow: Dictionary=pastures[Grazing.index(id)]
	var sim: March=game.march
	var here:=not sim.realm.packed and not sim.realm.lost_camp and sim.realm.pasture(sim.realm.camp)==Grazing.index(id)
	var access: String="Выпас разрешён" if meadow.allowed else "Нет права выпаса"
	var index:=Grazing.index(id)
	var terrain: String=Grazing.KINDS[Grazing.types[index]]
	var lord: int=Grazing.owners[index]
	host.size.y=391
	game.label(host,meadow.title,16,8,285,34,22,game.MILK,game.bold)
	game.label(host,terrain+"   ·   "+access,17,43,326,23,15,game.GOLD if meadow.allowed else game.RED,game.strong)
	game.ornament(host,15,75,329)
	game.label(host,"Запас корма",16,84,150,29,17,game.TEXT,game.strong)
	game.label(host,game.num(meadow.stock)+" / "+game.num(meadow.capacity),162,84,181,29,17,game.MILK,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	game.stripe(host,16,120,327,6,game.DIM)
	game.stripe(host,16,120,327.*meadow.stock/meadow.capacity,6,game.GREEN if meadow.projected_coverage>=1. else game.GOLD)
	game.label(host,"Сейчас на выпасе",16,134,198,26,16,game.MUTED)
	game.label(host,game.num(meadow.demand),218,134,125,26,16,game.MILK,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	game.label(host,"Остаток корма",16,161,198,26,16,game.MUTED)
	game.label(host,game.num(meadow.left),218,161,125,26,16,game.MILK,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	var after: String=["К началу лета","К началу осени","К началу зимы","К началу весны"][sim.season%4]
	game.label(host,after,16,188,198,26,16,game.TEXT)
	game.label(host,game.num(meadow.next),218,188,125,26,16,game.MILK,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	var hint: String="Перед зимой трава не отрастает." if sim.season%4==2 else "Пополнение   ·   "+game.num(meadow.next-meadow.left)+" ед. корма"
	game.label(host,hint,16,215,327,26,15,game.MUTED)
	if sim.politics.local:
		host.size.y=313
		if sim.politics.tribe(sim.politics.office) and meadow.allowed:
			game.button(host,"Перекочёвка",15,254,329,41,game.banner.open_ground.bind(index),"tent","active")
		elif lord>=0:
			game.button(host,"Переговоры   ·   "+sim.politics.title(lord),15,254,329,41,game.grazing_terms.bind(index),"dip","active")
		else: host.size.y=259
		return
	if sim.realm.lost_camp or sim.realm.livestock[Homes.CAMP]==0:
		host.size.y=288
		game.label(host,"Для выпаса нужна свободная Орда." if sim.realm.lost_camp else "У Орды нет скота.",16,248,327,28,15,game.GOLD)
		return
	var card: Panel=game.panel(host,15,250,329,126,game.DEEP,game.DIM,5)
	var heading:=("Ваша стоянка" if here else "Если пасти здесь")+"   ·   "+sim.date()
	game.label(card,heading,12,4,304,27,16,game.GOLD,game.strong)
	game.label(card,"Корма хватит на",12,34,164,25,16)
	game.label(card,coverage(meadow.projected_coverage)+" стада",176,34,140,25,16,game.GREEN if meadow.projected_coverage>=1. else game.RED,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	var growth: int=meadow.projected_growth
	game.label(card,"Изменение стада",12,61,218,26,16)
	game.label(card,game.signed_num(growth) if growth else "0",226,61,90,26,17,game.RED if growth<0 else game.GREEN,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	game.label(card,"До расхода на жителей и войско.",12,89,304,26,15,game.MUTED)
	if index>=3 and lord>=0:
		host.size.y+=51
		var seat: Dictionary=sim.realm.lands.seats[lord]
		var text: String="Право выпаса   ·   "+March.Frontier.name_of(lord)
		if seat.lease>sim.season: text="Выпас   ·   "+sim.calendar(seat.lease-1).to_lower()+" включ."
		if seat.attached: text="Земли ханства   ·   "+March.Frontier.name_of(lord)
		game.button(host,text,15,387,329,40,game.grazing_terms.bind(index),"dip","active")
	elif not meadow.allowed:
		host.size.y+=51
		game.button(host,"Право выпаса",15,387,329,40,game.grazing_terms.bind(index),"dip","active","Переговоры с Аккалой")
	elif id==5 and sim.realm.grazing_until>sim.season:
		host.size.y+=34
		game.label(host,"Последний сезон выпаса   ·   "+March.calendar(sim.realm.grazing_until-1).to_lower(),16,383,327,28,15,game.GOLD)

func area(caption: String, p: Vector3, fs: int, opacity: float, color: Color, idx: int=-1) -> void:
	if opacity<.01: return
	var font: Font=game.bold if idx==-1 else game.serif
	var width:=ceilf(font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x)
	var anchor: Vector2=game.view.unproject_position(p).round()
	# The closest valid winter camp is just north of Kumdal's plaque.
	if idx==5: anchor.y-=52
	var r:=Rect2(anchor-Vector2(width,fs)*.5,Vector2(width,fs))
	if not clear_at(r): return
	if idx>=0: targets[idx]=r.grow(4)
	var baseline:=(anchor+Vector2(-width*.5,fs*.35)).round()
	var rim:=Color("2c211d",opacity*.9) if idx>=0 else Color("ffedc2",opacity*.83)
	draw_string_outline(font,baseline,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,5,rim)
	draw_string(font,baseline,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color(color,opacity))

func emblem(p: Vector2,id: int,fade: float) -> void:
	var fill:=World.color(id)
	if game.march.realm.controls(id): fill=Color("157061")
	elif (id==6 and game.march.war) or (id in game.march.realm.lands.seats and game.march.realm.lands.seats[id].war): fill=Color("c03928")
	var rim:=Color("ffefb8" if id==selected else "edc783",fade)
	draw_circle(p+Vector2(0,1.6),21.,Color("100f0e",fade*.79),true,-1,true)
	draw_circle(p,20.,Color(fill,fade),true,-1,true)
	draw_circle(p,16.,Color(fill.darkened(.50),fade),true,-1,true)
	draw_arc(p,20.,0,TAU,64,rim,2.6 if id==selected else 1.3,true)
	Crests.stamp(self,Crests.landmark(id),p,40.,fade)

func city_fade(id: int) -> float:
	# The new layout takes over at the darkest point of the dissolve.
	return alpha[id]*lerpf(.18,1.,absf(overview_mix*2.-1.))

func reserve_sites() -> void:
	# Allocate shields before any names. Names can move aside or disappear
	# in a tight cluster, but the player should still reach each seat.
	var order: Array=[6,9,10]+World.CAPITALS+World.KIN
	if selected in order:
		order.erase(selected)
		order.push_front(selected)
	for id: int in order:
		if alpha[id]<.01 or (id==9 and not game.places.models[3].visible): continue
		var at: Vector2=game.view.unproject_position(world(id)).round()
		if not Rect2(Vector2.ZERO,size).has_point(at): continue
		for offset: Vector2 in [Vector2.ZERO,Vector2(0,47),Vector2(-47,0),Vector2(47,0),Vector2(0,-47),
				Vector2(-43,42),Vector2(43,42),Vector2(-43,-42),Vector2(43,-42),Vector2(0,79),Vector2(79,0),Vector2(-79,0)]:
			var seat:=Rect2(at+offset-Vector2.ONE*20.,Vector2.ONE*40.)
			if not clear_at(seat): continue
			badges[id]=seat
			targets[id]=seat
			if not offset.is_zero_approx():
				draw_line(at,seat.get_center(),Color("182220",city_fade(id)),2.,true)
				draw_circle(at,3.,Color("edc783",city_fade(id)),true,-1,true)
			break
	for id: int in badges:
		emblem(badges[id].get_center(),id,city_fade(id))

func overview_site(id: int,name_text: String) -> void:
	if not badges.has(id): return
	var at: Vector2=badges[id].get_center()
	var fade:=city_fade(id)
	var font: Font=game.bold
	var fs:=17
	var width:=ceilf(font.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x)+21.
	for shift in [Vector2(-width*.5,-54),Vector2(-width*.5,27),Vector2(28,-13),Vector2(-width-28,-13),Vector2(-width+12,-54),Vector2(-12,-54),Vector2(-width+12,27),Vector2(-12,27)]:
		var rect:=Rect2((at+shift).round(),Vector2(width,27))
		if not clear_at(rect): continue
		var cursor:=at.clamp(rect.position,rect.end)
		draw_line(at+at.direction_to(cursor)*20.,cursor,Color("182220",fade),1.8,true)
		plaque.bg_color=Color("17544d" if id==selected else "192e2b",.94*fade)
		plaque.border_color=Color("e4bd78",fade)
		draw_style_box(plaque,rect)
		draw_string(font,rect.position+Vector2(0,20),name_text,HORIZONTAL_ALIGNMENT_CENTER,width,fs,Color("fff0c9",fade))
		targets[id]=rect
		break

func site(id: int) -> void:
	if id==9 and not game.places.models[3].visible: return
	if alpha[id]<.01: return
	var spec: Dictionary=game.field.sites[id-Places.FIRST]
	var name_text: String=spec.title
	var taken: bool=game.march.realm.lands.holds.has(id)
	if id in March.Villages.owners and March.Villages.raider(game.march,id)>0:
		taken=true
		name_text+="  ·  блокада"
	elif taken: name_text+="  ·  оккупация"
	elif id==6 and game.march.realm.occupied: name_text+="  ·  оккупация"
	var pos:=world(id)
	var px: Vector2=game.view.unproject_position(pos).round()
	if not Rect2(Vector2.ZERO,size).has_point(px): return
	if World.marker(id) and overview_mix>=.5:
		if id in World.KIN: name_text=World.info[id].title
		overview_site(id,name_text)
		return
	var primary:=id==6 or id==9 or id in World.CAPITALS
	var font: Font=game.bold if primary else game.strong
	var fs:=20 if primary else 16
	var pad:=44 if primary else 36
	var height:=38 if primary else 32
	var width:=ceilf(font.get_string_size(name_text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x)+pad+14
	var lift: float=maxf(26.,float(spec.top)*.84*size.y/game.view.size+12.)
	if id==Places.CARAVAN: lift+=37.
	var rect:=Rect2(px-Vector2(width*.5,lift+height).round(),Vector2(width,height))
	var shifts: Array=[0.]
	if primary or taken or id==10 or id in World.KIN:
		# A long label can collide with the army card while the city itself
		# is still visible. Slide the plaque but keep its tip on the model.
		shifts.append_array([width*.5-14.,14.-width*.5])
	var found:=false
	for shift: float in shifts:
		rect.position.x=roundf(px.x-width*.5+shift)
		for y: float in [px.y-lift-height,px.y+lift]:
			rect.position.y=roundf(y)
			if clear_at(rect):
				found=true
				break
		if found: break
	if not found: return
	targets[id]=rect
	var active:=id==selected
	var fade:=city_fade(id) if World.marker(id) else alpha[id]
	var gold:=Color("f5cc82",fade)
	plaque.bg_color=Color("632b20" if taken else "1a615a" if active else ("492e23" if id in [6,7,8] and not game.march.realm.owned else "0e3031"),fade*.95)
	plaque.border_color=gold if primary or active else Color("bfa77c",fade)
	draw_style_box(plaque,rect)
	var tip:=Vector2(clampf(px.x,rect.position.x+10.,rect.end.x-10.),rect.end.y if rect.end.y<px.y else rect.position.y)
	var signum:=1.0 if tip.y<px.y else -1.0
	draw_colored_polygon([tip-Vector2(6,0),tip+Vector2(6,0),tip+Vector2(0,signum*6.)],gold)
	Crests.stamp(self,Crests.landmark(id),rect.position+Vector2(pad*.5,height*.5),height,fade)
	draw_string(font,rect.position+Vector2(pad-3,26 if primary else 22),name_text,HORIZONTAL_ALIGNMENT_CENTER,width-pad-6,fs,Color("fff0cb",fade))

# A toast disappears as the mouse moves. If it was displacing a name or
# army shield, the old layout is still the player's target until they leave
# it. Read the previous frame's hit boxes before clearing them.
func reserve_notice() -> void:
	if not game.orders: return
	if game.orders.notice.visible:
		notice_space=game.orders.notice.get_rect()
		shapes.append(notice_space)
	elif notice_space.has_area():
		var cursor: Vector2=game.orders.cursor
		for group: Dictionary in [targets,badges,game.orders.badges]:
			for id: int in group:
				var hit: Rect2=group[id]
				if hit.grow(8.).has_point(cursor):
					shapes.append(notice_space)
					return
		notice_space=Rect2()

func _draw() -> void:
	game.orders.draw_commerce(self)
	game.orders.draw_routes()
	var w:=size.x
	var h:=size.y
	shapes.assign([Rect2(0,10,w,79),Rect2(0,h-81,w,81)])
	reserve_notice()
	targets.clear()
	badges.clear()
	if game.banner.news.visible: shapes.append(game.banner.news.get_rect())
	if game.detail.visible: shapes.append(game.detail.get_rect())
	if game.guide.box.visible: shapes.append(game.guide.box.get_rect())
	# Keep nearby village labels off the tents after pitching close to Kumdal.
	if game.places.models[3].visible and game.view.size<48.:
		var camp: Vector2=game.view.unproject_position(world(9))
		var span: Vector2=Vector2(5.,2.5)*h/game.view.size
		shapes.append(Rect2(camp-span,span*2.))
	if game.orders:
		var pinned: Array[Rect2]=[]
		if overview_mix>=.5:
			for id: int in [6,9,10]+World.CAPITALS+World.KIN:
				if id==9 and not game.places.models[3].visible: continue
				var center: Vector2=game.view.unproject_position(world(id))
				pinned.append(Rect2(center.round()-Vector2.ONE*21.,Vector2.ONE*42.))
			shapes.append_array(pinned)
		game.orders.reserve(shapes)
		game.orders.draw_stems(self)
		for icon in pinned: shapes.erase(icon)
	game.map_tools.draw(self)
	if game.theme_layer==game.map_tools.POLITICS: return
	var comparing: bool=game.pastures_visible()
	if comparing:
		refresh_pastures()
		# In particular, the Kumdal label can otherwise intercept an order
		# sent directly to the nearby winter camp.
		for i in handles:
			if alpha[i]>.01:
				var point: Vector2=game.view.unproject_position(world(i)).round()
				shapes.append(Rect2(point-Vector2(7,7),Vector2(14,14)))
	if overview_mix>=.5: reserve_sites()
	if Grazing.index(selected)>=0: pasture_plate(selected)
	elif selected>=Places.FIRST: site(selected)
	elif selected>=0: nameplate(selected)
	if comparing:
		for i in handles:
			if i!=selected and (i<Grazing.FIRST or game.view.size<226.): pasture_plate(i)
			elif i!=selected and alpha[i]>.01:
				var point: Vector2=game.view.unproject_position(world(i)).round()
				var tint: Color=game.GREEN if pastures[Grazing.index(i)].allowed else game.RED
				draw_circle(point,6.5,game.DEEP,true,-1,true)
				draw_circle(point,4.,tint,true,-1,true)
				targets[i]=Rect2(point-Vector2(9,9),Vector2(18,18))
	for i in [6,9,11,7,8,10]:
		if selected!=i: site(i)
	for i: int in World.CAPITALS+World.KIN:
		if selected!=i: site(i)
	for i in range(12,World.LAST+1):
		if selected!=i and not World.marker(i): site(i)
	if show_names:
		if game.view.size>220.:
			area("С А Р Ы А Р К А",game.field.point(-7,-177),21,game.atlas,Color("624a39"))
			area("С Е М И Р Е Ч Ь Е",game.field.point(217,-32),21,game.atlas,Color("573b2a"))
			area("С Ы Р Д А Р Ь Я",game.field.point(-242,159),20,game.atlas,Color("70452d"))
			area("Т А Л А С",game.field.point(-135,37),19,game.atlas,Color("684130"))
		area("СВОБОДНАЯ СТЕПЬ",game.field.point(-62,23),25,game.atlas,Color("503b30"))
		if game.borders_visible():
			area("КАЗАХСКОЕ ХАНСТВО" if game.march.realm.owned else "ГОРОДСКОЙ ОКРУГ",game.field.point(61,22),24,game.atlas,Color("68382a"))
		area("Т Я Н Ь - Ш А Н Ь",game.field.point(-30,-49),22,game.atlas,Color("483c31"))
	for i in 3:
		if i!=selected: nameplate(i)
	if not comparing:
		for i in handles:
			if alpha[i]>.01: area(Grazing.names[Grazing.index(i)],world(i),20,alpha[i],Color("fff0c9"),i)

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
