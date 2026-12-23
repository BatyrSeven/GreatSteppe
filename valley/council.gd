extends RefCounted
## A view into the actual household. The only state here is the open page
## and the prospective pasture. Even the chance preview is deterministic.
const Count=preload("res://valley/counts.gd")
const March=preload("res://valley/march.gd")
const Clan=March.Homes.Clan
var owner: Control
var m: March
var game: Node
var tab:=""
var focus:=-1
var preview: Dictionary={}
var winter: Dictionary={}
var hint:=""

func setup(dialog: Control,state: March,root: Node) -> void:
	owner=dialog
	m=state
	game=root

func reset() -> void:
	tab=""
	focus=-1
	preview={}
	winter={}
	hint=""

func page(key: String) -> void:
	reset()
	tab=key
	owner.layout()

func select_ground(index: int) -> void:
	tab="move"
	focus=index
	preview=m.migration.order(m,index)
	winter={}
	if index==2 and not m.realm.owned and not preview.has("error"):
		var delay:=m.migration.winter_delay(m,preview)
		if delay<0: preview={"error":"Путь к зимовке недоступен"}
		elif m.realm.clan.winter_until<=m.season+delay:
			winter=March.Economy.winter_offer(m,true,delay)
			winter.renew=m.accords.remaining(m.season)<delay+2 and m.accords.status!=March.Treaties.VASSAL
	owner.layout()

func confirm_move() -> void:
	tab="lease"
	owner.layout()

func review_winter() -> void:
	owner.winter_terms(winter,true,winter.renew)
	game.button(owner.panel,"Назад",17,716,109,44,select_ground.bind(2),"","flat")
	var title:="Разбить лагерь" if preview.camp else "Отправить обоз"
	game.button(owner.panel,title,135,716,237,44,handle.bind("move"),"tent","active","Оплатить выпас и разместить стадо" if preview.camp else "Можно изменить приказ до прибытия")

func halt() -> void:
	if March.Migration.halt(m):
		game.sounds.play("horse")
		page("move")

func handle(key: String) -> void:
	var c:=m.realm.clan
	var ok:=m.migration.set_out(m,focus) if key=="move" else c.act(m,key)
	var result:=m.message
	if ok:
		game.sounds.play("coin" if key in ["gift","meet","call"] else "horse" if key=="move" else "accord")
		game.places.update_camp(m.realm,game.field,game.scenery)
		game.columns.refresh()
		reset()
		if key=="oath" and not c.joined: hint="Совет отложил присягу на сезон."
		elif key=="decline": hint="Вы отложили решение на сезон."
		elif key=="call": hint="Сотня будет готова в новом сезоне."
		elif key=="aid": hint="Получено 500 голов. Преданность +15."
	elif result: hint=result
	owner.layout()

func button(key: String,title: String,x: int,y: int,w: int,tip: String,style:="flat",ask:=false) -> void:
	var error:=m.realm.clan.error(m,key)
	var fn:=page.bind(key) if ask else handle.bind(key)
	game.button(owner.panel,title,x,y,w,42,fn,"",style,error if error else tip,not error.is_empty())

func line(text: String,y: int,color: Color,strong:=false) -> void:
	game.label(owner.panel,text,19,y,351,27,16,color,game.strong if strong else game.sans)

func back() -> void:
	game.button(owner.panel,"Назад",17,716,109,44,page.bind(""),"","flat")

func heading() -> String:
	return {"oath":"Условия присяги","submit":"Условия подчинения","war":"Напасть на Бозтау?","move":"Кочевья Бозтау","lease":"Зимовка Бозтау"}.get(tab,"Совет Бозтау")

