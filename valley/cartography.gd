extends RefCounted
## Camera height, terrain style, permanent marks and thematic data are four
## independent choices. No setter below issues an order or changes a route.
const M=preload("res://valley/march.gd")
const S=preload("res://valley/diplomatic_status.gd")
const P=M.Sovereignty
const G=M.Homes.Grazing
const Faces=preload("res://valley/dignitaries.gd")
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
const RIGHT=HORIZONTAL_ALIGNMENT_RIGHT
enum { NORMAL, ARMIES, TRADE, FIELDS, POLITICS }
const TITLES:=["Обычная карта","Армии","Торговля","Пастбища","Дипломатия"]
const ICONS:=["map","horse","trade","herd","dip"]
const TIPS:=["Дороги и поселения","Войска, охрана и опасность","Рейсы, доход и перехват","Корм, нагрузка и право выпаса","Отношение ко мне и договоры"]
const NAMES:=["Вблизи","Долина","Регион","Обзор"]
const KEY_NAMES:=["near","valley","region","overview"]
const STYLES:=["Авто","Рельеф","Атлас"]
var game: Node
var sim: M
var shade: Panel
var toggle_button: Button
var menu: Panel
var legend: Button
var guide: Label
var status: Label
var modes: Array[Button]=[]
var layers: Array[Button]=[]
var opened:=false
var roster:=false
var army_panel: Panel
var marks: Array=[]
var hit: Dictionary={}
var main_legend: Label
var badge_style: StyleBoxFlat

func setup(host: Node,w: float,h: float) -> void:
	game=host
	sim=game.march
	modes.clear()
	layers.clear()
	opened=false
	roster=false
	badge_style=game.box(Color("0f2929f2"),game.GOLD,6)
	var bar: Panel=game.panel(game.hud,17,h-70,209,50,Color("0d2525f7"),game.LINE,6)
	toggle_button=game.button(bar,"",5,4,59,42,toggle,"map","active","Карта, масштаб и слои")
	toggle_button.name="MapMenu"
	small(bar,68,"minus","Отдалить",game.zoom_view.bind(1.25))
	small(bar,114,"center","Цель   ·   исходный вид   ·   Home",game.home_view)
	small(bar,160,"plus","Приблизить",game.zoom_view.bind(.8))
	legend=game.button(game.hud,"",235,h-70,525,50,details,"","flat")
	legend.name="MapLegend"
	main_legend=game.label(legend,"",15,2,489,23,16,game.GOLD,game.strong)
	status=game.label(legend,"",15,24,497,22,15,game.TEXT,game.sans)
	army_panel=game.panel(game.hud,235,h-400,414,322,game.DEEP,game.GOLD,6)
	army_panel.hide()
	shade=game.panel(game.hud,0,0,w,h,Color("06151534"))
	shade.hide()
	shade.gui_input.connect(dismiss)
	menu=game.panel(shade,17,h-491,578,407,game.DEEP,game.GOLD,7)
	menu.name="MapSettings"
	game.label(menu,"Карта",19,10,237,34,23,game.MILK,game.bold)
	game.button(menu,"",519,8,45,38,toggle,"close","bare","Свернуть   ·   Esc")
	game.ornament(menu,17,52,544)
	group("Масштаб",67)
	for i in 4:
		var key: String=game.preferences.key_for(KEY_NAMES[i])
		var b: Button=game.button(menu,NAMES[i],150+102*i,65,98,44,game.go.bind(i),"","flat",NAMES[i]+"   ·   "+key)
		b.name="Zoom%d"%i
		game.buttons.append(b)
	group("Местность",119)
	for i in 3:
		var b: Button=game.button(menu,STYLES[i],150+136*i,117,132,44,set_style.bind(i),"","flat","Переключить вид   ·   M")
		b.name="Relief%d"%i
		modes.append(b)
	group("Отметки",171)
	for i in 3:
		var b: Button=game.button(menu,["Границы","Путь","Подписи"][i],150+136*i,169,132,44,game.option.bind(i),"","flat",["Границы владений   ·   G","Великий шёлковый путь   ·   P","Названия на карте   ·   L"][i])
		game.options.append(b)
	group("Слой",225)
	for i in 5:
		var b: Button=game.button(menu,"",150+81*i,223,77,49,choose.bind(i),ICONS[i],"flat",TITLES[i]+"   ·   "+TIPS[i])
		b.set_meta("title",TITLES[i])
		b.name="Layer%d"%i
		b.mouse_entered.connect(caption.bind(i))
		b.mouse_exited.connect(sync)
		b.focus_entered.connect(caption.bind(i))
		layers.append(b)
	game.ornament(menu,17,290,544)
	guide=game.label(menu,"",18,302,540,32,19,game.GOLD,game.strong,CENTER)
	game.label(menu,"Повторное нажатие на выбранный слой вернёт обычную карту.",15,341,549,34,16,game.MUTED,game.sans,CENTER)
	game.button(shade,"Свернуть",17,h-70,209,50,toggle,"map","active","Esc")
	sync()

func group(title: String,y: int) -> void:
	game.label(menu,title,19,y,124,41,17,game.GOLD,game.strong)

