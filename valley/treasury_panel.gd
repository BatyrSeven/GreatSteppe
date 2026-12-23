extends RefCounted
## Compare one real or projected season with settled cash flows. The balance
## on the right includes immediate orders and never credits a pending caravan.
const Funds=preload("res://valley/treasury.gd")
const Markets=preload("res://valley/markets.gd")
const Crests=preload("res://valley/insignia.gd")
const END:=HORIZONTAL_ALIGNMENT_RIGHT
const OPERATIONS:={"taxes":"Налоги городов","dues":"Сборы с родов","crafts":"Ремесло","market":"Городские рынки",
	"trade":"Караваны и проводка","tribute":"Дань","upkeep":"Жалованье войскам","purchases":"Закупки казначея","unpaid":"Невыплаченное жалованье"}
const ACTIONS:={"muster":"Наём войск","works":"Строительство","fair":"Сделки на ярмарке","pastures":"Аренда пастбищ",
	"gifts":"Дары Аккале","boztau":"Переговоры с Бозтау","lands":"Договоры, роды и жузы","court":"Двор и браки",
	"petitions":"Просители","loot":"Военные трофеи","raids":"Потери в набегах","diplomacy":"Договоры и подати"}
var host: Control
var game: Node
var sim: RefCounted
var active:=false
var districts:=false

func _init(parent: Control) -> void:
	host=parent

func open(history: bool,places:=false) -> void:
	game=host.game
	sim=host.sim
	if history and sim.previous_budget.is_empty(): return
	active=true
	districts=places
	host.previous=history
	host.fair=false
	host.road=false
	host.report=sim.previous_budget if history else sim.forecast()
	host.layout()

func line(box: Panel,value: int,x: int,y: int,w: int,tag: String,big:=false,debt:=false) -> Label:
	var ink: Color=game.RED if debt and value else host.ink(value)
	var text: String=game.num(value) if debt and value else host.signed_amount(value)
	var fs:=19 if big else 17
	while fs>13 and game.strong.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>w-2: fs-=1
	var cell: Label=game.label(box,text,x,y,w,31,fs,ink,game.strong,END)
	cell.name=tag
	return cell

func compare(panel: Panel) -> void:
	var r: RefCounted=sim.realm
	var lifetime: Dictionary=r.accounts
	var one:=Funds.season(host.report)
	var lease: int=host.report.get("lease_due",0)
	var paid: int=host.report.get("contracts",0)
	var left: Panel=game.panel(panel,24,105,565,536,game.DARK,game.DIM,6)
	game.label(left,"Сезонные платежи",17,7,239,40,20,game.MILK,game.bold)
	game.label(left,"Итоги" if host.previous else "Прогноз",262,9,116,36,16,game.GOLD,game.strong,END)
	game.label(left,"Учтено" if lifetime.start else "За поход",383,9,163,36,16,game.GOLD,game.strong,END)
	game.stripe(left,17,51,529,1,game.DIM)
	var y:=57
	for k: String in OPERATIONS:
		var cost: bool=k in Funds.COSTS
		var debt:=k=="unpaid"
		var factor: int=-1 if cost else 1
		game.label(left,OPERATIONS[k],17,y,263,31,16,game.TEXT)
		line(left,one[k]*factor,281,y,97,"Season"+k,false,debt)
		line(left,lifetime[k]*factor,389,y,157,"History"+k,false,debt)
		y+=26 if lease and paid else (29 if lease or paid else 33)
		if k=="tribute":
			game.stripe(left,17,y+4,529,1,game.DIM)
			y+=10
	if lease:
		game.label(left,"Выпас Бозтау по прибытии",17,y,263,31,16,game.TEXT)
		line(left,-lease,281,y,97,"SeasonLease")
		game.label(left,"Аренда   →",389,y,157,31,14,game.MUTED,game.sans,END)
		y+=26
	if paid:
		game.label(left,"Договоры и подати",17,y,263,31,16,game.TEXT)
		line(left,paid,281,y,97,"SeasonTreaties")
		game.label(left,"Справа   →",389,y,157,31,14,game.MUTED,game.sans,END)
	y=364
	var net:=Funds.net(one)-lease+paid
	game.stripe(left,17,364,529,1,game.LINE)
	for row: Array in [["Доход",Funds.income(one)+maxi(0,paid),Funds.income(lifetime)],["Расходы" if lease else "Оплачено",-one.upkeep-one.purchases+one.unpaid-lease+mini(0,paid),-lifetime.upkeep-lifetime.purchases+lifetime.unpaid]]:
		y+=4
		game.label(left,row[0],17,y,228,31,17,game.MILK,game.strong)
		line(left,row[1],272,y,106,"Now"+str(y))
		line(left,row[2],389,y,157,"All"+str(y))
		y+=31
	game.stripe(left,17,448,529,1,game.LINE)
	game.label(left,"Изменение казны",17,455,245,31,18,game.MILK,game.strong)
	line(left,net,271,455,107,"SeasonNet",true)
	line(left,Funds.net(lifetime)-lifetime.carry,389,455,157,"HistoryNet",true)
	var scope: String="За поход учтены только завершённые сезоны."
	if lifetime.start:
		scope="Начало учёта · %s. Ранее %s."%[sim.calendar(lifetime.start),game.signed_num(lifetime.carry)]
	game.label(left,scope,17,493,531,30,15,game.MUTED)
	var right: Panel=game.panel(panel,605,105,459,536,game.DARK,game.DIM,6)
	game.label(right,"Казна с начала похода",17,7,409,40,20,game.MILK,game.bold)
	game.stripe(right,17,51,424,1,game.DIM)
	game.label(right,"Начальный запас",17,57,290,31,16,game.TEXT)
	game.label(right,game.num(Funds.opening(sim)),286,57,155,31,18,game.MILK,game.strong,END)
	game.label(right,"Итог всех сезонов",17,87,272,31,16,game.GOLD,game.strong)
	line(right,r.seasonal_gold,295,87,146,"Posted")
	y=120
	var moves:=Funds.direct(sim)
	for k: String in ACTIONS:
		game.label(right,ACTIONS[k],17,y,271,31,16,game.TEXT)
		line(right,moves[k],295,y,146,"Cash"+k)
		y+=27
	var rest: int=r.gold-Funds.recorded(sim)
	if rest!=0:
		game.label(right,"Без разбивки",17,y,266,31,16,game.GOLD)
		line(right,rest,295,y,146,"Unassigned")
	game.stripe(right,17,473,424,1,game.LINE)
	game.label(right,"Доступно сейчас",17,482,268,42,19,game.GOLD,game.strong)
	var balance: Label=game.label(right,game.num(r.gold),278,482,163,42,20,game.MILK,game.strong,END)
	balance.name="Available"
	var text: String="Сделки, наём и дары меняют казну сразу. Казначей покупает скот после расчёта с войском."
	if one.unpaid:
		text="Не хватает %s золота. Войска и семьи несут потери."%game.num(one.unpaid)
	elif lease:
		text="По приказу спишется %d золота. После прибытия платёж перейдёт в «Аренду пастбищ» справа."%lease
	elif host.previous:
		text="В первом столбце итог прошлого сезона. Справа учтены также приказы этого сезона."
	footer(panel,text,one.unpaid>0)

