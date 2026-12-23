extends Control
## The vote can be inspected throughout a reign. Only the final button changes
## the ruler. The state itself is also safe to save at the choice.
const March=preload("res://valley/march.gd")
const Court=March.Court
const Faces=preload("res://valley/portraits.gd")
const W:=1090
const H:=728
const RIGHT=HORIZONTAL_ALIGNMENT_RIGHT
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
enum { HEIRS, ADVISERS, REIGNS }
var game: Node
var sim: March
var panel: Panel
var court: Court:
	get: return sim.court
var page:=HEIRS
var target:=-1
var hero:=0
var peer:=1
var retiring:=false
var reply:=""

func setup(root: Node,campaign: March) -> void:
	game=root
	sim=campaign
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme=game.skin
	mouse_filter=Control.MOUSE_FILTER_STOP
	hide()

func open(member: int=-1) -> void:
	if sim.accords.busy(sim) or game.session.visible or game.diplomacy.visible or game.budget_window.visible: return
	if game.orders.open_book or game.orders.warning or game.help.visible: return
	if game.command_window.visible: game.command_window.close()
	if sim.politics.local:
		game.banner.open()
		return
	game.hidden_ui=false
	game.get_node("HUD").show()
	game.orders.cancel_aim()
	game.columns.finish()
	game.view.velocity=Vector2.ZERO
	game.view.drag=0
	game.hud.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_DISABLED
	get_viewport().gui_release_focus()
	hero=maxi(member,0)
	peer=(hero+1)%3
	page=ADVISERS if member>=0 else HEIRS
	target=court.ranking(sim)[0].id
	retiring=false
	reply=""
	show()
	layout()

func hide_panel() -> void:
	hide()
	game.hud.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_INHERITED

func close() -> void:
	if retiring:
		retiring=false
		layout()
		return
	hide_panel()
	if court.pending: game.session.open()

func swap(next: int) -> void:
	page=next
	retiring=false
	reply=""
	layout()

func choose(id: int) -> void:
	target=id
	reply=""
	retiring=false
	layout()

func select_officer(id: int) -> void:
	hero=id
	if peer==id: peer=(id+1)%3
	reply=""
	layout()

func other(id: int) -> void:
	peer=id
	reply=""
	layout()

func act(action: String,id: int) -> void:
	if not court.act(sim,action,id,hero): return
	game.sync()
	reply=court.news
	retiring=false
	if court.pending: target=court.ranking(sim)[0].id
	game.sounds.play("accord" if action in ["marry","nominate"] else "coin" if action=="feast" else "tap")
	layout()

func retire() -> void:
	retiring=true
	layout()

func elect(peace: bool) -> void:
	if not court.elect(sim,target,peace): return
	hide_panel()
	game.sounds.play("accord")
	game.sync()
	game.orders.updated(court.news)
	game.session.checkpoint(true)
	game.orders.conclusion()

