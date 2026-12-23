extends RefCounted
## Signed clauses own their deadlines. The existing household, garrison,
## winter reserve and caravan books remain the only sources of supplies.
const T=preload("res://valley/treaty_terms.gd")
const P=T.P
const H=P.Homes
const F=P.Frontier

static func reaches(m: RefCounted,id: int) -> Array:
	return m.politics.domains(id) if id in P.STATES else [id]

static func other_side(m: RefCounted,a: int,b: int) -> int:
	var p: P=m.politics
	if a in [p.office,p.state]: return b
	if b in [p.office,p.state]: return a
	return -1

static func trade(m: RefCounted,a: int,b: int,on: bool,market: int=-1) -> void:
	if m.politics.office not in [a,b]: return
	var other:=market if market>=0 else other_side(m,a,b)
	if other<0: return
	if other in P.STATES: other=T.owned_market(m,other)
	if other==6:
		m.accords.trade=on
		if not on: m.accords.deliveries=0
	elif other in F.SEATS:
		var s: Dictionary=m.realm.lands.seats[other]
		if s.attached: return
		s.trade=on
		s.known=true
		s.pressure=0
		s.envoy=-1

static func raid_permitted(m: RefCounted,site: int) -> bool:
	var p: P=m.politics
	var attacker:=p.owner(site)
	if attacker==p.state or T.availability(m,"war",attacker,p.state): return false
	# A safe road can have been agreed locally, including with the
	# player's town or clan when its ruler conducts foreign policy.
	for a: int in [attacker,site]:
		for b: int in [p.state,p.office]:
			if T.has(m,a,b,["safe","migration"]): return false
	return true

static func raid(m: RefCounted,site: int) -> void:
	var p: P=m.politics
	var attacker:=p.owner(site)
	change_war(m,attacker,p.state,true)
	p.serial+=1
	var origin: String=" Дозор · "+P.title(site)+"." if attacker!=site else ""
	p.record(m,"%s объявляет войну. Цель · %s.%s"%[P.title(attacker),P.title(p.state),origin])

static func change_war(m: RefCounted,a: int,b: int,on: bool,direct:=true) -> void:
	var p: P=m.politics
	if a==b or p.owner(a)==p.owner(b): return
	var subject:=other_side(m,a,b)
	p.set_war(a,b,on)
	p.attackers.erase(P.key(a,b))
	p.attackers.erase(P.key(b,a))
	for ally: int in P.ACTORS:
		p.changes.erase(T.call_key(a,ally,b))
		p.changes.erase(T.call_key(b,ally,a))
	if on:
		if direct: p.attackers[P.key(b,a)]=true
		for row: Dictionary in p.ledger.duplicate():
			var x:=p.owner(row.giver)
			var y:=p.owner(row.taker)
			if x!=y and x in [a,b] and y in [a,b] and T.current(m,row): finish(m,row,"Война")
		p.change(m,b,a,-40,"Объявление войны")
		p.change(m,a,b,-15,"Начало войны")
	else:
		p.change(m,b,a,10,"Мирный договор")
		p.change(m,a,b,10,"Мирный договор")
	if subject<0: return
	for seat: int in reaches(m,subject):
		if m.realm.controls(seat): continue
		if not on:
			m.cancel_attacks(seat)
			m.Occupation.truce(m,seat)
		if seat==6:
			if on:
				var previous: int=m.accords.standing
				m.accords.declare(m)
				m.accords.standing=previous
			else:
				m.war=false
				m.realm.occupied=false
				m.realm.under_attack=false
				m.accords.status=m.Treaties.WHITE
				m.accords.pass_until=m.season+1
		elif seat==10:
			m.realm.clan.hostile=on
			m.realm.clan.contact=true
			m.realm.clan.defeated=false
			if on: m.realm.clan.protection=-1
		else:
			var s: Dictionary=m.realm.lands.seats[seat]
			s.war=on
			s.known=true
			s.occupied=false
			s.trade=false
			s.pressure=0
			s.patron=-1
			s.protect_due=-1
			if on: H.Grazing.terminate(m,seat)
			else: s.calm=m.season+m.Patrols.PEACE
	m.rivals.reconsider(m)
	m.sync_access()

static func cash(m: RefCounted,a: int,b: int,n: int) -> bool:
	var p: P=m.politics
	if p.gold(m,a)<n: return false
	p.pay(m,a,-n)
	p.pay(m,b,n)
	return true

static func placed(m: RefCounted,row: Dictionary) -> bool:
	if row.unit==-10: return m.realm.clan.zone==row.site
	var p: P=m.politics
	if p.local: return m.realm.lands.seats[p.office].get("pitch",-1)==row.site
	return not m.realm.packed and not m.realm.lost_camp and m.realm.pasture(m.realm.camp)==row.site

static func unpaid(m: RefCounted,site: int,herd_id:=0) -> Dictionary:
	for row: Dictionary in T.contracts(m,m.politics.office,-1,["pasture"]):
		if row.taker!=m.politics.office or row.unit!=herd_id or row.site!=site: continue
		if row.has("payment") and not row.has("paid"): return row
	return {}

