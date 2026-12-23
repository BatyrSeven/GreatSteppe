extends Control
## A campaign has a single diplomatic address book. Changing the subject of
## the map never changes who may negotiate or whose balance is shown.
const M=preload("res://valley/march.gd")
const P=M.Sovereignty
const N=M.Negotiations
const T=N.T
const S=preload("res://valley/diplomatic_status.gd")
const Chart=preload("res://valley/jurisdiction_map.gd")
const Faces=Chart.Faces
const Crests=Chart.Crests
const Banner=preload("res://valley/banner.gd")
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
const RIGHT=HORIZONTAL_ALIGNMENT_RIGHT
const WIDTH:=1384
const HEIGHT:=808
enum { MAP, PARTNERS, MAIL, JOURNAL, TALK, INTERNAL }
const NEEDS:=["trade","pasture","pass","migration","defence","military","cattle","grain","oath","peace"]
const LABELS:=["Торговля","Зимовка","Проход войск","Пропуск семей","Защита","Военный союз","Скот","Зерно","Присяга","Мир"]
var host: Control
var game: Node
var m: M
var p: P:
	get: return m.politics
var page:=MAP
var actor:=-1
var towards:=true
var category:=-1
var mine:=false
var query:=""
var pin:=-1
var panel: Panel
var chart: Chart
var search: LineEdit
var address: VBoxContainer
var picked: Button
var note:=""
var need:=0
var pending_vote: Dictionary={}
var detail_match: Dictionary={}
var session:=preload("res://valley/bargain.gd").new()
var domestic:=preload("res://valley/domestic.gd").new()
var return_talk:=false
var map_origin:=-1
var scroll_pos:=0
var pointer:=Vector2.ZERO
var legend: Label
var annotated:=""
var explained:=false

func setup(root: Control,initial: int,kind: int,letters: bool) -> void:
	host=root
	game=host.game
	m=host.sim
	name="Audience"
	theme=host.theme
	mouse_filter=MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	session.setup(self)
	domestic.setup(self)
	actor=initial if initial in P.ACTORS else p.state
	page=MAIL if letters else MAP
	category=kind if kind in [0,1,2,3] else -1
	mine=kind==4
	if mine and initial<0: actor=p.office
	towards=actor in [p.office,p.state]
	game.theme_layer=game.map_tools.POLITICS
	game.map_tools.refresh()
	render()

func clear(parent: Control) -> void:
	for item in parent.get_children():
		parent.remove_child(item)
		item.queue_free()

func render() -> void:
	if not is_inside_tree() or not host.visible: return
	clear(self)
	game.panel(self,0,0,size.x,size.y,Color("041318bd"))
	panel=game.panel(self,roundf((size.x-WIDTH)*.5),roundf((size.y-HEIGHT)*.5),WIDTH,HEIGHT,game.DEEP,game.GOLD,7)
	host.panel=panel
	panel.name="Envoys"
	picked=null
	explained=false
	if page==TALK:
		session.draw(panel)
		return
	header()
	match page:
		MAP: draw_map()
		PARTNERS: partners()
		MAIL: mail()
		JOURNAL: journal()
		INTERNAL: domestic.draw(panel)
	if page in [MAIL,JOURNAL,INTERNAL]: game.glossary.card(panel)

func header() -> void:
	game.art(panel,game.BADGE,23,15,60,60)
	game.label(panel,"Дипломатия",98,10,299,41,28,game.MILK,game.bold)
	game.label(panel,P.title(p.office)+"   ·   "+m.date(),99,51,293,25,16,game.GOLD,game.strong)
	var labels:=["Карта связей","Найти партнёра","Письма   ·   %d"%(p.inbox.size()+p.votes.size()),"Летопись"]
	for i in 4:
		if return_talk and i in [PARTNERS,MAIL]: continue
		var b: Button=game.button(panel,labels[i],390+173*i,20,166,50,tab.bind(i),"","active" if i==page else "flat")
		b.name="EmbassyTab%d"%i
		if i==page: b.grab_focus()
	if return_talk:
		game.button(panel,"К переговорам",1095,20,263,50,resume_talk,"dip","gold","Esc")
	else:
		game.button(panel,"К кампании",1164,20,194,50,host.close,"close","flat","Esc")
	game.ornament(panel,23,89,WIDTH-46)

