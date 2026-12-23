extends RefCounted
## Administrative actions kept separate from offers and demands.
const M=preload("res://valley/march.gd")
const P=M.Sovereignty
const Clan=M.Homes.Clan
const Faces=preload("res://valley/dignitaries.gd")
const Crests=preload("res://valley/insignia.gd")
var owner: Control
var game: Node
var m: M
var id: int
var ground:=-1
var news:=""
var pending:=""

func setup(host: Control) -> void:
	owner=host
	game=owner.game
	m=owner.m

func open(site: int) -> void:
	id=site
	ground=-1
	news=""
	pending=""
	owner.page=owner.INTERNAL
	owner.render()

func back() -> void:
	if pending:
		pending=""
		owner.render()
	else: owner.select_actor(id)

func draw(panel: Panel) -> void:
	var p:=m.politics
	var clan:=P.tribe(id)
	var r:=m.realm
	var mine:=r.controls(id)
	game.label(panel,P.title(id),34,113,636,46,26,game.MILK,game.bold)
	game.label(panel,P.rank_of(id)+" "+p.leader(m,id),36,165,571,36,20,game.GOLD,game.strong)
	var box: Panel=game.panel(panel,38,223,265,495,game.DARK,game.LINE,6)
	Faces.figure(game,box,id,22,15,221,465)
	var figures: Array=[r.population[id],r.livestock[id],M.Squads.amount(m.stationed(id))]
	for i in 3:
		game.art(panel,Crests.plates[[Crests.PEOPLE,Crests.HERD,Crests.ARMY][i]],327+150*i,219,39,39)
		game.label(panel,game.num(figures[i]),369+150*i,220,107,37,19,game.TEXT,game.strong)
	game.button(panel,"Связи",1126,124,221,46,owner.select_actor.bind(id),"map","flat","Esc")
	game.ornament(panel,330,277,431)
	var y:=305
	if mine:
		game.button(panel,"Открыть владение",331,y,420,51,locate.bind(0),"center","active")
		y+=65
		if id!=10:
			game.button(panel,"Найм",331,y,206,51,locate.bind(1),"horse","flat")
			if not clan:
				game.button(panel,"Постройки",545,y,206,51,locate.bind(2),"city","flat")
				y+=65
				game.button(panel,"Налоги и совет",331,y,420,51,tax,"gold","flat")
			if clan and not p.local:
				game.button(panel,"Жузы",545,y,206,51,unions,"people","flat")
			y+=65
		elif not r.clan.error(m,"call"):
			game.button(panel,"Собрать сотню   ·   18",331,y,420,51,confirm.bind("call"),"horse","flat")
			y+=65
		if clan and not p.local:
			if id in M.World.KIN:
				for act: String in ["rest","release"]:
					if r.lands.error(m,id,act): continue
					game.button(panel,"Освободить от службы" if act=="rest" else "Отпустить род",331,y,420,51,confirm.bind(act),"","war" if act=="release" else "flat")
					y+=65
			elif not r.clan.error(m,"release"):
				game.button(panel,"Отпустить род",331,y,420,51,confirm.bind("release"),"","war")
	if p.local and p.office==id and clan:
		game.button(panel,"Перекочёвка",331,y,420,51,migrate,"tent","active")
		y+=65
	elif p.office!=id:
		game.button(panel,"Переговоры",331,y,420,51,owner.start.bind(M.Negotiations.draft(m,id)),"dip","active")
	if id==10: journey(panel)
	else:
		var state: Dictionary=r.lands.seats.get(id,{})
		game.label(panel,"Состояние владения",802,220,526,47,21,game.MILK,game.bold)
		var loyalty: int=state.loyalty if state else r.city_loyalty
		game.label(panel,("Преданность   ·   " if clan else "Поддержка совета   ·   ")+str(loyalty)+" / 100",803,291,530,44,18,game.GOLD,game.strong)
		var info: String="Жители и гарнизон получают продовольствие из деревень. Налоги меняют отношение горожан к власти."
		if clan: info="От преданности зависят сбор податей и служба воинов. Низкая преданность грозит выходом из державы."
		var t: Label=game.label(panel,info,803,347,489,130,18,game.TEXT)
		t.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	game.label(panel,news,33,738,1305,39,17,game.GOLD,game.strong)
	if pending: confirmation(panel)

