extends RefCounted
## One draft for the whole menu. Audio previews are live, window changes
## require confirmation and cancellation never replaces the old file.
const Profile=preload("res://valley/preferences.gd")
const Screen=preload("res://valley/presentation.gd")
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
const RIGHT=HORIZONTAL_ALIGNMENT_RIGHT
const W:=1008
const H:=722
const INTERVAL:=15000
const TABS:=["Изображение","Звук","Камера и ход","Клавиши"]
const CAMERA:=["pan","turn","zoom","invert_zoom","invert_tilt","calm","fast_turns"]
const VIDEO:=["mode","resolution","vsync","fps","shadows","antialias"]
const SOUND:=["Mix","Music","Ambience","SFX","UI","background"]
var menu: Control
var game: Node
var profile: Profile
var screen: Screen
var panel: Panel
var draft: Dictionary={}
var tab:=0
var page:=0
var capture:=""
var conflict:=""
var new_key:=KEY_NONE
var waiting:=0
var remaining: Label
var message:=""
var values: Dictionary={}
var chosen:=""
var apply: Button

func begin(owner_menu: Control) -> void:
	menu=owner_menu
	game=menu.game
	profile=game.preferences
	screen=game.presentation
	draft=profile.data.duplicate(true)
	message=profile.message
	capture=""
	conflict=""
	chosen=""
	tab=0
	page=0
	waiting=0
	menu.page(menu.SETTINGS)

func refresh() -> void:
	menu.layout()

func back() -> void:
	if waiting:
		rollback()
	elif capture:
		capture=""
		conflict=""
		message=""
		refresh()
	else:
		screen.audio(profile.data)
		draft={}
		menu.page(menu.HOME)

func switch_to(idx: int) -> void:
	tab=idx
	chosen=""
	message=""
	game.sounds.play("page")
	refresh()

func tick() -> void:
	if waiting<=0: return
	var left:=waiting-Time.get_ticks_msec()
	if left<=0:
		rollback()
	elif is_instance_valid(remaining):
		remaining.text="Возврат через %d с"%ceili(left/1000.)

func rollback() -> void:
	waiting=0
	screen.undo(menu.get_window())
	for name: String in ["mode","resolution"]: draft[name]=profile.data[name]
	message="Прежний режим экрана восстановлен."
	refresh()

func save() -> void:
	if not waiting and Screen.changed(profile.data,draft):
		waiting=Time.get_ticks_msec()+INTERVAL
		screen.trial(menu.get_window(),draft)
		refresh()
		return
	if not profile.accept(draft):
		if waiting: rollback()
		message=profile.message
		refresh()
		return
	screen.base={}
	waiting=0
	screen.graphics(game,profile.data)
	screen.audio(profile.data)
	profile.use_keyboard()
	draft={}
	menu.page(menu.HOME)
	game.layout()
	game.sounds.play("save")

func defaults() -> void:
	var base:=Profile.defaults()
	if tab==3: draft.bindings=base.bindings
	else:
		for name: String in [VIDEO,SOUND,CAMERA][tab]:
			draft[name]=base[name]
		if tab==1: screen.audio(draft)
	message="Стандартные значения на этой вкладке. Сохраните для применения."
	chosen=""
	refresh()

func preview(value: float,name: String) -> void:
	draft[name]=roundi(value)
	values[name].text="%d %%"%value
	if name in SOUND: screen.audio(draft)
	if is_instance_valid(apply):
		apply.disabled=profile.locked or draft==profile.data
		apply.mouse_default_cursor_shape=Control.CURSOR_FORBIDDEN if apply.disabled else Control.CURSOR_POINTING_HAND
		panel.get_node("Back").text="Назад" if draft==profile.data else "Отмена"

func step(name: String,delta: int) -> void:
	var maximum: int=Profile.FIELDS[name][2]
	var next:=wrapi(int(draft[name])+delta,0,maximum+1)
	choose(name,next)

