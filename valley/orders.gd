extends Control
## Map orders and feedback share a single preview with the movement simulation.
const March=preload("res://valley/march.gd")
const Markets=March.Frontier.Markets
const Columns=preload("res://valley/columns.gd")
const Crests=preload("res://valley/insignia.gd")
const Faces=preload("res://valley/portraits.gd")
const Roster=preload("res://valley/roster.gd")
const Center=preload("res://valley/center_card.gd")
var center_card: Center
var pending_action: Dictionary={}
var list: Roster
var aiming:=false
var pointer:=Vector2.ZERO
const CAMP:=9
const Places=preload("res://valley/places.gd")
var game: Node
var sim: March
var figures: Columns
var top: Panel
var end_turn: Button
var diplomacy_button: Button
var lands_button: Button
var alert: Button
var food_aid: Button
var supply_site:=-1
var notice: Panel
var prompt: Label
var shade: Panel
var journal: Panel
const Chronicle=preload("res://valley/chronicle_panel.gd")
var chronicle: Chronicle
var visitor: Button
var goal: Button
var last_order: Dictionary={}
var badges: Dictionary={}
var warning:=""
var exit_line:=PackedVector2Array()
var delivering:=false
var border_warning:=false
var contract:=-1
var blocked_partner:=-1
var market_lines: Array=[]
var occupation_alert:=-1
var city_alert:=-1
var raid_alert:=-1
var lease_alert:=-1
var land_alert:=-1
var council_warning:=false
var winter_due:=false
var last_key: Array=[]
var age:=0.
var feedback_pos:=Vector2.ZERO
var cursor:=Vector2(-100,-100)
var open_book:=false
var hover:=-1

func setup(root: Node, state: March, models: Columns) -> void:
	game=root
	sim=state
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	chronicle=Chronicle.new(self)
	list=Roster.new(root,state)
	center_card=Center.new(root,state)
	figures=models
	figures.joined.connect(func(): updated(sim.message))
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func layout(w: float,h: float) -> void:
	top=game.panel(game.hud,w-358,17,247,68,Color("102526f5"),game.LINE,6)
	diplomacy_button=game.button(top,"",6,8,55,52,game.diplomacy.open,"dip","active","Дипломатия   ·   F2")
	diplomacy_button.name="Diplomacy"
	lands_button=game.button(top,"",66,8,55,52,game.land_window.open,"city","flat","Мои земли   ·   F6")
	lands_button.name="Holdings"
	game.button(top,"",126,8,55,52,book,"book","flat","Летопись   ·   B")
	game.button(top,"",186,8,55,52,game.menu,"menu","flat","Меню   ·   Esc")
	end_turn=game.button(game.hud,"Завершить сезон",w-268,h-75,248,56,next_season,"next","gold","Завершить сезон   ·   T для выбора, Enter для подтверждения")
	alert=game.button(game.hud,"",w-268,h-122,248,40,open_alert,"","active")
	alert.hide()
	food_aid=game.button(game.hud,"Снабжение",w-268,h-169,248,40,open_food,"herd","active")
	food_aid.name="FoodAid"
	food_aid.hide()
	visitor=game.button(game.hud,"Просители   ·   F8",w-268,96,248,42,book.bind(1),"people","active")
	goal=game.button(game.hud,"Цели похода   ·   J",w-268,96,248,42,book.bind(2),"flag","flat")
	notice=game.panel(game.hud,(w-626)*.5,96,626,40,Color("102526f5"),game.LINE,6)
	notice.visible=false
	notice.mouse_filter=Control.MOUSE_FILTER_IGNORE
	prompt=game.label(notice,"",14,2,598,36,16,game.MILK,game.strong,HORIZONTAL_ALIGNMENT_CENTER)
	prompt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	shade=game.panel(game.hud,0,0,w,h,Color("0615157a"))
	journal=game.panel(shade,(w-Chronicle.W)*.5,(h-Chronicle.H)*.5,Chronicle.W,Chronicle.H,game.DEEP,game.GOLD,7)
	shade.visible=open_book
	if open_book:
		game.window_focus(shade,true)
		chronicle.panel=journal
		chronicle.render()
	refresh_text()

func book(tab:=0) -> void:
	if game.help.visible: return
	if open_book:
		if chronicle.page==3: sim.ambitions.continue_reign()
		open_book=false
		refresh_text()
		shade.hide()
		game.window_focus(shade,false)
		return
	if sim.encounter or sim.ending or warning: return
	game.sounds.play("page")
	chronicle.show(tab)

func conclusion() -> void:
	if sim.encounter or sim.ending or sim.court.pending or open_book: return
	if not sim.realm.defeated and not sim.ambitions.pending: return
	game.hidden_ui=false
	game.get_node("HUD").show()
	game.sounds.play("defeat" if sim.realm.defeated else "victory")
	chronicle.result(0 if sim.realm.defeated else sim.ambitions.pending)

func refresh_text() -> void:
	refresh_alert(game.resources.refresh())
	for control: Button in [end_turn,diplomacy_button,lands_button]:
		if not is_instance_valid(control) or control.disabled==sim.realm.defeated: continue
		control.disabled=sim.realm.defeated
		control.mouse_default_cursor_shape=Control.CURSOR_ARROW if control.disabled else Control.CURSOR_POINTING_HAND
		if control.disabled:
			control.set_meta("order_hint",control.tooltip_text)
			control.tooltip_text="Поход окончен"
		else:
			control.tooltip_text=control.get_meta("order_hint","")
	game.month_button.text=sim.date()
	game.season_icon.texture=Icons.get_icon(["spring","season","autumn","winter"][sim.season%4])
	game.banner.refresh()
	game.map_tools.refresh()

