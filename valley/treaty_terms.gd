extends RefCounted
## Clause definitions shared by offers, incoming requests, AI and receipts.
const P=preload("res://valley/sovereignty.gd")
const World=P.World
const Arbitration=preload("res://valley/arbitration.gd")
const Service=preload("res://valley/field_service.gd")
const Groups:=["Союзы","Обмен","Проход и мир","Степь","Война и поход","Земли и дань","Родство и власть","Решения"]
# Group, short label, explanation, seasons, base value, direction.
const KINDS:={
	"defence":[0,"Оборонительный союз","Обещать помощь при нападении. Своя наступательная война в договор не входит.",4,18,"both"],
	"coalition":[0,"Создать коалицию","Выберите общую угрозу. Каждый участник сам решает, выступать ли в поход.",0,13,"both"],
	"military":[0,"Военный союз","Общая защита и голосование по совместной войне. Решение большинства обязательно.",0,32,"both"],
	"invite":[0,"Пригласить в объединение","Приглашение передают на голосование действующих участников.",0,18,"one"],
	"join_league":[0,"Проситься в объединение","Приём требует большинства голосов.",0,12,"one"],
	"call":[0,"Призвать союзника","Просить отряд по договору защиты против напавшего соседа.",2,10,"one"],
	"gold":[1,"Золото","Разовая передача из казны. Можно предложить дар без встречных условий.",0,1,"either"],
	"dues":[1,"Сезонные выплаты","Первый платёж сейчас, остальные в начале сезонов.",4,1,"either"],
	"trade":[1,"Торговый договор","Открыть торговлю через рынок. Доставка зависит от безопасности пути.",0,3,"both"],
	"cattle":[1,"Скот","Передать часть стада. Количество учитывается в прогнозе зимовки.",0,5,"either"],
	"grain":[1,"Запасы зерна","Передать запас для кормления жителей. Один мешок заменяет 25 голов расхода.",0,3,"either"],
	"horses":[1,"Верховые кони","Одна партия в 100 голов переходит в стадо и годится для торговли.",0,4,"either"],
	"gear":[1,"Снаряжение","Комплект для найма отряда. При найме казначей вернёт 6 золота.",0,6,"either"],
	"tariff":[1,"Доля пошлины","Платить из казны каждый сезон, пока открыт торговый путь. Даже при задержке каравана.",4,3,"either"],
	"pass":[2,"Проход войскам","Указать округ и срок прохода. Право выпаса согласуется отдельно.",4,6,"either"],
	"mutual":[2,"Взаимный проход","Обе стороны открывают границы для войск.",4,8,"both"],
	"pact":[2,"Ненападение","Обе стороны обязуются сохранять мир. Разрыв подрывает доверие.",4,6,"both"],
	"guarantee":[2,"Гарантия безопасности","Гарант обязуется защищать вторую сторону от вторжения.",4,14,"either"],
	"peace":[2,"Заключить мир","Остановить войну, снять осады и отозвать приказы о нападении.",0,4,"both"],
	"truce":[2,"Перемирие","Отвести войска и прекратить боевые действия на согласованный срок.",2,1,"both"],
	"all_peace":[2,"Общий мир","Вынести мир с противником на голосование союзников.",0,8,"both"],
	"withdraw":[2,"Снять осаду","Отвести дозор от занятого города, сохранив прочие условия войны.",0,12,"either"],
	"reparations":[2,"Возмещение ущерба","Разовая выплата за понесённые потери при заключении мира.",0,1,"either"],
	"prisoner":[2,"Освободить пленных","Отпустить людей домой. Для выкупа добавьте золото с другой стороны.",0,4,"either"],
	"migration":[3,"Пропуск семей","Разрешить проход обоза со стадами через границу, сохранив ограничения для войск.",4,3,"either"],
	"pasture":[3,"Выпас и зимовка","Указать угодье, срок и предел поголовья. Стада делят корм по числу голов.",2,8,"either"],
	"famine":[3,"Помощь после джута","Восполнить стадо после тяжёлой зимы. Каждая доля даёт 100 голов.",0,5,"either"],
	"calves":[3,"Вернуть приплод","Передать по 100 голов за долю в конце срока, если стадо сохранилось.",4,3,"either"],
	"respite":[3,"Отсрочка подати","Временно освободить род или город от выплат, восстановить поддержку.",4,7,"either"],
	"restitution":[3,"Вернуть угнанное стадо","Отдать по 100 голов за долю в возмещение ущерба после набега.",0,5,"either"],
	"safe":[3,"Прекратить набеги","Обезопасить стоянки и дорогу от дозоров участника договора.",4,7,"both"],
	"oath":[3,"Присяга рода","Род входит в державу со своими семьями, знаком, главой и ополчением.",0,32,"either"],
	"convoy":[3,"Охрана каравана","Назначить отряд для охраны выбранного участка пути до конца срока.",2,13,"either"],
	"border":[3,"Рассудить спор о выпасе","Установить очерёдность выпаса двух родов. Спор решает общий бий или хан.",2,7,"both"],
	"join_war":[4,"Вступить в войну","Вступить на стороне партнёра в войну против выбранного противника.",0,24,"either"],
	"campaign":[4,"Совместный поход","Согласовать сбор войска у выбранного владения. Срок и отряд видны обеим сторонам.",2,19,"either"],
	"protect":[4,"Защищать переправу","Выделить отряд на срок договора. Он двигается к переправе и не получает других приказов.",1,14,"either"],
	"levy":[4,"Выделить ополчение","Передать отряд под временное командование партнёра. По окончании службы люди вернутся.",2,12,"either"],
	"mercenary":[4,"Военная служба за плату","Дружина вступает в войну против врага нанимателя. Аванс укажите строкой золота. Награда полагается за победу.",2,16,"either"],
	"objective":[4,"Изменить цель похода","Перенаправить уже участвующее войско на новую цель.",0,4,"either"],
	"proxy":[4,"Склонить к войне","Убедить другую сторону самой выступить против выбранной державы.",0,32,"either"],
	"mediate":[4,"Посредничество","Предложить примирение третьей стороне. Мир требует её согласия.",0,8,"either"],
	"embargo":[4,"Разорвать торговлю","Прекратить торговый договор с другим соседом.",0,19,"either"],
	"sever":[4,"Отказаться от союза","Потребовать разрыва с третьей стороной. Бывший союзник запомнит решение.",0,27,"either"],
	"land":[5,"Уступить округ","Город, деревни, гарнизон и рынок перейдут к другой стороне.",0,55,"either"],
	"vassal":[5,"Вассалитет","Младшая сторона платит дань и выставляет войска за защиту. Местные главы сохраняются.",0,38,"either"],
	"autonomy":[5,"Гарантия самостоятельности","Запретить поглощение вассала, сохранить управление и право выбирать стоянки.",0,8,"either"],
	"liberty":[5,"Независимость","Освободить зависимую сторону и прекратить дань.",0,30,"either"],
	"patron":[5,"Сменить покровителя","Просить защиты другого хана. Прежний правитель теряет подати и доверие.",0,25,"either"],
	"support_exit":[5,"Поддержка независимости","Помочь другой стороне добиться выхода из-под власти покровителя.",4,16,"either"],
	"annex":[5,"Присоединение","Передать владение и войска после победы или при согласии вассала.",0,55,"either"],
	"unify":[5,"Объединение держав","Признать общую власть. Города и роды сохраняют своих глав.",0,66,"either"],
	"marriage":[6,"Династический брак","Выбрать, при каком дворе будет жить пара. Родство укрепляет союз и поддержку наследника.",0,16,"either"],
	"claim":[6,"Поддержать претендента","Поддержать на совете одного из допущенных к выборам султанов.",4,10,"either"],
	"renounce":[6,"Отказаться от притязаний","Прекратить поддержку прежнего кандидата на ханский титул.",0,15,"either"],
	"abdicate":[6,"Потребовать отречения","После поражения правителя добиться досрочной передачи власти преемнику.",0,55,"either"],
	"petition":[6,"Просить мира у хана","Глава города или рода просит правителя договориться с противником.",0,4,"one"],
	"powers":[6,"Расширить полномочия","Получить от хана право вести самостоятельную внешнюю торговлю и собирать подати.",0,15,"one"],
	"war":[7,"Объявить войну","Договоры между сторонами прекращаются. Союзники противника смогут вступить в войну.",0,0,"solo"],
	"revoke":[7,"Закрыть проход","Отозвать отдельное разрешение на проход. Оставшимся войскам даётся право выхода.",0,0,"solo"],
	"stop":[7,"Разорвать торговлю","Прекратить торговые поставки и пошлины.",0,0,"solo"],
	"end":[7,"Расторгнуть договор","Прекратить действие выбранного договора. За досрочный разрыв падает доверие.",0,0,"solo"],
	"leave":[7,"Выйти из объединения","Участники лишатся вашей поддержки. Возможна потеря доверия.",0,0,"solo"],
	"expel":[7,"Исключить участника","Передать вопрос на голосование остальных участников.",0,0,"solo"],
	"dissolve":[7,"Распустить объединение","Предложить участникам завершить союз.",0,0,"solo"],
	"upgrade":[7,"Преобразовать в военный союз","Поставить обязательную взаимную защиту на голосование.",0,0,"solo"],
	"vote_war":[7,"Предложить общую войну","По решению большинства выступят все участники военного союза.",0,0,"solo"],
	"envoy":[7,"Отправить послов","Установить контакт с местным главой. Видны стоимость и срок в пути.",0,0,"solo"]
}
const GOODS:=["gold","dues","reparations","cattle","famine","restitution","calves","horses","gear","grain","prisoner"]
const LIVESTOCK:=["cattle","horses","famine","restitution"]
const SOLDIERS:=["levy","call","campaign","protect","mercenary","convoy"]
const THIRD:=["join_war","proxy","coalition","mercenary","mediate","embargo","sever","petition","vote_war","call"]
const PEACE:=["peace","truce","all_peace"]
const BONDS:=["defence","military","coalition"]
const TRUCE:=["pact","truce","vassal","safe","defence","guarantee"]
const REFUSAL:=18
const JOINT:=["invite","join_league","expel","upgrade","dissolve","vote_war","all_peace"]
const RULE:=["defence","military","coalition","invite","join_league","expel","leave","dissolve","upgrade","vote_war","war","peace","all_peace","truce","pass","mutual","pact","guarantee","land","oath","join_war","proxy","sever","embargo","unify","vassal","autonomy","liberty","annex","support_exit","abdicate","renounce","revoke","call"]
const PERMANENT:=["vassal","autonomy","marriage","coalition","military","trade","unify","powers","oath"]
const MANDATORY:=["war","envoy","revoke","stop","end","leave","expel","dissolve","upgrade","vote_war"]
const MAX_LINES:=12
const BASE_FIELDS:=["kind","giver","taker","amount","term","site","unit"]
const OPTIONAL_FIELDS:={"gold":["on_arrival"],"vassal":["levy"],"marriage":["bride","groom","residence"],
	"border":["first"],"pasture":["delay"],"objective":["contract"]}
