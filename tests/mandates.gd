extends SceneTree
## End-to-end campaigns on the playable scenario. No direct changes to
## resources, soldiers, agreements, election dates, trust, rolls or trophies.
const M=preload("res://valley/march.gd")
const Archive=preload("res://valley/archives.gd")
const State=Archive.State
const P=M.Sovereignty
const N=M.Negotiations
const T=M.Clauses
const Goals=M.Ambitions
var m:=M.new()
var checks:=0
var errors:=0
var route: String
# Optionally export only the final season and exact non-view outcomes of a
# fully played campaign. Native Windows checks then load the manual slot
# and play both the winning turn and the first turn of continued rule.
var endings: String
var last_playable: Dictionary
var samples: Dictionary={}

func expect(ok: bool,why: String) -> bool:
	checks+=1
	if not ok:
		errors+=1
		if errors<18: push_error("%s %s %s"%( [route,m.date(),why] ))
	return ok

func _initialize() -> void:
	if "--collect-finales" in OS.get_cmdline_user_args():
		endings=OS.get_environment("GREAT_STEPPE_QA_ENDINGS")
		if not expect(endings.is_absolute_path() and endings.get_file().begins_with("finales-") and not DirAccess.dir_exists_absolute(endings),"new isolated folder"):
			quit(1)
			return
		if not expect(DirAccess.make_dir_recursive_absolute(endings)==OK,"create folder"):
			quit(1)
			return
	var field:=M.Surface.new()
	if not field.load_fields():
		quit(1)
		return
	m.start(field.navigation,field.trail)
	for nation: int in P.STATES:
		for role: int in P.offices(nation):
			if role==nation: continue
			route=P.title(role)
			expect(district(nation,role),"local goal")
	route="Семиречье"
	expect(eastern(),"Moghul campaign")
	route="Сыгнак"
	expect(western(),"Steppe campaign")
	route="Союз кочевий"
	expect(unite(),"Kazakh council")
	route="Дорога городов"
	expect(road(),"Silk Road")
	route="Потеря владения"
	expect(loss(),"loss")
	if endings:
		expect(samples.size()==12 and Archive.write_file(endings.path_join("samples.json"),JSON.stringify(samples,"  ")),"all twelve outcomes")
	print("Mandates: %d checks, %d failed"%[checks,errors])
	quit(int(errors>0))

func reload() -> bool:
	var snap:=State.capture(m)
	var serialized:=Archive.Codec.new().write(snap)
	if not expect(State.restore(m,Archive.Codec.new().read(serialized)),"restore"): return false
	return expect(snap==State.capture(m),"roundtrip")

func settle() -> bool:
	var start:=m.season
	if m.court.pending:
		if not expect(m.court.elect(m,m.court.ranking(m)[0].id),"election"): return false
	if endings and m.ambitions.chosen and not m.ambitions.earned: last_playable=State.capture(m)
	m.end_season()
	if not expect(not m.ending and not m.encounter and m.season==start+1,"one complete season "+m.message): return false
	if not expect(not m.realm.defeated,"survive"): return false
	if not expect(State.valid(State.capture(m)),"campaign state"): return false
	if not expect(m.realm.gold==M.Homes.Treasury.recorded(m),"balanced ledger"): return false
	if not expect(m.realm.gold>=0 and m.total()>0 and m.politics.purses.values().min()>=0,"resources and troops"): return false
	for id: int in P.SEATS:
		if m.politics.local and id!=m.politics.office: continue
		if not expect((m.politics.owner(id)==m.politics.state)==m.realm.controls(id),"governance of "+P.title(id)): return false
	return true

func goal(tag: int) -> bool:
	if not expect(m.ambitions.pending==tag and tag in m.ambitions.earned,"earned goal "+str([m.ambitions.pending,m.politics.progress,m.ambitions.issue])): return false
	if not reload(): return false
	var saved: Dictionary=m.ambitions.earned[tag].duplicate(true)
	if not expect(saved.get("holder")==m.politics.leader(m,m.politics.office),"credit the acting head, even after reload"): return false
	var older:=State.capture(m)
	older.ambitions.earned[tag].holder=42
	expect(not State.valid(older),"reject broken chronicle entry")
	older.ambitions.earned[tag].erase("holder")
	expect(State.valid(older),"read chronicle without personal credit")
	var label:=""
	if endings:
		if not expect(last_playable and last_playable.core.season+1==m.season and not m.court.pending and not last_playable.court.pending,"final season"): return false
		label="ending-%d-%d"%[m.politics.office,tag]
		var folder:=endings.path_join(label)
		var file:=folder.path_join("campaign-1.json")
		if not expect(DirAccess.make_dir_recursive_absolute(folder)==OK and Archive.write_file(file,Archive.document(last_playable)),"save final season"): return false
		last_playable=Archive.read_one(file).get("state",{})
		if not expect(not last_playable.is_empty(),"read final season"): return false
		samples[label]={"season":last_playable.core.season,"route":tag,"office":m.politics.office,"sha256":FileAccess.get_sha256(file).to_upper(),
			"campaign":Archive.Codec.new().write(last_playable).sha256_text().to_upper(),
			"following":[Archive.Codec.new().write(State.capture(m)).sha256_text().to_upper()]}
	m.ambitions.continue_reign()
	if not settle(): return false
	if endings: samples[label].following.append(Archive.Codec.new().write(State.capture(m)).sha256_text().to_upper())
	print("Victory ",route," S",saved.season," troops ",saved.troops," people ",saved.people," gold ",saved.gold)
	return expect(m.ambitions.earned[tag]==saved and not m.ambitions.pending and not m.ambitions.chosen,"continue once")

