extends RefCounted
## Goals live in the chronicle. The campaign only pauses for a chosen victory
## or the loss of the last free household, never for a progress notification.
const March=preload("res://valley/march.gd")
const Crests=preload("res://valley/insignia.gd")
const Art=preload("res://valley/paintings.gd")
const Goals=March.Ambitions
const P=March.Sovereignty
const Faces=preload("res://valley/dignitaries.gd")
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
	if sim.politics.personal:
		personal_card()
		return
	var a:=sim.ambitions
	var info: String="Обе цели учитываются. Можно играть без цели или сменить её в любой момент."
	if a.chosen: info="Выбрано  ·  "+Goals.NAMES[a.chosen]+". После победы поход можно продолжить."
	if sim.realm.defeated: info="Ханство распалось. Сохранённые итоги прошлых лет доступны для просмотра."
	show_goal(Goals.OATH,24)
	show_goal(Goals.TRADE,528)
	game.label(panel,info,24,635,757,44,17,game.MUTED)

func personal_card() -> void:
	var p:=sim.politics
	var goal:=p.title_of_goal()
	var a:=sim.ambitions
	var clan:=P.tribe(p.office)
	var won:=a.earned.has(Goals.ROLE)
	var tracked:=a.chosen==Goals.ROLE
	var portrait: Panel=game.panel(panel,25,103,280,493,game.DARK,game.LINE,6)
	Faces.figure(game,portrait,p.office,10,12,260,393)
	game.ornament(portrait,16,404,248)
	game.label(portrait,p.leader(sim,p.office),10,412,260,39,22,game.MILK,game.bold,CENTER)
	game.label(portrait,P.rank_of(p.office)+"   ·   "+P.title(p.office),9,451,262,32,16,game.GOLD,game.strong,CENTER)
	var box: Panel=game.panel(panel,319,103,695,493,game.DARK,game.GOLD if won or tracked else game.LINE,6)
	game.label(box,goal,23,15,643,52,31,game.MILK,game.bold)
	host.chronicle.paragraph(box,P.objective(p.origin())+".",24,72,645,72,20)
	var now:=p.progress
	var count:=4
	var lines: Array
	var help: String
	if p.local:
		var s: Dictionary=sim.realm.lands.seats[p.office]
		if clan:
			var feed:=p.winter_feed(sim)
			lines=[["Семьи сменили стоянку","Да" if p.mandate.moved else "Ещё нет",p.mandate.moved],
				["Зимовка с запасом корма","Летний луг" if s.summer else game.num(feed),not s.summer and feed>0],
				["Преданность рода","%d / 55"%s.loyalty,s.loyalty>=55]]
			count=3
			now=0
			for entry: Array in lines: now+=int(entry[2])
			help="Через знамя выберите «Перекочёвка». До зимы вернитесь на зимнюю стоянку. Весной у семей не должно быть голода."
		else:
			var level: int=p.mandate.level+1
			lines=[["Уровень города","%d / %d"%[s.level,level],s.level>=level],
				["Поддержка совета","%d / 55"%s.loyalty,s.loyalty>=55],
				["Сезонов без перебоев","%d / 4"%p.progress,p.progress>=4]]
			help="Расширьте город. В течение четырёх сезонов удерживайте обе деревни и поддержку совета. Не допускайте голода или оккупации."
	elif p.origin()==P.MOGHUL:
		var n:=p.tribes(sim)
		lines=[["Подвластные роды","%d / 3"%n,n>=3],["Сезонов вместе","%d / 4"%p.progress,p.progress>=4],
			["Правитель",sim.court.title,true]]
		help="Начните с переговоров с самостоятельным родом в F2. Защита и дары укрепляют доверие. Предложите присягу, затем удержите три рода вместе весь год."
	else:
		var n:=p.trade_count(sim)
		var open:=sim.realm.controls(15) and 15 not in sim.realm.lands.holds
		lines=[["Город Сыгнак","Свободен" if open else "Утрачен",open],["Торговые договоры","%d / 2"%n,n>=2],
			["Смена хана",sim.calendar(sim.court.accession if sim.court.decisions else sim.court.next_spring),sim.court.decisions>0]]
		count=4
		now=int(open)+mini(2,n)+int(sim.court.decisions>0)
		help="В F2 найдите двух внешних партнёров для торговли. Сохраните город и договоры после выборов. Первый итог подводится в новом сезоне."
	for i in 3:
		var entry: Array=lines[i]
		game.label(box,entry[0],25,145+i*40,398,37,18,game.TEXT,game.strong)
		game.label(box,entry[1],420,145+i*40,249,37,18,game.GREEN if entry[2] else game.GOLD,game.strong,RIGHT)
		game.stripe(box,25,183+i*40,644,1,game.LINE)
	game.stripe(box,25,277,644,5,game.DIM)
	if now or won: game.stripe(box,25,277,644*(1. if won else minf(1.,float(now)/count)),5,game.GOLD)
	host.chronicle.paragraph(box,help if not won else "Цель достигнута в сезоне «"+sim.calendar(p.won)+"». Итог сохранён, даже если условия изменятся.",24,299,647,103,18)
	var label: String="Посмотреть итог" if won else ("Не отслеживать" if tracked else "Выбрать цель")
	game.button(box,label,23,421,647,51,switch_to.bind(Goals.ROLE),"book" if won else "flag","active" if won or tracked else "flat","",not won and sim.realm.defeated).set_meta("pursue",Goals.ROLE)
	game.label(panel,"Цель этой роли выполнена." if won else "Положение меняется каждый сезон. После победы поход можно продолжить.",24,635,760,44,17,game.MUTED)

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

