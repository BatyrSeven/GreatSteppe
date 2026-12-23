extends SceneTree
## Numeric regression suite for seasonal settlements on the actual Shu terrain.
## godot --headless --path . --script res://tests/economy.gd --quit-after 600

const March=preload("res://valley/march.gd")
const Homes=March.Homes
const Surface=preload("res://valley/surface.gd")
const CAMP=Homes.CAMP
const CITY=Homes.CITY
const SUMMER:=Vector2(-34,-20)
const WINTER=Homes.WINTER_CAMP

var game:=March.new()
var checks:=0
var failures:=0

func _initialize() -> void:
	var terrain:=Surface.new()
	if not terrain.load_fields():
		push_error("Cannot load Shu terrain")
		quit(1)
		return
	game.start(terrain.navigation)
	var tests: Array[Callable]=[
		first_spring, stationary_year, nomadic_year, mixed_year, rented_winter, sharing_rights, buildings, common_pasture,
		city_and_guard, partial_companies, local_shortage, insolvency, seasonal_fair, interrupted_season,
		pending_meeting, emergency_supply, last_household, resettlement
	]
	for scenario in tests:
		game.reset()
		expect(scenario.call()==true,"%s did not finish"%scenario.get_method())
	print("Economy: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

func site(report: Dictionary,id: int) -> Dictionary:
	for row: Dictionary in report.sites:
		if row.id==id: return row
	return {}

func balances() -> Array:
	var r:=game.realm
	return [r.gold,r.total(r.livestock),r.total(r.population),game.total(),r.authority]

func settle() -> bool:
	# Valid for quiet seasons only. Separate tests exercise changes during planned orders.
	var m:=game
	var before:=balances()
	var period:=m.season
	var f:=m.forecast()
	var predicted:=[f.gold,f.herd,f.people,f.troops,f.authority]
	var changes:=[f.gold_delta,f.herd_delta,f.people_delta,f.troops_delta,f.authority_delta]
	for i in before.size():
		expect(before[i]+changes[i]==predicted[i],"Unreconciled resource %d in %s"%[i,f.date])
	expect(f.income==f.taxes+f.crafts+f.market+f.trade+f.tribute,"Income breakdown")
	var upkeep:=0
	var losses:=0
	var soldiers:=0
	for army: Dictionary in f.armies:
		upkeep+=army.gold
		losses+=army.losses
		soldiers+=army.size
	expect(upkeep==f.upkeep and losses==-f.troops_delta and soldiers==m.total(),"Army breakdown")
	m.end_season()
	expect(m.season==period+1 and m.previous_budget==f,"Past report differs from forecast for "+f.date)
	expect(balances()==predicted,"Forecast did not match live balances for "+f.date)
	for i in f.pastures.size():
		expect(f.pastures[i].next==m.forage[i],"Pasture %d after %s"%[i,f.date])
	return true

func first_spring() -> bool:
	var m:=game
	var r:=m.realm
	expect(m.previous_budget.is_empty() and m.forage.slice(0,3)==[12000,16000,14000] and m.forage==March.Economy.CAPACITY,"Fresh campaign stocks")
	var f:=m.forecast()
	var camp:=site(f,CAMP)
	expect(f.date=="Весна 1465" and f.sites.size()==1,"No independent tribe or neutral city")
	expect(f.taxes==0 and f.market==0 and f.trade==0 and f.crafts==6,"No free caravan income")
	expect(f.upkeep==8 and f.armies.size()==2 and camp.upkeep==96,"Eight cavalry companies")
	expect(camp.growth==480 and camp.food==108 and camp.herd_delta==276,"First spring flow")
	var meadow: Dictionary=f.pastures[0]
	expect(meadow.demand==6000 and meadow.left==6000 and meadow.next==9000,"First grazing and summer regrowth")
	expect(not f.pastures[2].allowed,"Winter pasture is not common land")
	m.treaty(false)
	expect(not m.forecast().pastures[2].allowed,"Transit alone does not grant grazing")
	expect(m.previous_budget.is_empty() and balances()==[145,6000,3000,800,60] and m.forage[0]==12000,"Forecast spent resources")
	expect(settle(),"Settle spring")
	expect(balances()==[143,6276,3027,800,60],"First spring without caravan or escort")
	expect(r.livestock[Homes.TRIBE]==3000 and r.livestock[CITY]==2000,"No changes to neutral herds")
	var past:=m.previous_budget.duplicate(true)
	expect(m.purchase(CAMP,Homes.HORSE),"Hire a company")
	expect(m.forecast().upkeep==9 and site(m.forecast(),CAMP).food==106,"Trainees need upkeep and leave the civilian count")
	expect(past==m.previous_budget,"Hiring changed the past")
	m.reset()
	expect(m.previous_budget.is_empty() and m.forecast()==f,"Restart restores forecast and forage")
	return true

func stationary_year() -> bool:
	var m:=game
	# No movement all year. Grazing exceeds the available feed in autumn.
	for period in 4:
		var f:=m.forecast()
		expect(site(f,CAMP).growth==[480,251,169,-1131][period],"Exhaustion and cold at the original camp")
		expect(settle(),"Stationary season")
		expect(m.forage[0]==[9000,5724,0,3000][period],"Recovery skips winter")
	expect(balances()==[137,4947,3111,800,60],"Stationary first year")
	return true

func nomadic_year() -> bool:
	var m:=game
	expect(settle(),"First spring on lower ground")
	for dest: Vector2 in [SUMMER,Homes.START]:
		expect(m.pack(),"Pack for seasonal trek")
		var route:=m.commit(dest)
		expect(route.goal==dest and route.after>=10. and m.pitch(),"Seasonal trek must leave time to pitch")
		expect(settle(),"Settle after pitching")
	expect(m.realm.livestock[CAMP]==6891 and m.forage.slice(0,3)==[5176,13724,14000] and m.forage.slice(3)==March.Economy.CAPACITY.slice(3),"Autumn stocks")
	var winter:=m.forecast()
	expect(site(winter,CAMP).growth==-723 and winter.pastures[0].left==0,"Cold plus hunger in the open")
	expect(settle(),"Open winter")
	expect(m.date()=="Весна 1466" and not m.realm.owned and not m.realm.defeated,"Survive a year without cities")
	expect(balances()==[137,5961,3111,800,60],"Annual balance without the V3.5 caravan")
	expect(m.pack(),"Another season is playable")
	return true

func mixed_year() -> bool:
	var m:=game
	var r:=m.realm
	var line: Vector2=m.forces[1].p
	m.station=CAMP
	m.toggle_row(m.reserve[0].id)
	m.toggle_row(m.reserve[1].id)
	var join:=m.commit(line,1)
	expect(m.arrive(join.actor,line),"Four cavalry companies attack together")
	m.treaty(true)
	m.commit(Vector2.ZERO,2)
	expect(m.resolve(March.Battle.BALANCED),"Battle with patrol")
	m.close_report()
	expect(settle(),"Spring after battle")
	expect(balances()==[149,6286,3027,710,64],"Upkeep reflects survivors of the patrol")
	m.commit(Homes.GATE,-1,false,CITY)
	expect(m.resolve(March.Battle.BALANCED),"Storm Akkala")
	m.close_report()
	expect(r.occupied and m.forecast().taxes==0 and site(m.forecast(),CITY).is_empty(),"Occupation is not title")
	expect(m.peace(true) and m.forecast().pastures[2].allowed,"City cession opens winter grazing")
	expect(m.pack(),"Move to winter pasture")
	var route:=m.commit(WINTER)
	expect(route.crossing=="Мост" and not route.future.is_empty(),"Wintering across the bridge takes two moves")
	var summer:=m.forecast()
	expect(summer.taxes==8 and summer.market==8 and summer.crafts==2 and summer.upkeep==6,"City revenue with nomads in transit")
	expect(site(summer,CAMP).growth==0 and site(summer,CAMP).upkeep==72,"No grazing or duplicate guard in transit")
	expect(settle(),"Summer on the road")
	expect(r.livestock[CAMP]==6105 and r.livestock[CITY]==2040,"City grows while the horde travels")
	expect(m.commit(WINTER).goal==WINTER and m.pitch(),"Reissue order in autumn to pitch before winter")
	expect(settle(),"Autumn in shelter")
	expect(site(m.forecast(),CAMP).growth==0 and r.livestock[CAMP]==6167,"No winter growth or frost in shelter")
	expect(settle(),"Protected winter")
	expect(r.livestock[CAMP]==5984 and m.date()=="Весна 1466" and r.owned and not r.captive,"Mixed year completed")
	return true

func rented_winter() -> bool:
	var m:=game
	var r:=m.realm
	expect(not m.rent_winter() and r.gold==145,"Passage required before buying grazing")
	expect(settle(),"Rented route starts on meadow")
	m.treaty(false)
	expect(m.pack(),"Leave in summer")
	var route:=m.commit(WINTER)
	expect(not route.future.is_empty() and route.crossing=="Мост","First crossing in summer")
	expect(settle() and balances()==[135,6071,3055,800,60],"One season of travel without grazing")
	expect(m.commit(WINTER).goal==WINTER and not m.pitch(),"Transit is not permission to pitch")
	expect(m.rent_winter() and r.grazing_until==4,"Autumn lease includes winter")
	expect(not m.rent_winter() and r.gold==127 and r.rent_paid==8 and r.city_treasury==111,"Two deliveries plus one grazing payment")
	expect(m.pitch() and settle(),"Pitch in autumn")
	expect(r.livestock[CAMP]==6108 and m.forage[2]==7929 and not r.packed,"Winter lease still active")
	expect(site(m.forecast(),CAMP).growth==0 and m.forecast().pastures[2].allowed,"Winter shelter")
	expect(settle() and balances()==[123,5901,3111,800,60],"First year with no city and a paid winter")
	expect(m.forage[2]==5321 and r.grazing_until==-1 and not m.forecast().pastures[2].allowed,"Lease expired after winter grazing")
	expect(r.packed and m.forces[0].p==WINTER and not m.pitch() and m.guard==600,"Expired rights pack the horde intact")
	m.reset()
	m.treaty(false)
	m.realm.gold=7
	expect(not m.rent_winter() and m.realm.gold==7 and m.realm.city_treasury==95,"Cannot overdraw for grazing")
	m.realm.gold=8
	expect(m.rent_winter(),"Exact price")
	m.treaty(true)
	expect(not m.rent_winter() and not m.forecast().pastures[2].allowed,"War revokes access")
	return true

func sharing_rights() -> bool:
	var m:=game
	var r:=m.realm
	m.treaty(false)
	const E=March.Economy
	var q:=E.winter_offer(m)
	expect(q.periods[0].stock==14000 and q.periods[1].stock==11500 and not q.short,"Spring recovery, single household")
	r.clan.winter_until=2
	var full:=E.winter_offer(m)
	expect(full.other==3000 and full.periods[0].demand==9000 and full.periods[1].stock==8500 and full.short,"Even a full spring field may run low on the second season")
	expect(not m.rent_winter() and r.rent_paid==0,"No silent charge for short grazing")
	r.clan.winter_until=1
	q=E.winter_offer(m)
	expect(q.periods[1].demand==6000 and not q.short,"Expiry frees space for the second season")
	m.season=2
	r.clan.winter_until=4
	q=E.winter_offer(m)
	expect(q.periods[1].stock==5000 and is_equal_approx(q.periods[1].coverage,5./9.),"No new grass between autumn and frost")
	expect(not m.rent_winter(full) and r.gold==145,"Stale quote cannot be accepted")
	r.livestock[CAMP]=6001
	expect(not m.rent_winter(q) and r.city_treasury==95,"Check size again when buying")
	r.livestock[CAMP]=6000
	expect(m.rent_winter(q) and not m.rent_winter(q) and r.rent_paid==8,"One deliberate payment")
	expect(m.forecast().pastures[2].demand==0 and m.forage[2]==14000,"Rights do not consume grass")
	var partner:=E.winter_offer(m,true)
	expect(partner.herd==3000 and partner.other==6000 and partner.periods==q.periods,"Either buyer gets the same forecast")
	r.captive=true
	expect(E.winter_offer(m,true).other==0,"Lost households cannot reserve forage")
	r.captive=false
	var later:=E.winter_offer(m,true,2)
	expect(later.other==0 and later.periods[0].stock==5500 and later.periods[0].demand==3000,"A later arrival follows both prior seasons of paid grazing and no further use")
	m.forage[2]=0
	q=E.winter_offer(m)
	expect(q.short and q.periods[0].coverage==0. and q.periods[1].coverage==0.,"Bare ground")
	return true

func buildings() -> bool:
	var m:=game
	expect(m.purchase(CAMP,Homes.TENT) and m.purchase(CAMP,Homes.PEN),"Construct portable buildings")
	var f:=m.forecast()
	expect(f.trade==0 and site(f,CAMP).growth==480 and f.gold==89,"Charge now, benefits start next season")
	expect(settle(),"Wait for construction")
	f=m.forecast()
	expect(f.trade==3 and f.income==9 and site(f,CAMP).growth==377,"Tent at open road, pen on meadow")
	m.treaty(true)
	expect(m.forecast().trade==0,"War blocks the tent")
	expect(m.peace(false) and m.forecast().trade==3,"Reopen route")
	expect(m.pack(),"Carry improvements")
	f=m.forecast()
	expect(f.income==0 and site(f,CAMP).growth==0 and f.pastures[0].demand==0,"No portable production on the move")
	m.commit(SUMMER)
	expect(m.pitch(),"Pitch in summer highlands")
	f=m.forecast()
	expect(f.trade==0 and site(f,CAMP).growth==879,"Pen works away from the road, tent does not")
	expect(settle(),"Summer production")
	m.season=3
	expect(site(m.forecast(),CAMP).rate==-8,"Pen cannot prevent winter losses")
	expect(m.pack() and site(m.forecast(),CAMP).rate==-8,"No shelter in a convoy")
	return true

func common_pasture() -> bool:
	# Both herds graze against the same snapshot, with 75% coverage.
	for herds: Array in [[6000,2000],[2000,6000]]:
		for herd: int in herds:
			var change:=March.Economy.graze(herd,8,8000,6000)
			expect(change==(210 if herd==6000 else 70),"A shared meadow must not favour the first herd")
	expect(March.Economy.graze(6000,-8,8000,6000)==-630,"Winter cold is not scaled by coverage")
	expect(March.Economy.graze(6000,0,6000,0)==-600,"Shelter does not eliminate hunger")
	expect(March.Economy.graze(0,8,0,0)==0,"No herd and no demand")
	# (3425 * 8 - 2575 * 10) / 100 = 16.5. Round only the final net change.
	expect(March.Economy.graze(6000,8,6000,3425)==17,"Fractional coverage rounds the final half head up")
	var m:=game
	m.forage[0]=4500
	var f:=m.forecast()
	expect(f.pastures[0].coverage==.75 and site(f,CAMP).growth==210,"Shortage in live forecast")
	expect(settle() and m.forage[0]==3000,"An exhausted pasture regrows just once")
	return true

func grant_city() -> bool:
	game.treaty(true)
	game.realm.occupied=true
	return game.peace(true)

func city_and_guard() -> bool:
	var m:=game
	var r:=m.realm
	expect(grant_city(),"Set up city")
	expect(m.purchase(CITY,Homes.UPGRADE) and m.purchase(CITY,Homes.FOOT),"Upgrade and hire")
	r.livestock[CITY]=4999
	r.population[CITY]=2999
	var f:=m.forecast()
	var city:=site(f,CITY)
	expect(city.taxes==10 and city.market==10 and city.crafts==2,"Level five and four complete groups of 600")
	expect(city.food==108 and city.village==80 and city.upkeep==12,"City food and garrison upkeep")
	expect(city.growth==1 and city.herd==4960,"Growth cap applies before consumption")
	r.grain_blocked=true
	r.craft_blocked=true
	var blocked:=site(m.forecast(),CITY)
	expect(blocked.village==0 and blocked.growth==0 and blocked.crafts==0 and blocked.taxes==10,"Lost village outputs only")
	r.grain_blocked=false
	r.craft_blocked=false
	expect(settle(),"City production")
	m.station=CITY
	m.toggle_row(r.garrison[0].id)
	var sortie:=m.commit(Vector2(34,5))
	expect(m.forces[sortie.actor].source==CITY and r.garrison.is_empty(),"Garrison deployed")
	expect(site(m.forecast(),CITY).upkeep==12 and site(m.forecast(),CAMP).upkeep==96,"A sortie still eats at home")
	m.commit(Vector2.ZERO,-1,true)
	expect(site(m.forecast(),CITY).upkeep==0 and site(m.forecast(),CAMP).upkeep==108,"Returning to another centre transfers upkeep")
	return true

func partial_companies() -> bool:
	var m:=game
	March.Squads.assign_rows(m.forces[1],m.rolls.muster(11,105))
	# 11/100 + 105/200 companies, rounded up only after summing.
	var f:=m.forecast()
	expect(f.upkeep==7 and site(f,CAMP).upkeep==80,"One mixed army costs one gold and eight heads")
	m.choose(1)
	m.divide()
	f=m.forecast()
	expect(f.upkeep==8 and site(f,CAMP).upkeep==81,"Separate armies round separately")
	m.commit(Vector2.ZERO,1)
	expect(m.forecast().upkeep==7 and site(m.forecast(),CAMP).upkeep==80,"Reunited companies do not pay twice")
	expect(settle(),"Partial companies")
	return true

func local_shortage() -> bool:
	var m:=game
	var r:=m.realm
	expect(grant_city(),"Set up isolated shortage")
	r.population[CITY]=3000
	r.livestock[CITY]=0
	r.garrison=m.rolls.muster(0,200)
	m.forces[1].source=CITY
	var f:=m.forecast()
	expect(f.crisis and f.gold_gap==0 and site(f,CITY).shortage==64,"Local famine after village deliveries")
	expect(not site(f,CAMP).crisis and site(f,CITY).crisis,"Only one centre is hungry")
	expect(f.troops_delta==-80 and f.authority_delta==-8,"Only troops fed by Akkala suffer")
	expect(settle(),"Local food crisis")
	expect(m.guard==600 and m.forces[1].horse==160 and March.Squads.amount(r.garrison)==160,"Losses in field and garrison")
	expect(r.population[CITY]==2835 and r.population[CAMP]==3027,"One site shrinks, the other grows")
	expect(r.livestock[CAMP]==6300 and r.livestock[CITY]==0,"No borrowing from another herd")
	return true

func insolvency() -> bool:
	var m:=game
	m.realm.gold=2
	expect(not m.forecast().crisis and m.forecast().gold==0,"Breaking even is not a crisis")
	m.realm.gold=1
	var f:=m.forecast()
	expect(f.gold_gap==1 and f.crisis and f.troops_delta==-160,"Deficit after counting income")
	expect(settle() and balances()==[0,6276,2835,640,52],"A gold crisis alone affects people and troops")
	m.reset()
	m.realm.gold=0
	m.realm.authority=4
	m.realm.livestock[CAMP]=0
	expect(m.pack(),"Insolvent convoy")
	f=m.forecast()
	expect(f.gold_gap==8 and site(f,CAMP).shortage==204 and f.authority_delta==-4,"Shortfalls and authority floor")
	expect(settle() and balances()==[0,0,2835,640,0],"Two shortfalls cause a single loss, no negative stock")
	expect(m.forces[0].horse==480 and m.guard==480 and m.forces[1].horse==160,"Wagon mirrors the reduced guard once")
	expect(m.pitch() and m.total()==640,"Pitching cannot restore lost guards")
	return true

func seasonal_fair() -> bool:
	var m:=game
	m.realm.livestock[CAMP]=0
	m.realm.gold=11
	expect(site(m.forecast(),CAMP).shortage==204,"No herd to feed the camp")
	expect(not m.exchange_error(CAMP,true).is_empty() and not m.exchange(CAMP,true),"Cannot spend twelve gold with only eleven")
	expect(m.realm.gold==11 and m.realm.livestock[CAMP]==0,"Rejected purchase changed balances")
	m.realm.gold=145
	expect(m.exchange_error(CAMP,true).is_empty() and m.exchange(CAMP,true),"Buy cattle before spring settlement")
	expect(m.realm.gold==133 and m.realm.livestock[CAMP]==500,"The buyer pays immediately")
	expect(not m.exchange(CAMP,true) and not m.exchange(CAMP,false),"One transaction in either direction per centre")
	expect(not m.forecast().crisis and m.forecast().herd==336,"The new herd prevents starvation")
	expect(settle() and balances()==[131,336,3027,800,60],"Bought stock grazes and the price is charged once")
	var spring:=m.previous_budget.duplicate(true)
	expect(not m.exchange(CAMP,false),"Cannot sell fewer than 500 heads")
	expect(m.exchange(CAMP,true) and m.realm.livestock[CAMP]==836,"Next season restores a transaction")
	expect(m.previous_budget==spring,"A summer purchase must not rewrite spring")

	m.reset()
	m.realm.gold=0
	expect(m.forecast().gold_gap==2 and m.exchange(CAMP,false),"Sell cattle to cover upkeep")
	expect(m.realm.gold==8 and m.realm.livestock[CAMP]==5500,"Sale proceeds and local herd")
	expect(not m.forecast().crisis and not m.exchange(CAMP,false),"One sale resolves the deficit")
	expect(settle() and balances()==[6,5736,3027,800,60],"Sold stock does not graze")

	m.reset()
	expect(not m.exchange(CITY,true),"Cannot buy for a foreign town")
	m.treaty(true)
	expect(not m.exchange(CAMP,true) and not m.exchange(CAMP,false),"War closes the road fair")
	m.realm.occupied=true
	expect(not m.exchange(CITY,false) and m.peace(true),"Occupation grants no market rights")
	expect(m.exchange(CAMP,false) and m.exchange(CITY,true),"The city has a separate transaction")
	expect(m.realm.gold==141 and m.realm.livestock[CAMP]==5500 and m.realm.livestock[CITY]==2500,"Common treasury, separate herds")
	expect(not m.exchange(CITY,false) and not m.exchange(CAMP,true),"Both local fair limits hold")

	m.reset()
	expect(m.pack() and not m.exchange(CAMP,true) and not m.exchange(CAMP,false),"No fair while travelling")
	expect(m.commit(SUMMER).goal==SUMMER and m.pitch(),"Set up camp away from the road")
	expect(not m.exchange(CAMP,true) and not m.exchange(CAMP,false),"Highland camp cannot reach the fair")
	expect(balances()==[145,6000,3000,800,60],"Inaccessible fairs leave stocks untouched")
	return true

func interrupted_season() -> bool:
	var m:=game
	m.treaty(true)
	m.forces[1].share=0.
	m.choose(1)
	m.commit(Vector2.ZERO,2)
	expect(settle(),"One full season to change a planned order")
	var prior:=m.previous_budget.duplicate(true)
	m.end_season()
	expect(m.ending and m.encounter!=null and m.season==1,"Pause on scheduled battle")
	expect(m.resolve(March.Battle.BALANCED),"Resolve queued battle")
	m.end_season()
	expect(m.previous_budget==prior and m.forage[0]==9000 and m.realm.gold==143,"Report blocks settlement")
	m.close_report()
	expect(m.season==2 and m.forage[0]==5724 and m.previous_budget.upkeep==7,"Settlement after battle uses survivors")
	expect(balances()==[142,6336,3055,680,55],"Queued battle changes the economic forecast")
	m.close_report()
	expect(m.season==2 and m.realm.gold==142 and m.forage[0]==5724,"No repeated settlement")
	return true

func pending_meeting() -> bool:
	var m:=game
	expect(grant_city(),"Set up pending merger")
	var target: Vector2=m.forces[1].p
	March.Squads.assign_rows(m.forces[1],m.rolls.muster(40,0))
	var ally:=m.spawn(Vector2(-12,13),0,80,false,0.)
	m.choose(ally)
	m.commit(target,1,false,-1,CITY)
	expect(settle(),"Wait one turn for rendezvous")
	m.end_season()
	var f:=m.previous_budget
	expect(f.upkeep==7 and site(f,CITY).upkeep==10 and site(f,CAMP).upkeep==72,"Rendezvous rounds once at selected supplier")
	expect(m.arrive(ally,target) and m.forces[ally].source==CITY and m.total()==720,"Supply persists after animation")
	m.reset()
	March.Squads.assign_rows(m.forces[1],m.rolls.muster(2,0))
	ally=m.spawn(Vector2(-12,13),2,0,false,0.)
	m.realm.livestock[CAMP]=0
	m.choose(ally)
	m.commit(target,1)
	expect(settle(),"First season of starvation")
	m.end_season()
	if m.meetings.has(ally): m.arrive(ally,target)
	expect(m.meetings.is_empty() and not m.forces.has(ally) and not m.forces.has(1),"Starvation cannot leave an empty army on the map")
	return true

func emergency_supply() -> bool:
	var m:=game
	expect(grant_city(),"Set up city as the remaining supplier")
	m.realm.captive=true
	m.reserve.clear()
	var f:=m.forecast()
	expect(site(f,CITY).upkeep==24 and site(f,CAMP).is_empty(),"Lost camp diverts field upkeep to city")
	expect(settle() and m.forces[1].source==CITY,"Emergency supplier persists")
	return true

func last_household() -> bool:
	var m:=game
	m.realm.population[CAMP]=1
	m.realm.livestock[CAMP]=0
	m.end_season()
	expect(m.realm.defeated and m.realm.population[CAMP]==0,"An army alone cannot sustain the campaign")
	m.end_season()
	expect(m.season==1,"End of campaign blocks future seasons")
	m.reset()
	expect(grant_city(),"Set up last household with a city")
	m.realm.population[CAMP]=1
	m.realm.livestock[CAMP]=0
	expect(settle() and not m.realm.defeated,"The city survives the loss of the horde")
	expect(not m.realm.controls(CAMP) and m.in_field()==640 and m.total()==640,"Surviving guards become field troops exactly once")
	for u: Dictionary in m.forces.values():
		if not u.foreign: expect(u.source==CITY,"The city takes over supply")
	expect(settle(),"Another season with the city alone")
	return true

func resettlement() -> bool:
	var m:=game
	expect(grant_city(),"Royal town")
	var r:=m.realm
	r.population[CITY]=0
	r.gold=250
	var town: Dictionary=r.lands.seats[12]
	town.attached=true
	town.loyalty=65
	town.known=true
	town.pledged=0
	r.population[12]=0
	expect(not m.purchase(CITY,Homes.UPGRADE),"No construction with zero families")
	expect(not r.lands.act(m,12,"build"),"No expansion of deserted secondary town")
	expect(not m.exchange(CITY,false),"Cannot sell at empty town market")
	expect(not m.exchange(12,false),"Cannot sell at empty secondary market")
	expect(m.ambitions.city(m)<0,"No deserted capital for a merchant victory")
	for i in 4:
		var q:=m.forecast()
		expect(not q.freight.open and q.freight.toll==0,"No toll during recovery "+str(i))
		expect(not r.lands.markets.hubs(m,r.camp).has(CITY) and not r.lands.markets.hubs(m,r.camp).has(12),"No empty hubs "+str(i))
		for id in [CITY,12]:
			var row:=site(q,id)
			expect(row.taxes+row.market+row.crafts+row.trade==0,"No income at "+str(id)+" season "+str(i))
			expect(row.people_delta==25 and row.people==25*(i+1),"Rural arrivals in "+str(id)+" season "+str(i))
		expect(settle(),"Recovery season "+str(i))
	var normal:=m.forecast()
	expect(normal.freight.open and normal.freight.toll==4,"Caravans after fourth arrival")
	expect(m.ambitions.city(m)==CITY,"Restored city for trade")
	for id in [CITY,12]:
		var row:=site(normal,id)
		expect(row.taxes>0 and row.market>0 and row.crafts>0 and row.people==101,"Ordinary growth after recovery")
		expect(r.lands.markets.hubs(m,r.camp).has(id),"Caravans return")
	expect(m.purchase(CITY,Homes.UPGRADE) and r.lands.act(m,12,"build"),"Builders return")
	r.population[CITY]=97
	r.grain_blocked=true
	var stalled:=site(m.forecast(),CITY)
	expect(stalled.people_delta==0 and not stalled.crisis,"Cannot bring in families from a blocked village")
	r.grain_blocked=false
	expect(site(m.forecast(),CITY).people_delta==3,"Last group respects the threshold")
	r.population[CITY]=0
	r.population[12]=0
	r.gold=0
	r.population[CAMP]=17
	expect(m.forecast().gold_gap>0 and site(m.forecast(),CITY).people_delta==0,"No settlement in a wage crisis")
	r.lands.holds[12]={"source":31}
	expect(site(m.forecast(),12).people_delta==0,"No settlement under occupation")
	r.lands.holds.clear()
	m.campaign(742)
	r=m.realm
	r.population[CITY]=0
	m.end_season()
	expect(r.population[CITY]==25,"Independent Akkala also resettles")
	r.population[12]=0
	var trading: Dictionary=r.lands.seats[12]
	trading.trade=true
	trading.treasury=80
	var coin: int=trading.treasury
	var guard:=March.Economy.formation("",12,[],trading.rows)
	var contract: Dictionary=r.lands.markets.quote(m,12)
	expect(contract.amount==0 and contract.why=="Рынок опустел","No delivery from an empty partner")
	r.lands.feed_reserve(m,12)
	expect(r.population[12]==25 and trading.treasury==coin-guard.gold,"Independent district also loses income")
	r.population[12]=0
	trading.treasury=0
	for i in 48: r.lands.feed_reserve(m,12)
	expect(r.population[12]>=100,"Cash-starved independent district can recover")
	return true
