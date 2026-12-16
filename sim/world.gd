class_name World
extends RefCounted

const SEASONS := ["Весна", "Лето", "Осень", "Зима"]
const TEMPER := ["Завоеватель", "Торговец", "Дипломат", "Защитник"]
const LAND := ["Степь", "Город", "Горы"]
const SAVE_VERSION := 2
const SAVE := "user://steppe.json"
const HIRE := {"recruit":100, "foot":200}
const COST := {"recruit":18, "foot":24}
# One link connects two adjacent provinces. Each open end collects a toll.
const SILK := [[7,15],[15,16],[16,24],[24,31],[31,32],[32,25],[25,33],[33,36],
	[36,37],[37,34],[33,34],[34,26],[26,27],[27,28],[28,29],[29,30],
	[30,39],[34,35],[35,38],[38,39]]
var steps: Array[Dictionary] = []
const GIFT := 16
const START := 26

var turn: int = 0
var next_id: int = 1
var rng := RandomNumberGenerator.new()
var countries: Array[Dictionary] = []
var provinces: Array[Dictionary] = []
var armies: Array[Dictionary] = []
var pairs: Dictionary = {}
var history: Array[Dictionary] = []
var terrain: Array = []
var scenario: Dictionary
var over: bool:
	get: return not countries[0].alive

func _init(world_seed: int = 1465) -> void:
	rng.seed = world_seed
	scenario = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	terrain = scenario.provinces
	for row: Array in scenario.nations:
		var id := countries.size()
		add_country(row[0], row[2], int(row[3]), id >= 7, 145 if id == 0 else (45 if id >= 7 else 95))
		if int(row[6]) >= 0:
			spawn(id, int(row[6]), int(row[7]))
	for i in terrain.size():
		var data: Dictionary = terrain[i]
		var owner := int(data.owner)
		var city := int(data.type) == 1
		var level := 4 if city else (3 if i == START else 2)
		var people := 2100 if city else 1150 + i * 73 % 500
		provinces.append({"owner":owner, "control":owner, "level":level,
			"people":people, "herd":people * (1 if city else 2), "id":i})
	for i in range(1, countries.size()):
		relation(0, i).score = [0, 5, 10, -35, 25, 0, -15, 20, 10, 0, 25, 5][i]
	note("Весна 1465 года. Ваша ставка в долине Шу.", "start")
	note("Улучшите отношения с племенем конырат в Сыгнаке или развивайте свои земли.", "tip")

func add_country(title: String, color: String, kind: int, tribe: bool, gold: int) -> void:
	var id := countries.size()
	countries.append({"name":title, "color":color, "kind":kind, "tribe":tribe,
		"gold":gold, "authority":60 if id == 0 else 52, "alive":true, "crisis":false})
	for i in id:
		pairs[key(i, id)] = {"score":rng.randi_range(-22, 20), "war":-1, "ally":false,
			"truce":-1, "gift":-1, "attempt":-1, "offer":"", "asked":-10,"trade":false}

func spawn(who: int, where: int, size: int, infantry: int = 0) -> void:
	armies.append({"id":next_id, "owner":who, "at":where, "foot":infantry,
		"size":size, "left":1 if infantry else 2})
	next_id += 1

func formations(a: int, i: int) -> Array[Dictionary]:
	var group: Array[Dictionary]=[]
	for unit in armies:
		if unit.owner==a and unit.at==i: group.append(unit)
	return group

static func speed(u: Dictionary) -> int:
	return 1 if u.foot>0 else 2

static func unit_type(u: Dictionary) -> String:
	if u.foot==0: return "horse"
	return "foot" if u.size==u.foot else "mixed"

static func upkeep(u: Dictionary) -> int:
	return ceili((u.size-u.foot)/100.0 + u.foot/200.0)

static func fodder(u: Dictionary) -> int:
	return ceili((u.size-u.foot)*0.12 + u.foot*0.06)

func merge(a: int, i: int) -> void:
	var group := formations(a,i)
	var head := group[0]
	for unit in group.slice(1):
		head.size+=unit.size
		head.foot+=unit.foot
		head.left=mini(head.left,unit.left)
		armies.erase(unit)
	if a==0: note("%s — отряды объединены. В строю %d." % [terrain[i].name,head.size],"self")

func split(id: int) -> void:
	var u := army(id)
	var amount: int = u.foot if u.foot>0 and u.foot<u.size else floori(u.size/2.0)
	var on_foot := amount if u.foot>0 else 0
	spawn(u.owner,u.at,amount,on_foot)
	armies[-1].left=u.left
	u.size-=amount
	u.foot-=on_foot

