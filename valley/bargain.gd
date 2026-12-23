extends RefCounted
## Both figures stay at their seat through counteroffers and review. Only
## submit() and a confirmed decline are allowed to call mutating rules.
const M=preload("res://valley/march.gd")
const P=M.Sovereignty
const N=M.Negotiations
const T=N.T
const S=preload("res://valley/diplomatic_status.gd")
const Faces=preload("res://valley/dignitaries.gd")
const Banner=preload("res://valley/banner.gd")
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
const RIGHT=HORIZONTAL_ALIGNMENT_RIGHT
const HEADINGS:=["Предлагаем","Просим взамен","Общие условия","Решения"]
const OWN:=0
const WANT:=1
const SHARED:=2
const SOLO:=3
const REQUIRES_PAIR:=["reparations","mercenary","autonomy","pasture"]
const ENDINGS:={"signed":"Договор заключён","refused":"Предложение отклонено","declined":"Вы отказали",
	"vote":"Вопрос передан на голосование","war":"Ультиматум отвергнут. Война","action":"Решение вступило в силу"}
const DANGER:=["war","revoke","end","stop","leave","vote_war","dissolve","annex","expel","abdicate"]
enum { DESK, GROUPS, EDIT, COMPARE, CONFIRM, RECEIPT, DECLINE }
var owner: Control
var game: Node
var m: M
var p: P:
	get: return m.politics
var panel: Panel
var center: Control
var d: Dictionary={}
var incoming: Dictionary={}
var quote: Dictionary={}
var ticket: Dictionary={}
var result: Dictionary={}
var alternative: Dictionary={}
var stage:=DESK
var column:=0
var group:=-1
var item:=-1
var service_details:=false
var edited: Dictionary={}
var note:=""
var quiet:=false
var submitted:=false
var values: Dictionary={}
var finance: Label
var receipt: Label
var stamp: Button
var response: Label
var number: LineEdit
var types: Dictionary={}

func setup(parent: Control) -> void:
	owner=parent
	game=owner.game
	m=owner.m

func reset() -> void:
	stage=DESK
	d={}
	incoming={}
	quote={}
	ticket={}
	result={}
	alternative={}
	edited={}
	submitted=false
	item=-1
	group=-1
	column=0
	quiet=false
	note=""

func begin(draft: Dictionary,received: bool) -> void:
	reset()
	d=draft.duplicate(true)
	if received: incoming=d.duplicate(true)
	if d.rows.size()==1 and T.solo(d.rows[0].kind):
		ticket=N.review(m,d)
		if not ticket.error: stage=CONFIRM

func back() -> void:
	match stage:
		EDIT: goto(GROUPS if item<0 else DESK)
		GROUPS,CONFIRM,COMPARE,DECLINE: goto(DESK)
		_: owner.finish()

func goto(where: int,message: String="") -> void:
	stage=where
	note=message
	owner.render()

func review() -> void:
	ticket=N.review(m,d)
	if ticket.error:
		goto(DESK,ticket.error)
		return
	goto(CONFIRM)

func submit() -> void:
	if stage!=CONFIRM or submitted or not ticket.has("draft"): return
	submitted=true
	var before:=p.attitude(d.b,d.a)
	result=N.send(m,ticket)
	result.before=before
	result.after=p.attitude(d.b,d.a)
	if result.status in ["stale","invalid","duplicate"]:
		submitted=false
		ticket.clear()
		goto(DESK,"Условия изменились. "+result.text)
		return
	if result.status=="counter":
		submitted=false
		alternative=result.draft
		goto(COMPARE)
		return
	game.sounds.play("danger" if result.status in ["refused","war"] or d.rows[0].kind=="war" else "accord")
	game.columns.refresh()
	m.generation+=1
	goto(RECEIPT)

func decline() -> void:
	if not incoming or stage!=DECLINE: return
	var loss:=N.C.refusal_cost(m,incoming)
	N.dismiss(m,incoming)
	result={"status":"declined","text":"Условия не вступили в силу. Письмо закрыто."}
	if loss: result.text+="\nДоверие собеседника −%d."%loss
	submitted=true
	goto(RECEIPT)

func compare() -> void:
	alternative=N.counter(m,d)
	if alternative: goto(COMPARE)
	else: goto(DESK,"Стороны пока не нашли подходящий обмен.")

func adopt() -> void:
	d=alternative.duplicate(true)
	alternative={}
	ticket={}
	goto(DESK,"Новые условия внесены в черновик. Проверьте их перед подписью.")

func clear_seal() -> void:
	d.by=d.a
	d.seal=""
	ticket={}

func threat() -> void:
	clear_seal()
	d.threat=not d.threat
	goto(DESK)

func hush() -> void:
	quiet=not quiet
	owner.render()

func draw(host: Panel) -> void:
	panel=host
	quote=N.rate(m,d) if stage!=RECEIPT else {}
	var title: String=["Переговоры",HEADINGS[column],"Условия обмена","Встречное предложение","Проверка условий","Итог встречи","Отклонить предложение?"][stage]
	game.label(panel,title,27,13,521,53,27,game.MILK,game.bold)
	game.label(panel,m.date(),558,16,230,45,18,game.GOLD,game.strong,CENTER)
	game.button(panel,"Реплики" if quiet else "Пропустить реплики",798,18,197,42,hush,"","flat","Скрыть или вернуть разговор, не меняя решения").name="SkipSpeech"
	if stage!=RECEIPT:
		game.button(panel,"Карта связей",1005,18,184,42,owner.show_links,"map","flat").name="InspectMap"
	game.button(panel,"Назад" if stage!=RECEIPT else "Готово",1199,18,160,42,back,"","flat","Esc").name="TalkBack"
	game.ornament(panel,24,79,1336)
	leader(d.a,false)
	leader(d.b,true)
	center=Control.new()
	game.place(center,panel,295,96,794,690)
	match stage:
		DESK: desk()
		GROUPS: catalogue()
		EDIT: editor()
		COMPARE: comparison()
		CONFIRM: verification()
		RECEIPT: outcome()
		DECLINE: refusal()
	if stage in [EDIT,COMPARE,CONFIRM,RECEIPT,DECLINE]: game.glossary.card(center)