func show() -> void:
	var c:=m.realm.clan
	var panel: Panel=owner.panel
	if tab=="lease":
		review_winter()
		return
	if tab=="move":
		pastures()
		return
	if tab in ["oath","submit"]:
		terms()
		return
	if tab=="war":
		owner.lines_at(["Нужно разбить охрану ставки.","Победа даст право потребовать","подчинения на совете.","Присяга силой ослабляет верность.","Отношения с родом −40."])
		if c.protection>m.season: line("За нарушение защиты авторитет −10.",556,game.RED)
		back()
		button("war","Объявить войну",135,716,237,"Приказ войску отдаётся отдельно","war")
		return
	line(c.leader+"   ·   "+c.site_name(),403,game.GOLD,true)
	var count:=c.kin_count(m)
	var residents: int=m.realm.population[10]
	var livestock: int=m.realm.livestock[10]
	line("%s   ·   %s скота"%[Count.say(residents,Count.PEOPLE,game.num(residents)),Count.say(livestock,Count.HERD,game.num(livestock))],431,game.TEXT)
	line("%s рода   ·   Казна %d"%[Count.say(count,Count.WARRIORS),c.treasury],459,game.TEXT)
	if not c.contact:
		line("Подведите войско к стойбищу",516,game.MUTED)
		line("или отправьте послов.",544,game.MUTED)
		button("meet","Отправить послов   ·   −3",17,656,355,"Установить постоянный контакт","active")
		panel.size.y=722
		return
	if c.hostile:
		line("Охрана отошла." if c.defeated else "ПКМ по ставке для нападения.",513,game.RED,true)
		button("peace","Предложить мир",17,616,355,"Род останется независимым")
		button("submit","Потребовать присягу",17,668,355,"Посмотреть условия","active",true)
		panel.size.y=730
		return
	var interest:=c.goal>=0
	if c.joined:
		var q: Dictionary=m.forecast().council
		var text: String="Преданность   %d → %d"%[c.loyalty,q.value]
		line(text,490,game.RED if q.value<Clan.SERVICE else game.GREEN,true)
		line("Сбор %d золота   ·   "%c.dues+("Сотни на службе" if c.service else "Служба приостановлена"),518,game.TEXT)
		if c.leaving(m):
			line(c.grievance+".",547,game.RED)
			line("Верните преданность до 25 за сезон.",575,game.RED,true)
		else:
			line(q.reason if q.reason else ("Путь к стоянке   ·   "+c.GROUNDS[c.goal] if interest else "Служба от 35   ·   Выплаты от 45"),547,game.MUTED)
			line(hint if hint else "При верности ниже 25 возможен уход.",575,game.GOLD if hint else game.MUTED)
		button("gift","Дар   ·   −16",17,614,171,"Преданность +20 один раз в сезон")
		button("aid","Дать 500 голов",196,614,176,"Из ханской ставки. Преданность +15")
		button("call","Собрать сотню   ·   −18",17,665,355,"Раз в год из 100 жителей. Служба со следующего сезона")
	else:
		var protected_now:=c.protection>m.season
		var status: String="Под защитой хана ещё "+Count.say(c.protection-m.season,Count.SEASONS) if protected_now else "Защита на 4 сезона даёт +15."
		if c.other_lord: status="Смена покровителя   ·   Аккала −25"
		line(status,492,game.MUTED)
		if c.offers(m): line("Арыстан предлагает присягу.",521,game.GREEN,true)
		elif hint: line(hint,521,game.GOLD)
		else: line("Для присяги нужны отношения +45.",521,game.TEXT)
		button("gift","Дар   ·   −16",17,561,171,"Отношения +25 один раз в сезон")
		button("protect","Защита",196,561,176,"Содержать 300 бойцов четыре сезона")
		var invitation:=c.offers(m)
		var text: String="Принять присягу" if invitation else "Просить присягу   ·   %d %%"%c.chance(m)
		button("oath",text,17,612,355,"Узнать условия, нагрузку и верность","active",true)
		if invitation: button("decline","Отложить решение",17,663,355,"Отказаться до следующего сезона")
		else: button("war","Объявить войну…",17,663,355,"Потребовать подчинения после боя","flat",true)
	var can_move: bool=c.joined or c.protection>m.season
	game.button(panel,"Кочевья и выпас",17,716,355,44,page.bind("move"),"herd","active" if c.joined else "flat","Планировать переезд" if can_move else "Требуется защита или присяга",not can_move)

func terms() -> void:
	var c:=m.realm.clan
	var force:=tab=="submit"
	var chance:=100 if force or c.offers(m) else c.chance(m)
	line("Шанс   ·   %d %%     Преданность   ·   %d"%[chance,c.initial(m,force)],405,game.GOLD,true)
	line("Жители   +%s     Скот   +%s"%[game.num(m.realm.population[10]),game.num(m.realm.livestock[10])],437,game.TEXT)
	var e:=March.Economy.proposal(m,c.zone)
	line("%s   ·   Содержание %d зол."%[Count.say(c.kin_count(m),Count.WARRIORS),e.cost],465,game.TEXT)
	line(c.site_name()+"   ·   Корм %d %%"%Count.percent(e.coverage),501,game.GREEN if e.coverage>=1 else game.RED,true)
	var here:=m.realm.pasture(m.realm.camp)
	var shared:=March.Economy.proposal(m,here if here in [0,1,2] and not m.realm.packed and not m.realm.lost_camp else 0)
	line("На стоянке хана при двух стадах" if shared.shared else "При переходе на открытый луг",541,game.MUTED)
	line("Нужно %s   ·   Есть %s"%[game.num(shared.demand),game.num(shared.stock)],569,game.TEXT)
	line("Корм без рода %d %%   →   с родом %d %%"%[Count.percent(shared.before),Count.percent(shared.coverage)],597,game.GOLD if shared.coverage>=1 else game.RED,true)
	if force:
		line("Первые 4 сезона верность −3.",640,game.RED)
		line("Служба от 35   ·   Выплаты от 45",668,game.MUTED)
	else:
		line("Авторитет хана +6"+("   ·   Аккала −25" if c.other_lord else ""),640,game.GREEN)
		line("Предложение действует до зимы." if c.offers(m) else "Одна попытка за сезон.",668,game.MUTED)
	back()
	button(tab,"Подчинить род" if force else ("Принять присягу" if c.offers(m) else "Созвать совет"),135,716,237,"","war" if force else "active")