func open_alert() -> void:
	if city_alert>=0:
		game.budget_window.open_councils(city_alert)
	elif occupation_alert>=0:
		game.land_window.open(sim.realm.lands.holds[occupation_alert].source)
	elif land_alert>=0:
		game.land_window.open(land_alert)
	elif raid_alert>=0:
		game.land_window.open(raid_alert)
	elif lease_alert>=0:
		game.land_window.open(lease_alert)
	elif council_warning:
		game.diplomacy.open()
		game.diplomacy.choose(2)
		if winter_due:
			if sim.politics.active: game.diplomacy.gathering.domestic.open(10)
			else: game.diplomacy.council.page("move")
	elif border_warning:
		game.diplomacy.open()
		game.diplomacy.choose(1)
	elif blocked_partner>=0: game.budget_window.open_markets(blocked_partner)
	else: game.budget_window.open()

func open_food() -> void:
	if supply_site>=0: game.budget_window.open_food(supply_site)

func food_alert(q: Dictionary) -> void:
	supply_site=-1
	food_aid.hide()
	if sim.realm.defeated or sim.encounter: return
	var needs: Array[Dictionary]=[]
	for s: Dictionary in q.sites:
		if s.get("held",false): continue
		if s.shortage or (sim.realm.provision<0 and March.Economy.Provisions.near_shortage(s)):
			needs.append(s)
	if needs.is_empty(): return
	# Address the most urgent settlement first. Keep the forecast read-only.
	needs.sort_custom(func(a: Dictionary,b: Dictionary)->bool: return a.shortage>b.shortage if a.shortage!=b.shortage else a.id<b.id)
	var first:=needs[0]
	supply_site=first.id
	var caption: String=game.budget_window.short_name(first)
	food_aid.text=("Голод · " if first.shortage else "Мало еды · ")+caption+(" +%d"%(needs.size()-1) if needs.size()>1 else "")
	food_aid.add_theme_color_override("font_color",game.RED if first.shortage else game.GOLD)
	var lines:=PackedStringArray()
	for site in needs:
		if site.shortage:
			lines.append("%s · Нехватка скота %s"%[site.title,game.num(site.shortage)])
			lines.append(game.budget_window.losses(q,site))
		else:
			lines.append("%s · Остаток скота %s, расход за сезон %s"%[site.title,game.num(site.herd),game.num(March.Economy.Provisions.demand(site))])
	lines.append("Помощь роду · F6" if supply_site in March.World.KIN else "Помощь Бозтау · F2" if supply_site==March.Homes.TRIBE else "Открыть ярмарку")
	food_aid.tooltip_text=game.shortcut_hint("\n".join(lines))
	food_aid.position.y=alert.position.y-(47 if alert.visible else 0)
	food_aid.show()

func refresh_alert(q: Dictionary) -> void:
	if sim.realm.defeated:
		for badge: Button in [visitor,goal,alert,food_aid]: badge.hide()
		supply_site=-1
		contract=-1
		market_lines=[]
		return
	var v:=sim.petitions.current
	visitor.visible=not v.is_empty() and not sim.realm.defeated and not sim.encounter and not sim.court.pending
	if visitor.visible:
		visitor.tooltip_text=Chronicle.phrase(v.id,"title",v.site)+"   ·   До конца сезона «"+sim.calendar(v.expires)+"»"
	var a:=sim.ambitions
	goal.visible=not sim.realm.defeated and not sim.encounter and (a.chosen>0 or sim.season<4)
	goal.position.y=144 if visitor.visible else 96
	goal.text=game.shortcut_hint("Цели похода   ·   J")
	if a.chosen==March.Ambitions.OATH:
		goal.text="Союз   ·   Роды %d / 3"%a.cohort(sim).size()
	elif a.chosen==March.Ambitions.TRADE:
		goal.text="Торговля   ·   %d / 8"%a.streak
	goal.tooltip_text=March.Ambitions.NAMES[a.chosen]+game.shortcut_hint("   ·   Цели похода   ·   J")
	if a.chosen==March.Ambitions.ROLE:
		goal.text=sim.politics.title_of_goal()
		goal.tooltip_text=sim.politics.objective(sim.politics.origin())+game.shortcut_hint("   ·   J")
	var r:=sim.realm
	var risks:=PackedStringArray()
	lease_alert=-1
	market_lines=q.get("links",[])
	blocked_partner=-1
	var focus_alive:=false
	for shipment: Dictionary in market_lines:
		if shipment.id==contract: focus_alive=true
		if shipment.why and blocked_partner<0: blocked_partner=shipment.id
	if not focus_alive: contract=-1
	if sim.rivals.warning>=0: risks.append("Угроза набега · F2")
	if sim.passage and sim.accords.status!=March.Treaties.VASSAL and sim.accords.remaining(sim.season)==1:
		risks.append("Истекает проход · F2")
	for id: int in sim.forces:
		if sim.exit_only(id):
			risks.append("Выход из округа · F2")
			break
	border_warning=not risks.is_empty() and not q.crisis
	if not q.freight.open: risks.append(q.freight.reason)
	if blocked_partner>=0 and not q.crisis: risks.append("Нет поставки · F7")
	if q.crisis: blocked_partner=-1
	if q.gold_gap: risks.append("Не хватает золота")
	for s: Dictionary in q.sites:
		if s.pasture>=0 and s.pasture<q.pastures.size() and q.pastures[s.pasture].coverage<1. and not risks.has("Мало корма на выпасе"): risks.append("Мало корма на выпасе")
	if not r.lost_camp:
		if r.grazing_until==sim.season+1: risks.append("Истекает право выпаса")
		var land:=r.pasture(r.camp)
		if not r.packed and land>=3:
			var owner: int=March.Homes.Grazing.owners[land]
			if owner>=0 and r.lands.seats[owner].lease==sim.season+1: lease_alert=owner
		var protected:=March.Homes.Grazing.shelter(land) or sim.petitions.sheltered(land,sim.season+int(sim.season%4==2))
		if sim.season%4>=2 and (r.packed or not protected): risks.append("Зима без укрытия" if sim.season%4==3 else "Впереди зима")
		if sim.guard==0: risks.append("Орда без охраны")
		if r.packed: risks.append("Обоз без выпаса")
	council_warning=r.clan.leaving(sim) or r.clan.offers(sim) or q.council.warning
	if council_warning:
		risks.insert(0,"Род готов уйти · F2" if r.clan.leaving(sim) else "Присяга рода · F2" if r.clan.offers(sim) else "Риск ухода · F2")
	winter_due=q.has("lease_due")
	if winter_due:
		council_warning=true
		risks.insert(0,"Выпас Бозтау −%d · F2"%March.Homes.GRAZING_FEE)
		if March.Economy.winter_offer(sim,true).short: risks.append("На зимовке мало корма")
	if lease_alert>=0: risks.insert(0,"Истекает выпас · F6")
	raid_alert=March.Patrols.warning(sim)
	if raid_alert>=0:
		risks.insert(0,"Угроза набега · F6" if r.lands.seats[raid_alert].pressure else "Ждут защиты · F6")
	land_alert=r.lands.danger(sim)
	if land_alert>=0: risks.insert(0,"Риск раскола · F6" if March.Frontier.Unions.danger(sim)>=0 else March.Frontier.name_of(land_alert)+" уходит · F6")
	occupation_alert=March.Occupation.first(r.lands)
	if occupation_alert>=0: risks.insert(0,"Занят город · F6")
	city_alert=March.Councils.danger(sim)
	if city_alert>=0: risks.insert(0,"Город уходит · F3")
	alert.visible=not risks.is_empty() and not sim.realm.defeated and not sim.encounter
	food_alert(q)
	if alert.visible:
		alert.text=game.shortcut_hint(risks[0])+("   +%d"%(risks.size()-1) if risks.size()>1 else "")
		alert.tooltip_text="\n".join(risks)+("\n"+March.Councils.warning(city_alert) if city_alert>=0 else "\nМои земли   ·   F6" if occupation_alert>=0 or land_alert>=0 or raid_alert>=0 or lease_alert>=0 else "\nБозтау   ·   F2" if council_warning else "\nПродлить проход   ·   F2" if border_warning else "\nДальние рынки   ·   F7" if blocked_partner>=0 else "\nПрогноз хозяйства   ·   F3")
		alert.tooltip_text=game.shortcut_hint(alert.tooltip_text)
		alert.add_theme_color_override("font_color",game.RED if q.crisis or city_alert>=0 or occupation_alert>=0 or land_alert>=0 or raid_alert>=0 else game.GOLD)

