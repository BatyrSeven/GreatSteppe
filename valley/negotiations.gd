extends RefCounted
## Negotiation desk. No proposal changes the world before submit(). The
## same preflight runs on review, AI counteroffers and actual signature.
const T=preload("res://valley/treaty_terms.gd")
const C=preload("res://valley/covenants.gd")
const P=T.P
const MAX_LINES:=T.MAX_LINES
const CASH:=["gold","dues","reparations"]
const DURATIONS:=[1,2,3,4]
const EXCLUSIVE:=[["peace","truce","all_peace"],["defence","military","coalition"],["annex","unify","vassal","oath","patron"],["mutual","pass"]]

static func draft(m: RefCounted,other: int,kind: String="",offer:=true) -> Dictionary:
	var a: int=m.politics.office
	var b:=other
	var result:={"a":a,"b":b,"rows":[],"threat":false,"by":a,"expires":m.season,"seal":"","revision":m.politics.serial}
	if kind: result.rows.append(T.make(m,kind,a if offer else b,b if offer else a))
	return result

static func grazing(m: RefCounted,site: int,boztau:=false) -> Dictionary:
	var landlord: int=P.Homes.Grazing.owners[site]
	var d:=draft(m,landlord,"pasture",false)
	var row: Dictionary=d.rows[0]
	row.site=site
	if boztau:
		row.unit=-10
		row.delay=maxi(0,m.migration.negotiated_arrival(m))
	var home:=10 if boztau else T.source(m,d.a)
	if home>=0: row.amount=maxi(row.amount,m.realm.livestock[home])
	if site==2 and not m.realm.owned and not m.accords.status==m.Treaties.VASSAL:
		var sufficient: int=maxi(m.accords.remaining(m.season),m.accords.alliance_until-m.season)
		for old: Dictionary in T.contracts(m,d.a,landlord,["migration"]):
			if old.giver==landlord: sufficient=maxi(sufficient,old.until-m.season)
		if sufficient<T.ends(m,row)-m.season:
			var route:=T.make(m,"migration",landlord,d.a)
			route.term=T.ends(m,row)-m.season
			d.rows.append(route)
	var fee:=T.make(m,"gold",d.a,landlord)
	fee.on_arrival=boztau and m.realm.clan.zone!=site
	d.rows.append(fee)
	return d

static func consume(sum: Dictionary,name: String,n: int,available: int) -> bool:
	sum[name]=sum.get(name,0)+n
	return sum[name]<=available

