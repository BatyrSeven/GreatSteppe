extends Control
## Captures input from contact until the report closes, including the approach.
const March=preload("res://valley/march.gd")
const Crests=preload("res://valley/insignia.gd")
const Art=preload("res://valley/paintings.gd")
const Battle=March.Battle
const Faces=preload("res://valley/portraits.gd")
const DuelPanel=preload("res://valley/duel_panel.gd")
var duels:=DuelPanel.new()
var details:=false
const TEAL:=Color("74d6c0")
const OCHRE:=Color("ffac7e")
const W:=912
const H:=668
var game: Node
var sim: March
var panel: Panel
var tactic:=Battle.BALANCED
var fight: Battle
var rosters: Array[ScrollContainer]=[]

func setup(root: Node,state: March) -> void:
	game=root
	sim=state
	theme=game.skin
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func begin() -> void:
	fight=sim.encounter
	if not fight: return
	tactic=Battle.BALANCED
	details=false
	duels.reset(self,game,fight.duel)
	game.view.drag=0
	game.view.velocity=Vector2.ZERO
	game.follow=false
	game.orders.cancel_aim()
	game.orders.tell("")
	game.detail.hide()
	game.hidden_ui=false
	game.get_node("HUD").show()
	game.hud.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_DISABLED
	get_viewport().gui_release_focus()
	show()
	if game.columns.active<0: present()

func _process(dt: float) -> void:
	if visible: duels.tick(dt)
	if visible and not panel and game.columns.active<0: present()

func present() -> void:
	game.sounds.play("danger")
	draw_window()

func clear_window() -> void:
	rosters.clear()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	panel=null

func draw_window() -> void:
	clear_window()
	game.panel(self,0,0,size.x,size.y,Color("051214ac"))
	var report:=not fight.result.is_empty()
	var height:=401 if report and not details else H
	if report and fight.duel and fight.duel.morale: height+=32
	panel=game.panel(self,roundf((size.x-W)*.5),roundf((size.y-height)*.5),W,height,game.DEEP,game.GOLD,8)
	var title:=fight.title
	var caption: String=sim.date()+"    /    "+("Ход соперника" if fight.incoming else "Дальний переход" if sim.ending else "Великая степь")
	if duels.mode!=DuelPanel.CLOSED:
		title="Жекпе-жек"
		caption=sim.date()+"    /    "+("Вызов соперника" if fight.duel.incoming else "Поединок перед боем")
	if report:
		title="Победа" if fight.result.won else "Поражение"
		caption=sim.date()+"    /    "+fight.title
	# The panorama corresponds to the actual defensive bonus.
	var scene: int=2 if fight.high else (1 if fight.siege or fight.stronghold else 0)
	game.art(panel,Art.FRONTS[scene],W-423,2,421,94)
	var fade:=GradientTexture1D.new()
	fade.gradient=Gradient.new()
	fade.gradient.colors=PackedColorArray([game.DEEP,Color(game.DEEP,.0)])
	game.art(panel,fade,W-424,2,223,94).stretch_mode=TextureRect.STRETCH_SCALE
	game.stripe(panel,2,95,W-4,1,game.LINE)
	game.art(panel,game.BADGE,23,16,62,62)
	game.label(panel,caption.to_upper(),102,11,470,26,14,game.GOLD,game.strong)
	game.label(panel,title,100,32,468,52,32,game.RED if report and not fight.result.won else game.MILK,game.bold)
	if report: draw_report()
	elif duels.mode==DuelPanel.PICKS: duels.pick_list(panel)
	elif duels.mode==DuelPanel.RIDING: duels.play(panel)
	else: draw_decision()

