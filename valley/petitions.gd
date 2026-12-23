extends RefCounted
## One visitor at a time. The save contains only named choices and numbers.
## No story evaluates expressions, reads a file path or sets arbitrary properties.
const World=preload("res://valley/geography.gd")
const Grazing=preload("res://valley/grazing.gd")
const Markets=preload("res://valley/markets.gd")
const Unions=preload("res://valley/unions.gd")
const CAMP:=9
const CITY:=6
const KEEP:=24
const REST:=32
const TRIGGERS:=["home","travel","trade","escorted","autumn","sheltered","worn","prosperous",
	"poor","hungry","prisoners","missing","newhan","clan","unrest","union","contact","partner",
	"blocked","city","occupied","follow","family","governor"]
const NAMES:={"gold":"Казна","herd":"Скот","authority":"Авторитет","people":"Жители",
	"missing":"Наши в плену","prisoners":"Пленные","grass":"Корм","shelter":"Защита от мороза",
	"standing":"Отношения","loyalty":"Верность","tension":"Спор","camp":"Скот ставки",
	"home":"В ставку","delay":"Срок мира"}
static var nodes: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://valley/petitions.json"))
static var ru: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://valley/petitions.ru.json"))
var seed:=0
var next_at:=1
var current: Dictionary={}
var follow: Dictionary={}
var last: Dictionary={}
var history: Array=[]
var gold_delta:=0
var wind_plot:=-1
var wind_until:=-1

static func validate_graph() -> String:
	var reached: Dictionary={}
	var size:=0
	for id: String in nodes:
		var node: Dictionary=nodes[id]
		if node.trigger not in TRIGGERS or node.choices.size()!=2: return "Invalid trigger or choice count in "+id
		if node.trigger!="follow":
			if node.priority<1: return "Invalid priority "+id
			reached[id]=true
		var fields:=["title","voice","body"]
		var keys: Dictionary={}
		for c: Dictionary in node.choices:
			if not c.id or c.id in keys: return "Duplicate option "+id
			keys[c.id]=true
			if c.when not in ["","clear"] or not c.effect: return "Missing effect "+id
			for k: String in c.effect:
				var v: Variant=c.effect[k]
				if k not in NAMES or not (v is float or v is int) or v==0 or int(v)!=v: return "Invalid effect "+k
			if c.next:
				if node.trigger=="follow" or c.next not in nodes or nodes[c.next].trigger!="follow" or c.delay<1 or c.delay>8 or int(c.delay)!=c.delay: return "Broken link "+id
				reached[c.next]=true
			elif c.delay!=0: return "Missing link "+id
			fields.append_array([c.id+".choice",c.id+".reply"])
		for key: String in fields:
			var line: String=ru.get(id+"."+key,"")
			if line.strip_edges().is_empty() or line.replace("{site}","").contains("{"): return "Missing text "+id+"."+key
			size+=1
	if size!=ru.size() or reached.size()!=nodes.size() or not nodes: return "Unreachable story"
	return ""

static func line(id: String,part: String,site: int) -> String:
	return ru[id+"."+part].replace("{site}",Markets.name_of(site))

static func choice(id: String,key: String) -> Dictionary:
	if id in nodes:
		for c: Dictionary in nodes[id].choices:
			if c.id==key: return c
	return {}

static func legal_site(id: String,site: int) -> bool:
	if not id in nodes: return false
	match nodes[id].trigger:
		"clan","unrest","union","family": return site in World.KIN
		"governor": return site in World.CAPITALS
		"city","occupied": return site==CITY or site in World.CAPITALS
		"partner","contact","blocked": return site in World.CAPITALS or site in World.KIN
		"follow":
			if id=="mill": return site==CITY or site in World.CAPITALS
			if id=="warehouse": return site in World.CAPITALS or site in World.KIN
	return site==CAMP

static func field(m: RefCounted) -> int:
	var r: RefCounted=m.realm
	if r.lost_camp or r.packed: return -1
	var plot: int=r.pasture(r.camp)
	return plot if r.can_graze(plot) else -1

func sheltered(plot: int,season: int) -> bool:
	return plot>=0 and wind_plot==plot and wind_until==season and season%4==3