func locate(which: int) -> void:
	owner.locate()
	game.orders.center_card.tab(which)

func tax() -> void:
	owner.close()
	game.budget_window.open_councils(id)

func unions() -> void:
	owner.close()
	game.land_window.open_unions(M.World.info[id].zone)

func migrate() -> void:
	owner.close()
	game.banner.open()
	game.banner.migrate()

func journey(panel: Panel) -> void:
	game.label(panel,"Перекочёвка Бозтау",806,211,522,46,22,game.MILK,game.bold)
	var c:=m.realm.clan
	for i in Clan.PITCHES.size():
		game.button(panel,Clan.GROUNDS[i],807+(i%2)*267,274+floori(i*.5)*61,256,51,preview.bind(i),"","active" if ground==i else "flat","",c.zone==i)
	if ground>=0:
		var route:=m.migration.order(m,ground)
		var message: String=route.get("error","Обоз продолжит путь в следующем сезоне." if not route.get("camp",false) else "Семьи достигнут стоянки в этом сезоне.")
		if ground==2 and not m.realm.owned and (c.winter_until<=m.season or route.has("fee")):
			message="Для зимовки нужно отдельно согласовать выпас и проход для семей с Аккалой."
			game.button(panel,"Условия зимовки",807,501,521,55,winter,"dip","active")
		elif not route.has("error"):
			game.button(panel,"Вести обоз",807,501,521,55,confirm.bind("move"),"tent","active")
		var words: Label=game.label(panel,message,810,400,511,95,18,game.TEXT)
		words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if M.Migration.may_halt(m):
		game.button(panel,"Остановить обоз",807,576,521,50,confirm.bind("halt"),"","flat")

func preview(index: int) -> void:
	ground=index
	owner.render()

func winter() -> void:
	var draft:=M.Negotiations.draft(m,6,"pasture",false)
	draft.rows[0].unit=-10
	if not m.passage and not m.family_pass(): draft.rows.append(M.Clauses.make(m,"migration",6,draft.a))
	draft.rows.append(M.Clauses.make(m,"gold",draft.a,6))
	owner.start(draft)

func confirm(action: String) -> void:
	pending=action
	owner.render()

func confirmation(panel: Control) -> void:
	var shade: Panel=game.panel(panel,0,0,1384,808,Color("061716ca"))
	var box: Panel=game.panel(shade,366,255,652,298,game.DEEP,game.GOLD,6)
	var message: String={"move":"Перевести семьи на стоянку «"+Clan.GROUNDS[ground]+"»? В этом сезоне сменить её снова нельзя.",
		"halt":"Остановить обоз в пути? Стада будут без выпаса.",
		"call":"Собрать сотню из жителей рода и заплатить 18 золота?",
		"rest":"Временно освободить род от службы?",
		"release":"Род выйдет из державы. Его охрана и семьи перестанут вам подчиняться."}[pending]
	var words: Label=game.label(box,message,29,25,595,141,20,game.MILK,game.strong)
	words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	game.button(box,"Назад",28,203,250,53,back,"","flat").grab_focus()
	game.button(box,"Подтвердить",292,203,330,53,commit,"","war" if pending=="release" else "active")

func commit() -> void:
	if not pending: return
	if pending=="move": m.migration.set_out(m,ground)
	elif pending=="halt": m.migration.halt(m)
	elif id==10: m.realm.clan.act(m,pending)
	else: m.realm.lands.act(m,id,pending)
	m.politics.reconcile(m)
	m.generation+=1
	news=m.message
	pending=""
	if not m.realm.controls(id): owner.select_actor(id)
	else: owner.render()