func line(title: String,x: int,y: int,w: int,h:=28,fs:=17,tone:=Color.TRANSPARENT,emph:=false,align:=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	return game.label(panel,title,x,y,w,h,fs,game.TEXT if tone==Color.TRANSPARENT else tone,game.strong if emph else game.sans,align)

func action(key: String,caption: String,id: int,x: int,y: int,w: int,tip: String,style:="flat") -> void:
	var reason:=court.unavailable(sim,key,id,hero)
	var btn: Button=game.button(panel,caption,x,y,w,45,act.bind(key,id),"",style,reason if reason else tip,not reason.is_empty())
	btn.name="Court_"+key

func layout() -> void:
	if not visible: return
	for node in get_children():
		remove_child(node)
		node.queue_free()
	game.panel(self,0,0,size.x,size.y,Color("061715c8"))
	panel=game.panel(self,roundf((size.x-W)*.5),roundf((size.y-H)*.5),W,H,game.DEEP,game.GOLD,8)
	game.art(panel,game.BADGE,25,17,62,62)
	game.label(panel,"Выборы хана" if court.pending else "Ханский совет",105,12,454,43,29,game.MILK,game.bold)
	line("%s   ·   Хан %s"%[sim.date(),court.title],106,51,480,26,16,game.GOLD,true)
	line("КАЗНА    %s      /      АВТОРИТЕТ    %d"%[game.num(sim.realm.gold),sim.realm.authority],575,27,357,38,16,game.GOLD,true,RIGHT)
	game.button(panel,"Меню" if court.pending else "К карте",948,23,119,45,close,"","flat","Esc")
	game.ornament(panel,23,91,W-46)
	for i in 3:
		var titles:=["Султаны","Советники","Правление"]
		game.button(panel,titles[i],24+i*198,107,188,41,swap.bind(i),"","active" if page==i else "flat")
	line("Решение требуется сейчас" if court.pending else "Передача власти   ·   "+sim.calendar(court.next_spring),620,110,442,34,17,game.GOLD if court.pending else game.MUTED,true,RIGHT)
	match page:
		HEIRS: heirs()
		ADVISERS: advisers()
		REIGNS: reigns()
	game.ornament(panel,23,649,W-46)
	var tip: String=reply if reply else "Голоса закреплены. Выберите султана и изучите условия передачи власти." if court.pending else "Поддержка меняется после боёв, назначений, свадеб и вступления родов."
	line(tip,26,666,789,35,16,game.GOLD if reply else game.MUTED)
	if court.pending:
		if page!=HEIRS: game.button(panel,"Вернуться к выборам",826,663,238,43,swap.bind(HEIRS),"","active")
	else:
		var why:=court.unavailable(sim,"retire",0)
		game.button(panel,"Передать власть",842,663,222,43,retire,"","flat",why if why else "Созвать совет раньше срока",not why.is_empty())
	if retiring: confirmation()

func confirmation() -> void:
	var fog: Panel=game.panel(panel,0,0,W,H,Color("051517db"),game.GOLD,7)
	fog.mouse_filter=Control.MOUSE_FILTER_STOP
	var note: Panel=game.panel(fog,251,241,588,243,game.DEEP,game.GOLD,6)
	game.label(note,"Созвать совет сейчас?",27,18,541,45,26,game.MILK,game.bold)
	game.label(note,"Хан отойдёт от дел. Поддержка султанов закрепится,\nи совету предстоит избрать нового правителя.",28,73,537,61,18,game.TEXT)
	game.button(note,"Отмена",27,160,246,52,close,"","flat")
	game.button(note,"Начать выборы",289,160,270,52,act.bind("retire",0),"","gold")

func heirs() -> void:
	var order:=court.ranking(sim)
	for i in 3:
		var count: Dictionary=order[i]
		var p: Dictionary=court.princes[count.id]
		var card: Button=game.button(panel,"",24,169+i*126,340,116,choose.bind(p.id),"","active" if p.id==target else "flat")
		card.name="Prince%d"%p.id
		game.label(card,p.name,19,11,212,33,23,game.MILK,game.bold)
		game.label(card,str(count.score),241,11,77,33,23,game.GOLD,game.strong,RIGHT)
		game.label(card,court.house(sim,p.branch),19,46,300,24,16,game.TEXT)
		game.stripe(card,20,81,298,4,game.DIM)
		game.stripe(card,20,81,298.*count.score/order[0].score,4,game.GOLD)
		game.label(card,"Выбор хана" if p.id==court.nominee else "Старший султан" if p.seniority==3 else "Султан",20,87,300,24,14,game.GOLD if p.id==court.nominee else game.MUTED,game.strong)
	line("Две ветви династии",26,555,330,29,17,game.GOLD,true)
	line("Военная слава усиливает голос.\nЗа титул борются только чингизиды.",26,584,350,53,16,game.MUTED)
	var chosen: Dictionary=court.princes[target]
	var t:=court.tally(sim,target)
	game.panel(panel,382,169,683,273,game.DARK,game.LINE,6)
	game.label(panel,chosen.name,402,182,281,42,26,game.MILK,game.bold)
	line(court.family(target),662,188,378,31,16,game.MUTED,true,RIGHT)
	var values: Array=[t.rank,t.kin,t.favour,t.support]
	for i in 4:
		var tags:=["Старшинство","Родство","Слово хана","Знать"]
		var x:=403+i*163
		line(tags[i],x,234,145,27,16,game.MUTED)
		line("+%d"%values[i],x,259,145,38,23,game.GOLD,true)
	line("Голоса   ·   "+(t.names if t.names else "никто из советников"),403,307,635,29,17,game.TEXT,true)
	game.stripe(panel,403,350,639,1,game.DIM)
	line("Поддержка совета",403,366,349,42,20,game.MILK,true)
	line("%d"%t.score,870,364,168,47,26,game.GOLD,true,RIGHT)
	var f:=court.forecast(sim,target)
	if court.pending:
		vote(f)
	else:
		line("Узнайте, кто поддержит султана",387,461,660,31,19,game.MILK,true)
		line("Слово хана даёт четверть авторитета. Решение можно менять раз в год.\nПри разрыве меньше 8 голосов возникнет спор о власти.",388,497,675,59,17,game.TEXT)
		action("nominate","Назвать преемником" if court.nominee!=target else "Преемник назван",target,385,578,331,"Султан получит поддержку хана","gold")
		game.button(panel,"Влиять через советников",731,578,333,45,swap.bind(ADVISERS),"","active")

func vote(f: Dictionary) -> void:
	var opponent: String=court.princes[f.other].name
	var status: String="Спор за престол" if f.dispute else "Уверенная поддержка"
	line(status+"   ·   "+opponent+"   /   разрыв %+d"%f.margin,385,451,676,33,18,game.GOLD if f.dispute else game.GREEN,true)
	var effects: String="Преданность сторонников %+d   ·   противников %+d"%[f.backers,f.critics]
	if f.tribe: effects+="   ·   Бозтау %+d"%f.tribe
	line(effects,386,491,679,29,16,game.TEXT)
	var text: String="Авторитет %+d."%f.authority
	if f.dispute and not sim.realm.owned: text+=" Отношения с Аккалой −10."
	if sim.realm.lands.unions: text+=" Недовольство жузов "+("+20." if f.dispute else "−8.")
	if f.error: text=f.error
	line(text,386,523,679,30,16,game.RED if f.error else game.MUTED)
	game.button(panel,"Провозгласить ханом",385,575,326,49,elect.bind(false),"","gold",f.error,not f.error.is_empty())
	if f.dispute:
		var b:=court.forecast(sim,target,true)
		var hint: String="Авторитет %+d. Преданность соперников %+d. Бозтау %+d. Договоры сохраняются."%[b.authority,b.critics,b.tribe]
		game.button(panel,"Примирить дома   ·   24",725,575,339,49,elect.bind(true),"","active",b.error if b.error else hint,not b.error.is_empty())
		line("С примирением   ·   авторитет %+d, противники %+d"%[b.authority,b.critics]+(", Бозтау %+d"%b.tribe if b.tribe else "")+(", жузы −8" if sim.realm.lands.unions else ""),386,624,679,22,14,game.MUTED)

func advisers() -> void:
	var people: Array=sim.leaders.people
	for i in 3:
		var h: Dictionary=people[i]
		var card: Button=game.button(panel,"",24,169+i*133,340,122,select_officer.bind(i),"","active" if i==hero else "flat")
		card.name="Adviser%d"%i
		Faces.show(game,card,h,14,17,83)
		game.label(card,h.name,113,12,189,32,22,game.MILK,game.bold)
		game.label(card,"Погиб" if not Court.alive(sim,i) else ("Старший полководец" if court.senior==i else court.mandate(sim,i)),113,45,211,27,16,game.GOLD,game.strong)
		game.label(card,"Голосов   %d   ·   %s"%[court.voice(sim,i),court.princes[court.supporters[i]].name],113,77,218,26,15,game.TEXT)
	line("Войско и должность",26,574,340,27,17,game.GOLD,true)
	line("Старший полководец даёт +6 голосов.\nВ армии он служит по назначению.",26,599,346,46,15,game.MUTED)
	var advisor: Dictionary=people[hero]
	var sponsor: String=court.princes[court.supporters[hero]].name
	game.panel(panel,382,169,683,139,game.DARK,game.DIM,6)
	game.label(panel,advisor.name,401,179,235,37,23,game.MILK,game.bold)
	line("Поддерживает   ·   "+sponsor,614,184,424,32,17,game.GOLD,true,RIGHT)
	line("Слава %d     /     Преданность %d     /     Победы %d"%[advisor.fame,advisor.loyalty,advisor.wins],402,219,621,29,17)
	var marriage: String="Дом свободен для брачного союза" if court.alliances[hero]<0 else "Супруга — "+court.marriages[hero].bride+"    /    "+court.house(sim,court.alliances[hero])+"    /    "+sim.calendar(court.marriages[hero].turn)
	if court.alliances[hero]>=0:
		Faces.medal(game,panel,Faces.ESTATES,4,13+hero,398,253,46)
		line(marriage,455,258,593,34,16,game.TEXT)
	else:
		line(marriage,402,259,627,29,16,game.MUTED)
	for i in 3:
		var p: Dictionary=court.princes[court.candidates[i]]
		var pick: Button=game.button(panel,p.name,382+i*232,323,219,43,choose.bind(p.id),"","active" if p.id==target else "flat")
		pick.name="Support%d"%p.id
	action("back","Уговорить   ·   −8 преданности",target,382,381,332,"При преданности от 65 сменит голос раз в год")
	action("marry","Брачный союз   ·   20 золота",target,730,381,335,"Супруга — "+Court.SPOUSES[hero]+" из выбранной ветви. +5 голосов и +8 преданности. Ветвь нельзя сменить.","active")
	game.stripe(panel,382,450,681,1,game.LINE)
	var col:=0
	for j in 3:
		if j==hero: continue
		var link:=court.relation(hero,j)
		var rel: Button=game.button(panel,"%s   ·   %s  %+d"%[people[j].name,Court.mood(link),link],382+col*348,468,332,43,other.bind(j),"","active" if peer==j else "flat","При поддержке одного султана союз даёт каждому +2 голоса, соперничество отнимает 2")
		rel.name="Peer%d"%j
		col+=1
	line("Пир сближает двух советников на 35 и добавляет обоим 5 преданности.",383,524,689,31,16,game.MUTED)
	action("feast","Устроить пир   ·   12 золота",peer,382,573,332,"Один пир в год","active")
	action("appoint","Назначить старшим" if court.senior!=hero else "Старший полководец",0,730,573,335,"Старший получает 5 преданности. Предшественник теряет 8, отношения между ними −20.","gold")

func reigns() -> void:
	var h:=court.history
	game.label(panel,"Хан "+court.title,27,173,469,42,25,game.MILK,game.bold)
	line(court.house(sim,court.princes[court.ruler].branch)+"    /    У власти с "+sim.calendar(court.accession).to_lower(),28,219,640,35,17,game.TEXT)
	line("Выборов   %d     /     Споров   %d     /     Потрачено   %d золота"%[court.decisions,court.disputed,court.spent],28,266,899,30,17,game.GOLD,true)
	game.stripe(panel,26,313,W-52,1,game.DIM)
	var entries: VBoxContainer=game.scroll_box(panel,27,331,W-54,205)
	for i in range(h.size()-1,-1,-1):
		var record: Dictionary=h[i]
		var a: String=court.princes[record.from].name
		var b: String=court.princes[record.to].name
		var result: String="По согласию" if not record.dispute else ("Дома примирились" if record.paid else "Оспорено")
		var item:=Label.new()
		item.text="%s     ·     %s   →   %s     /     %s"%[sim.calendar(record.season),a,b,result]
		item.add_theme_color_override("font_color",game.MILK)
		entries.add_child(item)
	if not h: line("Первая передача власти ещё впереди.",30,335,730,30,17,game.MUTED)
	line("О сценарии",27,551,310,30,18,game.GOLD,true)
	line("Родство первых султанов основано на исторических сведениях. Браки, состав совета, сроки правления\nи последующие поколения зависят от сценария и решений в вашей партии.",27,585,1025,55,17)
