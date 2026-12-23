extends SceneTree
## V9.8 acceptance. Drive the live scene with window input. No writes to a
## real player's campaign directory are allowed, even on a failed check.
const M=preload("res://valley/march.gd")
const P=M.Sovereignty
const N=M.Negotiations
const T=M.Clauses
var game: Node
var menu: Control
var sim: M
var directory: String
var profile: String
var size: Vector2i
var suffix: String
var checks:=0
var typography: RefCounted
var failed:=false
var args:=OS.get_cmdline_user_args()

func _initialize() -> void:
	call_deferred("run")

func verify(ok: bool,why: String) -> bool:
	checks+=1
	if not ok and not failed:
		failed=true
		push_error(why)
		quit(1)
	return ok

func run() -> void:
	directory=OS.get_environment("GREAT_STEPPE_QA_DIR")
	profile=OS.get_environment("GREAT_STEPPE_QA_PROFILE")
	if not verify(directory!="" and profile!="" and profile!=directory,"Use an isolated profile"): return
	if not verify(DirAccess.make_dir_recursive_absolute(profile)==OK,"Cannot create isolated profile"): return
	var audit:=OS.get_environment("GREAT_STEPPE_QA_TYPE")
	typography=load(audit if audit else "res://tests/typography.gd").new()
	size=Vector2i(1280,720) if "--720" in args else Vector2i(2560,1080) if "--wide" in args else Vector2i(3840,2160) if "--4k" in args else Vector2i(960,560) if "--small" in args else Vector2i(1920,1080)
	suffix="-%dx%d"%[size.x,size.y]
	game=load("res://valley/valley.tscn").instantiate()
	menu=game.session
	menu.saves.folder=profile
	sim=game.march
	root.add_child(game)
	current_scene=game
	await process_frame
	await process_frame
	root.mode=Window.MODE_WINDOWED
	root.size=size
	await process_frame
	await process_frame
	if not verify(menu.visible and menu.front,"Title not visible"): return
	if "--study" in args:
		if not await study_relations(): return
		finish()
		return
	if not await compare_roles(): return
	if not "--talk" in args and not await map_and_office(): return
	if not "--talk" in args and not await goals(): return
	if not "--talk" in args and not await roadside(): return
	if not await vocabulary(): return
	if not await supplies(): return
	if not await diplomacy(): return
	if not await court_session(): return
	if not await obligations(): return
	if not "--talk" in args and not await peace_after_war(): return
	if "--portraits" in args: await poses()
	finish()

func finish() -> void:
	print("Typography: %d labels, %d issues"%[typography.inspected,typography.problems])
	verify(typography.problems==0,"Unreadable UI")
	print("Campaign views: %d checks, %s"%[checks,"failed" if failed else "ok"])
	quit(1 if failed else 0)

func shot(tag: String) -> void:
	if "--no-shots" in args: return
	await process_frame
	await RenderingServer.frame_post_draw
	typography.inspect(game,tag)
	var image:=root.get_texture().get_image()
	verify(image.get_size()==size and image.save_png(directory.path_join("v980-"+tag+suffix+".png"))==OK,"Capture "+tag)
	print(tag," ",image.get_size()," labels ",typography.inspected," time ",Time.get_ticks_msec())

func key(code: Key) -> void:
	for down in [true,false]:
		var ev:=InputEventKey.new()
		ev.keycode=code
		ev.physical_keycode=code
		ev.pressed=down
		root.push_input(ev,true)

func click(p: Vector2,which: MouseButton=MOUSE_BUTTON_LEFT) -> void:
	for down in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.position=p
		ev.button_index=which
		ev.pressed=down
		root.push_input(ev,true)

func find(host: Node,id: String) -> Button:
	for n: Node in host.get_children():
		if not n is Control or not n.is_visible_in_tree(): continue
		if n is Button and (n.text==id or n.name==id or n.get_meta("title","")==id): return n
		var b:=find(n,id)
		if b: return b
	return null

func tap(id: String,host: Node=null) -> bool:
	var b:=find(host if host else game.get_node("HUD"),id)
	if not verify(b!=null and not b.disabled,"Missing or inactive button "+id): return false
	click(b.get_global_rect().get_center())
	return true

func scroll_tap(id: String,host: Node) -> bool:
	await process_frame
	await process_frame
	var button:=find(host,id)
	if not verify(button!=null,"List is missing "+id): return false
	var scroll:=button.get_parent()
	while scroll and not scroll is ScrollContainer: scroll=scroll.get_parent()
	if scroll:
		scroll.ensure_control_visible(button)
		await process_frame
	return tap(id,host)

func compare_roles() -> bool:
	var old:=sim.realm
	if not tap("Новый поход",menu): return false
	if not verify(menu.mode==menu.REALMS,"First choose a state"): return false
	if not "--fast" in args: await shot("courts")
	for id: int in P.STATES:
		if not tap("Pin%d"%id,menu) or not verify(menu.choice.nation==id,"Choose state from survey"): return false
		if not tap("ConfirmRealm",menu): return false
		for role: int in P.offices(id):
			if not tap("Seat%d"%role,menu) or not verify(menu.choice.role==role,"Choose subject"): return false
			if role==27 and not "--fast" in args: await shot("clan")
			if role==15 and not "--fast" in args: await shot("city")
		key(KEY_ESCAPE)
		if not verify(menu.mode==menu.REALMS and sim.realm==old and not sim.politics.active,"Comparison is reversible"): return false
	if not tap("Seat101",menu) or not tap("ConfirmRealm",menu) or not tap("Pin27",menu): return false
	if not tap("ConfirmOffice",menu): return false
	if not verify(not menu.visible and sim.politics.state==101 and sim.politics.office==27,"Commit chosen role"): return false
	await shot("local")
	if not verify(game.guide.step==game.guide.CAMP and game.guide.box.is_visible_in_tree(),"First visit to a local office has an introduction"): return false
	game.guide.stop()
	return true

