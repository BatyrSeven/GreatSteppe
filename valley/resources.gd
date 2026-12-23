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
var cells: Array[Control]=[]
var game: Node
var sim: March
var overview:=false

func setup(root: Node,state: March,parent: Control,left: float,right: float,y: float,diplomatic:=false) -> void:
	game=root
	sim=state
	overview=diplomatic
	var width:=minf(740.,right-left)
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
		game.art(cell,Crests.plates[Crests.RESOURCES[i]],2 if i==4 else 5,0,28,28)
		game.label(cell,TITLES[i],30 if i==4 else 36,4,82,21,13 if i==4 else 14,game.TEXT if i==ARMY and not overview else game.MUTED,game.strong)
		if i in [0,4] and not overview: game.label(cell,"F3" if i==0 else "F4",99 if i==4 else 91,4,22,21,13 if i==4 else 14,game.GOLD,game.strong)
		values.append(game.label(cell,"",10,22,87,33,22,game.MILK,game.strong))
		var delta: Label=game.label(cell,"",0,25,69,28,15,game.GREEN,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
		delta.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		delta.position.x=cell.size.x-79
		changes.append(delta)
	refresh()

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
	var plan:=sim.forecast()
	var deltas:=[plan.gold_delta,plan.people_delta,plan.herd_delta,plan.troops_delta,plan.authority_delta]
	for i in counts.size():
		values[i].text=game.num(counts[i])
		var shortage: bool=plan.gold_gap>0 if i==0 else (i==2 and plan.sites.any(func(s: Dictionary) -> bool: return s.shortage>0))
		var change: int=deltas[i]
		changes[i].text=("! " if shortage else "")+(game.signed_num(change) if change else "")
		changes[i].add_theme_color_override("font_color",game.RED if change<0 or shortage else game.GREEN)
		# At the narrowest viewport each cell has 104 units of space for both numbers.
		var small:=values[i].text.length()+changes[i].text.length()>10
		values[i].add_theme_font_size_override("font_size",18 if small else 22)
		changes[i].add_theme_font_size_override("font_size",14 if small else 15)
	cells[0].tooltip_text="Общая казна   ·   с начала похода\nВ начале   %s\nНайм   %s\nПостройки   %s"%[
		game.num(Homes.INITIAL_GOLD),game.num(-r.recruitment_cost),game.num(-r.construction_cost)]
	if r.loot: cells[0].tooltip_text+="\nТрофеи   "+game.signed_num(r.loot)
	if sim.petitions.gold_delta: cells[0].tooltip_text+="\nПросители   "+game.signed_num(sim.petitions.gold_delta)
	if r.exchange_gold: cells[0].tooltip_text+="\nЯрмарка   "+game.signed_num(r.exchange_gold)
	if sim.accords.spent: cells[0].tooltip_text+="\nДары   "+game.num(-sim.accords.spent)
	if r.lands.season_paid: cells[0].tooltip_text+="\nДоговоры с землями   "+game.num(-r.lands.season_paid)
	if r.clan.spent: cells[0].tooltip_text+="\nПослы и дары Бозтау   "+game.num(-r.clan.spent)
	if r.rent_paid: cells[0].tooltip_text+="\nПраво выпаса   "+game.num(-r.rent_paid)
	if r.seasonal_gold: cells[0].tooltip_text+="\nИтог прошедших сезонов   "+game.signed_num(r.seasonal_gold)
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