const NAMES:=["Айғаным","Күнсұлу","Жібек","Алтын","Шолпан","Жамал","Зере","Айсұлу"]
const GROOMS:=["Арман","Байжан","Ерлан","Болат","Данияр","Талас","Серік","Жолдас"]

static func label(kind: String) -> String:
	return KINDS[kind][1]

# The same herd supplies horses, relief and cattle. Count that stock at a
# common price when comparing what each side actually gives up in a swap.
static func goods_value(row: Dictionary) -> int:
	if row.kind in ["gold","dues","reparations"]: return row.amount*maxi(1,row.term)
	if row.kind=="prisoner": return ceili(row.amount*.2)
	return KINDS[row.kind][4]*row.amount

static func concession(d: Dictionary) -> int:
	var balance:=0
	for row: Dictionary in d.rows:
		if row.kind not in GOODS: return 0
		var cost:=goods_value(row)
		if row.kind in LIVESTOCK: cost=KINDS.cattle[4]*row.amount
		balance+=cost if row.giver==d.b else -cost
	return maxi(0,balance)

static func solo(kind: String) -> bool:
	return KINDS[kind][5]=="solo"

static func shared(kind: String) -> bool:
	return KINDS[kind][5]=="both"

static func pair(row: Dictionary,a: int,b: int) -> bool:
	return (row.giver==a and row.taker==b) or (row.giver==b and row.taker==a)

