extends "res://ui/kit.gd"

const SEAL = preload("res://art/seal.svg")
const SCENES = [preload("res://art/steppe.svg"),preload("res://art/city.svg"),preload("res://art/mountains.svg")]
const TOP := 84
const SIDE := 376
const FOOT := 98
const OVERVIEW := Vector2(550,363)
var w: World
var map := Atlas.new()
var hud: Control
@onready var camera: Camera2D = $Camera
var selected: int = World.START
var moving := -1
var replaying := false
var skip := false
var show_turns := true
var acting := -1
var progress := ""
var modal := ""
var zoom := 1.0
var pan := OVERVIEW
var dragging := false
var origin := Vector2.ZERO
var previous := Vector2.ZERO
var width := 1440.0
var height := 850.0
var play: Rect2
var hint: Panel
var info: Label
var feedback := ""
var last_focus := ""
var pending := ""
var path := World.SAVE

func _ready() -> void:
	init_style()
	w = World.new(randi())
	$Atlas.add_child(map)
	map.setup(w,serif,bold,strong)
	get_viewport().size_changed.connect(resize)
	if DisplayServer.get_name() != "headless":
		get_window().min_size = Vector2i(960,560)
		var available := DisplayServer.screen_get_usable_rect(get_window().current_screen)
		if get_window().size.y+40 > available.size.y or get_window().size.x > available.size.x:
			get_window().mode=Window.MODE_MAXIMIZED
	if FileAccess.file_exists(path):
		feedback="Есть сохранённая партия. Нажмите F9 для загрузки."
	resize()

func resize() -> void:
	var sz := get_viewport().get_visible_rect().size
	width=sz.x
	height=sz.y
	play=Rect2(0,TOP,width-SIDE,height-TOP-FOOT)
	locate()
	refresh()

func locate() -> void:
	var fit := minf(play.size.x/1100,play.size.y/690.0)
	var z := fit*zoom
	pan.x=clampf(pan.x,150,945)
	pan.y=clampf(pan.y,105,620)
	camera.zoom=Vector2.ONE*z
	camera.position=pan+(Vector2(width,height)*0.5-play.get_center())/z
	camera.force_update_scroll()
	map.update_zoom(zoom)

func zoom_by(factor: float, center: Vector2=Vector2.ZERO) -> void:
	var before := camera.zoom.x
	zoom=clampf(zoom*factor,0.85,3.35)
	locate()
	if center!=Vector2.ZERO:
		pan += (center-play.get_center())*(1.0/before-1.0/camera.zoom.x)
		locate()

func home() -> void:
	pan=OVERVIEW
	zoom=1
	locate()

func at_screen(pos: Vector2) -> int:
	return map.pick((pos-play.get_center())/camera.zoom.x+pan)

func _input(event: InputEvent) -> void:
	if replaying:
		if event is InputEventKey and event.pressed and event.keycode in [KEY_ESCAPE,KEY_SPACE]:
			skip=true
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if moving!=-1: set_move(-1)
				elif modal!="": close()
				else: show_modal("menu")
			KEY_F11:
				var full := get_window().mode == Window.MODE_FULLSCREEN
				get_window().mode = Window.MODE_WINDOWED if full else Window.MODE_FULLSCREEN
			KEY_F5: if modal=="": save_game()
			KEY_F9: if modal=="" and FileAccess.file_exists(path): show_modal("load")
			KEY_B: if modal=="": show_modal("budget")
			KEY_SPACE: if modal=="" and not w.over: advance()
			KEY_HOME: if modal=="": home()
			KEY_F1: if modal=="": show_modal("help")
			KEY_L: if modal=="": show_modal("history")
			_: return
		get_viewport().set_input_as_handled()
	if modal!="": return
	if event is InputEventMouseMotion:
		if dragging:
			pan -= (event.position-previous)/camera.zoom.x
			previous = event.position
			locate()
		hover(event.position)
	if event is InputEventMouseButton and not event.pressed and event.button_index in [1,2,3] and dragging:
		dragging=false
		if event.button_index==1 and event.position.distance_to(origin)<5 and play.has_point(event.position):
			var badge:=map.hit((event.position-play.get_center())/camera.zoom.x+pan)
			var id: int=badge.at if badge else at_screen(event.position)
			if badge and badge.owner==0 and (moving<0 or selected==id):
				selected=id
				var unit_id: int=badge.id
				for unit in w.formations(0,id):
					if unit.left>0:
						unit_id=unit.id
						break
				set_move(-1 if moving>=0 else unit_id)
			elif id>=0: choose(id)

