extends Control
## The historical page reads its own snapshot, including the old army roster.
const March=preload("res://valley/march.gd")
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
var previous:=false
var fair:=false
var report: Dictionary
var roster: ScrollContainer
var return_focus: Control

func setup(root: Node,state: March) -> void:
	game=root
	sim=state
	theme=game.skin
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func open() -> void:
	if visible or sim.encounter or sim.realm.defeated or game.hidden_ui: return
	if game.help.visible or game.orders.open_book or game.diplomacy.visible or game.command_window.visible: return
	game.orders.cancel_aim()
	game.columns.finish()
	game.view.drag=0
	game.view.velocity=Vector2.ZERO
	return_focus=get_viewport().gui_get_focus_owner()
	game.hud.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_DISABLED
	show()
	select_tab(false)

func close() -> void:
	hide()
	game.hud.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_INHERITED
	if is_instance_valid(return_focus) and return_focus.is_visible_in_tree():
		return_focus.grab_focus()
	else:
		# The HUD is rebuilt on resize, so the original button may no longer exist.
		game.resources.cells[0].grab_focus()

func select_tab(history: bool,market:=false) -> void:
	fair=market
	if history and sim.previous_budget.is_empty(): return
	previous=history
	report=sim.previous_budget if previous else sim.forecast()
	layout()

func _input(event: InputEvent) -> void:
	if not visible or fair or not event is InputEventKey or not event.pressed: return
	if event.keycode in [KEY_PAGEUP,KEY_PAGEDOWN]:
		roster.scroll_vertical+=(-1 if event.keycode==KEY_PAGEUP else 1)*90
		get_viewport().set_input_as_handled()

func layout() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	game.panel(self,0,0,size.x,size.y,Color("051214ac"))
	var height: int=H if not fair else 333+166*report.sites.size()
	panel=game.panel(self,roundf((size.x-W)*.5),roundf((size.y-height)*.5),W,height,game.DEEP,game.GOLD,8)
	game.art(panel,game.SEAL,24,15,58,58)
	var caption: String=report.date.to_upper()+("    /    ИТОГИ СЕЗОНА" if previous else "    /    ПРОГНОЗ НА КОНЕЦ СЕЗОНА")
	game.label(panel,caption,99,11,480,24,14,game.GOLD,game.strong)
	game.label(panel,"Хозяйство ханства",97,32,480,43,29,game.MILK,game.bold)
	var empty:=sim.previous_budget.is_empty()
	var current: Button=game.button(panel,"Прогноз",471,22,151,44,select_tab.bind(false),"rise","flat" if previous or fair else "active")
	var market: Button=game.button(panel,"Ярмарка",632,22,159,44,select_tab.bind(false,true),"herd","active" if fair else "flat","Купить или продать скот")
	var past: Button=game.button(panel,"Итоги сезона",802,22,191,44,select_tab.bind(true),"book","active" if previous else "flat","Завершите первый сезон" if empty else sim.previous_budget.date,empty)
	game.button(panel,"",1020,22,44,44,close,"close","flat","К карте   ·   Esc или F3")
	game.ornament(panel,24,88,W-48)
	summary()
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
	game.button(panel,"К карте",835,669,229,49,close,"map","gold","Вернуться к карте   ·   Esc или F3")
	(past if previous else current).grab_focus()

