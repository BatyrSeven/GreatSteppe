extends RefCounted
## One offer per field contact. Only commit consumes randomness. Animation,
## tactical previews and report toggles all read the same completed roll.
const Count=preload("res://valley/counts.gd")
const MORALE:=15
const WOUND:=30
const DEATH:=5
const REST:=2
var candidates: Array[Dictionary]=[]
var rival: Dictionary={}
var incoming:=false
var outnumbered:=false
var result: Dictionary={}
var morale: int:
	get: return result.get("morale",0)

static func fighter(title: String,skill: int,portrait: int) -> Dictionary:
	return {"name":title,"skill":skill,"portrait":portrait,"id":-1}

static func health(person: Dictionary,season: int) -> String:
	if person.get("dead",false): return "Погиб"
	var left: int=person.get("ready",0)-season
	if left>0: return "Ранен   ·   ещё "+Count.say(left,Count.SEASONS)
	return ""

static func status(person: Dictionary,season: int) -> String:
	var condition:=health(person,season)
	if condition: return condition
	if person.get("last_duel",-1)==season: return "Уже выступал в сезоне"
	return ""

func _init(leader: Dictionary,champions: Array[Dictionary],enemy: Dictionary,substitute: Dictionary,season: int,superior: bool) -> void:
	if leader.id>=0: candidates.append(leader)
	candidates.append_array(champions)
	outnumbered=superior
	var available:=status(enemy,season).is_empty()
	var alternate:=status(substitute,season).is_empty()
	if alternate and (not available or season%2==1):
		rival=substitute
	elif available:
		rival=enemy
	incoming=season%2==1 and not outnumbered and not rival.is_empty() and first_ready(season)>=0

func first_ready(season: int) -> int:
	for i in candidates.size():
		if not status(candidates[i],season): return i
	return -1

static func rating(person: Dictionary) -> int:
	return 8*person.skill+5*person.get("level",0)+mini(12,3*person.get("duel_wins",0))

func chance(index: int) -> int:
	return clampi(50+rating(candidates[index])-rating(rival),15,85)

func decline() -> void:
	if not result.is_empty() or not incoming: return
	result={"text":"Вызов отклонён. Боевой дух не изменился."}

func commit(index: int,season: int,rng: RandomNumberGenerator) -> bool:
	if not result.is_empty() or rival.is_empty() or index<0 or index>=candidates.size(): return false
	var person:=candidates[index]
	if status(person,season) or status(rival,season): return false
	var odds:=chance(index)
	if not incoming and (outnumbered or odds>70):
		var reason:="слишком велик перевес войск" if outnumbered else "слишком велик перевес в мастерстве"
		result={"text":"%s отклонил вызов — %s."%[rival.name,reason]}
		return true
	var won:=rng.randi_range(1,100)<=odds
	var roll:=rng.randi_range(1,100)
	var winner:=person if won else rival
	var loser:=rival if won else person
	winner.duel_wins=winner.get("duel_wins",0)+1
	winner.last_duel=season
	loser.last_duel=season
	var consequence: String=loser.name+" уступил"
	if roll<=DEATH:
		loser.dead=true
		consequence=loser.name+" погиб"
	elif roll<=DEATH+WOUND:
		loser.ready=season+REST
		consequence=loser.name+" ранен на 2 сезона"
	var effect:=MORALE if won else -MORALE
	result={"won":won,"morale":effect,"odds":odds,"name":person.name,"winner":winner.name,
		"lost":loser.name,"unfit":roll<=DEATH+WOUND,"consequence":consequence,
		"text":"%s победил. %s. Боевой дух   ·   наши %+d %%, противник %+d %%."%[winner.name,consequence,effect,-effect]}
	return true
