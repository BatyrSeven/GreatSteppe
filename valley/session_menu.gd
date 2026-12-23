extends Control
## One menu owns the start screen, pause, manual slots and safe resumption.
## Navigation never mutates the simulation until the player confirms.
const Archives=preload("res://valley/archives.gd")
const March=Archives.March
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
const RIGHT=HORIZONTAL_ALIGNMENT_RIGHT
const Frontispiece=preload("res://valley/frontispiece.gd")
enum { HOME, WRITE, READ, CONFIRM, SETTINGS, CREDITS, REALMS, ROLES }
var choice:=preload("res://valley/ascension.gd").new()
var album:=preload("res://valley/credits.gd").new()
var options:=preload("res://valley/options_window.gd").new()
var game: Node
var sim: March
var saves:=Archives.new()
var front:=false
var enabled:=false
var mode:=HOME
var last_page:=HOME
var question:=""
var selected:=-1
var error:=""
var list: Array=[]
var recent:=-1
var panel: Panel
var pending_auto:=false
var menu_time:=0.
var dim: Frontispiece

func setup(root: Node,campaign: March) -> void:
	game=root
	sim=campaign
	theme=game.skin
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	hide()

func start() -> void:
	if get_tree().current_scene!=game or OS.get_cmdline_user_args().has("--benchmark"): return
	get_tree().auto_accept_quit=false
	if not get_window().close_requested.is_connected(game.shutdown):
		get_window().close_requested.connect(game.shutdown)
	enabled=true
	game.start_profile()
	game.soundscape.weather.active=true
	game.soundscape.score.active=true
	title()
	if game.preferences.message:
		error=game.preferences.message
		layout()

func title() -> void:
	front=true
	menu_time=0.
	game.places.caravan.playing=true
	open()
	game.view.lock_zoom=false
	game.view.yaw_goal=-.17
	game.view.bearing=-.17
	game.view.zoom_goal=57.
	game.view.scale_height=57.
	game.view.tilt_goal=37.
	game.view.tilt=37.
	game.view.goal=Vector2(-17.,-9.)
	game.view.focus=game.view.goal
	game.view.aim()

func _process(dt: float) -> void:
	if visible and mode==SETTINGS: options.tick()
	if visible and mode==CREDITS: album.tick(game)
	if visible and front and mode==HOME:
		if not game.preferences.data.calm:
			menu_time+=minf(dt,.08)
			if is_instance_valid(dim): dim.illuminate(menu_time)
		game.view.yaw_goal=-.17+sin(menu_time*.075)*.09
		game.view.goal=Vector2(-17.+sin(menu_time*.089)*6.,-9.+sin(menu_time*.047)*3.)
		game.places.caravan.advance(minf(dt,.08))
		if not game.places.caravan.playing: game.places.caravan.toggle()
	if pending_auto and not sim.ending and not sim.encounter and sim.meetings.is_empty(): checkpoint()

func checkpoint(force:=false) -> void:
	if not enabled or front or sim.realm.defeated or sim.season<=0:
		pending_auto=false
		return
	pending_auto=not Archives.State.safe(sim)
	if pending_auto: return
	if force: saves.last_turn=-1
	if not saves.automatic(sim,view_state()):
		game.orders.tell("Автосохранение не удалось. "+saves.last_notice,true)
		game.orders.age=7.

func view_state() -> Dictionary:
	var cam: Camera3D=game.view
	return {"goal":cam.goal,"zoom":cam.zoom_goal,"tilt":cam.tilt_goal,"yaw":cam.yaw_goal,
		"site":game.map_text.selected,"layer":game.layer,"borders":game.edges,
		"trade":game.route_mode,"labels":game.map_text.show_names,"advice":game.guide.step,"theme":game.theme_layer}

func refresh_slots() -> void:
	list=saves.catalogue()
	recent=-1
	for entry: Dictionary in list:
		if entry.time and (recent<0 or entry.time>list[recent].time): recent=entry.id

func open(destination:=HOME) -> void:
	if sim.ending or sim.encounter or game.orders.warning or not sim.meetings.is_empty(): return
	if game.land_window.visible or game.orders.open_book or game.budget_window.visible or game.command_window.visible or game.diplomacy.visible: return
	if game.help.visible: game.toggle_help()
	game.view.drag=0
	game.view.velocity=Vector2.ZERO
	game.orders.cancel_aim()
	game.orders.hide()
	game.map_text.hide()
	game.hud.hide()
	game.field.land.set_shader_parameter("show_march",false)
	game.field.land.set_shader_parameter("moving_camp",false)
	refresh_slots()
	show()
	page(destination)

