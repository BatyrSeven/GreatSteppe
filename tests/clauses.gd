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
	d.seal=N.signature(m,d)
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

func _initialize() -> void:
	var field:=M.Surface.new()
	if not field.load_fields():
		quit(1)
		return
	m.start(field.navigation,field.trail)
	for k: String in T.KINDS:
		current=k
		if apply_term(k): passed.append(k)
	print("Signed, saved and restored ",passed.size(),"/",T.KINDS.size()," · ",", ".join(passed))
	current="all"
	expect(passed.size()==T.KINDS.size(),"not all clauses passed")
	print("Clauses: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)