static func current(m: RefCounted,row: Dictionary) -> bool:
	return not row.has("end") and (row.until<0 or row.until>m.season)

static func contracts(m: RefCounted,a: int,b: int=-1,kinds: Array=[]) -> Array:
	var result: Array=[]
	for row: Dictionary in m.politics.ledger:
		if a not in [row.giver,row.taker] or (b>=0 and not pair(row,a,b)): continue
		if (not kinds or row.kind in kinds) and current(m,row): result.append(row)
	return result

static func has(m: RefCounted,a: int,b: int,kinds: Array) -> bool:
	for row: Dictionary in m.politics.ledger:
		if row.kind in kinds and pair(row,a,b) and current(m,row): return true
	return false

static func league(m: RefCounted,id: int) -> Dictionary:
	for union: Dictionary in m.politics.coalitions:
		if id in union.members: return union
	return {}

static func contacts(m: RefCounted,id: int) -> bool:
	if id in P.STATES and m.politics.owner(id)!=id: return false
	if id==6 or id in P.STATES: return true
	if id==10: return m.realm.clan.contact
	return id in P.Frontier.SEATS and (m.realm.lands.seats[id].known or m.politics.owner(id)!=id)

static func enemy(m: RefCounted,a: int,b: int) -> bool:
	var p: P=m.politics
	if p.owner(a)==p.owner(b): return false
	if p.war(a,b) or p.war(p.owner(a),p.owner(b)): return true
	if a==p.office or b==p.office:
		var other:=a if b==p.office else b
		if p.fighting(m,other): return true
		for site: int in p.domains(other):
			if p.fighting(m,site): return true
	return false

static func source(m: RefCounted,a: int) -> int:
	var p: P=m.politics
	if a in P.SEATS: return a
	if a==p.office: return m.realm.support()
	var seats:=p.domains(a)
	if p.local: seats.erase(p.office)
	return seats.front() if seats else -1

static func army(m: RefCounted,a: int) -> Array:
	var result: Array=[]
	if a==m.politics.office:
		for unit: Dictionary in m.forces.values():
			if unit.foreign or unit.id<=0 or unit.has("duty") or unit.has("loan") or unit.share<=0. or m.exit_only(unit.id): continue
			if not unit.plan.is_empty() or m.freight.assigned(unit.id): continue
			result.append(unit.id)
	else:
		for s: int in m.politics.domains(a) if a in P.STATES else [a]:
			if m.realm.controls(s) and (a!=s or m.politics.local): continue
			if m.station_share(s)<=0.: continue
			var rows: Array=m.stationed(s)
			for row: Dictionary in rows:
				if row.get("ready",0)<=m.season:
					result.append(-s)
					break
	return result

static func detachments(m: RefCounted,unit: int) -> Array:
	if unit==0: return []
	var rows: Array=m.forces.get(unit,{}).get("rows",[]) if unit>0 else m.stationed(-unit)
	var choices: Array=[]
	for row: Dictionary in rows:
		if row.get("ready",0)<=m.season: choices.append(row.id)
	# A visiting guard always leaves its own garrison under its own banner.
	if unit>0 and choices.size()>1 and choices.size()==rows.size(): choices.append(0)
	return choices

static func contingent(m: RefCounted,term: Dictionary) -> Array:
	if term.has("serving"): return m.forces.get(term.serving,{}).get("rows",[])
	var id: int=term.unit
	if id==0: return []
	var rows: Array=m.forces.get(id,{}).get("rows",[]) if id>0 else m.stationed(-id)
	var selected: int=term.get("squad",0)
	if selected: return P.Squads.chosen(rows,[selected],true)
	return rows if id>0 else rows.slice(0,1)

static func enlist(m: RefCounted,row: Dictionary) -> void:
	var ids:=detachments(m,row.unit)
	row.squad=ids.front() if ids else 0

static func company_label(m: RefCounted,term: Dictionary) -> String:
	var rows:=contingent(m,term)
	if not rows: return "Отряд недоступен"
	if rows.size()>1: return "Всё войско · %d бойцов"%P.Squads.amount(rows)
	return "%s №%d · %d из %d"%["Всадники" if rows[0].mounted else "Пехота",rows[0].id,rows[0].size_now,rows[0].full]

# Three adult relatives are available at each court, distinct from the
# sovereign and from the commanders in the officer roster.
static func spouse(row: Dictionary,bride: bool) -> String:
	var id: int=row.giver if bride else row.taker
	var pool:=NAMES if bride else GROOMS
	var index: int=row.get("bride" if bride else "groom",0)
	return pool[(id+index*3)%pool.size()]

static func heir(m: RefCounted,row: Dictionary) -> int:
	if m.politics.state not in [row.giver,row.taker]: return -1
	if row.has("heir"): return row.heir
	var choice: int=row.bride if row.giver==m.politics.state else row.groom
	return m.court.candidates[choice]

static func kin_support(m: RefCounted,row: Dictionary) -> int:
	return 5 if row.get("residence",row.taker)==m.politics.state else 3

