extends Control
## The same diplomatic menu is reachable from the atlas, a seat or F2.
const Faces=preload("res://valley/portraits.gd")
const Crests=preload("res://valley/insignia.gd")
const March=preload("res://valley/march.gd")
const Frontier=March.Frontier
const World=March.World
const SIZE:=Vector2(1160,770)
const END:=HORIZONTAL_ALIGNMENT_RIGHT
const CENTRE:=HORIZONTAL_ALIGNMENT_CENTER
const Occupation=March.Occupation
const HEAD:={"cede":"Уступить город","graze":"Право выпаса","envoy":"Отправить послов","gift":"Вручить дар","relief":"Помочь скотом","trade":"Открыть торговлю",
	"stop":"Закрыть путь","protect":"Дать защиту","oath":"Принять присягу","war":"Объявить войну",
	"peace":"Заключить мир","annex":"Принять округ","submit":"Подчинить род","build":"Расширить город",
	"hire":"Собрать отряд","release":"Отпустить род","rest":"Дать передышку"}
const VERIFY:=["cede","war","release","annex","submit","stop"]
var game: Node
var sim: March
var panel: Panel
var active:=12
var pending:=""
var last:=""
var failed:=false
var land: Frontier:
	get: return sim.realm.lands
var material_map:=ShaderMaterial.new()
var chosen: Button
var councils:=false
var regions:=preload("res://valley/union_panel.gd").new()