func tab(index: int) -> void:
	if return_talk and index in [PARTNERS,MAIL]: return
	if index==page and page==MAP: return
	pending_vote.clear()
	note=""
	page=index
	render()

func close() -> void:
	host.close()

func back() -> void:
	if page==TALK: session.back()
	elif pending_vote:
		pending_vote.clear()
		render()
	elif page==INTERNAL: domestic.back()
	elif page!=MAP: tab(MAP)
	elif return_talk: resume_talk()
	elif pin>=0:
		pin=-1
		render()
	elif query or category>=0 or mine: home()
	else: close()

func home() -> void:
	towards=true
	category=-1
	mine=false
	query=""
	pin=-1
	scroll_pos=0
	actor=p.state
	page=MAP
	render()

func holdings() -> void:
	if page==TALK:
		return_talk=true
		map_origin=actor
	mine=true
	page=MAP
	query=""
	towards=true
	actor=p.office
	category=-1
	pin=-1
	scroll_pos=0
	render()

func filter_by(index: int) -> void:
	mine=false
	category=-1 if index==category else index
	query=""
	scroll_pos=0
	render()

func direction(when: bool) -> void:
	towards=when
	render()

func select_actor(id: int) -> void:
	if id not in P.ACTORS: return
	if id!=actor:
		actor=id
		towards=id in [p.state,p.office]
		pin=-1
		query=""
		if mine and p.owner(id)!=p.state: mine=false
		category=-1
		scroll_pos=0
	page=MAP
	note=""
	render()

func show_deal(id: int) -> void:
	pin=-1 if pin==id else id
	render()

func fold_case(text: String) -> String:
	return text.to_lower().replace("ё","е").strip_edges()

func subject(id: int,form: int) -> String:
	var name:=P.title(id)
	if id==6: return ["Аккалы","Аккале","Аккалы"][form]
	if id==P.KAZAKH: return ["Казахского ханства","Казахскому ханству","Казахского ханства"][form]
	if id==P.STEPPE: return ["ханства Абулхаира","ханству Абулхаира","ханства Абулхаира"][form]
	if id==P.MOGHUL: return ["Могулистана","Могулистану","Могулистана"][form]
	if P.tribe(id): return ("роду " if form==1 else "рода ")+name
	return ("городу " if form==1 else "города ")+name

func status(id: int) -> String:
	if id in P.STATES: return "Держава"
	if p.owner(id)==id: return "Самостоятелен"
	return P.title(p.owner(id))

func affinity(id: int) -> String:
	if id==actor: return ""
	if not S.known(m,actor,id): return "?"
	return "%+d"%(p.attitude(id,actor) if towards else p.attitude(actor,id))

func reason(id: int) -> String:
	var heading: String=P.title(id)+"   ·   "+P.rank_of(id)+" "+p.leader(m,id)
	if id==actor: return heading+"\n"+status(id)
	if not S.known(m,actor,id): return heading+"\nНет сведений об отношениях и договорах"
	var result:=PackedStringArray([heading,p.history(m,id,actor) if towards else p.history(m,actor,id)])
	var lines:=S.details(m,actor,id)
	if lines: result.append_array(lines)
	else: result.append("Действующих договоров между сторонами нет")
	return "\n".join(result)