func _unhandled_input(event: InputEvent) -> void:
	if replaying or modal!="" or not event is InputEventMouseButton or not event.pressed or not play.has_point(event.position): return
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP: zoom_by(1.16,event.position)
		MOUSE_BUTTON_WHEEL_DOWN: zoom_by(1/1.16,event.position)
		MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE:
			if moving>=0 and event.button_index==2:
				set_move(-1)
				return
			origin=event.position
			previous=origin
			dragging=true

func hover(pos: Vector2) -> void:
	var id := at_screen(pos) if play.has_point(pos) and not dragging else -1
	hint.visible=id>=0
	if id!=map.hover:
		map.hover=id
		map.labels.queue_redraw()
	if id<0: return
	var p := w.provinces[id]
	var s: String = w.terrain[id].name+"   ·   "+w.countries[p.owner].name
	var badge:=map.hit((pos-play.get_center())/camera.zoom.x+pan)
	if badge and badge.owner==0 and moving<0:
		var count:=w.formations(0,badge.at).size()
		if count>1: s+="\nОтрядов — %d. Объединить их можно справа."%count
		else: s+="\nЩёлкните по армии, затем по соседней земле"
	if p.control!=p.owner: s+="\nКонтроль — "+w.countries[p.control].name
	if moving>=0:
		var why := w.reason(0,"move",moving,id)
		s+="\n"+("Перейти сейчас" if why=="" else why)
	if id==selected and moving<0 and not badge: hint.hide()
	info.text=s
	hint.size=Vector2(sans.get_multiline_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+26,14+22*(s.count("\n")+1))
	info.size=hint.size-Vector2(18,8)
	hint.position=Vector2(minf(pos.x+17,play.end.x-hint.size.x-4),minf(pos.y+22,play.end.y-hint.size.y-4))

func choose(id: int) -> void:
	if moving>=0 and id==selected:
		set_move(-1)
		return
	if moving>=0:
		var why := w.reason(0,"move",moving,id)
		if why!="":
			feedback=why
		else:
			var u:=w.army(moving)
			sounds.play("horse" if u.foot==0 else "foot")
			w.steps.clear()
			w.act(0,"move",moving,id)
			map.animate(w.steps,0.65)
			selected=id
			if u.size<=0 or u.left<=0: moving=-1
			feedback="Армия разбита" if u.size<=0 else ""
	else:
		selected=id
		feedback=""
		sounds.play("tap")
	refresh()

func set_move(id: int) -> void:
	feedback=""
	moving=id
	if id>=0:
		var u:=w.army(id)
		if u.is_empty() or u.left==0:
			feedback="Все переходы этой армии уже использованы"
			moving=-1
		else:
			selected=u.at
			sounds.play("tap")
	modal=""
	refresh()

func order(action: String,target: int) -> void:
	var why := w.reason(0,action,target)
	moving=-1
	if why!="":
		feedback=why
	else:
		w.act(0,action,target)
		feedback=""
		if action=="join" and w.countries[target].alive: feedback="Племя отклонило предложение."
		if action in ["develop","recruit","foot"]: sounds.play("coin")
		elif action in ["break","war","cancel_trade"] or feedback!="": sounds.play("low")
		elif action not in ["merge","split"]: sounds.play("accord")
		if action=="merge":
			var group:=w.formations(0,target)
			if group[0].left>0: moving=group[0].id
	modal=""
	refresh()

func confirm_action(action: String) -> void:
	pending=action
	show_modal("confirm")

func advance() -> void:
	if replaying or w.over: return
	replaying=true
	moving=-1
	dragging=false
	skip=not show_turns
	feedback=""
	var stored_zoom:=zoom
	var stored_pan:=pan
	var detailed:=map.detail
	if not skip: home()
	for a in range(1,w.countries.size()):
		if not w.countries[a].alive: continue
		acting=a
		w.faction_turn(a)
		if not skip:
			map.active_country=a
			progress=describe_steps(w.steps)
			map.animate(w.steps,0.74)
			refresh()
			var interval:=0.72 if not w.steps.is_empty() else 0.27
			while interval>0 and not skip:
				await get_tree().process_frame
				interval-=get_process_delta_time()
		if w.over: break
	w.end_season()
	map.active_country=-1
	map.fade_trace(0.0)
	pan=stored_pan
	zoom=stored_zoom
	locate()
	map.detail=detailed
	map.fade_labels()
	replaying=false
	acting=-1
	sounds.play("season")
	if w.over: modal="end"
	refresh()

func describe_steps(steps: Array) -> String:
	var titles:={"recruit":"Найм конницы","foot":"Найм пехоты","develop":"Развитие","move":"Переход","gift":"Дар","ally":"Союз","war":"Война","trade":"Торговля","white":"Мир","cede":"Уступка","annex":"Аннексия","join":"Присоединение"}
	var actions:=PackedStringArray()
	for step: Dictionary in steps:
		var title: String=titles.get(step.what,"Переговоры")
		if step.has("other"): title+=" · "+str(w.countries[step.other].name)
		elif step.at>=0: title+=" · "+str(w.terrain[step.at].name)
		actions.append(title)
	return "   /   ".join(actions) if actions else "Без действий"

