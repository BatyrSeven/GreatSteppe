extends SceneTree

var game: Node
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("test")

func expect(condition: bool, detail: String) -> void:
	checks += 1
	if not condition:
		push_error(detail)
		failures += 1

func click(pos: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position=pos
	root.push_input(motion,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position=pos
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		root.push_input(event,true)
		await process_frame

func press(title: String) -> void:
	await process_frame
	for child: Node in game.hud.find_children("*","Button",true,false):
		var b := child as Button
		if b.get_meta("title","") == title and b.is_visible_in_tree() and not b.disabled:
			await click(b.get_global_rect().get_center())
			return
	expect(false,"No enabled button: "+title)

func province(i: int) -> void:
	var pos: Vector2=game.map.get_global_transform_with_canvas()*game.map.center(i)
	await click(pos)

func test() -> void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	game.path="user://interface-test.json"
	game.w=World.new(1465)
	game.map.game=game.w
	game.refresh()
	await process_frame
	await process_frame
	for i in 40:
		var pos: Vector2=game.map.get_global_transform_with_canvas()*game.map.center(i)
		expect(game.play.has_point(pos) and game.at_screen(pos)==i,"camera %d"%i)
	await press("Развить провинцию")
	expect(game.w.provinces[26].level==4,"develop")
	await press("Пехота")
	expect(game.w.strength(0)==1000,"recruit")
	await press("Объединить")
	expect(game.w.army(1).foot==200 and game.w.formations(0,26).size()==1,"merge")
	game.set_move(-1)
	await process_frame
	await province(26)
	expect(game.moving==1,"click army")
	await province(19)
	expect(game.w.army(1).at==19 and game.w.turn==0 and game.moving==-1,"immediate move")
	await press("Сводка")
	expect(game.modal=="budget","finance")
	await press("close")
	await press("Следующий сезон")
	expect(game.replaying and game.w.turn==0,"AI phase")
	await press("Пропустить   ·   Пробел")
	for i in 3: await process_frame
	game.show_turns=false
	expect(game.w.turn==1 and game.w.army(1).at==19,"next season")
	await province(25)
	expect(game.selected==25,"select foreign")
	await press("Переговоры")
	expect(game.modal=="talk","diplomacy")
	await press("Заключить торговый договор")
	expect(game.w.trading(0,10),"trade")
	await press("Переговоры")
	await press("Улучшить отношения   ·   16 золота")
	expect(game.w.relation(0,10).score>=50,"gift")
	await press("Переговоры")
	await press("Предложить союз")
	expect(game.w.ally(0,10),"alliance")
	await press("menu")
	await press("Сохранить   ·   F5")
	expect(FileAccess.file_exists(game.path),"save")
	await press("Следующий сезон")
	await press("menu")
	await press("Загрузить   ·   F9")
	await press("Подтвердить")
	expect(game.w.turn==1 and game.w.ally(0,10) and game.w.trading(0,10),"load")
	await press("Летопись")
	await process_frame
	var found:=false
	for l: Label in game.hud.find_children("*","Label",true,false):
		if l.text==game.w.history[0].msg and l.size.x>300 and l.size.y>=22: found=true
	expect(found and game.modal=="history","history")
	await press("close")
	await press("menu")
	await press("Новая игра")
	await press("Подтвердить")
	expect(game.w.turn==0 and game.w.countries[0].gold==145,"new game")
	await province(25)
	await press("Переговоры")
	await press("Объявить войну")
	await press("Подтвердить")
	expect(game.w.war(0,10),"war")
	await province(26)
	expect(game.moving==1,"select cavalry")
	await province(25)
	expect(game.w.provinces[25].control==0 and game.w.provinces[25].owner==10,"occupy")
	await press("Переговоры")
	await press("Полная аннексия")
	expect(game.w.provinces[25].owner==0,"peace")
	for i in 20: await press("Следующий сезон")
	expect(game.w.turn==20 or game.w.over,"long run")
	for sz: Vector2i in [Vector2i(1440,850),Vector2i(2014,850),Vector2i(1440,1080)]:
		root.content_scale_size=sz
		await process_frame
		game.resize()
		await process_frame
		for b: Button in game.hud.find_children("*","Button",true,false):
			if b.find_parent("*ScrollContainer*")==null:
				expect(root.get_visible_rect().grow(1).encloses(b.get_global_rect()), "bounds %s %s" % [b.text,sz])
	await create_timer(0.95).timeout
	DirAccess.remove_absolute(game.path)
	print("UI CHECKS ",checks,"  FAILED ",failures)
	quit(1 if failures else 0)