func map_and_office() -> bool:
	var flag: RefCounted=game.banner
	if not verify(not game.resources.cells[3].visible and game.resources.cells[0].tooltip_text.contains("Шынар"),"Local resources"): return false
	if not tap("Standard") or not verify(flag.active,"Open banner"): return false
	await shot("state")
	if not tap("Перекочёвка",flag.sheet): return false
	await shot("journey")
	key(KEY_ESCAPE)
	key(KEY_F4)
	if not verify(flag.active and not game.court_window.visible,"Only local powers"): return false
	key(KEY_ESCAPE)
	click(game.month_button.get_global_rect().get_center())
	click(game.region_label.get_global_rect().get_center())
	if not verify(not sim.season and not game.turn_show.visible,"Date is inert"): return false
	key(KEY_Q)
	var force:=sim.selected
	if not verify(force>0 and sim.own(),"Player controls a local force"): return false
	var goal: Vector2=game.view.goal
	var plan: Dictionary=sim.forces[force].plan.duplicate(true)
	for i in [1,2,3,4,0]:
		if not tap("MapMenu") or not verify(game.map_tools.opened,"Open tools"): return false
		if not tap("Layer%d"%i) or not verify(game.theme_layer==i,"Switch layer %d"%i): return false
		if i==1:
			await shot("tools")
			click(game.get_viewport().get_visible_rect().size*.66,MOUSE_BUTTON_RIGHT)
		elif i==2: click(game.get_viewport().get_visible_rect().size*.5)
		else: key(KEY_ESCAPE)
		if not verify(not game.map_tools.opened and sim.selected==force and sim.forces[force].plan==plan and game.view.goal==goal and not game.orders.aiming,"Do not change selection, route or camera"): return false
		if i==1:
			if not tap("MapLegend") or not verify(game.map_tools.roster,"Army list"): return false
			await shot("armies")
			key(KEY_ESCAPE)
		elif i==2:
			if not verify(game.map_tools.marks.size()>=1,"Always show the Shu route, including when no regional markets have signed"): return false
			await shot("trade")
		elif i==3: await shot("pastures")
		elif i==4:
			await shot("relations")
			key(KEY_F5)
			if not verify(menu.saves.find(0).get("state",{}).get("view",{}).get("theme",-1)==4,"Quick save stores theme"): return false
	if not tap("MapMenu") or not tap("Zoom3") or not tap("Relief2") or not tap("Подписи"): return false
	key(KEY_ESCAPE)
	if not verify(game.view.zoom_goal>=305. and game.layer==2 and not game.map_text.show_names and sim.selected==force,"Independent settings"): return false
	key(KEY_L)
	key(KEY_ESCAPE)
	key(KEY_T)
	if not verify(game.orders.end_turn.has_focus() and sim.season==0 and not game.turn_show.visible,"Season shortcut only focuses"): return false
	key(KEY_ENTER)
	for i in 60:
		if game.turn_show.visible: key(KEY_SPACE)
		if sim.season>0: break
		await process_frame
	if not verify(sim.season==1,"Explicit Enter completes one season"): return false
	key(KEY_ENTER)
	if not verify(sim.season==1,"No delayed repeat"): return false
	if not await correspondence(): return false
	if not tap("Завершить сезон"): return false
	for i in 60:
		if game.turn_show.visible: key(KEY_SPACE)
		if sim.season>1: break
		await process_frame
	return verify(sim.season==2,"Season button advances once")

func correspondence() -> bool:
	var p:=sim.politics
	var score:=p.attitude(p.state,p.office)
	if not verify(p.inbox.size()>0,"First summons from the khan"): return false
	key(KEY_F2)
	var meeting: Control=game.diplomacy.gathering
	if not tap("EmbassyTab2",meeting): return false
	await shot("mail")
	if not await scroll_tap("Letter101",meeting): return false
	var table: RefCounted=meeting.session
	if not verify(table.quote.firm and table.d.rows[0].kind=="levy","Existing offer from our ruler"): return false
	if not verify(table.reply(false).contains("охране") and table.reply(true).contains("Собираю войско"),"The ruler calls for aid and the clan must keep a guard"): return false
	await shot("letter")
	if not await scroll_tap("DraftRow1",meeting) or not tap("PlusOne",meeting) or not tap("AddTerm",meeting): return false
	if not verify(not table.quote.firm and table.d.rows[1].amount==9,"An edit revokes an earlier guarantee"): return false
	if not verify(table.reply(true).contains("письма"),"The sender recognizes our counteroffer"): return false
	await shot("reply")
	if not tap("RestoreLetter",meeting) or not verify(table.quote.firm and table.d.rows[1].amount==8 and p.inbox.size()>0,"Read the original without closing negotiations or accepting"): return false
	if not tap("DeclineLetter",meeting) or not verify(p.attitude(p.state,p.office)==score,"Decline needs confirmation"): return false
	if not tap("ConfirmDecline",meeting) or not verify(p.attitude(p.state,p.office)==score-5 and table.result.status=="declined","Refusal has a price"): return false
	if not verify(table.reply(false).contains("дома") and table.reply(true).contains("искать помощь"),"Reaction belongs to the correct party"): return false
	if not tap("ReadRecord",meeting): return false
	await shot("history")
	key(KEY_F2)
	return true

