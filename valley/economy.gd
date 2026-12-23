extends RefCounted
## A season is quoted from one snapshot. The HUD, the journal and settlement
## all use the same numbers. No reference to a live company goes into a report.
const Villages=preload("res://valley/villages.gd")
const Homes=preload("res://valley/households.gd")
const Provisions=preload("res://valley/provisions.gd")
const Squads=preload("res://valley/squads.gd")
static var CAPACITY: Array=Homes.Grazing.capacity
const TRADE_DISTANCE:=10.

static func coverage(demand: int,stock: int) -> float:
	return minf(1.,float(stock)/demand) if demand>0 else 1.

static func graze(herd: int,rate: int,demand: int,stock: int) -> int:
	if demand<=0: return 0
	# Divide only once so a half-head is never rounded down due to coverage drift.
	var fed:=mini(demand,stock)
	var effective:=mini(0,rate)*demand+maxi(0,rate)*fed-10*(demand-fed)
	return roundi(herd*effective/(100.*demand))

static func rate_at(season: int,index: int,pen: bool) -> int:
	if season%4==3: return 0 if Homes.Grazing.shelter(index) else -8
	if index<0: return 0
	var base: int=[8,12 if Homes.Grazing.summer(index) else 4,4][season%4]
	return base+(2 if pen else 0)

static func next_stock(stock: int,demand: int,capacity: int,season: int) -> int:
	var recovery:=0 if season%4==2 else floori(capacity*.25)
	return mini(capacity,maxi(0,stock-demand)+recovery)

# The city quotes all active rights at current herd sizes. A right reserves
# space in this estimate only. Settlement charges actual grazing, never a lease.
static func winter_offer(m: RefCounted,second:=false,delay:=0) -> Dictionary:
	var r: Homes=m.realm
	var herd: int=0 if r.lost_camp else r.livestock[Homes.CAMP]
	var kin: int=r.livestock[Homes.TRIBE]
	var other:=herd if second else kin
	var until:=r.grazing_until if second else r.clan.winter_until
	var start: int=m.season+delay
	var stock: int=m.forage[2]
	var offer:={"start":start,"herd":kin if second else herd,"other":other if until>start else 0,
		"until":until,"short":false,"periods":[]}
	for turn in range(m.season,start+2):
		var demand: int=other if until>turn else 0
		if turn>=start:
			demand+=offer.herd
			if stock<demand: offer.short=true
			offer.periods.append({"turn":turn,"stock":stock,"demand":demand,"coverage":coverage(demand,stock)})
		stock=next_stock(stock,demand,CAPACITY[2],turn)
	return offer

static func pastures(m: RefCounted,zone: int,herd: int,clan_zone: int=-2) -> Array:
	var r: Homes=m.realm
	var pen: bool=r.buildings.get(Homes.PEN,m.season+1)<=m.season
	var fields: Array=[]
	var visitors: Dictionary={}
	if m.politics.active:
		for id: int in Homes.Frontier.World.KIN:
			var field: int=m.Clauses.Arbitration.plot(m,id)
			if field>=0: visitors[field]=int(visitors.get(field,0))+r.livestock[id]
	if clan_zone==-2: clan_zone=r.clan.zone
	for i in CAPACITY.size():
		var stock: int=m.forage[i]
		var capacity: int=CAPACITY[i]
		var extra: int=r.livestock[Homes.TRIBE] if i<3 and clan_zone==i else 0
		extra+=int(visitors.get(i,0))
		var demand:=extra+(herd if zone==i else 0)
		var left:=maxi(0,stock-demand)
		var rate:=rate_at(m.season,i,pen)
		if m.petitions.sheltered(i,m.season): rate=0
		fields.append({"title":Homes.Grazing.names[i],"stock":stock,"capacity":capacity,
			"left":left,"next":next_stock(stock,demand,capacity,m.season),"demand":demand,
			"coverage":coverage(demand,stock),"allowed":r.can_graze(i),"rate":rate,
			"clan":extra,"projected_coverage":coverage(herd+extra,stock),"projected_growth":graze(herd,rate,herd+extra,stock)})
	return fields