func draw_map() -> void:
	var left: Panel=game.panel(panel,22,106,277,681,game.DARK,game.LINE,6)
	Faces.face(game,left,p.office,11,12,58)
	game.label(left,p.leader(m,p.office),80,12,182,29,20,game.MILK,game.bold)
	game.label(left,P.rank_of(p.office)+"   ·   Вы",80,41,187,25,16,game.GOLD,game.strong)
	game.button(left,"К моей державе",11,84,151,42,home,"","active" if not mine and category<0 and actor==p.state else "flat")
	game.button(left,"Мои земли",168,84,98,42,holdings,"","active" if mine else "flat","F6")
	search=LineEdit.new()
	search.name="Search"
	search.placeholder_text="Имя, город, род, держава"
	search.text=query
	search.clear_button_enabled=true
	search.max_length=46
	search.add_theme_font_override("font",game.sans)
	search.add_theme_font_size_override("font_size",16)
	search.add_theme_stylebox_override("normal",game.box(game.DEEP,game.DIM,4,8))
	search.add_theme_stylebox_override("focus",game.box(Color.TRANSPARENT,game.GOLD,4))
	search.add_theme_color_override("font_color",game.MILK)
	game.place(search,left,11,137,255,44)
	search.text_changed.connect(search_for)
	search.text_submitted.connect(submit_query)
	address=game.scroll_box(left,9,193,261,476)
	fill_addresses()
	var center:=game.panel(panel,313,106,688,681,game.DARK,game.LINE,5) as Panel
	game.label(center,"Связи "+subject(actor,0),14,5,656,42,23,game.MILK,game.bold,CENTER)
	var selected: String="К "+subject(actor,1)
	var from: String="От "+subject(actor,2)
	game.button(center,selected,13,53,326,39,direction.bind(true),"","active" if towards else "flat").name="Towards"
	game.button(center,from,347,53,327,39,direction.bind(false),"","active" if not towards else "flat").name="Away"
	chart=Chart.new()
	chart.begin(game,center,Rect2(12,104,664,437),select_actor,actor,true)
	chart.focus=pin
	for id: int in P.ACTORS:
		var tags:=S.forms(m,actor,id)
		if category>=0 and id!=actor and category not in tags: tags.clear()
		elif category>=0 and category in tags: tags=[category]
		var marks:=PackedStringArray()
		for tag: int in tags:
			marks.append(S.ICONS[tag]+S.direction(m,actor,id,tag))
		var colour:=S.colour(m,actor,id,towards)
		if category>=0 and not tags and id!=actor: colour=Color("807666")
		chart.add_pin(id,p.point(m,id),p.owner(id),colour,reason(id),true,",".join(marks))
	chart.render()
	for id: int in chart.pins:
		var b: Button=chart.pins[id]
		b.mouse_entered.connect(inspect.bind(id))
		b.mouse_exited.connect(inspect.bind(-1))
		b.focus_entered.connect(inspect.bind(id))
		b.focus_exited.connect(inspect.bind(-1))
		if id==actor: continue
		var a:=affinity(id)
		var badge: Panel=game.panel(b,-8,-8,32,18,game.DEEP,S.colour(m,actor,id,towards),5)
		badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
		game.label(badge,a,0,-1,32,20,13,game.MILK,game.strong,CENTER)
	for i in S.CATEGORIES.size():
		var key: Button=game.button(center,S.CATEGORIES[i],12+134*i,553,128,42,filter_by.bind(i),S.ICONS[i],"active" if category==i else "flat","Показать стороны   ·   "+S.CATEGORIES[i])
		key.name="Filter%d"%i
		key.add_theme_color_override("icon_normal_color",Color(S.COLOURS[i]))
	legend=game.label(center,"",17,602,651,68,16,game.TEXT,game.strong,CENTER)
	legend.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	mark_agreements()
	inspect(pin)
	if pin>=0: chart_link()
	sidebar()

func chart_link() -> void:
	var a: Vector2=chart.pins[actor].get_rect().get_center()
	var b: Vector2=chart.pins[pin].get_rect().get_center()
	var link:=Control.new()
	chart.add_child(link)
	chart.move_child(link,2)
	link.size=chart.size
	link.mouse_filter=MOUSE_FILTER_IGNORE
	link.draw.connect(func() -> void:
		link.draw_line(a,b,game.DEEP,6.,true)
		link.draw_dashed_line(a,b,game.GOLD,3.,7.)
	)