func guidance(role: int) -> bool:
	var guide: RefCounted=game.guide
	var before:=sim.realm.gold
	key(KEY_F1)
	if not tap("Chapter10",game.help): return false
	await shot("handbook-"+str(role))
	if not tap("Первые шаги",game.help): return false
	for step: int in [guide.CAMP,guide.SURVEY,guide.FOLD]:
		await process_frame
		await process_frame
		if not verify(guide.step==step and guide.box.is_visible_in_tree(),"Guide step %d for %d"%[step,role]): return false
		if step==guide.FOLD: await shot("lesson-"+str(role))
		if not tap("Go",guide.box): return false
		await process_frame
		await process_frame
		if step==guide.SURVEY:
			if not verify(game.map_text.selected==guide.home_id(),"Guide selects the right home"): return false
		else:
			if not verify(not guide.box.visible and (game.banner.active or game.budget_window.visible or game.court_window.visible or game.diplomacy.visible),"Guide yielded to role panel"): return false
			key(KEY_ESCAPE)
	await process_frame
	if not verify(guide.step==guide.ACCOUNTS and sim.season==0 and sim.realm.gold==before,"No cost and no forced travel during introduction"): return false
	guide.stop()
	game.select(-1)
	return true

func goals() -> bool:
	for role: int in [101,102,15,29]:
		menu.begin(101 if role==101 else (100 if role==29 else 102),role)
		game.guide.stop()
		if not await guidance(role): return false
		key(KEY_J)
		var card: Panel=game.orders.journal
		if not verify(game.orders.open_book and game.orders.chronicle.page==2 and sim.ambitions.chosen==M.Ambitions.ROLE,"Role-specific objective"): return false
		await shot("goal-"+str(role))
		if not tap("Не отслеживать",card) or not verify(sim.ambitions.chosen==0,"Hide personal goal"): return false
		if not tap("Выбрать цель",card) or not verify(sim.ambitions.chosen==M.Ambitions.ROLE,"Track this goal again"): return false
		key(KEY_ESCAPE)
		if role==15:
			key(KEY_F5)
			key(KEY_F9)
			await process_frame
			if menu.visible: key(KEY_ESCAPE)
			menu.open(menu.READ)
			await shot("saves")
			key(KEY_ESCAPE)
			if menu.visible: key(KEY_ESCAPE)
		if role in [29,15,102] and not await finish_goal(role,card): return false
	return await resign_city()

func resign_city() -> bool:
	menu.begin(100,12)
	game.guide.stop()
	sim.campaign(2018,100,12)
	var land:=sim.realm.lands
	M.Covenants.change_war(sim,102,100,true)
	land.seats[15].motive=sim.Patrols.CONQUEROR
	var patrol: Dictionary=sim.forces[sim.spawn(land.gate(12),400,0,true)]
	patrol.source=15
	M.Occupation.capture(sim,12,patrol)
	for i in 3:
		sim.end_season()
		if sim.encounter:
			sim.resolve(0)
			sim.close_report()
	if not verify(sim.politics.inheritance(sim,false) and sim.realm.defeated,"Resign the governorship after the siege"): return false
	game.columns.refresh()
	game.orders.updated()
	game.orders.conclusion()
	var card: Panel=game.orders.journal
	var name:=card.get_node_or_null("ResultHolder") as Label
	if not verify(name and "Баймырза" in name.text and "Тараз" in name.text,"City loss belongs to the outgoing governor"): return false
	await shot("resignation")
	if not tap("К карте",card): return false
	var reason:=game.detail.get_node_or_null("LossReason") as Label
	return verify(reason and reason.is_visible_in_tree() and "полномочия" in reason.text,"Map explains the loss of office")

func finish_goal(role: int,card: Panel) -> bool:
	if role==102:
		sim.campaign(1223,102)
		for site: int in [6,12]:
			var q:=N.review(sim,N.draft(sim,site,"trade"))
			if not verify(not q.error and N.send(sim,q).status=="signed","Trading agreement for Sygnak"): return false
	elif role==15:
		sim.campaign(145763,102,role)
		if not verify(sim.realm.lands.act(sim,role,"build"),"Invest before reporting city victory"): return false
	for season in (13 if role==102 else 4):
		if role==29 and season in [0,2]:
			var route:=sim.politics.journey(sim,-2 if season==0 else -1,true)
			if not verify(not route.has("error"),"Journey before winter"): return false
		if sim.court.pending and not verify(sim.court.elect(sim,sim.court.ranking(sim)[0].id),"Elect the next khan"): return false
		sim.end_season()
	if not verify(sim.politics.won==sim.season and sim.ambitions.pending,"Earn the selected goal"): return false
	var holder:=sim.politics.leader(sim,role)
	game.columns.refresh()
	game.orders.updated()
	game.orders.conclusion()
	var label:=card.get_node_or_null("ResultHolder") as Label
	if not verify(game.orders.chronicle.page==3 and label and holder in label.text and ("Хан " if role==102 else P.title(role)) in label.text,"Original office holder in chronicle"): return false
	await shot({29:"winter-won",15:"city-won",102:"markets-won"}[role])
	if not tap("Продолжить",card) or not verify(not game.orders.open_book and not sim.ambitions.pending,"Continue after victory"): return false
	# Reopening this page under a successor must not transfer credit.
	if sim.politics.local:
		sim.politics.rulers[role]="Мирас"
		game.orders.chronicle.result(M.Ambitions.ROLE)
		label=card.get_node_or_null("ResultHolder") as Label
		if not verify(label and holder in label.text and not "Мирас" in label.text,"Successor cannot replace the historical holder"): return false
		key(KEY_ESCAPE)
	return true

