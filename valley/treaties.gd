extends RefCounted
## A season counts from its opening. All expiry dates are exclusive.
const Homes=preload("res://valley/households.gd")
enum { WHITE, TRIBUTE, VASSAL, ANNEX }
const TERMS:=["Белый мир","Дань","Вассалитет","Присоединение"]
const GIFT:=16
const LENGTH:=4
const PAYMENTS:=[0,5,3,0]
const LEVY:=24
var standing:=10
var pass_until:=-1
var alliance_until:=-1
var last_gift:=-1
var last_levy:=-4
var status:=WHITE
var trade:=false
var deliveries:=0
var spent:=0
var governor:=""

func remaining(turn: int) -> int:
	return maxi(0,maxi(pass_until,alliance_until)-turn)

func active(turn: int) -> bool:
	return status==VASSAL or remaining(turn)>0

func allied(turn: int) -> bool:
	return status==VASSAL or alliance_until>turn

func relation(change: int) -> void:
	standing=clampi(standing+change,-100,100)

func busy(m: RefCounted) -> bool:
	return m.encounter!=null or m.ending or m.realm.defeated or not m.meetings.is_empty()

func error(m: RefCounted,action: String) -> String:
	var r: Homes=m.realm
	if busy(m): return "Сначала завершите действие"
	if r.owned: return "Округ уже в ханстве"
	if m.war: return "Сначала заключите мир"
	match action:
		"war": return ""
		"gift":
			if last_gift==m.season: return "Дар уже вручён в этом сезоне"
			if standing>=100: return "Отношения уже наивысшие"
			if r.gold<GIFT: return "Нужно 16 золота"
		"pass":
			if standing<0: return "Отношения ниже нуля"
			if status==VASSAL: return "Проход вассала бессрочный"
			if remaining(m.season)>1: return "Договор можно продлить в его последний сезон"
		"revoke":
			if status==VASSAL: return "Проход входит в условия вассалитета"
			if not active(m.season): return "Проход уже закрыт"
		"trade":
			if trade: return "Договор уже заключён"
			if standing<10: return "Нужны отношения от +10"
			if r.lost_camp or not m.road: return "Нет общего пути"
		"cancel":
			if not trade: return "Нет договора"
		"alliance":
			if standing<40: return "Нужны отношения от +40"
			if status==VASSAL: return "Вассал уже обязан помогать"
			if alliance_until>m.season+1: return "Союз пока действует"
		"levy":
			if not allied(m.season): return "Нужен союз или вассалитет"
			if status!=VASSAL and not r.under_attack: return "Союзники помогают при нападении"
			if last_levy+4>m.season: return "Новое ополчение — "+m.calendar(last_levy+4).to_lower()
			if r.city_treasury<LEVY: return "В казне Аккалы меньше 24 золота"
			if r.population[Homes.CITY]<300: return "Должно остаться 100 жителей"
		"union":
			if standing<85: return "Нужны отношения от +85"
			if r.authority<60: return "Нужно 60 авторитета"
			if not trade or deliveries<4: return "Нужны договор и четыре совместные доставки"
		_: return "Неизвестный договор"
	return ""

func revoke(m: RefCounted) -> void:
	alliance_until=-1
	pass_until=-1
	m.end_lease()

func declare(m: RefCounted) -> void:
	if m.realm.owned or m.war: return
	status=WHITE
	m.freight.cancel(m,true)
	trade=false
	deliveries=0
	relation(-40)
	revoke(m)
	m.war=true
	m.note("Война с Аккалой. Договоры отменены.")
	m.sync_access()

func act(m: RefCounted,action: String) -> bool:
	var reason:=error(m,action)
	if reason:
		m.message=reason
		return false
	var r: Homes=m.realm
	match action:
		"gift":
			r.gold-=GIFT
			r.city_treasury+=GIFT
			spent+=GIFT
			last_gift=m.season
			relation(25)
			m.note("Дар Аккале. Казна −16. Отношения %+d."%standing)
		"pass":
			pass_until=m.season+LENGTH
			m.note("Проход открыт по %s включительно."%m.calendar(pass_until-1).to_lower())
		"alliance":
			alliance_until=m.season+LENGTH
			m.note("Оборонительный союз с Аккалой по %s включительно."%m.calendar(alliance_until-1).to_lower())
		"revoke":
			revoke(m)
			m.note("Проход и союз прекращены. Войска могут выйти из округа.")
		"war":
			declare(m)
		"trade":
			trade=true
			m.note("Торговый договор. За доставку каждая сторона получит 3 золота, если Орда стоит у дороги.")
		"cancel":
			trade=false
			deliveries=0
			m.note("Торговый договор с Аккалой прекращён.")
		"levy":
			r.city_treasury-=LEVY
			r.population[Homes.CITY]-=200
			last_levy=m.season
			m.spawn(Homes.GATE,0,200,false,0.)
			m.note("Аккала выставила 200 пеших у ворот. Снабжение берёт на себя ханство.")
		"union":
			annex(m,true)
	m.rivals.reconsider(m)
	m.sync_access()
	m.measure()
	return true

func annex(m: RefCounted,peaceful: bool) -> void:
	var r: Homes=m.realm
	r.owned=true
	r.occupied=false
	r.grazing_until=-1
	status=ANNEX
	governor="Бекзат" if peaceful else "Ораз"
	trade=false
	pass_until=-1
	alliance_until=-1
	for id: int in m.forces.keys():
		var u: Dictionary=m.forces[id]
		if not u.foreign: continue
		if peaceful:
			u.foreign=false
			u.source=Homes.CITY
			u.share=0.
			u.plan={}
		else: m.forces.erase(id)
	if not peaceful: r.garrison.clear()
	if peaceful: r.city_share=0.
	m.note(("Городской совет принял присягу. " if peaceful else "Подписан мир. ")+"Аккала и деревни в ханстве. Наместник — "+governor+".")

func sign(m: RefCounted,terms: int) -> bool:
	var r: Homes=m.realm
	if busy(m) or not m.war or terms<WHITE or terms>ANNEX: return false
	if terms!=WHITE and not r.occupied: return false
	var opposing: Array=[]
	for u: Dictionary in m.forces.values():
		if u.foreign: opposing.append(u.id)
	for u: Dictionary in m.forces.values():
		if u.plan.get("assault",false) or u.plan.get("join",-1) in opposing: u.plan={}
	m.war=false
	r.occupied=false
	if terms==ANNEX:
		annex(m,false)
	else:
		status=terms
		pass_until=m.season+LENGTH
		var outcome: String=TERMS[terms]
		if terms!=WHITE: outcome+=" · %d золота за сезон"%PAYMENTS[terms]
		m.note(outcome+". Аккала сохраняет местное управление. Проход открыт.")
	m.rivals.reconsider(m)
	m.sync_access()
	m.choose(m.selected)
	return true