static func entry(m: RefCounted,site: int,herd_id:=0,pay:=false,change:=0) -> String:
	if not m.politics.active: return ""
	var row:=unpaid(m,site,herd_id)
	if not row: return ""
	if m.realm.gold+change<row.payment: return "Для размещения нужно %d золота"%row.payment
	if pay:
		if not cash(m,row.taker,row.giver,row.payment): return "Не хватает золота для размещения"
		row.paid=m.season
		m.politics.record(m,"Размещение стада · %s. Уплачено %d золота."%[H.Grazing.names[site],row.payment])
	return ""

static func herd(m: RefCounted,a: int,b: int,n: int) -> bool:
	var home:=T.source(m,a)
	var destination:=T.source(m,b)
	if home<0 or destination<0 or m.realm.livestock[home]<n: return false
	m.realm.livestock[home]-=n
	m.realm.livestock[destination]+=n
	return true

static func goal(m: RefCounted,row: Dictionary) -> Vector2:
	return T.Service.point(m,T.Service.target(m,row))

static func dispatch(m: RefCounted,row: Dictionary) -> void:
	var p: P=m.politics
	if row.giver==p.office:
		var u: Dictionary=m.forces.get(row.unit,{})
		if not u: return
		var chosen:=T.contingent(m,row)
		if not chosen: return
		if chosen.size()<u.rows.size():
			P.Squads.assign_rows(u,P.Squads.chosen(u.rows,[row.squad],false))
			var id: int=m.deploy(u.p,chosen,false,u.share)
			m.forces[id].source=u.source
			if m.selected==u.id: m.marked.erase(row.squad)
			u=m.forces[id]
		row.serving=u.id
		u.duty=row.id
		T.Service.order(m,row,u)
	elif row.taker==p.office:
		var seat: int=-row.unit
		var troops: Array=m.stationed(seat)
		for item: Dictionary in T.contingent(m,row):
			if item.get("ready",0)>m.season: continue
			troops.erase(item)
			if m.station==seat: m.marked.erase(item.id)
			var id: int=m.deploy(m.realm.place(seat),[item],false,m.station_share(seat))
			m.forces[id].source=seat if m.realm.controls(seat) else m.realm.support()
			m.forces[id].loan=row.id
			row.serving=id
			row.target=goal(m,row)
			break

static func demobilise(m: RefCounted,row: Dictionary) -> void:
	var uid: int=row.get("serving",-1)
	var u: Dictionary=m.forces.get(uid,{})
	if not u: return
	if u.get("loan",-1)==row.id:
		if m.freight.assigned(uid): m.freight.cancel(m,true)
		for company: Dictionary in u.rows: company.ready=m.season+1
		m.stationed(-row.unit).append_array(u.rows)
		m.forces.erase(uid)
		if m.selected==uid: m.choose(-1)
	elif u.get("duty",-1)==row.id:
		u.erase("duty")
		u.plan={}

static func finish(m: RefCounted,row: Dictionary,reason: String) -> void:
	if row.has("end"): return
	var p: P=m.politics
	row.end=m.season
	row.why=reason
	var a: int=row.giver
	var b: int=row.taker
	var k: String=row.kind
	if k in T.SOLDIERS: demobilise(m,row)
	if k=="vassal":
		for guarantee: Dictionary in T.contracts(m,a,b,["autonomy"]): finish(m,guarantee,reason)
	var other:=other_side(m,a,b)
	if other<0: return
	if k=="trade":
		trade(m,a,b,false,row.get("market",-1))
		for dependent: Dictionary in T.contracts(m,a,b,["tariff"]): finish(m,dependent,reason)
	if k=="vassal" and a==6: m.accords.status=m.Treaties.WHITE
	if other==6:
		if k=="defence": m.accords.alliance_until=-1
		if (k=="pass" and a==6) or k=="mutual": m.accords.pass_until=-1
		if k=="pasture" and a==6:
			if row.unit==-10: m.Migration.fold_winter(m)
			else: m.end_lease()
		m.sync_access()
	if k=="pasture" and row.site>=3 and b==p.office:
		var site: int=H.Grazing.owners[row.site]
		if site in F.SEATS: H.Grazing.terminate(m,site)
	if k=="guarantee" and b==10: m.realm.clan.protection=-1
	if k=="powers" and p.local: p.mandate.autonomy=false
	if k in ["pass","defence","mutual","migration"] and other==6 and not m.passage and not T.has(m,p.office,6,["migration"]):
		m.end_lease()
	p.record(m,T.label(k)+" · "+P.title(other)+". "+reason+".")

