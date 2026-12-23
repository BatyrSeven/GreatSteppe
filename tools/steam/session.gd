extends SceneTree
## Capture a real campaign in Movie Maker. Inputs use the same controls as
## play. Only the camera, audio mix and elapsed number of frames are directed.
var game: Node
var folder: String
# The label for beat(1) refers to movie frame 00000000.
var frame:=0
var take: String
var bad:=false
var cut_list: Array=[]
var cam: Camera3D

func _initialize() -> void:
	call_deferred("run")

func require(ok: bool,why: String) -> bool:
	if not ok and not bad:
		bad=true
		push_error("Frame %s %s"%[frame,why])
		root.get_texture().get_image().save_png(folder.path_join("failed.png"))
		quit(3)
	return ok

func beat(n: int) -> void:
	for i in n:
		await RenderingServer.frame_post_draw
		frame+=1

func mark(tag: String,save:=false) -> void:
	var m=game.march
	var entry:={"frame":frame,"label":tag,"season":m.season,"date":m.date(),"seed":m.petitions.seed}
	if save:
		var file:=folder.path_join(tag+".png")
		var img:=root.get_texture().get_image()
		if not require(img.get_size()==Vector2i(1920,1080) and img.save_png(file)==OK,"capture "+tag): return
		entry["file"]=tag+".png"
		entry["sha256"]=FileAccess.get_sha256(file).to_upper()
	cut_list.append(entry)
	print("Reel ",frame,"  ",tag,"  ",entry.date)

func point(place: Vector2,pressed: bool,button:=MOUSE_BUTTON_LEFT) -> void:
	var ev:=InputEventMouseButton.new()
	ev.position=place
	ev.button_index=button
	ev.pressed=pressed
	root.push_input(ev,true)

func click(place: Vector2,button:=MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true,false]:
		point(place,pressed,button)

func key(code: Key) -> void:
	for pressed in [true,false]:
		var ev:=InputEventKey.new()
		ev.keycode=code
		ev.physical_keycode=code
		ev.pressed=pressed
		root.push_input(ev,true)

func tap(host: Control,title: String) -> bool:
	for b: Node in host.get_children():
		if b is Button and b.text.begins_with(title) and b.is_visible_in_tree() and not b.disabled and not b.is_queued_for_deletion():
			click(b.get_global_rect().get_center())
			return true
	return require(false,"Missing action "+title)

func landmark(id: int) -> bool:
	var signs: Dictionary=game.map_text.targets
	if not require(signs.has(id),"Missing landmark "+str(id)): return false
	click(signs[id].get_center())
	return require(game.map_text.selected==id,"Selection "+str(id))

func hide_hud(hidden: bool) -> void:
	if game.hidden_ui!=hidden: key(KEY_H)
	require(game.hidden_ui==hidden,"Switch interface")

# Every pose is within the limits of the player's normal orthographic view.
func aim(p: Vector2,h: float,scale: float,tilt: float,yaw: float) -> void:
	if not require(scale>=13. and scale<=510. and tilt>=34. and tilt<=78.,"Camera outside player range"): return
	var where:=p-Vector2(0,h/tan(deg_to_rad(tilt))).rotated(-yaw)
	cam.lock_zoom=false
	cam.tilt_goal=tilt
	cam.tilt=tilt
	cam.bearing=yaw
	cam.yaw_goal=yaw
	cam.scale_height=scale
	cam.zoom_goal=scale
	cam.goal=where
	cam.focus=where
	cam.aim()

func glide(n: int,src: Array,dst: Array,photo: String,at:=.5) -> void:
	for i in n:
		var f: float=smoothstep(0.,1.,float(i)/maxi(1,n-1))
		var pose: Array=[]
		for k in 5: pose.append(lerp(src[k],dst[k],f))
		aim.callv(pose)
		await beat(1)
		if i==int(n*at) and photo: mark(photo,true)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:
		quit(2)
		return
	folder=args[0]
	take=args[1]
	game=load("res://valley/valley.tscn").instantiate()
	root.add_child(game)
	current_scene=game
	cam=game.view
	await beat(3)
	if not require(root.size==Vector2i(1920,1080) and game.session.visible,"Open at Full HD"): return
	var mix: Dictionary=game.preferences.data.duplicate()
	mix.Music=0
	game.presentation.audio(mix,true)
	await beat(8)
	if take!="title":
		key(KEY_ENTER)
		await beat(65)
		if not require(not game.session.visible,"Load"): return
		if game.guide.box.visible:
			var exit: Button=game.guide.box.get_node("Dismiss")
			click(exit.get_global_rect().get_center())
			await beat(6)
	match take:
		"parade": await parade()
		"crossing": await crossing()
		"fight": await fight()
		"pact": await pact()
		"inheritance": await inheritance()
		"merchants": await merchants()
		"frost": await frost()
		"title":
			await beat(5)
			mark("title-in")
			await beat(72)
			mark("main-menu",true)
			await beat(84)
		_: require(false,"Unknown take")
	if bad: return
	mark("end")
	var list:=FileAccess.open(folder.path_join("edits.json"),FileAccess.WRITE)
	list.store_string(JSON.stringify(cut_list,"  "))
	list.close()
	print("REEL COMPLETE ",take," ",frame)
	game.shutdown()