func district(nation: int,role: int) -> bool:
	m.campaign(145763,nation,role)
	if not P.tribe(role):
		if not expect(m.realm.lands.act(m,role,"build"),"city upgrade "+m.message): return false
	for season in 4:
		if P.tribe(role) and season in [0,2]:
			var trip:=m.politics.journey(m,-2 if season==0 else -1,true)
			if not expect(not trip.has("error"),"families "+str(trip.get("error",""))): return false
		if not settle(): return false
		if season==1 and not reload(): return false
	return goal(Goals.ROLE)

func propose(id: int,k: String,offer:=true,price:=0) -> bool:
	var d:=N.draft(m,id,k,offer)
	if price: d.rows[0].amount=price
	var ticket:=N.review(m,d)
	if not expect(not ticket.error,"draft %d %s %s"%[id,k,ticket.error]): return false
	if not ticket.single and ticket.chance<100:
		var revised:=N.counter(m,d)
		if revised: ticket=N.review(m,revised)
	var answer:=N.send(m,ticket)
	return expect(answer.status in ["signed","action"],"%s with %d %s %s"%( [k,id,answer.status,answer.text] ))

func eastern() -> bool:
	m.campaign(1223,P.MOGHUL)
	if not propose(10,"envoy"): return false
	for i in 12:
		if m.politics.owner(10)!=P.MOGHUL:
			if m.politics.attitude(10,P.MOGHUL)<50:
				if not propose(10,"gold",true,16): return false
			else:
				if not propose(10,"oath",false): return false
		if not settle(): return false
		if m.ambitions.pending: return goal(Goals.ROLE)
	return false

func western() -> bool:
	m.campaign(1223,P.STEPPE)
	for site: int in [6,12]:
		if not propose(site,"trade"): return false
	for i in 16:
		if not settle(): return false
		if m.ambitions.pending: return goal(Goals.ROLE)
	return false

func unite() -> bool:
	m.campaign(1223,P.KAZAKH)
	if not m.ambitions.track(m,Goals.OATH): return false
	if not propose(6,"trade"): return false
	for site: int in [10,30]:
		if not propose(site,"envoy"): return false
	for i in 24:
		for id: int in [10,30]:
			if m.politics.owner(id)==P.KAZAKH or not T.contacts(m,id): continue
			if m.politics.attitude(id,P.KAZAKH)<48:
				if not propose(id,"gold",true,16): return false
			elif not propose(id,"oath",false): return false
		if not settle(): return false
		if i==20 and not reload(): return false
	return goal(Goals.OATH)

func road() -> bool:
	m.campaign(0,P.KAZAKH)
	if not m.ambitions.track(m,Goals.TRADE): return false
	if not expect(M.Economy.Provisions.cycle(m) and m.realm.provision==24,"buy food once wages and the reserve are covered"): return false
	if not propose(6,"trade"): return false
	for i in 40:
		for site: int in [15,24,31]:
			if not T.trading(m,100,site) and not propose(site,"trade"): return false
		if m.realm.lands.seats[12].level<6 and m.realm.lands.error(m,12,"build")=="":
			if not m.realm.lands.act(m,12,"build"): return false
		if not settle(): return false
		if m.ambitions.pending: break
	if not goal(Goals.TRADE): return false
	var existing:=m.total()
	for t in range(m.season,200):
		if not settle(): return false
		if existing!=m.total():
			print("S",m.season," army ",existing," -> ",m.total()," field ",m.in_field()," shortage ",m.previous_budget.crisis," cash ",m.realm.gold," camp ",m.realm.livestock[9]," desertions ",m.previous_budget.troops_delta)
			existing=m.total()
		if m.season%10==0:
			if not reload(): return false
			m.choose(1)
			if not expect(m.own() and m.left(m.movers())>0,"mobile army "+str(m.forces.get(1,{}))): return false
	print("Long game S",m.season," elections ",m.court.decisions," troops ",m.total()," cash ",m.realm.gold," population ",m.realm.total(m.realm.population)," food crises ",m.ambitions.hunger)
	return expect(m.ambitions.winters==50 and m.court.decisions>=4,"50 winters")

func loss() -> bool:
	m.campaign(192,P.KAZAKH,29)
	for season in 200:
		if m.realm.defeated: break
		if m.politics.mandate.choice>=0: m.politics.inheritance(m,true)
		m.end_season()
		if not expect(not m.encounter and not m.ending and m.season==season+1,"progress through the shortages"): return false
	var totals:=m.ambitions.totals(m)
	print("Loss scenario S",m.season," people ",totals.people," hunger ",totals.hunger," gold ",totals.gold)
	if not expect(m.realm.defeated and totals.hunger>0 and not m.ambitions.earned,"last household lost"): return false
	m.end_season()
	return expect(totals==m.ambitions.totals(m) and not State.safe(m),"defeat is final")
