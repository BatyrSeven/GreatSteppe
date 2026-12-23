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
	var scenarios: Array[Callable]=[lineage,pledge,brothers,banner,delegates,dispute,handover,recovery,generations]
	for scenario in scenarios:
		m.reset()
		expect(scenario.call()==true,"Incomplete "+scenario.get_method())
	print("Court: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

const State=preload("res://valley/campaign_state.gd")
const Archive=preload("res://valley/archives.gd")

func campaign() -> void:
	m.campaign(771)
	m.rivals.start(m.Neighbours.TRADER,m.Neighbours.ENVOY)

func lineage() -> bool:
	campaign()
	var c:=m.court
	expect(c.title=="Керей" and c.princes[2].father==0 and c.princes[3].father==1,"Two founding lines")
	expect(c.candidates==[1,2,3],"Only eligible sultans stand")
	expect(not c.act(m,"nominate",0) and not c.act(m,"nominate",4),"Neither incumbent nor invented claimant")
	expect(c.tally(m,2).kin>c.tally(m,1).kin and c.tally(m,1).rank>c.tally(m,2).rank,"Age and descent are separate")
	expect(c.ranking(m)[0].score==21 and c.ranking(m)[1].score==19,"Auditable opening vote")
	expect(c.forecast(m,2).dispute and not c.pending,"Close count, no premature election")
	expect(not c.elect(m,2) and not c.act(m,"retire",0),"No early turnover")
	return true

func pledge() -> bool:
	campaign()
	var c:=m.court
	var gold:=m.realm.gold
	expect(c.act(m,"nominate",1) and c.tally(m,1).favour==15,"Incumbent endorsement depends on authority")
	expect(not c.act(m,"nominate",2) and c.nominee==1,"One recommendation in a year")
	expect(c.act(m,"marry",3,0) and c.alliances[0]==1 and c.supporters[0]==3,"Marriage changes branch")
	expect(c.marriages[0].bride=="Айганым" and c.marriages[0].prince==3,"Named marriage ties the officer to this branch")
	expect(m.realm.gold==gold-20 and c.spent==20 and c.voice(m,0)==11,"Cost and influence exactly once")
	expect(not c.act(m,"marry",3,1) and not c.act(m,"back",2,0),"No instant second marriage or broken alliance")
	expect(c.act(m,"back",1,0) and not c.act(m,"back",3,0),"A related prince may be backed once")
	m.realm.authority=40
	expect(c.tally(m,1).favour==10,"Reckon authority at election")
	return true

func brothers() -> bool:
	campaign()
	var c:=m.court
	expect(c.relation(0,1)==-25 and c.relation(1,0)==-25,"Mutual rivalry")
	expect(c.act(m,"back",2,1) and c.voice(m,0)==4,"Sharing a cause with a rival splits votes")
	expect(c.act(m,"feast",1,0) and c.relation(0,1)==10 and c.voice(m,0)==6,"Feast repairs support")
	expect(not c.act(m,"feast",1,0) and m.realm.gold==133,"One reconciliation")
	expect(c.act(m,"appoint",0,0) and c.voice(m,0)==12 and not c.act(m,"appoint",0,1),"Sole senior post")
	for i in 4: m.end_season()
	expect(c.act(m,"appoint",0,1) and c.relation(1,0)==-10,"Removal strains the relationship")
	expect(c.act(m,"feast",1,0) and c.relation(1,0)==25 and c.voice(m,0)==8,"Two allies support one cause")
	expect(c.senior==1 and m.leaders.people[0].level==0,"Military rank independent of office")
	return true

func banner() -> bool:
	campaign()
	m.choose(1)
	if not m.appoint(0) or not m.treaty(true): return false
	var c:=m.court
	var general: Dictionary=m.leaders.people[0]
	var name: String=general.name
	var order:=m.commit(m.forces[2].p,2)
	if order.has("error") or not m.encounter: return false
	expect(m.encounter.ours.commander.name==name and m.resolve(0),"Deployed commander's battle")
	expect(general.battles==1 and general.fame==67 and general.loyalty==86 and c.relation(0,1)==-27,"Known officer changes loyalties")
	m.close_report()
	expect(c.tally(m,2).names.contains(name) and is_same(general,m.leaders.leading(m.forces[1])),"Same person on the rolls and council")
	general.fame=100
	expect(c.voice(m,0)==11 and not c.candidates.has(0),"Fame grants influence, no title")
	general.dead=true
	m.forces[1].leader=-1
	expect(c.voice(m,0)==0 and not c.tally(m,2).names.contains(name),"Dead supporters lose their voice")
	expect(not c.act(m,"marry",2,0) and not c.act(m,"back",2,0),"No promises from the dead")
	return true

func delegates() -> bool:
	campaign()
	var c:=m.court
	var r:=m.realm
	var old_city:=c.voice(m,1)
	var old_clan:=c.voice(m,2)
	r.clan.act(m,"meet")
	r.clan.act(m,"gift")
	r.clan.accept(m,false)
	expect(c.voice(m,2)==old_clan+floori(r.clan.loyalty/10.) and c.mandate(m,2).contains("Бозтау"),"Families gain a representative")
	m.accords.annex(m,true)
	expect(c.voice(m,1)==old_city+4 and c.mandate(m,1).contains("Аккалы"),"The governor speaks for the city")
	r.clan.loyalty=32
	c.pending=true
	expect(c.elect(m,1) and r.clan.loyalty==18 and r.clan.ultimatum==1,"Ignoring the tribe can put the oath at risk")
	return true

func dispute() -> bool:
	campaign()
	var c:=m.court
	var first:=c.ranking(m)[0] as Dictionary
	var votes:=c.forecast(m,first.id)
	expect(votes.dispute and votes.authority==-10,"Visible cost of a narrow mandate")
	c.pending=true
	var before:=State.capture(m)
	expect(not c.act(m,"marry",2,1) and not c.act(m,"appoint",0,0),"Votes are sealed during election")
	expect(c.elect(m,first.id) and m.realm.authority==50 and c.disputed==1 and m.accords.standing==0,"Unresolved dispute")
	expect(not c.elect(m,first.id),"Never apply the same vote twice")
	expect(State.restore(m,before),"Restore election")
	c=m.court
	var gold:=m.realm.gold
	expect(c.elect(m,first.id,true) and m.realm.gold==gold-24 and m.realm.authority==58,"Paid settlement")
	expect(m.accords.standing==10 and c.history[0].paid==24,"Compromise protects diplomacy")
	expect(State.restore(m,before),"Reload a second time")
	c=m.court
	m.realm.gold=0
	m.realm.authority=25
	expect(not c.elect(m,first.id,true) and not c.elect(m,3),"Reject debt and insufficient authority")
	expect(c.elect(m,first.id) and m.realm.gold==0,"Free legitimate path even during a crisis")
	return true

func handover() -> bool:
	campaign()
	var c:=m.court
	c.act(m,"nominate",1)
	for i in 20: m.end_season()
	expect(m.season==20 and c.pending and m.message.contains("Совет"),"Accession after fifth winter")
	var before:=State.capture(m)
	m.end_season()
	expect(before==State.capture(m) and not m.ending,"Cannot skip an election")
	var quote:=c.forecast(m,1)
	expect(not quote.dispute and not quote.force and quote.gold==0,"Endorsement ensures clear result")
	expect(c.elect(m,1) and c.ruler==1 and c.title=="Жанибек" and c.next_spring==64,"Service passes to chosen ruler")
	expect(c.candidates.size()==3 and 1 not in c.candidates and c.history.size()==1,"Next generation")
	var result:=State.capture(m)
	expect(State.valid(result),"Valid new reign")
	expect(State.restore(m,before) and m.court.elect(m,1) and State.capture(m)==result,"Replay succession without drift")
	m.end_season()
	expect(m.season==21 and m.court.ruler==1,"Continue after succession")
	return true

func recovery() -> bool:
	campaign()
	var c:=m.court
	for i in 12: m.end_season()
	expect(c.act(m,"retire",0) and c.pending,"Early council after three years")
	var initial:=State.capture(m)
	for key in ["supporters","ties","alliances","candidates","princes"]:
		var broken:=initial.duplicate(true)
		broken.court[key][0]=null
		expect(not State.restore(m,broken) and State.capture(m)==initial,"Reject corrupt "+key)
	var duplicate:=initial.duplicate(true)
	duplicate.court.candidates[2]=1
	expect(not State.restore(m,duplicate),"Reject repeated prince")
	return true

func generations() -> bool:
	campaign()
	m.accords.annex(m,true)
	m.accords.governor="Бекзат"
	var c:=m.court
	c.act(m,"marry",3,0)
	var winter: Dictionary={}
	for turn in 200:
		if March.Councils.danger(m)>=0:
			expect(turn==123 and winter.is_empty() and m.realm.population[9]==6,"Last winter before the town leaves")
			winter=State.capture(m)
			expect(March.Councils.order(m,6,March.Councils.RELIEF),"The council keeps the city")
		m.end_season()
		if c.pending:
			var front: int=c.ranking(m)[0].id
			expect(c.elect(m,front),"A legitimate ruler always remains")
		expect(not m.realm.defeated and m.season==turn+1,"Open campaign season %d"%turn)
		expect(State.valid(State.capture(m)),"Valid history season %d"%turn)
	expect(c.decisions>=5 and c.history.size()==c.decisions,"More than one generation")
	expect(m.realm.lost_camp and m.realm.owned,"The city alone sustains the succession")
	if winter.is_empty() or not State.restore(m,winter): return false
	# Repeat the original hands-off sequence from the same decision. The
	# council leaves after the 124th season, then the starving camp dissolves.
	for turn in range(123,129):
		m.end_season()
		expect(not m.realm.owned and m.realm.defeated==(turn==128),"No concessions, season %d"%turn)
		if not m.realm.defeated: expect(State.valid(State.capture(m)),"Legal government without city")
	expect(m.season==129 and m.realm.lost_camp,"Loss of the last family")
	return true