func pastures() -> void:
	var c:=m.realm.clan
	line("Сейчас   ·   "+c.site_name(),402,game.GOLD,true)
	for i in 4:
		var selected:=focus==i
		game.button(owner.panel,c.GROUNDS[i],17+(i%2)*180,443+(i>>1)*49,175,42,select_ground.bind(i),"","active" if selected else "flat","Показать расчёт",c.zone==i)
	back()
	if focus<0:
		if m.migration.payment_due(m):
			var offer:=March.Economy.winter_offer(m,true)
			line("В конце сезона   ·   −%d золота"%March.Homes.GRAZING_FEE,561,game.GOLD,true)
			line("Корм на два сезона   ·   %d %% → %d %%"%[Count.percent(offer.periods[0].coverage),Count.percent(offer.periods[1].coverage)],591,game.RED if offer.short else game.GREEN)
			line("Если остановиться, выпаса не будет.",625,game.MUTED)
		else:
			line("Выберите стоянку для расчёта.",568,game.TEXT)
			line("Обоз проходит до 40 ОД за сезон.",604,game.MUTED)
			line("Разбить лагерь стоит 10 ОД.",632,game.MUTED)
		if c.goal>=0:
			line("В пути   ·   "+c.GROUNDS[c.goal],671,game.GOLD)
			if March.Migration.may_halt(m):
				game.button(owner.panel,"Остановить обоз",135,716,237,44,halt,"","flat","Отменить приказ. До новой стоянки стадо останется без выпаса.")
		return
	if winter:
		var first: Dictionary=winter.periods[0]
		var next: Dictionary=winter.periods[1]
		line("Прибытие   ·   "+March.calendar(first.turn),548,game.GOLD,true)
		line("%s   ·   %s"%["Два стада" if winter.other else "Бозтау",Count.say(first.demand,Count.HERD,game.num(first.demand))],576,game.TEXT)
		line("Корм на два сезона   ·   %d %% → %d %%"%[Count.percent(first.coverage),Count.percent(next.coverage)],604,game.RED if winter.short else game.GREEN)
	else:
		var e:=March.Economy.proposal(m,focus)
		line("Два стада" if e.shared else "Стадо рода",548,game.MUTED)
		game.label(owner.panel,"Корм %d %%"%Count.percent(e.coverage),175,548,180,27,16,game.GREEN if e.coverage>=1 else game.RED,game.strong)
		line("Нужно %s   ·   Есть %s"%[game.num(e.demand),game.num(e.stock)],576,game.TEXT)
		line("Прирост при стоянке   ·   "+Count.say(e.growth,Count.HERD,"%+d"%e.growth),604,game.MUTED)
	if preview.has("error"):
		line(preview.error,654,game.RED)
		return
	if c.joined:
		var position:=focus if preview.camp else -1
		var q:=March.Economy.forecast(m,-1,true,position,preview.get("fee",0))
		var loyalty: int=m.forecast().council.value
		var improved: int=q.council.value
		line("Верность к концу сезона   %d → %d"%[loyalty,improved],633,game.GREEN if improved>=Clan.SERVICE else game.RED,true)
		line(("Путь %.1f ОД   ·   "%preview.full_cost).replace(".",",")+("Успеют встать" if preview.camp else "В пути без выпаса"),660,game.TEXT)
	else: line(("Путь %.1f ОД   ·   "%preview.full_cost).replace(".",",")+("Успеют встать" if preview.camp else "Поход продолжится"),638,game.TEXT)
	if focus==2 and not m.realm.owned:
		var y:=687 if c.joined else 668
		if not winter: line("Выпас уже оплачен.",y,game.GREEN)
		elif winter.renew: line("Продлите проход. Стоянка −%d зол."%March.Homes.GRAZING_FEE,y,game.RED)
		else: line("При стоянке −%d зол. за 2 сезона."%March.Homes.GRAZING_FEE,y,game.GOLD)
	elif not c.joined and not c.grazing_gift and focus!=Clan.FOOTHILLS:
		line("Первый выпас даст +10 к отношениям.",668,game.GREEN)
	button_move()

func button_move() -> void:
	var ask: bool=not winter.is_empty() and (winter.short or winter.renew)
	var tip: String=owner.winter_tip(winter,true) if winter else "Обоз следует до цели, если не сменить приказ"
	game.button(owner.panel,"Условия зимовки" if ask else "Вести обоз",135,716,237,44,confirm_move if ask else handle.bind("move"),"tent","active",tip)
