extends Control
## The historical page reads its own snapshot, including the old army roster.
const Count=preload("res://valley/counts.gd")
const March=preload("res://valley/march.gd")
const Crests=preload("res://valley/insignia.gd")
const Provisions=March.Economy.Provisions
const Bar=preload("res://valley/resources.gd")
const W:=1088
const H:=740
const LEFT:=444
const RIGHT:=580
const METRICS:=["gold","people","herd","troops","authority"]
const END:=HORIZONTAL_ALIGNMENT_RIGHT
var game: Node
var sim: March
var panel: Panel
var contracts:=false
var towns:=preload("res://valley/council_panel.gd").new()
var books:=preload("res://valley/treasury_panel.gd").new(self)
var markets:=preload("res://valley/market_panel.gd").new()
var ranges:=false
var survey:=preload("res://valley/range_panel.gd").new()
var previous:=false
var fair:=false
var road:=false
var report: Dictionary
var shown: Array=[]
var sheet:=0
var pages:=1
var roster: ScrollContainer
var return_focus: Control

func setup(root: Node,state: March) -> void:
	game=root
	sim=state
	towns.setup(self)
	survey.setup(self)
	markets.setup(self)
	theme=game.skin
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func open(site: int=-1) -> void:
	if visible or sim.encounter or sim.realm.defeated or game.hidden_ui: return
	if game.help.visible or game.orders.open_book or game.diplomacy.visible or game.command_window.visible: return
	game.orders.cancel_aim()
	game.columns.finish()
	game.view.drag=0
	game.view.velocity=Vector2.ZERO
	return_focus=get_viewport().gui_get_focus_owner()
	game.hud.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_DISABLED
	show()
	sheet=0
	select_tab(false,site>=0,false,site)

func open_food(site: int) -> void:
	if not sim.realm.controls(site): return
	if site in March.World.KIN or site==March.Homes.TRIBE:
		if visible: close()
		if site==March.Homes.TRIBE:
			game.diplomacy.open()
			if game.diplomacy.visible: game.diplomacy.choose(game.diplomacy.TRIBE)
		else:
			game.land_window.open(site)
	else:
		open(site)

func open_markets(id: int=-1) -> void:
	if game.land_window.visible or sim.court.pending or sim.ending or sim.meetings: return
	if not visible: open()
	if not visible: return
	towns.active=-1
	books.active=false
	contracts=true
	ranges=false
	fair=false
	road=false
	markets.start(previous,id)

func open_councils(id: int=-1) -> void:
	if game.land_window.visible or sim.court.pending or sim.ending or sim.meetings: return
	if March.Councils.owned(sim.realm).is_empty(): return
	if not visible: open()
	if not visible: return
	books.active=false
	contracts=false
	ranges=false
	fair=false
	road=false
	previous=false
	towns.start(id)

func plan_ranges() -> void:
	if game.land_window.visible or sim.court.pending or sim.ending or sim.meetings: return
	if not visible: open()
	if not visible: return
	towns.active=-1
	books.active=false
	contracts=false
	ranges=true
	fair=false
	road=false
	previous=false
	report=sim.forecast()
	survey.start()
	layout()

func close() -> void:
	towns.active=-1
	books.active=false
	hide()
	game.hud.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_INHERITED
	if is_instance_valid(return_focus) and return_focus.is_visible_in_tree():
		return_focus.grab_focus()
	else:
		# The HUD is rebuilt on resize, so the original button may no longer exist.
		game.resources.cells[0].grab_focus()

func select_tab(history: bool,market:=false,freight:=false,site: int=-1) -> void:
	if history and sim.previous_budget.is_empty(): return
	towns.active=-1
	books.active=false
	contracts=false
	ranges=false
	if fair!=market or previous!=history or road!=freight: sheet=0
	fair=market
	road=freight
	previous=history
	report=sim.previous_budget if previous else sim.forecast()
	if site>=0:
		for i in report.sites.size():
			if report.sites[i].id==site:
				sheet=floori(i/3.)
				break
	layout()

func _input(event: InputEvent) -> void:
	if not visible or books.active or fair or road or not event is InputEventKey or not event.pressed: return
	if event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
		var direction: int=-1 if event.keycode==KEY_PAGEUP else 1
		if towns.active>=0: towns.move(direction)
		elif contracts: markets.move(direction)
		elif ranges: survey.change(survey.area+direction)
		else: roster.scroll_vertical+=direction*90
		get_viewport().set_input_as_handled()

