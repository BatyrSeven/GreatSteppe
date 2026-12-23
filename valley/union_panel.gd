extends RefCounted
## A page of the land council. Commands also work from the mouse without shortcuts.
const Count=preload("res://valley/counts.gd")
const March=preload("res://valley/march.gd")
const Crests=preload("res://valley/insignia.gd")
const World=March.World
const U=March.Frontier.Unions
const RIGHT=HORIZONTAL_ALIGNMENT_RIGHT
const LABEL:={"levy":"Созвать ополчение","replace":"Сменить бия","mediate":"Разобрать спор","revoke":"Вернуть управление"}
var window: Control
var game: Node
var sim: March
var panel: Panel
var zone:=0
var candidate:=-1
var land: March.Frontier:
	get: return sim.realm.lands

func setup(parent: Control) -> void:
	window=parent
	game=parent.game
	sim=parent.sim

func display(index: int) -> void:
	zone=posmod(index,3)
	window.councils=true
	window.pending=""
	window.last=""
	window.failed=false
	window.layout()

func run(action: String,id: int=-1,confirmed:=false) -> void:
	if not confirmed and action in ["levy","replace","revoke","delegate"]:
		window.pending=action
		candidate=id
		window.layout()
		return
	if confirmed and action!=window.pending: return
	window.pending=""
	var ok:=U.act(sim,zone,action,id)
	window.last=sim.message
	window.failed=not ok
	if ok: game.sounds.play("horse" if action=="levy" else "accord")
	game.sync()
	if ok and action=="levy":
		game.map_text.selected=-1
		window.close()
		game.orders.choose(sim.selected)
		game.view.frame_march(sim.forces[sim.selected].plan.line,game.detail.get_rect().end.x)
		game.sync()
		game.orders.tell(sim.message)
		return
	window.layout()