func date(at_turn: int = -1) -> String:
	var t := turn if at_turn < 0 else at_turn
	return "%s %d" % [SEASONS[t % 4], 1465 + floori(t / 4.0)]

func note(message: String, tag: String = "world", important: bool = false) -> void:
	history.push_front({"t":turn, "msg":message, "tag":tag, "important":important})
	if history.size() > 350:
		history.pop_back()

func key(a: int, b: int) -> String:
	return "%d/%d" % [mini(a,b), maxi(a,b)]

func relation(a: int, b: int) -> Dictionary:
	return pairs[key(a,b)]

func war(a: int, b: int) -> bool:
	return a != b and relation(a,b).war >= 0

func ally(a: int, b: int) -> bool:
	return a != b and relation(a,b).ally

func authority(id: int, delta: int) -> void:
	countries[id].authority = clampi(countries[id].authority + delta, 0, 100)

func lands(id: int, free_only: bool = false) -> Array[int]:
	var result: Array[int] = []
	for p in provinces:
		if p.owner == id and (not free_only or p.control == id):
			result.append(p.id)
	return result

func neighbors(at: int) -> Array:
	return terrain[at].neighbors

func bordering(a: int, b: int) -> bool:
	for i in lands(a):
		for j: int in neighbors(i):
			if provinces[j].owner == b:
				return true
	return false

func taken(a: int, b: int) -> int:
	var count := 0
	for p in provinces:
		if p.control == a and p.owner == b:
			count += 1
	return count

func strength(a: int, at: int = -1) -> int:
	var total := 0
	for unit in armies:
		if unit.owner == a and (at < 0 or unit.at == at):
			total += unit.size
	return total

func army(id: int) -> Dictionary:
	for unit in armies:
		if unit.id == id:
			return unit
	return {}

func taxes(i: int, advance: int = 0) -> int:
	var p := provinces[i]
	return 1 + floori(p.people / 600.0) + p.level + advance

func link_open(i: int,j: int) -> bool:
	var p := provinces[i]
	var q := provinces[j]
	return p.owner==p.control and q.owner==q.control and not war(p.owner,q.owner)

func route_info(i: int) -> Dictionary:
	var info := {"links":0,"open":0,"tolls":0}
	for link: Array in SILK:
		if i not in link: continue
		info.links+=1
		var j: int=link[1] if link[0]==i else link[0]
		if not link_open(i,j): continue
		info.open+=1
		var a: int=provinces[i].owner
		var b: int=provinces[j].owner
		info.tolls+=2 if a!=b and relation(a,b).trade else 1
	if info.open>=3: info.tolls+=3
	return info

func trading(a: int,b: int) -> bool:
	if not relation(a,b).trade or war(a,b): return false
	for i in lands(a,true):
		for j: int in neighbors(i):
			if provinces[j].owner==b and provinces[j].control==b: return true
	return false

func market(i: int,advance: int = 0) -> int:
	return 2*(provinces[i].level+advance) if terrain[i].type==1 else 0

func income(i: int, advance: int = 0) -> int:
	return taxes(i,advance)+market(i,advance)+route_info(i).tolls

func growth(i: int, advance: int = 0) -> int:
	var p := provinces[i]
	var level: int = p.level + advance
	var cap := 3200 + level * 1000
	var rate := 0.018 + level * (0.009 if terrain[i].type == 0 else 0.003)
	return maxi(0, mini(cap - p.herd, roundi(p.herd * rate) + 10 * level))

func price(i: int) -> int:
	return 18 + 10 * provinces[i].level

func totals(who: int) -> Dictionary:
	var s := {"people":0, "herd":0, "troops":strength(who), "income":0, "births":0,
		"upkeep":0, "food":0, "gold":0, "stock":0, "taxes":0, "trade":0,
		"markets":0, "silk":0, "deals":0, "fodder":0, "civil":0}
	for i in lands(who, true):
		var p := provinces[i]
		s.people += p.people
		s.herd += p.herd
		s.taxes+=taxes(i)
		s.markets+=market(i)
		s.silk+=route_info(i).tolls
		s.births += growth(i)
	for b in countries.size():
		if b!=who and countries[b].alive and trading(who,b): s.deals+=3
	for u in armies:
		if u.owner==who:
			s.upkeep+=upkeep(u)
			s.fodder+=fodder(u)
	s.trade=s.markets+s.silk+s.deals
	s.income=s.taxes+s.trade
	s.civil=ceili(s.people*0.036)
	s.food = s.civil+s.fodder
	s.gold = s.income - s.upkeep
	s.stock = s.births - s.food
	return s

