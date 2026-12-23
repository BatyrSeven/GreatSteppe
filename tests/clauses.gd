extends SceneTree
## Every term offered by the desk is signed, saved, restored and advanced in
## its own campaign. The partner's seal isolates compliance from chance rolls.
const M=preload("res://valley/march.gd")
const Archive=preload("res://valley/archives.gd")
const State=Archive.State
const N=M.Negotiations
const C=N.C
const T=N.T
const P=T.P
var m:=M.new()
var checks:=0
var failures:=0
var current: String
var passed:=PackedStringArray()

func expect(ok: bool,why: String) -> bool:
	checks+=1
	if not ok:
		failures+=1
		push_error(current+" / "+why)
	return ok

func reset(nation:=100,office:=-1) -> void:
	m.campaign(1465,nation,office)
	m.realm.clan.contact=true
	for seat: Dictionary in m.realm.lands.seats.values(): seat.known=true

func set_up(kind: String) -> Dictionary:
	var partner:=101
	var offer:=true
	var extra: Array=[]
	match kind:
		"pass","migration":
			partner=6
			offer=false
		"invite","leave","dissolve","upgrade","expel":
			C.apply(m,T.make(m,"coalition",100,101),1)
			if kind=="invite": partner=6
			if kind=="expel": T.league(m,100).members.append(6)
		"join_league":
			C.apply(m,T.make(m,"military",101,102),1)
		"vote_war":
			C.apply(m,T.make(m,"military",100,101),1)
		"call":
			C.apply(m,T.make(m,"defence",100,101),1)
			C.change_war(m,102,100,true)
			offer=false
		"tariff","stop":
			C.apply(m,T.make(m,"trade",100,101),1)
		"peace","truce","all_peace","reparations","withdraw","annex":
			partner=6
			if kind=="all_peace":
				C.apply(m,T.make(m,"military",100,101),1)
				C.change_war(m,101,6,true)
			C.change_war(m,100,6,true)
			if kind in ["annex","withdraw"]: m.realm.occupied=true
			if kind=="annex": offer=false
			if kind=="reparations": extra.append(T.make(m,"peace",100,6))
		"prisoner": m.realm.prisoners=20
		"pasture":
			partner=6
			offer=false
			extra.append(T.make(m,"migration",6,100))
		"respite": partner=29
		"oath":
			offer=false
			partner=30
		"border":
			reset(101,27)
			partner=28
		"join_war":
			C.change_war(m,101,102,true)
		"mercenary":
			offer=false
			C.change_war(m,102,100,true)
			extra.append(T.make(m,"gold",100,101))
		"objective":
			C.apply(m,T.make(m,"campaign",100,101),1)
		"mediate":
			C.change_war(m,100,102,true)
		"embargo","sever":
			C.apply(m,T.make(m,"trade" if kind=="embargo" else "defence",100,102),1)
		"land","unify","vassal": offer=false
		"liberty","autonomy":
			C.apply(m,T.make(m,"vassal",101,100),1)
		"support_exit": C.apply(m,T.make(m,"vassal",101,102),1)
		"patron": reset(100,29)
		"claim","renounce":
			offer=false
			if kind=="renounce": C.apply(m,T.make(m,"claim",101,100),1)
		"abdicate":
			offer=false
			C.change_war(m,100,101,true)
			m.realm.lands.seats[24].occupied=true
		"petition","powers":
			reset(100,12)
			partner=100
			if kind=="petition": C.change_war(m,100,102,true)
		"revoke","end":
			partner=6
			C.apply(m,T.make(m,"pass",6,100),1)
			m.sync_access()
		"envoy":
			partner=18
			m.realm.lands.seats[partner].known=false
	var d:=N.draft(m,partner,kind,offer)
	d.rows.append_array(extra)
	return d

func apply_term(k: String) -> bool:
	reset()
	var d:=set_up(k)
	if not expect(State.valid(State.capture(m)),"setup invalid"): return false
	d.by=d.b
	d.seal=N.pledge(m,d)
	var before:=State.capture(m)
	var ticket:=N.review(m,d)
	if not expect(not ticket.error,ticket.error+" "+str(d.rows)): return false
	if not expect(before==State.capture(m),"review changed world"): return false
	var answer:=N.send(m,ticket)
	if not expect(answer.status in ["signed","action","vote"],str(answer)): return false
	var applied:=State.capture(m)
	if not expect(State.valid(applied),"invalid after signing"): return false
	if not expect(N.send(m,ticket).status in ["duplicate","stale"] and State.capture(m)==applied,"double click repeated effect"): return false
	if not expect(State.restore(m,applied),"cannot restore"): return false
	if not expect(State.valid(State.capture(m)),"invalid after restore"): return false
	if k=="patron":
		var local:=m.politics
		var original:=local.state
		if not expect(local.mandate.choice==local.office and local.mandate.patron==d.b,"awaiting the local head's answer"): return false
		if not expect(local.inheritance(m,false) and local.state==original,"can retain allegiance"): return false
		if not expect(State.restore(m,applied),"reload patron offer"): return false
		if not expect(m.politics.inheritance(m,true) and m.politics.state==d.b,"accept new patron"): return false
	for i in 2:
		var season:=m.season
		m.end_season()
		for j in 12:
			if not m.encounter: break
			if not expect(State.capture(m).is_empty() and m.resolve(0),"resolve intervening battle"): return false
			m.close_report()
		if not expect(not m.encounter and not m.ending and m.season==season+1,"unfinished turn"): return false
		if not expect(State.valid(State.capture(m)),"invalid after season "+str(i+1)): return false
	return true