func skip_turns() -> void:
	skip=true

func replay_bar() -> void:
	hud.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_DISABLED
	var lock:=panel(hud,0,0,width,height,Color.TRANSPARENT)
	lock.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_ENABLED
	var bg:=panel(lock,0,height-FOOT,play.size.x,FOOT,DARK,GOLD)
	stripe(bg,24,23,16,16,map.dye(acting))
	label(bg,"Ход державы   ·   "+str(w.countries[acting].name),54,10,740,36,21,MILK,bold)
	var line:=label(bg,progress,25,47,play.size.x-70,40,16,GOLD,strong)
	line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	button(lock,"Пропустить   ·   Пробел",width-SIDE+23,height-76,330,55,skip_turns,"next","gold")

func save_game() -> void:
	if w.over: return
	feedback="Партия сохранена." if w.save(path) else "Не удалось записать сохранение."
	modal=""
	refresh()

func start(load_save: bool) -> void:
	var next := World.read(path) if load_save else World.new(randi())
	if next==null:
		feedback="Не удалось прочитать сохранение."
		close()
		return
	w=next
	map.game=w
	selected=World.START if w.lands(0).is_empty() or World.START in w.lands(0) else w.lands(0)[0]
	moving=-1
	modal="end" if w.over else ""
	feedback="Партия загружена." if load_save else ""
	home()
	refresh()

func show_modal(id: String) -> void:
	moving=-1
	dragging=false
	feedback=""
	modal=id
	refresh()

func close() -> void:
	modal=""
	refresh()

func toggle_map() -> void:
	map.detail=not map.detail
	map.fade_labels()
	refresh()

func refresh() -> void:
	var previous_focus := get_viewport().gui_get_focus_owner()
	if previous_focus: last_focus = previous_focus.get_meta("title","")
	if hud:
		$HUD.remove_child(hud)
		hud.queue_free()
	hud = Control.new()
	hud.theme=skin
	hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	$HUD.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map.selected=selected
	map.moving=moving
	map.hover=-1
	map.refresh()
	header()
	sidebar()
	map_controls()
	chronicle()
	hint=panel(hud,0,0,240,38,DEEP,LINE,4)
	hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
	info=label(hint,"",10,4,220,30,16)
	hint.hide()
	if replaying:
		replay_bar()
	elif modal!="":
		hud.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_DISABLED
		dialog()
	elif last_focus!="":
		for b: Node in hud.find_children("*","Button",true,false):
			if not b.disabled and b.get_meta("title","")==last_focus:
				b.grab_focus()
				break

func header() -> void:
	var bar := panel(hud,0,0,width,TOP,DARK)
	stripe(bar,0,TOP-3,width,2,LINE)
	stripe(bar,0,TOP-1,width,1,GOLD)
	art(bar,SEAL,19,12,58,58)
	label(bar,"Великая степь",89,9,210,37,25,MILK,bold)
	label(bar,"КАЗАХСКОЕ ХАНСТВО",90,44,205,25,14,GOLD,strong)
	var s := w.totals(0)
	var c := w.countries[0]
	var rows := [
		["gold","Золото",num(c.gold),signed_num(s.gold),"Доход %d, содержание армии %d за сезон." % [s.income,s.upkeep]],
		["herd","Скот",num(s.herd),signed_num(s.stock),"Прирост %d, расход %d за сезон." % [s.births,s.food]],
		["people","Население",num(s.people),"","Жители свободных провинций ханства."],
		["flag","Армия",num(s.troops),"","Общая численность ваших армий."],
		["authority","Авторитет",num(c.authority),"/ 100","Помогает присоединять племена. Ниже 30 возможны отделения."]]
	var step := (width-584)/5
	for i in rows.size():
		var x := 303+i*step
		stripe(bar,x,19,1,44,DIM)
		var slot := panel(bar,x+2,4,step-3,72,Color.TRANSPARENT)
		slot.tooltip_text=rows[i][4]
		if i<4:
			slot.tooltip_text+="\nНажмите для открытия сезонной сводки"
			slot.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
			slot.gui_input.connect(open_budget)
		icon(slot,rows[i][0],12,21,30)
		label(slot,rows[i][1],52,7,step-54,25,15,MUTED,strong)
		var value: String = rows[i][2]
		var fs := 22 if value.length()<7 else 18
		var part: String = rows[i][3]
		while fs > 14 and strong.get_string_size(value,0,-1,fs).x + strong.get_string_size(part,0,-1,14).x > step-61:
			fs-=1
		label(slot,value,51,30,step-52,33,fs,MILK,strong)
		var px := 56+strong.get_string_size(value,0,-1,fs).x
		if rows[i][3]!="":
			label(slot,part,px,35,maxf(10,step-px),26,14,MUTED if i==4 else (GREEN if part.begins_with("+") else RED),strong)
	var base := width-281
	stripe(bar,base,19,1,44,DIM)
	icon(bar,["spring","season","autumn","winter"][w.turn%4],base+16,24,32)
	label(bar,World.SEASONS[w.turn%4],base+57,9,112,32,21,MILK,serif)
	label(bar,"%d год" % (1465+floori(w.turn/4.0)),base+58,40,116,28,16,GOLD,strong)
	button(bar,"",width-114,21,42,41,show_modal.bind("help"),"help","flat","Правила и управление  ·  F1")
	button(bar,"",width-61,21,42,41,show_modal.bind("menu"),"menu","flat","Меню  ·  Esc")