func choose(name: String,value: Variant) -> void:
	draft[name]=value
	if name in SOUND: screen.audio(draft)
	chosen=name
	message=""
	refresh()

func listen(name: String) -> void:
	capture=name
	conflict=""
	message=""
	refresh()

func receive(event: InputEventKey) -> void:
	if not event.pressed or event.echo: return
	new_key=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
	if new_key==KEY_ESCAPE:
		back()
		return
	if not Profile.allowed(new_key) or event.ctrl_pressed or event.alt_pressed or event.meta_pressed or event.shift_pressed:
		message="Нужна одна клавиша. Подойдут буквы, цифры, F1–F12 или пробел."
	elif Profile.rebind(draft,capture,new_key):
		chosen=capture
		capture=""
		message=""
		game.sounds.play("tap")
	else:
		conflict=draft.bindings.find_key(new_key)
		message=""
	refresh()

func exchange() -> void:
	if not conflict or not Profile.rebind(draft,capture,new_key,true): return
	chosen=capture
	capture=""
	conflict=""
	message=""
	refresh()

func draw() -> void:
	values.clear()
	if waiting:
		confirmation()
		return
	if capture:
		key_dialog()
		return
	menu.frame(W,H,"ВЕЛИКАЯ СТЕПЬ","Настройки")
	panel=menu.panel
	if tab==3:
		var label: String="Клавиши   %d / 2"%(page+1)
		game.button(panel,label,W-321,24,218,47,flip,"","flat","Следующая страница")
	for idx in TABS.size():
		var btn: Button=game.button(panel,TABS[idx],32+idx*238,110,230,47,switch_to.bind(idx),"","active" if idx==tab else "flat")
		if idx==tab and not chosen: btn.grab_focus()
	match tab:
		0: video()
		1: sound()
		2: camera()
		3: keyboard()
	if profile.locked: message=Profile.FUTURE
	if message: game.label(panel,message,34,577,W-68,34,16,game.GOLD,game.strong,CENTER)
	game.ornament(panel,32,619,W-64)
	game.button(panel,"По умолчанию",32,642,200,51,defaults,"","flat","Сбросить только эту вкладку")
	game.button(panel,"Назад" if draft==profile.data else "Отмена",510,642,198,51,back,"","flat","Вернуться без изменений   ·   Esc").name="Back"
	apply=game.button(panel,"Сохранить",719,642,257,51,save,"","gold","Применить все вкладки",profile.locked or draft==profile.data)
	apply.name="Apply"

func hint(line: String) -> void:
	if not message and not profile.locked: game.label(panel,line,33,577,W-66,34,16,game.MUTED,game.sans,CENTER)

func heading(title: String,y: float) -> void:
	game.label(panel,title,42,y,360,43,18,game.TEXT,game.strong)

func row(name: String,title: String,y: float,choices: Array,disabled:=false) -> void:
	heading(title,y)
	var n:=choices.size()
	var width:=floori((548.-(n-1)*6)/n)
	for idx in n:
		var value: Variant=idx if draft[name] is int else bool(idx)
		var picked: bool=draft[name]==value
		var btn: Button=game.button(panel,choices[idx],426+(width+6)*idx,y,width,43,choose.bind(name,value),"","active" if picked else "flat","",disabled)
		btn.name=name+str(idx)
		if picked and name==chosen: btn.grab_focus()

func cycle(name: String,title: String,y: float,value: String,disabled:=false) -> void:
	heading(title,y)
	var left: Button=game.button(panel,"−",426,y,56,43,step.bind(name,-1),"","flat","Предыдущее значение",disabled)
	var btn: Button=game.button(panel,value,488,y,424,43,step.bind(name,1),"","flat","Следующее значение",disabled)
	var right: Button=game.button(panel,"+",918,y,56,43,step.bind(name,1),"","flat","Следующее значение",disabled)
	left.name=name+"Prev"
	right.name=name+"Next"
	btn.name=name
	if name==chosen: btn.grab_focus()

