extends SceneTree
## Open the real menu twice, in an isolated directory. All changes are
## driven by keyboard and mouse events, including the timed rollback.
var game: Node
var menu: Control
var window: RefCounted
var prefs: RefCounted
var directory: String
var profile: String
var size: Vector2i
var suffix: String
var checks:=0
var failed:=false
var letter_check: RefCounted
var record_trial:=false
var trial_events: Array[Dictionary]=[]

func _initialize() -> void:
	ProjectSettings.set_setting("gui/timers/tooltip_delay_sec",600.)
	call_deferred("capture")

func verify(ok: bool,why: String) -> bool:
	checks+=1
	if not ok and not failed:
		push_error(why)
		failed=true
		quit(1)
	return ok

func capture() -> void:
	directory=OS.get_environment("GREAT_STEPPE_QA_DIR")
	profile=OS.get_environment("GREAT_STEPPE_QA_PROFILE")
	if not verify(directory!="" and profile!="" and profile!=directory,"Isolated options profile required"): return
	var args:=OS.get_cmdline_user_args()
	size=Vector2i(1280,720) if "--720" in args else Vector2i(2560,1080) if "--wide" in args else Vector2i(3840,2160) if "--4k" in args else Vector2i(1920,1080)
	suffix="-720" if "--720" in args else "-wide" if "--wide" in args else "-4k" if "--4k" in args else ""
	game=load("res://valley/valley.tscn").instantiate()
	menu=game.session
	menu.saves.folder=profile
	window=menu.options
	prefs=game.preferences
	AudioServer.set_bus_volume_db(0,-48.)
	root.add_child(game)
	current_scene=game
	await process_frame
	await process_frame
	root.mode=Window.MODE_WINDOWED
	root.size=size
	await process_frame
	await process_frame
	if not verify(menu.front and menu.visible and prefs.folder==profile,"Startup did not use the isolated folder"): return
	if "--margins" in args: await margins()
	elif "--skip" in args: await fast_duels()
	elif "--defeattrial" in args: await last_family()
	elif "--wintertrial" in args: await winter_trial()
	elif "--recovery" in args: await recovery()
	elif "--treasury" in args: await books()
	elif "--councils" in args: await city_governance()
	elif "--relief" in args: await relief()
	elif "--language" in args: await language()
	elif "--keys" in args: await shortcuts_in_play()
	elif "--paintings" in args: await paintings()
	elif "--people" in args: await people()
	elif "--signs" in args: await signs()
	elif "--guide" in args: await lesson()
	elif "--welcome" in args: await portrait()
	elif "--return-options" in args: await returning()
	else: await setup()
	await game.sounds.drain()
	print("Options ",checks," checks, process ",OS.get_process_id())
	print("Options captures complete, failed ",failed)
	quit(1 if failed else 0)

func shot(tag: String) -> void:
	await create_timer(.38).timeout
	await RenderingServer.frame_post_draw
	if letter_check==null:
		var file_name: String=OS.get_environment("GREAT_STEPPE_QA_TYPE")
		letter_check=load(file_name if file_name else "res://tests/typography.gd").new()
	letter_check.inspect(game,tag)
	var frame:=root.get_texture().get_image()
	var file:=directory.path_join("v970-"+tag+suffix+".png")
	verify(frame.get_size()==size and frame.save_png(file)==OK,"Missing or incorrect "+tag)
	print(tag," ",frame.get_size()," labels ",menu.mode," time ",Time.get_ticks_msec())

func key(code: Key) -> void:
	if record_trial: trial_events.append({"key":OS.get_keycode_string(code)})
	for down in [true,false]:
		var item:=InputEventKey.new()
		item.physical_keycode=code
		item.keycode=code
		item.pressed=down
		root.push_input(item,true)

func click(point: Vector2,which: MouseButton=MOUSE_BUTTON_LEFT) -> void:
	if record_trial:
		var pos:=Vector2i((point*Vector2(size)/root.get_visible_rect().size).round())
		trial_events.append({"x":pos.x,"y":pos.y,"button":which})
	for down in [true,false]:
		var event:=InputEventMouseButton.new()
		event.position=point
		event.button_index=which
		event.pressed=down
		root.push_input(event,true)

func btn(tag: String) -> void:
	var host: Control=menu.panel if is_instance_valid(menu.panel) else menu
	for item: Node in host.get_children():
		if item is Button and (item.text==tag or item.name==tag):
			if verify(item.is_visible_in_tree() and not item.disabled,"Disabled "+tag):
				click(item.get_global_rect().get_center())
			return
	verify(false,"Missing button "+tag)

func start_khan() -> void:
	var paused: bool=not menu.front
	btn("Новый поход")
	if paused: btn("Начать")
	choose_khan()

func choose_khan() -> void:
	for id in ["ConfirmRealm","ConfirmOffice"]:
		var confirm: Button=menu.find_child(id,true,false)
		if not verify(confirm!=null and confirm.is_visible_in_tree() and not confirm.disabled,"Choose ruling office · "+id): return
		click(confirm.get_global_rect().get_center())
	verify(not menu.visible and game.march.politics.office==100,"Campaign starts as the Kazakh khan")

func advance_season(code: Key=KEY_T) -> void:
	key(code)
	if game.orders.end_turn.has_focus(): key(KEY_ENTER)

func slider(name: String,value: float) -> void:
	var item: HSlider=menu.panel.get_node(name)
	var rect:=item.get_global_rect()
	var grab:=item.get_theme_icon("grabber").get_width()
	click(Vector2(rect.position.x+grab*.5+(rect.size.x-grab)*value,rect.get_center().y))

func setup() -> void:
	if not verify(prefs.data==prefs.defaults() and menu.recent==-1,"First run defaults"): return
	await shot("initial")
	btn("Настройки")
	await shot("video")
	if not verify(menu.mode==menu.SETTINGS and window.draft==prefs.data,"Settings draft"): return
	btn("Звук")
	slider("Music",.3)
	slider("SFX",.5)
	slider("UI",0.)
	await shot("sound")
	print("Preview ",window.draft," music ",AudioServer.get_bus_volume_db(5))
	verify(window.draft.Music==30 and window.draft.SFX==50 and window.draft.UI==0,"Volume slider travel")
	verify(prefs.data.Music==100 and AudioServer.is_bus_mute(2) and absf(AudioServer.get_bus_volume_db(5)+20.915)<.1,"Live output")
	key(KEY_ESCAPE)
	await create_timer(.2).timeout
	verify(menu.mode==menu.HOME and not AudioServer.is_bus_mute(2) and absf(AudioServer.get_bus_volume_db(5))<.01,"Discard preview")
	verify(not FileAccess.file_exists(prefs.path()),"Cancel writes nothing")
	btn("Настройки")
	btn("resolutionNext")
	btn("Apply")
	await create_timer(.38).timeout
	if not verify(window.waiting>0 and not game.presentation.base.is_empty(),"Trial required"): return
	print("Trial ",root.size," window ",root.mode)
	if size==Vector2i(1280,720) and root.size==size: await shot("timer")
	key(KEY_F5)
	verify(window.waiting>0 and not FileAccess.file_exists(prefs.path()),"No save in trial")
	btn("Вернуть")
	await create_timer(.45).timeout
	if not verify(root.size==size and window.waiting==0 and window.draft.resolution==0,"Return to previous size"): return
	if size==Vector2i(1920,1080): await monitor()
	btn("antialias0")
	btn("shadows1")
	btn("fpsNext")
	btn("vsync0")
	btn("Звук")
	slider("Music",.46)
	slider("Ambience",.71)
	slider("UI",.84)
	btn("background0")
	btn("Камера и ход")
	slider("pan",.625)
	btn("invert_zoom1")
	btn("invert_tilt1")
	btn("calm1")
	btn("fast_turns1")
	await shot("camera")
	btn("Клавиши")
	await shot("keys")
	btn("Key_left")
	await shot("listen")
	key(KEY_T)
	await shot("conflict")
	if not verify(window.conflict=="season" and window.draft.bindings.left==KEY_A,"No automatic conflict"): return
	btn("Поменять местами")
	btn("Key_near")
	key(KEY_2)
	key(KEY_ESCAPE)
	verify(window.draft.bindings.near==KEY_1 and window.capture.is_empty(),"Cancel conflict")
	btn("Key_near")
	key(KEY_CTRL)
	verify(window.capture=="near" and not window.message.is_empty(),"Keep waiting after Ctrl")
	key(KEY_X)
	btn("Клавиши   1 / 2")
	btn("Key_income")
	key(KEY_Z)
	await shot("keybook")
	btn("Apply")
	await create_timer(.3).timeout
	expect_saved()
	verify(menu.mode==menu.HOME and FileAccess.file_exists(prefs.path()),"Store from title")
	print("Saved options ",prefs.data)

func expect_saved() -> void:
	var v: Dictionary=prefs.data
	if not verify(v.pan==140 and v.calm and v.invert_tilt and v.invert_zoom and v.fast_turns,"Camera profile"): return
	verify(v.Music==46 and v.Ambience==71 and v.UI==84 and not v.background,"Mixer profile")
	verify(v.bindings.left==KEY_T and v.bindings.season==KEY_A and v.bindings.near==KEY_X and v.bindings.income==KEY_Z,"Physical controls")
	verify(v.antialias==0 and v.shadows==1 and not v.vsync and v.fps==1,"Display profile")
	verify(root.msaa_3d==Viewport.MSAA_DISABLED and Engine.max_fps==30 and game.presentation.last_shadows==1,"Rendering changes")
	verify(is_equal_approx(game.view.speed,1.4) and game.view.calm,"Camera changes")
	verify(InputMap.action_get_events("valley_west")[0].physical_keycode==KEY_T,"Active camera")
	verify(absf(AudioServer.get_bus_volume_db(5)+13.49)<.1 and absf(AudioServer.get_bus_volume_db(4)+5.95)<.1,"Bus gain")

func returning() -> void:
	expect_saved()
	start_khan()
	await shot("custom")
	key(KEY_T)
	if not verify(game.march.season==0 and not game.turn_show.visible,"Old binding inactive"): return
	key(KEY_F3)
	verify(not game.budget_window.visible and game.resources.cells[0].tooltip_text.contains("Z"),"Old economy key removed")
	key(KEY_Z)
	verify(game.budget_window.visible,"New economy shortcut")
	key(KEY_ESCAPE)
	verify(game.buttons[0].text=="Вблизи" and game.buttons[0].tooltip_text.contains("X"),"Current shortcut in HUD")
	key(KEY_F1)
	await shot("custom-help")
	var correct:=0
	for control: Node in game.help.get_children():
		if control is Label and (control.text.contains("X  /  2") or control.text.contains("W T S D")): correct+=1
	verify(correct==2,"Physical movement and zoom hints "+str(correct))
	key(KEY_ESCAPE)
	key(KEY_X)
	verify(game.view.zoom_goal==25.,"New near shortcut")
	await process_frame
	click(root.get_visible_rect().size*.5,MOUSE_BUTTON_WHEEL_UP)
	verify(game.view.zoom_goal>25.,"Zoom inversion")
	advance_season(KEY_A)
	await create_timer(.5).timeout
	if not verify(game.march.season==1 and not game.turn_show.visible and FileAccess.file_exists(menu.saves.path(5)),"New season shortcut in fast mode"): return
	key(KEY_ESCAPE)
	await shot("pause-options")
	if not verify(menu.visible and not menu.front,"Return via pause"): return
	btn("Настройки")
	btn("Клавиши")
	btn("По умолчанию")
	btn("Камера и ход")
	btn("По умолчанию")
	btn("Изображение")
	btn("По умолчанию")
	btn("Apply")
	await create_timer(.32).timeout
	verify(not prefs.data.calm and prefs.data.bindings.season==KEY_T and prefs.data.Music==46,"Reset tabs without changing mixer")
	verify(game.march.season==1,"Menu does not advance time")
	btn("Вернуться к карте")
	key(KEY_F3)
	verify(game.budget_window.visible,"Original keys active")
	key(KEY_ESCAPE)
	advance_season()
	verify(game.turn_show.visible,"Showing other factions again")
	key(KEY_SPACE)
	verify(game.march.season==2,"Keep playing after restart")
	print("Reloaded and resumed at ",game.march.date())

func monitor() -> void:
	btn("mode1")
	var then:=Time.get_ticks_msec()
	btn("Apply")
	await create_timer(.45).timeout
	print("Maximized trial ",root.size," at ",root.position)
	if not verify(root.mode==Window.MODE_MAXIMIZED and window.waiting>0,"Real maximize"): return
	await create_timer(15.2).timeout
	print("Timer ",Time.get_ticks_msec()-then," ms, restored ",root.size," at ",root.position)
	verify(not window.waiting and root.mode==Window.MODE_WINDOWED and root.size==size,"Automatic display rollback")
	verify(not FileAccess.file_exists(prefs.path()),"Reject on timeout without persistence")
	btn("mode2")
	btn("Apply")
	await create_timer(.55).timeout
	print("Fullscreen trial ",root.size," at ",root.position)
	if not verify(root.mode==Window.MODE_FULLSCREEN and window.waiting>0,"Fullscreen preview"): return
	btn("Оставить")
	await create_timer(.42).timeout
	if not verify(menu.mode==menu.HOME and prefs.read_profile(prefs.path()).profile.mode==2,"Keep confirmed mode"): return
	key(KEY_F11)
	await create_timer(.54).timeout
	verify(root.mode==Window.MODE_WINDOWED and prefs.read_profile(prefs.path()).profile.mode==0,"Window hotkey persists")
	btn("Настройки")