func tell(message: String,bad:=false) -> void:
	message=game.shortcut_hint(message)
	prompt.text=message
	if message:
		var font:=prompt.get_theme_font("font")
		var fs:=prompt.get_theme_font_size("font_size")
		var height:=font.get_multiline_string_size(message,HORIZONTAL_ALIGNMENT_CENTER,prompt.size.x,fs).y
		prompt.size.y=maxf(36.,height+12.)
		notice.size.y=prompt.size.y+4.
	prompt.add_theme_color_override("font_color",game.RED if bad else game.MILK)
	notice.visible=message!=""

func updated(text: String="",bad:=false) -> void:
	cancel_aim()
	warning=""
	if text:
		tell(text,bad)
		age=4.7 if bad else 3.0
		feedback_pos=cursor
	else:
		age=0.
		tell("")
	refresh_text()
	game.show_detail()

func deselect() -> void:
	center_card.page=Center.TROOPS
	sim.choose(-1)
	figures.refresh()
	updated()

func choose(id: int,focus:=false) -> void:
	if id not in sim.forces: return
	if figures.active>=0: figures.finish()
	game.map_text.selected=-1
	game.follow=false
	center_card.page=Center.TROOPS
	sim.choose(id)
	figures.refresh()
	updated()
	if not focus and game.view.zoom_goal>=380. and game.view.goal.length()<24.:
		game.view.goal=game.overview_center()
	if focus:
		var p: Vector2=sim.forces[id].p
		game.view.preset(1)
		game.view.goal=p
		game.sync()
	game.sounds.play("tap")

func cycle() -> void:
	var ids: Array=[]
	for id: int in sim.forces:
		if not sim.forces[id].foreign: ids.append(id)
	if ids.is_empty():
		game.select(sim.realm.support())
		return
	choose(ids[(ids.find(sim.selected)+1)%ids.size()],true)

func next_season() -> void:
	if game.hidden_ui or game.land_window.visible or game.court_window.visible or game.session.visible or game.diplomacy.visible or game.banner.active or game.map_tools.opened: return
	if sim.court.pending:
		game.court_window.open()
		return
	if sim.politics.local and sim.politics.mandate.choice>=0:
		game.banner.open()
		return
	if sim.ending or game.command_window.visible or game.budget_window.visible or sim.encounter or sim.realm.defeated or open_book or game.help.visible or warning or not sim.meetings.is_empty(): return
	end_turn.release_focus()
	figures.finish()
	play_motions(sim.end_season(not game.preferences.data.fast_turns))

func play_motions(motions: Array) -> void:
	if sim.ending and sim.rivals.observing and sim.rivals.scene:
		figures.play_orders(motions)
		game.turn_show.watch()
		return
	game.turn_show.restore_view()
	var changed: bool=game.month_button.text!=sim.date()
	if sim.realm.packed and game.map_text.selected==CAMP and sim.selected<0:
		game.map_text.selected=-1
		sim.choose(0)
	game.winter=sim.season%4==3
	if changed and sim.previous_budget:
		game.places.caravan.restart()
		game.follow=false
		var shipment: Dictionary=sim.previous_budget.freight
		delivering=shipment.present and motions.any(func(o: Dictionary) -> bool: return o.actor==shipment.guard)
		figures.delivery=shipment.guard if delivering else -1
	figures.play_orders(motions)
	game.sync()
	updated("Охрана сопровождает караван через Шу" if delivering and changed else sim.message)
	if delivering and changed: game.detail.hide()
	if sim.encounter: game.battle_window.begin()
	elif changed:
		game.sounds.play("season")
		game.session.checkpoint()
		if sim.court.pending: game.court_window.open()
		elif sim.politics.local and sim.politics.mandate.choice>=0 and not sim.ambitions.pending: game.banner.open()
	conclusion()