func mark_agreements() -> void:
	annotated=""
	var rows: Array=[]
	if return_talk:
		rows=session.tentative().rows if session.stage==session.EDIT else session.d.rows
	elif pin>=0 and p.office in [actor,pin]:
		rows=T.contracts(m,actor,pin)
	var lines:=PackedStringArray()
	var used: Array[Rect2]=[]
	for node: Node in chart.get_children():
		if node is Button: used.append(node.get_rect().grow(14.))
	for row: Dictionary in rows:
		var target: Vector2
		var participants: Array=[]
		var tint: Color=game.GOLD
		var description: String
		if row.kind in ["pasture","border"]:
			if row.site<0: continue
			target=M.Homes.Grazing.centers[row.site]
			tint=game.GREEN
			participants=T.Arbitration.parties(m,row.giver,row.taker) if row.kind=="border" else [10 if row.unit==-10 else row.taker]
			description=M.Homes.Grazing.names[row.site]+" · корм "+game.num(m.forage[row.site])
			if row.kind=="border":
				var first: int=T.Arbitration.user(m,row) if row.has("second") else row.first
				description+=" · очередь рода "+P.title(first)
		elif row.kind in T.SOLDIERS+["objective"]:
			target=N.C.goal(m,row)
			participants=[row.giver]
			description=T.label(row.kind)+" · "+T.destination(m,row)
		elif row.kind=="land":
			target=p.point(m,row.site)
			participants=[row.taker]
			description=P.title(row.site)+" → "+P.title(row.taker)
		else: continue
		var mark:=Control.new()
		mark.name="Mark_"+row.kind
		mark.size=chart.size
		mark.mouse_filter=MOUSE_FILTER_IGNORE
		chart.add_child(mark)
		chart.move_child(mark,2)
		var point:=chart.map_point(target)
		var label:=T.destination(m,row)
		if row.kind=="levy": label=P.title(row.taker)
		var span:=Vector2(game.strong.get_string_size(label,0,-1,15).x+20.,28.)
		var direction:=1. if tint==game.GOLD else -1.
		var at:=chart.place_pin(point+Vector2(0.,direction*55.),span,used)
		used.append(Rect2(at-span*.5,span))
		var tag: Panel=game.panel(chart,at.x-span.x*.5,at.y-14,span.x,28,game.DEEP,tint,6)
		tag.mouse_filter=MOUSE_FILTER_IGNORE
		game.label(tag,label,2,0,span.x-4,28,15,tint,game.strong,CENTER)
		var ends:=PackedVector2Array()
		for who: int in participants:
			ends.append(chart.pins[who].get_rect().get_center())
		mark.draw.connect(mark_point.bind(mark,point,ends,tint,at))
		lines.append(description)
	annotated="\n".join(lines.slice(0,2))

func mark_point(mark: Control,target: Vector2,ends: PackedVector2Array,tint: Color,at: Vector2) -> void:
	mark.draw_line(at,target,game.DEEP,4.,true)
	mark.draw_line(at,target,tint,2.,true)
	for where: Vector2 in ends:
		mark.draw_line(where,target,game.DEEP,4.,true)
		mark.draw_dashed_line(where,target,tint,2.5,6.)
		mark.draw_arc(where,26.,0.,TAU,48,tint,2.,true)
	mark.draw_circle(target,11.,game.DEEP)
	mark.draw_arc(target,10.,0.,TAU,36,tint,2.,true)
	mark.draw_circle(target,4.,tint)

func inspect(id: int) -> void:
	if not is_instance_valid(legend): return
	if id<0 or id==actor:
		if annotated:
			legend.text=annotated
			return
		legend.text="Синий — своя держава, красный — война, ? — нет сведений.\nСтрелка вправо — выбранная сторона платит или открывает границу."
		return
	var from:=id if towards else actor
	var to:=actor if towards else id
	var details:=S.details(m,actor,id)
	legend.text=P.title(from)+" → "+P.title(to)+"   "+affinity(id)+"\n"+(details[0] if details else "Нет действующих договоров")

func search_for(text: String) -> void:
	query=text
	scroll_pos=0
	fill_addresses()

func submit_query(_text: String) -> void:
	if address.get_child_count() and address.get_child(0) is Button:
		select_actor(address.get_child(0).get_meta("id"))