func parade() -> void:
	hide_hud(true)
	aim(Vector2(-13,8),3.,14.,36.,.47)
	await beat(22)
	mark("riders-in")
	await glide(143,[Vector2(-13.,8.),3.,14.,36.,.47],[Vector2(-9.5,10.),2.65,13.,34.,.81],"guard")
	mark("riders-out")
	aim(Vector2(-20.5,8.),3.,14.,36.,-.58)
	await beat(15)
	mark("yurts-in")
	await glide(148,[Vector2(-20.5,8.),3.,14.,36.,-.58],[Vector2(-25.,6.2),2.85,18.,40.,-.11],"yurts",.68)
	mark("yurts-out")
	aim(Vector2(27,-8),3.,14.,38.,-.54)
	await beat(15)
	mark("walls-in")
	await glide(156,[Vector2(27,-8),3.,14.,38.,-.54],[Vector2(23.,-8.),3.1,22.,42.,-.07],"great-city")
	mark("walls-out")

func crossing() -> void:
	var estate: RefCounted=game.march.realm
	key(KEY_HOME)
	await beat(33)
	mark("steppe-outlook",true)
	if not landmark(9): return
	await beat(51)
	mark("court",true)
	await beat(12)
	if not tap(game.detail,"Свернуть ставку"): return
	if not require(estate.packed and game.march.selected==0,"Fold camp"): return
	var start: Array=[cam.focus,0.,cam.scale_height,cam.tilt,cam.bearing]
	await glide(47,start,[Vector2(-35,-7),1.8,44.,54.,-.08],"folded",.69)
	await beat(20)
	mark("cart",true)
	if not require(game.map_text.targets.has(4),"Meadow visible"): return
	var loc: Vector2=game.map_text.targets[4].get_center()
	point(loc,true,MOUSE_BUTTON_RIGHT)
	await beat(42)
	if not require(game.orders.aiming and game.orders.last_order.has("pitch") and not game.orders.last_order.pitch,"Reach meadow"): return
	mark("summer-road",true)
	point(loc,false,MOUSE_BUTTON_RIGHT)
	await beat(13)
	mark("moving",true)
	await beat(44)
	mark("meadow",true)
	if not tap(game.detail,"Разбить лагерь"): return
	await beat(42)
	if not require(not estate.packed and estate.pasture(estate.camp)==1,"Resettle on summer pasture"): return
	mark("moved",true)
	key(KEY_ESCAPE)
	await beat(9)
	hide_hud(true)
	var at: Vector2=estate.camp
	aim(at,2.7,16.,35.,.47)
	await beat(17)
	mark("summer-in")
	await glide(124,[at,2.7,16.,35.,.47],[at+Vector2(-2.,1.),2.7,22.,39.,-.12],"new-camp")
	mark("summer-out")

func fight() -> void:
	key(KEY_F2)
	await beat(24)
	if not tap(game.diplomacy.panel,"Объявить войну"): return
	await beat(17)
	if not tap(game.diplomacy.panel,"Подтвердить"): return
	key(KEY_ESCAPE)
	if not require(game.march.war,"Hostilities"): return
	aim(Vector2(-4.,1.5),1.65,43.,45.,.11)
	await beat(43)
	if not require(game.orders.badges.has_all([1,2]),"Find both forces"): return
	click(game.orders.badges[1].get_center())
	await beat(27)
	if not require(game.march.selected==1,"Choose army"): return
	if not tap(game.detail,"Полководцы"): return
	await beat(39)
	mark("officers",true)
	if not tap(game.command_window.panel,"Назначить"): return
	await beat(37)
	if not require(game.march.forces[1].leader>=0 and game.orders.badges.has(2),"Attach commander"): return
	mark("command",true)
	var dest: Vector2=game.orders.badges[2].get_center()
	point(dest,true,MOUSE_BUTTON_RIGHT)
	await beat(38)
	mark("advance",true)
	point(dest,false,MOUSE_BUTTON_RIGHT)
	await beat(11)
	mark("ride",true)
	await beat(68)
	var b: Control=game.battle_window
	if not require(b.visible and b.panel!=null,"Battle contact"): return
	mark("battle",true)
	await beat(26)
	if not tap(b.panel,"Жекпе-жек"): return
	await beat(49)
	mark("opponents",true)
	if not tap(b.panel,"Бросить вызов"): return
	await beat(29)
	mark("lances",true)
	await beat(27)
	mark("duel",true)
	await beat(81)
	if not require(not b.duels.stage and game.march.encounter.duel.morale!=0,"Duel complete"): return
	if not tap(b.panel,"Агрессивная"): return
	await beat(37)
	mark("tactics",true)
	await beat(19)
	if not tap(b.panel,"Вступить в бой"): return
	await beat(43)
	mark("result",true)
	await beat(36)
	if not require(b.fight.result.won and b.fight.result.tactic==1,"Battle won"): return
	if not tap(b.panel,"К карте"): return
	await beat(63)
	mark("return",true)