func portrait() -> void:
	var png="res://valley/art/opening.png"
	verify(ProjectSettings.get_setting_with_override("application/boot_splash/image")==png,"Boot setting")
	verify(ProjectSettings.get_setting_with_override("application/boot_splash/show_image"),"Show opening")
	verify(ProjectSettings.get_setting_with_override("application/config/icon")=="res://valley/art/seal.png","Icon setting")
	var img:=Image.new()
	if not verify(img.load_png_from_buffer(FileAccess.get_file_as_bytes(png))==OK and img.get_size()==Vector2i(1920,1080),"Engine must be able to decode raw bootstrap PNG"): return
	var tone: Color=ProjectSettings.get_setting_with_override("application/boot_splash/bg_color")
	for point in [Vector2i(0,0),Vector2i(1919,0),Vector2i(0,1079),Vector2i(1919,1079)]:
		var v:=img.get_pixelv(point)
		verify(absf(v.r-tone.r)<.005 and absf(v.g-tone.g)<.005 and absf(v.b-tone.b)<.005,"Matte corner")
	verify(game.BADGE.get_width()==576 and game.BADGE.get_image().has_mipmaps(),"Emblem import")
	verify(menu.dim.LETTERS.get_width()==2240 and menu.dim.LETTERS.get_image().has_mipmaps(),"Relief import")
	verify(menu.mode==menu.HOME and menu.recent==-1,"No previous save in a new profile")
	verify(root.gui_get_focus_owner().text=="Новый поход","Default action")
	await shot("opening")
	key(KEY_UP)
	await process_frame
	if not verify(root.gui_get_focus_owner().text=="Выйти из игры","Keyboard wraps at the top"): return
	key(KEY_ENTER)
	await process_frame
	verify(menu.mode==menu.CONFIRM and root.gui_get_focus_owner().text=="Отмена","Protect exit with a neutral button")
	key(KEY_ESCAPE)
	await process_frame
	key(KEY_DOWN)
	key(KEY_DOWN)
	await process_frame
	verify(root.gui_get_focus_owner().text=="Настройки","Keyboard order")
	btn("Об игре")
	var score: Node=game.soundscape.score
	verify(menu.mode==menu.CREDITS and menu.album.buttons.size()==7,"All tracks have a row")
	btn("spice")
	await create_timer(1.37).timeout
	if not verify(score.current==&"spice" and score.player.playing and score.player.bus==&"Music","Play selected song"): return
	await shot("authors")
	btn("watch")
	btn("grassland")
	btn("willows")
	await create_timer(1.41).timeout
	verify(score.current==&"willows" and score.played==3,"Play only the latest request")
	btn("Назад")
	await process_frame
	start_khan()
	await process_frame
	if not verify(not menu.visible and game.hud.visible,"Start a new campaign"): return
	var m: RefCounted=game.march
	for i in 3:
		advance_season()
		key(KEY_SPACE)
		verify(m.season==i+1,"Next season from spring")
		await process_frame
	await create_timer(.68).timeout
	key(KEY_M)
	key(KEY_M)
	key(KEY_P)
	key(KEY_G)
	key(KEY_L)
	key(KEY_F5)
	if not verify(m.season==3 and game.winter and game.layer==2 and menu.saves.find(0).has("state"),"Winter quick save"): return
	var expected: Dictionary=menu.Archives.State.capture(m,menu.view_state())
	var check:=FileAccess.get_sha256(menu.saves.path(0))
	var old: Vector2=game.view.goal
	key(KEY_ESCAPE)
	await shot("pause")
	btn("В главное меню")
	await shot("leave")
	btn("Отмена")
	verify(not menu.front and menu.mode==menu.HOME and game.view.goal==old and game.winter,"Cancel and retain the map")
	verify(menu.Archives.State.capture(m,menu.view_state())==expected,"Cancel retains entire winter state")
	btn("Об игре")
	verify(not menu.front and menu.mode==menu.CREDITS,"Credits while paused")
	key(KEY_ESCAPE)
	btn("В главное меню")
	btn("В меню")
	await shot("resume")
	if not verify(menu.front and menu.mode==menu.HOME and menu.recent==0 and root.gui_get_focus_owner().text=="Продолжить","Most recent save on return"): return
	verify(m.season==0 and not game.winter and game.frost==0 and game.atlas==0 and game.layer==0 and game.route_mode==0 and game.edges==0,"Return to spring")
	verify(not game.orders.visible and not game.hud.visible and not game.map_text.visible,"No leftover overlay")
	verify(game.columns.columns.size()==2 and game.columns.active==-1 and game.places.caravan.playing,"Fresh panorama")
	verify(check==FileAccess.get_sha256(menu.saves.path(0)),"Returning to title must never rewrite a slot")
	key(KEY_ENTER)
	await process_frame
	await shot("winter-return")
	verify(not menu.visible and not menu.front and game.winter and game.frost==1 and game.atlas==1,"Winter atlas restored")
	verify(menu.Archives.State.capture(m,menu.view_state())==expected,"Map, camera, orders and campaign identical")
	key(KEY_ESCAPE)
	start_khan()
	await process_frame
	verify(not menu.front and not menu.visible and m.season==0 and not game.winter and game.hud.visible,"New campaign from pause")
	verify(check==FileAccess.get_sha256(menu.saves.path(0)),"Quick slot preserved")
	print("Opening plate, listening room, winter campaign and safe return verified")

func hint(step: int,photo: String="") -> bool:
	await process_frame
	await process_frame
	var card: Panel=game.guide.box
	if not verify(card.visible and game.guide.step==step,"Wanted hint %d, got %d"%[step,game.guide.step]): return false
	if not verify(Rect2(Vector2.ZERO,game.hud.size).encloses(card.get_rect()) and not (game.detail.visible and card.get_rect().intersects(game.detail.get_rect())),"Unobstructed hint"): return false
	for item in card.get_children():
		if not verify(Rect2(Vector2.ZERO,card.size).encloses(item.get_rect()),"Guide clipping "+str(item.get_rect())): return false
		if item is Label and item.autowrap_mode!=TextServer.AUTOWRAP_OFF:
			if not verify(item.get_visible_line_count()==item.get_line_count(),"Hidden line in "+item.text): return false
		if item is Label and item.autowrap_mode==TextServer.AUTOWRAP_OFF:
			var width: float=item.get_theme_font("font").get_string_size(item.text,HORIZONTAL_ALIGNMENT_LEFT,-1,item.get_theme_font_size("font_size")).x
			if not verify(width<=item.size.x+1.,"Guide line clipped "+item.text): return false
	if photo: await shot("guide-"+photo)
	return true

func guide_button(which: String="Go") -> void:
	var b: Button=game.guide.box.get_node(which)
	if verify(b.is_visible_in_tree() and not b.disabled,"Guide button "+which): click(b.get_global_rect().get_center())

func on_panel(panel: Panel,title: String) -> bool:
	for b: Node in panel.get_children():
		if b is Button and b.text.begins_with(title) and not b.is_queued_for_deletion():
			if not verify(b.is_visible_in_tree() and not b.disabled,"Visible "+title): return false
			click(b.get_global_rect().get_center())
			return true
	return verify(false,"Missing command "+title)

func lesson() -> void:
	var advice: RefCounted=game.guide
	var m: RefCounted=game.march
	var orders: Control=game.orders
	start_khan()
	if not await hint(advice.CAMP,"first"): return
	var initial: Dictionary=menu.Archives.State.capture(m)
	guide_button("Dismiss")
	await process_frame
	verify(not advice.box.visible and not advice.step,"Dismiss manual guide")
	verify(initial==menu.Archives.State.capture(m),"No simulation changes on dismiss")
	key(KEY_F1)
	await book()
	if not on_panel(game.help,"Первые шаги"): return
	if not await hint(advice.CAMP): return
	guide_button()
	if not await hint(advice.SURVEY,"camp"): return
	guide_button()
	await process_frame
	await process_frame
	if not verify(game.budget_window.visible and game.budget_window.ranges and not advice.box.visible,"Pasture forecast without overlay"): return
	await shot("guide-survey")
	key(KEY_ESCAPE)
	if not await hint(advice.FOLD,"fold"): return
	if not on_panel(game.detail,"Свернуть ставку"): return
	if not await hint(advice.MARCH): return
	guide_button()
	await create_timer(.92).timeout
	if not await hint(advice.MARCH,"packed"): return
	if not verify(m.selected==0 and m.realm.packed and game.map_text.targets.has(4),"Wagon with summer label in view"): return
	var target: Vector2=game.map_text.targets[4].get_center()
	var button:=InputEventMouseButton.new()
	button.position=target
	button.button_index=MOUSE_BUTTON_RIGHT
	button.pressed=true
	root.push_input(button,true)
	if not verify(orders.aiming and orders.last_order.has("pitch") and not orders.last_order.pitch and orders.last_order.after>=10.,"A legal preview with room to pitch "+str(orders.last_order.get("error"))): return
	print("Summer meadow route ",orders.last_order.cost," remaining ",orders.last_order.after)
	await shot("guide-price")
	key(KEY_ESCAPE)
	button.pressed=false
	root.push_input(button,true)
	if not verify(m.realm.camp==m.Homes.START and not orders.aiming,"Cancelled with Escape before moving"): return
	click(game.map_text.targets[4].get_center(),MOUSE_BUTTON_RIGHT)
	if not await hint(advice.PITCH,"arrived"): return
	if not on_panel(game.detail,"Разбить лагерь"): return
	if not await hint(advice.ACCOUNTS,"pitched"): return
	verify(not m.realm.packed and m.realm.pasture(m.realm.camp)==1 and m.guard==600,"Free camp reached the summer meadow")
	key(KEY_F5)
	var saved: Dictionary=menu.saves.find(0)
	if not verify(saved.has("state") and saved.state.view.advice==advice.ACCOUNTS,"Save includes coaching progress"): return
	guide_button("Dismiss")
	key(KEY_F9)
	btn("Загрузить")
	if not await hint(advice.ACCOUNTS): return
	guide_button()
	await process_frame
	await process_frame
	if not verify(game.budget_window.visible and not game.budget_window.ranges,"Inspect own accounts"): return
	key(KEY_ESCAPE)
	if not await hint(advice.TROOPS): return
	key(KEY_Q)
	if not await hint(advice.ORDER,"army"): return
	if not verify(m.selected==1,"Field army"): return
	await create_timer(.78).timeout
	var before: Vector2=m.forces[1].p
	var point: Vector2=game.view.unproject_position(game.field.point(-13.,18.))
	print("Order ",point," over map ",orders.over_map(point))
	click(point,MOUSE_BUTTON_RIGHT)
	if not await hint(advice.NEIGHBOURS,"bridge"): return
	verify(m.forces[1].p.distance_to(before)>3.,"Committed movement")
	guide_button()
	await process_frame
	await process_frame
	verify(game.diplomacy.visible and not advice.box.visible,"First negotiation")
	key(KEY_ESCAPE)
	if not await hint(advice.GOALS): return
	guide_button()
	await process_frame
	await process_frame
	verify(orders.open_book and orders.chronicle.page==2,"Optional objectives")
	key(KEY_ESCAPE)
	if not await hint(advice.SEASON): return
	verify(m.season==0 and m.ambitions.chosen==0 and not m.war,"No forced end turn, goal or war")
	advance_season()
	key(KEY_SPACE)
	if not await hint(advice.FINISH,"summer"): return
	verify(m.season==1,"First turn completed")
	guide_button("Skip")
	await process_frame
	verify(advice.step==0 and not advice.box.visible,"Guide complete")
	print("Packed, previewed, cancelled, moved, pitched, saved, restored and gave a field order at ",m.date())

func book() -> void:
	var library: RefCounted=game.handbook
	for i in library.TOPICS.size():
		if i: key(KEY_PAGEDOWN)
		await process_frame
		await process_frame
		if not verify(library.page==i and game.help.visible,"Handbook chapter "+str(i)): return
		var box: Panel=game.help
		for element in box.get_children():
			if not element is Label: continue
			var font: Font=element.get_theme_font("font")
			var fs: int=element.get_theme_font_size("font_size")
			var label: Label=element
			if label.autowrap_mode==TextServer.AUTOWRAP_OFF:
				var width:=font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
				verify(width<=element.size.x+1.,"Clipped handbook label "+label.text+" "+str(width))
			elif str(label.name).begins_with("Text"):
				if not verify(label.get_line_count()==label.get_visible_line_count() and label.size.y<=112.,"Passage overflow "+label.text): return
			verify(Rect2(Vector2.ZERO,box.size).encloses(element.get_rect()),"Handbook frame "+str(element.get_rect()))
		if i in [0,2,4,8,9,11,12,13]: await shot("handbook" if not i else "handbook-"+str(i))
	key(KEY_PAGEDOWN)
	verify(library.page==0,"Cycle to controls")
	key(KEY_PAGEUP)
	verify(library.page==library.TOPICS.size()-1,"Cycle in reverse")
	if not on_panel(game.help,"Управление"): return
	verify(library.page==0,"Select by mouse")


func inspect_marks(dense: bool) -> void:
	var text: Control=game.map_text
	var occupied: Array[Rect2]=[]
	for block: Control in [game.detail,game.guide.box,game.orders.notice,game.orders.goal,game.orders.visitor,game.orders.alert,game.orders.food_aid,game.banner.news]:
		if block.visible: occupied.append(block.get_rect())
	var posts: Array[Rect2]=[]
	for group: Dictionary in [text.badges,text.targets,game.orders.badges]:
		for id: int in group:
			var mark: Rect2=group[id]
			if is_same(group,text.targets) and text.badges.has(id) and text.badges[id]==mark: continue
			if not verify(not occupied.any(func(r: Rect2) -> bool: return r.intersects(mark)),"Overlapping map button "+str(id)+" "+str(mark)): return
			var center:=mark.get_center()
			if is_same(group,game.orders.badges):
				if not verify(game.orders.pick(center)==id,"Missed army "+str(id)): return
			else:
				if not verify(text.locate(center)==id and game.orders.pick(center)<0,"Obstructed place "+str(id)): return
			occupied.append(mark)
			posts.append(mark)
	if dense:
		verify(text.badges.has_all([6,9,10]+text.World.CAPITALS+text.World.KIN),"Missing settlement on the overview")
		verify(game.orders.badges.has_all([1,2]),"Missing army on the overview")
	print("Map signs ",posts.size()," army ",game.orders.badges.size()," seats ",text.badges.size()," zoom ",snappedf(game.view.size,.1)," angle ",roundi(rad_to_deg(game.view.bearing)))