func map_controls() -> void:
	var x := play.end.x - 62
	var y := play.end.y - 158
	for i in 3:
		var cb: Callable = [zoom_by.bind(1.2),zoom_by.bind(1/1.2),home][i]
		button(hud,"",x,y+i*47,43,42,cb,["plus","minus","center"][i],"flat",["Приблизить","Отдалить","Вся карта  ·  Home"][i])
	button(hud,"Державы" if map.detail else "Города",14,play.end.y-58,104,40,toggle_map,"","flat","Сменить подписи на карте")
	button(hud,"Шёлковый путь",125,play.end.y-58,166,40,toggle_silk,"","active" if map.show_silk else "flat","Показать или скрыть торговые пути")
	button(hud,"Сводка",298,play.end.y-58,100,40,show_modal.bind("budget"),"","flat","Доходы и расходы  ·  B")
	if moving>=0 or feedback!="":
		var text := feedback if feedback!="" else "Выбрано %d    ·    Переходов %d    ·    Соседняя земля или Esc" % [w.army(moving).size,w.army(moving).left]
		var b := panel(hud,play.get_center().x-275,TOP+12,550,42,DEEP,GOLD,4)
		b.mouse_filter=Control.MOUSE_FILTER_IGNORE
		label(b,text,4,2,542,37,16,MILK,strong,HORIZONTAL_ALIGNMENT_CENTER)

func chronicle() -> void:
	var bar := panel(hud,0,height-FOOT,play.size.x,FOOT,DEEP)
	stripe(bar,0,0,play.size.x,2,LINE)
	button(bar,"Летопись",14,26,149,47,show_modal.bind("history"),"book","bare","Все события  ·  L")
	stripe(bar,170,20,1,58,DIM)
	var news := w.front_page()
	for i in news.size():
		var e := news[i]
		var y := 17+i*32
		label(bar,w.date(e.t),194,y,107,28,15,GOLD,strong)
		var l := label(bar,e.msg,308,y,play.size.x-386,28,16,RED if e.tag=="war" else TEXT)
		l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	button(bar,"",play.size.x-62,27,43,43,show_modal.bind("history"),"up","flat","Открыть летопись")