static func wedding(m: RefCounted,row: Dictionary) -> String:
	var id:=heir(m,row)
	if id>=0 and id in m.court.candidates:
		return "В совете · %s +%d. Право на титул остаётся за султанами."%[m.court.princes[id].name,kin_support(m,row)]
	return "Родство сблизит оба двора. Права на землю и титул сохранятся."

static func next_id(m: RefCounted,a: int,b: int,kind: String) -> Array:
	var p: P=m.politics
	var ids: Array=[]
	if kind=="land":
		if a not in P.STATES or b not in P.STATES: return []
		for site: int in p.domains(a):
			if site in P.Frontier.Villages.CENTRES and not m.realm.lands.holds.has(site):
				if a!=p.office or m.realm.support(site)>=0: ids.append(site)
	elif kind=="border":
		ids=Arbitration.sites(m,a,b)
	elif kind=="pasture":
		for i in P.Homes.Grazing.COUNT:
			var landlord: int=P.Homes.Grazing.owners[i]
			if landlord==a or (landlord>=0 and p.owner(landlord)==a): ids.append(i)
	elif kind=="expel":
		for id: int in league(m,a).get("members",[]):
			if id!=a: ids.append(id)
	elif kind=="levy": ids=Service.POINTS.duplicate()
	elif kind=="protect": ids=[0]
	elif kind in ["campaign","objective","convoy"]:
		ids=[0,9,6]+World.CAPITALS+World.KIN
	elif kind=="claim": ids=m.court.candidates.duplicate()
	elif kind=="renounce":
		for row: Dictionary in contracts(m,a,b,["claim"]):
			if row.giver==a and row.site in m.court.candidates: ids.append(row.site)
	elif kind=="end":
		for row: Dictionary in contracts(m,a,b):
			if row.kind not in ["military","coalition","marriage","oath","unify","vassal","autonomy"]: ids.append(row.id)
	elif kind in THIRD:
		for id: int in P.ACTORS:
			if id in [a,b] or p.owner(id)!=id or id in [p.owner(a),p.owner(b)] or not contacts(m,id): continue
			if kind in ["join_war","call","petition","mercenary"] and not enemy(m,b,id): continue
			if kind=="call" and not support(m,b,a,id): continue
			if kind in ["join_war","vote_war","proxy","mercenary"] and (has(m,a,id,TRUCE) or id in league(m,a).get("members",[])): continue
			if kind=="join_war" and enemy(m,a,id): continue
			if kind=="vote_war" and not joint_target(m,league(m,a),id): continue
			if kind=="mediate" and not enemy(m,a,id): continue
			if kind=="embargo" and not has(m,a,id,["trade"]): continue
			if kind=="sever" and not has(m,a,id,BONDS): continue
			if kind in ["vote_war","proxy","coalition"] and (enemy(m,a,id) or id in league(m,a).get("members",[])): continue
			ids.append(id)
	return ids

static func make(m: RefCounted,kind: String,a: int,b: int) -> Dictionary:
	var n: int={"gold":8,"dues":3,"reparations":12,"cattle":5,"famine":5,"restitution":5,"pasture":8000,"prisoner":10}.get(kind,1)
	var ids:=next_id(m,a,b,kind)
	var units:=army(m,a) if kind in SOLDIERS else []
	var row:={"kind":kind,"giver":a,"taker":b,"amount":n,"term":KINDS[kind][3],"site":ids.front() if ids else -1,"unit":units.front() if units else 0}
	if kind in SOLDIERS: enlist(m,row)
	if kind in Service.TERMS: Service.prepare(row)
	if kind=="vassal":
		row.amount=3
		row.levy=2
	if kind=="gold": row.on_arrival=false
	if kind=="call": row.term=call_term(m,b,a)
	if kind=="objective":
		var assigned:=contracts(m,a,b,Service.TERMS)
		row.contract=assigned.front().id if assigned else -1
	if kind=="marriage": row.merge({"bride":0,"groom":0,"residence":b})
	if kind=="border":
		var kin:=Arbitration.parties(m,a,b)
		row.first=kin[0] if kin else -1
	return row

static func destination(m: RefCounted,row: Dictionary) -> String:
	var s: int=row.site
	if s<0: return ""
	if row.kind in ["pasture","border"]: return P.Homes.Grazing.names[s]
	if row.kind in ["claim","renounce"]: return m.court.princes[s].name
	if row.kind=="end":
		for other: Dictionary in m.politics.ledger:
			if other.id==s: return label(other.kind)
		return ""
	if s==0: return "Мост через Шу"
	if s==9: return "Ставка"
	return P.title(s)

static func through(turn: int) -> String:
	return "по %s %d"%[["весну","лето","осень","зиму"][turn%4],1465+floori(turn/4.)]

static func ends(m: RefCounted,row: Dictionary) -> int:
	if row.has("until"): return row.until
	var date: int=m.season+row.term+row.get("delay",0)
	if row.kind not in ["pass","migration","mutual","dues","tariff","pasture","respite"]: return date
	for old: Dictionary in contracts(m,row.giver,row.taker,[row.kind]):
		if row.kind=="pasture" and (old.unit!=row.unit or old.site!=row.site): continue
		if shared(row.kind) or old.giver==row.giver: date=maxi(date,old.until+row.term)
	return date

static func paid_now(m: RefCounted,row: Dictionary) -> bool:
	if row.kind=="gold" and row.get("on_arrival",false): return false
	return row.kind!="dues" or ends(m,row)==m.season+row.term