static func check(m: RefCounted,d: Dictionary) -> String:
	var p: P=m.politics
	if not p.active or d.get("a")!=p.office or d.get("b") not in P.ACTORS or d.a==d.b: return "Изменились участники переговоров"
	if not d.get("rows") is Array or d.get("by") not in [d.a,d.b] or not d.get("threat") is bool or not d.get("seal") is String or not d.get("expires") is int: return "Не удалось прочитать предложение"
	if m.ending or m.encounter or m.meetings or m.realm.defeated: return "Сначала завершите текущее действие"
	if p.local and p.mandate.choice>=0: return "Сначала решите вопрос о власти в своём владении"
	if d.rows.is_empty(): return "Добавьте условия"
	if d.rows.size()>MAX_LINES: return "Не более 12 условий в одном предложении"
	if d.expires<m.season: return "Срок ответа истёк"
	var sums: Dictionary={}
	var kinds: Array=[]
	var safe_until:=maxi(m.accords.pass_until,m.accords.alliance_until)
	for permit: Dictionary in T.contracts(m,p.office,6,["migration"]):
		if permit.giver==6: safe_until=maxi(safe_until,permit.until)
	var pasture_due:=-1
	var allocated: Array=[]
	var lands: Array=[]
	var rent: Dictionary={}
	var arrival: Dictionary={}
	var vote:=false
	for item: Variant in d.rows:
		if not T.proposal_row(item) or not T.pair(item,d.a,d.b): return "Условие изменилось. Соберите предложение заново"
		var row: Dictionary=item
		var k: String=row.kind
		var a: int=row.giver
		var b: int=row.taker
		if T.solo(k) and (d.rows.size()!=1 or a!=d.a or d.threat): return "Одностороннее решение подтверждается отдельно"
		if k in T.JOINT:
			if vote or d.threat: return "Для голосования требуется отдельный вопрос"
			if T.pending_issue(m,row): return "Союз уже голосует по этому вопросу"
			vote=true
		if k in kinds and k not in ["land","prisoner"]: return "Одинаковые условия объедините в одну строку"
		for family: Array in EXCLUSIVE:
			if k in family and family.any(func(key: String)->bool: return key in kinds): return "Эти условия исключают друг друга"
		var why:=T.availability(m,k,a,b,row.unit if k=="pasture" else 0)
		if why: return T.label(k)+" · "+why
		if k=="call" and row.term!=T.call_term(m,b,a): return "Срок помощи определяет действующий договор"
		if row.site!=-1 and row.site not in T.next_id(m,a,b,k): return "Предмет договора больше недоступен"
		if k=="border" and row.first not in T.Arbitration.parties(m,a,b): return "Сменились участники спора"
		if k=="objective":
			var assignments:=T.contracts(m,a,b,T.Service.TERMS)
			if not assignments.any(func(r: Dictionary)->bool: return r.id==row.contract): return "Указанная служба завершена"
		if k in T.SOLDIERS:
			if row.unit not in T.army(m,a): return "Нужен доступный отряд"
			if row.get("squad",0) not in T.detachments(m,row.unit): return "Состав войска изменился. Выберите отряд заново"
			if row.unit in allocated: return "Этот отряд уже обещан"
			allocated.append(row.unit)
		if k=="land":
			if row.site in lands or row.site==p.office: return "Владение уже обещано"
			lands.append(row.site)
			if m.realm.controls(row.site) and m.realm.support(row.site)<0: return "Это последнее владение"
		if k in CASH and T.paid_now(m,row):
			if not consume(sums,"gold"+str(a),row.amount,p.gold(m,a)): return "В казне не хватает золота · "+P.title(a)
		if k=="gold" and row.get("on_arrival",false): arrival=row
		if k in T.LIVESTOCK:
			var source:=T.source(m,a)
			if not consume(sums,"herd"+str(source),row.amount*100,m.realm.livestock[source]): return "В стаде не хватает скота"
		if k in ["grain","gear","prisoner"]:
			var available: int=m.realm.prisoners if k=="prisoner" and a==p.office else p.goods[a][k]
			if not consume(sums,k+str(a),row.amount,available): return "Нет обещанного запаса"
		if k=="pasture":
			rent=row
			if b==p.office and C.unpaid(m,rent.site,rent.unit): return "Сначала оплатите предыдущее размещение"
			if row.unit==-10 and row.has("delay") and m.migration.negotiated_arrival(m)!=row.delay:
				return "Изменился путь Бозтау. Пересмотрите срок зимовки"
			var site:=10 if row.unit==-10 else T.source(m,b)
			if site<0 or m.realm.livestock[site]>row.amount: return "Лимит договора меньше стада"
			if row.site==2 and b==p.office and not m.realm.owned: pasture_due=T.ends(m,row)
		if (k in ["pass","migration"] and a==6) or (k in ["mutual","defence"] and 6 in [a,b]):
			safe_until=maxi(safe_until,T.ends(m,row))
		kinds.append(k)
	if pasture_due>safe_until and m.accords.status!=m.Treaties.VASSAL:
		return "Добавьте проход для семей на весь срок зимовки"
	if arrival:
		if not rent or arrival.giver!=p.office or rent.taker!=p.office: return "Для оплаты при размещении нужен выпас нашего стада"
		if p.local and not P.tribe(p.office): return "Перекочёвку согласует глава рода"
		if C.placed(m,rent): return "Стадо уже на месте. Выберите оплату сейчас"
	if d.threat and T.availability(m,"war",d.a,d.b): return "Сейчас нельзя предъявить ультиматум"
	if "autonomy" in kinds and "vassal" not in kinds and not T.has(m,d.a,d.b,["vassal"]): return "Гарантия дополняет вассалитет"
	if "autonomy" in kinds and "vassal" in kinds:
		var guarantor:=-1
		var subject:=-1
		for part: Dictionary in d.rows:
			if part.kind=="autonomy": guarantor=part.giver
			if part.kind=="vassal": subject=part.giver
		if subject==guarantor: return "Гарантию даёт покровитель вассалу"
	if "liberty" in kinds and ("autonomy" in kinds or "vassal" in kinds or "annex" in kinds): return "Независимость исключает подчинение"
	if "mercenary" in kinds:
		var employer: int=-1
		var payer: int=-1
		for entry: Dictionary in d.rows:
			if entry.kind=="mercenary": employer=entry.taker
			if entry.kind=="gold": payer=entry.giver
		if payer!=employer: return "Аванс золотом выплачивает наниматель"
	if "reparations" in kinds and not kinds.any(func(k: String)->bool: return k in T.PEACE): return "Уточните условия мира"
	if "land" in kinds and ("unify" in kinds or "annex" in kinds): return "Сначала согласуйте передачу земель"
	if lands:
		var remains:=false
		for site: int in m.realm.centres():
			if m.realm.controls(site) and site not in lands: remains=true
		if not remains: return "У державы должно остаться хотя бы одно владение"
		if "trade" in kinds and T.owned_market(m,d.b) in lands: return "Рынок меняет владельца. Откройте торговлю после передачи"
		for subject: Dictionary in d.rows:
			if subject.kind in T.SOLDIERS and -subject.unit in lands: return "Гарнизон переходит вместе с округом"
		for deal: Dictionary in p.ledger:
			if T.current(m,deal) and deal.kind in T.SOLDIERS and -deal.unit in lands: return "Дождитесь возвращения ополчения в округ"
	if "unify" in kinds:
		for k: String in kinds:
			if k!="unify" and k not in T.GOODS: return "Объединение прекращает отдельные договоры двух дворов"
		if "dues" in kinds or "calves" in kinds: return "После объединения нет отдельной дани между дворами"
	if "annex" in kinds and "autonomy" in kinds: return "Нельзя присоединить автономное владение"
	if "annex" in kinds or "oath" in kinds:
		for k: String in kinds:
			if k not in T.GOODS+["annex","oath","peace","withdraw","abdicate"] or k in ["dues","calves"]:
				return "Оставьте разовые условия. После присоединения отдельный договор утратит силу"
	if vote and d.rows.size()>1: return "Вопрос на голосование выносится отдельно"
	return ""

