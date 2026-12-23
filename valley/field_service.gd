extends RefCounted
## Campaign obligations count only deployed companies. All field payroll
## already passes through the player's books, including contracted soldiers.
const P=preload("res://valley/sovereignty.gd")
const TERMS:=["campaign","mercenary","convoy"]
const POINTS:=[0,9,6]+P.World.CAPITALS+P.World.KIN
const SHARES:=[0,25,50,75,100]
const AWARDS:=[0,2,4,5,8,10,12,16,20,25,30]

static func prepare(row: Dictionary) -> void:
	row.muster=-1
	row.supplier=row.giver
	row.spoils=50
	row.reward=8 if row.kind=="mercenary" else (5 if row.kind=="convoy" else 0)

static func valid(row: Dictionary) -> bool:
	if not row.get("muster") is int or (row.muster!=-1 and row.muster not in POINTS): return false
	if row.get("supplier") not in [row.giver,row.taker]: return false
	if row.get("spoils") not in SHARES or row.get("reward") not in AWARDS: return false
	if row.has("assembled") and not row.assembled is bool: return false
	if row.has("victory") and not row.victory is bool: return false
	if row.has("objective") and row.objective not in POINTS: return false
	return true

static func name_at(id: int) -> String:
	if id<0: return "Сразу к цели"
	if id==0: return "Мост через Шу"
	if id==9: return "Ставка"
	return P.title(id)

static func objective(m: RefCounted,row: Dictionary) -> int:
	var target: int=row.get("objective",row.site)
	if target not in P.STATES: return target
	var seats: Array=m.politics.domains(target)
	return seats.front() if seats else target

static func point(m: RefCounted,id: int) -> Vector2:
	if id==0: return Vector2(-5,0)
	if id==9:
		var s: int=m.realm.support()
		if m.realm.lost_camp and s>=0: return m.realm.place(s)
		return m.realm.rally
	return m.realm.place(id) if id in P.SEATS else m.politics.point(m,id)

static func target(m: RefCounted,row: Dictionary) -> int:
	if row.get("muster",-1)>=0 and not row.get("assembled",false): return row.muster
	return objective(m,row)

static func order(m: RefCounted,row: Dictionary,unit: Dictionary) -> void:
	if row.get("muster",-1)>=0 and unit.p.distance_to(point(m,row.muster))<=10.: row.assembled=true
	var id:=target(m,row)
	var dest:=point(m,id)
	row.target=dest
	var assault: bool=row.kind in ["mercenary","campaign"] and id in P.SEATS and m.politics.fighting(m,id) and (row.get("muster",-1)<0 or row.get("assembled",false))
	if not assault and unit.p.distance_to(dest)<=3.:
		unit.plan={}
		return
	unit.plan={"supply":-1,"site":id if assault else -1,"assault":assault,"p":dest,"join":-1,"back":false,"due":m.season,"line":PackedVector2Array([unit.p,dest])}

static func fulfilled(m: RefCounted,row: Dictionary) -> bool:
	var u: Dictionary=m.forces.get(row.get("serving",-1),{})
	if not u: return false
	if row.get("victory",false): return true
	if row.get("muster",-1)>=0 and not row.get("assembled",false): return false
	return u.p.distance_to(point(m,objective(m,row)))<10.

static func advance(m: RefCounted,row: Dictionary) -> void:
	var u: Dictionary=m.forces.get(row.get("serving",-1),{})
	if not u or row.get("muster",-1)<0 or row.get("assembled",false): return
	if u.p.distance_to(point(m,row.muster))>10.: return
	row.assembled=true
	row.target=point(m,objective(m,row))
	if row.giver==m.politics.office: order(m,row,u)
	m.politics.record(m,"Сбор окончен · "+name_at(row.muster)+". Отряд следует к цели · "+name_at(objective(m,row))+".")

static func fee(m: RefCounted,row: Dictionary,turn_id: int,q: Dictionary) -> int:
	var u: Dictionary=m.forces.get(row.get("serving",-1),{})
	if not u or turn_id>row.until: return 0
	var delta:=0
	if row.supplier!=m.politics.office:
		var wages: int=m.Economy.formation("",u.source,[u.id],u.rows).gold
		delta=wages if row.supplier==row.giver else -wages
	var success:=false
	match row.kind:
		"mercenary": success=turn_id==row.until and row.get("victory",false)
		"campaign": success=turn_id==row.until and fulfilled(m,row)
		"convoy": success=q.get("freight",{}).get("open",false) and fulfilled(m,row)
	return delta-row.reward if success else delta

static func combat(m: RefCounted,unit: Dictionary,foe: int,r: Dictionary) -> void:
	if not r.won: return
	var id: int=unit.get("loan",unit.get("duty",-1))
	if id<0: return
	var p: P=m.politics
	for row: Dictionary in p.ledger:
		if row.id!=id or row.has("end") or row.kind not in TERMS: continue
		if row.get("muster",-1)>=0 and not row.get("assembled",false): return
		var opponent: int=p.owner(foe)
		if row.kind=="mercenary" and opponent!=row.site and foe!=row.site: return
		if row.kind!="mercenary" and unit.p.distance_to(point(m,objective(m,row)))>10.: return
		row.victory=true
		var employer: bool=p.office==row.taker
		var paid:=floori(r.gold*(100-row.spoils if employer else row.spoils)/100.)
		if paid>0:
			var partner: int=row.giver if employer else row.taker
			p.pay(m,partner,paid)
			r.gold-=paid
			p.record(m,"%s получает долю добычи · %d золота."%[P.title(partner),paid])
		return