func credit(t: Dictionary,lost: bool) -> String:
	var p:=sim.politics
	var name: String=t.get("holder","")
	if lost and p.active: name=p.leader(sim,p.office)
	if p.local:
		if not name: name=P.rank_of(p.office)
		return name+"  ·  "+P.title(p.office)
	if not name: name=sim.court.princes[t.ruler].name
	return "Хан "+name

func finish(tag: int) -> void:
	panel=host.journal
	var a:=sim.ambitions
	var lost:=tag==0
	var t: Dictionary=a.totals(sim) if lost else a.earned[tag]
	var heading: String="Ханство распалось" if lost else Goals.NAMES[tag]
	if tag==Goals.ROLE: heading=sim.politics.title_of_goal()
	if lost and sim.politics.local: heading="Владение утрачено"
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
	game.label(panel,sim.calendar(t.season)+"    /    "+credit(t,lost),37,138,580,36,21,game.MILK,game.strong).name="ResultHolder"
	game.button(panel,"",973,19,44,43,host.book,"close","flat","К карте   ·   Esc").grab_focus()
	var body: String="Все свободные кочевья и города утрачены. Даже если в поле остались воины, им больше некуда вернуться."
	if tag==Goals.OATH:
		var clans:=PackedStringArray()
		for id: int in t.clans: clans.append(family(id))
		body="Смена хана и новая зима позади. Старшины вновь собрались у одной ставки. Верность сохранили "+", ".join(clans)+"."
	elif tag==Goals.TRADE:
		body="Два года по дорогам шли караваны. Город "+Markets.name_of(t.city)+" и ханская ставка снабжали свои семьи и войска во все восемь сезонов."
	elif tag==Goals.ROLE:
		var p:=sim.politics
		if p.origin()==P.MOGHUL: body="Три рода провели год под одним знаменем. За властью Могулистана теперь стоят и их семьи, и их воины."
		elif p.origin()==P.STEPPE: body="Хан сменился. Сыгнак остался у вашей державы, и договоры с двумя торговыми партнёрами продолжают действовать."
		elif P.tribe(p.office): body="Род "+P.title(p.office)+" встретил весну на зимовке с запасом корма. Семьи сохранили верность своему главе."
		else: body="Город "+P.title(p.office)+" вырос. Весь год из деревень шли припасы, а за решениями главы стоял совет горожан."
	elif sim.politics.local:
		var office:=sim.politics.office
		if not P.tribe(office) and sim.politics.owner(office)!=sim.politics.state:
			body="Город %s перешёл под власть державы «%s». "%[P.title(office),P.title(sim.politics.owner(office))]+sim.politics.loss_reason()
		elif not P.tribe(office): body=sim.politics.loss_reason()+" Ваше правление окончено."
		else: body="У рода "+P.title(office)+" не осталось свободного владения, в котором могли бы поселиться семьи."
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
