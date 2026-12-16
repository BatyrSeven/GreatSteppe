extends SceneTree
## GPU checks. Run with -- --4k for the second resolution.
var demo: Node
var four_k:=false
var expected: Vector2i
var failed:=false

func _initialize() -> void:
	call_deferred("capture")

func shot(id: String) -> void:
	await create_timer(.79).timeout
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	var name:="res://builds/v331-"+id+("-4k" if four_k else "")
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
	quit()

func click(point: Vector2,b:=MOUSE_BUTTON_LEFT) -> void:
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

func occupation() -> void:
	demo.orders.next_season()
	await RenderingServer.frame_post_draw
	var city: Vector2=demo.view.unproject_position(demo.places.center(6))
	click(city,MOUSE_BUTTON_RIGHT)
	await create_timer(1.4).timeout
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

func capture() -> void:
	four_k=OS.get_cmdline_user_args().has("--4k")
	expected=Vector2i(3840,2160) if four_k else Vector2i(1920,1080)
	demo=load("res://valley/valley.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	root.mode=Window.MODE_WINDOWED
	root.size=expected
	await process_frame
	if OS.get_cmdline_user_args().has("--layouts"):
		for extent in [Vector2i(1280,720),Vector2i(1440,850),Vector2i(2560,1080)]:
			expected=extent
			root.size=extent
			await process_frame
			demo.select(9)
			await shot("guard-"+str(extent.x))
			button_in(demo.detail,"Найм")
			await shot("recruit-"+str(extent.x))
		quit(1 if failed else 0)
		return
	if OS.get_cmdline_user_args().has("--measure"):
		await measure()
		return
	await shot("start")
	await households()
	if OS.get_cmdline_user_args().has("--camp-only"):
		print("Camp captures complete, failed ",failed)
		quit(1 if failed else 0)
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
	quit(1 if failed else 0)