# A promise concerns these parties, their authority and the named assets.
# Concluding a separate deal does not withdraw other letters for the season.
static func pledge(m: RefCounted,d: Dictionary) -> String:
	var p: P=m.politics
	var parts:=PackedStringArray()
	for r: Dictionary in d.rows:
		var part: String="%s/%d/%d/%d/%d/%d/%d/%d"%[r.kind,r.giver,r.taker,r.term,r.amount,r.site,r.unit,r.get("squad",0)]
		if r.kind=="border": part+="/"+str([r.first,T.Arbitration.judge(m,T.Arbitration.parties(m,r.giver,r.taker))])
		if r.kind=="marriage": part+="/"+str([r.bride,r.groom,r.residence,T.heir(m,r)])
		if r.kind in ["land","annex","unify","oath"]: part+="/"+T.succession_summary(m,r)
		if r.kind=="objective": part+="/"+str(r.contract)
		if r.kind=="vassal": part+="/"+str(r.levy)
		if r.kind=="gold": part+="/"+str(r.get("on_arrival",false))
		if r.kind=="pasture": part+="/"+str(r.get("delay",0))
		if r.kind in T.Service.TERMS: part+="/"+str([r.muster,r.supplier,r.spoils,r.reward])
		if r.kind in T.SOLDIERS:
			# The codec restores StringName keys (e.g. &"clan") as String.
			# Stable field order and spelling keep the seal tied to the squad.
			part+="/"+JSON.stringify(T.contingent(m,r))
			if r.unit>0 and m.forces.has(r.unit):
				var u: Dictionary=m.forces[r.unit]
				part+="/"+str([u.p,u.horse,u.foot,u.share,u.leader])
			elif r.unit<0:
				part+="/"+str(m.station_share(-r.unit))
		parts.append(part)
	parts.sort()
	return str(hash([d.a,d.b,d.threat,parts,m.season,p.owner(d.a),p.owner(d.b),p.leader(m,d.a),
		p.leader(m,d.b),T.enemy(m,d.a,d.b)]))

# A confirmation, on the other hand, is only valid for the exact situation
# just reviewed. Check legality, summary, chances and the parties again.
static func signature(m: RefCounted,d: Dictionary,seal: String="") -> String:
	var p: P=m.politics
	var conditions: Array=[seal if seal else pledge(m,d),d.by,d.seal,p.serial,p.owners,p.coalitions,p.wars,m.court.ruler,
		p.attitude(d.b,d.a),p.attitude(d.a,d.b),m.realm.authority,m.realm.livestock,m.realm.prisoners,m.forage,
		m.accords.trade,m.accords.pass_until,m.accords.alliance_until,m.realm.owned,m.war]
	for id: int in [d.a,d.b]: conditions.append([p.leader(m,id),p.gold(m,id),p.goods[id],T.army(m,id)])
	return str(hash(conditions))

static func value(row: Dictionary) -> int:
	var k: String=row.kind
	if k in T.GOODS: return T.goods_value(row)
	if k=="tariff": return row.amount*row.term
	if k=="vassal": return 20+row.amount*4+row.levy*3
	var v: int=T.KINDS[k][4]
	if k in T.Service.TERMS:
		return v+5*(row.term-1)+(row.term if row.supplier==row.giver else -row.term)+roundi((row.spoils-50)*.1)-row.reward*(row.term if k=="convoy" else 1)
	if k in T.SOLDIERS: return v+5*(row.term-1)
	return v