func fill_addresses() -> void:
	clear(address)
	var pattern:=fold_case(query)
	var order: Array=[]
	for n: int in P.STATES:
		if p.owner(n)!=n: continue
		order.append(n)
		order.append_array(p.domains(n))
	for id: int in P.SEATS:
		if id not in order: order.append(id)
	for id: int in order:
		if mine and p.owner(id)!=p.state: continue
		if category>=0 and not category in S.forms(m,actor,id): continue
		if pattern and not fold_case(P.title(id)+" "+p.leader(m,id)+" "+P.rank_of(id)).contains(pattern): continue
		var b: Button=game.button(address,"",0,0,0,0,select_actor.bind(id),"","active" if actor==id else "flat",reason(id))
		b.custom_minimum_size=Vector2(226,61)
		b.name="Address%d"%id
		b.set_meta("id",id)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.mouse_entered.connect(inspect.bind(id))
		b.mouse_exited.connect(inspect.bind(-1))
		b.focus_entered.connect(inspect.bind(id))
		b.focus_exited.connect(inspect.bind(-1))
		var court:=id in P.STATES
		var accent: Color=Color(P.NATIONS[p.owner(id)].colour) if p.owner(id) in P.STATES else game.LINE
		game.stripe(b,1,4,5 if court else 3,53,accent)
		var x:=10 if court else 21
		if court: Banner.flag(game,b,id,x,13,26,36)
		else: game.art(b,Crests.plates[Crests.landmark(id)],x,15,29,29)
		var gap:=x+34
		var name:=P.title(id)
		game.label(b,name,gap,5,241-gap if court else 192-gap,25,15 if name.length()>15 else 17,game.MILK,game.strong)
		game.label(b,p.leader(m,id),gap,31,190-gap,23,15,game.MUTED)
		var score:=affinity(id)
		var col: Color=game.RED if score.begins_with("-") else game.GREEN if score.begins_with("+") else game.GOLD
		game.label(b,score,192,30 if court else 15,43,28,16,col,game.strong,RIGHT)
		if id==actor: picked=b
	if not address.get_child_count():
		var empty: Label=game.label(address,"Совпадений нет",0,0,150,45,17,game.MUTED)
		empty.custom_minimum_size.y=42.
	var container: ScrollContainer=address.get_parent()
	if is_instance_valid(picked) and picked.get_parent()==address:
		container.call_deferred("ensure_control_visible",picked)
	else: container.set_deferred("scroll_vertical",scroll_pos)

func sidebar() -> void:
	var right: Panel=game.panel(panel,1016,106,345,681,game.DARK,game.LINE,6)
	Faces.face(game,right,actor,13,14,67)
	game.label(right,p.leader(m,actor),93,13,244,33,22,game.MILK,game.bold)
	game.label(right,P.rank_of(actor),94,48,240,25,17,game.GOLD,game.strong)
	game.label(right,P.title(actor),15,87,314,30,19,game.TEXT,game.strong)
	game.label(right,status(actor),15,117,314,28,16,game.MUTED)
	var connected:=T.contacts(m,actor)
	var self_card:=actor==p.office
	var summary:=p.history(m,actor,p.office) if connected and not self_card else ""
	if connected and not self_card:
		var score:=p.attitude(actor,p.office)
		var hint:=summary
		for key: String in ["trade","pass","oath","defence"]:
			var why:=T.availability(m,key,actor,p.office)
			if why and ("нужно" in why.to_lower() or "мало" in why.to_lower()): hint+="\n"+why
		var aff: Button=game.button(right,"Отношение к вам   ·   %+d"%score,13,153,319,43,history,"","flat",hint)
		aff.add_theme_color_override("font_color",game.GREEN if score>=0 else game.RED)
		aff.name="Reasons"
	elif self_card:
		game.button(right,"Полномочия и преемство",13,153,319,43,authority,"flag","flat")
	else:
		game.label(right,"?   ·   Нет посольства",14,153,316,43,17,game.MUTED,game.strong)
	game.ornament(right,15,211,315)
	var slots:=game.scroll_box(right,11,225,323,302) as VBoxContainer
	if actor in P.SEATS and not P.tribe(actor) and m.realm.controls(actor):
		if actor in m.leaders.posts:
			wrapped(slots,"Наместник   ·   "+m.chief_at(actor).name,286,36,16,game.GOLD)
		if m.realm.deserted(actor):
			wrapped(slots,"Рынок закрыт до 100 жителей",286,44,16,game.RED)
	var support:=S.defenders(m,actor)
	if support:
		row_heading(slots,"КТО ПРИДЁТ НА ПОМОЩЬ")
		for id: int in support:
			ledger_line(slots,support[id],show_deal.bind(id),pin==id,74,reason(id)).name="Defender%d"%id
	var lands:=p.domains(actor) if actor in P.STATES else []
	if lands:
		row_heading(slots,"ГОРОДА И РОДЫ")
		for id: int in lands: ledger_line(slots,P.title(id)+"   ·   "+p.leader(m,id),select_actor.bind(id),false,41,reason(id))
	if actor not in P.STATES and p.owner(actor)!=actor:
		ledger_line(slots,"Хан   ·   "+p.leader(m,p.owner(actor)),select_actor.bind(p.owner(actor)),false,40)
	row_heading(slots,"ОБЯЗАТЕЛЬСТВА И ВОЙНЫ")
	var any:=false
	for id: int in P.ACTORS:
		if id==actor or not S.known(m,actor,id): continue
		var terms:=S.details(m,actor,id)
		for text: String in terms:
			if text.begins_with("Общая держава"): continue
			any=true
			var description:=P.title(id)+"    /    "+text
			ledger_line(slots,description,show_deal.bind(id),pin==id,58,reason(id))
	if not any:
		wrapped(slots,"Нет действующих обязательств среди известных сторон." if connected else "Пока сведений нет. Установите контакт с главой.",294,72,16,game.MUTED)
	if actor in P.Frontier.SEATS and m.realm.controls(actor):
		var s: Dictionary=m.realm.lands.seats[actor]
		var title: String="Преданность рода" if P.tribe(actor) else "Поддержка совета"
		wrapped(slots,title+"   ·   "+str(s.loyalty),286,36,16,game.GOLD)
	game.ornament(right,15,539,315)
	var action_y:=553
	if return_talk:
		game.label(right,"Собеседник · "+p.leader(m,map_origin),13,562,319,36,17,game.GOLD,game.strong,CENTER)
		game.label(right,"Условия сохранены · Esc",13,606,319,38,16,game.MUTED,game.sans,CENTER)
		return
	if self_card or (actor in P.SEATS and m.realm.controls(actor)) or (actor==10 and m.realm.clan.protection>m.season):
		game.button(right,"Управление владением",13,action_y,319,43,manage,"city","active")
	elif actor in P.SEATS:
		game.button(right,"Показать на карте",13,action_y,319,43,locate,"center","flat")
	elif actor in P.STATES:
		game.button(right,"Показать ставку",13,action_y,319,43,locate,"center","flat")
	if self_card:
		game.button(right,"Найти партнёра",13,607,319,54,tab.bind(PARTNERS),"dip","gold")
	elif not connected:
		var err:=T.availability(m,"envoy",p.office,actor)
		if not err: game.button(right,"Отправить послов",13,607,319,54,start.bind(N.draft(m,actor,"envoy")),"dip","gold")
		else:
			var text: Label=game.label(right,err,15,604,315,61,16,game.MUTED,game.strong,CENTER)
			text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	else:
		game.button(right,"Переговоры",13,607,319,54,start.bind(N.draft(m,actor)),"dip","gold").name="Talk"

