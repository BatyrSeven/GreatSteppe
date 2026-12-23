extends SceneTree
## Godot 4.7 assigns fresh node_ids on the first glTF import. The models
## are self-contained. Keep all variants and nodes, only stabilise these IDs.
## Never install cache files here. The Windows builder stages and restores them.
const LIBRARY:="res://valley/art/workshop"
const IMPORTS:="res://.godot/imported"
const WORK:="res://builds/valley-import"
var exports: Array=[]

func fail(reason: String) -> bool:
	push_error(reason)
	return false

func prepare(name: String) -> bool:
	var source:=LIBRARY.path_join(name)
	var meta:=ConfigFile.new()
	if meta.load(source+".import")!=OK: return fail("No import metadata "+source)
	var file: String=meta.get_value("remap","path","")
	if file.get_base_dir()!=IMPORTS or not file.ends_with(".scn") or not file.get_file().begins_with(name+"-"):
		return fail("Unexpected import destination "+file)
	var scene: PackedScene=ResourceLoader.load(file,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE)
	if not scene: return fail("Missing scene "+file)
	var content:=scene._bundled
	var state:=scene.get_state()
	# This is the current engine's serialized data. Inheritance, referenced
	# paths and connections require a remapping pass before they can be used.
	if content.version!=3 or content.id_paths or content.node_paths or content.conn_count or content.editable_instances:
		return fail("Unknown packed format or linked nodes "+file)
	if content.node_count!=state.get_node_count() or content.node_ids.size()!=content.node_count:
		return fail("Inconsistent nodes "+file)
	var ids:=PackedInt32Array()
	for i in content.node_count:
		var guid:=1+(source+"/"+str(state.get_node_path(i))).hash()%2147483646
		if ids.has(guid) or state.get_node_instance(i)!=null: return fail("Non-local ID "+source)
		ids.append(guid)
	content.node_ids=ids
	var stable:=PackedScene.new()
	stable._bundled=content
	var dest:=WORK.path_join(file.get_file())
	if ResourceSaver.save(stable,dest,ResourceSaver.FLAG_COMPRESS)!=OK: return fail("Cannot stage "+dest)
	var back: PackedScene=ResourceLoader.load(dest,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE)
	if back==null or back._bundled.node_ids!=ids: return fail("Cannot verify IDs "+dest)
	# Compare the engine's independent text representation of the same data,
	# including embedded mesh buffers, tracks, transforms and material settings.
	var probe:=WORK.path_join("check.tscn")
	if ResourceSaver.save(stable,probe)!=OK: return fail("Text reference "+file)
	var fingerprint:=FileAccess.get_sha256(probe)
	if ResourceSaver.save(back,probe)!=OK or FileAccess.get_sha256(probe)!=fingerprint:
		return fail("Round trip changed "+file)
	var row:={"name":file.get_file(),"source":source,"nodes":ids.size(),
		"before":FileAccess.get_sha256(file),"after":FileAccess.get_sha256(dest),"text":fingerprint}
	exports.append(row)
	print(name," ",row.nodes," nodes, ",row.after)
	return true

# Unset node IDs read as zero in a text scene. Export fills those gaps
# independently per invocation, changing both the packed scene and the EXE.
func verify_ids(path: String) -> bool:
	var scene:=ResourceLoader.load(path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if not scene: return fail("Missing campaign scene "+path)
	var ids: PackedInt32Array=scene._bundled.node_ids
	var state:=scene.get_state()
	if not ids or ids.size()!=state.get_node_count(): return fail("Incomplete node IDs "+path)
	var seen: Dictionary={}
	for i in ids.size():
		if ids[i]<=0 or seen.has(ids[i]):
			return fail("Missing or repeated unique_id in "+path+" at "+str(state.get_node_path(i)))
		seen[ids[i]]=true
	return true

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if not args or not args[0].is_valid_filename() or not args[0].begins_with("package-") or DirAccess.make_dir_recursive_absolute(WORK)!=OK:
		quit(1)
		return
	for path: String in ["res://valley/first_light.tscn","res://valley/valley.tscn"]:
		if not verify_ids(path):
			quit(1)
			return
	for file in DirAccess.get_files_at(LIBRARY):
		if file.get_extension()=="glb" and not prepare(file):
			quit(1)
			return
	if exports.is_empty():
		quit(1)
		return
	var output:=FileAccess.open("res://builds/"+args[0]+"/scenes.json",FileAccess.WRITE)
	if not output:
		quit(1)
		return
	output.store_line(JSON.stringify(exports,"  "))
	output.close()
	print("Verified imported scenes ",exports.size())
	quit(0)
