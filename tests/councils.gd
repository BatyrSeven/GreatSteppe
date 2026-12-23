extends SceneTree
## One quote for tax, upkeep, support and the winter council.
const March=preload("res://valley/march.gd")
const State=preload("res://valley/campaign_state.gd")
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
	var cases: Array[Callable]=[enact,integrity,turns,frontier,weakness,recovery,assembly,rescue,protection,liberation]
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
