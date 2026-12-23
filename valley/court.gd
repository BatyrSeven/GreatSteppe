extends RefCounted
## The council reads the live officer records. A successful commander can
## influence a succession without acquiring descent or a second copy of his XP.
const Homes=preload("res://valley/households.gd")
const COST_FAMILY:=20
const COST_FEAST:=12
const COST_PEACE:=24
const MARGIN:=8
const FIRST_COUNCIL:=20
const HOUSES:=["Ветвь Керея","Ветвь Жанибека"]
const NAMES:=["Айтуар","Саржан","Есен","Кутты","Кайсар","Нуралы","Арыбек","Ерсин","Данияр","Аргын","Темир","Кенес","Саят","Дастан","Болат","Мирас"]
const DEFAULTS:=[
	{"id":0,"name":"Керей","branch":0,"father":-1,"seniority":3},
	{"id":1,"name":"Жанибек","branch":1,"father":-1,"seniority":3},
	{"id":2,"name":"Бурундук","branch":0,"father":0,"seniority":2},
	{"id":3,"name":"Касым","branch":1,"father":1,"seniority":1}]
const SPOUSES:=["Айганым","Дарига","Сауле"]
const PAIRS:=[[0,1],[0,2],[1,2]]
var princes: Array=DEFAULTS.duplicate(true)
var ruler:=0
var candidates: Array=[1,2,3]
var accession:=0
var next_spring:=FIRST_COUNCIL
var pending:=false
var senior:=-1
var last_office:=-4
var last_feast:=-4
var last_betrothal:=-4
var nominee:=-1
var pledged:=-4
var supporters: Array=[2,1,3]
var alliances: Array=[-1,-1,-1]
var marriages: Dictionary={}
var ties: Array=[-25,14,0]
var history: Array=[]
var decisions:=0
var disputed:=0
var spent:=0
var news:=""
var title: String:
	get: return princes[ruler].name

func position(i: int,j: int) -> int:
	if i==j: return -1
	return PAIRS.find([mini(i,j),maxi(i,j)])

func relate(i: int,j: int,change: int) -> void:
	var p:=position(i,j)
	if p>=0: ties[p]=clampi(ties[p]+change,-100,100)

func relation(i: int,j: int) -> int:
	var p:=position(i,j)
	return ties[p] if p>=0 else 0

static func mood(amount: int) -> String:
	return "Союзник" if amount>=20 else "Соперник" if amount<=-20 else "Нейтрален"

func house(m: RefCounted,index: int) -> String:
	var nation: int=m.politics.state
	if not m.politics.active or nation==m.Sovereignty.KAZAKH: return HOUSES[index]
	return "Дом · "+m.Sovereignty.NATIONS[nation].court[index]

func family(id: int) -> String:
	var p: Dictionary=princes[id]
	if p.father>=0: return "Отец — "+princes[p.father].name
	if id==1: return "Основатель ханства"
	return "Младшая линия" if id>=4 else "Основатель ханства"

static func alive(m: RefCounted,id: int) -> bool:
	return id>=0 and id<m.leaders.people.size() and not m.leaders.people[id].get("dead",false)

func mandate(m: RefCounted,id: int) -> String:
	var town: int=m.leaders.post_of(id)
	if town>=0: return "Наместник · "+m.Occupation.title(town)
	if id==2 and m.realm.controls(Homes.TRIBE): return "Голос Бозтау"
	if id==1 and m.realm.owned: return "Голос Аккалы"
	return "Военный совет"

func voice(m: RefCounted,id: int) -> int:
	if not alive(m,id): return 0
	var h: Dictionary=m.leaders.people[id]
	var base: int=floori(h.fame/10.)+2*h.level+mini(4,h.get("duel_wins",0))+mini(4,h.wins)
	if id==senior: base+=6
	if m.leaders.post_of(id)>=0: base+=m.Councils.VOTES
	if id==1 and m.realm.owned: base+=m.realm.level
	if id==2 and m.realm.controls(Homes.TRIBE): base+=floori(m.realm.clan.loyalty/10.)
	if alliances[id]==princes[supporters[id]].branch: base+=5
	for i in supporters.size():
		if not alive(m,i) or i==id: continue
		if supporters[i]==supporters[id]:
			var amount:=relation(i,id)
			if amount>=20: base+=2
			elif amount<=-20: base-=2
	return maxi(1,base)