func signed_offer(d: Dictionary) -> Dictionary:
	d.by=d.b
	if not expect(N.check(m,d)=="",N.check(m,d)): return {}
	d.seal=N.pledge(m,d)
	return N.review(m,d)

func districts() -> void:
	current="districts"
	reset()
	var p: P=m.politics
	var offer:=N.draft(m,101,"land",false)
	var id: int=offer.rows[0].site
	var villagers:=P.Frontier.Villages.names
	var same_market:=offer.duplicate(true)
	same_market.rows.append(T.make(m,"trade",100,101))
	expect(N.check(m,same_market)!="","reopening a surrendered market")
	var bogus:=offer.duplicate(true)
	bogus.rows[0].taker=6
	bogus.b=6
	expect(N.check(m,bogus)!="","cannot give a district to a market")
	offer.rows.append(T.make(m,"gold",100,101))
	var ticket:=signed_offer(offer)
	if not ticket: return
	for name: String in [villagers[id+1],villagers[id+2],"охрана","ремесло","налог"]:
		expect(ticket.text.contains(name),"missing "+name)
	var start: int=m.realm.gold
	m.realm.population[id]+=1
	expect(N.send(m,ticket).status=="stale" and m.realm.gold==start and not m.realm.controls(id),"population changed before seal")
	ticket=signed_offer(offer)
	p.owners[id]=102
	expect(N.send(m,ticket).status=="stale" and m.realm.gold==start and not m.realm.controls(id),"lost territory before seal")
	p.owners[id]=101
	C.apply(m,T.make(m,"trade",100,101),1)
	offer.rows.append(T.make(m,"land",100,101))
	ticket=signed_offer(offer)
	if not ticket: return
	var own: int=offer.rows[2].site
	var guardians:=m.stationed(id).duplicate(true)
	expect(ticket.text.contains("Прекращается"),"displaced market missing from review")
	expect(N.send(m,ticket).status=="signed","territory exchange")
	expect(m.realm.controls(id) and p.owner(id)==100 and not m.realm.controls(own) and p.owner(own)==101,"districts swapped")
	expect(m.realm.gold==start-8 and guardians==m.stationed(id),"one payment, preserved garrison")
	expect(not T.trading(m,100,101) and not m.realm.lands.seats[id].trade,"stale trade removed")
	expect(State.restore(m,State.capture(m)),"save after exchange")
	for origin: int in P.STATES:
		for crown: int in P.STATES:
			if origin==crown: continue
			reset(origin,origin)
			p=m.politics
			var initial: int=p.gold(m,origin)+p.gold(m,crown)
			var ruler:=p.leader(m,crown)
			var expected:=p.domains(origin)+p.domains(crown)
			var key:=p.title_of_goal()
			ticket=signed_offer(N.draft(m,crown,"unify",true))
			if not ticket: continue
			if not expect(N.send(m,ticket).status=="signed","one throne"): continue
			expect(p.leader(m,crown)==ruler and m.realm.gold==initial and p.purses[origin]==0,"court and treasury")
			expect(p.origin()==origin and p.state==crown and p.office==crown and p.title_of_goal()==key,"mandate followed player")
			for seat: int in expected:
				expect(p.owner(seat)==crown and m.realm.controls(seat),"missing subjects")
			expect(not T.contacts(m,origin) and T.availability(m,"war",crown,origin)!="","old crown still sovereign")
			expect(State.restore(m,State.capture(m)),"save after ceding crown "+str([origin,crown]))
			m.end_season()
			expect(State.valid(State.capture(m)),"turn after unification")

func _initialize() -> void:
	var field:=M.Surface.new()
	if not field.load_fields():
		quit(1)
		return
	m.start(field.navigation,field.trail)
	districts()
	for k: String in T.KINDS:
		current=k
		if apply_term(k): passed.append(k)
	print("Signed, saved and restored ",passed.size(),"/",T.KINDS.size()," · ",", ".join(passed))
	current="all"
	expect(passed.size()==T.KINDS.size(),"not all clauses passed")
	print("Clauses: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)