func small(bar: Control,x: int,glyph: String,hint: String,fn: Callable) -> void:
	var b: Button=game.button(bar,"",x,4,43,42,fn,glyph,"flat",hint)
	b.add_theme_constant_override("icon_max_width",18)

func toggle() -> void:
	opened=not opened
	if opened:
		army_panel.hide()
		roster=false
		game.view.drag=0
		game.view.velocity=Vector2.ZERO
		game.orders.cancel_aim()
		shade.show()
		game.window_focus(shade,true)
		layers[game.theme_layer].grab_focus()
	else:
		shade.hide()
		game.window_focus(shade,false)
		toggle_button.grab_focus()
	sync()

func dismiss(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		shade.accept_event()
		toggle()

func choose(index: int) -> void:
	game.theme_layer=NORMAL if game.theme_layer==index else index
	refresh()
	sync()

func set_style(index: int) -> void:
	game.layer=index
	game.sync_camera()

func caption(index: int) -> void:
	guide.text=TITLES[index]+"   ·   "+TIPS[index]

func sync() -> void:
	var current: int=game.theme_layer
	for i in modes.size(): game.mark(modes[i],game.layer==i)
	for i in layers.size(): game.mark(layers[i],current==i)
	caption(current)
	toggle_button.icon=Icons.get_icon(ICONS[current])
	legend.visible=current!=NORMAL
	legend.tooltip_text=TIPS[current]

func details() -> void:
	match game.theme_layer:
		ARMIES:
			roster=not roster
			army_panel.visible=roster
			if roster: show_armies()
		TRADE: game.budget_window.open_markets()
		FIELDS:
			if sim.politics.local and P.tribe(sim.politics.office):
				game.banner.open()
				game.banner.migrate()
			else: game.budget_window.plan_ranges()
		POLITICS: game.diplomacy.open()

func show_armies() -> void:
	for item in army_panel.get_children():
		army_panel.remove_child(item)
		item.queue_free()
	game.label(army_panel,"Мои армии",17,9,222,37,21,game.MILK,game.bold)
	game.button(army_panel,"Следующая",231,8,171,41,next_army,"next","active","Следующее войско   ·   Q")
	var list: VBoxContainer=game.scroll_box(army_panel,12,60,392,251)
	var count:=0
	for unit: Dictionary in sim.forces.values():
		if unit.foreign or not unit.id: continue
		count+=1
		var b: Button=game.button(list,"",0,0,0,0,pick_army.bind(unit.id),"","active" if unit.id==sim.selected else "flat")
		b.custom_minimum_size=Vector2(355,61)
		game.icon(b,"horse" if unit.horse else "foot",8,15,31)
		var name: String=sim.leaders.leading(unit).name
		game.label(b,name,50,5,205,26,18,game.MILK,game.strong)
		game.label(b,"Конница %d   ·   Пехота %d"%[unit.horse,unit.foot],50,30,270,24,15,game.MUTED)
		var info: String="Служба" if unit.has("duty") else "В пути" if unit.plan else game.num(sim.number(unit))
		game.label(b,info,249,10,101,32,16,game.GOLD,game.strong,RIGHT)
	if not count:
		var l: Label=game.label(list,"В поле нет войск. Соберите отряд из охраны.",0,0,0,0,16,game.MUTED)
		l.custom_minimum_size=Vector2(350,65)
		l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func pick_army(id: int) -> void:
	if id in sim.forces: game.orders.choose(id,true)
	roster=false
	army_panel.hide()

func next_army() -> void:
	game.orders.cycle()
	roster=false
	army_panel.hide()

func refresh() -> void:
	if not is_instance_valid(legend): return
	marks.clear()
	hit.clear()
	var index: int=game.theme_layer
	game.field.land.set_shader_parameter("political",index==POLITICS)
	if index!=ARMIES: roster=false
	army_panel.visible=roster
	legend.visible=index!=NORMAL
	if index==NORMAL: return
	var p:=sim.politics
	match index:
		ARMIES:
			if roster: show_armies()
			main_legend.text=game.shortcut_hint("Армии   ·   список   /   Q   следующая")
			status.text="Щит — охрана. Красным отмечены угрозы."
			if sim.selected>0 and sim.selected in sim.forces:
				var unit: Dictionary=sim.forces[sim.selected]
				status.text="Конница %d    ·    Пехота %d    ·    Ход %d    ·    %s"%[unit.horse,unit.foot,floori(M.left(unit)),"есть маршрут" if unit.plan else "без маршрута"]
			for id: int in P.SEATS+[M.Homes.CAMP]:
				if id==M.Homes.CAMP and sim.realm.lost_camp: continue
				if id!=M.Homes.CAMP and not M.Clauses.contacts(sim,id): continue
				var enemy:=p.fighting(sim,id) if id!=M.Homes.CAMP else false
				var place: Vector2=sim.realm.camp if id==M.Homes.CAMP else p.point(sim,id)
				mark_at(place,id,game.num(M.Squads.amount(sim.stationed(id))),game.RED if enemy else game.GREEN if sim.realm.controls(id) else game.GOLD,"shield")
		TRADE:
			var q:=sim.forecast()
			main_legend.text="Торговля   ·   "+game.signed_num(q.trade+q.market)+"   ·   рейсы и рынки"
			status.text="Доход и охрана рейса. Крест — перехват." if q.get("links",[]) else "Нет рейсов между городами. Открыть рынки."
			if not p.local and not sim.realm.lost_camp and not sim.realm.packed:
				var market: String="Вдали от тракта" if not sim.at_road() else ("Ярмарка рядом" if sim.market_open() else "Ярмарка закрыта")
				mark_at(sim.realm.camp,M.Homes.CAMP,market,game.GREEN if sim.market_open() else game.GOLD,"trade")
			for leg: Dictionary in q.get("links",[]):
				var txt: String=game.signed_num(leg.amount)+"   ·   "+game.num(leg.guard)
				mark_at(p.point(sim,leg.id),leg.id,txt,game.RED if leg.why else game.GREEN if leg.enemy else game.GOLD,"war" if leg.why else "shield")
			var freight:=sim.freight.quote(sim)
			var note: String="Шу   "+game.signed_num(freight.player)
			if not freight.open: note="Шу   ·   путь закрыт"
			mark_at(Vector2.ZERO,6,note,game.GREEN if freight.present else game.GOLD if freight.open else game.RED,"shield" if freight.present else "trade")
		FIELDS:
			main_legend.text="Пастбища   ·   корм и нагрузка стад"
			status.text="Зелёный — запас. Золото — нехватка. Красный — нет права."
			game.map_text.pasture_generation=-1
		POLITICS:
			main_legend.text=game.shortcut_hint("Дипломатия   ·   отношение к нам   ·   F2")
			status.text="Бирюза — доверие. Синий — свои. Красный — война. ? — неизвестно."
			var loc:=PackedVector4Array()
			var wash:=PackedVector4Array()
			for id: int in P.ACTORS:
				if id in P.STATES and p.owner(id)!=id: continue
				var spot:=p.point(sim,id)
				var col:=S.colour(sim,p.office,id)
				loc.append(Vector4(spot.x,spot.y,108. if id in P.STATES else 57.,1.))
				wash.append(Vector4(col.r,col.g,col.b,1.))
				var text: String=P.title(id)
				if id!=p.office:
					text+="  "+("%+d"%p.attitude(id,p.office) if S.known(sim,id,p.office) else "?")
				var relation:=S.forms(sim,p.office,id)
				var highlight: Color=Color(S.COLOURS[relation[0]]) if relation else col.lightened(.44)
				mark_at(spot,id,text,highlight,S.ICONS[relation[0]] if relation else "flag")
			game.field.land.set_shader_parameter("courts",loc)
			game.field.land.set_shader_parameter("court_wash",wash)

func mark_at(spot: Vector2,id: int,what: String,tint: Color,icon: String) -> void:
	var width: float=game.strong.get_string_size(what,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+41.
	marks.append([game.field.point(spot.x,spot.y),id,what,tint,icon,width])

func draw(canvas: Control) -> void:
	if game.theme_layer==NORMAL: return
	hit.clear()
	if army_panel.visible: canvas.shapes.append(army_panel.get_rect())
	for item: Array in marks:
		var pos: Vector2=game.view.unproject_position(item[0]).round()
		if not Rect2(Vector2.ZERO,canvas.size).grow(18.).has_point(pos): continue
		var rect:=Rect2(Vector2.ZERO,Vector2(item[5],32))
		var at:=pos-Vector2(roundf(rect.size.x*.5),0.)
		for shift: Vector2 in [Vector2(0,22),Vector2(0,-68),Vector2(55,47),Vector2(-66,47),Vector2(71,-105),Vector2(-71,-105),Vector2(0,90)]:
			rect.position=at+shift
			if not canvas.clear_at(rect): continue
			var start:=Vector2(clampf(pos.x,rect.position.x+10.,rect.end.x-10.),rect.position.y if pos.y<rect.position.y else rect.end.y)
			canvas.draw_line(pos,start,game.DEEP,3.,true)
			canvas.draw_line(pos,start,item[3],1.3,true)
			canvas.draw_circle(pos,3.,item[3])
			badge_style.border_color=item[3]
			canvas.draw_style_box(badge_style,rect)
			canvas.draw_texture_rect(Icons.get_icon(item[4]),Rect2(rect.position+Vector2(7,6),Vector2(20,20)),false,item[3])
			canvas.draw_string(game.strong,rect.position+Vector2(32,22),item[2],HORIZONTAL_ALIGNMENT_LEFT,-1,16,game.MILK)
			hit[item[1]]=rect
			break

func pick(pos: Vector2) -> bool:
	for id: int in hit:
		if not hit[id].has_point(pos): continue
		match game.theme_layer:
			POLITICS:
				if id==sim.politics.office: game.banner.open()
				else: game.foreign_affairs(id)
			ARMIES: game.select(id)
			TRADE:
				if id==M.Homes.CAMP: game.budget_window.open_food(id)
				else: game.budget_window.open_markets(id)
		return true
	return false