func roadside() -> bool:
	menu.begin(102,102)
	game.guide.stop()
	game.view.goal=sim.realm.camp
	game.view.preset(1,true)
	var tools: RefCounted=game.map_tools
	tools.choose(tools.TRADE)
	await process_frame
	await RenderingServer.frame_post_draw
	if not verify(not sim.at_road() and tools.hit.has(M.Homes.CAMP),"Sygnak market badge outside reach"): return false
	await shot("camp-trade")
	click(tools.hit[M.Homes.CAMP].get_center())
	if not verify(game.budget_window.visible and game.budget_window.fair,"Camp badge opens the supply ledger"): return false
	key(KEY_ESCAPE)
	if not verify(sim.pack(),"Move the ruler's camp"): return false
	game.orders.choose(0,true)
	game.view.preset(0,true)
	await process_frame
	await RenderingServer.frame_post_draw
	# Project a legal nearby site and use the same right-button gesture
	# as a player. The cursor must not snap to an existing map label.
	var start:=sim.realm.camp
	var cursor:=Vector2.INF
	for i in range(3,11):
		for j in range(12):
			var target: Vector2=start+Vector2.DOWN.rotated(j*TAU/12.)*i
			if not sim.road_near(target): continue
			var at: Vector2=game.orders.project(target)
			if not game.orders.over_map(at): continue
			var aim: Dictionary=game.orders.intent(at)
			if not aim.has("p") or aim.target>=0 or aim.back or aim.join>=0: continue
			if sim.preview(aim.p).get("road_near",false):
				cursor=at
				break
		if cursor!=Vector2.INF: break
	if not verify(cursor!=Vector2.INF,"A legal site can be targeted with the pointer"): return false
	var press:=InputEventMouseButton.new()
	press.position=cursor
	press.button_index=MOUSE_BUTTON_RIGHT
	press.pressed=true
	root.push_input(press,true)
	if not verify(game.orders.aiming and game.orders.prompt.text.contains("у тракта") and sim.realm.camp==start,"Preview before committing the move"): return false
	await shot("camp-preview")
	press.pressed=false
	root.push_input(press,true)
	if not verify(not game.orders.aiming and sim.realm.camp!=start and sim.pitch() and sim.at_road(),"Market in range after releasing RMB and making camp"): return false
	game.columns.refresh()
	game.orders.updated()
	tools.refresh()
	if not verify(tools.marks.any(func(b: Array) -> bool: return b[1]==M.Homes.CAMP and b[2]=="Ярмарка рядом"),"Updated market access after travel"): return false
	tools.choose(tools.NORMAL)
	return true

func vocabulary() -> bool:
	menu.begin(100,100)
	game.guide.stop()
	var words: Control=game.glossary
	var found: Array=words.library.matches("Бий просит созвать ополчение обоих родов. Бию из города помогает ханский совет. Добровольные союзы. Жузы.",{})
	if not verify(found.map(func(part: Array):return part[0])==["biy","militia","clan","council","voluntary","zhuz"],"First mention and inflection "+str(found)): return false
	sim.petitions.issue(sim,"blades",29)
	var before:=sim.petitions.current.duplicate()
	key(KEY_F8)
	await process_frame
	await process_frame
	var card: Panel=game.orders.journal
	var biy:=find(card,"Word_biy")
	var clan:=find(card,"Word_clan")
	if not verify(biy and clan and biy.size.x>10 and clan.global_position.x>biy.global_position.x,"Words in the petition"): return false
	var ev:=InputEventMouseMotion.new()
	ev.position=biy.get_global_rect().get_center()
	root.push_input(ev,true)
	if not verify(words.word=="biy" and not words.pinned,"Biy on hover "+str([ev.position,words.word])): return false
	await shot("term")
	click(ev.position)
	if not verify(words.pinned and sim.petitions.current==before,"Pin does not choose a reply"): return false
	await shot("pinned")
	key(KEY_F1)
	if not verify(words.reading,"Inspect a term in the handbook"): return false
	await shot("definition")
	if not await scroll_tap("Entry_voluntary",words.article): return false
	if "--all-words" in args:
		for name: String in words.BOOK:
			if not await scroll_tap("Entry_"+name,words.article): return false
			await shot("term-"+name)
	if not tap("BackToChoice",words): return false
	if not verify(not words.reading and words.pinned and game.orders.open_book and sim.petitions.current==before,"Back to the original decision"): return false
	key(KEY_ESCAPE)
	clan.grab_focus()
	if not verify(words.word=="clan","Keyboard focus opens the next definition"): return false
	key(KEY_ENTER)
	if not verify(words.pinned,"Pin with Enter"): return false
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	if not verify(not game.orders.open_book and sim.petitions.current==before,"Exit without committing an event"): return false
	key(KEY_F1)
	if not tap("Словарь",game.help): return false
	key(KEY_F1)
	if not verify(game.help.visible and not words.reading,"Back to F1 controls"): return false
	key(KEY_ESCAPE)
	return true

func supplies() -> bool:
	menu.begin(100,100)
	game.guide.stop()
	game.foreign_affairs(6)
	var audience: Control=game.diplomacy.gathering
	if not tap("Talk",audience) or not tap("Add1",audience) or not tap("Group1",audience): return false
	if not await scroll_tap("Term_grain",audience): return false
	var label: Label=audience.find_child("AvailableGoods",true,false)
	if not verify(label!=null and label.text.contains("В наличии   2"),"Grain in the other storehouse"): return false
	if not tap("PlusTen",audience): return false
	if not verify(label.text.contains("11") and label.get_theme_color("font_color")==game.RED and find(audience,"AddTerm").disabled,"Insufficient grain is visible and cannot be promised"): return false
	await shot("offer-grain")
	if not tap("MinusTen",audience) or not tap("AddTerm",audience): return false
	if not verify(sim.politics.goods[100].grain==2 and sim.politics.goods[6].grain==2,"Editing doesn't move any stock"): return false
	game.diplomacy.close()
	sim.realm.livestock[9]=0
	sim.realm.provision=sim.Economy.Provisions.OFF
	sim.measure()
	game.orders.updated()
	game.sync()
	if not verify(game.resources.cells[2].tooltip_text.contains("−2 мешк."),"Stock tooltip previews grain use"): return false
	key(KEY_F3)
	var box: Control=game.budget_window
	if not verify(box.panel.find_child("GrainUsed",true,false)!=null and box.report.grain_used==2,"Visible stock consumption"): return false
	await shot("winter-grain")
	key(KEY_ESCAPE)
	return true