func leader(id: int,right: bool) -> void:
	var x:=1103 if right else 22
	var nation:=p.owner(id)
	var accent:=Color(P.NATIONS[nation].colour) if nation in P.STATES else Color("79512b")
	var card: Panel=game.panel(panel,x,96,259,690,game.DEEP.lerp(accent,.16),game.LINE,6)
	game.art(card,game.BADGE,18,106,223,223,Color(1.,.87,.57,.11))
	Banner.flag(game,card,nation,205 if right else 13,6,40,66)
	var pose:=""
	if stage==RECEIPT:
		if result.status=="signed": pose=Faces.ACCEPT
		if result.status in ["war","refused"] and right: pose=Faces.REFUSE
		if result.status=="declined" and not right: pose=Faces.REFUSE
		if result.status=="action" and not right and d.rows[0].kind in DANGER: pose=Faces.REFUSE
	Faces.figure(game,card,id,10,12,239,449,right,pose)
	game.ornament(card,23,473,213)
	game.label(card,p.leader(m,id),5,480,249,36,23,game.MILK,game.bold,CENTER)
	game.label(card,P.rank_of(id)+"   ·   "+P.title(id),4,516,251,27,15,game.GOLD,game.strong,CENTER)
	var comment: Panel=game.panel(card,11,555,237,123,Color("0a191be1"),game.DIM,5)
	comment.visible=not quiet
	var text: Label=game.label(comment,reply(right),9,5,219,114,16,game.TEXT,game.serif,CENTER)
	text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	text.name="Speech"

func muster_reply(right: bool) -> String:
	var offer: Dictionary=incoming if stage==DECLINE or result.get("status")=="declined" else d
	for term: Dictionary in offer.rows:
		if term.kind not in ["call","levy"]: continue
		var lender: bool=term.giver==(d.b if right else d.a)
		if stage==RECEIPT:
			if result.status=="signed":
				return "Позову старших. Пусть знают, под чьим знаменем им служить." if lender else "Встречу отряд у места сбора. Когда придёт срок, отпущу людей домой."
			if result.status in ["refused","declined"]:
				return "Мне нужны эти люди дома." if lender else "Тогда придётся искать помощь в другом месте."
		if stage==DECLINE: return "Нельзя оставить своих без охраны." if lender else "Скажите прямо, ждать ли нам подмоги?"
		if stage in [DESK,GROUPS,EDIT]:
			if incoming and not quote.get("firm",false):
				return "Посмотрите на мои условия. Столько стоит служба моих людей." if lender else "Что изменилось со дня моего письма?"
			if lender: return "Кого оставить в охране, если отряд уйдёт с вами?"
			return "На нас напали. Пришлите людей, пока враг не подошёл к ставке." if term.kind=="call" else "Собираю войско. Сколько бойцов вы можете выставить?"
	return ""

func reply(right: bool) -> String:
	var service:=muster_reply(right)
	if service: return service
	if stage==RECEIPT:
		for row: Dictionary in d.rows:
			var k: String=row.kind
			if result.status=="signed":
				if k=="pasture": return "Ведите обоз. Я пошлю к лугу проводника." if row.giver==(d.b if right else d.a) else "Условились. Семьям будет где поставить юрты."
				if k=="trade": return "Наши купцы уже собирают тюки." if right else "Пусть первый караван отправляется в путь."
				if k in T.BONDS: return "Пусть соседи знают о нашем союзе." if right else "Я пошлю гонцов. О наших обязательствах узнают все."
				if k=="marriage": return "Я позову старейшин на свадьбу." if right else "Пусть новый дом крепнет с каждым годом."
				if k in T.PEACE: return "Моя стража пропустит ваших послов." if right else "Пусть люди возвращаются к семьям."
				if k=="border": return "Мои люди знают свою очередь." if right else "Передайте пастухам, когда вести стада."
			if result.status=="refused" and k=="pasture": return "На этих условиях я не пущу чужие стада на луг." if row.giver==(d.b if right else d.a) else "Тогда придётся искать другую стоянку."
		match result.status:
			"signed": return "Моя печать рядом с вашей. Пусть свидетели запомнят наш уговор." if right else "Пошлём гонцов. Пусть в стане знают, что мы обещали."
			"declined","refused": return "Вернёмся к разговору в другой сезон." if right else "Сегодня мы не договорились. Дорога к нашему порогу открыта."
			"war": return "Мои всадники уже в седле." if right else "Теперь спор решит войско."
			"vote": return "У всех участников есть голос." if right else "Пусть каждый скажет своё слово."
			_: return "Ваше решение мне ясно." if right else "Пусть гонцы передадут мой приказ."
	if stage==COMPARE:
		if alternative.get("rows",[]).any(func(row: Dictionary) -> bool: return row.kind=="protect" and row.term==2):
			return "Оставьте стражу ещё на сезон. Тогда договоримся." if right else "Прикинем, сколько людей останется при семьях."
		return "Вот мои условия. Здесь я поставлю печать." if right else "Посмотрим, что вы просите взамен."
	if stage==CONFIRM:
		if ticket.single: return "Говорите. Я передам ваше решение." if right else "Пусть всё будет сказано при свидетелях."
		return "Перечтём договор при свидетелях." if right else "Сверим имена, плату и сроки."
	if stage==DECLINE: return "Что передать моим людям?" if right else "Не стану обещать того, что не смогу исполнить."
	if incoming and quote.get("firm",false): return "Мои условия перед вами. Ответ нужен до конца сезона." if right else "Ваше письмо у меня. Обсудим детали."
	if T.enemy(m,d.a,d.b): return "Мои люди помнят потери. Чем вы готовы заплатить за тишину?" if right else "Пока мы говорим, пусть копья останутся у входа."
	if d.threat: return "Угроза дорого обойдётся нам обоим." if right else "Примите условия, иначе я двину войско."
	for row: Dictionary in d.rows:
		if row.kind=="pasture":
			if row.giver==d.a: return "Наши семьи ищут луг. Какое стадо выдержит ваша земля?" if right else "Сколько голов вы приведёте и надолго ли?"
			if right and d.rows.any(func(term: Dictionary)->bool: return term.kind=="protect" and term.giver==d.a):
				return "С вашими всадниками у моста будет спокойнее. Обсудим срок их службы."
			return "За траву вы заплатите. А кто сбережёт наши обозы у переправы?" if right else "До морозов нужно перевести семьи. Договоримся о зимовке."
		if row.kind in T.BONDS: return "Как скоро ваши люди придут на помощь?" if right else "Если придёт чужое войско, встретим его вместе."
		if row.kind=="trade": return "Нам нужны безопасный путь и надёжная охрана караванов." if right else "Пустим купцов на наши рынки. Торг принесёт прибыль обоим."
	if right:
		if d.b==p.state: return "Вы говорите от имени своих людей. О чём они просят хана?"
		if p.attitude(d.b,d.a)<0: return "Я помню наши разногласия. Говорите, я выслушаю."
		if P.tribe(d.b): return "Чем будет жить мой род, если я приму эти условия?"
		if d.b==6: return "Я отвечаю за ворота и рынок Аккалы. Что вы предлагаете?"
		return "Добро пожаловать. Посмотрим, что мы можем сделать друг для друга."
	return "Я говорю за своих людей. Давайте договоримся о том, что нужно обеим сторонам."