static func transfer(m: RefCounted,id: int,to: int,force:=false) -> void:
	var p: P=m.politics
	var previous:=p.owner(id)
	if previous==to: return
	if id==p.office and p.local:
		p.mandate.patron=to
		p.mandate.choice=id
		return
	for agreement: Dictionary in T.contracts(m,p.office,-1,["trade"]):
		if agreement.get("market",-1)==id:
			finish(m,agreement,"Смена владельца рынка")
	if to==p.state and not p.local:
		if id==6:
			m.war=false
			m.accords.annex(m,not force)
			m.sync_access()
		elif id==10:
			m.realm.clan.contact=true
			m.realm.clan.accept(m,force)
		else:
			p.govern(m,id,true)
			var s: Dictionary=m.realm.lands.seats[id]
			s.coerced=force and P.tribe(id)
			if force:
				s.loyalty=32 if P.tribe(id) else m.Councils.CONQUEST
				if not P.tribe(id):
					m.realm.population[id]+=P.Squads.amount(s.rows)
					s.rows.clear()
	elif m.realm.controls(id):
		if P.tribe(id): m.realm.lands.release(m,id,true)
		else: m.Occupation.independence(m,id,m.realm.support(id))
	p.owners[id]=to
	p.change(m,id,to,10,"Смена покровителя")

static func unite(m: RefCounted,subject: int,crown: int) -> void:
	var p: P=m.politics
	var origin:=p.origin()
	var partner:=subject if p.state==crown else crown
	var successor:=p.leader(m,crown)
	# Move the actual assets into the one player account before rebinding
	# the office. Territory and field forces already held stay in place.
	cash(m,partner,p.office,p.gold(m,partner))
	var combined: Dictionary=p.goods[p.office].duplicate()
	for k: String in ["gear","grain"]: combined[k]+=p.goods[partner][k]
	m.realm.prisoners+=p.goods[partner].prisoner
	p.goods[subject]={"grain":0,"gear":0,"prisoner":0}
	p.goods[crown]=combined
	p.purses[subject]=0
	p.purses[crown]=0
	if p.state!=crown:
		p.rulers[subject]=m.court.title
		p.changes.origin=origin
		p.state=crown
		p.office=crown
		p.install_court(m,successor)
	for id: int in p.owners.keys():
		if p.owners[id]==subject: p.owners[id]=crown
	p.owners[subject]=crown
	for site: int in p.domains(crown):
		if not m.realm.controls(site):
			# A jurisdiction can be in the sovereign ledger before its
			# household switches from AI to the player's account.
			p.owners.erase(site)
			transfer(m,site,crown)
	p.inbox.clear()
	p.change(m,subject,crown,30,"Объединение держав")
	p.record(m,"Единая держава · "+P.title(crown)+". Хан — "+successor+".")

static func league_change(m: RefCounted,group: Dictionary) -> void:
	var p: P=m.politics
	if group.members.size()<2:
		p.coalitions.erase(group)
		group.members=[]
	for v: Dictionary in p.votes.duplicate():
		if v.league==group.id and v.members!=group.members:
			p.votes.erase(v)
			p.record(m,"Голосование отменено · изменился состав объединения. "+T.label(v.row.kind)+".")
	for entry: Dictionary in p.ledger:
		if entry.kind not in ["military","coalition"] or entry.get("league",-1)!=group.id or entry.has("end"): continue
		if entry.giver not in group.members or entry.taker not in group.members:
			finish(m,entry,"Выход участника")
		elif group.military: entry.kind="military"

static func join_realm(m: RefCounted,id: int,ruler: int) -> void:
	var p: P=m.politics
	var group:=T.league(m,id)
	if group:
		group.members.erase(id)
		league_change(m,group)
		p.record(m,P.title(id)+" покидает объединение при смене власти.")
	for v: Dictionary in p.votes.duplicate():
		if T.obsolete_ballot(v,id):
			p.votes.erase(v)
			p.record(m,"Голосование отменено · смена власти. "+T.label(v.row.kind)+".")
	# The new subject has no independent foreign policy. Keep the crown's
	# own wars and attackers intact, including those against the same foe.
	var foes:=T.separate_wars(m,id)
	for foe: int in foes: p.set_war(id,foe,false)
	if foes: p.record(m,P.title(id)+" завершает отдельные войны при вступлении в державу.")
	transfer(m,id,ruler,T.occupied(m,id))

static func vote(m: RefCounted,row: Dictionary) -> void:
	var p: P=m.politics
	var group:=T.league(m,row.taker if row.kind=="join_league" else row.giver)
	if not group or T.pending_issue(m,row): return
	p.next_vote+=1
	var ballot:={"id":p.next_vote,"league":group.id,"row":row.duplicate(true),"yes":[],"no":[],"deadline":m.season+1,"members":group.members.duplicate()}
	for n: int in group.members:
		if (n==row.giver and row.kind!="join_league") or n==row.taker and row.kind=="join_league":
			ballot.yes.append(n)
		elif n!=p.office:
			if n==row.site and row.kind=="expel": ballot.no.append(n)
			elif p.attitude(n,row.giver)>=0: ballot.yes.append(n)
			else: ballot.no.append(n)
	p.votes.append(ballot)
	p.record(m,"На голосовании · "+T.label(row.kind)+". Срок — "+m.calendar(ballot.deadline).to_lower()+".")