func pick_soldiers() -> bool:
	var view: Camera3D=game.view
	var inspect:=0
	var side:=0
	for id in [1,2]:
		var company: Node3D=game.columns.columns[id]
		for degrees in [36,-56,90,0,180,260,315]:
			view.goal=game.march.forces[id].p
			view.yaw_goal=deg_to_rad(float(degrees))
			view.preset(0,true)
			await RenderingServer.frame_post_draw
			for i in company.get_child_count()-1:
				var person: Node3D=company.get_child(i)
				var button: Vector2=view.unproject_position(person.global_position+Vector3.UP*(1.46 if person.mounted else 1.1))
				if game.map_text.sign_at(button)>=0: continue
				if not verify(game.orders.pick(button)==id,"Missed body %d in force %d at %d"%[i,id,degrees]): return false
				inspect+=1
				var pivot:=view.unproject_position(company.global_position)
				if absf(button.x-pivot.x)>1.65*game.orders.size.y/view.size:
					side+=1
					if side==1:
						click(button)
						if not verify(game.march.selected==id and game.detail.visible,"Select with a flank rider"): return false
						key(KEY_ESCAPE)
			if id==1 and degrees==36: await shot("flanks")
	print("Picked ",inspect," troops in 14 views including ",side," outside the old pivot radius")
	view.home()
	view.preset(1,true)
	await RenderingServer.frame_post_draw
	return verify(inspect>45 and side>=4,"Exercise the whole formation")

func signs() -> void:
	var text: Control=game.map_text
	var view: Camera3D=game.view
	var marks: GDScript=load("res://valley/insignia.gd")
	verify(marks.ATLAS.get_size()==Vector2(1440,960),"Texture sheet size")
	for i in 24:
		verify(marks.plates[i].get_size()==Vector2.ONE*240.,"Wrong crop "+str(i))
	for id: int in range(6,text.World.LAST+1):
		var index: int=marks.landmark(id)
		verify(index>=0 and index<24,"Unknown seal "+str(id))
		if id in text.World.CAPITALS: verify(index==1+text.World.CAPITALS.find(id),"City insigne "+str(id))
	start_khan()
	if not await hint(game.guide.CAMP): return
	guide_button("Dismiss")
	# First-season mail varies with the campaign seed. At 16:9 this button
	# covers the usual position of the pass underneath the goal.
	var mail: Array=game.march.politics.inbox
	if mail.is_empty():
		var talks: GDScript=load("res://valley/negotiations.gd")
		if not verify(talks.offer(game.march,101,[talks.T.make(game.march,"trade",101,100)]),"First-season invitation"): return
	game.banner.refresh()
	await shot("river")
	if not verify(game.banner.news.visible and game.orders.goal.visible,"Both campaign buttons visible"): return
	var density:=3.75 if size.y==2160 else 1.25 if size.y==720 else 2.
	if not verify(is_equal_approx(root.get_oversampling(),density),"Font raster scale "+str(root.get_oversampling())): return
	if not verify(text.targets.has_all([0,1,2,6,7,8,9,10,11]),"Missing river labels "+str(text.targets.keys())): return
	inspect_marks(false)
	var offers:=mail.duplicate()
	mail.clear()
	game.banner.refresh()
	await RenderingServer.frame_post_draw
	if not verify(not game.banner.news.visible and text.targets.has(1),"Pass without mail"): return
	inspect_marks(false)
	mail.assign(offers)
	game.banner.refresh()
	var center: Vector3=text.world(6)
	view.goal=Vector2(center.x,center.z)
	view.preset(0,true)
	game.zoom_view(.4)
	view.step(2.)
	await shot("city-gate")
	if not verify(is_equal_approx(view.scale_height,13.) and text.targets.has(6),"Name absent at full zoom"): return
	var plate: Rect2=text.targets[6]
	var under: Vector2=plate.get_center()+Vector2(plate.size.x*.2,0)
	if not verify(text.sign_at(under)==6,"Caption and hit area must line up"): return
	print("City label ",size," density ",root.get_oversampling()," plate ",plate)
	click(under)
	if not verify(text.selected==6 and game.detail.visible,"Click on magnified city name"): return
	game.home_view()
	view.preset(1,true)
	await RenderingServer.frame_post_draw
	if not await pick_soldiers(): return
	for id: int in [6,7,8,9,10,0,1,2]:
		if not verify(text.targets.has(id),"Missing point "+str(id)): return
		var sign: Rect2=text.targets[id]
		click(sign.position+Vector2(17,sign.size.y*.5))
		if not verify(text.selected==id and game.detail.visible,"Left click on art "+str(id)): return
		game.select(-1)
		game.go(1)
		view.preset(1,true)
		await RenderingServer.frame_post_draw
	if not verify(game.orders.badges.has_all([1,2]),"Army buttons in valley"): return
	click(game.orders.badges[1].get_center())
	if not verify(game.march.selected==1,"Horseman"): return
	await shot("squadrons")
	inspect_marks(false)
	key(KEY_ESCAPE)
	key(KEY_4)
	var during:=false
	for i in 100:
		await RenderingServer.frame_post_draw
		if text.overview_mix>0 and text.overview_mix<1.: during=true
		if text.overview_mix>=1.: break
	if not verify(during and text.overview_mix==1.,"Fade into world map"): return
	game.go(3)
	view.preset(3,true)
	await shot("domains")
	inspect_marks(true)
	if failed: return
	for id: int in [6,9,10]+text.World.CAPITALS+text.World.KIN:
		if not verify(text.badges.has(id),"City missing "+str(id)): return
		click(text.badges[id].get_center())
		if not verify(text.selected==id and game.detail.visible,"Left click on a settlement "+str(id)): return
		game.select(-1)
		game.go(3)
		view.preset(3,true)
		await RenderingServer.frame_post_draw
	key(KEY_L)
	await create_timer(.32).timeout
	if not verify(text.badges.is_empty() and text.targets.is_empty(),"Atlas seals still visible after hiding names"): return
	key(KEY_L)
	await create_timer(.32).timeout
	for degrees in [-45,-25,24,69,90,135,175,235,310,0]:
		view.yaw_goal=deg_to_rad(degrees)
		view.preset(3,true)
		await RenderingServer.frame_post_draw
		if not verify(game.orders.badges.has_all([1,2]),"Army behind a seal at "+str(degrees)): return
		inspect_marks(degrees==0)
		if failed: return
	click(game.orders.badges[1].get_center())
	game.go(3)
	view.preset(3,true)
	await shot("campaign")
	inspect_marks(true)
	if failed: return
	click(text.badges[15].get_center(),MOUSE_BUTTON_RIGHT)
	await RenderingServer.frame_post_draw
	var plan: Dictionary=game.march.forces[1].plan
	if not verify(plan.get("site")==15,"Order to Syganak"): return
	if game.columns.active>=0: game.columns.finish()
	await shot("to-syganak")
	inspect_marks(true)
	if failed: return
	var gate: Vector2=view.unproject_position(game.columns.columns[1].position)
	var cover: int=text.sign_at(gate)
	if cover>=0: verify(game.orders.pick(gate)==-1,"3D unit took precedence over foreground label")
	print("At gate ",gate," foreground ",cover)
	click(text.badges[12].get_center())
	if not verify(text.selected==12,"Could not select Taraz next to the army"): return
	view.preset(0,true)
	await shot("in-taraz")
	inspect_marks(false)
	key(KEY_ESCAPE)
	game.go(2)
	view.preset(2,true)
	await shot("region")
	inspect_marks(false)
	for id in [7,8,11,13,14]:
		verify(not text.targets.has(id),"Faint village intercepted a map click")
	# A stress fixture, isolated after the actual walk to Taraz.
	game.go(3)
	view.preset(3,true)
	game.march.forces[1].p=game.march.World.point(12)
	for i in 6:
		game.march.spawn(Vector2(-10.+i*6.,.5+i),100,200 if i%2==0 else 0)
	game.columns.refresh()
	await shot("gathering")
	inspect_marks(true)
	verify(game.orders.badges.size()==8,"Losing an army in dense formation")
	var city: Vector2=view.unproject_position(game.columns.columns[1].position)
	verify(text.sign_at(city)==12 and game.orders.pick(city)==-1,"Army under a city seal must not steal clicks")
	click(city)
	verify(text.selected==12,"Click through a deployed army")

func wearing(panel: Node,sheet: Texture2D,span: int,tile: int) -> bool:
	for item: Node in panel.find_children("*","TextureRect",true,false):
		if item.texture!=sheet or not item.is_visible_in_tree() or item.is_queued_for_deletion(): continue
		if not item.material is ShaderMaterial: continue
		var uv: Vector4=item.material.get_shader_parameter("square")
		if roundi(uv.x*span)+span*roundi(uv.y*span)==tile and is_equal_approx(uv.w*span,1.): return true
	return false

func in_sheet(panel: Control,where: String,times:=35) -> bool:
	for i in times:
		key(KEY_TAB)
		var current:=root.gui_get_focus_owner()
		if not verify(is_instance_valid(current) and current.is_visible_in_tree() and panel.is_ancestor_of(current),"Tab left "+where+" at "+str(i)+": "+str(current)): return false
	for arrow in [KEY_DOWN,KEY_LEFT,KEY_UP,KEY_RIGHT]:
		key(arrow)
		var current:=root.gui_get_focus_owner()
		if not verify(is_instance_valid(current) and panel.is_ancestor_of(current),"Arrow left "+where): return false
	return true

func shortcuts_in_play() -> void:
	var m: RefCounted=game.march
	if not in_sheet(menu,"title",12): return
	start_khan()
	if not await hint(game.guide.CAMP): return
	guide_button("Dismiss")
	await process_frame
	m.reset()
	game.select(-1)
	if not verify(prefs.rebind(prefs.data,"income",KEY_SPACE,true),"Income key"): return
	prefs.use_keyboard()
	game.layout()
	await process_frame
	click(game.options[0].get_global_rect().get_center())
	var edges: int=game.edges
	key(KEY_SPACE)
	if not verify(game.budget_window.visible and edges==game.edges,"Space also pressed the current button"): return
	if not in_sheet(game.budget_window,"budget"): return
	key(KEY_ESCAPE)
	await process_frame
	var baseline: Dictionary=menu.Archives.State.capture(m)
	var chosen: int=m.selected
	key(KEY_H)
	key(KEY_Q)
	advance_season()
	if not verify(game.hidden_ui and chosen==m.selected and baseline==menu.Archives.State.capture(m),"Commands issued with hidden controls"): return
	key(KEY_3)
	key(KEY_ESCAPE)
	if not verify(not game.hidden_ui and game.hud.is_visible_in_tree(),"Show controls with Escape"): return
	var focus: Button=game.resources.cells[0]
	focus.grab_focus()
	key(KEY_F1)
	if not in_sheet(game.help,"handbook"): return
	key(KEY_PAGEDOWN)
	key(KEY_SPACE)
	key(KEY_F2)
	if not verify(game.help.visible and not game.budget_window.visible and not game.diplomacy.visible,"Map opened another window under help"): return
	key(KEY_ESCAPE)
	if not verify(root.gui_get_focus_owner()==focus,"Focus not restored after help"): return
	for code in [KEY_B,KEY_J,KEY_F8]:
		key(code)
		if not verify(game.orders.open_book and game.orders.journal.is_visible_in_tree(),"Open chronicle"): return
		if not in_sheet(game.orders.journal,"chronicle "+str(code)): return
		key(KEY_ESCAPE)
		if not verify(root.gui_get_focus_owner()==focus,"Focus not restored after chronicle"): return
	for action in ["last","reset"]:
		game.orders.confirm(action)
		await process_frame
		key(KEY_F1)
		key(KEY_F6)
		key(KEY_SPACE)
		key(KEY_H)
		advance_season()
		click(game.orders.end_turn.get_global_rect().get_center())
		if not verify(game.orders.warning==action and not game.help.visible and not game.hidden_ui and not game.land_window.visible and not game.budget_window.visible,"Question lost control "+action): return
		if not in_sheet(game.question,"confirmation "+action,9): return
		if action=="last": game.layout()
		await shot("confirm-"+action)
		if not in_sheet(game.question,"redrawn "+action,7): return
		key(KEY_ESCAPE)
		if not verify(not game.orders.warning and not game.mask.visible and game.hud.focus_behavior_recursive==Control.FOCUS_BEHAVIOR_INHERITED,"Return to map "+action): return
	key(KEY_F1)
	game.layout()
	if not in_sheet(game.help,"redrawn handbook"): return
	key(KEY_ESCAPE)
	key(KEY_J)
	game.layout()
	if not in_sheet(game.orders.journal,"redrawn chronicle"): return
	key(KEY_ESCAPE)
	if not verify(baseline==menu.Archives.State.capture(m),"Browsing or cancelling changed campaign"): return
	key(KEY_Q)
	if not verify(m.selected>=0,"Select army by keyboard after confirmation"): return
	await shot("after-tab")
	# Two groups, distinct sources. Cancelling must preserve both ledgers.
	m.realm.owned=true
	m.nav.access(true)
	var near: int=m.spawn(m.forces[1].p+Vector2(-3.,.3),0,200)
	m.forces[near].source=6
	game.columns.refresh()
	game.orders.choose(1)
	var total: int=m.total()
	game.orders.join(near)
	if not verify(game.orders.warning=="source" and m.forces.has(near),"Ask before unifying supplies"): return
	game.layout()
	await shot("confirm-source")
	if not in_sheet(game.question,"supply",10): return
	key(KEY_ESCAPE)
	if not verify(m.total()==total and m.forces.has(near) and m.forces[1].source==9 and m.forces[near].source==6,"Cancelling changed supply"): return
	game.orders.join(near)
	if not on_panel(game.question,"Аккала"): return
	if not verify(not m.meetings.is_empty() and m.forces.has(near) and m.forces[1].source==9 and m.forces[1].pending_source==6,"Wait for the detachments to meet"): return
	var started:=Time.get_ticks_msec()
	while not m.meetings.is_empty() and Time.get_ticks_msec()-started<6000: await process_frame
	print("Supply transfer on arrival in ",Time.get_ticks_msec()-started," ms")
	if not verify(m.meetings.is_empty(),"Army failed to reach the other banner"): return
	if not verify(not game.orders.warning and not game.mask.visible and m.total()==total and m.forces[m.selected].source==6 and m.forces[m.selected].horse==200 and m.forces[m.selected].foot==200,"City must supply all 400 troops"): return
	await shot("united")
	game.orders.confirm("reset")
	key(KEY_ENTER)
	if not verify(m.total()==total and not game.orders.warning,"Enter must default to cancelling a reset"): return
	print("Map, hidden controls, handbook, chronicle, budget, order confirmation and redraw focus verified")