func line(host: Control,body: String,x: int,y: int,w: int,h: int,fs: int,color: Color,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	game.label(host,body,x,y,w,h,fs,color,game.strong,align)

func selector(i: int) -> Button:
	var g:=U.group(sim,i)
	var b: Button=game.button(panel,"",23,145+115*i,318,103,display.bind(i),"","active" if i==zone else "flat")
	b.set_meta("union",i)
	var count:=0
	for id: int in U.MEMBERS[i]:
		if land.hands(id): count+=1
	var edge: Color=game.RED if g and g.warning>=0 else game.GOLD if g else game.MUTED
	game.art(b,Crests.plates[Crests.AUTHORITY if g else Crests.CLAN],11,11,45,45)
	game.label(b,U.NAMES[i],64,7,245,40,22,game.MILK,game.bold)
	line(b,World.REGIONS[i],65,43,221,25,16,game.TEXT)
	var brief: String="Присягнули   %d / 2"%count
	if g:
		brief="Угроза раскола" if g.warning>=0 else "Недовольство   %d / 70"%g.tension
	line(b,brief,65,69,233,24,16,edge)
	return b

func family(i: int,g: Dictionary) -> void:
	var id: int=U.MEMBERS[zone][i]
	var s: Dictionary=land.seats[id]
	var chief: bool=g and g.leader==id
	var b: Button=game.button(panel,"",388+378*i,173,366,113,window.pick.bind(id),"","active" if chief else "flat","К договору с родом")
	b.set_meta("family",id)
	var tint: Color=window.tint(id)
	game.art(b,Crests.plates[Crests.AUTHORITY if chief else Crests.CLAN],10,10,45,45)
	game.label(b,World.info[id].title,64,6,194,38,23,game.MILK,game.bold)
	var status: String="Подчинение" if s.coerced else "Преданность" if s.attached else land.status(id)
	line(b,status,173,6,176,38,16,tint,RIGHT)
	line(b,("Глава   ·   " if chief else "Бий   ·   ")+World.info[id].biy,65,44,231,25,16,game.TEXT)
	if s.attached: line(b,str(s.loyalty)+" / 100",236,43,113,24,16,tint,RIGHT)
	var count:=March.Squads.amount(s.rows)
	line(b,"Охрана   "+game.num(count),17,77,153,25,16,game.TEXT)
	var service: String="К договору  ›"
	if s.attached:
		var row:=U.ready(sim,id)
		service="Может дать   %d"%row.size_now if row else "Нет готовой сотни"
	line(b,service,157,77,192,25,16,game.GOLD if not s.attached else game.MUTED,RIGHT)

func layout() -> void:
	panel=window.panel
	var g:=U.group(sim,zone)
	line(panel,"ОБЛАСТИ    /    СОЮЗОВ   %d ИЗ 3"%land.unions.size(),27,104,325,31,14,game.GOLD)
	var current: Button
	for i in 3:
		var b:=selector(i)
		if i==zone: current=b
	game.ornament(panel,23,506,320)
	line(panel,"Власть на местах",28,519,309,34,20,game.GOLD)
	window.paragraph(panel,"В жузе каждый род платит 2 золота вместо 3. Общий сбор созывает по сотне от обоих родов. Каждый сезон оба рода получают +1 к преданности.",28,554,307,111,16,game.TEXT)
	game.label(panel,U.NAMES[zone],388,103,370,51,30,game.MILK,game.bold)
	var since: String="Основан   ·   "+sim.calendar(g.established) if g else "Союз не создан"
	line(panel,since,768,110,361,36,18,game.GREEN if g else game.MUTED,RIGHT)
	for i in 2: family(i,g)
	if g: influence(g)
	else:
		line(panel,"Добровольный союз",388,308,720,36,22,game.GOLD)
		window.paragraph(panel,"Оба рода должны присягнуть по своей воле. Нужны преданность от 55 у обоих и авторитет хана от 60. Выберите бия, который возглавит совет.",388,352,711,87,18,game.TEXT)
	if window.pending: confirm(g)
	elif not g:
		for i in 2:
			var id: int=U.MEMBERS[zone][i]
			command("delegate",i,"Глава   ·   "+World.info[id].biy,"Передать полномочия",id)
		window.paragraph(panel,"Роды сохранят свои стада, войска и право уйти из ханства. Вы можете продолжить прямое управление и оставить оба знамени независимыми друг от друга.",388,546,726,101,17,game.MUTED)
	else:
		command("levy",0,LABEL.levy,"%s   ·   Недовольство +15"%Count.say(U.troops(sim,zone),Count.TROOPS))
		command("mediate",1,LABEL.mediate,"Недовольство −40   ·   Влияние −10")
		command("replace",2,LABEL.replace,World.info[U.other(zone,g.leader)].biy+"   ·   Влияние −24")
		command("revoke",3,LABEL.revoke,"Преданность −14   ·   Авторитет −4")
		var caution: String="Когда недовольство достигнет 70, бий пригрозит выходом из ханства."
		if g.warning>=0: caution="Риск раскола! Снимите угрозу до конца сезона «"+sim.calendar(g.warning)+"»."
		window.paragraph(panel,caution,388,613,734,54,17,game.RED if g.warning>=0 else game.MUTED)
	game.ornament(panel,23,681,1114)
	game.button(panel,"К договорам",23,702,320,46,window.pick.bind(g.leader if g else U.MEMBERS[zone][0]),"dip","active")
	var note: String=window.last if window.last else g.get("news","")
	if not note: note="Нажмите на род, чтобы отправить послов, заключить договор или принять присягу."
	window.paragraph(panel,note,388,694,741,57,17,game.RED if window.failed else game.TEXT)
	game.glossary.card(panel)
	current.grab_focus()

func influence(g: Dictionary) -> void:
	var forecast:=U.change(sim,zone)
	var strip: Panel=game.panel(panel,388,301,744,125,game.DARK,game.DIM,5)
	var risk: Color=game.RED if g.tension>=55 or forecast.tension>0 else game.GREEN
	for i in 2:
		var x:=18+372*i
		var caption: String="Влияние бия" if i==0 else "Недовольство"
		var now: int=g.influence if i==0 else g.tension
		var step: int=forecast.influence if i==0 else forecast.tension
		var label: String="%d   (%+d)"%[now,step] if step else str(now)
		var ink: Color=game.GOLD if i==0 else risk
		line(strip,caption,x,9,198,33,18,game.TEXT)
		line(strip,label,x+199,9,136,33,18,ink,RIGHT)
		game.stripe(strip,x,51,335,6,game.DIM)
		if now: game.stripe(strip,x,51,3.35*now,6,ink)
		game.stripe(strip,x+3.35*(sim.realm.authority if i==0 else 70),46,2,16,game.MILK)
		var key: String="Отметка   ·   авторитет хана" if i==0 else "Отметка   ·   спор при 70"
		line(strip,key,x,64,336,23,15,game.MUTED)
	var text: String="Споры о власти %+d    /    Низкая преданность +%d    /    Сборов %d"%[forecast.pressure,forecast.grievance,g.calls]
	line(strip,text,18,91,712,26,16,game.TEXT)

func command(action: String,index: int,title: String,info: String,id: int=-1) -> void:
	var x:=388+378*(index%2)
	var y:=444+78*(index>>1)
	var price: int=U.PRICE[action]
	var why:=U.error(sim,zone,action,id)
	var b: Button=game.button(panel,"",x,y,366,70,run.bind(action,id),"","flat" if why or action=="revoke" else "active",why if why else info,not why.is_empty())
	b.set_meta("decree",action+str(id) if id!=-1 else action)
	line(b,title,16,4,268,29,18,game.RED if action=="revoke" else game.MILK)
	if price:
		line(b,str(price),276,4,43,29,18,game.GOLD,RIGHT)
		game.art(b,Crests.plates[Crests.GOLD],326,5,28,28)
	line(b,why if why else info,16,34,337,28,15,game.MUTED if why else game.TEXT)

func confirm(g: Dictionary) -> void:
	var action: String=window.pending
	var heading: String=LABEL.get(action,"Учредить жуз")
	var note:=""
	match action:
		"delegate":
			note="Бий %s получит власть над сбором ополчения. Влияние растёт каждый сезон. Если оно превысит авторитет хана, начнутся споры."%World.info[candidate].biy
		"levy":
			note="Число всадников из охраны двух стоянок — %d. Сбор у знамени рода %s. Влияние +12, недовольство +15 и преданность обоих родов −6. Повторный сбор через год."%[U.troops(sim,zone),World.info[g.leader].title]
		"replace":
			note="Новый бий — %s. Влияние −24, недовольство −12. Род %s потеряет 10 преданности. Через год можно провести новый выбор."%[World.info[U.other(zone,g.leader)].biy,World.info[g.leader].title]
		"revoke":
			note="Оба рода снова подчинятся хану и потеряют по 14 преданности. Авторитет −4. Род с преданностью ниже 25 может отозвать своих бойцов и уйти."
	var price: int=U.PRICE[action]
	game.label(panel,heading,388,436,712,43,22,game.GOLD,game.bold)
	window.paragraph(panel,note,388,480,728,99,18,game.TEXT)
	game.button(panel,"Отмена",388,597,316,54,window.back,"","flat")
	game.button(panel,"Подтвердить"+("   ·   %d"%price if price else ""),720,597,410,54,run.bind(action,candidate,true),"","gold")