func diplomacy() -> bool:
	menu.begin(100,100)
	game.guide.stop()
	key(KEY_Q)
	var selected:=sim.selected
	game.map_tools.choose(3)
	await process_frame
	var camera: Vector2=game.view.goal
	key(KEY_F2)
	var meeting: Control=game.diplomacy.gathering
	if not verify(game.diplomacy.visible and is_instance_valid(meeting) and meeting.actor==sim.politics.state and meeting.towards,"F2 focuses our court"): return false
	await shot("f2")
	click(meeting.search.get_global_rect().get_center())
	for c: String in "беКзАт":
		var ev:=InputEventKey.new()
		ev.unicode=c.unicode_at(0)
		ev.pressed=true
		root.push_input(ev,true)
	await process_frame
	if not verify(meeting.address.get_child_count()==1 and find(meeting,"Address6")!=null,"Search by mixed-case leader name "+str([meeting.query,meeting.search.text,meeting.address.get_child_count()])): return false
	key(KEY_ENTER)
	if not verify(meeting.actor==6,"Enter opens the search result"): return false
	if not tap("К моей державе",meeting) or not tap("EmbassyTab1",meeting) or not tap("Need1",meeting): return false
	await shot("partners")
	if not await scroll_tap("Candidate6",meeting): return false
	var first: RefCounted=meeting.session
	var reserve:=sim.realm.gold
	if not tap("Counter",meeting) or not verify(first.stage==first.COMPARE,"Ask about acceptable price"): return false
	await shot("counter")
	if not tap("AdoptCounter",meeting) or not verify(first.quote.firm and first.stage==first.DESK and sim.realm.gold==reserve,"Counteroffer needs its own confirmation"): return false
	if not tap("Review",meeting) or not tap("CancelReview",meeting): return false
	if not verify(sim.realm.gold==reserve,"Discard revised offer"): return false
	if not tap("Pin6",meeting) or not verify(meeting.actor==6 and not meeting.towards,"Select Akqala"): return false
	if not verify(meeting.chart.pins[12].tooltip_text.contains("Аккала → Тараз"),"Third party relationship"): return false
	if not tap("Towards",meeting) or not verify(meeting.chart.pins[12].tooltip_text.contains("Тараз → Аккала"),"Reverse influence"): return false
	await shot("akh")
	if not tap("Reasons",meeting): return false
	await shot("causes")
	key(KEY_ESCAPE)
	if not verify(not meeting.explained,"Close reasons"): return false
	var cash:=sim.realm.gold
	var rep: int=sim.politics.attitude(6,100)
	if not tap("Talk",meeting): return false
	var table: RefCounted=meeting.session
	if not verify(meeting.page==meeting.TALK and table.d.a==100 and table.d.b==6,"The issuing office never changes"): return false
	await shot("audience")
	if not tap("SkipSpeech",meeting) or not verify(table.quiet and not table.d.rows,"Skip is not acceptance"): return false
	if not tap("Add0",meeting) or not tap("Group1",meeting) or not await scroll_tap("Term_gold",meeting): return false
	if not tap("AddTerm",meeting) or not verify(table.d.rows[0].amount==8,"Eight gold "+str(table.d.rows)): return false
	if not tap("Add1",meeting) or not tap("Group3",meeting) or not await scroll_tap("Term_migration",meeting): return false
	if not tap("AddTerm",meeting): return false
	if not tap("Add1",meeting) or not tap("Group3",meeting) or not await scroll_tap("Term_pasture",meeting): return false
	await shot("winter-term")
	if not tap("AddTerm",meeting): return false
	var chance: int=table.quote.chance
	if not tap("Add0",meeting) or not tap("Group4",meeting) or not await scroll_tap("Term_protect",meeting): return false
	var first_squad: int=table.edited.squad
	if not tap("Next_squad",meeting) or not verify(table.edited.squad!=first_squad and sim.number(sim.forces[1])==200,"Choosing the guard is a preview"): return false
	await shot("guard")
	if not tap("AddTerm",meeting): return false
	if not verify(table.quote.chance>chance and table.d.rows.size()==4,"Bridge guard improves the offer"): return false
	if not tap("SkipSpeech",meeting): return false
	await shot("winter-draft")
	if not tap("Counter",meeting) or not tap("AdoptCounter",meeting) or not verify(table.d.rows[0].amount==8 and table.d.rows[3].term==2 and table.quote.firm,"Another season instead of another payment"): return false
	await shot("winter-answer")
	if not tap("InspectMap",meeting) or not tap("Pin12",meeting): return false
	if not verify(meeting.chart.has_node("Mark_protect") and meeting.chart.has_node("Mark_pasture"),"Winter ground and military post on the same map"): return false
	await shot("winter-map")
	if not verify(not find(meeting,"EmbassyTab2") and not find(meeting,"EmbassyTab1"),"Draft protected while reading the map"): return false
	if not tap("К переговорам",meeting): return false
	if not verify(table.d.rows.size()==4 and table.d.b==6,"Round trip preserves draft"): return false
	if not tap("Review",meeting): return false
	await shot("review")
	var note:=find(meeting,"Word_winter")
	if not verify(note!=null,"Annotated term on the confirmation screen"): return false
	note.grab_focus()
	key(KEY_F1)
	if not verify(game.glossary.reading,"Review definition before sending the offer"): return false
	key(KEY_ESCAPE)
	if not verify(table.stage==table.CONFIRM and table.d.rows.size()==4 and not game.glossary.reading,"Preserve proposal on return"): return false
	if not tap("CancelReview",meeting): return false
	if not verify(sim.realm.gold==cash and sim.politics.attitude(6,100)==rep and not sim.forces[1].has("duty"),"Cancel leaves the world unchanged"): return false
	key(KEY_F2)
	if not verify(not game.diplomacy.visible and game.theme_layer==3 and sim.selected==selected and camera==game.view.goal,"Restore camera, selection and layer"): return false
	key(KEY_F6)
	meeting=game.diplomacy.gathering
	if not verify(meeting.mine and meeting.page==meeting.MAP,"F6 shares the diplomacy desk"): return false
	key(KEY_F2)
	game.foreign_affairs(6)
	meeting=game.diplomacy.gathering
	if not tap("Talk",meeting) or not tap("Add2",meeting) or not tap("Group1",meeting) or not await scroll_tap("Term_trade",meeting) or not tap("AddTerm",meeting): return false
	if not verify(not sim.accords.trade,"No premature agreement"): return false
	if not tap("Review",meeting) or not tap("Sign",meeting): return false
	var finished: RefCounted=meeting.session
	if not verify(sim.accords.trade and finished.result.status=="signed","Accept Akkala trade"): return false
	await shot("signed")
	if not tap("ViewDeal",meeting) or not verify(meeting.pin==100 and meeting.actor==6,"New contract appears on map"): return false
	await shot("contract")
	if not tap("Filter2",meeting) or not verify(find(meeting,"Address100")!=null,"Trade filter includes the new partner"): return false
	if not tap("Filter4",meeting) or not verify(find(meeting,"Address100")==null,"A trade treaty is not tribute"): return false
	key(KEY_F2)
	return verify(sim.accords.trade and game.theme_layer==3,"Contract persists after closing")

