extends RefCounted
## The selected line is from the report. A historical shipment must not be
## recomputed with a new garrison or a market that changed hands this season.
const March=preload("res://valley/march.gd")
const Crests=preload("res://valley/insignia.gd")
const Frontier=March.Frontier
const Markets=Frontier.Markets
const END=HORIZONTAL_ALIGNMENT_RIGHT
var game: Node
var menu: Control
var sim: March
var entries: Dictionary={}
var seats: Array=[]
var active:=-1

func setup(host: Control) -> void:
	menu=host
	sim=host.sim
	game=host.game

func start(prior: bool,id: int=-1) -> void:
	menu.previous=prior and not sim.previous_budget.is_empty()
	menu.report=sim.previous_budget if menu.previous else sim.forecast()
	seats=[]
	entries={}
	var danger:=-1
	for leg: Dictionary in menu.report.get("links",[]):
		seats.append(leg.id)
		entries[leg.id]=leg
		if danger<0 and leg.why: danger=leg.id
	if not menu.previous:
		for site: int in Frontier.SEATS:
			if site not in entries and not sim.realm.controls(site): seats.append(site)
	if id in seats: active=id
	elif danger>=0: active=danger
	elif seats: active=seats[0]
	else: active=-1
	menu.layout()

func move(step: int) -> void:
	if seats: choose(seats[posmod(seats.find(active)+step,seats.size())])

func choose(id: int) -> void:
	active=id
	menu.layout()

func locate() -> void:
	if menu.previous or active<0: return
	var route: Dictionary=entries.get(active,{})
	menu.close()
	if not route:
		game.select(active)
		return
	game.select(-1)
	game.route_mode=1
	game.orders.contract=active
	if route.why:
		game.view.preset(1)
		game.view.goal=route.where
		game.orders.tell(route.why+"   ·   F7")
	else:
		var rect:=Rect2(route.where,Vector2.ZERO)
		for p: Vector2 in route.line: rect=rect.expand(p)
		game.view.preset(2)
		game.view.goal=rect.get_center()
		game.view.zoom_goal=clampf(rect.size.length()*1.12+33.,74.,435.)
		game.orders.tell(Markets.name_of(active)+"   →   "+Markets.name_of(route.hub)+"   ·   Сделки в F7")
	game.sync()

func discuss() -> void:
	menu.close()
	game.land_window.open(March.Clauses.trade_partner(sim,active) if sim.politics.active else active)

static func position(pins: Control,p: Vector2) -> Vector2:
	return pins.size*(Vector2.ONE*.5+p/Vector2(680,450))

func paint(pins: Control) -> void:
	for id: int in seats:
		if id==active or not entries.has(id): continue
		line(pins,entries[id],false)
	if not menu.previous:
		for id: int in seats:
			var at:=position(pins,sim.realm.lands.gate(id))
			pins.draw_circle(at,6.4,game.DEEP)
			pins.draw_circle(at,4.1,game.GOLD if entries.has(id) else game.MILK)
			if id==active: pins.draw_arc(at,12.,0.,TAU,40,game.DEEP,2.4,true)
	if entries.has(active): line(pins,entries[active],true)

func line(pins: Control,leg: Dictionary,selected: bool) -> void:
	var path:=PackedVector2Array()
	for p: Vector2 in leg.line: path.append(position(pins,p))
	if path.size()>1:
		var tint: Color=Color("cc3d23") if leg.why else Color("17665d")
		pins.draw_polyline(path,Color(game.DEEP,.9 if selected else .35),7. if selected else 3.,true)
		pins.draw_polyline(path,Color(game.MILK if selected else tint,1. if selected else .55),4.6 if selected else 1.6,true)
		if selected:
			pins.draw_polyline(path,tint,2.5,true)
			pins.draw_circle(path[0],7.,game.DEEP)
			pins.draw_circle(path[0],4.7,game.GOLD)
			pins.draw_rect(Rect2(path[-1]-Vector2.ONE*7.,Vector2.ONE*14.),game.DEEP)
			pins.draw_rect(Rect2(path[-1]-Vector2.ONE*4.5,Vector2.ONE*9.),game.GREEN)
	if selected and (leg.enemy or (leg.why and leg.hub>=0)):
		var at:=position(pins,leg.where)
		pins.draw_circle(at,11.,game.DEEP)
		var highlight: Color=game.RED if leg.why else game.GREEN
		if leg.why:
			pins.draw_line(at-Vector2.ONE*5,at+Vector2.ONE*5,highlight,3.,true)
			pins.draw_line(at+Vector2(5,-5),at+Vector2(-5,5),highlight,3.,true)
		else:
			pins.draw_polyline(PackedVector2Array([at+Vector2(-6,-1),at+Vector2(-1,5),at+Vector2(7,-5)]),highlight,3.,true)

