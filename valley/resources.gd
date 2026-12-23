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
	var width:=minf(625.,right-left)
	cell_width=floori((width-22.)/4.)
	add_theme_stylebox_override("panel",game.box(Color("0d2525f7"),game.LINE,6))
	game.place(self,parent,roundf((left+right-width)*.5),y,width,68)
	var row:=HBoxContainer.new()
	add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,5)
	row.add_theme_constant_override("separation",4)
	# Keep the order of account indices stable for the ledger. The army
	# list lives on the military layer and has no interactive HUD cell.
	for i in TITLES.size():
		var cell: Control
		if overview:
			cell=Control.new()
			row.add_child(cell)
		else:
			cell=game.button(row,"",0,0,0,0,game.court_window.open if i==4 else game.budget_window.open,"","bare")
		cell.name=GLYPHS[i]
		cell.set_meta("title",TITLES[i])
		cell.visible=i!=ARMY
		cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		cells.append(cell)
		if i: game.stripe(cell,-2,8,1,42,game.DIM)
		game.art(cell,Crests.plates[Crests.RESOURCES[i]],3,9,40,40)
		values.append(game.label(cell,"",48,7,cell_width-53,42,22,game.MILK,game.strong))
		var delta: Label=game.label(cell,"",0,0,0,0,15,game.GREEN,game.strong)
		delta.hide()
		changes.append(delta)
	refresh()

func numbers(i: int) -> void:
	var amount:=values[i]
	var fs:=22
	while fs>12 and game.strong.get_string_size(amount.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>amount.size.x:
		fs-=1
	amount.add_theme_font_size_override("font_size",fs)

func by_site(stock: Dictionary,unit: String) -> String:
	var realm:=sim.realm
	var lines:=PackedStringArray([unit+"   ·   "+March.Sovereignty.title(sim.politics.office)])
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
	if sim.politics.active:
		var owner:=March.Sovereignty.title(sim.politics.office)
		var account:=Homes.Treasury.season(plan)
		cells[0].tooltip_text="Казна   ·   "+owner+"\nК концу сезона"
		cells[0].tooltip_text+="\nНалоги и подати   "+game.signed_num(account.taxes+account.dues+account.tribute)
		cells[0].tooltip_text+="\nРемесло и рынки   "+game.signed_num(account.crafts+account.market)
		cells[0].tooltip_text+="\nТорговля   "+game.signed_num(account.trade)
		cells[0].tooltip_text+="\nСодержание войск   "+game.signed_num(-account.upkeep)
		if plan.get("contracts",0): cells[0].tooltip_text+="\nДоговоры и подати   "+game.signed_num(plan.contracts)
		cells[0].tooltip_text+="\n\nС начала похода\nНайм   "+game.signed_num(-r.recruitment_cost)+"\nПостройки   "+game.signed_num(-r.construction_cost)
	if r.loot: cells[0].tooltip_text+="\nТрофеи   "+game.signed_num(r.loot)
	if sim.politics.cash_delta: cells[0].tooltip_text+="\nДоговоры и подати   "+game.signed_num(sim.politics.cash_delta)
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
	if sim.politics.active:
		var stock: Dictionary=sim.politics.goods[sim.politics.office]
		cells[0].tooltip_text+="\nСнаряжение   ·   %s компл.  (+6 при найме)"%game.num(stock.gear)
		if r.prisoners: cells[1].tooltip_text+="\nВ плену   ·   %s"%game.num(r.prisoners)
		cells[2].tooltip_text+="\nЗерно   ·   %s мешк.  (до 25 голов за мешок)"%game.num(stock.grain)
		if plan.has("grain_used"): cells[2].tooltip_text+="\nНа покрытие нехватки   −%s мешк."%game.num(plan.grain_used)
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
	cells[4].tooltip_text=("Авторитет главы" if sim.politics.local else "Авторитет хана")+"   ·   %d из 100\nПобеда +4   ·   поражение −5"%r.authority
	if not overview:
		cells[4].tooltip_text+="\nХан "+sim.court.title+"   ·   Совет знати   ·   F4"
		cells[4].tooltip_text+="\nПередача власти   ·   "+sim.calendar(sim.court.next_spring)
		cells[0].tooltip_text+="\nСовет и брачные союзы   −%d"%sim.court.spent
	var totals:=[plan.gold,plan.people,plan.herd,plan.troops,plan.authority]
	for i in counts.size():
		cells[i].tooltip_text+="\nИзменение за сезон   "+game.signed_num(deltas[i])+"    ·    итого "+game.num(totals[i])
		if i<ARMY and not overview: cells[i].tooltip_text+="\nЛКМ или F3   ·   хозяйство"
		cells[i].tooltip_text=game.shortcut_hint(cells[i].tooltip_text)
	return plan