func peace_after_war() -> bool:
	# The same decisions and seed as shupeace-477 in endurance.gd, here
	# through the actual negotiation controls rather than draft helpers.
	menu.begin(100)
	game.guide.stop()
	sim.campaign(477,100)
	M.Economy.Provisions.cycle(sim)
	game.foreign_affairs(6)
	var hall: Control=game.diplomacy.gathering
	if not tap("Talk",hall) or not tap("Unilateral",hall) or not tap("Group7",hall): return false
	if not await scroll_tap("Term_war",hall) or not tap("AddTerm",hall) or not tap("Review",hall): return false
	if not verify(not sim.war and hall.session.ticket.single,"Review war without committing"): return false
	await shot("war-review")
	if not tap("Sign",hall) or not verify(sim.war,"War began only after confirmation"): return false
	key(KEY_F2)
	for season in 12:
		sim.end_season(false)
		for guard in 128:
			if sim.encounter:
				if sim.encounter.duel:
					var pick:=sim.encounter.duel.first_ready(sim.season)
					if pick>=0: sim.challenge(pick)
				if not verify(sim.resolve((sim.season+477)%3),"Battle before peace talks"): return false
				sim.close_report()
			elif sim.ending:
				sim.finish_meetings()
				sim.continue_season()
			else: break
		if not verify(not sim.ending and not sim.encounter and sim.season==season+1,"Next season during war"): return false
	game.columns.refresh()
	game.orders.updated()
	if not verify(sim.war and sim.ambitions.battles==6 and sim.realm.gold==241,"Repeat the twelve-season war"): return false
	game.foreign_affairs(6)
	hall=game.diplomacy.gathering
	if not tap("Talk",hall) or not tap("Add2",hall) or not tap("Group2",hall): return false
	if not await scroll_tap("Term_peace",hall) or not tap("AddTerm",hall) or not tap("Counter",hall): return false
	await shot("peace-price")
	if not tap("AdoptCounter",hall) or not tap("Review",hall): return false
	var offer: Dictionary=hall.session.ticket
	if not verify(offer.draft.rows.back().amount==71 and offer.text.contains("71") and sim.realm.gold==241 and sim.war,"Peace terms are not binding yet"): return false
	await shot("peace-review")
	if not tap("Sign",hall) or not verify(not sim.war and sim.realm.gold==170 and hall.session.result.status=="signed","Pay the quoted price for peace"): return false
	await shot("peace-receipt")
	key(KEY_F2)
	return true

func court_session() -> bool:
	game.foreign_affairs(101)
	var meeting: Control=game.diplomacy.gathering
	if not tap("Talk",meeting) or not tap("Add0",meeting) or not tap("Group6",meeting): return false
	if not await scroll_tap("Term_marriage",meeting): return false
	for control: String in ["Next_bride","Next_groom","Next_residence"]:
		if not tap(control,meeting): return false
	await shot("wedding")
	if not tap("AddTerm",meeting) or not tap("Review",meeting): return false
	if not verify(meeting.session.ticket.text.contains("+5"),"Court support before signing"): return false
	if not tap("CancelReview",meeting): return false
	if not verify(not sim.Clauses.has(sim,100,101,["marriage"]),"Cancelled marriage does not create kinship"): return false
	var d:=N.draft(sim,101,"gold",false)
	d.rows[0].amount=100
	meeting.start(d)
	var before:=sim.realm.gold
	if not verify(meeting.session.quote.chance==0,"Unreasonable demand") or not tap("Review",meeting) or not tap("Sign",meeting): return false
	if not verify(meeting.session.result.status=="refused" and sim.realm.gold==before and not sim.politics.wars,"Refusal without threat"): return false
	await shot("refused")
	if not tap("SkipSpeech",meeting): return false
	if not verify(meeting.session.stage==meeting.session.RECEIPT and meeting.session.quiet,"End dialogue cannot dismiss receipt"): return false
	if not tap("Revise",meeting) or not verify(meeting.session.stage==meeting.session.DESK and meeting.session.d.rows[0].amount==100 and not meeting.session.submitted,"Revise without retyping refused terms"): return false
	key(KEY_F2)
	return true