func confirm(action: String) -> void:
	if open_book: book()
	cancel_aim()
	warning=action
	game.show_detail()

func action_prompt(host: Panel) -> void:
	var supply:=warning=="source"
	var reset:=warning=="reset"
	host.size=Vector2(532,223)
	var title: String="Снабжение армии" if supply else "Начать заново?" if reset else "Забрать всю охрану?"
	var msg: String="После ухода отрядов ставку некому будет защищать."
	if reset: msg="Вы потеряете весь несохранённый прогресс похода."
	if supply: msg="Какое хозяйство будет снабжать объединённое войско?"
	game.art(host,game.BADGE if reset else Crests.plates[Crests.WAGON if supply else Crests.CAMP],23,14,56,56)
	game.label(host,title,89,19,371,46,25,game.MILK,game.bold)
	game.ornament(host,23,81,486)
	game.label(host,msg,24,94,486,43,18,game.TEXT)
	if supply:
		var n:=0
		for id: int in sim.realm.centres():
			if not sim.realm.controls(id): continue
			var title_text: String=March.Frontier.name_of(id) if id in March.Frontier.SEATS else {9:"Ханская ставка",6:"Аккала",10:"Бозтау"}[id]
			var pick: Button=game.button(host,title_text,24 if n%2==0 else 272,147+56*(n>>1),236,48,source.bind(id),"","flat")
			game.art(pick,Crests.plates[Crests.landmark(id)],8,3,42,42)
			n+=1
		host.size.y=167.+56.*ceili(n/2.)
		game.button(host,"",464,17,44,44,updated,"close","bare","Отмена   ·   Esc").grab_focus()
		return
	game.button(host,"Отмена",24,146,216,52,updated,"","flat","Отмена   ·   Esc").grab_focus()
	game.button(host,"Подтвердить",252,146,256,52,accept,"","war")

func source(site: int) -> void:
	pending_action.supply=site
	execute(pending_action,true)

func accept() -> void:
	match warning:
		"last": execute(pending_action,true)
		"reset":
			warning=""
			if sim.politics.active:
				game.show_detail()
				game.session.open()
				game.session.choice.open(game.session)
				return
			if sim.rivals.active:
				game.session.begin()
				return
			sim.reset()
			game.session.saves.last_turn=-1
			game.session.restore_scene({})
			game.sync()
			updated("Начало похода · весна 1465 года")

func divide() -> void:
	if figures.active>=0: figures.finish()
	sim.divide()
	figures.refresh()
	updated(sim.message)

func exit_button(host: Panel,y: int) -> void:
	var order:=sim.exit_order(sim.selected)
	exit_line=order.get("path",PackedVector2Array())
	if order.has("future") and not order.future.is_empty(): exit_line.append_array(order.future.slice(1))
	var tip: String=order.get("error","Автоматически в конце сезона. Можно продлить проход в F2.")
	if order.has("cost"): tip=("Выход за %.1f ОД"%order.full_cost).replace(".",",")+". "+tip
	game.button(host,"Выйти из округа",15,y,329,41,leave,"move","active",tip,order.get("cost",0.)<.0001)

func leave() -> void:
	if figures.active>=0: figures.finish()
	var order:=sim.leave_district(sim.selected)
	if order.has("error"):
		updated(order.error,true)
		return
	game.sounds.play("horse" if order.mounted else "foot")
	play_motions([order])

func hire() -> void:
	if figures.active>=0: figures.finish()
	var order:=sim.freight.hire(sim)
	if order.has("error"):
		updated(order.error,true)
		return
	game.map_text.selected=-1
	game.follow=false
	delivering=false
	game.places.caravan.restart()
	game.sounds.play("accord")
	play_motions([order])

func recall() -> void:
	if figures.active>=0: figures.finish()
	if sim.freight.cancel(sim):
		figures.refresh()
		updated(sim.message)

