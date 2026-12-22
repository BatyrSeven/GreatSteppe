extends RefCounted
## One paid lot, after grazing and wages but before feeding. A fair order never
## contributes to this season's births and can never seed its own second sale.
const Homes=preload("res://valley/households.gd")
const OFF:=-1
const PROTECTED:=24
const UNLIMITED:=0
const TARGETS:=[0,1,4,8]
const MODES:=[OFF,PROTECTED,UNLIMITED]

static func why(m: RefCounted,id: int,manual: int) -> String:
	var r: Homes=m.realm
	if id==manual or r.last_fair.get(id,{}).get("season",-1)==m.season: return "Сделка уже проведена"
	if id==Homes.CAMP:
		if r.packed: return "Нужна стоянка"
		if m.war: return "Нужен мир с Аккалой"
		if not m.at_road(): return "Слишком далеко от тракта"
		if not m.market_open(): return m.freight.checkpoint(m)
	if id==Homes.TRIBE and r.clan.aid_turn==m.season: return "Помощь уже передана"
	if id in Homes.Frontier.World.KIN and r.lands.seats[id].gift==m.season: return "Род уже получил дар"
	return ""

static func demand(site: Dictionary) -> int:
	return maxi(0,site.food+site.upkeep-site.village)

static func near_shortage(site: Dictionary) -> bool:
	return not site.crisis and site.herd<demand(site)

static func arrange(m: RefCounted,report: Dictionary,manual: int,balance: int) -> int:
	var reserve: int=m.realm.provision
	if reserve==OFF: return balance
	var claims: Array=[]
	for site: Dictionary in report.sites:
		if site.get("held",false): continue
		var missing: int=demand(site)-site.herd-site.growth
		var gap: int=missing+demand(site)*m.realm.stockpile
		if gap<=0: continue
		var reason:=why(m,site.id,manual)
		if reason:
			site.no_purchase=reason
			continue
		claims.append({"need":missing,"gap":gap,"line":site})
	# Immediate meals outrank building a reserve, even for a larger town.
	claims.sort_custom(func(a: Dictionary,b: Dictionary)->bool:
		if a.need>0 or b.need>0: return a.need>b.need if a.need!=b.need else a.line.id<b.line.id
		return a.gap>b.gap if a.gap!=b.gap else a.line.id<b.line.id)
	for order: Dictionary in claims:
		if balance<reserve+Homes.BUY_PRICE:
			order.line.no_purchase="Берегут запас казны" if balance>=Homes.BUY_PRICE else "Не хватает золота"
			continue
		balance-=Homes.BUY_PRICE
		order.line.purchase=Homes.LOT
		order.line.herd+=Homes.LOT
		report.purchase_cost=report.get("purchase_cost",0)+Homes.BUY_PRICE
	return balance

static func preference(target: int) -> String:
	match target:
		1: return "Запас на сезон"
		4: return "Запас на год"
		8: return "Запас на два года"
	return "Только от голода"

static func change_target(m: RefCounted) -> bool:
	if m.encounter or m.ending or m.realm.defeated or m.court.pending or m.meetings or m.realm.provision<0: return false
	var r: Homes=m.realm
	r.stockpile=TARGETS[(TARGETS.find(r.stockpile)+1)%TARGETS.size()]
	m.note("Снабжение. "+preference(r.stockpile)+".")
	return true

static func cycle(m: RefCounted) -> bool:
	if m.encounter or m.ending or m.realm.defeated or m.court.pending or m.meetings: return false
	var r: Homes=m.realm
	r.provision=MODES[(MODES.find(r.provision)+1)%MODES.size()]
	m.note("Снабжение. "+title(r.provision)+".")
	return true

static func title(mode: int) -> String:
	if mode==PROTECTED: return "Оставлять 24 золота"
	if mode==UNLIMITED: return "Покупать без резерва"
	return "Только вручную"