static func rate(m: RefCounted,d: Dictionary) -> Dictionary:
	var p: P=m.politics
	var why:=check(m,d)
	var out:={"error":why,"chance":-1,"factors":[],"signature":"","firm":false,"single":false,"vote":false}
	if why: return out
	var seal:=pledge(m,d)
	out.signature=signature(m,d,seal)
	var first: Dictionary=d.rows[0]
	out.vote=first.kind in T.JOINT
	out.single=T.solo(first.kind)
	if out.single: return out
	var score:=50
	var standing:=p.attitude(d.b,d.a)
	var trust:=roundi(standing*.62)
	var mood: int=((p.seed+d.b*37)%9)-4
	score+=trust+mood
	out.factors.append(["Основа",50])
	out.factors.append(["Отношение к вам",trust])
	out.factors.append(["Нрав правителя",mood])
	var demands: Array[Dictionary]=[]
	for row: Dictionary in d.rows:
		var k: String=row.kind
		var ours: bool=row.giver==d.a
		var amount:=value(row)
		var effect:=amount if ours else -amount
		if T.shared(k): effect=-amount
		if not ours or k not in T.GOODS: demands.append(row)
		if p.owner(d.b)==d.b and T.occupied(m,d.b) and k in T.PEACE+["vassal","annex","abdicate","land"]: effect+=85
		if k=="pasture":
			effect-=6*row.term
			if m.forage[row.site]<mini(row.amount,6000): effect-=18
		if k in ["pact","defence","coalition","military","guarantee"] and T.known_war(m,d.b): effect+=18
		if k=="protect" and ours:
			var strength:=P.Squads.amount(T.contingent(m,row))
			effect+=mini(21,floori(strength*.21))
			if strength>=100 and row.term>=2 and d.b==6 and d.rows.any(func(t: Dictionary)->bool: return t.kind=="pasture" and t.site==2 and t.giver==6):
				effect+=33
		if k=="oath" and not ours: effect+=floori(m.realm.authority*.28)
		if k=="claim": effect=6
		if k=="marriage": effect+=8 if row.residence==d.b else -4
		if k=="trade": effect+=15
		if k in ["land","vassal","unify","annex","abdicate","oath"] and not ours and standing<30 and not T.occupied(m,d.b): effect-=55
		if k=="call": effect+=45 if T.support(m,row.taker,row.giver,row.site)==2 else 8
		if k=="grain" and ours and p.goods[d.b].grain==0: effect+=14
		score+=effect
		out.factors.append([T.label(k),effect])
	if d.threat:
		var pressure:=clampi(floori(m.total()/40.)-10,-20,35)
		score+=pressure
		out.factors.append(["Ультиматум",pressure])
	if T.has(m,d.a,d.b,["marriage"]):
		score+=10
		out.factors.append(["Родство",10])
	# Council approval covers one request, with or without the player's
	# gifts. An additional concession from the other party needs a new price.
	if demands.size()==1:
		var request: Dictionary=demands[0]
		var k: String=request.kind
		if (d.b==6 and k=="trade" and standing>=10) or (k=="pass" and d.b==6 and request.giver==6 and standing>=0) or (k=="defence" and d.b==6 and standing>=40) or (k=="oath" and d.b==10 and m.realm.clan.offers(m)) or (k=="annex" and d.b==6) or (k in T.PEACE and T.occupied(m,d.b)):
			out.factors.append(["Условия совета выполнены",100-score])
			score=100
	out.firm=d.by==d.b and d.seal==seal
	if out.firm or demands.is_empty():
		out.factors.append(["Ответ собеседника" if out.firm else "Безвозмездный дар",100-score])
		score=100
	out.chance=clampi(score,0,100)
	# A fixed seasonal roll must not let many tiny requests drain the court.
	# Leave the draft editable so an equal exchange can be built in either order.
	if not out.firm and p.changes.get(P.key(d.a,d.b)+"/concession",-1)==m.season:
		var gap:=T.concession(d)
		if gap>0:
			out.shortfall=gap
			out.price=maxi(gap,100-score)
			out.factors.append(["Уступка уже получена в этом сезоне",-maxi(0,score)])
			out.chance=0
	return out

static func counter(m: RefCounted,d: Dictionary) -> Dictionary:
	var q:=rate(m,d)
	if q.error or q.single or q.vote or d.threat or q.firm or q.chance==100: return {}
	var offer:=d.duplicate(true)
	var coins: Dictionary={}
	for row: Dictionary in offer.rows:
		if row.kind=="gold": coins=row
		if row.kind=="protect" and row.giver==d.a and row.term<2: row.term=2
	var difference: int=q.price if q.has("price") else 100-int(rate(m,offer).chance)
	if difference>0:
		if coins and coins.giver!=d.a:
			if coins.amount<=difference: return {}
			coins.amount-=difference
		elif coins: coins.amount+=difference
		else:
			coins=T.make(m,"gold",d.a,d.b)
			coins.amount=difference
			offer.rows.append(coins)
	if check(m,offer) or rate(m,offer).chance<100: return {}
	offer.by=d.b
	offer.seal=pledge(m,offer)
	return offer

static func awaiting_aid(m: RefCounted,letter: Dictionary,d: Dictionary) -> bool:
	if letter.b!=d.b: return false
	var request: Dictionary=letter.rows[0]
	if request.kind=="call":
		if not T.support(m,request.taker,request.giver,request.site): return false
	elif request.kind=="levy":
		if not m.politics.local or m.politics.state!=letter.b: return false
	else: return false
	for term: Dictionary in d.rows:
		if term.kind==request.kind and term.giver==request.giver and term.site==request.site: return false
	return true

static func intervention(m: RefCounted,row: Dictionary) -> String:
	if row.kind not in ["mercenary","proxy","join_war","call"] or T.enemy(m,row.giver,row.site): return ""
	return "%s вступает в войну. Противник · %s."%[P.title(row.giver),P.title(row.site)]

