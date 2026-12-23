extends RefCounted
## This guide observes play, never spends movement, chooses a contract or
## advances time. Only the current hint belongs to a save's optional view.
const March=preload("res://valley/march.gd")
const Homes=March.Homes
const Fields=Homes.Grazing
enum { OFF, CAMP, SURVEY, FOLD, MARCH, PITCH, ACCOUNTS, TROOPS, ORDER, NEIGHBOURS, GOALS, SEASON, FINISH }
const WIDTH:=339
const STEPS:=11
const OFFICE_LESSONS:=[CAMP,SURVEY,FOLD,ACCOUNTS,TROOPS,ORDER,NEIGHBOURS,GOALS,SEASON,FINISH]
var game: Node
var m: March
var step:=OFF
var box: Panel
var printed: Array=[]
var dismissed:=false
var first_turn:=0

func layout(root: Node) -> void:
	game=root
	m=game.march
	printed=[]
	box=game.panel(game.hud,20,102,WIDTH,240,Color("0d2426fc"),game.LINE,6)
	box.name="FirstYear"
	box.hide()

func restore(saved: Variant=OFF) -> void:
	step=saved if saved is int and saved>=CAMP and saved<=FINISH else OFF
	if m.politics.personal and step in [MARCH,PITCH]: step=ACCOUNTS
	first_turn=m.season
	printed=[]
	box.hide()

func start() -> void:
	dismissed=false
	restore(CAMP if m.politics.personal else ACCOUNTS if m.realm.lost_camp else MARCH if m.realm.packed else CAMP)

func stop() -> void:
	dismissed=true
	restore()

func skip() -> void:
	if step==FINISH: stop()
	elif step in [FOLD,MARCH,PITCH]: step=ACCOUNTS
	elif step: step+=1

func ordered(actor: int) -> void:
	if actor>0 and step in [TROOPS,ORDER]: step=NEIGHBOURS

func observe() -> void:
	var r:=m.realm
	if m.politics.personal and step<=FOLD:
		if step==CAMP and game.banner.active: step=SURVEY
		elif step==SURVEY and game.map_text.selected==home_id(): step=FOLD
		elif step==FOLD:
			if m.politics.local:
				if game.banner.active or game.budget_window.visible or game.diplomacy.visible: step=ACCOUNTS
			elif game.court_window.visible or game.diplomacy.visible: step=ACCOUNTS
		return
	if step<=PITCH and r.lost_camp: step=ACCOUNTS
	if step<=FOLD and r.packed: step=MARCH
	if step in [MARCH,PITCH] and not r.packed: step=ACCOUNTS
	match step:
		CAMP:
			if game.map_text.selected==Homes.CAMP: step=SURVEY
		SURVEY:
			if game.budget_window.visible and game.budget_window.ranges: step=FOLD
		MARCH:
			if r.camp!=Homes.START and (printed.is_empty() or m.generation!=printed[1]) and not m.pitch_reason(): step=PITCH
		PITCH:
			if (printed.is_empty() or m.generation!=printed[1]) and m.pitch_reason(): step=MARCH
		ACCOUNTS:
			if game.budget_window.visible and not game.budget_window.ranges and not game.budget_window.contracts: step=TROOPS
		TROOPS:
			if m.selected>0 and m.own(): step=ORDER
		NEIGHBOURS:
			if game.diplomacy.visible or game.land_window.visible: step=GOALS
		GOALS:
			if game.orders.open_book and game.orders.chronicle.page==2: step=SEASON
		SEASON:
			if m.season>first_turn: step=FINISH

func tick() -> void:
	if not step or game.session.visible: return
	if m.realm.defeated:
		stop()
		return
	var busy: bool=m.encounter or m.ending or m.meetings or m.court.pending
	if not busy: observe()
	box.visible=not (busy or game.hidden_ui or game.banner.active or game.map_tools.opened or game.court_window.visible or game.turn_show.visible
		or game.land_window.visible or game.command_window.visible or game.budget_window.visible
		or game.diplomacy.visible or game.help.visible or game.orders.open_book or game.orders.warning)
	if not box.visible: return
	var right: bool=game.detail.visible
	box.position.x=game.hud.size.x-WIDTH-20 if right else 20.
	box.position.y=102.
	if right:
		for b: Button in [game.orders.visitor,game.orders.goal,game.banner.news]:
			if b.visible: box.position.y=maxf(box.position.y,b.position.y+b.size.y+11.)
	var key: Array=[step,m.generation,m.season,m.selected,game.map_text.selected,m.realm.lock_turn,m.realm.camp,m.realm.packed,game.orders.center_card.page]
	if key==printed: return
	printed=key
	draw_step()