func layout() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	game.panel(self,0,0,size.x,size.y,Color("051214ac"))
	pages=maxi(1,ceili(report.sites.size()/3.))
	sheet=clampi(sheet,0,pages-1)
	shown=report.sites.slice(sheet*3,sheet*3+3)
	var height: int=H if not fair else 333+166*shown.size()
	if books.active: height=books.height()
	panel=game.panel(self,roundf((size.x-W)*.5),roundf((size.y-height)*.5),W,height,game.DEEP,game.GOLD,8)
	if towns.active>=0:
		towns.layout()
		return
	if books.active:
		books.layout()
		return
	if contracts:
		markets.layout()
		return
	if ranges:
		survey.layout()
		return
	game.art(panel,game.BADGE,24,15,58,58)
	var caption: String=report.date.to_upper()+("    /    ИТОГИ СЕЗОНА" if previous else "    /    ПРОГНОЗ НА КОНЕЦ СЕЗОНА")
	if not March.Councils.owned(sim.realm).is_empty():
		game.label(panel,report.date.to_upper(),99,11,180,24,14,game.GOLD,game.strong)
		game.label(panel,"Хозяйство",97,32,181,43,29,game.MILK,game.bold)
		var risk:=March.Councils.danger(sim)
		var hint:=March.Councils.warning(risk) if risk>=0 else "Налоги городов и поддержка жителей"
		var entry: Button=game.button(panel,"Города",283,22,159,44,open_councils,"city","war" if risk>=0 else "flat",hint)
		entry.name="CityCouncils"
	else:
		game.label(panel,caption,99,11,480,24,14,game.GOLD,game.strong)
		game.label(panel,"Хозяйство рода" if sim.politics.local else "Хозяйство ханства",97,32,480,43,29,game.MILK,game.bold)
	var empty:=sim.previous_budget.is_empty()
	var current: Button=game.button(panel,"Прогноз",450,22,132,44,select_tab.bind(false),"rise","flat" if previous or fair or road else "active")
	var market: Button=game.button(panel,"Ярмарка",590,22,135,44,select_tab.bind(false,true),"herd","active" if fair else "flat","Купить или продать скот")
	var freight: Button=game.button(panel,"Путь",733,22,103,44,select_tab.bind(previous,false,true),"trade","active" if road else "flat","Доходы каравана и состояние пути")
	var past: Button=game.button(panel,"Итоги сезона",844,22,165,44,select_tab.bind(true),"book","active" if previous and not road else "flat","Завершите первый сезон" if empty else sim.previous_budget.date,empty)
	game.button(panel,"",1020,22,44,44,close,"close","flat","К карте   ·   Esc или F3")
	game.ornament(panel,24,88,W-48)
	summary()
	if road:
		show_road()
		freight.grab_focus()
		return
	if fair:
		show_fair(height)
		market.grab_focus()
		return
	gold_account()
	herd_account()
	pasture_table()
	army_table()
	game.ornament(panel,24,649,W-48)
	guidance()
	pager(669)
	(past if previous else current).grab_focus()

func turn_sheet(step: int) -> void:
	sheet=posmod(sheet+step,pages)
	layout()

func pager(y: int) -> void:
	if pages<=1:
		game.button(panel,"К карте",835,y,229,49,close,"map","gold","Вернуться к карте   ·   Esc или F3")
		return
	game.button(panel,"‹",834,y,42,48,turn_sheet.bind(-1),"","flat","Предыдущие хозяйства")
	game.label(panel,"%d / %d"%[sheet+1,pages],879,y,72,48,17,game.MILK,game.strong,HORIZONTAL_ALIGNMENT_CENTER)
	game.button(panel,"›",954,y,42,48,turn_sheet.bind(1),"","active","Другие хозяйства")
	game.button(panel,"",1012,y,52,48,close,"map","gold","Вернуться к карте   ·   Esc или F3")

func route_row(box: Panel,index: int,title: String,amount: int) -> void:
	var y:=50+index*35+(10 if index==5 else 0)
	game.label(box,title,18,y,354,33,17,game.TEXT)
	game.label(box,signed_amount(amount),380,y,104,33,18,ink(amount),game.strong,END)