# The envoy and F3 use the same forage as settlement. A proposal does not
# spend stock or move either camp. Both herds eat the same fraction.
static func proposal(m: RefCounted,index: int) -> Dictionary:
	var r: Homes=m.realm
	var zone: int=-1 if r.packed or r.lost_camp else r.pasture(r.camp)
	if not r.can_graze(zone): zone=-1
	var herd: int=0 if r.lost_camp else r.livestock[Homes.CAMP]
	var other: int=r.livestock[Homes.TRIBE]
	var shared:=zone==index and zone>=0 and zone<3
	var stock: int=m.forage[index] if index in [0,1,2] else (r.clan.local_stock if index==Homes.Clan.FOOTHILLS else 0)
	var demand:=other+(herd if shared else 0)
	var cost:=formation("",Homes.TRIBE,[],r.kin)
	var rate:=rate_at(m.season,index,false)
	return {"demand":demand,"stock":stock,"shared":shared,"cost":cost.gold,"upkeep":cost.food,
		"before":coverage(herd,stock) if shared else 1.,"coverage":coverage(demand,stock) if index>=0 else 0.,
		"growth":graze(other,rate,demand,stock) if index>=0 else roundi(other*rate*.01),
		"own_growth":pastures(m,zone,herd,index)[zone].projected_growth if zone>=0 else 0}

static func household(m: RefCounted,id: int,zone: int,fields: Array,herd: int,clan_zone: int=-2) -> Dictionary:
	var r: Homes=m.realm
	var people: int=r.population[id]
	var town:=id==Homes.CITY
	var s:={"id":id,"title":"Аккала" if town else ("Обоз" if r.packed else "Ханская ставка"),
		"people":people,"herd":herd,"growth":0,"rate":0,"food":ceili(people*36/1000.),
		"village":0,"upkeep":0,"taxes":0,"crafts":0,"trade":0,"market":0,"pasture":-1}
	if id in r.lands.seats:
		r.lands.quote(m,id,herd,s)
		var pitch: int=m.Clauses.Arbitration.plot(m,id) if m.politics.active else -1
		if pitch>=0:
			s.pasture=pitch
			s.rate=fields[pitch].rate
			s.growth=graze(herd,s.rate,fields[pitch].demand,fields[pitch].stock)
	elif id==Homes.TRIBE:
		var clan:=r.clan
		if clan_zone==-2: clan_zone=clan.zone
		s.title="Бозтау"
		s.pasture=clan_zone if clan_zone!=Homes.Clan.FOOTHILLS else -1
		s.rate=rate_at(m.season,clan_zone,false)
		if clan_zone>=0 and clan_zone<Homes.Clan.FOOTHILLS:
			s.growth=graze(herd,s.rate,fields[clan_zone].demand,fields[clan_zone].stock)
		else: s.growth=proposal(m,clan_zone).growth
		s.taxes=clan.dues_at(clan_zone)
	elif town:
		Villages.quote(m,id,s)
		if r.deserted(id): return s
		s.taxes=1+floori(people/600.)+r.level
		s.market=2*r.level
		if not Villages.stopped(s,Villages.CRAFT): s.crafts=Villages.industry(id)
		if not Villages.stopped(s,Villages.GRAIN):
			s.rate=2
			s.growth=mini(maxi(0,1000*r.level-herd),roundi(herd*.02))
	elif zone>=0:
		s.pasture=zone
		s.rate=fields[zone].rate
		s.growth=fields[zone].projected_growth
		s.crafts=floori(people/500.)
		if r.buildings.get(Homes.TENT,m.season+1)<=m.season and m.market_open():
			s.trade=3
	else:
		s.rate=rate_at(m.season,-1,false)
		s.growth=roundi(herd*s.rate/100.)
	return s

static func formation(title: String,source: int,ids: Array,rows: Array) -> Dictionary:
	var equivalents:=0
	var exposed:=0
	for row: Dictionary in rows:
		equivalents+=row.size_now*(2 if row.mounted else 1)
		exposed+=ceili(row.size_now/5.)
	return {"title":title,"source":source,"members":ids,"size":Squads.amount(rows),
		"gold":ceili(equivalents/200.),"food":ceili(equivalents*12/200.),"losses":exposed}