func army_controls(host: Panel) -> void:
	var u: Dictionary=sim.forces[sim.selected]
	var mine:=not bool(u.foreign)
	var name_text: String=sim.patrol_title(u) if not mine else ("Войско хана" if u.foot and u.horse else ("Пехота хана" if u.foot else "Конница хана"))
	var captain:=sim.leaders.leading(u)
	if u.leader>=0: name_text=captain.army
	elif mine and Columns.banner_id(u) in March.World.KIN: name_text="Конница  ·  "+March.Frontier.name_of(Columns.banner_id(u))
	host.visible=true
	game.label(host,name_text,16,9,285,33,22,game.MILK,game.bold)
	game.button(host,"",307,7,40,35,game.select.bind(-1),"close","bare")
	Faces.show(game,host,captain,14,46,54)
	game.label(host,captain.name,77,45,137,29,18,game.GOLD,game.strong)
	var rank: String="Старший отряда" if u.leader<0 else "Полководец   "+March.Commanders.RANK[captain.level]
	game.label(host,rank,77,72,140,24,15,game.MUTED)
	if mine:
		var tip: String="Назначить полководца всему войску" if u.leader<0 else captain.trait+"  ·  "+captain.effect+"\nОпыт   "+str(captain.xp)
		game.button(host,"Полководцы",211,54,133,39,game.command_window.open,"","active",tip,not sim.meetings.is_empty() or sim.freight.assigned(u.id))
	var y:=list.draw_list(host)
	if not mine and u.source in March.Frontier.SEATS:
		game.button(host,"Переговоры   ·   F6",15,y,329,41,game.land_window.open.bind(u.source),"dip","flat")
		y+=47
	if not mine or not sim.meetings.is_empty():
		host.size.y=y+10
		return
	if sim.realm.owned or sim.realm.clan.joined or u.source!=CAMP or sim.realm.lands.seats.values().any(func(s: Dictionary) -> bool: return s.attached):
		game.label(host,"Снабжение   ·   "+(March.Frontier.name_of(u.source) if u.source in March.Frontier.SEATS else {6:"Аккала",9:"Ханская ставка",10:"Бозтау"}.get(u.source,"Нет центра")),15,y,329,26,15,game.MUTED)
		y+=31
	if sim.exit_only(u.id):
		exit_button(host,y)
		host.size.y=y+53
		return
	if sim.freight.assigned(u.id):
		game.button(host,"Отменить сопровождение",15,y,329,41,recall,"trade","active","Восстановить остаток ОД после подхода к каравану")
		host.size.y=y+53
		return
	if not u.plan.is_empty():
		var when: String=["весны","лета","осени","зимы"][u.plan.due%4]
		game.label(host,"Переход в конце "+when,16,y,208,39,16,game.GOLD,game.strong)
		game.button(host,"Отменить",230,y,114,39,stop_march,"","flat","Отменить переход")
		y+=47
	if not sim.war and u.plan.is_empty() and sim.freight.guard<0:
		var quote:=sim.freight.offer(sim)
		if not quote.has("error"):
			var tip: String="До каравана и ворот Аккалы %.1f ОД. Остаток до смены сезона уйдёт на проводку. Плата за доставку 5 золота."%quote.cost
			game.button(host,"Сопроводить караван Шу   ·   +5",15,y,329,41,hire,"trade","flat",tip)
			y+=48
	if March.can_divide(u):
		game.button(host,"Отделить выбранных" if sim.partial() else "Разделить армию",15,y,329,41,divide,"split","flat","Разделить на месте",sim.marked.size()==u.rows.size())
		y+=48
	for id: int in sim.forces:
		var other: Dictionary=sim.forces[id]
		if id==u.id or sim.freight.assigned(id) or other.foreign or u.p.distance_to(other.p)>.03: continue
		game.button(host,"Соединить с отрядом · %d"%March.number(other),15,y,329,38,join.bind(id),"merge","active")
		y+=45
		break
	host.size.y=y+10

func stop_march() -> void:
	sim.cancel_plan()
	updated(sim.message)

func join(id: int) -> void:
	execute({"p":Vector2.ZERO,"join":id,"back":false})

const OFFSETS:=[
	Vector2(0,-24),Vector2(0,-66),Vector2(62,0),Vector2(-62,0),Vector2(0,48),
	Vector2(-64,-54),Vector2(64,-54),Vector2(-64,54),Vector2(64,54),Vector2(0,-108),
	Vector2(99,-24),Vector2(-99,-24),Vector2(-99,-72),Vector2(99,-72),Vector2(0,96),
	Vector2(99,24),Vector2(-99,24),Vector2(99,72),Vector2(-99,72),Vector2(0,-150),
	Vector2(159,0),Vector2(-159,0),Vector2(159,-48),Vector2(-159,-48),Vector2(159,48),Vector2(-159,48),
	Vector2(159,-96),Vector2(-159,-96),Vector2(159,96),Vector2(-159,96),Vector2(0,144)
]

func reserve(shapes: Array[Rect2]) -> void:
	badges.clear()
	for holder: Control in [visitor,goal,alert,food_aid,game.banner.news]:
		if holder.visible: shapes.append(holder.get_rect())
	var order:=sim.forces.keys()
	if sim.selected in order:
		order.erase(sim.selected)
		order.push_front(sim.selected)
	var bounds:=Rect2(Vector2.ONE*4,size-Vector2.ONE*8)
	for id: int in order:
		if not figures.columns.has(id): continue
		var pos: Vector3=figures.columns[id].position
		var head: Vector2=game.view.unproject_position(pos+Vector3.UP*4.3)
		if not bounds.grow(30.).has_point(head) and not bounds.has_point(game.view.unproject_position(pos)): continue
		for offset: Vector2 in OFFSETS:
			var rect:=Rect2(head.round()+offset-Vector2(45,18),Vector2(90,36))
			if not bounds.encloses(rect): continue
			var fits:=true
			for used in shapes:
				if used.grow(4).intersects(rect):
					fits=false
					break
			if fits:
				badges[id]=rect
				shapes.append(rect)
				break

	# Keep site titles clear of nearby figure groups at close zoom.
	if game.view.size<48.:
		for id: int in sim.forces:
			if id not in figures.columns: continue
			var center: Vector2=game.view.unproject_position(figures.columns[id].position)
			var extent: Vector2=Vector2(2.2,2.0)*size.y/game.view.size
			shapes.append(Rect2(center-extent,extent*2.))

func pick(pos: Vector2) -> int:
	for id: int in badges:
		if id in sim.forces and badges[id].has_point(pos): return id
	# A name or shield in the foreground takes precedence over 3D figures
	# underneath. This matters when an army is standing in the city gate.
	if game.map_text.sign_at(pos)>=0: return -1
	var pixels: float=size.y/game.view.size
	var nearest: float=maxf(12.,pixels*1.65)
	var chosen:=-1
	for id: int in sim.forces:
		if id not in figures.columns: continue
		var p: Vector3=figures.columns[id].position
		var a: Vector2=game.view.unproject_position(p)
		var b: Vector2=game.view.unproject_position(p+Vector3.UP*3.8)
		var d:=Geometry2D.get_closest_point_to_segment(pos,a,b).distance_to(pos)
		if id==0:
			for i in 4:
				var cart: Vector3=figures.columns[0].get_child(i).global_position
				d=minf(d,pos.distance_to(game.view.unproject_position(cart+Vector3.UP)))
		elif d<nearest+pixels*10.:
			# Include the actual flank, including the tail of a file on a bridge.
			# Keep the centre forgiving without making the entire field clickable.
			var company: Node3D=figures.columns[id]
			for i in company.get_child_count()-1:
				var figure: Node3D=company.get_child(i)
				var base:=figure.global_position
				var height:=2.37 if figure.mounted else 1.67
				var feet: Vector2=game.view.unproject_position(base)
				var helmet: Vector2=game.view.unproject_position(base+Vector3.UP*height)
				var distance:=Geometry2D.get_closest_point_to_segment(pos,feet,helmet).distance_to(pos)
				if figure.mounted:
					var body:=base+Vector3.UP*1.11
					var axis:=figure.global_basis.x
					var rump: Vector2=game.view.unproject_position(body-axis*.75)
					var muzzle: Vector2=game.view.unproject_position(body+axis*1.16+Vector3.UP*.23)
					distance=minf(distance,Geometry2D.get_closest_point_to_segment(pos,rump,muzzle).distance_to(pos))
				if distance<maxf(4.,pixels*(.55 if figure.mounted else .42)): d=minf(d,distance)
		if d<nearest:
			nearest=d
			chosen=id
	return chosen