func paintings() -> void:
	var plates: GDScript=load("res://valley/paintings.gd")
	var m: RefCounted=game.march
	start_khan()
	if not await hint(game.guide.CAMP): return
	guide_button("Dismiss")
	await process_frame
	m.reset()
	game.select(-1)
	var art:=Control.new()
	game.hud.add_child(art)
	art.size=Vector2(1112,764)
	art.position=((root.get_visible_rect().size-art.size)*.5).round()
	var bg: Panel=game.panel(art,0,0,1112,764,game.DEEP,game.GOLD,6)
	for i in 3:
		for slot in 2:
			var tile: AtlasTexture=(plates.HORIZONS if slot==0 else plates.FRONTS)[i]
			if not verify(Rect2(Vector2.ZERO,tile.atlas.get_size()).encloses(tile.region),"Landscape bounds"): return
			game.art(bg,tile,16+slot*546,14+i*125,534,116)
	for i in 6:
		var tile: AtlasTexture=plates.STORIES[i]
		if not verify(Rect2(Vector2.ZERO,tile.atlas.get_size()).encloses(tile.region),"Story bounds"): return
		game.art(bg,tile,16+(i%3)*364,394+floori(i/3.)*182,352,166)
	await shot("panoramas")
	art.hide()
	art.queue_free()
	var book: RefCounted=game.orders.chronicle
	var p: RefCounted=m.petitions
	var chosen: Array=[]
	if not verify(plates.PICTURES.size()==p.nodes.size(),"Unillustrated event"): return
	for id: String in p.nodes:
		var site:=9 if p.legal_site(id,9) else 28 if p.legal_site(id,28) else 18
		if not verify(p.legal_site(id,site),"No test site for "+id): return
		p.issue(m,id,site)
		book.show(1)
		await RenderingServer.frame_post_draw
		var pick: int=plates.PICTURES[id]
		var image: TextureRect=book.panel.get_node_or_null("Illustration")
		if not verify(image!=null and image.texture==plates.STORIES[pick],"Visitor "+id): return
		if pick not in chosen:
			chosen.append(pick)
			await shot("audience-"+id)
		else: letter_check.inspect(game,"visitor-"+id)
		for option: Dictionary in p.nodes[id].choices:
			# Project each choice separately in the history view. Consequences
			# and eligibility are exercised by the simulation tests.
			p.history=[{"id":id,"choice":option.id,"site":site,"season":m.season,"applied":p.amounts(m,option)}]
			book.selected=0
			book.render()
			await RenderingServer.frame_post_draw
			image=book.panel.get_node_or_null("Illustration")
			if not verify(image!=null and image.texture==plates.STORIES[pick],"History "+id+" "+option.id): return
			letter_check.inspect(game,"outcome-"+id+"-"+option.id)
		p.history.clear()
	if not verify(chosen.size()==6,"Unused paintings"): return
	key(KEY_ESCAPE)
	m.reset()
	game.sync()
	key(KEY_J)
	await shot("campaigns")
	key(KEY_ESCAPE)
	print("Checked ",letter_check.inspected," labels and actions, ",p.nodes.size()," illustrated stories")

func people() -> void:
	var faces: GDScript=load("res://valley/portraits.gd")
	var m: RefCounted=game.march
	var officers: GDScript=m.Commanders
	start_khan()
	if not await hint(game.guide.CAMP): return
	guide_button("Dismiss")
	await process_frame
	m.reset()
	game.select(-1)
	var board:=Control.new()
	game.hud.add_child(board)
	board.size=Vector2(1180,716)
	board.position=((root.get_visible_rect().size-board.size)*.5).round()
	var bg: Panel=game.panel(board,0,0,1180,716,game.DEEP,game.GOLD,8)
	var rows: Array=[m.leaders.people[0],m.leaders.people[1],m.leaders.people[2],m.forces[1].captain,m.forces[2].captain,m.chief_at(6),m.leaders.champions[0],m.leaders.champions[1],m.leaders.rival_champion]
	for seat: int in m.Frontier.SEATS+[10,9]: rows.append(m.chief_at(seat))
	for i in 3: rows.append({"name":m.Court.SPOUSES[i]})
	for i in 16: rows.append(officers.officer(i+17,true))
	var sheets: Array=[faces.LEADERS,faces.ESTATES,faces.CAPTAINS]
	var seen: Array[Vector3i]=[]
	for i in rows.size():
		var p: Dictionary=rows[i]
		var family:=0 if i<9 else 1 if i<25 else 2
		var index: int=i-[0,9,25][family]
		var count:=3 if i<9 else 4
		var x: int=12+(i%9)*128
		var y: int=11+floori(i/9.)*139
		var badge: TextureRect
		if i in [22,23,24]: badge=faces.medal(game,bg,faces.ESTATES,4,index,x+12,y,106)
		else: badge=faces.show(game,bg,p,x+12,y,106)
		game.label(bg,p.name,x,y+106,128,27,15,game.MILK,game.strong,HORIZONTAL_ALIGNMENT_CENTER)
		var uv: Vector4=badge.material.get_shader_parameter("square")
		var pos:=Vector3i(sheets.find(badge.texture),roundi(uv.x*count),roundi(uv.y*count))
		verify(pos.x==family and pos.z*count+pos.y==index,"Identity "+p.name+" "+str(pos))
		verify(not pos in seen,"Portrait unexpectedly reused")
		seen.append(pos)
	await shot("cast")
	board.queue_free()
	await process_frame
	await process_frame
	key(KEY_F6)
	for i in m.Frontier.SEATS.size():
		var id: int=m.Frontier.SEATS[i]
		game.land_window.pick(id)
		await RenderingServer.frame_post_draw
		verify(wearing(game.land_window.panel,faces.ESTATES,4,i),"Representative "+str(id))
		if id in [15,27]: await shot("council-"+str(id))
	key(KEY_ESCAPE)
	await process_frame
	key(KEY_F2)
	await shot("envoys")
	verify(wearing(game.diplomacy.panel,faces.LEADERS,3,5) and wearing(game.diplomacy.panel,faces.ESTATES,4,11),"Local communities")
	key(KEY_ESCAPE)
	await process_frame
	game.orders.choose(1)
	await RenderingServer.frame_post_draw
	if not on_panel(game.detail,"Полководцы"): return
	await shot("generals")
	for i in 3:
		verify(wearing(game.command_window.panel,faces.LEADERS,3,i),"Command profile "+str(i))
	if not on_panel(game.command_window.panel,"Назначить"): return
	m.treaty(true)
	var rng:=RandomNumberGenerator.new()
	for seed_value in range(1,3000):
		rng.seed=seed_value
		var win:=rng.randi_range(1,100)<=58
		var injury:=rng.randi_range(1,100)
		if win and injury>=6 and injury<=35:
			m.duel_rng.seed=seed_value
			print("Recovery example ",seed_value)
			break
	game.orders.join(2)
	var fight: Control=game.battle_window
	for j in 600:
		if fight.panel: break
		await process_frame
	if not verify(fight.panel!=null,"Battle ready"): return
	await process_frame
	if not on_panel(fight.panel,"Жекпе-жек"): return
	await shot("riders")
	if not verify(wearing(fight.panel,faces.LEADERS,3,4),"Mansur at challenge"): return
	if not on_panel(fight.panel,"Бросить вызов"): return
	await process_frame
	key(KEY_SPACE)
	await shot("relief")
	var replacement: Dictionary=m.forces[2].captain
	print("Acting commander ",replacement.name)
	var rank: int=faces.regular(replacement)
	if not verify(rank>=0 and wearing(fight.panel,faces.CAPTAINS,4,rank) and not wearing(fight.panel,faces.LEADERS,3,4),"Alternate at battle"): return
	if not on_panel(fight.panel,"Вступить в бой"): return
	await RenderingServer.frame_post_draw
	if not on_panel(fight.panel,"К карте"): return
	await RenderingServer.frame_post_draw
	for i in 2:
		m.end_season()
		verify(m.season==i+1,"Next season "+str(i))
		game.orders.choose(2,true)
		await RenderingServer.frame_post_draw
		if i==0: verify(wearing(game.detail,faces.CAPTAINS,4,rank),"Relief still on duty")
	await shot("recovered")
	verify(m.forces[2].captain.name=="Мансур" and wearing(game.detail,faces.LEADERS,3,4),"Restored portrait")
	print("Officer returned at ",m.date())

func rendering_load() -> Array:
	return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)]

func wait_at_roster(fight: Control,frames: int,cancel: bool) -> bool:
	var picks: RefCounted=fight.duels
	var saved: int=game.march.duel_rng.state
	for tick in frames:
		await RenderingServer.frame_post_draw
	if not verify(picks.standby!=null and picks.stage==null,"Only the arena is warming up"): return false
	var field_id: int=picks.standby.get_instance_id()
	if frames>=16 and not verify(picks.standby.prepared,"All spectators ready"): return false
	for which in [1,0]:
		var card: Button=fight.panel.get_node("Fighter"+str(which))
		click(card.get_global_rect().get_center())
		if not verify(picks.chosen==which and picks.standby.get_instance_id()==field_id,"Switch without restarting"): return false
	if cancel:
		key(KEY_ESCAPE)
		for tick in 3: await RenderingServer.frame_post_draw
		if not verify(not is_instance_id_valid(field_id) and picks.standby==null,"Dispose cancelled preparation"): return false
		if not on_panel(fight.panel,"Жекпе-жек"): return false
	print("Roster frames ",frames," cancelled ",cancel," state ",game.march.duel_rng.state==saved)
	return verify(game.march.duel_rng.state==saved and not picks.duel.result,"Choosing a fighter consumes no roll")

func resize_at_contact(fight: Control,events: Array[String]) -> bool:
	var picks: RefCounted=fight.duels
	var stage_id: int=picks.stage.get_instance_id()
	var old:=root.size
	var other:=Vector2i(1280,720) if old.y>=1080 else Vector2i(1920,1080)
	fight.set_process(false)
	picks.tick(1.307)
	picks.tick(.251)
	picks.tick(.514)
	var result: String=picks.headline.text
	var time: float=picks.elapsed
	var point: Vector3=picks.stage.riders[0].tip()
	if not verify(result.contains("победил"),"Winner at contact"): return false
	for screen: Vector2i in [other,old]:
		root.size=screen
		for tick in 4: await RenderingServer.frame_post_draw
		var expected:=Vector2i(27,11)*clampi(roundi(screen.y/16.875),48,96)
		if not verify(picks.stage.get_instance_id()==stage_id and picks.stage.size==expected,"Resize keeps stage at new resolution"): return false
		if not verify(picks.elapsed==time and picks.stage.riders[0].tip().is_equal_approx(point),"Preserve time and lance"): return false
		if not verify(picks.headline.text==result,"Winner survives layout"): return false
	await shot("after-impact")
	fight.set_process(true)
	print("Resize after hit ",old," to ",other," to ",old,", sound triggers ",events)
	return verify(events.count("rush")==1 and events.count("swing")==1 and events.count("clash")==1,"One sound per event")

func fast_duels() -> void:
	var m: RefCounted=game.march
	var fight: Control=game.battle_window
	start_khan()
	if not await hint(game.guide.CAMP): return
	guide_button("Dismiss")
	await process_frame
	var baseline: Array=[]
	var summary: Dictionary={}
	var events: Array[String]=[]
	game.sounds.sounded.connect(func(what: String) -> void:
		if what in ["rush","swing","clash","drop"]: events.append(what))
	for i in 50:
		events.clear()
		m.reset()
		m.treaty(true)
		m.choose(1)
		m.appoint(0)
		m.duel_rng.seed=3
		m.commit(Vector2.ZERO,2)
		if not verify(m.encounter!=null,"Start duel "+str(i)): return
		game.columns.refresh()
		fight.begin()
		if not verify(fight.panel!=null,"Show battle "+str(i)): return
		if not on_panel(fight.panel,"Жекпе-жек"): return
		if i in [1,2,3,7]:
			if not await wait_at_roster(fight,5 if i in [1,2] else 17,i in [1,3]): return
			if not verify(events.is_empty(),"No early duel effects"): return
		var waiting: SubViewport=fight.duels.standby
		if not on_panel(fight.panel,"Бросить вызов"): return
		if waiting and not verify(waiting==fight.duels.stage,"Reuse the prepared arena"): return
		if not verify(fight.duels.stage!=null,"Created riders "+str(i)): return
		var check: Dictionary=m.encounter.duel.result.duplicate(true)
		if i==0: summary=check
		if i==0 or i==49:
			await shot("regular-"+str(i))
		elif i==7:
			if not await resize_at_contact(fight,events): return
		elif i%2: await process_frame
		key(KEY_SPACE if i%3 else KEY_ESCAPE)
		if not verify(fight.duels.stage==null and m.encounter.duel.result==summary,"Skip must preserve outcome"): return
		if not on_panel(fight.panel,"Вступить в бой"): return
		if not on_panel(fight.panel,"К карте"): return
		if not verify(not fight.visible and not m.encounter,"Closed duel "+str(i)): return
		game.select(-1)
		for tick in 4: await RenderingServer.frame_post_draw
		var used:=rendering_load()
		print("Exit ",i," texture bytes ",used[0]," buffers ",used[1]," nodes ",used[2]," orphans ",used[3])
		if i==4: baseline=used
		if i>4:
			verify(used[2]<=baseline[2]+2,"Node count "+str(i))
			verify(used[0]<=baseline[0]+128*1024,"Steady texture count "+str(i))
			verify(used[3]<=baseline[3],"Orphan count "+str(i))
		if i in [4,24,49]:
			# The end-of-frame counter still includes the most recent draw.
			# Check a settled map as well, even after capturing a full frame.
			for step in 25: await RenderingServer.frame_post_draw
			var settled:=rendering_load()
			print("Settled ",i," texture bytes ",settled[0]," buffers ",settled[1]," nodes ",settled[2]," orphans ",settled[3])
			if i==4: baseline=settled
			verify(settled[1]<=baseline[1]+128*1024,"No retained buffers "+str(i))