static func decide(m: RefCounted,v: Dictionary) -> void:
	var p: P=m.politics
	if v not in p.votes: return
	p.votes.erase(v)
	var row: Dictionary=v.row
	var group:=T.league(m,row.taker if row.kind=="join_league" else row.giver)
	var passed: bool=v.yes.size()*2>v.members.size()
	if not group or group.id!=v.league or group.members!=v.members:
		p.record(m,"Голосование отменено · изменился состав объединения. "+T.label(row.kind)+".")
		return
	if not passed:
		p.record(m,"Решение отклонено · "+T.label(row.kind)+". Голосов за — %d из %d."%[v.yes.size(),v.members.size()])
		return
	# A majority authorizes this exact proposal. The interval before the
	# deadline may have changed ownership or introduced a conflicting pact.
	var reason:=T.availability(m,row.kind,row.giver,row.taker)
	if row.kind=="vote_war" and not T.joint_target(m,group,row.site):
		reason="У участника есть договор с целью похода или изменилось подданство"
	if reason:
		p.record(m,"Голосование отменено · "+T.label(row.kind)+". "+reason+".")
		return
	match row.kind:
		"invite","join_league":
			var id: int=row.taker if row.kind=="invite" else row.giver
			if T.league(m,id):
				p.record(m,"Вступление отменено. У кандидата другой союз.")
				return
			group.members.append(id)
		"expel": group.members.erase(row.site)
		"dissolve": group.members.clear()
		"upgrade": group.military=true
		"all_peace","vote_war":
			var target: int=row.taker if row.kind=="all_peace" else row.site
			for member: int in group.members:
				if T.enemy(m,member,target)!=(row.kind=="vote_war"):
					change_war(m,member,target,row.kind=="vote_war")
	league_change(m,group)
	p.record(m,"Принято · "+T.label(row.kind)+". Голосов за — %d из %d."%[v.yes.size(),v.members.size()])

static func ballot(m: RefCounted,id: int,approve: bool) -> bool:
	var p: P=m.politics
	for v: Dictionary in p.votes:
		if v.id!=id or p.office not in v.members or v.yes.has(p.office) or v.no.has(p.office): continue
		if approve: v.yes.append(p.office)
		else: v.no.append(p.office)
		if v.yes.size()+v.no.size()==v.members.size(): decide(m,v)
		return true
	return false