func row_heading(box: VBoxContainer,title: String) -> void:
	wrapped(box,title,250,30,14,game.GOLD)

func wrapped(box: VBoxContainer,title: String,width: int,height: int,fs: int,tint: Color) -> Label:
	var text: Label=game.label(box,title,0,0,width,height,fs,tint,game.strong if fs<16 else game.sans)
	text.custom_minimum_size=Vector2(width,height)
	text.clip_text=false
	text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return text

func ledger_line(box: VBoxContainer,txt: String,callback: Callable,active: bool,height: int,hint: String="") -> Button:
	var b: Button=game.button(box,"",0,0,0,0,callback,"","active" if active else "flat",hint if hint else txt)
	var lines:=ceili(game.strong.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x/254.)
	var h:=maxi(height,lines*23+16)
	b.custom_minimum_size=Vector2(286,h)
	var l: Label=game.label(b,txt,10,2,279,h-4,16,game.MILK,game.strong)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return b

func history() -> void:
	if explained:
		render()
		return
	explained=true
	for item: Control in panel.find_children("*","Control",true,false):
		item.focus_mode=Control.FOCUS_NONE
	var cover: Panel=game.panel(panel,0,0,WIDTH,HEIGHT,Color("061719c4"))
	var card: Panel=game.panel(cover,325,99,734,609,game.DEEP,game.GOLD,7)
	game.label(card,"Отношение к вам",27,17,606,42,25,game.MILK,game.bold)
	game.label(card,P.title(actor)+" → "+P.title(p.office)+"   %+d"%p.attitude(actor,p.office),28,62,656,33,19,game.GOLD,game.strong)
	game.ornament(card,24,111,684)
	var list: VBoxContainer=game.scroll_box(card,28,128,674,389)
	for row: Array in p.causes.get(P.key(actor,p.office),[]):
		var h:=59 if row[2].length()>35 else 38
		var strip:=Control.new()
		list.add_child(strip)
		strip.custom_minimum_size=Vector2(632,h)
		game.label(strip,m.calendar(row[0]),4,0,138,h,16,game.MUTED)
		var cause: Label=game.label(strip,row[2],147,0,421,h,17,game.TEXT,game.strong)
		cause.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		game.label(strip,"%+d"%row[1],575,0,62,h,18,game.GREEN if row[1]>=0 else game.RED,game.strong,RIGHT)
	for fact: String in S.details(m,actor,p.office): wrapped(list,fact,610,38,16,game.GOLD)
	game.button(card,"Вернуться",248,535,238,50,render,"","active","Esc").grab_focus()