func close() -> void:
	if front: return
	hide()
	game.hud.show()
	game.map_text.show()
	game.orders.show()
	game.columns.refresh()
	game.sync()
	game.show_detail()
	if sim.court.pending: game.court_window.open()

func page(destination: int) -> void:
	if not front or destination!=HOME: game.sounds.play("page")
	mode=destination
	selected=-1
	question=""
	error=""
	layout()

func back() -> void:
	if mode==SETTINGS: options.back()
	elif mode==ROLES:
		choice.role=choice.nation
		page(REALMS)
	elif mode==CONFIRM: page(last_page)
	elif mode!=HOME: page(HOME)
	elif front: ask("quit")
	else: close()

func ask(key: String,slot: int=-1) -> void:
	last_page=mode
	question=key
	selected=slot
	mode=CONFIRM
	error=""
	layout()

func shortcut(key: Key) -> void:
	if key==KEY_ESCAPE: back()
	elif mode not in [CONFIRM,SETTINGS,CREDITS,REALMS,ROLES] and not front:
		if key==KEY_F5 and not sim.realm.defeated: save_to(Archives.QUICK)
		elif key==KEY_F9: quick_load()

func quick_save() -> void:
	if sim.realm.defeated or sim.ending or sim.encounter or front or game.orders.warning: return
	save_to(Archives.QUICK)

func quick_load() -> void:
	if not visible: open()
	if not visible: return
	if not list[Archives.QUICK].error:
		ask("load",Archives.QUICK)
	else:
		page(READ)
		error="Быстрая запись недоступна. Выберите другой поход."
		layout()

func save_to(slot: int) -> void:
	if not saves.store(slot,sim,view_state()):
		if visible:
			error=saves.last_notice
			layout()
		else: game.orders.updated(saves.last_notice,true)
		return
	if visible: close()
	game.sounds.play("save")
	game.orders.updated(saves.last_notice)

func choose_slot(slot: int) -> void:
	if mode==WRITE:
		if list[slot].error==Archives.EMPTY: save_to(slot)
		else: ask("save",slot)
	elif front: load_from(slot)
	else: ask("load",slot)

func load_from(slot: int) -> void:
	var entry:=saves.resume(slot,sim)
	if entry.has("error"):
		error=entry.error
		refresh_slots()
		layout()
		return
	if not sim.politics.active:
		sim.politics.begin(sim,March.Sovereignty.KAZAKH,March.Sovereignty.KAZAKH,sim.petitions.seed,true)
	return_to_map(entry.view,entry.notice)

func new_campaign() -> void:
	if front: choice.open(self)
	else: ask("new")

func begin(nation:=March.Sovereignty.KAZAKH,office: int=-1) -> void:
	var first: bool=front and recent<0 and not game.guide.dismissed
	sim.campaign(randi(),nation,office)
	saves.last_turn=-1
	var p:=sim.politics
	var v: Dictionary={} if p.office==p.KAZAKH else {"goal":p.point(sim,p.office),"zoom":90.}
	return_to_map(v,"Весна 1465 года   ·   "+p.title(p.office)+"   ·   "+p.leader(sim,p.office))
	if first and p.office==p.KAZAKH: game.guide.start()

func leave_campaign() -> void:
	# Do not build an intermediate playable map. Drop moving units and old
	# terrain state before the menu starts its spring panorama again.
	sim.reset()
	saves.last_turn=-1
	restore_scene({})
	game.orders.updated()
	game.sync()
	title()

func return_to_map(v: Dictionary,notice: String) -> void:
	front=false
	restore_scene(v)
	close()
	game.layout()
	game.orders.updated(notice)
	game.sounds.play("accord")
	game.orders.conclusion()

func restore_scene(v: Dictionary) -> void:
	game.guide.restore(v.get("advice",0))
	pending_auto=false
	game.follow=false
	game.orders.delivering=false
	game.columns.restart()
	game.places.caravan.restart()
	game.traces.clear()
	game.scenery.weather(-1.,sim.season)
	game.winter=sim.season%4==3
	game.frost=float(game.winter)
	game.layer=v.get("layer",0)
	game.theme_layer=v.get("theme",0)
	game.edges=v.get("borders",0)
	game.route_mode=v.get("trade",0)
	game.map_text.show_names=v.get("labels",true)
	game.map_text.selected=v.get("site",-1)
	game.orders.center_card.page=0
	game.orders.center_card.show_new=-1
	game.orders.pending_action={}
	game.orders.contract=-1
	game.orders.last_order={}
	game.orders.hover=-1
	game.orders.exit_line.clear()
	var cam: Camera3D=game.view
	cam.lock_zoom=false
	cam.velocity=Vector2.ZERO
	cam.goal=v.get("goal",Vector2(0,-15))
	cam.focus=cam.goal
	cam.yaw_goal=v.get("yaw",0.)
	cam.bearing=cam.yaw_goal
	cam.tilt_goal=v.get("tilt",47.)
	cam.tilt=cam.tilt_goal
	cam.zoom_goal=v.get("zoom",80.)
	cam.scale_height=cam.zoom_goal
	cam.aim()
	game.atlas=1. if game.layer==2 else 0.