static func apply(m: RefCounted,term: Dictionary,deal: int) -> void:
	var p: P=m.politics
	var row:=term.duplicate(true)
	var k: String=row.kind
	var a: int=row.giver
	var b: int=row.taker
	var n: int=row.amount
	var other:=other_side(m,a,b)
	var pair_rows:=T.contracts(m,a,b)
	var previous: int=m.season
	if k in ["land","annex","unify","oath"]:
		for old: Dictionary in T.superseded(m,row): finish(m,old,"Смена власти")
	for past: Dictionary in pair_rows:
		if k=="pasture" and (past.unit!=row.unit or past.site!=row.site): continue
		if past.kind==k and (T.shared(k) or past.giver==a) and k in ["pass","migration","mutual","dues","tariff","pasture","respite"]:
			previous=maxi(previous,past.until)
			past.end=m.season
			past.why="Продление"
	p.serial+=1
	row.id=p.serial
	row.deal=deal
	row.since=m.season
	row.until=maxi(previous,m.season+row.get("delay",0))+row.term if row.term else -1
	if k in T.JOINT:
		vote(m,term)
		return
	if k in T.PERMANENT or row.term: p.ledger.append(row)
	match k:
		"envoy":
			if b==10: m.realm.clan.act(m,"meet")
			else: m.realm.lands.act(m,b,"envoy")
		"war": change_war(m,a,b,true)
		"peace","truce":
			change_war(m,a,b,false)
		"trade":
			if p.office in [a,b]:
				row.market=T.owned_market(m,b if a==p.office else a)
				trade(m,a,b,true,row.market)
			p.change(m,b,a,5,"Открытие рынка")
		"pass","mutual":
			if other==6 and (a==6 or k=="mutual"): m.accords.pass_until=row.until
		"gold","dues","reparations":
			if previous==m.season: cash(m,a,b,n)
		"grain","gear":
			p.goods[a][k]-=n
			p.goods[b][k]+=n
		"cattle","horses","famine","restitution":
			herd(m,a,b,n*100)
			if k in ["famine","restitution"]:
				credit(m,b,a,12,T.label(k),"relief")
		"prisoner":
			if a==p.office: m.realm.prisoners-=n
			else: p.goods[a].prisoner-=n
			var home:=T.source(m,b)
			if home>=0: m.realm.population[home]+=n
		"defence":
			if other==6: m.accords.alliance_until=row.until
		"call":
			if not T.enemy(m,a,row.site): change_war(m,a,row.site,true,false)
			p.record(m,"%s вступает в войну на стороне %s против %s. Защита %s."%[P.title(a),P.title(b),P.title(row.site),T.through(row.until-1)])
		"military","coalition":
			row.league=row.id
			p.coalitions.append({"id":row.id,"members":[a,b],"military":k=="military","against":row.site})
		"leave":
			var group:=T.league(m,a)
			group.members.erase(a)
			league_change(m,group)
			p.change(m,b,a,-12,"Выход из объединения")
		"revoke","stop","end":
			for old: Dictionary in pair_rows:
				if (k=="revoke" and old.kind in ["pass","migration","mutual"]) or (k=="stop" and old.kind=="trade") or (k=="end" and old.id==row.site):
					finish(m,old,"Расторжение")
			if k=="revoke" and other==6: m.accords.pass_until=-1
			if k=="stop": trade(m,a,b,false)
			p.change(m,b,a,-12,"Разрыв соглашения")
		"pasture":
			if b==p.office:
				var landlord: int=H.Grazing.owners[row.site]
				if row.site==2 and row.unit==-10: m.realm.clan.winter_until=row.until
				elif row.site==2: m.realm.grazing_until=row.until
				elif landlord in F.SEATS and not m.realm.controls(landlord):
					var seat: Dictionary=m.realm.lands.seats[landlord]
					seat.known=true
					seat.pressure=0
					seat.lease=row.until
		"border":
			T.Arbitration.settle(m,row)
		"guarantee":
			if a==p.office and b==10: m.realm.clan.protection=row.until
			elif a==p.office and b in P.World.KIN:
				var seat: Dictionary=m.realm.lands.seats[b]
				seat.patron=9
				seat.protect_due=F.Patrols.deadline(m,b)
				seat.pressure=0
			p.change(m,b,a,12,"Защита семей")
		"respite":
			if b in P.World.KIN: m.realm.lands.seats[b].escort=row.until
			elif b==10: m.realm.clan.loyalty=mini(m.realm.clan.loyalty+8,100)
			p.change(m,b,a,8,"Отсрочка подати")
		"oath","annex":
			join_realm(m,a,b)
		"unify":
			unite(m,a,b)
		"land":
			transfer(m,row.site,b)
		"vassal":
			if T.enemy(m,a,b): change_war(m,a,b,false)
			if a==6 and b==p.office: m.accords.status=m.Treaties.VASSAL
		"autonomy":
			p.change(m,b,a,12,"Гарантия самостоятельности")
		"liberty":
			for old: Dictionary in pair_rows:
				if old.kind in ["vassal","autonomy"]: finish(m,old,"Независимость")
			if other==6: m.accords.status=m.Treaties.WHITE
		"patron":
			p.mandate.patron=b
			p.mandate.choice=a
		"support_exit":
			for old: Dictionary in T.contracts(m,b,-1,["vassal"]):
				p.change(m,old.taker,a,-15,"Поддержка независимости")
			p.change(m,b,a,15,"Поддержка независимости")
		"marriage":
			p.change(m,b,a,20,"Родство")
			p.change(m,a,b,20,"Родство")
			if p.state in [a,b]:
				var heir:=T.heir(m,row)
				row.heir=heir
				row.branch=m.court.princes[heir].branch
		"claim","renounce":
			if k=="renounce":
				for old: Dictionary in pair_rows:
					if old.kind=="claim" and old.giver==a and old.site==row.site: finish(m,old,"Отзыв поддержки")
			p.change(m,b,a,6,"Решение совета")
		"abdicate":
			if a==p.state: m.court.pending=true
			else: p.rulers[a]=P.NATIONS[a].court[1+(m.season%3)]
		"petition","mediate":
			var proposer: int=b if k=="petition" else a
			if p.attitude(row.site,proposer)>=-45:
				change_war(m,proposer,row.site,false)
				p.record(m,P.title(row.site)+" принимает предложение мира.")
			else: p.record(m,P.title(row.site)+" отвергает посредничество.")
		"sever","embargo":
			for old: Dictionary in T.contracts(m,a,row.site,["trade"] if k=="embargo" else T.BONDS):
				finish(m,old,"По требованию соседа")
			if k=="sever":
				var group:=T.league(m,a)
				if group and row.site in group.members:
					group.members.erase(a)
					league_change(m,group)
			p.change(m,row.site,a,-18,"Срыв договора")
		"join_war","proxy","mercenary":
			if not T.enemy(m,a,row.site): change_war(m,a,row.site,true,k=="proxy")
		"withdraw":
			if b==p.office:
				m.Occupation.truce(m,a)
				if a==6: m.realm.under_attack=false
			elif b==6: m.realm.occupied=false
			elif b==10: m.realm.clan.defeated=false
			elif b in F.SEATS: m.realm.lands.seats[b].occupied=false
		"objective":
			for old: Dictionary in T.contracts(m,a,b,T.Service.TERMS):
				if old.id!=row.contract: continue
				old.objective=row.site
				old.target=goal(m,old)
				var party: Dictionary=m.forces.get(old.get("serving",-1),{})
				if party and old.giver==p.office: T.Service.order(m,old,party)
		"powers":
			p.mandate.autonomy=true
			p.change(m,a,b,12,"Новые полномочия")
	if k in T.SOLDIERS: dispatch(m,row)