func sidebar() -> void:
	var h := height-TOP
	var bar := panel(hud,width-SIDE,TOP,SIDE,h,DARK)
	stripe(bar,0,0,2,h,LINE)
	var p := w.provinces[selected]
	var d: Dictionary = w.terrain[selected]
	var a: int = p.owner
	var c := w.countries[a]
	var free: bool = a==0 and p.control==0
	var art_h := 136.0
	art(bar,SCENES[d.type],2,0,SIDE-2,art_h)
	stripe(bar,2,art_h,SIDE-2,2,LINE)
	var tag := panel(bar,20,art_h-43,110,31,Color("102526ec"),LINE,3)
	icon(tag,["tent","city","mount"][d.type],9,5,20)
	label(tag,World.LAND[d.type],36,1,70,28,15,MILK,strong)
	var route:=w.route_info(selected)
	if route.links>0:
		var badge:=panel(bar,142,art_h-43,211,31,Color("102526ec"),LINE,3)
		var title:="Торговый узел" if route.links>=3 else "Шёлковый путь"
		label(badge,"%s  ·  +%d" % [title,route.tolls],9,0,193,30,15,GOLD,strong,HORIZONTAL_ALIGNMENT_CENTER)
		badge.tooltip_text="Открыто путей — %d из %d. При трёх открытых путях узел приносит ещё 3 золота."%[route.open,route.links]
	label(bar,d.name,22,art_h+10,340,43,31,MILK,bold)
	stripe(bar,24,art_h+61,12,12,map.dye(a))
	label(bar,c.name,44,art_h+50,311,31,18,map.dye(a).lightened(0.28),strong)
	ornament(bar,23,art_h+91,330)
	var stats := [["people","Жители",num(p.people)],["herd","Скот",num(p.herd)],["gold","Доход",signed_num(w.income(selected)) if a==p.control else "0"]]
	for j in 3:
		var x := 23+j*115
		icon(bar,stats[j][0],x,art_h+110,21)
		label(bar,stats[j][1],x+26,art_h+105,79,28,15,MUTED)
		label(bar,stats[j][2],x,art_h+133,98,29,21,GREEN if j==2 else MILK,strong)
	var y := art_h+178
	if p.control!=a:
		label(bar,"Оккупация  ·  "+str(w.countries[p.control].name),23,y,334,26,16,RED,strong)
		y+=32
	if free:
		label(bar,"Развитие",23,y,220,26,19,MILK,serif)
		label(bar,"Уровень %d / 10" % p.level,218,y,133,26,16,GOLD,strong,HORIZONTAL_ALIGNMENT_RIGHT)
		for i in 10: stripe(bar,23+i*33,y+35,29,6,GOLD if i<p.level else DIM)
		var tip := "За сезон дополнительно %d золота и %d скота при текущих запасах." % [w.income(selected,1)-w.income(selected),w.growth(selected,1)-w.growth(selected)]
		action_button(bar,"Развить провинцию","develop",selected,y+57,"rise",w.price(selected),tip)
		for j in 2:
			var kind: String=["recruit","foot"][j]
			var why:=w.reason(0,kind,selected)
			var hire_tip: String=["100 жителей, 2 перехода. Содержание — 1 золота и 12 скота.","200 жителей, 1 переход. Содержание — 1 золота и 12 скота."][j]
			var hire:=button(bar,["Конница","Пехота"][j],23+j*169,y+108,161,48,order.bind(kind,selected),["horse","foot"][j],"",why if why else hire_tip,why!="")
			hire.text=""
			label(hire,["100 всадников","200 пехотинцев"][j],36,1,124,24,14,MILK if why=="" else MUTED,strong)
			label(hire,"%d золота"%World.COST[kind],36,23,120,21,14,GOLD if why=="" else MUTED)
		y+=170
	elif a!=0:
		var r := w.relation(0,a)
		var relation := "Война" if w.war(0,a) else ("Союз" if r.ally else ("Перемирие" if r.truce>w.turn else "Мир"))
		label(bar,"Отношения   %+d" % r.score,23,y,207,28,18,TEXT,strong)
		label(bar,relation,202,y,148,28,17,RED if w.war(0,a) else GREEN,strong,HORIZONTAL_ALIGNMENT_RIGHT)
		label(bar,"%s    ·    Авторитет %d" % [World.TEMPER[c.kind],c.authority],23,y+31,330,26,16,MUTED)
		button(bar,"Переговоры",23,y+69,330,45,show_modal.bind("talk"),"dip","active")
		y+=131
	else:
		label(bar,"Оккупированная земля не даёт дохода.",23,y,330,36,16,MUTED)
		button(bar,"Переговоры",23,y+48,330,43,open_talk.bind(p.control),"dip","active")
		y+=109
	ornament(bar,23,y,330)
	army_panel(bar,y+12,h-142-y)
	var wars := 0
	var offers := 0
	for i in range(1,w.countries.size()):
		if w.war(0,i): wars+=1
		if w.relation(0,i).offer!="": offers+=1
	var status := "Дипломатия"
	if wars: status+="   ·   Война (%d)"%wars
	if offers: status+="   ·   Почта (%d)"%offers
	button(bar,status,23,h-133,330,43,show_modal.bind("countries"),"dip","war" if wars else ("active" if offers else "flat"))
	button(bar,"Следующий сезон",23,h-76,330,55,advance,"next","gold","Завершить ход  ·  Пробел",w.over)

func action_button(parent: Node,title: String,action: String,id: int,y: float,glyph: String,cost: int,tip: String) -> void:
	var why := w.reason(0,action,id)
	var b := button(parent,title,23,y,330,44,order.bind(action,id),glyph,"",why if why else tip,why!="")
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	for style in ["normal","hover","pressed","disabled"]:
		b.get_theme_stylebox(style).content_margin_left=14
	icon(b,"gold",257,11,21,GOLD if why=="" else MUTED)
	label(b,num(cost),280,5,40,32,16,GOLD if why=="" else MUTED,strong,HORIZONTAL_ALIGNMENT_CENTER)

