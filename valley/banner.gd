extends RefCounted
## The banner exposes sovereign and delegated powers without sharing a treasury.
const M=preload("res://valley/march.gd")
const P=M.Sovereignty
const T=M.Clauses
const S=preload("res://valley/diplomatic_status.gd")
const Faces=preload("res://valley/dignitaries.gd")
const Crests=preload("res://valley/insignia.gd")
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
const RIGHT=HORIZONTAL_ALIGNMENT_RIGHT
var game: Node
var m: M
var p: P:
	get: return m.politics
var badge: Button
var news: Button
var links: Panel
var sheet: Panel
var panel: Panel
var active:=false
var page:=0
var trip:=-3
var line: Label
var subtitle: Label
var ruler: TextureRect
var tag: TextureRect
var icons: Array[Button]=[]

func setup(host: Node,w: float,h: float) -> void:
	game=host
	m=game.march
	badge=game.button(game.hud,"",16,17,310,68,open,"","flat","Держава, владения и преемство")
	badge.name="Standard"
	flag(game,badge,p.state,8,10,33,49)
	ruler=Faces.face(game,badge,p.state,46,7,54)
	line=game.label(badge,"",109,6,193,29,18,game.MILK,game.bold)
	subtitle=game.label(badge,"",109,34,195,26,16,game.GOLD,game.strong)
	tag=Faces.face(game,badge,p.office,105,33,28)
	links=game.panel(game.hud,334,17,194,68,Color("0d2525f7"),game.LINE,6)
	icons.clear()
	for i in 4:
		var b: Button=game.button(links,"",4+47*i,4,45,60,show_category.bind(i),"","bare")
		b.name="Ties"+str(i)
		icons.append(b)
	news=game.button(game.hud,"Письма",w-268,145,248,42,letters,"book","active")
	news.name="Dispatches"
	news.hide()
	sheet=game.panel(game.hud,0,0,w,h,Color("041318bd"))
	sheet.hide()
	if active: draw()

static func flag(g: Node,parent: Control,id: int,x: float,y: float,w: float,h: float) -> Control:
	var canvas:=Control.new()
	canvas.mouse_filter=Control.MOUSE_FILTER_IGNORE
	g.place(canvas,parent,x,y,w,h)
	canvas.draw.connect(draw_flag.bind(g,canvas,id))
	return canvas

static func draw_flag(g: Node,canvas: Control,id: int) -> void:
	var colour:=Color(P.NATIONS[id].colour) if id in P.STATES else Color("74523a")
	var extent:=canvas.size
	var w:=extent.x
	var h:=extent.y
	var outline:=PackedVector2Array([Vector2.ZERO,Vector2(w,0),Vector2(w,h),Vector2(w*.5,h*.75),Vector2(0,h),Vector2.ZERO])
	canvas.draw_colored_polygon(outline.slice(0,5),colour.darkened(.13))
	canvas.draw_polyline(outline,g.GOLD,1.4,true)
	var middle:=Vector2(w*.5,h*.38)
	var r:=w*.295
	if id in P.STATES:
		var count:=P.STATES.find(id)+1
		canvas.draw_arc(middle,r,0,TAU,36,g.MILK,1.5,true)
		for i in count:
			var off:=(i-(count-1)*.5)*r*.53
			canvas.draw_line(middle+Vector2(off,-.62*r),middle+Vector2(off,.62*r),g.MILK,1.6,true)
	else:
		Crests.stamp(canvas,Crests.landmark(id),middle,w*.92)

