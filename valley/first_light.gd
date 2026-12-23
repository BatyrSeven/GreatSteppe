extends Node
## Start independent terrain decoding while Godot loads the campaign.
## No scene objects are constructed on our worker. The editor, test tools
## and direct launches of valley.tscn still use the same reader inline.
const Pages=preload("res://valley/terrain_pages.gd")
const Preparation=preload("res://valley/preparation.gd")
const WORLD:="res://valley/valley.tscn"
const PAINTINGS:=["dispatches","horizons","fronts","captains","estates","batyrs"]
const MATERIALS:=["strata","cleavage","sward","litter","gravel","shingle","riffles","frazil"]

var worker:=Thread.new()
var waiting: Array[String]=[]

func _ready() -> void:
	enter.call_deferred()

func enter() -> void:
	var tree:=get_tree()
	var curtain: Preparation
	if DisplayServer.get_name()!="headless":
		curtain=Preparation.new()
		add_child(curtain)
	var pages:=Pages.new()
	var running:=OS.get_processor_count()>1 and worker.start(pages.read)==OK
	if running and OS.get_processor_count()>=4:
		for sheet: String in PAINTINGS:
			request("res://valley/art/"+sheet+".png")
		for sheet: String in MATERIALS:
			request("res://valley/art/workshop/"+sheet+".png")
	if curtain:
		await RenderingServer.frame_post_draw
		await curtain.track(waiting)
	# Keep script and packed scene construction on the main thread.
	var scene: PackedScene=load(WORLD)
	if not finish() or not scene:
		push_error("Cannot load valley")
		tree.quit(1)
		return
	if curtain:
		curtain.release_limit()
		curtain.hide()
	var game:=scene.instantiate()
	if running:
		game.field.prepared=pages
		pages=null
	tree.root.add_child(game)
	tree.current_scene=game
	if curtain: await curtain.prime(game)
	queue_free()

func request(path: String) -> void:
	if ResourceLoader.load_threaded_request(path,"Texture2D")==OK:
		waiting.append(path)

func finish() -> bool:
	var valid:=true
	for path: String in waiting:
		if not ResourceLoader.load_threaded_get(path): valid=false
	waiting.clear()
	if worker.is_started() and not worker.wait_to_finish(): valid=false
	return valid

func _exit_tree() -> void:
	# A window close can arrive before the first menu.
	finish()
