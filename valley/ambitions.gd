extends RefCounted
## Two optional ways to remember a reign. Both records advance even if the
## player hides the objective. Never infer a previous winter from a forecast.
const World=preload("res://valley/geography.gd")
const CAMP:=9
const CITY:=6
const BOZTAU:=10
const CLANS:=[BOZTAU,27,28,29,30,31,32]
const OATH:=1
const TRADE:=2
const ROLE:=3
const NAMES:=["Свободный поход","Союз кочевий","Дорога городов","Цель правления"]
const PLEDGES:=3
const TRUST:=55
const LEVEL:=6
const LINKS:=3
const TERM:=8
const YEAR:=4
var chosen:=0
var pending:=0
var earned: Dictionary={}
var since: Dictionary={}
var streak:=0
var best:=0
var issue:=""
var began:=0
var battles:=0
var wins:=0
var killed:=0
var losses:=0
var trade_income:=0
var hunger:=0
var winters:=0
var peak:=3000

func continue_reign() -> void:
	if pending:
		pending=0
		chosen=0

func track(m: RefCounted,id: int) -> bool:
	if m.ending or m.encounter or m.meetings or m.realm.defeated or m.court.pending or pending: return false
	if id<0 or id>ROLE or id in earned or chosen==id: return false
	if id and (id==ROLE)!=m.politics.personal: return false
	chosen=id
	m.note("Цель похода — "+(m.politics.title_of_goal() if id==ROLE else NAMES[id])+".")
	return true

static func trusted(m: RefCounted,id: int) -> bool:
	var r: RefCounted=m.realm
	if not r.controls(id): return false
	var actor: Variant=r.clan if id==BOZTAU else r.lands.seats[id]
	return not actor.coerced and actor.loyalty>=TRUST

static func affiliated(m: RefCounted,id: int) -> int:
	return m.realm.clan.joining_turn if id==BOZTAU else m.realm.lands.seats[id].pledged

static func city(m: RefCounted) -> int:
	var strongest:=-1
	var level:=0
	for id: int in [CITY]+World.CAPITALS:
		if not m.realm.controls(id) or id in m.realm.lands.holds or m.realm.deserted(id): continue
		var n: int=m.realm.level if id==CITY else m.realm.lands.seats[id].level
		if n>level:
			strongest=id
			level=n
	return strongest

static func rank(m: RefCounted,id: int) -> int:
	if id==CITY: return m.realm.level
	return m.realm.lands.seats[id].level if id>=0 else 0

static func roads(q: Dictionary) -> int:
	var open:=0
	for leg: Dictionary in q.get("links",[]):
		if leg.amount>0: open+=1
	return open

static func obstacle(m: RefCounted,q: Dictionary) -> String:
	if m.realm.lost_camp: return "Утрачена ханская ставка"
	var seat:=city(m)
	if seat<0: return "Нет свободного города"
	if rank(m,seat)<LEVEL: return "Нужен город шестого уровня"
	if q.crisis: return "Сорвано снабжение   ·   F3"
	if not q.freight.open: return q.freight.reason
	if roads(q)<LINKS: return "Открыто договоров   %d / %d   ·   F7"%[roads(q),LINKS]
	return ""

func cohort(m: RefCounted) -> Array:
	# Once the council has met we can still read the election date in accession.
	var date: int=m.court.next_spring
	if m.court.pending: date=m.season
	elif m.court.decisions and m.season<=m.court.accession+YEAR: date=m.court.accession
	var kept: Array=[]
	for id: int in CLANS:
		if not trusted(m,id): continue
		if since.get(id,m.season)<=date-YEAR and affiliated(m,id)<=date-YEAR: kept.append(id)
	return kept

func crown(m: RefCounted) -> void:
	# Dissent during the vote breaks the streak even if a subsequent gift helps.
	for id: int in CLANS:
		if not trusted(m,id): since.erase(id)

func battle(report: Dictionary) -> void:
	battles+=1
	wins+=int(report.won)
	killed+=int(report.theirs.dead)
	losses+=int(report.ours.dead)

func totals(m: RefCounted) -> Dictionary:
	return {"season":m.season,"ruler":m.court.ruler,"people":m.realm.total(m.realm.population),
		"gold":m.realm.gold,"herd":m.realm.total(m.realm.livestock),"troops":m.total(),
		"battles":battles,"wins":wins,"losses":losses,"killed":killed,"trade":trade_income,"hunger":hunger,
		"winters":winters,"peak":peak,"elections":m.court.decisions}

func award(m: RefCounted,id: int) -> void:
	if earned.has(id): return
	var summary:=totals(m)
	# The local head can change independently of the court. The chronicle
	# must credit the player character who reached this goal.
	if m.politics.active: summary.holder=m.politics.leader(m,m.politics.office)
	summary["clans"]=cohort(m) if id==OATH else []
	summary["city"]=city(m) if id==TRADE else -1
	earned[id]=summary
	if chosen==id: pending=id
	var name: String=m.politics.title_of_goal() if id==ROLE else NAMES[id]
	m.note("Достигнута цель «"+name+"». Итоги в летописи.")

func settle(m: RefCounted) -> void:
	# A supply loss happens after a real settlement. Capture in battle
	# interrupts the turn before settlement and never reaches this method.
	var q: Dictionary=m.previous_budget
	trade_income+=int(q.trade)
	hunger+=int(q.crisis)
	if m.realm.defeated: return
	winters+=int(m.season%4==0)
	peak=maxi(peak,m.realm.total(m.realm.population))
	if m.politics.personal:
		if m.politics.won==m.season: award(m,ROLE)
		return
	for id: int in CLANS:
		if trusted(m,id):
			since[id]=maxi(since.get(id,m.season-1),affiliated(m,id))
		else: since.erase(id)
	if m.court.decisions>0 and m.season==m.court.accession+YEAR and cohort(m).size()>=PLEDGES:
		award(m,OATH)
	issue=obstacle(m,q)
	streak=0 if issue else streak+1
	best=maxi(streak,best)
	if streak>=TERM: award(m,TRADE)
