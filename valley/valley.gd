extends "res://ui/kit.gd"

const Type=preload("res://valley/typefaces.gd")
const BADGE=preload("res://valley/art/seal.png")
const Surface=preload("res://valley/surface.gd")
const Villages=preload("res://valley/villages.gd")
const Orbit=preload("res://valley/orbit.gd")
var handbook:=preload("res://valley/handbook.gd").new()
var glossary:=preload("res://valley/glossary.gd").new()
var guide:=preload("res://valley/field_guide.gd").new()
var preferences:=preload("res://valley/preferences.gd").new()
var presentation:=preload("res://valley/presentation.gd").new()
var soundscape:=preload("res://valley/audio/soundscape.gd").new()
var flight:=preload("res://valley/flight.gd").new()
var air:=preload("res://valley/air.gd").new()
var traces:=preload("res://valley/tread.gd").new()
var scenery:=preload("res://valley/scenery.gd").new()
const Places=preload("res://valley/places.gd")
@onready var places: Places=$Settlements
var land_window:=preload("res://valley/land_window.gd").new()
var court_window:=preload("res://valley/court_window.gd").new()
var turn_show:=preload("res://valley/turn_show.gd").new()
var session:=preload("res://valley/session_menu.gd").new()
var march:=preload("res://valley/march.gd").new()
var columns:=preload("res://valley/columns.gd").new()
var orders:=preload("res://valley/orders.gd").new()
const ResourcesBar=preload("res://valley/resources.gd")
var resources: ResourcesBar
var banner:=preload("res://valley/banner.gd").new()
var map_tools:=preload("res://valley/cartography.gd").new()
var theme_layer:=0
var follow:=false
var field:=Surface.new()
@onready var view: Orbit=$View
var atlas:=0.0
var winter:=false
var frost:=0.0
var solar_cycle:=Vector3.INF
var quitting:=false
var layer:=0
var route_mode:=0

func set_typefaces() -> void:
	serif=Type.SERIF
	bold=Type.BOLD
	sans=Type.SANS
	strong=Type.STRONG

func _ready() -> void:
	if not field.load_fields():
		push_error("Cannot load terrain fields")
		get_tree().quit(1)
		return
	init_style(preload("res://valley/audio/commands.gd").new())
	RenderingServer.directional_shadow_atlas_set_size(4096,true)
	field.build($Landscape)
	scenery.build($Scenery,field,places.art)
	places.build(field,scenery)
	march.start(field.navigation,field.trail)
	field.land.set_shader_parameter("pastures",PackedVector4Array(march.Homes.Grazing.spots))
	add_child(columns)
	columns.setup(field,march,places.art)
	add_child(traces)
	traces.prepare(field)
	add_child(air)
	air.prepare(field)
	add_child(flight)
	flight.prepare(field,places.art.fabric)
	view.ground=field
	view.preset(1,true)
	get_viewport().msaa_3d=Viewport.MSAA_2X
	setup()
	add_child(soundscape)
	soundscape.prepare(self)
	print("Shu valley loaded V9.8 ",field.steps," intervals")
	if OS.get_cmdline_user_args().has("--benchmark"):
		soundscape.weather.active=true
		soundscape.score.active=true
		preload("res://valley/benchmark.gd").run(self)
	else: session.call_deferred("start")

func shortcut_hint(txt: String) -> String:
	return preferences.hint(tr(txt)) if txt else ""

func start_profile() -> void:
	# Scripted runs supply a separate campaign folder. Never let their
	# display probes change the player's personal settings.
	if session.saves.folder!="user://campaigns":
		preferences.folder=session.saves.folder
	preferences.restore(sounds.enabled if session.saves.folder=="user://campaigns" else true)
	# An old 2D mute is migrated only once. All subsequent volume changes
	# belong to the Mix bus and never rewrite the other game's switch.
	sounds.enabled=true
	preferences.use_keyboard()
	presentation.audio(preferences.data,true)
	if FileAccess.file_exists(preferences.path()) or FileAccess.file_exists(preferences.path()+".bak") or FileAccess.file_exists(preferences.path()+".tmp"):
		presentation.graphics(self,preferences.data)
		if not "--resolution" in OS.get_cmdline_args(): presentation.display(get_window(),preferences.data)
		layout()