static func describe(m: RefCounted,row: Dictionary) -> String:
	var k: String=row.kind
	var parts:=PackedStringArray([label(k)])
	if k=="tariff": parts.append("%d за сезон"%row.amount)
	if k=="vassal":
		parts.append("дань %d за сезон"%row.amount)
		parts.append("ополчение на %d сез."%row.levy if row.levy else "без ополчения")
	if k=="border" and row.has("first"): parts.append("первым "+P.title(row.first))
	if k in GOODS:
		parts.append("%d голов"%(row.amount*100) if k in LIVESTOCK or k=="calves" else str(row.amount))
	if k=="marriage":
		parts.append("%s и %s · двор %s"%[spouse(row,true),spouse(row,false),P.title(row.residence)])
	if k=="pasture": parts.append("до %d голов"%row.amount)
	if row.has("drive"): parts.append("стадо рода %s · %s"%[P.title(row.drive),m.calendar(row.until-1).to_lower()])
	if k=="gold" and row.get("on_arrival",false): parts.append("при размещении стада")
	if k=="pasture" and row.has("payment"): parts.append("%d за размещение · "%row.payment+("внесено" if row.has("paid") else "ожидается"))
	if k=="objective": parts.append("договор №%d"%row.contract)
	if k in Service.TERMS and row.has("objective"): parts.append("новая цель · "+Service.name_at(row.objective))
	var site:=destination(m,row)
	if site: parts.append(site)
	if k in SOLDIERS and row.has("squad"):
		var tag: String="отряд №%d"%row.squad if row.squad else "войско №%d"%row.unit
		parts.append(tag)
	elif row.unit>0: parts.append("войско №%d"%row.unit)
	if row.unit<0: parts.append("стадо Бозтау" if k=="pasture" else P.title(-row.unit))
	if row.term:
		parts.append(through(ends(m,row)-1))
	return " · ".join(parts)

static func changes_hands(m: RefCounted,row: Dictionary) -> Array:
	if row.kind=="unify": return m.politics.domains(row.giver)
	return [row.site] if row.kind=="land" else [row.giver]

static func superseded(m: RefCounted,row: Dictionary) -> Array:
	var affected:=changes_hands(m,row)
	var list: Array=[]
	for agreement: Dictionary in m.politics.ledger:
		if not current(m,agreement) or agreement.kind=="unify": continue
		if agreement.get("market",-1) in affected or agreement.get("drive",-1) in affected or agreement.giver in affected or agreement.taker in affected:
			list.append(agreement)
		elif row.kind=="unify" and (agreement.giver in [row.giver,row.taker] or agreement.taker in [row.giver,row.taker]):
			list.append(agreement)
	return list

static func obsolete_ballot(vote: Dictionary,id: int) -> bool:
	return id in vote.members or id in [vote.row.giver,vote.row.taker,vote.row.site]

static func separate_wars(m: RefCounted,id: int) -> Array:
	var foes: Array=[]
	for actor: int in P.ACTORS:
		if m.politics.war(id,actor): foes.append(actor)
	return foes

static func succession_summary(m: RefCounted,row: Dictionary) -> String:
	var p: P=m.politics
	var lines:=PackedStringArray()
	var affected:=changes_hands(m,row)
	if row.kind=="unify":
		lines.append("Общий престол · %s, %s. Вы продолжите за этого хана. Условия победы сохраняются."%[P.title(row.taker),p.leader(m,row.taker)])
		lines.append("Обе казны и запасы соединяются. Местные главы остаются. Отдельные соглашения дворов прекращаются.")
	for id: int in affected:
		var total: int=P.Squads.amount(m.stationed(id))
		var residents: int=m.realm.population[id]
		lines.append("%s → %s · жителей %d, скота %d, охрана %d"%[P.title(id),P.title(row.taker),residents,m.realm.livestock[id],total])
		if id in P.Frontier.Villages.CENTRES:
			var estimate: Dictionary=m.Economy.household(m,id,-1,[],m.realm.livestock[id])
			lines.append("Деревни · %s и %s. За сезон · налог %d, ремесло %d, рынок %d."%[P.Frontier.Villages.names[id+1],P.Frontier.Villages.names[id+2],estimate.taxes,estimate.crafts,estimate.market])
			if estimate.get("cut",0): lines.append(P.Frontier.Villages.loss(id,estimate.cut)+".")
		var policy: String="Глава %s остаётся. Стройки и охрана остаются на месте."%p.leader(m,id)
		if row.kind=="annex" and occupied(m,id):
			policy="Подчинение силой. Лояльность снизится, уцелевшая охрана города вернётся к семьям." if not P.tribe(id) else "Подчинение силой. Род может восстать."
		lines.append(policy)
		if row.kind in ["oath","annex"]:
			var group:=league(m,id)
			if group:
				lines.append("Выход из объединения · "+P.title(id)+". "+("Объединение распадётся." if group.members.size()==2 else "Остальные участники сохранят союз."))
			for vote: Dictionary in p.votes:
				if obsolete_ballot(vote,id): lines.append("Отменяется голосование · "+label(vote.row.kind))
			for foe: int in separate_wars(m,id):
				var enemy_title:=P.title(foe) if contacts(m,foe) else "неизвестная сторона"
				lines.append("Завершится отдельная война · %s и %s. Войны державы сохраняются."%[P.title(id),enemy_title])
	for agreement: Dictionary in superseded(m,row):
		lines.append("Прекращается · "+label(agreement.kind)+" · "+P.title(agreement.giver)+" и "+P.title(agreement.taker))
	return "\n".join(lines)

static func known_war(m: RefCounted,a: int) -> bool:
	for other: int in P.ACTORS:
		if other!=a and enemy(m,a,other): return true
	return false

static func occupied(m: RefCounted,id: int) -> bool:
	if id==6: return m.realm.occupied
	if id==10: return m.realm.clan.defeated
	if id in P.STATES:
		for s: int in m.politics.domains(id):
			if occupied(m,s): return true
		return false
	return m.realm.lands.seats[id].occupied

static func owned_market(m: RefCounted,id: int) -> int:
	if id in P.SEATS: return id
	for s: int in m.politics.domains(id):
		if s in World.CAPITALS and s!=m.politics.office: return s
	return -1

