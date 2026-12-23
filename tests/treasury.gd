extends SceneTree
const Archive=preload("res://valley/archives.gd")
const March=Archive.March
const State=Archive.State
const Treasury=March.Homes.Treasury
const Surface=preload("res://valley/surface.gd")
var m:=March.new()
var checks:=0
var failures:=0
var desk:=Archive.new("user://qa-cash-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()])

func expect(ok: bool,why: String) -> bool:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)
	return ok

func _initialize() -> void:
	var terrain:=Surface.new()
	if not terrain.load_fields():
		push_error("No world data")
		quit(1)
		return
	m.start(terrain.navigation,terrain.trail)
	moves()
	shortfall()
	caravans()
	update()
	for slot in Archive.FILES.size():
		for ext in ["",".bak",".tmp"]:
			var f: String=desk.path(slot)+ext
			if FileAccess.file_exists(f): DirAccess.remove_absolute(f)
	DirAccess.remove_absolute(desk.folder)
	print("Treasury: %d checks, %d failed"%[checks,failures])
	quit(1 if failures else 0)

func check_books(tag: String) -> void:
	var r:=m.realm
	expect(Treasury.recorded(m)==r.gold,"Unexplained cash flow "+tag)
	expect(Treasury.net(r.accounts)==r.seasonal_gold,"Season postings "+tag)
	var q:=m.forecast()
	var b:=Treasury.season(q)
	expect(Treasury.income(b)==q.income and Treasury.net(b)==q.gold_delta,"Reserve and forecast "+tag)
	var payments:=Treasury.trade_at(q)
	var total:=0
	for part: int in payments.values(): total+=part
	expect(total==q.trade+q.tribute,"Relays "+tag)

func moves() -> void:
	m.campaign(0)
	var r:=m.realm
	check_books("spring")
	expect(m.accords.act(m,"trade") and m.accords.act(m,"gift"),"Trade and gift")
	expect(m.purchase(9,r.HORSE) and m.purchase(9,r.TENT),"Direct charges")
	expect(m.exchange(9,false),"Manual sale")
	expect(r.lands.act(m,15,"envoy") and r.lands.act(m,12,"gift") and r.lands.act(m,12,"trade"),"External contract")
	var before:=r.accounts.duplicate()
	check_books("first contracts")
	for j in 5:
		m.forecast()
		Treasury.season(m.forecast())
		Treasury.recorded(m)
	expect(before==r.accounts,"Reopening a quote never books it")
	m.end_season()
	var q:=m.previous_budget
	expect(r.accounts==Treasury.season(q),"Exactly one posted report")
	expect(r.accounts.trade>0 and r.accounts.upkeep>0 and r.accounts.crafts>0,"Primary categories")
	check_books("settled")
	r.livestock[9]=0
	r.provision=0
	m.end_season()
	expect(r.accounts.purchases==12 and r.exchange_gold==8,"Market order and automatic purchase are separate")
	check_books("new lot")
	var captured:=State.capture(m)
	expect(State.restore(m,captured) and State.capture(m)==captured,"Restoring books")
	for key in Treasury.book():
		var broken:=captured.duplicate(true)
		broken.centres.accounts[key]="unknown"
		expect(not State.valid(broken),"Type "+key)
		broken.centres.accounts[key]=-1 if key!="carry" else 0.5
		expect(not State.valid(broken),"Range "+key)
	var inconsistent:=captured.duplicate(true)
	inconsistent.centres.accounts.taxes+=1
	expect(not State.valid(inconsistent),"Season total consistency")
	inconsistent=captured.duplicate(true)
	inconsistent.centres.accounts.start=m.season+1
	expect(not State.valid(inconsistent),"Future balance")
	inconsistent=captured.duplicate(true)
	inconsistent.centres.accounts.extra=0
	expect(not State.valid(inconsistent),"Unknown account")
	expect(State.capture(m)==captured,"Failed reads are inert")

