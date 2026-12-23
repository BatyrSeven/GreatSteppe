extends RefCounted
## Goals live in the chronicle. The campaign only pauses for a chosen victory
## or the loss of the last free household, never for a progress notification.
const March=preload("res://valley/march.gd")
const Crests=preload("res://valley/insignia.gd")
const Art=preload("res://valley/paintings.gd")
const Goals=March.Ambitions
const Markets=March.Frontier.Markets
const RIGHT:=HORIZONTAL_ALIGNMENT_RIGHT
const CENTER:=HORIZONTAL_ALIGNMENT_CENTER
var host: Control
var game: Node
var sim: March
var panel: Panel

func _init(o: Control) -> void:
	host=o
	game=o.game
	sim=o.sim

func switch_to(tag: int) -> void:
	if tag in sim.ambitions.earned:
		host.chronicle.result(tag)
		return
	if sim.ambitions.track(sim,0 if sim.ambitions.chosen==tag else tag):
		game.sounds.play("accord")
		host.updated()
		host.chronicle.show(2)

static func family(id: int) -> String:
	return "Бозтау" if id==10 else March.Frontier.name_of(id)

func cards() -> void:
	panel=host.journal
	var a:=sim.ambitions
	var info: String="Обе цели учитываются. Можно играть без цели или сменить её в любой момент."
	if a.chosen: info="Выбрано  ·  "+Goals.NAMES[a.chosen]+". После победы поход можно продолжить."
	if sim.realm.defeated: info="Ханство распалось. Сохранённые итоги прошлых лет доступны для просмотра."
	show_goal(Goals.OATH,24)
	show_goal(Goals.TRADE,528)
	game.label(panel,info,24,635,757,44,17,game.MUTED)

func show_goal(tag: int,x: int) -> void:
	var a:=sim.ambitions
	var done: bool=a.earned.has(tag)
	var selected:=a.chosen==tag
	var first:=tag==Goals.OATH
	var box: Panel=game.panel(panel,x,104,488,494,game.DARK,game.GOLD if done or selected else game.DIM,5)
	game.art(box,Art.HORIZONS[0 if first else 1],2,2,484,92)
	game.stripe(box,2,94,484,2,game.LINE)
	game.label(box,Goals.NAMES[tag],18,101,445,42,27,game.MILK,game.bold)
	if first: nomads(box)
	else: trade(box)
	var text: String="Посмотреть итог" if done else ("Не отслеживать" if selected else "Выбрать цель")
	var hint: String="Победа   ·   "+sim.calendar(a.earned[tag].season) if done else ("Эта цель отмечена на карте" if selected else "Отметить на карте")
	game.button(box,text,17,429,454,48,switch_to.bind(tag),"book" if done else "flag","active" if done or selected else "",hint,not done and sim.realm.defeated).set_meta("pursue",tag)

func detail(box: Panel,y: int,left: String,right: String,good: bool) -> void:
	game.label(box,left,18,y,286,33,17,game.TEXT,game.strong)
	game.label(box,right,292,y,177,33,17,game.GREEN if good else game.GOLD,game.strong,RIGHT)
	game.stripe(box,18,y+34,450,1,game.DIM)

func bar(box: Panel,n: int,limit: int) -> void:
	game.stripe(box,18,349,450,5,game.DIM)
	if n: game.stripe(box,18,349,450*minf(1.,float(n)/limit),5,game.GOLD)

func nomads(box: Panel) -> void:
	host.chronicle.paragraph(box,"Три рода должны добровольно присягнуть и сохранить преданность от 55 весь год до выборов хана и год после них.",18,148,450,89,17)
	var council:=sim.court
	var cohort:=sim.ambitions.cohort(sim)
	var bound:=0
	for id: int in Goals.CLANS:
		if Goals.trusted(sim,id): bound+=1
	var after:=council.decisions>0 and sim.season<=council.accession+Goals.YEAR
	var date:=council.accession if after else council.next_spring
	detail(box,239,"Доверяют хану",str(bound)+" / 3",bound>=3)
	detail(box,275,"Смена хана",sim.calendar(date),after)
	detail(box,311,"Сохраняют присягу",str(cohort.size())+" / 3",cohort.size()>=3)
	bar(box,cohort.size(),3)
	var message: String="Послы и дары в F2 и F6. Соберите три присяги к сезону «%s»."%sim.calendar(date-4)
	if after and cohort.size()<3: message="К следующему совету заново соберите три присяги. Выборы — "+sim.calendar(council.next_spring)+"."
	elif cohort.size()>=3:
		message="Берегите доверие до весны %d года. Голоса полководцев видны во дворе  ·  F4."%(1465+floori(date/4.)+1)
	elif date-sim.season<4: message="До этой смены хана мало времени. Готовьте роды к следующему совету."
	host.chronicle.paragraph(box,message,18,365,450,56,16)

