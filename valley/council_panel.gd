extends RefCounted
## A live tax comparison. No previews are written to campaign history.
const March=preload("res://valley/march.gd")
const C=March.Councils
const Crests=preload("res://valley/insignia.gd")
const Scenes=preload("res://valley/paintings.gd")
const END=HORIZONTAL_ALIGNMENT_RIGHT
const MID=HORIZONTAL_ALIGNMENT_CENTER
var host: Control
var game: Node
var sim: March
var active:=-1
var list: Array[int]=[]

func setup(menu: Control) -> void:
	host=menu
	game=host.game
	sim=host.sim

func start(id: int) -> void:
	list=C.owned(sim.realm)
	var risk:=C.danger(sim)
	if id not in list: id=risk if risk>=0 else list[0]
	choose(id)

func choose(id: int) -> void:
	active=id
	host.report=sim.forecast()
	host.layout()

func move(step: int) -> void:
	choose(list[posmod(list.find(active)+step,list.size())])

func visit() -> void:
	var id:=active
	host.close()
	game.orders.center_card.page=0
	game.select(id)

func select(law: int) -> void:
	if active<0 or C.rate(sim.realm,active)==law: return
	if not C.order(sim,active,law): return
	game.sounds.play("accord")
	game.sync()
	game.show_detail()
	choose(active)

func city_list(panel: Panel,risk: int) -> void:
	var box: Panel=game.panel(panel,24,104,307,519,game.DARK,game.DIM,6)
	game.art(box,Scenes.STORIES[Scenes.CITY],2,2,303,130)
	game.stripe(box,2,132,303,2,game.LINE)
	game.label(box,"Владения",15,140,145,35,19,game.MILK,game.bold)
	game.label(box,"Поддержка",168,141,123,34,15,game.MUTED,game.strong,END)
	for i in list.size():
		var id:=list[i]
		var name:=March.Occupation.title(id)
		var trust:=C.loyalty(sim.realm,id)
		var locked: bool=id in sim.realm.lands.holds
		var title:=str(trust)
		if locked: title="Занят"
		elif risk==id: title="!   "+title
		var hint:=C.warning(id) if id==risk else "Посмотреть городские сборы"
		var b: Button=game.button(box,"",10,181+i*55,287,49,choose.bind(id),"","active" if id==active else "flat",name+"   ·   "+hint)
		b.name="Town"+str(id)
		game.art(b,Crests.plates[Crests.landmark(id)],8,5,39,39)
		game.label(b,name,55,3,148,43,18,game.MILK,game.strong)
		game.label(b,title,199,3,73,43,18,game.RED if locked or trust<C.BREAK else game.GOLD,game.strong,END)
	if list.size()<=3:
		var totals:=[0,0,0]
		for s: Dictionary in host.report.sites:
			if s.id not in list: continue
			totals[0]+=s.taxes
			totals[1]+=s.market
			totals[2]+=s.crafts
		game.ornament(box,16,365,275)
		game.label(box,"Со всех городов",17,374,265,33,18,game.GOLD,game.bold)
		for i in 3:
			game.label(box,["Налоги","Рынки","Ремесло"][i],18,410+31*i,143,30,17,game.TEXT)
			game.label(box,game.signed_num(totals[i]),169,410+31*i,117,30,17,game.GREEN,game.strong,END)

func status(panel: Panel,info: Dictionary) -> void:
	var box: Panel=game.panel(panel,347,104,717,215,game.DARK,game.DIM,6)
	var after: int=info.after
	var before: int=info.before
	var r:=sim.realm
	var tint: Color=game.RED if after<C.BREAK else (game.GOLD if after<C.REQUIREMENT else game.GREEN)
	var level: int=r.level if active==C.CITY else r.lands.seats[active].level
	game.art(box,Crests.plates[Crests.landmark(active)],13,9,64,64)
	game.label(box,March.Occupation.title(active),86,4,301,38,25,game.MILK,game.bold)
	game.label(box,"Уровень %d   ·   Жители   %s"%[level,game.num(r.population[active])],87,40,309,27,16,game.MUTED)
	for i in 2:
		var x:=406+146*i
		var value: int=info.guard if i==0 else r.authority
		var change:=C.GUARD if i==0 else C.WEAK
		game.stripe(box,x-10,16,1,48,game.DIM)
		game.label(box,"Гарнизон" if i==0 else "Авторитет",x,3,139,24,15,game.TEXT,game.strong,MID)
		var amount: String=game.num(value)
		if i==1 and value!=host.report.authority: amount+=" → "+game.num(host.report.authority)
		game.label(box,amount,x,24,139,28,20,game.GOLD if value>=change else game.RED,game.strong,MID)
		game.label(box,"Порог   "+str(change),x,51,139,22,14,game.MUTED,game.sans,MID)
	game.stripe(box,15,79,687,1,game.DIM)
	game.label(box,"Поддержка жителей",19,88,237,36,19,game.TEXT,game.strong)
	var score: Label=game.label(box,"%d   →   %d / 100"%[before,after],386,85,309,40,22,tint,game.bold,END)
	score.name="Support"
	game.stripe(box,20,129,675,7,game.DIM)
	game.stripe(box,20,129,6.75*after,7,tint)
	game.stripe(box,20+6.75*C.BREAK,125,2,15,game.RED)
	for i: int in info.changes.size():
		var row: Dictionary=info.changes[i]
		var x:=20+(i%3)*229
		var y:=148+floori(i/3.)*29
		game.label(box,row.name,x,y,175,26,16,game.TEXT)
		game.label(box,game.signed_num(row.value),x+172,y,40,26,16,host.ink(row.value),game.strong,END)
	if not info.changes:
		var text: String="При оккупации совет не заседает." if info.held else "В этом сезоне поддержка не изменится."
		game.label(box,text,20,152,671,36,17,game.MUTED)