static func summary(m: RefCounted,d: Dictionary) -> String:
	var p: P=m.politics
	var lines:=PackedStringArray()
	var balance:={d.a:0,d.b:0}
	if d.threat: lines.append("Ультиматум · отношение −10 даже при согласии. Отказ немедленно начинает войну.")
	for row: Dictionary in d.rows:
		var k: String=row.kind
		var side:=P.title(row.giver)+" → "+P.title(row.taker)
		if T.shared(k): side="Обе стороны"
		var previous: Array=[]
		for old: Dictionary in T.contracts(m,row.giver,row.taker):
			if k=="end" and old.id==row.site: previous.append(old)
			elif k=="revoke" and old.kind in ["pass","mutual","migration"]: previous.append(old)
			elif k=="stop" and old.kind in ["trade","tariff"]: previous.append(old)
			elif k=="liberty" and old.kind in ["vassal","autonomy"]: previous.append(old)
			elif k==old.kind and k in ["pass","migration","mutual","dues","tariff","pasture","respite"]:
				if k=="pasture" and (old.unit!=row.unit or old.site!=row.site): continue
				if T.shared(k) or old.giver==row.giver: previous.append(old)
		for old: Dictionary in previous:
			lines.append(("Сейчас · " if k==old.kind else "Прекращается · ")+T.describe(m,old))
		lines.append(("Новые условия · " if previous and k==previous.front().kind else "")+side+" · "+T.describe(m,row))
		var war:=intervention(m,row)
		if war: lines.append(war+(" Завершение службы не означает мир." if k in T.SOLDIERS else ""))
		if k=="marriage": lines.append(T.wedding(m,row))
		if k=="vassal":
			lines.append("%s предоставляет защиту и получает право прохода. Первая дань · %s."%[P.title(row.taker),m.calendar(m.season+1)])
			if row.levy: lines.append("При нападении покровитель вправе призвать один отряд. Отказ · доверие −%d."%T.REFUSAL)
		if k=="claim": lines.append("Поддержка на совете +6. Хан сохраняет свой голос.")
		if k=="renounce": lines.append("Поддержка на совете −6. Претендент остаётся в списке.")
		if k=="border":
			var kin:=T.Arbitration.parties(m,row.giver,row.taker)
			var judge:=T.Arbitration.judge(m,kin)
			kin.erase(row.first)
			if kin: lines.append("Решает "+judge+". "+P.title(row.first)+" и "+P.title(kin.front())+" меняются каждый сезон. Внешние союзники не участвуют.")
		if k in CASH and T.paid_now(m,row):
			balance[row.giver]-=row.amount
			balance[row.taker]+=row.amount
		if k=="gold" and row.get("on_arrival",false):
			lines.append("При размещении · %d золота. Без оплаты стадо не сможет встать на луг. Смена пути не списывает деньги."%row.amount)
		if k=="pasture":
			var index: int=row.site
			if row.get("delay",0)>0: lines.append("Прибытие Бозтау · %s. По договору на выпас отведено %d сез."%[m.calendar(m.season+row.delay),row.term])
			lines.append("Корм на угодье %d · предел стада %d"%[m.forage[index],row.amount])
		if k in T.SOLDIERS:
			var remaining: int=(m.number(m.forces[row.unit]) if row.unit>0 else P.Squads.amount(m.stationed(-row.unit)))-P.Squads.amount(T.contingent(m,row))
			lines.append(T.company_label(m,row)+" · остаётся %d бойцов"%remaining)
			if row.unit<0:
				lines.append("При передаче доступно %d %% хода"%roundi(100.*m.station_share(-row.unit)))
		if k=="call":
			lines.append("В войну против %s вступает %s. Это ответ на нападение."%[P.title(row.site),P.title(row.giver)])
			lines.append("Обязательная защита. Отказ или пропуск срока · доверие −%d."%T.REFUSAL if T.support(m,row.taker,row.giver,row.site)==2 else "Помощь коалиции добровольная. Отказ без штрафа.")
		if k in T.Service.TERMS:
			var cost: int=m.Economy.formation("",0,[],T.contingent(m,row)).gold
			lines.append("Сбор · %s. Жалованье · %s, сейчас %d за сезон."%[T.Service.name_at(row.muster),P.title(row.supplier),cost])
			lines.append("Добыча · %s %d %%, %s %d %%."%[P.title(row.taker),row.spoils,P.title(row.giver),100-row.spoils])
			if row.reward:
				var condition: String={"mercenary":"за победу над противником","campaign":"за достижение цели","convoy":"за каждый сезон доставки"}[k]
				lines.append("%s платит %d %s."%[P.title(row.taker),row.reward,condition])
			lines.append("Возврат под командование · %s, %s."%[P.title(row.giver),m.calendar(T.ends(m,row))])
		if k in ["annex","land","unify","oath"]:
			lines.append(T.succession_summary(m,row))
		if k=="war":
			lines.append("Соглашения прекратятся. Сосед вправе призвать своих союзников.")
			for ally: int in P.ACTORS:
				if ally not in [row.taker,row.giver] and T.protected_by(m,row.taker,ally) and T.contacts(m,ally):
					lines.append("Может выступить против вас · "+P.title(ally))
		if k in T.BONDS:
			lines.append("Помощь добровольная, отказ без штрафа." if k=="coalition" else "Помощь при нападении · один отряд на два сезона. Отказ или просрочка · доверие −%d."%T.REFUSAL)
			if k=="military": lines.append("Поход обязателен после голосования. При равенстве голосов сохраняется мир.")
		if k=="end": lines.append("Доверие снизится на 12.")
		if k=="dues":
			var first: String="сейчас" if T.paid_now(m,row) else m.calendar(T.ends(m,row)-row.term)
			lines.append("Всего %d золота за %d сез. Первый платёж — %s."%[row.term*row.amount,row.term,first])
	for id: int in balance:
		if balance[id]: lines.append("Казна · %s   %d → %d"%[P.title(id),p.gold(m,id),p.gold(m,id)+balance[id]])
	if d.threat: lines.append("Ультиматум · доверие −10. При отказе начнётся война.")
	if not T.solo(d.rows[0].kind):
		for letter: Dictionary in p.inbox:
			if awaiting_aid(m,letter,d):
				lines.append("Ответ на просьбу о помощи дайте отдельно до конца сезона в разделе «Письма».")
	return "\n".join(lines)