static func credit(m: RefCounted,beneficiary: int,other: int,amount: int,why: String,subject: String) -> void:
	var p: P=m.politics
	var key:=P.key(beneficiary,other)+"/"+subject
	if p.changes.get(key,-1)==m.season: return
	p.changes[key]=m.season
	p.change(m,beneficiary,other,amount,why)

# Pick a stable subject rather than the first line edited. Adding a payment
# or moving a clause cannot produce a second reward for the same subject.
static func subject_of(rows: Array) -> String:
	var kinds: Array=[]
	for row: Dictionary in rows:
		if row.kind not in T.GOODS: kinds.append(row.kind)
	for kind: String in T.KINDS:
		if kind in kinds: return kind
	return "exchange"

static func sign(m: RefCounted,d: Dictionary) -> void:
	var p: P=m.politics
	var deal:=p.serial+1
	var gift: bool=d.rows.size()==1 and d.rows[0].kind in T.GOODS
	var rent:=0
	for term: Dictionary in d.rows:
		if term.kind=="gold" and term.get("on_arrival",false): rent=term.amount
	# Always settle portable goods before a change of jurisdiction, regardless
	# of the order in which the two columns were edited.
	for phase in 3:
		for row: Dictionary in d.rows:
			var k: String=row.kind
			var step:=0 if k in T.GOODS else (2 if k in ["land","unify","annex","oath","patron"] else 1)
			if phase!=step or (rent and k=="gold"): continue
			if rent and k=="pasture":
				var lease:=row.duplicate(true)
				lease.payment=rent
				apply(m,lease,deal)
			else: apply(m,row,deal)
	if gift:
		var row: Dictionary=d.rows[0]
		var bonus:=clampi(ceili(row.amount*float(T.KINDS[row.kind][4])*1.55),1,25)
		var mark:=P.key(row.giver,row.taker)+"/gift"
		if p.changes.get(mark,-1)!=m.season:
			p.change(m,row.taker,row.giver,bonus,"Дар · "+T.label(row.kind))
			p.changes[mark]=m.season
			if row.taker==6: m.accords.last_gift=m.season
			elif row.taker==10: m.realm.clan.gift_turn=m.season
			elif row.taker in F.SEATS: m.realm.lands.seats[row.taker].gift=m.season
	elif not T.solo(d.rows[0].kind) and d.rows[0].kind not in T.JOINT:
		var subject:=subject_of(d.rows)
		var why:="Обмен припасами" if subject=="exchange" else "За соглашение «%s»"%T.label(subject)
		credit(m,d.b,d.a,2,why,"signed/"+subject)
	if T.concession(d)>0: p.changes[P.key(d.a,d.b)+"/concession"]=m.season
	p.reconcile(m,"Договор и присяга")
	m.rivals.reconsider(m)
	m.sync_access()
	m.measure()

static func settle_service(m: RefCounted,row: Dictionary) -> bool:
	if not row.has("serving"): return true
	var party: Dictionary=m.forces.get(row.serving,{})
	if not party: return false
	if row.kind in T.Service.TERMS:
		T.Service.advance(m,row)
		if row.get("victory",false): return true
	if row.giver==m.politics.office:
		var arrived: bool=party.p.distance_to(row.target)<10.
		if not arrived and not party.plan: return false
		if row.until<=m.season and not arrived: return false
	return true

# Amounts are signed from the giver's perspective. An escort is paid by
# its employer. The last season of a renewed instalment is never paid twice.
static func scheduled(m: RefCounted,row: Dictionary,turn_id: int,q: Dictionary) -> int:
	match row.kind:
		"dues":
			if turn_id<row.until: return row.amount
		"tariff":
			if turn_id<=row.until and T.trading(m,row.giver,row.taker): return mini(3,row.amount)
		"vassal":
			if not (row.giver==6 and row.taker==m.politics.office): return row.amount
		"mercenary","campaign","convoy": return T.Service.fee(m,row,turn_id,q)
	return 0

static func local_due(m: RefCounted,season_id: int) -> int:
	var p: P=m.politics
	if not p.local or p.mandate.autonomy or p.mandate.get("seized",false): return 0
	for row: Dictionary in p.ledger:
		if row.kind=="respite" and T.pair(row,p.office,p.state) and not row.has("end") and row.until>=season_id: return 0
	return 1 if P.tribe(p.office) else 2

static func post(q: Dictionary,delta: int) -> void:
	if not delta: return
	q.contracts=q.get("contracts",0)+delta
	q.gold+=delta
	q.gold_delta+=delta

