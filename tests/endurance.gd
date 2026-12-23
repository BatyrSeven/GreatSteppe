extends SceneTree
## Two timelines. One plays straight through with all rival turns shown, the
## other skips the interludes and resumes a rotating disk save every season.
## Only the same public decisions as the campaign UI are used.
const March=preload("res://valley/march.gd")
const Field=preload("res://valley/surface.gd")
const Saves=preload("res://valley/archives.gd")
const State=Saves.State
const H=March.Homes
const C=March.Councils
const P=March.Sovereignty
const N=March.Negotiations
const OFFICES:={"office100":100,"office12":12,"office29":29,"office101":101,"office24":24,"office27":27,"office28":28,"office102":102,"office15":15,"office31":31,"office32":32,
	"sygnakroad":102,"sygnakaid":102,"sygnakclans":102,"shuwar":100,"shupeace":100}
const COUNCILS:=["levy","steward","rotation"]
const Cases:=COUNCILS+["trade","oath","border","siege","wait","petitions","relief","lastchance"]
var main:=March.new()
var replay:=March.new()
var strategy: String
var key_id: int
var folder: String
var checks:=0
var failure:=""
var evidence: Array=[]
var totals: Dictionary
const TURNS:=200
var desk: Saves
var bench: Dictionary

func _initialize() -> void:
	var dir:=OS.get_environment("GREAT_STEPPE_SOAK")
	if dir=="" or not DirAccess.dir_exists_absolute(dir):
		push_error("Expected a dedicated soak directory")
		quit(1)
		return
	var field:=Field.new()
	if not field.load_fields():
		push_error("No world data")
		quit(1)
		return
	for m: March in [main,replay]: m.start(field.navigation,field.trail)
	var request:=OS.get_cmdline_user_args()
	if request.is_empty():
		request=PackedStringArray(["trade-0","oath-1223","border-326","siege-477","wait-192","petitions-55","relief-192","lastchance-192"])
	for spec in request:
		var parts:=spec.split("-")
		if parts.size()!=2 or (parts[0] not in Cases and parts[0] not in OFFICES) or not parts[1].is_valid_int():
			push_error("Invalid case "+spec)
			quit(1)
			return
		key_id=int(parts[1])
		strategy=parts[0]
		folder=dir.path_join(spec)
		if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
			push_error("Use a fresh test folder "+folder)
			quit(1)
			return
		failure=""
		run_case()
		var out:=FileAccess.open(folder.path_join("result.json"),FileAccess.WRITE)
		if out==null:
			push_error("No test evidence written")
			quit(1)
			return
		out.store_string(JSON.stringify(bench,"\t",true))
		out.close()
		print("SOAK ",JSON.stringify(bench.summary))
		evidence.append(bench.summary)
	var errors:=0
	for row: Dictionary in evidence:
		if row.error: errors+=1
	print("Endurance: %d checks, %d failed across %d campaigns"%[checks,errors,evidence.size()])
	quit(1 if errors else 0)

func check(ok: bool,detail: String) -> bool:
	checks+=1
	if not ok and not failure:
		failure="%s-%d at %d: "%[strategy,key_id,main.season]+detail
		push_error(failure)
	return ok