func any_shared() -> bool:
	return host.report.get("contracts",0)!=0 or Funds.lease_account(host.report)==-1 or Funds.trade_at(host.report)[-1]!=0 or host.report.armies.any(func(row: Dictionary) -> bool: return row.source<0 and row.gold>0)

func height() -> int:
	if not districts: return host.H
	return 295+row_size()*(host.report.sites.size()+int(any_shared()))

func row_size() -> int:
	return 29 if host.report.sites.size()>=12 else 35 if host.report.sites.size()>8 else 44

func payments(q: Dictionary,trade: Dictionary,site: Dictionary,cell: Label) -> void:
	var parts:=PackedStringArray()
	var id: int=site.id
	if id<0:
		if q.freight.fee: parts.append("Проводка   "+game.signed_num(q.freight.fee))
		if q.tribute: parts.append("Дань   "+game.signed_num(q.tribute))
	elif site.trade:
		parts.append("Местная торговля   "+game.signed_num(site.trade))
	for leg: Dictionary in q.get("links",[]):
		if Funds.destination(leg.hub,trade)!=id: continue
		var title: String=Markets.name_of(leg.id)+" → "+Markets.name_of(leg.hub)
		parts.append(title+"   "+(leg.why if leg.why else game.signed_num(leg.amount)))
	if parts:
		cell.mouse_filter=Control.MOUSE_FILTER_PASS
		cell.tooltip_text="\n".join(parts)
		cell.accessibility_description=cell.tooltip_text

