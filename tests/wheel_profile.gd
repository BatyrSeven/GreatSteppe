extends SceneTree
## Synchronous CPU work caused by 12 scroll ticks in a single input burst.
## Does not include a rendered frame. Compare the same full map and same orders.
func _initialize() -> void:
	call_deferred("test")

func test() -> void:
	var game: Node=load("res://valley/valley.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.march.campaign(0)
	var m: RefCounted=game.march
	for site: int in [12,15,18,21]:
		m.realm.lands.present(m,site)
		m.realm.lands.seats[site].standing=50
		if not m.realm.lands.act(m,site,"trade"):
			push_error("Trade fixture unavailable")
			quit(1)
			return
	game.sync()
	var before: Dictionary=m.forecast()
	var before_tip: String=game.resources.cells[0].tooltip_text
	var costs:=PackedInt64Array()
	for i in 65:
		game.view.preset(0,true)
		var t:=Time.get_ticks_usec()
		for j in 12: game.zoom_view(1./.82)
		var elapsed:=Time.get_ticks_usec()-t
		if i>=5: costs.append(elapsed)
		if game.view.zoom_goal<125. or game.resources.cells[0].tooltip_text!=before_tip:
			push_error("Zoom or resource projection diverged")
			quit(1)
			return
	if m.forecast()!=before:
		push_error("Camera changed the economy")
		quit(1)
		return
	costs.sort()
	print("Zoom burst CPU, 4 contracts, 60 x 12 ticks, us ",JSON.stringify({"p50":costs[29],"p95":costs[56],"peak":costs[-1],"height":game.view.zoom_goal,"gold":before.gold}))
	await game.sounds.drain()
	quit()