func run_case() -> void:
	var start:=Time.get_ticks_msec()
	var before:=checks
	totals={"seed":key_id,"strategy":strategy,"requests":0,"actions":0,"active_orders":0,
		"trade_sum":0,"crises":0,"income":0,"upkeep":0,"purchases":0,"max_bytes":0,"restores":0}
	if strategy in COUNCILS:
		totals.council={"changes":0,"terms":0,"seasons":0,"levies":0,"concessions":0,"winter_loads":0,
			"lowest":100,"taxes":0,"revised":0}
	if strategy=="border": totals.fronts={}
	bench={"summary":totals,"history":[]}
	if strategy in COUNCILS: bench.orders=[]
	var nation:=0
	var office: int=OFFICES.get(strategy,-1)
	if office>=0:
		for state: int in P.STATES:
			if office in P.offices(state): nation=state
		if not check(nation>0,"unknown start"): return
		totals.nation=nation
		totals.office=office
		totals.succession=0
		totals.letters=0
		if office==P.STEPPE:
			totals.first_shortage=-1
			totals.first_departure=-1
			totals.aid=0
	for m: March in [main,replay]: m.campaign(key_id,nation,office)
	desk=Saves.new(folder)
	if check(State.capture(main)==State.capture(replay),"different starts"):
		stream()
	var r:=main.realm
	totals.merge(main.ambitions.totals(main))
	totals["seasons"]=main.season
	totals["rulers"]=main.court.decisions+1
	totals["loss"]=r.defeated
	for id: int in main.ambitions.earned:
		totals["victory_"+str(id)]=main.ambitions.earned[id].season
	if not failure:
		if strategy in ["shuwar","shupeace"] and key_id==477:
			check(main.season==TURNS and not r.defeated and totals.battles>=6,"No sustained conflict on the Shu")
			if strategy=="shupeace":
				check(not main.war and totals.peace==12 and totals.cost>0 and totals.at_peace==totals.battles,"Peace must hold after reload")
			else:
				check(main.war and totals.battles>6 and totals.peace<0,"Long-war control did not fight again")
		if strategy=="sygnakclans" and key_id==1465:
			check(main.season==TURNS and not r.defeated and totals.aid>0 and not main.at_road(),"invalid relief control")
		if strategy=="sygnakaid" and key_id==1465:
			check(main.season==TURNS and not r.defeated and not totals.crises and totals.aid>0 and main.at_road(),"protected market lost")
		if strategy in COUNCILS and key_id==0:
			check(main.ambitions.earned.has(2) and main.season==TURNS,"city strategy victory")
			check(totals.council.levies>=20 and totals.council.winter_loads>=40,"insufficient council activity")
			if strategy=="rotation": check(totals.council.concessions>=30 and totals.council.changes>=50,"no turnover")
		if strategy=="trade" and key_id==0: check(main.ambitions.earned.has(2),"trading victory")
		if strategy=="oath" and key_id==1223: check(main.ambitions.earned.has(1),"oath victory")
		if strategy in ["relief","lastchance"] and key_id==192:
			check(main.season==TURNS and not r.defeated,"rescue failed")
	totals["checks"]=checks-before
	totals["elapsed_ms"]=Time.get_ticks_msec()-start
	totals["error"]=failure

func stream() -> void:
	for t in TURNS:
		if main.realm.defeated: break
		var old_money:=main.realm.gold
		var old_battles:=main.ambitions.battles
		for m: March in [main,replay]:
			if not prepare(m): return
			if not settle(m,m==main): return
		if not check(main.realm.defeated==replay.realm.defeated,"different defeat"): return
		if main.realm.defeated:
			# A settled fatal season is not a resumable turn. Account for
			# its budget without adding a fictitious restore to the history.
			if main.season==t+1: add_budget(main.previous_budget)
			check(main.ambitions.totals(main)==replay.ambitions.totals(replay),"defeat totals")
			break
		if not check(main.season==t+1 and replay.season==main.season,"season stopped"): return
		var state:=State.capture(main)
		if not check(State.valid(state),"invalid checkpoint"): return
		if not same(state,State.capture(replay),"skipped animation changed simulation"): return
		if not audit(main): return
		if strategy in COUNCILS and not after_council(): return
		var saved:=desk.automatic(replay)
		if not check(saved,"automatic save failed "+desk.last_notice): return
		# Verify a real selection and navigation budget in the disposable copy.
		for id: int in replay.forces:
			var unit: Dictionary=replay.forces[id]
			if unit.foreign or unit.has("duty") or unit.share<=0 or March.number(unit)<=0: continue
			replay.choose(id)
			if not check(replay.own() and March.left(replay.movers())>0,"field orders unavailable"): return
			totals.active_orders+=1
			break
		var slot:=Saves.AUTO_FIRST+(replay.season%Saves.AUTO_COUNT)
		var size:=FileAccess.get_file_as_bytes(desk.path(slot)).size()
		totals.max_bytes=maxi(totals.max_bytes,size)
		replay.reset()
		var entry:=desk.resume(slot,replay)
		if not check(not entry.has("error") and not entry.backup,"could not load newest save"): return
		totals.restores+=1
		if not same(state,State.capture(replay),"restored state differs"): return
		var r:=main.realm
		var b:=main.previous_budget
		add_budget(b)
		bench.history.append({"season":main.season,"gold":r.gold,"balance":r.gold-old_money,
			"trade":b.trade,"upkeep":b.upkeep,"herd":r.total(r.livestock),"people":r.total(r.population),
			"troops":main.total(),"authority":r.authority,"war":main.war,"crisis":b.crisis,
			"battles":main.ambitions.battles-old_battles,"ruler":main.court.ruler,
			"issues":main.ambitions.issue,"camps":main.ambitions.cohort(main).size(),"level":r.level if r.owned else 0})
		if totals.has("first_shortage"):
			if b.crisis and totals.first_shortage<0: totals.first_shortage=main.season
			if r.packed and totals.first_departure<0: totals.first_departure=main.season
			bench.history.back().merge({"road":main.at_road(),"packed":r.packed,"camp_herd":r.livestock[H.CAMP],
				"akbura":r.lands.seats[31].loyalty,"kulan":r.lands.seats[32].loyalty})
		if strategy=="border": frontier_report(bench.history.back())
		if (t+1)%50==0: print("Season ",strategy," ",t+1," loaded, gold ",r.gold," herd ",r.total(r.livestock))
	check(main.season==TURNS or main.realm.defeated,"missing ending")
	check(totals.crises==main.ambitions.hunger and totals.trade_sum==main.ambitions.trade_income,"missing final budget")

