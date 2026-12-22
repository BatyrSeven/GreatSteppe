extends RefCounted
## The same army rows serve the camp, convoy and city. A row selection is only
## a preview; the simulation removes troops when the player confirms a route.
const March=preload("res://valley/march.gd")
const Homes=preload("res://valley/households.gd")
var game: Node
var sim: March
enum { TROOPS, RECRUIT, BUILD }
var page:=TROOPS
var show_new:=-1

func _init(root: Node,state: March) -> void:
	game=root
	sim=state

func tab(index: int) -> void:
	if page==index: return
	page=index
	sim.marked.clear()
	sim.measure()
	game.columns.refresh()
	game.orders.updated()

func buy(site: int,action: int) -> void:
	var ok:=sim.purchase(site,action)
	if ok:
		game.sounds.play("coin")
		if action in [Homes.HORSE,Homes.FOOT]: show_new=site
	game.orders.updated(sim.message,not ok)

func relocate() -> void:
	if not sim.meetings.is_empty(): return
	game.columns.finish()
	var moving:=sim.realm.packed
	var ok:=sim.pitch() if moving else sim.pack()
	if ok:
		game.map_text.selected=Homes.CAMP if moving else -1
		page=TROOPS
		game.columns.refresh()
		game.sounds.play("horse" if not moving else "accord")
		if not moving:
			game.view.home()
			game.view.goal=Vector2(sim.realm.camp.x+12,sim.realm.camp.y-9)
		game.sync()
	game.orders.updated(sim.message,not ok)