func army_panel(bar: Node,y: float,h: float) -> void:
	var units: Array[Dictionary]=[]
	for u in w.armies:
		if u.at==selected: units.append(u)
	label(bar,"Армии   ·   %d"%units.size(),23,y,172,29,18,MILK,serif)
	if w.formations(0,selected).size()>1:
		button(bar,"Объединить",194,y-4,159,33,order.bind("merge",selected),"merge","active","Объединить все свои отряды здесь")
	if units.is_empty():
		label(bar,"Здесь нет войск",23,y+33,330,29,16,MUTED)
		return
	var list := scroll_box(bar,23,y+35,335,h-42)
	list.add_theme_constant_override("separation",5)
	for u in units:
		var row := Control.new()
		row.custom_minimum_size.y=40
		list.add_child(row)
		var kind:=World.unit_type(u)
		if u.owner==0:
			var txt:="%s   ·   %d/%d пер."%[num(u.size),u.left,World.speed(u)]
			var tip:="Конница %d, пехота %d. Выберите армию и нажмите на соседнюю землю."%[u.size-u.foot,u.foot]
			button(row,txt,0,0,253,39,set_move.bind(-1 if moving==u.id else u.id),kind,"active" if moving==u.id else "flat",tip,u.left<=0)
			button(row,"",263,0,44,39,order.bind("split",u.id),"split","flat","Разделить по родам войск или пополам",u.size<2)
		else:
			icon(row,kind,0,8,24,map.dye(u.owner).lightened(0.3))
			label(row,num(u.size),32,3,77,33,18,MILK,strong)
			label(row,w.countries[u.owner].name,102,2,222,34,15,TEXT)

var counterpart := -1

func open_talk(id: int) -> void:
	counterpart=id
	show_modal("talk_other")

func dialog() -> void:
	var veil := panel(hud,0,0,width,height,Color("081112bb"))
	veil.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_ENABLED
	var titles := {"budget":"Сводка за сезон","menu":"Меню игры","end":"Ханство пало","history":"Летопись","countries":"Дипломатия","talk":"Переговоры","talk_other":"Переговоры","help":"Совет хана","new":"Новая игра","load":"Загрузить партию","confirm":"Подтвердить решение"}
	var dims: Vector2 = {"budget":Vector2(818,716),"menu":Vector2(478,588),"end":Vector2(510,346),"history":Vector2(890,690),"countries":Vector2(718,674),"talk":Vector2(596,682),"talk_other":Vector2(596,682),"help":Vector2(766,712)}.get(modal,Vector2(530,258))
	var x := dims.x
	var h := dims.y
	var d := panel(veil,(width-x)*0.5,(height-h)*0.5,x,h,DARK,GOLD,6)
	label(d,titles[modal],30,17,x-92,45,28,MILK,bold)
	var exit := button(d,"",x-65,22,38,38,close,"close","bare","Закрыть")
	exit.grab_focus()
	ornament(d,28,77,x-56)
	match modal:
		"budget": show_budget(d)
		"menu":
			for i in 6:
				var cb: Callable = [close,save_game,show_modal.bind("load"),show_modal.bind("new"),show_modal.bind("help"),get_tree().quit][i]
				button(d,["Вернуться к карте","Сохранить   ·   F5","Загрузить   ·   F9","Новая игра","Правила и управление","Выйти из игры"][i],34,98+i*59,x-68,47,cb,["map","save","load","spring","help","close"][i],"active" if i==0 else "","",(i==2 and not FileAccess.file_exists(path)) or (i==1 and w.over))
			button(d,"Звук   ·   "+("включён" if sounds.enabled else "выключен"),34,452,x-68,47,toggle_sound,"sound","flat")
			button(d,"Показ ходов   ·   "+("включён" if show_turns else "выключен"),34,511,x-68,47,toggle_turns,"next","flat")
		"new","load","confirm":
			var enemy: String = w.countries[counterpart].name if counterpart>=0 and counterpart<w.countries.size() else ""
			var msg := "Текущая партия будет заменена. Несохранённые изменения пропадут."
			if modal=="confirm":
				msg=("Объявить войну державе «%s»? Её союзники могут вступить в войну." if pending=="war" else "Расторгнуть союз с державой «%s»? Отношения снизятся на 40.") % enemy
			var txt := label(d,msg,33,90,x-66,75,18)
			txt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			button(d,"Отмена",33,181,216,48,close)
			var cb := order.bind(pending,counterpart) if modal=="confirm" else start.bind(modal=="load")
			button(d,"Подтвердить",x-249,181,216,48,cb,"","war" if modal=="confirm" else "active")
		"end":
			label(d,"Утрачены все владения. "+w.date()+".",34,97,x-68,48,18)
			button(d,"Новая игра",34,156,x-68,47,start.bind(false),"spring","active")
			button(d,"Загрузить сохранение",34,211,x-68,47,start.bind(true),"load","","",not FileAccess.file_exists(path))
			button(d,"Итоговая карта",34,266,x-68,47,close,"map")
		"countries":
			var list := scroll_box(d,27,98,x-54,h-126)
			var ids: Array[int]=[]
			for i in range(1,w.countries.size()):
				if not w.countries[i].alive: continue
				if w.relation(0,i).offer!="" or w.war(0,i): ids.push_front(i)
				else: ids.append(i)
			for i in ids:
				var r := w.relation(0,i)
				var status := "Война" if w.war(0,i) else ("Союз" if r.ally else ("Перемирие" if r.truce>w.turn else "Мир"))
				if r.trade: status+=" · Торговля"
				if r.offer!="": status={"white":"Белый мир?","trade":"Торговля?","ally":"Предложен союз"}[r.offer]
				var row := button(list,"",0,0,0,0,open_talk.bind(i),"","war" if w.war(0,i) else ("active" if r.offer!="" else "flat"))
				row.custom_minimum_size.y=47
				stripe(row,16,16,14,14,map.dye(i))
				label(row,w.countries[i].name,45,4,278,39,18,MILK,strong)
				label(row,"%+d" % r.score,325,4,72,39,17,GREEN if r.score>=0 else RED)
				label(row,status,392,4,160,39,17)
				icon(row,"next",591,13,21)
		"talk","talk_other":
			if modal=="talk": counterpart=w.provinces[selected].owner
			talk(d,counterpart)
		"history":
			var list := scroll_box(d,28,94,x-56,h-120)
			for e in w.history:
				var row := Control.new()
				list.add_child(row)
				var lines := ceili(sans.get_multiline_string_size(e.msg,0,665,17).y/sans.get_height(17))
				row.custom_minimum_size.y=maxi(1,lines)*25+9
				label(row,w.date(e.t),0,0,121,29,16,GOLD,strong)
				var highlight := RED if e.tag=="war" else GREEN
				var l := label(row,e.msg,131,3,675,row.custom_minimum_size.y,17,highlight if e.get("important",false) else TEXT)
				l.vertical_alignment=VERTICAL_ALIGNMENT_TOP
				l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		"help":
			var notes := [
				["Ваша цель","Правьте Казахским ханством сколько угодно. Утрата последней провинции завершает партию. Один ход равен сезону."],
				["Карта и приказы","Щёлкните по значку армии, затем по соседней земле. Конница идёт дважды, пехота и смешанная армия — один раз. Бой происходит сразу. Выберите отряды на панели, чтобы объединить или разделить."],
				["Хозяйство","Сводка (B) показывает налоги, торговлю и содержание. Шёлковый путь даёт пошлины, три открытых пути — бонус узла. Красный участок закрыт войной или оккупацией. Торговый договор доступен от +10."],
				["Переговоры","Дар даёт +25 к отношениям раз в сезон. От +40 доступен оборонительный союз, от +45 — присоединение соседнего племени. Высокий авторитет повышает шанс. Ниже 30 возможен раскол."],
				["Война и мир","В горах у защитника +35%. Штриховка означает оккупацию. После захвата земель откройте переговоры и выберите мирный договор. ИИ также может потребовать уступок."],
				["Управление","Пробел — новый сезон или пропуск ходов соседей. Esc — меню или отмена. F5 / F9 — сохранить / загрузить. F11 — полный экран. L — летопись. Home — вся карта. Масштаб меняется колесом."]]
			for i in notes.size():
				var y := 91+i*101
				label(d,notes[i][0],33,y,x-66,28,19,GOLD,strong)
				var l := label(d,notes[i][1],33,y+28,x-66,72,17)
				l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
				l.vertical_alignment=VERTICAL_ALIGNMENT_TOP