func candidates(m: RefCounted,trigger: String,plot: int) -> Array:
	var r: RefCounted=m.realm
	var b: Dictionary=m.previous_budget
	var pool: Array=[]
	if m.politics.local:
		var office: int=m.politics.office
		if trigger in ["family","governor"]:
			if r.controls(office) and not r.lands.holds.has(office) and (office in World.KIN)==(trigger=="family"): pool.append(office)
			return pool
		if trigger not in ["partner","blocked"]: return []
	elif trigger in ["family","governor"]: return []
	match trigger:
		"clan","unrest","union":
			for id: int in World.KIN:
				if not r.controls(id): continue
				if trigger=="unrest" and r.lands.seats[id].loyalty>=40: continue
				if trigger=="union" and not r.lands.unions.has(World.info[id].zone): continue
				pool.append(id)
		"contact","partner","blocked":
			for s: Dictionary in r.lands.seats.values():
				if not s.known or s.attached or s.war or s.occupied: continue
				if trigger!="contact" and not s.trade: continue
				if trigger=="blocked" and r.lands.markets.quote(m,s.id).blocked_by<0: continue
				pool.append(s.id)
		"city","occupied":
			for id: int in [CITY]+World.CAPITALS:
				if r.controls(id) and r.lands.holds.has(id)==(trigger=="occupied"): pool.append(id)
		_:
			if r.lost_camp: return []
			var ok:=false
			match trigger:
				"home": ok=not r.packed
				"travel": ok=r.packed
				"trade": ok=b.get("trade",0)>0
				"escorted": ok=b.get("freight",{}).get("fee",0)>0
				"autumn": ok=m.season%4==2 and plot>=0 and not Grazing.shelter(plot)
				"sheltered": ok=m.season%4==3 and plot>=0 and (Grazing.shelter(plot) or sheltered(plot,m.season)) and m.forage[plot]>=1100
				"worn": ok=plot>=0 and m.forage[plot]*2<Grazing.capacity[plot]
				"poor": ok=r.gold<30
				"prosperous": ok=r.livestock[CAMP]>6500
				"hungry":
					for site: Dictionary in b.get("sites",[]):
						if site.id==CAMP and site.shortage>0: ok=true
				"prisoners": ok=r.prisoners>=20
				"missing": ok=r.missing>=10
				"newhan": ok=m.court.decisions>0 and m.season-m.court.accession<=3
			if ok: pool.append(CAMP)
	return pool

func issue(m: RefCounted,id: String,site: int) -> void:
	var plot:=field(m) if nodes[id].trigger in ["worn","autumn","sheltered"] else -1
	var expires: int=m.season if nodes[id].trigger in ["autumn","sheltered","travel","occupied"] else m.season+1
	current={"id":id,"site":site,"opened":m.season,"expires":expires,"plot":plot}
	last[id]=m.season
	next_at=m.season+3+(seed+m.season)%3

func turn(m: RefCounted) -> void:
	if m.season>wind_until:
		wind_plot=-1
		wind_until=-1
	if current and current.expires<m.season: current={}
	if m.realm.defeated or current or m.court.pending: return
	if follow:
		if m.season>=follow.due:
			issue(m,follow.id,follow.site)
			follow={}
		return
	if m.season<next_at: return
	# A separate stream keeps duels and oaths independent from the text graph.
	var gen:=RandomNumberGenerator.new()
	gen.seed=seed*1000003+m.season
	var plot:=field(m)
	var best:=-1
	var selected:=""
	var site:=-1
	for id: String in nodes:
		var node: Dictionary=nodes[id]
		if node.trigger=="follow" or m.season-last.get(id,-REST)<REST: continue
		var pool:=candidates(m,node.trigger,plot)
		if not pool: continue
		var score:=int(node.priority)*3+gen.randi_range(0,10)
		if score>best:
			selected=id
			best=score
			site=pool[gen.randi_range(0,pool.size()-1)]
	if selected: issue(m,selected,site)

