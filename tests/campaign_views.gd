extends SceneTree
## V9.8 acceptance. Drive the live scene with window input. No writes to a
## real player's campaign directory are allowed, even on a failed check.
const M=preload("res://valley/march.gd")
const P=M.Sovereignty
const N=M.Negotiations
const T=M.Clauses
var game: Node
var menu: Control
var sim: M
var directory: String
var profile: String
var size: Vector2i
var suffix: String
var checks:=0
var failed:=false
var args:=OS.get_cmdline_user_args()

func _initialize() -> void:
	call_deferred("run")

func verify(ok: bool,why: String) -> bool:
	checks+=1
	if not ok and not failed:
		failed=true
		push_error(why)
		quit(1)
	return ok

func run() -> void:
	directory=OS.get_environment("GREAT_STEPPE_QA_DIR")
	profile=OS.get_environment("GREAT_STEPPE_QA_PROFILE")
	if not verify(directory!="" and profile!="" and profile!=directory,"Use an isolated profile"): return
	size=Vector2i(1280,720) if "--720" in args else Vector2i(2560,1080) if "--wide" in args else Vector2i(3840,2160) if "--4k" in args else Vector2i(960,560) if "--small" in args else Vector2i(1920,1080)
	suffix="-%dx%d"%[size.x,size.y]
	game=load("res://valley/valley.tscn").instantiate()
	menu=game.session
	menu.saves.folder=profile
	sim=game.march
	root.add_child(game)
	current_scene=game
	await process_frame
	await process_frame
	root.mode=Window.MODE_WINDOWED
	root.size=size
	await process_frame
	await process_frame
	if not verify(menu.visible and menu.front,"Title not visible"): return
	if not await compare_roles(): return
	print("Campaign views: %d checks, %s"%[checks,"failed" if failed else "ok"])
	quit(1 if failed else 0)

func shot(tag: String) -> void:
	if "--no-shots" in args: return
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	verify(image.get_size()==size and image.save_png(directory.path_join("v980-"+tag+suffix+".png"))==OK,"Capture "+tag)
	print("Image ",tag," ",image.get_size())

func key(code: Key) -> void:
	for down in [true,false]:
		var ev:=InputEventKey.new()
		ev.keycode=code
		ev.physical_keycode=code
		ev.pressed=down
		root.push_input(ev,true)

func click(p: Vector2,which: MouseButton=MOUSE_BUTTON_LEFT) -> void:
	for down in [true,false]:
		var ev:=InputEventMouseButton.new()
		ev.position=p
		ev.button_index=which
		ev.pressed=down
		root.push_input(ev,true)

func find(host: Node,id: String) -> Button:
	for n: Node in host.get_children():
		if not n is Control or not n.is_visible_in_tree(): continue
		if n is Button and (n.text==id or n.name==id or n.get_meta("title","")==id): return n
		var b:=find(n,id)
		if b: return b
	return null

func tap(id: String,host: Node=null) -> bool:
	var b:=find(host if host else game.get_node("HUD"),id)
	if not verify(b!=null and not b.disabled,"Missing or inactive button "+id): return false
	click(b.get_global_rect().get_center())
	return true

func compare_roles() -> bool:
	var old:=sim.realm
	if not tap("Новый поход",menu): return false
	if not verify(menu.mode==menu.REALMS,"First choose a state"): return false
	await shot("courts")
	for id: int in P.STATES:
		if not tap("Pin%d"%id,menu) or not verify(menu.choice.nation==id,"Choose state from survey"): return false
		if not tap("ConfirmRealm",menu): return false
		for role: int in P.offices(id):
			if not tap("Seat%d"%role,menu) or not verify(menu.choice.role==role,"Choose subject"): return false
			if role==27: await shot("clan")
			if role==15: await shot("city")
		key(KEY_ESCAPE)
		if not verify(menu.mode==menu.REALMS and sim.realm==old and not sim.politics.active,"Comparison is reversible"): return false
	if not tap("Seat101",menu) or not tap("ConfirmRealm",menu) or not tap("Pin27",menu): return false
	if not tap("ConfirmOffice",menu): return false
	if not verify(not menu.visible and sim.politics.state==101 and sim.politics.office==27,"Commit chosen role"): return false
	await shot("local")
	return true