# A state negotiates the agreement, its market handles the delivery.
# Old campaigns can have a local route without a signed diplomatic entry.
static func trade_partner(m: RefCounted,market: int) -> int:
	var office: int=m.politics.office
	for row: Dictionary in contracts(m,office,-1,["trade"]):
		var partner: int=row.taker if row.giver==office else row.giver
		if row.get("market",owned_market(m,partner))==market: return partner
	return market

static func open_route(m: RefCounted,market: int) -> bool:
	if market==6: return m.accords.trade
	return market in P.Frontier.SEATS and m.realm.lands.seats[market].trade

static func availability(m: RefCounted,k: String,a: int,b: int,beneficiary: int=0) -> String:
	var p: P=m.politics
	if a==b or a not in P.ACTORS or b not in P.ACTORS or k not in KINDS: return "Нужен другой собеседник"
	if k=="envoy":
		if a!=p.office or contacts(m,b): return "Посольство уже открыто"
		return m.realm.clan.error(m,"meet") if b==10 else m.realm.lands.error(m,b,"envoy")
	if not contacts(m,b) or not contacts(m,a): return "Сначала отправьте послов"
	if k in RULE and (p.owner(a)!=a or p.owner(b)!=b): return "Решает правитель державы"
	var hostile:=enemy(m,a,b)
	var group:=league(m,a)
	var other:=league(m,b)
	var allied:=has(m,a,b,BONDS)
	if hostile and k not in PEACE+GOODS+["withdraw","annex","land","vassal","abdicate","safe","end","autonomy"]: return "Сначала заключите мир"
	if not hostile and k in PEACE+["reparations","withdraw"]: return "Стороны в мире"
	if k in BONDS and (allied or group or other) and k!="defence": return "Уже есть объединение"
	if k in BONDS+["pact","marriage","guarantee","safe","autonomy","support_exit","powers","vassal","border"] and has(m,a,b,[k]): return "Договор уже действует"
	if k in ["pass","migration","pasture","dues","mutual","respite","tariff"]:
		for old: Dictionary in contracts(m,a,b,[k]):
			if k=="pasture" and old.unit!=beneficiary: continue
			if (old.giver==a or shared(k)) and old.until>m.season+1: return "Договор можно продлить в последний сезон"
	if k in SOLDIERS and not army(m,a): return "Нет свободного отряда"
	if k in THIRD+["land","pasture","end","expel"] and next_id(m,a,b,k).is_empty(): return "Нет подходящей цели"
	match k:
		"war":
			if hostile or p.owner(a)==p.owner(b): return "Война невозможна"
			if allied or has(m,a,b,TRUCE) or (group and b in group.members): return "Сначала расторгните соглашение"
		"defence":
			if allied or (6 in [a,b] and p.office in [a,b] and m.accords.allied(m.season)): return "Есть обязательство защиты"
		"invite":
			if not group or other: return "Нужен свободный кандидат"
			if not eligible_member(m,group,b): return "Кандидат враждует с союзником или стал зависимым"
		"join_league":
			if not other or group: return "Нет открытого объединения"
			if not eligible_member(m,other,a): return "Сначала нужен мир со всеми участниками"
		"expel","upgrade","dissolve","vote_war","leave":
			if not group or b not in group.members: return "Нужен участник объединения"
			if k=="upgrade" and group.military: return "Военный союз уже действует"
			if k=="vote_war" and not group.military: return "Коалиция не обязывает воевать"
			if k=="expel" and group.members.size()<3: return "Можно выйти из объединения"
		"all_peace":
			if not group: return "Нет общей войны"
		"call":
			if not attacked(m,b): return "Союзник защищает только при нападении"
			if has(m,a,b,["call"]): return "Помощь уже в пути"
		"mercenary","mediate":
			if p.owner(a)!=a or p.owner(b)!=b: return "Решает правитель державы"
		"trade":
			if trading(m,a,b): return "Торговля уже открыта"
			if 10 in [a,b]: return "Для Бозтау доступен обмен скотом"
			if p.office in [a,b]:
				var port:=owned_market(m,b if a==p.office else a)
				if port<0 or m.realm.controls(port) or occupied(m,port): return "Нужен свободный чужой рынок"
				if open_route(m,port): return "Путь уже открыт · "+P.title(trade_partner(m,port))
			if p.local and P.tribe(p.office) and not p.mandate.autonomy and p.office in [a,b]: return "Нужно полномочие хана"
		"stop","tariff":
			if not trading(m,a,b): return "Нужен торговый договор"
		"pass","mutual","migration":
			if k!="migration" and (allied or has(m,a,b,["vassal","mutual"])): return "Право дано действующим договором"
			if k=="pass" and a==6 and b==p.office and m.accords.remaining(m.season)>1: return "Проход уже действует"
		"revoke":
			if not has(m,a,b,["pass","mutual","migration"]) and not (b==6 and m.passage and not m.accords.allied(m.season)): return "Нет отдельного договора прохода"
		"pasture":
			var paid_until: int=m.realm.clan.winter_until if beneficiary==-10 else m.realm.grazing_until
			if a==6 and paid_until>m.season+1: return "Зимовка уже оплачена"
			if beneficiary==-10 and (a!=6 or b!=p.office or (not m.realm.clan.joined and m.realm.clan.protection<=m.season)): return "Бозтау не под вашей защитой"
			if a in World.KIN and b==p.office and m.realm.lands.seats[a].lease>m.season+1: return "Выпас уже разрешён"
		"oath":
			if not P.tribe(a) or b not in P.STATES: return "Род присягает хану"
			if a==10 and m.realm.clan.joined: return "Бозтау уже в ханстве"
		"annex":
			if b not in P.STATES or a not in P.SEATS: return "Нужно самостоятельное владение"
			if has(m,a,b,["autonomy"]): return "Дана гарантия самостоятельности"
			if not occupied(m,a) and not has(m,a,b,["vassal"]):
				if a!=6 or b!=p.office or not m.accords.trade or m.accords.deliveries<4 or m.accords.standing<85 or m.realm.authority<60:
					return "Нужны победа, вассалитет или приглашение совета"
		"unify":
			if a not in P.STATES or b not in P.STATES or not p.domains(a) or p.office not in [a,b]: return "Нужны две самостоятельные державы"
			if contracts(m,a,-1,["autonomy"]) or contracts(m,b,-1,["autonomy"]): return "Гарантирована самостоятельность"
			if known_war(m,a) or known_war(m,b): return "Сначала завершите войны обеих держав"
			if group or other or p.votes: return "Сначала завершите голосования и выйдите из объединений"
			if m.court.pending: return "Совет ещё выбирает хана"
		"autonomy":
			if a not in P.STATES: return "Гарантию предоставляет держава"
			for old: Dictionary in contracts(m,a,b,["vassal"]):
				if old.taker!=a: return "Гарантию даёт покровитель"
		"vassal":
			if b not in P.STATES: return "Покровителем может стать держава"
			if contracts(m,a,-1,["vassal"]): return "Вассальное обязательство уже действует"
			if a==6 and m.accords.status==m.Treaties.VASSAL: return "У города уже есть покровитель"
			for old: Dictionary in contracts(m,b,-1,["vassal"]):
				if old.giver==b: return "Вассал не может быть покровителем"
		"liberty":
			if not has(m,a,b,["vassal"]) and not (6 in [a,b] and p.office in [a,b] and m.accords.status==m.Treaties.VASSAL): return "Нет вассальной зависимости"
		"support_exit":
			if contracts(m,b,-1,["vassal"]).is_empty(): return "Нужен вассал"
		"patron":
			if a!=p.office or not p.local or b not in P.STATES or b==p.state: return "Нужен другой покровитель"
		"claim","renounce":
			if b!=p.state: return "Предмет решает ханский совет"
			if k=="claim" and has(m,a,b,["claim"]): return "Поддержка уже обещана"
			if not next_id(m,a,b,k): return "Нет поддержанного претендента"
		"abdicate":
			if a not in P.STATES or not occupied(m,a): return "Только после поражения державы"
		"petition","powers":
			if not p.local or a!=p.office or b!=p.state: return "Просьба к своему правителю"
			if k=="powers" and p.mandate.autonomy: return "Полномочия уже даны"
		"respite":
			if a not in P.STATES or p.owner(b)!=a: return "Отсрочку даёт свой хан"
		"border":
			var kin:=Arbitration.parties(m,a,b)
			if kin.size()!=2: return "Нужны два рода одной державы в одном крае"
			for id: int in kin:
				if Arbitration.award(m,id): return "Очередь выпаса уже определена"
			if not Arbitration.sites(m,a,b): return "Нет общего луга"
		"withdraw":
			if not occupied(m,b) and m.Occupation.held_by(m.realm.lands,a)<0: return "Нет осады"
		"objective":
			if contracts(m,a,b,["campaign","mercenary","convoy"]).is_empty(): return "Нет совместного похода"
		"prisoner":
			if (m.realm.prisoners if a==p.office else p.goods[a].prisoner)<=0: return "Нет пленных"
		"grain","gear":
			if not p.goods[a][k]: return "Запас исчерпан"
		"marriage":
			if not contracts(m,a,-1,["marriage"]).is_empty() or not contracts(m,b,-1,["marriage"]).is_empty(): return "Семья уже связана браком"
		"cattle","horses","famine","calves","restitution":
			if source(m,a)<0 or source(m,b)<0: return "Нужен двор со стадом"
			if k!="calves" and m.realm.livestock[source(m,a)]<100: return "Нужно хотя бы 100 голов"
	return ""