func camp() -> void:
	if m.realm.lost_camp: return
	if m.realm.packed:
		game.orders.choose(0,true)
		return
	game.select(Homes.CAMP)

func pasture() -> void:
	if not m.realm.packed: return
	game.orders.choose(0)
	game.map_text.selected=Fields.handle(1)
	game.map_text.show_names=true
	game.view.preset(1)
	game.view.goal=Fields.centers[1]
	game.sync()

func lesson(heading: String,body: String,button: String,fn: Callable) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	var index:=OFFICE_LESSONS.find(step)+1 if m.politics.personal else step
	var count:=OFFICE_LESSONS.size()-1 if m.politics.personal else STEPS
	var guide: String="ПЕРВЫЙ ГОД    /    %02d ИЗ %d"%[index,count] if step<FINISH else "ПЕРВЫЙ ГОД    /    ИТОГ"
	game.label(box,guide,17,8,263,26,14,game.GOLD,game.strong)
	var cancel: Button=game.button(box,"",WIDTH-44,6,38,34,stop,"close","bare","Убрать подсказки   ·   Вернуть через F1")
	cancel.name="Dismiss"
	var title: Label=game.label(box,heading,17,39,WIDTH-34,35,21,game.MILK,game.bold)
	if game.bold.get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,21).x>WIDTH-34:
		title.add_theme_font_size_override("font_size",18)
	var desc: Label=game.label(box,body,17,80,WIDTH-34,100,17,game.TEXT)
	desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	desc.clip_text=false
	desc.size.y=ceilf(desc.get_minimum_size().y)+4.
	var y:=ceilf(desc.position.y+desc.size.y)+14.
	box.size.y=y+54.
	var go: Button=game.button(box,button,15,y,196,40,fn,"","active")
	go.name="Go"
	var next: Button=game.button(box,"Готово" if step==FINISH else "Дальше",219,y,105,40,skip,"","bare","Закрыть подсказки" if step==FINISH else "Пропустить совет")
	next.name="Skip"

func home_id() -> int:
	if m.politics.local: return m.politics.office
	if m.politics.origin()==m.Sovereignty.STEPPE and m.realm.controls(15): return 15
	return m.realm.support()

func office_lesson() -> void:
	var p:=m.politics
	match step:
		CAMP:
			var text: String=p.title(p.office)+". "+("У вас своя казна и свои отряды. Мир и войну решает хан." if p.local else "Вы отвечаете за казну, договоры и судьбу всех владений.")
			lesson("Кто правит",text+" Откройте сводку у портрета слева вверху.","Сводка",game.banner.open)
		SURVEY:
			var home:=home_id()
			var name: String="Орда" if home==Homes.CAMP else p.title(home)
			lesson("Ваши владения",name+". Выберите владение на карте. В карточке видны местные запасы и войско. Отдельно можно открыть найм и проверить цену отряда.","Показать",game.select.bind(home))
		FOLD:
			if p.local and p.tribe(p.office):
				lesson("Дорога к зимовке","В своей сводке выберите «Перекочёвка». Сравните летние и зимние угодья. Оставьте время на обратный путь и корм к весне.","Полномочия   ·   F4",game.banner.open)
			elif p.local:
				lesson("Горожане и совет","Откройте городской совет и сравните налог с поддержкой. Верните подвоз из обеих деревень и накопите золото на расширение.","Совет города",game.budget_window.open_councils.bind(p.office))
			elif p.origin()==m.Sovereignty.MOGHUL:
				lesson("Кочевья Семиречья","Нужен ещё один род. В F2 выберите независимый род, проверьте его отношение и условия присяги. Предложите защиту.","Дипломатия   ·   F2",game.diplomacy.open)
			else:
				lesson("Рынки Сыгнака","Откройте совет знати. До смены хана нужно найти два рынка и сохранить Сыгнак. В сводке у портрета указана дата совета.","Совет знати   ·   F4",game.court_window.open)
		NEIGHBOURS:
			lesson("Условия договора","Выберите партнёра на карте F2. Предложите товар, запросите плату и проверьте шанс согласия. Можно вернуться из подтверждения без затрат.","Дипломатия   ·   F2",game.diplomacy.open)
		GOALS:
			lesson(p.title_of_goal(),p.objective(p.origin())+". Откройте цели похода (J), чтобы проверить условия победы.","Цели похода   ·   J",game.orders.book.bind(2))
		FINISH:
			lesson("После первого сезона","Сверьте прогноз с итогами в F3. Следите за письмами у сводки и сроками договоров в F2. В справке есть словарь и глава о переговорах.","Справка   ·   F1",game.toggle_help)