func setup(root: Node,state: March) -> void:
	game=root
	sim=state
	regions.setup(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme=game.skin
	material_map.shader=preload("res://valley/survey.gdshader")
	for key: String in ["grain","biome","elevation","paths"]:
		material_map.set_shader_parameter(key,game.field.land.get_shader_parameter(key))
	hide()

func open_unions(zone: int) -> void:
	if sim.politics.local: return
	open(-1,true)
	if visible: regions.display(zone)

func open(site: int=-1,internal:=false) -> void:
	if sim.encounter or sim.ending or sim.realm.defeated or sim.court.pending or game.hidden_ui: return
	if game.orders.warning or game.orders.open_book or game.help.visible or game.session.visible: return
	if sim.politics.active and not internal:
		if site<0: game.foreign_affairs(-1,4)
		else:
			if site in World.info: site=World.info[site].seat
			game.foreign_affairs(site)
		return
	if game.diplomacy.visible: game.diplomacy.close()
	if game.budget_window.visible or game.court_window.visible or game.command_window.visible: return
	game.orders.cancel_aim()
	game.columns.finish()
	game.view.drag=0
	game.view.velocity=Vector2.ZERO
	game.hud.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_DISABLED
	if site<0 and sim.selected>0 and sim.forces.has(sim.selected) and sim.forces[sim.selected].foreign and sim.forces[sim.selected].source in Frontier.SEATS:
		site=sim.forces[sim.selected].source
	var held:=Occupation.first(land)
	if site<0 and held>=0: site=land.holds[held].source
	if site<0: site=land.danger(sim)
	if site<0: site=March.Patrols.warning(sim)
	if site<0: site=game.map_text.selected
	if March.Homes.Grazing.index(site)>=3:
		var id: int=March.Homes.Grazing.owners[March.Homes.Grazing.index(site)]
		if id>=0: site=id
	if site in World.info: active=World.info[site].seat
	for id: int in World.KIN:
		if site<0 and land.seats[id].leaving>=0:
			active=id
			break
	show()
	if internal: return
	if active==Frontier.Unions.danger(sim): regions.display(World.info[active].zone)
	else: pick(active)

func close() -> void:
	if not visible: return
	hide()
	pending=""
	game.hud.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_INHERITED
	game.columns.refresh()
	if game.map_text.selected==March.Homes.CAMP and sim.realm.packed and sim.selected<0:
		game.orders.choose(0)
	game.sync()
	game.show_detail()

func back() -> void:
	if pending:
		pending=""
		layout()
	else: close()

func locate() -> void:
	close()
	game.select(active)

func find_patrol() -> void:
	var u:=March.Patrols.field(sim,active)
	if not u: return
	close()
	game.orders.choose(u.id,true)

func pick(site: int) -> void:
	if sim.politics.active:
		close()
		game.foreign_affairs(site)
		return
	active=site
	councils=false
	pending=""
	last=""
	failed=false
	layout()

func change_page() -> void:
	if sim.politics.active:
		close()
		game.foreign_affairs(-1,4)
		return
	if councils: pick(active)
	else: regions.display(World.info[active].zone if active in World.KIN else regions.zone)

func move(direction: int) -> void:
	if councils:
		regions.display(regions.zone+direction)
		return
	pick(Frontier.SEATS[posmod(Frontier.SEATS.find(active)+direction,Frontier.SEATS.size())])

func run(action: String,confirmed:=false) -> void:
	if action in VERIFY and not confirmed:
		pending=action
		layout()
		return
	if confirmed and action!=pending: return
	pending=""
	var ok:=land.act(sim,active,action)
	last=sim.message
	failed=not ok
	if ok:
		var cues:={"hire":"muster","build":"build","gift":"coin","relief":"coin"}
		game.sounds.play(cues.get(action,"accord"))
	game.sync()
	game.show_detail()
	if sim.realm.defeated:
		close()
		game.orders.conclusion()
		return
	layout()

func tint(site: int) -> Color:
	var s: Dictionary=land.seats[site]
	if site in land.holds or s.war or s.pressure or s.leaving>=0: return game.RED
	if s.attached or s.trade: return game.GREEN
	return game.GOLD if s.known else game.MUTED

func layout() -> void:
	if not visible: return
	for old in get_children():
		remove_child(old)
		old.queue_free()
	game.panel(self,0,0,size.x,size.y,Color("041312b9"))
	var origin:=((size-SIZE)*.5).round()
	panel=game.panel(self,origin.x,origin.y,SIZE.x,SIZE.y,game.DEEP,game.GOLD,8)
	game.art(panel,game.BADGE,23,17,57,57)
	game.label(panel,"СОВЕТ ЗЕМЕЛЬ    /    "+sim.date().to_upper(),96,14,538,20,14,game.GOLD,game.strong)
	game.label(panel,"Союзы родов" if councils else "Города и кочевья",94,32,395,44,29,game.MILK,game.bold)
	game.button(panel,"Договоры" if councils else "Жузы",482,22,175,47,change_page,"dip" if councils else "authority","active","Сменить вкладку земель")
	game.art(panel,Crests.plates[Crests.GOLD],696,23,37,37)
	game.label(panel,game.num(sim.realm.gold),738,22,111,43,21,game.MILK,game.strong)
	game.label(panel,"Авторитет   %d"%sim.realm.authority,855,22,195,43,18,game.TEXT,game.strong,END)
	game.button(panel,"",1091,22,45,44,close,"close","flat","На карту   ·   Esc или F6")
	game.ornament(panel,23,89,1114)
	game.stripe(panel,363,110,1,565,game.LINE)
	if councils:
		regions.layout()
		return
	var offset:=0
	for i in Frontier.SEATS.size():
		var id: int=Frontier.SEATS[i]
		var kin:=id in World.KIN
		if i==0 or i==5:
			game.label(panel,"КОЧЕВЫЕ РОДЫ" if kin else "ГОРОДСКИЕ ОКРУГА",25,102+offset,316,26,14,game.GOLD,game.strong)
			offset+=32
		var b: Button=game.button(panel,"",22,101+offset,322,40,pick.bind(id),"","active" if id==active else "flat")
		b.set_meta("land",id)
		game.art(b,Crests.plates[Crests.landmark(id)],6,3,34,34)
		game.label(b,Frontier.name_of(id),45,2,116,36,18,game.MILK,game.strong)
		game.label(b,land.status(id),149,2,159,36,15,tint(id),game.strong,END)
		if id==active: chosen=b
		offset+=46
		if i==4: offset+=5
	game.ornament(panel,23,681,1114)
	game.button(panel,"Показать на карте",23,702,320,46,locate,"map","active","Перейти к выбранному владению")
	draw_seat()
	if pending: confirmation()
	else: decisions()
	var line: String=last if last else land.seats[active].news
	var seat: Dictionary=land.seats[active]
	if seat.leaving>=0 and seat.grievance:
		line=seat.grievance+". До конца сезона «"+sim.calendar(seat.leaving)+"» восстановите преданность до 25."
	elif seat.grievance and not seat.attached and not last:
		line=seat.grievance
	elif seat.attached and active in World.KIN and seat.change and not last:
		line="Преданность за сезон    "+seat.change
	elif seat.pressure:
		line="Готовится набег. Усильте охрану, отойдите или добейтесь отношений 25 до конца сезона."
	elif seat.protect_due>=0:
		line="Нужно 100 бойцов в радиусе 32 от кочевья по сезон «%s». Срыв обещания — отношения −22, авторитет −3."%sim.calendar(seat.protect_due)
	if not line: line="Связь можно установить с послами или отрядом в пределах 18 единиц от ворот."
	paragraph(panel,line,385,694,741,57,17,game.RED if failed else game.TEXT)
	chosen.grab_focus()

func paragraph(host: Node,body: String,x: int,y: int,w: int,h: int,fs: int,ink: Color) -> void:
	var text: Label=game.label(host,body,x,y,w,h,fs,ink)
	text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	text.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

func draw_seat() -> void:
	var s: Dictionary=land.seats[active]
	var d: Dictionary=World.info[active]
	var kin:=active in World.KIN
	var title: String=("Род " if kin else "")+d.title
	Faces.show(game,panel,sim.chief_at(active),387,105,76)
	game.label(panel,title,477,104,276,48,29,game.MILK,game.bold)
	var note: String=World.REGIONS[d.zone] if kin else d.land
	game.label(panel,note+"   /   "+land.status(active),480,149,289,32,15,tint(active),game.strong)
	var head_name: String=("Бий   " if kin else "Наместник   ")+sim.chief_at(active).name
	game.label(panel,head_name,389,187,249,31,18,game.TEXT,game.strong)
	if not s.attached and s.known:
		game.label(panel,March.Neighbours.MOTIVES[s.motive],614,189,130,28,16,tint(active),game.strong,END)
	var meter: int=land.relation(active)
	var caption:="Преданность" if s.attached and kin else "Отношения"
	if s.attached and not kin:
		caption="Уровень города"
		meter=s.level
	game.label(panel,caption,389,230,256,24,16,game.MUTED)
	game.label(panel,"%d / %d"%[meter,10 if s.attached and not kin else 100],620,226,121,29,17,tint(active),game.strong,END)
	game.stripe(panel,389,263,352,5,game.DIM)
	if meter>0: game.stripe(panel,389,263,352*meter/(10. if s.attached and not kin else 100.),5,tint(active))
	var detail: String="Зимняя стоянка" if not s.summer else "Летнее пастбище"
	if kin:
		var stock: int=s.pasture if s.summer else s.winter
		detail+="   ·   Корм "+game.num(stock)
	elif sim.realm.deserted(active): detail="Рынок закрыт до 100 жителей"
	else: detail=World.info[active+1].title+" и "+World.info[active+2].title
	var u:=March.Patrols.field(sim,active)
	if u:
		if kin: detail="Корм   ·   "+game.num(s.pasture if s.summer else s.winter)
		game.button(panel,"Дозор   ·   %d"%sim.number(u),606,276,143,38,find_patrol,"","active","К отряду на карте").set_meta("patrol",active)
	game.label(panel,detail,389,278,212 if u else 376,29,16,game.TEXT)
	var map_background: Panel=game.panel(panel,775,108,358,210,game.DARK,game.GOLD,4)
	var map:=ColorRect.new()
	map.position=Vector2(4,4)
	map.size=Vector2(350,202)
	map.material=material_map
	map_background.add_child(map)
	var pins:=Control.new()
	pins.size=map.size
	map.add_child(pins)
	pins.draw.connect(draw_map.bind(pins))
	pins.gui_input.connect(on_map.bind(pins))
	pins.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	var strip: Panel=game.panel(panel,388,333,744,69,game.DARK,game.DIM,5)
	var metrics: Array=[sim.realm.population[active],sim.realm.livestock[active],March.Squads.amount(s.rows),sim.realm.gold if s.attached else s.treasury]
	for i in 4:
		var x:=185*i
		if i: game.stripe(strip,x,13,1,42,game.DIM)
		var emblem: int=[Crests.PEOPLE,Crests.HERD,Crests.HORSE if kin else Crests.FOOT,Crests.GOLD][i]
		game.art(strip,Crests.plates[emblem],x+10,13,42,42)
		game.label(strip,["Жители","Скот","Охрана" if kin else "Гарнизон","Казна хана" if s.attached else "Местная казна"][i],x+58,6,124,22,14,game.MUTED)
		game.label(strip,game.num(metrics[i]),x+58,28,116,33,20,game.MILK,game.strong)

func map_point(pins: Control,p: Vector2) -> Vector2:
	return pins.size*(Vector2.ONE*.5+p/Vector2(680.,450.))

func draw_map(pins: Control) -> void:
	for id: int in Frontier.SEATS:
		var p:=map_point(pins,land.center(id))
		pins.draw_circle(p,5.,game.DEEP)
		pins.draw_circle(p,3.2,tint(id))
	var focus:=map_point(pins,land.center(active))
	if not sim.realm.lost_camp:
		var start:=map_point(pins,sim.realm.camp)
		pins.draw_dashed_line(start,focus,Color("253c37"),1.8,5.)
		pins.draw_circle(start,5.,game.DEEP)
		pins.draw_circle(start,3.,game.GREEN)
	var patrol:=March.Patrols.field(sim,active)
	if patrol:
		var at:=map_point(pins,patrol.p)
		pins.draw_line(focus,at,game.DEEP,1.6,true)
		pins.draw_rect(Rect2(at-Vector2.ONE*4.,Vector2.ONE*8.),game.DEEP)
		pins.draw_rect(Rect2(at-Vector2.ONE*2.5,Vector2.ONE*5.),tint(active))
	pins.draw_arc(focus,10.,0,TAU,40,game.DEEP,3.,true)
	pins.draw_arc(focus,10.,0,TAU,40,game.MILK,1.4,true)
	pins.draw_circle(focus,4.,game.DEEP)
	pins.draw_circle(focus,2.8,game.GOLD)

func on_map(event: InputEvent,pins: Control) -> void:
	if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT or not event.pressed: return
	for id: int in Frontier.SEATS:
		if event.position.distance_to(map_point(pins,land.center(id)))<10.:
			pick(id)
			return

func hint(action: String) -> String:
	var s: Dictionary=land.seats[active]
	match action:
		"graze": return March.Homes.Grazing.names[March.Homes.Grazing.linked[active]]+"   ·   На четыре сезона"
		"envoy": return "Прибытие  ·  "+sim.calendar(sim.season+land.envoy_time(sim,active))
		"gift": return ("Преданность" if s.attached else "Доверие")+" +18  ·  Раз в сезон"
		"trade": return "По открытому пути до +%d за сезон"%(2 if active in World.KIN else 2+floori(s.level*.5))
		"stop": return "Отношения −8  ·  Доход будет потерян"
		"oath": return "Преданность %d  ·  Авторитет +2"%land.oath_value(active)
		"protect": return "100 бойцов к сезону «%s»"%sim.calendar(March.Patrols.deadline(sim,active))
		"war": return "Авторитет −5  ·  Договоры отменятся"
		"peace":
			if Occupation.held_by(land,active)>=0: return "Вернуть город   ·   6 сезонов мира"
			return "Передышка от набегов на шесть сезонов"
		"cede": return "Город получит независимость   ·   −6"
		"annex": return "Город с деревнями  ·  Авторитет −2"
		"submit": return "Преданность 32  ·  Восемь трудных сезонов"
		"relief": return "Скот +500   ·   Преданность +12"
		"rest": return "Год без сборов   ·   Преданность +8"
		"release": return "Все сотни этого рода уйдут с ним"
		"hire": return "100 всадников" if active in World.KIN else "200 пехотинцев"
		"build": return "Уровень города +1   ·   Доход +3"
	return ""

func decisions() -> void:
	var s: Dictionary=land.seats[active]
	var kin:=active in World.KIN
	var actions: Array=[]
	var caption:="Договоры и обязательства"
	var held:=Occupation.held_by(land,active)
	if active in land.holds:
		var siege: Dictionary=land.holds[active]
		var claimant:=Occupation.title(siege.source)
		game.label(panel,"Город занят   ·   "+claimant,389,422,741,45,24,game.RED,game.bold)
		paragraph(panel,"До конца сезона «"+sim.calendar(siege.due)+"» выбейте вражеское войско из города или договоритесь о мире. Без помощи совет объявит независимость.",389,476,725,93,18,game.TEXT)
		game.button(panel,"Условия мира   ·   "+claimant,389,585,450,53,pick.bind(siege.source),"dip","active")
		return
	if not s.known:
		actions=["envoy"]
		if s.envoy>=0: caption="Прибытие послов   ·   "+sim.calendar(s.envoy)
	elif held>=0:
		actions=["peace","cede"]
		caption="Войска у ворот   ·   "+Occupation.title(held)+"     /     Срок   ·   "+sim.calendar(land.holds[held].due)
	elif s.war:
		actions=["peace","submit" if kin else "annex"]
		caption="Условия мира" if s.occupied else "Выберите войско и укажите цель правой кнопкой"
	elif s.attached:
		if kin:
			actions=["gift","relief","hire","rest","release"]
			caption="Сборы от 40   ·   Служба от 45   ·   Уход ниже 25"
		else:
			actions=["hire","build"]
			caption="Хозяйство   ·   "+World.info[active].trait
	else:
		actions=["gift","stop" if s.trade else "trade"]
		if kin:
			if s.patron<0: actions.append("protect")
			actions.append("oath")
		if March.Homes.Grazing.linked.has(active): actions.append("graze")
		actions.append("war")
		if s.trade:
			var route:=land.markets.quote(sim,active)
			if route.amount: caption="Рынок   ·   %s     /     +%d за сезон     /     Поставок %d"%[Frontier.Markets.name_of(route.hub),route.amount,s.deliveries]
			else: caption=route.why+"     /     Нет дохода     ·     F3"
		elif kin: caption="Для присяги нужны отношения 55 и авторитет 50"
	game.label(panel,caption,388,412,735,32,17,game.GOLD,game.strong)
	for i in actions.size():
		var task: String=actions[i]
		var x:=388+378*(i%2)
		var y:=449+73*(i>>1)
		var price:=land.cost(active,task)
		var why:=land.error(sim,active,task)
		var b: Button=game.button(panel,"",x,y,366,66,run.bind(task),"","flat" if why or task in VERIFY else "active",why if why else hint(task),not why.is_empty())
		b.set_meta("treaty",task)
		game.label(b,HEAD[task],15,4,253,28,17,game.RED if task in ["war","release","cede"] else game.MILK,game.strong)
		if price:
			game.label(b,str(price),275,4,45,28,18,game.GOLD,game.strong,END)
			game.art(b,Crests.plates[Crests.GOLD],325,6,26,26)
		game.label(b,why if why else hint(task),15,33,339,26,15,game.MUTED if why else game.TEXT)
	if kin and land.unions.has(World.info[active].zone) and not pending:
		var g: Dictionary=land.unions[World.info[active].zone]
		var detail: String=Frontier.Unions.NAMES[World.info[active].zone]+"  ·  "+World.info[g.leader].biy
		game.button(panel,detail,766,595,366,66,change_page,"authority","active","Дела регионального совета")
	if not s.known:
		paragraph(panel,"Посольство открывает переговоры о торговле и присяге.\nМожно сэкономить на послах, если подвести войско или Орду к воротам.",388,537,730,81,18,game.TEXT)
	elif held>=0:
		var end: String="Без помощи совет города объявит независимость."
		if sim.realm.support(held)<0: end="Потеря последнего города завершит поход."
		paragraph(panel,"Чтобы освободить город в бою, выберите войско и нажмите ПКМ по городу. До конца указанного сезона ещё можно заключить мир. "+end,388,533,719,116,18,game.TEXT)
	elif s.war and not s.occupied:
		paragraph(panel,"Военная победа даёт возможность диктовать условия. До подписания мира войско должно оставаться рядом с воротами.",388,540,719,94,18,game.TEXT)

func confirmation() -> void:
	var held:=Occupation.held_by(land,active)
	var text: String=HEAD[pending]+"   ·   "+(Occupation.title(held) if pending=="cede" else Frontier.name_of(active))
	game.label(panel,text,390,423,720,44,24,game.MILK,game.bold)
	var extra: String={"cede":"Это последнее владение. Поход завершится." if sim.realm.support(held)<0 else "Жители и стада останутся у городского совета. Война завершится.",
		"war":"Войска могут атаковать сразу. Аренда выпаса закончится, стоянка на земле соседа свернётся.",
		"annex":"Бывшие защитники вернутся к семьям. Оставьте в городе отряд или наймите новый гарнизон.",
		"release":"Другие отряды останутся у стоянки с прежним составом.",
		"stop":"Чтобы возобновить поставки, придётся снова заключить договор.",
		"submit":"Давление после войны повышает риск восстания."}[pending]
	paragraph(panel,hint(pending)+". "+extra,390,476,726,91,18,game.TEXT)
	game.button(panel,"Отмена",389,587,315,52,back,"","flat")
	game.button(panel,"Подтвердить",726,587,403,52,run.bind(pending,true),"","gold")