static func review(m: RefCounted,d: Dictionary) -> Dictionary:
	var quote:=rate(m,d)
	if quote.error: return quote
	quote.draft=d.duplicate(true)
	quote.text=summary(m,d)
	return quote

static func roll(m: RefCounted,d: Dictionary) -> int:
	# A ruler has the same tolerance throughout a season. Neither reloading
	# nor moving a token between the columns buys a fresh random draw.
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash([m.politics.seed,m.season,d.a,d.b,197])
	return rng.randi_range(1,100)

static func send(m: RefCounted,ticket: Dictionary) -> Dictionary:
	var p: P=m.politics
	if not ticket.has("draft"): return {"status":"invalid","text":"Сначала проверьте условия."}
	var d: Dictionary=ticket.draft
	var quote:=rate(m,d)
	if quote.error or quote.signature!=ticket.get("signature","") or quote.chance!=ticket.chance or summary(m,d)!=ticket.text:
		return {"status":"stale","text":quote.error if quote.error else "Условия изменились. Проверьте их ещё раз."}
	if ticket.has("sent"): return {"status":"duplicate","text":"Ответ уже получен."}
	ticket.sent=true
	var first: Dictionary=d.rows[0]
	var name:=P.title(d.b)
	if not quote.single and not quote.firm and roll(m,d)>quote.chance:
		if d.threat:
			p.change(m,d.b,d.a,-10,"Ультиматум")
			C.change_war(m,d.a,d.b,true)
			p.serial+=1
			p.record(m,"Ультиматум отвергнут. Война · "+name+".")
			return {"status":"war","text":p.last_news}
		var revised:=counter(m,d)
		if revised:
			return {"status":"counter","text":"Собеседник изменил условия.","draft":revised}
		if first.kind=="call" and first.giver==d.b:
			var mark:=T.call_key(first.taker,first.giver,first.site)
			if not p.changes.has(mark):
				p.changes[mark]=m.season
				C.refuse_aid(m,d)
		return {"status":"refused","text":name+" · предложение отклонено. "+objection(m,d,quote,true)}
	if d.threat: p.change(m,d.b,d.a,-10,"Ультиматум")
	var reference:=p.serial+1
	C.sign(m,d)
	for item: Dictionary in p.inbox.duplicate():
		if item.b!=d.b: continue
		# Only an explicit refusal or expiry carries a penalty. A trade
		# agreement with this ruler is not an answer to a military summons.
		if awaiting_aid(m,item,d): continue
		p.inbox.erase(item)
	var status: String="vote" if quote.vote else ("action" if quote.single else "signed")
	var caption: String="На голосовании" if quote.vote else (T.label(first.kind) if quote.single else "Договор заключён")
	var note: String=caption+" · "+name+". "+ticket.text.replace("\n"," · ")
	p.record(m,note.left(620))
	m.message=caption+" · "+name+"."
	return {"status":status,"text":ticket.text,"deal":reference}

