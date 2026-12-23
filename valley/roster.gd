extends RefCounted

const March=preload("res://valley/march.gd")
const Crests=preload("res://valley/insignia.gd")
const STEP:=50
var game: Node
var sim: March
var scroll: ScrollContainer

func _init(root: Node,state: March) -> void:
	game=root
	sim=state

func toggle(id: int) -> void:
	var top:=scroll.scroll_vertical if is_instance_valid(scroll) else 0
	sim.toggle_row(id)
	game.columns.refresh()
	game.orders.updated()
	if sim.dispatching() and game.view.zoom_goal<48.:
		game.go(1)
	if is_instance_valid(scroll): scroll.set_deferred("scroll_vertical",top)

func row_view(parent: Control,row: Dictionary,mine: bool,width: int) -> void:
	var chosen:=sim.marked.has(row.id)
	var training: bool=row.get("ready",0)>sim.season
	if training: mine=false
	var fill: Color=Color("23564f") if chosen else game.DEEP
	var tint: Color=game.GOLD if chosen else game.MUTED
	var cell:=Button.new()
	cell.name="Squad%d"%row.id
	cell.set_meta("squad",row.id)
	cell.custom_minimum_size=Vector2(0,STEP-5)
	cell.focus_mode=Control.FOCUS_NONE
	cell.add_theme_stylebox_override("normal",game.box(fill,game.GOLD if chosen else game.DIM,4))
	for mode in ["hover","pressed"]:
		cell.add_theme_stylebox_override(mode,game.box(fill.lightened(.12),game.GOLD,4))
	if mine:
		cell.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		cell.pressed.connect(toggle.bind(row.id))
		cell.pressed.connect(game.sounds.play.bind("tap"))
		cell.tooltip_text="Снять отметку" if chosen else "Выбрать для отдельного приказа ПКМ"
	else:
		cell.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(cell)
	var kind: String="%d-я сотня"%row.id if row.mounted else "Пехота · %d"%row.id
	if row.get("clan",-1)==10 or row.get("clan",-1) in March.World.KIN:
		kind=("Бозтау" if row.clan==10 else March.Frontier.name_of(row.clan))+" · %d"%row.id
		cell.tooltip_text+="\nВ случае ухода рода эта сотня вернётся к предводителю."
	if training: kind="Обучение"
	var ratio: float=float(row.size_now)/row.full
	var state: Color=game.MUTED if training else (game.GREEN if ratio>=.99 else (game.GOLD if ratio>=.5 else game.RED))
	game.art(cell,Crests.plates[Crests.HORSE if row.mounted else Crests.FOOT],5,5,34,34)
	game.label(cell,kind,43,0,135,32,16,game.MILK,game.strong)
	var right:=width-37 if mine else width-13
	game.label(cell,"%d / %d"%[row.size_now,row.full],right-94,0,94,32,16,state,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	game.stripe(cell,43,32,right-43,4,game.DIM)
	game.stripe(cell,43,32,(right-43)*ratio,4,state)
	if mine:
		var check: Panel=game.panel(cell,width-26,14,16,16,game.DARK,tint,3)
		check.mouse_filter=Control.MOUSE_FILTER_IGNORE
		if chosen: game.stripe(cell,width-23,17,10,10,game.GOLD)

func draw_list(host: Panel) -> int:
	var unit: Dictionary=sim.forces[sim.selected]
	var n: int=unit.rows.size()
	var move:=sim.movers()
	var mine:=sim.own()
	var range_text:=("%.1f из %d ОД"%[March.left(move),March.speed(move)]).replace(".",",")
	game.label(host,"В строю  ·  %d"%March.number(unit),16,104,164,32,17,game.MILK,game.strong)
	game.label(host,range_text,167,104,175,32,17,game.GOLD,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	game.ornament(host,15,141,329)
	game.label(host,"ОТРЯДЫ   /   %d"%n,16,147,163,33,14,game.GOLD,game.strong)
	if mine and not sim.marked.is_empty():
		game.button(host,"Снять отметки",182,147,161,31,toggle.bind(-1),"","bare")
	else:
		game.label(host,"ЧИСЛЕННОСТЬ",174,148,166,31,13,game.MUTED,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	var capacity:=4 if sim.realm.owned or not unit.plan.is_empty() else 5
	var locked:=sim.exit_only(unit.id) or sim.freight.assigned(unit.id)
	var height:=mini(capacity,n)*STEP
	var rows: VBoxContainer=game.scroll_box(host,15,183,329,height)
	scroll=rows.get_parent()
	rows.add_theme_constant_override("separation",5)
	for row: Dictionary in unit.rows:
		row_view(rows,row,mine and not locked and sim.meetings.is_empty(),309 if n>capacity else 329)
	var y:=183+height
	if mine:
		var hint: String="ПКМ  ·  отправить всю армию"
		if not sim.meetings.is_empty(): hint="Войска идут на соединение"
		elif sim.freight.assigned(unit.id): hint="На службе у каравана до конца сезона"
		elif sim.exit_only(unit.id): hint="Доступен только выход из округа"
		elif sim.partial(): hint="ПКМ  ·  отделить и отправить %d"%March.number(move)
		game.label(host,hint,15,y,328,31,16,game.GOLD if sim.partial() else game.MUTED,game.strong)
	else:
		var source: Dictionary=sim.realm.lands.seats.get(unit.source,{})
		var threat: bool=source.get("pressure",0)>0 or (unit.source==March.Homes.CITY and sim.rivals.warning>=0)
		var hint: String="Зона встречи  ·  3 ед." if sim.hostile(unit) else "Дозор охраняет свои земли"
		if threat: hint="Дозор готовится к набегу"
		if unit.get("returning",false): hint="Дозор возвращается с добычей"
		game.label(host,hint,16,y,324,31,16,game.RED if threat else game.TEXT)
	return y+37