func access(a: int, i: int) -> bool:
	var p := provinces[i]
	if p.owner == a or p.control == a:
		return true
	if p.control != p.owner:
		return ally(a,p.control) or (war(a,p.control) and (war(a,p.owner) or ally(a,p.owner)))
	return war(a,p.owner) or ally(a,p.owner)

func join_chance(a: int, b: int) -> int:
	return clampi(relation(a,b).score + countries[a].authority - 40, 5, 100)

# Every action uses the same preconditions, including the buttons and the AI.
func reason(a: int, action: String, target: int, dest: int = -1) -> String:
	if over or a < 0 or a >= countries.size() or not countries[a].alive:
		return "Партия завершена"
	var c := countries[a]
	if action=="merge":
		return "" if formations(a,target).size()>=2 else "В провинции нужно два своих отряда"
	if action in ["move","split"]:
		var unit := army(target)
		if unit.is_empty() or unit.owner != a:
			return "Выберите свою армию"
		if action=="split":
			return "" if unit.size>=2 else "В отряде один человек"
		if unit.left<=0: return "Все переходы уже использованы"
		if not neighbors(unit.at).has(float(dest)):
			return "Доступна только соседняя провинция"
		if not access(a,dest):
			return "Для прохода нужна война или союз"
		return ""
	if action in ["develop","recruit","foot"]:
		if target < 0 or target >= provinces.size():
			return "Выберите провинцию"
		var p := provinces[target]
		if p.owner != a or p.control != a:
			return "Нужна своя свободная провинция"
		if action == "develop" and p.level >= 10:
			return "Достигнут предел развития"
		if action in HIRE and p.people < HIRE[action] + 100:
			return "Нужно оставить минимум 100 жителей"
		if c.gold < (price(target) if action == "develop" else COST[action]):
			return "Недостаточно золота"
		return ""
	var b := target
	if b < 0 or b >= countries.size() or a == b or not countries[b].alive:
		return "Выберите другую державу"
	var r := relation(a,b)
	if action in ["white","cede","annex"]:
		if not war(a,b):
			return "Нет войны"
		var n := taken(a,b)
		if action == "annex" and n != lands(b).size():
			return "Необходимо занять все владения"
		if action == "cede" and (n == 0 or n == lands(b).size()):
			return "Нужна частичная оккупация"
		if action == "cede" and (n <= taken(b,a) or (strength(a) < strength(b) and n * 2 < lands(b).size())):
			return "Противник пока не уступит земли"
		if action == "white" and taken(b,a) > n and strength(b) >= strength(a) and not (a==0 and r.offer=="white"):
			return "Противник побеждает и не согласен"
		return ""
	if war(a,b):
		return "Идёт война"
	match action:
		"trade":
			if r.trade: return "Договор уже действует"
			if not bordering(a,b): return "Нужна общая граница"
			if r.score<10: return "Нужны отношения от +10"
		"cancel_trade":
			if not r.trade: return "Договора нет"
		"war":
			if r.ally: return "Сначала расторгните союз"
			if r.truce > turn: return "Перемирие ещё на %d сез." % (r.truce-turn)
		"gift":
			if r.score >= 100: return "Лучшие отношения"
			if r.gift == turn: return "Дар уже отправлен в этом сезоне"
			if c.gold < GIFT: return "Недостаточно золота"
		"ally":
			if r.ally: return "Союз уже заключён"
			if r.score < 40: return "Нужны отношения от +40"
			for i in countries.size():
				if (war(i,a) and ally(i,b)) or (war(i,b) and ally(i,a)):
					return "Союзник воюет с другой стороной"
		"break":
			if not r.ally: return "Нет союза"
		"join":
			if not countries[b].tribe or c.tribe: return "Нужно независимое племя"
			if not bordering(a,b): return "Нужна общая граница"
			if r.score < 45: return "Нужны отношения от +45"
			if r.attempt == turn: return "Уже предложено в этом сезоне"
			for i in countries.size():
				if war(i,b): return "Племя участвует в войне"
		_: return "Неизвестное действие"
	return ""