static func armies(m: RefCounted,sites: Dictionary) -> Array:
	var lines: Array=[]
	for id: int in sites:
		var rows: Array=m.stationed(id)
		if not rows.is_empty():
			var title: String="Охрана "+sites[id].title if id in Homes.Frontier.SEATS else {Homes.CAMP:"Охрана Орды",Homes.CITY:"Гарнизон Аккалы",Homes.TRIBE:"Охрана Бозтау"}[id]
			lines.append(formation(title,id,[],rows))
	# Banners in the last moments of a rendezvous still have separate models.
	# Charge their combined rolls to the chosen supplier, just as after arrival.
	var groups: Dictionary={}
	for u: Dictionary in m.forces.values():
		if u.foreign or u.id==0: continue
		var dest: int=u.id
		while m.meetings.has(dest): dest=m.meetings[dest]
		if not groups.has(dest): groups[dest]=[]
		groups[dest].append(u.id)
	for ids: Array in groups.values():
		var rows: Array=[]
		var owner: Dictionary=m.forces[ids[0]]
		for id: int in ids:
			rows.append_array(m.forces[id].rows)
			if m.meetings.has(id): owner=m.forces[id]
		var source: int=owner.get("pending_source",owner.source)
		if not sites.has(source) or sites[source].get("held",false):
			source=sites.keys()[0] if sites else -1
			for id: int in sites:
				if not sites[id].get("held",false):
					source=id
					break
		var title: String="%s · №%d"%[m.leaders.leading(owner).name,owner.id]
		lines.append(formation(title,source,ids,rows))
	return lines

# Food, population and starvation use the same ledger for every ruler.
static func harvest(s: Dictionary,r: Homes) -> void:
	if s.get("held",false): return
	if s.id in Villages.CENTRES and not Villages.stopped(s,Villages.GRAIN):
		s.village=mini(Villages.harvest(r,s.id),s.food+s.upkeep)

# The model includes households arriving from outside the map. A settlement
# can attract only as many families as it has room for. Existing populations
# above a new limit (including old saves) are retained.
static func room(r: Homes,id: int) -> int:
	if id==Homes.CAMP: return 4500+750*r.buildings.size()
	if id==Homes.TRIBE or id in Homes.Frontier.World.KIN: return 2500
	return 2000+500*(r.level if id==Homes.CITY else r.lands.seats[id].level)

static func growth(people: int,capacity: int) -> int:
	var places:=maxi(0,capacity-people)
	if places==0: return 0
	return mini(places,ceili(people*.009*minf(1.,places*4./capacity)))

static func feed(s: Dictionary,r: Homes,unpaid: bool) -> void:
	if s.get("held",false):
		s.shortage=s.upkeep
		s.herd_delta=0
		s.people_delta=0
		s.crisis=s.upkeep>0 or unpaid
		return
	harvest(s,r)
	var net: int=s.herd+s.growth+s.village+s.get("grain",0)-s.food-s.upkeep
	s.shortage=maxi(0,-net)
	s.herd_delta=maxi(0,net)-s.herd
	s.herd+=s.herd_delta
	s.herd_delta+=s.get("purchase",0)
	s.crisis=unpaid or s.shortage>0
	s.people_delta=-ceili(s.people*55/1000.) if s.crisis else growth(s.people,room(r,s.id))
	if not s.crisis and Homes.rebuilding(s.id,s.people):
		# Like normal growth, newcomers eat starting next season. Farms still
		# feed the garrison while the town market and tax office are closed.
		var open: bool=not Villages.stopped(s,Villages.GRAIN) and not (s.id==Homes.CITY and r.under_attack)
		s.people_delta=mini(Homes.ARRIVALS,Homes.MIN_RESIDENTS-s.people) if open else 0
	s.people+=s.people_delta