func show_road() -> void:
	var f: Dictionary=report.freight
	var strip: Panel=game.panel(panel,24,196,W-48,145,game.DARK,game.DIM,6)
	game.label(strip,"Великий шёлковый путь",18,6,335,39,22,game.GOLD,game.bold)
	game.button(strip,"Дальние рынки   ·   F7",372,5,294,41,open_markets,"trade","active")
	var state: String=f.reason if not f.open else ("Рейс завершён" if previous else "Путь открыт")
	game.label(strip,state,679,9,341,31,18,game.GREEN if f.open else game.RED,game.strong,END)
	var stopped: int=2 if f.reason=="Рынок опустел" else ["Нет дороги","Мост перекрыт","Рынок занят","Перевал перекрыт"].find(f.reason)
	for i in 4:
		var x:=130+260*i
		var tint: Color=game.GOLD if stopped<0 or i<stopped else (game.RED if i==stopped else game.DIM)
		if i>0:
			for j in 18: game.stripe(strip,x-227+j*11,70,6,2,tint)
		var emblem: int=[Crests.CARAVAN,Crests.BRIDGE,Crests.AKKALA,Crests.PASS][i]
		var faded: bool=stopped>=0 and i>stopped
		game.art(strip,Crests.plates[emblem],x-24,47,48,48,Color.WHITE if not faded else Color(1,1,1,.38))
		if stopped==i: game.stripe(strip,x-22,92,44,2,game.RED)
		game.label(strip,["Шёлк и пряности","Мост через Шу","Рынок Аккалы","Перевал"][i],x-118,95,236,31,17,tint,game.strong,HORIZONTAL_ALIGNMENT_CENTER)
	var box: Panel=game.panel(panel,24,356,509,277,game.DARK,game.DIM,5)
	game.label(box,"Торговля и договоры",18,8,440,36,20,game.GOLD,game.bold)
	var tent: int=report.trade-f.player
	route_row(box,0,"Доля по торговому договору",f.share)
	route_row(box,1,"Охрана каравана",f.fee)
	route_row(box,2,"Пошлина в своём городе",f.toll if f.owned else 0)
	route_row(box,3,"Шатёр и внешняя торговля" if report.has("regional_trade") or report.sites.any(func(x: Dictionary) -> bool: return x.id in March.World.CAPITALS) else "Торговый шатёр",tent)
	route_row(box,4,"Платёж по условиям мира",report.tribute)
	game.stripe(box,17,231,475,1,game.LINE)
	route_row(box,5,"Поступления без учёта расходов",report.trade+report.tribute)
	var info: Panel=game.panel(panel,549,356,515,277,game.DARK,game.DIM,5)
	game.label(info,"Условия поставки",18,8,470,36,20,game.GOLD,game.bold)
	var terms: Array=["Свой город   ·   пошлина в общей казне" if f.owned else "В Аккалу от рейса   ·   "+signed_amount(f.city),
		"Проход охраны до ворот и обратно" if not f.war else "Война   ·   договоры отменены",
		"Ставка у дороги" if f.camp else "Нет стоянки у торгового пути",
		"Совместных поставок   ·   %d"%f.deliveries if f.contract else ("Пошлина за рейс   ·   4" if f.owned else "Торгового договора нет"),
		"Отряд охраны   ·   №%d"%f.guard if f.present else ("Охрана потеряна" if f.guard>0 else "Сопровождение не назначено")]
	for i in terms.size(): game.label(info,terms[i],18,48+i*34,480,32,17,game.TEXT if i<2 else game.MUTED)
	game.button(info,"К прогнозу" if previous else "Прошлый рейс",18,220,232,40,select_tab.bind(not previous,false,true),"book","flat","Требуется завершить сезон" if sim.previous_budget.is_empty() else "Сравнить расчёты",sim.previous_budget.is_empty())
	game.button(info,"Дипломатия",263,220,232,40,open_diplomacy,"dip","active")
	game.ornament(panel,24,649,W-48)
	var tip: String="Выберите войско и нажмите «Сопроводить караван Шу» или укажите караван правой кнопкой."
	if f.present: tip="После проводки отряд останется у ворот. Без прохода он сможет вернуться по дороге."
	if not f.open: tip="Сорванный рейс не даёт дохода. Местный рынок работает в свободном городе от 100 жителей."
	if f.reason=="Рынок опустел": tip="Для торговли нужны 100 жителей Аккалы. Обеспечьте продовольствие и защитите деревни."
	if previous: tip="Это итог прошедшего сезона. Новые приказы изменяют только следующий расчёт."
	game.label(panel,"Один рейс за сезон    ·    Охране 5 золота при доставке",25,663,799,30,18,game.GOLD,game.strong)
	game.label(panel,tip,25,694,799,30,16,game.TEXT)
	game.button(panel,"К карте",835,669,229,49,close,"map","gold","Вернуться к карте")

func open_diplomacy() -> void:
	close()
	game.diplomacy.open()
	game.diplomacy.choose(1)