func show_fair(height: int) -> void:
	game.label(panel,"Торговля скотом",25,192,315,38,22,game.MILK,game.bold)
	game.label(panel,"Одна сделка за сезон для каждого хозяйства. Расчёт сразу.",366,193,695,36,17,game.MUTED,game.sans,END)
	for i in report.sites.size():
		var site: Dictionary=report.sites[i]
		var box: Panel=game.panel(panel,24,242+166*i,W-48,151,game.DARK,game.DIM,6)
		game.icon(box,"city" if site.id==March.Homes.CITY else "tent",18,18,37)
		game.label(box,site.title,69,11,272,44,22,game.MILK,game.bold)
		var herd: int=sim.realm.livestock[site.id]
		game.label(box,"Сейчас   "+game.num(herd)+" голов",21,59,302,32,18,game.TEXT,game.strong)
		game.label(box,"К концу сезона   "+game.num(site.herd),21,96,302,31,16,game.RED if site.shortage else game.MUTED)
		game.stripe(box,337,16,1,119,game.DIM)
		var last: Dictionary=sim.realm.last_fair.get(site.id,{})
		if last.get("season",-1)==sim.season:
			var deal: String=("Куплено %d голов за %d золота"%[March.Homes.LOT,March.Homes.BUY_PRICE] if last.buy else "Продано %d голов за %d золота"%[March.Homes.LOT,March.Homes.SELL_PRICE])
			game.label(box,deal,370,31,639,43,20,game.GREEN,game.strong)
			game.label(box,"Новая сделка будет доступна в следующем сезоне.",370,79,639,35,17,game.TEXT)
		else:
			for j in 2: offer(box,site.id,j==0,356+342*j)
	game.ornament(panel,24,height-80,W-48)
	game.label(panel,"Для ставки нужен мир и стоянка в пределах 10 единиц от Шёлкового пути.",25,height-66,803,47,17,game.TEXT)
	game.button(panel,"К карте",835,height-67,229,49,close,"map","gold","Вернуться к карте   ·   Esc или F3")