func problem(m: RefCounted,c: Dictionary) -> String:
	if not current or current.expires<m.season or not c: return "Просьба закрыта"
	if m.ending or m.encounter or m.meetings or m.court.pending or m.realm.defeated: return "Завершите текущее действие"
	var id: String=current.id
	var site: int=current.site
	var r: RefCounted=m.realm
	var trigger: String=nodes[id].trigger
	if not legal_site(id,site): return "Место недоступно"
	if trigger in ["family","governor"] and (not m.politics.local or m.politics.office!=site): return "Решает глава владения"
	if trigger in ["contact","partner","blocked"] or id=="warehouse":
		var seat: Dictionary=r.lands.seats[site]
		if not seat.known or seat.war or seat.occupied or seat.attached: return "Послы покинули совет"
		if trigger!="contact" and not seat.trade: return "Торговый договор расторгнут"
		if c.when=="clear" and r.lands.markets.quote(m,site).amount<=0: return "Путь ещё закрыт  ·  F7"
		if trigger=="blocked" and r.lands.markets.quote(m,site).blocked_by<0: return "Дорога уже свободна"
	elif not r.controls(site): return "Поселение больше не в ханстве"
	elif r.lands.holds.has(site)!=(trigger=="occupied"): return "В городе сменилось знамя"
	if trigger=="travel" and not r.packed: return "Орда разбила лагерь"
	if current.plot>=0 and current.plot!=field(m): return "Ставка ушла с этого пастбища"
	if trigger=="union" and not World.info[site].zone in r.lands.unions: return "Совет распущен"
	var e: Dictionary=c.effect
	if (e.has("camp") or e.has("home")) and r.lost_camp: return "Утрачена ставка"
	if e.has("delay") and r.lands.holds[site].due>=m.season+2: return "Уже дан полный срок"
	if r.gold+e.get("gold",0)<0: return "Нужно %d золота"%(-e.gold)
	if r.authority+e.get("authority",0)<0: return "Недостаточно авторитета"
	if r.livestock[site]+e.get("herd",0)<0 or r.livestock[CAMP]+e.get("camp",0)<0: return "Не хватает скота"
	if r.population[site]+e.get("people",0)<0: return "В городе мало жителей"
	if r.prisoners+e.get("prisoners",0)<0: return "Не хватает пленных"
	if r.missing+e.get("missing",0)<0: return "Люди уже вернулись"
	if e.has("grass") and m.forage[current.plot]+e.grass<0: return "Пастбище истощено"
	return ""

func amounts(m: RefCounted,c: Dictionary) -> Dictionary:
	var r: RefCounted=m.realm
	var s: Dictionary=r.lands.seats.get(current.site,{})
	var changes: Dictionary={}
	for k: String in c.effect:
		var n:=int(c.effect[k])
		match k:
			"authority": n=mini(n,100-r.authority)
			"grass": n=mini(n,Grazing.capacity[current.plot]-m.forage[current.plot])
			"standing": n=clampi(n,-100-s.standing,100-s.standing)
			"loyalty": n=mini(n,100-s.loyalty)
			"tension":
				var group: Dictionary=r.lands.unions.get(World.info[current.site].zone,{})
				var t: int=group.get("tension",0)
				n=clampi(n,-t,100-t)
		changes[k]=n
	return changes

static func summary(changes: Dictionary) -> String:
	var parts:=PackedStringArray()
	for k: String in changes:
		if k=="shelter": parts.append("Укрытие на зиму")
		elif k=="delay": parts.append("Ещё один сезон")
		else: parts.append("%s %+d"%[NAMES[k],changes[k]])
	return "   ·   ".join(parts)

func answer(m: RefCounted,id: String,opened: int,key: String) -> bool:
	if not current or current.id!=id or current.opened!=opened: return false
	var c:=choice(id,key)
	if problem(m,c): return false
	var r: RefCounted=m.realm
	var site: int=current.site
	var applied:=amounts(m,c)
	for k: String in applied:
		var n: int=applied[k]
		match k:
			"gold":
				r.gold+=n
				gold_delta+=n
			"authority": r.authority+=n
			"people": r.population[site]+=n
			"herd": r.livestock[site]+=n
			"home": r.population[CAMP]+=n
			"camp": r.livestock[CAMP]+=n
			"prisoners": r.prisoners+=n
			"missing": r.missing+=n
			"grass": m.forage[current.plot]+=n
			"shelter":
				wind_plot=current.plot
				wind_until=m.season+1
			"delay": r.lands.holds[site].due+=n
			"standing": r.lands.seats[site].standing+=n
			"loyalty":
				r.lands.seats[site].loyalty+=n
				if site in World.KIN: r.lands.vigil(m,site,line(id,"title",site))
			"tension": Unions.adjust(m,World.info[site].zone,0,n)
	if c.next: follow={"id":c.next,"site":site,"due":m.season+int(c.delay)}
	history.push_front({"id":id,"choice":key,"site":site,"season":m.season,"applied":applied})
	if history.size()>KEEP: history.pop_back()
	current={}
	m.politics.reconcile(m,line(id,"title",site))
	m.measure()
	m.note(line(id,"title",site)+". "+summary(applied)+".")
	return true