func intent(pos: Vector2) -> Dictionary:
	var id:=pick(pos)
	if id!=-1 and (not sim.own() or id==sim.selected or (sim.forces[id].foreign and not sim.hostile(sim.forces[id]))):
		return {"select":id}
	var site: int=game.map_text.locate(pos) if id==-1 else -1
	if site==Places.CARAVAN and sim.own() and sim.selected>0:
		return {"p":March.SilkRoad.MUSTER,"target":site,"join":-1,"back":false,"approach":"Сопровождать"}
	if not sim.own() or site==Places.CARAVAN:
		return {"site":site}
	var hit: Vector3=game.view.at(pos)
	var point:=Vector2(hit.x,hit.z)
	if site==0: point=sim.nav.crossing_target(March.Routes.BRIDGE)
	if site==2: point=sim.nav.crossing_target(March.Routes.FORD)
	if site==1:
		var pass_at: Vector3=game.map_text.world(1)
		point=Vector2(pass_at.x,pass_at.z)
	var approach:=""
	if March.Homes.Grazing.index(site)>=0:
		var pasture: Vector3=game.map_text.world(site)
		point=Vector2(pasture.x,pasture.z)
	elif site==CAMP: point=sim.realm.rally
	elif site>=Places.World.SPAN:
		var span: Dictionary=Places.World.crossings[site-Places.World.SPAN]
		point=sim.nav.crossing_target([span.a,span.b])
		approach="Через брод" if span.ford else "Через мост"
	elif site>=Places.FIRST:
		var entry: Array=game.field.sites[site-Places.FIRST].approach
		point=Vector2(entry[0],entry[1])
		approach="К воротам" if site==6 or site in Places.World.CAPITALS else ("К кочевью" if site==10 or site in Places.World.KIN else "К деревне")
	return {"p":point,"join":-1 if id==0 else id,"back":site==CAMP or id==0,"approach":approach,"target":site}

func click(pos: Vector2) -> void:
	if warning:
		updated()
		return
	if game.map_tools.pick(pos): return
	var id:=pick(pos)
	if id!=-1: choose(id)
	else: game.select(game.map_text.locate(pos))

func execute(action: Dictionary,confirmed:=false) -> void:
	if figures.active>=0: figures.finish()
	var site: int=action.get("target",-1)
	if site==Places.CARAVAN:
		hire()
		return
	if not confirmed and sim.station==CAMP and sim.dispatching() and sim.marked.size()==sim.reserve.size():
		if not sim.preview(action.p,action.join,action.back,site).has("error"):
			pending_action=action
			confirm("last")
			return
	if action.join>0 and action.join in sim.forces and not action.has("supply"):
		var to: Dictionary=sim.forces[action.join]
		if not to.foreign and to.source!=sim.movers().source and sim.realm.controls(to.source) and sim.realm.controls(sim.movers().source):
			if not sim.preview(action.p,action.join,action.back,site).has("error"):
				pending_action=action
				confirm("source")
				return
	var order:=sim.commit(action.p,action.join,action.back,site,action.get("supply",-1))
	if order.has("error"):
		updated(order.error,true)
		return
	game.guide.ordered(order.actor)
	game.map_text.selected=-1
	center_card.page=Center.TROOPS
	game.sounds.play("horse" if order.mounted else "foot")
	play_motions([order])

func over_map(pos: Vector2) -> bool:
	if game.land_window.visible or game.command_window.visible or game.budget_window.visible or sim.encounter or game.hidden_ui or game.help.visible or open_book or warning or not get_rect().has_point(pos): return false
	for control: Control in game.hud.get_children():
		if control.visible and control.mouse_filter!=Control.MOUSE_FILTER_IGNORE and control.get_rect().has_point(pos): return false
	return true

func begin_aim(pos: Vector2) -> void:
	if not sim.own() or game.view.drag or not over_map(pos) or not sim.meetings.is_empty(): return
	if figures.active>=0: figures.finish()
	aiming=true
	pointer=pos
	age=0.
	preview_at(pos)

func cancel_aim() -> void:
	if aiming: tell("")
	aiming=false
	last_order={}
	last_key=[]
	queue_redraw()

func release_aim(pos: Vector2) -> void:
	if not aiming: return
	cancel_aim()
	if not sim.own() or not over_map(pos): return
	var action:=intent(pos)
	if action.has("p"): execute(action)
	elif action.get("select",-1)!=sim.selected: updated(reason(action),true)

func reason(action: Dictionary) -> String:
	if action.has("site"): return "Караван можно осмотреть левой кнопкой"
	if action.select==sim.selected: return "Выберите место назначения"
	return "Дозор нейтрален. Объявление войны требует подтверждения."

func trade_hint() -> String:
	if contract<0 or game.route_mode!=1: return ""
	for leg: Dictionary in market_lines:
		if leg.id!=contract or not leg.enemy: continue
		var report:=sim.realm.lands.markets.projection(sim,market_lines,last_order,contract)
		if not report: return ""
		last_order.cover=report
		var state: String="Путь открыт" if report.open else "Путь закрыт"
		var now:=Markets.tally(market_lines)
		return "\n%s   ·   Рейсы %d/%d   ·   Доход %d → %d до хода соседей"%[state,report.opened,report.total,now.amount,report.amount]
	return ""