func offer(box: Panel,site: int,buy: bool,x: int) -> void:
	var why:=sim.exchange_error(site,buy)
	var price: int=March.Homes.BUY_PRICE if buy else March.Homes.SELL_PRICE
	var title: String=("Купить" if buy else "Продать")+" %d   ·   %s"%[March.Homes.LOT,game.signed_num(-price if buy else price)]
	game.button(box,title,x,15,322,46,deal.bind(site,buy),"gold","active" if buy else "flat",why,not why.is_empty())
	if why:
		game.label(box,why,x,72,322,44,15,game.MUTED,game.sans,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var plan:=March.Economy.forecast(sim,site,buy)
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
		game.icon(box,Bar.GLYPHS[i],x+16,10,21)
		game.label(box,Bar.TITLES[i],x+45,7,86,26,15,game.TEXT,game.strong)
		game.label(box,signed_amount(change),x+130,7,62,26,16,ink(change),game.strong,END)
		game.label(box,game.num(value-change),x+15,35,69,31,17,game.MUTED)
		game.label(box,"→",x+89,33,27,35,21,game.GOLD,game.strong,HORIZONTAL_ALIGNMENT_CENTER)
		game.label(box,game.num(value),x+108,33,84,35,21,game.MILK,game.strong,END)

func account(x: int,w: int,title: String,lines: Array) -> Panel:
	var box: Panel=game.panel(panel,x,195,w,237,game.DARK,game.DIM,5)
	game.label(box,title,16,6,189,33,19,game.GOLD,game.bold)
	for i in report.sites.size():
		var name_text: String=short_name(report.sites[i])
		game.label(box,name_text,w-16-114*(report.sites.size()-i),6,114,33,15,game.TEXT,game.strong,END)
	game.stripe(box,16,43,w-32,1,game.DIM)
	for i in lines.size(): game.label(box,lines[i],16,47+28*i,w-260,28,16,game.TEXT)
	game.stripe(box,16,193,w-32,1,game.LINE)
	return box

func short_name(site: Dictionary) -> String:
	return "Ставка" if site.title=="Ханская ставка" else site.title

func column(box: Panel,index: int,entries: Array) -> void:
	var x: int=int(box.size.x)-16-114*(report.sites.size()-index)
	for i in entries.size():
		var item: int=entries[i]
		game.label(box,signed_amount(item),x,47+28*i,114,28,17,ink(item),game.strong,END)

func gold_account() -> void:
	var box:=account(24,LEFT,"Золото",["Налоги с провинций","Ремесло","Рынок","Торговля","Содержание войск"])
	for i in report.sites.size():
		var site: Dictionary=report.sites[i]
		var cost:=0
		for army: Dictionary in report.armies:
			if army.source==site.id: cost+=army.gold
		column(box,i,[site.taxes,site.crafts,site.market,site.trade,-cost])
	game.label(box,"Доход   "+game.num(report.income)+"       Расход   "+game.num(report.upkeep),16,196,278,37,16,game.MILK,game.strong)
	var balance: int=report.income-report.upkeep
	game.label(box,signed_amount(balance),316,196,112,37,19,ink(balance),game.strong,END)

func herd_account() -> void:
	var box:=account(484,RIGHT,"Скот, голов",["Прирост стада","Питание жителей","Продукты из деревни","Снабжение войск","Прирост за вычетом расходов"])
	for i in report.sites.size():
		var site: Dictionary=report.sites[i]
		column(box,i,[site.growth,-site.food,site.village,-site.upkeep,site.herd_delta-site.shortage])
		var x: int=RIGHT-16-114*(report.sites.size()-i)
		game.label(box,game.num(site.herd),x,196,114,37,19,game.MILK,game.strong,END)
	game.label(box,"К концу сезона",16,196,230,37,16,game.MILK,game.strong)

func camp_index() -> int:
	for site: Dictionary in report.sites:
		if site.id==March.Homes.CAMP: return site.pasture
	return -2

func pasture_table() -> void:
	var box: Panel=game.panel(panel,24,448,LEFT,184,game.DARK,game.DIM,5)
	game.label(box,"Пастбища",16,5,147,31,19,game.GOLD,game.bold)
	for i in 3: game.label(box,["Корм","Остаток","Прирост"][i],158+90*i,5,90,31,15,game.MUTED,game.strong,END)
	game.stripe(box,16,39,LEFT-32,1,game.DIM)
	var active:=camp_index()
	for i in report.pastures.size():
		var field: Dictionary=report.pastures[i]
		var row: Panel=game.panel(box,7,43+i*33,LEFT-14,32,Color("20504a") if i==active else Color.TRANSPARENT,Color.TRANSPARENT,4)
		if i==active: game.stripe(row,0,4,3,24,game.GOLD)
		var tint: Color=game.MILK if i==active else (game.TEXT if field.allowed else game.MUTED)
		game.label(row,field.title,9,0,140,32,16,tint,game.strong if i==active else game.sans)
		game.label(row,game.num(field.stock),151,0,90,32,16,tint,game.strong,END)
		game.label(row,game.num(field.left),241,0,90,32,16,tint,game.strong,END)
		var gain: String=(signed_amount(field.projected_growth) if field.projected_growth else "0") if field.allowed else "Закрыто"
		var color: Color=ink(field.projected_growth) if field.allowed else game.MUTED
		game.label(row,"—" if active==-2 else gain,331,0,90,32,16,color,game.strong,END)
		row.tooltip_text="Ёмкость   %s\nНужно корма   %s\nК следующему сезону   %s"%[game.num(field.capacity),game.num(field.demand),game.num(field.next)]
	game.stripe(box,16,144,LEFT-32,1,game.DIM)
	game.label(box,"Прирост при выборе стоянки, до расходов.",16,146,LEFT-32,34,15,game.MUTED)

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
	var title:="Хозяйство Аккалы"
	var advice:="Местные продукты уменьшают расход скота."
	var tint: Color=game.GOLD
	if report.crisis:
		var gaps:=PackedStringArray()
		if report.gold_gap: gaps.append("золото −"+game.num(report.gold_gap))
		for site: Dictionary in report.sites:
			if site.shortage: gaps.append(short_name(site)+" · скот −"+game.num(site.shortage))
		title="Кризис   /   "+("    ·    ".join(gaps) if gaps.size() else "Войско без снабжения")
		advice="Золото нужно всему ханству, скот — своему хозяйству. Проверьте цены на ярмарке."
		tint=game.RED
	elif active==-1:
		title="Орда в пути"
		advice="В пути нет выпаса и дохода от построек. Зимой стадо несёт потери от холода."
	elif active>=0:
		var field: Dictionary=report.pastures[active]
		var rate: int=field.rate
		var percent:=mini(99,(mini(99,roundi(field.coverage*100)) if field.coverage<1. else 100)) if field.coverage<1. else 100
		var growth: String=game.signed_num(rate) if rate else "0"
		title="%s    ·    Корма на %d %% стада    ·    Базовый прирост %s %%"%[field.title,percent,growth]
		advice="К следующему сезону корма на %s голов. "%game.num(field.next)
		if field.coverage<1.:
			advice+="От нехватки корма часть стада гибнет."
			tint=game.RED
		elif rate<0: advice+="Зимовка защищает стадо от мороза."
		else: advice+="Зимой запас корма не пополняется."
	game.label(panel,title,25,663,799,30,18,tint,game.strong)
	game.label(panel,advice,25,694,799,30,16,game.TEXT)
