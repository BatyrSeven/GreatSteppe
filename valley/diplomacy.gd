extends Control
## The overview uses the same camera and holdings as the map. Only the settled
## polity owns a province. The two mobile factions are anchored at their camps.
const Count=preload("res://valley/counts.gd")
const March=preload("res://valley/march.gd")
const KHAN:=0
const CITY:=1
const TRIBE:=2
const NAMES:=["Казахское ханство","Владения Аккалы","Род Бозтау"]
const SITES:=[9,6,10]
const Crests=preload("res://valley/insignia.gd")
const Faces=preload("res://valley/portraits.gd")
const TINT:=[Color("64d0bd"),Color("ebb469"),Color("c5b9f1")]
var game: Node
var sim: March
var panel: Panel
var chips: Array[Button]=[]
var selection:=CITY
const Pact=March.Treaties
const Council=preload("res://valley/council.gd")
var council:=Council.new()
var embassy:=false
var pending:=""
var confirming:=false
var peace_choice:=-1
var saved: Dictionary={}
const Audience=preload("res://valley/audience.gd")
var gathering: Audience
var anchors: Array[Vector2]=[]

func setup(root: Node,state: March) -> void:
	game=root
	sim=state
	council.setup(self,state,root)
	theme=game.skin
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	hide()

func open_actor(actor: int=-1,category: int=-1,letters:=false) -> void:
	if not sim.politics.active:
		open()
		if actor==10: choose(TRIBE)
		if actor==6: choose(CITY)
		return
	if visible and is_instance_valid(gathering):
		if category==4: gathering.holdings()
		elif actor in March.Sovereignty.ACTORS: gathering.select_actor(actor)
		return
	if sim.encounter or sim.realm.defeated or game.help.visible or game.orders.open_book or game.orders.warning or sim.ending: return
	if game.land_window.visible or game.session.visible or game.budget_window.visible or game.court_window.visible: return
	game.orders.cancel_aim()
	game.columns.finish()
	game.view.drag=0
	game.view.velocity=Vector2.ZERO
	var cam: Camera3D=game.view
	saved={"goal":cam.goal,"zoom":cam.zoom_goal,"tilt":cam.tilt_goal,"yaw":cam.yaw_goal,"theme":game.theme_layer,
		"bearing":cam.bearing,"view_tilt":cam.tilt,"scale":cam.scale_height,"focus":cam.focus,"atlas":game.atlas,
		"attention":get_viewport().gui_get_focus_owner()}
	game.hud.hide()
	game.map_text.hide()
	game.orders.hide()
	game.field.land.set_shader_parameter("show_march",false)
	for node in get_children():
		remove_child(node)
		node.queue_free()
	mouse_filter=Control.MOUSE_FILTER_STOP
	show()
	gathering=Audience.new()
	add_child(gathering)
	gathering.setup(self,actor,category,letters)
	queue_redraw()
	game.sounds.play("page")

func open() -> void:
	if sim.politics.active:
		open_actor()
		return
	if sim.encounter or sim.realm.defeated or visible or game.help.visible or game.orders.open_book or game.orders.warning: return
	game.orders.cancel_aim()
	game.view.drag=0
	game.orders.tell("")
	game.columns.finish()
	var cam: Camera3D=game.view
	saved={"goal":cam.goal,"zoom":cam.zoom_goal,"tilt":cam.tilt_goal,"yaw":cam.yaw_goal}
	cam.goal=Vector2(-52,-3)
	cam.yaw_goal=0.
	cam.preset(3)
	game.hud.hide()
	game.map_text.hide()
	game.orders.hide()
	game.field.land.set_shader_parameter("show_march",false)
	council.reset()
	selection=TRIBE if game.map_text.selected==10 or sim.realm.clan.leaving(sim) else CITY
	confirming=false
	peace_choice=-1
	pending=""
	embassy=false
	show()
	layout()