func trade(box: Panel) -> void:
	var q:=sim.forecast()
	var seat:=Goals.city(sim)
	var level:=Goals.rank(sim,seat)
	var roads:=Goals.roads(q)
	host.chronicle.paragraph(box,"Сохраните ставку и развитый город. Два года без голода, долгов и перекрытий на Шу, с поставками от трёх дальних партнёров.",18,148,450,89,17)
	detail(box,239,"Город   ·   уровень 6",Markets.name_of(seat)+"   "+str(level) if seat>=0 else "Нет города",level>=6)
	detail(box,275,"Действующие пути   ·   F7",str(roads)+" / 3",roads>=3)
	detail(box,311,"Сезонов подряд",str(sim.ambitions.streak)+" / 8",sim.ambitions.streak>=8)
	bar(box,sim.ambitions.streak,8)
	var why:=Goals.obstacle(sim,q)
	var advice: String="Прогноз на сезон благоприятный. Проверьте фактические поставки в F7."
	if why: advice="Сейчас помешает выполнить цель\n"+why
	if seat<0: advice="Присоедините округ. Совет Аккалы рассмотрит мирный договор после четырёх рейсов  ·  F2."
	host.chronicle.paragraph(box,advice,18,365,450,56,16)

func leave() -> void:
	host.book()
	game.session.open(game.session.READ)

func finish(tag: int) -> void:
	panel=host.journal
	var a:=sim.ambitions
	var lost:=tag==0
	var t: Dictionary=a.totals(sim) if lost else a.earned[tag]
	var heading: String="Ханство распалось" if lost else Goals.NAMES[tag]
	var caption: String="КОНЕЦ ПОХОДА" if lost else "ЦЕЛЬ ДОСТИГНУТА"
	game.art(panel,Art.HORIZONS[2 if lost else 1 if tag==Goals.TRADE else 0],2,2,1036,200)
	var shade:=GradientTexture2D.new()
	shade.gradient=Gradient.new()
	shade.gradient.colors=PackedColorArray([Color("061819fc"),Color("061819db"),Color("06181900")])
	shade.gradient.offsets=PackedFloat32Array([0.,.39,.81])
	game.art(panel,shade,2,2,1036,201).stretch_mode=TextureRect.STRETCH_SCALE
	game.stripe(panel,2,202,1036,2,game.LINE)
	game.label(panel,caption,37,31,500,36,18,game.GOLD,game.strong)
	game.label(panel,heading,35,66,616,66,39,game.MILK,game.bold)
	game.label(panel,sim.calendar(t.season)+"    /    "+sim.court.princes[t.ruler].name,37,138,580,36,21,game.MILK,game.strong)
	game.button(panel,"",973,19,44,43,host.book,"close","flat","К карте   ·   Esc").grab_focus()
	var body: String="Все свободные кочевья и города утрачены. Даже если в поле остались воины, им больше некуда вернуться."
	if tag==Goals.OATH:
		var clans:=PackedStringArray()
		for id: int in t.clans: clans.append(family(id))
		body="Смена хана и новая зима позади. Старшины вновь собрались у одной ставки. Верность сохранили "+", ".join(clans)+"."
	elif tag==Goals.TRADE:
		body="Два года по дорогам шли караваны. Город "+Markets.name_of(t.city)+" и ханская ставка снабжали свои семьи и войска во все восемь сезонов."
	elif sim.realm.captive: body="Ханская ставка попала в плен. Не осталось свободных кочевий или городов, способных принять войско."
	elif sim.realm.lost_camp and sim.previous_budget.get("crisis",false): body="Ханство потеряло последнее свободное хозяйство после кризиса снабжения. Оставшиеся войска разошлись."
	host.chronicle.paragraph(panel,body,37,229,960,82,21)
	game.ornament(panel,33,323,974)
	var names:=["Жители","Стада","Войско","Казна","Пережито зим","Кризисы","Доход с торговли","Смены хана","Сражения","Победы","Погибло наших","Погибло врагов"]
	var values: Array=[t.people,t.herd,t.troops,t.gold,t.winters,t.hunger,t.trade,t.elections,t.battles,t.wins,t.losses,t.killed]
	if t.battles==0:
		names.resize(8)
		game.stripe(panel,37,510,966,54,game.DARK)
		game.art(panel,Crests.plates[Crests.PEOPLE],50,518,38,38)
		game.label(panel,"Поход прошёл без сражений. Наибольшее число жителей за это время — %s."%game.num(t.peak),97,510,878,54,18,game.MILK,game.strong)
	for i in names.size():
		var x:=37+244*(i%4)
		var y:=343+78*floori(i/4.)
		game.label(panel,names[i],x,y,221,27,16,game.MUTED,game.strong)
		game.label(panel,game.num(values[i]),x,y+25,221,44,26,game.MILK,game.bold)
	game.stripe(panel,35,585,970,1,game.DIM)
	if lost:
		game.button(panel,"К карте",35,616,181,52,host.book,"map","flat")
		game.button(panel,"Новый поход",457,616,243,52,host.confirm.bind("reset"),"load","flat")
		game.button(panel,"Загрузить поход",715,616,289,52,leave,"book","gold")
	else:
		var hint: String="Итог этого сезона останется в летописи."
		if a.began: hint="Статистика кампании с сезона «"+sim.calendar(a.began)+"»."
		game.label(panel,hint,36,616,531,52,17,game.MUTED)
		game.button(panel,"К целям",572,616,153,52,host.chronicle.show.bind(2),"flag","flat")
		game.button(panel,"Продолжить",738,616,266,52,host.book,"next","gold")