func sites(panel: Panel) -> void:
	var q: Dictionary=host.report
	var trade:=Funds.trade_at(q)
	var charges: Dictionary={}
	for unit: Dictionary in q.armies:
		charges[unit.source]=charges.get(unit.source,0)+unit.gold
	var list: Array=q.sites.duplicate()
	if any_shared(): list.append({"id":-1,"title":"Общая казна","taxes":0,"crafts":0,"market":0})
	var payer:=Funds.lease_account(q)
	var other:="Закупки"
	if q.has("lease_due"): other="Прочее" if q.has("purchase_cost") else "Выпас"
	if q.get("contracts",0): other="Прочее" if q.has("purchase_cost") or q.has("lease_due") else "Договоры"
	var columns:=["Сборы","Ремесло","Рынок","Торговля","Войска",other,"Итого"]
	var totals: Array[int]=[0,0,0,0,0,0,0]
	var box: Panel=game.panel(panel,24,105,1040,height()-205,game.DARK,game.DIM,6)
	game.label(box,"Владение",17,4,217,33,18,game.GOLD,game.strong)
	for i in columns.size(): game.label(box,columns[i],227+115*i,4,104,33,16,game.GOLD,game.strong,END)
	game.stripe(box,17,38,1006,1,game.LINE)
	var y:=40
	var pitch:=row_size()
	for site: Dictionary in list:
		var id: int=site.id
		var entries: Array=[site.taxes,site.crafts,site.market,trade[id],-int(charges.get(id,0)),-sim.Homes.BUY_PRICE if site.has("purchase") else 0]
		if id==payer: entries[5]-=q.lease_due
		if id==-1: entries[5]+=int(q.get("contracts",0))
		var amount:=0
		for value: int in entries: amount+=value
		entries.append(amount)
		var crest: int=Crests.landmark(id) if id>=0 else Crests.GOLD
		var dim:=mini(pitch-2,34)
		game.art(box,Crests.plates[crest],13,y+roundi((pitch-dim)*.5),dim,dim)
		game.label(box,host.short_name(site),55,y,163,pitch,16,game.MILK,game.strong)
		for j in entries.size():
			var cell:=line(box,entries[j],227+115*j,y+roundi((pitch-31)*.5),104,"Line"+str(id)+"_"+str(j),j==6)
			if j==3: payments(q,trade,site,cell)
			totals[j]+=int(entries[j])
		y+=pitch
	game.stripe(box,17,y,1006,1,game.LINE)
	game.label(box,"Всего",17,y+7,196,31,18,game.MILK,game.strong)
	for k in totals.size(): line(box,totals[k],227+115*k,y+7,104,"Sum"+str(k),true)
	var text: String="Доход идёт рынку назначения. При торговле через чужую Аккалу его получает ставка."
	if any_shared(): text="В общей казне учтены проводка, дань и платежи без своего рынка."
	if q.get("contracts",0): text="В общей казне учтены договоры и подати · %+d золота."%q.contracts
	if q.has("lease_due"):
		text="Выпас Бозтау обойдётся в %d золота, если обоз успеет встать на зимовку."%q.lease_due
		if q.has("purchase_cost"): text="В «Прочее» входят закупки и %d золота за стоянку Бозтау в конце сезона."%q.lease_due
	if q.gold_gap: text="Полный расход превышает запас. В этом расчёте не выплачено %s золота."%game.num(q.gold_gap)
	footer(panel,text,q.gold_gap>0)

func footer(panel: Panel,caption: String,warning: bool) -> void:
	game.ornament(panel,24,height()-83,1040)
	var linked: bool=districts and not host.report.get("links",[]).is_empty()
	if linked:
		var trips: Button=game.button(panel,"Рейсы",657,height()-68,164,49,host.open_markets,"trade","flat","Увидеть путь и доход каждого каравана   ·   F7")
		trips.name="Trips"
	var note: Label=game.label(panel,caption,25,height()-69,621 if linked else 782,53,16,game.RED if warning else game.TEXT)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var back: Button=game.button(panel,"К хозяйству",836,height()-68,228,49,host.select_tab.bind(host.previous),"book","gold","Вернуться к сводке   ·   Esc")
	back.name="BooksBack"

func layout() -> void:
	var panel: Panel=host.panel
	game.art(panel,Crests.plates[Crests.GOLD],19,13,66,66)
	game.label(panel,host.report.date.to_upper()+"    /    "+("ИТОГИ" if host.previous else "ПРОГНОЗ"),96,11,355,25,14,game.GOLD,game.strong)
	game.label(panel,"Книга казны",95,32,327,42,29,game.MILK,game.bold)
	var summary: Button=game.button(panel,"Сводка",430,22,140,44,open.bind(host.previous,false),"gold","flat" if districts else "active")
	summary.name="Receipts"
	var local: Button=game.button(panel,"По владениям",578,22,204,44,open.bind(host.previous,true),"map","active" if districts else "flat")
	local.name="Districts"
	var change: Button=game.button(panel,"К прогнозу" if host.previous else "Итоги сезона",790,22,218,44,open.bind(not host.previous,districts),"book","flat","Сравнить с прошлым сезоном",sim.previous_budget.is_empty())
	change.name="Compare"
	game.button(panel,"",1020,22,44,44,host.close,"close","flat","Закрыть хозяйство   ·   F3")
	game.ornament(panel,24,88,1040)
	if districts: sites(panel)
	else: compare(panel)
	(local if districts else summary).grab_focus()
