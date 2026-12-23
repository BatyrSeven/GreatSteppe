extends SceneTree
const March=preload("res://valley/march.gd")
const Archive=preload("res://valley/archives.gd")
const State=Archive.State
const P=March.Sovereignty
const N=March.Negotiations
const T=N.T
const C=N.C
var m:=March.new()
var checks:=0
var failures:=0

func expect(ok: bool,why: String) -> void:
	checks+=1
	if ok: return
	failures+=1
	push_error(why)

func _initialize() -> void:
	var field:=March.Surface.new()
	if not field.load_fields():
		quit(1)
		return
	m.start(field.navigation,field.trail)
	for test: Callable in [basic,barter,stale,nomads,second_herd,arrival,camp_fee,political,war,aid,summons,frontier_raid,service,commerce,routes,accounts,fealty,arbitration,dynasty,validation,third_party,foreign_winter,probability]:
		reset()
		expect(test.call()==true,"Incomplete · "+test.get_method())
	print("Embassy: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func reset() -> void:
	m.campaign(1465,100)
	m.realm.clan.contact=true
	for s: Dictionary in m.realm.lands.seats.values(): s.known=true

func play(d: Dictionary,firm:=true) -> Dictionary:
	if firm:
		d.by=d.b
		d.seal=N.pledge(m,d)
	var q:=N.review(m,d)
	expect(not q.error,"Invalid · "+str(d.rows)+" "+q.error)
	if q.error: return {"status":"invalid"}
	var result:=N.send(m,q)
	expect(result.status in ["signed","action","vote"],"expected signature "+str(result))
	expect(State.valid(State.capture(m)),"snapshot after "+str(d.rows))
	return result

func basic() -> bool:
	for k: String in ["trade","pass"]:
		var offered:=N.draft(m,6,k,k=="trade")
		expect(N.rate(m,offered).chance==100,"council already agrees to "+k)
		offered.rows.append(T.make(m,"gold",100,6))
		expect(N.rate(m,offered).chance==100 and not N.counter(m,offered),"adding a gift cannot lose council approval for "+k)
		offered.rows.reverse()
		offered.rows.append(T.make(m,"grain",100,6))
		expect(N.rate(m,offered).chance==100,"approval survives reordered in-kind gifts for "+k)
	var bundle:=N.draft(m,6,"trade")
	bundle.rows.append(T.make(m,"gold",100,6))
	bundle.rows.append(T.make(m,"defence",100,6))
	var negotiated:=N.counter(m,bundle)
	expect(N.rate(m,bundle).chance<100 and negotiated and N.rate(m,negotiated).firm,"an additional defensive pledge is a real concession")
	var demand:=N.draft(m,6,"trade")
	demand.rows.append(T.make(m,"gold",6,100))
	expect(N.rate(m,demand).chance<100,"cash requested from a council is not a gift")
	var a:=N.draft(m,6,"gold")
	a.rows[0].amount=16
	var start:=State.capture(m)
	var q:=N.review(m,a)
	expect(q.chance==100 and not q.error and State.capture(m)==start,"preview cannot commit")
	var r:=N.send(m,q)
	expect(r.status=="signed" and m.realm.gold==129 and m.realm.city_treasury==111,"one transfer")
	expect(N.send(m,q).status in ["duplicate","stale"] and m.realm.gold==129,"ignore double click")
	expect(m.politics.attitude(6,100)==35 and m.politics.history(m,6,100).contains("Дар"),"gift source")
	play(N.draft(m,6,"trade"),false)
	expect(m.accords.trade and m.politics.attitude(6,100)==42,"legacy commerce")
	play(N.draft(m,6,"defence"),false)
	expect(m.passage and m.accords.allied(0),"defensive passage")
	expect(T.availability(m,"war",100,6)!="" and T.availability(m,"revoke",100,6)!="","no illegal rows")
	expect(m.realm.gold==March.Homes.Treasury.recorded(m),"treasury")
	return true

func barter() -> bool:
	var starting:=m.realm.gold
	var reserve:=m.realm.city_treasury
	var goods:=m.politics.goods.duplicate(true)
	var old:=m.accords.standing
	var won:=0
	for i in 100:
		var ask:=N.draft(m,6,"gold",false)
		ask.rows[0].amount=1
		var q:=N.review(m,ask)
		if i:
			expect(not q.error and q.chance==0 and q.get("shortfall")==1 and N.objection(m,ask,q).contains("1 зол."),"previous concession explained")
		if N.send(m,q).status=="signed": won+=1
		if i==0: expect(State.restore(m,State.capture(m)),"reload after a grant")
	expect(won==1 and m.realm.gold==starting+1 and m.realm.city_treasury==reserve-1,"asking coin by coin cannot empty a court")
	var short:=N.draft(m,6,"gold",false)
	short.rows[0].amount=4
	short.rows.append(T.make(m,"grain",100,6))
	expect(N.rate(m,short).get("shortfall")==1,"partial payment")
	short.rows.reverse()
	expect(N.rate(m,short).get("shortfall")==1,"order cannot hide a shortfall")
	expect(N.rate(m,N.draft(m,101,"gold",false)).chance>0,"another household can still help")
	var count:=0
	for i in 60:
		var d:=N.draft(m,6,"gold",i%2==0)
		d.rows[0].amount=3
		d.rows.append(T.make(m,"grain",6 if i%2==0 else 100,100 if i%2==0 else 6))
		if i%3==1: d.rows.reverse()
		if N.send(m,N.review(m,d)).status=="signed": count+=1
		if i==1: expect(State.restore(m,State.capture(m)),"reload after barter")
	expect(count==60 and m.politics.goods==goods and m.realm.gold==starting+1 and m.realm.city_treasury==reserve-1,"balanced swaps remain available")
	expect(m.accords.standing==old+2,"one credit per season even with reordered reciprocal trades")
	print("Akkala · gifts ",won,"/100, fair swaps ",count,"/60, standing ",old," -> ",m.accords.standing)
	var package:=N.draft(m,6,"trade")
	package.rows.append(T.make(m,"gold",100,6))
	package.rows.reverse()
	expect(C.subject_of(package.rows)=="trade","price is not the subject")
	play(package,false)
	play(N.draft(m,6,"pass",false),false)
	var history:=m.politics.history(m,6,100)
	expect(history.contains("Открытие рынка") and history.contains("«Торговый договор»") and history.contains("«Проход войскам»") and history.contains("Обмен припасами"),"name each agreement in attitude history")
	m.end_season()
	var again:=N.rate(m,N.draft(m,6,"gold",false))
	expect(not again.error and again.chance>0 and not again.has("shortfall"),"seasonal concession renews")
	return true

func stale() -> bool:
	var d:=N.draft(m,6,"gold")
	d.rows.append(T.make(m,"protect",100,6))
	d.rows.append(T.make(m,"pass",6,100))
	var q:=N.review(m,d)
	m.realm.gold-=1
	expect(N.send(m,q).status=="stale" and not m.passage and not m.forces[1].has("duty"),"funds changed")
	m.realm.gold+=1
	q=N.review(m,d)
	m.forces[1].share=0.
	expect(N.send(m,q).status=="stale" and m.realm.gold==145,"army changed")
	m.forces[1].share=1.
	q=N.review(m,d)
	d.rows.reverse()
	expect(N.review(m,d).signature==q.signature and N.rate(m,d).chance==q.chance,"order does not change assessment")
	var before:=N.roll(m,d)
	var saved:=State.capture(m)
	expect(State.restore(m,saved) and N.roll(m,d)==before,"reload cannot reroll")
	d.rows.append(T.make(m,"levy",100,6))
	expect(not N.check(m,d).is_empty(),"double duty")
	d=N.draft(m,6,"gold")
	d.rows[0].amount=144
	d.rows.append(T.make(m,"dues",100,6))
	expect(not N.check(m,d).is_empty(),"aggregate gold")
	var countered:=N.draft(m,6,"pass",false)
	countered.rows.append(T.make(m,"pasture",6,100))
	var revised:=N.counter(m,countered)
	expect(revised and N.rate(m,revised).firm and m.realm.gold==145 and not m.passage,"counter held for confirmation")
	revised.rows.back().amount+=1
	expect(not N.rate(m,revised).firm,"changed counter is a new bid")
	expect(N.offer(m,6,[T.make(m,"trade",6,100)]),"first letter from the city")
	expect(N.offer(m,101,[T.make(m,"gold",101,100)]),"a second independent letter")
	var first:=N.review(m,m.politics.inbox[0])
	var second:=N.review(m,m.politics.inbox[1])
	expect(first.firm and second.firm,"both authors stand by their terms")
	expect(N.send(m,first).status=="signed" and m.politics.inbox.size()==1,"only the city's letter is handled")
	expect(N.send(m,second).status=="stale","a previous confirmation screen must be refreshed")
	var fresh:=N.review(m,m.politics.inbox[0])
	expect(fresh.firm,"independent promises remain valid when read again")
	var previous:=m.realm.gold
	expect(N.send(m,fresh).status=="signed" and m.realm.gold==previous+8,"the second promise can be accepted")
	expect(m.politics.inbox.is_empty() and State.valid(State.capture(m)),"no outstanding reply")
	return true

func nomads() -> bool:
	var d:=N.draft(m,6,"pasture",false)
	expect(N.check(m,d)!="","pass needed for winter")
	d.rows.append(T.make(m,"migration",6,100))
	d.rows.append(T.make(m,"gold",100,6))
	var simple:=N.rate(m,d)
	d.rows.append(T.make(m,"protect",100,6))
	m.forces[1].share=.63
	var named: int=m.forces[1].leader
	var original:=m.total()
	var q:=N.rate(m,d)
	expect(q.chance>simple.chance and q.chance<100,"one guard increases the offer")
	var longer:=N.counter(m,d)
	expect(longer and longer.rows[3].term==2 and longer.rows[2].amount==8 and N.rate(m,longer).firm,"winter service instead of more gold")
	expect(N.summary(m,d).contains("остаётся 100 бойцов"),"disclose guard left behind")
	play(d)
	expect(m.family_pass() and not m.passage and m.realm.can_graze(2),"wagon permission separate")
	var id:=m.serial
	var part: Dictionary=m.forces[id]
	expect(m.total()==original and part.rows.size()==1 and part.rows[0].id==d.rows[3].squad and m.number(part)==100 and m.number(m.forces[1])==100,"only the agreed squad left")
	expect(m.forces[1].leader==named and part.share==.63 and m.forces[1].share==.63 and part.source==m.forces[1].source,"split retains commander, supply and movement")
	m.choose(1)
	expect(not m.forces[1].has("duty") and not m.preview(Vector2(-6,6)).has("error"),"rest of army remains under command")
	m.choose(id)
	expect(m.preview(Vector2(-6,6)).has("error"),"guard cannot be reassigned")
	expect(m.pack(),"pack")
	m.choose(0)
	expect(m.nav.allowed,"wagon may cross")
	m.choose(1)
	expect(not m.nav.allowed,"military border shut")
	m.end_season()
	expect(not m.forces[id].has("duty") and m.forces[id].p.distance_to(Vector2(-5,0))<10. and State.valid(State.capture(m)),"escort reaches bridge and returns to command")
	m.end_season()
	expect(m.realm.grazing_until<0 and not m.realm.can_graze(2),"lease expires")
	return true

func second_herd() -> bool:
	play(N.draft(m,10,"oath",false))
	var draft:=N.draft(m,6,"pasture",false)
	draft.rows[0].unit=-10
	var pass_families:=T.make(m,"migration",6,100)
	pass_families.term=1
	draft.rows.append(pass_families)
	draft.rows.append(T.make(m,"gold",100,6))
	expect(not N.check(m,draft).is_empty(),"short crossing permission")
	pass_families.term=4
	var budget:=m.realm.gold
	play(draft)
	expect(m.realm.clan.winter_until==2 and m.realm.grazing_until==-1 and not m.passage,"permission reserved for Boztau")
	expect(m.realm.gold==budget-8 and m.family_pass(),"one winter payment")
	var s:=State.capture(m)
	expect(State.restore(m,s) and m.realm.clan.winter_until==2,"save separate right")
	expect(m.migration.set_out(m,2),"use family crossing "+m.message)
	expect(m.realm.gold==budget-8 and not m.realm.rent_paid,"do not pay a second time")
	expect(State.valid(State.capture(m)),"save winter route")
	return true

func arrival() -> bool:
	play(N.draft(m,10,"oath",false))
	var d:=N.grazing(m,2,true)
	var budget:=m.realm.gold
	var market:=m.realm.city_treasury
	expect(d.rows[0].site==2 and d.rows[0].unit==-10 and d.rows.back().on_arrival,"Boztau appointment")
	play(d)
	expect(m.realm.gold==budget and not C.unpaid(m,2,-10).is_empty(),"no charge at signature")
	expect(C.entry(m,1,-10,true)=="" and C.entry(m,2,0,true)=="" and m.realm.gold==budget,"other pasture or herd does not trigger payment")
	var signed:=State.capture(m)
	if not State.restore(m,signed): return false
	expect(d.rows[0].delay==2 and m.realm.clan.winter_until==4,"reserve two seasons from autumn arrival")
	expect(m.migration.set_out(m,2) and m.realm.clan.zone==-1,"Boztau leave the foothills")
	m.end_season()
	m.end_season()
	var c:=m.realm.clan
	expect(c.goal==2 and c.zone==-1 and m.season==2,"two travel seasons")
	var route:=m.migration.order(m,2)
	expect(route.get("camp",false),"arrival route "+str(route))
	budget=m.realm.gold
	market=m.realm.city_treasury
	m.realm.gold=7
	expect(not m.migration.set_out(m,2) and c.zone!=2 and m.realm.gold==7,"insufficient funds prevent settlement")
	m.realm.gold=budget
	var q:=m.forecast()
	expect(q.get("lease_due",0)==8 and m.realm.gold==budget,"preview never charges")
	var autumn:=State.capture(m)
	if not m.migration.set_out(m,2): return false
	expect(c.zone==2 and m.realm.gold==budget-8 and m.realm.city_treasury==market+8,"pay on arrival")
	expect(C.unpaid(m,2,-10).is_empty() and m.Homes.Treasury.recorded(m)==m.realm.gold,"paid lease in the books")
	expect(State.restore(m,State.capture(m)),"save on pasture")
	expect(C.entry(m,2,-10,true)=="" and m.realm.gold==budget-8,"reload cannot collect twice")
	if not State.restore(m,autumn): return false
	m.end_season()
	expect(m.realm.clan.zone==2 and m.realm.clan.winter_until==4 and m.realm.gold==q.gold,"automatic arrival matches projected treasury")
	expect(State.valid(State.capture(m)) and C.unpaid(m,2,-10).is_empty(),"automatic arrival remains saveable")
	m.end_season()
	expect(m.realm.clan.winter_until<0 and not m.family_pass(),"return after two paid seasons")
	return true

func camp_fee() -> bool:
	var d:=N.grazing(m,2)
	d.rows.back().on_arrival=true
	play(d)
	if not m.pack(): return false
	var target:=March.Homes.Grazing.WINTER_CAMP
	m.realm.camp=target+Vector2(-3,0)
	m.forces[0].p=m.realm.camp
	m.choose(0)
	m.realm.gold=0
	var low:=m.preview(target)
	expect(low.get("pitch","").contains("8 золота") and not C.unpaid(m,2).is_empty(),"warn at proposed stop · "+str(low))
	m.realm.gold=20
	var order:=m.preview(target)
	expect(order.get("pitch","?")=="" and order.get("rent_due",0)==8 and m.realm.gold==20,"show rent before payment · "+str(order))
	if m.commit(target).has("error"): return false
	expect(m.realm.gold==20 and m.pitch() and m.realm.gold==12,"pay for grazing only at camp")
	expect(C.unpaid(m,2).is_empty() and not m.pitch() and m.realm.gold==12,"pitch once")
	return true

func political() -> bool:
	play(N.draft(m,101,"coalition"))
	var group:=T.league(m,100)
	expect(group.members==[100,101],"initial coalition")
	play(N.draft(m,6,"invite"))
	expect(6 not in group.members and m.politics.votes.size()==1,"vote before invitation")
	var v: Dictionary=m.politics.votes[0]
	v.yes=[100]
	v.no=[101]
	C.decide(m,v)
	expect(6 not in group.members,"tie leaves membership intact")
	play(N.draft(m,6,"invite"))
	m.end_season()
	expect(group.members.has(6) and State.valid(State.capture(m)),"majority carries")
	play(N.draft(m,101,"upgrade"))
	m.end_season()
	expect(group.military,"coalition to military")
	play(N.draft(m,101,"vote_war"))
	m.end_season()
	expect(m.politics.war(100,102) and m.politics.war(101,102),"common war")
	reset()
	play(N.draft(m,101,"military"))
	var march:=N.draft(m,101,"vote_war")
	march.rows[0].site=102
	play(march)
	var p:=m.politics
	var consent: Dictionary=p.votes.front()
	expect(consent.yes.size()==2 and N.check(m,march).contains("уже голосует"),"one question to all members")
	C.apply(m,T.make(m,"pact",101,102),p.serial+1)
	var copy:=State.capture(m)
	expect(State.restore(m,copy),"restore the ballot and subsequent pact")
	m.end_season()
	p=m.politics
	expect(p.votes.is_empty() and not p.war(100,102) and not p.war(101,102),"majority cannot break a subsequent truce")
	expect(T.has(m,101,102,["pact"]) and p.journal.any(func(x: Dictionary)->bool: return x.text.contains("Голосование отменено")),"explain why no common war")
	var notes:=p.journal.size()
	C.decide(m,consent)
	expect(p.journal.size()==notes and not p.war(100,102),"closed ballot cannot run twice")
	reset()
	play(N.draft(m,101,"military"))
	play(N.draft(m,6,"invite"))
	C.change_war(m,101,6,true)
	m.end_season()
	expect(6 not in T.league(m,100).members,"an enemy of a member may not join during the vote")
	reset()
	C.apply(m,T.make(m,"military",30,101),m.politics.serial+1)
	C.vote(m,T.make(m,"invite",101,6))
	C.vote(m,T.make(m,"invite",101,10))
	var oath:=N.draft(m,30,"oath",false)
	var old:=N.review(m,oath)
	C.change_war(m,30,102,true)
	expect(N.send(m,old).status=="stale" and m.politics.owner(30)==30,"fresh assent after a foreign war")
	var revised:=N.review(m,oath)
	expect(revised.text.contains("отдельная война") and revised.text.contains("Объединение распадётся") and revised.text.contains("Отменяется голосование"),"explain foreign obligations before the oath")
	play(oath)
	expect(m.politics.owner(30)==100 and m.politics.votes.is_empty() and not T.league(m,30) and not T.league(m,101),"independent membership and votes end on oath")
	expect(not m.politics.war(30,102) and not T.enemy(m,100,102) and not T.invaded(m,102,30),"the crown inherits no separate war")
	expect(State.restore(m,State.capture(m)) and not T.protected_by(m,30,101),"save and restore after disbanding a league")
	reset()
	C.apply(m,T.make(m,"military",30,101),m.politics.serial+1)
	T.league(m,30).members.append(6)
	C.change_war(m,30,102,true)
	C.change_war(m,102,100,true)
	play(N.draft(m,30,"oath",false))
	expect(T.league(m,101).members==[101,6] and T.protected_by(m,101,6),"remaining independent members keep their alliance")
	expect(T.invaded(m,100,102) and not m.politics.war(30,102),"the crown keeps its own defensive war")
	return true

func war() -> bool:
	play(N.draft(m,101,"defence"))
	play(N.draft(m,102,"war"))
	expect(m.realm.lands.seats[15].war and m.realm.lands.seats[31].war,"all districts at war")
	expect(T.availability(m,"call",101,100)!="","no compulsory offensive aid")
	play(N.draft(m,102,"peace"))
	expect(not m.realm.lands.seats[15].war and not T.enemy(m,100,102),"peace")
	C.change_war(m,102,100,true)
	expect(T.attacked(m,100) and T.availability(m,"call",101,100)=="","defensive help")
	play(N.draft(m,101,"call",false))
	expect(m.total()>800,"ally actually sends soldiers")
	return true

func summons() -> bool:
	for bond: String in ["coalition","defence","military"]:
		reset()
		var p:=m.politics
		var d:=N.draft(m,101,bond)
		if bond=="coalition": d.rows[0].site=102
		play(d)
		C.change_war(m,101,6,true)
		N.incoming(m)
		expect(not T.next_id(m,100,101,"call"),"no call in an offensive war")
		C.change_war(m,102,101,true)
		p.inbox.clear()
		expect(N.offer(m,101,[T.make(m,"gold",101,100)]),"routine offer before urgent letter")
		N.incoming(m)
		expect(T.next_id(m,100,101,"call")==[102],"only the actual aggressor is eligible")
		var request: Dictionary={}
		for offer: Dictionary in p.inbox:
			if offer.b==101: request=offer
		if not request or request.rows[0].kind!="call": return false
		var penalty:=0 if bond=="coalition" else T.REFUSAL
		var opening:=p.attitude(101,100)
		expect(C.refusal_cost(m,request)==penalty,"price announced")
		var snapshot:=State.capture(m)
		var goodwill:=N.review(m,N.draft(m,101,"gold"))
		expect(goodwill.text.contains("Ответ на просьбу"),"separate military request disclosed")
		expect(N.send(m,goodwill).status=="signed","can send an unrelated gift")
		expect(request in p.inbox and p.attitude(101,100)>=opening,"a separate gift never counts as refusing help")
		var pending:=N.review(m,request)
		expect(pending.firm and N.send(m,pending).status=="signed" and request not in p.inbox,"can still answer the original call")
		if not State.restore(m,snapshot): return false
		p=m.politics
		N.dismiss(m,request)
		N.dismiss(m,request)
		expect(p.attitude(101,100)==opening-penalty and not p.war(100,102),"single refusal cost")
		N.incoming(m)
		expect(not p.inbox.any(func(item: Dictionary)->bool: return item.b==101 and item.rows[0].kind=="call"),"no repeat demand")
		if not State.restore(m,snapshot): return false
		m.end_season()
		expect(m.politics.attitude(101,100)==opening-penalty,"ignoring and refusing have the same cost")
		if not State.restore(m,snapshot): return false
		p=m.politics
		var ready:=N.review(m,request)
		expect(not ready.error and ready.firm,"incoming call after load")
		if ready.error or N.send(m,ready).status!="signed": return false
		expect(p.war(100,102) and not p.war(100,6),"defend only against named enemy")
		expect(not p.attackers.has(P.key(102,100)) and not T.attacked(m,102),"intervention cannot set off another call")
		expect(m.forces.values().any(func(unit: Dictionary)->bool: return unit.has("duty")),"detachment under allied orders")
		expect(State.valid(State.capture(m)),"save after defensive intervention")
	return true

func frontier_raid() -> bool:
	m.campaign(1465,101)
	m.season=3
	m.rivals.start(0,1)
	m.realm.pitch(P.Homes.Grazing.centers[4],1)
	m.footprint()
	m.reserve.resize(1)
	var s: Dictionary=m.realm.lands.seats[12]
	s.known=true
	s.motive=m.Patrols.CONQUEROR
	play(N.draft(m,102,"defence"))
	expect(m.Patrols.can_raid(m,s) and m.guard==100,"vulnerable camp in range of another state's city")
	m.end_season()
	expect(m.season==4 and s.pressure==4 and not T.enemy(m,101,100),"one season to avert the attack")
	var before:=State.capture(m)
	expect(State.valid(before),"warning can be saved")
	play(N.draft(m,100,"guarantee"))
	expect(not m.Patrols.can_raid(m,s),"a pledge from the crown restrains the city")
	expect(not s.pressure,"the map stops warning at signature")
	if not State.restore(m,before): return false
	s=m.realm.lands.seats[12]
	m.Patrols.politics(m,s)
	expect(s.war and m.politics.war(100,101) and m.realm.lands.seats[29].war,"the city is part of the attacking kingdom")
	expect(T.attacked(m,101) and not T.attacked(m,100),"aggressor recorded correctly")
	expect(T.next_id(m,102,101,"call")==[100],"can request the promised defence against the raider's sovereign")
	var danger:=State.capture(m)
	expect(State.valid(danger) and State.restore(m,danger) and T.invaded(m,101,100),"attack survives reloading")
	if not State.restore(m,before): return false
	m.end_season()
	expect(m.politics.war(100,101) and T.invaded(m,101,100),"a real AI turn carries the same responsibility")
	reset()
	for season in 3: m.end_season()
	m.rivals.start(m.Neighbours.CONQUEROR,m.Neighbours.PROTECTOR)
	P.Squads.assign_rows(m.forces[2],m.rolls.muster(0,m.total()))
	m.end_season()
	expect(m.rivals.warning==3 and not T.attacked(m,100),"the warning from Akkala is not a war yet")
	before=State.capture(m)
	expect(State.valid(before),"the city warning can be saved")
	play(N.draft(m,6,"pact"))
	expect(m.rivals.warning==-1 and not m.realm.under_attack,"signing immediately revokes the warning")
	m.rivals.pressure(m,m.forces[2])
	expect(not m.war and not T.attacked(m,100),"Akkala abides by the new pact")
	if not State.restore(m,before): return false
	m.rivals.pressure(m,m.forces[2])
	expect(m.war and T.invaded(m,100,6) and m.politics.war(100,6),"independent attacker named on the map")
	if not State.restore(m,before): return false
	C.change_war(m,100,6,true,false)
	expect(m.war and not T.attacked(m,100),"joining an ally against Akkala does not grant another call to arms")
	return true

func aid() -> bool:
	var guards:=m.total()
	var original:=P.Squads.amount(m.realm.garrison)
	var d:=N.draft(m,6,"levy",false)
	play(d)
	expect(m.total()==guards+200 and P.Squads.amount(m.realm.garrison)==original-200,"loan does not copy")
	var u: Dictionary=m.forces[m.serial]
	var unit_id: int=u.rows[0].id
	m.choose(m.serial)
	expect(m.preview(Vector2.ZERO,1).has("error") and not m.can_divide(u),"cannot keep the loan by merging")
	u.rows[0].size_now=150
	P.Squads.assign_rows(u,u.rows)
	m.end_season()
	m.end_season()
	var returning:=m.realm.garrison.filter(func(row: Dictionary)->bool: return row.id==unit_id)
	expect(not m.forces.has(u.id) and m.total()==guards and returning.size()==1 and returning[0].size_now==150,"only survivors return")
	expect(State.valid(State.capture(m)),"restored garrison")
	return true

func service() -> bool:
	var d:=N.draft(m,101,"campaign")
	d.rows[0].supplier=101
	d.rows[0].reward=4
	d.rows[0].muster=0
	d.rows[0].site=6
	var offer:=N.review(m,d)
	if not offer.error:
		offer.draft.rows[0].reward=8
		expect(N.send(m,offer).status=="stale","a new award requires review")
	play(d)
	var task: Dictionary=T.contracts(m,100,101,["campaign"]).front()
	var id: int=task.serving
	var soldiers:=m.total()
	expect(id!=1 and task.target==Vector2(-5,0) and T.contingent(m,task).size()==1,"only a detachment, first leg to bridge")
	m.forces[id].p=task.target
	T.Service.advance(m,task)
	expect(task.assembled and task.target==m.realm.place(6),"second leg starts at agreed rendezvous")
	var redirect:=N.draft(m,101,"objective")
	redirect.rows[0].site=12
	play(redirect)
	expect(m.total()==soldiers and task.serving==id and not m.forces[1].plan and m.forces[id].plan.p==m.realm.place(12),"retarget a detached company in place")
	var fee: int=m.Economy.formation("",0,[],m.forces[id].rows).gold
	expect(C.scheduled(m,task,1,{})==-fee,"employer covers the actual wage")
	m.forces[id].p=m.realm.place(12)
	expect(C.scheduled(m,task,task.until,{})==-fee-4,"prize only after arrival")
	expect(State.restore(m,State.capture(m)),"save after retargeting")
	reset()
	C.change_war(m,102,101,true)
	d=N.draft(m,101,"mercenary")
	d.rows[0].site=102
	d.rows[0].term=1
	d.rows[0].reward=12
	d.rows[0].spoils=50
	d.rows.append(T.make(m,"gold",100,101))
	expect(N.check(m,d)!="","the employer must fund the advance")
	d.rows[1]=T.make(m,"gold",101,100)
	var start:=m.realm.gold
	play(d)
	task=T.contracts(m,100,101,["mercenary"]).front()
	id=task.serving
	expect(m.realm.gold==start+8 and C.scheduled(m,task,1,{})==0,"advance, no unearned fee")
	var employer:=m.politics.gold(m,101)
	var challenger: Dictionary=m.forces[m.spawn(m.forces[id].p,0,80,true)]
	challenger.source=15
	m.defend(id,challenger)
	var forecast:=m.encounter.forecast(0)
	var cut:=floori(forecast.gold*.5)
	if not forecast.won or not m.resolve(0): return false
	print("Contract · loot ",forecast.gold," company ",m.realm.gold-start-8," employer ",m.politics.gold(m,101)-employer)
	expect(cut>0 and m.politics.gold(m,101)==employer+cut and m.realm.gold==start+8+forecast.gold-cut,"agreed shares of actual loot")
	expect(task.get("victory",false) and C.scheduled(m,task,1,{})==-12,"victory against named opponent")
	m.close_report()
	expect(State.restore(m,State.capture(m)),"save after service victory")
	m.end_season()
	expect(m.previous_budget.get("contracts",0)==12 and not m.forces[id].has("duty"),"reward paid once before release")
	expect(State.valid(State.capture(m)),"release ledger valid")
	reset()
	expect(T.next_id(m,101,100,"mercenary").is_empty(),"no covert war by hiring a host to fight a neutral nation")
	C.change_war(m,102,100,true)
	expect(T.next_id(m,101,100,"mercenary")==[102],"employer can hire against an actual enemy")
	d=N.draft(m,101,"mercenary",false)
	d.rows[0].site=102
	d.rows[0].term=1
	d.rows.append(T.make(m,"gold",100,101))
	var garrison: int=-d.rows[0].unit
	var seat: Dictionary=m.realm.lands.seats[garrison]
	var review:=N.review(m,d)
	seat.share=.75
	expect(N.send(m,review).status=="stale","changes in the lender's available movement invalidate the review")
	seat.share=0.
	expect(N.check(m,d)!="","an exhausted garrison cannot leave on a paid mission")
	seat.share=.75
	play(d)
	id=m.serial
	m.choose(id)
	var loan: Dictionary=m.forces[id]
	expect(is_equal_approx(loan.share,.75) and T.invaded(m,100,102),"borrowed unit inherits real movement and the employer retains their defensive claim")
	var destination: Vector2=m.realm.place(15)
	var intent:=m.preview(destination,-1,false,15)
	expect(intent.get("assault",false) and intent.get("cost",0)>0,"orders against the contracted opponent available on day one")
	var from: Vector2=loan.p
	expect(not m.commit(destination,-1,false,15).has("error") and loan.p!=from,"a one-season contract allows movement before returning home")
	expect(State.restore(m,State.capture(m)),"save with a borrowed company moving on a military target")
	m.end_season()
	expect(not m.forces.has(id) and State.valid(State.capture(m)),"the one-season company returns after its order")
	return true

func commerce() -> bool:
	var d:=N.draft(m,101,"dues")
	d.rows[0].term=2
	d.rows.append(T.make(m,"cattle",101,100))
	d.rows.append(T.make(m,"trade",100,101))
	var herd: int=m.realm.livestock[9]
	play(d)
	expect(m.realm.livestock[9]==herd+500 and m.realm.gold==142 and m.realm.lands.seats[24].trade,"assets settle together")
	var q:=m.forecast()
	expect(q.get("contracts",0)==-3 and q.gold==q.gold_delta+m.realm.gold,"instalment projected")
	m.end_season()
	expect(m.politics.cash_delta==-6 and March.Homes.Treasury.recorded(m)==m.realm.gold,"second payment")
	expect(m.previous_budget.get("contracts",0)==-3 and q.gold==m.realm.gold,"projection equals cash")
	m.end_season()
	expect(m.politics.cash_delta==-6 and State.valid(State.capture(m)),"no third payment")
	return true

func routes() -> bool:
	play(N.draft(m,101,"trade"))
	expect(m.politics.trade_count(m)==1 and T.trade_partner(m,24)==101,"one partner via one market")
	expect(not T.trading(m,100,24) and T.availability(m,"trade",100,24)!="","no duplicate agreement at the capital")
	play(N.draft(m,101,"stop"))
	expect(not m.realm.lands.seats[24].trade and not m.politics.trade_count(m),"closed market and agreement")
	play(N.draft(m,24,"trade"))
	expect(T.trade_partner(m,24)==24 and T.availability(m,"trade",100,101)!="","no second signature through the state")
	play(N.draft(m,24,"tariff"))
	play(N.draft(m,101,"war"))
	expect(not T.trading(m,100,24) and not T.has(m,24,100,["tariff"]),"war ends city route and dependent tariff")
	m.campaign(1465,100,29)
	C.apply(m,T.make(m,"trade",100,101),m.politics.serial+1)
	expect(not m.realm.lands.seats[24].trade and not T.trading(m,29,24),"ruler's caravan does not belong to a local player")
	for local_site: int in [12,29]:
		m.campaign(1465,100,local_site)
		if local_site==29: play(N.draft(m,100,"powers"))
		var initial: int=m.forecast().trade
		play(N.draft(m,6,"trade"))
		var q:=m.forecast()
		expect(q.freight.share==m.SilkRoad.SHARE and q.trade==initial+m.SilkRoad.SHARE,"local trade pays for Akkala")
		play(N.draft(m,101,"trade"))
		q=m.forecast()
		expect(q.has("links") and q.links[0].hub==local_site,"own local trading post")
		m.end_season()
		expect(State.valid(State.capture(m)) and m.realm.gold==m.Homes.Treasury.recorded(m),"local caravan ledger")
	return true

func accounts() -> bool:
	var p:=m.politics
	var stock: Dictionary=p.goods[p.office]
	var grain: int=stock.grain
	var source: int=p.goods[6].grain
	play(N.draft(m,6,"grain",false))
	expect(stock.grain==grain+1 and p.goods[6].grain==source-1,"real cargo, one delivery")
	m.realm.provision=m.Economy.Provisions.OFF
	m.realm.livestock[9]=0
	var stores:=State.capture(m)
	var plan:=m.forecast()
	if not plan.has("grain_used"): return false
	expect(plan.grain_used==grain+1 and plan.sites[0].get("grain",0)==25*(grain+1),"cover the shortfall once")
	expect(m.forecast()==plan and State.capture(m)==stores,"forecast spends no sacks")
	m.end_season()
	expect(stock.grain==0 and m.previous_budget.grain_used==grain+1 and m.previous_budget.sites[0].shortage==plan.sites[0].shortage,"report matches grain used")
	var balance:=State.capture(m)
	expect(State.restore(m,balance) and m.politics.goods[100].grain==0,"load with spent grain")
	balance.politics.goods[100].grain=10
	balance.core.previous_budget.grain_used+=1
	expect(not State.valid(balance),"invalid grain receipt")
	reset()
	var d:=N.draft(m,101,"dues")
	d.rows[0].term=2
	play(d)
	m.end_season()
	d=N.draft(m,101,"dues")
	d.rows[0].term=2
	expect(N.summary(m,d).contains("Сейчас · ") and N.summary(m,d).contains("Новые условия · "),"show the old expiry and the new term")
	play(d)
	expect(m.politics.cash_delta==-6,"renewal is not an extra instalment")
	for n in 3:
		m.end_season()
	expect(m.politics.cash_delta==-12,"four payments over two terms")
	for site: int in [12,29]:
		m.campaign(1465,100,site)
		var initial:=m.realm.gold
		expect(March.Homes.Treasury.opening(m)==initial and not m.politics.cash_delta,"actual opening purse")
		var preview:=m.forecast()
		expect(preview.get("contracts",0)==(-1 if site==29 else -2),"local levy shown")
		m.end_season()
		expect(m.realm.gold==preview.gold and m.previous_budget.gold_delta==m.realm.gold-initial,"local ledger matches projection")
		expect(March.Homes.Treasury.recorded(m)==m.realm.gold and State.valid(State.capture(m)),"local purse recorded")
	return true

func fealty() -> bool:
	for subject: int in [6,101]:
		reset()
		var d:=N.draft(m,subject,"vassal",false)
		d.rows[0].amount=7
		d.rows[0].levy=3
		d.rows.append(T.make(m,"autonomy",100,subject))
		play(d)
		expect(T.availability(m,"annex" if subject==6 else "unify",subject,100)!="","cannot absorb a protected subject")
		expect(T.protected_by(m,subject,100) and T.protected_by(m,100,subject),"mutual defence under vassalage")
		var q:=m.forecast()
		expect(q.tribute==7 and not q.get("contracts",0) if subject==6 else q.get("contracts",0)==7 and q.tribute==0,"single tribute category")
		m.end_season()
		expect(m.realm.gold==q.gold and m.realm.gold==m.Homes.Treasury.recorded(m),"only the promised tribute")
		C.change_war(m,102,100,true)
		expect(T.make(m,"call",subject,100).term==3,"contracted levy length")
		play(N.draft(m,subject,"liberty"))
		expect(not T.has(m,100,subject,["autonomy","vassal"]) and not T.protected_by(m,100,subject),"release ends guarantees")
		expect(not m.forecast().tribute and not m.forecast().get("contracts",0),"no payments after liberation")
	reset()
	var terms:=N.draft(m,101,"vassal",false)
	terms.rows[0].levy=0
	terms.rows.append(T.make(m,"autonomy",101,100))
	expect(N.check(m,terms)!="","cannot guarantee one's own autonomy")
	terms.rows.pop_back()
	play(terms)
	expect(T.protected_by(m,101,100) and not T.protected_by(m,100,101),"no service when exempt")
	expect(T.availability(m,"vassal",100,101)!="","no circular dependency")
	return true

func arbitration() -> bool:
	m.campaign(1465,101,27)
	var d:=N.draft(m,28,"border")
	d.rows[0].site=19
	expect(N.summary(m,d).contains("хан Юнус"),"khan without a regional council")
	play(d)
	var trip:=m.politics.journey(m,19,true)
	expect(not trip.has("error"),"actual Shynar camp on its summer meadow: "+str(trip.get("error","")))
	var report:=m.forecast()
	expect(report.pastures[19].demand==m.realm.livestock[27] and report.sites[0].pasture==19,"one family grazes this season")
	expect(State.restore(m,State.capture(m)),"save on a far meadow")
	m.end_season()
	var row:=T.Arbitration.award(m,27)
	expect(row and T.Arbitration.user(m,row)==28 and m.politics.journey(m,19).has("error"),"next herd has the turn")
	expect(m.forecast().pastures[19].demand==m.realm.livestock[28],"second herd consumes forage exactly once")
	expect(State.restore(m,State.capture(m)),"previous report contains a regional pasture")
	m.end_season()
	expect(not T.Arbitration.award(m,27) and not T.Arbitration.permission(m,27,19),"normal rights after the award")
	m.campaign(1465,101)
	m.realm.authority=70
	expect(March.Frontier.Unions.act(m,0,"delegate",28),"delegate to common biy")
	play(N.draft(m,100,"defence"))
	d=N.draft(m,27,"border")
	expect(N.summary(m,d).contains("бий Тулеген"),"biy arbitrates the same two herds")
	play(d)
	expect(not m.politics.wars and T.has(m,101,100,["defence"]),"award is a domestic decision")
	var soldiers:=m.total()
	var duties: Array=[]
	for clan: int in [27,28]:
		var call:=N.draft(m,clan,"levy",false)
		var squad_id: int=call.rows[0].squad
		play(call)
		duties.append([m.serial,clan,squad_id])
		expect(m.forces[m.serial].has("loan") and m.forces[m.serial].rows[0].id==squad_id,"named levy detached")
		expect(not P.Squads.chosen(m.stationed(clan),[squad_id],true),"no double command")
	expect(m.total()==soldiers,"no extra soldiers created by domestic service")
	m.end_season()
	m.end_season()
	for duty: Array in duties:
		expect(not m.forces.has(duty[0]) and P.Squads.chosen(m.stationed(duty[1]),[duty[2]],true).size()==1,"retained identity on return")
	expect(State.valid(State.capture(m)) and not m.politics.wars,"service ends in peace")
	return true

func dynasty() -> bool:
	var base: int=m.court.tally(m,2).score
	var owners:=m.politics.owners.duplicate()
	var d:=N.draft(m,101,"marriage")
	var initial:=N.review(m,d)
	d.rows[0].groom=2
	d.rows[0].bride=1
	expect(initial.signature!=N.signature(m,d) and T.heir(m,d.rows[0])==2,"two distinct spouses and candidate")
	var abroad:=N.rate(m,d)
	expect(N.summary(m,d).contains("+3"),"bonus at partner's court")
	d.rows[0].residence=100
	expect(N.summary(m,d).contains("+5") and N.rate(m,d).chance<abroad.chance,"home branch affects price and council")
	play(d)
	expect(m.politics.owners==owners and m.court.tally(m,2).score==base+5,"marriage does not annex a state")
	expect(T.availability(m,"marriage",100,6)!="","no second wedding of the same household")
	var backup:=State.capture(m)
	expect(State.restore(m,backup) and m.court.tally(m,2).score==base+5,"family vote retained")
	backup.politics.ledger[0].heir=99999
	expect(not State.valid(backup),"reject unrecognised branch")
	d=N.draft(m,101,"claim",false)
	d.rows[0].site=2
	play(d)
	expect(m.court.tally(m,2).score==base+11 and m.court.nominee==-1,"support without forcing the sovereign's nomination")
	play(N.draft(m,101,"renounce",false))
	expect(m.court.tally(m,2).score==base+5 and m.court.nominee==-1,"withdraw only the signatory's vote")
	m.campaign(1465,101)
	expect(m.court.house(m,0).contains("Юнус") and not m.court.house(m,1).contains("Жанибек"),"dynasty of the active state")
	return true

func validation() -> bool:
	play(N.draft(m,6,"pass",false))
	var saved:=State.capture(m)
	saved.politics.ledger[0].kind="broken"
	expect(not State.restore(m,saved),"damaged term")
	for entry: Array in [["deal",0],["until",-1],["until",100],["end",-2],["serving",1],["target",Vector2.ZERO]]:
		saved=State.capture(m)
		saved.politics.ledger.back()[entry[0]]=entry[1]
		expect(not State.valid(saved),"bad agreement detail "+str(entry))
	var draft:=N.draft(m,101,"pass",false)
	draft.rows[0].end=m.season
	expect(not N.check(m,draft).is_empty(),"cannot pre-terminate a draft")
	expect(N.offer(m,101,[T.make(m,"gold",101,100)]) and State.valid(State.capture(m)),"well-formed incoming letter")
	for entry: Array in [["b",100],["revision",-1],["expires",40],["by",6],["seal",""]]:
		saved=State.capture(m)
		saved.politics.inbox[0][entry[0]]=entry[1]
		expect(not State.valid(saved),"bad letter "+str(entry))
	for entry: Array in [["paid",0],["end",0],["serving",1],["heir",0],["victory",true],["id",3],["amount",0]]:
		saved=State.capture(m)
		saved.politics.inbox[0].rows[0][entry[0]]=entry[1]
		expect(not State.valid(saved),"ledger fields in an incoming letter "+str(entry))
	reset()
	play(N.draft(m,101,"military"))
	play(N.draft(m,6,"invite"))
	for entry: Array in [["yes",[100,100]],["no",[100]],["members",[100,100,101]],["deadline",5],["league",0]]:
		saved=State.capture(m)
		saved.politics.votes[0][entry[0]]=entry[1]
		expect(not State.valid(saved),"invalid ballot "+str(entry))
	reset()
	play(N.draft(m,6,"protect"))
	saved=State.capture(m)
	var service: Dictionary=saved.politics.ledger.back()
	var unit: int=service.serving
	service.erase("target")
	expect(not State.valid(saved),"contract cannot lose the destination")
	saved=State.capture(m)
	saved.core.forces[unit].erase("duty")
	expect(not State.valid(saved),"orphan field duty")
	saved=State.capture(m)
	saved.core.forces[unit].loan=service.id
	expect(not State.valid(saved),"a single company cannot be promised on both sides")
	saved=State.capture(m)
	saved.politics.attackers[P.key(100,101)]=true
	expect(not State.valid(saved),"attacker without a war")
	expect(State.valid(State.capture(m)),"bad files do not change the campaign")
	m.campaign(9,101,24)
	expect(N.check(m,N.draft(m,100,"war"))!="","a governor cannot declare war")
	expect(N.check(m,N.draft(m,101,"powers"))=="","can ask the khan")
	play(N.draft(m,101,"powers"))
	expect(m.politics.mandate.autonomy,"received permission")
	return true

func third_party() -> bool:
	m.campaign(123,101,27)
	var p:=m.politics
	expect(T.trading(m,100,102),"AI courts manage their trade")
	var home:=p.gold(m,p.state)
	m.end_season()
	expect(p.state==101 and p.office==27 and p.inbox.size()>=1,"a chief hears from the khan")
	var d: Dictionary=p.inbox[0]
	expect(d.by==101 and d.rows[0].kind=="levy","khan asks for a temporary host")
	var q:=N.review(m,d)
	expect(not q.error and q.firm,"a new levy request is binding")
	var original: String=q.signature
	var mail:=Archive.Codec.new().write(State.capture(m))
	expect(State.restore(m,Archive.Codec.new().read(mail)),"save and load before reading the letter")
	p=m.politics
	q=N.review(m,p.inbox[0])
	expect(q.firm and q.signature==original,"a sealed offer must survive a round trip with the named clan squad")
	var squad: Dictionary=T.contingent(m,d.rows[0])[0]
	squad.size_now-=1
	expect(not N.rate(m,p.inbox[0]).firm,"a real change of squad size must invalidate the seal")
	squad.size_now+=1
	expect(not q.error and q.firm and N.send(m,q).status=="signed","accept an incoming offer")
	expect(p.gold(m,p.state)<home and State.valid(State.capture(m)),"payment from AI, no access to its treasury")
	var state:=State.capture(m)
	var doc:=Archive.Codec.new().write(state)
	expect(State.restore(m,Archive.Codec.new().read(doc)),"serialize real contract")
	expect(T.has(m,27,101,["levy"]),"unit stays under contract")
	for n in 10:
		m.end_season()
		expect(State.valid(State.capture(m)),"AI diplomatic turn %d"%m.season)
		if m.encounter: break
	expect(not T.has(m,27,101,["levy"]),"return of temporary command")
	return true

func foreign_winter() -> bool:
	m.campaign(1465,P.MOGHUL)
	var field: int=P.Homes.Grazing.linked[30]
	var rights:=T.contracts(m,100,30,["pasture"])
	expect(rights.size()==1,"neighbours settle winter rights in spring")
	if not rights: return false
	var permit: Dictionary=rights[0]
	var price: int=P.Homes.Grazing.LEASE
	expect(m.politics.gold(m,30)==52+price,"landlord receives winter payment at signature")
	var treasury:=m.realm.gold
	expect(permit.get("drive")==29 and permit.site==field and permit.until==4 and T.describe(m,permit).contains("Буркит"),"a named herd and a named meadow")
	var data:=State.capture(m)
	expect(State.valid(data) and State.restore(m,Archive.Codec.new().read(Archive.Codec.new().write(data))),"spring lease survives a full reload")
	var malformed:=State.capture(m)
	for row: Dictionary in malformed.politics.ledger:
		if row.has("drive"): row.drive=6
	expect(not State.valid(malformed),"a city cannot be a driven herd")
	var paid:=m.politics.gold(m,100)
	expect(not N.winter_lease(m,100) and paid==m.politics.gold(m,100),"one fee per herd")
	# Revisit the decision at the same date. The other court must be
	# able to afford it, be at peace, and have grass left to buy.
	C.finish(m,T.contracts(m,100,30,["pasture"])[0],"Отмена")
	m.politics.purses[100]=price-1
	expect(not N.winter_lease(m,100),"cash reserve")
	m.politics.purses[100]=paid
	m.politics.set_war(100,30,true)
	expect(not N.winter_lease(m,100),"no grazing across a hostile frontier")
	m.politics.set_war(100,30,false)
	m.forage[field]=0
	expect(not N.winter_lease(m,100),"no grazing on exhausted ground")
	expect(State.restore(m,data) and m.realm.gold==treasury and m.politics.gold(m,100)==paid,"no player cost or charge on reload")
	m.end_season()
	expect(m.forecast().pastures[field].demand==0 and not m.realm.can_graze(field),"no summer consumption or right for the player")
	m.end_season()
	expect(m.forecast().pastures[field].demand==0,"no autumn consumption")
	m.end_season()
	var forecast: Dictionary=m.forecast().pastures[field]
	expect(forecast.demand==m.realm.livestock[29] and forecast.demand>0,"only visiting animals consume in winter")
	var winter:=State.capture(m)
	C.change_war(m,100,30,true)
	expect(m.forecast().pastures[field].demand==0,"war sends the herd home")
	expect(State.restore(m,winter) and m.forecast().pastures[field]==forecast,"same winter forecast after reload")
	var home: Vector2=m.realm.lands.center(29)
	expect(home!=P.Homes.Grazing.centers[field],"families stay at their winter lodgings")
	m.end_season()
	expect(m.forage[field]==forecast.next,"meadow settles actual consumption once")
	expect(not T.current(m,permit) and m.forecast().pastures[field].demand==0,"foreign lease expires in spring")
	return true

func probability() -> bool:
	var d:=N.draft(m,6,"pass",false)
	d.rows.append(T.make(m,"pasture",6,100))
	var p:=m.politics
	var by_chance: Dictionary={}
	for i in 4096:
		p.seed=i
		var q:=N.rate(m,d)
		if not by_chance.has(q.chance): by_chance[q.chance]=[0,0]
		var count: Array=by_chance[q.chance]
		count[0]+=int(N.roll(m,d)<=q.chance)
		count[1]+=1
	for chance: int in by_chance:
		var n: Array=by_chance[chance]
		var observed: float=n[0]*100./n[1]
		expect(absf(observed-chance)<8.,"%d vs %.1f"%( [chance,observed] ))
	print("Consent sample (4096 seeds) ",by_chance)
	return true