func close() -> void:
	if not visible: return
	hide()
	if is_instance_valid(gathering):
		remove_child(gathering)
		gathering.queue_free()
		gathering=null
		game.theme_layer=saved.theme
		game.atlas=saved.atlas
		game.view.focus=saved.focus
		game.view.bearing=saved.bearing
		game.view.tilt=saved.view_tilt
		game.view.scale_height=saved.scale
		game.view.aim()
		mouse_filter=Control.MOUSE_FILTER_IGNORE
	if sim.realm.packed and game.map_text.selected==March.Homes.CAMP and sim.selected<0:
		game.map_text.selected=-1
		sim.choose(0)
	var cam: Camera3D=game.view
	cam.goal=saved.goal
	cam.zoom_goal=saved.zoom
	cam.tilt_goal=saved.tilt
	cam.yaw_goal=saved.yaw
	game.field.land.set_shader_parameter("relations",0)
	game.hud.show()
	game.map_text.show()
	game.orders.show()
	game.columns.refresh()
	game.sync()
	game.show_detail()
	if is_instance_valid(saved.get("attention")) and saved.attention.is_visible_in_tree() and not saved.attention.is_queued_for_deletion(): saved.attention.grab_focus()
	if sim.court.pending: game.court_window.open()
	confirming=false
	peace_choice=-1
	pending=""
	embassy=false

func back() -> void:
	if is_instance_valid(gathering):
		if gathering.explained: gathering.render()
		else: gathering.back()
		return
	if selection==TRIBE and council.tab=="lease": council.select_ground(2)
	elif selection==TRIBE and council.tab: choose(TRIBE)
	elif confirming or peace_choice>=0 or pending or embassy: choose(CITY)
	else: close()

func choose(id: int) -> void:
	if is_instance_valid(gathering):
		gathering.select_actor(sim.politics.state if id==KHAN else SITES[id])
		return
	council.reset()
	selection=id
	confirming=false
	peace_choice=-1
	pending=""
	embassy=false
	layout()

func request_war() -> void:
	confirming=true
	layout()

func agree(declare: bool) -> void:
	if selection!=CITY or sim.war or (declare and not confirming): return
	sim.treaty(declare)
	game.sounds.play("danger" if declare else "accord")
	choose(CITY)

func rent(accepted: Dictionary={}) -> void:
	if selection!=CITY or sim.grazing_error():
		choose(CITY)
		return
	var offer:=March.Economy.winter_offer(sim)
	if (offer.short or accepted) and offer!=accepted:
		pending="lease"
		layout()
		return
	if sim.rent_winter(accepted):
		game.sounds.play("coin")
		choose(CITY)

func winter_tip(offer: Dictionary,second:=false) -> String:
	var tip:="Два сезона с момента стоянки Бозтау." if second else "Два сезона, включая этот."
	var name:="Орда" if second else "Бозтау"
	if offer.other>0:
		tip+="\n%s · %s. Последний сезон права — %s."%[name,Count.say(offer.other,Count.HERD,game.num(offer.other)),March.calendar(offer.until-1).to_lower()]
	for period: Dictionary in offer.periods:
		tip+="\n%s   ·   корм на %s из %s"%[March.calendar(period.turn),game.num(period.stock),Count.say(period.demand,Count.HERD,game.num(period.demand))]
	return tip+"\nРасчёт по действующим правам и нынешнему поголовью."

func winter_terms(offer: Dictionary,second:=false,renew:=false) -> void:
	var herd: String=Count.say(offer.herd,Count.HERD,game.num(offer.herd))
	game.label(panel,("Бозтау" if second else "Орда")+"   ·   "+herd,19,399,351,27,17,game.MILK,game.strong)
	var other:="Орда" if second else "Бозтау"
	var right:="Других договоров на эти сезоны нет."
	if offer.other>0: right="%s   ·   %s   ·   ещё "%[other,game.num(offer.other)]+Count.say(offer.until-offer.start,Count.SEASONS)
	game.label(panel,right,19,425,351,27,15,game.GOLD if offer.other else game.MUTED)
	for i in 2:
		var period: Dictionary=offer.periods[i]
		var color: Color=game.GREEN if period.stock>=period.demand else game.RED
		var box: Panel=game.panel(panel,17,460+i*66,355,60,game.DEEP,game.LINE,4)
		game.label(box,March.calendar(period.turn),12,3,205,27,17,game.MILK,game.strong)
		game.label(box,"Корм   %d %%"%Count.percent(period.coverage),210,3,132,27,16,color,game.bold,HORIZONTAL_ALIGNMENT_RIGHT)
		game.label(box,"Запас   %s"%game.num(period.stock),12,29,144,26,15,game.TEXT)
		game.label(box,"Нужно   %s"%game.num(period.demand),153,29,189,26,15,game.TEXT,game.sans,HORIZONTAL_ALIGNMENT_RIGHT)
	var warning:="Корма хватит при таком поголовье."
	if offer.short: warning="Корм поделят по числу голов." if offer.other>0 and (offer.until>offer.start+1 or offer.periods[0].coverage<1.) else "От голода часть стада может погибнуть."
	game.label(panel,warning,19,591,351,28,16,game.RED if offer.short else game.GREEN,game.strong)
	if offer.start%4==2:
		game.label(panel,"До весны трава уже не отрастёт.",19,617,351,27,16,game.MUTED)
	else:
		game.label(panel,"Расчёт по нынешнему поголовью.",19,617,351,27,16,game.MUTED)
	if second:
		var due:="За стоянку Аккала получит %d золота."%March.Homes.GRAZING_FEE
		game.label(panel,due,19,646,351,27,16,game.GOLD)
		var detail:="По дороге условия могут измениться." if offer.start>sim.season else "Можно выбрать другой выпас."
		if renew: detail="В пути нужно продлить проход."
		game.label(panel,detail,19,674,351,27,16,game.RED if renew else game.MUTED)
	else:
		game.label(panel,"Последний сезон выпаса   ·   "+March.calendar(offer.start+1),19,655,351,30,15,game.GOLD)