func confirm() -> void:
	match question:
		"quit": game.shutdown("menu")
		"home": leave_campaign()
		"new": choice.open(self)
		"load": load_from(selected)
		"save": save_to(selected)

func layout() -> void:
	if not visible or size.x<1.: return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	panel=null
	if mode==HOME and front:
		show_title()
		return
	game.panel(self,0,0,size.x,size.y,Color("041419b0"))
	match mode:
		HOME: pause()
		WRITE,READ: slots()
		CONFIRM: confirmation()
		SETTINGS: options.draw()
		CREDITS: album.open(self)
		REALMS,ROLES: choice.draw()

func frame(w: int,h: int,caption: String,heading: String) -> void:
	panel=game.panel(self,roundf((size.x-w)/2.),roundf((size.y-h)/2.),w,h,game.DEEP,game.GOLD,8)
	game.art(panel,game.BADGE,24,19,58,58)
	game.label(panel,caption,100,15,w-200,24,14,game.GOLD,game.strong)
	game.label(panel,heading,98,37,w-174,40,28,game.MILK,game.bold)
	game.button(panel,"",w-65,20,44,42,back,"close","bare","Назад   ·   Esc")
	game.ornament(panel,24,93,w-48)

func show_title() -> void:
	var x:=roundf(clampf(size.x*.073,75.,175.))
	var y:=roundf((size.y-(710. if recent>=0 else 638.))*.5)
	var w:=420.
	var plate:=Vector2(x+w*.5,y+165.)
	dim=Frontispiece.new()
	dim.build(self,Vector2(minf(1080.,size.x*.75),size.y),plate,518.,true)
	var row:=y+374.
	var actions: Array[Button]=[]
	if recent>=0:
		var label: String=list[recent].title+"    /    "+March.calendar(list[recent].season)
		if list[recent].backup: label="Резервная запись   ·   "+March.calendar(list[recent].season)
		game.label(self,label,x,row-44,w,31,16,game.TEXT,game.strong,CENTER)
		actions.append(action("Продолжить",x,row,w,load_from.bind(recent),true))
		row+=73.
	actions.append(action("Новый поход",x,row,w,new_campaign,recent<0))
	row+=73. if recent<0 else 63.
	actions.append(action("Загрузить поход",x,row,w,page.bind(READ)))
	actions.append(action("Настройки",x,row+63.,w,options.begin.bind(self)))
	actions.append(game.button(self,"Об игре",x+18.,row+135.,167,45,page.bind(CREDITS),"","bare"))
	actions.append(game.button(self,"Выйти из игры",x+211.,row+135.,190,45,ask.bind("quit"),"","bare"))
	game.stripe(self,x+200.,row+148.,1,20,game.LINE)
	for i in actions.size():
		var b: Button=actions[i]
		b.focus_neighbor_top=b.get_path_to(actions[i-1])
		b.focus_neighbor_bottom=b.get_path_to(actions[(i+1)%actions.size()])
	actions[0].grab_focus()
	if error: game.label(self,error,42,size.y-47,914,36,16,game.RED,game.strong)

func action(caption: String,x: float,y: float,w: float,callback: Callable,primary:=false) -> Button:
	var b: Button=game.button(self,caption,x,y,w,60 if primary else 51,callback,"","gold" if primary else "flat")
	Frontispiece.finish(b,primary,game.bold if primary else game.strong)
	return b

func pause() -> void:
	frame(490,685,sim.date().to_upper(),"Великая степь")
	game.button(panel,"Вернуться к карте",30,117,430,53,close,"map","gold","Esc").grab_focus()
	game.button(panel,"Сохранить поход",30,183,430,49,page.bind(WRITE),"save","active","Быстрое сохранение   ·   F5",sim.realm.defeated)
	game.button(panel,"Загрузить поход",30,242,430,49,page.bind(READ),"load","flat","Быстрая загрузка   ·   F9")
	game.button(panel,"Управление",30,301,430,49,controls,"help","flat","F1")
	game.button(panel,"Настройки",30,360,430,49,options.begin.bind(self),"sound","flat")
	game.button(panel,"Новый поход",30,419,430,49,new_campaign,"tent","flat")
	game.ornament(panel,31,489,428)
	game.button(panel,"В главное меню",30,511,210,49,ask.bind("home"),"","flat")
	game.button(panel,"Выйти из игры",250,511,210,49,ask.bind("quit"),"","flat")
	game.label(panel,"F5   ·   Быстрая запись      F9   ·   Загрузка",18,579,454,33,16,game.MUTED,game.strong,CENTER)
	if error: game.label(panel,error,15,626,460,28,15,game.RED,game.strong,CENTER)
	else: game.button(panel,"Об игре",152,620,186,41,page.bind(CREDITS),"","bare")