# Count real interdictions, including seasons where no engagement was needed.
# A broken trade treaty alone is not a physical blockade.
func frontier_report(history: Dictionary) -> void:
	var land:=main.realm.lands
	var fronts: Array=[]
	for id: int in [12,15]:
		var seat: Dictionary=land.seats[id]
		var key:=str(id)
		if not totals.fronts.has(key):
			totals.fronts[key]={"motive":main.rivals.MOTIVES[seat.motive],"at_war":0,"deployed":0,
				"blocked_turns":0,"shipments":0,"withheld":0,"furthest":0}
		if not seat.war: continue
		var summary: Dictionary=totals.fronts[key]
		summary.at_war+=1
		var patrol:=March.Patrols.field(main,id)
		if not patrol: continue
		summary.deployed+=1
		var lost:=0
		var closed: Array=[]
		for leg: Dictionary in main.previous_budget.get("links",[]):
			if leg.blocked_by!=patrol.id: continue
			closed.append(leg.id)
			lost+=int(leg.face)
		var dist:=roundi(patrol.p.distance_to(land.gate(id)))
		summary.furthest=maxi(summary.furthest,dist)
		summary.blocked_turns+=int(lost>0)
		summary.shipments+=closed.size()
		summary.withheld+=lost
		fronts.append({"id":id,"patrol":patrol.id,"p":str(patrol.p),"men":March.number(patrol),
			"closed":closed,"withheld":lost})
	if fronts: history.fronts=fronts

func add_budget(b: Dictionary) -> void:
	totals.income+=int(b.income)
	totals.upkeep+=int(b.upkeep)
	totals.crises+=int(b.crisis)
	totals.trade_sum+=int(b.trade)
	totals.purchases+=int(b.get("purchase_cost",0))

func difference(a: Variant,b: Variant) -> String:
	if a is Dictionary and b is Dictionary:
		for k: Variant in a:
			if not b.has(k): return "/"+str(k)+" missing on replay"
			if a[k]!=b[k]: return "/"+str(k)+difference(a[k],b[k])
		for k: Variant in b:
			if not a.has(k): return "/"+str(k)+" only on replay"
	if a is Array and b is Array:
		if a.size()!=b.size(): return " length %d versus %d"%[a.size(),b.size()]
		for i in a.size():
			if a[i]!=b[i]: return "/"+str(i)+difference(a[i],b[i])
	return " %s versus %s"%[str(a).left(72),str(b).left(72)]

func same(a: Dictionary,b: Dictionary,why: String) -> bool:
	return check(a==b,why if a==b else why+" "+difference(a,b))