func act(a: int, action: String, target: int, dest: int = -1) -> bool:
	if reason(a,action,target,dest) != "":
		return false
	var c := countries[a]
	match action:
		"move":
			var u := army(target)
			var start: int=u.at
			u.at=dest
			u.left-=1
			steps.append({"from":start,"at":dest,"what":"move"})
			resolve_at(dest)
		"merge": merge(a,target)
		"split": split(target)
		"develop":
			c.gold -= price(target)
			provinces[target].level += 1
			if a == 0: note("%s — развитие до уровня %d." % [terrain[target].name, provinces[target].level], "self")
		"recruit","foot":
			c.gold -= COST[action]
			provinces[target].people -= HIRE[action]
			spawn(a,target,HIRE[action],HIRE[action] if action=="foot" else 0)
			if a==0:
				note("%s — набрано %s." % [terrain[target].name,"100 всадников" if action=="recruit" else "200 пехотинцев"],"self")
		_:
			diplomacy(a,target,action)
			if a!=0:
				var targets:=lands(target)
				steps.append({"what":action,"at":targets[0] if targets else -1,"other":target})
	if a!=0 and action in ["develop","recruit","foot"]:
		steps.append({"what":action,"at":target})
	return true

func diplomacy(a: int, b: int, action: String) -> void:
	var r := relation(a,b)
	var names := "%s и %s" % [countries[a].name, countries[b].name]
	match action:
		"trade","cancel_trade":
			r.trade=action=="trade"
			if r.offer=="trade": r.offer=""
			note(names+(" заключили торговый договор." if r.trade else " прекратили торговлю."),"dip",a==0 or b==0)
		"war":
			begin_war(a,b)
			for i in countries.size():
				if ally(i,b) and not ally(i,a) and not war(i,a) and i != a and relation(i,a).truce <= turn:
					begin_war(i,a)
		"gift":
			countries[a].gold -= GIFT
			r.gift = turn
			r.score = mini(100, r.score + 25)
			if a == 0 or b == 0: note("%s обмениваются дарами. Отношения %+d." % [names,r.score],"dip")
		"ally":
			r.ally = true
			r.offer = ""
			note(names + " заключили оборонительный союз.", "dip")
		"break":
			r.ally = false
			r.score = maxi(-100,r.score - 40)
			r.truce = turn + 2
			repatriate()
			note(names + " расторгли союз.", "dip")
		"join":
			r.attempt = turn
			if rng.randi_range(1,100) <= join_chance(a,b):
				for i in lands(b): transfer(i,a)
				authority(a,6)
				note("%s добровольно входит в состав державы «%s»." % [countries[b].name,countries[a].name],"dip")
				remove_country(b)
			else:
				r.score -= 10
				note("%s отклоняет предложение о присоединении." % countries[b].name,"dip")
		"white","cede","annex":
			var count := taken(a,b)
			for p in provinces:
				if p.owner == b and p.control == a:
					transfer(p.id, b if action == "white" else a)
				elif p.owner == a and p.control == b:
					p.control = a
			r.war = -1
			r.offer = ""
			r.score = -20
			r.truce = turn + 4
			if action == "white":
				note(names + " заключили белый мир.","dip")
			else:
				note("%s получает владения державы «%s» (%d)." % [countries[a].name,countries[b].name,count],"war",a==0 or b==0)
				authority(a,4)
				authority(b,-6)
			if lands(b).is_empty(): remove_country(b)
			repatriate()

func begin_war(a: int,b: int) -> void:
	var r := relation(a,b)
	r.trade = false
	r.war = turn
	r.offer = ""
	r.score = -90
	note("Началась война. %s против державы «%s»." % [countries[a].name,countries[b].name],"war",a==0 or b==0)

func transfer(i: int,a: int) -> void:
	provinces[i].owner = a
	provinces[i].control = a

func remove_country(b: int) -> void:
	countries[b].alive = false
	for i in countries.size():
		if i == b: continue
		var r := relation(i,b)
		r.war = -1
		r.ally = false
		r.trade = false
		r.offer = ""
	for p in provinces:
		if p.control == b: p.control = p.owner
	for unit in armies.duplicate():
		if unit.owner == b: armies.erase(unit)
	repatriate()
	note("%s прекращает существование." % countries[b].name,"war")

func repatriate() -> void:
	for unit in armies.duplicate():
		if not access(unit.owner,unit.at):
			var home := lands(unit.owner,true)
			if home.is_empty():
				armies.erase(unit)
			else:
				unit.at = home[0]
				unit.left = 0