func preview_at(pos: Vector2) -> void:
	if not aiming: return
	if not over_map(pos):
		last_order={}
		last_key=[]
		tell("Верните курсор на карту или отпустите ПКМ для отмены")
		return
	var action:=intent(pos)
	if not action.has("p"):
		last_order={}
		last_key=[]
		tell(reason(action))
		return
	var key:=[action.p,action.join,action.back,action.approach,action.target,sim.generation]
	if key==last_key: return
	last_key=key
	if action.target==Places.CARAVAN:
		var offer:=sim.freight.offer(sim)
		if offer.has("error"):
			last_order={}
			tell(offer.error,true)
			return
		last_order={"enemy":-1,"path":offer.approach.path,"future":offer.path}
		tell(("Караван Шу   ·   %.1f ОД до ворот   /   при доставке +5 золота"%offer.cost).replace(".",","))
		return
	last_order=sim.preview(action.p,action.join,action.back,action.target)
	if last_order.has("error"):
		tell(last_order.error,true)
		return
	if action.approach and last_order.action=="Перейти": last_order.action=action.approach
	var via: String="  ·  "+last_order.crossing if last_order.crossing else ""
	if last_order.has("pitch"):
		var check: String=last_order.pitch
		if not check: check="Стоянка у тракта" if last_order.road_near else "Стоянка вдали от тракта"
		if not last_order.pitch and last_order.has("rent_due"): check+="  ·  %d золота за выпас"%last_order.rent_due
		tell(("%.1f ОД   /   останется %.1f   /   %s"%[last_order.cost,last_order.after,check]).replace(".",","),last_order.pitch!="")
	elif not last_order.future.is_empty():
		tell(("%s%s   /   сейчас %.1f ОД   /   в пути ещё ≈ %.1f"%[last_order.action,via,last_order.cost,last_order.full_cost-last_order.cost]).replace(".",",")+trade_hint())
	else:
		tell(("%s%s    /    %.1f ОД    /    останется %.1f"%[last_order.action,via,last_order.cost,last_order.after]).replace(".",",")+trade_hint(),last_order.enemy>=0)

func _input(event: InputEvent) -> void:
	# Use the same viewport coordinates as map presses, also between
	# separate frames for hover, press and release.
	if event is InputEventMouse: cursor=event.position

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_MOUSE_EXIT: cursor=Vector2(-100,-100)

func _process(dt: float) -> void:
	if game.land_window.visible or game.court_window.visible or game.session.visible: return
	if not game.help.visible and not open_book and not game.diplomacy.visible and not game.budget_window.visible:
		figures.tick(dt)
		if delivering:
			if figures.delivery<0:
				if game.places.caravan.arrive(dt,sim.previous_budget.freight.open):
					delivering=false
					if sim.previous_budget.freight.fee: game.sounds.play("trade")
					if not game.detail.visible and sim.selected==sim.previous_budget.freight.guard:
						updated(sim.message)
			elif figures.active==figures.delivery and figures.distance>0:
				game.places.caravan.accompany(figures.progress/figures.distance,figures.route[-1])
		age-=dt
	hover=pick(cursor)
	if aiming:
		preview_at(pointer)
	elif age<=0. or (cursor.distance_to(feedback_pos)>18. and figures.active<0):
		age=0.
		if notice.visible: tell("")
	queue_redraw()

func project(p: Vector2) -> Vector2:
	return game.view.unproject_position(figures.surface(p)+Vector3.UP*.18)

func stroke(points: PackedVector2Array,tint: Color,thickness: float) -> void:
	game.map_text.draw_polyline(points,Color("142522cf"),thickness+2.8,true)
	game.map_text.draw_polyline(points,tint,thickness,true)

func ring(p: Vector2,r: float,col: Color) -> void:
	var points:=PackedVector2Array()
	for i in 65: points.append(project(p+Vector2.RIGHT.rotated(i*TAU/64.)*r))
	stroke(points,col,2.)

func projected_path(path: PackedVector2Array) -> PackedVector2Array:
	var points:=PackedVector2Array([project(path[0])])
	for i in range(1,path.size()):
		var count:=maxi(1,ceili(path[i-1].distance_to(path[i])))
		for j in range(1,count+1):
			points.append(project(path[i-1].lerp(path[i],float(j)/count)))
	return points

func dotted_path(path: PackedVector2Array) -> void:
	if path.size()<2: return
	var beyond:=projected_path(path)
	var until:=0.
	for i in range(1,beyond.size()):
		var d:=beyond[i-1].distance_to(beyond[i])
		while until<d:
			var dot:=beyond[i-1].lerp(beyond[i],until/d)
			game.map_text.draw_circle(dot,3.6,game.DEEP,true,-1,true)
			game.map_text.draw_circle(dot,2.3,game.MILK,true,-1,true)
			until+=10.
		until-=d
	game.map_text.draw_circle(beyond[-1],10.,game.DEEP,true,-1,true)
	game.map_text.draw_circle(beyond[-1],7.,game.MILK,false,2.5,true)

func itinerary() -> void:
	var points:=projected_path(last_order.path)
	var tint: Color=game.RED if last_order.enemy>=0 else Color("ffda82")
	dotted_path(last_order.future)
	if points.size()<2: return
	stroke(points,tint,3.3)
	var left:=16.
	for i in range(1,points.size()):
		var d:=points[i-1].distance_to(points[i])
		while left<d:
			game.map_text.draw_circle(points[i-1].lerp(points[i],left/d),2.8,game.MILK,true,-1,true)
			left+=16.
		left-=d
	game.map_text.draw_circle(points[-1],9.,game.DEEP,true,-1,true)
	game.map_text.draw_circle(points[-1],7.,tint,false,3.,true)

