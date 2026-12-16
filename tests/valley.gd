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
	expect(demo.scenery.timber!=null and demo.get_node("Scenery/Pine").multimesh.mesh.get_faces().size()>1024,"Tree detail")
	key(KEY_L)
	await process_frame
	for yaw in [0.,.84]:
		for i in range(6,12):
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
	for dest in [Vector2(0,0),Vector2(13,-7),Vector2(-24,6),Vector2(185,0)]:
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
	expect(loss.enemy==2 and not m.forces.has(1) and m.forces[2].foot==110 and m.selected==-1,"Defender wins tie")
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
	expect(result.enemy==2 and m.forces[3].horse==310 and not m.forces.has(2) and March.left(m.forces[3])==0,"Win and end move")
	expect(not m.commit(initial).future.is_empty() and m.forces[3].p==result.goal,"Queue without moving after battle")
	expect(not March.outcome(135,100,true,true).won and March.outcome(136,100,true,true).won and not March.outcome(125,100,false,true).won,"Nonstacking defence")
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
	press_action(ui.top,"Дипломатия")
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
	expect(panel_matches([145,3000,6000,600,55]),"Battle loss in counter")
	expect(m.total()==600 and m.message.contains("Поражение"),"Immediate encounter by click")
	key(KEY_B)
	expect(ui.open_book,"Journal")
	key(KEY_T)
	expect(m.season==0,"Cannot end season under journal")
	press_action(ui.journal,"Заново")
	press_action(demo.detail,"Подтвердить")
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
	m.treaty(false)
	m.season=3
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
	expect(not m.forces.has(1) and m.forces[2].foot==110,"Automatic contact on next turn")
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
	expect(m.purchase(9,2) and m.purchase(9,3) and r.gold==49,"Portable improvements")
	expect(not m.purchase(9,3) and not m.pack() and r.gold==49,"Duplicate pen or move after building")
	m.end_season()
	var ids:=m.reserve.duplicate(true)
	expect(m.pack() and m.selected==0 and m.total()==1100 and March.left(m.movers())==40.,"Pack with one guard")
	expect(not m.purchase(9,0) and r.gold==49,"Hiring en route")
	expect(r.total(r.population)==2700 and r.total(r.livestock)==6000 and r.construction_cost==54 and r.recruitment_cost==42,"Carried household and expenses")
	expect(m.nav.reason(Homes.START).is_empty(),"Ghost footprint")
	expect(r.pitch_error(Vector2(-25,-5),20,m.nav,m.forces).contains("дорогу"),"No pitching on road")
	expect(r.pitch_error(summer,9.9,m.nav,m.forces).contains("10"),"Pitch at less than 10")
	expect(r.pitch_error(winter,20,m.nav,m.forces).contains("права"),"Winter pasture trespass")
	var journey:=m.preview(summer)
	expect(journey.pitch=="" and journey.after>=10. and journey.cost>25.,"Summer camp preview")
	expect(m.commit(summer).goal==summer and m.forces[1].p==line,"Independent separate troops")
	expect(m.pitch() and not r.packed and not m.forces.has(0) and not m.pack(),"Make camp only once")
	expect(m.guard_share==0. and m.nav.reason(summer).contains("поселением"),"Footprint and guard limit")
	expect(r.population[9]==2700 and r.livestock[9]==6000 and r.buildings.size()==2 and m.reserve==ids,"Household duplicated or lost")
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
	expect(m.realm.authority==55,"Failed assault costs five authority")
	expect(not m.realm.occupied and March.Squads.amount(m.realm.garrison)==128 and not m.forces.has(1),"Wall defence")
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
		expect(not m.forces.has(2) and not r.occupied and not m.peace(true),"Field victory ceded province")
		m.end_season()
		var siege:=m.commit(Homes.GATE,-1,false,6)
		expect(siege.assault and r.occupied and not r.owned and m.forces[3].horse==197,"Occupation after storm")
		expect(r.authority==68 and r.total(r.population)==3000 and r.total(r.livestock)==6000,"Two victories, no civilians during occupation")
		expect(not m.purchase(6,0) and not m.purchase(6,1) and not m.purchase(6,4) and r.gold==145,"Occupation did not block town")
		expect(m.peace(cede) and not m.war and not r.occupied and r.owned==cede,"Treaty")
		expect(r.controls(6)==cede and r.controls(9),"Both centres after peace")
		expect(r.total(r.population)==(5000 if cede else 3000) and r.total(r.livestock)==(8000 if cede else 6000),"Resources follow treaty")
		if not cede: continue
		expect(not m.purchase(6,0) and not m.purchase(6,2) and not m.purchase(9,4) and r.gold==145,"Recruitment and building specialities")
		expect(m.purchase(6,4) and r.level==5 and r.gold==87,"Town improvement")
		expect(m.purchase(6,1) and r.population[6]==1800 and r.gold==63 and m.total()==797,"City guard")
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
		expect(r.captive and not r.defeated and r.owned,"City survives horde loss")
		expect(r.total(r.population)==1800 and r.total(r.livestock)==2000 and r.authority==63,"Captive household and battle authority")
	m.reset()
	muster_for_test(m,600)
	m.treaty(true)
	expect(m.pack() and m.guard==0,"Escort removed")
	var lost:=m.commit(Vector2(13,-7))
	if not m.realm.captive:
		m.end_season()
		m.end_season()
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

func management_ui() -> bool:
	var m: March=demo.march
	var r:=m.realm
	expect(panel_matches([145,3000,6000,800,60]),"Initial resources")
	expect(not demo.orders.over_map(demo.resources.get_global_rect().get_center()),"No movement through HUD")
	click(demo.resources.cells[3].get_global_rect().get_center())
	expect(m.selected==1,"Army cell cycles own troops")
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
	expect(purchase_buttons().is_empty() and panel_matches([73,2700,6000,1100,60]),"Guard counts once in transit")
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
	press_action(demo.detail,"Аккала")
	expect(m.forces[m.selected].source==6 and demo.columns.columns[m.selected].get_child_count()==6,"Combined contingent model")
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
	expect(demo.field.height.size()==2049*2049,"Terrain size")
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
	await household_ui()
	expect(management_ui(),"Management checks ran to completion")
	for i in 4:
		click(demo.buttons[i].get_global_rect().get_center())
		settle()
		expect(absf(cam.size-cam.HEIGHTS[i])<.03,"Toolbar does not set height %d"%i)
		expect(demo.atlas==(1.0 if i>=2 else 0.0),"Automatic atlas")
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
	mouse(cursor,MOUSE_BUTTON_WHEEL_UP,true)
	mouse(cursor,MOUSE_BUTTON_WHEEL_UP,false)
	settle()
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
	for i in 3: key(KEY_T)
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