func audit(m: March) -> bool:
	var r:=m.realm
	var q:=m.previous_budget
	if not check(r.gold>=0 and r.authority>=0,"negative treasury or prestige"): return false
	if not check(q.income==q.trade+q.taxes+q.crafts+q.market+q.tribute,"income ledger"): return false
	if not check(q.gold_delta==q.income-q.upkeep-q.get("purchase_cost",0)+q.gold_gap+q.get("contracts",0),"expense ledger"): return false
	if strategy in OFFICES:
		var p:=m.politics
		if not check(p.active and p.office==totals.office and p.owner(p.office)==p.state,"lost office"): return false
		if not check(p.gold(m,p.office)==r.gold and p.purses.values().min()>=0,"treasury of office"): return false
		for id: int in P.SEATS:
			var subject: bool=(id==p.office) if p.local else (p.owner(id)==p.state)
			if not check(r.controls(id)==subject,"wrong household "+str(id)): return false
	if not check(H.Treasury.recorded(m)==r.gold,"unreconciled treasury balance"): return false
	if not check(H.Treasury.net(r.accounts)==r.seasonal_gold,"seasonal accounts diverged"): return false
	var sites: Dictionary={}
	var people:=0
	var herds:=0
	for report: Dictionary in q.sites:
		if not check(not report.id in sites,"duplicate site"): return false
		sites[report.id]=true
		people+=int(report.people)
		herds+=int(report.herd)
	if not check(people==q.people and herds==q.herd,"household totals"): return false
	for id: int in r.centres():
		if not check(r.population[id]>=0 and r.livestock[id]>=0,"negative site "+str(id)): return false
	for unit: Dictionary in m.forces.values():
		if not check(March.Squads.amount(unit.rows)==unit.horse+unit.foot,"soldiers lost from rolls"): return false
		if not unit.foreign and not check(unit.share>=0 and unit.share<=1.,"invalid movement"): return false
	if not check(r.support()>=0,"no country left"): return false
	return true

func action(m: March,ok: bool) -> bool:
	if ok and m==main: totals.actions+=1
	return ok

# Three comparable strategies follow the identical trade route. In one
# control the council stays in charge. In a second the same law has a
# permanent steward. A third changes officers, recalls and relief.
func administer(m: March) -> bool:
	var r:=m.realm
	var town:=H.CITY
	if not r.owned or town in r.lands.holds: return true
	var cycle:=m.season%12
	var hero: int=2 if strategy=="steward" else (floori(cycle/3.)-1 if strategy=="rotation" else -1)
	if m.leaders.posts.get(town,-1)!=hero:
		if not check(action(m,C.commission(m,town,hero)),"assignment "+str(hero)): return false
		if m==main: totals.council.changes+=1
	var law:=C.LEVY if C.error(m,town,C.LEVY).is_empty() else C.ORDINARY
	if strategy=="rotation" and cycle<2: law=C.RELIEF
	if C.rate(r,town)!=law:
		if not check(action(m,C.order(m,town,law)),"order "+str(law)): return false
	var quote:=C.outlook(m,m.forecast(),town,law)
	if not check(m.chief_at(town).id==hero and m.leaders.posts.size()==int(hero>=0),"wrong governor"): return false
	if hero>=0:
		if not check(m.leaders.post_of(hero)==town and not m.leaders.unavailable(m.forces,hero,m.season).is_empty(),"duplicate service"): return false
	if m==main:
		totals.council.seasons+=1
		totals.council.levies+=int(law==C.LEVY)
		totals.council.concessions+=int(law==C.RELIEF)
		totals.council.terms+=int(hero>=0)
		totals.council.lowest=mini(totals.council.lowest,r.city_loyalty)
		bench.orders.append({"season":m.season,"officer":hero,"law":law,"support":r.city_loyalty,
			"expected":quote.after,"tax":quote.tax})
	elif m.season%4==3:
		# In addition to the automatic save on the following turn, load
		# the winter decision before any opponent or settlement can act.
		var snapshot:=State.capture(m)
		if not check(desk.store(Saves.QUICK,m),"decision save"): return false
		m.reset()
		var saved:=desk.resume(Saves.QUICK,m)
		if not check(not saved.has("error") and not saved.backup,"decision load"): return false
		if not same(snapshot,State.capture(m),"pending order after quickload"): return false
		totals.council.winter_loads+=1
	return true