func authority() -> void:
	close()
	game.banner.open()

func manage() -> void:
	if actor in P.SEATS:
		domestic.open(actor)
	else:
		locate()

func locate() -> void:
	var spot:=p.point(m,actor)
	close()
	if actor in P.SEATS: game.select(actor)
	elif actor==p.office and not p.local: game.select(M.Homes.CAMP)
	else:
		game.view.preset(1)
		game.view.goal=spot
		game.sync_camera()

func start(draft: Dictionary,incoming:=false) -> void:
	if draft.a!=p.office or draft.b==p.office: return
	actor=draft.b
	map_origin=actor
	return_talk=false
	session.begin(draft,incoming)
	page=TALK
	render()

func show_links() -> void:
	return_talk=true
	query=""
	mine=false
	category=-1
	actor=map_origin
	pin=-1
	towards=false
	page=MAP
	render()

func resume_talk() -> void:
	actor=map_origin
	page=TALK
	return_talk=false
	render()

func finish(to_journal:=false) -> void:
	return_talk=false
	actor=map_origin
	towards=actor in [p.state,p.office]
	pin=p.office if not to_journal and S.details(m,actor,p.office) else -1
	session.reset()
	mine=false
	category=-1
	page=JOURNAL if to_journal else MAP
	render()

func find_partners(index: int) -> void:
	need=index
	page=PARTNERS
	render()

func partners() -> void:
	game.label(panel,"Что вам нужно?",27,110,487,40,25,game.MILK,game.bold)
	game.label(panel,"Известные стороны   ·   условия можно изменить на встрече",367,110,899,40,18,game.MUTED)
	for i in NEEDS.size():
		var btn: Button=game.button(panel,LABELS[i],26,171+57*i,296,49,find_partners.bind(i),"","active" if need==i else "flat",T.KINDS[NEEDS[i]][2])
		btn.name="Need%d"%i
	var list: VBoxContainer=game.scroll_box(panel,351,171,1001,590)
	var rows: Array=[]
	for id: int in P.ACTORS:
		if id==p.office or not T.contacts(m,id): continue
		var offer:=suggest(id,NEEDS[need])
		if not offer: continue
		var q:=N.rate(m,offer)
		if q.error: continue
		rows.append({"id":id,"offer":offer,"chance":q.chance,"summary":N.summary(m,offer)})
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.chance>b.chance)
	if not rows:
		wrapped(list,"Нет подходящих сторон. Проверьте действующие договоры и свои полномочия, отправьте послов к незнакомым соседям.",900,120,20,game.TEXT)
	for item: Dictionary in rows:
		var id: int=item.id
		var card:=game.button(list,"",0,0,0,0,start.bind(item.offer),"","flat",item.summary) as Button
		card.name="Candidate%d"%id
		card.custom_minimum_size=Vector2(931,114)
		Faces.face(game,card,id,15,18,78)
		game.label(card,P.title(id),110,7,420,33,20,game.MILK,game.strong)
		var words:=PackedStringArray()
		for row: Dictionary in item.offer.rows: words.append(T.describe(m,row))
		var info: Label=game.label(card,"   /   ".join(words),110,41,641,69,16,game.TEXT)
		info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		game.label(card,"Согласие",767,16,174,29,16,game.MUTED,game.strong,CENTER)
		game.label(card,"%d %%"%item.chance,766,45,176,45,26,game.GREEN if item.chance>=60 else game.GOLD,game.bold,CENTER)

func suggest(id: int,k: String) -> Dictionary:
	var d:=N.draft(m,id,k,T.shared(k))
	var row: Dictionary=d.rows[0]
	if T.availability(m,k,row.giver,row.taker): return {}
	if k=="pasture":
		row.site=-1
		for idx: int in T.next_id(m,id,p.office,k):
			if M.Homes.Grazing.shelter(idx):
				row.site=idx
				break
		if row.site<0: return {}
		if M.Homes.Grazing.owners[row.site]==id: return N.grazing(m,row.site)
		d.rows.append(T.make(m,"gold",p.office,id))
	return d