func video() -> void:
	row("mode","Режим экрана",183,["Окно","Развернуть","Полный экран"])
	var dims: Vector2i=Profile.RESOLUTIONS[draft.resolution]
	var wanted:=Screen.fit(Screen.area(menu.get_window()).size,dims)
	var label:="Авто" if not draft.resolution else "%d × %d"%[dims.x,dims.y]
	if draft.mode!=0: label="По размеру экрана"
	elif not draft.resolution: label+="   ·   %d × %d"%[wanted.x,wanted.y]
	elif dims!=wanted: label+="    →    %d × %d"%[wanted.x,wanted.y]
	cycle("resolution","Размер окна",248,label,draft.mode!=0)
	row("vsync","Вертикальная синхронизация",313,["Выкл.","Вкл."])
	cycle("fps","Частота кадров",378,("%d кадров/с"%Profile.CAPS[draft.fps]) if draft.fps else "Без ограничения")
	row("shadows","Тени",443,["Выкл.","Средние","Высокие"])
	row("antialias","Сглаживание",508,["Выкл.","MSAA 2×","MSAA 4×","MSAA 8×"])
	hint("Если новый размер окна не подойдёт, через 15 секунд вернётся прежний.")

func sound() -> void:
	var y:=183
	for name: String in Profile.TARGETS:
		slider(name,Profile.TARGETS[name],y)
		y+=65
	row("background","Звук в фоновом режиме",508,["Выкл.","Вкл."])
	hint("Изменения слышны сразу. Нажмите Esc, чтобы вернуться к прежней громкости.")

func camera() -> void:
	slider("pan","Скорость камеры",176)
	slider("turn","Чувствительность поворота",232)
	slider("zoom","Чувствительность колеса",288)
	row("invert_zoom","Направление колеса",344,["Обычное","Обратное"])
	row("invert_tilt","Наклон средней кнопкой",400,["Обычный","Обратный"])
	row("calm","Переходы камеры",456,["Плавные","Мгновенные"])
	row("fast_turns","Ходы соседей",512,["Показать","Пропустить"])
	hint("При пропуске решения соседей остаются в летописи. Перед боем ход остановится.")

func knob(light: bool) -> Texture2D:
	var thumb:=GradientTexture2D.new()
	thumb.width=24
	thumb.height=24
	thumb.fill=GradientTexture2D.FILL_RADIAL
	thumb.fill_from=Vector2(.5,.5)
	thumb.fill_to=Vector2(1.,.5)
	thumb.gradient=Gradient.new()
	thumb.gradient.offsets=PackedFloat32Array([0.,.38,.44,.61,.70,.80,.88,.95])
	var gold: Color=game.MILK if light else game.GOLD
	thumb.gradient.colors=PackedColorArray([gold,gold,game.DEEP,game.DEEP,gold,gold,game.DEEP,Color("0c1d2000")])
	return thumb

func slider(name: String,title: String,y: float) -> void:
	heading(title,y)
	var item:=HSlider.new()
	item.name=name
	item.min_value=Profile.FIELDS[name][1]
	item.max_value=Profile.FIELDS[name][2]
	item.step=1
	item.value=draft[name]
	item.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	item.tooltip_text=title
	item.add_theme_stylebox_override("slider",game.box(Color("253739"),game.DIM,3))
	item.add_theme_stylebox_override("grabber_area",game.box(Color("c39558"),game.LINE,3))
	item.add_theme_stylebox_override("grabber_area_highlight",game.box(game.GOLD,game.GOLD,3))
	item.add_theme_icon_override("grabber",knob(false))
	item.add_theme_icon_override("grabber_highlight",knob(true))
	item.add_theme_stylebox_override("focus",game.box(Color.TRANSPARENT,game.GOLD,4))
	game.place(item,panel,424,y+5,460,34)
	values[name]=game.label(panel,"%d %%"%draft[name],887,y,83,43,18,game.GOLD,game.strong,RIGHT)
	item.value_changed.connect(preview.bind(name))
	item.drag_ended.connect(release.bind(name))