func cycle_provision() -> void:
	if not fair or not visible or not Provisions.cycle(sim): return
	game.sync()
	select_tab(false,true)
	panel.get_node("Provision").grab_focus()

func cycle_stock() -> void:
	if not fair or not visible or not Provisions.change_target(sim): return
	game.sync()
	select_tab(false,true)
	panel.get_node("Stock").grab_focus()

func losses(q: Dictionary,site: Dictionary) -> String:
	var soldiers:=0
	for army: Dictionary in q.armies:
		if army.source==site.id: soldiers+=int(army.losses)
	return "Жители %s   ·   Войска %s"%[game.num(mini(0,site.people_delta)),game.num(-soldiers)]

func show_fair(height: int) -> void:
	var mode:=sim.realm.provision
	var target:=sim.realm.stockpile
	var hint:="После жалованья казначей может купить каждому хозяйству 500 голов за 12 золота. Первыми помощь получат голодающие. Для ставки нужны мир и стоянка у тракта."
	game.label(panel,"Снабжение",25,192,142,38,20,game.MILK,game.bold)
	var option: Button=game.button(panel,Provisions.title(mode),168,190,256,42,cycle_provision,"herd","flat" if mode<0 else "active",hint)
	option.name="Provision"
	option.set_meta("supply",true)
	var rule: String="Сначала разрешите казначейству покупки." if mode<0 else "Запас после расходов сезона. Считаем по нынешнему расходу каждого хозяйства. На восполнение может уйти несколько сезонов. Переезд и закрытие пути мешают закупке."
	var target_btn: Button=game.button(panel,Provisions.preference(target),435,190,243,42,cycle_stock,"","active" if mode>=0 and target else "flat",rule,mode<0)
	target_btn.name="Stock"
	target_btn.set_meta("stock",true)
	var decision: String="Закупки казначея отключены."
	if mode>=0:
		decision="500 голов за 12 золота"
		if report.has("purchase_cost"): decision="В этом сезоне   −%d золота"%report.purchase_cost
	game.label(panel,decision,688,193,W-715,36,17,game.GREEN if mode>=0 else game.MUTED,game.sans,END)
	for i in shown.size():
		var site: Dictionary=shown[i]
		var box: Panel=game.panel(panel,24,242+166*i,W-48,151,game.DARK,game.DIM,6)
		game.art(box,Crests.plates[Crests.landmark(site.id)],12,12,49,49)
		game.label(box,short_name(site) if site.get("held",false) else site.title,69,11,272,44,22,game.MILK,game.bold)
		var herd: int=sim.realm.livestock[site.id]
		var stock_text: String="Сейчас   "+Count.say(herd,Count.HERD,game.num(herd))
		if target and mode>=0 and not site.get("held",false):
			stock_text="Стадо %s   ·   цель %s"%[game.num(herd),game.num(Provisions.demand(site)*target)]
		game.label(box,stock_text,21,54 if site.shortage else 59,302,26 if site.shortage else 32,17,game.TEXT,game.strong)
		var end_text: String="К концу сезона   "+game.num(site.herd)
		if site.has("purchase"): end_text+="   ·   закупка +500"
		if site.has("no_purchase"): end_text=site.no_purchase
		game.label(box,end_text,21,81 if site.shortage else 96,312,26 if site.shortage else 31,16,game.RED if site.shortage else game.GREEN if site.has("purchase") else game.MUTED)
		if site.shortage: game.label(box,losses(report,site),21,108,312,28,16,game.RED,game.strong)
		game.stripe(box,337,16,1,119,game.DIM)
		var last: Dictionary=sim.realm.last_fair.get(site.id,{})
		if site.get("held",false):
			game.label(box,"До освобождения города рынок закрыт.",370,46,636,50,19,game.RED,game.strong)
		elif site.id==March.Homes.TRIBE or site.id in March.World.KIN:
			var boztau: bool=site.id==March.Homes.TRIBE
			game.label(box,"Стадом распоряжается предводитель рода.",366,16,645,35,19,game.MILK,game.strong)
			var action: Button=game.button(box,"Совет Бозтау   ·   F2" if boztau else "Совет земель   ·   F6",365,72,252,49,open_food.bind(site.id),"dip","active" if site.shortage else "flat")
			action.name="Clan"+str(site.id)
			game.label(box,"Передать 500 голов из ставки" if boztau else "Купить 500 голов за %d золота"%sim.realm.lands.cost(site.id,"relief"),639,72,385,49,17,game.TEXT)
		elif last.get("season",-1)==sim.season:
			var deal: String=("Куплено %d голов за %d золота"%[March.Homes.LOT,March.Homes.BUY_PRICE] if last.buy else "Продано %d голов за %d золота"%[March.Homes.LOT,March.Homes.SELL_PRICE])
			game.label(box,deal,370,31,639,43,20,game.GREEN,game.strong)
			game.label(box,"Новая сделка будет доступна в следующем сезоне.",370,79,639,35,17,game.TEXT)
		else:
			for j in 2: offer(box,site.id,j==0,356+342*j)
	game.ornament(panel,24,height-80,W-48)
	game.label(panel,"Ручная сделка проходит до выпаса и отменяет закупку в конце сезона.",25,height-66,797,47,16,game.TEXT)
	pager(height-67)