static func forecast(m: RefCounted,q: Dictionary) -> void:
	var p: P=m.politics
	if not p.active: return
	var balances:={p.office:q.gold}
	balances[p.office]-=mini(q.gold,local_due(m,m.season+1))
	for row: Dictionary in p.ledger:
		if row.has("end"): continue
		var fee:=scheduled(m,row,m.season+1,q)
		if fee==0: continue
		var payer: int=row.giver if fee>0 else row.taker
		var payee: int=row.taker if fee>0 else row.giver
		for actor: int in [payer,payee]:
			if not balances.has(actor): balances[actor]=p.gold(m,actor)
		if balances[payer]>=absi(fee):
			balances[payer]-=absi(fee)
			balances[payee]+=absi(fee)
	post(q,balances[p.office]-q.gold)

static func honour(m: RefCounted,row: Dictionary) -> bool:
	var k: String=row.kind
	var a: int=row.giver
	var b: int=row.taker
	if k in T.SOLDIERS and not settle_service(m,row): return false
	if k=="calves" and m.season==row.until: return herd(m,a,b,100*row.amount)
	var fee:=scheduled(m,row,m.season,m.previous_budget)
	if fee!=0:
		if fee>0: return cash(m,a,b,fee)
		if cash(m,b,a,-fee): return true
		row.defaulted=b
		return false
	if k=="trade" and m.politics.office not in [a,b]:
		var p: P=m.politics
		p.pay(m,a,2)
		p.pay(m,b,2)
		p.change(m,a,b,1,"Караван")
		p.change(m,b,a,1,"Караван")
	return true

static func refusal_cost(m: RefCounted,request: Dictionary) -> int:
	var p: P=m.politics
	var row: Dictionary=request.rows[0]
	if row.kind=="levy" and p.local and request.b==p.state: return 5
	if row.kind=="call" and T.support(m,row.taker,row.giver,row.site)==2: return T.REFUSAL
	return 0

static func refuse_aid(m: RefCounted,request: Dictionary,timeout:=false) -> void:
	var p: P=m.politics
	var cost:=refusal_cost(m,request)
	var row: Dictionary=request.rows[0]
	if cost<=0: return
	var reason: String="Срок ответа пропущен" if timeout else ("Отказ в подкреплении" if row.kind=="levy" else "Отказ в защите")
	p.change(m,row.taker,row.giver,-cost,reason)
	p.record(m,"%s · %s. Доверие к %s −%d."%[reason,P.title(row.taker),P.title(row.giver),cost])

static func turn(m: RefCounted) -> void:
	var p: P=m.politics
	if not p.active: return
	for request: Dictionary in p.inbox:
		if request.expires<m.season: refuse_aid(m,request,true)
	var opening:=p.cash_delta
	var taxes:=mini(m.realm.gold,local_due(m,m.season))
	if taxes: cash(m,p.office,p.state,taxes)
	for row: Dictionary in p.ledger.duplicate():
		if row.has("end"): continue
		if not honour(m,row):
			var debtor: int=row.get("defaulted",row.giver)
			p.change(m,row.taker if debtor==row.giver else row.giver,debtor,-18,"Нарушение · "+T.label(row.kind))
			finish(m,row,"Обещание нарушено · "+P.title(debtor))
		elif row.until>=0 and row.until<=m.season:
			p.change(m,row.taker,row.giver,5,"Исполнено · "+T.label(row.kind))
			finish(m,row,"Срок истёк")
		elif row.kind=="pasture" and row.taker==p.office:
			var home:=T.source(m,row.taker)
			if home>=0 and m.realm.livestock[home]>row.amount and H.Grazing.meadow(p.point(m,row.taker))==row.site:
				p.change(m,row.giver,row.taker,-5,"Превышен предел стада")
	if m.previous_budget: post(m.previous_budget,p.cash_delta-opening)
	if p.cash_delta!=opening: m.note("Договоры и подати · казна %+d."%(p.cash_delta-opening))
	for ballot_row: Dictionary in p.votes.duplicate():
		if ballot_row.deadline<=m.season: decide(m,ballot_row)
	for row: Dictionary in p.ledger.duplicate():
		if row.has("end") and m.season-row.end>4: p.ledger.erase(row)
	p.inbox=p.inbox.filter(func(request: Dictionary)->bool: return request.expires>=m.season)
	p.offers.clear()
	for s: int in P.SEATS:
		if p.owner(s)==p.state: continue
		var id:=p.owner(s)
		if p.fighting(m,s) and not p.war(p.state,id):
			p.attackers[P.key(p.state,id)]=true
			p.set_war(p.state,id,true)
	for id: int in P.ACTORS:
		if id==p.state or not p.war(p.state,id): continue
		var front:=reaches(m,id)
		if front and not front.any(func(seat: int)->bool: return p.fighting(m,seat)):
			p.set_war(p.state,id,false)
	m.sync_access()

