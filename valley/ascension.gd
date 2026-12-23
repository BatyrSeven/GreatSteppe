extends RefCounted
## New campaigns have two reversible steps. Only "Начать поход" touches March.
const March=preload("res://valley/march.gd")
const P=March.Sovereignty
const Chart=preload("res://valley/jurisdiction_map.gd")
const Faces=Chart.Faces
const Crests=Chart.Crests
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
const WIDTH:=1344
const HEIGHT:=790
var menu: Control
var game: Node
var nation:=P.KAZAKH
var role:=P.KAZAKH
var chart: Chart
var roles:=false

func open(host: Control) -> void:
	menu=host
	game=host.game
	nation=P.KAZAKH
	role=nation
	menu.page(menu.REALMS)

func pick(id: int) -> void:
	if roles:
		if id not in P.offices(nation): return
		role=id
	else:
		nation=chart.realm.get(id,id)
		role=nation
	menu.layout()
	menu.panel.get_node("Seat%d"%role).grab_focus()

func next() -> void:
	if roles: menu.begin(nation,role)
	else: menu.page(menu.ROLES)

func draw() -> void:
	roles=menu.mode==menu.ROLES
	menu.frame(WIDTH,HEIGHT,"ВЕСНА   ·   1465                                      2 / 2" if roles else "ВЕСНА   ·   1465                                      1 / 2",
		"Выберите свою роль" if roles else "Выберите державу")
	var panel: Control=menu.panel
	var map_frame: Panel=game.panel(panel,25,112,774,509,game.DARK,game.GOLD,5)
	chart=Chart.new()
	chart.begin(game,map_frame,Rect2(3,3,768,503),pick,role if roles else nation)
	chart.origin(nation,roles)
	var items: Array=P.offices(nation) if roles else P.STATES
	var width:=floorf(784./items.size())-10.
	for i in items.size():
		var id: int=items[i]
		var b: Button=game.button(panel,"",25+(width+10)*i,636,width,75,pick.bind(id),"","active" if role==id else "flat")
		b.name="Seat%d"%id
		b.tooltip_text=P.rank_of(id)+" "+P.first_leader(id)+"  ·  "+P.title(id)
		Faces.face(game,b,id,10,10,55)
		var name:=P.first_leader(id) if roles else P.title(id)
		var sub:=("Хан" if id==nation else ("Род " if P.tribe(id) else "")+P.title(id)) if roles else "Хан "+P.first_leader(id)
		game.label(b,name,73,10,width-77,29,17 if name.length()>16 else 19,game.MILK,game.strong)
		game.label(b,sub,73,38,width-77,25,16,game.GOLD if role==id else game.MUTED)
	game.label(panel,"Линии связывают ставку с её городами и родами. Владения показаны условно.",26,724,773,36,16,game.MUTED)
	var accent:=Color(P.NATIONS[nation].colour)
	var backing: Panel=game.panel(panel,818,112,500,531,game.DARK,game.LINE,5)
	var banner: Panel=game.panel(backing,10,10,201,511,game.DEEP.lerp(accent,.24),game.LINE,4)
	game.art(banner,game.BADGE,7,45,187,187,Color(1.,.88,.63,.13))
	game.ornament(banner,11,15,179)
	game.ornament(banner,11,493,179)
	Faces.figure(game,banner,role,4,19,193,470)
	if roles: show_powers(backing)
	else: show_nation(backing)
	game.button(panel,"Назад",818,695,129,65,menu.back,"","flat","Esc")
	var start: Button=game.button(panel,"Начать поход" if roles else "Выбрать роль",958,695,360,65,next,"next","gold")
	start.name="ConfirmOffice" if roles else "ConfirmRealm"
	start.grab_focus()

func line(host: Control,txt: String,y: int,h: int,fs:=18,colour:=Color("f1e7cf"),font: Font=null) -> void:
	var l: Label=game.label(host,txt,229,y,252,h,fs,colour,font)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func show_nation(panel: Control) -> void:
	line(panel,P.title(nation),12,73,25,game.MILK,game.bold)
	line(panel,"Хан "+P.first_leader(nation),86,29,20,game.GOLD,game.strong)
	game.ornament(panel,229,127,244)
	line(panel,"ВЛАДЕНИЯ",140,26,14,game.GOLD,game.strong)
	var parts:=PackedStringArray()
	for id: int in P.NATIONS[nation].areas: parts.append(("Род " if P.tribe(id) else "Город ")+P.title(id))
	line(panel,"\n".join(parts),170,77)
	line(panel,"СОСЕДНИЕ ДЕРЖАВЫ",260,26,14,game.GOLD,game.strong)
	parts.clear()
	for id: int in P.STATES:
		if id!=nation: parts.append(P.title(id))
	line(panel,"\n".join(parts),291,52)
	game.ornament(panel,229,355,244)
	line(panel,"К ПЕРВОЙ ЗИМЕ",370,26,14,game.GOLD,game.strong)
	line(panel,P.NATIONS[nation].challenge,398,117)

func show_powers(panel: Control) -> void:
	line(panel,P.first_leader(role),12,48,28,game.MILK,game.bold)
	line(panel,P.rank_of(role)+"  ·  "+P.title(role),57,52,17,game.GOLD,game.strong)
	line(panel,"Самостоятельный правитель" if role==nation else "Правитель — "+P.first_leader(nation),110,29,16,game.MUTED)
	var values:=March.opening_stores(role)
	var labels:=["Казна","Жители","Скот","Воины в поле и охране"]
	for i in 4:
		var x:=223+124*(i%2)
		var y:=149+47*floori(i*.5)
		var icon: TextureRect=game.art(panel,Crests.plates[Crests.RESOURCES[i]],x,y,42,42)
		icon.mouse_filter=Control.MOUSE_FILTER_STOP
		icon.tooltip_text=labels[i]+"  ·  "+game.num(values[i])
		game.label(panel,game.num(values[i]),x+45,y,78,42,19,game.MILK,game.strong)
	game.ornament(panel,229,248,244)
	line(panel,"ВЛАСТЬ И ОБЯЗАННОСТИ",260,25,14,game.GOLD,game.strong)
	var duties:="Война и мир, назначения, ставка и войско. Созовите совет для выбора преемника."
	if role!=nation:
		duties="Семьи, стада, кочёвки и дружина. Подать за сезон — 1. Хан может призвать воинов." if P.tribe(role) else "Гарнизон, стройки и рынок. Подать за сезон — 2. Хан может призвать воинов."
	line(panel,duties,287,101,17)
	line(panel,"ЦЕЛЬ ПОХОДА",395,25,14,game.GOLD,game.strong)
	line(panel,P.objective(role)+".",422,97,18)