# Resolve arrival before another formation or faction can move.
func resolve_at(i: int) -> void:
	var p := provinces[i]
	var sides: Array[int] = []
	for unit in armies:
		if unit.at == i and not sides.has(unit.owner): sides.append(unit.owner)
	if sides.is_empty(): return
	sides.sort()
	for id: int in [p.owner,p.control]:
		if id in sides:
			sides.erase(id)
			sides.push_front(id)
	for a in sides:
		if strength(a,i) == 0: continue
		for b in sides:
			if not war(a,b) or strength(b,i) == 0: continue
			battle(i,a,b)
			if strength(a,i) == 0: break
	for a in sides:
		if strength(a,i) == 0 or a == p.control: continue
		if a == p.owner or (ally(a,p.owner) and war(a,p.control)):
			p.control = p.owner
			note("%s вновь под властью державы «%s»." % [terrain[i].name,countries[p.owner].name],"war",p.owner==0)
		elif war(a,p.owner) and war(a,p.control):
			p.control = a
			note("%s занимает провинцию %s." % [countries[a].name,terrain[i].name],"war",a==0 or p.owner==0)

func losses(who: int, where: int, amount: int) -> void:
	for unit in armies.duplicate():
		if unit.owner != who or (where >= 0 and unit.at != where): continue
		var lost := mini(amount,unit.size)
		unit.foot -= roundi(float(unit.foot)*lost/unit.size)
		unit.size -= lost
		amount -= lost
		if unit.size == 0: armies.erase(unit)
		if amount <= 0: break

func battle(i: int, a: int, b: int) -> void:
	var defence := strength(a,i)
	var attack := strength(b,i)
	var bonus := 1.35 if terrain[i].type == 2 and provinces[i].control == a else 1.0
	var winner := a if defence * bonus >= attack else b
	var da := mini(defence-1,ceili(attack * 0.45 / bonus)) if winner == a else defence
	var db := mini(attack-1,ceili(defence * bonus * 0.45)) if winner == b else attack
	losses(a,i,da)
	losses(b,i,db)
	authority(winner,4)
	authority(b if winner == a else a,-5)
	note("Бой за %s. Победа — %s. Потери — %s %d, %s %d." % [
		terrain[i].name,countries[winner].name,countries[a].name,da,countries[b].name,db],"war",a==0 or b==0)

func economy(a: int) -> void:
	var c := countries[a]
	var s := totals(a)
	var free := lands(a,true)
	var crisis: bool = c.gold + s.gold < 0 or s.herd + s.stock < 0
	c.gold = maxi(0,c.gold + s.gold)
	# Food is pooled within free provinces. Charge each herd proportionally.
	var available: int = s.herd + s.births
	var due := mini(available,s.food)
	for i in free:
		var p := provinces[i]
		p.herd += growth(i)
		var share := roundi(float(p.herd) * due / available) if available else 0
		available -= p.herd
		due -= share
		p.herd -= share
		p.people = maxi(50, p.people - ceili(p.people * 0.055)) if crisis else mini(2300 + p.level * 550,p.people + ceili(p.people * 0.009))
	if crisis:
		authority(a,-8)
		losses(a,-1,ceili(s.troops * 0.2))
		if not c.crisis or a == 0:
			note("%s переживает кризис. Население и армия сокращаются." % c.name,"war",a==0)
	elif c.crisis:
		note("%s преодолело кризис." % c.name,"world")
	elif s.gold > 0 and s.stock > 0:
		authority(a,1)
	c.crisis = crisis

func secession(a: int) -> void:
	var c := countries[a]
	var free := lands(a,true)
	if turn % 4 != 3 or c.authority >= 30 or free.size() < 2 or c.get("split",-1) == turn: return
	if rng.randi_range(1,100) > (30-c.authority)*2: return
	var i := free[rng.randi_range(0,free.size()-1)]
	var id := countries.size()
	c.split = turn
	add_country("Племя «%s»" % terrain[i].name, Color.from_hsv(rng.randf(),0.33,0.81).to_html(false),3,true,35)
	transfer(i,id)
	repatriate()
	note("%s объявляет независимость. Авторитет хана слишком низок." % terrain[i].name,"war",a==0)

func advance() -> void:
	if over: return
	for a in range(1,countries.size()):
		faction_turn(a)
		if over: break
	end_season()

func faction_turn(a: int) -> void:
	steps.clear()
	if over or not countries[a].alive: return
	Policy.plan(self,a)
	Policy.treaties(self,a)