func page(to_embassy: bool) -> void:
	embassy=to_embassy
	layout()

func negotiate(key: String) -> void:
	if selection!=CITY: return
	if key in ["union","revoke","cancel"] and not pending:
		pending=key
		layout()
		return
	if pending and pending!=key: return
	if not sim.accords.act(sim,key): return
	game.sounds.play("coin" if key=="gift" else "accord")
	pending=""
	if sim.realm.owned: embassy=false
	layout()

func terms(term: int) -> void:
	peace_choice=term
	layout()

func sign_peace() -> void:
	if peace_choice<0 or not sim.accords.sign(sim,peace_choice): return
	game.sounds.play("accord")
	game.show_detail()
	choose(CITY)

func title_for(id: int) -> String:
	if id==CITY and sim.realm.owned: return "Округ Аккалы"
	return NAMES[id]

func status(id: int) -> String:
	if id==KHAN: return "Ваша держава"
	if id==TRIBE: return sim.realm.clan.status()
	if sim.realm.owned: return "В составе ханства"
	if sim.realm.occupied: return "Оккупация"
	if sim.war: return "Война"
	var a:=sim.accords
	var state: String=Pact.TERMS[a.status] if a.status!=Pact.WHITE else ("Союз" if a.allied(sim.season) else ("Проход открыт" if sim.passage else "Мир"))
	return state+"   ·   %+d"%a.standing

func color_for(id: int) -> Color:
	if id==TRIBE and sim.realm.clan.hostile: return game.RED
	if id==TRIBE and sim.realm.clan.joined: return TINT[KHAN]
	if id==CITY and sim.realm.owned: return TINT[KHAN]
	if id==CITY and sim.war: return game.RED
	if id==CITY and sim.passage: return game.GREEN
	return TINT[id]

func banner(host: Control,id: int,x: float,y: float,width: float) -> Button:
	var active:=selection==id
	var cell: Button=game.button(host,"",x,y,width,66,choose.bind(id),"","active" if active else "flat",title_for(id))
	var accent:=color_for(id)
	var edge: Color=accent if active else game.LINE
	cell.add_theme_stylebox_override("normal",game.box(Color("1c4743") if active else Color("102526f9"),edge,6))
	if width>=350 and id!=KHAN:
		Faces.show(game,cell,sim.chief_at(SITES[id]),6,10,46)
	else:
		game.art(cell,Crests.plates[Crests.landmark(SITES[id])],7,10,46,46)
	game.label(cell,title_for(id),58,4,width-62,32,18,game.MILK,game.strong)
	if width>=350 and sim.rivals.active and ((id==CITY and not sim.realm.owned) or (id==TRIBE and not sim.realm.clan.joined)):
		var motive: String=sim.Neighbours.MOTIVES[sim.rivals.city if id==CITY else sim.rivals.clan]
		game.label(cell,motive,width-127,7,111,26,14,game.GOLD,game.sans,HORIZONTAL_ALIGNMENT_RIGHT)
		var news:=sim.rivals.city_news if id==CITY else sim.rivals.clan_news
		if news: cell.tooltip_text=title_for(id)+" · "+motive+"\n"+news
	game.label(cell,status(id),59,33,width-63,25,15,accent,game.strong)
	return cell