func formation(side: Dictionary,x: int,color: Color) -> void:
	var box: Panel=game.panel(panel,x,113,424,211,game.DARK,game.DIM,5)
	var officer: Dictionary=side.commander
	var bonus:=March.Commanders.bonus(officer,fight.siege or fight.rescue>=0)
	Faces.show(game,box,officer,12,7,60)
	game.label(box,side.title,82,3,235,32,20,color,game.bold)
	game.label(box,game.num(side.count),317,3,91,32,23,game.MILK,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	var signature: String=bonus if bonus else "Старший   ·   "+officer.name
	if not side.count: signature="Нет бойцов"
	game.label(box,signature,82,34,337,27,15,game.GOLD if bonus else game.MUTED,game.strong)
	for i in 2:
		game.art(box,Crests.plates[Crests.HORSE if i==0 else Crests.FOOT],12+i*162,70,29,29)
		var kind: String=["Конница","Пехота"][i]
		game.label(box,kind+"  "+game.num([side.horse,side.foot][i]),44+i*162,70,134,28,15,game.TEXT)
	var percent:=roundi(100.*side.count/maxi(1,side.full))
	game.label(box,"%d %%"%percent,341,70,65,28,15,game.MUTED,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	box.tooltip_text="Укомплектованность   ·   %d из %d"%[side.count,side.full]
	game.stripe(box,16,101,390,1,game.DIM)
	if side.rows.is_empty():
		game.label(box,"Охраны нет",17,118,385,40,17,game.RED,game.strong)
		return
	var list: VBoxContainer=game.scroll_box(box,14,108,398,94)
	rosters.append(list.get_parent())
	list.add_theme_constant_override("separation",2)
	for row: Dictionary in side.rows:
		var line:=Control.new()
		line.custom_minimum_size.y=22
		list.add_child(line)
		game.label(line,company(row),3,0,135,22,15,game.TEXT)
		game.stripe(line,141,9,124,5,game.DIM)
		game.stripe(line,141,9,124.*row.size_now/row.full,5,color)
		game.label(line,"%d / %d"%[row.size_now,row.full],268,0,104,22,15,game.MILK,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)

static func company(row: Dictionary) -> String:
	return "%d-я сотня"%row.id if row.mounted else "Пехота · %d"%row.id

static func strength(n: int) -> String:
	return String.num(n/100.,2).trim_suffix(".0").replace(".",",")

func draw_decision() -> void:
	var f:=fight.forecast(tactic)
	formation(fight.ours,24,TEAL)
	formation(fight.theirs,464,OCHRE)
	var terrain:="Равнина   ·   без бонуса к защите"
	if fight.high: terrain="Перевал   ·   защита +35 %"
	elif fight.siege or fight.stronghold: terrain="Городские стены   ·   защита +25 %"
	game.label(panel,"Сила   "+strength(f.attack),25,334,229,32,19,TEAL,game.strong)
	game.label(panel,terrain,255,334,402,32,16,game.TEXT,game.strong,HORIZONTAL_ALIGNMENT_CENTER)
	game.label(panel,"Сила   "+strength(f.defence),660,334,227,32,19,OCHRE,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	var part:=roundi(861.*f.attack/maxi(1,f.attack+f.defence))
	game.stripe(panel,25,371,part,8,TEAL)
	game.stripe(panel,26+part,371,861-part,8,OCHRE)
	game.stripe(panel,455,368,2,14,game.MILK)
	for i in 3:
		var btn: Button=game.button(panel,Battle.NAMES[i],24+292*i,400,280,71,select_tactic.bind(i),"","active" if i==tactic else "flat")
		btn.add_theme_font_size_override("font_size",18)
		for state in ["normal","hover","pressed","disabled"]:
			btn.get_theme_stylebox(state).content_margin_bottom=25
		var effects: String="Базовая сила и потери" if i==0 else "Сила %+d %%   ·   Потери %+d %%"%[Battle.POWER[i]-100,Battle.RISK[i]-100]
		game.label(btn,effects,4,34,272,28,15,game.TEXT if tactic==i else game.MUTED,game.sans,HORIZONTAL_ALIGNMENT_CENTER)
		if i==tactic: game.stripe(btn,96,67,88,3,game.GOLD)
	var outcome: String="Прогноз   ·   Победа" if f.won else "Прогноз   ·   Поражение"
	var losses: int=f.ours.dead+f.ours.captured
	game.label(panel,outcome,25,482,360,34,21,game.GREEN if f.won else game.RED,game.bold)
	game.label(panel,"Наши потери   %d    /    %d"%[losses,fight.ours.count],460,482,427,34,19,game.MILK,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	var advice: String=["При равной силе побеждает защитник.","Натиск увеличивает силу и риск потерь.","Осторожная атака бережёт бойцов, но снижает силу."][tactic]
	if tactic==Battle.BALANCED and f.attack!=f.defence:
		advice="Потери включают погибших и попавших в плен. Оба войска закончат движение."
	if fight.ward>=0:
		advice="При поражении налётчики уведут до 420 голов и заберут до 12 золота."
		if March.Occupation.aims(sim,fight.ward,sim.forces[fight.enemy]):
			advice="При поражении враг займёт город. На освобождение или мир будет два сезона."
	elif fight.rescue>=0: advice="Победа снимет оккупацию. Затем город можно усилить гарнизоном."
	elif fight.actor==0: advice="При поражении Орда попадёт в плен вместе с жителями и стадами."
	elif not f.won and fight.withdrawal.is_empty(): advice="Пути назад нет. При поражении уцелевшие попадут в плен."
	var tint: Color=game.TEXT
	if fight.duel and fight.duel.result:
		advice=fight.duel.result.text
		if fight.duel.morale: tint=game.GREEN if fight.duel.morale>0 else game.RED
	game.label(panel,advice,25,516,862,29,17,tint)
	game.ornament(panel,24,563,864)
	var cancel_text:="Отказаться от штурма" if fight.siege else "Отступить"
	var hint:="Отход завершит движение"
	if not fight.can_leave: hint="Нет безопасного пути назад"
	elif fight.siege: hint="Отказ завершит движение"
	game.button(panel,cancel_text,24,588,237,54,retreat,"","flat",hint,not fight.can_leave)
	duels.button(panel,hint)
	game.button(panel,"Вступить в бой",624,588,264,54,engage,"flag","gold","Рассчитать бой с выбранной тактикой")

const HEADINGS:=["До боя","Погибли","В плену","Отступили","В строю"]
const FIELDS:=["count","dead","captured","retreated","held"]

func figures(host: Control,y: int,row: Dictionary,heading:=false,total:=false,inset:=0) -> void:
	for i in FIELDS.size():
		var value: String=HEADINGS[i] if heading else game.num(row[FIELDS[i]])
		var ink: Color=game.MUTED if heading else (game.MILK if total else game.TEXT)
		if not heading and i==1 and row.dead: ink=game.RED
		if not heading and i in [3,4] and row[FIELDS[i]]: ink=game.GREEN
		game.label(host,value,236-inset+i*119,y,113,38,15 if heading else (19 if total else 16),ink,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)

func toggle_details() -> void:
	details=not details
	draw_window()

func draw_report() -> void:
	var r:=fight.result
	var head:=146 if details else 99
	if details:
		game.label(panel,Battle.NAMES[r.tactic]+" тактика",25,106,415,38,18,game.GOLD,game.strong)
		game.label(panel,"Сила   %s   /   %s"%[strength(r.attack),strength(r.defence)],465,106,422,38,18,game.TEXT,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	game.label(panel,"Стороны",36,head,200,38,15,game.MUTED,game.strong)
	figures(panel,head,{},true)
	for i in 2:
		var y:=head+40+48*i
		var side: Dictionary=[fight.ours,fight.theirs][i]
		var tint:=TEAL if i==0 else OCHRE
		game.panel(panel,24,y,864,44,Color("183a38") if i==0 else Color("362e29"),Color.TRANSPARENT,4)
		game.label(panel,side.title,36,y+3,220,38,18,tint,game.strong)
		figures(panel,y+3,[r.ours,r.theirs][i],false,true)
	if details: company_report()
	var bottom:=int(panel.size.y)
	if fight.duel and fight.duel.morale:
		game.label(panel,fight.duel.result.text,25,bottom-198,862,32,16,game.GOLD,game.strong)
	game.label(panel,r.effect,25,bottom-166,862,34,18,game.MILK,game.strong)
	game.art(panel,Crests.plates[Crests.AUTHORITY],22,bottom-127,31,31)
	game.label(panel,"Авторитет   "+game.signed_num(r.authority),59,bottom-127,174,32,17,game.TEXT,game.strong)
	game.art(panel,Crests.plates[Crests.GOLD],232,bottom-127,31,31)
	game.label(panel,"Трофеи   "+(game.signed_num(r.gold)+" золота" if r.gold else "нет"),268,bottom-127,210,32,17,game.TEXT,game.strong)
	game.label(panel,March.Commanders.progress(r.gain),463,bottom-127,424,32,17,game.GREEN,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	game.ornament(panel,24,bottom-88,864)
	game.button(panel,"Свернуть" if details else "Подробнее",24,bottom-69,198,50,toggle_details,"up" if details else "book","flat")
	game.label(panel,"Итоги в летописи   ·   B",243,bottom-69,358,50,16,game.MUTED)
	var caption: String="Продолжить" if sim.ending and not sim.realm.defeated else "К карте"
	game.button(panel,caption,624,bottom-69,264,50,finish,"next","gold","Закрыть итоги   ·   Esc")

func company_report() -> void:
	var r:=fight.result
	game.label(panel,"ПО ОТРЯДАМ",26,289,400,29,14,game.GOLD,game.strong)
	var list: VBoxContainer=game.scroll_box(panel,24,322,864,153)
	list.add_theme_constant_override("separation",0)
	for i in 2:
		for row: Dictionary in [r.ours,r.theirs][i].rows:
			var line:=Control.new()
			line.custom_minimum_size.y=30
			list.add_child(line)
			var tint:=TEAL if i==0 else OCHRE
			game.art(line,Crests.plates[Crests.HORSE if row.mounted else Crests.FOOT],9,1,27,27)
			game.label(line,company(row),46,0,158,30,16,tint,game.strong)
			figures(line,-4,row,false,false,24)
			game.stripe(line,10,29,820,1,game.DIM)

func select_tactic(index: int) -> void:
	if tactic==index: return
	var offsets: Array[int]=[]
	for scroll in rosters: offsets.append(scroll.scroll_vertical)
	tactic=index
	draw_window()
	for i in rosters.size(): rosters[i].set_deferred("scroll_vertical",offsets[i])

func engage() -> void:
	if duels.mode!=DuelPanel.CLOSED: return
	if not sim.resolve(tactic): return
	game.columns.refresh()
	game.sync()
	game.show_detail()
	game.detail.hide()
	game.sounds.play("victory" if fight.result.won else "defeat")
	draw_window()

func retreat() -> void:
	if duels.mode!=DuelPanel.CLOSED: return
	if not fight.can_leave: return
	resume_orders(sim.withdraw())

func finish() -> void:
	if not fight or not fight.result: return
	resume_orders(sim.close_report())

func shortcut(key: Key) -> void:
	if not panel: return
	if duels.mode==DuelPanel.RIDING and key in [KEY_SPACE,KEY_ESCAPE]: duels.back()
	elif duels.mode==DuelPanel.PICKS and key==KEY_ESCAPE: duels.back()
	elif key==KEY_ESCAPE and fight.result: finish()

func resume_orders(motions: Array) -> void:
	clear_window()
	fight=null
	duels.reset(self,game,null)
	hide()
	game.hud.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_INHERITED
	game.orders.play_motions(motions)
