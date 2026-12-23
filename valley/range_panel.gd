extends RefCounted
## A survey uses the migration planner, never the orders of the current banner.
## Costs refer to today's terrain and borders. They are not a guarantee of passage.
const March=preload("res://valley/march.gd")
const Crests=preload("res://valley/insignia.gd")
const Homes=March.Homes
const Fields=Homes.Grazing
const END=HORIZONTAL_ALIGNMENT_RIGHT
var menu: Control
var sim: March
var game: Node
var area:=0
var costs: Dictionary={}

func setup(host: Control) -> void:
	menu=host
	sim=menu.sim
	game=menu.game

func start() -> void:
	costs={}
	var active:=Fields.index(game.map_text.selected)
	if active<0 and not sim.realm.lost_camp:
		var closest:=INF
		for i in Fields.COUNT:
			var d:=sim.realm.camp.distance_squared_to(Fields.centers[i])
			if d<closest:
				closest=d
				active=i
	area=maxi(0,floori(active/3.))

func change(i: int) -> void:
	area=posmod(i,Fields.areas.size())
	menu.layout()

func reveal(i: int) -> void:
	menu.close()
	var id:=Fields.handle(i)
	if sim.realm.packed and not sim.realm.lost_camp:
		game.orders.choose(0)
		game.map_text.selected=id
		game.view.preset(1)
		game.view.goal=Fields.centers[i]
		game.orders.tell("ПКМ по пастбищу   ·   Для стоянки оставьте 10 ОД")
	else:
		game.select(id)
		game.view.preset(1)
	game.map_text.show_names=true
	game.sync()

func negotiate(id: int) -> void:
	menu.close()
	if id==Homes.CITY: game.foreign_affairs(id)
	else: game.land_window.open(id)

func cost(i: int) -> String:
	if costs.has(i): return costs[i]
	var r:=sim.realm
	if r.lost_camp: return "Ставка утрачена"
	if not r.packed and r.pasture(r.camp)==i: return "Ваша стоянка"
	var grid: March.Routes=sim.migration.mesh
	grid.camp_at(r.camp,false,false,r.clan.p if r.clan.zone>=0 else Vector2.INF,r.clan.zone==Homes.Clan.FOOTHILLS)
	grid.access(sim.nav.allowed)
	r.lands.occupy(grid)
	grid.spread(r.camp,40.,sim.season%4==3,false,true)
	var order:=grid.plan(Fields.centers[i])
	var result: String="Обход закрыт"
	if not order.has("error"): result="Путь  ·  "+("%.1f ОД"%order.full_cost).replace(".",",")
	elif i==2 and not sim.nav.allowed: result="Нужен проход"
	costs[i]=result
	return result

func item(host: Panel,i: int) -> void:
	var f: Dictionary=menu.report.pastures[i]
	var owner: int=Fields.owners[i]
	var card: Panel=game.panel(host,310,174+139*(i%3),746,130,game.DARK,game.DIM,5)
	var tint: Color=game.GOLD if not f.allowed or f.projected_coverage<1. else game.GREEN
	var gain: String=game.signed_num(f.projected_growth) if f.projected_growth else "0"
	var detail: String=Fields.KINDS[Fields.types[i]]
	var icon: String="winter" if Fields.shelter(i) else ("season" if Fields.summer(i) else "spring")
	game.icon(card,icon,15,16,32,tint)
	game.label(card,f.title,62,5,231,37,21,game.MILK,game.bold)
	game.label(card,detail,63,44,238,24,16,tint)
	game.label(card,cost(i),16,82,249,34,18,game.GOLD,game.strong)
	game.stripe(card,266,15,1,98,game.DIM)
	game.label(card,"Корм",283,9,93,28,16,game.MUTED)
	game.label(card,game.num(f.stock)+" / "+game.num(f.capacity),356,9,159,28,16,game.MILK,game.strong,END)
	game.stripe(card,283,44,233,5,game.DIM)
	if f.stock>0: game.stripe(card,283,44,233.*f.stock/f.capacity,5,tint)
	var coverage: String="—" if sim.realm.lost_camp else game.map_text.coverage(f.projected_coverage)
	game.label(card,"Хватит для стада",283,58,165,26,16,game.TEXT)
	game.label(card,coverage,430,58,85,26,16,tint,game.strong,END)
	game.label(card,"Прирост",283,87,157,27,16,game.TEXT)
	game.label(card,gain if not sim.realm.lost_camp else "—",406,87,109,27,17,menu.ink(f.projected_growth),game.strong,END)
	if owner<0 or sim.realm.controls(owner):
		var wording: String="Свободный выпас" if owner<0 else "Земли ханства"
		game.label(card,wording,533,14,196,36,16,game.GREEN,game.strong,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		var text: String="Аккала" if owner==Homes.CITY else March.Frontier.name_of(owner)
		var hint: String="Договор о выпасе   ·   "+text
		if f.allowed:
			var expiry: int=sim.realm.grazing_until if owner==Homes.CITY else sim.realm.lands.seats[owner].lease
			hint+="\nПоследний доступный сезон   ·   "+sim.calendar(expiry-1)
			text="Выпас · "+sim.calendar(expiry-1).to_lower()
		var treaty: Button=game.button(card,text,538,11,192,44,negotiate.bind(owner),"" if f.allowed else "dip","flat",hint)
		treaty.set_meta("lease",owner)
	var show: Button=game.button(card,"К пастбищу",538,68,192,48,reveal.bind(i),"map","active" if f.allowed else "flat","Показать на карте без приказа")
	show.set_meta("pasture",i)

func layout() -> void:
	var host: Panel=menu.panel
	game.art(host,game.BADGE,23,16,57,57)
	game.label(host,"СТАВКА    /    "+sim.date().to_upper(),96,11,420,25,14,game.GOLD,game.strong)
	game.label(host,"Сезонные пастбища",94,32,496,45,29,game.MILK,game.bold)
	game.art(host,Crests.plates[Crests.HERD],580,20,47,47)
	game.label(host,game.num(sim.realm.livestock[Homes.CAMP]) if not sim.realm.lost_camp else "—",637,20,152,49,22,game.MILK,game.strong)
	game.button(host,"Хозяйство",819,22,183,43,menu.select_tab.bind(false),"gold","flat")
	game.button(host,"",1019,22,44,43,menu.close,"close","flat","На карту   ·   Esc")
	game.ornament(host,24,88,1040)
	game.stripe(host,289,108,1,505,game.LINE)
	game.label(host,"ОБЛАСТИ    /    PGUP   PGDN",28,101,258,34,14,game.GOLD,game.strong)
	for i in Fields.areas.size():
		var b: Button=game.button(host,Fields.areas[i],22,141+i*48,248,43,change.bind(i),"","active" if i==area else "flat")
		b.set_meta("pasture_area",i)
		if i==area: b.grab_focus()
	game.label(host,Fields.areas[area],310,103,375,51,26,game.MILK,game.bold)
	game.label(host,"Обоз   ·   40 ОД    /    Лагерь   ·   10 ОД",674,114,376,36,17,game.GOLD,game.strong,END)
	for i in 3: item(host,3*area+i)
	game.ornament(host,23,621,1041)
	game.label(host,"Стоимость пути от ставки при нынешней погоде и действующих договорах",25,637,1029,35,19,game.GOLD,game.strong)
	game.label(host,"Прирост за текущий сезон до расходов. Указан для всего стада при стоянке на выбранной земле.",25,680,1036,31,17,game.TEXT)
