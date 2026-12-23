extends RefCounted
## Households and allegiances. Neither the view nor the moving token owns people.
const Treasury=preload("res://valley/treasury.gd")
const Routes=preload("res://valley/routes.gd")
const Clan=preload("res://valley/clan.gd")
const Grazing=preload("res://valley/grazing.gd")
const Frontier=preload("res://valley/frontier.gd")
var lands:=Frontier.new()
var clan:=Clan.new()
const CITY:=6
const CAMP:=9
const TRIBE:=10
const GATE:=Vector2(23.6,-2.65)
const START:=Grazing.ORIGIN
const NAMES:=Grazing.TITLES
enum { HORSE, FOOT, TENT, PEN, UPGRADE }
const RECRUITS:=[100,200]
const COSTS:=[18,24,30,24]
const ACTIONS:=["Конная сотня","Пеший отряд","Торговый шатёр","Загон","Повысить уровень"]
const MIN_RESIDENTS:=100
const ARRIVALS:=25
const INITIAL_GOLD:=145
const LOT:=500
const BUY_PRICE:=12
const SELL_PRICE:=8
const GRAZING_FEE:=8
const WINTER_CAMP:=Grazing.WINTER_CAMP
var last_fair: Dictionary={}
var provision:=-1
var stockpile:=0
var exchange_gold:=0
var rent_paid:=0
var grazing_until:=-1
var seasonal_gold:=0
var accounts:=Treasury.book()
var city_treasury:=95
var city_loyalty:=Frontier.Councils.ESTABLISHED
var tax_orders: Dictionary={}
var under_attack:=false
var grain_blocked:=false
var craft_blocked:=false

var gold:=INITIAL_GOLD
var authority:=60
var loot:=0
var prisoners:=0
var missing:=0
var recruitment_cost:=0
var construction_cost:=0
var infantry_season:=-1
var camp:=START
var rally:=Vector2(-15,6)
var packed:=false
var captive:=false
var lost_camp: bool:
	get: return captive or population[CAMP]<=0
var defeated: bool:
	get: return support()<0
var lock_turn:=-1
var occupied:=false
var owned:=false
var level:=4
var city_share:=1.
var buildings: Dictionary={}
var garrison: Array=[]
var kin: Array=[]
var population:={CAMP:3000,CITY:2000,TRIBE:1500}
var livestock:={CAMP:6000,CITY:2000,TRIBE:3000}

func centres() -> Array:
	return [CAMP,CITY,TRIBE]+lands.seats.keys()

func support(exclude: int=-1) -> int:
	for id: int in centres():
		if id!=exclude and controls(id): return id
	return -1

func place(site: int) -> Vector2:
	if site==CAMP: return camp if packed else rally
	if site==TRIBE: return clan.gate
	if site==CITY: return GATE
	return lands.gate(site)

func service(site: int) -> bool:
	if lands.holds.has(site): return false
	if site in lands.seats: return lands.service(site)
	return controls(site) and (site!=TRIBE or clan.service)

func controls(site: int) -> bool:
	if site in lands.seats: return lands.hands(site) and (site in Frontier.World.CAPITALS or population[site]>0)
	return (site==TRIBE and clan.joined and population[site]>0) or (site==CAMP and not lost_camp) or (site==CITY and owned)

static func rebuilding(site: int,residents: int) -> bool:
	return (site==CITY or site in Frontier.World.CAPITALS) and residents<MIN_RESIDENTS

func deserted(site: int) -> bool:
	return rebuilding(site,population.get(site,0))

func total(stock: Dictionary) -> int:
	var amount:=0
	for site: int in centres():
		if controls(site): amount+=stock[site]
	return amount

func cost(action: int) -> int:
	return 18+10*level if action==UPGRADE else COSTS[action]

func unavailable(site: int,action: int,season: int) -> String:
	if action<0 or action>=ACTIONS.size(): return "Неизвестное действие"
	if lands.holds.has(site): return "Сначала освободите город"
	if occupied and site==CITY: return "До мира найм и стройка закрыты"
	if not controls(site): return "Чужое владение"
	if site in lands.seats: return "Откройте совет земель в F6"
	if site==TRIBE: return "Сотню своего рода собирает Арыстан на совете"
	if site==CAMP and packed: return "Сначала разбейте лагерь"
	if action in [HORSE,FOOT]:
		if site==CITY and action==HORSE: return "Конницу нанимают только в ставке"
		if site==CAMP and action==FOOT and infantry_season==season:
			return "Пехота уже набрана в этом сезоне"
		if population[site]-RECRUITS[action]<MIN_RESIDENTS: return "Должно остаться 100 мирных жителей"
	elif action==UPGRADE:
		if site!=CITY: return "Только в городе"
		if deserted(site): return "Нужно 100 мирных жителей"
		if level>=10: return "Достигнут предел развития"
	elif site!=CAMP: return "Только в ставке"
	elif action in buildings: return "Уже построено"
	if gold<cost(action): return "Недостаточно золота"
	return ""

func battle_authority(won: bool) -> int:
	var before:=authority
	authority=clampi(authority+(4 if won else -5),0,100)
	return authority-before

func can_graze(index: int) -> bool:
	return Grazing.allowed(self,index)

func pasture(p: Vector2) -> int:
	return Grazing.meadow(p)

func pitch_error(p: Vector2,points: float,nav: Routes,forces: Dictionary) -> String:
	if points+.0001<10.: return "Для лагеря нужно 10 ОД"
	var meadow:=pasture(p)
	if meadow<0: return "Нужно пастбище"
	if not can_graze(meadow):
		if meadow==2: return "Нет права выпаса на зимовке"
		return "Нужен выпас в F6   ·   "+Frontier.name_of(Grazing.owners[meadow])
	for unit: Dictionary in forces.values():
		if unit.id==0: continue
		var d: Vector2=(p-unit.p).abs()
		if d.x<(8.8 if p.distance_to(START)<.01 else 7.) and d.y<5.5: return "Рядом войско"
	if absf(p.x-clan.p.x)<(13.5 if p.distance_to(START)<.01 else 10.) and absf(p.y-clan.p.y)<7.5: return "Рядом стойбище рода"
	if p.distance_to(START)<.01: return ""
	# Leave space for the tents and the muster point on the eastern edge.
	for z in range(roundi(p.y)-3,roundi(p.y)+4):
		for x in range(roundi(p.x)-5,roundi(p.x)+6):
			var idx:=Routes.cell(Vector2(x,z))
			if nav.weights[idx]==3: return "Ставка перекроет дорогу"
			if nav.weights[idx]==0 or nav.weights[idx]>6: return "Нужна свободная ровная площадка"
	if not nav.reason(p+Vector2(7,0)).is_empty() or not nav.reason(p+Vector2(6,0)).is_empty(): return "Нет места для сбора охраны"
	return ""

func pitch(p: Vector2,season: int) -> void:
	camp=p
	packed=false
	rally=Vector2(-15,6) if camp.distance_to(START)<.01 else camp+Vector2(7,0)
	lock_turn=season