func margins() -> void:
	var m: RefCounted=game.march
	start_khan()
	if not await hint(game.guide.CAMP): return
	guide_button("Dismiss")
	await process_frame
	var baseline: Dictionary=menu.Archives.State.capture(m)
	for task: Array in [["income",KEY_SPACE],["court",KEY_HOME],["stories",KEY_F11],["goals",KEY_F10],
			["lands",KEY_INSERT],["army",KEY_DELETE],["diplomacy",KEY_END],["trade",KEY_F12]]:
		if not verify(prefs.rebind(prefs.data,task[0],task[1],true),"Set hotkey "+task[0]): return
	prefs.use_keyboard()
	game.layout()
	await shot("long-keys")
	if not verify(game.resources.cells[0].tooltip_text.contains("Пробел") and game.resources.cells[4].tooltip_text.contains("Home"),"Stale resource shortcuts"): return
	key(KEY_SPACE)
	if not verify(game.budget_window.visible,"Long income key"): return
	await shot("long-budget")
	key(KEY_ESCAPE)
	key(KEY_HOME)
	if not verify(game.court_window.visible,"Long court key"): return
	await shot("long-court")
	key(KEY_ESCAPE)
	key(KEY_END)
	if not verify(game.diplomacy.visible,"Long embassy key"): return
	await shot("long-envoys")
	key(KEY_ESCAPE)
	key(KEY_F10)
	if not verify(game.orders.open_book,"Long goal key"): return
	await shot("long-goals")
	key(KEY_ESCAPE)
	key(KEY_F1)
	for i in game.handbook.TOPICS.size():
		if i: key(KEY_PAGEDOWN)
		await RenderingServer.frame_post_draw
		if not verify(game.handbook.page==i,"Long advice "+str(i)): return
		if i==0: await shot("long-help")
		else: letter_check.inspect(game,"help-"+str(i))
	key(KEY_ESCAPE)
	var saved: Dictionary=menu.Archives.State.capture(m)
	if not verify(baseline==saved,"UI testing changed campaign data"): return
	for task: Array in [["near",KEY_SPACE],["region",KEY_HOME],["overview",KEY_END],["valley",KEY_INSERT]]:
		if not verify(prefs.rebind(prefs.data,task[0],task[1],true),"Zoom assignment "+task[0]): return
	prefs.use_keyboard()
	game.layout()
	key(KEY_F1)
	await shot("long-zoom")
	key(KEY_ESCAPE)
	# Limit fixtures for display only. No turn or new account is saved.
	m.realm.livestock[9]=3456789
	m.realm.population[9]=234567
	m.realm.gold=13579024
	m.measure()
	game.sync()
	await shot("wealth")
	for n in [1000000000,99999999,95000,10001,9000,670]:
		m.realm.livestock[9]=n
		m.realm.population[9]=n
		m.realm.gold=n
		m.measure()
		game.sync()
		await RenderingServer.frame_post_draw
		letter_check.inspect(game,"funds-"+str(n))
		var total: int=m.realm.total(m.realm.livestock)
		if not verify(game.resources.values[0].text==game.num(n) and game.resources.values[2].text==game.num(total) and total>n,"Total stock includes all holdings "+str(n)): return
	if size.x==1280:
		root.size=Vector2i(1024,768)
		await process_frame
		await RenderingServer.frame_post_draw
		if not verify(root.size==Vector2i(1024,768) and game.resources.cell_width>=128 and game.resources.get_rect().end.x<=game.hud.size.x-367,"4:3 margins"): return
		for group: Array in [["borders","road","names"],["up","left","down","right"],["court","income","goals","season"]]:
			var codes: Array=[KEY_SPACE,KEY_HOME,KEY_END,KEY_INSERT]
			for j in group.size():
				if not verify(prefs.rebind(prefs.data,group[j],codes[j],true),"Short actions "+group[j]): return
			prefs.use_keyboard()
			game.layout()
			await RenderingServer.frame_post_draw
			letter_check.inspect(game,"narrow-"+group[0])
			key(KEY_F1)
			await RenderingServer.frame_post_draw
			letter_check.inspect(game,"narrow-help-"+group[0])
			key(KEY_ESCAPE)
		root.size=size
		await process_frame
	print("Checked ",letter_check.inspected," labels and actions")

func has_copy(parent: Node,line: String) -> bool:
	for label: Label in parent.find_children("*","Label",true,false):
		if label.is_visible_in_tree() and label.text==line: return true
	return false

func language() -> void:
	start_khan()
	if not await hint(game.guide.CAMP): return
	guide_button("Dismiss")
	await process_frame
	var m: RefCounted=game.march
	m.reset()
	game.select(-1)
	m.realm.livestock[9]=3021
	m.realm.population[9]=3002
	m.measure()
	game.sync()
	key(KEY_F3)
	var budget: Control=game.budget_window
	if not verify(budget.visible,"Open accounts"): return
	for amount in [3021,3022,3011,3014]:
		m.realm.livestock[9]=amount
		m.measure()
		budget.select_tab(false,true)
		await RenderingServer.frame_post_draw
		var noun: String={3021:"голова",3022:"головы",3011:"голов",3014:"голов"}[amount]
		var expected: String="Сейчас   "+game.num(amount)+" "+noun
		if not verify(has_copy(budget.panel,expected),expected): return
		await shot("livestock-"+str(amount))
	key(KEY_ESCAPE)
	var owner: Dictionary=m.realm.lands.seats[28]
	owner.known=true
	owner.attached=true
	owner.pledged=0
	owner.loyalty=55
	m.petitions.issue(m,"blades",28)
	m.measure()
	game.sync()
	if not verify(prefs.rebind(prefs.data,"stories",KEY_F11,true),"Remap petitions"): return
	prefs.use_keyboard()
	var original: Dictionary=menu.Archives.State.capture(m)
	var book: RefCounted=game.orders.chronicle
	var runtime_locale:=TranslationServer.get_locale()
	var file:=OS.get_environment("GREAT_STEPPE_FIXTURES").path_join("en.po")
	var sample:=ResourceLoader.load(file,"Translation") as Translation
	if not verify(sample!=null and sample.locale=="en" and sample.get_message_count()==6,"QA gettext sample"): return
	TranslationServer.add_translation(sample)
	TranslationServer.set_locale("en")
	# Mirror OptionsWindow.apply, which rebuilds both the HUD and shortcut labels.
	game.layout()
	await process_frame
	if not verify(game.orders.visitor.text.ends_with("F11") and game.orders.visitor.tooltip_text.begins_with("Two marks on a stallion"),"Remapped HUD after language change"): return
	key(KEY_F11)
	await shot("visitor-sample")
	if not verify(game.orders.open_book and book.page==1,"Petitions keyboard shortcut"): return
	var hint_ok:=false
	var judge: Button
	for action: Button in book.panel.find_children("*","Button",true,false):
		if action.tooltip_text=="Petitions   ·   F11": hint_ok=true
		if action.get_meta("response","")=="judge": judge=action
	if not verify(hint_ok,"Translated prompt keeps the remapped shortcut"): return
	for caption in ["Two marks on a stallion","Elder of Karagai","Ask the elder to judge","Выкупить коня для общего табуна"]:
		if not verify(has_copy(book.panel,caption),"Translation or fallback "+caption): return
	if not verify(original==menu.Archives.State.capture(m),"Changing locale modified the campaign"): return
	if not verify(is_instance_valid(judge) and not judge.disabled,"Choose a response"): return
	click(judge.get_global_rect().get_center())
	await shot("decision-sample")
	var reply: String="The envoy left before the hearing. The families settled their dispute that evening."
	if not verify(has_copy(book.panel,reply) and m.petitions.history[0].choice=="judge","Contextual reply"): return
	var after: Dictionary=menu.Archives.State.capture(m)
	TranslationServer.remove_translation(sample)
	TranslationServer.set_locale(runtime_locale)
	book.render()
	await shot("decision-ru")
	if not verify(has_copy(book.panel,"Бий рода Карагай") and has_copy(book.panel,"Поручить суд бию"),"Russian replay"): return
	verify(after==menu.Archives.State.capture(m),"Different save for Russian replay")
	key(KEY_ESCAPE)

func relief() -> void:
	start_khan()
	if not await hint(game.guide.CAMP): return
	guide_button("Dismiss")
	await process_frame
	var m: RefCounted=game.march
	var rations: Control=game.budget_window
	var orders: Control=game.orders
	m.campaign(192)
	for turn in 23:
		if m.court.pending:
			if not verify(m.court.elect(m,m.court.ranking(m)[0].id),"Election under pressure"): return
		m.end_season()
		if not verify(m.season==turn+1 and not m.encounter,"Peaceful winter"): return
	game.session.restore_scene({})
	game.select(-1)
	orders.updated()
	game.sync()
	await shot("food-low")
	var stock: int=m.realm.livestock[9]
	var gold: int=m.realm.gold
	if not verify(stock==315 and m.forecast().herd==62 and not m.forecast().crisis,"One more season"): return
	var request: Button=game.hud.find_child("FoodAid",false,false)
	if not verify(request!=null and request.icon_alignment==HORIZONTAL_ALIGNMENT_LEFT,"Icon must leave the warning legible"): return
	if not verify(request.is_visible_in_tree(),"Missing warning before the last season"): return
	click(request.get_global_rect().get_center())
	await shot("winter-fair")
	if not verify(rations.visible and rations.fair and rations.shown[0].id==9,"Food warning should offer trade"): return
	key(KEY_ESCAPE)
	if not verify(m.realm.gold==gold and m.realm.livestock[9]==stock,"No automatic order from reading the alert"): return
	advance_season()
	if game.turn_show.visible: key(KEY_SPACE)
	await process_frame
	if not verify(m.season==24 and m.realm.gold==103 and m.realm.livestock[9]==62 and m.forecast().crisis,"Short of food before 25"): return
	await shot("shortage")
	inspect_marks(false)
	request=game.hud.find_child("FoodAid",false,false)
	if not verify(request!=null and request.visible and request.tooltip_text.contains("−203") and request.tooltip_text.contains("−160"),"Missing civilian or military cost"): return
	click(request.get_global_rect().get_center())
	await shot("relief")
	if not verify(has_copy(rations.panel,"Жители −203   ·   Войска −160"),"Cost of waiting at the fair"): return
	var deal: Button=rations.panel.find_child("Buy9",true,false)
	if not verify(deal!=null and not deal.disabled,"No direct purchase"): return
	click(deal.get_global_rect().get_center())
	await shot("fed")
	if not verify(m.realm.gold==91 and m.realm.livestock[9]==562 and not m.forecast().crisis,"One manual lot prevents losses"): return
	if not verify(not request.visible and not rations.panel.find_child("Buy9",true,false),"Warning or duplicate deal left on screen"): return
	var projection: Dictionary=m.forecast()
	key(KEY_ESCAPE)
	advance_season()
	if game.turn_show.visible: key(KEY_SPACE)
	await process_frame
	if not verify(m.season==25 and not m.previous_budget.crisis and m.total()==800 and m.realm.population[9]==projection.people,"Forecast against settlement"): return
	await shot("rescued")

	# Four settlements span two pages. A failed harvest can coexist with a
	# starving clan and the helper must open each distinct decision, in turn.
	m.campaign(423)
	var h: RefCounted=m.realm
	for id in [12,15,18,28]:
		var seat: Dictionary=h.lands.seats[id]
		seat.known=true
		seat.attached=true
		seat.pledged=0
		seat.loyalty=65
	h.population[18]=4900
	h.lands.seats[18].level=6
	h.livestock[18]=0
	h.livestock[28]=0
	game.session.restore_scene({})
	game.select(-1)
	orders.updated()
	game.sync()
	await shot("two-supplies")
	inspect_marks(false)
	request=game.hud.find_child("FoodAid",false,false)
	if not verify(request.visible and request.text.ends_with("+1") and orders.supply_site==18,"Urgency before presentation order"): return
	click(request.get_global_rect().get_center())
	await shot("second-sheet")
	if not verify(rations.visible and rations.fair and rations.sheet==1 and rations.shown[0].id==18,"Show the correct fair page"): return
	deal=rations.panel.find_child("Buy18",true,false)
	if not verify(deal!=null and not deal.disabled,"District purchase"): return
	click(deal.get_global_rect().get_center())
	if not verify(request.visible and orders.supply_site==28 and h.livestock[18]==500 and h.livestock[28]==0,"Second warning after buying in Sauran"): return
	var link: Button=rations.panel.find_child("Clan28",true,false)
	if not verify(link!=null,"No council from the fair"): return
	click(link.get_global_rect().get_center())
	var council: Control=game.land_window
	await shot("aid-kin")
	if not verify(council.visible and council.active==28 and not rations.visible,"Help a clan in its own council"): return
	key(KEY_ESCAPE)
	click(request.get_global_rect().get_center())
	if not verify(council.visible and council.active==28 and not rations.visible,"Reopen from the map"): return
	var granted:=false
	for action: Node in council.panel.get_children():
		if action is Button and action.get_meta("treaty","")=="relief" and not action.disabled:
			click(action.get_global_rect().get_center())
			granted=true
			break
	key(KEY_ESCAPE)
	if not verify(granted and h.livestock[28]==500 and not request.visible,"Help affected clan only"): return
	h.clan.joined=true
	h.clan.contact=true
	h.clan.loyalty=65
	h.livestock[10]=0
	orders.updated()
	if not verify(request.visible and orders.supply_site==10,"Boztau claim"): return
	click(request.get_global_rect().get_center())
	await shot("aid-boztau")
	if not verify(game.diplomacy.visible and game.diplomacy.selection==2,"Boztau aid in F2"): return
	var gift: Button
	for action: Node in game.diplomacy.panel.get_children():
		if action is Button and action.text=="Дать 500 голов": gift=action
	if not verify(gift!=null and not gift.disabled,"No linked aid action"): return
	var original: int=h.livestock[9]
	click(gift.get_global_rect().get_center())
	key(KEY_ESCAPE)
	if not verify(h.livestock[9]==original-500 and h.livestock[10]==500 and not request.visible,"Gift transfers actual livestock"): return
	m.campaign(192)
	m.accords.act(m,"war")
	m.realm.livestock[9]=0
	game.session.restore_scene({})
	game.select(-1)
	orders.updated()
	game.sync()
	if not verify(request.visible and m.war,"Blocked market warning"): return
	click(request.get_global_rect().get_center())
	await shot("aid-closed")
	deal=rations.panel.find_child("Buy9",true,false)
	if not verify(deal!=null and deal.disabled and deal.tooltip_text.contains("мир с Аккалой"),"Do not bypass a closed fair"): return
	var before: int=m.realm.gold
	click(deal.get_global_rect().get_center())
	verify(before==m.realm.gold and m.realm.livestock[9]==0,"Blocked purchase changed stock")