func tally(m: RefCounted,id: int) -> Dictionary:
	if id not in candidates: return {}
	var p: Dictionary=princes[id]
	var rank: int=p.seniority*4
	var kin: int=7 if p.father==ruler else 3 if p.branch==princes[ruler].branch else 0
	var favour:=floori(m.realm.authority*.25) if nominee==id else 0
	var support:=0
	var voters:=PackedStringArray()
	if m.politics.active:
		for bond: Dictionary in m.Clauses.contracts(m,m.politics.state,-1,["marriage","claim"]):
			if bond.kind=="claim" and bond.site==id:
				support+=6
				voters.append(m.Sovereignty.title(bond.giver)+" +6")
			elif bond.kind=="marriage" and bond.get("heir",-1)==id:
				var weight: int=m.Clauses.kin_support(m,bond)
				support+=weight
				voters.append("Родство дворов +%d"%weight)
	for i in supporters.size():
		if supporters[i]!=id or not alive(m,i): continue
		var weight:=voice(m,i)
		support+=weight
		voters.append("%s +%d"%[m.leaders.people[i].name,weight])
	return {"id":id,"rank":rank,"kin":kin,"favour":favour,"support":support,"names":", ".join(voters),
		"score":rank+kin+favour+support}

func ranking(m: RefCounted) -> Array:
	var list: Array=[]
	for id: int in candidates: list.append(tally(m,id))
	list.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return a.score>b.score if a.score!=b.score else a.id<b.id)
	return list

func unavailable(m: RefCounted,action: String,id: int,person:=0) -> String:
	if m.accords.busy(m): return "Сначала завершите действие"
	if pending: return "Сначала завершите выборы"
	if action=="retire":
		if m.season<accession+12: return "Передача власти доступна после трёх лет правления"
		return ""
	if action in ["appoint","marry","feast","back"] and not alive(m,person): return "Полководец не может участвовать"
	match action:
		"appoint":
			if senior==person: return "Уже занимает должность"
			if last_office+4>m.season: return "Новое назначение возможно через год"
			if m.leaders.people[person].loyalty<40: return "Преданность ниже 40"
		"feast":
			if person==id or not alive(m,id): return "Выберите двух разных участников"
			if last_feast+4>m.season: return "Можно примирять советников раз в год"
			if m.realm.gold<COST_FEAST: return "Нужно 12 золота"
			if relation(person,id)>=100: return "Советники уже верные союзники"
		"marry":
			if id not in candidates: return "Выберите дом султана"
			if alliances[person]!=-1: return "Этот дом уже связан брачным союзом"
			if last_betrothal+4>m.season: return "Одно сватовство в год"
			if m.realm.gold<COST_FAMILY: return "Нужно 20 золота"
		"back":
			if id not in candidates: return "Нет такого претендента"
			if supporters[person]==id: return "Уже поддерживает султана"
			if alliances[person]>=0 and princes[id].branch!=alliances[person]: return "Мешает брачный союз с другой ветвью"
			if m.leaders.people[person].loyalty<65: return "Для смены голоса нужно 65 преданности"
			if m.leaders.people[person].get("last_pledge",-4)+4>m.season: return "Уговорить можно раз в год"
		"nominate":
			if id not in candidates: return "Титул доступен только султану"
			if nominee==id: return "Уже назван преемником"
			if pledged+4>m.season: return "Хан может изменить решение через год"
		_: return "Неизвестное решение"
	return ""

func tell(m: RefCounted,text: String) -> void:
	news=text
	m.note(text)

func pay(m: RefCounted,gold: int) -> void:
	m.realm.gold-=gold
	spent+=gold

func act(m: RefCounted,action: String,id: int,person:=0) -> bool:
	var why:=unavailable(m,action,id,person)
	if why:
		m.message=why
		return false
	if action=="retire":
		pending=true
		tell(m,title+" передаёт власть. Собран совет знати.")
		return true
	if action=="nominate":
		nominee=id
		pledged=m.season
		tell(m,"Хан назвал преемника. "+princes[id].name+" получает поддержку на выборах.")
		return true
	var h: Dictionary=m.leaders.people[person]
	match action:
		"appoint":
			if senior>=0 and alive(m,senior):
				var former: Dictionary=m.leaders.people[senior]
				former.loyalty=maxi(0,former.loyalty-8)
				relate(senior,person,-20)
			senior=person
			last_office=m.season
			h.loyalty=mini(100,h.loyalty+5)
			tell(m,"Старший полководец — "+h.name+". Его голос усилен на 6.")
		"feast":
			pay(m,COST_FEAST)
			last_feast=m.season
			relate(person,id,35)
			var other: Dictionary=m.leaders.people[id]
			for leader: Dictionary in [h,other]: leader.loyalty=mini(100,leader.loyalty+5)
			tell(m,"Пир. "+h.name+" и "+other.name+" сблизились. Отношения %+d."%relation(person,id))
		"marry":
			last_betrothal=m.season
			pay(m,COST_FAMILY)
			alliances[person]=princes[id].branch
			marriages[person]={"bride":SPOUSES[person],"prince":id,"turn":m.season}
			supporters[person]=id
			h.loyalty=mini(100,h.loyalty+8)
			tell(m,"Свадьба. "+h.name+" и "+SPOUSES[person]+" связали два дома. Их выбор — "+princes[id].name+".")
		"back":
			h.loyalty-=8
			h.last_pledge=m.season
			supporters[person]=id
			tell(m,h.name+" изменил решение совета. Новый выбор — "+princes[id].name+".")
	return true