func action(host: Control,tag: String,value: Variant) -> bool:
	for b: Button in host.find_children("*","Button",true,false):
		if b.is_queued_for_deletion() or not b.has_meta(tag) or b.get_meta(tag)!=value: continue
		if not require(b.is_visible_in_tree() and not b.disabled,"Disabled "+tag+" "+str(value)): return false
		click(b.get_global_rect().get_center())
		return true
	return require(false,"Missing "+tag+" "+str(value))

func pact() -> void:
	var m: RefCounted=game.march
	var land: RefCounted=m.realm.lands
	if not require(m.season==4 and not land.hands(28) and land.relation(28)<55,"Before gift"): return
	key(KEY_F6)
	await beat(13)
	if not action(game.land_window.panel,"land",28): return
	await beat(42)
	mark("parley",true)
	await beat(15)
	if not action(game.land_window.panel,"treaty","gift"): return
	await beat(47)
	if not require(land.relation(28)>=55,"Gift accepted"): return
	mark("accepted",true)
	await beat(14)
	if not action(game.land_window.panel,"treaty","oath"): return
	await beat(63)
	if not require(land.hands(28) and land.seats[28].pledged==4,"Allegiance"): return
	mark("joined",true)
	await beat(15)
	key(KEY_ESCAPE)
	key(KEY_4)
	await beat(49)
	key(KEY_M)
	await beat(46)
	mark("domains",true)
	key(KEY_M)
	await beat(55)
	mark("paths",true)

func inheritance() -> void:
	var m: RefCounted=game.march
	var b: Control=game.court_window
	if not require(b.visible and m.court.pending and m.season==20,"Open election"): return
	await beat(31)
	mark("election",true)
	await beat(56)
	if not tap(b.panel,"Провозгласить ханом"): return
	await beat(41)
	if not require(not m.court.pending,"New khan"): return
	mark("khan",true)
	for season in 4:
		key(KEY_T)
		if game.turn_show.visible: key(KEY_SPACE)
		await beat(19)
		if not require(m.season==season+21 and not m.ending,"Peaceful season"): return
	if not require(game.orders.open_book and m.ambitions.pending==1,"Union achieved"): return
	await beat(68)
	mark("steppe-united",true)
	await beat(39)
	if not tap(game.orders.journal,"Продолжить"): return
	await beat(61)
	mark("next-year",true)

func merchants() -> void:
	var m: RefCounted=game.march
	if not require(m.realm.owned and m.realm.level>=2,"Town in the khanate"): return
	key(KEY_HOME)
	await beat(42)
	if not landmark(6): return
	await beat(41)
	if not tap(game.detail,"Постройки"): return
	await beat(55)
	mark("town",true)
	await beat(17)
	key(KEY_ESCAPE)
	key(KEY_F7)
	if not action(game.budget_window.panel,"leg",18): return
	await beat(79)
	mark("market",true)
	if not tap(game.budget_window.panel,"На карте"): return
	await beat(55)
	if not require(game.orders.contract==18,"Market route"): return
	mark("road",true)
	key(KEY_4)
	await beat(70)
	mark("road-region",true)
	key(KEY_F3)
	await beat(13)
	var cash: Button=game.budget_window.panel.find_child("OpenBooks",true,false)
	if not require(cash!=null and cash.is_visible_in_tree() and not cash.disabled,"Treasury access"): return
	click(cash.get_global_rect().get_center())
	if not require(game.budget_window.books.active,"Treasury open"): return
	await beat(65)
	mark("ledger",true)

func frost() -> void:
	if not require(game.march.season==2,"Autumn"): return
	aim(Vector2(-18.,5.),2.15,23.,38.,.17)
	await beat(26)
	mark("autumn",true)
	await beat(19)
	key(KEY_T)
	await beat(29)
	mark("neighbors",true)
	if game.turn_show.visible: key(KEY_SPACE)
	await beat(64)
	if not require(game.march.season==3 and not game.march.ending,"Winter"): return
	mark("winter",true)
	hide_hud(true)
	aim(Vector2(-17.,6.),2.1,32.,43.,-.33)
	await beat(22)
	mark("frost-in")
	await glide(149,[Vector2(-17.,6.),2.1,32.,43.,-.33],[Vector2(-19.,7.),2.6,15.,34.,.35],"snow-camp",.70)
	mark("frost-out")
	aim(Vector2(6.,1.),2.5,86.,43.,.31)
	await beat(11)
	mark("winter-hills-in")
	await glide(162,[Vector2(6.,1.),2.5,86.,43.,.31],[Vector2(-6.,-4.),2.3,47.,40.,-.13],"winter-hills",.33)
	mark("winter-hills-out")
