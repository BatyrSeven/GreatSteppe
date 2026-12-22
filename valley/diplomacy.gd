extends Control
## The overview uses the same camera and holdings as the map. Only the settled
## polity owns a province. The two mobile factions are anchored at their camps.
const March=preload("res://valley/march.gd")
const KHAN:=0
const CITY:=1
const TRIBE:=2
const NAMES:=["Казахское ханство","Владения Аккалы","Независимое племя"]
const SITES:=[9,6,10]
const GLYPHS:=["tent","city","flag"]
const TINT:=[Color("64d0bd"),Color("ebb469"),Color("c5b9f1")]
var game: Node
var sim: March
var panel: Panel
var chips: Array[Button]=[]
var selection:=CITY
var confirming:=false
var peace_choice:=-1
var saved: Dictionary={}
var anchors: Array[Vector2]=[]

func setup(root: Node,state: March) -> void:
	game=root
	sim=state
	theme=game.skin
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()

func open() -> void:
	if sim.encounter or sim.realm.defeated or visible or game.help.visible or game.orders.open_book or game.orders.warning: return
	game.orders.cancel_aim()
	game.view.drag=0
	game.orders.tell("")
	game.columns.finish()
	var cam: Camera3D=game.view
	saved={"goal":cam.goal,"zoom":cam.zoom_goal,"tilt":cam.tilt_goal,"yaw":cam.yaw_goal}
	cam.goal=Vector2(-52,-3)
	cam.yaw_goal=0.
	cam.preset(3)
	game.hud.hide()
	game.map_text.hide()
	game.orders.hide()
	game.field.land.set_shader_parameter("show_march",false)
	selection=TRIBE if game.map_text.selected==10 else CITY
	confirming=false
	peace_choice=-1
	show()
	layout()

func close() -> void:
	if not visible: return
	hide()
	if sim.realm.packed and game.map_text.selected==March.Homes.CAMP and sim.selected<0:
		game.map_text.selected=-1
		sim.choose(0)
	var cam: Camera3D=game.view
	cam.goal=saved.goal
	cam.zoom_goal=saved.zoom
	cam.tilt_goal=saved.tilt
	cam.yaw_goal=saved.yaw
	game.field.land.set_shader_parameter("relations",0)
	game.hud.show()
	game.map_text.show()
	game.orders.show()
	game.columns.refresh()
	game.sync()
	game.show_detail()
	confirming=false
	peace_choice=-1

func back() -> void:
	if confirming or peace_choice>=0: choose(CITY)
	else: close()

func choose(id: int) -> void:
	selection=id
	confirming=false
	peace_choice=-1
	layout()

func request_war() -> void:
	confirming=true
	layout()

func agree(declare: bool) -> void:
	if selection!=CITY or sim.war or (declare and not confirming): return
	sim.treaty(declare)
	game.sounds.play("low" if declare else "accord")
	choose(CITY)

func rent() -> void:
	if selection==CITY and sim.rent_winter():
		game.sounds.play("coin")
		choose(CITY)

func terms(transfer: bool) -> void:
	peace_choice=int(transfer)
	layout()

func sign_peace() -> void:
	if peace_choice<0 or not sim.peace(peace_choice==1): return
	game.sounds.play("accord")
	game.show_detail()
	choose(CITY)

func title_for(id: int) -> String:
	if id==CITY and sim.realm.owned: return "Округ Аккалы"
	return NAMES[id]

func status(id: int) -> String:
	if id==KHAN: return "Ваша держава"
	if id==TRIBE: return "Мир   ·   +20"
	if sim.realm.owned: return "В составе ханства"
	if sim.realm.occupied: return "Оккупация"
	if sim.war: return "Война"
	return "Проход открыт   ·   +10" if sim.passage else "Мир   ·   +10"

func color_for(id: int) -> Color:
	if id==CITY and sim.realm.owned: return TINT[KHAN]
	if id==CITY and sim.war: return game.RED
	if id==CITY and sim.passage: return game.GREEN
	return TINT[id]

