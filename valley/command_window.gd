extends Control
## Field appointment is voluntary. Inspecting a profile never changes the map.
const Count=preload("res://valley/counts.gd")
const March=preload("res://valley/march.gd")
const Officers=March.Commanders
const Faces=preload("res://valley/portraits.gd")
const W:=896
const H:=580
var game: Node
var sim: March
var panel: Panel
var candidate:=0
var banner: int

func setup(root: Node,state: March) -> void:
	game=root
	sim=state
	theme=game.skin
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func open() -> void:
	if visible or sim.selected<=0 or not sim.own() or sim.encounter or not sim.meetings.is_empty(): return
	game.orders.cancel_aim()
	game.columns.finish()
	game.view.drag=0
	game.view.velocity=Vector2.ZERO
	banner=sim.selected
	candidate=sim.forces[banner].leader
	if candidate==Officers.NONE:
		candidate=0
		for person: Dictionary in sim.leaders.people:
			if not sim.appointment_error(person.id):
				candidate=person.id
				break
	game.hud.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_DISABLED
	get_viewport().gui_release_focus()
	show()
	layout()

func close() -> void:
	hide()
	game.hud.focus_behavior_recursive=Control.FOCUS_BEHAVIOR_INHERITED

func choose(id: int) -> void:
	candidate=id
	layout()

func appoint(id: int) -> void:
	if not visible or sim.selected!=banner or not sim.appoint(id): return
	close()
	game.orders.updated(sim.message)
	game.sounds.play("accord" if id>=0 else "tap")

func layout() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	game.panel(self,0,0,size.x,size.y,Color("051214b5"))
	panel=game.panel(self,roundf((size.x-W)*.5),roundf((size.y-H)*.5),W,H,game.DEEP,game.GOLD,8)
	var unit: Dictionary=sim.forces[banner]
	var current: Dictionary=sim.leaders.leading(unit)
	game.art(panel,game.BADGE,23,16,58,58)
	game.label(panel,"Полководцы ханства",96,11,606,39,27,game.MILK,game.bold)
	game.label(panel,"Войско   ·   %s      /      Командует   ·   %s"%[Count.say(March.number(unit),Count.TROOPS),current.name],97,48,704,25,16,game.MUTED)
	game.button(panel,"",827,22,44,44,close,"close","flat","Вернуться без изменений   ·   Esc")
	game.ornament(panel,23,91,W-46)
	for person: Dictionary in sim.leaders.people: choice(person)
	var hero: Dictionary=sim.leaders.people[candidate]
	var active: bool=unit.leader==candidate
	profile(hero)
	game.ornament(panel,23,473,W-46)
	var why:=sim.appointment_error(candidate)
	var hint: String="Назначение действует на всё войско."
	if active: hint="После снятия командование примет "+unit.captain.name+"."
	elif sim.leaders.post_of(candidate)>=0: hint="Сначала отзовите наместника в F3 · Города."
	elif why: hint=why+"."
	elif unit.leader!=Officers.NONE: hint=current.name+" вернётся в резерв с накопленным опытом."
	game.label(panel,hint,24,487,563,32,17,game.MILK,game.strong)
	game.button(panel,"В совете   ·   "+sim.court.princes[sim.court.supporters[candidate]].name,24,521,277,38,game.court_window.open.bind(candidate),"authority","flat","Родство, должности и союзники")
	game.button(panel,"В резерв" if active else "Назначить",610,497,261,56,appoint.bind(Officers.NONE if active else candidate),"flag","active" if active else "gold","" if active else why,not active and not why.is_empty())

func choice(person: Dictionary) -> void:
	var id: int=person.id
	var active: bool=sim.forces[banner].leader==id
	var army:=Officers.assigned_to(sim.forces,id)
	var status: String="В резерве"
	var tint: Color=game.GREEN
	var condition:=Officers.Duel.health(person,sim.season)
	if condition:
		status=condition
		tint=game.RED
	elif active:
		status="Ведёт это войско"
		tint=game.GOLD
	elif sim.leaders.post_of(id)>=0:
		status="Наместник · "+March.Occupation.title(sim.leaders.post_of(id))
		tint=game.MUTED
	elif army>=0:
		status="В походе   ·   "+Count.say(March.number(sim.forces[army]),Count.TROOPS)
		tint=game.MUTED
	elif person.last_battle==sim.season:
		status="Отдыхает до смены сезона"
		tint=game.MUTED
	var btn: Button=game.button(panel,"",24,111+id*118,310,108,choose.bind(id),"","active" if id==candidate else "flat")
	btn.set_meta("title",person.name)
	btn.name="Leader%d"%id
	btn.tooltip_text=person.name+"   ·   "+person.effect
	Faces.show(game,btn,person,11,14,80)
	game.label(btn,person.name,104,9,144,31,21,game.MILK,game.bold)
	game.label(btn,Officers.RANK[person.level],243,9,49,31,18,game.GOLD,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	game.label(btn,person.trait,104,40,203,27,15,game.TEXT)
	game.label(btn,status,104,68,204,27,15,tint,game.strong)

func profile(hero: Dictionary) -> void:
	var box: Panel=game.panel(panel,351,111,521,344,game.DARK,game.DIM,5)
	Faces.show(game,box,hero,16,13,126)
	game.label(box,hero.name,158,12,180,42,27,game.MILK,game.bold)
	game.label(box,"Уровень  "+Officers.RANK[hero.level],335,16,164,34,17,game.GOLD,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	var next: int=mini(Officers.MAX_XP,(hero.level+1)*100)
	game.label(box,"Опыт   %d / %d"%[hero.xp,next],159,56,240,26,16,game.TEXT,game.strong)
	game.stripe(box,159,90,336,5,game.DIM)
	game.stripe(box,159,90,336.*hero.xp/next,5,game.GOLD)
	game.label(box,"Сражения   %d       Победы   %d"%[hero.battles,hero.wins],159,102,334,28,16,game.MUTED)
	game.stripe(box,21,150,478,1,game.DIM)
	for i in 4:
		var x: int=21+(i%2)*252
		var y:=159 if i<2 else 191
		var titles:=["Военное искусство","Личная слава","Мастерство поединка","Преданность"]
		var value: int=[hero.art,hero.fame,hero.skill,hero.loyalty][i]
		game.label(box,titles[i],x,y,170,29,15,game.TEXT)
		game.label(box,str(value)+(" / 5" if i%2==0 else " / 100"),x+155,y,71,29,16,game.GOLD if i<2 else game.MUTED,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	game.label(box,"Побед в поединках   ·   %d"%hero.get("duel_wins",0),21,221,481,23,14,game.MUTED)
	game.stripe(box,21,254,478,1,game.DIM)
	game.label(box,hero.trait,21,261,478,32,19,game.GOLD,game.strong)
	game.label(box,"Сила +%d %%   ·   %s"%[hero.art*2,hero.effect],21,291,480,25,16,game.MILK)
	var perk: String="На II уровне откроется черта «Ветеран»." if hero.level==0 else "Ветеран   ·   потери −%d %%"%(5*hero.level)
	game.label(box,perk,21,315,480,24,14,game.MUTED if hero.level==0 else game.GREEN)