func after_council() -> bool:
	var r:=main.realm
	if not check(C.rate(r,H.CITY)!=C.LEVY,"levy failed to expire"): return false
	if bench.orders.is_empty() or bench.orders.back().season!=main.season-1: return true
	var item: Dictionary=bench.orders.back()
	item.after=r.city_loyalty
	item.collected=-1
	for site: Dictionary in main.previous_budget.sites:
		if site.id==H.CITY: item.collected=site.taxes
	totals.council.taxes+=maxi(0,item.collected)
	totals.council.lowest=mini(totals.council.lowest,item.after)
	if not check(item.collected>=0,"missing city settlement"): return false
	# AI attacks may affect support and tax. Track changes to the quote
	# separately from skipped turns or a divergent save.
	if item.tax!=item.collected or item.expected!=item.after:
		totals.council.revised+=1
	return true

func war_diplomacy(m: March) -> bool:
	if m.season==0:
		var q:=N.review(m,N.draft(m,6,"war"))
		if not check(not q.error and q.single,"Could not review declaration"): return false
		var result:=N.send(m,q)
		if not check(action(m,m.war) and result.status in ["war","action"],"Undeclared war "+str(result)): return false
		if m==main: totals.peace=-1
	if strategy=="shupeace" and m.war and m.season>=12:
		var offer:=N.draft(m,6,"peace")
		var reply:=N.counter(m,offer)
		if reply: offer=reply
		var q:=N.review(m,offer)
		if not q.error:
			var before:=m.realm.gold
			var result:=N.send(m,q)
			if result.status=="signed":
				if not check(action(m,not m.war),"Peace did not end the fighting"): return false
				var cost: int=offer.rows.back().amount if offer.rows.back().kind=="gold" else 0
				if not check(m.realm.gold==before-cost,"Peace price charged incorrectly"): return false
				if m==main:
					totals.peace=m.season
					totals.at_peace=m.ambitions.battles
					totals.cost=cost
	return true

func govern(m: March) -> bool:
	if strategy in ["shuwar","shupeace"]:
		if m.season==0: action(m,March.Economy.Provisions.cycle(m))
		return war_diplomacy(m)
	var p:=m.politics
	if p.local and p.mandate.choice>=0:
		if not check(action(m,p.inheritance(m,true)),"succession"): return false
		if m==main: totals.succession+=1
	if m.season==0:
		action(m,March.Economy.Provisions.cycle(m))
		if p.office!=6:
			var trade:=N.review(m,N.draft(m,6,"trade"))
			if not trade.error: action(m,N.send(m,trade).status=="signed")
	if p.local:
		if P.tribe(p.office):
			if m.season%4 in [0,2]:
				var ride:=p.journey(m,-2 if m.season%4==0 else -1,true)
				action(m,not ride.has("error"))
		elif m.realm.lands.seats[p.office].level<6 and not m.realm.lands.error(m,p.office,"build"):
			action(m,m.realm.lands.act(m,p.office,"build"))
	# Use the same seed, contracts, finance policy and choices as office102.
	# Test an actual relocation to the edge of the same pasture.
	# Compare each location with and without relief.
	if strategy in ["sygnakroad","sygnakaid"] and m.season==20:
		if not check(action(m,m.pack()),"cannot fold Sygnak camp"): return false
		var target:=Vector2(-240,-71)
		var plan:=m.preview(target)
		if not check(plan.get("pitch","?")=="" and plan.get("road_near",false),"market missing from legal route preview"): return false
		if not check(action(m,not m.commit(target).has("error")) and action(m,m.pitch()) and m.at_road(),"could not reach Sygnak road"): return false
	if strategy in ["sygnakaid","sygnakclans"]:
		for id: int in [31,32]:
			var seat: Dictionary=m.realm.lands.seats[id]
			if seat.attached and seat.loyalty<40 and not m.realm.lands.error(m,id,"relief"):
				if not check(action(m,m.realm.lands.act(m,id,"relief")),"failed to assist an allied clan"): return false
				if m==main: totals.aid+=1
	for letter: Dictionary in p.inbox.duplicate():
		var offer:=N.review(m,letter)
		if not offer.error and offer.firm:
			var result:=N.send(m,offer)
			if not check(action(m,result.status in ["signed","action","vote"]),"signed letter "+str(result)): return false
			if m==main: totals.letters+=1
	for ballot: Dictionary in p.votes.duplicate(): action(m,m.Covenants.ballot(m,ballot.id,true))
	return true