func banner(host: Control,id: int,x: float,y: float,width: float) -> Button:
	var active:=selection==id
	var cell: Button=game.button(host,"",x,y,width,66,choose.bind(id),"","active" if active else "flat",title_for(id))
	var accent:=color_for(id)
	var edge: Color=accent if active else game.LINE
	cell.add_theme_stylebox_override("normal",game.box(Color("1c4743") if active else Color("102526f9"),edge,6))
	game.icon(cell,GLYPHS[id],14,17,32,accent)
	game.label(cell,title_for(id),58,4,width-62,32,18,game.MILK,game.strong)
	game.label(cell,status(id),59,33,width-63,25,15,accent,game.strong)
	return cell

func layout() -> void:
	if not visible: return
	for node in get_children():
		remove_child(node)
		node.queue_free()
	chips.clear()
	anchors.clear()
	var w:=size.x
	panel=game.panel(self,24,24,389,641,Color("0c2122f9"),game.GOLD,7)
	game.art(panel,game.SEAL,19,18,57,57)
	game.label(panel,"Дипломатия",88,12,293,43,28,game.MILK,game.bold)
	game.label(panel,sim.date().to_upper()+"    /    ДОЛИНА ШУ",90,53,277,22,14,game.GOLD,game.strong)
	game.ornament(panel,18,90,353)
	for i in 3:
		banner(panel,i,17,107+74*i,355)
		chips.append(banner(self,i,0,0,269))
		anchors.append(Vector2.ZERO)
	game.ornament(panel,18,342,353)
	details()
	var close_box: Panel=game.panel(self,w-224,24,200,56,game.DEEP,game.LINE,6)
	game.button(close_box,"К карте   Esc",6,6,188,44,close,"close","flat")
	var resources:=preload("res://valley/resources.gd").new()
	resources.setup(game,sim,self,430,w-240,18,true)
	var key: Panel=game.panel(self,(w+413-590)*.5,size.y-75,590,50,Color("0c2122f6"),game.LINE,6)
	game.icon(key,"city",17,12,25,color_for(CITY))
	game.label(key,"Граница владений",53,6,197,38,16,game.MILK,game.strong)
	game.icon(key,"tent",259,12,25,TINT[KHAN])
	game.label(key,"Ставки кочевых фракций",298,6,277,38,16,game.MILK,game.strong)
	game.field.land.set_shader_parameter("relations",3 if sim.war else (2 if sim.passage else 1))
	place_chips()

