extends Panel
## One read-only view of the khanate on the map and in the diplomatic overview.
const March=preload("res://valley/march.gd")
const Homes=March.Homes
const TITLES:=["Казна","Жители","Скот","Войска","Авторитет"]
const GLYPHS:=["gold","people","herd","horse","authority"]
const ARMY:=3
var values: Array[Label]=[]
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
		else:
			cell=Control.new()
			row.add_child(cell)
		cell.name=GLYPHS[i]
		cell.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		cells.append(cell)
		if i in [1,2] or (overview and i>0): game.stripe(cell,-2,8,1,42,game.DIM)
		game.icon(cell,GLYPHS[i],9,16,26,game.GOLD)
		game.label(cell,TITLES[i],42,4,82,21,14,game.TEXT if i==ARMY and not overview else game.MUTED,game.strong)
		values.append(game.label(cell,"",42,22,82,33,22,game.MILK,game.strong))
	refresh()

func by_site(stock: Dictionary,unit: String) -> String:
	var realm:=sim.realm
	var lines:=PackedStringArray([unit+" в хозяйствах ханства"])
	if not realm.captive:
		var title: String="Обоз" if realm.packed else "Ставка"
		lines.append(title+"   ·   "+game.num(stock[Homes.CAMP]))
	if realm.owned: lines.append("Аккала   ·   "+game.num(stock[Homes.CITY]))
	elif realm.occupied: lines.append("Аккала пока не входит в ханство")
	if realm.defeated: lines.append("Свободных хозяйств нет")
	return "\n".join(lines)

func refresh() -> void:
	var r:=sim.realm
	var counts:=[r.gold,r.total(r.population),r.total(r.livestock),sim.total(),r.authority]
	for i in counts.size():
		values[i].text=game.num(counts[i])
	cells[0].tooltip_text="Общая казна   ·   с начала похода\nВ начале   %s\nНайм   %s\nПостройки   %s"%[
		game.num(Homes.INITIAL_GOLD),game.num(-r.recruitment_cost),game.num(-r.construction_cost)]
	cells[1].tooltip_text=by_site(r.population,"Мирные жители")
	cells[2].tooltip_text=by_site(r.livestock,"Скот")
	var troops:=PackedStringArray(["В поле   ·   "+game.num(sim.in_field())])
	if not r.captive: troops.append("Охрана Орды   ·   "+game.num(sim.guard))
	if r.owned: troops.append("Гарнизон   ·   "+game.num(March.Squads.amount(r.garrison)))
	troops.append("Включая отряды на обучении")
	if not overview: troops.append("ЛКМ или Q   ·   следующее войско")
	cells[ARMY].tooltip_text="\n".join(troops)
	cells[4].tooltip_text="Авторитет хана   ·   %d из 100\nПобеда +4   ·   поражение −5"%r.authority