static func objection(m: RefCounted,d: Dictionary,q: Dictionary,refused:=false) -> String:
	if q.error: return q.error
	if q.has("shortfall"): return "Вам уже уступили в цене. Добавьте товаров ещё на %d зол."%q.shortfall
	if q.firm: return "Согласие получено. Осталась ваша подпись."
	if q.single: return "Решение вступит в силу после подтверждения."
	if q.chance==100: return "Условия устраивают собеседника."
	if not refused and q.chance>=80: return "Собеседник склоняется к согласию. Решение ещё не принято."
	if m.politics.attitude(d.b,d.a)<0: return "Мешают прежние обиды. Нужны уступки."
	if not refused and d.rows.all(func(r: Dictionary)->bool: return r.kind in T.GOODS):
		if T.concession(d)>0: return "Вы просите уступку. Предложите больше взамен, чтобы повысить шанс."
		if q.chance>0: return "Обмен возможен. Предложите условия или продолжите торг."
	for row: Dictionary in d.rows:
		if row.kind=="pasture" and row.giver==d.b:
			if m.forage[row.site]<mini(row.amount,6000): return "На этом лугу мало корма."
			if d.rows.any(func(i: Dictionary)->bool: return i.kind=="protect" and i.giver==d.a):
				return "Охрану учли. Продлите службу или предложите больше золота."
			return "Предложите охрану переправы или прибавьте золота."
		if row.kind in T.BONDS: return "Правителя беспокоит цена будущей войны."
		if row.kind in T.Service.TERMS:
			return "Наниматель сомневается в цене службы." if row.giver==d.a else "Предложите жалованье или прибавьте награду."
	return "Запрошено больше, чем готовы уступить. Измените обмен."

static func offer(m: RefCounted,other: int,rows: Array) -> bool:
	var p: P=m.politics
	if other==p.office or not rows: return false
	var previous: Dictionary={}
	for old: Dictionary in p.inbox:
		if old.b!=other: continue
		if rows[0].kind!="call" or old.rows[0].kind in ["levy","call"]: return false
		previous=old
	var d:=draft(m,other)
	d.rows=rows
	d.by=other
	if check(m,d): return false
	d.seal=pledge(m,d)
	if previous: p.inbox.erase(previous)
	p.inbox.append(d)
	m.note("%s · встречное письмо, %s. Ответ до конца сезона в F2."%[P.title(other),T.label(rows[0].kind).to_lower()])
	return true

static func dismiss(m: RefCounted,d: Dictionary) -> void:
	var p: P=m.politics
	for old: Dictionary in p.inbox.duplicate():
		if old.b!=d.b: continue
		p.inbox.erase(old)
		C.refuse_aid(m,old)
		p.record(m,"Предложение отклонено · "+P.title(d.b)+".")

static func incoming(m: RefCounted) -> void:
	var p: P=m.politics
	var me:=p.office
	if not p.local and p.attackers:
		for id: int in P.ACTORS:
			if id==me or not T.attacked(m,id) or T.availability(m,"call",me,id): continue
			for foe: int in T.next_id(m,me,id,"call"):
				var key:=T.call_key(id,me,foe)
				if p.changes.has(key): continue
				var request:=T.make(m,"call",me,id)
				request.site=foe
				if offer(m,id,[request]): p.changes[key]=m.season
				break
	if p.local and m.season%5==1:
		var call:=T.make(m,"levy",me,p.state)
		call.term=2
		var payment:=T.make(m,"gold",p.state,me)
		offer(m,p.state,[call,payment])
	if m.rivals.offer in ["trade","alliance","pass"]:
		var k: String={"trade":"trade","alliance":"defence","pass":"pass"}[m.rivals.offer]
		offer(m,6,[T.make(m,k,6,me)])
	if not p.local and m.realm.clan.offers(m):
		offer(m,10,[T.make(m,"oath",10,me)])
	for id: int in P.STATES:
		if id==p.state or (m.season+id+p.seed)%4: continue
		var lines: Array=[]
		if T.enemy(m,id,me):
			lines.append(T.make(m,"peace",id,me))
		elif not T.trading(m,id,me):
			lines.append(T.make(m,"trade",id,me))
		elif p.attitude(id,me)>=30 and not T.has(m,id,me,T.BONDS):
			lines.append(T.make(m,"defence",id,me))
		else:
			var herd:=T.make(m,"cattle",id,me)
			herd.amount=3
			lines=[herd,T.make(m,"gold",me,id)]
		offer(m,id,lines)
	for group: Dictionary in p.coalitions:
		if me not in group.members or group.members.size()>4 or m.season%6!=0 or p.votes: continue
		for id: int in P.STATES+[6,21]:
			if not T.eligible_member(m,group,id) or not T.contacts(m,id): continue
			var head: int=group.members[1] if group.members[0]==me else group.members[0]
			if T.enemy(m,head,id) or T.enemy(m,me,id) or p.attitude(id,head)<0: continue
			C.vote(m,T.make(m,"invite",head,id))
			break

static func ai_exchange(m: RefCounted,a: int,b: int,k: String) -> bool:
	var p: P=m.politics
	if p.office in [a,b] or T.availability(m,k,a,b): return false
	var row:=T.make(m,k,a,b)
	var signed:={"a":a,"b":b,"rows":[row]}
	if k=="war":
		C.change_war(m,a,b,true)
		p.serial+=1
		p.record(m,P.title(a)+" выступает против "+P.title(b)+".")
		return true
	if k=="trade" and p.attitude(b,a)<0:
		if p.gold(m,a)<8: return false
		signed.rows.append(T.make(m,"gold",a,b))
	if k=="defence" and p.attitude(b,a)<28: return false
	C.sign(m,signed)
	p.record(m,"%s и %s · %s."%[P.title(a),P.title(b),T.label(k).to_lower()])
	return true