func details() -> void:
	var headline:=title_for(selection)
	if peace_choice>=0: headline="Передача округа" if peace_choice==1 else "Белый мир"
	if confirming: headline="Объявить войну?"
	game.label(panel,headline,19,356,353,39,22,game.MILK,game.bold)
	var lines: Array
	match selection:
		KHAN:
			var home: String=("Обоз в пути" if sim.realm.packed else "Ханская ставка")+"   ·   %d жителей"%sim.realm.population[9]
			lines=["Ваша держава","Орда утрачена" if sim.realm.lost_camp else home,"Войска ханства   ·   %d"%sim.total(),"Провинция Аккалы" if sim.realm.owned else "Городов во владении нет."]
		TRIBE:
			lines=["Кочевая фракция   ·   Мир","Родовая ставка   ·   1 500 жителей","В охране 300 всадников.","Племя не контролирует провинцию.","Договоров пока нет."]
		CITY:
			if peace_choice==1:
				lines=["Аккала уступает ханству весь округ.","Вместе с городом перейдут обе деревни.","У соседа нет других владений.","После мира откроются найм и стройка."]
			elif peace_choice==0:
				lines=["Округ останется у прежнего владельца.","Война завершится. Проход для ваших","войск будет открыт до конца похода."]
			elif sim.realm.owned:
				lines=["Казахское ханство   ·   Ваш округ","Город Аккала   ·   ур. %d"%sim.realm.level,"Деревни   ·   Сарыбулак и Кумдал","Мирный договор подписан."]
			elif sim.realm.occupied:
				lines=["Столица и обе деревни заняты.","До мира собственник не изменился.","Найм и стройка приостановлены.","Аккала готова уступить округ."]
			elif confirming:
				lines=["Противник   ·   Владения Аккалы","Война затронет весь округ.","Торговый путь закроется.","Орда лишится права на зимовку."]
			else:
				lines=["Оседлая держава   ·   Столица Аккала","Деревни   ·   Сарыбулак и Кумдал"]
				if sim.war:
					lines.append_array(["Состояние войны","Войска могут войти в округ.","При встрече можно выбрать тактику."])
				elif sim.passage:
					lines.append("Проход открыт для войск и обоза.")
					if sim.realm.grazing_until>sim.season:
						lines.append("Выпас до начала сезона")
						lines.append(March.calendar(sim.realm.grazing_until))
					else:
						lines.append("Выпас на два сезона, включая текущий")
						var why:=sim.grazing_error()
						game.button(panel,"Зимовка   ·   %d золота"%March.Homes.GRAZING_FEE,17,523,355,43,rent,"herd","active",why if why else "Право выпаса истечёт в начале сезона «%s»"%March.calendar(sim.season+2),not why.is_empty())
				else:
					lines.append_array(["Бесплатный проход для войск и обоза.","После этого можно купить выпас","на зимовке за 8 золота на два сезона."])
	for i in lines.size():
		game.label(panel,lines[i],20,403+i*29,351,28,16,game.TEXT if i<2 else game.MUTED,game.sans)
	if selection==CITY and sim.war:
		if peace_choice>=0:
			game.button(panel,"Отмена",17,577,135,45,choose.bind(CITY),"","flat")
			game.button(panel,"Подписать мир",161,577,211,45,sign_peace,"dip","active")
		else:
			game.button(panel,"Белый мир",17,577,156,45,terms.bind(false),"","flat")
			game.button(panel,"Присоединить",182,577,190,45,terms.bind(true),"city","active","Сначала займите Аккалу" if not sim.realm.occupied else "Условия передачи округа",not sim.realm.occupied)
	if selection==CITY and not sim.war and not sim.realm.owned:
		if confirming:
			game.button(panel,"Отмена",17,577,139,45,choose.bind(CITY),"","flat")
			game.button(panel,"Подтвердить",165,577,207,45,agree.bind(true),"","war")
		else:
			game.button(panel,"Проход открыт" if sim.passage else "Право прохода",17,577,171,45,agree.bind(false),"","active","Мирный проход по всей провинции",sim.passage)
			game.button(panel,"Объявить войну",196,577,176,45,request_war,"","war")

func _process(_dt: float) -> void:
	if visible: place_chips()

func place_chips() -> void:
	var offsets:=[Vector2(-161,93),Vector2(35,-110),Vector2(-198,-162)]
	for i in 3:
		var anchor: Vector2=game.view.unproject_position(game.map_text.world(SITES[i]))
		anchors[i]=anchor
		chips[i].position=(anchor+offsets[i]).round()
		chips[i].visible=game.view.scale_height>184. and absf(game.view.bearing)<.12 and not (i==KHAN and sim.realm.lost_camp)
	queue_redraw()

func _draw() -> void:
	for i in chips.size():
		if not chips[i].visible: continue
		var col:=color_for(i)
		var p:=anchors[i]
		var q:=chips[i].get_rect().get_center()
		draw_line(p,q,game.DEEP,4.,true)
		draw_line(p,q,col,2.,true)
		draw_circle(p,10.,game.DEEP,true,-1,true)
		draw_circle(p,7.,col,false,2.,true)
		draw_circle(p,3.,col,true,-1,true)
		if i==selection: draw_arc(p,15.,0,TAU,48,col,2.,true)

func pick(pos: Vector2) -> void:
	if confirming or peace_choice>=0: return
	for i in anchors.size():
		if chips[i].visible and anchors[i].distance_to(pos)<=25.:
			choose(i)
			return
	for site in [7,8]:
		var pt: Vector2=game.view.unproject_position(game.map_text.world(site))
		if pt.distance_to(pos)<24.:
			choose(CITY)
			return
	var at: Vector3=game.view.at(pos)
	var index: int=game.field.index(at.x,at.z)
	if game.field.routes[index*4+3]>128: choose(CITY)