func laws(panel: Panel,current: int,info: Dictionary) -> void:
	var box: Panel=game.panel(panel,347,331,717,292,game.DARK,game.DIM,6)
	game.label(box,"Решение на сезон",16,6,308,37,19,game.GOLD,game.bold)
	for i in 3:
		game.label(box,["Налог","Поддержка","Казна"][i],351+114*i,8,112,34,15,game.MUTED,game.strong,END)
	var choice: Button
	for i in 3:
		var law:=i-1
		var marked:=law==current
		var why:=C.error(sim,active,law)
		var title: String=C.NAMES[i]
		var hint: String=["Половина налога, совет не уйдёт","Сбор по числу жителей и уровню","Полуторный налог на один сезон"][i]
		var quote: Dictionary=host.report if marked or why else sim.forecast(-1,true,{active:law})
		var entry: Dictionary=info if marked or why else C.outlook(sim,quote,active,law)
		var b: Button=game.button(box,"",10,49+i*78,697,70,select.bind(law),"","active" if marked else "flat",why if why else title+"   ·   "+hint,why!="")
		b.name="Law"+str(i)
		if not why:
			b.tooltip_text+="\nВ казне к концу сезона   "+game.num(quote.gold)
			if quote.gold_gap: b.tooltip_text+="\nНе хватает на жалованье   "+game.num(quote.gold_gap)
		if marked and not why:
			choice=b
			game.icon(b,"flag",11,22,25)
		game.label(b,title,46,3,286,33,18,game.MUTED if why else game.MILK,game.strong)
		game.label(b,why if why else hint,46,32,295,30,15,game.RED if why else game.MUTED)
		for j in 3:
			var value: int=[entry.tax,entry.after,quote.gold][j]
			var tint: Color=game.MILK
			if why: tint=game.MUTED
			elif j==1: tint=host.ink(value-entry.before)
			elif j==2 and quote.gold_gap: tint=game.RED
			var display: String=game.num(-int(quote.gold_gap)) if j==2 and quote.gold_gap else game.num(value)
			var field: Label=game.label(b,"—" if why else display,339+j*114,9,115,50,19,tint,game.strong,END)
			field.name=["Tax","Loyalty","Treasury"][j]
	if choice: choice.grab_focus()
	else: panel.get_node("BackToForecast").grab_focus()

func advice(panel: Panel,risk: int,info: Dictionary,law: int) -> void:
	var title: String="Условия отделения зимой"
	var message: String="Авторитет ниже 30, поддержка ниже 25 и гарнизон меньше 100. Последний свободный центр защищён."
	var shade: Color=game.GOLD
	if info.held:
		title="Город занят войском противника"
		message="Освободите ворота или заключите мир, чтобы совет возобновил работу."
		shade=game.RED
	elif risk>=0:
		title=March.Occupation.title(risk)+" может выйти из ханства этой зимой"
		message="Дайте городу послабление или оставьте в гарнизоне хотя бы 100 бойцов до конца сезона."
		shade=game.RED
	elif law==C.RELIEF:
		title="Послабление защищает от отделения"
		message="Послабление действует до отмены. Вы можете вернуть обычную подать до конца сезона."
		shade=game.GREEN
	elif law==C.LEVY:
		title="Военный сбор на один сезон"
		message="Поддержка снизится на 14 из-за сбора. В следующем сезоне вернётся обычная подать."
	elif C.refuge(sim.realm,active)<0:
		title="Последний свободный город не отделится"
		message="Совет не выйдет из ханства. При потере города в войне поход может завершиться."
	elif info.guard>=C.GUARD and info.before<C.BREAK:
		title="Город удерживает гарнизон"
		message="Зимой при низком авторитете оставьте в гарнизоне не менее 100 бойцов или снизьте налог."
	game.label(panel,title,25,651,813,32,19,shade,game.strong)
	game.label(panel,message,25,685,831,32,16,game.TEXT)
	game.button(panel,"К городу",875,658,188,53,visit,"map","gold","Выбрать город на карте")

func layout() -> void:
	var panel: Panel=host.panel
	var risk:=C.danger(sim)
	var law:=C.rate(sim.realm,active)
	var item:=C.outlook(sim,host.report,active,law)
	game.art(panel,game.BADGE,24,15,58,58)
	game.label(panel,sim.date().to_upper()+"   /   ПРОГНОЗ НА КОНЕЦ СЕЗОНА",99,11,660,24,14,game.GOLD,game.strong)
	game.label(panel,"Городские советы",97,32,659,43,29,game.MILK,game.bold)
	var back: Button=game.button(panel,"Хозяйство",829,22,177,44,host.select_tab.bind(false),"gold","flat","Вернуться к доходам и расходам")
	back.name="BackToForecast"
	game.button(panel,"",1020,22,44,44,host.close,"close","flat","К карте   ·   Esc или F3")
	game.ornament(panel,24,88,1040)
	city_list(panel,risk)
	status(panel,item)
	laws(panel,law,item)
	game.ornament(panel,24,638,1040)
	advice(panel,risk,item,law)
