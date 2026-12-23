extends RefCounted
## Optional branch of the existing battle window. Only the accept button
## requests a roll. Time and input control presentation alone.
const Duel=preload("res://valley/duel.gd")
const Stage=preload("res://valley/duel_stage.gd")
const Faces=preload("res://valley/portraits.gd")
const REVEAL:=Stage.HIT+.43
enum { CLOSED, PICKS, RIDING }
var mode:=CLOSED
var game: Node
var window: Control
var duel: Duel
var chosen:=0
var elapsed:=0.
var stage: Stage
var standby: Stage
var headline: Label
var subtitle: Label

func reset(host: Control,root: Node,current: Duel) -> void:
	clear_stage()
	window=host
	game=root
	duel=current
	mode=CLOSED

func clear_stage() -> void:
	if stage: stage.queue_free()
	if standby: standby.queue_free()
	stage=null
	standby=null

func new_arena() -> Stage:
	var scene:=Stage.new(game.get_window().size.y)
	# The panel is recreated when resizing or choosing a different fighter.
	# Keep the field under the campaign root until the challenge closes.
	game.add_child(scene)
	return scene

func button(host: Panel,hint: String) -> void:
	var prompt:=hint
	if duel and not duel.result:
		var why:=""
		if duel.rival.is_empty(): why="Противник уже выступал в этом сезоне"
		elif duel.first_ready(game.march.season)<0: why="Нет доступных участников"
		var title:="Ответить на вызов" if duel.incoming else "Жекпе-жек"
		var info: String=why if why else ("Вызов от воина по имени "+duel.rival.name if duel.incoming else "Выбрать воина и оценить шансы до вызова")
		game.button(host,title,280,584,326,41,open,"dip","active",info,not why.is_empty())
		game.label(host,why if why else prompt,263,626,360,27,14,game.MUTED,game.sans,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		if duel and duel.result.has("successor"): prompt="Командует   ·   "+duel.result.successor
		game.label(host,prompt,269,588,345,54,15,game.MUTED,game.sans,HORIZONTAL_ALIGNMENT_CENTER)

func open() -> void:
	if not duel or duel.result or duel.rival.is_empty(): return
	chosen=duel.first_ready(game.march.season)
	if chosen<0: return
	mode=PICKS
	window.draw_window()

func select(index: int) -> void:
	if mode!=PICKS or Duel.status(duel.candidates[index],game.march.season): return
	chosen=index
	window.draw_window()

func back() -> void:
	if mode==CLOSED: return
	var playing:=mode==RIDING
	mode=CLOSED
	clear_stage()
	if playing:
		game.soundscape.leave_duel()
		game.sounds.play("accord" if duel.result.won else "low")
	window.draw_window()

func decline() -> void:
	if mode!=PICKS: return
	if duel.incoming: game.march.decline_duel()
	back()

func confirm() -> void:
	if mode!=PICKS or not game.march.challenge(chosen): return
	if not duel.morale:
		back()
		return
	mode=RIDING
	elapsed=0.
	window.draw_window()
	game.sounds.play("rush")

func pick_list(panel: Panel) -> void:
	var side: Color=window.TEAL
	game.label(panel,"Ваш участник",25,103,400,38,21,side,game.bold)
	game.label(panel,"Соперник",470,103,400,38,21,window.OCHRE,game.bold)
	for i in duel.candidates.size():
		var person:=duel.candidates[i]
		var why:=Duel.status(person,game.march.season)
		var card: Button=game.button(panel,"",24,148+93*i,421,85,select.bind(i),"","active" if i==chosen else "flat",why,not why.is_empty())
		card.name="Fighter%d"%i
		card.set_meta("title",person.name)
		Faces.show(game,card,person,11,8,68,Color.WHITE if not why else Color("858585"))
		game.label(card,person.name,92,8,162,33,20,game.MILK,game.bold)
		var rank: String="Полководец   "+game.march.Commanders.RANK[person.level] if person.id>=0 else "Батыр"
		game.label(card,rank,231,9,173,32,15,game.GOLD,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
		var detail: String=why if why else "Мастерство   %d / 5      Победы   %d"%[person.skill,person.get("duel_wins",0)]
		game.label(card,detail,92,43,316,30,16,game.RED if why else game.TEXT)
		if chosen==i: game.stripe(card,1,12,3,61,side)
	if duel.candidates.size()==2:
		game.label(panel,"Полководца можно назначить в карточке",26,344,420,30,16,game.MUTED)
		game.label(panel,"войска до начала сражения.",26,372,420,30,16,game.MUTED)
	var enemy:=duel.rival
	var box: Panel=game.panel(panel,465,148,423,271,game.DARK,game.DIM,6)
	Faces.show(game,box,enemy,12,10,105)
	game.label(box,enemy.name,130,10,280,35,22,window.OCHRE,game.bold)
	var role: String="Батыр Аккалы" if enemy==game.march.leaders.rival_champion else game.march.encounter.theirs.title
	game.label(box,role,130,45,283,27,16,game.MILK)
	game.label(box,"Мастерство   %d / 5    Победы   %d"%[enemy.skill,enemy.get("duel_wins",0)],130,73,283,28,15,game.MUTED)
	game.ornament(box,17,122,389)
	var odds:=duel.chance(chosen)
	game.label(box,"Шанс победы",19,138,225,38,19,game.TEXT,game.strong)
	game.label(box,"%d %%"%odds,232,134,173,44,26,side,game.bold,HORIZONTAL_ALIGNMENT_RIGHT)
	game.stripe(box,19,188,385,8,window.OCHRE)
	game.stripe(box,19,188,3.85*odds,8,side)
	game.label(box,"Риск для проигравшего",19,202,384,30,15,game.MUTED,game.strong)
	game.label(box,"Ранение  %d %%      Гибель  %d %%"%[Duel.WOUND,Duel.DEATH],19,228,385,30,17,game.RED,game.strong)
	game.ornament(panel,24,440,864)
	game.label(panel,"Сила войск в этом бою      ·      победа  +15 %      /      поражение  −15 %",24,454,864,36,19,game.GOLD,game.strong)
	var first:=duel.candidates[chosen]
	var danger: String="Если полководец выбыл, его бонусы сразу пропадут. Войско поведёт старший." if first.id>=0 else "Батыр выступит за ханство. Командир сохранит своё место и боевые бонусы."
	game.label(panel,danger,24,494,864,29,16,game.TEXT)
	game.label(panel,"Раненый пропустит два сезона. Гибель необратима. Поединок можно провести только один раз.",24,524,864,29,16,game.TEXT)
	game.button(panel,"Отклонить вызов" if duel.incoming else "К тактике",24,588,220,54,decline,"","flat")
	game.button(panel,"Принять вызов" if duel.incoming else "Бросить вызов",618,588,270,54,confirm,"dip","gold")
	game.label(panel,"Esc   ·   вернуться к тактике" if duel.incoming else "Соперник вправе отказаться",252,588,358,54,16,game.MUTED,game.sans,HORIZONTAL_ALIGNMENT_CENTER)

func play(panel: Panel) -> void:
	var r:=duel.result
	if not stage:
		stage=standby if standby else new_arena()
		standby=null
		stage.process_mode=Node.PROCESS_MODE_INHERIT
		stage.build(r.won,duel.candidates[chosen].portrait,duel.rival.portrait,game.places.art,game.field.detail,
				game.frost,r.unfit,game.get_window().size.y)
	else:
		stage.fit(game.get_window().size.y)
	stage.pose(elapsed)
	var view: TextureRect=game.art(panel,stage.get_texture(),24,115,864,352)
	view.stretch_mode=TextureRect.STRETCH_SCALE
	game.stripe(panel,24,115,864,1,game.LINE)
	game.stripe(panel,24,467,864,1,game.LINE)
	headline=game.label(panel,r.name+"    /    "+duel.rival.name,24,481,864,41,25,game.MILK,game.bold,HORIZONTAL_ALIGNMENT_CENTER)
	var patrol: Dictionary=game.march.forces.get(game.march.encounter.enemy,{})
	var region:=str(game.march.World.atlas_title(patrol.get("p",Vector2.ZERO),31.))
	subtitle=game.label(panel,"Жекпе-жек   ·   "+region,24,523,864,31,17,game.MUTED,game.strong,HORIZONTAL_ALIGNMENT_CENTER)
	game.button(panel,"Пропустить",334,583,244,54,back,"next","active","Пробел или Esc")

	if elapsed>=REVEAL: show_outcome()

func show_outcome() -> void:
	headline.text=duel.result.winner+" победил"
	headline.add_theme_color_override("font_color",game.GREEN if duel.result.won else game.RED)
	subtitle.text=duel.result.consequence+"   ·   Боевой дух наших войск  %+d %%"%duel.morale

func tick(dt: float) -> void:
	if mode==PICKS:
		# No participants, audio or campaign RNG until the call is accepted.
		if not standby:
			standby=new_arena()
			standby.process_mode=Node.PROCESS_MODE_DISABLED
		elif not standby.prepared:
			standby.prepare(game.places.art,game.field.detail,game.frost)
		return
	if mode!=RIDING or not stage: return
	var old:=elapsed
	elapsed+=dt
	if elapsed>=Stage.DURATION:
		back()
		return
	stage.pose(elapsed)
	game.soundscape.gallop(stage,old,elapsed)
	var sweep:=Stage.HIT-.259
	var ground:=Stage.HIT+Stage.Rider.RELEASE+.783
	if old<sweep and sweep<=elapsed and elapsed<Stage.HIT: game.sounds.play("swing")
	if old<Stage.HIT and elapsed>=Stage.HIT: game.sounds.play("clash")
	if duel.result.unfit and old<ground and elapsed>=ground: game.sounds.play("drop")
	if old<REVEAL and elapsed>=REVEAL: show_outcome()