func account_cell(tag: String,expected: String) -> bool:
	var item: Label=game.budget_window.panel.find_child(tag,true,false)
	if not verify(item!=null and item.is_visible_in_tree(),"Missing sum "+tag): return false
	return verify(item.text==expected,"%s expected %s, found %s"%[tag,expected,item.text])

func account_click(tag: String) -> bool:
	var action: Button=game.budget_window.panel.find_child(tag,true,false)
	if not verify(action!=null and action.is_visible_in_tree() and not action.disabled,"Book action "+tag): return false
	click(action.get_global_rect().get_center())
	return true

func book_setup() -> void:
	game.session.restore_scene({})
	game.select(-1)
	game.orders.updated()
	game.sync()
	key(KEY_F3)

func books() -> void:
	start_khan()
	if not await hint(game.guide.CAMP): return
	guide_button("Dismiss")
	await process_frame
	var m: RefCounted=game.march
	var fiscal: Control=game.budget_window
	m.campaign(0)
	book_setup()
	await shot("book-entry")
	if not account_click("OpenBooks"): return
	await shot("first-coins")
	if not verify(fiscal.books.active and not fiscal.previous and fiscal.panel.find_child("Compare",true,false).disabled,"Opening projection"): return
	if not account_cell("Available","145") or not account_cell("Seasonupkeep","−8") or not account_cell("SeasonNet","−2"): return
	if not account_cell("Posted","—") or not account_cell("HistoryNet","—"): return
	key(KEY_PAGEDOWN)
	key(KEY_ESCAPE)
	if not verify(fiscal.visible and not fiscal.books.active,"Return to F3"): return
	key(KEY_F3)
	var h: RefCounted=m.realm
	if not verify(m.accords.act(m,"trade") and m.accords.act(m,"gift") and m.purchase(9,h.HORSE) and m.purchase(9,h.TENT),"Camp charges"): return
	if not verify(m.exchange(9,false) and h.lands.act(m,12,"gift") and h.lands.act(m,12,"trade"),"Sale and relay"): return
	m.end_season()
	h.livestock[9]=0
	h.provision=0
	m.end_season()
	var old: Dictionary=m.previous_budget.duplicate(true)
	h.owned=true
	m.forces.erase(2)
	book_setup()
	if not account_click("OpenBooks") or not account_click("Compare"): return
	await shot("last-receipts")
	if not account_cell("Historypurchases","−12") or not account_cell("Cashfair","+8"): return
	if not account_cell("Available",game.num(h.gold)) or not account_cell("HistoryNet",fiscal.signed_amount(h.seasonal_gold)): return
	if not verify(fiscal.previous and not fiscal.panel.find_child("Unassigned",true,false),"Full reconciliation"): return
	if not account_click("Districts"): return
	await shot("last-market")
	if not account_cell("Line9_3",fiscal.signed_amount(old.trade-old.freight.fee)) or not account_cell("Line9_5","−12"): return
	if not verify(fiscal.panel.find_child("Line9_3",true,false).tooltip_text.contains("Тараз → Аккала"),"Transit on prior route"): return
	if not account_click("Compare"): return
	await shot("new-market")
	if not account_cell("Line6_3","+6") or not account_cell("Line9_3","+3") or not account_cell("Sum3","+9"): return
	if not account_cell("Sum6",fiscal.signed_amount(fiscal.report.gold_delta)): return
	if not verify(fiscal.panel.find_child("Line6_3",true,false).tooltip_text.contains("Тараз → Аккала"),"Current route"): return
	if not account_click("Trips"): return
	if not verify(fiscal.contracts and not fiscal.books.active,"Contracts replace treasury"): return
	key(KEY_F3)
	if not account_click("OpenBooks"): return
	key(KEY_V)
	if not verify(fiscal.ranges and not fiscal.books.active,"Ranges replace treasury"): return
	key(KEY_ESCAPE)
	if not verify(m.previous_budget==old and not fiscal.visible,"Keep the old reports"): return

	var path:=OS.get_environment("GREAT_STEPPE_FIXTURES").path_join("valley-v13.json")
	var archive: RefCounted=game.session.saves
	var entry: Dictionary=archive.read_one(path)
	if not verify(not entry.has("error") and archive.State.restore(m,entry.state),"Read Windows alpha"): return
	book_setup()
	if not account_click("OpenBooks"): return
	await shot("v13-transfer")
	if not account_cell("Posted","+379") or not account_cell("HistoryNet","—") or not account_cell("Available","314"): return
	key(KEY_F3)
	if not verify(not fiscal.visible,"Close by F3"): return
	m.end_season()
	book_setup()
	if not account_click("OpenBooks"): return
	await shot("first-winter")
	if not account_cell("HistoryNet",fiscal.signed_amount(m.previous_budget.gold_delta)): return
	if not account_cell("Historytrade",fiscal.signed_amount(m.previous_budget.trade)): return
	key(KEY_F3)
	m.campaign(423)
	h=m.realm
	h.owned=true
	m.forces.erase(2)
	h.clan.joined=true
	h.clan.contact=true
	h.clan.loyalty=65
	h.provision=0
	for id: int in h.lands.seats:
		var seat: Dictionary=h.lands.seats[id]
		seat.known=true
		seat.attached=true
		seat.pledged=0
		seat.loyalty=65
		if id in [12,18,21]: h.livestock[id]=0
	m.Patrols.plunder(m,28,{"source":31})
	book_setup()
	await shot("many-states")
	if not account_click("OpenBooks") or not account_cell("Cashraids","−12"): return
	if not account_click("Districts"): return
	await shot("realm")
	if not verify(fiscal.report.sites.size()==14,"All holdings"): return
	if not account_cell("Sum6",fiscal.signed_amount(fiscal.report.income-fiscal.report.upkeep-fiscal.report.get("purchase_cost",0))): return
	if not account_click("BooksBack"): return
	if not verify(not fiscal.books.active and fiscal.visible,"Back via button"): return
	key(KEY_F3)
	m.campaign(192)
	m.realm.gold=0
	book_setup()
	if not account_cell("GoldNet","—"): return
	if not account_click("OpenBooks"): return
	await shot("unpaid")
	if not account_cell("Seasonunpaid","2") or not account_cell("SeasonNet","—") or not account_cell("Available","0"): return
	if not account_click("Districts"): return
	await shot("gap")
	if not account_cell("Sum6","−2"): return
	key(KEY_F3)
	verify(not fiscal.visible and not fiscal.books.active,"Closed")

func recovery() -> void:
	start_khan()
	if not await hint(game.guide.CAMP): return
	guide_button("Dismiss")
	await process_frame
	var m: RefCounted=game.march
	m.campaign(301)
	m.treaty(true)
	m.realm.occupied=true
	if not verify(m.peace(true),"Open district"): return
	m.realm.population[6]=0
	game.session.restore_scene({})
	game.select(6)
	game.orders.updated()
	game.sync()
	await shot("silent")
	if not verify(has_copy(game.hud,"Рынок закрыт   ·   0 / 100 жителей"),"Explain silent town"): return
	var fiscal: Control=game.budget_window
	var snapshot: Dictionary
	for i in 4:
		if not verify(m.season==i and m.realm.population[6]==25*i and m.realm.owned,"Families before season "+str(i)): return
		key(KEY_F3)
		await shot("recover-"+str(i))
		if not verify(fiscal.visible and has_copy(fiscal.panel,"Аккала   ·   Возвращение жителей   ·   %d / 100"%(25*(i+1))),"Settlement guide"): return
		if not verify(not fiscal.report.freight.open and fiscal.report.freight.toll==0 and fiscal.report.taxes==0,"No trade during recovery"): return
		if i==0:
			if not on_panel(fiscal.panel,"Путь"): return
			await shot("closed-market")
			if not verify(has_copy(fiscal.panel,"Рынок опустел"),"Why no caravan"): return
			if not verify(has_copy(fiscal.panel,"Для торговли нужны 100 жителей Аккалы. Обеспечьте продовольствие и защитите деревни."),"Action for deserted market"): return
		key(KEY_F3)
		advance_season()
		if game.turn_show.visible: key(KEY_SPACE)
		await process_frame
		if not verify(m.season==i+1 and m.realm.population[6]==25*(i+1),"25 new settlers"): return
		if i==1:
			key(KEY_F5)
			await process_frame
			snapshot=menu.saves.find(0)
			if not verify(snapshot.has("state") and snapshot.state.core.season==2 and snapshot.state.centres.population[6]==50,"Save a half-filled district"): return
		if i==2:
			var balances: Array=[m.realm.population[6],m.realm.gold,m.total(),m.realm.authority]
			key(KEY_F9)
			btn("Загрузить")
			await shot("halfway")
			if not verify(m.season==2 and m.realm.population[6]==50,"Restore half-filled district"): return
			advance_season()
			if game.turn_show.visible: key(KEY_SPACE)
			await process_frame
			if not verify([m.realm.population[6],m.realm.gold,m.total(),m.realm.authority]==balances,"Replay exact autumn after reload"): return
	key(KEY_F3)
	if not verify(fiscal.report.taxes==5 and fiscal.report.freight.open and fiscal.report.freight.toll==4,"Taxes after a full year"): return
	if not account_click("OpenBooks") or not account_click("Districts"): return
	await shot("reopened")
	if not account_cell("Line6_0","+5") or not account_cell("Line6_3","+4"): return
	if not account_click("Compare"): return
	await shot("previous-closure")
	if not account_cell("Line6_0","—") or not account_cell("Line6_3","—"): return
	key(KEY_F3)
	if not verify(not fiscal.visible and m.realm.population[6]==100,"No duplicate settlement"): return
	var seat: Dictionary=m.realm.lands.seats[12]
	seat.known=true
	seat.attached=true
	seat.loyalty=65
	seat.pledged=0
	m.realm.population[12]=3
	game.select(-1)
	game.land_window.open(12)
	await shot("empty-district")
	if not verify(game.diplomacy.visible and has_copy(game.diplomacy.gathering.panel,"Рынок закрыт до 100 жителей"),"District warning"): return
	key(KEY_ESCAPE)
	if not verify(not game.diplomacy.visible,"Council closed"): return
	key(KEY_F3)
	await shot("district-help")
	verify(has_copy(fiscal.panel,"Тараз   ·   Возвращение жителей   ·   28 / 100"),"Recovery in a district independent of the main market")