func talk(d: Panel,a: int) -> void:
	var r := w.relation(0,a)
	var c := w.countries[a]
	stripe(d,34,105,19,19,map.dye(a))
	label(d,c.name,66,91,462,44,24,MILK,bold)
	label(d,"%s   ·   %d пров.   ·   Армия %s   ·   Авторитет %d" % [World.TEMPER[c.kind],w.lands(a).size(),num(w.strength(a)),c.authority],34,137,503,32,16,MUTED)
	var status := "Война" if w.war(0,a) else ("Оборонительный союз" if r.ally else ("Перемирие" if r.truce>w.turn else "Мир"))
	label(d,"%s     /     Отношения %+d" % [status,r.score],34,172,503,31,18,RED if w.war(0,a) else GREEN,strong)
	var offer: String = r.offer
	var warn := "Договор даёт обеим сторонам 3 золота и повышает пошлины."
	if r.trade: warn="Торговля действует" if w.trading(0,a) else "Нет открытой границы. Доход по договору приостановлен."
	if w.war(0,a): warn="Наведите на недоступное условие мира, чтобы узнать причину."
	var offers:={"ally":"союз","white":"белый мир","trade":"торговый договор"}
	if offer!="": warn="Вам предлагают "+str(offers[offer])+". Выберите ответ ниже."
	label(d,warn,34,211,503,32,16,GOLD if offer!="" else MUTED)
	var actions := ["gift","cancel_trade" if r.trade else "trade","break" if r.ally else "ally","join","war"]
	if w.war(0,a): actions=["white","cede","annex"]
	elif not c.tribe: actions.erase("join")
	if offer!="": actions.append("decline")
	var names := {"trade":"Заключить торговый договор","cancel_trade":"Расторгнуть торговый договор","gift":"Улучшить отношения   ·   16 золота","ally":"Предложить союз","war":"Объявить войну","join":"Присоединить племя   ·   шанс %d%%"%w.join_chance(0,a),"break":"Расторгнуть союз","white":"Белый мир","cede":"Потребовать провинции   ·   %d"%w.taken(0,a),"annex":"Полная аннексия","decline":"Отклонить предложение"}
	for j in actions.size():
		var action: String=actions[j]
		var why := w.reason(0,action,a) if action!="decline" else ""
		var cb := order.bind(action,a)
		if action in ["war","break"]: cb=confirm_action.bind(action)
		if action=="decline": cb=decline.bind(a)
		var title: String=names[action]
		if offer==action: title="Принять предложение — "+str(offers[offer])
		button(d,title,34,257+j*52,528,44,cb,"","war" if action in ["war","break"] else ("active" if offer==action else ""),why,why!="")
	button(d,"К владениям на карте",34,610,528,44,focus_country.bind(a),"center","flat")