func shortfall() -> void:
	m.reset()
	m.realm.gold=0
	var q:=m.forecast()
	var b:=Treasury.season(q)
	expect(b.unpaid==2 and b.upkeep==8 and Treasury.net(b)==0,"Cash may reach zero without going into debt")
	m.end_season()
	expect(m.realm.gold==0 and m.realm.accounts.unpaid==2,"No imaginary balance")
	var draft:=Treasury.book()
	draft.unpaid=1
	expect(not Treasury.valid(draft,1,1,1000),"Debt cannot exceed pay")

func caravans() -> void:
	m.reset()
	var land:=m.realm.lands
	land.act(m,12,"gift")
	land.act(m,12,"trade")
	m.end_season()
	var old:=m.previous_budget
	var prior:=Treasury.trade_at(old)
	expect(prior[9]==2,"Via a foreign city, paid to the camp")
	m.realm.owned=true
	m.forces.erase(2)
	var q:=m.forecast()
	var by_hub:=Treasury.trade_at(q)
	expect(by_hub[6]==6 and by_hub[9]==0,"City receives its own four coins and the external relay")
	expect(Treasury.trade_at(old)==prior,"Prior dispatch keeps the original hub")
	var family: Dictionary=land.seats[28]
	family.known=true
	family.standing=60
	land.act(m,28,"oath")
	q=m.forecast()
	var revenue:=Treasury.season(q)
	expect(revenue.dues==3 and revenue.taxes==8,"Clans pay dues, cities pay tax")
	check_books("oath")
	March.Patrols.plunder(m,28,{"source":31})
	expect(m.realm.accounts.raids==12,"Pillage separately from wages")
	check_books("looted")

func update() -> void:
	var base:=OS.get_environment("GREAT_STEPPE_FIXTURES")
	if base.is_empty(): base=ProjectSettings.globalize_path("res://tests/fixtures")
	for version in range(1,16):
		var path:=base.path_join("valley-v%d.json"%version)
		var bytes:=FileAccess.get_file_as_bytes(path)
		var entry:=Archive.read_one(path)
		if not expect(not entry.has("error") and entry.version==version,"Read v"+str(version)): continue
		if not expect(State.restore(m,entry.state),"Restore v"+str(version)): continue
		var r:=m.realm
		expect(m.leaders.posts.is_empty(),"Legacy campaign has no new governors")
		if version<15: expect(r.tax_orders.is_empty() and r.city_loyalty==60,"No new taxes on a migrated campaign")
		if version==15:
			expect(r.gold==314 and m.season==15 and r.city_loyalty==60 and r.tax_orders=={6:1},"Windows V9.5 levy before council")
			expect(m.chief_at(6).name==m.accords.governor and m.post_force(6).leader==-1,"Preserve the original council")
			m.end_season()
			expect(not r.tax_orders and r.city_loyalty==50 and r.accounts.taxes==123 and r.gold==352,"Apply the original order once")
			check_books("first spring after levy")
		elif version==14:
			expect(m.season==15 and m.ambitions.earned.has(2) and r.owned,"Windows V9.4 trade victory")
			expect(r.accounts.start==0 and r.accounts.trade>0,"Original accounts preserved")
			check_books("beta save")
		else:
			expect(r.accounts==Treasury.book(m.season,r.seasonal_gold),"Keep recorded net without inventing history")
		if version==13:
			expect(r.gold==314 and m.season==15 and r.accounts.carry==379 and m.ambitions.earned.has(2),"Windows V8.0 trade victory")
			check_books("actual alpha save")
			m.end_season()
			expect(m.season==16 and r.accounts.trade==m.previous_budget.trade and r.accounts.carry==379,"Only new totals get a breakdown")
			check_books("first season after migration")
		var after:=State.capture(m)
		if not expect(desk.store(0,m),"Write migrated save v"+str(version)): continue
		m.reset()
		expect(not desk.resume(0,m).has("error") and State.capture(m)==after,"Readback v"+str(version))
		expect(bytes==FileAccess.get_file_as_bytes(path),"Original source changed")