func fullscreen() -> void:
	if DisplayServer.get_name()=="headless" or not presentation.base.is_empty(): return
	var mode:=presentation.toggle(get_window())
	if mode<0 or not session.enabled: return
	var trial:=preferences.data.duplicate(true)
	trial.mode=mode
	if not preferences.accept(trial):
		if session.visible:
			session.error=preferences.message
			session.layout()
		else: orders.tell(preferences.message,true)

func shutdown(source: String="window") -> void:
	if quitting: return
	quitting=true
	get_window().set_disable_input(true)
	await sounds.drain()
	print("Shutdown complete ",source)
	get_tree().quit()

func daylight() -> void:
	var current:=Vector3(scenery.summer,scenery.autumn,frost)
	if current==solar_cycle: return
	solar_cycle=current
	var sun: DirectionalLight3D=$Sun
	sun.rotation_degrees.x=-44.-5.*scenery.summer+6.*scenery.autumn+11.*frost
	var evening:=.74*scenery.autumn+.94*frost
	sun.light_color=Color(1.,.905,.741).lerp(Color(1.,.826,.684),evening)
	sun.light_energy=1.02+.162*evening-.063*scenery.summer
	var env: Environment=$World.environment
	env.ambient_light_color=Color(.78,.811,.895).lerp(Color(.771,.804,.978),frost)
	env.ambient_light_energy=.681+.127*frost

