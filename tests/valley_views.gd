extends SceneTree
## GPU checks. Run with -- --4k for the second resolution.
var demo: Node
var four_k:=false
var expected: Vector2i
var suffix:=""
var failed:=false
var letter_check: RefCounted

func _initialize() -> void:
	# Avoid hover popups at the desktop pointer intercepting synthetic clicks.
	ProjectSettings.set_setting("gui/timers/tooltip_delay_sec",600.)
	call_deferred("capture")

func shot(id: String) -> void:
	await create_timer(.79).timeout
	await RenderingServer.frame_post_draw
	if letter_check==null:
		var file_name: String=OS.get_environment("GREAT_STEPPE_QA_TYPE")
		letter_check=load(file_name if file_name else "res://tests/typography.gd").new()
	letter_check.inspect(demo,id)
	var img:=root.get_texture().get_image()
	var folder:=OS.get_environment("GREAT_STEPPE_QA_DIR")
	var name:=("res://builds" if folder.is_empty() else folder).path_join("v970-"+id+suffix)
	if img.get_size()!=expected or img.save_png(name+".png")!=OK:
		failed=true
		push_error("Incorrect render size or missing capture")
	print(id," ",img.get_size()," labels ",demo.map_text.targets.keys()," draws ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	if four_k and id in ["bridge","atlas","start","pass","city","horde","silk","riders"]:
		img.get_region(Rect2i(1300,590,1240,980)).save_png(name+"-detail.png")
	if id=="start" and not demo.map_text.targets.has_all([0,1,2,6,7,8,9,10,11]):
		failed=true
		push_error("Crossing or pass label not visible")

func measure() -> void:
	for level in [1,0,2,3]:
		demo.go(level)
		await create_timer(1.0).timeout
		var actual:=root.get_texture().get_image().get_size()
		if actual!=expected:
			push_error("Unexpected buffer size")
			quit(1)
			return
		await create_timer(.4).timeout
		var start:=Time.get_ticks_usec()
		for i in 120: await RenderingServer.frame_post_draw
		print("level ",level," ",actual," 120 frames avg FPS ",120000000.0/(Time.get_ticks_usec()-start))
	# Verify an actual nameplate click while in regional view.
	var pt: Vector2=demo.map_text.targets[1].get_center()
	for down in [true,false]:
		var click:=InputEventMouseButton.new()
		click.position=pt
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=down
		root.push_input(click,true)
	await create_timer(.9).timeout
	var offset: float=root.get_visible_rect().get_center().distance_to(demo.view.unproject_position(demo.map_text.world(1)))
	print("Pass after regional click, screen offset ",offset)
	if demo.map_text.selected!=1 or offset>4.0:
		push_error("Caption focus")
		quit(1)
		return
	await demo.sounds.drain()
	quit()

func finish() -> void:
	await demo.sounds.drain()
	quit(1 if failed else 0)

func click(point: Vector2,b:=MOUSE_BUTTON_LEFT) -> void:
	if trace_out:
		var pt:=Vector2i((point*Vector2(expected)/root.get_visible_rect().size).round())
		pointer_log.append({"x":pt.x,"y":pt.y,"button":b})
	for down in [true,false]:
		var press:=InputEventMouseButton.new()
		press.position=point
		press.button_index=b
		press.pressed=down
		root.push_input(press,true)

func button_in(panel: Control,title: String) -> void:
	for child in panel.get_children():
		if not child.is_queued_for_deletion() and child is Button and child.text==title:
			click(child.get_global_rect().get_center())
			return
	failed=true
	push_error("Missing control "+title)

func select_control(panel: Control,id: String) -> bool:
	await process_frame
	var button: Button=panel.find_child(id,true,false)
	if not verify(button!=null and button.is_visible_in_tree() and not button.disabled,"Campaign control · "+id): return false
	var root_box:=button.get_parent()
	while root_box and not root_box is ScrollContainer: root_box=root_box.get_parent()
	if root_box:
		root_box.ensure_control_visible(button)
		await process_frame
	click(button.get_global_rect().get_center())
	return true

func combine() -> void:
	demo.select(9)
	await RenderingServer.frame_post_draw
	for i in 2:
		var row: Button=demo.orders.list.scroll.get_child(0).get_child(i)
		click(row.get_global_rect().get_center())
		await RenderingServer.frame_post_draw
	demo.view.home()
	demo.view.preset(1,true)
	await RenderingServer.frame_post_draw
	click(demo.orders.badges[1].get_center(),MOUSE_BUTTON_RIGHT)
	await create_timer(.68).timeout
	if demo.march.forces.size()!=2 or demo.march.guard!=400:
		failed=true
		push_error("Could not dispatch 200 guards via roster")

func households() -> void:
	click(demo.map_text.targets[9].get_center())
	await shot("guard")
	button_in(demo.detail,"Найм")
	await shot("recruit")
	button_in(demo.detail,"Постройки")
	await shot("build")
	button_in(demo.detail,"30")
	await shot("built")
	demo.orders.next_season()
	button_in(demo.detail,"Свернуть ставку")
	await shot("pastures")
	if not demo.march.realm.packed:
		failed=true
		push_error("Pack failed")
		return
	demo.go(0)
	demo.view.preset(0,true)
	await shot("wagon")
	demo.go(1)
	demo.view.goal=Vector2(-27,-13)
	demo.view.preset(1,true)
	await create_timer(.4).timeout
	var pasture: Vector2=demo.view.unproject_position(demo.map_text.world(4))
	if demo.map_text.targets.has(4): pasture=demo.map_text.targets[4].get_center()
	click(pasture,MOUSE_BUTTON_RIGHT)
	await create_timer(1.7).timeout
	if demo.march.realm.camp.distance_to(Vector2(-34,-20))>.1:
		failed=true
		push_error("Did not reach summer pasture "+str(demo.march.realm.camp))
	await shot("arrival")
	button_in(demo.detail,"Разбить лагерь   ·   10 ОД")
	if demo.march.realm.packed:
		failed=true
		push_error("Pitch failed")
	demo.go(0)
	demo.view.preset(0,true)
	await shot("pasture-camp")
	demo.orders.confirm("reset")
	demo.orders.accept()
	demo.view.preset(1,true)
	await create_timer(.49).timeout
	await RenderingServer.frame_post_draw

func battle(id: String) -> bool:
	var win=demo.battle_window
	if not win.visible or not win.panel:
		push_error("Missing pre-battle window "+id)
		failed=true
		return false
	await shot(id)
	if id=="battle":
		button_in(win.panel,"Агрессивная")
		await shot("aggressive")
		button_in(win.panel,"Защитная")
		await shot("defensive")
		button_in(win.panel,"Сбалансированная")
		await RenderingServer.frame_post_draw
	button_in(win.panel,"Вступить в бой")
	await shot(id+"-report")
	if win.details or win.panel.size.y>=450:
		push_error("Report must start compact")
		failed=true
	button_in(win.panel,"Подробнее")
	await shot(id+"-details")
	button_in(win.panel,"Свернуть")
	await RenderingServer.frame_post_draw
	button_in(win.panel,"К карте")
	await RenderingServer.frame_post_draw
	return true

func occupation() -> void:
	demo.orders.next_season()
	await RenderingServer.frame_post_draw
	var city: Vector2=demo.view.unproject_position(demo.places.center(6))
	click(city,MOUSE_BUTTON_RIGHT)
	await create_timer(1.4).timeout
	if not await battle("siege"): return
	var r=demo.march.realm
	if not r.occupied or r.owned:
		failed=true
		push_error("Failed to occupy Akkala")
		return
	demo.select(6)
	demo.view.preset(0,true)
	await shot("occupied")
	button_in(demo.detail,"Условия мира")
	await shot("terms")
	button_in(demo.diplomacy.panel,"Присоединить")
	await RenderingServer.frame_post_draw
	button_in(demo.diplomacy.panel,"Подписать мир")
	await shot("annex")
	demo.diplomacy.close()
	await create_timer(.89).timeout
	if not r.owned or r.occupied:
		failed=true
		push_error("Missing peace transfer")
	button_in(demo.detail,"Постройки")
	await shot("city-upgrade")
	button_in(demo.detail,"Найм")
	await shot("city-recruit")
	button_in(demo.detail,"24")
	await shot("city-training")
	button_in(demo.detail,"Войска")
	await shot("recruits")
	demo.orders.next_season()
	await shot("owned")
	if demo.march.realm.garrison.size()!=1:
		failed=true
		push_error("Recruitment in acquired city")

func commanders() -> void:
	await create_timer(.65).timeout
	demo.orders.choose(1)
	await shot("company")
	button_in(demo.detail,"Полководцы")
	await shot("leaders")
	var win=demo.command_window
	if not win.visible:
		push_error("No commander selection")
		failed=true
		return
	for id in [1,2,0]:
		click(win.panel.get_node("Leader%d"%id).get_global_rect().get_center())
		await RenderingServer.frame_post_draw
		if win.candidate!=id:
			push_error("Wrong candidate")
			failed=true
	button_in(win.panel,"Назначить")
	await shot("appointed")
	demo.march.treaty(true)
	demo.orders.join(2)
	await create_timer(1.55).timeout
	if not await battle("leader"): return
	if demo.march.leaders.people[0].xp!=60 or demo.march.forces[1].horse!=110:
		push_error("Commander missing from battle")
		failed=true
	button_in(demo.detail,"Полководцы")
	await shot("experienced")
	demo.command_window.close()
	demo.orders.confirm("reset")
	demo.orders.accept()
	demo.view.preset(1,true)

func duels() -> void:
	await create_timer(.66).timeout
	demo.orders.choose(1)
	button_in(demo.detail,"Полководцы")
	await RenderingServer.frame_post_draw
	button_in(demo.command_window.panel,"Назначить")
	demo.march.treaty(true)
	demo.march.duel_rng.seed=1465
	demo.orders.join(2)
	await create_timer(1.55).timeout
	var win=demo.battle_window
	if not win.panel:
		failed=true
		push_error("No battle on approach")
		return
	await shot("before")
	button_in(win.panel,"Жекпе-жек")
	await shot("challenge")
	win.set_process(false)
	button_in(win.panel,"Бросить вызов")
	if not win.duels.stage:
		failed=true
		push_error("No animated field")
		return
	var duel_size: Vector2i=win.duels.stage.size
	var screen:=root.size
	print("Duel render ",duel_size," in ",screen)
	if duel_size.y*27!=duel_size.x*11 or duel_size.x<minf(screen.y*1.05,2500.):
		failed=true
		push_error("Duel viewport undersampled")
	for sample in [[.78,"approach"],[1.53,"duel"],[2.87,"winner"]]:
		win.duels.tick(sample[0]-win.duels.elapsed)
		await shot(sample[1])
	win.duels.tick(2.)
	win.set_process(true)
	await shot("morale")
	button_in(win.panel,"Вступить в бой")
	await shot("reckoning")
	button_in(win.panel,"К карте")
	await RenderingServer.frame_post_draw
	button_in(demo.detail,"Полководцы")
	await shot("condition")
	demo.command_window.close()
	demo.orders.confirm("reset")
	demo.orders.accept()
	demo.view.preset(1,true)

func first_year() -> void:
	var m=demo.march
	await shot("spring")
	click(demo.resources.cells[0].get_global_rect().get_center())
	await shot("forecast")
	button_in(demo.budget_window.panel,"Ярмарка")
	await shot("fair")
	if not demo.budget_window.visible: failed=true
	demo.budget_window.close()
	demo.orders.next_season()
	demo.select(4)
	await shot("grass")
	demo.select(5)
	await shot("locked")
	demo.select(9)
	demo.orders.center_card.relocate()
	demo.view.goal=Vector2(0,-12)
	demo.view.preset(2,true)
	await shot("meadows")
	if not demo.map_text.targets.has_all([3,4,5]):
		push_error("Missing grazing labels at regional zoom")
		failed=true
	demo.diplomacy.open()
	demo.diplomacy.agree(false)
	await shot("lease")
	demo.diplomacy.close()
	await create_timer(1.).timeout
	if not demo.map_text.targets.has(5):
		failed=true
		push_error("Winter pasture destination missing")
		return
	click(demo.map_text.targets[5].get_center(),MOUSE_BUTTON_RIGHT)
	await create_timer(2.).timeout
	demo.orders.next_season()
	demo.diplomacy.open()
	demo.diplomacy.rent()
	demo.diplomacy.close()
	await create_timer(1.).timeout
	if not demo.map_text.targets.has(5):
		failed=true
		push_error("Winter pasture destination missing")
		return
	click(demo.map_text.targets[5].get_center(),MOUSE_BUTTON_RIGHT)
	await create_timer(1.8).timeout
	demo.orders.center_card.relocate()
	demo.orders.next_season()
	demo.select(9)
	demo.view.preset(0,true)
	await shot("winter-camp")
	demo.orders.next_season()
	demo.budget_window.open()
	demo.budget_window.select_tab(true)
	await shot("winter-report")
	if m.season!=4 or not m.realm.packed or m.realm.livestock[9]!=5901:
		failed=true
		push_error("Winter route or automatic camp expiry")
	demo.budget_window.close()
	demo.orders.confirm("reset")
	demo.orders.accept()
	m.realm.owned=true
	m.realm.garrison.clear()
	m.realm.gold=0
	m.realm.livestock[9]=70
	demo.select(6)
	demo.budget_window.open()
	await shot("shortage")
	button_in(demo.budget_window.panel,"Ярмарка")
	await shot("city-fair")
	demo.budget_window.close()
	demo.orders.confirm("reset")
	demo.orders.accept()

func silk_road() -> void:
	var m=demo.march
	var dip: Control=demo.diplomacy
	var ledger: Control=demo.budget_window
	await create_timer(.85).timeout
	dip.open()
	button_in(dip.panel,"Торговля  +3")
	await shot("treaty")
	button_in(dip.panel,"Посольство")
	await shot("embassy")
	dip.close()
	await create_timer(.85).timeout
	demo.orders.choose(1)
	await shot("commission")
	if not demo.map_text.targets.has(11):
		push_error("Caravan caption missing")
		failed=true
		return
	click(demo.map_text.targets[11].get_center(),MOUSE_BUTTON_RIGHT)
	await shot("escort")
	if m.freight.guard!=1 or m.forecast().gold!=151:
		push_error("Right click on caravan failed")
		failed=true
		return
	ledger.open()
	button_in(ledger.panel,"Путь")
	await shot("route")
	ledger.close()
	demo.view.goal=Vector2(1,-2)
	demo.view.preset(0,true)
	demo.orders.next_season()
	await shot("journey")
	if m.season!=1 or not demo.orders.delivering or demo.places.caravan.distance<=demo.places.caravan.start:
		failed=true
		push_error("No caravan in motion")
	await create_timer(2.7).timeout
	if demo.orders.delivering or not demo.detail.visible:
		push_error("Escort report did not restore selection")
		failed=true
	demo.view.goal=Vector2(16,-7)
	await shot("exit")
	ledger.open()
	button_in(ledger.panel,"Итоги сезона")
	button_in(ledger.panel,"Путь")
	await shot("delivery")
	if not ledger.previous or not ledger.road or m.realm.gold!=151 or not m.exit_only(1):
		failed=true
		push_error("Unexpected shipment outcome")
	ledger.close()
	button_in(demo.detail,"Выйти из округа")
	await create_timer(1.3).timeout
	if m.exit_only(1) or m.forces[1].p!=m.SilkRoad.MUSTER:
		failed=true
		push_error("No return from the gate")
	demo.orders.confirm("reset")
	demo.orders.accept()
	m.treaty(true)
	m.realm.occupied=true
	m.realm.garrison.clear()
	dip.open()
	await shot("settlement")
	button_in(dip.panel,"Вассалитет   ·   до 3 и ополчение")
	await shot("support")
	button_in(dip.panel,"Подписать мир")
	dip.close()
	if m.accords.status!=m.Treaties.VASSAL or m.war:
		failed=true
		push_error("Vassal agreement did not apply")

func clan_council() -> void:
	var m=demo.march
	var c=m.realm.clan
	var dip: Control=demo.diplomacy
	var ledger: Control=demo.budget_window
	await create_timer(.92).timeout
	dip.open()
	click(dip.panel.get_global_rect().position+Vector2(172,285))
	if dip.selection!=2:
		failed=true
		push_error("Tribe banner not clickable")
		return
	await shot("envoy")
	button_in(dip.panel,"Отправить послов   ·   −3")
	button_in(dip.panel,"Защита")
	button_in(dip.panel,"Кочевья и выпас")
	button_in(dip.panel,"Открытый луг")
	await shot("grazing")
	button_in(dip.panel,"Вести обоз")
	if c.zone!=0 or c.standing!=45:
		push_error("Failed to move the clan")
		failed=true
		return
	dip.close()
	demo.orders.next_season()
	demo.orders.next_season()
	await shot("invitation")
	click(demo.orders.alert.get_global_rect().get_center())
	await create_timer(.48).timeout
	if not dip.visible or dip.selection!=2:
		failed=true
		push_error("Invitation alert did not reach the council")
		return
	button_in(dip.panel,"Принять присягу")
	await shot("oath")
	button_in(dip.panel,"Принять присягу")
	await shot("council")
	if not c.joined or m.total()!=1100:
		failed=true
		push_error("Missing oath")
		return
	dip.close()
	demo.view.preset(0,true)
	demo.view.goal=Vector2(-46,-4)
	await create_timer(.72).timeout
	demo.select(10)
	await shot("boztau")
	if not demo.detail.visible or not demo.places.models[4].visible:
		push_error("Clan lost its camp or detail")
		failed=true
	button_in(demo.detail,"Совет рода")
	button_in(dip.panel,"Собрать сотню   ·   −18")
	dip.close()
	if m.total()!=1200:
		push_error("Clan muster not registered")
		failed=true
	m.accords.annex(m,true)
	m.sync_access()
	demo.orders.updated()
	ledger.open()
	await shot("three")
	button_in(ledger.panel,"Ярмарка")
	await shot("fairs")
	ledger.close()
	c.loyalty=18
	demo.orders.next_season()
	await shot("ultimatum")
	click(demo.orders.alert.get_global_rect().get_center())
	await shot("break")
	if not dip.visible or dip.selection!=2 or not c.leaving(m):
		failed=true
		push_error("Missing warning")
		return
	button_in(dip.panel,"Дать 500 голов")
	button_in(dip.panel,"Дар   ·   −16")
	var unmet: int=m.forecast().council.value
	if c.leaving(m) or not c.service or unmet>=35:
		push_error("Gift should restore immediate service, with fresh grass needed through winter")
		failed=true
	button_in(dip.panel,"Кочевья и выпас")
	button_in(dip.panel,"Жайлау")
	await shot("relief")
	button_in(dip.panel,"Вести обоз")
	var new_value: int=m.forecast().council.value
	print("Winter loyalty at exhausted pasture ",unmet,", with fresh grazing ",new_value)
	dip.close()
	demo.orders.next_season()
	if c.leaving(m) or not c.joined or not c.service or c.zone!=1 or c.loyalty!=new_value:
		push_error("Cannot avert departure")
		failed=true
		return
	demo.view.goal=Vector2(-46,-20)
	demo.select(10)
	await create_timer(.86).timeout
	var first: Button=demo.detail.find_child("Squad%d"%m.realm.kin[0].id,true,false)
	if not first:
		push_error("Missing clan company")
		failed=true
		return
	click(first.get_global_rect().get_center())
	await process_frame
	if not m.dispatching():
		push_error("Company did not respond")
		failed=true
		return
	var end:=Vector2(-32,-13)
	var point: Vector2=demo.view.unproject_position(Vector3(end.x,demo.field.altitude(end.x,end.y),end.y))
	click(point,MOUSE_BUTTON_RIGHT)
	await create_timer(.72).timeout
	await shot("tamga")
	if not m.forces.has(m.selected) or m.forces[m.selected].source!=10 or not demo.columns.columns[m.selected].get_meta("standard")[1]:
		push_error("Clan banner or origin missing")
		failed=true

const Archives=preload("res://valley/archives.gd")

func advance_season() -> void:
	key(KEY_T)
	if demo.orders.end_turn.has_focus(): key(KEY_ENTER)

func key(k: Key) -> void:
	if trace_out: pointer_log.append({"key":OS.get_keycode_string(k)})
	for down in [true,false]:
		var press:=InputEventKey.new()
		press.keycode=k
		press.physical_keycode=k
		press.pressed=down
		root.push_input(press,true)

func verify(ok: bool,reason: String) -> bool:
	if not ok:
		push_error(reason)
		failed=true
	return ok

func until(check: Callable,why: String) -> bool:
	var due:=Time.get_ticks_msec()+12500
	while not check.call() and Time.get_ticks_msec()<due:
		await process_frame
	return verify(check.call(),why)

func court_check() -> void:
	var m: Archives.March=demo.march
	var council: Control=demo.court_window
	m.campaign(771)
	m.rivals.start(m.Neighbours.TRADER,m.Neighbours.ENVOY)
	demo.sync()
	demo.orders.choose(1)
	await process_frame
	button_in(demo.detail,"Полководцы")
	await process_frame
	button_in(demo.command_window.panel,"Назначить")
	if not verify(m.forces[1].leader==0 and m.treaty(true),"Banner under Aybar"): return
	demo.orders.join(2)
	if not await until(func(): return demo.battle_window.panel!=null,"First battle"): return
	button_in(demo.battle_window.panel,"Вступить в бой")
	await process_frame
	button_in(demo.battle_window.panel,"К карте")
	if not verify(m.leaders.people[0].wins==1 and m.accords.sign(m,0),"The same hero returns from battle"): return
	await process_frame
	button_in(demo.detail,"Полководцы")
	await process_frame
	button_in(demo.command_window.panel,"В совете   ·   Бурундук")
	if not verify(council.visible and council.hero==0,"From field command into council"): return
	await shot("advisers")
	button_in(council.panel,"Устроить пир   ·   12 золота")
	button_in(council.panel,"Назначить старшим")
	button_in(council.panel,"Брачный союз   ·   20 золота")
	if not verify(m.court.spent==32 and m.court.senior==0 and m.court.alliances[0]==0,"Office, feast and kinship"): return
	await shot("families")
	button_in(council.panel,"Султаны")
	button_in(council.panel,"Назвать преемником")
	if not verify(m.court.nominee==2,"Endorse son of Kerei"): return
	await shot("heirs")
	key(KEY_ESCAPE)
	demo.select(-1)
	for i in 20:
		advance_season()
		if demo.turn_show.visible: key(KEY_SPACE)
		if not verify(m.season==i+1,"Advance spring "+str(i)): return
		await process_frame
	if not verify(council.visible and m.court.pending and not m.court.forecast(m,2).dispute,"Clear majority after fifth winter"): return
	await shot("election")
	button_in(council.panel,"Провозгласить ханом")
	if not verify(not council.visible and m.court.ruler==2,"Chosen ruler takes office"): return
	advance_season()
	if demo.turn_show.visible: key(KEY_SPACE)
	if not verify(m.season==21 and m.forces[1].leader==0,"Army and campaign continue"): return
	click(demo.resources.cells[4].get_global_rect().get_center())
	if not verify(council.visible,"Authority opens council"): return
	button_in(council.panel,"Правление")
	await shot("history")
	key(KEY_ESCAPE)
	print("Hero led one battle and retained his army after ",m.court.title," took office, ",m.date())
	m.campaign(771)
	m.rivals.start(m.Neighbours.TRADER,m.Neighbours.ENVOY)
	for i in 12: m.end_season()
	demo.columns.refresh()
	demo.sync()
	demo.show_detail()
	key(KEY_F4)
	if not verify(council.visible and not m.court.pending,"Second council"): return
	button_in(council.panel,"Передать власть")
	await shot("retire")
	if not verify(council.retiring,"Retirement needs a decision"): return
	var fog: Panel=council.panel.get_child(-1)
	button_in(fog.get_child(0),"Начать выборы")
	if not verify(m.court.pending and m.court.forecast(m,2).dispute,"Contested accession"): return
	await shot("disputed")
	var funds:=m.realm.gold
	button_in(council.panel,"Примирить дома   ·   24")
	if not verify(not m.court.pending and m.court.disputed==1 and m.realm.gold==funds-24 and m.realm.authority==58,"Paid compromise"): return
	await shot("settled")
	var toast: Label=demo.orders.prompt
	verify(toast.visible and toast.get_line_count()<=toast.get_visible_line_count() and toast.get_line_count()>=2,"Full text in the succession notice")
	print("Contested succession resolved once, ",m.date()," authority ",m.realm.authority)

func rival_turns() -> void:
	var m: Archives.March=demo.march
	var show: Control=demo.turn_show
	m.campaign(45)
	m.rivals.start(m.Neighbours.TRADER,m.Neighbours.ENVOY)
	demo.sync()
	demo.show_detail()
	var before:=Archives.State.capture(m,demo.session.view_state())
	advance_season()
	if not verify(m.ending and m.season==0 and show.visible and show.card.site==6,"First ruler"): return
	advance_season()
	key(KEY_F2)
	key(KEY_F3)
	if not verify(not demo.diplomacy.visible and not demo.budget_window.visible and show.card.site==6,"Orders locked"): return
	await shot("watch")
	if not await until(func(): return show.visible and show.card.site==10,"Clan turn"): return
	await shot("wagon")
	if not await until(func(): return not m.ending and not show.visible,"Returns to map"): return
	var after:=Archives.State.capture(m,demo.session.view_state())
	verify(m.season==1 and after.view==before.view,"Restore camera and new season")
	key(KEY_B)
	await shot("record")
	key(KEY_ESCAPE)
	key(KEY_F2)
	await shot("envoys")
	key(KEY_ESCAPE)
	if not verify(Archives.State.restore(m,before),"Reload opening for skip"): return
	demo.columns.refresh()
	demo.show_detail()
	demo.sync()
	advance_season()
	key(KEY_SPACE)
	verify(not show.visible and m.season==1 and Archives.State.capture(m,demo.session.view_state())==after,"Compare full turn with skip")
	print("Observed and skipped seasons agree ",m.date())
	m.campaign(73)
	m.rivals.start(m.Neighbours.CONQUEROR,m.Neighbours.TRADER)
	m.treaty(true)
	demo.columns.refresh()
	demo.show_detail()
	demo.sync()
	advance_season()
	if not verify(m.encounter and m.encounter.incoming and show.visible and not demo.battle_window.visible,"Incoming patrol on map"): return
	await shot("intercept")
	button_in(show.panel,"Пропустить  ·  Пробел")
	if not await until(func(): return demo.battle_window.visible and demo.battle_window.panel!=null,"Battle opens after skip"): return
	await shot("defend")
	button_in(demo.battle_window.panel,"Сбалансированная")
	button_in(demo.battle_window.panel,"Вступить в бой")
	if not verify(m.season==0 and m.encounter.result.won and m.ending,"Protect the camp without skipping choice"): return
	await shot("repel")
	button_in(demo.battle_window.panel,"Продолжить")
	verify(m.season==1 and not m.ending and not m.encounter and m.freight.last_delivery==0,"Settle a single time")
	m.campaign(67)
	m.rivals.start(m.Neighbours.CONQUEROR,m.Neighbours.TRADER)
	m.reserve.resize(1)
	m.forces.erase(1)
	demo.columns.refresh()
	demo.show_detail()
	demo.sync()
	for i in 4:
		advance_season()
		key(KEY_SPACE)
	if not verify(m.rivals.warning==3 and not m.war,"Advance warning on map"): return
	await shot("threat")
	key(KEY_F2)
	await shot("warning")
	key(KEY_ESCAPE)
	advance_season()
	key(KEY_SPACE)
	if not await until(func(): return m.encounter!=null and demo.battle_window.panel!=null,"Raid on home"): return
	await shot("last-camp")
	button_in(demo.battle_window.panel,"Вступить в бой")
	button_in(demo.battle_window.panel,"К карте")
	advance_season()
	if not verify(m.realm.defeated and m.season==4 and not m.ending and not show.visible,"No further season after loss"): return
	await shot("loss")
	if not verify(demo.orders.open_book and demo.orders.chronicle.page==3,"Loss summary"): return
	story_bounds(demo.orders.journal)
	button_in(demo.orders.journal,"К карте")
	if not verify(not demo.orders.open_book and demo.orders.end_turn.disabled,"Inspect the map after defeat"): return
	print("Raid defeated last Horde, stopped at ",m.date())

func run_archive(resume: bool) -> void:
	var menu: Control=demo.session
	var m=demo.march
	var folder: String=OS.get_environment("GREAT_STEPPE_QA_PROFILE")
	if not verify(not folder.is_empty() and menu.saves.folder==folder,"Isolated profile required"): return
	await shot("continue" if resume else "start-menu")
	if not verify(menu.front and menu.visible and menu.enabled,"Title screen missing"): return
	var expected_file:=folder.path_join("expected.json")
	var codec:=Archives.Codec.new()
	if not resume:
		if not verify(menu.recent==-1,"First run saw a previous slot"): return
		button_in(menu,"Новый поход")
		if not await select_control(menu,"ConfirmRealm") or not await select_control(menu,"ConfirmOffice"): return
		if not verify(not menu.visible and demo.hud.visible,"New campaign button"): return
		await process_frame
		demo.foreign_affairs(6)
		for id: String in ["Talk","Add2","Group1","Term_trade","AddTerm","Review","Sign"]:
			if not await select_control(demo.diplomacy.gathering,id): return
		if not verify(m.accords.trade,"Trade confirmed before saving"): return
		key(KEY_F2)
		key(KEY_Q)
		if not verify(m.selected==1,"Cycle after title"): return
		key(KEY_ESCAPE)
		advance_season()
		key(KEY_SPACE)
		if not verify(m.season==1 and menu.saves.find(5).has("state"),"Summer automatic slot"): return
		advance_season()
		key(KEY_SPACE)
		if not verify(m.season==2 and menu.saves.find(6).has("state"),"Autumn automatic slot"): return
		key(KEY_Q)
		key(KEY_1)
		await create_timer(.6).timeout
		key(KEY_F5)
		if not verify(menu.saves.find(0).has("state"),"Quick slot by hotkey"): return
		key(KEY_ESCAPE)
		key(KEY_ESCAPE)
		await shot("pause")
		if not verify(menu.visible and menu.panel,"Pause from map"): return
		button_in(menu.panel,"Сохранить поход")
		await shot("write")
		var slot: Button=menu.panel.get_node_or_null("Slot1")
		if not verify(slot!=null,"Manual slot not available"): return
		click(slot.get_global_rect().get_center())
		if not verify(not menu.visible and menu.saves.find(1).has("state"),"Manual save"): return
		var state:=Archives.State.capture(m,menu.view_state())
		var forecast: Dictionary=m.forecast()
		var copy:=Archives.March.new()
		copy.start(demo.field.navigation,demo.field.trail)
		if not verify(Archives.State.restore(copy,state),"Independent reload"): return
		copy.end_season()
		var reference:={"autumn":state,"winter":Archives.State.capture(copy),"forecast":forecast}
		verify(Archives.write_file(expected_file,codec.write(reference)),"Write replay reference")
		print("Saved in process ",OS.get_process_id()," at ",m.date())
		return
	if not verify(menu.recent==1,"Most recent slot in new process"): return
	button_in(menu,"Загрузить поход")
	await shot("slots")
	key(KEY_ESCAPE)
	button_in(menu,"Продолжить")
	await shot("loaded")
	var reference:=codec.read(FileAccess.get_file_as_string(expected_file))
	if not verify(not menu.visible and not menu.front and reference.has("autumn"),"Save failed to load"): return
	if not verify(Archives.State.capture(m,menu.view_state())==reference.autumn,"State differs after restarting process"): return
	verify(m.forecast()==reference.forecast,"Economic prediction after restart")
	advance_season()
	key(KEY_SPACE)
	verify(Archives.State.capture(m)==reference.winter,"Winter after restart")
	key(KEY_F9)
	await shot("restore")
	if not verify(menu.visible and menu.question=="load" and m.season==3,"Quick load asks before replacing winter"): return
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	verify(not menu.visible and m.season==3,"Quick load cancelled without changes")
	key(KEY_F9)
	button_in(menu.panel,"Загрузить")
	await shot("quick")
	verify(m.selected==1 and m.season==2,"Quick slot restored selected army")
	key(KEY_F5)
	verify(Archives.write_file(menu.saves.path(0),'{"version":1'),"Truncate only QA quick save")
	key(KEY_F9)
	button_in(menu.panel,"Загрузить")
	await shot("recovered")
	verify(menu.saves.last_notice.contains("копии") and m.season==2,"Backup used with visible notice")
	print("Restored in process ",OS.get_process_id()," from ",m.date())
	m.campaign(771,100)
	m.rivals.start(0,1)
	m.court.act(m,"marry",2,0)
	for turn in 19: m.end_season()
	demo.orders.deselect()
	demo.sync()
	advance_season()
	key(KEY_SPACE)
	if not verify(demo.court_window.visible and m.court.pending and menu.saves.find(6).state.court.pending,"Pending council automatically saved"): return
	key(KEY_ESCAPE)
	if not verify(menu.visible and not demo.court_window.visible,"Can pause on a mandatory decision"): return
	key(KEY_F5)
	if not verify(demo.court_window.visible and menu.saves.find(0).state.court.pending,"Save and return to council"): return
	button_in(demo.court_window.panel,"Провозгласить ханом")
	if not verify(not m.court.pending and menu.saves.find(6).state.court.ruler==2,"Replace automatic slot with decision"): return
	var elected:=Archives.State.capture(m)
	key(KEY_F9)
	button_in(menu.panel,"Загрузить")
	if not verify(demo.court_window.visible and m.court.pending and m.court.marriages[0].bride=="Айганым","Loading reopens mandatory decision"): return
	button_in(demo.court_window.panel,"Провозгласить ханом")
	var replayed:=Archives.State.capture(m)
	if replayed!=elected:
		for section: String in elected:
			if replayed.get(section)!=elected[section]: print("Council replay differs · ",section)
	if not verify(replayed==elected,"Repeated election reproduces result"): return
	print("Council save, pause, load and election agree, ",m.court.title)

const World=preload("res://valley/geography.gd")

func world_check() -> void:
	demo.view.goal=Vector2.ZERO
	demo.view.preset(3,true)
	await shot("whole")
	verify(demo.view.size>=395.,"Wide overview")
	for id: int in [6,9,10]+World.CAPITALS+World.KIN:
		if not verify(demo.map_text.targets.has(id),"No badge on world map %d"%id): continue
		var anchor: Vector2=demo.map_text.targets[id].get_center()
		verify(demo.map_text.locate(anchor)==id and demo.orders.pick(anchor)==-1,"Map target conflict %d"%id)
	for id: int in World.info:
		var point:=World.point(id)
		demo.view.goal=point
		demo.view.preset(0,true)
		await RenderingServer.frame_post_draw
		var anchor: Vector2=demo.view.unproject_position(demo.places.center(id))
		verify(demo.places.pick(demo.view,anchor)==id,"Ray into remote 3D model %d"%id)
		click(anchor)
		await RenderingServer.frame_post_draw
		verify(demo.map_text.selected==id and demo.detail.visible,"Remote selection %d"%id)
		demo.select(-1)
		await RenderingServer.frame_post_draw
	demo.orders.choose(1)
	demo.go(3)
	demo.view.preset(3,true)
	await shot("range")
	for id: int in World.CAPITALS+World.KIN:
		verify(demo.map_text.targets.has(id),"Army panel blocks %d"%id)
	if verify(demo.map_text.targets.has(15),"Available shield"):
		var goal: Vector2=demo.map_text.targets[15].get_center()
		click(goal,MOUSE_BUTTON_RIGHT)
		await RenderingServer.frame_post_draw
		var plan: Dictionary=demo.march.forces[1].plan
		verify(plan.get("p")==World.approach(15) and plan.get("site")==15,"Right click shields to march")
		if demo.columns.active>=0: demo.columns.finish()
		await shot("planned")
	demo.march.reset()
	demo.select(-1)
	for place: Array in [["talas",Vector2(-148,-5),0],["syr",Vector2(-197,115),2],
			["steppe",Vector2(-152,-131),1],["east",Vector2(214,-130),1],
			["town",Vector2(-267,53),0],["delta",Vector2(-171,159),0]]:
		demo.view.goal=place[1]
		demo.view.preset(place[2],true)
		await shot(place[0])
		for corner in [Vector2.ZERO,root.get_visible_rect().size,Vector2(root.get_visible_rect().size.x,0)]:
			var p: Vector3=demo.view.at(corner)
			verify(absf(p.x)<demo.field.half and absf(p.z)<demo.field.half,"Off terrain "+place[0])
	demo.home_view()
	await shot("valley")

func tagged(panel: Control,tag: String,value: Variant) -> bool:
	for child: Node in panel.find_children("*","Button",true,false):
		if child.is_queued_for_deletion() or not child.has_meta(tag) or child.get_meta(tag)!=value: continue
		if not verify(not child.disabled,"Disabled %s %s"%[tag,str(value)]): return false
		click(child.get_global_rect().get_center())
		return true
	return verify(false,"Missing %s %s"%[tag,str(value)])

func frontier_check() -> void:
	var m: Archives.March=demo.march
	var win: Control=demo.land_window
	var lands:=m.realm.lands
	key(KEY_F6)
	if not verify(win.visible and win.active==12,"Open Taraz"): return
	advance_season()
	key(KEY_F3)
	key(KEY_4)
	if not verify(m.season==0 and not demo.budget_window.visible and demo.view.zoom_goal<100.,"No simulation below council"): return
	if not tagged(win.panel,"treaty","gift") or not tagged(win.panel,"treaty","trade"): return
	if not verify(m.forecast().trade==2,"Income on contract"): return
	await shot("treaty")
	key(KEY_PAGEDOWN)
	if not verify(win.active==15 and tagged(win.panel,"treaty","envoy") and lands.seats[15].envoy>0,"Embassy via Page Down"): return
	await shot("embassy")
	key(KEY_ESCAPE)
	key(KEY_F2)
	button_in(demo.diplomacy,"Земли   ·   F6")
	if not verify(win.visible and not demo.diplomacy.visible,"Enter from F2"): return
	if not tagged(win.panel,"land",12) or not tagged(win.panel,"treaty","war"): return
	key(KEY_ESCAPE)
	if not verify(win.visible and not lands.seats[12].war and lands.seats[12].trade,"Cancel declaration"): return
	if not tagged(win.panel,"treaty","war"): return
	button_in(win.panel,"Подтвердить")
	if not verify(lands.seats[12].war and not lands.seats[12].trade and not m.war,"War confirmed only for selected seat"): return
	button_in(win.panel,"Показать на карте")
	if not verify(demo.map_text.selected==12 and not win.visible,"Focus seat"): return
	await shot("enemy-town")
	demo.select(9)
	for row: Dictionary in m.reserve: m.toggle_row(row.id)
	demo.view.goal=World.point(12)
	demo.view.preset(0,true)
	demo.orders.execute({"p":World.point(12),"join":-1,"back":false,"target":12},true)
	if not await until(func(): return demo.battle_window.panel!=null,"Real siege window"): return
	await shot("talas-battle")
	button_in(demo.battle_window.panel,"Вступить в бой")
	if not verify(m.encounter and m.encounter.result.won,"Taraz held by player"): return
	button_in(demo.battle_window.panel,"К карте")
	demo.select(13)
	button_in(demo.detail,"К городу   ·   Тараз")
	if not verify(demo.map_text.selected==12,"Village links to county"): return
	button_in(demo.detail,"Совет земель   ·   F6")
	if not verify(win.visible and win.active==12,"Open council from city"): return
	if not tagged(win.panel,"treaty","annex"): return
	await shot("accept")
	button_in(win.panel,"Подтвердить")
	key(KEY_F6)
	if not verify(m.realm.controls(12) and not m.realm.owned and not win.visible,"Accept the district"): return
	button_in(demo.detail,"Найм")
	button_in(demo.detail,"Нанять   ·   24")
	button_in(demo.detail,"Постройки")
	button_in(demo.detail,"Улучшить   ·   28")
	button_in(demo.detail,"Войска")
	if not verify(lands.seats[12].muster==0 and lands.seats[12].level==2,"Recruit and improve"): return
	await shot("own-town")
	m.campaign(423)
	m.rivals.start(m.Neighbours.TRADER,m.Neighbours.ENVOY)
	lands=m.realm.lands
	for id in [27,28,31,32]:
		lands.seats[id].known=true
		lands.seats[id].standing=60
		if not verify(lands.act(m,id,"oath"),"Create pledged fixture"): return
	demo.columns.refresh()
	demo.select(27)
	demo.view.preset(0,true)
	demo.sync()
	key(KEY_F3)
	var book: Control=demo.budget_window
	if not verify(book.visible and book.report.sites.size()==5 and book.shown.size()==3,"Ledger for five households"): return
	await shot("five")
	button_in(book.panel,"›")
	if not verify(book.shown.size()==2 and book.sheet==1,"Second sheet"): return
	await shot("ledger")
	button_in(book.panel,"Ярмарка")
	await shot("fairs")
	button_in(book.panel,"›")
	if not verify(book.sheet==1 and book.fair,"All markets"): return
	key(KEY_F3)
	advance_season()
	var show: Control=demo.turn_show
	if not await until(func(): return show.visible and show.card.site==27,"Observe regional migration"): return
	await shot("journey")
	var scarf: MeshInstance3D=demo.places.standards[27]
	verify(scarf.scale.x<.7 and scarf.position.y<3.7 and scarf.position.y>3.2,"Pennant fastened to cart")
	verify(demo.places.travel_wheels[27].visible and demo.places.teams[27].visible and not demo.places.wheels.visible,"Unique wagon and draught animal")
	key(KEY_SPACE)
	# A skipped presentation must immediately restore every moving camp.
	await RenderingServer.frame_post_draw
	for id: int in World.KIN:
		var pos: Vector3=demo.places.outposts[id].position
		var flag: MeshInstance3D=demo.places.standards[id]
		verify(flag.scale==Vector3.ONE and flag.mesh.material.get_shader_parameter("crest")==id-26,"Unique insignia "+str(id))
		verify(Vector2(pos.x,pos.z)==World.point(id,true) and not demo.places.travel_wheels[id].visible and (id not in demo.places.teams or not demo.places.teams[id].visible) and demo.places.outposts[id].mesh==demo.places.clan_tents,"Unpack "+str(id))
	verify(m.season==1 and not m.ending and not show.visible,"Closed turns")
	demo.select(27)
	demo.view.preset(0,true)
	await shot("highland")
	lands.seats[31].loyalty=21
	lands.vigil(m,31,"Плохая зимовка")
	lands.seats[31].leaving=m.season
	demo.sync()
	if not verify(demo.orders.land_alert==31 and demo.orders.alert.visible,"Show departure risk"): return
	click(demo.orders.alert.get_global_rect().get_center())
	if not verify(win.visible and win.active==31 and tagged(win.panel,"treaty","rest"),"Risk opens the right family"): return
	verify(lands.seats[31].leaving<0 and demo.orders.land_alert<0,"Dues suspended")
	key(KEY_ESCAPE)
	print("Regional contracts, siege, separate garrisons, ledger, migration and clan alert checked")

func unions_check() -> void:
	var m: Archives.March=demo.march
	var win: Control=demo.land_window
	m.campaign(1223)
	var land:=m.realm.lands
	demo.columns.refresh()
	demo.sync()
	key(KEY_F6)
	button_in(win.panel,"Жузы")
	if not verify(win.councils and not land.unions,"No unions at start"): return
	await shot("councils")
	key(KEY_PAGEDOWN)
	if not verify(win.regions.zone==1,"Scroll assemblies"): return
	if not tagged(win.panel,"union",0) or not tagged(win.panel,"family",27): return
	if not tagged(win.panel,"treaty","envoy") or not tagged(win.panel,"land",28) or not tagged(win.panel,"treaty","envoy"): return
	key(KEY_ESCAPE)
	for i in 8:
		advance_season()
		if demo.turn_show.visible: key(KEY_SPACE)
		if not await until(func(): return not m.ending,"Skip other turns"): return
		if not land.seats[27].known: continue
		key(KEY_F6)
		for id: int in [27,28]:
			if not land.seats[id].known or land.hands(id): continue
			if not tagged(win.panel,"land",id): return
			if land.relation(id)<55 and not tagged(win.panel,"treaty","gift"): return
			if land.relation(id)>=55 and not tagged(win.panel,"treaty","oath"): return
		if land.hands(27) and land.hands(28): break
		key(KEY_ESCAPE)
	if not verify(win.visible and land.hands(27) and land.hands(28),"Diplomacy from clean start"): return
	button_in(win.panel,"Жузы")
	if not tagged(win.panel,"decree","delegate27"): return
	await shot("founding")
	button_in(win.panel,"Отмена")
	if not verify(not land.unions,"Reject founding"): return
	if not tagged(win.panel,"decree","delegate27"): return
	button_in(win.panel,"Подтвердить   ·   18")
	if not verify(land.unions.has(0),"Delegate to chosen family"): return
	await shot("elders")
	var n:=m.total()
	var g: Dictionary=land.unions[0]
	if not tagged(win.panel,"decree","levy"): return
	await shot("muster")
	button_in(win.panel,"Подтвердить   ·   6")
	if not verify(not win.visible and m.selected>0 and m.forces[m.selected].plan and m.total()==n,"Show marching orders"): return
	var id:=m.selected
	var start: Vector2=m.forces[id].p
	var target: int=m.forces[id].plan.join
	await shot("banners")
	for column in [id,target]:
		if not verify(demo.orders.badges.has(column),"Both levies have badges"): return
		var badge: Rect2=demo.orders.badges[column]
		verify(root.get_visible_rect().encloses(badge) and not badge.intersects(demo.detail.get_rect()),"Levy is in view and outside the roster")
	advance_season()
	key(KEY_SPACE)
	verify(m.forces[id].p==start and m.forces.has(target),"Muster can be redirected")
	advance_season()
	key(KEY_SPACE)
	if not await until(func(): return not m.ending and not m.forces.has(target),"Join after second turn"): return
	verify(m.forces[id].rows.size()==2 and m.forces[id].source==27 and m.total()==n,"Single troop ledger after assembly")
	demo.orders.choose(id,true)
	await shot("combined")
	# Inject pressure only after the ordinary diplomacy and reassembly have completed.
	g.influence=98
	g.tension=69
	advance_season()
	key(KEY_SPACE)
	if not verify(g.warning>=0 and demo.orders.land_alert==27,"Split warning"): return
	click(demo.orders.alert.get_global_rect().get_center())
	if not verify(win.visible and win.councils and win.regions.zone==0,"Council from split alert"): return
	await shot("breakaway")
	if not tagged(win.panel,"decree","mediate"): return
	verify(g.warning<0 and demo.orders.land_alert<0,"Mediate before breakaway")
	await shot("mediation")
	key(KEY_ESCAPE)
	print("Founded from a new campaign in season ",g.established,", joined both banners and prevented a split")

func winter_lease_check() -> void:
	var m: Archives.March=demo.march
	var dip: Control=demo.diplomacy
	m.reset()
	var c:=m.realm.clan
	c.contact=true
	c.joined=true
	c.loyalty=90
	demo.columns.refresh()
	demo.sync()
	key(KEY_F2)
	button_in(dip.panel,"Право прохода")
	click(dip.panel.get_global_rect().position+Vector2(172,285))
	button_in(dip.panel,"Кочевья и выпас")
	button_in(dip.panel,"Зимовка")
	if not verify(dip.council.winter.start==2 and not dip.council.winter.short,"Autumn arrival, no rights sold yet"): return
	await shot("autumn-road")
	button_in(dip.panel,"Вести обоз")
	key(KEY_F2)
	if not verify(c.goal==2 and m.realm.rent_paid==0 and not demo.orders.winter_due,"No charge on departure"): return
	advance_season()
	if not verify(m.season==1 and not demo.orders.winter_due,"No charge on the middle leg"): return
	advance_season()
	if not verify(m.season==2 and demo.orders.winter_due and c.goal==2,"Visible payment warning before the last leg"): return
	var budget: Control=demo.budget_window
	if not verify(demo.resources.changes[0].text=="−11" and m.forecast().gold==124,"Project resumed dues and pending lease on the HUD"): return
	await shot("second-payment")
	key(KEY_F3)
	if not verify(budget.visible and budget.panel.find_child("GoldNet",true,false).text=="−11","Total includes the pending fee"): return
	await shot("arrival-estimate")
	click(budget.panel.find_child("OpenBooks",true,false).get_global_rect().get_center())
	if not verify(budget.books.active and budget.panel.find_child("SeasonNet",true,false).text=="−11" and budget.panel.find_child("SeasonLease",true,false).text=="−8","Preview in treasury"): return
	await shot("arrival-book")
	button_in(budget.panel,"По владениям")
	if not verify(budget.panel.find_child("Sum6",true,false).text=="−11" and budget.panel.find_child("Line10_5",true,false).text=="−8","Projected fee belongs to Bostau"): return
	await shot("arrival-charges")
	key(KEY_F3)
	# The protected clan may petition for admission on the payment turn.
	c.joined=false
	c.protection=4
	c.standing=45
	demo.orders.refresh_text()
	if not verify(c.offers(m) and demo.orders.winter_due and demo.orders.alert.tooltip_text.contains("Присяга рода"),"Keep the invitation with the lease warning"): return
	click(demo.orders.alert.get_global_rect().get_center())
	if not verify(dip.council.tab=="move","The winter decision is still reachable"): return
	if not verify(m.forecast().get("lease_due",0)==8 and m.Homes.Treasury.lease_account(m.forecast())==-1,"For protected outsiders the khan pays from common funds"): return
	button_in(dip.panel,"Назад")
	await shot("oath-and-payment")
	button_in(dip.panel,"Отложить решение")
	if not verify(not c.offers(m) and c.goal==2,"Declining the autumn oath does not cancel the protected caravan"): return
	key(KEY_F2)
	c.joined=true
	c.protection=-1
	demo.orders.refresh_text()
	var point:=c.p
	click(demo.orders.alert.get_global_rect().get_center())
	if not verify(dip.visible and dip.council.tab=="move","Payment alert leads to caravan orders"): return
	await shot("halt")
	button_in(dip.panel,"Остановить обоз")
	if not verify(c.goal<0 and c.p==point and c.zone<0 and m.realm.rent_paid==0,"Cancel without a charge or teleporting"): return
	if not verify(m.forecast().gold==130 and m.forecast().gold_delta==-5,"Revised forecast after halt"): return
	click(dip.panel.get_global_rect().position+Vector2(172,210))
	button_in(dip.panel,"Зимовка   ·   8 золота")
	if not verify(m.realm.grazing_until==4 and m.realm.rent_paid==8,"Single herd fits, direct lease"): return
	click(dip.panel.get_global_rect().position+Vector2(172,285))
	button_in(dip.panel,"Кочевья и выпас")
	button_in(dip.panel,"Зимовка")
	if not verify(dip.council.winter.short and dip.council.winter.other==m.realm.livestock[9],"Paid horde right reserves space for the offer only"): return
	await shot("two-herds")
	button_in(dip.panel,"Условия зимовки")
	await shot("kin-lease")
	key(KEY_ESCAPE)
	if not verify(dip.council.tab=="move" and m.realm.rent_paid==8 and c.zone<0,"Refuse crowded pasture without charging or moving"): return
	button_in(dip.panel,"Условия зимовки")
	button_in(dip.panel,"Разбить лагерь")
	if not verify(m.realm.rent_paid==16 and c.zone==2 and c.winter_until==4,"Second herd pays only on arrival"): return
	key(KEY_F2)
	if not verify(m.forecast().pastures[2].demand==m.realm.livestock[10] and not demo.orders.winter_due,"Only the grazing herd eats"): return

	# Reverse the order. This autumn Bostau is already under contract.
	m.reset()
	c=m.realm.clan
	m.season=2
	m.treaty(false)
	c.p=c.PITCHES[2]
	c.zone=2
	c.winter_until=4
	m.footprint()
	demo.places.update_camp(m.realm,demo.field,demo.scenery)
	demo.columns.refresh()
	demo.sync()
	key(KEY_F2)
	if not verify(dip.selection==1 and m.grazing_error().is_empty(),"Talk to the city about the remaining stock"): return
	await shot("winter-risk")
	button_in(dip.panel,"Зимовка   ·   мало корма   ·   8 зол.")
	if not verify(dip.pending=="lease" and m.realm.gold==145,"Warning precedes payment"): return
	await shot("herd-lease")
	key(KEY_ESCAPE)
	if not verify(dip.visible and not dip.pending and m.realm.gold==145,"Esc returns to the city without charge"): return
	button_in(dip.panel,"Зимовка   ·   мало корма   ·   8 зол.")
	m.forage[2]-=10
	button_in(dip.panel,"Заплатить 8 золота")
	if not verify(dip.pending=="lease" and m.realm.gold==145,"If stock changes, refresh before accepting"): return
	button_in(dip.panel,"Заплатить 8 золота")
	if not verify(m.realm.gold==137 and m.realm.city_treasury==103 and m.realm.grazing_until==4,"Accepted short-stock offer credits the city exactly once"): return
	key(KEY_F2)
	print("Two herds, both sales orders, cancellation at the bridge, renewed consent on a changed quote")

func grazing_check() -> void:
	var m: Archives.March=demo.march
	var budget: Control=demo.budget_window
	var win: Control=demo.land_window
	m.reset()
	demo.columns.refresh()
	demo.sync()
	key(KEY_V)
	if not verify(budget.visible and budget.ranges and budget.survey.area==0,"Meadow list from the map"): return
	key(KEY_PAGEDOWN)
	if not verify(budget.survey.area==1 and budget.survey.costs.size()==5,"Estimate routes without moving"): return
	await shot("fields")
	if not tagged(budget.panel,"lease",12): return
	if not verify(win.visible and win.active==12,"Taraz from grazing rights"): return
	if not tagged(win.panel,"treaty","gift") or not tagged(win.panel,"treaty","graze"): return
	if not verify(m.realm.can_graze(5) and m.realm.rent_paid==6,"Lease registered"): return
	await shot("lease")
	key(KEY_ESCAPE)
	demo.select(9)
	button_in(demo.detail,"Свернуть ставку")
	if not verify(m.selected==0 and m.realm.packed,"Wagon ready"): return
	button_in(demo.detail,"Выпас   V")
	if not tagged(budget.panel,"pasture_area",1): return
	if not tagged(budget.panel,"pasture",4): return
	await shot("pasture-order")
	if not verify(m.selected==0 and demo.map_text.targets.has(40),"Clickable meadow and selected wagon"): return
	click(demo.map_text.targets[40].get_center(),MOUSE_BUTTON_RIGHT)
	if not await until(func():return demo.columns.active<0,"First leg completes"): return
	if not verify(m.forces[0].plan and m.forces[0].plan.site==40,"Future leg to the winter shelter"): return
	var point:=m.realm.camp
	advance_season()
	if not verify(m.season==1 and m.realm.camp==point,"First turn offers redirection"): return
	advance_season()
	if not await until(func():return demo.columns.active<0 and not m.ending,"Arrive at the pasture"): return
	if not verify(m.realm.pasture(m.realm.camp)==4 and not m.pitch_reason(),"Vacant wintering ground"): return
	demo.orders.choose(0,true)
	await shot("shelter")
	button_in(demo.detail,"Разбить лагерь   ·   10 ОД")
	if not verify(not m.realm.packed and m.realm.pasture(m.realm.camp)==4,"Pitch outside the original valley"): return
	key(KEY_HOME)
	if not verify(demo.view.goal==m.realm.camp,"Home goes to moving capital"): return
	await shot("wintering")
	if not verify(demo.region_label.text=="Талас","Camera follows the Talas region"): return
	advance_season()
	key(KEY_F3)
	if not verify(budget.visible and budget.report.pastures[4].rate==0,"Frost shelter reflected in ledger"): return
	await shot("regional-herd")
	key(KEY_V)
	if not verify(budget.ranges and budget.survey.area==1,"Reopen local fields from ledger"): return
	await shot("winter-feed")
	if not tagged(budget.panel,"pasture_area",5) or not tagged(budget.panel,"pasture",15): return
	await shot("eastern-hollow")
	if not verify(demo.map_text.selected==51 and not m.realm.packed and m.realm.pasture(m.realm.camp)==4,"View only, no order"): return
	key(KEY_V)
	if not tagged(budget.panel,"pasture_area",9) or not tagged(budget.panel,"pasture",29): return
	if not verify(demo.map_text.selected==65 and not m.realm.packed,"Distant land card"): return
	key(KEY_F6)
	if not verify(win.visible and win.active==32,"Negotiate with distant family"): return
	key(KEY_ESCAPE)
	print("Leased grazing in Taraz, travelled by right click to the Talas and wintered outside Shu")

func patrol_check() -> void:
	var m: Archives.March=demo.march
	var win: Control=demo.land_window
	var show: Control=demo.turn_show
	m.campaign(1465)
	m.season=3
	m.rivals.start(0,1)
	m.realm.pitch(m.Homes.Grazing.centers[4],1)
	m.footprint()
	m.reserve.resize(1)
	m.realm.lands.seats[12].motive=m.Patrols.CONQUEROR
	demo.columns.refresh()
	demo.home_view()
	demo.orders.updated()
	advance_season()
	key(KEY_SPACE)
	if not verify(demo.orders.raid_alert==12 and m.season==4 and m.realm.lands.seats[12].pressure==4,"Player gets a full turn to act"): return
	var snapshot:=Archives.State.capture(m)
	await shot("risk")
	click(demo.orders.alert.get_global_rect().get_center())
	if not verify(win.visible and win.active==12,"Open threat by clicking warning"): return
	await shot("threat")
	if not tagged(win.panel,"patrol",12): return
	if not verify(m.selected>0 and m.forces[m.selected].source==12 and not m.own(),"Follow Taraz patrol"): return
	await shot("taraz-patrol")
	button_in(demo.detail,"Переговоры   ·   F6")
	if not tagged(win.panel,"treaty","gift"): return
	key(KEY_ESCAPE)
	if not verify(demo.orders.raid_alert<0 and not m.realm.lands.seats[12].war,"Gift avoids escalation"): return
	advance_season()
	key(KEY_SPACE)
	if not verify(not m.encounter and m.season==5 and m.selected==-1,"Peaceful demobilization clears selection"): return
	if not verify(Archives.State.restore(m,snapshot),"Recreate threat with the same seed"): return
	demo.columns.refresh()
	demo.home_view()
	demo.orders.updated()
	advance_season()
	if not await until(func(): return m.encounter and show.visible and show.card.site==12,"Wait for a regional attack"): return
	await shot("pursuit")
	key(KEY_SPACE)
	if not await until(func(): return demo.battle_window.visible and demo.battle_window.panel!=null,"Face actual attackers"): return
	if not verify(m.encounter.at_home and not m.war and m.encounter.theirs.title.contains("Тараз"),"Taraz, not Akkala"): return
	if not await battle("raid"): return
	verify(m.realm.defeated and not m.ending and not m.encounter,"Horde loss finishes enemy turn")
	await shot("fallen")
	print("Evasion by gift and defeat after ignoring a warning from the same save")

func markets_check() -> void:
	var m: Archives.March=demo.march
	var win: Control=demo.budget_window
	m.reset()
	demo.sync()
	key(KEY_F7)
	if not verify(win.visible and win.contracts and win.markets.seats.size()==11,"View opportunities without a treaty"): return
	await shot("partners")
	key(KEY_ESCAPE)
	for id: int in [12,18,24,27,31]:
		var s: Dictionary=m.realm.lands.seats[id]
		s.standing=40
		s.known=true
		m.realm.lands.act(m,id,"trade")
	var foe:=m.spawn(Vector2(-68,0),100,0,true)
	m.forces[foe].source=15
	m.realm.lands.seats[15].known=true
	m.realm.lands.act(m,15,"war")
	demo.columns.refresh()
	demo.orders.updated()
	if not verify(demo.orders.blocked_partner==12,"Flag a disrupted contract"): return
	click(demo.orders.alert.get_global_rect().get_center())
	if not verify(win.visible and win.contracts and win.markets.active==12 and win.report.regional_trade==5,"Lost income by market"): return
	await shot("ambush")
	key(KEY_PAGEDOWN)
	if not verify(win.markets.active==18,"Cycle through contracts"): return
	if not tagged(win.panel,"leg",24): return
	await shot("eastern-trade")
	if not tagged(win.panel,"leg",12): return
	button_in(win.panel,"На карте")
	if not verify(not win.visible and demo.orders.contract==12 and demo.route_visible(),"Reveal the chosen route"): return
	await shot("cut-road")
	key(KEY_F7)
	button_in(win.panel,"К противнику")
	if not verify(demo.land_window.visible and demo.land_window.active==15 and m.realm.lands.seats[15].war,"Inspect only the raiding court"): return
	key(KEY_ESCAPE)
	key(KEY_F7)
	var before: Dictionary=m.forces[1].duplicate(true)
	button_in(win.panel,"Выбрать войско")
	if not verify(not win.visible and m.selected==1 and demo.orders.contract==12 and m.forces[1]==before,"Select escort without ordering it"): return
	await create_timer(.56).timeout
	var snapshot:=Archives.State.capture(m)
	var point: Vector2=demo.view.unproject_position(demo.field.point(-63,3))
	var hold:=InputEventMouseButton.new()
	hold.position=point
	hold.button_index=MOUSE_BUTTON_RIGHT
	hold.pressed=true
	root.push_input(hold,true)
	await shot("escort-plan")
	var project: Dictionary=demo.orders.last_order.get("cover",{})
	if not verify(project.get("amount")==12 and project.opened==5 and demo.orders.prompt.text.contains("5 → 12"),"Right mouse projects all released routes"): return
	var drag:=InputEventMouseMotion.new()
	drag.position=demo.view.unproject_position(demo.field.point(-63,13))
	root.push_input(drag,true)
	await shot("escort-outside")
	if not verify(demo.orders.last_order.get("cover",{}).get("amount")==5,"Moving outside the circle removes the projected gain"): return
	drag.position=demo.orders.badges[foe].get_center()
	root.push_input(drag,true)
	await shot("escort-contact")
	if not verify(demo.orders.last_order.get("enemy")==foe and not demo.orders.last_order.has("cover"),"Combat makes delivery uncertain"): return
	hold.position=demo.orders.end_turn.get_global_rect().get_center()
	hold.pressed=false
	root.push_input(hold,true)
	if not verify(not demo.orders.aiming and not m.encounter and Archives.State.capture(m)==snapshot,"Cancel forecast over the HUD"): return
	hold.position=point
	hold.pressed=true
	root.push_input(hold,true)
	if not verify(demo.orders.last_order.get("cover",{})==project,"Repeat projection"): return
	hold.pressed=false
	root.push_input(hold,true)
	if not await until(func():return demo.columns.active<0,"Send the guard"): return
	if not verify(m.forecast().trade==12 and not m.encounter and demo.orders.blocked_partner<0,"Protect three roads without triggering a fight"): return
	await shot("escort-arrived")
	key(KEY_F3)
	button_in(win.panel,"Путь")
	var button: Button
	for child: Node in win.panel.find_children("*","Button",true,false):
		if child.text.begins_with("Дальние рынки"): button=child
	if not verify(is_instance_valid(button),"Link from the Silk Road account"): return
	click(button.get_global_rect().get_center())
	await shot("escort")
	if not verify(win.contracts and win.markets.entries[12].guard==200 and win.report.regional_trade==12,"Compare irregular guard strength"): return
	key(KEY_ESCAPE)
	advance_season()
	key(KEY_F7)
	button_in(win.panel,"Итоги сезона")
	await shot("contracts")
	if not verify(win.previous and win.markets.entries[12].deliveries==1 and win.report.regional_trade==12,"Settled routes from previous report"): return
	key(KEY_ESCAPE)
	print("Protected the Talas road and reopened three of five treaties worth seven gold")
	m.campaign(7788)
	m.rivals.start(m.Neighbours.ENVOY,m.Neighbours.PROTECTOR)
	var land:=m.realm.lands
	for id: int in [18,21,31]:
		var s: Dictionary=land.seats[id]
		s.known=true
		s.standing=48
		land.act(m,id,"trade")
	var seat:Dictionary=land.seats[12]
	seat.motive=m.Patrols.TRADER
	land.act(m,12,"war")
	demo.columns.refresh()
	demo.home_view()
	demo.orders.updated()
	for t in 4:
		advance_season()
		key(KEY_SPACE)
		if not verify(m.season==t+1,"Let the district muster"): return
	if not verify(demo.orders.blocked_partner==18 and m.previous_budget.regional_trade==2,"Enemy chose the crossroads on its own"): return
	key(KEY_F7)
	button_in(win.panel,"Итоги сезона")
	await shot("blockade")
	if not verify(not win.panel.has_node("EscortChoice"),"No current orders from old report"): return
	button_in(win.panel,"К прогнозу")
	button_in(win.panel,"Переговоры")
	if not tagged(demo.land_window.panel,"land",12): return
	if not tagged(demo.land_window.panel,"treaty","peace"): return
	key(KEY_ESCAPE)
	if not verify(not seat.war and m.forecast().regional_trade==9,"Peace via the council ends the blockade"): return
	print("Autonomous regional interdiction and recovery by treaty")

func provisions_check() -> void:
	var m: Archives.March=demo.march
	var win: Control=demo.budget_window
	m.reset()
	m.realm.livestock[9]=0
	demo.orders.updated()
	advance_season()
	if not verify(m.total()==640 and m.previous_budget.crisis,"One hunger season"): return
	key(KEY_F3)
	await shot("famine")
	button_in(win.panel,"Ярмарка")
	if not tagged(win.panel,"supply",true): return
	if not verify(m.realm.provision==24 and not win.report.crisis and win.report.purchase_cost==12,"Allow relief after salaries"): return
	await shot("provision")
	button_in(win.panel,"Прогноз")
	await shot("planned")
	var expected_gold: int=win.report.gold
	key(KEY_ESCAPE)
	advance_season()
	if not verify(m.realm.gold==expected_gold and m.total()==640 and m.realm.population[9]>2835,"Recovery and retained losses"): return
	key(KEY_F3)
	button_in(win.panel,"Итоги сезона")
	await shot("receipt")
	key(KEY_ESCAPE)
	m.reset()
	m.realm.clan.joined=true
	m.realm.clan.contact=true
	m.realm.clan.loyalty=65
	m.realm.owned=true
	m.forces.erase(2)
	m.realm.livestock[9]=0
	m.realm.livestock[6]=0
	m.realm.livestock[10]=0
	m.realm.provision=0
	demo.columns.refresh()
	demo.orders.updated()
	key(KEY_F3)
	await shot("stock")
	if not verify(win.report.sites.size()==3 and win.report.purchase_cost==36,"One charged lot per hungry site"): return
	button_in(win.panel,"Ярмарка")
	await shot("three")
	if not tagged(win.panel,"supply",true): return
	if not verify(m.realm.provision==-1 and win.report.crisis,"Cancel standing order before the season ends"): return
	key(KEY_ESCAPE)
	m.reset()
	m.realm.livestock[9]=800
	demo.orders.updated()
	key(KEY_F3)
	button_in(win.panel,"Ярмарка")
	if not tagged(win.panel,"supply",true): return
	if not tagged(win.panel,"stock",true) or not tagged(win.panel,"stock",true): return
	if not verify(m.realm.stockpile==4 and win.report.purchase_cost==12,"Prepare an annual reserve before hunger sets in"): return
	await shot("reserve")
	var next: Dictionary=win.report
	key(KEY_ESCAPE)
	advance_season()
	if not verify(m.previous_budget==next,"Real reserve purchased for the shown price"): return
	print("Starvation, standing order, recovery, settlement across three households and advance reserve")

func occupation_check() -> void:
	var m: Archives.March=demo.march
	var win: Control=demo.land_window
	var fight: Control=demo.battle_window
	m.campaign(2018)
	m.season=8
	var r=m.realm
	var land=r.lands
	var post: Dictionary=land.seats[12]
	post.attached=true
	post.known=true
	post.pledged=0
	post.loyalty=100
	var s: Dictionary=land.seats[15]
	s.known=true
	s.motive=m.Patrols.CONQUEROR
	land.act(m,15,"war")
	var u=m.forces[m.spawn(land.gate(12),400,0,true)]
	u.source=15
	demo.columns.refresh()
	demo.home_view()
	demo.orders.updated()
	advance_season()
	key(KEY_SPACE)
	if not await until(func():return fight.visible and fight.panel!=null,"Defence of Taraz"): return
	await shot("fortress")
	button_in(fight.panel,"Вступить в бой")
	await shot("seized")
	button_in(fight.panel,"Продолжить")
	if not await until(func():return not m.ending and not m.encounter,"First summer under occupation"): return
	if not verify(m.season==9 and demo.orders.occupation_alert==12 and r.controls(12),"Two full seasons for relief"): return
	var held:=Archives.State.capture(m)
	click(demo.orders.alert.get_global_rect().get_center())
	if not verify(win.visible and win.active==15,"Negotiate with the aggressor"): return
	await shot("terms")
	if not tagged(win.panel,"treaty","peace"): return
	key(KEY_ESCAPE)
	if not verify(land.holds.is_empty() and not s.war and r.controls(12),"Paid peace"): return
	if not verify(Archives.State.restore(m,held),"Load occupation"): return
	demo.columns.refresh()
	demo.orders.updated()
	advance_season()
	key(KEY_SPACE)
	if not verify(m.season==10 and m.realm.lands.holds.has(12),"Last season for a relief party"): return
	demo.select(12)
	await shot("rescue-town")
	var city: Vector2=m.realm.lands.gate(12)
	var relief:=m.spawn(city+Vector2(23.,3.),600,0)
	demo.columns.refresh()
	demo.orders.choose(relief,true)
	await shot("rescue-aim")
	if not verify(demo.map_text.targets.has(12),"Find the occupied city by name"): return
	click(demo.map_text.targets[12].get_center(),MOUSE_BUTTON_RIGHT)
	if not await until(func():return fight.visible and fight.panel!=null,"Fight the occupier"): return
	if not verify(m.encounter.rescue==12,"Relieving army at the correct walls"): return
	if not await battle("liberation"): return
	if not verify(m.realm.lands.holds.is_empty() and m.realm.controls(12),"Restored the market without peace"): return
	if not verify(Archives.State.restore(m,held),"Replay after losing the last camp"): return
	m.realm.captive=true
	m.reserve=[]
	m.forces[1].source=12
	m.footprint()
	demo.columns.refresh()
	demo.orders.updated()
	key(KEY_F6)
	if not tagged(win.panel,"treaty","cede"): return
	await shot("concession")
	button_in(win.panel,"Подтвердить")
	if not verify(m.realm.defeated and not win.visible and demo.orders.end_turn.disabled,"Last city lost"): return
	await shot("city-fallen")
	print("Defence, indemnity, last-season rescue and end of campaign")

func grievance_check() -> void:
	var m: Archives.March=demo.march
	m.reset()
	var land:=m.realm.lands
	var family: Dictionary=land.seats[28]
	family.attached=true
	family.known=true
	family.pledged=0
	family.coerced=true
	family.loyalty=29
	m.realm.livestock[28]=0
	demo.orders.updated()
	advance_season()
	if not await until(func(): return m.season==1 and not m.ending and demo.columns.active<0,"Settle a hungry season"): return
	var before:=Archives.State.capture(m)
	if not verify(demo.orders.land_alert==28 and family.loyalty==12,"Warning when hunger and coercion coincide"): return
	click(demo.orders.alert.get_global_rect().get_center())
	var win: Control=demo.land_window
	if not verify(win.visible and win.active==28,"Identify the family"): return
	await shot("grievance")
	if not tagged(win.panel,"treaty","gift"): return
	if not verify(family.loyalty==30 and not family.grievance,"Keep the oath by gift"): return
	key(KEY_ESCAPE)
	if not verify(Archives.State.restore(m,before),"Restore earlier grievance"): return
	demo.columns.refresh()
	demo.orders.updated()
	advance_season()
	if not await until(func(): return m.season==2 and not m.ending and demo.columns.active<0,"Unanswered protest"): return
	key(KEY_F6)
	if not tagged(win.panel,"land",28): return
	await shot("revolt")
	if not verify(m.realm.lands.seats[28].war and m.realm.lands.seats[28].grievance.contains("Голод"),"Visible reason for revolt"): return
	key(KEY_ESCAPE)
	print("Gift restores loyalty and an unanswered protest leads to war")

func story_bounds(panel: Panel) -> void:
	for item: Label in panel.find_children("*","Label",true,false):
		if not item.is_visible_in_tree(): continue
		if item.has_meta("check_wrap"):
			verify(item.get_line_count()<=item.get_visible_line_count(),"Wrapped petition fits "+item.text.left(28))
		elif not item.autowrap_mode and item.clip_text:
			var font:=item.get_theme_font("font")
			var width:=font.get_string_size(item.text,HORIZONTAL_ALIGNMENT_LEFT,-1,item.get_theme_font_size("font_size")).x
			verify(width<=item.size.x+2,"Line clipped "+item.text+"  %d / %d"%[width,item.size.x])

func stories_check() -> void:
	var m: Archives.March=demo.march
	var orders: Control=demo.orders
	m.campaign(0)
	if not verify(m.accords.act(m,"trade"),"Enable road to Akkala"): return
	orders.updated()
	advance_season()
	key(KEY_SPACE)
	if not await until(func(): return m.season==1 and not m.ending and orders.visitor.visible,"A new visitor"): return
	if not verify(m.petitions.current.id=="axle","Caravan on an open route"): return
	await shot("visitor")
	click(orders.visitor.get_global_rect().get_center())
	if not verify(orders.open_book and orders.chronicle.page==1,"Visit via map"): return
	advance_season()
	if not verify(m.season==1,"No season change behind panel"): return
	await shot("petition")
	story_bounds(orders.journal)
	if not tagged(orders.journal,"response","lend"): return
	if not verify(m.petitions.gold_delta==-9 and not orders.visitor.visible,"Single payment and alert cleared"): return
	await shot("promise")
	key(KEY_ESCAPE)
	for t in 3:
		advance_season()
		key(KEY_SPACE)
		await process_frame
	if not verify(m.season==4 and m.petitions.current.get("id")=="return","Merchant returns after three seasons"): return
	key(KEY_F8)
	await shot("payment")
	if not tagged(orders.journal,"response","herd"): return
	if not verify(m.petitions.history[0].applied.herd==680 and m.petitions.history.size()==2,"Reward and two outcomes"): return
	await shot("reward")
	story_bounds(orders.journal)
	if not tagged(orders.journal,"entry",1): return
	if not verify(orders.chronicle.selected==1 and m.petitions.history.size()==2,"Read earlier reply"): return
	key(KEY_F8)
	key(KEY_B)
	await shot("chronicle")
	key(KEY_ESCAPE)
	# Render every body, receipt and alternative with real fonts at the chosen scale.
	for id: String in m.Petitions.nodes:
		m.reset()
		var site:=9
		for candidate: int in [9,27,12]:
			if m.Petitions.legal_site(id,candidate):
				site=candidate
				break
		m.petitions.issue(m,id,site)
		key(KEY_F8)
		await RenderingServer.frame_post_draw
		story_bounds(orders.journal)
		key(KEY_ESCAPE)
	print("56 responses rendered, two accepted and a promise honoured after three seasons")

# Record inputs that can also be sent to the Windows executable. The initial
# file is a standard untouched campaign with a repeatable random seed.
var trace_out:=""
var pointer_log: Array=[]

func choose_home(id: int) -> bool:
	key(KEY_HOME)
	await create_timer(1.1).timeout
	await RenderingServer.frame_post_draw
	var cam: Camera3D=demo.view
	print("Seek ",id," | ",cam.focus," -> ",cam.goal," size ",cam.size," label ",demo.map_text.targets.get(id)," HUD ",demo.hud.visible," trade ",demo.march.accords.trade," diplomacy ",demo.diplomacy.visible," names ",demo.map_text.show_names)
	if not demo.map_text.targets.has(id):
		var canvas: Control=demo.map_text
		print("Missing rect ",canvas.size," alpha ",canvas.alpha[id]," site ",cam.unproject_position(canvas.world(id))," shapes ",canvas.shapes," flags ",demo.places.models[3].visible," detail ",demo.detail.visible," last events ",pointer_log.slice(-6))
		var file:=OS.get_environment("GREAT_STEPPE_QA_DIR")
		if file: root.get_texture().get_image().save_png(file.path_join("missing-home.png"))
		await create_timer(1.).timeout
		await RenderingServer.frame_post_draw
		print("One second later ",canvas.targets.keys()," focus ",cam.focus)
		return verify(false,"Missing home label "+str(id))
	click(demo.map_text.targets[id].get_center())
	return verify(demo.map_text.selected==id and demo.detail.visible,"Select home "+str(id))

func trace_start(seed_value: int) -> bool:
	var folder:=OS.get_environment("GREAT_STEPPE_QA_DIR")
	if folder=="": return true
	trace_out=folder.path_join("start-"+str(seed_value))
	pointer_log.clear()
	var archive:=Archives.new(trace_out)
	return verify(archive.store(Archives.QUICK,demo.march,demo.session.view_state()),"Store clean start")

func trace_save() -> bool:
	if not trace_out: return true
	var m: Archives.March=demo.march
	var state:=Archives.State.capture(m)
	if not verify(not state.is_empty(),"Save after campaign"): return false
	var log_file:=FileAccess.open(trace_out.path_join("inputs.json"),FileAccess.WRITE)
	if not verify(log_file!=null,"Record Windows input"): return false
	log_file.store_string(JSON.stringify({"width":expected.x,"height":expected.y,
		"events":pointer_log,"season":m.season,"result":Archives.Codec.new().write(state)}))
	log_file.close()
	print("Recorded ",pointer_log.size()," inputs for ",m.season," seasons")
	trace_out=""
	return true

func step_campaign(turn: int) -> bool:
	advance_season()
	if demo.turn_show.visible: key(KEY_SPACE)
	await process_frame
	if trace_out:
		var state:=Archives.State.capture(demo.march)
		var body:=Archives.Codec.new().write(state)
		if not verify(not state.is_empty() and not body.is_empty(),"Encode season "+str(turn)): return false
		pointer_log.append({"turn":turn,"gold":demo.march.realm.gold,"campaign":body.sha256_text()})
	return verify(demo.march.season==turn and not demo.march.ending,"Play season "+str(turn))

func court_path() -> bool:
	var m: Archives.March=demo.march
	var o: Control=demo.orders
	var win: Control=demo.land_window
	var land:=m.realm.lands
	click(o.goal.get_global_rect().get_center())
	if not verify(o.open_book and o.chronicle.page==2,"Goals from the map"): return false
	await shot("goals")
	story_bounds(o.journal)
	if not tagged(o.journal,"pursue",1): return false
	key(KEY_ESCAPE)
	key(KEY_F3)
	button_in(demo.budget_window.panel,"Ярмарка")
	for tap in 2:
		if not tagged(demo.budget_window.panel,"supply",true): return false
	key(KEY_ESCAPE)
	key(KEY_F2)
	button_in(demo.diplomacy.panel,"Торговля  +3")
	key(KEY_ESCAPE)
	if not await choose_home(9): return false
	button_in(demo.detail,"Постройки")
	button_in(demo.detail,"30")
	key(KEY_ESCAPE)
	if not verify(m.accords.trade and m.realm.provision==0 and m.realm.buildings.has(m.Homes.TENT) and m.ambitions.chosen==1,"Treaty, procurement and trade tent"): return false
	key(KEY_F6)
	for id: int in [27,28,29]:
		if not tagged(win.panel,"land",id) or not tagged(win.panel,"treaty","envoy"): return false
	key(KEY_ESCAPE)
	for t in 20:
		if not await step_campaign(t+1): return false
		if t>=6: continue
		key(KEY_F6)
		for id: int in [27,28,29]:
			if not land.seats[id].known or land.hands(id): continue
			if not tagged(win.panel,"land",id): return false
			if land.relation(id)<55 and not tagged(win.panel,"treaty","gift"): return false
			if land.relation(id)>=55 and not tagged(win.panel,"treaty","oath"): return false
		key(KEY_ESCAPE)
	if not verify(demo.court_window.visible and m.ambitions.cohort(m).size()==3,"Three trusted partners at council"): return false
	button_in(demo.court_window.panel,"Провозгласить ханом")
	for t in 4:
		if not await step_campaign(t+21): return false
	if not verify(o.open_book and o.chronicle.page==3 and m.ambitions.pending==1,"Voluntary union achieved"): return false
	await shot("horde-victory")
	story_bounds(o.journal)
	button_in(o.journal,"Продолжить")
	if not verify(not o.open_book and not m.ambitions.pending,"Return to a living campaign"): return false
	if not await step_campaign(25): return false
	key(KEY_J)
	if not tagged(o.journal,"pursue",1): return false
	if not verify(o.chronicle.page==3 and m.ambitions.earned[1].season==24,"Original summary remains accessible"): return false
	key(KEY_ESCAPE)
	print("Unmodified start 1223 via UI. Oath ",m.ambitions.earned[1]," continued at ",m.date())
	return true

func city_path() -> bool:
	var m: Archives.March=demo.march
	var o: Control=demo.orders
	var win: Control=demo.land_window
	var land:=m.realm.lands
	key(KEY_J)
	if not tagged(o.journal,"pursue",2): return false
	key(KEY_J)
	key(KEY_F2)
	button_in(demo.diplomacy.panel,"Торговля  +3")
	key(KEY_ESCAPE)
	key(KEY_F6)
	for id: int in [15,18]:
		if not tagged(win.panel,"land",id) or not tagged(win.panel,"treaty","envoy"): return false
	key(KEY_ESCAPE)
	for t in 14:
		if t<5 and not m.realm.owned:
			key(KEY_F2)
			button_in(demo.diplomacy.panel,"Посольство")
			if m.accords.standing<85: button_in(demo.diplomacy.panel,"Дар   ·   16")
			if t==4:
				button_in(demo.diplomacy.panel,"Пригласить город в ханство")
				button_in(demo.diplomacy.panel,"Подтвердить")
			key(KEY_ESCAPE)
		if m.realm.owned and m.realm.level<6 and m.realm.gold>=m.realm.cost(m.Homes.UPGRADE):
			if not await choose_home(6): return false
			button_in(demo.detail,"Постройки")
			button_in(demo.detail,str(m.realm.cost(m.Homes.UPGRADE)))
			key(KEY_ESCAPE)
		if t<5:
			key(KEY_F6)
			for id: int in [12,15,18]:
				if not land.seats[id].known or land.seats[id].trade: continue
				if not tagged(win.panel,"land",id): return false
				if land.relation(id)<25 and not tagged(win.panel,"treaty","gift"): return false
				if land.relation(id)>=25 and not tagged(win.panel,"treaty","trade"): return false
			key(KEY_ESCAPE)
		if not await step_campaign(t+1): return false
		if t==12:
			key(KEY_J)
			await shot("goals-progress")
			story_bounds(o.journal)
			key(KEY_ESCAPE)
	if not verify(o.open_book and o.chronicle.page==3 and m.ambitions.pending==2,"Merchant victory, level %d, payments %d"%[m.realm.level,m.ambitions.streak]): return false
	await shot("cities-victory")
	story_bounds(o.journal)
	button_in(o.journal,"Продолжить")
	if not await step_campaign(15): return false
	print("Unmodified start 0 via UI. Trade ",m.ambitions.earned[2]," continued at ",m.date())
	return true

func refocus_check() -> void:
	var m: Archives.March=demo.march
	m.campaign(1223)
	demo.session.restore_scene({})
	demo.select(-1)
	demo.orders.updated()
	demo.sync()
	var original:=Archives.State.capture(m)
	var elapsed:=0
	var frames:=0
	var peak:=0
	var slowest:=0
	for cycle in 32:
		var settle: int=cycle%4
		key(KEY_J)
		if not verify(demo.orders.open_book,"Cannot open chronicle"): return
		key(KEY_ESCAPE)
		key(KEY_F3)
		if not verify(demo.budget_window.visible,"Cannot open ledger"): return
		button_in(demo.budget_window.panel,"Ярмарка")
		key(KEY_ESCAPE)
		key(KEY_F2)
		if not verify(demo.diplomacy.visible and not demo.map_text.visible,"Cannot open diplomacy"): return
		match settle:
			1: await RenderingServer.frame_post_draw
			2: await create_timer(.18).timeout
			3: await create_timer(.75).timeout
		key(KEY_ESCAPE)
		key(KEY_HOME)
		var start:=Time.get_ticks_msec()
		var stable:=0
		while Time.get_ticks_msec()-start<=2400 and stable<2:
			await RenderingServer.frame_post_draw
			if not verify(demo.map_text.is_visible_in_tree() and not demo.diplomacy.visible,"Stuck on diplomacy"): return
			var view: Camera3D=demo.view
			if absf(view.size-80.)<.03 and view.focus.distance_to(Vector2(0,-15))<.02:
				var targets: Dictionary=demo.map_text.targets
				if not verify(targets.has_all([6,9]),"Settled camera lost city or horde, cycle "+str(cycle)): return
				stable+=1
			else: stable=0
			frames+=1
		var took:=Time.get_ticks_msec()-start
		if not verify(stable==2,"Map did not settle after Home"): return
		peak=maxi(took,peak)
		elapsed+=took
		if took>=1100: slowest+=1
		var id: int=6 if cycle%8>=4 else 9
		var at: Vector2=demo.map_text.targets[id].get_center()
		if not verify(demo.map_text.locate(at)==id and demo.orders.pick(at)<0,"Another sign covers the site"): return
		click(at)
		if not verify(demo.map_text.selected==id and demo.detail.visible,"Mouse did not open site"): return
		if cycle in [0,15,24,31]: await shot("home-"+str(cycle))
		key(KEY_ESCAPE)
		if not verify(not demo.detail.visible and Archives.State.capture(m)==original,"Inspection changed the campaign"): return
		if cycle%8==7:
			print("Returns ",cycle+1," nodes ",Performance.get_monitor(Performance.OBJECT_NODE_COUNT)," objects ",Performance.get_monitor(Performance.OBJECT_COUNT)," resources ",Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	print("Diplomacy and Home 32 returns, ",frames," frames, mean ",elapsed/32.," ms, worst ",peak," ms, at least 1100 ms ",slowest)

func continue_to_1515() -> bool:
	var m: Archives.March=demo.march
	if m.realm.provision<0:
		key(KEY_F3)
		button_in(demo.budget_window.panel,"Ярмарка")
		for tap in 2:
			if not tagged(demo.budget_window.panel,"supply",true): return false
		key(KEY_ESCAPE)
	if not verify(m.realm.provision==0,"Treasurer must keep households fed"): return false
	while true:
		if m.court.pending:
			if not verify(demo.court_window.visible,"Council failed to open at "+str(m.season)): return false
			button_in(demo.court_window.panel,"Провозгласить ханом")
			if not verify(not m.court.pending,"Succession at "+str(m.season)): return false
		if m.season%50==0:
			await shot("season-%d-%d"%[m.petitions.seed,m.season])
			print("Year ",m.date()," seed ",m.petitions.seed," elections ",m.court.decisions," nodes ",Performance.get_monitor(Performance.OBJECT_NODE_COUNT)," objects ",Performance.get_monitor(Performance.OBJECT_COUNT)," resources ",Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)," texture bytes ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED))
		if m.season>=200: break
		if not verify(not m.encounter and not m.realm.defeated and not m.ambitions.pending,"Unexpected decision at "+str(m.season)): return false
		if not await step_campaign(m.season+1): return false
	return verify(m.season==200 and m.court.decisions>=4 and m.ambitions.earned.size()==1,"Fifty years under successive rulers")

# A legal autumn checkpoint, with no edits to the treasury, troops, RNG,
# ownership, positions or seasons. The same save starts all three replays.
func district_start(m: Archives.March) -> bool:
	m.campaign(3)
	var r:=m.realm
	for t in 14:
		if m.ambitions.pending: m.ambitions.continue_reign()
		if m.court.pending: m.court.elect(m,m.court.ranking(m)[0].id)
		if t==0:
			r.provision=0
			if not verify(m.accords.act(m,"trade"),"Open trade"): return false
			m.choose(1)
			if not verify(not m.commit(Vector2.ZERO,-1,true).has("error"),"Return riders"): return false
		if not r.owned:
			if m.accords.standing<85: m.accords.act(m,"gift")
			if not m.accords.error(m,"union"): m.accords.act(m,"union")
		if r.owned:
			for uid: int in m.forces.keys():
				var u: Dictionary=m.forces[uid]
				if u.foreign or u.share<.5 or u.source!=6: continue
				m.choose(uid)
				if not verify(not m.commit(Vector2.ZERO,-1,false,6).has("error"),"Patrol back behind the walls"): return false
		if t==10 and not verify(r.lands.act(m,12,"war"),"War on Taraz"): return false
		m.end_season()
		if not verify(not m.encounter and m.season==t+1 and m.Villages.raider(m,7)==(3 if t==13 else -1),"First raid "+str(t)): return false
	m.choose(-1)
	if not verify(r.livestock[6]==2118 and r.city_loyalty==94 and r.gold==271 and m.total()==1400,"One starting ledger"): return false
	var folder:=OS.get_environment("GREAT_STEPPE_QA_DIR")
	var archive:=Archives.new(folder.path_join("start-301"))
	var view:={"goal":Vector2(20.,5.),"zoom":58.,"tilt":47.,"yaw":0.,"site":-1,
		"layer":0,"borders":0,"trade":0,"labels":true,"advice":0}
	if not verify(archive.store(Archives.QUICK,m,view),"Save the village decision"): return false
	var source:=archive.path(Archives.QUICK)
	for scenario in [302,303]:
		var copy:=folder.path_join("start-"+str(scenario))
		if not verify(DirAccess.make_dir_absolute(copy)==OK and DirAccess.copy_absolute(source,copy.path_join("quick.json"))==OK,"Copy shared checkpoint"): return false
	return true

func sortie_at_farm(m: Archives.March) -> bool:
	var o: Control=demo.orders
	if not verify(demo.map_text.targets.has(6),"Akkala plaque visible"): return false
	click(demo.map_text.targets[6].get_center())
	if not verify(m.station==6 and o.list.scroll,"City roster available"): return false
	await RenderingServer.frame_post_draw
	for i in 2:
		var row: Button=o.list.scroll.get_child(0).get_child(i)
		click(row.get_global_rect().get_center())
		await process_frame
	if not verify(m.marked.size()==2,"Select two infantry companies"): return false
	key(KEY_2)
	pointer_log.append({"wait":1650})
	await create_timer(1.3).timeout
	await RenderingServer.frame_post_draw
	if not verify(m.marked.size()==2 and o.badges.has(3),"Raiding column in range"): return false
	await shot("sortie-raiders")
	click(o.badges[3].get_center(),MOUSE_BUTTON_RIGHT)
	pointer_log.append({"wait":2200})
	await create_timer(2.).timeout
	var win: Control=demo.battle_window
	if not verify(win.visible and m.encounter and not m.encounter.siege,"Intercept at the village entrance"): return false
	await shot("sortie-village")
	button_in(win.panel,"Вступить в бой")
	await shot("sortie-losses")
	if not verify(m.encounter.result and m.encounter.result.won,"Sortie wins"): return false
	button_in(win.panel,"К карте")
	pointer_log.append({"wait":950})
	await create_timer(.84).timeout
	return verify(m.Villages.raider(m,7)<0 and not m.encounter,"Reopen the road in the same season")

func aim_plaque(at: Vector2) -> void:
	var move:=InputEventMouseMotion.new()
	move.position=at
	root.push_input(move,true)
	for i in 3: await RenderingServer.frame_post_draw

# Match the city's hover sequence on the raiders themselves. The first
# clear army slot is temporarily occupied by the message.
func shield_click() -> bool:
	var o: Control=demo.orders
	await aim_plaque(Vector2(61,82))
	if not verify(o.badges.has(3),"Raiders before feedback"): return false
	var from: Rect2=o.badges[3]
	demo.view.slide(Vector2(0.,from.position.y-121.))
	await RenderingServer.frame_post_draw
	if not verify(o.badges.has(3),"Upper army shield"): return false
	var clear: Rect2=o.badges[3]
	o.updated("Впереди зима")
	await RenderingServer.frame_post_draw
	if not verify(o.badges.has(3),"Raiders have a second slot"): return false
	var below: Rect2=o.badges[3]
	if not verify(clear.intersects(o.notice.get_rect()) and not below.intersects(o.notice.get_rect()),"Message displaced the shield"): return false
	await aim_plaque(below.get_center())
	if not verify(not o.notice.visible and o.badges.get(3)==below and o.pick(below.get_center())==3,"Shield held while pointing"): return false
	await shot("shield-steady")
	click(below.get_center())
	if not verify(demo.march.selected==3,"Select raiders after feedback"): return false
	demo.select(-1)
	await aim_plaque(Vector2(61,82))
	return verify(o.badges.get(3)==clear,"Free space after leaving the shield")

# Reproduce the race seen in the unmodified EXE. A short message occupies
# the top of the map, so the city name appears below the walls. The cursor
# dismisses the message between hover and mouse-down.
func plaque_click(m: Archives.March) -> bool:
	var archive:=Archives.new(OS.get_environment("GREAT_STEPPE_QA_DIR").path_join("start-301"))
	var loaded:=archive.resume(Archives.QUICK,m)
	if not verify(loaded.has("view"),"Caption test save"): return false
	demo.session.restore_scene(loaded.view)
	demo.select(-1)
	var board: Control=demo.map_text
	var o: Control=demo.orders
	o.updated()
	demo.sync()
	if not await shield_click(): return false
	demo.session.restore_scene(loaded.view)
	await aim_plaque(Vector2(61,82))
	if not verify(board.targets.has(6),"City before feedback"): return false
	var clear: Rect2=board.targets[6]
	# At any aspect ratio, place the upper plaque in the path of the message.
	demo.view.slide(Vector2(0.,clear.position.y-117.))
	await RenderingServer.frame_post_draw
	if not verify(board.targets.has(6),"Upper plaque"): return false
	clear=board.targets[6]
	o.updated(archive.last_notice)
	await shot("plaque-notice")
	if not verify(o.notice.visible and board.targets.has(6),"Notification and city both visible"): return false
	var below: Rect2=board.targets[6]
	print("Plaque ",clear," -> ",below," message ",o.notice.get_rect())
	if not verify(below.position.y>clear.end.y and not below.intersects(o.notice.get_rect()),"Plaque has moved below the city"): return false
	await aim_plaque(below.get_center())
	print("Pointer ",o.cursor," feedback ",o.notice.visible," hit ",board.targets.get(6))
	if not verify(not o.notice.visible and board.sign_at(below.get_center())==6,"Pointing at a city moved its name"): return false
	await shot("plaque-steady")
	await aim_plaque(Vector2(61,82))
	if not verify(board.targets.get(6)==clear,"Space freed after leaving the plaque"): return false
	o.updated(archive.last_notice)
	await RenderingServer.frame_post_draw
	await aim_plaque(below.get_center())
	click(below.get_center())
	return verify(m.station==6 and o.list.scroll,"Click on the old spot opens the right garrison")

func farm_trial() -> void:
	var m: Archives.March=demo.march
	if not district_start(m): return
	if not await plaque_click(m): return
	var folder:=OS.get_environment("GREAT_STEPPE_QA_DIR")
	for i in 3:
		var branch: String=["wait","treaty","counter"][i]
		trace_out=folder.path_join("start-"+str(301+i))
		pointer_log.clear()
		var archive:=Archives.new(trace_out)
		var loaded:=archive.resume(Archives.QUICK,m)
		if not verify(loaded.has("view") and not loaded.backup,"Load autumn"): return
		demo.session.restore_scene(loaded.view)
		demo.select(-1)
		demo.orders.updated()
		demo.sync()
		await create_timer(.85).timeout
		if not verify(m.season==14 and m.Villages.raider(m,7)==3,"Same live patrol "+branch): return
		if i==0: await shot("village-autumn")
		if i==1:
			key(KEY_F6)
			if not tagged(demo.land_window.panel,"land",12): return
			await shot("village-truce")
			if not tagged(demo.land_window.panel,"treaty","peace"): return
			key(KEY_ESCAPE)
			if not verify(not m.realm.lands.seats[12].war and m.realm.gold==261,"Pay for peace"): return
		if i==2 and not await sortie_at_farm(m): return
		if not await step_campaign(15): return
		await create_timer(.42).timeout
		if not verify(m.previous_budget.sites[1].village==(0 if not i else 80),"Winter wheat "+branch): return
		if not await step_campaign(16): return
		await create_timer(.48).timeout
		var r:=m.realm
		if not verify(r.livestock[6]==[1897,2142,2152][i] and r.gold==[305,295,311][i],"Spring receipts "+branch+" "+str([r.livestock[6],r.gold])): return
		if not verify(m.total()==[1400,1400,1310][i] and r.city_loyalty==[92,98,98][i],"Spring losses "+branch): return
		if not verify(trace_save(),"Final save "+branch): return
		print("Sarybulak ",branch," herd ",r.livestock[6]," treasury ",r.gold," troops ",m.total()," support ",r.city_loyalty)
		key(KEY_F3)
		button_in(demo.budget_window.panel,"Итоги сезона")
		await shot("spring-"+branch)
		key(KEY_ESCAPE)

func battle_path() -> void:
	# Nothing below changes the starting army, location or combat rolls.
	# All commands after the fresh save go through the actual interface.
	var m: Archives.March=demo.march
	m.campaign(1465)
	demo.session.restore_scene({})
	demo.select(-1)
	demo.columns.refresh()
	demo.orders.updated()
	demo.sync()
	await RenderingServer.frame_post_draw
	if not trace_start(1465): return
	key(KEY_F2)
	var terms: Control=demo.diplomacy
	button_in(terms.panel,"Объявить войну")
	await shot("war")
	button_in(terms.panel,"Подтвердить")
	key(KEY_ESCAPE)
	if not verify(m.war and not terms.visible,"War via diplomacy"): return
	key(KEY_HOME)
	await create_timer(1.35).timeout
	await RenderingServer.frame_post_draw
	var o: Control=demo.orders
	if not verify(o.badges.has_all([1,2]),"Both forces on screen"): return
	click(o.badges[1].get_center())
	if not verify(m.selected==1 and demo.detail.visible,"Select the mounted force"): return
	button_in(demo.detail,"Полководцы")
	await shot("officers")
	button_in(demo.command_window.panel,"Назначить")
	if not verify(m.forces[1].leader>=0,"Commander appointed"): return
	await shot("command")
	if not verify(o.badges.has(2),"Enemy banner visible"): return
	click(o.badges[2].get_center(),MOUSE_BUTTON_RIGHT)
	var win: Control=demo.battle_window
	if trace_out: pointer_log.append({"wait":2500})
	await create_timer(2.1).timeout
	if not verify(win.visible and win.panel and m.encounter,"Immediate battle after right click"): return
	await shot("forces")
	button_in(win.panel,"Жекпе-жек")
	await shot("champions")
	button_in(win.panel,"Бросить вызов")
	if not verify(win.duels.stage!=null,"Both sides accept"): return
	if trace_out: pointer_log.append({"wait":6200,"duel":true})
	await create_timer(.69).timeout
	await shot("clash")
	await create_timer(2.6).timeout
	if not verify(win.duels.stage==null and m.encounter.duel.morale!=0,"Animated duel settled"): return
	await shot("duel-morale")
	button_in(win.panel,"Агрессивная")
	button_in(win.panel,"Вступить в бой")
	await shot("battle-report")
	if not verify(not win.details and m.encounter.result,"Compact report by default"): return
	button_in(win.panel,"Подробнее")
	await shot("units")
	if not verify(win.details,"Detailed losses on demand"): return
	print("Duel result ",m.encounter.duel.result.text," Field battle ",m.encounter.result.won)
	button_in(win.panel,"Свернуть")
	button_in(win.panel,"К карте")
	await create_timer(.75).timeout
	if trace_out: pointer_log.append({"wait":1000})
	if not verify(not m.encounter and not win.visible and m.season==0,"Battle closed, same spring"): return
	await shot("aftermath")
	if not await step_campaign(1): return
	await create_timer(.4).timeout
	if not verify(not m.encounter and m.ambitions.battles==1,"First summer after field battle"): return
	if not trace_save(): return
	print("First battle through the interface, completed ",m.date())

# Replay the same adjacent clan rows with no frame boundary, then split
# hover/press/release across drawings. This runs after the actual recording.
var council_interruptions:=0

func council_unfocused() -> void:
	council_interruptions+=1

func quick_council() -> void:
	council_interruptions=0
	root.focus_exited.connect(council_unfocused)
	var win: Control=demo.land_window
	var original:=Archives.State.capture(demo.march)
	var count:=0
	for trial in 36:
		key(KEY_F6)
		if not verify(win.visible,"Open the council during repeated clicks"): return
		if trial%3==1: await RenderingServer.frame_post_draw
		for seat: int in [29,28,27,28]:
			var row: Button
			for b in win.panel.get_children():
				if b is Button and b.get_meta("land",-1)==seat: row=b
			if not verify(row!=null,"Council row "+str(seat)): return
			var point:=row.get_global_rect().get_center()
			var exits:=council_interruptions
			var prior: int=win.active
			var move:=InputEventMouseMotion.new()
			move.position=point
			root.push_input(move,true)
			for down in [true,false]:
				if trial%3==2: await RenderingServer.frame_post_draw
				var event:=InputEventMouseButton.new()
				event.button_index=MOUSE_BUTTON_LEFT
				event.position=point
				event.pressed=down
				root.push_input(event,true)
			var chosen: int=win.chosen.get_meta("land",-1) if is_instance_valid(win.chosen) else -1
			if not verify(win.active==seat and chosen==seat,
				"Council attempt %d, prior %d expected %d active %d chosen %d, focused %s exits in click %d"%
				[count,prior,seat,win.active,chosen,root.has_focus(),council_interruptions-exits]): return
			count+=1
		key(KEY_ESCAPE)
		if not verify(not win.visible,"Dismiss after selecting a clan"): return
		await process_frame
	if not verify(original==Archives.State.capture(demo.march),"Opening the council changed the simulation"): return
	root.focus_exited.disconnect(council_unfocused)
	print("Council selection ",count," clicks in 36 sessions, campaign unchanged, focus exits ",council_interruptions)

func ambitions_check(long_run:=false) -> void:
	var m: Archives.March=demo.march
	for seed: int in [1223,0]:
		m.campaign(seed)
		demo.session.restore_scene({})
		demo.select(-1)
		demo.columns.refresh()
		demo.orders.updated()
		demo.sync()
		await RenderingServer.frame_post_draw
		if not trace_start(seed): return
		if seed==1223 and not await court_path(): return
		if seed==0 and not await city_path(): return
		if long_run and not await continue_to_1515(): return
		if not trace_save(): return
		if seed==1223 and not long_run:
			await quick_council()
			if failed: return

func capture() -> void:
	four_k=OS.get_cmdline_user_args().has("--4k")
	expected=Vector2i(3840,2160) if four_k else Vector2i(1920,1080)
	suffix="-4k" if four_k else ""
	if OS.get_cmdline_user_args().has("--720"):
		expected=Vector2i(1280,720)
		suffix="-720"
	if OS.get_cmdline_user_args().has("--wide"):
		expected=Vector2i(2560,1080)
		suffix="-wide"
	demo=load("res://valley/valley.tscn").instantiate()
	var archive:=OS.get_cmdline_user_args().has("--archive") or OS.get_cmdline_user_args().has("--resume")
	if archive:
		var profile:=OS.get_environment("GREAT_STEPPE_QA_PROFILE")
		if profile.is_empty():
			push_error("Separate QA profile required")
			quit(1)
			return
		demo.session.saves=Archives.new(profile)
	root.add_child(demo)
	if archive: current_scene=demo
	await process_frame
	root.mode=Window.MODE_WINDOWED
	root.size=expected
	await process_frame
	if archive:
		await run_archive(OS.get_cmdline_user_args().has("--resume"))
		print("Archive captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--lands"):
		await frontier_check()
		print("Lands captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--unions"):
		await unions_check()
		print("Unions captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--winterlease"):
		await winter_lease_check()
		print("Winter lease captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--grazing"):
		await grazing_check()
		print("Grazing captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--patrol"):
		await patrol_check()
		print("Patrol captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--markets"):
		await markets_check()
		print("Markets captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--provisions"):
		await provisions_check()
		print("Provisions captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--occupation"):
		await occupation_check()
		print("Occupation captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--grievance"):
		await grievance_check()
		print("Grievance captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--stories"):
		await stories_check()
		print("Stories captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--refocus"):
		await refocus_check()
		print("Refocus captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--farmtrial"):
		await farm_trial()
		print("Farms captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--sortie"):
		await battle_path()
		print("Sortie captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--ambitions") or OS.get_cmdline_user_args().has("--reign"):
		await ambitions_check(OS.get_cmdline_user_args().has("--reign"))
		print("Ambitions captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--world"):
		await world_check()
		print("World captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--court"):
		await court_check()
		print("Court captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--rivals"):
		await rival_turns()
		print("Rivals captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--clans"):
		await clan_council()
		print("Clan captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--trade"):
		await silk_road()
		print("Silk Road captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--economy"):
		await first_year()
		print("Economy captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--duels"):
		await duels()
		print("Duels captures complete, failed ",failed)
		await finish()
		return
	if OS.get_cmdline_user_args().has("--leaders"):
		await commanders()
		await finish()
		return
	if OS.get_cmdline_user_args().has("--battles"):
		await create_timer(.8).timeout
		demo.march.treaty(true)
		demo.orders.choose(1)
		demo.orders.join(2)
		await create_timer(1.5).timeout
		if not await battle("defeat"):
			quit(1)
			return
		demo.orders.book()
		await shot("chronicle")
		demo.orders.book()
		demo.orders.confirm("reset")
		demo.orders.accept()
		demo.view.preset(1,true)
		await create_timer(.6).timeout
		await combine()
		demo.march.treaty(true)
		demo.orders.join(2)
		await create_timer(1.5).timeout
		if await battle("battle"): await occupation()
		await finish()
		return
	if OS.get_cmdline_user_args().has("--layouts"):
		for extent in [Vector2i(1280,720),Vector2i(1440,850),Vector2i(2560,1080)]:
			expected=extent
			root.size=extent
			await process_frame
			demo.select(9)
			await shot("guard-"+str(extent.x))
			button_in(demo.detail,"Найм")
			await shot("recruit-"+str(extent.x))
		await finish()
		return
	if OS.get_cmdline_user_args().has("--measure"):
		await measure()
		return
	await shot("start")
	await duels()
	await commanders()
	await create_timer(.5).timeout
	await households()
	if OS.get_cmdline_user_args().has("--camp-only"):
		print("Camp captures complete, failed ",failed)
		await finish()
		return
	if not demo.orders.badges.has_all([1,2]):
		push_error("Missing initial army badges")
		quit(1)
		return
	click(demo.orders.badges[1].get_center())
	await process_frame
	if demo.march.selected!=1:
		push_error("Could not select army")
		quit(1)
		return
	await shot("composition")
	if not demo.orders.last_order.is_empty():
		failed=true
		push_error("Route visible before right press")
	var hold:=InputEventMouseButton.new()
	hold.button_index=MOUSE_BUTTON_RIGHT
	hold.position=demo.map_text.targets[2].get_center()
	hold.pressed=true
	root.push_input(hold,true)
	await shot("march")
	var ford: Vector2=demo.map_text.targets[2].get_center()
	if demo.orders.last_order.get("goal")!=Vector2(4,26):
		failed=true
		push_error("Wrong order preview")
	hold.position=ford
	hold.pressed=false
	root.push_input(hold,true)
	await create_timer(1.3).timeout
	if demo.march.forces[1].p!=Vector2(4,26) or demo.columns.active!=-1:
		failed=true
		push_error("Crossing by nameplate")
	demo.diplomacy.open()
	await shot("diplomacy")
	demo.diplomacy.agree(false)
	demo.diplomacy.close()
	await create_timer(.9).timeout
	click(demo.map_text.targets[6].get_center(),MOUSE_BUTTON_RIGHT)
	await create_timer(1.3).timeout
	if demo.march.forces[1].p!=Vector2(23.6,-2.65):
		failed=true
		push_error("Failed to arrive at gate")
	demo.select(6)
	demo.view.goal=Vector2(20,-10)
	demo.view.yaw_goal=.28
	demo.view.preset(0,true)
	await shot("riders")
	for id: int in demo.orders.badges:
		var flag: Vector2=demo.view.unproject_position(demo.columns.columns[id].position+Vector3.UP*4.3)
		if absf(demo.orders.badges[id].get_center().x-flag.x)>1.:
			failed=true
			push_error("Company label drift")
	demo.orders.book()
	await shot("journal")
	demo.orders.book()
	demo.orders.confirm("reset")
	demo.orders.accept()
	await combine()
	demo.view.goal=Vector2(-101,26)
	demo.view.preset(2,true)
	await RenderingServer.frame_post_draw
	for i in [0,2]:
		var row: Button=demo.orders.list.scroll.get_child(0).get_child(i)
		click(row.get_global_rect().get_center())
		await RenderingServer.frame_post_draw
	if not demo.march.partial() or demo.march.movers().horse!=200:
		push_error("Roster selection")
		failed=true
	hold.position=demo.view.unproject_position(demo.field.point(-142,62))
	hold.pressed=true
	root.push_input(hold,true)
	await shot("long")
	if not demo.orders.last_order.has("future") or demo.orders.last_order.future.is_empty():
		push_error("Missing future route")
		failed=true
	hold.pressed=false
	root.push_input(hold,true)
	await create_timer(1.9).timeout
	if demo.march.forces.size()!=3 or demo.march.forces[demo.march.selected].plan.is_empty():
		push_error("Partial automatic order")
		failed=true
	var paused_at: Vector2=demo.march.forces[demo.march.selected].p
	demo.orders.next_season()
	await shot("planned")
	if demo.march.forces[demo.march.selected].p!=paused_at or demo.columns.active>=0:
		push_error("The army marched before the player had a turn")
		failed=true
	demo.orders.next_season()
	await create_timer(1.9).timeout
	if not demo.march.forces[demo.march.selected].plan.is_empty():
		push_error("Season failed to finish route")
		failed=true
	demo.orders.confirm("reset")
	demo.orders.accept()
	demo.view.preset(1,true)
	await combine()
	demo.diplomacy.open()
	demo.diplomacy.request_war()
	demo.diplomacy.agree(true)
	await shot("war")
	demo.diplomacy.close()
	await create_timer(.92).timeout
	demo.orders.join(2)
	await create_timer(1.35).timeout
	if not await battle("battle"):
		quit(1)
		return
	if demo.march.forces[3].horse!=310:
		push_error("Wrong battle survivors")
		failed=true
	await shot("survivors")
	await occupation()
	demo.orders.confirm("reset")
	demo.orders.accept()
	for id in [6,9,7,8,10,11]:
		demo.home_view()
		demo.view.preset(1,true)
		await create_timer(.36).timeout
		await RenderingServer.frame_post_draw
		if not demo.map_text.targets.has(id):
			failed=true
			push_error("Missing settlement label %d"%id)
			continue
		click(demo.map_text.targets[id].get_center())
		if demo.map_text.selected!=id:
			failed=true
			push_error("Wrong selected settlement %d"%id)
		demo.view.preset(0,true)
		if not four_k or id in [6,9,11]: await shot(demo.field.sites[id-6].id)
	demo.preview()
	demo.places.caravan.advance(2.35)
	await shot("crossing")
	demo.preview()
	demo.select(-1)
	demo.go(3)
	demo.view.preset(3,true)
	await shot("far")
	demo.go(0)
	demo.view.preset(0,true)
	demo.view.zoom(0.64,root.get_visible_rect().get_center())
	await shot("bridge")
	demo.go(2)
	demo.view.preset(2,true)
	await shot("atlas")
	demo.select(1)
	demo.view.preset(0,true)
	await shot("pass")
	demo.select(-1)
	demo.go(2)
	demo.view.preset(2,true)
	demo.cycle_layer()
	for _i in 3: demo.toggle_season()
	demo.route_mode=1
	demo.sync()
	await shot("winter")
	if not four_k:
		demo.toggle_help()
		await shot("help")
	print("Valley captures complete, failed ",failed)
	await finish()