func prepare(m: March) -> bool:
	if m.ambitions.pending: m.ambitions.continue_reign()
	if m.court.pending:
		var leader: Dictionary=m.court.ranking(m)[0]
		if not check(action(m,m.court.elect(m,leader.id)),"illegal election"): return false
	if strategy in OFFICES: return govern(m)
	var r:=m.realm
	var lands:=r.lands
	if m.season==0:
		match strategy:
			"trade","border","petitions","levy","steward","rotation":
				r.provision=0
				action(m,m.ambitions.track(m,March.Ambitions.TRADE))
				action(m,m.accords.act(m,"trade"))
				for id: int in [15,18]: action(m,lands.act(m,id,"envoy"))
			"oath":
				r.provision=0
				action(m,m.ambitions.track(m,March.Ambitions.OATH))
				action(m,m.purchase(H.CAMP,H.TENT))
				action(m,m.accords.act(m,"trade"))
				for id: int in [27,28,29]: action(m,lands.act(m,id,"envoy"))
			"siege":
				action(m,m.accords.act(m,"war"))
	if strategy in ["relief","lastchance"] and r.provision==-1:
		if (strategy=="relief" and m.forecast().crisis) or (strategy=="lastchance" and r.population[H.CAMP]<=10):
			if not check(action(m,m.exchange(H.CAMP,true)),"market closed during rescue"): return false
			r.provision=March.Economy.Provisions.UNLIMITED
			if m==main: totals.rescued_at=m.season
	if strategy=="oath":
		for id: int in [27,28,29]:
			if not lands.seats[id].known or lands.hands(id): continue
			if lands.relation(id)<55: action(m,lands.act(m,id,"gift"))
			if lands.relation(id)>=55: action(m,lands.act(m,id,"oath"))
	if strategy in ["trade","border","petitions","levy","steward","rotation"]:
		if not r.owned and not r.occupied:
			if m.accords.standing<85: action(m,m.accords.act(m,"gift"))
			if not m.accords.error(m,"union"): action(m,m.accords.act(m,"union"))
		if r.owned and r.level<6 and not r.unavailable(H.CITY,H.UPGRADE,m.season):
			action(m,m.purchase(H.CITY,H.UPGRADE))
		for id: int in [12,15,18]:
			if not lands.seats[id].known or lands.seats[id].trade or lands.seats[id].war: continue
			if lands.relation(id)<25: action(m,lands.act(m,id,"gift"))
			if lands.relation(id)>=25: action(m,lands.act(m,id,"trade"))
	if strategy in COUNCILS and not administer(m): return false
	if strategy=="border" and m.season>=15:
		var foe: int=12 if m.season%24<12 else 15
		if m.season%12==3: action(m,lands.act(m,foe,"war"))
		if m.season%12==11: action(m,lands.act(m,foe,"peace"))
		if r.gold>75 and m.season%4==0 and m.total()<3000:
			action(m,m.purchase(H.CITY,H.FOOT))
	if strategy in ["border","petitions"] and m.petitions.current:
		var v:=m.petitions.current
		var id: String=v.id
		var answers: Array=m.petitions.nodes[id].choices
		for start in 2:
			var answer: Dictionary=answers[(start+m.season+key_id)%2]
			if m.petitions.answer(m,id,v.opened,answer.id):
				if m==main: totals.requests+=1
				break
	return true

func settle(m: March,observe: bool) -> bool:
	m.end_season(observe)
	for guard in 128:
		if m.encounter:
			if m.encounter.duel:
				var pick:=m.encounter.duel.first_ready(m.season)
				if pick>=0: m.challenge(pick)
			var style: int=(m.season+key_id)%3
			if not check(m.resolve(style),"battle decision"): return false
			m.close_report()
		elif m.ending:
			m.finish_meetings()
			m.continue_season()
		else: return true
	return check(false,"unbounded sequence of decisions")