func winter_trial() -> void:
	# Recreate a legal winter state for a newcomer who avoided hunger.
	# Set only the campaign seed. All holdings, losses and income come from play.
	start_khan()
	if not await hint(game.guide.CAMP): return
	guide_button("Dismiss")
	await process_frame
	var m: RefCounted=game.march
	m.campaign(192)
	game.session.restore_scene({})
	game.select(9)
	game.orders.updated()
	game.sync()
	await process_frame
	if not on_panel(game.detail,"Найм") or not on_panel(game.detail,"18"): return
	await shot("trial-muster")
	if not verify(m.total()==900 and m.realm.gold==127,"Actual cavalry recruitment"): return
	game.select(-1)
	for i in 23:
		if m.court.pending:
			if not on_panel(game.court_window.panel,"Провозгласить ханом"): return
		advance_season()
		if game.turn_show.visible: key(KEY_SPACE)
		await process_frame
		if not verify(m.season==i+1 and not m.encounter and not m.previous_budget.crisis,"No earlier crisis at "+str(i)): return
	# Upgrade this historical single-camp winter at the decision point. The
	# original recruitment predates the new stock of equipment.
	m.politics.begin(m,100,100,192,true)
	game.orders.updated()
	game.sync()
	await shot("trial-start")
	var q: Dictionary=m.forecast()
	if not verify(m.realm.livestock[9]==139 and m.realm.gold==56 and q.sites[0].shortage==109 and q.gold_gap==0,"Isolated winter food shortage"): return
	if not verify(q.people_delta==-196 and q.troops_delta==-180 and q.authority_delta==-8,"Penalties before moving"): return
	key(KEY_F5)
	await process_frame
	var checkpoint: Dictionary=menu.saves.find(0)
	if not verify(checkpoint.has("state") and checkpoint.state.core.season==23,"Quicksave at the decision"): return
	var before:=FileAccess.get_file_as_bytes(menu.saves.path(0))
	print("Winter trial ",m.date()," authority ",m.realm.authority," people ",m.realm.population[9])
	advance_season()
	if game.turn_show.visible: key(KEY_SPACE)
	await shot("trial-loss")
	if not verify(m.season==24 and m.realm.population[9]==q.people and m.total()==720 and m.realm.authority==q.authority,"Apply forecast once"): return
	key(KEY_F3)
	if not on_panel(game.budget_window.panel,"Итоги сезона"): return
	await shot("trial-verdict")
	var page: Panel=game.budget_window.panel
	if not verify(has_copy(page,"Нехватка скота") and has_copy(page,"−109"),"Show deficit independently"): return
	var actual: Label=page.find_child("HerdNet9",true,false)
	if not verify(actual!=null and actual.text=="−139","Do not lose livestock below zero"): return
	key(KEY_ESCAPE)
	key(KEY_F9)
	btn("Загрузить")
	await shot("trial-resume")
	if not verify(m.season==23 and m.forecast()==q,"Exact winter reload"): return
	var request: Button=game.hud.find_child("FoodAid",false,false)
	if not verify(request!=null and request.visible,"Red stock alert"): return
	click(request.get_global_rect().get_center())
	await shot("trial-options")
	var deal: Button=game.budget_window.panel.find_child("Buy9",true,false)
	if not verify(deal!=null and not deal.disabled,"Open fair"): return
	click(deal.get_global_rect().get_center())
	if not verify(m.realm.gold==44 and not m.forecast().crisis,"Fair instead of losses"): return
	key(KEY_ESCAPE)
	advance_season()
	if game.turn_show.visible: key(KEY_SPACE)
	await shot("trial-spring")
	if not verify(m.season==24 and not m.previous_budget.crisis and m.total()==900,"Safe winter"): return
	if not verify(FileAccess.get_file_as_bytes(menu.saves.path(0))==before,"Checkpoint must not change"): return
	print("Trial spring ",m.realm.gold," gold, ",m.realm.population[9]," people, ",m.realm.livestock[9]," cattle, ",m.total()," troops, ",m.realm.authority," authority")
	# Emergency purchase in one home with a separate shortfall elsewhere.
	m.campaign(423)
	var h: RefCounted=m.realm
	h.owned=true
	m.forces.erase(2)
	h.population[6]=5200
	h.livestock[6]=0
	h.livestock[9]=0
	h.gold=12
	h.provision=0
	h.clan.joined=true
	h.clan.contact=true
	h.clan.loyalty=65
	h.livestock[10]=0
	h.last_fair[6]={"season":0,"buy":false}
	book_setup()
	await shot("trial-mixed")
	var mixed: Dictionary=game.budget_window.report
	if not verify(mixed.has("purchase_cost") and mixed.crisis and mixed.sites.size()==3,"Seven lines across three homes"): return
	for home: Dictionary in mixed.sites:
		if not account_cell("HerdNet"+str(home.id),game.budget_window.signed_amount(home.herd-h.livestock[home.id])): return
	key(KEY_F3)

func ended_controls(stopped: bool) -> bool:
	var hud: Control=game.resources
	if not verify(game.month_button is Label and game.month_button.mouse_filter==Control.MOUSE_FILTER_IGNORE,"Date displays time without a command"): return false
	var controls: Array=[game.orders.end_turn,game.orders.diplomacy_button,game.orders.lands_button]
	controls.append_array(hud.cells)
	for item: Button in controls:
		if not verify(item.disabled==stopped,"Action availability after defeat"): return false
		if not verify((item.mouse_default_cursor_shape==Control.CURSOR_POINTING_HAND)!=stopped,"Cursor for "+item.text): return false
		if not verify((item.tooltip_text=="Поход окончен")==stopped,"No pending orders in final tooltips"): return false
	if not verify(hud.commands.is_empty() and not hud.cells[3].visible,"No key hints or army total in the resource strip"): return false
	return true

func last_family() -> void:
	# Start from the same seed as the unattended wait-192 simulation. Do not
	# edit a single holding, crisis, election result, or stored record.
	start_khan()
	if not await hint(game.guide.CAMP): return
	guide_button("Dismiss")
	await process_frame
	var m: RefCounted=game.march
	m.campaign(192)
	m.politics.begin(m,100,100,192,true)
	menu.restore_scene({})
	game.select(-1)
	game.orders.updated()
	game.sync()
	var start:=directory.path_join("start-192")
	var desk: RefCounted=menu.Archives.new(start)
	if not verify(desk.store(0,m,menu.view_state()),"Store the real first season"): return
	var path: Dictionary={"width":size.x,"height":size.y}
	var codec: RefCounted=menu.Archives.Codec.new()
	record_trial=true
	var councils:=0
	for i in 128:
		if m.court.pending:
			councils+=1
			if not on_panel(game.court_window.panel,"Провозгласить ханом"): return
		advance_season()
		if game.turn_show.visible: key(KEY_SPACE)
		await process_frame
		if not verify(m.season==i+1 and not m.encounter and not m.realm.defeated,"Play to last family "+str(i+1)): return
		var state: Dictionary=menu.Archives.State.capture(m)
		var body: String=codec.write(state)
		if not verify(not state.is_empty() and not body.is_empty(),"Encode season "+str(i+1)): return
		trial_events.append({"turn":i+1,"gold":m.realm.gold,"campaign":body.sha256_text()})
	var plan: Dictionary=m.forecast()
	print("Last family ",m.date()," councils ",councils," people ",m.realm.population.get(9,0)," herd ",m.realm.livestock.get(9,0)," gold ",m.realm.gold," loss ",plan.people_delta)
	if not verify(m.realm.population[9]==1 and m.realm.livestock[9]==0 and plan.people_delta==-1,"Last resident at risk"): return
	record_trial=false
	path.season=m.season
	path.events=trial_events
	path.result=codec.write(menu.Archives.State.capture(m))
	trial_events=[]
	key(KEY_F5)
	await process_frame
	await shot("last-family")
	var quick:=FileAccess.get_file_as_bytes(menu.saves.path(0))
	if not verify(quick.size()>1000 and menu.saves.find(0).state.core.season==128,"Checkpoint before loss"): return
	var backup:=FileAccess.get_file_as_bytes(menu.saves.path(menu.Archives.AUTO_FIRST))
	record_trial=true
	for attempt in 2:
		advance_season()
		if game.turn_show.visible: key(KEY_SPACE)
		await process_frame
		if attempt==0: await shot("last-legend")
		if not verify(m.realm.defeated and game.orders.open_book and game.orders.chronicle.page==3 and not m.ending,"Show the end of this campaign"): return
		print("Defeat ",m.date()," season ",m.season," residents ",m.realm.total(m.realm.population)," crises ",m.ambitions.hunger)
		if not verify(m.ambitions.hunger==105 and has_copy(game.orders.journal,"105"),"The fatal shortage appears in the report"): return
		key(KEY_ESCAPE)
		await process_frame
		if not ended_controls(true): return
		if attempt==0:
			await shot("last-map")
			if not on_panel(game.detail,"Итоги"): return
			await process_frame
			if not verify(game.orders.open_book and game.orders.chronicle.page==3 and game.orders.chronicle.accolade==0,"Revisit the defeat report"): return
			key(KEY_ESCAPE)
			if not on_panel(game.detail,"Загрузить"): return
			await shot("last-read")
			if not verify(menu.visible and not menu.front and menu.mode==menu.READ,"Open the archive from the stopped map"): return
			key(KEY_ESCAPE)
			key(KEY_ESCAPE)
			await process_frame
			if not verify(not menu.visible and game.detail.is_visible_in_tree(),"Return to the stopped map"): return
		if not verify(not game.orders.open_book and game.month_button.text==m.date() and game.orders.end_turn.disabled,"Show the map with time stopped"): return
		advance_season()
		key(KEY_F5)
		await process_frame
		if not verify(m.season==129 and not m.ending and m.realm.defeated and not menu.visible,"No further season or save dialog"): return
		if not verify(FileAccess.get_file_as_bytes(menu.saves.path(0))==quick and FileAccess.get_file_as_bytes(menu.saves.path(menu.Archives.AUTO_FIRST))==backup,"Keep both manual and preceding automatic save"): return
		trial_events.append({"proof":"stopped"})
		if attempt==1:
			if not on_panel(game.detail,"Начать заново"): return
			await process_frame
			await shot("last-question")
			if not on_panel(game.question,"Отмена"): return
			await process_frame
			if not verify(m.realm.defeated and not game.orders.warning,"Cancel restart"): return
			if not on_panel(game.detail,"Начать заново"): return
			await process_frame
			if not on_panel(game.question,"Подтвердить"): return
			await process_frame
			if not verify(menu.mode==menu.REALMS and menu.visible,"Defeat opens the campaign selector"): return
			choose_khan()
			await process_frame
			await shot("last-restart")
			if not verify(not m.realm.defeated and m.season==0 and not game.orders.end_turn.disabled and m.guard+m.in_field()==800 and m.total()>800,"Restart with original force and attached holdings"): return
			advance_season()
			if game.turn_show.visible: key(KEY_SPACE)
			await process_frame
			if not verify(m.season==1 and not m.ending,"Playable restarted campaign"): return
			trial_events.append({"proof":"new"})
		key(KEY_F9)
		btn("Загрузить")
		await process_frame
		if not ended_controls(false): return
		if not verify(m.season==128 and not m.realm.defeated and m.forecast()==plan and not game.orders.end_turn.disabled,"Reload at the decision"): return
	var request: Button=game.hud.find_child("FoodAid",false,false)
	if not verify(request!=null and request.visible,"Stock alert available after recovery"): return
	click(request.get_global_rect().get_center())
	await process_frame
	await shot("last-aid")
	var buy: Button=game.budget_window.panel.find_child("Buy9",true,false)
	if not verify(buy!=null and not buy.disabled,"Buy food for the last household"): return
	click(buy.get_global_rect().get_center())
	key(KEY_ESCAPE)
	advance_season()
	if game.turn_show.visible: key(KEY_SPACE)
	await process_frame
	await shot("last-rescue")
	print("Rescue ",m.date()," residents ",m.realm.population.get(9,0)," herd ",m.realm.livestock.get(9,0)," gold ",m.realm.gold)
	if not verify(not m.realm.defeated and m.season==129 and m.realm.population[9]>0 and not m.previous_budget.crisis,"The alternative averts loss"): return
	if not verify(FileAccess.get_file_as_bytes(menu.saves.path(0))==quick,"Both attempts preserve the manual record"): return
	record_trial=false
	path.recovery=trial_events
	path.rescued=codec.write(menu.Archives.State.capture(m))
	var file:=FileAccess.open(start.path_join("inputs.json"),FileAccess.WRITE)
	if not verify(file!=null,"Create input recording"): return
	file.store_string(JSON.stringify(path))
	file.close()
	print("Recorded ",path.events.size()," reaching last family, ",path.recovery.size()," recovery steps")

func appointments() -> bool:
	var m: RefCounted=game.march
	var fiscal: Control=game.budget_window
	var councils: RefCounted=fiscal.towns
	book_setup()
	if not account_click("CityCouncils") or not account_click("Officers"): return false
	var previous: Dictionary=menu.saves.State.capture(m)
	if not verify(councils.officers and fiscal.panel.find_child("LocalCouncil",true,false).has_focus(),"Start with the local council"): return false
	for i in 3:
		var candidate: Button=fiscal.panel.find_child("Governor"+str(i),true,false)
		if not verify(not candidate.disabled,"Free candidate "+str(i)): return false
	if not account_click("Governor2"): return false
	await shot("governor")
	var leader: Button=fiscal.panel.find_child("Governor2",true,false)
	if not verify(m.leaders.posts=={6:2} and leader.has_focus() and leader.get_node("Post").text=="Управляет","Ermek receives a single city"): return false
	if not verify(fiscal.panel.find_child("Support",true,false).text=="65   →   72 / 100","Governor projection"): return false
	if not verify(m.realm.gold==previous.centres.gold and m.logbook.size()==previous.chronicle.size()+1,"Instant appointment, no fee"): return false
	if not account_click("Officers"): return false
	if not verify(fiscal.panel.find_child("Law1",true,false).get_node("Loyalty").text=="72","Tax comparison includes appointment"): return false
	await shot("town-command")
	key(KEY_ESCAPE)
	key(KEY_F5)
	await process_frame
	var state: Dictionary=menu.saves.find(0)
	if not verify(state.has("state") and state.state.leaders.posts=={6:2} and state.version==17,"Save office to disk"): return false
	key(KEY_F2)
	game.diplomacy.gathering.select_actor(6)
	await shot("town-embassy")
	if not verify(has_copy(game.diplomacy.gathering.panel,"Наместник   ·   Ермек"),"Embassy shows current governor"): return false
	key(KEY_ESCAPE)
	await process_frame
	game.orders.choose(1)
	await RenderingServer.frame_post_draw
	if not on_panel(game.detail,"Полководцы"): return false
	var card: Button=game.command_window.panel.find_child("Leader2",true,false)
	click(card.get_global_rect().get_center())
	await shot("governor-duty")
	if not verify(has_copy(game.command_window.panel,"Наместник · Аккала") and not m.appoint(2),"Governor unavailable in field"): return false
	card=game.command_window.panel.find_child("Leader0",true,false)
	click(card.get_global_rect().get_center())
	if not on_panel(game.command_window.panel,"Назначить"): return false
	if not verify(m.forces[1].leader==0,"Appoint Aibar in the field"): return false
	key(KEY_F3)
	if not account_click("CityCouncils") or not account_click("Officers"): return false
	if not verify(fiscal.panel.find_child("Governor0",true,false).disabled,"In the field"): return false
	if not account_click("Governor1") or not account_click("LocalCouncil"): return false
	if not verify(m.leaders.posts.is_empty() and m.chief_at(6).name==m.accords.governor,"Council reinstated"): return false
	key(KEY_ESCAPE)
	key(KEY_F9)
	btn("Загрузить")
	await process_frame
	if not verify(m.leaders.posts=={6:2} and m.forces[1].leader==-1 and m.post_force(6).leader==2,"Restore active office"): return false
	key(KEY_F3)
	if not account_click("CityCouncils") or not account_click("Officers"): return false
	if not verify(fiscal.panel.find_child("Governor2",true,false).has_focus(),"Restored focus"): return false
	key(KEY_ESCAPE)
	return true