static func frontier_clash(m: RefCounted,a: int,b: int) -> void:
	var p: P=m.politics
	var left:=p.domains(a)
	var right:=p.domains(b)
	if not left or not right: return
	var origin: int=left[m.season%left.size()]
	var target: int=right[m.season%right.size()]
	if m.realm.controls(origin) or m.realm.controls(target): return
	var loss:=0
	for side: int in [origin,target]:
		var guard: Array=m.stationed(side)
		if guard.is_empty(): continue
		var squad: Dictionary=guard.back()
		var losses:=mini(squad.size_now,10+(m.season*17+side)%33)
		squad.size_now-=losses
		if not squad.size_now: guard.pop_back()
		var captives:=floori(losses/4.)
		p.goods[b if side==origin else a].prisoner+=captives
		loss+=losses
	if loss: p.record(m,"Столкновение дозоров · %s и %s. Выбыло бойцов — %d."%[P.title(origin),P.title(target),loss])

## In spring an independent court can reserve a sheltered field for a
## dependent herd. The herders have three marches before winter. Their
## families keep their own lodgings, treasury and normal migration.
static func winter_lease(m: RefCounted,nation: int) -> bool:
	var p: P=m.politics
	if not p.active or m.season%4!=0 or nation not in P.STATES or nation==p.state or p.owner(nation)!=nation: return false
	var reach: float=P.Frontier.SEASON_RANGE*3.
	var price: int=P.Homes.Grazing.LEASE
	if p.gold(m,nation)<price*2 or T.contracts(m,nation,-1,["pasture"]): return false
	for id: int in p.domains(nation):
		if id not in P.World.KIN or id==p.office or T.Arbitration.award(m,id): continue
		var seat: Dictionary=m.realm.lands.seats[id]
		var head: int=m.realm.livestock[id]
		if head<=0 or seat.war or seat.occupied or seat.has("pitch"): continue
		# Two autumn/winter pairs and a margin for a late spring departure.
		if seat.winter>=head*5: continue
		var start: Vector2=m.realm.lands.center(id)
		var limit:=mini(7000,ceili(head*1.4))
		for field in range(3,P.Homes.Grazing.COUNT):
			if not P.Homes.Grazing.shelter(field) or m.forage[field]<limit: continue
			var host: int=P.Homes.Grazing.owners[field]
			if host not in P.Frontier.SEATS or p.owner(host) in [nation,p.state] or host==p.office: continue
			if T.enemy(m,host,nation) or p.attitude(host,nation)<0: continue
			var land: Dictionary=m.realm.lands.seats[host]
			if land.war or land.occupied or T.contracts(m,host,-1,["pasture","border"]): continue
			var destination: Vector2=P.Homes.Grazing.centers[field]
			if start.distance_to(destination)>reach: continue
			m.migration.prepare(m)
			var route: Dictionary=m.migration.mesh.travel(start,destination,reach,false)
			if route.has("error") or route.future: continue
			var permit:=T.make(m,"pasture",host,nation)
			permit.site=field
			permit.term=4
			permit.amount=limit
			permit.drive=id
			var fee:=T.make(m,"gold",nation,host)
			fee.amount=price
			C.sign(m,{"a":nation,"b":host,"rows":[permit,fee]})
			if T.contacts(m,host):
				p.record(m,"%s платит %d золотых за зимовку. Стадо рода %s прибудет на угодье %s · %s."%[P.title(nation),price,P.title(id),P.Homes.Grazing.names[field],m.calendar(m.season+3).to_lower()])
			return true
	return false

static func other_courts(m: RefCounted) -> void:
	var p: P=m.politics
	if not p.active or m.realm.defeated: return
	var others:=P.STATES.filter(func(n: int)->bool: return n!=p.state and p.owner(n)==n)
	for nation: int in others: winter_lease(m,nation)
	if others.size()<2:
		incoming(m)
		return
	var a: int=others[0]
	var b: int=others[1]
	# Rivals compete for the same markets. A war consumes real garrison
	# companies. Neighbours reassess a costly front every spring.
	if T.enemy(m,a,b):
		frontier_clash(m,a,b)
		if m.season%4==0: ai_exchange(m,a,b,"peace")
	elif m.season%16==9 and p.attitude(a,b)<-10:
		ai_exchange(m,a,b,"war")
	elif not T.trading(m,a,b) and p.attitude(a,b)>-30:
		ai_exchange(m,a,b,"trade")
	elif m.season%8==3 and p.attitude(a,b)>28 and not T.has(m,a,b,T.BONDS):
		ai_exchange(m,a,b,"defence")
	if p.local and m.season%4==2:
		var target: int=others[floori(m.season/4.)%2]
		if T.enemy(m,p.state,target): ai_exchange(m,p.state,target,"peace")
		elif not T.trading(m,p.state,target): ai_exchange(m,p.state,target,"trade")
		elif p.attitude(p.state,target)>30: ai_exchange(m,p.state,target,"defence")
	incoming(m)