func text(host: Control,word: String,x: int,y: int,w: int,h: int,fs: int,ink: Color,strong:=false,align:=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label: Label=game.label(host,word,x,y,w,h,fs,ink,game.strong if strong else game.sans,align)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return label

func slot(row: Dictionary) -> int:
	if T.solo(row.kind): return SOLO
	if T.shared(row.kind): return SHARED
	return OWN if row.giver==d.a else WANT

func rate_label(q: Dictionary) -> String:
	if q.error: return "Нужны условия" if d.rows.is_empty() else "Проверьте обмен"
	if q.vote: return "Голосование"
	if q.single: return "Ваше решение"
	if q.firm: return "Ждут вашей подписи"
	return "Согласие   %d %%"%q.chance

func factors(q: Dictionary) -> String:
	if q.error: return q.error
	var lines:=PackedStringArray(["Шанс принятия всех условий сразу"])
	for reason: Array in q.factors:
		lines.append(reason[0]+"   %+d"%reason[1])
	if q.firm: lines.append("Ответ до конца сезона")
	if q.single: return "Согласия второй стороны не требуется"
	if q.vote: return vote_hint(d.rows[0])
	lines.append("Встречное предложение не считается согласием.")
	return "\n".join(lines)

func vote_hint(row: Dictionary) -> String:
	var g:=T.league(m,row.taker if row.kind=="join_league" else row.giver)
	if not g: return "Состав союза изменился."
	var lines:=PackedStringArray(["Для решения нужно %d из %d голосов."%[floori(g.members.size()*.5)+1,g.members.size()]])
	for id: int in g.members:
		var yes: bool=id==row.giver or (row.kind=="join_league" and id==row.taker) or (p.attitude(id,row.giver)>=0 and (row.kind!="expel" or id!=row.site))
		lines.append(P.title(id)+"   ·   "+("за" if yes else "против"))
	return "\n".join(lines)

func desk() -> void:
	var attitude:=p.attitude(d.b,d.a)
	var judgement: String="Отношение к вам   %+d"%attitude if T.contacts(m,d.b) else "Нет посольства"
	var relation: Label=text(center,judgement,4,0,311,37,18,game.GREEN if attitude>=0 else game.RED,true)
	relation.tooltip_text=p.history(m,d.b,d.a)
	relation.mouse_filter=Control.MOUSE_FILTER_STOP
	relation.focus_mode=Control.FOCUS_ALL
	var solitary: bool=not d.rows.is_empty() and T.solo(d.rows[0].kind)
	var is_vote: bool=not d.rows.is_empty() and d.rows[0].kind in T.JOINT
	if incoming and not d.rows.is_empty():
		game.button(center,"Отклонить письмо",561,0,232,41,goto.bind(DECLINE),"","war").name="DeclineLetter"
	elif not d.rows and options(SOLO):
		game.button(center,"Односторонние решения",535,0,258,41,pick.bind(SOLO),"","flat","Война, отзыв разрешения и выход из соглашений").name="Unilateral"
	elif not solitary and not is_vote and not T.availability(m,"war",d.a,d.b):
		game.button(center,"Снять ультиматум" if d.threat else "Ультиматум",580,0,214,41,threat,"war","war" if d.threat else "flat","При отказе начнётся война").name="Threat"
	for i in 3:
		var x:=403 if i==WANT else 0
		var y:=302 if i==SHARED else 53
		var width:=794 if i==SHARED else 391
		var height:=137 if i==SHARED else 237
		var block: Panel=game.panel(center,x,y,width,height,game.DARK,game.LINE,6)
		var heading: String=HEADINGS[i] if not solitary or i!=SHARED else "Ваше решение"
		game.label(block,heading,13,4,width-68,43,19,game.MILK,game.bold)
		if not solitary and not is_vote and d.rows.size()<N.MAX_LINES and options(i):
			var plus: Button=game.button(block,"Добавить",width-144,6,136,36,pick.bind(i),"plus","active",heading)
			plus.name="Add%d"%i
		var box: VBoxContainer=game.scroll_box(block,7,51,width-14,height-57)
		for idx in d.rows.size():
			var row: Dictionary=d.rows[idx]
			if slot(row)!=i and not (slot(row)==SOLO and i==SHARED): continue
			var label:=T.describe(m,row)
			var height_hint:=maxi(52,ceili(game.strong.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x/(width-86.))*23+14)
			var b: Button=game.button(box,"",0,0,0,0,edit.bind(idx),"","flat",T.KINDS[row.kind][2]+"\n"+label+"\nИзменить или убрать")
			b.name="DraftRow%d"%idx
			b.custom_minimum_size=Vector2(width-42,height_hint)
			text(b,label,9,1,width-82,height_hint-2,16,game.TEXT,true)
			game.icon(b,"book",width-71,floori(height_hint*.5)-9,18)
		if box.get_child_count()==0:
			var empty: Label=game.label(box,"Обязательства обеих сторон" if i==SHARED else "Условий пока нет",0,0,20,45,16,game.MUTED,game.sans,CENTER)
			empty.custom_minimum_size.y=48.
	game.ornament(center,4,453,786)
	decision_band(d,quote)
	var can_talk: bool=not quote.error and not quote.single and not quote.vote and not d.threat and quote.chance<100
	if can_talk:
		game.button(center,"Что вас устроит?",0,626,255,56,compare,"dip","active","Узнать цену согласия. Предложение ещё не отправлено.").name="Counter"
	elif not d.rows and not incoming:
		game.button(center,"Найти партнёра",0,626,250,56,owner.tab.bind(owner.PARTNERS),"","flat")
	if incoming and d!=incoming:
		game.button(center,"К письму",274,626,129,56,restore_letter,"","flat","Вернуть исходные условия собеседника").name="RestoreLetter"
	elif d.rows:
		game.button(center,"Очистить",274,626,129,56,empty_draft,"","flat")
	var go: Button=game.button(center,"Проверить условия",422,626,372,56,review,"next","gold",quote.error,not quote.error.is_empty())
	go.name="Review"

func restore_letter() -> void:
	d=incoming.duplicate(true)
	goto(DESK)

func empty_draft() -> void:
	d=N.draft(m,d.b)
	goto(DESK)

func decision_band(offer: Dictionary,q: Dictionary) -> void:
	stamp=game.button(center,rate_label(q),0,469,246,53,reasoning,"","active" if not q.error else "flat",factors(q))
	stamp.name="Consent"
	stamp.add_theme_font_size_override("font_size",19)
	var info: String=note if note else N.objection(m,offer,q)
	if q.firm and not note: info="Условия предложил собеседник. Ответ до конца сезона."
	elif incoming and offer==incoming and not q.error and not note:
		info="Положение изменилось. Собеседнику нужно заново одобрить условия."
	elif q.vote and not q.error: info=vote_hint(offer.rows[0]).get_slice("\n",0)+" Нажмите «Голосование» для разбора."
	response=text(center,info,260,463,531,66,16,game.RED if q.error and d.rows or d.threat else game.TEXT,true)
	finance=text(center,balance(offer),1,534,791,79,16,game.GOLD,false,CENTER)

func reasoning() -> void:
	var cover: Panel=game.panel(panel,0,0,1384,808,Color("061515ca"))
	var box: Panel=game.panel(cover,350,100,684,605,game.DEEP,game.GOLD,6)
	game.label(box,rate_label(quote),22,13,640,49,24,game.GOLD,game.bold,CENTER)
	game.ornament(box,21,72,642)
	var lines: VBoxContainer=game.scroll_box(box,30,92,629,420)
	for line: String in factors(quote).split("\n"):
		owner.wrapped(lines,line,580,31,17,game.TEXT)
	game.button(box,"Вернуться",201,529,282,50,owner.render,"","active","Esc").grab_focus()
	owner.explained=true

func balance(offer: Dictionary) -> String:
	var coins:={offer.a:0,offer.b:0}
	var due:={offer.a:0,offer.b:0}
	var rent:=0
	var forage:=""
	for row: Dictionary in offer.rows:
		if row.kind in N.CASH or row.kind in ["tariff","vassal"]:
			if row.kind=="gold" and row.get("on_arrival",false): rent=row.amount
			if row.kind in N.CASH and T.paid_now(m,row):
				coins[row.giver]-=row.amount
				coins[row.taker]+=row.amount
			if row.kind in ["tariff","vassal"] or (row.kind=="dues" and T.ends(m,row)>m.season+1):
				due[row.giver]-=row.amount
				due[row.taker]+=row.amount
		if row.kind=="pasture" and row.site>=0:
			var size:=10 if row.unit==-10 else T.source(m,row.taker)
			var herd: int=m.realm.livestock.get(size,0)
			for another: Dictionary in offer.rows:
				if another.kind in T.LIVESTOCK: herd+=another.amount*100*(1 if another.taker==row.taker else -1)
			var stock: int=m.forage[row.site]
			var load:=herd
			if row.site==2 and row.unit!=-10 and m.realm.clan.winter_until>m.season: load+=m.realm.livestock[10]
			if row.site==2 and row.unit==-10 and m.realm.grazing_until>m.season: load+=m.realm.livestock[9]
			var short:=false
			for i in row.term:
				if stock<load: short=true
				stock=M.Economy.next_stock(stock,load,M.Economy.CAPACITY[row.site],m.season+i)
			forage="\nКорм %d   ·   нагрузка %d   ·   %s"%[m.forage[row.site],load,"корма не хватит" if short else "запаса хватит"]
	var parts:=PackedStringArray()
	for id: int in [offer.a,offer.b]:
		var initial:=p.gold(m,id)
		var line: String=P.title(id)+"   "+game.num(initial)
		if coins[id]: line+=" → "+game.num(initial+coins[id])
		if due[id]: line+="   (%+d за сезон)"%due[id]
		parts.append(line)
	if rent: forage+="   ·   при прибытии −%d"%rent
	return "Казна   ·   "+"      /      ".join(parts)+forage

func options(which: int) -> Dictionary:
	var found: Dictionary={}
	for k: String in T.KINDS:
		var direction: String=T.KINDS[k][5]
		if direction=="both" and which!=SHARED: continue
		if direction=="solo" and which!=SOLO: continue
		if direction=="either" and which not in [OWN,WANT]: continue
		if direction=="one" and which!=(WANT if k=="call" else OWN): continue
		if d.rows and (k in T.JOINT or T.solo(k)): continue
		if d.rows.any(func(r: Dictionary) -> bool: return r.kind==k and k not in ["land","prisoner"]): continue
		if N.EXCLUSIVE.any(func(items: Array) -> bool: return k in items and d.rows.any(func(r: Dictionary) -> bool: return r.kind in items)): continue
		var giver: int=d.b if which==WANT else d.a
		var taker: int=d.a if which==WANT else d.b
		if T.availability(m,k,giver,taker): continue
		if k in N.CASH and p.gold(m,giver)<=0: continue
		var index: int=T.KINDS[k][0]
		if not found.has(index): found[index]=[]
		found[index].append(k)
	return found

func pick(which: int) -> void:
	column=which
	group=-1
	goto(GROUPS)

func set_group(index: int) -> void:
	group=index
	goto(GROUPS)

func catalogue() -> void:
	types=options(column)
	game.label(center,HEADINGS[column],0,0,600,44,24,game.MILK,game.bold)
	game.button(center,"К черновику",592,0,202,44,back,"","flat")
	if group not in types and types: group=types.keys()[0]
	var i:=0
	for id: int in types:
		var b: Button=game.button(center,T.Groups[id],0,62+59*i,216,51,set_group.bind(id),"","active" if group==id else "flat")
		b.name="Group%d"%id
		i+=1
	var list: VBoxContainer=game.scroll_box(center,229,62,565,606)
	for k: String in types.get(group,[]):
		var row: Button=game.button(list,"",0,0,0,0,add.bind(k),"","flat",T.KINDS[k][2])
		row.name="Term_"+k
		var desc: String=T.KINDS[k][2]
		var h:=86 if game.sans.get_string_size(desc,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x<965 else 110
		row.custom_minimum_size=Vector2(510,h)
		var name:=T.label(k)
		if k=="pass": name="Запросить проход" if column==WANT else "Разрешить проход"
		if k in ["pass","migration","dues","pasture","mutual","respite"] and T.has(m,d.a,d.b,[k]): name="Продлить   ·   "+name
		game.label(row,name,14,4,495,32,18,game.RED if k in DANGER else game.GOLD,game.strong)
		text(row,desc,14,36,501,h-38,16,game.TEXT)
	if not types:
		text(center,"Доступных условий нет.",230,62,525,72,18,game.MUTED)
	if column==SOLO: text(center,"Эти решения требуют отдельного подтверждения.",3,500,203,127,17,game.GOLD)

func add(kind: String) -> void:
	service_details=false
	var giver: int=d.b if column==WANT else d.a
	edited=T.make(m,kind,giver,d.a if column==WANT else d.b)
	if kind in N.CASH: edited.amount=mini(edited.amount,p.gold(m,giver))
	if kind in T.LIVESTOCK: edited.amount=mini(edited.amount,floori(m.realm.livestock[T.source(m,giver)]/100.))
	if kind=="prisoner": edited.amount=mini(edited.amount,m.realm.prisoners if giver==p.office else p.goods[giver].prisoner)
	item=-1
	goto(EDIT)

func edit(index: int) -> void:
	service_details=false
	item=index
	edited=d.rows[index].duplicate(true)
	column=slot(edited)
	goto(EDIT)

func editor() -> void:
	var k: String=edited.kind
	var service:=k in T.Service.TERMS
	game.label(center,T.label(k),0,1,495 if service else 771,47,25,game.MILK,game.bold)
	if service:
		game.button(center,"Отряд и цель" if service_details else "Снабжение и добыча",511,0,275,46,toggle_service,"","active").name="ServiceDetails"
	var who:=P.title(edited.giver)+" → "+P.title(edited.taker) if not T.shared(k) else "Обе стороны"
	game.label(center,who,0,54,790,33,18,game.GOLD,game.strong)
	text(center,T.KINDS[k][2],0,97,780,65,18,game.TEXT)
	var y:=176
	var ids:=T.next_id(m,edited.giver,edited.taker,k)
	values.clear()
	if service and service_details:
		choice_line("muster","Место сбора",T.Service.name_at(edited.muster),y,[-1]+T.Service.POINTS)
		var fee: int=M.Economy.formation("",0,[],T.contingent(m,edited)).gold
		choice_line("supplier","Жалованье",P.title(edited.supplier)+"  ·  %d за сезон"%fee,y+63,[edited.giver,edited.taker])
		choice_line("spoils","Доля нанимателя",P.title(edited.taker)+"  ·  %d %%"%edited.spoils,y+126,T.Service.SHARES)
		var reason: String={"campaign":"За прибытие","mercenary":"За победу","convoy":"За сезон пути"}[k]
		choice_line("reward",reason,"Без награды" if not edited.reward else str(edited.reward)+" золота",y+189,T.Service.AWARDS)
		editor_footer()
		return
	if k=="objective":
		var options: Array=[]
		var title: String="Поход завершён"
		for old: Dictionary in T.contracts(m,edited.giver,edited.taker,T.Service.TERMS):
			options.append(old.id)
			if old.id==edited.contract: title=T.label(old.kind)+" · №%d"%old.id
		choice_line("contract","Обязательство",title,y,options)
		y+=63
	if k=="marriage":
		choice_line("bride","Невеста",T.spouse(edited,true)+" · "+P.title(edited.giver),y,[0,1,2])
		y+=63
		choice_line("groom","Жених",T.spouse(edited,false)+" · "+P.title(edited.taker),y,[0,1,2])
		y+=63
		choice_line("residence","Двор супругов",P.title(edited.residence),y,[edited.giver,edited.taker])
		y+=63
		text(center,T.wedding(m,edited),2,y,784,65,17,game.GOLD)
		y+=63
	if edited.site>=0 and ids:
		var term: String="Угодье" if k in ["pasture","border"] else ("Сторона" if k in T.THIRD else "Цель")
		choice_line("site",term,T.destination(m,edited),y,ids)
		y+=63
	if k in T.SOLDIERS:
		var units:=T.army(m,edited.giver)
		var n: int=edited.unit
		var head: String
		if n>0 and n in m.forces:
			var u: Dictionary=m.forces[n]
			head="%s   ·   %d бойцов"%[m.leaders.leading(u).name,m.number(u)]
		elif n<0:
			var troops: Array=m.stationed(-n)
			head="Охрана · "+P.title(-n)+"   ·   %d"%M.Squads.amount(troops.slice(0,1))
		else: head="Отряд недоступен"
		choice_line("unit","Войско",head,y,units)
		y+=63
		choice_line("squad","На службу",T.company_label(m,edited),y,T.detachments(m,n))
		y+=63
	if edited.term:
		var periods: Array=[1,2] if k=="pasture" and edited.site==2 else N.DURATIONS
		if k=="call": periods=[edited.term]
		if k=="migration": periods=range(1,11)
		if k=="border": periods=[2,4]
		var expiry:=T.through(T.ends(m,edited)-1)
		choice_line("term","Сезонов",str(edited.term)+"    ·    "+expiry,y,periods)
		y+=63
	if k=="border":
		var kin:=T.Arbitration.parties(m,edited.giver,edited.taker)
		choice_line("first","Первым пасёт",P.title(edited.first),y,kin)
		y+=63
		game.label(center,"Судья · "+T.Arbitration.judge(m,kin)+"     /     "+P.title(kin[0])+" и "+P.title(kin[1])+" чередуются",1,y,784,48,17,game.GOLD,game.strong)
		y+=63
	if k=="vassal":
		choice_line("amount","Дань за сезон",str(edited.amount)+" золота",y,range(1,13))
		y+=63
		choice_line("levy","При нападении","Без ополчения" if not edited.levy else "Один отряд на %d сез."%edited.levy,y,[0,1,2,3,4])
		y+=63
		text(center,"Чтобы сохранить самостоятельность, добавьте гарантию от покровителя.",0,y,780,67,17,game.GOLD)
		y+=63
	if k=="tariff":
		choice_line("amount","За сезон",str(edited.amount)+" золота",y,[1,2,3])
		y+=63
	if k=="gold" and edited.giver==p.office and d.rows.any(func(row: Dictionary)->bool: return row.kind=="pasture" and row.taker==p.office):
		if not edited.has("on_arrival"): edited.on_arrival=false
		choice_line("on_arrival","Оплата выпаса","При размещении стада" if edited.on_arrival else "При подписании",y,[false,true])
		y+=63
	if k in T.GOODS or k=="pasture":
		var what: String="Предел стада" if k=="pasture" else ("Сотни голов" if k in T.LIVESTOCK or k=="calves" else ("Золото за сезон" if k=="dues" else "Количество"))
		game.label(center,what,2,y,198,50,18,game.TEXT,game.strong)
		var step:=100 if k=="pasture" else 1
		game.button(center,"−"+str(step*10),203,y,92,49,adjust.bind(-step*10),"","flat").name="MinusTen"
		game.button(center,"",302,y,54,49,adjust.bind(-step),"minus","flat").name="MinusOne"
		number=LineEdit.new()
		number.name="Amount"
		number.alignment=HORIZONTAL_ALIGNMENT_CENTER
		number.max_length=6
		number.text=str(edited.amount)
		number.add_theme_font_override("font",game.strong)
		number.add_theme_font_size_override("font_size",20)
		number.add_theme_stylebox_override("normal",game.box(game.DEEP,game.GOLD,5,6))
		number.add_theme_color_override("font_color",game.MILK)
		game.place(number,center,365,y,250,49)
		number.text_changed.connect(amount_text)
		game.button(center,"",623,y,54,49,adjust.bind(step),"plus","flat").name="PlusOne"
		game.button(center,"+"+str(step*10),685,y,98,49,adjust.bind(step*10),"","flat").name="PlusTen"
		y+=63
		if k in ["grain","gear","prisoner","cattle","horses","restitution","famine","gold","dues","reparations"]:
			game.label(center,"",2,y,775,46,18,game.GOLD,game.strong).name="AvailableGoods"
	editor_footer()

func toggle_service() -> void:
	service_details=not service_details
	goto(EDIT)

func editor_footer() -> void:
	var preview:=tentative()
	var q:=N.rate(m,preview)
	game.ornament(center,4,453,786)
	decision_band(preview,q)
	stamp.pressed.disconnect(reasoning)
	stamp.pressed.connect(editor_factors)
	if item>=0: game.button(center,"Убрать условие",0,625,203,54,remove_item,"","war").name="Remove"
	game.button(center,"Назад",214,625,182,54,back,"","flat")
	var done: Button=game.button(center,"Сохранить" if item>=0 else "В черновик",409,625,384,54,save,"","gold")
	done.name="AddTerm"
	update_editor()

func editor_factors() -> void:
	quote=N.rate(m,tentative())
	reasoning()

func choice_line(key: String,meaning: String,value: String,y: int,available: Array) -> void:
	values[key]=available
	game.label(center,meaning,0,y,202,49,18,game.TEXT,game.strong)
	var bar: Panel=game.panel(center,203,y,580,49,game.DARK,game.LINE,4)
	game.label(bar,value,65,2,452,44,18,game.MILK,game.strong,CENTER)
	if available.size()>1:
		game.button(bar,"−",1,1,61,47,select_value.bind(key,-1),"","flat").name="Prev_"+key
		game.button(bar,"+",518,1,61,47,select_value.bind(key,1),"","flat").name="Next_"+key

func select_value(key: String,step: int) -> void:
	var choices: Array=values[key]
	edited[key]=choices[posmod(choices.find(edited[key])+step,choices.size())]
	if key=="unit": T.enlist(m,edited)
	if edited.kind=="pasture" and edited.site==2: edited.term=mini(2,edited.term)
	goto(EDIT)

func adjust(delta: int) -> void:
	edited.amount=clampi(edited.amount+delta,1,999999)
	number.text=str(edited.amount)
	update_editor()

func amount_text(value: String) -> void:
	edited.amount=value.to_int() if value.is_valid_int() and value.to_int()>0 else 0
	update_editor()

func tentative() -> Dictionary:
	var trial:=d.duplicate(true)
	trial.by=trial.a
	trial.seal=""
	if item>=0: trial.rows[item]=edited.duplicate(true)
	else: trial.rows.append(edited.duplicate(true))
	return trial

func update_editor() -> void:
	var trial:=tentative()
	var q:=N.rate(m,trial)
	if not edited.amount: q.error="Введите положительное целое число."
	stamp.text=rate_label(q)
	stamp.tooltip_text=factors(q)
	response.text=N.objection(m,trial,q)
	finance.text=balance(trial)
	var stock: Label=center.get_node_or_null("AvailableGoods")
	var overdrawn:=false
	if stock:
		var giver: int=edited.giver
		var amount: int=edited.amount
		var available: int
		var unit: String
		if edited.kind in T.LIVESTOCK:
			available=m.realm.livestock.get(T.source(m,giver),0)
			amount*=100
			unit="Скот, голов"
		elif edited.kind in N.CASH:
			available=p.gold(m,giver)
			unit="Золото"
		else:
			available=m.realm.prisoners if edited.kind=="prisoner" and giver==p.office else p.goods[giver][edited.kind]
			unit={"grain":"Мешков зерна","gear":"Комплектов снаряжения","prisoner":"Пленных"}[edited.kind]
		stock.text="%s     ·     В наличии   %s     ·     К передаче   %s"%[unit,game.num(available),game.num(amount)]
		overdrawn=amount>available and (edited.kind not in N.CASH or T.paid_now(m,edited))
		stock.add_theme_color_override("font_color",game.RED if amount>available else game.GOLD)
	# Some rows (e.g. winter pasture plus family passage) only become
	# admissible together. Allow an incomplete draft, never a bad signature.
	var button: Button=center.get_node("AddTerm")
	button.disabled=overdrawn or not T.proposal_row(edited)
	button.tooltip_text=q.error if button.disabled else ""

func remove_item() -> void:
	if edited.kind=="pasture":
		for part: Dictionary in d.rows:
			if part.kind=="gold": part.on_arrival=false
	d.rows.remove_at(item)
	clear_seal()
	item=-1
	goto(DESK)

func save() -> void:
	if not T.legal_row(edited): return
	d=tentative()
	item=-1
	goto(DESK)

func comparison() -> void:
	game.label(center,"Изменения выделены золотом",2,3,789,42,22,game.MILK,game.bold,CENTER)
	for i in 2:
		var x:=i*403
		var card: Panel=game.panel(center,x,61,390,432,game.DARK,game.LINE,5)
		game.label(card,["Ваши условия","Условия собеседника"][i],4,9,382,36,19,game.MILK,game.strong,CENTER)
		game.ornament(card,13,57,364)
		var list: VBoxContainer=game.scroll_box(card,13,70,364,351)
		var other: Dictionary=alternative if i==0 else d
		var rows: Array=d.rows if i==0 else alternative.rows
		for row: Dictionary in rows:
			var changed: bool=not row in other.rows
			var prefix: String=HEADINGS[slot(row)]
			var line:=prefix+"   ·   "+T.describe(m,row)
			owner.wrapped(list,line,331,64,17,game.GOLD if changed else game.MUTED)
	text(center,balance(alternative)+"\nСогласие нужно подтвердить отдельно.",0,498,788,110,17,game.GOLD,true,CENTER)
	game.button(center,"Оставить свои условия",0,621,325,54,back,"","flat").name="KeepDraft"
	game.button(center,"Принять в черновик",337,621,455,54,adopt,"","gold").name="AdoptCounter"

func verification() -> void:
	var k: String=d.rows[0].kind
	var action: bool=ticket.single
	game.label(center,"Обе стороны" if not action else "Ваше решение",0,3,520,44,22,game.MILK,game.bold)
	var rating:=game.label(center,rate_label(ticket),458,3,333,44,18,game.GOLD,game.strong,RIGHT) as Label
	rating.mouse_filter=Control.MOUSE_FILTER_STOP
	rating.tooltip_text=factors(ticket)
	var body: Panel=game.panel(center,0,56,794,424,game.DARK,game.LINE,6)
	var list: VBoxContainer=game.scroll_box(body,17,12,757,399)
	for line: String in ticket.text.split("\n"):
		owner.wrapped(list,line,718,40,18,game.MILK)
	if ticket.vote: owner.wrapped(list,vote_hint(d.rows[0]),716,57,16,game.GOLD)
	for row: Dictionary in d.rows:
		var effect: String=T.KINDS[row.kind][2]
		if row.kind=="end": continue
		owner.wrapped(list,effect,716,42,16,game.MUTED)
	text(center,balance(d),0,481,791,82,16,game.GOLD,true,CENTER)
	var warning: String="При срыве обязательств пострадает доверие. Условия вступят в силу вместе."
	if action: warning="Это решение вступит в силу сразу. Согласие соседа не требуется."
	if ticket.vote: warning="Решение вступит в силу после одобрения большинством."
	var wars:=PackedStringArray()
	for row: Dictionary in d.rows:
		var war:=N.intervention(m,row)
		if war and war not in wars: wars.append(war)
	if wars: warning=wars[0] if wars.size()==1 else "Согласие означает вступление в несколько войн. Проверьте список противников."
	if d.threat: warning="Ультиматум ухудшит отношение. При отказе начнётся война."
	var danger: bool=action or d.threat or not wars.is_empty()
	text(center,warning,1,560,793,51,16,game.RED if danger else game.MUTED,false,CENTER).name="Consequences"
	game.button(center,"Назад",0,624,159,55,back,"","flat","Esc").grab_focus()
	game.button(center,"Отменить",169,624,173,55,owner.finish,"","flat").name="CancelReview"
	var label: String="Принять условия" if ticket.firm else "Отправить предложение"
	if action: label="Подтвердить решение"
	if ticket.vote: label="Вынести на голосование"
	if d.threat: label="При отказе объявить войну"
	var seal: Button=game.button(center,label,354,624,440,55,submit,"","war" if k in DANGER or d.threat else "gold")
	seal.name="Sign"

func refusal() -> void:
	text(center,"Договор не вступит в силу. Письмо закроется.",0,124,794,64,21,game.TEXT,true,CENTER)
	var cost:=N.C.refusal_cost(m,incoming)
	if cost:
		text(center,"Отказ в подкреплении   ·   доверие −%d"%cost,0,214,794,48,19,game.RED,true,CENTER)
	elif incoming.rows[0].kind=="call":
		text(center,"Добровольная помощь   ·   отказ без штрафа",0,214,794,48,19,game.MUTED,true,CENTER)
	game.button(center,"Назад",0,540,321,56,back,"","flat").grab_focus()
	game.button(center,"Отклонить",334,540,459,56,decline,"","war").name="ConfirmDecline"

func effect_lines() -> PackedStringArray:
	var lines:=PackedStringArray()
	if result.status=="refused":
		lines.append("Казна и действующие договоры остались без изменений.")
		return lines
	if result.has("before") and result.before!=result.after:
		lines.append("Отношение к вам   ·   %+d → %+d"%[result.before,result.after])
	if result.status!="signed": return lines
	for row: Dictionary in d.rows:
		match row.kind:
			"trade":
				var market:=T.owned_market(m,d.b)
				var report:=m.forecast()
				var amount:=0
				var reason:=""
				if market==6:
					amount=report.freight.share
					reason=report.freight.reason
					if not reason and not amount:
						reason="Рынок недоступен" if p.local else "Поставьте ставку у тракта"
				else:
					for trip: Dictionary in report.get("links",[]):
						if trip.id==market:
							amount=trip.amount
							reason=trip.why
				lines.append("Рынок · "+P.title(market)+"   /   без срока")
				lines.append(("Прогноз доставки   ·   +%d золота"%amount if amount else reason)+"   /   Рейсы в F7")
			"defence": lines.append("При нападении можно призвать союзника. Общий поход требует отдельного согласия.")
			"coalition": lines.append("Помощь добровольна. Принятие новых сторон решает большинство.")
			"military": lines.append("Участники защищают друг друга. Общую войну решают голосованием.")
			"migration": lines.append("Разрешён проход семей с обозом. Для войск нужно отдельное разрешение.")
			"marriage": lines.append("Брак не меняет владельцев городов и кочевий.")
	return lines

func revise() -> void:
	submitted=false
	ticket.clear()
	result.clear()
	goto(DESK)

func outcome() -> void:
	var good: bool=result.status in ["signed","action","vote"]
	var headline: String=ENDINGS[result.status]
	game.art(center,game.BADGE,347,4,100,100)
	text(center,headline,1,108,792,70,26,game.GREEN if good else game.RED,true,CENTER)
	game.ornament(center,28,182,738)
	var list: VBoxContainer=game.scroll_box(center,32,199,737,344)
	for line: String in result.text.split("\n"):
		owner.wrapped(list,line,696,44,18,game.MILK)
	for line: String in effect_lines():
		owner.wrapped(list,line,696,45,18,game.GOLD)
	if result.status=="refused":
		game.button(center,"Изменить условия",0,615,295,55,revise,"dip","flat").name="Revise"
	else:
		game.button(center,"Летопись",0,615,295,55,owner.finish.bind(true),"book","flat").name="ReadRecord"
	game.button(center,"К договору на карте" if result.status=="signed" else "К карте связей",311,615,482,55,owner.finish,"map","gold").name="ViewDeal"