func refresh() -> void:
	if not is_instance_valid(badge): return
	var title:=p.leader(m,p.state)
	var principal:=p.leader(m,p.office)
	var letters_count:=p.inbox.size()+p.votes.size()
	var succession: bool=p.local and p.mandate.choice>=0
	line.text="Хан "+title
	subtitle.text=principal+"  ·  "+P.title(p.office) if p.local else P.title(p.state)
	tag.visible=p.local
	subtitle.position.x=139 if p.local else 109
	subtitle.size.x=166 if p.local else 195
	var n:=16
	while n>12 and game.strong.get_string_size(subtitle.text,HORIZONTAL_ALIGNMENT_LEFT,-1,n).x>subtitle.size.x: n-=1
	subtitle.add_theme_font_size_override("font_size",n)
	badge.tooltip_text=P.title(p.state)+"  ·  "+line.text+"\n"+P.rank_of(p.office)+" "+principal+"  ·  "+P.title(p.office)+"\nМои права, владения и преемство"
	news.visible=p.active and (letters_count>0 or succession) and not m.realm.defeated
	news.position.y=96+48*(int(game.orders.visitor.visible)+int(game.orders.goal.visible))
	news.text="Решение совета" if succession else "Письма и голоса   ·   "+str(letters_count)
	news.tooltip_text="Преемство и присяга" if succession else "Предложения от соседей и решения союзников"
	var lists:=S.parties(m,p.office)
	for i in 4:
		var entries: Array=lists[i]
		var b:=icons[i]
		var text:=PackedStringArray([S.CATEGORIES[i]])
		for id: int in entries:
			text.append(P.title(id)+"  ·  "+"\n".join(S.details(m,p.office,id,i)))
		if entries.is_empty(): text.append("Нет действующих связей")
		b.tooltip_text="\n".join(text)
		var key:=str(entries)
		if b.get_meta("parties","")==key: continue
		b.set_meta("parties",key)
		for item in b.get_children():
			b.remove_child(item)
			item.queue_free()
		var tint:=Color(S.COLOURS[i]) if entries else Color("7d948a")
		game.icon(b,S.ICONS[i],10,4 if entries else 17,25,tint)
		if entries:
			flag(game,b,entries[0],5 if entries.size()>1 else 13,31,19,25)
			if entries.size()>1: game.label(b,"+"+str(entries.size()-1),23,29,22,22,14,tint,game.strong,CENTER)

func show_category(i: int) -> void:
	var entries: Array=S.parties(m,p.office)[i]
	if entries.size()==1: game.foreign_affairs(entries[0])
	else: game.foreign_affairs(-1,i)

func letters() -> void:
	if p.local and p.mandate.choice>=0: open()
	else: game.foreign_affairs(-1,-1,true)

func open() -> void:
	if game.session.visible or m.ending or m.encounter or game.orders.warning or game.orders.open_book or game.help.visible: return
	if m.realm.defeated: return
	game.view.drag=0
	game.view.velocity=Vector2.ZERO
	game.orders.cancel_aim()
	game.sounds.play("page")
	page=0
	trip=-3
	active=true
	draw()

func close() -> void:
	active=false
	sheet.hide()
	game.window_focus(sheet,false)
	game.sync()

func draw() -> void:
	for item in sheet.get_children():
		sheet.remove_child(item)
		item.queue_free()
	sheet.show()
	game.window_focus(sheet,true)
	var w:=1068
	var h:=720
	panel=game.panel(sheet,roundf((sheet.size.x-w)*.5),roundf((sheet.size.y-h)*.5),w,h,game.DEEP,game.GOLD,8)
	flag(game,panel,p.state,30,21,43,62)
	game.label(panel,P.title(p.state),94,16,520,43,29,game.MILK,game.bold)
	game.label(panel,"Хан "+p.leader(m,p.state)+"   ·   "+m.date(),95,58,462,28,18,game.GOLD,game.strong)
	game.button(panel,"К карте",909,29,131,45,close,"","flat","Esc").grab_focus()
	game.ornament(panel,27,98,w-54)
	game.panel(panel,26,118,202,496,game.DARK,game.LINE,6)
	Faces.figure(game,panel,p.office,32,128,190,476)
	game.label(panel,P.rank_of(p.office)+" "+p.leader(m,p.office),249,119,428,39,24,game.MILK,game.bold)
	game.label(panel,P.title(p.office),249,159,396,28,18,game.GOLD,game.strong)
	var policy:="Общая казна, внешние договоры, войско, назначения и решение о войне."
	if p.local:
		policy="Семьи, стада, стоянки и дружина." if P.tribe(p.office) else "Казна города, гарнизон, строительство и рынок."
		policy+=" Вы ведёте свои переговоры. Войну и мир решает хан."
		policy+=" "+("Гарантирована автономия." if p.mandate.autonomy else "Подать за сезон — %d."%(1 if P.tribe(p.office) else 2))
	var text: Label=game.label(panel,policy,249,190,392,108,17,game.TEXT)
	text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	game.label(panel,"ЦЕЛЬ ПОХОДА",249,301,396,25,14,game.GOLD,game.strong)
	var goal: Label=game.label(panel,P.objective(p.origin())+".",249,329,391,76,19,game.MILK,game.strong)
	goal.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var note:=progress_note()
	var progress: Label=game.label(panel,note,249,407,389,62,16,game.GREEN if p.won>=0 else game.MUTED)
	progress.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	game.ornament(panel,249,484,385)
	game.label(panel,"СМЕНА ВЛАСТИ",249,496,390,25,14,game.GOLD,game.strong)
	var heir: int=m.court.ranking(m)[0].id
	game.label(panel,"Первый по поддержке — "+m.court.princes[heir].name,249,526,390,30,18,game.TEXT,game.strong)
	game.label(panel,"Совет   ·   "+m.calendar(m.court.next_spring),249,561,390,26,17,game.MUTED)
	game.stripe(panel,659,120,1,488,game.LINE)
	holdings()
	if p.local and p.mandate.choice>=0:
		var new_state: bool=p.state!=p.mandate.patron
		var decision: String="Править под покровительством державы «"+P.title(p.mandate.patron)+"»?" if new_state else "Передать власть в своём владении преемнику?"
		var resign: bool=p.mandate.get("seized",false)
		if resign: decision=P.title(p.mandate.patron)+" предлагает должность. Подать 2 за сезон. Отказ завершит поход."
		var subtitle: Label=game.label(panel,decision,32,622,553,70,17,game.GOLD,game.strong)
		subtitle.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		var no: String="Завершить поход" if resign else ("Сохранить присягу" if new_state else "Править дальше")
		game.button(panel,no,599,631,201,52,inherit.bind(false),"","war" if resign else "flat").name="DeclineOffice"
		game.button(panel,"Согласиться" if new_state else "Передать власть",813,631,220,52,inherit.bind(true),"","active").name="AcceptOffice"
	else:
		game.button(panel,"Показать на карте",27,635,201,51,locate.bind(p.office),"center","flat")
		if p.local:
			game.button(panel,"Переговоры с ханом",245,635,259,51,discuss.bind(p.state),"dip","active")
			if P.tribe(p.office): game.button(panel,"Перекочёвка",518,635,211,51,migrate,"tent","active")
		else:
			game.button(panel,"Совет знати",245,635,202,51,council,"people","active")
			game.button(panel,"Дипломатия",459,635,206,51,discuss.bind(-1),"dip","flat")
		game.button(panel,"Хозяйство",777,635,261,51,budget,"gold","active")