func info(host: Panel) -> void:
	var header:="Дальние рынки"
	var amount:=""
	var tint: Color=game.MUTED
	var text:=""
	var sub:=""
	if entries.has(active):
		var route: Dictionary=entries[active]
		header=Markets.name_of(active)+"   →   "+Markets.name_of(route.hub)
		amount="+%d золота"%route.amount if route.amount else ("Потеряно   ·   %d" if menu.previous else "Под угрозой   ·   %d")%route.face
		tint=game.GREEN if route.amount else game.RED
		var deliveries: int=route.deliveries-int(not menu.previous and route.amount>0)
		text="Поставок   ·   %d     /     Путь   ·   %d ОД без снега"%[deliveries,route.cost]
		sub="Дорога свободна. Выбран ближайший открытый рынок."
		if route.why: sub=route.why+". Проверьте дороги к рынку."
		if route.hub<0: sub="Нужны ставка на тракте или собственный город."
		if route.enemy:
			text="%s     /     Противник   %d     /     Защита   %d"%[route.why if route.why else "Путь защищён",route.enemy,route.guard]
			if route.why and not menu.previous:
				sub="Для защиты пути   ·   ещё %s в радиусе %d. Прогноз при удержании ПКМ."%[March.Count.say(route.enemy-route.guard,March.Count.TROOPS),int(Markets.ESCORT_RADIUS)]
			else: sub="Для защиты нужны равные силы в радиусе %d от засады."%int(Markets.ESCORT_RADIUS)
	elif active>=0:
		var land:=sim.realm.lands
		var s: Dictionary=land.seats[active]
		header=Markets.name_of(active)
		amount="До +%d золота"%Markets.price(s)
		tint=game.GOLD
		text="Отношения   ·   %d     /     Нужно 25 для торговли"%s.standing if s.known else "Нужна встреча с правителем"
		sub=land.error(sim,active,"trade") if s.known else "Отправьте послов или подведите войско к воротам."
		if s.known and s.standing<25 and not s.war: sub="Подарок на совете земель улучшит отношения с правителем."
		if sim.politics.active and March.Clauses.contacts(sim,active):
			text="Отношение к нам   ·   %+d"%sim.politics.attitude(active,sim.politics.office)
			sub=March.Clauses.availability(sim,"trade",sim.politics.office,active)
			if not sub: sub="Предложите обмен в переговорах. Цена зависит от условий договора."
		if not sub: sub="Можно заключить договор. Поставки начнутся в этом сезоне."
	else:
		text="Договоров с дальними землями нет."
		sub="Сведения о прежних рейсах доступны после заключения договора."
	game.label(host,header,396,503,436,42,23,game.MILK,game.bold)
	game.label(host,amount,826,509,232,34,19,tint,game.strong,END)
	game.label(host,text,396,553,665,30,17,game.TEXT,game.strong)
	game.label(host,sub,396,589,670,31,16,game.MUTED)

func choose_guard() -> void:
	if menu.previous: return
	var leg: Dictionary=entries.get(active,{})
	var id:=Markets.reinforcement(sim,leg)
	if id<0: return
	menu.close()
	game.orders.choose(id)
	game.route_mode=1
	game.orders.contract=active
	game.view.preset(1)
	game.view.goal=leg.where
	game.sync()
	game.orders.updated("Удерживайте ПКМ в круге охраны. Красный маршрут означает бой.")

func show_raider(id: int) -> void:
	if menu.previous or id<0: return
	menu.close()
	if id==March.Homes.CITY: game.foreign_affairs(id)
	else: game.land_window.open(id)

func actions(host: Panel,leg: Dictionary) -> void:
	var raid: Dictionary=sim.forces.get(leg.blocked_by,{})
	var source:=int(raid.get("source",-1))
	var available:=Markets.reinforcement(sim,leg)
	var hint:="Свободных войск в поле нет. Выведите отряд из охраны или измените прежний приказ."
	if available>=0:
		var unit: Dictionary=sim.forces[available]
		hint="Войско №%d   ·   %s. Укажите место правой кнопкой мыши."%[available,March.Count.say(March.number(unit),March.Count.TROOPS)]
	game.button(host,"Переговоры",249,666,175,49,discuss,"dip","flat","Торговый партнёр   ·   "+Markets.name_of(active))
	game.button(host,"К противнику",436,666,178,49,show_raider.bind(source),"","flat","Условия мира   ·   "+Markets.name_of(source),source<0)
	game.button(host,"На карте",626,666,166,49,locate,"map","flat","Показать место засады")
	var pick: Button=game.button(host,"Выбрать войско",804,666,259,49,choose_guard,"flag","gold",hint,available<0)
	pick.name="EscortChoice"