# The participant slot must be reachable without modifying a treasury, a
# relation or the outcome roll. Ask for a counterprice when one is needed.
func study_relations() -> bool:
	const Archive=preload("res://valley/archives.gd")
	const S=preload("res://valley/diplomatic_status.gd")
	sim.campaign(1465,100,100)
	for detail: Array in [[6,"trade"],[6,"pass"],[101,"defence"],[102,"war"]]:
		var draft:=N.draft(sim,detail[0],detail[1],detail[1]!="pass")
		var ticket:=N.review(sim,draft)
		if not verify(not ticket.error,"Cannot offer %s · %s"%[detail[1],ticket.error]): return false
		if not ticket.single and ticket.chance<100:
			var counter:=N.counter(sim,draft)
			if not verify(not counter.is_empty(),"Could not meet counterprice for "+detail[1]): return false
			ticket=N.review(sim,counter)
		var response:=N.send(sim,ticket)
		if not verify(response.status in ["signed","action"],"Offer "+str(response)): return false
		print("Study · ",detail," · ",response.status," · ",sim.realm.gold)
	var generated: String=menu.saves.path(1)
	if not verify(menu.saves.store(1,sim),"Record ordinary study position"): return false
	var source:=OS.get_environment("GREAT_STEPPE_STUDY_SEED")
	var entry:=Archive.read_one(source)
	if not verify(entry.has("state") and entry.state==Archive.read_one(generated).state,"Replayed relations differ from participant save"): return false
	var folder:=directory.path_join("relations")
	var path:=folder.path_join("campaign-1.json")
	if not verify(DirAccess.make_dir_recursive_absolute(folder)==OK and DirAccess.copy_absolute(source,path)==OK,"Copy the study slot"): return false
	var sample:={"season":entry.state.core.season,"sha256":FileAccess.get_sha256(path).to_upper(),
		"campaign":Archive.Codec.new().write(entry.state).sha256_text().to_upper()}
	if not verify(Archive.write_file(directory.path_join("samples.json"),JSON.stringify({"relations":sample})),"Save sample identifiers"): return false
	menu.saves.folder=folder
	menu.load_from(1)
	await process_frame
	if not verify(not menu.visible and game.banner.line.text.contains("Керей"),"Study resume"): return false
	var who:=[102,101,6,6]
	var ties:=S.parties(sim,100)
	for i in who.size():
		var b:=find(game.hud,"Ties"+str(i))
		if not verify(b and ties[i]==[who[i]] and b.tooltip_text.contains(P.title(who[i])) and b.tooltip_text.contains(S.CATEGORIES[i]),"Wrong banner "+str(ties)): return false
	if not verify(S.direction(sim,100,6,3)=="←" and S.direction(sim,6,100,3)=="→","Who granted passage"): return false
	await shot("study-banner")
	key(KEY_F2)
	var table: Control=game.diplomacy.gathering
	if not verify(table.actor==100 and table.towards,"Our relationships"): return false
	await shot("study-all")
	key(KEY_F2)
	for i in who.size():
		if not tap("Ties"+str(i)): return false
		table=game.diplomacy.gathering
		if not verify(game.diplomacy.visible and table.actor==who[i],"Wrong participant opened from banner"): return false
		if i==3:
			await shot("study-access")
			if not tap("Reasons",table): return false
			await shot("study-reasons")
			key(KEY_ESCAPE)
		key(KEY_F2)
		await process_frame
	if not verify(FileAccess.get_sha256(path).to_upper()==sample.sha256 and Archive.State.capture(sim)==entry.state,"Inspection changed the study"): return false
	# One freely conceded gold piece does not imply a whole free treasury.
	# The next bargain can still be edited from either side of the table.
	var ask:=N.draft(sim,6,"gold",false)
	ask.rows[0].amount=1
	if not verify(N.send(sim,N.review(sim,ask)).status=="signed","One voluntary gift"): return false
	ask=N.draft(sim,6,"gold",false)
	ask.rows[0].amount=3
	game.foreign_affairs(6)
	table=game.diplomacy.gathering
	table.start(ask)
	if not verify(table.session.quote.chance==0 and table.session.response.text.contains("3 зол."),"Explain unequal second request"): return false
	await shot("study-shortfall")
	if not tap("Add0",table) or not tap("Group1",table) or not await scroll_tap("Term_grain",table) or not tap("AddTerm",table): return false
	if not verify(table.session.quote.chance>0 and not table.session.quote.has("shortfall") and table.session.response.text.contains("Обмен возможен"),"A genuine swap can proceed"): return false
	await shot("study-swap")
	if not tap("Review",table) or not tap("CancelReview",table): return false
	if not verify(sim.realm.gold==entry.state.centres.gold+1 and FileAccess.get_sha256(path).to_upper()==sample.sha256,"No payment after cancelling swap"): return false
	return true

