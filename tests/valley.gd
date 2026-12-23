extends SceneTree
## Exercise the same input path as the interactive scene without writing a save.
var demo: Node
var checks:=0
var failures:=0

func _initialize() -> void:
	call_deferred("test")

func expect(ok: bool, why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

func key(k: Key) -> void:
	for down in [true,false]:
		var press:=InputEventKey.new()
		press.keycode=k
		press.pressed=down
		root.push_input(press,true)

func end_with_keyboard() -> void:
	var turn: int=demo.march.season
	key(KEY_T)
	expect(turn==demo.march.season and demo.orders.end_turn.has_focus(),"T selects the command without advancing")
	key(KEY_ENTER)

func mouse(pt: Vector2, b: MouseButton, down: bool) -> void:
	var e:=InputEventMouseButton.new()
	e.position=pt
	e.button_index=b
	e.pressed=down
	root.push_input(e,true)

func motion(pt: Vector2) -> void:
	var e:=InputEventMouseMotion.new()
	e.position=pt
	root.push_input(e,true)

func click(pt: Vector2) -> void:
	motion(pt)
	mouse(pt,MOUSE_BUTTON_LEFT,true)
	mouse(pt,MOUSE_BUTTON_LEFT,false)

func settle() -> void:
	for frame in 100: demo.view.step(1./60.)
	demo._process(.4)

func settlements() -> void:
	var cam: Camera3D=demo.view
	var group: Node=demo.places
	expect(group.models.size()==5 and group.caravan.animals.size()==5,"Missing settlement or pack animal")
	expect(demo.field.half>=300.,"Far view extent")
	expect(demo.places.art.planks[0].material_override==demo.places.art.fabric and demo.scenery.counts.Pine>1000 and group.art.library.PineNear.get_faces().size()>1024,"Tree detail")
	key(KEY_L)
	await process_frame
	for yaw in [0.,.84]:
		for i in range(6,12):
			demo.select(-1)
			demo.home_view()
			cam.yaw_goal=yaw
			cam.preset(1,true)
			settle()
			var pos:=cam.unproject_position(group.center(i))
			expect(group.pick(cam,pos)==i,"Model ray misses %d, yaw %f"%[i,yaw])
			click(pos)
			settle()
			expect(demo.map_text.selected==i and demo.detail.visible,"Object click without labels %d"%i)
			expect(cam.unproject_position(group.center(i)).distance_to(root.get_visible_rect().get_center())<2.,"Focus drift %d"%i)
	key(KEY_L)
	var caravan: Node=group.caravan
	expect(caravan.start<caravan.market and caravan.market<caravan.finish,"Route order")
	key(KEY_SPACE)
	expect(caravan.playing and demo.follow,"Preview")
	caravan.advance(1.)
	key(KEY_SPACE)
	var pause_at: float=caravan.distance
	caravan.advance(.75)
	expect(not caravan.playing and caravan.distance==pause_at,"Paused caravan kept moving")
	key(KEY_SPACE)
	var bridge:=false
	var market:=false
	var steepest:=0.
	var old: Vector3=caravan.center()
	for i in 600:
		caravan.advance(.06)
		if not caravan.playing: break
		var pt: Vector3=caravan.center()
		if absf(pt.x)<2 and absf(pt.z)<1: bridge=pt.y>2.2
		if caravan.halt>0: market=true
		if pt.z< -18 and old.distance_to(pt)>.05:
			steepest=maxf(steepest,absf(old.y-pt.y)/Vector2(old.x-pt.x,old.z-pt.z).length())
		old=pt
	print("Pass grade max ",steepest)
	expect(bridge and market,"Bridge or market missed")
	expect(steepest<.31,"Steep commercial trail")
	expect(not caravan.playing and caravan.center().z< -46.,"Destination")
	caravan.toggle()
	expect(caravan.playing and caravan.distance==caravan.start,"Replay route")
	caravan.toggle()
	demo.home_view()
	settle()

func keyboard_movement() -> void:
	var cam: Camera3D=demo.view
	var samples: Array[Vector2]=[]
	for hz in [30,144]:
		cam.home()
		cam.preset(1,true)
		for i in hz:
			cam.keyboard(Vector2.RIGHT,false,1./hz)
			cam.step(1./hz)
		samples.append(cam.focus)
	expect(samples[0].distance_to(samples[1])<.01,"Frame dependent WASD")
	expect(cam.velocity.x>620.,"Speed increase missing")
	cam.keyboard(Vector2.ZERO,false,1./60.)
	expect(cam.velocity.x>0 and cam.velocity.x<610.,"No smooth braking")
	for i in 40: cam.keyboard(Vector2.ZERO,false,1./60.)
	expect(cam.velocity==Vector2.ZERO,"Keyboard coast never stops")
	cam.keyboard(Vector2.RIGHT,true,1./60.)
	expect(cam.velocity.x<400.,"Instant acceleration")
	for i in 32: cam.keyboard(Vector2.RIGHT,true,1./60.)
	expect(cam.velocity.x>1350.,"Shift boost missing")
	key(KEY_HOME)
	settle()
	key(KEY_4)
	settle()
	expect(cam.size>211. and demo.atlas==1.0,"Wide overview")
	key(KEY_HOME)
	settle()

const March=preload("res://valley/march.gd")
const Routes=preload("res://valley/routes.gd")

const Battle=March.Battle

func fight(m: March,tactic:=Battle.BALANCED) -> void:
	expect(m.resolve(tactic),"Resolve battle")
	m.close_report()

func muster_for_test(m: March,amount: int) -> void:
	m.choose(-1)
	m.station=9
	for row: Dictionary in m.reserve:
		m.toggle_row(row.id)
		if March.number(m.movers())==amount: break
	m.dispatch()
	m.choose(m.selected)

func movement() -> void:
	var m:=March.new()
	m.start(demo.field.navigation)
	var nav:=m.nav
	expect(m.total()==800 and m.guard==600 and not m.passage and not m.war,"Initial forces")
	expect(Routes.cost(24,12,0,0,1,false)==38 and Routes.cost(24,12,0,0,1,true)==47.5,"GDD cost")
	expect(Routes.cost(0,0,4,6,0,false)==18,"Pass and slope")
	expect(nav.reason(Vector2(26,-8.8))=="Занято поселением","Walls are impassable")
	expect(nav.reason(Vector2(23.6,-2.65)).contains("проход"),"Approach is outside walls")
	m.choose(1)
	var initial: Vector2=m.forces[1].p
	var bridge:=m.preview(Vector2(5,0))
	var ford:=m.preview(Vector2(4,26))
	expect(bridge.crossing=="Мост" and ford.crossing.contains("Брод"),"Find crossings")
	expect(absf(bridge.cost-18.82)<.05 and absf(ford.cost-40.1)<.05,"Real crossing cost")
	for order: Dictionary in [bridge,ford]:
		var total:=0.
		for i in range(1,order.path.size()):
			var a: Vector2=order.path[i-1]
			var b: Vector2=order.path[i]
			if nav.links.get(Routes.cell(a),-1)==Routes.cell(b):
				total+=7.5 if a.y==0. else 24.
			else:
				total+=nav.line_cost(a,b)
		expect(absf(total-order.cost)<.001,"Water or cost shortcut")
	for dest in [Vector2(0,0),Vector2(13,-7),Vector2(-24,6),Vector2(Routes.HALF+1,0)]:
		expect(m.commit(dest).has("error") and m.forces[1].p==initial and March.left(m.forces[1])==100,"Blocked order moved")
	expect(m.commit(Vector2.ZERO,2).has("error") and not m.war,"Neutral contact")
	for p in [Vector2(-11.27,12.16),Vector2(-11.17,12.27)]:
		var preview:=m.preview(p)
		var moved:=m.commit(p)
		expect(m.forces[1].p==p and is_equal_approx(preview.after,March.left(m.forces[1])) and preview.path==moved.path,"Continuous target")
	var rate: float=m.forces[1].share
	m.divide()
	expect(m.forces[1].horse==100 and m.forces[3].horse==100 and m.forces[3].share==rate,"Split cavalry")
	m.commit(Vector2.ZERO,1)
	expect(m.total()==800 and m.forces[3].share==rate,"Join at same point")
	var home:=m.commit(March.RALLY,-1,true)
	expect(m.guard==800 and m.selected==-1 and home.after<100.,"Guard returns")
	muster_for_test(m,100)
	expect(m.guard==700 and is_equal_approx(March.left(m.forces[m.selected]),home.after),"Guard move exploit")
	m.end_season()
	expect(March.left(m.forces[m.selected])==100 and m.guard_share==1.,"Season refill")
	m.reset()
	m.choose(1)
	for i in 3: m.end_season()
	expect(absf(m.preview(Vector2(4,26)).cost-ford.cost*1.25)<.001,"Winter price")
	m.treaty(false)
	expect(m.passage and not m.war and m.preview(Vector2(23.6,-2.65)).enemy==-1,"Peaceful passage up to the gate")
	expect(not m.preview(Vector2(40.64,-47.)).future.is_empty(),"Cannot reach pass in winter")
	m.end_season()
	expect(m.preview(Vector2(40.64,-47.)).crossing=="Мост","Pass route in spring")
	m.reset()
	var foot:=m.spawn(initial,0,200)
	m.forces[1].share=.3
	m.choose(1)
	m.commit(initial,foot)
	expect(March.left(m.forces[1])==18,"Mixed formation move bonus")
	m.divide()
	expect(March.left(m.forces[1])==30 and March.left(m.forces[m.selected])==18,"Split mixed formation")
	m.reset()
	m.treaty(true)
	m.choose(1)
	var loss:=m.commit(Vector2(13,-7),2)
	expect(m.encounter!=null and m.total()==800 and m.forces[2].foot==200,"No losses on contact")
	fight(m)
	expect(loss.enemy==2 and m.forces[1].horse==80 and m.forces[2].foot==110 and m.selected==1,"Defender wins tie")
	expect(loss.path[-1]==loss.goal and is_equal_approx(loss.goal.distance_to(Vector2(13,-7)),3.) and loss.after==0.,"Stop at first contact")
	expect(m.message.contains("Поражение") and m.logbook[-1].contains(m.message),"Battle in journal")
	m.reset()
	muster_for_test(m,200)
	m.commit(initial,1)
	expect(m.forces.has(1) and m.forces[3].horse==200 and not m.arrive(3,March.RALLY),"Early merge")
	expect(m.arrive(3,initial),"Meet at banner")
	m.treaty(true)
	var target:=Vector2(13,-7)
	var result:=m.commit(target,2)
	fight(m)
	expect(result.enemy==2 and m.forces[3].horse==310 and m.forces[2].foot==80 and March.left(m.forces[3])==0,"Win and end move")
	expect(not m.commit(initial).future.is_empty() and m.forces[3].p==result.goal,"Queue without moving after battle")
	expect(Battle.defence(true,true)==135 and Battle.defence(false,true)==125,"Nonstacking defence")
	m.reset()
	m.treaty(true)
	m.choose(1)
	m.spawn(Vector2(-14,13),0,100,true)
	m.spawn(Vector2(-14,13),0,100,true)
	var early:=m.commit(Vector2(-20,20))
	expect(early.enemy==3 and early.goal.distance_to(initial)<2.,"First hostile on intermediate segment and tie priority")
	m.reset()
	m.treaty(false)
	m.choose(1)
	m.commit(target)
	m.treaty(true)
	var same:=m.commit(target,2)
	expect(not m.encounter.can_leave and m.withdraw().is_empty() and m.encounter!=null,"No escape from same point")
	fight(m)
	expect(same.enemy==2 and not m.forces.has(1),"Hostile stack cannot merge")

func press_action(host: Control,title: String) -> void:
	for child in host.get_children():
		if not child.is_queued_for_deletion() and child is Button and child.text==title:
			click(child.get_global_rect().get_center())
			return
	expect(false,"Missing action "+title)

func army_input() -> void:
	var m: March=demo.march
	var ui: Control=demo.orders
	var cam: Camera3D=demo.view
	var pos:=cam.unproject_position(demo.columns.columns[1].position)
	click(pos)
	expect(m.selected==1 and demo.detail.visible,"Select horse by model")
	var river:=cam.unproject_position(demo.map_text.world(0))
	motion(river)
	expect(ui.last_order.is_empty(),"Hover revealed an order")
	mouse(river,MOUSE_BUTTON_RIGHT,true)
	expect(ui.aiming and m.forces[1].p==Vector2(-11,10),"Moved before release")
	var preview: Dictionary=ui.last_order
	expect(preview.has("path") and preview.crossing=="Мост","Preview by clicking bridge")
	mouse(river,MOUSE_BUTTON_RIGHT,false)
	expect(m.forces[1].p==Vector2(5,0) and is_equal_approx(March.left(m.forces[1]),preview.after),"Immediate order to bridge")
	expect(demo.columns.active==1,"Movement animation")
	demo.columns.tick(.25)
	expect(demo.columns.columns[1].position.x<5.,"Interpolated riders")
	demo.columns.tick(2.)
	expect(demo.columns.active<0 and is_equal_approx(demo.columns.columns[1].position.x,5.),"Arrival")
	for item in demo.detail.get_children():
		if item is Button: expect(not item.text in ["К ставке","Право прохода","Объявить войну"],"Army card clutter")
	var camp_at:=cam.unproject_position(demo.places.center(9))
	for down in [true,false]: mouse(camp_at,MOUSE_BUTTON_RIGHT,down)
	expect(m.guard==800 and m.selected==-1,"Return from bridge via UI")
	demo.columns.finish()
	click(cam.unproject_position(demo.places.center(9)))
	expect(demo.map_text.selected==9,"Visit horde")
	expect(ui.list.scroll.get_child(0).get_child_count()==8,"Eight attached companies")
	for b in demo.detail.get_children():
		if b is Button and not b.is_queued_for_deletion(): expect(not b.text in ["Всех","100","200"],"Legacy detachment button")
	for row: Dictionary in m.reserve: m.toggle_row(row.id)
	var command:={"p":Vector2(-11,10),"join":-1,"back":false}
	ui.execute(command)
	expect(m.guard==800 and ui.warning=="last","Confirm guard removal")
	key(KEY_ESCAPE)
	m.toggle_row(-1)
	m.toggle_row(m.reserve[0].id)
	m.toggle_row(m.reserve[1].id)
	ui.execute(command)
	demo.columns.finish()
	cam.home()
	cam.preset(1,true)
	settle()
	expect(m.guard==600 and m.own() and m.total()==800,"Detach guard")
	press_action(demo.detail,"Разделить армию")
	expect(m.forces.size()==3 and m.total()==800,"Split via UI")
	press_action(demo.detail,"Соединить с отрядом · 100")
	expect(m.forces.size()==2 and m.total()==800,"Join via UI")
	var dip: Control=demo.diplomacy
	var saved_focus: Vector2=cam.focus
	var saved_selection:=m.selected
	click(ui.diplomacy_button.get_global_rect().get_center())
	settle()
	dip.place_chips()
	expect(dip.visible and cam.size>210 and demo.atlas>.9 and not demo.hud.visible,"Diplomatic overview")
	key(KEY_T)
	expect(m.season==0,"No orders on diplomatic map")
	click(dip.chips[2].get_global_rect().get_center())
	expect(dip.selection==2 and not m.passage,"Inspect independent tribe")
	click(dip.chips[1].get_global_rect().get_center())
	press_action(dip.panel,"Право прохода")
	key(KEY_ESCAPE)
	settle()
	expect(not dip.visible and cam.focus.distance_to(saved_focus)<.1 and m.selected==saved_selection,"Restore selection and view")
	expect(m.passage and not m.war,"Open route")
	for i in [6,7,8,10]:
		var place: Vector3=demo.places.center(i)
		cam.goal=Vector2(place.x,place.z)
		cam.preset(1,true)
		var spot: Vector2=cam.unproject_position(place)
		mouse(spot,MOUSE_BUTTON_RIGHT,true)
		expect(ui.last_order.has("path"),"Clear route to settlement "+str(i))
		if i==6: expect(ui.last_order.goal==Vector2(23.6,-2.65) and ui.last_order.action=="К воротам","Stop outside city on approach")
		key(KEY_ESCAPE)
		mouse(spot,MOUSE_BUTTON_RIGHT,false)
		expect(not ui.aiming and ui.last_order.is_empty() and m.own(),"Cancel aim")
	cam.home()
	cam.preset(1,true)
	click(cam.unproject_position(demo.columns.columns[2].position))
	expect(m.selected==2 and not m.war,"Neutral patrol inspect")
	key(KEY_Q)
	key(KEY_F2)
	press_action(dip.panel,"Объявить войну")
	expect(not m.war and dip.confirming,"Explicit declaration")
	key(KEY_ESCAPE)
	expect(not m.war and dip.visible and not dip.confirming,"Cancel war")
	press_action(dip.panel,"Объявить войну")
	press_action(dip.panel,"Подтвердить")
	key(KEY_F2)
	settle()
	expect(m.war and not m.passage,"Confirm declaration")
	for down in [true,false]: mouse(cam.unproject_position(demo.columns.columns[2].position),MOUSE_BUTTON_RIGHT,down)
	var window: Control=demo.battle_window
	expect(window.visible and not window.panel and m.total()==800,"Block input during approach")
	key(KEY_T)
	key(KEY_F2)
	key(KEY_H)
	demo.columns.tick(2.)
	window._process(.1)
	expect(window.panel!=null and not dip.visible and m.season==0 and not demo.hidden_ui,"Modal after approach")
	check_labels(window.panel)
	press_action(window.panel,"Агрессивная")
	expect(window.tactic==Battle.AGGRESSIVE and m.total()==800,"Aggressive forecast only")
	press_action(window.panel,"Защитная")
	expect(window.tactic==Battle.DEFENSIVE and m.total()==800,"Defensive forecast only")
	press_action(window.panel,"Сбалансированная")
	key(KEY_ESCAPE)
	press_action(window.panel,"Вступить в бой")
	check_labels(window.panel)
	key(KEY_T)
	key(KEY_B)
	expect(not ui.open_book and m.season==0,"Modal report")
	expect(panel_matches([145,3000,6000,680,55]),"Battle loss in counter")
	expect(m.total()==680 and m.message.contains("Поражение"),"Defeat by click")
	press_action(window.panel,"К карте")
	expect(not window.visible and m.encounter==null,"Back to map from report")
	key(KEY_B)
	expect(ui.open_book,"Journal")
	key(KEY_T)
	expect(m.season==0,"Cannot end season under journal")
	press_action(ui.journal,"Заново")
	press_action(demo.question,"Подтвердить")
	expect(not m.war and m.total()==800 and m.guard==600 and not ui.open_book,"Reset exercise")
	key(KEY_Q)
	expect(m.selected==1,"Hotkey selection")
	mouse(pos,MOUSE_BUTTON_RIGHT,true)
	mouse(pos,MOUSE_BUTTON_RIGHT,false)
	expect(m.selected==1 and demo.detail.visible,"Right click cleared selection")
	key(KEY_ESCAPE)
	expect(m.selected==-1 and not demo.detail.visible,"Esc cancels")
	demo.home_view()
	settle()

func continuing_orders() -> void:
	var m:=March.new()
	m.start(demo.field.navigation)
	var start: Vector2=m.forces[1].p
	var pass_goal:=Vector2(40.64,-47)
	m.season=3
	m.treaty(false) # Winter order needs passage through the following spring.
	m.choose(1)
	var full:=m.preview(pass_goal)
	var order:=m.commit(pass_goal)
	expect(not order.future.is_empty() and full.full_cost>100. and order.cost<=100.,"Winter split")
	expect(order.path[-1]==order.future[0] and order.goal==m.forces[1].p and order.future[-1]==pass_goal,"No gap in preview")
	expect(not m.forces[1].plan.is_empty() and m.forces[1].p!=start,"Keep destination")
	var waiting:=m.end_season()
	expect(waiting.is_empty() and m.forces[1].p==order.goal and March.left(m.forces[1])==100,"Full season to change route")
	var line: PackedVector2Array=m.forces[1].plan.line
	expect(line.size()>1 and line[0]==order.goal and line[-1]==pass_goal,"Show selected remaining route")
	m.choose(-1)
	var resumed:=m.end_season()
	expect(resumed.size()==1 and m.forces[1].p==pass_goal and m.forces[1].plan.is_empty(),"Resume unselected in spring")
	expect(m.selected==-1 and March.left(m.forces[1])>90 and m.end_season().is_empty(),"Fresh budget and no repeated orders")
	m.reset()
	m.forces[1].share=.14
	m.choose(1)
	var crossing:=m.commit(Vector2(5,0))
	expect(crossing.goal==Vector2(-5,0) and crossing.after>0 and not crossing.future.is_empty(),"No stop halfway across bridge")
	m.end_season()
	m.cancel_plan()
	m.end_season()
	expect(m.forces[1].p==Vector2(-5,0),"Cancelled route resumed")
	m.forces[1].share=0.
	m.choose(1)
	m.commit(Vector2(5,0))
	var old: Dictionary=m.forces[1].plan
	expect(m.commit(Vector2.ZERO).has("error") and not old.is_empty() and m.forces[1].plan==old,"Invalid order overwrote destination")
	m.end_season()
	m.commit(start)
	m.end_season()
	expect(m.forces[1].p==start,"Replacement order")
	m.reset()
	m.treaty(true)
	m.forces[1].share=0.
	m.choose(1)
	var later:=m.commit(Vector2.ZERO,2)
	expect(later.enemy<0 and later.cost==0 and m.forces.has(1),"Combat at impossible distance")
	m.end_season()
	expect(m.forces.has(1) and not m.forces[1].plan.is_empty(),"Can redirect before contact")
	m.end_season()
	expect(m.encounter!=null and m.ending and m.season==1,"Automatic contact on next turn")
	fight(m)
	expect(m.forces[1].horse==80 and m.forces[2].foot==110 and m.season==2,"Season continued after defeat")
	m.reset()
	muster_for_test(m,200)
	m.forces[3].share=0.
	m.choose(3)
	m.commit(start,1)
	expect(m.forces.size()==3,"Deferred merge before arrival")
	m.end_season()
	expect(m.meetings.is_empty() and m.forces.size()==3,"Wait a season before approach")
	m.end_season()
	expect(m.forces.size()==3 and m.arrive(3,start),"Deferred join waits for animation")
	expect(m.forces.size()==2 and m.forces[3].rows.size()==4 and m.total()==800,"Deferred merge on arrival")
	m.toggle_row(1)
	m.toggle_row(4)
	expect(m.movers().horse==200 and m.partial(),"Multiple company selection")
	var bad:=m.commit(Vector2(26,-8.8))
	expect(bad.has("error") and m.forces.size()==2 and m.marked.size()==2,"Failed order split")
	var points_before:=March.left(m.forces[3])
	var split:=m.commit(Vector2(-18,16))
	expect(split.actor==4 and m.selected==4 and m.forces[3].p==start and m.total()==800,"Split selected only")
	expect(is_equal_approx(March.left(m.forces[3]),points_before) and March.left(m.forces[4])<points_before,"Idle companies spent points")
	var ids: Array=[]
	for row: Dictionary in m.forces[4].rows: ids.append(row.id)
	expect(ids.size()==2 and ids.has(1) and ids.has(4),"Split wrong companies")
	m.commit(start,3)
	m.arrive(4,start)
	m.treaty(true)
	m.commit(Vector2.ZERO,2)
	fight(m)
	var veteran: Dictionary=m.forces[4].rows[0].duplicate()
	expect(veteran.size_now<100 and m.forces[4].horse==310 and m.forces[4].rows.size()==4,"Losses not in roster")
	m.toggle_row(veteran.id)
	m.commit(March.RALLY,-1,true)
	m.end_season()
	expect(m.guard==400 and m.total()==710,"Wounded detachment should wait until season end")
	m.end_season()
	expect(m.guard==400+veteran.size_now and m.total()==710,"Injuries healed on transfer")
	muster_for_test(m,m.guard)
	expect(m.forces[m.selected].rows[-1]==veteran and m.total()==710,"Guard lost identity")
	m.reset()
	m.forces[1].share=.01
	m.choose(1)
	m.commit(Vector2(-142,125))
	expect(not m.forces[1].plan.is_empty(),"Distant terrain unreachable")
	for turn in 5:
		if m.forces[1].plan.is_empty(): break
		m.end_season()
	expect(m.forces[1].p==Vector2(-142,125),"Several seasons of travel")
	m.reset()
	m.choose(1)
	m.commit(Vector2(-142,125))
	m.end_season()
	# A clear route back can now fit into 100 points. Use a partly spent
	# army so the replacement order necessarily spans the next season.
	m.forces[1].share=.5
	m.measure()
	var redirected:=m.commit(start)
	expect(not redirected.future.is_empty(),"Replacement has its own deadline")
	expect(m.end_season().is_empty() and m.forces[1].p==redirected.goal,"Old command ran after changing the route")
	m.end_season()
	expect(m.forces[1].p==start and m.forces[1].plan.is_empty(),"New route did not resume")
	m.reset()
	muster_for_test(m,100)
	var fourth:=m.spawn(Vector2(-22,16),100,0,false,0.)
	m.forces[1].share=0.
	m.choose(1)
	m.commit(March.RALLY,3)
	m.choose(fourth)
	m.commit(start,1)
	m.end_season()
	var pair:=m.end_season()
	expect(pair.size()==2 and m.meetings.size()==2,"Queued meeting chain")
	for travel: Dictionary in pair:
		expect(m.arrive(travel.actor,travel.goal),"Stale destination in chain")
	expect(m.meetings.is_empty() and m.forces.size()==2 and m.forces[fourth].horse==400,"Meeting chain did not finish")

func mouse_commands() -> void:
	var m: March=demo.march
	var ui: Control=demo.orders
	var cam: Camera3D=demo.view
	demo.home_view()
	cam.preset(1,true)
	var origin: Vector2=m.forces[1].p
	click(cam.unproject_position(demo.columns.columns[1].position))
	var point:=cam.unproject_position(demo.field.point(-21,18))
	click(point)
	expect(not m.own() and m.forces[1].p==origin,"Left click issued movement")
	ui.choose(1)
	await process_frame
	await process_frame
	var cell: Button=ui.list.scroll.get_child(0).get_child(0)
	click(cell.get_global_rect().get_center())
	expect(m.marked==[1] and m.forces.size()==2,"Roster click did not select")
	mouse(point,MOUSE_BUTTON_RIGHT,true)
	motion(Vector2(55,181))
	mouse(Vector2(55,181),MOUSE_BUTTON_RIGHT,false)
	expect(m.marked==[1] and m.forces.size()==2 and not ui.aiming,"Release over HUD")
	mouse(point,MOUSE_BUTTON_RIGHT,true)
	demo._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	mouse(point,MOUSE_BUTTON_RIGHT,false)
	expect(not ui.aiming and m.forces.size()==2,"App lost focus")
	mouse(point,MOUSE_BUTTON_RIGHT,true)
	var end:=cam.unproject_position(demo.field.point(-17,15))
	motion(end)
	var dest: Vector2=ui.last_order.goal
	mouse(end,MOUSE_BUTTON_RIGHT,false)
	expect(m.selected==3 and m.forces[3].p==dest and m.forces[1].p==origin and m.forces[3].horse==100,"Held right click split")
	demo.columns.finish()
	click(cam.unproject_position(demo.columns.columns[1].position))
	expect(m.selected==1 and m.forces.size()==3,"Left click merged armies")
	var friendly:=cam.unproject_position(demo.columns.columns[3].position)
	for down in [true,false]: mouse(friendly,MOUSE_BUTTON_RIGHT,down)
	expect(m.forces.size()==3 and m.meetings.has(1) and demo.columns.columns.has(3),"Both banners remain after right click")
	demo.columns.tick(.18)
	expect(m.forces.size()==3 and m.forces[1].horse==100 and m.forces[3].horse==100,"No troops transferred during travel")
	demo.columns.finish()
	expect(m.forces.size()==3 and demo.columns.active==1,"Cannot skip physical meeting")
	demo.columns.tick(2.)
	expect(m.forces.size()==2 and m.forces[1].horse==200 and not demo.columns.columns.has(3),"Right click failed to merge")
	demo.columns.finish()
	ui.confirm("reset")
	ui.accept()
	settle()
	var center:=root.get_visible_rect().get_center()
	var initial: Vector2=cam.focus
	mouse(center,MOUSE_BUTTON_MIDDLE,true)
	Input.action_press("valley_east")
	motion(center+Vector2(62,-22))
	for i in 12: demo._process(.016)
	Input.action_release("valley_east")
	expect(cam.drag==MOUSE_BUTTON_MIDDLE and cam.focus.distance_to(initial)>2. and cam.bearing<-.15,"Move while orbiting")
	mouse(center,MOUSE_BUTTON_MIDDLE,false)
	demo.home_view()
	settle()

func two_ways() -> void:
	var m:=March.new()
	m.start(demo.field.navigation)
	var r:=m.realm
	const Homes=March.Homes
	var summer:=Vector2(-34,-20)
	var winter:=Vector2(53,-20)
	var line: Vector2=m.forces[1].p
	expect(m.stationed(9).size()==6 and m.stationed(6).size()==1 and m.stationed(10).size()==3,"Three garrisons")
	expect(not m.purchase(6,0) and not m.purchase(10,1) and r.gold==145,"Foreign recruitment")
	expect(m.purchase(9,0) and r.population[9]==2900 and r.gold==127 and m.guard==700,"Raise cavalry in camp")
	expect(m.purchase(9,1) and r.population[9]==2700 and r.gold==103 and m.guard==900,"Raise infantry in camp")
	expect(not m.purchase(9,1) and m.guard==900 and r.gold==103,"Seasonal infantry quota")
	expect(r.total(r.population)==2700 and r.total(r.livestock)==6000,"Do not include neighbours")
	var foot: int=m.reserve[-1].id
	m.station=9
	m.toggle_row(foot)
	expect(not m.dispatching() and not m.pack(),"Immediate use of recruits")
	m.end_season()
	m.station=9
	m.toggle_row(foot)
	expect(m.dispatching() and March.speed(m.movers())==60.,"Infantry not available")
	var army:=m.commit(Vector2(-14,12))
	expect(not army.has("error") and m.forces[3].foot==200 and m.guard==700,"Garrison sortie")
	expect(m.purchase(9,2) and m.purchase(9,3) and r.gold==44,"Portable improvements")
	expect(not m.purchase(9,3) and not m.pack() and r.gold==44,"Duplicate pen or move after building")
	m.end_season()
	var ids:=m.reserve.duplicate(true)
	expect(m.pack() and m.selected==0 and m.total()==1100 and March.left(m.movers())==40.,"Pack with one guard")
	expect(not m.purchase(9,0) and r.gold==39,"Hiring en route")
	expect(r.total(r.population)==2750 and r.total(r.livestock)==6293 and r.construction_cost==54 and r.recruitment_cost==42,"Carried household and expenses")
	expect(m.nav.reason(Homes.START).is_empty(),"Ghost footprint")
	expect(r.pitch_error(Vector2(-25,-5),20,m.nav,m.forces).contains("дорогу"),"No pitching on road")
	expect(r.pitch_error(summer,9.9,m.nav,m.forces).contains("10"),"Pitch at less than 10")
	expect(r.pitch_error(winter,20,m.nav,m.forces).contains("права"),"Winter pasture trespass")
	var journey:=m.preview(summer)
	expect(journey.pitch=="" and journey.after>=10. and journey.cost>25.,"Summer camp preview")
	expect(m.commit(summer).goal==summer and m.forces[1].p==line,"Independent separate troops")
	expect(m.pitch() and not r.packed and not m.forces.has(0) and not m.pack(),"Make camp only once")
	expect(m.guard_share==0. and m.nav.reason(summer).contains("поселением"),"Footprint and guard limit")
	expect(r.population[9]==2750 and r.livestock[9]==6293 and r.buildings.size()==2 and m.reserve==ids,"Household duplicated or lost")
	expect(m.purchase(9,1) and r.infantry_season==m.season,"Reset quota after a season and move")
	m.end_season()
	m.station=9
	m.toggle_row(m.reserve[0].id)
	expect(m.movers().p==summer+Vector2(7,0),"Rally did not relocate")
	m.reset()
	m.realm.population[9]=199
	expect(not m.purchase(9,0) and m.realm.gold==145,"Must leave 100 residents")
	m.realm.population[9]=200
	expect(m.purchase(9,0) and m.realm.population[9]==100,"Recruitment boundary")
	m.reset()
	m.realm.gold=17
	expect(not m.purchase(9,0) and m.guard==600 and m.realm.gold==17,"No overdraft")
	m.reset()
	m.treaty(false)
	m.choose(1)
	m.commit(Homes.GATE,-1,false,6)
	expect(not m.realm.occupied and m.realm.garrison.size()==1,"Passage caused siege")
	m.treaty(true)
	m.commit(Homes.GATE,-1,false,6)
	fight(m)
	expect(m.realm.authority==55,"Failed assault costs five authority")
	expect(not m.realm.occupied and March.Squads.amount(m.realm.garrison)==128 and m.forces[1].horse==80,"Wall defence")
	for cede in [false,true]:
		m.reset()
		r=m.realm
		m.station=9
		m.toggle_row(3)
		m.toggle_row(4)
		var join:=m.commit(line,1)
		expect(m.arrive(join.actor,line) and m.guard==400,"Join guard to army")
		m.treaty(true)
		m.commit(Vector2.ZERO,2)
		fight(m)
		expect(m.forces[2].foot==80 and not r.occupied and not m.peace(true),"Field victory ceded province")
		m.end_season()
		var siege:=m.commit(Homes.GATE,-1,false,6)
		fight(m)
		expect(siege.assault and r.occupied and not r.owned and m.forces[3].horse==197,"Occupation after storm")
		expect(r.authority==68 and r.total(r.population)==3027 and r.total(r.livestock)==6286,"Two victories, no civilians during occupation")
		expect(not m.purchase(6,0) and not m.purchase(6,1) and not m.purchase(6,4) and r.gold==155 and r.loot==12,"Occupation did not block town")
		expect(m.peace(cede) and not m.war and not r.occupied and r.owned==cede,"Treaty")
		expect(r.controls(6)==cede and r.controls(9),"Both centres after peace")
		expect(r.total(r.population)==(5027 if cede else 3027) and r.total(r.livestock)==(8286 if cede else 6286),"Resources follow treaty")
		if not cede: continue
		expect(not m.purchase(6,0) and not m.purchase(6,2) and not m.purchase(9,4) and r.gold==155,"Recruitment and building specialities")
		expect(m.purchase(6,4) and r.level==5 and r.gold==97,"Town improvement")
		expect(m.purchase(6,1) and r.population[6]==1800 and r.gold==73 and m.total()==797,"City guard")
		m.end_season()
		m.choose(-1)
		m.station=6
		m.toggle_row(r.garrison[0].id)
		var sortie:=m.commit(Vector2(34,5))
		expect(m.forces[sortie.actor].source==6 and r.garrison.is_empty(),"Sortie source")
		m.commit(Homes.GATE,-1,false,6)
		expect(r.garrison.size()==1 and m.total()==797,"Return to city")
		expect(r.pitch_error(winter,30,m.nav,m.forces).is_empty(),"Owned wintering ground")
		m.end_season()
		m.choose(-1)
		m.station=6
		m.toggle_row(r.garrison[0].id)
		var transfer:=m.commit(Homes.GATE,3,false,-1,6)
		expect(not transfer.has("error") and m.forces[m.selected].source==6 and m.forces[m.selected].horse==197 and m.forces[m.selected].foot==200,"Mixed troops and supply choice")
		expect(m.total()==797 and March.speed(m.forces[m.selected])==60.,"Mixed army speed and population")
		muster_for_test(m,m.guard)
		expect(m.pack() and m.guard==0,"No empty horde after integration")
		m.spawn(Vector2(-22,6),0,200,true)
		m.war=true
		m.commit(Vector2(-19,6))
		fight(m)
		expect(r.captive and not r.defeated and r.owned,"City survives horde loss")
		expect(r.total(r.population)==1834 and r.total(r.livestock)==2081 and r.authority==63,"Captive household and battle authority")
	m.reset()
	muster_for_test(m,600)
	m.treaty(true)
	expect(m.pack() and m.guard==0,"Escort removed")
	var lost:=m.commit(Vector2(13,-7))
	if not m.encounter:
		m.end_season()
		m.end_season()
	fight(m)
	expect(not lost.has("error") and m.realm.defeated and m.realm.captive,"Last camp lost")
	expect(not m.peace(false),"Defeat must end diplomacy")
	var final_season:=m.season
	m.end_season()
	expect(m.season==final_season and m.end_season().is_empty(),"Season advanced after defeat")

func purchase_buttons() -> Array:
	var result: Array=[]
	for btn in demo.detail.get_children():
		if not btn.is_queued_for_deletion() and btn.has_meta("purchase") and not btn.disabled:
			result.append(btn.get_meta("purchase"))
	return result

func panel_matches(amounts: Array) -> bool:
	for i in amounts.size():
		if demo.resources.values[i].text!=demo.num(amounts[i]): return false
	return true

func check_labels(parent: Control) -> void:
	for element in parent.get_children():
		if not element is Control or element.is_queued_for_deletion() or not element.visible: continue
		if element is Label and element.clip_text and element.text:
			var font: Font=element.get_theme_font("font")
			var size: int=element.get_theme_font_size("font_size")
			var width:=font.get_string_size(element.text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
			expect(width<=element.size.x+1,"Truncated label "+element.text)
		if element is Button and element.text and element.clip_text:
			var clip: bool=element.clip_text
			element.clip_text=false
			var required: float=element.get_minimum_size().x
			element.clip_text=clip
			expect(required<=element.size.x+1,"Truncated button "+element.text)
		check_labels(element)

func check_panel_layout() -> void:
	var area:=root.get_visible_rect()
	for box: Control in [demo.detail,demo.resources,demo.orders.top]:
		expect(area.encloses(box.get_global_rect()),"Panel outside viewport")
		check_labels(box)
	expect(not demo.orders.top.get_rect().intersects(demo.resources.get_rect()),"Overlapping resources and diplomacy")
	expect(demo.detail.get_rect().end.y<=area.size.y-75,"Panel covers navigation")

func economy_ui() -> bool:
	var m: March=demo.march
	var budget: Control=demo.budget_window
	demo.select(9)
	var camp: int=demo.map_text.selected
	click(demo.resources.cells[0].get_global_rect().get_center())
	await process_frame
	expect(budget.visible and not budget.previous and budget.report.gold==143,"Treasury opens live report")
	expect(root.get_visible_rect().encloses(budget.panel.get_global_rect()),"Ledger fits the viewport")
	check_labels(budget.panel)
	expect(root.gui_get_focus_owner()!=null and budget.is_ancestor_of(root.gui_get_focus_owner()),"Ledger controls take focus")
	key(KEY_T)
	key(KEY_Q)
	key(KEY_F2)
	mouse(root.get_visible_rect().get_center(),MOUSE_BUTTON_RIGHT,true)
	expect(not demo.orders.aiming and m.season==0 and m.selected==-1 and not demo.diplomacy.visible,"Ledger blocks campaign input")
	mouse(root.get_visible_rect().get_center(),MOUSE_BUTTON_RIGHT,false)
	press_action(budget.panel,"Итоги сезона")
	expect(not budget.previous,"No previous season at start")
	key(KEY_ESCAPE)
	expect(not budget.visible and demo.map_text.selected==camp,"Closing ledger preserves view")
	end_with_keyboard()
	key(KEY_F3)
	press_action(budget.panel,"Итоги сезона")
	expect(budget.previous and budget.report==m.previous_budget and budget.report.herd==6276,"Historical totals from first spring")
	key(KEY_F3)
	expect(not budget.visible,"Keyboard closes ledger")
	demo.select(5)
	check_panel_layout()
	press_action(demo.detail,"Право выпаса   ·   F2")
	var dip: Control=demo.diplomacy
	expect(dip.visible and dip.selection==1,"Negotiate at winter pasture")
	press_action(dip.panel,"Право прохода")
	check_labels(dip.panel)
	press_action(dip.panel,"Зимовка   ·   8 золота")
	expect(m.realm.gold==135 and m.realm.grazing_until==3,"Rent via diplomacy")
	key(KEY_ESCAPE)
	expect(demo.map_text.selected==5 and m.forecast().pastures[2].allowed,"Selection and access survive closing diplomacy")
	m.realm.livestock[9]=1
	m.realm.gold=0
	demo.orders.updated()
	expect(demo.orders.alert.visible and demo.resources.changes[0].text.contains("!"),"Both shortages flagged")
	click(demo.orders.alert.get_global_rect().get_center())
	expect(budget.visible and budget.report.crisis and budget.report.troops_delta==-160,"Crisis warning opens affected formations")
	check_labels(budget.panel)
	key(KEY_ESCAPE)
	demo.orders.confirm("reset")
	demo.orders.accept()
	expect(m.previous_budget.is_empty() and not demo.orders.alert.visible,"Reset clears risks and history")
	m.realm.livestock[9]=0
	demo.orders.updated()
	key(KEY_F3)
	press_action(budget.panel,"Ярмарка")
	expect(budget.fair and budget.report.crisis and m.realm.gold==145,"Offer is read-only")
	check_labels(budget.panel)
	var quote:=March.Economy.forecast(m,9,true)
	var offer: Button
	for child in budget.panel.get_children():
		if child is Panel:
			for option in child.get_children():
				if option is Button and option.text.begins_with("Купить"): offer=option
	expect(is_instance_valid(offer) and not offer.disabled,"Buy offer in the initial camp")
	if offer: click(offer.get_global_rect().get_center())
	expect(not budget.report.crisis and m.realm.gold==133 and m.realm.livestock[9]==500,"Fair payment unblocks food crisis")
	expect(quote.herd==budget.report.herd and quote.gold==budget.report.gold and not demo.orders.alert.visible,"Fair prediction and live report")
	press_action(budget.panel,"Прогноз")
	expect(not budget.fair and budget.report.herd==336,"Reprice after fair")
	key(KEY_ESCAPE)
	demo.orders.confirm("reset")
	demo.orders.accept()
	settle()
	return true

func trade_ui() -> bool:
	var m: March=demo.march
	var dip: Control=demo.diplomacy
	var ledger: Control=demo.budget_window
	var orders: Control=demo.orders
	key(KEY_F2)
	press_action(dip.panel,"Торговля  +3")
	expect(m.accords.trade and m.forecast().gold==146,"Trade without passage")
	check_labels(dip.panel)
	press_action(dip.panel,"Посольство")
	check_labels(dip.panel)
	press_action(dip.panel,"Договоры")
	press_action(dip.panel,"Разрыв торговли")
	check_labels(dip.panel)
	key(KEY_ESCAPE)
	expect(m.accords.trade and dip.visible,"Cancel treaty termination")
	key(KEY_ESCAPE)
	orders.choose(1)
	check_panel_layout()
	press_action(demo.detail,"Сопроводить караван Шу   ·   +5")
	expect(m.freight.guard==1 and m.forces[1].share==0. and m.forecast().gold==151,"Book from roster")
	check_panel_layout()
	press_action(demo.detail,"Отменить сопровождение")
	expect(m.freight.guard==-1 and m.forces[1].share>0.9 and m.forces[1].share<1.,"Cancel from roster")
	press_action(demo.detail,"Сопроводить караван Шу   ·   +5")
	key(KEY_F3)
	press_action(ledger.panel,"Путь")
	check_labels(ledger.panel)
	expect(ledger.road and not ledger.previous and ledger.report.freight.fee==5,"Shipment forecast")
	key(KEY_ESCAPE)
	end_with_keyboard()
	expect(orders.delivering and m.realm.gold==151 and m.realm.city_treasury==102,"Paid only on completing the season")
	var nearest:=INF
	for i in 250:
		orders._process(1./60.)
		if demo.columns.active==1:
			var banner: Node3D=demo.columns.columns[1]
			for k in 3:
				var rider: Vector3=banner.get_child(k).global_position
				var camel: Vector3=demo.places.caravan.animals[0].global_position
				nearest=minf(nearest,rider.distance_to(camel))
	expect(is_finite(nearest) and nearest>2.1,"Escort intersects the lead camel · %.2f"%nearest)
	expect(not orders.delivering and demo.detail.visible and m.exit_only(1),"Restore escort selection after arrival")
	check_panel_layout()
	key(KEY_F3)
	press_action(ledger.panel,"Итоги сезона")
	press_action(ledger.panel,"Путь")
	expect(ledger.previous and ledger.road and ledger.report.freight.city==7,"Immutable record of the delivery")
	check_labels(ledger.panel)
	key(KEY_ESCAPE)
	press_action(demo.detail,"Выйти из округа")
	expect(m.forces[1].p==m.SilkRoad.MUSTER and not m.exit_only(1),"Return button")
	demo.columns.finish()
	demo.select(11)
	check_panel_layout()
	press_action(demo.detail,"Сводка по рейсу   ·   F3")
	expect(ledger.road and not ledger.previous and ledger.report.freight.fee==0,"Next caravan has no inherited guard")
	key(KEY_ESCAPE)
	orders.confirm("reset")
	orders.accept()
	m.treaty(true)
	m.realm.occupied=true
	m.realm.garrison.clear()
	key(KEY_F2)
	check_labels(dip.panel)
	for title in ["Дань   ·   до 5 за сезон","Присоединить","Белый мир","Вассалитет   ·   до 3 и ополчение"]:
		press_action(dip.panel,title)
		check_labels(dip.panel)
		if dip.peace_choice!=March.Treaties.VASSAL: key(KEY_ESCAPE)
	press_action(dip.panel,"Подписать мир")
	expect(m.accords.status==March.Treaties.VASSAL and not m.war,"Sign vassal agreement")
	press_action(dip.panel,"Посольство")
	press_action(dip.panel,"Ополчение   ·   200 пеших")
	expect(m.total()==1000 and m.realm.population[6]==1800,"Call city levy from F2")
	check_labels(dip.panel)
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	orders.confirm("reset")
	orders.accept()
	settle()
	return true

func management_ui() -> bool:
	var m: March=demo.march
	var r:=m.realm
	expect(panel_matches([145,3000,6000,800,60]),"Initial resources")
	expect(not demo.orders.over_map(demo.resources.get_global_rect().get_center()),"No movement through HUD")
	expect(not demo.resources.cells[3].visible,"Army information lives on its own layer")
	key(KEY_Q)
	expect(m.selected==1,"Army command cycles own troops")
	for site in [6,10]:
		demo.select(site)
		expect(purchase_buttons().is_empty() and panel_matches([145,3000,6000,800,60]),"View another polity")
	demo.select(9)
	m.toggle_row(3)
	press_action(demo.detail,"Найм")
	expect(m.marked.is_empty() and purchase_buttons()==[0,1],"Recruit tab and stale guard selection")
	check_panel_layout()
	expect(root.gui_get_focus_owner()!=null and root.gui_get_focus_owner().text=="Найм","Focus active tab")
	press_action(demo.detail,"18")
	expect(panel_matches([127,2900,6000,900,60]) and m.reserve[-1].ready==1,"First cavalry purchase")
	m.toggle_row(m.reserve[-1].id)
	expect(not m.dispatching(),"Cavalry still training")
	press_action(demo.detail,"24")
	expect(panel_matches([103,2700,6000,1100,60]) and purchase_buttons()==[0],"Recruitment updates totals and quota")
	press_action(demo.detail,"Постройки")
	check_panel_layout()
	expect(purchase_buttons()==[2,3],"No troops in build tab")
	press_action(demo.detail,"30")
	expect(panel_matches([73,2700,6000,1100,60]) and purchase_buttons()==[3],"Tent bought once")
	expect(demo.resources.cells[0].tooltip_text.contains("−30") and demo.resources.cells[0].tooltip_text.contains("−42"),"Separate construction costs")
	press_action(demo.hud,"Завершить сезон")
	expect(m.season==1 and demo.month_button.text=="Лето 1465","Date on the panel")
	press_action(demo.detail,"Войска")
	m.toggle_row(m.reserve[-2].id)
	expect(m.dispatching() and m.movers().horse==100,"Cavalry ready in summer")
	press_action(demo.detail,"Найм")
	expect(purchase_buttons()==[0,1],"New season opens infantry slot")
	press_action(demo.detail,"Свернуть ставку")
	press_action(demo.detail,"Найм")
	expect(purchase_buttons().is_empty() and panel_matches([68,2725,6262,1100,60]),"Guard counts once in transit")
	press_action(demo.detail,"Постройки")
	expect(purchase_buttons().is_empty() and demo.resources.cells[2].tooltip_text.contains("Обоз"),"No building en route")
	demo.orders.confirm("reset")
	demo.orders.accept()
	r=m.realm
	r.owned=true
	r.garrison.clear()
	demo.select(6)
	expect(panel_matches([145,5000,8000,800,60]) and demo.resources.cells[1].tooltip_text.contains("Аккала"),"Merged economy on selection")
	press_action(demo.detail,"Найм")
	expect(purchase_buttons()==[1],"City recruits infantry only")
	press_action(demo.detail,"24")
	press_action(demo.detail,"24")
	expect(panel_matches([97,4600,8000,1200,60]) and r.population[9]==3000 and r.population[6]==1600,"Second urban recruitment without using camp population")
	press_action(demo.detail,"Постройки")
	check_panel_layout()
	expect(purchase_buttons()==[4],"Town upgrades only")
	press_action(demo.detail,"58")
	expect(panel_matches([39,4600,8000,1200,60]) and r.level==5 and purchase_buttons().is_empty(),"City improvements respect treasury")
	r.level=10
	r.gold=145
	demo.orders.updated()
	expect(purchase_buttons().is_empty() and not m.purchase(6,4),"Level cap")
	r.authority=99
	expect(r.battle_authority(true)==1 and r.authority==100,"Upper authority bound")
	r.authority=1
	expect(r.battle_authority(false)==-1 and r.authority==0,"Lower authority bound")
	demo.orders.confirm("reset")
	demo.orders.accept()
	settle()
	return true

func household_ui() -> void:
	var m: March=demo.march
	var ui: Control=demo.orders
	var cam: Camera3D=demo.view
	demo.select(9)
	settle()
	await process_frame
	await process_frame
	var company: Button=ui.list.scroll.get_child(0).get_child(0)
	click(company.get_global_rect().get_center())
	settle()
	expect(m.marked==[3] and m.guard==600,"Selecting guard consumed it")
	var dest:=cam.unproject_position(demo.field.point(-13,14))
	for down in [true,false]: mouse(dest,MOUSE_BUTTON_RIGHT,down)
	expect(m.guard==500 and m.selected==3 and m.forces[3].horse==100,"UI guard dispatch")
	demo.columns.finish()
	demo.select(9)
	press_action(demo.detail,"Свернуть ставку")
	settle()
	expect(m.realm.packed and not demo.places.models[3].visible and demo.columns.columns.has(0),"Convoy replaces camp")
	cam.goal=Vector2(-27,-13)
	cam.preset(1,true)
	var to:=cam.unproject_position(demo.map_text.world(4))
	expect(ui.over_map(to),"Test must point to open ground")
	for down in [true,false]: mouse(to,MOUSE_BUTTON_RIGHT,down)
	demo.columns.tick(2.)
	press_action(demo.detail,"Разбить лагерь   ·   10 ОД")
	expect(not m.realm.packed and demo.places.models[3].visible and m.realm.camp.distance_to(Vector2(-34,-20))<.1,"New pitch model")
	ui.confirm("reset")
	ui.accept()
	settle()
	expect(m.realm.camp==March.Homes.START and m.realm.gold==145 and demo.places.models[3].visible,"Clean household reset")
	m.realm.owned=true
	m.realm.garrison=[]
	m.forces[1].p=March.Homes.GATE
	m.nav.access(true)
	demo.columns.refresh()
	demo.select(6)
	press_action(demo.detail,"Найм")
	press_action(demo.detail,"24")
	press_action(demo.detail,"Войска")
	expect(m.realm.garrison.size()==1 and m.realm.gold==121,"Recruit via city tab")
	ui.next_season()
	settle()
	await process_frame
	await process_frame
	var infantry: Button=ui.list.scroll.get_child(0).get_child(0)
	click(infantry.get_global_rect().get_center())
	expect(m.dispatching() and m.station==6 and m.movers().foot==200,"City list dispatch")
	ui.join(1)
	expect(ui.warning=="source","Mixed supply confirmation")
	press_action(demo.question,"Аккала")
	expect(m.forces[m.selected].source==6 and demo.columns.columns[m.selected].get_child_count()==6,"Combined contingent model")
	ui.confirm("reset")
	ui.accept()
	settle()

func verify_side(report: Dictionary) -> void:
	var totals:={"count":0,"dead":0,"captured":0,"retreated":0,"held":0}
	var remaining: Dictionary={}
	for row: Dictionary in report.survivors:
		remaining[row.id]=row.size_now
	for row: Dictionary in report.rows:
		expect(row.count==row.dead+row.captured+row.retreated+row.held,"Company conservation")
		expect(remaining.get(row.id,0)==row.held+row.retreated,"Persistent company after battle")
		for k: String in totals:
			totals[k]+=row[k]
	for k: String in totals: expect(totals[k]==report[k],"Army total "+k)

func encounters() -> void:
	var m:=March.new()
	m.start(demo.field.navigation)
	var target: Vector2=m.forces[2].p
	var start: Vector2=m.forces[1].p
	m.treaty(true)
	m.choose(1)
	var entry:=m.commit(target,2)
	var f:=m.encounter
	expect(f!=null and not f.siege and f.can_leave and f.ours.count==200,"Meeting before battle")
	var stable:=m.forces.duplicate(true)
	var balanced:=f.forecast(Battle.BALANCED)
	var attack:=f.forecast(Battle.AGGRESSIVE)
	var shield:=f.forecast(Battle.DEFENSIVE)
	expect(not balanced.won and attack.won and not shield.won,"Aggression breaks tie")
	expect(attack.ours.dead==113 and shield.ours.dead<balanced.ours.dead,"Tactic risk")
	expect(m.forces==stable and m.realm.authority==60 and m.realm.gold==145,"Forecast is read only")
	expect(m.end_season().is_empty() and not m.peace(false) and not m.purchase(9,0) and not m.pack(),"Orders locked")
	expect(m.commit(start).has("error") and not m.resolve(-1) and not m.resolve(3),"Invalid orders and tactics")
	var retreat:=m.withdraw()
	expect(retreat.size()==1 and retreat[0].path[0]==entry.goal,"Retreat begins at contact")
	expect(m.forces[1].p.distance_to(target)>March.CONTACT and not m.nav.reason(m.forces[1].p),"Safe retreat")
	expect(m.total()==800 and m.realm.authority==60 and m.forces[1].share==0. and m.forces[1].plan.is_empty(),"Cost of withdrawal")
	m.end_season()
	m.commit(target,2)
	expect(m.resolve(Battle.AGGRESSIVE) and not m.resolve(Battle.DEFENSIVE),"Apply only once")
	var result:=m.encounter.result
	verify_side(result.ours)
	verify_side(result.theirs)
	expect(result.ours.held==87 and m.forces[1].horse==87 and m.forces[2].foot==80,"Both field armies survived")
	expect(m.realm.gold==149 and m.realm.prisoners==40 and m.realm.missing==0 and m.realm.total(m.realm.population)==3027,"Captives outside population")
	expect(m.logbook[-1].contains("Авторитет +4") and m.logbook[-1].contains("Трофеи +6") and m.logbook[-1].contains("в плену 40"),"Battle ledger")
	expect(not m.peace(false) and m.withdraw().is_empty() and m.encounter!=null,"Cannot undo a result")
	m.close_report()
	# The same-sized patrol and garrison must give different forecasts.
	m.reset()
	m.treaty(true)
	m.forces.erase(2)
	m.choose(1)
	m.commit(March.Homes.GATE,-1,false,6)
	expect(m.encounter.siege and not m.encounter.forecast(Battle.AGGRESSIVE).won,"Walls hold against 200")
	m.withdraw()
	expect(m.realm.authority==60 and not m.realm.occupied and m.realm.garrison[0].size_now==200,"Decline assault before capture")
	# Multiple due orders, including a second battle, resume exactly once.
	m.reset()
	m.treaty(true)
	var last:=m.spawn(Vector2(-10,15),100,0)
	for id in [1,last]:
		m.forces[id].share=0.
		m.choose(id)
		m.commit(target,2)
	m.end_season()
	var motions:=m.end_season()
	expect(motions.size()==1 and m.ending and m.season==1 and m.encounter.actor==1,"First halt in queue")
	expect(m.resolve(Battle.BALANCED) and m.realm.missing==40 and m.forces[last].plan.size()>0 and m.season==1,"Wait for report")
	motions=m.close_report()
	expect(motions.size()==1 and m.ending and m.season==1 and m.encounter.actor==last,"Second halt in queue")
	m.withdraw()
	expect(not m.ending and m.season==2 and m.forces[last].plan.is_empty() and m.forces[last].share==1.,"One refill after queue")
	# Contact on a bridge must not strand an army in the water.
	m.reset()
	m.treaty(true)
	m.forces[1].p=Routes.BRIDGE[0]
	m.forces[2].p=Routes.BRIDGE[1]
	m.choose(1)
	var bridge:=m.commit(Routes.BRIDGE[1],2)
	expect(bridge.goal==Routes.BRIDGE[0] and is_finite(bridge.cost) and m.encounter.can_leave,"Contested crossing")
	m.withdraw()
	expect(m.forces[1].p==Routes.BRIDGE[0] and m.total()==800,"Hold near bank")
	# Deferred storm and convoy.
	m.reset()
	m.forces.erase(2)
	m.treaty(true)
	m.forces[1].share=0.
	m.choose(1)
	m.commit(March.Homes.GATE,-1,false,6)
	m.end_season()
	m.end_season()
	expect(m.encounter.siege and m.season==1 and not m.realm.occupied,"Planned assault pauses")
	m.withdraw()
	expect(m.season==2 and not m.realm.occupied and m.realm.authority==60,"Cancelled planned assault")
	m.reset()
	m.treaty(true)
	m.pack()
	m.commit(target)
	if not m.encounter:
		m.end_season()
		m.end_season()
	expect(m.encounter.actor==0 and m.encounter.can_leave,"Wagon may retreat")
	m.withdraw()
	expect(m.forces[0].p==m.realm.camp and m.guard==600 and m.total()==800,"Convoy and guards retreated together")
	# Check rounding for mixed depleted armies, unreachable exits and no guards.
	for count in [0,1,2,3,11,99,210,487]:
		var unit: Dictionary={"id":1,"rows":m.rolls.muster(mini(count,100),maxi(0,count-100))}
		var duel:=Battle.new(unit,2,m.rolls.muster(37,172),false)
		for tactic in 3:
			var prediction:=duel.forecast(tactic)
			verify_side(prediction.ours)
			verify_side(prediction.theirs)
			expect(prediction.ours.retreated==0 and prediction.theirs.retreated==0,"No exit without route")

func battle_input() -> void:
	var m: March=demo.march
	var ui: Control=demo.orders
	var window: Control=demo.battle_window
	m.treaty(true)
	ui.choose(1)
	ui.join(2)
	demo.columns.tick(2.)
	window._process(.1)
	press_action(window.panel,"Отступить")
	demo.columns.tick(2.)
	expect(not window.visible and m.encounter==null and m.forces[1].share==0. and m.total()==800,"Retreat from UI")
	ui.join(2)
	end_with_keyboard()
	end_with_keyboard()
	demo.columns.tick(3.)
	window._process(.1)
	expect(window.visible and m.ending and m.season==1,"End turn opens decision")
	press_action(window.panel,"Агрессивная")
	press_action(window.panel,"Вступить в бой")
	expect(m.season==1 and m.encounter.result.won and panel_matches([149,3027,6276,687,64]),"Resolve while season paused")
	expect(demo.resources.cells[0].tooltip_text.contains("Трофеи") and demo.resources.cells[3].tooltip_text.contains("40"),"Updated tooltips")
	press_action(window.panel,"Продолжить")
	expect(not window.visible and not m.ending and m.season==2,"Close results and finish turn")
	ui.execute({"target":6,"p":March.Homes.GATE,"join":-1,"back":false})
	demo.columns.tick(2.)
	window._process(.1)
	press_action(window.panel,"Отказаться от штурма")
	expect(not window.visible and not m.realm.occupied and m.realm.authority==64,"Decline siege button")
	ui.confirm("reset")
	ui.accept()
	settle()

func commanders() -> void:
	var m:=March.new()
	m.start(demo.field.navigation)
	var army: Dictionary=m.forces[1]
	expect(army.captain.name!="" and m.forces[2].captain.name!="" and not m.appoint(0),"Named officers by default")
	m.choose(2)
	expect(not m.appoint(0),"No enemy appointments")
	m.choose(1)
	expect(not m.appoint(-2) and not m.appoint(3) and m.appoint(0),"Legal field appointment")
	expect(m.total()==800 and army.share==1. and m.realm.gold==145,"No assignment cost")
	m.divide()
	var child:=m.selected
	expect(child!=1 and army.leader==0 and m.forces[child].leader==-1,"Officer remains with original formation")
	expect(not m.appoint(0) and m.appoint(2),"One character per army")
	m.commit(army.p,1)
	expect(m.forces[child].leader==2 and m.leaders.assigned_to(m.forces,0)==-1,"Moving commander has priority")
	expect(m.appoint(-1) and m.leaders.assigned_to(m.forces,2)==-1,"Return to reserve")
	m.appoint(1)
	muster_for_test(m,200)
	var joined:=m.commit(army.p,child)
	expect(not m.appoint(2) and m.arrive(joined.actor,army.p),"No changes during merge")
	expect(m.forces[joined.actor].leader==1,"Keep sole commander at rendezvous")
	m.commit(March.RALLY,-1,true)
	expect(m.guard==800 and m.leaders.assigned_to(m.forces,1)==-1,"Return to guard releases officer")
	m.pack()
	expect(not m.appoint(0) and m.leaders.leading(m.forces[0]).name=="Олжас","Convoy keeps its own guard")
	m.reset()
	m.treaty(true)
	m.choose(1)
	m.appoint(0)
	m.commit(Vector2.ZERO,2)
	var hero: Dictionary=m.leaders.people[0]
	expect(not m.appoint(2) and m.encounter.ours.commander.name==hero.name,"Fixed command at contact")
	expect(m.encounter.forecast(0).attack==22800 and hero.xp==0,"Cavalry bonus in preview")
	m.withdraw()
	expect(hero.xp==0 and hero.battles==0 and m.forces[1].leader==0,"No experience for withdrawal")
	m.end_season()
	m.commit(Vector2.ZERO,2)
	expect(m.resolve(0) and not m.resolve(1),"Exactly one battle result")
	expect(hero.xp==60 and hero.wins==1 and hero.fame==67 and m.encounter.ours.commander.xp==0,"Experience and immutable snapshot")
	expect(m.logbook[-1].contains("Айбар") and m.logbook[-1].contains("+60 опыта"),"Hero in chronicle")
	m.close_report()
	expect(m.appoint(-1) and not m.appoint(0),"No reuse after battle in same season")
	m.end_season()
	expect(m.appoint(0) and m.leaders.leading(m.forces[1]).xp==60,"Experience follows character")
	m.commit(Vector2.ZERO,2)
	expect(m.resolve(0) and m.encounter.result.gain.promoted and hero.xp==120 and hero.art==3,"Promotion after second victory")
	expect(m.encounter.ours.commander.level==0 and March.Commanders.saved(hero)==5,"Veteran applies only to later battles")
	m.close_report()
	m.leaders.record(0,true,3)
	m.leaders.record(0,true,4)
	expect(hero.level==2 and hero.xp==200 and hero.art==4 and March.Commanders.saved(hero)==10,"Experienced officer cap")
	var mixed: Dictionary={"id":7,"rows":m.rolls.muster(100,200)}
	var guards:=m.rolls.muster(0,200)
	var skirmish:=Battle.new(mixed,2,guards,false,hero)
	expect(skirmish.forecast(0).attack==33400,"Only horsemen receive cavalry strength")
	var syrym: Dictionary=m.leaders.people[1]
	expect(Battle.new(mixed,2,guards,false,syrym).forecast(0).attack==31800,"No wall trait outside walls")
	expect(Battle.new(mixed,-1,guards,false,syrym).forecast(0).attack==36300,"Siege trait at city")
	expect(Battle.new(mixed,2,guards,false,m.leaders.people[2]).forecast(0).ours.dead==77,"Loss reduction before rounding")
	m.reset()
	expect(m.leaders.people[0].xp==0 and m.leaders.people[0].art==2,"Reset recreates characters")
	m.treaty(true)
	m.choose(1)
	m.appoint(2)
	m.divide()
	m.choose(1)
	m.commit(Vector2.ZERO,2)
	fight(m)
	expect(m.forces[1].leader==2 and m.leaders.people[2].xp==30 and m.leaders.people[2].fame==53,"Defeated commander keeps retreating troops")
	m.reset()
	m.treaty(true)
	m.forces[1].p=m.forces[2].p
	m.choose(1)
	m.appoint(1)
	m.commit(Vector2.ZERO,2)
	fight(m,Battle.DEFENSIVE)
	expect(not m.forces.has(1) and m.leaders.assigned_to(m.forces,1)==-1 and m.leaders.people[1].xp==30,"Disbanded formation releases commander")

func command_input() -> void:
	var m: March=demo.march
	var ui: Control=demo.orders
	var window: Control=demo.command_window
	var combat: Control=demo.battle_window
	ui.choose(1)
	check_panel_layout()
	press_action(demo.detail,"Полководцы")
	expect(window.visible and window.candidate==0,"Open commander roster")
	key(KEY_T)
	key(KEY_F2)
	key(KEY_Q)
	expect(m.selected==1 and m.season==0 and not demo.diplomacy.visible,"No hidden map orders")
	for id in [1,2,0]:
		click(window.panel.get_node("Leader%d"%id).get_global_rect().get_center())
		expect(window.candidate==id and m.forces[1].leader==-1,"Inspect profile without hiring")
		check_labels(window.panel)
	key(KEY_ESCAPE)
	expect(not window.visible and m.forces[1].leader==-1,"Cancel assignment")
	press_action(demo.detail,"Полководцы")
	press_action(window.panel,"Назначить")
	expect(not window.visible and m.forces[1].leader==0,"Appoint via roster")
	check_panel_layout()
	m.treaty(true)
	ui.join(2)
	demo.columns.tick(2.)
	combat._process(.1)
	check_labels(combat.panel)
	press_action(combat.panel,"Вступить в бой")
	var gain: Dictionary=m.leaders.people[0]
	var logs:=m.logbook.size()
	for i in 2:
		expect(not combat.details and combat.panel.size.y<440,"Compact results by default")
		press_action(combat.panel,"Подробнее")
		expect(combat.details and combat.panel.size.y>600,"Expand per-company stats")
		check_labels(combat.panel)
		press_action(combat.panel,"Свернуть")
	expect(gain.xp==60 and gain.battles==1 and m.logbook.size()==logs and m.realm.gold==151,"No repeated payout")
	key(KEY_ESCAPE)
	expect(not combat.visible and not m.encounter,"Esc closes compact report")
	press_action(demo.detail,"Полководцы")
	check_labels(window.panel)
	press_action(window.panel,"В резерв")
	expect(m.forces[1].leader==-1 and gain.xp==60,"Unassign via UI")
	ui.confirm("reset")
	ui.accept()
	settle()

const Duel=March.Commanders.Duel

# Find a deterministic stream for each branch using the real game RNG.
func stream_for(won: bool,odds: int,injury: int) -> int:
	var random:=RandomNumberGenerator.new()
	for i in range(1,3000):
		random.seed=i
		if (random.randi_range(1,100)<=odds)!=won: continue
		var roll:=random.randi_range(1,100)
		var outcome:=2 if roll<=Duel.DEATH else (1 if roll<=Duel.DEATH+Duel.WOUND else 0)
		if outcome==injury: return i
	expect(false,"No deterministic duel stream")
	return 0

func duel_contact(m: March,hero:=0) -> Duel:
	m.reset()
	m.treaty(true)
	m.choose(1)
	if hero>=0: m.appoint(hero)
	m.commit(Vector2.ZERO,2)
	return m.encounter.duel

func duels() -> void:
	var m:=March.new()
	m.start(demo.field.navigation)
	var d:=duel_contact(m)
	expect(d.candidates.size()==3 and d.chance(0)==58 and d.chance(1)==50 and d.chance(2)==42,"Duel skill")
	var seed_before:=m.duel_rng.state
	expect(not m.challenge(-1) and not m.challenge(3) and not d.result,"Invalid candidate")
	m.encounter.forecast(2)
	expect(seed_before==m.duel_rng.state and m.total()==800,"Preview consumes no roll")
	for victory: bool in [true,false]:
		for severity in 3:
			d=duel_contact(m)
			m.duel_rng.seed=stream_for(victory,d.chance(0),severity)
			expect(m.challenge(0) and d.result.won==victory,"Chosen duel branch")
			var state:=m.duel_rng.state
			var forecast:=m.encounter.forecast(0)
			var power: int=22800 if victory or severity==0 else 20000
			expect(forecast.attack==roundi(power*(1.+d.morale*.01)) and forecast.defence==(17000 if victory else 23000),"Both morale modifiers")
			expect(m.total()==800 and m.realm.authority==60 and m.realm.gold==145,"No automatic army battle")
			expect(not m.challenge(1) and m.encounter.forecast(0)==forecast and m.duel_rng.state==state,"Duel cannot reroll")
			var leader: Dictionary=m.leaders.people[0]
			var down:=not victory and severity>0
			expect(m.forces[1].leader==(-1 if down else 0),"Duty officer succeeds unavailable leader")
			expect(m.encounter.ours.commander.name==("Асан" if down else "Айбар"),"New pre-battle commander")
			expect((m.forces[2].captain.name!="Мансур")==(victory and severity>0),"Enemy replacement")
			expect(m.logbook[-1].contains("Жекпе-жек") and m.logbook[-1].contains("Мансур"),"Duel ledger")
			expect(m.resolve(0) and m.encounter.result.ours==forecast.ours and not m.challenge(0),"Battle uses modified forecast")
			expect(leader.battles==(0 if down else 1),"Inactive hero gains no army XP")
			m.close_report()
			m.end_season()
			if down: expect(not m.appoint(0),"Cannot appoint a casualty")
			m.end_season()
			if down: expect(m.appoint(0)==(severity==1),"Wounded recovers, dead remains lost")
			if victory: expect((m.forces[2].captain.name=="Мансур")== (severity!=2),"Enemy returns after recovery")
	d=duel_contact(m)
	m.duel_rng.seed=stream_for(false,d.chance(1),1)
	expect(m.challenge(1) and m.forces[1].leader==0 and m.encounter.ours.commander.id==0,"Delegate and protect commander")
	m.withdraw()
	expect(m.leaders.champions[0].ready==2 and not m.encounter and m.total()==800,"Withdrawal cannot undo injury")
	m.end_season()
	m.commit(Vector2.ZERO,2)
	d=m.encounter.duel
	expect(d.incoming and d.rival.name=="Рустам" and not m.challenge(1),"Rival offer, champion unavailable")
	m.decline_duel()
	expect(not m.challenge(0) and d.morale==0 and m.encounter.forecast(0).attack==22800,"Reject offer without penalty")
	d=duel_contact(m,-1)
	m.duel_rng.seed=stream_for(true,50,0)
	expect(d.candidates.size()==2 and m.challenge(0) and d.morale==15,"Duel without a general")
	expect(m.encounter.forecast(0).won and m.leaders.champions[0].duel_wins==1,"Turn a tie into victory")
	m.withdraw()
	m.end_season()
	m.commit(Vector2.ZERO,2)
	d=m.encounter.duel
	expect(d.chance(0)==53 and not d.result and d.morale==0,"Experience stays, morale clears")
	m.reset()
	muster_for_test(m,600)
	var army_id:=m.selected
	m.commit(m.forces[1].p,1)
	m.arrive(army_id,m.forces[1].p)
	m.treaty(true)
	m.commit(Vector2.ZERO,2)
	d=m.encounter.duel
	seed_before=m.duel_rng.state
	expect(m.challenge(0) and d.morale==0 and d.result and not m.challenge(1) and seed_before==m.duel_rng.state,"AI refusal uses up offer only")
	m.reset()
	m.treaty(true)
	m.forces.erase(2)
	m.choose(1)
	m.commit(March.Homes.GATE,-1,false,6)
	expect(not m.encounter.duel and not m.challenge(0),"No challenge during storm")
	m.reset()
	m.treaty(true)
	m.pack()
	m.commit(Vector2(13,-7))
	if not m.encounter:
		m.end_season()
		m.end_season()
	expect(not m.encounter.duel and not m.challenge(0),"Convoy not eligible")

func duel_input() -> void:
	var m: March=demo.march
	var ui: Control=demo.orders
	var win: Control=demo.battle_window
	var view: RefCounted=win.duels
	ui.choose(1)
	m.appoint(0)
	m.treaty(true)
	ui.join(2)
	demo.columns.tick(3.)
	win._process(.01)
	press_action(win.panel,"Защитная")
	press_action(win.panel,"Жекпе-жек")
	check_labels(win.panel)
	click(win.panel.get_node("Fighter1").get_global_rect().get_center())
	expect(view.chosen==1 and not view.duel.result,"Choose champion safely")
	key(KEY_ESCAPE)
	expect(view.mode==view.CLOSED and win.tactic==2,"Cancel duel preparation")
	press_action(win.panel,"Жекпе-жек")
	m.duel_rng.seed=stream_for(false,58,1)
	press_action(win.panel,"Бросить вызов")
	expect(view.mode==view.RIDING and view.stage.riders.size()==2,"Mounted encounter stage")
	var first_x: float=view.stage.riders[0].position.x
	var state:=m.duel_rng.state
	key(KEY_T)
	win._process(1.51)
	expect(view.stage.riders[0].position.x>first_x and m.season==0 and m.total()==800,"Charge without advancing campaign")
	win.draw_window()
	expect(view.mode==view.RIDING and view.elapsed>1.5,"Rebuild during playback")
	key(KEY_SPACE)
	check_labels(win.panel)
	expect(view.mode==view.CLOSED and win.tactic==2 and state==m.duel_rng.state,"Skip preserves roll and tactic")
	expect(m.forces[1].leader==-1 and m.encounter.ours.commander.name=="Асан","Wounded general relieved")
	press_action(win.panel,"Вступить в бой")
	check_labels(win.panel)
	press_action(win.panel,"Подробнее")
	check_labels(win.panel)
	key(KEY_ESCAPE)
	press_action(demo.detail,"Полководцы")
	check_labels(demo.command_window.panel)
	key(KEY_ESCAPE)
	ui.confirm("reset")
	ui.accept()
	m.treaty(true)
	ui.choose(1)
	m.forces[1].share=0.
	m.choose(1)
	ui.join(2)
	ui.next_season()
	ui.next_season()
	demo.columns.tick(3.)
	win._process(.01)
	press_action(win.panel,"Ответить на вызов")
	check_labels(win.panel)
	press_action(win.panel,"Принять вызов")
	win._process(2.7)
	expect(view.mode==view.RIDING and m.ending and m.season==1,"Season paused during incoming duel")
	win._process(2.)
	expect(view.mode==view.CLOSED and view.duel.result.has("won") and not m.encounter.result,"Auto-return to tactics")
	press_action(win.panel,"Вступить в бой")
	press_action(win.panel,"Продолжить")
	expect(not m.encounter and not m.ending and m.season==2,"Resume once after report")
	ui.confirm("reset")
	ui.accept()
	m.season=1
	m.forces[1].p=Vector2(-122.,-14.)
	m.forces[2].source=12
	m.forces[2].p=Vector2(-123.,-15.)
	m.defend(1,m.forces[2])
	demo.columns.refresh()
	win.begin()
	press_action(win.panel,"Ответить на вызов")
	var role:=false
	for line: Label in win.panel.find_children("*","Label",true,false):
		if line.text==m.patrol_title(m.forces[2]): role=true
	expect(role,"Challenge shows the patrol of Taraz")
	press_action(win.panel,"Принять вызов")
	expect(view.subtitle.text.ends_with("Талас"),"Duel uses the true region")
	var once:=m.duel_rng.state
	key(KEY_ESCAPE)
	expect(once==m.duel_rng.state and view.mode==view.CLOSED,"Regional challenge can be skipped")
	press_action(win.panel,"Вступить в бой")
	press_action(win.panel,"К карте")
	expect(not m.encounter and not win.visible,"Regional encounter returns to the map")
	ui.confirm("reset")
	ui.accept()
	settle()

func test() -> void:
	demo=load("res://valley/valley.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	await process_frame
	var cam: Camera3D=demo.view
	var rect:=root.get_visible_rect()
	var center:=rect.get_center()
	expect(cam.current,"No 3D camera")
	expect(demo.field.height.size()==3073*3073,"Terrain size")
	expect(demo.field.altitude(0,0)<-.5,"Bridge is not over the river")
	expect(absf(demo.field.altitude(-3.7,26))<.2,"Ford is not shallow")
	expect(demo.field.routes[demo.field.index(40.64,-47.)*4+2]<90,"Pass marker off road")
	expect(demo.field.routes[demo.field.index(31.,0.)*4+3]>128 and demo.field.routes[demo.field.index(-31.,0.)*4+3]<128,"Province boundary")
	await settlements()
	keyboard_movement()
	movement()
	army_input()
	continuing_orders()
	await mouse_commands()
	two_ways()
	encounters()
	battle_input()
	commanders()
	command_input()
	duels()
	duel_input()
	await household_ui()
	expect(await economy_ui(),"Economy controls and warnings ran to completion")
	expect(trade_ui(),"Shipment UI completed")
	expect(management_ui(),"Management checks ran to completion")
	# A camera transition must not reconstruct the treasury buttons or
	# request a new projection during the middle of an animation.
	var purse: Button=demo.resources.cells[0]
	var tooltip:=purse.tooltip_text
	purse.tooltip_text="zoom probe"
	for i in 4:
		click(demo.map_tools.toggle_button.get_global_rect().get_center())
		click(demo.buttons[i].get_global_rect().get_center())
		key(KEY_ESCAPE)
		settle()
		expect(absf(cam.size-cam.HEIGHTS[i])<.03,"Toolbar does not set height %d"%i)
		expect(demo.atlas==(1.0 if i>=2 else 0.0),"Automatic atlas")
		expect(purse.tooltip_text=="zoom probe","Camera preset triggered a budget calculation")
		expect(demo.options[0].get_meta("lit")==demo.borders_visible(),"Border switch reflects atlas transition")
		expect(demo.options[1].get_meta("lit")==demo.route_visible(),"Road switch reflects atlas transition")
	purse.tooltip_text=tooltip
	key(KEY_HOME)
	settle()
	# At a rotated bearing, the point under the mouse stays stationary while zooming.
	mouse(center,MOUSE_BUTTON_MIDDLE,true)
	motion(center+Vector2(74,-24))
	mouse(center+Vector2(74,-24),MOUSE_BUTTON_MIDDLE,false)
	settle()
	expect(cam.bearing<-.4 and cam.tilt<44,"Orbit input")
	var cursor:=center+Vector2(160,90)
	var spot: Vector3=cam.at(cursor)
	purse.tooltip_text="wheel probe"
	mouse(cursor,MOUSE_BUTTON_WHEEL_UP,true)
	mouse(cursor,MOUSE_BUTTON_WHEEL_UP,false)
	settle()
	expect(purse.tooltip_text=="wheel probe","A wheel event must leave the current projection alone")
	demo.sync()
	expect(purse.tooltip_text==tooltip,"Explicit refresh restores the original projection")
	expect(cam.size<70 and cam.unproject_position(spot).distance_to(cursor)<1.,"Zoom lost target")
	var initial: Vector2=cam.focus
	mouse(center,MOUSE_BUTTON_LEFT,true)
	motion(center+Vector2(116,81))
	mouse(center+Vector2(116,81),MOUSE_BUTTON_LEFT,false)
	expect(cam.focus.distance_to(initial)>3 and demo.map_text.selected<0,"Drag interpreted as click")
	key(KEY_HOME)
	settle()
	expect(absf(cam.bearing)<.001 and cam.focus.distance_to(Vector2(0,-15))<.01,"Home reset")
	var bridge: Vector2=cam.unproject_position(demo.map_text.world(0))
	click(bridge)
	settle()
	expect(demo.map_text.selected==0 and demo.detail.visible,"Bridge selection")
	key(KEY_3)
	settle()
	expect(demo.map_text.selected==0 and demo.atlas==1.,"Selection survives zoom")
	key(KEY_ESCAPE)
	expect(demo.map_text.selected==-1 and not demo.help.visible,"Escape clears focus")
	key(KEY_G)
	expect(not demo.borders_visible(),"Disable borders")
	key(KEY_G)
	expect(demo.borders_visible(),"Enable borders")
	expect(demo.route_visible(),"Atlas route")
	key(KEY_P)
	expect(not demo.route_visible(),"Hide route on atlas")
	for i in 3: end_with_keyboard()
	key(KEY_P)
	key(KEY_L)
	key(KEY_M)
	settle()
	expect(demo.winter and demo.route_visible() and demo.frost>.5 and not demo.map_text.show_names and demo.atlas==0,"Map controls")
	key(KEY_F1)
	expect(demo.help.visible,"Help")
	key(KEY_ESCAPE)
	key(KEY_H)
	expect(not demo.get_node("HUD").visible,"Hide interface")
	key(KEY_H)
	for level in 4:
		for pitch in [34.,78.]:
			for j in 8:
				cam.preset(level,true)
				cam.bearing=j*TAU/8
				cam.tilt=pitch
				cam.focus=Vector2(1000 if j%2==0 else -1000,1000 if j<4 else -1000)
				cam.aim()
				for corner in [Vector2.ZERO,Vector2(rect.end.x,0),rect.end,Vector2(0,rect.end.y)]:
					var origin: Vector3=cam.project_ray_origin(corner)
					var end: Vector3=origin+cam.project_ray_normal(corner)*(cam.far-cam.near)
					expect(origin.y>=38.9 and end.y<=-2.9,"Visible relief between clip planes")
					var at: Vector3=cam.at(corner)
					expect(absf(at.x)<demo.field.half and absf(at.z)<demo.field.half and at.y>=-.05,"Viewport leaves the map")
	var samples: Array[Vector2]=[]
	for rate in [30,144]:
		cam.preset(1,true)
		cam.focus=Vector2.ZERO
		cam.goal=Vector2(23,12)
		for j in int(rate/6.): cam.step(1./rate)
		samples.append(cam.focus)
	expect(samples[0].distance_to(samples[1])<.001,"Smoothing depends on frame rate")
	# Allow the last sound (including the 820 ms accord) to finish mixing.
	await create_timer(1.05).timeout
	print("Valley checks ",checks,", failed ",failures)
	quit(1 if failures else 0)
