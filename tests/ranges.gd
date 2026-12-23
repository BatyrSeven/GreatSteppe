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
	var scenarios: Array[Callable]=[grounds,settle,lease,transfer,record]
	for scenario in scenarios:
		m.reset()
		expect(scenario.call()==true,"Incomplete "+scenario.get_method())
	print("Ranges: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

const Fields=Homes.Grazing
const State=preload("res://valley/campaign_state.gd")

func grounds() -> bool:
	expect(Fields.spots.size()==30 and Fields.areas.size()==10 and Fields.names.size()==Fields.COUNT,"Three meadows in each district")
	expect(Fields.linked.size()==March.Frontier.SEATS.size(),"Every distant faction administers a pasture")
	for i in Fields.COUNT:
		var title: String=Fields.names[i]
		expect(Fields.index(Fields.handle(i))==i and Fields.meadow(Fields.centers[i])==i,"Map handle and field "+title)
		expect(m.realm.can_graze(i)==(Fields.owners[i]<0),"Availability "+title)
		expect(m.forage[i]==Fields.capacity[i],"Initial stock "+title)
		expect(March.Economy.rate_at(3,i,false)==(0 if Fields.shelter(i) else -8),"Winter "+title)
		expect(March.Economy.rate_at(1,i,false)==(12 if Fields.summer(i) else 4),"Summer "+title)
	for id in [0,1,2,6,9,12,24,38,66,999]:
		expect(Fields.index(id)==-1,"No aliases with towns or crossings")
	expect(m.realm.clan.zone==Homes.Clan.FOOTHILLS and m.forecast().pastures[3].clan==0,"Foothills never graze the fourth field")
	return true

func travel(i: int) -> bool:
	var p: Vector2=Fields.centers[i]
	if not m.pack(): return false
	var order:=m.commit(p,-1,false,Fields.handle(i))
	if order.has("error"): return false
	for t in 20:
		if not m.realm.packed or not m.forces.has(0): return false
		if m.forces[0].plan.is_empty(): break
		m.end_season()
	if m.realm.camp.distance_to(p)>.01: return false
	if m.left(m.forces[0])<10.: m.end_season()
	return not m.realm.defeated

func grant(i: int) -> bool:
	var landlord: int=Fields.owners[i]
	var land:=m.realm.lands
	if not land.seats[landlord].known: land.present(m,landlord)
	if land.relation(landlord)<20: land.act(m,landlord,"gift")
	return land.act(m,landlord,"graze")

func settle() -> bool:
	var farthest:=0
	for i in range(3,Fields.COUNT):
		m.reset()
		var title: String=Fields.names[i]
		var reached:=travel(i)
		expect(reached,"Journey to "+title+" at "+str(m.realm.camp)+" "+m.message)
		if not reached: continue
		farthest=maxi(farthest,m.season)
		if Fields.owners[i]>=0:
			expect(not m.pitch() and m.pitch_reason().contains("F6"),"Cannot pitch before lease "+title)
			expect(grant(i),"Negotiate pasture "+title+" "+m.message)
		expect(m.pitch(),"Pitch at "+title+" "+m.message)
		var forecast:=m.forecast()
		var f: Dictionary=forecast.pastures[i]
		expect(f.allowed and f.title==title and f.demand==m.realm.livestock[Homes.CAMP],"Only the Horde grazes "+title)
		expect(f.projected_growth==forecast.sites[0].growth and forecast.sites[0].pasture==i,"Growth quote "+title)
		expect(m.realm.pasture(m.realm.camp)==i and not m.pack(),"Camp cannot double move "+title)
		m.end_season()
		expect(m.forage[i]==f.next and m.previous_budget.pastures[i]==f,"Settlement and ledger agree "+title)
		expect(State.valid(State.capture(m)),"Save after settlement "+title)
		expect(m.pack() and not m.preview(Homes.START).has("error"),"Return route to the Shu "+title)
	print("Outward journeys ",Fields.COUNT-3,", latest arrival season ",farthest)
	return true

func lease() -> bool:
	var land:=m.realm.lands
	var s: Dictionary=land.seats[12]
	expect(not land.act(m,12,"graze") and not land.act(m,15,"graze"),"Relations and contact")
	if not travel(5): return false
	expect(land.act(m,12,"gift"),"Meet trust threshold")
	var money:=m.realm.gold
	var before: int=s.treasury
	expect(grant(5) and m.realm.gold==money-6 and s.treasury==before+6 and m.realm.rent_paid==6,"Pay once, record both parties")
	expect(m.pitch() and not land.act(m,12,"graze") and s.lease==m.season+4,"Lease duration and protection against double payment")
	var broken:=State.capture(m)
	broken.lands.seats[12].lease=-1
	expect(not State.valid(broken),"Cannot restore a camp on denied land")
	for t in 3: m.end_season()
	expect(s.lease==m.season+1 and grant(5) and s.lease==m.season+5,"Renew through the end of next year")
	m.end_season()
	expect(not m.realm.packed and m.realm.can_graze(5),"No interruption on renewal")
	for t in 4: m.end_season()
	expect(m.realm.packed and s.lease==-1 and not m.realm.can_graze(5) and not m.pitch(),"Camp on expired land packs")
	expect(m.forces[0].rows==m.reserve and m.guard==600 and State.valid(State.capture(m)),"Guard survives automatic move")
	return true

func transfer() -> bool:
	var land:=m.realm.lands
	if not travel(5) or not grant(5) or not m.pitch(): return false
	expect(land.act(m,12,"war") and m.realm.packed and not m.realm.can_graze(5),"War breaks lease")
	expect(not m.pitch() and not land.act(m,12,"graze"),"No war loophole")
	m.reset()
	if not travel(19) or not grant(19) or not m.pitch(): return false
	land=m.realm.lands
	land.seats[27].standing=80
	expect(land.act(m,27,"oath") and land.seats[27].lease==-1 and m.realm.can_graze(19),"Sworn family's pasture is free")
	expect(land.act(m,27,"release") and m.realm.packed and not m.realm.can_graze(19),"Departure cancels grazing rights")
	return true

func record() -> bool:
	if not m.pack(): return false
	var order:=m.commit(Fields.centers[29],-1,false,Fields.handle(29))
	expect(not order.has("error") and m.forces[0].plan.site==Fields.LAST,"Order to last map field")
	var d:=State.capture(m)
	expect(State.restore(m,d) and m.forces[0].plan.site==Fields.LAST,"Resume a long journey")
	d.lands.seats[12].lease=99
	expect(not State.valid(d),"Forged lease")
	d=State.capture(m)
	d.core.forage[29]=Fields.capacity[29]+1
	expect(not State.valid(d),"Stock over capacity")
	d=State.capture(m)
	d.core.forces[0].plan.site+=1
	expect(not State.valid(d),"Unknown field")
	return true