func layout() -> void:
	if not visible: return
	if is_instance_valid(gathering):
		gathering.render()
		return
	for node in get_children():
		remove_child(node)
		node.queue_free()
	chips.clear()
	anchors.clear()
	var w:=size.x
	panel=game.panel(self,24,24,389,782 if selection==TRIBE else (768 if selection==CITY else 590),Color("0c2122f9"),game.GOLD,7)
	game.art(panel,game.BADGE,19,18,57,57)
	game.label(panel,"Дипломатия",88,12,293,43,28,game.MILK,game.bold)
	game.label(panel,sim.date().to_upper()+"    /    ДОЛИНА ШУ",90,53,277,22,14,game.GOLD,game.strong)
	game.ornament(panel,18,90,353)
	for i in 3:
		banner(panel,i,17,107+74*i,355)
		chips.append(banner(self,i,0,0,269))
		anchors.append(Vector2.ZERO)
	game.ornament(panel,18,342,353)
	details()
	var close_box: Panel=game.panel(self,w-224,24,200,56,game.DEEP,game.LINE,6)
	game.button(close_box,"К карте   Esc",6,6,188,44,close,"close","flat")
	game.button(self,"Земли   ·   F6",w-224,90,200,47,game.land_window.open,"city","active")
	var resources:=preload("res://valley/resources.gd").new()
	resources.setup(game,sim,self,430,w-240,18,true)
	var key: Panel=game.panel(self,(w+413-590)*.5,size.y-75,590,50,Color("0c2122f6"),game.LINE,6)
	game.art(key,Crests.plates[Crests.AKKALA],13,8,33,33)
	game.label(key,"Граница владений",53,6,197,38,16,game.MILK,game.strong)
	game.art(key,Crests.plates[Crests.CAMP],255,8,33,33)
	game.label(key,"Ставки кочевых фракций",298,6,277,38,16,game.MILK,game.strong)
	game.field.land.set_shader_parameter("relations",3 if sim.war else (2 if sim.passage else 1))
	place_chips()

func lines_at(lines: Array,y:=403) -> void:
	for i in lines.size():
		game.label(panel,lines[i],19,y+i*28,353,27,16,game.TEXT if i<2 else game.MUTED,game.sans)

func action(key: String,title: String,x: int,y: int,w: int,tip: String,style:="flat") -> void:
	var reason:=sim.accords.error(sim,key)
	game.button(panel,title,x,y,w,42,negotiate.bind(key),"",style,reason if reason else tip,not reason.is_empty())

func confirm_row(title: String,accept: Callable,danger:=false) -> void:
	game.button(panel,"Отмена",17,702,128,45,choose.bind(CITY),"","flat")
	game.button(panel,title,154,702,218,45,accept,"","war" if danger else "active")

func details() -> void:
	var r:=sim.realm
	var a:=sim.accords
	var headline:=council.heading() if selection==TRIBE else title_for(selection)
	if peace_choice>=0: headline=Pact.TERMS[peace_choice]
	if confirming: headline="Объявить войну?"
	if pending: headline={"union":"Присяга города","cancel":"Разрыв торговли","revoke":"Закрыть проход?","lease":"Корма на два сезона мало"}[pending]
	game.label(panel,headline,19,356,353,39,22,game.MILK,game.bold)
	match selection:
		KHAN:
			var home: String=("Обоз в пути" if r.packed else "Ханская ставка")+"   ·   "+Count.say(r.population[9],Count.PEOPLE)
			lines_at(["Ваша держава","Орда утрачена" if r.lost_camp else home,"Войска ханства   ·   %d"%sim.total(),"Округ Аккалы" if r.owned else "Городов во владении нет."])
		TRIBE: council.show()
		CITY:
			if sim.war:
				war_terms()
			elif r.owned:
				panel.size.y=597
				lines_at(["Наместник   ·   "+sim.chief_at(6).name,"Аккала   ·   уровень %d"%r.level,"Деревни   ·   Сарыбулак и Кумдал","С населения взимаются налоги.","Гарнизон содержит ханство."])
			elif confirming:
				lines_at(["Противник   ·   Владения Аккалы","Война затронет весь округ.","Договоры и проводка прекратятся.","Орда лишится права на зимовку.","Отношения с городом −40."])
				confirm_row("Подтвердить",agree.bind(true),true)
			elif pending=="lease":
				var offer:=March.Economy.winter_offer(sim)
				winter_terms(offer)
				confirm_row("Заплатить %d золота"%March.Homes.GRAZING_FEE,rent.bind(offer))
			elif pending:
				var hints: Dictionary={
					"union":["Совет передаст округ ханству.","С вами останутся жители и скот,","гарнизон и городской дозор.","Теперь их снабжение ляжет на вас."],
					"revoke":["Союз и договор выпаса прекратятся.","Орда на зимовке свернёт лагерь.","Войска в округе начнут выход","в конце сезона за оставшиеся ОД."],
					"cancel":["Доля за совместную торговлю исчезнет.","Счёт общих поставок обнулится.","Охрана сохранит право на плату."]}
				lines_at(hints[pending])
				confirm_row("Подтвердить",negotiate.bind(pending),pending!="union")
			else: city_deals()