func offer(box: Panel,site: int,buy: bool,x: int) -> void:
	var why:=sim.exchange_error(site,buy)
	var price: int=March.Homes.BUY_PRICE if buy else March.Homes.SELL_PRICE
	var title: String=("Купить" if buy else "Продать")+" %d   ·   %s"%[March.Homes.LOT,game.signed_num(-price if buy else price)]
	var order: Button=game.button(box,title,x,15,322,46,deal.bind(site,buy),"gold","active" if buy else "flat",why,not why.is_empty())
	order.name=("Buy" if buy else "Sell")+str(site)
	if why:
		game.label(box,why,x,72,322,44,15,game.MUTED,game.sans,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var plan:=sim.forecast(site,buy)
	for home: Dictionary in plan.sites:
		if home.id!=site: continue
		game.label(box,"После сделки к концу сезона",x,69,322,26,15,game.MUTED,game.sans,HORIZONTAL_ALIGNMENT_CENTER)
		var effect: String="Казна %s   ·   Стадо %s"%[game.num(plan.gold),game.num(home.herd)]
		if home.crisis: effect+="   ·   Кризис"
		game.label(box,effect,x,98,322,32,16,game.RED if home.crisis else game.GREEN,game.strong,HORIZONTAL_ALIGNMENT_CENTER)

func deal(site: int,buy: bool) -> void:
	if not visible or not fair or not sim.exchange(site,buy): return
	game.sounds.play("coin")
	game.orders.refresh_text()
	game.show_detail()
	select_tab(false,true)

func signed_amount(value: int) -> String:
	return game.signed_num(value) if value else "—"

func ink(value: int) -> Color:
	return game.GREEN if value>0 else (game.RED if value<0 else game.MUTED)

func summary() -> void:
	var box: Panel=game.panel(panel,24,104,W-48,75,Color("153635"),game.DIM,6)
	for i in METRICS.size():
		var x:=208*i
		if i: game.stripe(box,x,12,1,51,game.DIM)
		var value: int=report[METRICS[i]]
		var change: int=report[METRICS[i]+"_delta"]
		game.art(box,Crests.plates[Crests.RESOURCES[i]],x+12,6,29,29)
		game.label(box,Bar.TITLES[i],x+45,7,86,26,15,game.TEXT,game.strong)
		game.label(box,signed_amount(change),x+130,7,62,26,16,ink(change),game.strong,END)
		game.label(box,game.num(value-change),x+15,35,69,31,17,game.MUTED)
		game.label(box,"→",x+89,33,27,35,21,game.GOLD,game.strong,HORIZONTAL_ALIGNMENT_CENTER)
		game.label(box,game.num(value),x+108,33,84,35,21,game.MILK,game.strong,END)

func cell_width() -> int:
	return 78 if shown.size()>2 else 114

func account_pitch(rows: int) -> int:
	return mini(28,floori(145./rows))

func account(x: int,w: int,title: String,lines: Array) -> Panel:
	var box: Panel=game.panel(panel,x,195,w,237,game.DARK,game.DIM,5)
	if w==LEFT:
		var cash: Button=game.button(box,"Казна   ›",13,4,149,35,books.open.bind(previous),"gold","active","Доходы и расходы по владениям и за весь поход")
		cash.name="OpenBooks"
	else:
		game.label(box,title,16,6,189,33,19,game.GOLD,game.bold)
	for i in shown.size():
		var name_text: String=short_name(shown[i])
		game.label(box,name_text,w-16-cell_width()*(shown.size()-i),6,cell_width(),33,15,game.TEXT,game.strong,END)
	game.stripe(box,16,43,w-32,1,game.DIM)
	var pitch:=account_pitch(lines.size())
	for i in lines.size(): game.label(box,lines[i],16,46+pitch*i,w-32-cell_width()*shown.size(),pitch,16,game.TEXT)
	game.stripe(box,16,193,w-32,1,game.LINE)
	return box

func short_name(site: Dictionary) -> String:
	if site.get("held",false): return March.Occupation.title(site.id)+" ×"
	return "Ставка" if site.title=="Ханская ставка" else site.title

func column(box: Panel,index: int,entries: Array,tag: String="") -> void:
	var x: int=int(box.size.x)-16-cell_width()*(shown.size()-index)
	var pitch:=account_pitch(entries.size())
	for i in entries.size():
		var item: int=entries[i]
		var value: Label=game.label(box,signed_amount(item),x,46+pitch*i,cell_width(),pitch,16 if pitch<22 else 17,ink(item),game.strong,END)
		if tag and i==entries.size()-1: value.name=tag

func gold_account() -> void:
	var lease: int=report.get("lease_due",0)
	var payer:=March.Homes.Treasury.lease_account(report)
	var total: int=report.upkeep+report.get("purchase_cost",0)+lease
	var receipts:=March.Homes.Treasury.trade_at(report)
	var commerce: String="Торг · общие +%d"%receipts[-1] if receipts[-1] else "Торговля"
	var lines:=["Налоги и сборы" if March.Homes.Treasury.season(report).dues else "Налоги с провинций","Ремесло","Рынок",commerce,"Содержание войск"]
	if report.has("purchase_cost"): lines.append("Закупка скота")
	if lease: lines.append("Выпас Бозтау" if payer>=0 else "Выпас Бозтау   −%d"%lease)
	var box:=account(24,LEFT,"Золото",lines)
	for i in shown.size():
		var site: Dictionary=shown[i]
		var cost:=0
		for army: Dictionary in report.armies:
			if army.source==site.id: cost+=army.gold
		var entries:=[site.taxes,site.crafts,site.market,receipts[site.id],-cost]
		if report.has("purchase_cost"): entries.append(-March.Homes.BUY_PRICE if site.has("purchase") else 0)
		if lease: entries.append(-lease if site.id==payer else 0)
		column(box,i,entries)
	var paid: int=report.get("contracts",0)
	var income: int=report.income+maxi(0,paid)
	total-=mini(0,paid)
	game.label(box,"Доход   "+game.num(income)+"       Расход   "+game.num(total-report.gold_gap),16,196,278,37,16,game.MILK,game.strong)
	var balance: int=income-total+report.gold_gap
	var net: Label=game.label(box,signed_amount(balance),316,196,112,37,19,ink(balance),game.strong,END)
	net.name="GoldNet"
	if paid:
		net.mouse_filter=Control.MOUSE_FILTER_PASS
		net.tooltip_text="Учтены договоры и подати   "+game.signed_num(paid)

func herd_account() -> void:
	var hungry:=shown.any(func(row: Dictionary)->bool: return row.shortage>0)
	var grain:=shown.any(func(row: Dictionary)->bool: return row.get("grain",0)>0)
	var lines:=["Прирост стада","На питание нужно" if hungry else "Питание жителей","Продукты из деревни","Войскам нужно" if hungry else "Снабжение войск"]
	if grain: lines.append("Зерно из запаса")
	if report.has("purchase_cost"): lines.append("Закупка на ярмарке")
	if hungry: lines.append("Нехватка скота")
	lines.append("Изменение за сезон")
	var box:=account(484,RIGHT,"Скот, голов",lines)
	for i in shown.size():
		var site: Dictionary=shown[i]
		var entries:=[site.growth,-site.food,site.village,-site.upkeep]
		if grain: entries.append(site.get("grain",0))
		if report.has("purchase_cost"): entries.append(site.get("purchase",0))
		if hungry: entries.append(-site.shortage)
		entries.append(site.herd_delta)
		column(box,i,entries,"HerdNet"+str(site.id))
		var x: int=RIGHT-16-cell_width()*(shown.size()-i)
		game.label(box,game.num(site.herd),x,196,cell_width(),37,19,game.MILK,game.strong,END)
	game.label(box,"К концу сезона",16,196,230,37,16,game.MILK,game.strong)
	if grain:
		var label: Label=game.label(box,"Зерно   ·   −%s мешк."%game.num(report.grain_used),146,6,176,33,15,game.GOLD,game.strong)
		label.name="GrainUsed"
		label.mouse_filter=Control.MOUSE_FILTER_PASS
		label.tooltip_text="Расход во всех владениях. Один мешок зерна заменяет до 25 голов расхода."

func camp_index() -> int:
	for site: Dictionary in report.sites:
		if site.id==March.Homes.CAMP: return site.pasture
	return -2

func pasture_table() -> void:
	var box: Panel=game.panel(panel,24,448,LEFT,184,game.DARK,game.DIM,5)
	game.button(box,"Пастбища  ·  V",8,3,149,33,plan_ranges,"","active","Сравнить все стоянки прямо сейчас")
	for i in 3: game.label(box,["Корм","Остаток","Прирост"][i],158+90*i,5,90,31,15,game.MUTED,game.strong,END)
	game.stripe(box,16,39,LEFT-32,1,game.DIM)
	var active:=camp_index()
	var first:=floori(maxi(0,active)/3.)*3
	for i in range(first,first+3):
		var field: Dictionary=report.pastures[i]
		var row: Panel=game.panel(box,7,43+(i-first)*33,LEFT-14,32,Color("20504a") if i==active else Color.TRANSPARENT,Color.TRANSPARENT,4)
		if i==active: game.stripe(row,0,4,3,24,game.GOLD)
		var tint: Color=game.MILK if i==active else (game.TEXT if field.allowed else game.MUTED)
		game.label(row,field.title,9,0,140,32,16,tint,game.strong if i==active else game.sans)
		game.label(row,game.num(field.stock),151,0,90,32,16,tint,game.strong,END)
		game.label(row,game.num(field.left),241,0,90,32,16,tint,game.strong,END)
		var gain: String=(signed_amount(field.projected_growth) if field.projected_growth else "0") if field.allowed else ("Бозтау" if field.clan>0 else "Закрыто")
		var color: Color=ink(field.projected_growth) if field.allowed else (game.GOLD if field.clan>0 else game.MUTED)
		game.label(row,"—" if active==-2 else gain,331,0,90,32,16,color,game.strong,END)
		row.mouse_filter=Control.MOUSE_FILTER_PASS
		row.tooltip_text="Ёмкость   %s\nНужно корма   %s\nК следующему сезону   %s"%[game.num(field.capacity),game.num(field.demand),game.num(field.next)]
		if field.clan>0:
			row.tooltip_text+="\nБозтау   ·   "+Count.say(field.clan,Count.HERD,game.num(field.clan))
			if not field.allowed: row.tooltip_text+="\nУ Орды нет права выпаса."
	game.stripe(box,16,144,LEFT-32,1,game.DIM)
	game.label(box,"Прирост стада Орды до вычета расходов.",16,146,LEFT-32,34,15,game.MUTED)

func army_table() -> void:
	var box: Panel=game.panel(panel,484,448,RIGHT,184,game.DARK,game.DIM,5)
	game.label(box,"Войско",16,5,160,31,19,game.GOLD,game.bold)
	game.label(box,"Снабжение",196,5,96,31,15,game.MUTED,game.strong)
	for i in 4: game.label(box,["Бойцы","Золото","Скот","Потери"][i],292+65*i,5,65,31,15,game.MUTED,game.strong,END)
	game.stripe(box,16,39,RIGHT-32,1,game.DIM)
	var list: VBoxContainer=game.scroll_box(box,16,43,RIGHT-24,99)
	list.add_theme_constant_override("separation",1)
	roster=list.get_parent()
	var total_food:=0
	for army: Dictionary in report.armies:
		var row:=Control.new()
		row.custom_minimum_size.y=32
		list.add_child(row)
		var source:="Нет"
		for site: Dictionary in report.sites:
			if site.id==army.source: source=short_name(site)
		game.label(row,army.title,0,0,178,32,15,game.TEXT)
		game.label(row,source,180,0,102,32,15,game.MUTED if army.source>=0 else game.RED)
		var amounts:=[army.size,army.gold,army.food,army.losses]
		for i in amounts.size():
			var tint: Color=game.RED if i==3 and army.losses else game.TEXT
			game.label(row,game.num(amounts[i]),276+65*i,0,65,32,16,tint,game.strong,END)
		total_food+=army.food
	if report.armies.is_empty(): game.label(box,"Войск нет",16,47,212,32,16,game.MUTED)
	game.stripe(box,16,144,RIGHT-32,1,game.DIM)
	game.label(box,"Всего",16,146,146,34,16,game.MILK,game.strong)
	if report.armies.size()>3: game.label(box,"PgUp / PgDn",151,146,138,34,14,game.MUTED)
	var totals:=[report.troops-report.troops_delta,report.upkeep,total_food,-report.troops_delta]
	for i in totals.size(): game.label(box,game.num(totals[i]),292+65*i,146,65,34,16,game.MILK,game.strong,END)

func guidance() -> void:
	var active:=camp_index()
	var district: int=-1
	for s: Dictionary in report.sites:
		if March.Councils.city(s.id):
			district=s.id
			break
	var title:="Род Бозтау" if district<0 else ("Хозяйство Аккалы" if district==March.Homes.CITY else "Округ   ·   "+March.Occupation.title(district))
	var advice:="Местные продукты уменьшают расход скота." if district>=0 else "Стада и помощь рода зависят от выпаса и преданности."
	var tint: Color=game.GOLD
	if report.crisis:
		var gaps:=PackedStringArray()
		if report.gold_gap: gaps.append("золото −"+game.num(report.gold_gap))
		for site: Dictionary in report.sites:
			if site.shortage: gaps.append(short_name(site)+" · скот −"+game.num(site.shortage))
		title="Кризис   /   "+("    ·    ".join(gaps) if gaps.size() else "Войско без снабжения")
		advice="Золото нужно всему ханству, скот — своему хозяйству. Проверьте цены на ярмарке."
		tint=game.RED
	elif report.council.warning:
		title="Род Бозтау   ·   "+report.council.reason
		advice="Преданность ниже 25. В F2 можно вручить дар или передать скот."
		tint=game.RED
	elif active==-1:
		title="Орда в пути"
		advice="В пути нет выпаса и дохода от построек. Зимой стадо несёт потери от холода."
	elif active>=0:
		var field: Dictionary=report.pastures[active]
		var rate: int=field.rate
		var percent:=Count.percent(field.coverage)
		var growth: String=game.signed_num(rate) if rate else "0"
		title="%s    ·    Корма на %d %% стада    ·    Базовый прирост %s %%"%[field.title,percent,growth]
		advice="К следующему сезону корма хватит на %s. "%Count.say(field.next,Count.HERD_OBJECT,game.num(field.next)) if field.next else "К следующему сезону травы не останется. "
		if field.coverage<1.:
			advice+="От нехватки корма часть стада гибнет."
			tint=game.RED
		elif rate<0: advice+="Зимовка защищает стадо от мороза."
		elif report.season%4==3: advice+="Укрытие защищает стадо от потерь из-за мороза."
		elif report.season%4==2: advice+="До весны трава не отрастёт."
		else: advice+="К новому сезону отрастёт до четверти запаса."
	if not report.crisis and not report.council.warning:
		if report.has("purchase_cost"):
			title="Закупка скота   ·   %d золота"%report.purchase_cost
			advice="Скот поступает после выпаса и до кормления. Изменить правило можно на ярмарке."
		elif not previous:
			for line: Dictionary in report.sites:
				if Provisions.near_shortage(line):
					title=short_name(line)+"   ·   Запас меньше сезонного расхода"
					advice="К концу сезона останется %s при расходе %d. Проверьте ярмарку."%[Count.say(line.herd,Count.HERD),Provisions.demand(line)]
					break
		for site: Dictionary in shown:
			if site.taxes or site.get("held",false) or not March.Homes.rebuilding(site.id,site.people-site.people_delta): continue
			title=short_name(site)+"   ·   Возвращение жителей   ·   %d / 100"%site.people
			if site.people_delta>0:
				advice="Из деревень   %s. Рынок и сборы возобновятся после возвращения 100 жителей."%game.signed_num(site.people_delta)
			else:
				advice="Для возвращения семей нужен безопасный путь из деревень и запас еды."
			tint=game.GOLD
			break
	if not report.crisis and not report.council.warning:
		for line: Dictionary in shown:
			if not line.get("cut",0) or line.get("held",false): continue
			title=short_name(line)+"   ·   "+March.Villages.loss(line.id,line.cut)
			advice="Набег снизил поддержку совета на 3. Доходы от рынка и налогов учтены." if previous else "Для поставок освободите деревню до конца сезона. Найти её можно во вкладке «Города»."
			tint=game.RED
			break
	if previous and report.has("departed"):
		for s: Dictionary in report.sites:
			if s.id!=report.departed: continue
			title=March.Occupation.title(s.id)+"   ·   Совет вышел из ханства после расчёта"
			advice="В итоги входит ушедший округ. В нём осталось %s и %s скота."%[Count.say(s.people,Count.PEOPLE,game.num(s.people)),Count.say(s.herd,Count.HERD,game.num(s.herd))]
			tint=game.RED
			break
	var head: Label=game.label(panel,title,25,663,799,30,18,tint,game.strong)
	head.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	head.tooltip_text=title
	head.mouse_filter=Control.MOUSE_FILTER_PASS
	game.label(panel,advice,25,694,799,30,16,game.TEXT)