func release(changed: bool,name: String) -> void:
	if changed and name in SOUND: game.sounds.play("horse" if name=="SFX" else "tap")

func flip() -> void:
	page=1-page
	switch_to(3)

func keyboard() -> void:
	var names:=Profile.COMMANDS.keys()
	for i in 16:
		var index:=page*16+i
		if index>=names.size(): break
		var name: String=names[index]
		var x:=39+480*(i/8)
		var y:=177+48*(i%8)
		game.label(panel,Profile.COMMANDS[name][1],x,y,302,41,17,game.TEXT,game.strong)
		var btn: Button=game.button(panel,"",x+316,y,136,41,listen.bind(name),"","active" if name==chosen else "flat","Задать клавишу")
		btn.text=Profile.key_name(draft.bindings[name])
		btn.name="Key_"+name
		btn.set_meta("title",Profile.COMMANDS[name][1])
		if chosen==name: btn.grab_focus()
	if page==1:
		game.label(panel,"Ускорение камеры",519,513,295,41,17,game.MUTED)
		game.label(panel,"Shift",835,513,136,41,17,game.MUTED,game.strong,CENTER)
	hint("Выберите клавишу для замены. Сочетания с Shift, Alt и Ctrl зарезервированы.")

func key_dialog() -> void:
	menu.frame(688,350,"НАЗНАЧЕНИЕ КЛАВИШИ",Profile.COMMANDS[capture][1])
	panel=menu.panel
	if not conflict:
		game.label(panel,"Нажмите новую клавишу",25,110,638,45,23,game.TEXT,game.strong,CENTER)
		var current: Label=game.label(panel,"",26,159,636,45,22,game.GOLD,game.bold,CENTER)
		current.text="Сейчас     "+Profile.key_name(draft.bindings[capture])
		var note: String=message if message else "Учитывается положение клавиши в английской раскладке."
		game.label(panel,note,21,210,646,39,16,game.RED if message else game.MUTED,game.sans,CENTER)
		game.button(panel,"Отмена",207,272,274,51,back,"","flat","Esc")
	else:
		game.label(panel,"Клавиша занята. Поменять назначения местами?",28,111,632,43,19,game.TEXT,game.strong)
		for i in 2:
			var name: String=conflict if i else capture
			var second: String=capture if i else conflict
			game.label(panel,Profile.COMMANDS[name][1],29,158+43*i,372,42,18,game.TEXT)
			var item: Label=game.label(panel,"",418,158+43*i,235,42,18,game.GOLD,game.strong,RIGHT)
			item.text=Profile.key_name(draft.bindings[name])+"    →    "+Profile.key_name(draft.bindings[second])
		game.button(panel,"Отмена",28,272,272,51,back,"","flat","Esc").grab_focus()
		game.button(panel,"Поменять местами",317,272,343,51,exchange,"","gold")

func confirmation() -> void:
	menu.frame(620,325,"ИЗОБРАЖЕНИЕ","Оставить режим экрана?")
	panel=menu.panel
	var window:=menu.get_window()
	var current: String=["Окно","Развёрнутое окно","Полный экран"][draft.mode]
	game.label(panel,"%s    ·    %d × %d"%[current,window.size.x,window.size.y],23,111,574,47,22,game.TEXT,game.strong,CENTER)
	remaining=game.label(panel,"",24,162,572,43,19,game.GOLD,game.strong,CENTER)
	game.button(panel,"Вернуть",26,243,233,51,rollback,"","flat","Esc").grab_focus()
	game.button(panel,"Оставить",274,243,320,51,save,"","gold")
	tick()