static func valid(d: Dictionary,turn_number: int) -> bool:
	var p: Dictionary=d.politics
	if not p.active: return true
	var seen: Dictionary={}
	for row: Variant in p.ledger:
		if not T.legal_row(row): return false
		for k: String in ["since","until","id","deal"]:
			if not row.get(k) is int: return false
		if row.since<0 or row.since>turn_number or row.id in seen or row.id<1 or row.id>p.serial: return false
		seen[row.id]=row
		if row.deal<1 or row.deal>row.id: return false
		if row.has("drive") and (row.since%4!=0 or row.until!=row.since+4): return false
		if row.term==0:
			if row.until!=-1 or row.kind not in T.PERMANENT: return false
		elif row.until<row.since+row.term or row.until>row.since+14 or (not row.has("end") and row.until<=turn_number): return false
		if row.has("end") and (not row.end is int or row.end<row.since or row.end>turn_number): return false
		if row.has("why") and not row.why is String: return false
		if row.has("paid") and (row.paid<row.since or row.paid>turn_number or row.paid>=row.until): return false
		if row.has("defaulted") and row.defaulted not in [row.giver,row.taker]: return false
		if row.kind in T.SOLDIERS:
			if not row.get("serving") is int or row.serving<1 or row.serving>d.core.serial: return false
			if not row.get("target") is Vector2 or not row.target.is_finite(): return false
			if not row.has("end") and d.core.forces.has(row.serving):
				var party: Dictionary=d.core.forces[row.serving]
				if party.get("loan" if row.unit<0 else "duty")!=row.id: return false
		elif row.has("serving") or row.has("target"): return false
		if row.has("market") and (row.kind!="trade" or row.market not in P.SEATS): return false
		if row.kind=="border" and not row.has("second"): return false
		if row.has("league") and (row.kind not in ["military","coalition"] or row.league!=row.id): return false
		if row.kind in ["claim","renounce"] and (row.site<0 or row.site>=d.court.princes.size()): return false
		if row.has("heir") and (row.kind!="marriage" or row.heir>=d.court.princes.size() or row.branch!=d.court.princes[row.heir].branch): return false
	for u: Dictionary in d.core.forces.values():
		if u.has("loan") and u.has("duty"): return false
		for k: String in ["loan","duty"]:
			if not u.has(k): continue
			if not u[k] is int or not seen.has(u[k]): return false
			var contract: Dictionary=seen[u[k]]
			if contract.has("end") or contract.get("serving")!=u.id or (contract.unit<0)!=(k=="loan"): return false
	var members: Array=[]
	var groups: Array=[]
	for group: Variant in p.coalitions:
		if not group is Dictionary or not group.get("members") is Array or not group.get("id") is int: return false
		if not group.get("military") is bool or not group.get("against") is int or group.members.size()<2: return false
		if group.id<1 or group.id>p.serial or group.id in groups: return false
		if group.against!=-1 and group.against not in P.ACTORS: return false
		groups.append(group.id)
		for a: Variant in group.members:
			if a not in P.ACTORS or a in members or p.owners.get(a,a)!=a: return false
			members.append(a)
	var votes: Array=[]
	for v: Variant in p.votes:
		if not v is Dictionary or not T.proposal_row(v.get("row")) or v.row.kind not in T.JOINT: return false
		for field: String in ["id","league","deadline"]:
			if not v.get(field) is int: return false
		if v.id in votes or v.id<1 or v.id>p.next_vote or v.league<1 or v.league>p.serial or v.deadline!=turn_number+1: return false
		votes.append(v.id)
		for field: String in ["yes","no","members"]:
			if not v.get(field) is Array: return false
			var distinct: Array=[]
			for who: Variant in v[field]:
				if who not in P.ACTORS or who in distinct: return false
				distinct.append(who)
		if v.members.size()<2 or (v.row.taker if v.row.kind=="join_league" else v.row.giver) not in v.members: return false
		if not p.coalitions.any(func(g: Dictionary)->bool: return g.id==v.league and g.members==v.members): return false
		for who: int in v.yes+v.no:
			if who not in v.members or (who in v.yes and who in v.no): return false
	var senders: Array=[]
	for request: Variant in p.inbox:
		if not request is Dictionary or not request.get("rows") is Array or request.rows.is_empty(): return false
		if request.get("a")!=p.office or request.get("b") not in P.ACTORS or request.get("by")!=request.b: return false
		if request.b==p.office or request.b in senders or request.rows.size()>T.MAX_LINES: return false
		senders.append(request.b)
		if not request.get("revision") is int or request.revision<0 or request.revision>p.serial: return false
		if not request.get("expires") is int or request.expires!=turn_number or not request.get("threat") is bool: return false
		if not request.get("seal") is String or not request.seal.is_valid_int(): return false
		for term: Variant in request.rows:
			if not T.proposal_row(term) or not T.pair(term,request.a,request.b): return false
			if term.kind in ["claim","renounce"] and term.site>=d.court.princes.size(): return false
	return true