func obligations() -> bool:
	menu.begin(100,100)
	game.guide.stop()
	key(KEY_V)
	await process_frame
	if not tap("Lease2"): return false
	var grazing: Control=game.diplomacy.gathering
	if not verify(grazing.visible and grazing.session.d.rows[0].site==2 and grazing.session.d.rows[1].kind=="migration","direct grazing offer from V"): return false
	var original: Array=grazing.session.d.rows.duplicate(true)
	if not await scroll_tap("DraftRow2",grazing) or not tap("Next_on_arrival",grazing): return false
	await shot("arrival")
	if not tap("AddTerm",grazing) or not tap("Review",grazing): return false
	if not verify(grazing.session.ticket.text.contains("При размещении"),"deferred payment on review"): return false
	if not tap("CancelReview",grazing): return false
	key(KEY_F2)
	game.select(5)
	await process_frame
	if not tap("Право выпаса",game.detail): return false
	grazing=game.diplomacy.gathering
	if not verify(grazing.visible and grazing.session.d.rows==original,"selected 3D pasture opens same draft as V"): return false
	key(KEY_F2)
	game.foreign_affairs(101)
	var meeting: Control=game.diplomacy.gathering
	if not tap("Talk",meeting) or not tap("Add0",meeting) or not tap("Group4",meeting): return false
	if not await scroll_tap("Term_campaign",meeting) or not tap("ServiceDetails",meeting): return false
	for control: String in ["Next_muster","Next_supplier","Next_spoils","Next_reward"]:
		if not tap(control,meeting): return false
	await shot("payroll")
	if not tap("ServiceDetails",meeting) or not tap("AddTerm",meeting) or not tap("Review",meeting): return false
	var terms: String=meeting.session.ticket.text
	if not verify(terms.contains("75 %") and terms.contains("Жалованье · Могулистан") and terms.contains("платит 2"),"Agreed campaign terms"): return false
	await shot("payroll-review")
	if not tap("CancelReview",meeting): return false
	key(KEY_F2)
	N.C.apply(sim,T.make(sim,"defence",100,101),1)
	N.C.change_war(sim,102,101,true)
	N.incoming(sim)
	game.foreign_affairs(101)
	meeting=game.diplomacy.gathering
	if not verify(find(meeting,"Defender100")!=null,"Who will respond"): return false
	await shot("defenders")
	if not tap("EmbassyTab2",meeting) or not await scroll_tap("Letter101",meeting): return false
	if not verify(meeting.session.d.rows[0].kind=="call","Incoming obligation "+str(meeting.session.d.rows)): return false
	if not tap("DeclineLetter",meeting): return false
	await shot("decline-aid")
	if not tap("Назад",meeting) or not tap("Review",meeting): return false
	await shot("pledge")
	if not tap("Sign",meeting) or not verify(sim.politics.war(100,102),"Ally intervenes"): return false
	if not tap("ViewDeal",meeting) or not verify(find(meeting,"Defender100")!=null,"Live allied detachment"): return false
	await shot("relief")
	key(KEY_F2)
	menu.begin(100,100)
	game.guide.stop()
	N.C.change_war(sim,102,100,true)
	game.foreign_affairs(101)
	meeting=game.diplomacy.gathering
	if not tap("Talk",meeting) or not tap("Add0",meeting) or not tap("Group1",meeting): return false
	if not await scroll_tap("Term_gold",meeting) or not tap("AddTerm",meeting): return false
	if not tap("Add1",meeting) or not tap("Group4",meeting) or not await scroll_tap("Term_mercenary",meeting): return false
	if not tap("Prev_term",meeting) or not tap("AddTerm",meeting): return false
	if meeting.session.quote.chance<100:
		if not tap("Counter",meeting) or not tap("AdoptCounter",meeting): return false
	if not tap("Review",meeting): return false
	var risk:=meeting.find_child("Consequences",true,false) as Label
	if not verify(risk!=null and risk.text.contains(P.title(101)) and risk.text.contains(P.title(102)),"The employer sees the new belligerent and the intended target"): return false
	await shot("company")
	if not tap("Sign",meeting): return false
	var hired: Dictionary=sim.forces[sim.serial]
	if not verify(hired.has("loan") and hired.share>0. and sim.politics.war(101,102),"A hired company can move on the first day"): return false
	key(KEY_F2)
	menu.begin(100,12)
	game.guide.stop()
	var p:=sim.politics
	p.mandate.merge({"choice":12,"seized":true,"patron":102},true)
	game.orders.next_season()
	if not verify(game.banner.active,"A city without a patron must choose"): return false
	await shot("submission")
	if not tap("AcceptOffice",game.banner.sheet) or not verify(not game.banner.active and p.state==102 and p.office==12 and sim.season==0,"Accept office without renewing movement"): return false
	return true

func poses() -> void:
	var faces:=preload("res://valley/dignitaries.gd")
	var hud: Control=game.hud
	for pose: String in [faces.ACCEPT,faces.REFUSE]:
		var board: Panel=game.panel(hud,0,0,hud.size.x,hud.size.y,game.DEEP)
		var w:=hud.size.x/8.
		var h:=hud.size.y/2.
		var index:=0
		for id: int in faces.FRAME:
			var figure: TextureRect=faces.figure(game,board,id,(index%8)*w+3,floori(index/8.)*h+4,w-6.,h-10.,false,pose)
			verify(figure.texture.atlas.resource_path.ends_with("-"+pose+".png") and figure.texture.atlas.get_width()==1536 and figure.texture.atlas.get_height()==1024,"In-engine portrait "+P.title(id)+" · "+pose)
			index+=1
		await shot(pose)
		board.queue_free()
		await process_frame
