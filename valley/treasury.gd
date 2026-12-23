extends RefCounted
## Gold moves at two distinct times. A fair order, treaty or raid changes
## the purse now. The end-of-season report is booked exactly once at settlement.
const World=preload("res://valley/geography.gd")
const CAMP:=9
const CITY:=6
const BOZTAU:=10
const INCOME:=["taxes","dues","crafts","market","trade","tribute"]
const COSTS:=["upkeep","purchases"]

static func book(start:=0,carry:=0) -> Dictionary:
	return {"start":start,"carry":carry,"taxes":0,"dues":0,"crafts":0,"market":0,
		"trade":0,"tribute":0,"upkeep":0,"purchases":0,"unpaid":0,"raids":0}

static func season(q: Dictionary) -> Dictionary:
	var b:=book()
	for site: Dictionary in q.sites:
		if site.id==BOZTAU or site.id in World.KIN: b.dues+=site.taxes
		else: b.taxes+=site.taxes
	for key in ["crafts","market","trade","tribute","upkeep"]: b[key]=q[key]
	b.purchases=q.get("purchase_cost",0)
	b.unpaid=q.gold_gap
	return b

static func settle(b: Dictionary,q: Dictionary) -> void:
	var entry:=season(q)
	for key in INCOME+COSTS+["unpaid"]: b[key]+=entry[key]

static func income(b: Dictionary) -> int:
	return b.taxes+b.dues+b.crafts+b.market+b.trade+b.tribute

static func net(b: Dictionary) -> int:
	return b.carry+income(b)-b.upkeep-b.purchases+b.unpaid

static func valid(b: Dictionary,season_number: int,balance: int,limit: int) -> bool:
	var sample:=book()
	if b.size()!=sample.size(): return false
	for key: String in sample:
		if not b.get(key) is int or b[key]>limit: return false
		if b[key]<(-limit if key=="carry" else 0): return false
	return b.start<=season_number and b.unpaid<=b.upkeep and net(b)==balance

static func direct(m: RefCounted) -> Dictionary:
	var r: RefCounted=m.realm
	return {"diplomacy":m.politics.cash_delta,"muster":-r.recruitment_cost,"works":-r.construction_cost,
		"loot":r.loot,"raids":-r.accounts.raids,"petitions":m.petitions.gold_delta,
		"fair":r.exchange_gold,"gifts":-m.accords.spent,"lands":-r.lands.season_paid,
		"boztau":-r.clan.spent,"pastures":-r.rent_paid,"court":-m.court.spent}

static func opening(m: RefCounted) -> int:
	return m.politics.mandate.get("opening",m.realm.INITIAL_GOLD)

static func recorded(m: RefCounted) -> int:
	var amount: int=opening(m)+net(m.realm.accounts)
	for change: int in direct(m).values(): amount+=change
	return amount

static func lease_account(q: Dictionary) -> int:
	if q.has("lease_due"):
		for site: Dictionary in q.sites:
			if site.id==BOZTAU: return BOZTAU
		return -1
	return -2

static func destination(hub: int,accounts: Dictionary) -> int:
	if hub==CITY and not accounts.has(CITY) and accounts.has(CAMP): return CAMP
	return hub if accounts.has(hub) else -1

# Look up a historical delivery by its recorded destination. The current
# map may show a different owner, a relocated camp or an entirely new road.
static func trade_at(q: Dictionary) -> Dictionary:
	var result: Dictionary={}
	for site: Dictionary in q.sites: result[site.id]=site.trade
	var common: int=q.freight.fee+q.tribute
	for shipment: Dictionary in q.get("links",[]):
		var hub:=destination(shipment.hub,result)
		if hub>=0: result[hub]+=shipment.amount
		else: common+=shipment.amount
	result[-1]=common
	return result