func city_deals() -> void:
	var a:=sim.accords
	var pass_text:="Проход   ·   закрыт"
	if a.status==Pact.VASSAL: pass_text="Вассал   ·   свободный проход"
	elif sim.passage: pass_text="Проход   ·   истечёт в сезон «%s»"%March.calendar(sim.season+a.remaining(sim.season))
	var grazing:="Выпас   ·   нужен отдельный договор"
	if sim.realm.grazing_until>sim.season: grazing="Выпас   ·   истечёт в сезон «%s»"%March.calendar(sim.realm.grazing_until)
	lines_at([pass_text,grazing,"Совместные поставки   ·   %d"%a.deliveries if a.trade else "Торговый договор не заключён"])
	game.button(panel,"Договоры",17,498,173,39,page.bind(false),"","flat" if embassy else "active")
	game.button(panel,"Посольство",199,498,173,39,page.bind(true),"","active" if embassy else "flat")
	if embassy:
		action("gift","Дар   ·   16",17,550,173,"+25 к отношениям один раз за сезон","active")
		action("alliance","Союз",199,550,173,"Защита при нападении и проход на 4 сезона")
		action("levy","Ополчение   ·   200 пеших",17,602,355,"Раз в год за счёт 200 жителей и 24 золота Аккалы")
		action("union","Пригласить город в ханство",17,654,355,"Совет передаст город, деревни, гарнизон и дозор")
		game.label(panel,"Присяга   ·   +85, авторитет 60, рейсы 4",18,710,354,28,15,game.MUTED)
		return
	var renewal:=sim.passage and a.remaining(sim.season)==1
	action("pass","Продлить" if renewal else ("Проход открыт" if sim.passage else "Право прохода"),17,550,173,"Бесплатно на четыре сезона","active")
	if a.trade: action("cancel","Разрыв торговли",199,550,173,"Прекратить торговый договор")
	else: action("trade","Торговля  +3",199,550,173,"По 3 золота каждой стороне за поставку у стоянки","active")
	var why:=sim.grazing_error()
	var title:="Зимовка оплачена" if sim.realm.grazing_until>sim.season else "Зимовка   ·   %d золота"%March.Homes.GRAZING_FEE
	var offer:=March.Economy.winter_offer(sim)
	var risk: bool=not why and offer.short
	if risk: title="Зимовка   ·   мало корма   ·   %d зол."%March.Homes.GRAZING_FEE
	game.button(panel,title,17,602,355,42,rent,"herd","war" if risk else "flat",why if why else winter_tip(offer),not why.is_empty())
	var tip: String={"pass":"Бекзат предлагает открыть проход","trade":"Купцы ждут торгового договора","escort":"Ищут охрану каравана за 5 золота","alliance":"Предложен союз · «Посольство»"}.get(sim.rivals.offer,"Подробности торговли   ·   F3, «Путь»")
	if sim.rivals.offer=="pass" and sim.passage: tip="Проход действует ещё "+Count.say(a.remaining(sim.season),Count.SEASONS)
	if sim.rivals.offer=="trade" and a.trade: tip="Договор о торговле заключён"
	if sim.rivals.warning>=0: tip="Набег близко. Договор сохранит мир."
	game.label(panel,tip,18,655,354,28,15,game.RED if sim.rivals.warning>=0 else game.MUTED)
	action("revoke","Закрыть проход",17,703,166,"Отозвать проход и право выпаса")
	game.button(panel,"Объявить войну",192,703,180,42,request_war,"","war")

