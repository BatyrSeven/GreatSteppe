extends RefCounted
## Read-only, directional explanation for the banner, the map and the audience.
const T=preload("res://valley/treaty_terms.gd")
const P=T.P
const CATEGORIES:=["Война","Союз","Торговля","Проход"]
const ICONS:=["war","shield","trade","move"]
const COLOURS:=["ff9275","a3ded3","ffe29b","adcbed"]
const MARKS:=["!","◆","↔","→"]
const PASS:=["pass","mutual","migration"]
const PACTS:=["defence","military","coalition","guarantee","vassal"]

static func known(m: RefCounted,a: int,b: int) -> bool:
	return a==b or (T.contacts(m,a) and T.contacts(m,b))

static func forms(m: RefCounted,a: int,b: int) -> Array:
	var found: Array=[]
	if a==b or not known(m,a,b): return found
	if T.enemy(m,a,b): found.append(0)
	var league:=T.league(m,a)
	if (league and b in league.members) or T.has(m,a,b,PACTS) or T.protected_by(m,a,b) or T.protected_by(m,b,a): found.append(1)
	if T.trading(m,a,b): found.append(2)
	if T.has(m,a,b,PASS) or ((m.politics.office in [a,b] and 6 in [a,b]) and m.accords.active(m.season)): found.append(3)
	return found

static func details(m: RefCounted,a: int,b: int,category: int=-1) -> PackedStringArray:
	if a==b: return []
	if not known(m,a,b): return PackedStringArray(["Нет сведений о договорах"])
	var statuses:=forms(m,a,b)
	var lines:=PackedStringArray()
	var recorded: Array=[]
	if 0 in statuses and category in [-1,0]: lines.append("Война")
	for row: Dictionary in T.contracts(m,a,b):
		var type: int=1 if row.kind in PACTS else 2 if row.kind=="trade" else 3 if row.kind in PASS else 4
		if category>=0 and category!=type: continue
		recorded.append(type)
		var side: String="Обе стороны" if T.shared(row.kind) else P.title(row.giver)+" → "+P.title(row.taker)
		lines.append(side+"  ·  "+T.describe(m,row))
	if 1 in statuses and not 1 in recorded and category in [-1,1]:
		var league:=T.league(m,a)
		if league and b in league.members: lines.append("Военный союз" if league.military else "Коалиция")
		elif m.accords.allied(m.season): lines.append("Союз по "+m.calendar(m.accords.alliance_until-1).to_lower())
	if 2 in statuses and not 2 in recorded and category in [-1,2]: lines.append("Торговый договор без срока")
	if 3 in statuses and not 3 in recorded and category in [-1,3]:
		var until:=int(m.accords.remaining(m.season))
		lines.append("Аккала открывает проход"+(" по "+m.calendar(m.season+until-1).to_lower() if until else ""))
	if category==-1 and m.politics.owner(a)==m.politics.owner(b):
		lines.append("Общая держава  ·  "+P.title(m.politics.owner(a)))
	return lines

static func parties(m: RefCounted,a: int) -> Array:
	var lists: Array=[[],[],[],[]]
	for id: int in P.ACTORS:
		if id==a: continue
		for type: int in forms(m,a,id):
			# Name the warring court once. A subordinate remains a separate
			# party when the actual conflict or treaty is local.
			if type==0 and m.politics.owner(id) in lists[type]: continue
			lists[type].append(id)
	return lists

static func colour(m: RefCounted,origin: int,id: int,incoming:=true) -> Color:
	if id==origin: return Color("f6d78e")
	if not known(m,origin,id): return Color("81786b")
	if T.enemy(m,origin,id): return Color("b73732")
	var p: P=m.politics
	var score:=p.attitude(id,origin) if incoming else p.attitude(origin,id)
	if p.owner(id)==p.owner(origin): return Color("357aaa")
	return Color("968959").lerp(Color("087869") if score>=0 else Color("be5836"),clampf(absf(score)/60.,0.,1.))

static func symbol(m: RefCounted,a: int,b: int) -> String:
	if a==b: return ""
	if not known(m,a,b): return "?"
	var tags:=forms(m,a,b)
	if tags: return MARKS[tags[0]]
	if m.politics.owner(a)==m.politics.owner(b): return "•"
	return ""