func controls() -> void:
	close()
	game.toggle_help()

func slots() -> void:
	var writing:=mode==WRITE
	var height:=464 if writing else 716
	frame(790,height,"ПОХОДЫ ХАНСТВА","Сохранить поход" if writing else "Загрузить поход")
	var y:=112
	var records:=list.duplicate()
	if not writing:
		records.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.time>b.time)
	for line: Dictionary in records:
		var id: int=line.id
		if writing and id>=Archives.AUTO_FIRST: continue
		if writing and id==Archives.QUICK: continue
		var invalid: bool=not line.error.is_empty()
		var locked: bool=line.error==Archives.NEWER or (invalid and not writing)
		var item: Button=game.button(panel,"",22,y,746,70,choose_slot.bind(id),"","flat","",locked)
		item.name="Slot%d"%id
		game.icon(item,"save" if id<Archives.AUTO_FIRST else "load",16,21,28,game.GOLD if not invalid else game.MUTED)
		game.label(item,line.title,59,8,173,28,18,game.MILK,game.strong)
		if invalid:
			game.label(item,line.error,248,4,476,61,17,game.MUTED if line.error==Archives.EMPTY else game.RED)
		else:
			var date:=Time.get_datetime_dict_from_unix_time(floori(line.time/1000.)+Time.get_time_zone_from_system().bias*60)
			var stamp:="%02d.%02d.%04d   %02d:%02d"%[date.day,date.month,date.year,date.hour,date.minute]
			game.label(item,stamp,59,36,188,24,14,game.MUTED)
			var role:=March.Sovereignty.title(line.office)
			if line.office!=line.state: role+="   ·   "+March.Sovereignty.NATIONS[line.state].short
			item.tooltip_text=March.Sovereignty.rank_of(line.office)+"   ·   "+role+"\nАвторитет   "+str(line.authority)
			game.label(item,March.calendar(line.season),248,8,254,29,19,game.GOLD,game.bold)
			game.label(item,role,248,35,253,26,16,game.MILK,game.strong)
			game.label(item,"Казна %s   ·   Жители %s"%[game.num(line.gold),game.num(line.people)],499,35,227,26,15,game.TEXT,game.sans,RIGHT)
			if line.backup: game.label(item,"Резервная копия",506,8,220,29,15,game.RED,game.strong,RIGHT)
			elif id==recent: game.label(item,"Последняя запись",521,8,205,29,15,game.GREEN,game.strong,RIGHT)
		y+=79
	game.ornament(panel,25,height-56,740)
	var info:="Три автоматические записи сменяют друг друга в начале сезона." if not writing else "При перезаписи сохранится одна резервная копия."
	game.label(panel,error if error else info,25,height-49,739,39,16,game.RED if error else game.MUTED,game.strong,CENTER)
	if writing: game.button(panel,"Назад",578,height-112,188,41,back,"","flat")

func confirmation() -> void:
	var heading: String={"home":"В главное меню?","quit":"Выйти из игры?","save":"Заменить запись?","new":"Новый поход?","load":"Загрузить поход?"}[question]
	frame(568,300,"ВЕЛИКАЯ СТЕПЬ",heading)
	var action: String={"home":"В меню","quit":"Выйти","save":"Сохранить","new":"Начать","load":"Загрузить"}[question]
	var details: String="Прогресс после последней записи будет потерян."
	if front: details="Завершить игру и вернуться на рабочий стол."
	if question=="save": details="Предыдущая запись останется в резервной копии."
	if selected>=0:
		var line: Dictionary=list[selected]
		var info: String=line.title+("   ·   "+March.calendar(line.season)+"   ·   "+March.Sovereignty.title(line.office) if not line.error else "")
		game.label(panel,info,26,113,510,31,18,game.GOLD,game.strong)
	game.label(panel,error if error else details,26,152,517,46,17,game.RED if error else game.TEXT)
	game.button(panel,"Отмена",26,221,222,49,back,"","flat").grab_focus()
	game.button(panel,action,265,221,277,49,confirm,"","war" if question=="quit" else "active")
