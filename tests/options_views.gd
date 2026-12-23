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
	if "--return-options" in args: await returning()
	else: await setup()
	await game.sounds.drain()
	print("Options ",checks," checks, process ",OS.get_process_id())
	print("Options captures complete, failed ",failed)
	quit(1 if failed else 0)

func shot(tag: String) -> void:
	await create_timer(.38).timeout
	await RenderingServer.frame_post_draw
	var frame:=root.get_texture().get_image()
	var file:=directory.path_join("v800-"+tag+suffix+".png")
	verify(frame.get_size()==size and frame.save_png(file)==OK,"Missing or incorrect "+tag)
	print(tag," ",frame.get_size()," labels ",menu.mode," time ",Time.get_ticks_msec())

func key(code: Key) -> void:
	for down in [true,false]:
		var item:=InputEventKey.new()
		item.physical_keycode=code
		item.keycode=code
		item.pressed=down
		root.push_input(item,true)

func click(point: Vector2,which: MouseButton=MOUSE_BUTTON_LEFT) -> void:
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
	btn("Новый поход")
	await shot("custom")
	key(KEY_T)
	if not verify(game.march.season==0 and not game.turn_show.visible,"Old binding inactive"): return
	key(KEY_F3)
	verify(not game.budget_window.visible and game.resources.cells[0].tooltip_text.contains("Z"),"Old economy key removed")
	key(KEY_Z)
	verify(game.budget_window.visible,"New economy shortcut")
	key(KEY_ESCAPE)
	verify(game.buttons[0].text=="X   Вблизи","Current shortcut in HUD")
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
	key(KEY_A)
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
	key(KEY_T)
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
