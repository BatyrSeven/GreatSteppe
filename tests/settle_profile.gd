extends SceneTree
## Isolate the cost of updating settlement geometry and uniforms. No simulation, no rendering.
func _initialize() -> void:
	call_deferred("measure")

func measure() -> void:
	var game: Node=load("res://valley/valley.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.march.campaign(1465)
	var country: RefCounted=game.march.realm
	var start: Vector2=country.camp
	var highland:=Vector2(-34.,-20.)
	var costs:=PackedInt64Array()
	for i in 108:
		country.camp=highland if i%4<2 else start
		country.packed=i%2==0
		country.livestock[9]=600+i%3*1300
		game.view.focus=country.camp
		var before:=Time.get_ticks_usec()
		game.places.update_camp(country,game.field,game.scenery)
		if game.places.has_method("lighting"): game.places.lighting(game.view)
		var us:=Time.get_ticks_usec()-before
		if i>=8: costs.append(us)
		if game.places.models[3].visible==country.packed:
			push_error("Camp did not change")
			quit(1)
			return
	costs.sort()
	print("Camp CPU, headless, ",costs.size()," switches. Median ",costs[49]," us, p95 ",costs[94]," us, worst ",costs[-1]," us.")
	await game.sounds.drain()
	quit()
