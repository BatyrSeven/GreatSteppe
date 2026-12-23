extends SceneTree
## Exercise the production campaign against the baked terrain.
const March=preload("res://valley/march.gd")
const Surface=preload("res://valley/surface.gd")
const Pact=March.Treaties
const Homes=March.Homes
const Routes=March.Routes
var m:=March.new()
var checks:=0
var failures:=0

func _initialize() -> void:
	var field:=Surface.new()
	if not field.load_fields():
		push_error("No terrain")
		quit(1)
		return
	m.start(field.navigation,field.trail)
	var scenarios: Array[Callable]=[graph,constraints,shelter,sequence]
	for scenario in scenarios:
		m.reset()
		expect(scenario.call()==true,"Incomplete "+scenario.get_method())
	print("Stories: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

const State=preload("res://valley/campaign_state.gd")
const Stories=March.Petitions
const C=Homes.CAMP

func seat(id: int,loyalty:=62) -> void:
	var s: Dictionary=m.realm.lands.seats[id]
	s.known=true
	s.attached=true
	s.pledged=0
	s.loyalty=loyalty

func prepare(id: String) -> int:
	if Stories.nodes[id].trigger in ["family","governor"]:
		var site:=29 if Stories.nodes[id].trigger=="family" else 12
		m.campaign(34,100,site)
		return site
	m.campaign(34)
	m.season=2
	var r:=m.realm
	var land:=r.lands
	r.prisoners=50
	r.missing=18
	m.forage[0]=2500
	if id in ["chief","blades","union"]:
		seat(27,35)
		if id=="union":
			seat(28)
			land.unions[0]=March.Frontier.Unions.fresh(27,1)
			land.unions[0].tension=25
		return 27
	if id in ["city","mill","occupied"]:
		seat(12)
		if id=="occupied":
			land.seats[12].rows=[]
			land.seats[15].known=true
			land.act(m,15,"war")
			var u: Dictionary=m.forces[m.spawn(land.gate(12),400,0,true)]
			u.source=15
			March.Occupation.capture(m,12,u)
			land.holds[12].due-=1
		return 12
	if id=="envoys": return 12
	if id in ["salt","brokenroad","warehouse"]:
		land.seats[12].standing=40
		land.act(m,12,"trade")
		if id=="brokenroad":
			var foe:=m.spawn(Vector2(-68,0),100,0,true)
			m.forces[foe].source=15
			land.seats[15].known=true
			land.act(m,15,"war")
		return 12
	if id=="winterled":
		m.season=3
		m.petitions.wind_plot=0
		m.petitions.wind_until=3
	if id=="road": m.pack()
	return C

func resources(site: int) -> Dictionary:
	var r:=m.realm
	var s: Dictionary=r.lands.seats.get(site,{})
	return {"gold":r.gold,"authority":r.authority,"herd":r.livestock[site],"people":r.population[site],
		"camp":r.livestock[C],"home":r.population[C],"prisoners":r.prisoners,"missing":r.missing,
		"standing":s.get("standing",0),"loyalty":s.get("loyalty",0),"grass":m.forage[0],
		"tension":r.lands.unions.get(0,{}).get("tension",0),
		"delay":r.lands.holds.get(site,{}).get("due",0),"shelter":int(m.petitions.wind_plot>=0)}

func graph() -> bool:
	expect(not Stories.validate_graph(),"Every node is reachable, all lines, conditions and effects exist")
	var count:=0
	for id: String in Stories.nodes:
		for c: Dictionary in Stories.nodes[id].choices:
			var tag:=id+"."+str(c.id)
			var site:=prepare(id)
			m.petitions.issue(m,id,site)
			var data:=State.capture(m)
			expect(State.restore(m,data),"Restore before "+tag)
			var turn:=m.season
			var before:=resources(site)
			var err:=m.petitions.problem(m,c)
			expect(not err,"Ready "+tag+" "+err)
			if err: continue
			var effects:=m.petitions.amounts(m,c)
			expect(m.petitions.answer(m,id,turn,c.id),"Apply "+tag)
			var after:=resources(site)
			for k: String in c.effect:
				expect(effects[k]==c.effect[k] and after[k]-before[k]==effects[k],"Real ledger matches "+tag+" "+k)
			var result:=State.capture(m)
			expect(State.valid(result),"Save reply "+tag)
			expect(not m.petitions.answer(m,id,turn,c.id) and result==State.capture(m),"No repeat "+tag)
			expect(State.restore(m,data) and m.petitions.answer(m,id,turn,c.id) and State.capture(m)==result,"Exact replay "+tag)
			if c.next:
				m.season+=int(c.delay)-1
				m.petitions.turn(m)
				expect(not m.petitions.current,"Still waiting "+tag)
				m.season+=1
				m.petitions.turn(m)
				expect(m.petitions.current.id==c.next and m.petitions.current.site==site,"Follow-up "+tag)
			count+=1
	expect(count==72 and count==Stories.nodes.size()*2,"All 72 outcomes")
	return true

func reply(key: String) -> bool:
	var v:=m.petitions.current
	return v and m.petitions.answer(m,v.id,v.opened,key)

func constraints() -> bool:
	m.campaign(9)
	m.petitions.issue(m,"axle",C)
	m.realm.gold=8
	var data:=State.capture(m)
	expect(not reply("lend") and data==State.capture(m),"Short one coin")
	m.realm.gold+=10
	expect(not m.petitions.answer(m,"axle",1,"lend") and not reply("delete"),"Stale and unknown choice")
	m.ending=true
	expect(not reply("lend"),"No reaction while neighbours move")
	m.ending=false
	var due:=m.season+3
	expect(reply("lend") and m.petitions.follow.due==due,"Seal")
	var deposit:=State.capture(m)
	forged(deposit)
	for i in 3: m.end_season()
	var result:=State.capture(m)
	expect(m.petitions.current.id=="return","Return through live seasons")
	expect(State.restore(m,deposit),"Load while merchant is travelling")
	for i in 3: m.end_season()
	expect(result==State.capture(m),"Same event after reload")
	expect(reply("coin") and m.petitions.gold_delta==10,"Gain once")
	var cash:=m.realm.gold
	m.end_season()
	expect(m.realm.gold==cash+m.previous_budget.gold_delta and not reply("coin"),"No residual pay")
	prepare("brokenroad")
	expect(12 in m.petitions.candidates(m,"blocked",0),"Blocked trader can petition")
	m.petitions.issue(m,"brokenroad",12)
	expect(reply("store"),"Leave cargo")
	m.season+=2
	m.petitions.turn(m)
	expect(not reply("deliver"),"Ambush still blocks delivery")
	m.forces[1].p=Vector2(-68,6)
	expect(reply("deliver"),"Escorted delivery")
	var site:=prepare("chief")
	m.petitions.issue(m,"chief",site)
	m.realm.lands.seats[site].attached=false
	expect(not reply("herd"),"No transfer to released clan")
	site=prepare("union")
	m.petitions.issue(m,"union",site)
	m.realm.lands.unions.clear()
	expect(not reply("turns"),"No stale council")
	site=prepare("occupied")
	m.petitions.issue(m,"occupied",site)
	expect(m.realm.lands.act(m,15,"peace") and not reply("stay"),"No bribe after peace")
	m.reset()
	m.realm.authority=100
	m.petitions.issue(m,"saddle",C)
	expect(reply("gift") and m.petitions.history[0].applied.authority==0,"Effective gain shown at cap")
	return true

func forged(data: Dictionary) -> void:
	var draft:=data.duplicate(true)
	draft.petitions.follow.id="mill"
	expect(not State.valid(draft),"No redirect")
	draft=data.duplicate(true)
	draft.petitions.history[0].applied.gold=900
	expect(not State.valid(draft),"No altered amount")
	draft=data.duplicate(true)
	draft.petitions.history[0].choice="inject"
	expect(not State.valid(draft),"Unknown choice")
	draft=data.duplicate(true)
	draft.petitions.follow.site=21
	expect(not State.valid(draft),"Unknown recipient")
	draft=data.duplicate(true)
	draft.petitions.last["other"]=8
	expect(not State.valid(draft),"Invalid story key")

func shelter() -> bool:
	prepare("winter")
	m.petitions.issue(m,"winter",C)
	var draft:=State.capture(m)
	draft.petitions.current.plot=-1
	expect(not State.valid(draft),"No invalid pasture")
	draft.petitions.current.plot=9999
	expect(not State.valid(draft),"No out of bounds pasture")
	expect(reply("wind"),"Build windbreak")
	expect(State.restore(m,State.capture(m)),"Shelter survives load")
	m.end_season()
	expect(m.season==3 and m.forecast().pastures[0].rate==0 and m.forecast().pastures[1].rate==-8,"Local winter protection")
	m.end_season()
	expect(m.petitions.wind_plot==-1 and m.previous_budget.pastures[0].rate==0,"Expires after settlement")
	m.season=7
	expect(m.forecast().pastures[0].rate==-8,"No perpetual benefit")
	return true

func run_years(seed: int) -> Array:
	m.campaign(seed)
	var ids: Array=[]
	var recent: Dictionary={}
	for t in 40:
		m.end_season()
		if m.court.pending: m.court.elect(m,m.court.candidates[0])
		var v:=m.petitions.current
		if v and v.opened==m.season:
			expect(m.season-recent.get(v.id,-99)>=Stories.REST,"No repeated story in eight years")
			ids.append(v.id)
			recent[v.id]=m.season
		expect(not m.petitions.gold_delta and not m.petitions.history,"No cost for an ignored visitor")
		expect(State.valid(State.capture(m)),"Campaign valid on turn "+str(t+1))
	return ids

func sequence() -> bool:
	print("Validated ",Stories.nodes.size()," stories, all ",Stories.nodes.size()*2," choices")
	var a:=run_years(7)
	var b:=run_years(8)
	expect(a.size()>=5 and a!=b and a==run_years(7),"Distinct campaigns and stable sequence")
	print("Visitors 7 ",a," / 8 ",b)
	m.reset()
	m.end_season()
	expect(not m.petitions.current,"Simulation without actors")
	return true
