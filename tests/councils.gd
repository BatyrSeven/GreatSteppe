extends SceneTree
## One quote for tax, upkeep, support and the winter council.
const March=preload("res://valley/march.gd")
const State=preload("res://valley/campaign_state.gd")
const V=March.Villages
const C=March.Councils
const CITY=March.Homes.CITY
const CAMP=March.Homes.CAMP
var m:=March.new()
var checks:=0
var failures:=0

func _initialize() -> void:
	var field:=March.Surface.new()
	if not field.load_fields():
		quit(1)
		return
	m.start(field.navigation,field.trail)
	var cases: Array[Callable]=[supply_lines,hold_entrance,distant_orders,foreign_settlement,instead_of_army,at_the_gates,seasoned,enact,integrity,turns,frontier,weakness,recovery,assembly,rescue,protection,liberation]
	for test in cases:
		m.reset()
		test.call()
	print("Councils: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func expect(ok: bool,reason: String) -> bool:
	checks+=1
	if not ok:
		failures+=1
		push_error(reason)
	return ok

func home(peaceful:=true) -> void:
	m.accords.annex(m,peaceful)
	m.sync_access()

func district(id: int,trust: int,soldiers:=0) -> void:
	var seat: Dictionary=m.realm.lands.seats[id]
	seat.known=true
	seat.attached=true
	seat.loyalty=trust
	seat.pledged=m.season
	seat.rows=m.rolls.muster(0,soldiers)

func site_report(report: Dictionary,seat: int) -> Dictionary:
	for row: Dictionary in report.sites:
		if row.id==seat: return row
	return {}

func supply_lines() -> void:
	var r:=m.realm
	var data: Array=JSON.parse_string(FileAccess.get_file_as_string("res://valley/sites.json"))
	March.World.build_sites(data)
	for seat: int in V.CENTRES:
		if seat==CITY: home()
		else: district(seat,64,200)
		r.livestock[seat]=700
	var foe:=r.lands.seats[27] as Dictionary
	foe.known=true
	var rider:=March.Frontier.Patrols.deploy(m,foe)
	if not expect(not rider.is_empty(),"Foreign patrol for the districts"): return
	var patrol: int=rider.id
	var base:=m.forecast()
	for seat: int in V.CENTRES:
		var normal:=site_report(base,seat)
		var council:=C.outlook(m,base,seat,C.ORDINARY)
		expect(normal.village==mini(V.harvest(r,seat),normal.food+normal.upkeep),"Open farms "+str(seat))
		expect(normal.crafts==V.industry(seat),"Open kilns "+str(seat))
		for offset: int in [V.GRAIN,V.CRAFT]:
			var id:=seat+offset
			var position:=V.gates[id]
			var entry: Array=data[id-6].approach
			expect(Vector2(entry[0],entry[1])==position and data[id-6].title==V.names[id],"Label and destination "+str(id))
			expect(m.nav.reason(position).is_empty() and m.transit.reason(position).is_empty(),"Both sides can reach "+str(id))
			rider.p=position
			foe.war=false
			expect(V.raider(m,id)<0 and m.forecast()==base,"Peaceful visit "+str(id))
			foe.war=true
			var save:=State.capture(m)
			var q:=m.forecast()
			var row:=site_report(q,seat)
			expect(V.raider(m,id)==patrol and row.get("cut",0)==offset,"Blockade "+str(id))
			expect(row.taxes==normal.taxes and row.market==normal.market,"No transfer of control "+str(id))
			expect(q.crafts==base.crafts-(V.industry(seat) if offset==V.CRAFT else 0),"Only local craft income changes "+str(id))
			if offset==V.GRAIN:
				expect(row.village==0 and row.growth==0 and row.herd==normal.herd-normal.growth-normal.village,"Food and herd growth "+str(id))
			else:
				expect(row.village==normal.village and row.herd==normal.herd and row.crafts==0,"Kiln closed, granary open "+str(id))
			expect(C.outlook(m,q,seat,C.ORDINARY).after==council.after-3,"Support in the right town "+str(id))
			expect(State.capture(m)==save,"No side effects of the quote "+str(id))
			rider.p+=Vector2(V.RADIUS+.01,0)
			expect(V.raider(m,id)<0 and m.forecast()==base,"No stale siege after departure "+str(id))
			foe.war=false
	foe.war=true
	rider.p=V.gates[13]
	var defender:=m.forces[1] as Dictionary
	defender.p=rider.p+Vector2(V.RADIUS,0)
	expect(V.raider(m,13)<0,"Cover at equal or better strength")
	r.livestock[12]=0
	r.population[12]=75
	defender.p=March.Homes.GATE
	var recovery:=site_report(m.forecast(),12)
	expect(recovery.shortage>0 and recovery.people_delta<0,"Hungry district cannot receive new families")
	r.livestock[12]=300
	expect(site_report(m.forecast(),12).people_delta==0,"Blocked village stops resettlement")
	foe.war=false
	expect(site_report(m.forecast(),12).people_delta==25,"Resettlement resumes at peace")

func hold_entrance() -> void:
	# The active army must actually reach the entrance. A target in a
	# deferred order is never by itself a reason for a shortage.
	for id: int in [7,8,13,14]:
		m.reset()
		var r:=m.realm
		var seat:=V.owners[id]
		var local:=seat==CITY
		if local:
			m.forces[2].p=March.Homes.GATE
			expect(m.treaty(true),"Declare at Akkala")
		else:
			expect(r.lands.act(m,seat,"war"),"Declare at Taraz")
		if id==8:
			m.choose(1)
			var watch:=m.preview(Vector2.ZERO,-1,false,id)
			expect(watch.get("enemy",-1)==2 and V.raider(m,id)<0,"A patrol can intercept a raid "+str(watch.get("action","")))
		if id!=7: m.forces[1].p=V.gates[id]+Vector2(0,5)
		m.choose(1)
		var old:=State.capture(m)
		var planned:=m.preview(Vector2.ZERO,-1,false,id)
		if not expect(not planned.has("error") and planned.action==V.reason(id),"Explain order "+str(id)+str(planned.get("error",""))): return
		expect(State.capture(m)==old and V.raider(m,id)<0,"No cut during preview")
		var order:=m.commit(Vector2.ZERO,-1,false,id)
		if not expect(not order.has("error") and not order.future and m.forces[1].p==V.gates[id],"Arrive at village "+str(id)): return
		expect(not m.encounter and V.raider(m,id)==1 and not r.controls(seat),"Village without siege")
		var quote:=m.Economy.household(m,seat,-1,[],r.livestock[seat])
		expect(quote.get("cut",0)==id-seat,"Foreign economy affected")
		var save:=State.capture(m)
		if not expect(State.valid(save) and State.restore(m,save),"Restore force near "+str(id)): return
		expect(V.raider(m,id)==1,"Still at the gate")
		var signed:=m.peace(false) if local else m.realm.lands.act(m,seat,"peace")
		expect(signed and V.raider(m,id)<0 and not m.realm.controls(seat),"Peace immediately reopens the gate")
		expect(not m.Economy.household(m,seat,-1,[],m.realm.livestock[seat]).has("cut"),"No stale economic flag")

func distant_orders() -> void:
	if not expect(m.realm.lands.act(m,12,"war"),"Taraz approached from outside"): return
	var id:=13
	var start:=V.gates[id]+Vector2(0,12)
	m.forces[1].p=start
	m.forces[1].share=.04
	m.choose(1)
	var future:=m.commit(Vector2.ZERO,-1,false,id)
	if not expect(not future.has("error") and not future.future.is_empty(),"Supply order crosses seasons"): return
	expect(V.raider(m,id)<0 and m.forces[1].plan.site==id,"A planned order by itself has no effect")
	m.end_season()
	if not expect(m.season==1 and m.forces[1].plan and V.raider(m,id)<0,"Full season to change intent"): return
	var before:=State.capture(m)
	m.end_season()
	expect(m.season==2 and V.raider(m,id)==1 and m.forces[1].plan.is_empty(),"The actual arrival closes the entrance")
	var held:=State.capture(m)
	var herd: int=m.realm.livestock[12]
	if not expect(State.restore(m,before),"Restore deferred order"): return
	m.end_season()
	expect(State.capture(m)==held,"Same harvest after restoring the pending march")
	if not expect(State.restore(m,before),"Restore to cancel"): return
	m.choose(1)
	m.cancel_plan()
	m.end_season()
	expect(V.raider(m,id)<0 and m.realm.livestock[12]>herd,"Cancelling leaves the previous movement intact and the harvest safe")

func foreign_settlement() -> void:
	for seat: int in V.CENTRES:
		var sides: Array=[]
		for cut: int in [0,1,2]:
			m.campaign(112)
			var r:=m.realm
			if seat==CITY: m.treaty(true)
			else:
				r.lands.seats[seat].known=true
				r.lands.act(m,seat,"war")
			r.livestock[seat]=250
			if cut: m.forces[1].p=V.gates[seat+cut]
			if seat==CITY: m.rivals.settle(m,m.forecast().pastures)
			else: r.lands.feed_reserve(m,seat)
			var cash: int=r.city_treasury if seat==CITY else r.lands.seats[seat].treasury
			sides.append(Vector2i(r.livestock[seat],cash))
		var prefix:="Foreign receipts "+str(seat)
		expect(sides[0].x<=255,"No surplus grain converted into livestock "+str(seat))
		expect(sides[0].x>sides[1].x and sides[0].y==sides[1].y,prefix+" fields")
		expect(sides[0]-sides[2]==Vector2i(0,V.industry(seat)),prefix+" craft dues")

func enact() -> void:
	var r:=m.realm
	for id: int in [-1,0,CITY,CAMP,10,12,27,800]:
		expect(not C.order(m,id,C.RELIEF),"Taxing foreign or mobile centre "+str(id))
	expect(C.owned(r).is_empty() and r.tax_orders.is_empty(),"No cities at start")
	home()
	expect(C.loyalty(r,CITY)==65 and C.owned(r)==[CITY],"Peaceful accession")
	for law: int in [-7,2,10]: expect(not C.order(m,CITY,law),"Invalid law")
	var original:=State.capture(m)
	var base:=m.forecast()
	expect(base.taxes==8,"Initial tax")
	for law: int in [C.LEVY,C.RELIEF,C.ORDINARY]:
		var quote:=m.forecast(-1,true,{CITY:law})
		expect(State.capture(m)==original,"Preview modified campaign")
		var shift:=4*law
		expect(quote.taxes==8+shift and quote.gold==base.gold+shift,"Preview income")
		for key in ["crafts","market","trade","tribute","upkeep","people","herd"]:
			expect(quote[key]==base[key],"Unrelated change "+key)
		var view:=C.outlook(m,quote,CITY,law)
		expect(view.after==[79,69,55][law+1] and view.tax==quote.taxes,"Preview support "+str(view))
		expect(C.order(m,CITY,law) and C.order(m,CITY,law),"Select and reselect")
		expect(m.forecast()==quote and r.gold==145,"Order not applied before settlement")
		expect(C.order(m,CITY,C.ORDINARY) and State.capture(m)==original,"Cancellation free of side effects")
	r.population[CITY]=2450
	expect(m.forecast().taxes==9 and m.forecast(-1,true,{CITY:C.RELIEF}).taxes==4,"Odd taxes round down")
	expect(m.forecast(-1,true,{CITY:C.LEVY}).taxes==13,"Odd military tax rounded down")
	r.population[CITY]=17
	expect(not C.order(m,CITY,C.LEVY) and m.forecast().taxes==0,"No extraordinary tax during recovery")

func integrity() -> void:
	home()
	district(12,65)
	if not expect(C.order(m,CITY,C.RELIEF) and C.order(m,12,C.LEVY),"Two laws"): return
	var data:=State.capture(m)
	if not expect(State.valid(data) and State.restore(m,data) and State.capture(m)==data,"Save both city laws"): return
	for invalid: Variant in [{10:-1},{15:1},{9:1},{27:1},{6:0},{6:2},{"6":-1},{6:1.},{6:false},null,[]]:
		var altered:=data.duplicate(true)
		altered.centres.tax_orders=invalid
		expect(not State.valid(altered),"Invalid order accepted "+str(invalid))
	for invalid: Variant in [101,-1,"99",false,22.]:
		var altered:=data.duplicate(true)
		altered.centres.city_loyalty=invalid
		expect(not State.valid(altered),"Invalid city loyalty")
	var forged:=data.duplicate(true)
	forged.lands.seats[12].loyalty=40
	expect(not State.valid(forged),"Forged levy on a hostile town")
	m.ending=true
	expect(not C.order(m,CITY,0) and C.rate(m.realm,CITY)==-1,"Orders during a turn")
	m.ending=false
	expect(State.capture(m)==data,"Failed commands preserve the game")

func turns() -> void:
	home()
	var r:=m.realm
	for law: int in [1,1,1,-1,-1,0]:
		expect(C.order(m,CITY,law),"Order "+str(law))
		var q:=m.forecast()
		var forecast:=C.outlook(m,q,CITY,law)
		var money: int=r.accounts.taxes
		m.end_season()
		expect(m.previous_budget.taxes==q.taxes and r.accounts.taxes==money+q.taxes,"Treasury once")
		expect(r.gold==q.gold and r.city_loyalty==forecast.after,"Quote and settlement")
		expect(C.rate(r,CITY)==mini(0,law),"Expiry or renewal")
		expect(State.valid(State.capture(m)),"State in season "+str(m.season))
	r.city_loyalty=44
	expect(not C.order(m,CITY,C.LEVY),"Limit")
	r.city_loyalty=45
	expect(C.order(m,CITY,C.LEVY),"Exact levy threshold")
	r.authority=37
	r.livestock[CITY]=0
	r.grain_blocked=true
	var q:=m.forecast()
	var view:=C.outlook(m,q,CITY,C.LEVY)
	expect(q.crisis and q.authority==29 and view.after==15,"Crisis and blockade are both visible "+str(view))
	m.end_season()
	expect(r.city_loyalty==view.after,"Crisis was not counted twice")

func frontier() -> void:
	home(false)
	expect(m.realm.city_loyalty==40,"Loss of trust on conquest")
	for id: int in March.World.CAPITALS:
		var r:=m.realm
		var town: Dictionary=r.lands.seats[id]
		town.known=true
		town.war=true
		town.occupied=true
		m.forces[1].p=r.lands.gate(id)
		expect(r.lands.act(m,id,"annex") and C.loyalty(r,id)==40,"Annex "+str(id))
		expect(not C.order(m,id,C.LEVY),"No forced levy immediately after conquest")
		var normal:=m.forecast()
		var b:=C.outlook(m,normal,id,C.ORDINARY)
		expect(C.order(m,id,C.RELIEF) and C.rate(r,CITY)==C.ORDINARY,"Independent law")
		var q:=m.forecast()
		var summary:=C.outlook(m,q,id,C.RELIEF)
		expect(b.tax>0 and summary.tax==floori(b.tax*.5) and q.taxes==normal.taxes-b.tax+summary.tax,"Local quote")
		m.end_season()
		expect(town.loyalty==summary.after and State.valid(State.capture(m)),"Settlement "+str(id))
	expect(C.owned(m.realm).size()==6,"Every capital governed")

func discontent() -> void:
	home(false)
	m.realm.authority=29
	m.realm.city_loyalty=24
	m.season=3

func weakness() -> void:
	discontent()
	var r:=m.realm
	expect(C.danger(m)==CITY,"An undefended city")
	m.season=2
	expect(C.danger(m)==-1,"Autumn")
	m.season=3
	r.authority=30
	expect(C.danger(m)==-1,"Authority threshold")
	r.authority=29
	r.city_loyalty=25
	expect(C.danger(m)==-1,"Loyalty threshold")
	r.city_loyalty=24
	r.garrison=m.rolls.muster(100,0)
	expect(C.danger(m)==-1,"Full guard")
	r.garrison[0].size_now=99
	expect(C.danger(m)==CITY,"Understrength guard")
	var first: int=r.garrison[0].id
	m.forces[1].source=CITY
	var total:=m.total()
	var reserve:=m.serial+1
	m.end_season()
	expect(not r.owned and not r.defeated and not r.tax_orders and not r.garrison,"Council secession")
	expect(m.total()==total and m.forces[1].source==CAMP and m.forces.has(reserve),"Transfer all troops")
	if m.forces.has(reserve):
		var u: Dictionary=m.forces[reserve]
		expect(not u.foreign and u.rows[0].id==first and u.source==CAMP and u.p==r.place(CITY),"Preserve veterans at the gate")
	expect(not m.passage and not m.nav.allowed and m.accords.status==March.Treaties.WHITE,"Close access")
	var history:=State.capture(m)
	if not expect(State.valid(history) and history.core.previous_budget.get("departed")==CITY,"After independence"): return
	for invalid: Variant in [9,12,27,"6",false]:
		var bad:=history.duplicate(true)
		bad.core.previous_budget.departed=invalid
		expect(not State.valid(bad),"Invalid history of secession")

func recovery() -> void:
	discontent()
	var r:=m.realm
	if not expect(C.order(m,CITY,C.RELIEF) and C.danger(m)==-1,"Tax relief averts secession"): return
	var save:=State.capture(m)
	var q:=m.forecast()
	m.end_season()
	expect(r.owned and r.city_loyalty==29 and r.gold==q.gold and C.rate(r,CITY)==-1,"Peaceful winter")
	var first:=State.capture(m)
	if not expect(State.restore(m,save),"Load winter"): return
	m.end_season()
	expect(State.capture(m)==first,"Relief survives reload")
	m.reset()
	discontent()
	m.realm.garrison=m.rolls.muster(100,0)
	m.end_season()
	expect(m.realm.owned and m.realm.city_loyalty==21,"Guard prevents secession, cannot remove all resentment")

func assembly() -> void:
	discontent()
	district(12,17,52)
	district(15,17)
	district(18,18)
	var r:=m.realm
	var lineup:=m.total()
	expect(C.danger(m)==12,"Lowest loyalty then stable seat order")
	if not expect(C.order(m,12,C.RELIEF) and C.danger(m)==15,"Warning changes immediately"): return
	C.order(m,12,C.ORDINARY)
	m.end_season()
	expect(r.owned and not r.controls(12) and r.controls(15) and r.controls(18),"One council per winter")
	expect(r.population[12]>0 and r.lands.seats[12].rows.is_empty() and lineup==m.total(),"Remote households and troops")
	expect(State.valid(State.capture(m)),"Save after remote departure")

func rescue() -> void:
	discontent()
	district(12,22)
	var first:=C.danger(m)
	expect(first==12,"Council locked before moves")
	m.realm.lands.seats[12].rows=m.rolls.muster(0,200)
	expect(C.danger(m)==CITY and C.resolve(m,first)=="" and m.realm.owned,"No new target after a rescue")
	m.realm.lands.seats[12].rows=[]
	m.realm.authority=30
	expect(C.resolve(m,first)=="" and m.realm.controls(12),"Authority recovered")
	m.realm.authority=29
	expect(C.resolve(m,-1)=="" and m.realm.controls(12),"No surprise decision")
	m.reset()
	discontent()
	m.realm.authority=34
	m.realm.livestock[CAMP]=0
	m.end_season()
	expect(m.realm.owned and m.realm.authority<30,"Late crisis cannot dissolve a town retroactively")

func protection() -> void:
	discontent()
	var r:=m.realm
	r.captive=true
	m.reserve=[]
	m.forces[1].source=CITY
	m.footprint()
	expect(C.danger(m)==-1,"Never lose the last city")
	district(12,10)
	r.lands.holds[12]={"unit":80,"source":15,"due":m.season+2}
	expect(C.danger(m)==-1,"Do not rely on a besieged city")
	r.lands.holds.clear()
	expect(C.danger(m)==12 and C.refuge(r,12)==CITY,"Another free home")
	r.lands.seats[12].loyalty=48
	expect(C.danger(m)==CITY,"The camp is not required for independence")
	m.end_season()
	expect(not r.owned and r.controls(12) and not r.defeated and m.forces[1].source==12,"Switch supply and continue")
	expect(State.valid(State.capture(m)),"Realm without a free camp")

func liberation() -> void:
	home()
	var r:=m.realm
	r.garrison=[]
	if not expect(C.order(m,CITY,C.LEVY),"Vote for levy"): return
	var enemy: Dictionary=m.forces[m.spawn(r.place(CITY),200,0,true)]
	enemy.source=15
	var aggressor: Dictionary=r.lands.seats[15]
	aggressor.known=true
	aggressor.war=true
	March.Occupation.capture(m,CITY,enemy)
	expect(not C.order(m,CITY,C.RELIEF),"No control under occupation")
	var q:=m.forecast()
	var before:=C.outlook(m,q,CITY,C.LEVY)
	expect(before.held and before.after==65 and before.tax==0,"Suspended council")
	March.Economy.settle(m)
	expect(not r.tax_orders and r.city_loyalty==65,"No delayed military levy")
	March.Occupation.lift(m,CITY)
	expect(C.order(m,CITY,C.RELIEF) and C.rate(r,CITY)==-1,"Control after lifting occupation")
	March.Occupation.capture(m,CITY,enemy)
	March.Occupation.release(m,CITY)
	expect(r.tax_orders.is_empty() and r.city_loyalty==60 and not r.owned,"Remove orders on forced cession")

func instead_of_army() -> void:
	var people:=m.leaders
	for site: int in [6,9,10,12,27,7,-1]:
		expect(not C.commission(m,site,0),"Only owned cities take officials")
	home()
	district(12,68,200)
	var ordinary:=m.forecast()
	var local:=m.accords.governor
	expect(m.chief_at(CITY).name==local and m.post_force(CITY).leader==-1,"Default governor leads the guard")
	var votes:=m.court.voice(m,2)
	m.choose(1)
	expect(m.appoint(0),"First commander goes on campaign")
	expect(not C.commission(m,CITY,0) and m.forces[1].leader==0,"Cannot detach somebody in the field")
	m.leaders.people[1].ready=1
	expect(not C.commission(m,CITY,1),"No wounded governor")
	m.leaders.people[1].erase("ready")
	for invalid: int in [-3,3,99]: expect(not C.commission(m,CITY,invalid),"Invalid person")
	if not expect(C.commission(m,CITY,2),"Appoint city governor"): return
	expect(people.posts=={CITY:2} and people.post_of(2)==CITY,"One city, one general")
	expect(m.chief_at(CITY)==people.people[2] and m.post_force(CITY).leader==2,"Governor commands the walls")
	expect(not C.commission(m,12,2) and not m.appoint(2),"Cannot command field army or second town")
	expect(m.court.voice(m,2)==votes+C.VOTES and m.court.mandate(m,2).contains("Аккала"),"Consequences for succession")
	var projection:=m.forecast()
	expect(projection.gold==ordinary.gold and projection.troops==ordinary.troops,"No extra income or men")
	expect(C.outlook(m,projection,CITY,0).after==72,"Trust from governor")
	expect(C.commission(m,12,1) and m.leaders.posts.size()==2,"Two independent offices")
	var saves:=State.capture(m)
	if not expect(State.valid(saves) and State.restore(m,saves) and State.capture(m)==saves,"Full two-city restore"): return
	for wrong: Variant in [{CITY:0},{CITY:2,12:2},{CAMP:2},{10:1},{7:1},{15:2},{12:99},{6:-1},{"6":2},{12:true},{6:2.},null,[]]:
		var bad:=saves.duplicate(true)
		bad.leaders.posts=wrong
		expect(not State.valid(bad),"Broken appointment "+str(wrong))
	for key: String in ["dead","ready"]:
		var bad:=saves.duplicate(true)
		bad.leaders.people[2][key]=true if key=="dead" else 1
		expect(not State.valid(bad),"Invalid governor health "+key)
	m.end_season()
	expect(m.realm.city_loyalty==72 and m.leaders.post_of(2)==CITY,"Service persists across seasons")
	expect(C.commission(m,CITY,-1) and m.chief_at(CITY).name==local,"Council resumes its post")
	m.choose(1)
	expect(m.appoint(2) and m.leaders.post_of(2)<0,"Former governor leads a column")
	expect(C.commission(m,12,0) and m.leaders.post_of(1)<0,"Replacement releases the outgoing official")
	expect(State.valid(State.capture(m)),"No duplicates after transfers")

func at_the_gates() -> void:
	home()
	var r:=m.realm
	if not expect(C.commission(m,CITY,1),"Place officer at the gate"): return
	var enemy: Dictionary=m.forces[m.spawn(r.place(CITY),0,40,true)]
	enemy.source=15
	var lord: Dictionary=r.lands.seats[15]
	lord.known=true
	lord.war=true
	lord.motive=March.Occupation.CONQUEROR
	m.defend_seat(CITY,enemy)
	if not expect(m.encounter!=null and m.encounter.ours.commander.id==1 and not m.encounter.duel,"Governor fights at the walls without a duel"): return
	expect(m.resolve(0) and m.encounter.result.won,"Repulse the raid")
	m.close_report()
	expect(m.leaders.people[1].xp==60 and m.leaders.posts=={CITY:1},"Victory grants one officer award")
	expect(C.commission(m,CITY,-1),"Recall after defence")
	m.choose(1)
	expect(not m.appoint(1) and not C.commission(m,CITY,1),"No second post after battle in one season")
	r.garrison=[]
	if not expect(C.commission(m,CITY,0),"Governor without troops"): return
	var second: Dictionary=m.forces[m.spawn(r.place(CITY),0,400,true)]
	second.source=15
	m.defend_seat(CITY,second)
	expect(not m.encounter and CITY in r.lands.holds and m.leaders.posts.is_empty(),"Occupation ends governorship")
	expect(m.leaders.people[0].xp==0 and m.leaders.people[0].battles==0,"Empty walls do not grant experience")
	expect(not C.commission(m,CITY,2),"Only a free city can appoint")
	var at_war:=State.capture(m)
	if not expect(State.valid(at_war),"Valid occupation with released leader"): return
	at_war.leaders.posts={CITY:0}
	expect(not State.valid(at_war),"No retained governor behind enemy lines")
	March.Occupation.lift(m,CITY)
	expect(m.chief_at(CITY).name==m.accords.governor and C.commission(m,CITY,2),"No ghost commander on liberation")
	m.reset()
	discontent()
	m.realm.garrison=m.rolls.muster(0,40)
	expect(C.commission(m,CITY,0),"Office in troubled city")
	expect(C.danger(m)==CITY,"A single official cannot replace a garrison")
	m.end_season()
	expect(m.leaders.posts.is_empty() and not m.realm.owned and State.valid(State.capture(m)),"Secession frees the officer")

func seasoned() -> void:
	home()
	district(12,92,200)
	var r:=m.realm
	var history:=m.logbook.size()
	m.court.pending=true
	expect(not C.commission(m,CITY,0),"No late switch during elections")
	m.court.pending=false
	m.leaders.people[0].dead=true
	expect(not C.commission(m,CITY,0),"No dead candidates")
	m.leaders.people[0].erase("dead")
	expect(m.logbook.size()==history,"No announcement for invalid orders")
	for rank in 3:
		m.leaders.people[1].level=rank
		m.leaders.people[1].xp=rank*100
		m.leaders.people[1].art=rank+March.Commanders.PROFILES[1].art
		var votes:=m.court.voice(m,1)
		if not expect(C.commission(m,12,1),"Appoint fortress specialist"): return
		expect(m.court.voice(m,1)==votes+2,"No vote stacking per veteran rank")
		expect(m.chief_at(12).id==1 and m.post_force(12).leader==1,"Remote city shows the new face")
		var original:=State.capture(m)
		expect(not C.commission(m,12,1),"Repeated click is inert")
		var q:=m.forecast()
		var report:=C.outlook(m,q,12,0)
		expect(report.after==mini(100,99+rank),"Experienced steward in second city")
		expect(C.outlook(m,q,CITY,0).after==69,"Does not influence the rest of the realm")
		expect(State.capture(m)==original,"Projections leave offices unchanged")
		expect(C.commission(m,12,-1) and m.chief_at(12).name==m.Frontier.leader(12),"Return a remote seat to the local council")
		expect(m.court.voice(m,1)==votes,"Votes return immediately upon recall")
	r.authority=23
	r.city_loyalty=21
	r.craft_blocked=true
	if not expect(C.commission(m,CITY,1),"Governor before a troubled winter"): return
	var crisis:=m.forecast()
	for site: Dictionary in crisis.sites:
		if site.id==CITY: site.crisis=true
	var bad:=C.outlook(m,crisis,CITY,C.RELIEF)
	expect(bad.changes.size()==6 and bad.after==20,"Show six reasons without dropping a penalty")
	var before:=State.capture(m)
	var invalid:=before.duplicate(true)
	invalid.leaders.posts={CITY:1,12:1}
	expect(not State.restore(m,invalid) and State.capture(m)==before,"Reject duplicate appointments atomically")
