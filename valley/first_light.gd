extends Node
## Start independent terrain decoding while Godot loads the campaign.
## No scene objects are constructed on our worker. The editor, test tools
## and direct launches of valley.tscn still use the same reader inline.
const Pages=preload("res://valley/terrain_pages.gd")
const WORLD:="res://valley/valley.tscn"
const PAINTINGS:=["dispatches","horizons","fronts","captains","estates","batyrs"]
const MATERIALS:=["strata","cleavage","sward","litter","gravel","shingle","riffles","frazil"]

func _ready() -> void:
	enter.call_deferred()

func enter() -> void:
	var tree:=get_tree()
	var pages:=Pages.new()
	var thread:=Thread.new()
	var running:=OS.get_processor_count()>1 and thread.start(pages.read)==OK
	var waiting: Array[String]=[]
	if running and OS.get_processor_count()>=4:
		for sheet: String in PAINTINGS:
			request(waiting,"res://valley/art/"+sheet+".png")
		for sheet: String in MATERIALS:
			request(waiting,"res://valley/art/workshop/"+sheet+".png")
	var scene: PackedScene=load(WORLD)
	# Every successful request is paired with a get, even on failure.
	var valid:=true
	for path: String in waiting:
		if not ResourceLoader.load_threaded_get(path): valid=false
	if running and not thread.wait_to_finish(): valid=false
	if not valid or not scene:
		push_error("Cannot load valley")
		tree.quit(1)
		return
	var game:=scene.instantiate()
	if running:
		game.field.prepared=pages
		pages=null
	tree.root.add_child(game)
	tree.current_scene=game
	queue_free()

func request(waiting: Array[String],path: String) -> void:
	if ResourceLoader.load_threaded_request(path,"Texture2D")==OK:
		waiting.append(path)