func battle(m: RefCounted,id: int,won: bool) -> void:
	if not alive(m,id): return
	var h: Dictionary=m.leaders.people[id]
	h.loyalty=clampi(h.loyalty+(3 if won else -4),0,100)
	for j in supporters.size():
		if j==id or not alive(m,j): continue
		var ally: bool=supporters[j]==supporters[id]
		var change:=4 if ally and won else -2 if won else -1
		relate(id,j,change)
		if won and relation(id,j)<=-20:
			var rival: Dictionary=m.leaders.people[j]
			rival.loyalty=maxi(0,rival.loyalty-2)

func season(m: RefCounted) -> void:
	if m.realm.defeated: return
	if senior>=0 and not alive(m,senior): senior=-1
	if m.season>=next_spring:
		pending=true
		tell(m,title+" отходит от дел. Совет ждёт решения о новом хане.")
	elif m.season==next_spring-4:
		tell(m,"Через год хан передаст власть. Подготовьте совет в F4.")

func forecast(m: RefCounted,id: int,peace:=false) -> Dictionary:
	if id not in candidates: return {}
	var votes:=ranking(m)
	var chief: Dictionary=votes[0]
	var other: Dictionary=votes[1] if id==chief.id else chief
	var diff: int=tally(m,id).score-other.score
	var dispute:=diff<MARGIN
	var force:=diff<0
	var cost:=COST_PEACE if peace and dispute else 0
	var change: int=4 if not dispute else (-2 if cost else -10)-mini(15,maxi(0,-diff))
	var denial:=""
	if force and (diff< -20 or m.realm.authority<40): denial="Совет не поддержит. Выберите лидера голосования"
	elif cost>m.realm.gold: denial="Для примирения нужно 24 золота"
	var support: int=8 if not dispute else 6
	var lost: int=-3 if not dispute or cost else -15
	var tribe:=0
	if m.realm.controls(Homes.TRIBE) and alive(m,2):
		tribe=5 if supporters[2]==id else (-2 if not dispute or cost else -14)
	return {"winner":id,"other":other.id,"margin":diff,"dispute":dispute,"force":force,
		"gold":cost,"authority":clampi(m.realm.authority+change,0,100)-m.realm.authority,
		"backers":support,"critics":lost,"tribe":tribe,"error":denial}

func elect(m: RefCounted,id: int,peace:=false) -> bool:
	if not pending or m.accords.busy(m) or id not in candidates: return false
	var f:=forecast(m,id,peace)
	if f.error:
		m.message=f.error
		return false
	var old:=title
	var branch: int=princes[id].branch
	decisions+=1
	disputed+=int(f.dispute)
	pay(m,f.gold)
	m.realm.authority+=f.authority
	var c: Homes.Clan=m.realm.clan
	if m.realm.controls(Homes.TRIBE):
		c.loyalty=clampi(c.loyalty+f.tribe,0,100)
		if c.loyalty<Homes.Clan.BREAK and (not m.realm.lost_camp or m.realm.owned):
			c.ultimatum=m.season+1
			c.grievance="Совет рода оспаривает выборы"
		elif c.loyalty>=Homes.Clan.BREAK: c.clear_warning()
	for i in supporters.size():
		if not alive(m,i): continue
		var h: Dictionary=m.leaders.people[i]
		h.loyalty=clampi(h.loyalty+(f.backers if supporters[i]==id else f.critics),0,100)
		for j in range(i):
			if not alive(m,j): continue
			if supporters[i]==supporters[j]: relate(i,j,6)
			elif f.dispute: relate(i,j,5 if f.gold else -8)
	if f.dispute and not f.gold and not m.realm.owned: m.accords.relation(-10)
	history.append({"from":ruler,"to":id,"season":m.season,"dispute":f.dispute,"paid":f.gold})
	ruler=id
	accession=m.season
	next_spring=(floori(accession/4.)+8+princes[id].seniority)*4
	nominee=-1
	pledged=-4
	pending=false
	candidates.erase(id)
	for prince: int in candidates: princes[prince].seniority=mini(3,princes[prince].seniority+1)
	var successor:=princes.size()
	var name: String=NAMES[(successor-4)%NAMES.size()]
	if successor>=NAMES.size()+4: name+=" "+str(1+floori((successor-4.)/NAMES.size()))
	princes.append({"id":successor,"name":name,"branch":branch,"father":-1,"seniority":1})
	candidates.append(successor)
	for i in supporters.size():
		if supporters[i]!=id: continue
		supporters[i]=successor
		for candidate: int in candidates:
			if princes[candidate].branch==branch:
				supporters[i]=candidate
				break
	Homes.Frontier.Unions.succession(m,f.dispute,f.gold>0)
	m.ambitions.crown(m)
	var outcome: String="Власть передана мирно." if not f.dispute else "Соперники примирились." if f.gold else "Исход оспорен."
	tell(m,"%s передал власть. Новый хан — %s. %s Авторитет %+d."%[old,title,outcome,f.authority])
	return true