func decline(a: int) -> void:
	w.relation(0,a).offer=""
	close()

func focus_country(a: int) -> void:
	selected=w.lands(a)[0]
	pan=map.center(selected)
	zoom=1.5
	locate()
	close()

func open_budget(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		show_modal("budget")

func toggle_sound() -> void:
	sounds.toggle()
	refresh()

func toggle_turns() -> void:
	show_turns=not show_turns
	refresh()

func toggle_silk() -> void:
	map.show_silk=not map.show_silk
	refresh()

func show_budget(d: Panel) -> void:
	var s:=w.totals(0)
	label(d,"Прогноз по текущим владениям и войскам   ·   "+w.date(),30,90,758,28,17,MUTED)
	var stats:=[["Налоги",s.taxes],["Торговля",s.trade],["Армия",-s.upkeep],["Итого золота",s.gold]]
	for i in stats.size():
		var x:=30+i*192
		var tile:=panel(d,x,132,181,81,DEEP,LINE,4)
		label(tile,stats[i][0],15,7,158,26,16,MUTED,strong)
		label(tile,signed_num(stats[i][1]),14,32,162,40,25,GREEN if stats[i][1]>=0 else RED,bold)
	label(d,"Рынки  +%d      /      Шёлковый путь  +%d      /      Договоры  +%d" % [s.markets,s.silk,s.deals],31,227,756,30,18,GOLD,strong)
	label(d,"Скот за сезон   %s      ·      Прирост  +%d      ·      Жители  −%d      ·      Армия  −%d" % [signed_num(s.stock),s.births,s.civil,s.fodder],31,262,755,31,17,TEXT)
	ornament(d,30,310,756)
	var list:=scroll_box(d,30,329,760,359)
	budget_line(list,"Содержание по месту стоянки","Конница","Пехота","Золото","Скот",true)
	for i in w.terrain.size():
		var troops:=w.formations(0,i)
		if troops.is_empty(): continue
		var horse:=0
		var foot:=0
		var coins:=0
		var food:=0
		for u in troops:
			horse+=u.size-u.foot
			foot+=u.foot
			coins+=World.upkeep(u)
			food+=World.fodder(u)
		budget_line(list,w.terrain[i].name,num(horse),num(foot),num(-coins),num(-food))
	budget_line(list,"Доход провинций","Налог","Рынок","Путь","Итого",true)
	for i in w.lands(0):
		if w.provinces[i].control!=0:
			budget_line(list,w.terrain[i].name+" · оккупация","—","—","—","0")
		else:
			budget_line(list,w.terrain[i].name,num(w.taxes(i)),num(w.market(i)),num(w.route_info(i).tolls),num(w.income(i)))
	budget_line(list,"Торговые договоры","","","","Золото",true)
	for i in range(1,w.countries.size()):
		if w.relation(0,i).trade:
			budget_line(list,w.countries[i].name,"","","","+3" if w.trading(0,i) else "0")

func budget_line(list: VBoxContainer,title: String,a: String,b: String,c: String,d: String,head: bool=false) -> void:
	var row:=Control.new()
	row.custom_minimum_size.y=32
	list.add_child(row)
	if head: stripe(row,0,0,736,32,BUTTON)
	var col:=GOLD if head else TEXT
	label(row,title,9,0,298,32,16,col,strong)
	for i in 4:
		label(row,[a,b,c,d][i],300+i*107,0,100,32,16,col,strong,HORIZONTAL_ALIGNMENT_RIGHT)