func exposed_villages() -> bool:
	var m: RefCounted=game.march
	var fiscal: Control=game.budget_window
	m.campaign(771)
	m.accords.annex(m,true)
	m.sync_access()
	var seat: Dictionary=m.realm.lands.seats[15]
	seat.known=true
	seat.war=true
	var enemy: Dictionary=m.Patrols.deploy(m,seat)
	enemy.p=m.Villages.gates[7]
	book_setup()
	await shot("grain-shortfall")
	if not verify(has_copy(fiscal.panel,"Аккала   ·   Сарыбулак не поставляет зерно"),"F3 flags the interrupted supply"): return false
	if not account_click("CityCouncils"): return false
	await shot("raid-council")
	if not verify(has_copy(fiscal.panel,"Набег на деревни"),"One council penalty"): return false
	if not account_click("Raid7"): return false
	await create_timer(.72).timeout
	if not verify(game.map_text.selected==7 and has_copy(game.detail,"Враг у въезда   ·   поставок нет"),"Travel to the threatened supply"): return false
	await shot("farm-cut")
	if not on_panel(game.detail,"К городу   ·   Аккала"): return false
	if not verify(game.map_text.selected==6,"From farm to seat"): return false
	var family: Dictionary=m.realm.lands.seats[27]
	family.known=true
	family.war=true
	var second: Dictionary=m.Patrols.deploy(m,family)
	second.p=m.Villages.gates[8]
	book_setup()
	if not account_click("CityCouncils"): return false
	if not verify(fiscal.panel.find_child("Raid7",true,false)!=null,"Grain and workshop shortcuts available"): return false
	await shot("two-raids")
	if not account_click("Raid8"): return false
	await create_timer(.73).timeout
	if not verify(game.map_text.selected==8 and game.places.art.kilns[6].material_override==game.places.art.cold,"Kiln and selection after raid"): return false
	await shot("craft-cut")
	family.war=false
	seat.war=false
	game.select(8)
	await create_timer(.48).timeout
	if not verify(game.places.art.kilns[6].material_override!=game.places.art.cold,"Peace restores the fire"): return false
	await shot("craft-reopened")
	# Issue a normal right-click with an active banner on the map plaque.
	m.campaign(771)
	m.treaty(true)
	m.forces[1].p=Vector2(11,9)
	game.session.restore_scene({})
	game.select(7)
	await create_timer(.85).timeout
	game.orders.choose(1)
	await create_timer(.37).timeout
	var text: Control=game.map_text
	if not verify(text.targets.has(7),"Village label remains clickable"): return false
	var point: Vector2=text.targets[7].get_center()
	if not verify(game.orders.over_map(point) and game.orders.intent(point).get("target",-1)==7,"Mouse resolves the village entrance"): return false
	var down:=InputEventMouseButton.new()
	down.position=point
	down.button_index=MOUSE_BUTTON_RIGHT
	down.pressed=true
	root.push_input(down,true)
	await shot("raid-preview")
	if not verify(m.Villages.raider(m,7)<0 and game.orders.last_order.get("action","")==m.Villages.reason(7),"Preview has no economic effect"): return false
	down.pressed=false
	root.push_input(down,true)
	await create_timer(1.3).timeout
	if not verify(not m.encounter and m.Villages.raider(m,7)==1,"Mouse order interrupts actual delivery"): return false
	await shot("raid-arrived")
	game.select(7)
	await shot("raid-player")
	return verify(has_copy(game.detail,"Ваше войско перекрыло въезд"),"The village explains the order")

func city_governance() -> void:
	start_khan()
	if not await hint(game.guide.CAMP): return
	guide_button("Dismiss")
	await process_frame
	var m: RefCounted=game.march
	var fiscal: Control=game.budget_window
	var councils: RefCounted=fiscal.towns
	if not await exposed_villages(): return
	m.campaign(771)
	game.session.restore_scene({})
	game.select(-1)
	game.orders.updated()
	game.sync()
	key(KEY_F3)
	if not verify(not fiscal.panel.find_child("CityCouncils",true,false),"No tax button for a nomad"): return
	key(KEY_F3)
	m.campaign(771)
	m.rivals.start(m.Neighbours.TRADER,m.Neighbours.ENVOY)
	m.accords.annex(m,true)
	m.sync_access()
	m.politics.begin(m,100,100,771,true)
	book_setup()
	await shot("tax-entry")
	if not account_click("CityCouncils"): return
	await shot("voices")
	if not verify(councils.active==6 and not fiscal.previous and not fiscal.fair,"Opening council for Akkala"): return
	var initial: Dictionary=menu.saves.State.capture(m)
	for i in 3:
		var button: Button=fiscal.panel.find_child("Law"+str(i),true,false)
		if not verify(button!=null and not button.disabled,"Law "+str(i)): return
		var forecast: Dictionary=m.forecast(-1,true,{6:i-1})
		if not verify(button.get_node("Treasury").text==game.num(forecast.gold) and button.get_node("Tax").text==str(4+4*i),"Tax preview "+str(i)): return
		if not verify(button.get_node("Loyalty").text==str([79,69,55][i]),"Support projection"): return
	if not account_click("Law2"): return
	await shot("levy")
	if not verify(m.realm.tax_orders=={6:1} and fiscal.report.taxes==12 and m.realm.gold==145 and fiscal.panel.find_child("Law2",true,false).has_focus(),"Military levy selected once"): return
	if not account_click("BackToForecast") or not account_click("OpenBooks"): return
	if not account_cell("Seasontaxes","+12"): return
	key(KEY_ESCAPE)
	if not account_click("CityCouncils") or not account_click("Law1"): return
	if not verify(menu.saves.State.capture(m)==initial,"Free reversal before collection"): return
	if not on_panel(fiscal.panel,"К городу"): return
	await shot("city-council")
	if not verify(game.map_text.selected==6 and not fiscal.visible,"Select district"): return
	var opener: Button=game.detail.find_child("CouncilCard",true,false)
	if not verify(opener!=null and opener.is_visible_in_tree() and opener.text.contains("65"),"Loyalty on city card"): return
	click(opener.get_global_rect().get_center())
	if not verify(fiscal.visible and councils.active==6,"Open directly"): return
	key(KEY_F7)
	if not verify(councils.active<0 and fiscal.contracts,"Switch to contracts"): return
	key(KEY_F3)
	if not account_click("CityCouncils"): return
	key(KEY_V)
	if not verify(councils.active<0 and fiscal.ranges,"Switch to pastures"): return
	key(KEY_ESCAPE)
	if not await appointments(): return
	# Stress fixture with all cities, one weak incumbent and one empty market.
	var veteran: Dictionary=m.leaders.people[0]
	veteran.level=2
	veteran.art+=2
	veteran.xp=200
	veteran.battles=4
	veteran.wins=4
	for id: int in m.World.CAPITALS:
		var seat: Dictionary=m.realm.lands.seats[id]
		seat.known=true
		seat.attached=true
		seat.pledged=0
		seat.loyalty=32 if id==12 else 100
		if id==15: m.realm.population[id]=33
	book_setup()
	if not account_click("CityCouncils"): return
	key(KEY_PAGEUP)
	if not verify(councils.active==24,"Reverse page wrap"): return
	if not account_click("Town12"): return
	await shot("all-towns")
	if not verify(councils.active==12 and fiscal.panel.find_child("Law2",true,false).disabled,"No premature levy"): return
	if not account_click("Law0"): return
	key(KEY_PAGEDOWN)
	if not verify(councils.active==15 and fiscal.panel.find_child("Law2",true,false).disabled,"Closed market"): return
	if not account_click("Town24") or not account_click("Law2"): return
	if not account_click("Officers"): return
	if not verify(fiscal.panel.find_child("Governor2",true,false).disabled,"No second city for Ermek"): return
	if not account_click("Governor1"): return
	if not verify(m.leaders.posts=={6:2,24:1},"Two cities, two generals"): return
	key(KEY_PAGEUP)
	if not verify(councils.officers and councils.active==21 and fiscal.panel.find_child("LocalCouncil",true,false).has_focus(),"Keep appointment view when paging"): return
	await shot("several-governors")
	veteran.ready=m.season+2
	key(KEY_PAGEUP)
	if not verify(fiscal.panel.find_child("Governor0",true,false).disabled,"No appointments while recovering"): return
	await shot("governor-injury")
	veteran.erase("ready")
	if not account_click("Town24") or not account_click("Officers"): return
	if not verify(m.realm.tax_orders=={12:-1,24:1},"Independent tax policy"): return
	if not on_panel(fiscal.panel,"К городу"): return
	await shot("distant-card")
	if not verify(game.map_text.selected==24 and not fiscal.visible,"Travel to distant city"): return
	opener=game.detail.find_child("CouncilCard",true,false)
	if not verify(opener!=null and opener.text.contains("100"),"Three-digit city support"): return
	click(opener.get_global_rect().get_center())
	if not verify(councils.active==24 and fiscal.panel.find_child("Law2",true,false).has_focus(),"Keep prior choice on re-entry"): return
	key(KEY_ESCAPE)
	key(KEY_F6)
	game.diplomacy.gathering.select_actor(24)
	await shot("governor-seat")
	if not verify(has_copy(game.diplomacy.gathering.panel,"Наместник   ·   Сырым"),"Land council and city agree"): return
	key(KEY_ESCAPE)
	var enemy: Dictionary=m.realm.lands.seats[15]
	enemy.attached=false
	enemy.pledged=-1
	enemy.war=true
	enemy.motive=m.Patrols.CONQUEROR
	var invader: Dictionary=m.forces[m.spawn(m.realm.place(6),200,0,true)]
	invader.source=15
	m.realm.garrison=[]
	m.Occupation.capture(m,6,invader)
	book_setup()
	if not account_click("CityCouncils"): return
	await shot("suspended")
	if not verify(fiscal.panel.find_child("Officers",true,false).disabled and m.leaders.posts=={24:1},"No office under occupation"): return
	for i in 3:
		if not verify(fiscal.panel.find_child("Law"+str(i),true,false).disabled,"No orders during occupation"): return
	key(KEY_ESCAPE)
	# Reproduce the exact 123-season court simulation. No direct changes
	# to people, authority, food or soldiers after peaceful annexation.
	m.campaign(771)
	m.rivals.start(m.Neighbours.TRADER,m.Neighbours.ENVOY)
	m.accords.annex(m,true)
	m.court.act(m,"marry",3,0)
	for turn in 123:
		m.end_season()
		if m.court.pending: m.court.elect(m,m.court.ranking(m)[0].id)
		if not verify(m.season==turn+1 and not m.realm.defeated,"Advance to winter "+str(turn)): return
	game.session.restore_scene({})
	game.select(-1)
	game.orders.updated()
	game.sync()
	if not verify(m.Councils.danger(m)==6 and m.realm.population[9]==6 and m.Councils.guard(m,6)==40,"Winter 1495"): return
	key(KEY_F5)
	await process_frame
	if not verify(menu.saves.find(0).has("state"),"Save winter"): return
	await shot("council-warning")
	if not verify(game.orders.alert.visible and game.orders.city_alert==6 and game.orders.alert.text.contains("Город"),"Winter warning takes precedence"): return
	click(game.orders.alert.get_global_rect().get_center())
	if not verify(fiscal.visible and councils.active==6,"Warning opens correct city"): return
	await shot("about-to-leave")
	if not account_click("Law0"): return
	await shot("concession")
	if not verify(game.orders.city_alert==-1 and fiscal.report.taxes==4,"Peace at the right price"): return
	var projected: int=fiscal.report.gold
	key(KEY_ESCAPE)
	advance_season()
	if game.turn_show.visible: key(KEY_SPACE)
	await process_frame
	if not verify(m.season==124 and m.realm.owned and m.realm.gold==projected and m.realm.tax_orders=={6:-1},"Kept town"): return
	await shot("council-kept")
	key(KEY_F9)
	btn("Загрузить")
	await process_frame
	if not verify(m.season==123 and m.realm.owned and game.orders.city_alert==6 and m.realm.tax_orders.is_empty(),"Recover undecided winter"): return
	advance_season()
	if game.turn_show.visible: key(KEY_SPACE)
	await process_frame
	if not verify(m.season==124 and not m.realm.owned and m.realm.population[9]==5 and not m.realm.defeated,"Declined to intervene · season=%d owned=%s pop=%d defeated=%s pending=%s msg=%s"%[m.season,m.realm.owned,m.realm.population[9],m.realm.defeated,m.ending,m.message]): return
	await shot("council-left")
	key(KEY_F5)
	await process_frame
	var closed: Dictionary=menu.saves.find(0)
	if not verify(closed.get("version")==menu.saves.VERSION and closed.state.core.previous_budget.departed==6,"Record historical tax basis"): return
	key(KEY_F9)
	btn("Загрузить")
	await process_frame
	if not verify(m.season==124 and m.previous_budget.get("departed")==6,"Preserve the council in history"): return
	key(KEY_F3)
	verify(not fiscal.panel.find_child("CityCouncils",true,false) and councils.active<0,"No policy button after separation")
	if not on_panel(fiscal.panel,"Итоги сезона"): return
	await shot("council-history")
	verify(has_copy(fiscal.panel,"Аккала   ·   Совет вышел из ханства после расчёта"),"Explain population on historical summary")
	key(KEY_ESCAPE)