static func trading(m: RefCounted,a: int,b: int) -> bool:
	if has(m,a,b,["trade"]): return true
	if m.politics.office not in [a,b]: return false
	var id:=b if a==m.politics.office else a
	return open_route(m,id) and trade_partner(m,id)==id

static func protected_by(m: RefCounted,victim: int,ally: int) -> bool:
	if has(m,victim,ally,["defence"]): return true
	var g:=league(m,victim)
	if g and g.military and ally in g.members: return true
	if ally==6 and victim==m.politics.office and m.accords.allied(m.season) and not has(m,ally,victim,["vassal"]): return true
	for row: Dictionary in contracts(m,ally,victim,["guarantee","vassal"]):
		if row.kind=="guarantee" and row.giver==ally: return true
		if row.kind=="vassal" and (row.giver==victim or row.levy>0): return true
	return false

static func call_term(m: RefCounted,victim: int,ally: int) -> int:
	for old: Dictionary in contracts(m,victim,ally,["vassal"]):
		if old.giver==ally and old.levy: return old.levy
	return KINDS.call[3]

static func akqala_tribute(m: RefCounted) -> int:
	if m.accords.status==m.Treaties.VASSAL:
		for old: Dictionary in contracts(m,6,m.politics.office,["vassal"]):
			if old.giver==6: return old.amount
	return m.accords.PAYMENTS[m.accords.status]

static func eligible_member(m: RefCounted,group: Dictionary,candidate: int) -> bool:
	if not group or m.politics.owner(candidate)!=candidate or league(m,candidate): return false
	for member: int in group.members:
		if enemy(m,member,candidate): return false
	return true

static func joint_target(m: RefCounted,group: Dictionary,foe: int) -> bool:
	if not group or foe in group.members or m.politics.owner(foe)!=foe: return false
	for member: int in group.members:
		if m.politics.owner(member)!=member or has(m,member,foe,TRUCE): return false
	return true