func draw_step() -> void:
	var r:=m.realm
	if m.politics.personal and step in [CAMP,SURVEY,FOLD,NEIGHBOURS,GOALS,FINISH]:
		office_lesson()
		return
	match step:
		CAMP:
			lesson("Найдите ставку","Белые юрты под бирюзовым знаменем — дом вашего народа. Нажмите левой кнопкой на юрты или на подпись ставки.", "Показать Орду",camp)
		SURVEY:
			lesson("Корм для стада","На одном лугу трава не успеет отрасти к зиме. Откройте «Выпас» (V) и сравните Открытый луг с Жайлау. Обратите внимание на цену пути.","Пастбища   ·   V",game.budget_window.plan_ranges)
		FOLD:
			if r.lock_turn==m.season:
				lesson("Стоянка до смены сезона","Найм, стройка и разбивка лагеря удерживают Орду на месте. Нажмите «Завершить сезон» или пропустите переезд.","К ставке",camp)
			else:
				lesson("Дайте лугу отдохнуть","Выберите Орду и нажмите «Свернуть ставку». Семьи, охрана и постройки поедут вместе. Попробуйте перевести обоз на Жайлау.","К ставке",camp)
		MARCH: march_hint()
		PITCH:
			var name: String=Fields.names[r.pasture(r.camp)]
			var left:=("%.1f"%March.left(m.forces[0])).replace(".",",")
			lesson("Место для юрт","%s. Осталось %s ОД. Выберите обоз и нажмите «Разбить лагерь». Стоянка стоит 10 ОД и завершает движение Орды в этом сезоне."%[name,left],"К обозу",camp)
		ACCOUNTS:
			var delta: int=m.forecast().herd_delta
			var change: String="не изменится" if delta==0 else ("вырастет на " if delta>0 else "уменьшится на ")+game.num(absi(delta))
			lesson("Чем проживём зиму","К концу сезона поголовье "+change+". Откройте хозяйство (F3). Сопоставьте прирост с расходом на жителей и войско.","Хозяйство   ·   F3",game.budget_window.open)
		TROOPS:
			lesson("Войско в поле","Выберите свой отряд. Нажатие Q перебирает войска. В карточке видны люди и командир каждого отряда.","Войска   ·   Q",game.orders.cycle)
		ORDER:
			lesson("Отдайте приказ","Зажмите правую кнопку на свободной земле. Светлая область — ход этого сезона, пунктир — путь на будущее. Отпустите для перехода.","Войска   ·   Q",game.orders.cycle)
		NEIGHBOURS:
			lesson("Соседи у моста","Красно-золотые штрихи у моста означают закрытую границу. В F2 узнайте условия торговли и прохода через Аккалу. Для зимовки нужен ещё и выпас.","Переговоры   ·   F2",game.diplomacy.open)
		GOALS:
			lesson("Какой будет степь","В летописи (J) есть два пути. Можно объединять роды или держать торговую дорогу через города. Обе цели учитываются и без выбора.","Цели похода   ·   J",game.orders.book.bind(2))
		SEASON:
			lesson("Смена сезона","Нажмите «Завершить сезон» или выберите кнопку клавишей T и нажмите Enter. Соседи ходят по очереди. Пробел пропускает показ.","Летопись   ·   B",game.orders.book)
		FINISH:
			lesson("Перед морозами","Перед морозами проверьте корм на выпасе. Укрытие снижает потери. В хозяйстве можно купить скот. Справка (F1) всегда под рукой.","Справка   ·   F1",game.toggle_help)

func march_hint() -> void:
	var u: Dictionary=m.forces[0]
	var why:=m.pitch_reason()
	if March.left(u)<10.:
		lesson("Стоянка в новом сезоне","Обозу не хватает 10 ОД на лагерь. Смена сезона вернёт очки движения. Пока Орда в пути, стадо расходует запасы.","К обозу",camp)
	elif u.plan:
		lesson("Дальний переход","После смены сезона можно пересмотреть пунктирный маршрут. Орда продолжит путь при следующем завершении сезона.","К обозу",camp)
	elif why and m.realm.camp!=Homes.START:
		lesson("Проверьте место",why+". Зажмите правую кнопку на свободном пастбище. До перехода убедитесь, что сможете поставить лагерь.","Пастбища   ·   V",game.budget_window.plan_ranges)
	elif m.season>0 and m.realm.camp.distance_to(Fields.centers[1])>36.:
		lesson("Выберите пастбище","В «Выпасе» (V) найдите ближайшее разрешённое пастбище. При удержании правой кнопки проверьте маршрут. Оставьте на лагерь 10 ОД.","Пастбища   ·   V",game.budget_window.plan_ranges)
	else:
		lesson("Путь на Жайлау","Удерживайте правую кнопку на подписи «Жайлау». Если останется хотя бы 10 ОД на лагерь, отпустите. Для отмены нажмите Esc до отпускания.","К Жайлау",pasture)