func progress_note() -> String:
	if p.won>=0: return "Цель достигнута   ·   "+m.calendar(p.won)
	if not p.local:
		if p.origin()==P.MOGHUL: return "Три рода под одной властью   ·   %d из 4 сезонов"%p.progress
		if p.origin()==P.STEPPE: return "Сыгнак  ·  %s     Торговые связи  ·  %d / 2"%["под контролем" if m.realm.controls(15) and 15 not in m.realm.lands.holds else "утрачен",p.trade_count(m)]
		return "Подробности обоих путей доступны в целях похода."
	var s: Dictionary=m.realm.lands.seats[p.office]
	if P.tribe(p.office):
		return "Переезд  ·  %s      Поддержка  ·  %d / 55\nВесной на зимовке должен остаться корм."%["состоялся" if p.mandate.moved else "впереди",s.loyalty]
	return "Уровень  ·  %d / %d      Поддержка  ·  %d / 55\nБесперебойный подвоз  ·  %d из 4 сезонов"%[s.level,p.mandate.level+1,s.loyalty,p.progress]

func holdings() -> void:
	var owned:=p.domains(p.state)
	var values: Array=[p.gold(m,p.state),0,0]
	for id: int in owned+([M.Homes.CAMP] if not p.local and not m.realm.lost_camp else []):
		values[1]+=m.realm.population[id]
		values[2]+=m.realm.livestock[id]
	game.label(panel,"ДЕРЖАВА   ·   "+str(owned.size())+" ВЛАД.",683,117,301,26,14,game.GOLD,game.strong)
	for i in 3:
		var x:=680+i*120
		var icon: TextureRect=game.art(panel,Crests.plates[Crests.RESOURCES[i]],x,153,32,32)
		icon.tooltip_text=["Казна правителя","Жители всех владений державы","Скот всех владений державы"][i]
		icon.mouse_filter=Control.MOUSE_FILTER_STOP
		game.label(panel,game.num(values[i]),x+36,150,83,40,18,game.TEXT,game.strong)
	for i in 5:
		var index:=page*5+i
		if index>=owned.size(): break
		var id: int=owned[index]
		var b: Button=game.button(panel,"",680,202+i*68,359,61,discuss.bind(id) if id!=p.office else locate.bind(id),"","active" if id==p.office else "flat")
		Faces.face(game,b,id,8,7,47)
		game.label(b,P.title(id),64,5,284,26,18,game.MILK,game.strong)
		game.label(b,P.rank_of(id)+" "+p.leader(m,id),64,30,284,24,16,game.MUTED)
	if owned.size()>5:
		game.button(panel,"‹",680,548,49,40,turn.bind(-1),"","flat","Ранее",page==0)
		game.label(panel,"%d / %d"%[page+1,ceili(owned.size()/5.)],740,548,228,40,17,game.GOLD,game.strong,CENTER)
		game.button(panel,"›",984,548,50,40,turn.bind(1),"","flat","Далее",(page+1)*5>=owned.size())
	elif p.local:
		game.label(panel,"В общей казне нет ваших местных денег.",680,552,362,38,16,game.MUTED)

