extends SceneTree
## Run externally against an exported game using --main-pack. Walk hidden
## directories too. The .import and .remap stubs identify each original.
var entries: Dictionary={}
var errors:=0

func problem(reason: String) -> void:
	push_error(reason)
	errors+=1

func scan(path: String) -> void:
	var folder:=DirAccess.open(path)
	if not folder:
		problem("Cannot list "+path)
		return
	folder.include_hidden=true
	folder.include_navigational=false
	for name: String in folder.get_files():
		var resource:=path.path_join(name)
		var stream:=FileAccess.open(resource,FileAccess.READ)
		if not stream:
			problem("Cannot read "+resource)
			continue
		var entry:={"bytes":stream.get_length(),"sha256":FileAccess.get_sha256(resource)}
		if int(entry.bytes)<=0 or len(entry.sha256)!=64: problem("Empty file "+resource)
		if name.get_extension() in ["remap","import"]:
			var config:=ConfigFile.new()
			if config.load(resource)!=OK or not config.has_section("remap"):
				problem("Broken redirect "+resource)
				continue
			var targets: Array[String]=[]
			for key: String in config.get_section_keys("remap"):
				if key!="path" and not key.begins_with("path."): continue
				var dest: String=config.get_value("remap",key)
				if not dest.begins_with("res://") or not FileAccess.file_exists(dest):
					problem("Missing target "+dest+" of "+resource)
					continue
				targets.append(dest.trim_prefix("res://"))
			if not targets: problem("Missing redirect "+resource)
			entry.targets=targets
		entries[resource.trim_prefix("res://")]=entry
	for name: String in folder.get_directories():
		scan(path.path_join(name))

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0].is_absolute_path() or not args[0].ends_with(".json"):
		printerr("Pass the absolute report filename after --")
		quit(2)
		return
	scan("res://")
	var target:=FileAccess.open(args[0],FileAccess.WRITE)
	if not target:
		problem("Cannot write report")
	else:
		target.store_string(JSON.stringify(entries,"\t",true)+"\n")
		target.close()
	print("Inspected ",entries.size()," resources, ",errors," errors")
	quit(1 if errors else 0)
