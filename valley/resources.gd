extends Panel
## Current stocks and a separate, signed end-of-season forecast.
const March=preload("res://valley/march.gd")
const Homes=March.Homes
const Crests=preload("res://valley/insignia.gd")
const TITLES:=["Казна","Жители","Скот","Войска","Авторитет"]
const GLYPHS:=["gold","people","herd","horse","authority"]
const ARMY:=3
var values: Array[Label]=[]
var changes: Array[Label]=[]
var commands: Array[Label]=[]
var cells: Array[Control]=[]
var game: Node
var sim: March
var overview:=false
var cell_width:=124

func setup(root: Node,state: March,parent: Control,left: float,right: float,y: float,diplomatic:=false) -> void:
	game=root
	sim=state
	overview=diplomatic
	var width:=minf(740.,right-left)
	cell_width=floori((width-26.)/5.)
	add_theme_stylebox_override("panel",game.box(Color("0d2525f7"),game.LINE,6))
	game.place(self,parent,roundf((left+right-width)*.5),y,width,68)
	var row:=HBoxContainer.new()
	add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,5)
	row.add_theme_constant_override("separation",4)
	for i in TITLES.size():
		var cell: Control
		if i==ARMY and not overview:
			cell=game.button(row,"",0,0,0,0,game.orders.cycle,"","active")
			cell.set_meta("title","Войска")
		elif i==4 and not overview:
			cell=game.button(row,"",0,0,0,0,game.court_window.open,"","bare")
			cell.set_meta("title",TITLES[i])
		elif i<ARMY and not overview:
			cell=game.button(row,"",0,0,0,0,game.budget_window.open,"","bare")
			cell.set_meta("title",TITLES[i])
		else:
			cell=Control.new()
			row.add_child(cell)
		cell.name=GLYPHS[i]
		cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		cells.append(cell)
		if i in [1,2] or (overview and i>0): game.stripe(cell,-2,8,1,42,game.DIM)
		heading(cell,i)
		values.append(game.label(cell,"",10,22,87,33,22,game.MILK,game.strong))
		var delta: Label=game.label(cell,"",0,25,69,28,15,game.GREEN,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
		changes.append(delta)
	refresh()

func required(txt: String,px: int) -> float:
	return ceilf(game.strong.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)

func heading(cell: Control,i: int) -> void:
	var size_px:=13 if i==4 else 14
	var left:=30 if i==4 else 36
	var color: Color=game.TEXT if i==ARMY and not overview else game.MUTED
	var title: String=TITLES[i]
	var shortcut: String=game.shortcut_hint("F3" if i==0 else "F4") if i in [0,4] and not overview else ""
	var gap:=6 if shortcut else 0
	# A long remapped key can take the place of the icon. Keep both the
	# action name and the exact key visible even in a 4:3 window.
	var both:=required(title,size_px)+required(shortcut,size_px)+gap
	if left+both+5>cell_width: left=30
	if left+both+5<=cell_width:
		game.art(cell,Crests.plates[Crests.RESOURCES[i]],left-30,0,28,28)
	else:
		left=6
		while size_px>12 and left+both+5>cell_width:
			size_px-=1
			both=required(title,size_px)+required(shortcut,size_px)+gap
	var label_width:=required(title,size_px)
	game.label(cell,title,left,3,label_width+2,21,size_px,color,game.strong)
	if shortcut:
		var command: Label=game.label(cell,"",left+label_width+gap,3,cell_width-left-label_width-gap-5,21,size_px,game.GOLD,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
		command.text=shortcut
		commands.append(command)

func numbers(i: int) -> void:
	var amount:=values[i]
	var delta:=changes[i]
	var key:=amount.text+"|"+delta.text
	if amount.get_meta("shown","")==key: return
	amount.set_meta("shown",key)
	var available:=cell_width-18
	var main:=22
	var small:=15
	var before:=required(amount.text,main)
	var after:=required(delta.text,small)
	while main>17 and before+after+6>available:
		main-=1
		small=14
		before=required(amount.text,main)
		after=required(delta.text,small)
	if before+after+6<=available:
		amount.position=Vector2(9,22)
		amount.size=Vector2(before+1,33)
		delta.position=Vector2(cell_width-9-after-1,25)
		delta.size=Vector2(after+1,28)
	else:
		# Preserve the precise balance and forecast for large holdings.
		main=18
		small=14
		while main>13 and required(amount.text,main)>available: main-=1
		while small>12 and required(delta.text,small)>available: small-=1
		amount.position=Vector2(9,18)
		amount.size=Vector2(available,23)
		delta.position=Vector2(9,37)
		delta.size=Vector2(available,19)
	amount.add_theme_font_size_override("font_size",main)
	delta.add_theme_font_size_override("font_size",small)

func by_site(stock: Dictionary,unit: String) -> String:
	var realm:=sim.realm
	var lines:=PackedStringArray([unit+" в хозяйствах ханства"])
	if not realm.lost_camp:
		var title: String="Обоз" if realm.packed else "Ставка"
		lines.append(title+"   ·   "+game.num(stock[Homes.CAMP]))
	if realm.owned: lines.append("Аккала   ·   "+game.num(stock[Homes.CITY]))
	elif realm.occupied: lines.append("Аккала пока не входит в ханство")
	for id: int in March.Frontier.SEATS:
		if realm.controls(id): lines.append(March.Frontier.name_of(id)+"   ·   "+game.num(stock[id]))
	if realm.controls(Homes.TRIBE): lines.append("Бозтау   ·   "+game.num(stock[Homes.TRIBE]))
	if realm.defeated: lines.append("Свободных хозяйств нет")
	return "\n".join(lines)

func refresh() -> Dictionary:
	var r:=sim.realm
	var counts:=[r.gold,r.total(r.population),r.total(r.livestock),sim.total(),r.authority]
	# Keep only final totals when there is no next season. The same row
	# becomes interactive again after loading or starting another campaign.
	if not overview:
		for command: Label in commands: command.visible=not r.defeated
		for cell: Button in cells:
			cell.disabled=r.defeated
			cell.mouse_default_cursor_shape=Control.CURSOR_ARROW if r.defeated else Control.CURSOR_POINTING_HAND
	if r.defeated:
		for i in counts.size():
			values[i].text=game.num(counts[i])
			changes[i].text=""
			cells[i].tooltip_text="Поход окончен"
			numbers(i)
		return {}
	var plan:=sim.forecast()
	var deltas:=[plan.gold_delta,plan.people_delta,plan.herd_delta,plan.troops_delta,plan.authority_delta]
	for i in counts.size():
		values[i].text=game.num(counts[i])
		var shortage: bool=plan.gold_gap>0 if i==0 else (i==2 and plan.sites.any(func(s: Dictionary) -> bool: return s.shortage>0))
		var change: int=deltas[i]
		changes[i].text=("! " if shortage else "")+(game.signed_num(change) if change else "")
		changes[i].add_theme_color_override("font_color",game.RED if change<0 or shortage else game.GREEN)
		numbers(i)
	cells[0].tooltip_text="Общая казна   ·   с начала похода\nВ начале   %s\nНайм   %s\nПостройки   %s"%[
		game.num(Homes.INITIAL_GOLD),game.num(-r.recruitment_cost),game.num(-r.construction_cost)]
	if r.loot: cells[0].tooltip_text+="\nТрофеи   "+game.signed_num(r.loot)
	if r.accounts.raids: cells[0].tooltip_text+="\nПотери в набегах   "+game.num(-r.accounts.raids)
	if sim.petitions.gold_delta: cells[0].tooltip_text+="\nПросители   "+game.signed_num(sim.petitions.gold_delta)
	if r.exchange_gold: cells[0].tooltip_text+="\nЯрмарка   "+game.signed_num(r.exchange_gold)
	if sim.accords.spent: cells[0].tooltip_text+="\nДары   "+game.num(-sim.accords.spent)
	if r.lands.season_paid: cells[0].tooltip_text+="\nДоговоры с землями   "+game.num(-r.lands.season_paid)
	if r.clan.spent: cells[0].tooltip_text+="\nПослы и дары Бозтау   "+game.num(-r.clan.spent)
	if r.rent_paid: cells[0].tooltip_text+="\nПраво выпаса   "+game.num(-r.rent_paid)
	if r.seasonal_gold: cells[0].tooltip_text+="\nИтог прошедших сезонов   "+game.signed_num(r.seasonal_gold)
	var balance:=r.gold-Homes.Treasury.recorded(sim)
	if balance: cells[0].tooltip_text+="\nБез разбивки   "+game.signed_num(balance)
	if plan.has("lease_due"): cells[0].tooltip_text+="\nСтоянка Бозтау в конце сезона   −"+game.num(plan.lease_due)
	if plan.has("purchase_cost"): cells[0].tooltip_text+="\nЗакупки в конце сезона   −"+game.num(plan.purchase_cost)
	if plan.gold_gap: cells[0].tooltip_text+="\nНе хватает золота   ·   "+game.num(plan.gold_gap)
	cells[1].tooltip_text=by_site(r.population,"Мирные жители")
	cells[2].tooltip_text=by_site(r.livestock,"Скот")
	for site: Dictionary in plan.sites:
		if site.has("purchase"): cells[2].tooltip_text+="\n"+site.title+"   ·   закупка +500"
		if site.shortage: cells[2].tooltip_text+="\n"+site.title+"   ·   не хватает скота   "+game.num(site.shortage)
	var troops:=PackedStringArray(["В поле   ·   "+game.num(sim.in_field())])
	if not r.lost_camp: troops.append("Охрана Орды   ·   "+game.num(sim.guard))
	if r.owned: troops.append("Гарнизон   ·   "+game.num(March.Squads.amount(r.garrison)))
	for id: int in March.Frontier.SEATS:
		if r.controls(id): troops.append(March.Frontier.name_of(id)+"   ·   "+game.num(March.Squads.amount(sim.stationed(id))))
	if r.controls(Homes.TRIBE): troops.append("Охрана Бозтау   ·   "+game.num(March.Squads.amount(r.kin)))
	troops.append("Включая отряды на обучении")
	if r.prisoners: troops.append("Взято в плен   ·   "+game.num(r.prisoners))
	if r.missing: troops.append("Наши в плену   ·   "+game.num(r.missing))
	if not overview: troops.append("ЛКМ или Q   ·   следующее войско")
	cells[ARMY].tooltip_text="\n".join(troops)
	cells[4].tooltip_text="Авторитет хана   ·   %d из 100\nПобеда +4   ·   поражение −5"%r.authority
	if not overview:
		cells[4].tooltip_text+="\nХан "+sim.court.title+"   ·   Совет знати   ·   F4"
		cells[4].tooltip_text+="\nПередача власти   ·   "+sim.calendar(sim.court.next_spring)
		cells[0].tooltip_text+="\nСовет и брачные союзы   −%d"%sim.court.spent
	var totals:=[plan.gold,plan.people,plan.herd,plan.troops,plan.authority]
	for i in counts.size():
		cells[i].tooltip_text+="\nК концу сезона   ·   "+game.num(totals[i])
		if i<ARMY and not overview: cells[i].tooltip_text+="\nЛКМ или F3   ·   хозяйство ханства"
		cells[i].tooltip_text=game.shortcut_hint(cells[i].tooltip_text)
	return plan