func turn(delta: int) -> void:
	page+=delta
	draw()

func locate(id: int) -> void:
	close()
	var site:=id if id not in P.STATES else m.realm.support()
	if site<0: return
	game.select(site)

func discuss(id: int) -> void:
	close()
	game.foreign_affairs(id)

func budget() -> void:
	close()
	game.budget_window.open()

func council() -> void:
	close()
	game.court_window.open()

func inherit(accept: bool) -> void:
	if p.inheritance(m,accept):
		close()
		game.layout()
		game.orders.updated(p.last_news)
		game.orders.conclusion()

func open_ground(index: int) -> void:
	open()
	trip=index
	migrate()

func migrate() -> void:
	for child in sheet.get_children():
		sheet.remove_child(child)
		child.queue_free()
	panel=game.panel(sheet,roundf((sheet.size.x-718.)*.5),roundf((sheet.size.y-594.)*.5),718,594,game.DEEP,game.GOLD,8)
	game.label(panel,"Перекочёвка   ·   "+P.title(p.office),26,17,620,46,26,game.MILK,game.bold)
	game.label(panel,"Семьи и стада переходят вместе. Дружина остаётся на месте.",28,70,655,35,17,game.MUTED)
	var choices:=PackedInt32Array([-1,-2])
	for i in M.Homes.Grazing.COUNT:
		if m.realm.lands.center(p.office).distance_to(M.Homes.Grazing.centers[i])<=72.: choices.append(i)
	if trip>=0 and not trip in choices: choices.append(trip)
	var scroll: VBoxContainer=game.scroll_box(panel,24,117,669,371)
	for field: int in choices:
		var route:=p.journey(m,field)
		var title: String="Родная зимовка" if field==-1 else "Летнее жайлау" if field==-2 else M.Homes.Grazing.names[field]
		var landlord: int=M.Homes.Grazing.owners[field] if field>=0 else -1
		var ask: bool=landlord>=0 and not m.realm.can_graze(field) and not m.realm.controls(landlord)
		var item: Button=game.button(scroll,"",0,0,0,0,lease.bind(field) if ask else preview.bind(field),"","active" if trip==field or ask else "flat","",not ask and route.has("error"))
		item.name="Meadow"+str(field)
		item.custom_minimum_size=Vector2(615,58)
		game.label(item,title,14,9,240,40,18,game.GOLD if trip==field else game.MILK,game.strong)
		var line: String="Путь открыт"
		if field>=0:
			line="Корм %s · стадо %s"%[game.num(m.forage[field]),game.num(m.realm.livestock[p.office])]
			if T.Arbitration.award(m,p.office).get("site",-1)==field: line="Ваша очередь · "+line
		var tip: String="Запросить выпас · "+P.title(landlord) if ask else route.get("error",line)
		game.label(item,tip,250,2,370,54,16,game.GOLD if ask else (game.MUTED if route.has("error") else game.GREEN),game.sans,RIGHT).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	game.button(panel,"Назад",26,515,204,51,draw,"","flat").grab_focus()
	game.button(panel,"Перевести семьи",364,515,326,51,move_families,"tent","gold","Один переход в сезон",trip== -3 or p.journey(m,trip).has("error"))

func lease(field: int) -> void:
	close()
	game.grazing_terms(field)

func preview(field: int) -> void:
	trip=field
	migrate()

func move_families() -> void:
	var result:=p.journey(m,trip,true)
	if result.has("error"):
		trip=-3
		migrate()
		return
	close()
	game.show_detail()
	game.orders.updated(p.last_news)
	game.view.goal=p.point(m,p.office)
	game.sounds.play("accord")