func _process(dt: float) -> void:
	presentation.mix(dt)
	guide.tick()
	var old_angle:=view.bearing
	field.land.set_shader_parameter("moving_camp",pastures_visible())
	var old_atlas:=atlas>.5
	if not banner.active and not land_window.visible and not court_window.visible and not turn_show.visible and not session.visible and not help.visible and not orders.open_book and not orders.warning and not diplomacy.visible and not march.encounter and not command_window.visible and not budget_window.visible:
		var dir:=Input.get_vector("valley_west","valley_east","valley_north","valley_south")
		if dir!=Vector2.ZERO: follow=false
		var caravan:=places.caravan
		if caravan.playing:
			caravan.advance(minf(.08,dt))
			if not caravan.playing: show_detail()
			if follow and map_text.selected==Places.CARAVAN:
				var p:=caravan.center()
				view.goal=Vector2(p.x,p.z)-Vector2(0,p.y/tan(deg_to_rad(view.tilt_goal))).rotated(-view.yaw_goal)
		view.keyboard(dir,Input.is_key_pressed(KEY_SHIFT),minf(dt,.08))
	view.step(dt)
	field.detail_for(view.size)
	scenery.detail_for(view.size,get_window().size.y/view.size)
	scenery.weather(dt,march.season)
	field.land.set_shader_parameter("autumn",scenery.autumn)
	field.land.set_shader_parameter("summer",scenery.summer)
	places.detail_for(get_window().size.y/view.size)
	places.lighting(view)
	columns.detail_for()
	scenery.sightlines(view,columns)
	places.art.guard(dt,march.realm,march.war,march)
	if is_instance_valid(region_label):
		var region:=Places.World.atlas_title(view.focus,view.size)
		if region_label.text!=region:
			region_label.text=region
			var width:=strong.get_string_size(region,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
			region_label.add_theme_font_size_override("font_size",13 if width>132 else 16)
	if old_angle!=view.bearing: compass.queue_redraw()
	var blend:=smoothstep(84.,120.,view.scale_height) if layer==0 else float(layer==2)
	atlas=move_toward(atlas,1. if diplomacy.visible else blend,dt*4.)
	frost=move_toward(frost,float(winter),dt*1.7)
	soundscape.advance(dt)
	flight.advance(dt,view,march.season,atlas)
	air.advance(dt,view,frost,atlas)
	traces.advance(dt,view.focus,view.size,frost,march.season)
	daylight()
	places.palette(atlas)
	places.life.tick(dt,places,march.realm,view,atlas,frost,march)
	columns.palette(atlas)
	places.art.weather(dt,march.season,frost,atlas,view.size)
	for mat: ShaderMaterial in [field.land,field.stream,scenery.shader,scenery.stone,places.art.fabric,places.art.cold,places.art.livestock]:
		mat.set_shader_parameter("atlas",atlas)
		mat.set_shader_parameter("frost",frost)
	field.land.set_shader_parameter("borders",1. if diplomacy.visible else (atlas if edges==0 else float(edges==1)))
	field.land.set_shader_parameter("commerce",0. if diplomacy.visible else (atlas if route_mode==0 else float(route_mode==1)))
	if old_atlas!=(atlas>.5): sync_camera()

const MapText=preload("res://valley/captions.gd")
var map_text:=MapText.new()
var budget_window:=preload("res://valley/budget_window.gd").new()
var command_window:=preload("res://valley/command_window.gd").new()
var battle_window:=preload("res://valley/battle_window.gd").new()
var diplomacy:=preload("res://valley/diplomacy.gd").new()
var hud:=Control.new()
var compass: Button
var buttons: Array[Button]=[]
var options: Array[Button]=[]
var detail: Panel
var help: Panel
var curtain: Panel
var mask: Panel
var question: Panel
var map_focus: Control
var month_button: Label
var season_icon: TextureRect
var region_label: Label
var hidden_ui:=false
var edges:=0

func setup() -> void:
	if DisplayServer.get_name()!="headless":
		get_window().title="Великая степь · 1465 · V9.8"
		get_window().min_size=Vector2i(960,560)
		if get_window().size.y+40 > DisplayServer.screen_get_usable_rect().size.y:
			get_window().mode=Window.MODE_MAXIMIZED
	$HUD.add_child(map_text)
	map_text.setup(self)
	map_text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	$HUD.add_child(orders)
	orders.setup(self,march,columns)
	$HUD.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.theme=skin
	hud.mouse_filter=Control.MOUSE_FILTER_IGNORE
	$HUD.add_child(diplomacy)
	diplomacy.setup(self,march)
	$HUD.add_child(budget_window)
	budget_window.setup(self,march)
	$HUD.add_child(land_window)
	land_window.setup(self,march)
	$HUD.add_child(command_window)
	command_window.setup(self,march)
	$HUD.add_child(court_window)
	court_window.setup(self,march)
	$HUD.add_child(turn_show)
	turn_show.setup(self,march)
	$HUD.add_child(battle_window)
	battle_window.setup(self,march)
	$HUD.add_child(session)
	session.setup(self,march)
	$HUD.add_child(glossary)
	glossary.setup(self)
	get_viewport().size_changed.connect(layout)
	layout()

func layout() -> void:
	Type.fit(get_viewport())
	var keep_help:=is_instance_valid(help) and help.visible
	for child in hud.get_children():
		hud.remove_child(child)
		child.queue_free()
	buttons.clear()
	options.clear()
	var rect:=get_viewport().get_visible_rect().size
	var w:=rect.x
	var h:=rect.y
	banner.setup(self,w,h)
	resources=ResourcesBar.new()
	resources.setup(self,march,hud,536,w-367,17)
	compass=button(hud,"",w-98,12,78,78,north,"","bare","Север вверх   ·   N")
	compass.draw.connect(map_text.compass.bind(compass))
	var plaque:=panel(hud,w-458,h-75,180,56,Color("0d2525f7"),LINE,6)
	plaque.name="Calendar"
	month_button=label(plaque,"",45,4,133,26,18,MILK,bold)
	season_icon=icon(plaque,"spring",10,13,29)
	region_label=label(plaque,"Долина Шу",43,28,133,23,16,GOLD,strong)
	map_tools.setup(self,w,h)
	detail=panel(hud,20,102,359,88,Color("0e2325f4"),LINE,5)
	orders.layout(w,h)
	guide.layout(self)
	hud.move_child(map_tools.shade,-1)
	hud.move_child(banner.sheet,-1)
	mask=panel(hud,0,0,w,h,Color("06151591"))
	mask.hide()
	question=panel(mask,0,0,532,223,DEEP,GOLD,6)
	show_detail()
	curtain=panel(hud,0,0,w,h,Color("0615157a"))
	curtain.visible=false
	help=panel(curtain,roundf((w-handbook.WIDTH)/2),roundf((h-handbook.HEIGHT)/2),handbook.WIDTH,handbook.HEIGHT,DEEP,GOLD,7)
	help.visible=false
	if keep_help: toggle_help(true)
	if diplomacy.visible: diplomacy.layout()
	if battle_window.panel: battle_window.draw_window()
	if command_window.visible: command_window.layout()
	if court_window.visible: court_window.layout()
	if budget_window.visible: budget_window.layout()
	if land_window.visible: land_window.layout()
	if session.visible: session.call_deferred("layout")
	sync()

func mark(control: Button, active: bool) -> void:
	if control.has_meta("lit") and control.get_meta("lit")==active: return
	control.set_meta("lit",active)
	control.add_theme_stylebox_override("normal",box(Color("24615a") if active else DEEP,GOLD if active else Color.TRANSPARENT,4))
	control.add_theme_color_override("font_color",MILK if active else MUTED)

func borders_visible() -> bool:
	return edges==1 or (edges==0 and atlas>.5)

func route_visible() -> bool:
	return route_mode==1 or (route_mode==0 and atlas>.5)

func sync() -> void:
	sync_camera()
	orders.refresh_text()

# No campaign rules change when a camera crosses the atlas fade.
func sync_camera() -> void:
	var level:=0 if view.zoom_goal<48 else (1 if view.zoom_goal<126 else (2 if view.zoom_goal<305 else 3))
	for i in 4: mark(buttons[i],level==i)
	mark(options[0],borders_visible())
	mark(options[1],route_visible())
	mark(options[2],map_text.show_names)
	map_tools.sync()

func overview_center() -> Vector2:
	if not detail.visible: return Vector2.ZERO
	var side:=detail.get_rect().end.x
	var height:=get_viewport().get_visible_rect().size.y
	return Vector2(-.5*side*view.zoom_goal/height,0.).rotated(-view.yaw_goal)

func go(level: int) -> void:
	view.preset(level)
	if level==3: view.goal=overview_center()
	elif march.selected>=0: view.goal=march.forces[march.selected].p
	elif map_text.selected>=0:
		var at:=map_text.world(map_text.selected)
		view.goal=Vector2(at.x,at.z)-Vector2(0.,at.y/tan(deg_to_rad(view.tilt_goal))).rotated(-view.yaw_goal)
	elif level==0: view.goal=Vector2.ZERO
	elif level==1: view.goal=Vector2(0,-15)
	else: view.goal=Vector2.ZERO
	sync_camera()

func pastures_visible() -> bool:
	return not session.visible and not diplomacy.visible and (theme_layer==map_tools.FIELDS or (theme_layer==0 and ((march.selected==0 and not march.dispatching()) or march.Homes.Grazing.index(map_text.selected)>=0)))

func window_focus(sheet: Control,opened: bool) -> void:
	# Help, the chronicle and confirmation dialogs are children of the
	# campaign HUD. Keep keyboard navigation inside the visible sheet.
	if opened:
		if hud.focus_behavior_recursive!=Control.FOCUS_BEHAVIOR_DISABLED:
			map_focus=get_viewport().gui_get_focus_owner()
		hud.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_DISABLED
		sheet.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_ENABLED
	else:
		sheet.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_INHERITED
		hud.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_INHERITED
		if is_instance_valid(map_focus) and map_focus.is_visible_in_tree() and not map_focus.is_queued_for_deletion() and map_focus.get_focus_mode_with_override()!=Control.FOCUS_NONE:
			map_focus.grab_focus()
		map_focus=null

func show_question() -> void:
	detail.hide()
	view.drag=0
	view.velocity=Vector2.ZERO
	mask.show()
	window_focus(mask,true)
	for old in question.get_children():
		question.remove_child(old)
		old.queue_free()
	orders.action_prompt(question)
	question.position=((mask.size-question.size)*.5).round()

func show_detail() -> void:
	places.update_camp(march.realm,field,scenery)
	field.land.set_shader_parameter("control_state",2 if march.realm.owned else (1 if march.realm.occupied else 0))
	field.land.set_shader_parameter("moving_camp",pastures_visible())
	for old in detail.get_children(): old.queue_free()
	if mask.visible and not orders.warning:
		mask.hide()
		window_focus(mask,false)
	if march.encounter:
		detail.hide()
		return
	if orders.warning:
		show_question()
		return
	if march.realm.defeated:
		detail.visible=true
		detail.size.y=195
		label(detail,"Поход окончен",16,9,330,37,22,GOLD,bold)
		label(detail,march.politics.loss_reason(),16,48,330,31,16).name="LossReason"
		button(detail,"Итоги",15,89,127,44,orders.chronicle.result.bind(0),"book","flat")
		button(detail,"Загрузить",150,89,194,44,session.open.bind(session.READ),"load","gold")
		button(detail,"Начать заново",15,141,329,40,orders.confirm.bind("reset"),"","flat")
		return
	if march.selected==0:
		orders.center_card.display(detail,9)
		return
	if march.selected>0:
		orders.army_controls(detail)
		return
	detail.visible=map_text.selected>=0
	if not detail.visible: return
	var id:=map_text.selected
	if id==9 and march.realm.lost_camp:
		map_text.selected=-1
		detail.hide()
		return
	if id in [6,9,10] or id in march.realm.lands.seats:
		march.station=id
		orders.center_card.display(detail,id)
		return
	detail.size.y=88
	if march.Homes.Grazing.index(id)>=0:
		map_text.pasture_detail(detail,id)
	elif id>=Places.FIRST:
		var data: Dictionary=field.sites[id-Places.FIRST]
		detail.size.y=320 if id==Places.CARAVAN else 173
		label(detail,data.title,18,10,278,30,23,MILK,bold)
		label(detail,data.kind.to_upper(),18,44,322,21,14,GOLD,strong)
		ornament(detail,16,74,326)
		if id in Villages.owners:
			village_card(id)
		else:
			for i in 3:
				var line: String=data.info[i]
				if id==Places.CARAVAN and i==2: line="Проводка от моста до ворот   ·   +5"
				label(detail,line,18,83+26*i,327,25,16,TEXT,sans)
			if id in Places.World.info:
				var seat: int=Places.World.info[id].seat
				detail.size.y=220
				button(detail,"Округ   ·   "+Places.World.info[seat].title,16,167,326,40,select.bind(seat),"city","active")
		if id==Places.CARAVAN:
			var c:=places.caravan
			var action: String="Приостановить" if c.playing else ("Показать заново" if c.distance>=c.finish else "Показать путь")
			var f:=march.freight.quote(march)
			var state: String="Путь открыт   ·   Ханству +%d"%f.player if f.open else f.reason
			label(detail,state,18,166,326,27,17,GREEN if f.open else RED,strong)
			var text: String="Охрана   ·   №%d"%f.guard if f.present else "ПКМ по каравану выбранным войском"
			label(detail,text,18,193,326,25,15,MUTED)
			button(detail,"Сводка по рейсу   ·   F3",16,226,326,38,road_report,"gold","active")
			button(detail,action,16,271,326,38,preview,"trade","flat","Предпросмотр без смены сезона · Пробел")

	else:
		var info: Array=MapText.Sites[id]
		label(detail,info[0],16,8,280,30,20,GOLD,bold)
		label(detail,info[4],16,39,332,33,15,TEXT,sans)
	button(detail,"",307,6,40,34,select.bind(-1),"close","bare")

func village_card(id: int) -> void:
	var seat:=Villages.owners[id]
	var r:=march.realm
	var farm:=id==seat+Villages.GRAIN
	var town:=march.Occupation.title(seat)
	var name_text: String="Округ   ·   "+town
	if r.controls(seat): name_text=march.Sovereignty.title(march.politics.state)+"   ·   "+town
	var closed:=Villages.closed(r,id,march)
	var product:=("Зерно до %d ед.   ·   приплод 2 %%"%Villages.harvest(r,seat)) if farm else ("Мастерские   ·   +%d золота"%Villages.industry(seat))
	var state:="Поставки идут каждый сезон"
	var ink:=GREEN
	if Villages.occupied(r,seat):
		state="Оккупация   ·   поставок нет"
		ink=RED
	elif closed:
		state="Враг у въезда   ·   поставок нет" if r.controls(seat) else "Ваше войско перекрыло въезд"
		ink=RED if r.controls(seat) else GOLD
	elif r.deserted(seat) and not farm:
		state="Мастерские ждут жителей"
		ink=MUTED
	elif Villages.at_war(march,seat):
		state="Займите въезд до конца сезона"
		ink=GOLD
	detail.size.y=252
	label(detail,name_text,18,83,327,25,16,TEXT)
	label(detail,product,18,109,327,25,16,MUTED)
	label(detail,state,18,140,327,27,17,ink,strong)
	var hint:="ПКМ по деревне   ·   подвести войско"
	if closed: hint="Для поставок нужен свободный въезд" if r.controls(seat) else "Отход или мир откроет въезд"
	label(detail,hint,18,167,327,24,15,MUTED)
	button(detail,"К городу   ·   "+town,16,198,326,40,select.bind(seat),"city","active")

func road_report() -> void:
	budget_window.open()
	if budget_window.visible: budget_window.select_tab(false,false,true)

func preview() -> void:
	if orders.delivering: return
	places.caravan.toggle()
	follow=places.caravan.playing
	if follow:
		route_mode=1
		go(0)
	show_detail()

func select(id: int) -> void:
	if id==9 and march.realm.packed:
		orders.choose(0,true)
		return
	follow=id==Places.CARAVAN
	map_text.selected=id
	orders.deselect()
	if id>=0:
		sounds.play("tap")
		go(0)

func home_view() -> void:
	follow=false
	view.home()
	var center:=march.realm.support()
	if center>=0 and (center!=march.Homes.CAMP or march.realm.camp!=march.Homes.START):
		view.goal=march.realm.camp if center==march.Homes.CAMP else march.realm.place(center)
	sync()

func north() -> void:
	view.lock_zoom=false
	view.yaw_goal=0.

func zoom_view(k: float) -> void:
	follow=false
	view.zoom(k,get_viewport().get_visible_rect().size*.5)
	sync_camera()

func option(i: int) -> void:
	match i:
		0: edges=2 if borders_visible() else 1
		1:
			route_mode=2 if route_visible() else 1
			orders.contract=-1
		2: map_text.show_names=not map_text.show_names
	sync_camera()

func cycle_layer() -> void:
	layer=(layer+1)%3
	sync_camera()

func toggle_season() -> void:
	if not orders.end_turn.disabled: orders.end_turn.grab_focus()

func foreign_affairs(actor: int=-1,category: int=-1,letters:=false) -> void:
	if march.politics.active:
		diplomacy.open_actor(actor,category,letters)
	else: diplomacy.open()

func grazing_terms(field: int) -> void:
	var owner_id: int=march.Homes.Grazing.owners[field]
	if owner_id<0: return
	if not march.politics.active:
		if owner_id==march.Homes.CITY: foreign_affairs(owner_id)
		else: land_window.open(owner_id)
		return
	foreign_affairs(owner_id)
	if not diplomacy.visible or not diplomacy.gathering: return
	if march.realm.controls(owner_id) or (march.politics.local and not march.politics.tribe(march.politics.office)): return
	if not march.Clauses.availability(march,"pasture",owner_id,march.politics.office):
		diplomacy.gathering.start(march.Negotiations.grazing(march,field))

func toggle_help(keep_page:=false) -> void:
	view.drag=0
	orders.cancel_aim()
	help.visible=not help.visible
	curtain.visible=help.visible
	window_focus(curtain,help.visible)
	if help.visible: handbook.open(self,keep_page)

func guide_start() -> void:
	toggle_help()
	guide.start()

func menu() -> void:
	session.open()

func _unhandled_input(event: InputEvent) -> void:
	if glossary.reading: return
	if turn_show.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			var code: Key=preferences.command(event)
			if code in [KEY_SPACE,KEY_ESCAPE]: turn_show.skip()
		return
	if session.visible:
		if event is InputEventKey and event.pressed and not event.echo:
			var action:=preferences.command(event)
			if action==KEY_F11 and session.mode!=session.SETTINGS: fullscreen()
			else: session.shortcut(action)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key=preferences.command(event)
		if banner.active:
			if key in [KEY_ESCAPE,KEY_F4]: banner.close()
			return
		if key==KEY_ESCAPE and map_tools.roster:
			map_tools.details()
			return
		if map_tools.opened:
			if key==KEY_ESCAPE:
				map_tools.toggle()
				return
			if key not in [KEY_1,KEY_2,KEY_3,KEY_4,KEY_G,KEY_L,KEY_P,KEY_M,KEY_HOME]: return
		if orders.aiming and key not in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SHIFT]:
			orders.cancel_aim()
			if key==KEY_ESCAPE: return
		if key==KEY_F11:
			fullscreen()
			return
		if land_window.visible:
			if key==KEY_ESCAPE: land_window.back()
			elif key==KEY_F6: land_window.close()
			elif key in [KEY_PAGEUP,KEY_PAGEDOWN]: land_window.move(1 if key==KEY_PAGEDOWN else -1)
			return
		if court_window.visible:
			if key in [KEY_ESCAPE,KEY_F4]: court_window.close()
			return
		if budget_window.visible:
			if key==KEY_ESCAPE and budget_window.books.active: budget_window.select_tab(budget_window.previous)
			elif key==KEY_F7 and not budget_window.contracts: budget_window.open_markets()
			elif key==KEY_F7 and budget_window.contracts: budget_window.close()
			elif key==KEY_F3 and budget_window.contracts: budget_window.select_tab(false)
			elif key==KEY_V and not budget_window.ranges: budget_window.plan_ranges()
			elif key in [KEY_ESCAPE,KEY_F3,KEY_V]: budget_window.close()
			return
		if command_window.visible:
			if key==KEY_ESCAPE: command_window.close()
			return
		if march.encounter:
			battle_window.shortcut(key)
			return
		if diplomacy.visible:
			if key==KEY_ESCAPE: diplomacy.back()
			elif key==KEY_F2: diplomacy.close()
			elif key==KEY_F6: land_window.open()
			return
		if orders.warning:
			if key==KEY_ESCAPE: orders.updated()
			return
		if hidden_ui and key in [KEY_Q,KEY_T,KEY_SPACE]: return
		if help.visible and key in [KEY_PAGEUP,KEY_PAGEDOWN]:
			handbook.turn(1 if key==KEY_PAGEDOWN else -1)
			return
		if not hidden_ui and not orders.open_book and not help.visible:
			if key==KEY_J:
				orders.book(2)
				return
			if key==KEY_F8:
				orders.book(1)
				return
			if key==KEY_F7:
				budget_window.open_markets()
				return
			if key==KEY_V:
				budget_window.plan_ranges()
				return
			if key==KEY_F6:
				land_window.open()
				return
			if key==KEY_F4:
				court_window.open()
				return
			if key==KEY_F5:
				session.quick_save()
				return
			if key==KEY_F9:
				session.quick_load()
				return
		if key==KEY_F3 and not hidden_ui:
			budget_window.open()
			return
		if key==KEY_F2 and not hidden_ui:
			diplomacy.open()
			return
		if key==KEY_H or (key==KEY_ESCAPE and hidden_ui):
			if help.visible: toggle_help()
			if orders.open_book: orders.book()
			hidden_ui=not hidden_ui
			$HUD.visible=not hidden_ui
			return
		if orders.open_book:
			if key in [KEY_ESCAPE,KEY_B]: orders.book()
			elif key==KEY_J:
				if orders.chronicle.page==2: orders.book()
				else: orders.chronicle.show(2)
			elif key==KEY_F8:
				if orders.chronicle.page==1: orders.book()
				else: orders.chronicle.show(1)
			return
		if key==KEY_ESCAPE:
			if help.visible: toggle_help()
			elif map_text.selected<0 and march.selected<0: menu()
			else: select(-1)
			return
		if key==KEY_F1 and not hidden_ui: toggle_help()
		if help.visible: return
		match key:
			KEY_1,KEY_2,KEY_3,KEY_4: go(key-KEY_1)
			KEY_HOME: home_view()
			KEY_SPACE:
				if map_text.selected==Places.CARAVAN: preview()
			KEY_N: north()
			KEY_T: toggle_season()
			KEY_Q: orders.cycle()
			KEY_B:
				if not hidden_ui: orders.book()
			KEY_M: cycle_layer()
			KEY_G: option(0)
			KEY_P: option(1)
			KEY_L: option(2)
	if banner.active or map_tools.opened or land_window.visible or court_window.visible or march.encounter or command_window.visible or budget_window.visible: return
	if diplomacy.visible:
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			diplomacy.pick(event.position)
		return
	if help.visible or orders.open_book or orders.warning: return
	if event is InputEventMouseButton and event.pressed:
		if event.is_action("valley_order"):
			orders.begin_aim(event.position)
			return
		match event.button_index:
			MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE:
				if view.drag: return
				if event.button_index==MOUSE_BUTTON_LEFT: view.velocity=Vector2.ZERO
				view.drag=event.button_index
				view.pressed=event.position
				view.last=event.position
				view.travelled=false
				view.lock_zoom=false
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				follow=false
				var inward: bool=event.button_index==MOUSE_BUTTON_WHEEL_UP
				if preferences.data.invert_zoom: inward=not inward
				var factor:=pow(.82,preferences.data.zoom/100.)
				view.zoom(factor if inward else 1./factor,event.position)
				sync_camera()