func end_season() -> void:
	steps.clear()
	for unit in armies: unit.left=speed(unit)
	for a in countries.size():
		if countries[a].alive:
			economy(a)
			secession(a)
	turn += 1
	if over:
		note("Утрачены все владения Казахского ханства.","war",true)
	else:
		note("Казна — %s золота. Владения ханства — %d пров." % [countries[0].gold,lands(0).size()],"season")

func front_page() -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for entry in history:
		if entry.t < turn-1: break
		if entry.get("important",false) or (entry.t==turn and entry.tag!="season"):
			items.append(entry)
			if items.size()==2: return items
	for entry in history:
		if items.size()==2: break
		if entry not in items: items.append(entry)
	return items

func snapshot() -> Dictionary:
	return {"schema":SAVE_VERSION,"turn":turn,"next_id":next_id,"rng":str(rng.state),
		"countries":countries,"provinces":provinces,"armies":armies,"pairs":pairs,"history":history}

func save(path: String = SAVE) -> bool:
	var file := FileAccess.open(path + ".tmp",FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(snapshot()))
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	return ok and DirAccess.rename_absolute(path+".tmp",path) == OK

# JSON numbers are doubles. Restore integer fields and validate a new world
# before swapping it into the active game.
static func _integers(d: Dictionary) -> void:
	for k: String in d:
		if d[k] is float: d[k] = int(d[k])

static func read(path: String = SAVE) -> World:
	if not FileAccess.file_exists(path): return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary: return null
	var data: Dictionary = json.data
	if (data.get("schema") != 1 and data.get("schema") != SAVE_VERSION) or not data.get("rng") is String or not data.rng.is_valid_int(): return null
	if not data.get("pairs") is Dictionary or not data.get("turn") is float or not data.get("next_id") is float: return null
	var w := World.new()
	# V1 only had cavalry. Discard unexecuted simultaneous orders without
	# moving any units or changing the counts from the old save.
	if data.schema==1:
		if not data.get("armies") is Array: return null
		for u: Variant in data.armies:
			if not u is Dictionary: return null
			u.erase("to")
			u.foot=0
			u.left=2
		for r: Variant in data.pairs.values():
			if not r is Dictionary: return null
			r.trade=false
	var fields := {"countries":["name","color","kind","tribe","gold","authority","alive","crisis"],
		"provinces":["owner","control","people","herd","level","id"],
		"armies":["owner","at","size","foot","left","id"],"history":["msg","tag","t"]}
	for k: String in fields:
		if not data.get(k) is Array: return null
		for row: Variant in data[k]:
			if not row is Dictionary or not row.has_all(fields[k]): return null
			_integers(row)
			for field: String in fields[k]:
				if field in ["msg","tag","name","color"]:
					if not row[field] is String: return null
				elif field in ["tribe","alive","crisis"]:
					if not row[field] is bool: return null
				elif not row[field] is int: return null
		w.get(k).assign(data[k])
	if w.provinces.size() != w.terrain.size() or w.countries.is_empty(): return null
	w.pairs = data.pairs
	for a in w.countries.size():
		var c := w.countries[a]
		if c.gold < 0 or c.kind < 0 or c.kind >= TEMPER.size() or c.authority < 0 or c.authority > 100: return null
		if c.alive == w.lands(a).is_empty(): return null
		for b in a:
			var r: Variant = w.pairs.get(w.key(a,b))
			if not r is Dictionary: return null
			_integers(r)
			for k: String in ["score","war","truce","gift","attempt","asked"]:
				if not r.get(k) is int: return null
			if not r.get("trade") is bool or not r.get("ally") is bool or not r.get("offer") is String: return null
	for i in w.provinces.size():
		var p := w.provinces[i]
		if p.id != i or p.people < 0 or p.herd < 0 or p.level < 1 or p.level > 10: return null
		for a: int in [p.owner,p.control]:
			if a < 0 or a >= w.countries.size() or not w.countries[a].alive: return null
	for unit in w.armies:
		if unit.owner < 0 or unit.owner >= w.countries.size() or not w.countries[unit.owner].alive: return null
		if unit.at < 0 or unit.at >= w.provinces.size() or unit.size <= 0: return null
		if unit.foot<0 or unit.foot>unit.size or unit.left<0 or unit.left>speed(unit): return null
	w.turn = int(data.turn)
	w.next_id = int(data.next_id)
	w.rng.state = int(data.rng)
	if data.schema==1: w.note("Старая партия загружена. Отложенные приказы отменены, войска считаются конницей.","self")
	return w