func totals(host: Panel) -> void:
	var summary:=Markets.tally(entries.values())
	if not summary.total:
		game.label(host,"Нет договоров",448,21,175,47,17,game.MUTED,game.strong)
		return
	game.art(host,Crests.plates[Crests.GOLD],437,22,38,38)
	game.label(host,"+%d из %d"%[summary.amount,summary.face],484,9,142,36,21,game.GREEN if summary.amount else game.RED,game.strong)
	game.label(host,"Рейсы   %d из %d"%[summary.opened,summary.total],484,43,142,26,15,game.MUTED,game.strong)

func layout() -> void:
	var host: Panel=menu.panel
	game.art(host,game.BADGE,23,16,57,57)
	game.label(host,menu.report.date.to_upper()+"    /    "+("ИТОГИ СЕЗОНА" if menu.previous else "ПРОГНОЗ"),96,11,338,25,14,game.GOLD,game.strong)
	game.label(host,"Караванные пути",94,32,338,43,28,game.MILK,game.bold)
	totals(host)
	game.button(host,"К прогнозу" if menu.previous else "Итоги сезона",632,22,177,43,start.bind(not menu.previous,active),"book","flat","Сравнить с прошлым сезоном",sim.previous_budget.is_empty())
	game.button(host,"Путь Шу",820,22,181,43,menu.select_tab.bind(menu.previous,false,true),"trade","flat")
	game.button(host,"",1019,22,44,43,menu.close,"close","flat","На карту   ·   Esc")
	game.ornament(host,24,88,1040)
	game.stripe(host,369,108,1,512,game.LINE)
	game.label(host,"ПАРТНЁРЫ   /   PGUP   PGDN",26,103,320,31,14,game.GOLD,game.strong)
	for i in seats.size():
		var id: int=seats[i]
		var b: Button=game.button(host,"",23,141+i*44,326,40,choose.bind(id),"","active" if active==id else "flat")
		b.set_meta("leg",id)
		var leg: Dictionary=entries.get(id,{})
		var status: String="Без сделки"
		var tint: Color=game.MUTED
		if leg:
			status="+%d"%leg.amount if leg.amount>0 else ("Срыв  ·  %d" if menu.previous else "Риск  ·  %d")%leg.face
			tint=game.GREEN if leg.amount else game.RED
		game.art(b,Crests.plates[Crests.landmark(id)],5,2,36,36)
		game.label(b,Markets.name_of(id),47,2,145,36,18,game.MILK,game.strong)
		game.label(b,status,185,2,125,36,16,tint,game.strong,END)
		if id==active: b.grab_focus()
	var map: Panel=game.panel(host,392,109,672,375,game.DARK,game.GOLD,4)
	var paper:=ColorRect.new()
	paper.position=Vector2(4,4)
	paper.size=Vector2(664,367)
	paper.material=game.land_window.material_map
	map.add_child(paper)
	var pins:=Control.new()
	pins.size=paper.size
	paper.add_child(pins)
	pins.draw.connect(paint.bind(pins))
	game.panel(paper,12,12,340,33,Color("0d2424d9"),game.DIM,3)
	var guarded: bool=entries.has(active) and entries[active].enemy>0 and not entries[active].why
	game.label(paper,"●   Партнёр       ■   Рынок       "+("✓   Охрана" if guarded else "×   Угроза"),22,12,322,33,15,game.MILK,game.strong)
	info(host)
	game.ornament(host,24,638,1040)
	game.button(host,"Хозяйство   F3",24,666,213,49,menu.select_tab.bind(menu.previous),"gold","flat")
	if menu.previous:
		game.label(host,"Путь и доход на момент расчёта сезона.",276,668,757,46,18,game.GOLD)
	elif entries.get(active,{}).get("blocked_by",-1)>=0:
		actions(host,entries[active])
	else:
		game.label(host,"До перемещения соседей",259,666,319,48,16,game.TEXT)
		game.button(host,"Переговоры",586,666,209,49,discuss,"dip","flat","Открыть совет земель",active<0)
		game.button(host,"На карте",815,666,247,49,locate,"map","gold","Показать путь или место засады",active<0)