func _input(event: InputEvent) -> void:
	if glossary.consume(event):
		get_viewport().set_input_as_handled()
		return
	if glossary.reading: return
	if diplomacy.visible and get_viewport().gui_get_focus_owner() is LineEdit and event is InputEventKey:
		if event.keycode==KEY_ESCAPE and event.pressed:
			get_viewport().gui_release_focus()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.double_click and orders.end_turn.is_visible_in_tree() and orders.end_turn.get_global_rect().has_point(event.position):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.echo and event.keycode in [KEY_ENTER,KEY_KP_ENTER] and orders.end_turn.has_focus():
		get_viewport().set_input_as_handled()
		return
	# Space is a bindable campaign command and also part of Godot's ui_accept.
	# Route it once before a focused button can submit an order or a purchase.
	# Enter remains available for keyboard navigation, as does Space in menus.
	if event is InputEventKey and not session.visible and (event.physical_keycode==KEY_SPACE or (event.physical_keycode==KEY_NONE and event.keycode==KEY_SPACE)):
		get_viewport().set_input_as_handled()
		_unhandled_input(event)
		return
	if session.visible and session.mode==session.SETTINGS and session.options.capture and not session.options.conflict and event is InputEventKey:
		session.options.receive(event)
		get_viewport().set_input_as_handled()
		return
	if land_window.visible or court_window.visible or turn_show.visible or session.visible: return
	if diplomacy.visible or march.encounter or command_window.visible or budget_window.visible: return
	if orders.aiming:
		if event is InputEventMouseMotion:
			orders.pointer=event.position
			orders.preview_at(event.position)
		elif event is InputEventMouseButton:
			if event.is_action_released("valley_order"):
				orders.release_aim(event.position)
				get_viewport().set_input_as_handled()
				return
			if event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_MIDDLE]:
				orders.cancel_aim()
				get_viewport().set_input_as_handled()
				return
	# Finish a captured drag even when the pointer moves over a HUD control.
	if view.drag==0: return
	if event is InputEventMouseMotion:
		if not view.travelled and event.position.distance_to(view.pressed)<4.: return
		view.travelled=true
		var diff: Vector2=event.position-view.last
		view.last=event.position
		if view.drag==MOUSE_BUTTON_LEFT:
			follow=false
			view.slide(-diff)
		else:
			var speed: float=preferences.data.turn/100.
			view.yaw_goal-=diff.x*.006*speed
			view.tilt_goal=clampf(view.tilt_goal+diff.y*.21*speed*(-1. if preferences.data.invert_tilt else 1.),34.,78.)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and not event.pressed and view.drag==event.button_index:
		view.drag=0
		if not view.travelled and event.button_index==MOUSE_BUTTON_LEFT and not hidden_ui:
			orders.click(event.position)
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_IN and presentation: presentation.focus(true)
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(view):
		presentation.focus(false)
		orders.cancel_aim()
		view.drag=0
		view.velocity=Vector2.ZERO