func display(host: Panel,site: int) -> void:
	var r:=sim.realm
	var city:=site==Homes.CITY
	var caravan:=site==Homes.CAMP and r.packed
	var mine:=r.controls(site) and site!=Homes.TRIBE
	var spec: Dictionary=game.field.sites[site-6]
	var name_text: String="Орда в пути" if caravan else spec.title
	var kind: String=spec.kind
	if site==Homes.TRIBE: kind=r.clan.status()
	if city:
		kind="Оккупация   ·   мир не заключён" if r.occupied else ("Казахское ханство" if r.owned else "Владения Аккалы")
		if not r.occupied: kind=kind+"   ·   ур. %d"%r.level
	if site==Homes.CAMP:
		var zone:=r.pasture(r.camp)
		kind=("%.1f / 40 ОД   ·   Обоз"%March.left(sim.forces[0])).replace(".",",") if caravan else "Стоянка   ·   "+Homes.NAMES[maxi(0,zone)]
	host.visible=true
	host.size.y=635
	game.label(host,name_text,16,8,289,34,22,game.MILK,game.bold)
	game.button(host,"",307,7,40,35,game.select.bind(-1),"close","bare")
	game.label(host,kind,17,43,326,23,15,game.RED if city and r.occupied else game.GOLD,game.strong)
	game.ornament(host,15,75,329)
	for i in 2:
		var col:=16+176*i
		var value: int=r.population[site] if i==0 else r.livestock[site]
		game.icon(host,"people" if i==0 else "herd",col,85,21,game.GOLD)
		game.label(host,"Жители" if i==0 else "Скот",col+27,80,60,31,15,game.MUTED)
		game.label(host,game.num(value),col+86,80,63,31,17,game.MILK,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	game.stripe(host,178,88,1,16,game.DIM)
	if mine:
		for i in 3:
			var x: int=[15,123,217][i]
			var width: int=[104,90,127][i]
			var btn: Button=game.button(host,["Войска","Найм","Постройки"][i],x,121,width,37,tab.bind(i),"","active" if page==i else "flat")
			if page==i:
				game.stripe(host,x+width*.32,155,width*.36,2,game.GOLD)
				btn.grab_focus()
	var y:=170 if mine else 117
	match page if mine else TROOPS:
		RECRUIT: y=recruitment(host,site,y)
		BUILD: y=buildings(host,site,y)
		_: y=armies(host,site,y)
	if site==Homes.TRIBE:
		var c:=r.clan
		game.label(host,c.site_name()+("   ·   к "+c.GROUNDS[c.goal] if c.goal>=0 else ""),16,y,329,29,16,game.MUTED)
		y+=33
		if c.joined:
			var text:="Сбор %d золота   ·   "%c.dues+("На службе" if c.service else "Служба приостановлена")
			game.label(host,text,16,y,329,27,15,game.TEXT)
			y+=31
		game.button(host,"Совет рода" if c.contact else "Встретиться с родом",15,y,329,42,game.diplomacy.open,"dip","active")
		y+=48
	if city:
		game.label(host,"Округ   ·   Сарыбулак и Кумдал",16,y,329,29,16,game.MUTED)
		y+=36
		if r.occupied or not r.owned:
			game.button(host,"Условия мира" if r.occupied else "Дипломатия",15,y,329,41,game.diplomacy.open,"dip","active")
			y+=47
	elif site==Homes.CAMP:
		if caravan and sim.exit_only(0):
			game.label(host,"Право прохода истекло",15,y,329,28,16,game.GOLD,game.strong)
			game.orders.exit_button(host,y+32)
			host.size.y=y+85
			return
		var reason:=sim.pitch_reason() if caravan else ("На следующий сезон" if r.lock_turn==sim.season else "")
		if caravan and not sim.forces[0].plan.is_empty():
			game.button(host,"Отменить переход",15,y,329,36,game.orders.stop_march,"close","flat")
			y+=41
		var hint: String="Сверните до найма или строительства" if not caravan else "Стоянка завершит ход Орды"
		if reason: hint=reason if caravan else "Переезд возможен в следующем сезоне"
		game.label(host,hint,15,y,331,26,15,game.RED if reason else game.MUTED,game.sans)
		y+=31
		game.button(host,"Разбить лагерь   ·   10 ОД" if caravan else "Свернуть ставку",15,y,329,44,relocate,"tent","active",hint,not reason.is_empty() or not sim.meetings.is_empty())
		y+=51
	host.size.y=y+9

func option(host: Panel,site: int,action: int,y: int,glyph: String,title: String,details: String,hint: String) -> void:
	var r:=sim.realm
	var why:=r.unavailable(site,action,sim.season)
	var built:=action in r.buildings
	var maxed:=action==Homes.UPGRADE and r.level>=10
	var card: Panel=game.panel(host,15,y,329,105,game.DEEP,game.DIM,5)
	card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	game.icon(card,glyph,12,15,25,game.GOLD)
	game.label(card,title,46,8,178,37,17,game.MILK,game.strong)
	game.label(card,details,13,46,306,24,15,game.TEXT)
	if built or maxed:
		game.label(card,"Готово" if built else "Предел",218,9,98,36,16,game.GREEN,game.strong,HORIZONTAL_ALIGNMENT_CENTER)
		if built:
			var active: bool=r.buildings[action]<=sim.season
			if not active: hint="Начнёт действовать со след. сезона"
			elif r.packed: hint="В пути действие приостановлено"
			elif action==Homes.TENT: hint="Торговля идёт" if sim.market_open() else "Нужен мир и открытый путь рядом"
			else: hint="Зимой прироста нет" if sim.season%4==3 else "Действует на стоянке"
		if maxed: hint="Достигнут высший уровень города"
		why=""
	else:
		if not sim.meetings.is_empty(): why="Дождитесь соединения войск"
		var price:=r.cost(action)
		var tip: String=why if why else "%s   ·   %d золота из казны"%[title,price]
		var button: Button=game.button(host,str(price),236,y+9,96,36,buy.bind(site,action),"gold","active",tip,not why.is_empty())
		button.set_meta("purchase",action)
	game.label(card,why if why else hint,13,71,306,25,15,game.RED if why else game.MUTED)

func recruitment(host: Panel,site: int,y: int) -> int:
	var camp:=site==Homes.CAMP
	var trained:=0
	for row: Dictionary in sim.stationed(site):
		if row.get("ready",0)>sim.season: trained+=row.size_now
	var next: String=March.SEASONS[(sim.season+1)%4].to_lower()+" "+str(1465+floori((sim.season+1)/4.))
	game.label(host,"Готовность   ·   "+next,16,y,328,31,17,game.GOLD,game.strong)
	y+=39
	for action: int in [Homes.HORSE,Homes.FOOT]:
		if not camp and action==Homes.HORSE: continue
		var horse:=action==Homes.HORSE
		var count: int=Homes.RECRUITS[action]
		var speed:=March.speed({"foot":0 if horse else count})
		var details: String="%d жителей   ·   %d ОД за сезон"%[count,speed]
		var hint: String="Степная конница   ·   только в ставке" if horse else ("В ставке один отряд за сезон" if camp else "В городе нет сезонного лимита")
		option(host,site,action,y,"horse" if horse else "foot","%s   ·   %d"%[Homes.ACTIONS[action],count],details,hint)
		y+=113
	if not camp:
		game.label(host,"Конницу нанимают в ханской ставке.",16,y,328,27,15,game.MUTED)
		y+=31
	game.label(host,"На обучении   ·   "+game.num(trained),16,y,327,28,16,game.GREEN if trained else game.MUTED,game.strong)
	game.label(host,"Нужно оставить хотя бы 100 жителей.",16,y+28,327,27,15,game.MUTED)
	return y+66

func buildings(host: Panel,site: int,y: int) -> int:
	var r:=sim.realm
	if site==Homes.CITY:
		game.label(host,"Развитие Аккалы   ·   %d из 10"%r.level,16,y,329,31,17,game.GOLD,game.strong)
		for i in 10: game.stripe(host,16+33*i,y+38,29,5,game.GOLD if i<r.level else game.DIM)
		var text: String="Улучшить город" if r.level<10 else "Город развит"
		option(host,site,Homes.UPGRADE,y+60,"city",text,"Уровень %d   →   %d"%[r.level,mini(10,r.level+1)] if r.level<10 else "Уровень 10 из 10","Улучшение останется в округе")
		game.label(host,"Каждый уровень даёт +3 золота за сезон.",16,y+175,329,25,15,game.MUTED)
		return y+211
	game.label(host,"Переносные постройки   ·   %d из 2"%r.buildings.size(),16,y,329,31,17,game.GOLD,game.strong)
	y+=39
	option(host,site,Homes.TENT,y,"trade",Homes.ACTIONS[Homes.TENT],"+3 золота у открытого пути","Со следующего сезона, в радиусе 10")
	option(host,site,Homes.PEN,y+113,"herd",Homes.ACTIONS[Homes.PEN],"+2 п. п. к приросту стада на выпасе","Со следующего сезона, кроме зимы")
	game.label(host,"Постройки переезжают вместе с Ордой.",16,y+228,330,28,15,game.MUTED)
	return y+268

func armies(host: Panel,site: int,y: int) -> int:
	var r:=sim.realm
	var rows:=sim.stationed(site)
	var mine:=r.controls(site) and (site!=Homes.TRIBE or r.clan.service)
	var total:=March.Squads.amount(rows)
	var title: String="Гарнизон" if site==Homes.CITY else "Охрана"
	if total>0 and not (site==Homes.CITY and r.occupied):
		title+="  ·  "+March.Commanders.chief(site).name
	game.label(host,"%s  ·  %d"%[title,total],16,y,214,30,16,game.GOLD,game.strong)
	if mine and not sim.marked.is_empty():
		game.button(host,"Сбросить",232,y,111,30,game.orders.list.toggle.bind(-1),"","bare")
	y+=35
	var height:=mini(4 if not (site==Homes.CAMP and r.packed) else 3,rows.size())*50
	if rows.is_empty():
		game.label(host,"Нет прикреплённых отрядов",16,y,327,28,16,game.MUTED)
		y+=35
	else:
		var items: VBoxContainer=game.scroll_box(host,15,y,329,height)
		items.add_theme_constant_override("separation",5)
		game.orders.list.scroll=items.get_parent()
		for row: Dictionary in rows:
			game.orders.list.row_view(items,row,mine and not (site==Homes.CAMP and sim.exit_only(0)) and sim.meetings.is_empty(),309 if rows.size()*50>height else 329)
		if show_new==site:
			show_new=-1
			game.orders.list.scroll.set_deferred("scroll_vertical",rows.size()*50)
		y+=height
		if mine:
			var hint: String="Отметьте отряды для выхода по ПКМ"
			if site==Homes.CAMP and r.packed: hint="Автоматический выход в конце сезона" if sim.exit_only(0) else "ПКМ по земле   ·   вести обоз"
			if sim.dispatching(): hint=("ПКМ   ·   вывести %d   /   %.1f ОД"%[March.number(sim.movers()),March.left(sim.movers())]).replace(".",",")
			game.label(host,hint,15,y,329,30,15,game.GOLD if sim.dispatching() else game.MUTED,game.strong)
			y+=34
	var field: Array=[]
	for unit: Dictionary in sim.forces.values():
		if unit.id==0: continue
		var stationed_here: bool=mine and not unit.foreign and unit.p.distance_to(r.clan.gate if site==Homes.TRIBE else Homes.GATE if site==Homes.CITY else (r.camp if r.packed else r.rally))<=2.5
		if unit.source==site or stationed_here: field.append(unit)
	if not field.is_empty():
		game.label(host,"В поле   ·   %d"%field.size(),16,y,320,25,15,game.MUTED,game.strong)
		y+=29
		var count:=mini(2,field.size())
		var group: VBoxContainer=game.scroll_box(host,15,y,329,45*count)
		for unit: Dictionary in field:
			var title_text: String="Дозор" if unit.foreign else ("Конница" if not unit.foot else ("Пехота" if not unit.horse else "Смешанное войско"))
			if unit.leader>=0: title_text=sim.leaders.leading(unit).army
			elif unit.source!=site: title_text+=" у ворот" if site==Homes.CITY else " у ставки"
			var btn: Button=game.button(group,"%s   ·   %d"%[title_text,March.number(unit)],0,0,298,38,game.orders.choose.bind(unit.id,true),"mixed" if unit.horse and unit.foot else ("horse" if unit.horse else "foot"),"flat","Перейти к войску")
			btn.custom_minimum_size.y=38
		y+=45*count+4
	return y+6