func war_terms() -> void:
	if peace_choice>=0:
		var offers: Array=[
			["Город сохранит округ.","Ваши войска и обоз получат право","прохода на четыре сезона."],
			["Аккала сохранит самоуправление.","Выплата   ·   до 5 золота за сезон.","Проход открыт на четыре сезона.","Войско остаётся у города."],
			["Город сохраняет местную власть.","Выплата   ·   до 3 золота за сезон.","Проход открыт бессрочно.","Раз в год можно призвать 200 пеших.","Выпас на зимовке оплачивается отдельно."],
			["Аккала уступит весь округ.","Обе деревни войдут в ханство.","Нужно содержать гарнизон.","Откроются найм и строительство."]]
		lines_at(offers[peace_choice])
		confirm_row("Подписать мир",sign_peace)
		return
	var taken:=sim.realm.occupied
	lines_at(["Столица и обе деревни заняты." if taken else "При встрече начнётся бой.","До мира собственник не изменится.","Выберите условия договора." if taken else "Для уступок займите столицу."])
	for i in Pact.TERMS.size():
		var title: String=["Белый мир","Дань   ·   до 5 за сезон","Вассалитет   ·   до 3 и ополчение","Присоединить"][i]
		var locked: bool=i!=Pact.WHITE and not taken
		game.button(panel,title,17,533+56*i,355,45,terms.bind(i),"","active" if i==Pact.ANNEX else "flat","Сначала займите Аккалу" if locked else "Посмотреть условия договора",locked)

func _process(_dt: float) -> void:
	if visible and not is_instance_valid(gathering): place_chips()

func place_chips() -> void:
	var offsets:=[Vector2(-161,93),Vector2(35,-110),Vector2(-198,-162)]
	for i in 3:
		var anchor: Vector2=game.view.unproject_position(game.map_text.world(SITES[i]))
		anchors[i]=anchor
		var pos: Vector2=anchor+offsets[i]
		pos=pos.clamp(Vector2(431,108),size-Vector2(281,164))
		if i==TRIBE:
			for other in [CITY,KHAN]:
				if chips[other].get_rect().grow(10.).intersects(Rect2(pos,chips[i].size)):
					pos.y=chips[other].position.y-82.
			if pos.y<104.: pos=Vector2(chips[CITY].position.x-284.,chips[CITY].position.y-20.)
		chips[i].position=pos.round()
		chips[i].visible=game.view.scale_height>184. and absf(game.view.bearing)<.12 and not (i==KHAN and sim.realm.lost_camp)
	queue_redraw()

func _draw() -> void:
	if is_instance_valid(gathering): return
	if selection==TRIBE and council.tab=="move" and council.focus>=0:
		var goal: Vector2=March.Homes.Clan.PITCHES[council.focus]
		var target: Vector2=game.view.unproject_position(Vector3(goal.x,game.field.altitude(goal.x,goal.y),goal.y))
		var route: Dictionary=council.preview
		if route.has("path"):
			var path: PackedVector2Array=route.path.duplicate()
			path.append_array(route.future)
			var points:=PackedVector2Array()
			for p in path: points.append(game.view.unproject_position(Vector3(p.x,game.field.altitude(p.x,p.y),p.y)))
			if points.size()>1:
				draw_polyline(points,game.DEEP,5.,true)
				draw_polyline(points,game.GOLD,2.,true)
		draw_circle(target,11.,game.DEEP,true,-1,true)
		draw_circle(target,8.,game.RED if route.has("error") else game.GOLD,false,3.,true)
	for i in chips.size():
		if not chips[i].visible: continue
		var col:=color_for(i)
		var p:=anchors[i]
		var q:=chips[i].get_rect().get_center()
		draw_line(p,q,game.DEEP,4.,true)
		draw_line(p,q,col,2.,true)
		draw_circle(p,10.,game.DEEP,true,-1,true)
		draw_circle(p,7.,col,false,2.,true)
		draw_circle(p,3.,col,true,-1,true)
		if i==selection: draw_arc(p,15.,0,TAU,48,col,2.,true)

func pick(pos: Vector2) -> void:
	if is_instance_valid(gathering): return
	if confirming or peace_choice>=0 or pending: return
	for i in anchors.size():
		if chips[i].visible and anchors[i].distance_to(pos)<=25.:
			choose(i)
			return
	for site in [7,8]:
		var pt: Vector2=game.view.unproject_position(game.map_text.world(site))
		if pt.distance_to(pos)<24.:
			choose(CITY)
			return
	var at: Vector3=game.view.at(pos)
	var index: int=game.field.index(at.x,at.z)
	if game.field.routes[index*4+3]>128: choose(CITY)