func destination_pin() -> void:
	if figures.active>=0 or sim.selected<0 or not sim.own() or aiming or sim.dispatching(): return
	if sim.freight.assigned(sim.selected):
		dotted_path(PackedVector2Array(March.SilkRoad.PATH))
		return
	if sim.exit_only(sim.selected):
		dotted_path(exit_line)
		return
	var plan: Dictionary=sim.forces[sim.selected].plan
	if plan.is_empty(): return
	var pos: Vector2=sim.forces[plan.join].p if sim.forces.has(plan.join) else plan.p
	dotted_path(plan.line)
	var pin:=project(pos)
	game.map_text.draw_circle(pin,7.,game.DEEP,true,-1,true)
	game.map_text.draw_circle(pin,4.,game.GOLD,true,-1,true)
	game.map_text.draw_line(pin,pin-Vector2(0.,31.),game.DEEP,4.,true)
	game.map_text.draw_line(pin,pin-Vector2(0.,31.),game.GOLD,2.,true)
	game.map_text.draw_colored_polygon([pin-Vector2(0,31),pin+Vector2(19,-25),pin-Vector2(0,19)],game.GOLD)

func draw_watch(canvas: Control,leg: Dictionary) -> void:
	var safe: bool=last_order.cover.open if aiming and last_order.has("cover") else not leg.why
	var tone: Color=game.GREEN if safe else game.GOLD
	var circle:=PackedVector2Array()
	for i in 65: circle.append(project(leg.where+Vector2.RIGHT.rotated(i*TAU/64.)*Markets.ESCORT_RADIUS))
	canvas.draw_polyline(circle,Color("142522ce"),4.3,true)
	canvas.draw_polyline(circle,tone,2.2,true)
	for i in range(0,64,8):
		canvas.draw_circle(circle[i],3.,game.DEEP,true,-1,true)
		canvas.draw_circle(circle[i],2.,tone,true,-1,true)

func draw_commerce(canvas: Control) -> void:
	if (game.route_mode!=1 and game.theme_layer!=game.map_tools.TRADE) or game.diplomacy.visible or (aiming and contract<0): return
	for leg: Dictionary in market_lines:
		if contract>=0 and contract!=leg.id: continue
		if leg.line.size()<2: continue
		if leg.enemy and contract==leg.id:
			draw_watch(canvas,leg)
		if aiming: continue
		var points:=PackedVector2Array()
		for p: Vector2 in leg.line: points.append(project(p))
		var tint: Color=game.RED if leg.why else (game.GREEN if leg.enemy else game.GOLD)
		var thickness:=3.1 if contract>=0 else 1.6
		canvas.draw_polyline(points,Color("142522cf"),thickness+2.8,true)
		canvas.draw_polyline(points,Color(tint,.87),thickness,true)
		if leg.why or leg.enemy:
			var p:=project(leg.where)
			if contract==leg.id and leg.enemy:
				p=project(leg.where+Vector2.DOWN.rotated(-game.view.bearing)*Markets.ESCORT_RADIUS)
			canvas.draw_circle(p,13.,game.DEEP,true,-1,true)
			if not leg.why:
				canvas.draw_polyline(PackedVector2Array([p+Vector2(-6,-1),p+Vector2(-1,5),p+Vector2(7,-5)]),tint,3.,true)
			else:
				canvas.draw_line(p-Vector2.ONE*6,p+Vector2.ONE*6,tint,3.,true)
				canvas.draw_line(p+Vector2(6,-6),p+Vector2(-6,6),tint,3.,true)

# Called in the captions canvas, before signs, to keep a route legible
# without tracing lines across a name or a grazing forecast.
func draw_routes() -> void:
	destination_pin()
	if figures.active<0:
		for unit: Dictionary in sim.forces.values():
			if unit.id==sim.selected and unit.id!=0: ring(unit.p,2.15,game.GOLD)
			if sim.hostile(unit): ring(unit.p,March.CONTACT,game.RED)
		if aiming and last_order.has("path"): itinerary()

func border_for(id: int) -> Color:
	if sim.selected==id or hover==id: return game.MILK
	return game.RED if sim.hostile(sim.forces[id]) else game.GOLD

func draw_stems(canvas: Control) -> void:
	for id: int in badges:
		if id not in sim.forces or id not in figures.columns: continue
		var r: Rect2=badges[id]
		var border:=border_for(id)
		var end: Vector2=game.view.unproject_position(figures.columns[id].position+Vector3.UP*4.3)
		var offset:=end-r.get_center()
		var axis:=Vector2.DOWN*signf(offset.y)
		var tip:=Vector2(clampf(end.x,r.position.x+9.,r.end.x-9.),r.end.y if axis.y>0. else r.position.y)
		if absf(offset.x)*r.size.y>absf(offset.y)*r.size.x:
			axis=Vector2.RIGHT*signf(offset.x)
			tip=Vector2(r.end.x if axis.x>0. else r.position.x,clampf(end.y,r.position.y+8.,r.end.y-8.))
		var crossbar:=axis.orthogonal()*6.
		canvas.draw_line(tip,end,Color("172421bf"),3.,true)
		canvas.draw_line(tip,end,border,1.4,true)
		canvas.draw_colored_polygon([tip-crossbar,tip+crossbar,tip+axis*6.],border)

func _draw() -> void:
	for id: int in badges:
		if not sim.forces.has(id): continue
		var unit: Dictionary=sim.forces[id]
		var r: Rect2=badges[id]
		var fill:=March.World.color(unit.source).darkened(.23) if unit.foreign else Color("0e4444")
		var border:=border_for(id)
		if sim.selected==id: fill=fill.lightened(.19)
		var plate: StyleBoxFlat=game.box(fill,border,5)
		if sim.selected==id: plate.set_border_width_all(2)
		draw_style_box(plate,r)
		Crests.stamp(self,Crests.force(unit),r.position+Vector2(20,18),34)
		var count: String="Орда" if id==0 else str(March.number(unit))
		draw_string(game.strong,r.position+Vector2(36,24),count,HORIZONTAL_ALIGNMENT_CENTER,49,17 if count.length()<5 else 14,game.MILK)