static func pending_issue(m: RefCounted,row: Dictionary) -> bool:
	var group:=league(m,row.taker if row.kind=="join_league" else row.giver)
	if not group: return false
	for ballot: Dictionary in m.politics.votes:
		if ballot.league!=group.id: continue
		var other: Dictionary=ballot.row
		if row.kind in ["invite","join_league"] and other.kind in ["invite","join_league"]:
			var candidate: int=row.taker if row.kind=="invite" else row.giver
			if candidate==(other.taker if other.kind=="invite" else other.giver): return true
		elif row.kind==other.kind and row.site==other.site and (row.kind!="all_peace" or row.taker==other.taker):
			return true
	return false

static func invaded(m: RefCounted,victim: int,attacker: int) -> bool:
	if not enemy(m,victim,attacker): return false
	if m.politics.attackers.get(P.key(victim,attacker),false): return true
	# In a recorded war with no direct attacker, our army intervened
	# for another party. A local patrol at the camp cannot create a call.
	return victim==m.politics.office and attacker==6 and m.realm.under_attack and not m.politics.war(victim,6)

# No backing, discretionary help from the coalition, or an obligation.
# A defensive intervention never grants the aggressor a new right to call.
static func support(m: RefCounted,victim: int,ally: int,attacker: int) -> int:
	if victim==ally or attacker in [victim,ally] or not invaded(m,victim,attacker): return 0
	if enemy(m,victim,ally) or has(m,ally,attacker,TRUCE): return 0
	if attacker in league(m,ally).get("members",[]): return 0
	if protected_by(m,victim,ally): return 2
	var g:=league(m,victim)
	return 1 if g and g.against==attacker and ally in g.members else 0

static func call_key(victim: int,ally: int,foe: int) -> String:
	return "защита/%d/%d/%d"%[victim,ally,foe]

static func attacked(m: RefCounted,victim: int) -> bool:
	for other: int in P.ACTORS:
		if invaded(m,victim,other): return true
	return false

static func proposal_row(row: Variant) -> bool:
	if not legal_row(row): return false
	# Ledger effects (payment status, heir, target, bonus, deadline...) can
	# only be created at signature. They never travel with the draft.
	for key: Variant in row:
		if key in BASE_FIELDS or key in OPTIONAL_FIELDS.get(row.kind,[]): continue
		if row.kind in SOLDIERS and key=="squad": continue
		if row.kind in Service.TERMS and key in ["muster","supplier","reward","spoils"]: continue
		return false
	if row.term>(10 if row.kind=="migration" else 4): return false
	if row.kind=="pasture" and row.site==2 and row.term>2: return false
	if row.kind not in THIRD+["expel","land","border","pasture","end","campaign","convoy","levy","protect","objective","claim","renounce"] and row.site!=-1: return false
	return true

static func legal_row(row: Variant) -> bool:
	if not row is Dictionary or not row.get("kind") is String or row.kind not in KINDS: return false
	for k: String in ["giver","taker","term","amount","site","unit"]:
		if not row.get(k) is int: return false
	if row.giver not in P.ACTORS or row.taker not in P.ACTORS or row.giver==row.taker: return false
	if row.term<0 or row.term>12 or bool(row.term)!=bool(KINDS[row.kind][3]): return false
	if row.amount<=0 or row.amount>1000000: return false
	if row.kind=="tariff" and row.amount>3: return false
	if row.has("on_arrival") and (row.kind!="gold" or not row.on_arrival is bool): return false
	if row.has("payment") and (row.kind!="pasture" or not row.payment is int or row.payment<1 or row.payment>1000000): return false
	if row.has("delay") and (row.kind!="pasture" or row.unit!=-10 or not row.delay is int or row.delay<0 or row.delay>8): return false
	if row.has("drive"):
		if row.kind!="pasture" or row.drive not in World.KIN or row.taker not in P.STATES: return false
		if row.term!=4 or row.site<3 or not P.Homes.Grazing.shelter(row.site) or P.Homes.Grazing.owners[row.site]!=row.giver: return false
		if row.amount>7000 or row.has("payment") or row.has("delay"): return false
	if row.has("paid") and (not row.has("payment") or not row.paid is int): return false
	if row.kind=="vassal" and (row.amount>12 or not row.get("levy") is int or row.levy<0 or row.levy>4): return false
	if row.kind=="marriage":
		if row.get("bride") not in [0,1,2] or row.get("groom") not in [0,1,2]: return false
		if row.get("residence") not in [row.giver,row.taker]: return false
		if row.has("heir") and (not row.heir is int or row.heir<0 or row.get("branch") not in [0,1]): return false
	if row.kind in ["claim","renounce"] and row.site<0: return false
	if row.kind in SOLDIERS:
		if not row.get("squad",0) is int or row.get("squad",0)<0 or row.get("squad",0)>100000000: return false
		if row.unit==0 or (row.unit<0 and -row.unit not in P.SEATS): return false
	if row.kind in Service.TERMS and not Service.valid(row): return false
	if row.kind=="objective" and (not row.get("contract") is int or row.contract<1): return false
	if row.kind not in SOLDIERS and row.unit!=0 and not (row.kind=="pasture" and row.site==2 and row.giver==6 and row.unit==-10): return false
	if row.kind=="border":
		if row.get("first") not in World.KIN or row.term<2: return false
		if row.has("second") and (row.second not in World.KIN or row.second==row.first or not row.get("judge") is String): return false
	if row.kind in ["pasture","border"]: return row.site>=0 and row.site<P.Homes.Grazing.COUNT
	if row.kind=="land": return row.site in P.Frontier.Villages.CENTRES and row.giver in P.STATES and row.taker in P.STATES
	if row.kind=="end": return row.site>0
	if row.kind in THIRD or row.kind=="expel": return row.site in P.ACTORS and row.site!=row.giver and (row.kind=="expel" or row.site!=row.taker)
	if row.kind in ["campaign","convoy","levy","protect","objective"]: return row.site in [0,9] or row.site in P.SEATS
	return true
