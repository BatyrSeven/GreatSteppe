extends RefCounted
## A character belongs to the campaign. A field formation stores only their id.
## The duty officer stays with the banner when a general takes or leaves command.
const Duel=preload("res://valley/duel.gd")
const NONE:=-1
var champions: Array[Dictionary]=[Duel.fighter("Барыс",4,6),Duel.fighter("Сункар",3,7)]
var rival_champion:=Duel.fighter("Рустам",4,8)
enum { RIDER, SIEGE, STEWARD }
const PROFILES:=[
	{"name":"Айбар","army":"Войско Айбара","trait":"Степной всадник","effect":"+10 % к силе конницы",
		"art":2,"skill":5,"fame":64,"loyalty":83,"portrait":0},
	{"name":"Сырым","army":"Войско Сырыма","trait":"Знаток крепостей","effect":"+15 % к силе при штурме",
		"art":3,"skill":3,"fame":70,"loyalty":76,"portrait":1},
	{"name":"Ермек","army":"Войско Ермека","trait":"Берегущий людей","effect":"−15 % к потерям",
		"art":1,"skill":4,"fame":55,"loyalty":92,"portrait":2}]
const OFFICERS:=["Асан","Мирас","Арман","Канат","Кайрат","Аман","Дархан","Ораз","Серик","Болат","Жанат","Самат","Есен","Талгат","Акжол","Сапар"]
const RANK:=["I","II","III"]
const MAX_XP:=200
var people: Array[Dictionary]=[]
# City id to general. Councils without an appointment keep their own captain.
var posts: Dictionary={}

func _init() -> void:
	for id in PROFILES.size():
		var hero: Dictionary=PROFILES[id].duplicate()
		hero.merge({"id":id,"xp":0,"battles":0,"wins":0,"last_battle":-1,"level":0})
		people.append(hero)

static func officer(serial: int,foreign: bool) -> Dictionary:
	var title: String=OFFICERS[(serial-1)%OFFICERS.size()]
	if foreign and serial==2: title="Мансур"
	return Duel.fighter(title,4 if foreign else 3,4 if foreign else 3)

static func chief(site: int) -> Dictionary:
	return Duel.fighter({6:"Бекзат",9:"Олжас",10:"Арыстан"}[site],3,5 if site==6 else 3)

func leading(unit: Dictionary) -> Dictionary:
	var id: int=unit.get("leader",NONE)
	return people[id] if id!=NONE else unit.captain

static func assigned_to(forces: Dictionary,id: int) -> int:
	if id!=NONE:
		for unit: Dictionary in forces.values():
			if unit.get("leader",NONE)==id: return unit.id
	return NONE

func post_of(id: int) -> int:
	var town: Variant=posts.find_key(id)
	return NONE if town==null else town

func unavailable(forces: Dictionary,id: int,season: int) -> String:
	if id==NONE: return ""
	if id<0 or id>=people.size(): return "Неизвестный полководец"
	var health:=Duel.health(people[id],season)
	if health: return health
	if post_of(id)!=NONE: return "Назначен наместником"
	if assigned_to(forces,id)!=NONE: return "Уже командует войском"
	if people[id].last_battle==season: return "Будет доступен в следующем сезоне"
	return ""

func record(id: int,won: bool,season: int) -> Dictionary:
	if id==NONE: return {}
	var hero:=people[id]
	var old_level: int=hero.level
	var before: int=hero.xp
	hero.last_battle=season
	hero.battles+=1
	hero.wins+=int(won)
	hero.xp=mini(MAX_XP,before+(60 if won else 30))
	hero.level=floori(hero.xp/100.)
	hero.art=PROFILES[id].art+hero.level
	hero.fame=clampi(hero.fame+(3 if won else -2),0,100)
	return {"name":hero.name,"xp":hero.xp-before,"promoted":hero.level>old_level,"level":hero.level}

static func progress(gain: Dictionary) -> String:
	if gain.is_empty(): return ""
	var desc: String=gain.name+"   +%d опыта"%gain.xp if gain.xp else gain.name+"   ·   высший уровень"
	if gain.promoted: desc+="   ·   Ветеран "+RANK[gain.level]
	return desc

static func bonus(hero: Dictionary,siege: bool) -> String:
	if hero.is_empty() or hero.id==NONE: return ""
	var text: String="Сила +%d %%"%(2*hero.art)
	if hero.id==RIDER: text+="  ·  конница +10 %"
	if hero.id==SIEGE and siege: text+="  ·  штурм +15 %"
	var reduction:=saved(hero)
	if reduction: text+="  ·  потери −%d %%"%reduction
	return text

static func saved(hero: Dictionary) -> int:
	if hero.is_empty() or hero.id==NONE: return 0
	return (15 if hero.id==STEWARD else 0)+hero.level*5

static func strength(side: Dictionary,tactic_power: int,siege: bool) -> int:
	var base: int=side.count*tactic_power
	var hero: Dictionary=side.commander
	if hero.is_empty() or hero.id==NONE: return base
	var extra: int=side.count*2*hero.art
	if hero.id==RIDER: extra+=side.horse*10
	if hero.id==SIEGE and siege: extra+=side.count*15
	return base+roundi(extra*tactic_power/100.)