# Optional lot quotes change only the inputs of this calculation.
static func forecast(m: RefCounted,fair_site: int=-1,buy:=true,clan_zone: int=-2,fee: int=0,tax_preview: Dictionary={}) -> Dictionary:
	var r: Homes=m.realm
	var zone: int=-1 if r.packed or r.lost_camp else r.pasture(r.camp)
	if not r.can_graze(zone): zone=-1
	var stocks:=r.livestock.duplicate()
	var treasury:=r.gold-fee
	if fair_site!=-1:
		stocks[fair_site]+=Homes.LOT if buy else -Homes.LOT
		treasury+=-Homes.BUY_PRICE if buy else Homes.SELL_PRICE
	var fields:=pastures(m,zone,0 if r.lost_camp else stocks[Homes.CAMP],clan_zone)
	var q:={"date":m.date(),"season":m.season,"income":0,"upkeep":0,"taxes":0,"crafts":0,"market":0,
		"trade":0,"herd":0,"people":0,"troops":m.total(),"troops_delta":0,"pastures":fields}
	if fee: q.lease_due=fee
	q.freight=m.freight.quote(m)
	var sites: Dictionary={}
	for id: int in r.centres():
		if not r.controls(id) or (id==Homes.CITY and r.occupied): continue
		var s:=household(m,id,zone,fields,stocks[id],clan_zone)
		if id in r.lands.holds:
			s.held=true
			s.title+=" · Оккупация"
			for key in ["taxes","crafts","market","trade","growth","food","rate"]: s[key]=0
		elif id==Homes.CITY: s.trade+=q.freight.toll
		elif id==Homes.CAMP or (m.politics.local and m.politics.office==id): s.trade+=q.freight.share
		if s.taxes and Homes.Frontier.Councils.city(id):
			var law: int=tax_preview.get(id,Homes.Frontier.Councils.rate(r,id))
			s.taxes=Homes.Frontier.Councils.collect(s.taxes,law)
		sites[id]=s
		for key: String in ["taxes","crafts","market","trade"]:
			q[key]+=s[key]
			q.income+=s[key]
	q.tribute=mini(m.accords.PAYMENTS[m.accords.status],r.city_treasury) if not r.occupied and not r.owned and not m.war else 0
	var links:=r.lands.markets.manifest(m)
	var external:=0
	for leg: Dictionary in links: external+=int(leg.amount)
	if links:
		q.links=links
		q.regional_trade=external
	q.income+=external
	q.trade+=q.freight.fee+external
	q.income+=q.tribute+q.freight.fee
	q.sites=sites.values()
	q.armies=armies(m,sites)
	for army: Dictionary in q.armies:
		q.upkeep+=army.gold
		if sites.has(army.source): sites[army.source].upkeep+=army.food
	var balance: int=treasury+q.income-q.upkeep
	for site: Dictionary in q.sites: harvest(site,r)
	balance=Provisions.arrange(m,q,fair_site,balance)
	q.gold_gap=maxi(0,-balance)
	q.gold=maxi(0,balance)
	q.gold_delta=q.gold-r.gold
	q.crisis=q.gold_gap>0
	var bags: int=m.politics.goods[m.politics.office].grain if m.politics.active else 0
	for s: Dictionary in q.sites:
		if bags>0 and not s.get("held",false):
			var shortage: int=s.food+s.upkeep-s.village-s.herd-s.growth
			if shortage>0:
				var taken:=mini(bags,ceili(shortage/25.))
				bags-=taken
				s.grain=mini(taken*25,shortage)
				q.grain_used=q.get("grain_used",0)+taken
		feed(s,r,q.gold_gap>0)
		q.crisis=q.crisis or s.crisis
		q.people+=s.people
		q.herd+=s.herd
	for army: Dictionary in q.armies:
		if sites.has(army.source) and not sites[army.source].crisis: army.losses=0
		if army.losses>0: q.crisis=true
		q.troops_delta-=army.losses
	q.troops+=q.troops_delta
	q.people_delta=q.people-r.total(r.population)
	q.herd_delta=q.herd-r.total(r.livestock)
	q.authority=maxi(0,r.authority-8) if q.crisis else r.authority
	q.authority_delta=q.authority-r.authority
	q.council=r.clan.outlook(m,q,clan_zone)
	return q

static func attrition(rows: Array) -> void:
	for i in range(rows.size()-1,-1,-1):
		var row: Dictionary=rows[i]
		row.size_now-=ceili(row.size_now/5.)
		if row.size_now<=0: rows.remove_at(i)

static func settle(m: RefCounted) -> Dictionary:
	var r: Homes=m.realm
	var report:=forecast(m)
	if report.has("grain_used"):
		m.politics.goods[m.politics.office].grain-=report.grain_used
	Homes.Frontier.Councils.settle(m,report)
	r.gold=report.gold
	r.city_treasury+=report.freight.city-report.tribute
	m.rivals.settle(m,report.pastures)
	r.seasonal_gold+=report.gold_delta
	Homes.Treasury.settle(r.accounts,report)
	if report.has("purchase_cost"):
		var helped:=PackedStringArray()
		for site: Dictionary in report.sites:
			if site.has("purchase"): helped.append(site.title)
		m.note("Поставки за счёт казны. "+" · ".join(helped)+". Потрачено %d золота."%report.purchase_cost)
	r.authority=report.authority
	for i in report.pastures.size(): m.forage[i]=report.pastures[i].next
	for s: Dictionary in report.sites:
		r.population[s.id]=s.people
		r.livestock[s.id]=s.herd
	for army: Dictionary in report.armies:
		if army.members.is_empty() and army.losses:
			attrition(m.stationed(army.source))
		for id: int in army.members:
			var u: Dictionary=m.forces[id]
			u.source=army.source
			if army.losses:
				attrition(u.rows)
				Squads.assign_rows(u,u.rows)
				if u.rows.is_empty() and army.members.size()==1: m.forces.erase(id)
	if m.forces.has(0): Squads.assign_rows(m.forces[0],m.reserve)
	r.clan.settle(m,report)
	r.lands.settle(m,report)
	return report
