extends SceneTree
## Exercise the production campaign against the baked terrain.
const State=preload("res://valley/campaign_state.gd")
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
	var scenarios: Array[Callable]=[contact,invitation,oath,hungry,war,loyalty,mixed,seasons,revocation,arrival_budget,shared_yield,halt,saved_rights,last,leave_gate]
	for scenario in scenarios:
		m.reset()
		expect(scenario.call()==true,"Incomplete "+scenario.get_method())
	print("Clans: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

const Clan=Homes.Clan
const KIN=Homes.TRIBE
const CAMP=Homes.CAMP
const CITY=Homes.CITY

func contact() -> bool:
	var c:=m.realm.clan
	expect(not c.contact and c.standing==20 and c.authority==52 and c.treasury==45,"Independent start")
	expect(not c.act(m,"gift") and not m.migration.set_out(m,0),"No promises at a distance")
	m.choose(1)
	var order:=m.commit(c.gate,-1,false,KIN)
	expect(not order.has("error") and c.contact,"Meeting opens the council")
	expect(not c.act(m,"meet") and m.realm.gold==145,"No duplicate payment")
	expect(not c.act(m,"oath") and c.act(m,"protect") and not c.act(m,"protect"),"Protection is limited")
	expect(c.standing==35 and c.protection==4 and not c.act(m,"oath"),"Protection alone is insufficient")
	expect(m.migration.set_out(m,0) and c.standing==45 and c.zone==0,"A pasture grant earns trust")
	expect(not m.nav.reason(Clan.HOME) and m.nav.reason(c.p)!="" and not m.nav.reason(c.gate),"Footprints move with tents")
	expect(m.total()==800 and m.realm.total(m.realm.population)==3000,"Promised defence does not confer control")
	expect(m.forecast().pastures[0].demand==9000 and m.forecast().people==3027,"Guest flocks already feed")
	expect(not m.migration.set_out(m,1),"One journey per season")
	m.end_season()
	expect(m.forage[0]==6000 and m.migration.set_out(m,1),"Common consumption and recovery")
	m.end_season()
	expect(m.migration.set_out(m,0) and c.standing==45,"No farming gifts")
	m.end_season()
	m.end_season()
	m.end_season()
	expect(c.zone==Clan.FOOTHILLS and m.forecast().pastures[0].clan==0,"Lease guest returns after protection lapses")
	return true

func invitation() -> bool:
	var r:=m.realm
	var c:=r.clan
	expect(c.act(m,"meet") and r.gold==142 and not c.act(m,"meet"),"Send one envoy")
	expect(c.act(m,"gift") and not c.act(m,"gift") and r.gold==126 and c.treasury==61,"One transfer per season")
	expect(c.chance(m)==65 and not c.offers(m),"GDD chance")
	var seed_before:=m.council_rng.state
	for i in 10:
		expect(c.chance(m)==65 and c.initial(m)==50,"Honest forecast")
	expect(m.council_rng.state==seed_before,"Forecast never consumes a roll")
	m.end_season()
	m.end_season()
	expect(c.offers(m) and c.act(m,"decline") and not c.offers(m),"Autumn council and refusal")
	expect(not c.act(m,"oath"),"No double response")
	m.end_season()
	expect(c.act(m,"gift") and c.act(m,"protect") and c.chance(m)==100,"High standing caps the roll")
	expect(c.act(m,"oath") and c.joined and c.loyalty==72,"Deterministic high-trust oath")
	expect(r.authority==66 and r.controls(KIN) and m.total()==1100,"Voluntary +6 authority")
	expect(not c.act(m,"oath") and m.total()==1100 and r.authority==66,"Oath never duplicates forces")
	return true

func join_clan() -> Clan:
	var c:=m.realm.clan
	c.act(m,"meet")
	c.act(m,"gift")
	m.season=2
	expect(c.offers(m) and c.act(m,"oath") and c.joined,"Accept the offer")
	return c

func oath() -> bool:
	var r:=m.realm
	var c:=join_clan()
	expect(r.total(r.population)==4500 and r.total(r.livestock)==9000,"Count each household once")
	var q:=m.forecast()
	expect(q.sites.size()==2 and q.council.dues==2 and q.upkeep==11 and q.income==8,"Service and seasonal payments")
	expect(q.sites[1].people==1514 and q.sites[1].herd==3030,"Own family supplies")
	expect(c.act(m,"call") and not c.act(m,"call") and r.population[KIN]==1400,"Local annual muster")
	expect(not m.purchase(KIN,Homes.HORSE) and not m.exchange(KIN,false),"Cannot bypass council")
	m.station=KIN
	m.toggle_row(r.kin[-1].id)
	expect(not m.dispatching(),"Training")
	m.end_season()
	m.station=KIN
	m.toggle_row(r.kin[-1].id)
	expect(m.dispatching() and m.movers().source==KIN and m.movers().p==c.gate,"Local staging")
	var order:=m.commit(Vector2(-30,0))
	expect(not order.has("error") and m.forces[m.selected].source==KIN and m.total()==1200,"Dispatch")
	expect(m.forecast().sites[1].upkeep==48,"Supplier after splitting")
	order=m.commit(c.gate,-1,false,KIN)
	expect(not order.has("error") and r.kin.size()==4 and m.total()==1200,"Rejoin the same guard")
	expect(c.kin_count(m)==400 and c.share<1.,"No extra point by entering home")
	return true

func hungry() -> bool:
	var c:=join_clan()
	var r:=m.realm
	m.forage[0]=6000
	var stock:=m.forage.duplicate()
	var preview:=March.Economy.proposal(m,0)
	expect(preview.shared and preview.demand==9000 and is_equal_approx(preview.coverage,2./3.),"Predict shared load")
	expect(stock==m.forage and c.zone==Clan.FOOTHILLS,"Projection is read-only")
	var after_move:=March.Economy.forecast(m,-1,true,0)
	expect(c.zone==Clan.FOOTHILLS and stock==m.forage,"Loyalty quote leaves both camps alone")
	expect(m.migration.set_out(m,0),"Bring households to one pasture")
	expect(after_move==m.forecast(),"Detailed pasture tooltip agrees with full ledger after moving")
	var q:=m.forecast()
	expect(q.sites[0].growth==preview.own_growth and q.sites[1].growth==preview.growth,"Council agrees with ledger")
	expect(q.sites[0].growth==-40 and q.sites[1].growth==-20,"Shortfalls scale both herds equally")
	expect(q.council.reason.contains("корма") and q.council.value==47,"Loyalty warning before settlement")
	m.end_season()
	expect(m.forage[0]==0 and q.herd==r.total(r.livestock) and c.loyalty==47,"One stock, one charge")
	expect(m.forecast().sites[0].growth==roundi(-.18*r.livestock[CAMP]),"Winter penalties stack")
	return true

func war() -> bool:
	var c:=m.realm.clan
	c.act(m,"meet")
	expect(c.act(m,"war") and not m.war and not c.act(m,"submit"),"Two separate wars")
	m.station=CAMP
	for row: Dictionary in m.reserve: m.toggle_row(row.id)
	var order:=m.commit(c.gate,-1,false,KIN)
	expect(not order.has("error") and m.encounter and m.encounter.kin and not m.encounter.siege,"Contact with a clan, no walls")
	expect(m.encounter.theirs.commander.name==c.leader and m.encounter.theirs.count==300,"Headman defends")
	expect(m.resolve(0) and m.encounter.result.won and c.defeated and not m.realm.occupied,"Victory permits terms only")
	expect(not c.joined and not c.act(m,"submit"),"No oath during results")
	var survivors: int=m.encounter.result.theirs.retreated
	m.close_report()
	expect(c.act(m,"submit") and c.coerced and c.loyalty==31 and not c.service,"Reluctant vassal")
	expect(c.kin_count(m)==survivors and m.realm.authority==64,"No duplicated casualties or +6 for force")
	expect(not c.act(m,"call") and c.dues==0 and not c.hostile,"Reduced aid")
	return true

func loyalty() -> bool:
	var c:=join_clan()
	c.loyalty=28
	m.realm.authority=15
	m.season=3
	var q:=m.forecast()
	expect(q.council.warning and q.council.value==14,"Warning before winter")
	m.end_season()
	expect(c.joined and c.leaving(m) and c.ultimatum==4,"A full season to answer")
	var total:=m.realm.total(m.realm.livestock)
	expect(c.act(m,"aid") and not c.act(m,"aid") and not c.leaving(m),"A real transfer can keep them")
	expect(m.realm.total(m.realm.livestock)==total and c.loyalty==29,"No creation of herds")
	expect(c.act(m,"gift") and c.service and c.dues==2,"Repairs trust and restores aid")
	m.end_season()
	expect(c.joined and c.ultimatum==-1,"Ultimatum resolved")
	return true

func mixed() -> bool:
	var c:=join_clan()
	m.station=KIN
	for row: Dictionary in m.realm.kin: m.toggle_row(row.id)
	var order:=m.commit(Vector2.ZERO,1,false,-1,KIN)
	var merged:=m.selected
	expect(not order.has("error") and m.arrive(merged,m.forces[1].p),"Join two contingents")
	expect(m.number(m.forces[merged])==500 and m.total()==1100,"Mixed army")
	m.toggle_row(m.forces[merged].rows[-1].id)
	m.commit(m.realm.rally,-1,true)
	expect(m.guard==700 and c.kin_count(m)==300,"One hundred serving in the Khan's guard")
	c.loyalty=12
	m.end_season()
	expect(c.leaving(m) and c.kin_count(m)==300,"Warn after one low season")
	m.end_season()
	expect(not c.joined and c.other_lord and m.total()==800 and m.guard==600,"Foreign companies depart from both places")
	expect(m.number(m.forces[merged])==200 and m.forces[merged].source==CAMP and c.kin_count(m)==300,"Local soldiers stay, supply restored")
	expect(m.realm.kin.size()==3 and not m.realm.controls(KIN),"No duplicate roster")
	m.season=6
	c.standing=70
	var old:=m.accords.standing
	expect(c.act(m,"oath") and c.joined and m.accords.standing==old-25,"Switch patrons has a diplomatic cost")
	expect(m.total()==1100,"A second oath returns only the same riders")
	return true

func seasons() -> bool:
	var c:=join_clan()
	m.season=0
	expect(not m.migration.set_out(m,2) and m.treaty(false),"Passage required")
	var route:=m.migration.order(m,2)
	expect(m.migration.winter_delay(m,route)==2 and c.zone==Clan.FOOTHILLS and c.goal==-1 and m.realm.rent_paid==0,"Quote autumn arrival without moving")
	expect(m.migration.set_out(m,2) and c.zone==-1 and c.goal==2,"Multi-season journey")
	expect(c.travel.cost<40.001 and c.travel.full_cost>80.,"No teleporting")
	m.end_season()
	expect(c.goal==2 and m.season==1,"Wait for the next season to end")
	expect(m.migration.winter_delay(m,m.migration.order(m,2))==1,"One more season before setting camp")
	m.end_season()
	expect(c.goal==2 and c.zone<0 and c.travel.cost<40.001,"Second crossing")
	expect(m.migration.winter_delay(m,m.migration.order(m,2))==0,"Arrival and lease due this autumn")
	m.end_season()
	expect(c.zone==2 and c.goal==-1 and c.winter_until==4,"Separate right for two seasons")
	expect(m.realm.rent_paid==8 and m.realm.grazing_until<0 and not m.realm.can_graze(2),"Lease cannot be shared")
	expect(m.forecast().sites[1].rate==0 and m.forecast().pastures[2].demand==m.realm.livestock[KIN],"Winter shelter")
	m.end_season()
	expect(c.zone==-1 and c.goal==0,"On expiry the second camp folds")
	for i in 4: m.end_season()
	expect(c.zone==0 and not March.Migration.needs_exit(m),"Returns across bridge")
	return true

func revocation() -> bool:
	var c:=join_clan()
	expect(m.treaty(false),"Access for the second camp")
	c.zone=-1
	c.p=Clan.PITCHES[2]
	expect(m.migration.set_out(m,2) and c.winter_until==4,"Pay for the winter grounds")
	m.end_season()
	expect(m.migration.set_out(m,0) and c.zone<0 and c.winter_until==4,"Rights remain while crossing")
	expect(m.accords.act(m,"revoke") and c.winter_until==-1 and c.goal==0,"Revocation reaches a travelling household without turning it around")
	expect(m.treaty(false) and c.winter_until==-1 and m.realm.rent_paid==8,"A new transit agreement does not restore an old lease or refund it")
	m.reset()
	c=join_clan()
	m.treaty(false)
	c.zone=-1
	c.p=Clan.PITCHES[2]
	expect(m.migration.set_out(m,2),"Fresh lease")
	m.accords.annex(m,true)
	m.sync_access()
	expect(c.zone==2 and c.winter_until==-1 and m.realm.can_graze(2),"City accession clears the charge and keeps both camps open")
	return true

func shared_yield() -> bool:
	m.campaign(1465)
	var r:=m.realm
	var c:=r.clan
	c.contact=true
	c.protection=3
	expect(m.migration.set_out(m,0),"Independent clan reaches a shared meadow")
	m.forage[0]=4500
	var before: int=r.livestock[KIN]
	var report:=m.forecast()
	var expected:=March.Economy.graze(before,8,9000,4500)
	m.end_season()
	expect(report.pastures[0].demand==9000 and r.livestock[KIN]==before+expected-54-36,"Independent herd feeds from the same half-covered field and pays its own upkeep")
	expect(m.forage[0]==3000 and m.previous_budget.pastures[0].demand==9000,"Field consumed once")
	return true

func arrival_budget() -> bool:
	var c:=m.realm.clan
	c.contact=true
	c.joined=true
	c.loyalty=90
	m.treaty(false)
	expect(m.migration.set_out(m,2),"Set out for a paid camp")
	m.end_season()
	m.end_season()
	var before:=State.capture(m)
	var plan:=m.forecast()
	var r:=m.realm
	expect(plan.get("lease_due",0)==8 and plan.gold_delta==-11 and plan.council.dues==2,"Charge eight and restore two in dues only on arrival")
	expect(plan.pastures[2].clan==r.livestock[KIN] and plan.sites[1].pasture==2 and plan.sites[1].taxes==2,"Herd and site use the same camp")
	expect(m.forecast()==plan and State.capture(m)==before and r.rent_paid==0,"Read-only repeated quote")
	var money:=r.gold
	r.gold=13
	expect(not m.forecast(CAMP,true).has("lease_due"),"Buying cattle first may put a paid camp out of reach")
	r.gold=0
	expect(m.forecast(CAMP,false).get("lease_due",0)==8,"Sale before march may cover the fee")
	r.gold=money
	m.end_season()
	expect(plan.gold==r.gold and r.gold==money-11 and r.rent_paid==8 and Homes.Treasury.recorded(m)==r.gold,"Season ends at the displayed balance")
	expect(plan.sites==m.previous_budget.sites and plan.council==m.previous_budget.council and plan.pastures==m.previous_budget.pastures,"Arrival forecast matches the actual meadow and council")
	expect(not m.previous_budget.has("lease_due") and m.previous_budget.gold_delta==-3 and not m.forecast().has("lease_due"),"Only immediate ledger carries the actual fee")
	expect(State.valid(State.capture(m)),"Settlement valid for saving")
	expect(State.restore(m,before) and m.forecast()==plan,"Reload keeps the projected order")
	expect(March.Migration.halt(m) and m.forecast().gold_delta==-5 and not m.forecast().has("lease_due"),"Stopping removes both fee and payments")
	m.end_season()
	expect(m.realm.gold==money-5 and m.realm.rent_paid==0,"No residual charge after stopping")
	return true

func halt() -> bool:
	var c:=join_clan()
	m.season=0
	m.treaty(false)
	expect(not March.Migration.halt(m),"No moving household to stop")
	m.migration.set_out(m,2)
	expect(not m.migration.payment_due(m),"No payment on departure")
	m.end_season()
	expect(not m.migration.payment_due(m),"Not close enough to pay")
	m.end_season()
	expect(m.migration.payment_due(m),"This turn will cost gold")
	var point:=c.p
	var gold:=m.realm.gold
	m.realm.gold=7
	expect(not m.migration.payment_due(m),"Cannot take the last seven coins")
	m.realm.gold=gold
	expect(March.Migration.halt(m) and c.p==point and c.motion_turn==1 and not m.migration.payment_due(m),"Halt the remaining order without movement or charge")
	m.end_season()
	expect(c.p==point and c.zone==-1 and m.realm.rent_paid==0,"Held caravan did not move or pay")
	c.p=Clan.PITCHES[2]
	c.goal=0
	m.accords.act(m,"revoke")
	expect(March.Migration.needs_exit(m) and not March.Migration.halt(m),"No cancelling a compulsory exit")
	return true

func saved_rights() -> bool:
	var old:=State.capture(m)
	old.clan.winter_until=1
	expect(State.restore(m,old) and m.realm.clan.winter_until==-1 and old.clan.winter_until==1,"Read old traveller without restoring revoked passage or altering the file")
	m.treaty(false)
	var valid:=State.capture(m)
	valid.clan.winter_until=1
	valid.clan.zone=2
	valid.clan.p=Clan.PITCHES[2]
	expect(State.restore(m,valid) and m.realm.clan.winter_until==1,"Unexpired lease on reload")
	var expired:=valid.duplicate(true)
	expired.clan.winter_until=m.season
	expect(not State.restore(m,expired) and m.realm.clan.winter_until==1,"Reject an occupied winter camp outside its agreement")
	expired.clan.winter_until=m.season+3
	expect(not State.valid(expired),"No indefinite winter lease")
	expired.clan.zone=-1
	expired.clan.winter_until=m.season
	expect(State.restore(m,expired) and m.realm.clan.winter_until==-1,"Clear an old unused expiry after leaving")
	return true

func last() -> bool:
	var c:=join_clan()
	m.realm.captive=true
	m.reserve.clear()
	m.footprint()
	c.loyalty=5
	m.realm.authority=4
	m.season=3
	m.end_season()
	expect(not m.realm.defeated and c.joined and not c.leaving(m),"Cannot lose last centre to weak authority")
	expect(m.total()==500 and m.forecast().sites.size()==1,"Only clan and field army remain")
	return true

func leave_gate() -> bool:
	var c:=join_clan()
	m.realm.owned=true
	m.sync_access()
	m.station=CITY
	m.toggle_row(m.realm.garrison[0].id)
	var order:=m.commit(c.gate,-1,false,KIN)
	expect(not order.has("error"),"Garrison sent to headman")
	for i in 3:
		if m.realm.kin.size()==4: break
		m.end_season()
	expect(m.realm.kin.size()==4 and c.kin_count(m)==300,"Guests are not clansmen")
	c.ultimatum=m.season
	c.loyalty=1
	c.coerced=true
	m.end_season()
	expect(not c.joined and c.hostile and m.total()==1000 and c.kin_count(m)==300,"Guests separated, coerced clan rebels")
	return true