func mail() -> void:
	game.label(panel,"Письма и голоса",29,110,440,38,24,game.MILK,game.bold)
	game.label(panel,"Срок ответа   ·   до конца сезона",625,111,713,36,17,game.GOLD,game.strong,RIGHT)
	var list: VBoxContainer=game.scroll_box(panel,28,174,1320,578)
	if note: wrapped(list,note,1230,72,18,game.GOLD)
	if not p.votes and not p.inbox:
		wrapped(list,"Новых писем и голосований нет.",1160,74,20,game.MUTED)
	for vote: Dictionary in p.votes:
		var row: Dictionary=vote.row
		var ballot:=Control.new()
		list.add_child(ballot)
		ballot.custom_minimum_size=Vector2(1265,137)
		game.panel(ballot,0,0,1283,132,game.DARK,game.LINE,6)
		game.label(ballot,"Решение союза   ·   "+T.describe(m,row),17,9,884,38,20,game.MILK,game.strong)
		var choices:=PackedStringArray()
		for id: int in vote.members:
			choices.append(P.title(id)+" — "+("за" if id in vote.yes else "против" if id in vote.no else "ждём ответа"))
		var participants: Label=game.label(ballot,"   ·   ".join(choices),16,52,862,70,17,game.TEXT)
		participants.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		game.label(ballot,"Большинство   ·   %d из %d"%[floori(vote.members.size()*.5)+1,vote.members.size()],894,13,364,37,17,game.GOLD,game.strong,CENTER)
		if p.office in vote.members and p.office not in vote.yes+vote.no:
			if pending_vote.get("id",-1)==vote.id:
				game.button(ballot,"Назад",891,66,133,47,cancel_vote,"","flat")
				game.button(ballot,"Подтвердить «за»" if pending_vote.yes else "Подтвердить «против»",1033,66,234,47,cast_vote,"","active")
			else:
				game.button(ballot,"За",894,66,172,47,vote_on.bind(vote.id,true),"","active")
				game.button(ballot,"Против",1079,66,182,47,vote_on.bind(vote.id,false),"","flat")
	for d: Dictionary in p.inbox:
		var info:=N.summary(m,d)
		var section:=Control.new()
		list.add_child(section)
		var h:=maxi(142,(info.count("\n")+1)*24+78)
		section.custom_minimum_size=Vector2(1283,h+5)
		game.panel(section,0,0,1283,h,game.DARK,game.LINE,6)
		Faces.face(game,section,d.b,15,21,75)
		game.label(section,p.leader(m,d.b)+"    /    "+P.title(d.b),106,10,830,34,21,game.MILK,game.strong)
		var terms: Label=game.label(section,info,106,47,848,h-51,16,game.TEXT)
		terms.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		game.button(section,"Рассмотреть",996,19,251,49,start.bind(d.duplicate(true),true),"dip","active").name="Letter%d"%d.b
		game.label(section,"Срок   ·   "+m.calendar(d.expires),977,74,290,39,16,game.GOLD,game.strong,CENTER)

func vote_on(id: int,yes: bool) -> void:
	pending_vote={"id":id,"yes":yes}
	render()

func cancel_vote() -> void:
	pending_vote.clear()
	render()

func cast_vote() -> void:
	if not pending_vote: return
	var before:=p.last_news
	var valid:=M.Covenants.ballot(m,pending_vote.id,pending_vote.yes)
	note=(p.last_news if p.last_news!=before else "Ваш голос учтён.") if valid else "Условия изменились. Голосование уже закрыто."
	game.sounds.play("accord" if valid else "danger")
	cancel_vote()

func journal() -> void:
	game.label(panel,"Дипломатическая летопись",26,113,660,48,26,game.MILK,game.bold)
	var list: VBoxContainer=game.scroll_box(panel,24,180,1325,575)
	if not p.journal: wrapped(list,"События переговоров появятся здесь.",1000,60,19,game.MUTED)
	for item: Dictionary in p.journal:
		wrapped(list,m.calendar(item.season),280,28,16,game.GOLD)
		wrapped(list,item.text,1255,41,18,game.TEXT)
		var bar:=game.stripe(list,0,0,0,1,game.LINE) as ColorRect
		bar.custom_minimum_size.y=1.
