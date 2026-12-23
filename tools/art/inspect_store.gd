extends SceneTree
## Open every delivered graphic with the engine decoder. Check the handoff against
## the platform specs independently of the layout code. Never modify the inputs.
const SPEC:={
	"header.png":[920,430],"small.png":[462,174],"main.png":[1232,706],
	"vertical.png":[748,896],"library.png":[600,900],"library_header.png":[920,430],
	"library_logo.png":[1096,720],"library_hero.png":[3840,1240],
	"shortcut.png":[256,256],"app.jpg":[184,184]
}
const TRANSPARENT:=["shortcut.png","library_logo.png"]
const ORIGINALS:=["rider.png","watch.png","panorama.png"]
const MANUAL:="res://docs/AI_CONTENT.md"
const ART:="res://docs/steam/art"
var errors:=0

func check(test: bool,message: String) -> void:
	if test: return
	errors+=1
	push_error(message)

func inventory(folder: String,names: Array,guide: String) -> Dictionary:
	var files:=DirAccess.get_files_at(folder)
	check(files.size()==names.size(),"Unexpected files in "+folder)
	check(DirAccess.get_directories_at(folder).is_empty(),"Subfolder in "+folder)
	var report:={}
	names.sort()
	for name: String in names:
		var path:=folder.path_join(name)
		if not files.has(name):
			check(false,"Missing "+path)
			continue
		var plate:=Image.load_from_file(path)
		if plate==null or plate.is_empty():
			check(false,"Decode failed at "+path)
			continue
		var size:=[plate.get_width(),plate.get_height()]
		var hash:=FileAccess.get_sha256(path).to_upper()
		var alpha:=plate.detect_alpha()
		if folder==ART:
			check(guide.contains("(steam/art/"+name+")") and guide.contains(hash),"Check source and attribution for "+name)
		else:
			check(size==SPEC[name],"Size mismatch "+path)
			check((alpha==Image.ALPHA_BLEND) if name in TRANSPARENT else (alpha==Image.ALPHA_NONE),"Transparency mismatch "+name)
		if name in TRANSPARENT:
			check(plate.get_pixel(0,0).a==0.0 and plate.get_used_rect().has_area(),"Invalid transparency "+name)
		report[name]={"size":size,"alpha":alpha,"sha256":hash}
	return report

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:
		printerr("Provide a graphics directory and an unused report path")
		quit(2)
		return
	var guide:=FileAccess.get_file_as_string(MANUAL)
	var originals:=inventory(ART,ORIGINALS.duplicate(),guide)
	var files:=inventory(args[0],SPEC.keys(),"")
	check(not FileAccess.file_exists(args[1]),"Report already exists")
	if errors:
		quit(1)
		return
	var report:=FileAccess.open(args[1],FileAccess.WRITE)
	if report==null:
		quit(1)
		return
	var data:={"illustrations":originals,"files":files,"layout":FileAccess.get_sha256("res://tools/art/store.gd").to_upper()}
	report.store_string(JSON.stringify(data,"  ",true,true)+"\n")
	report.flush()
	var result:=report.get_error()
	report.close()
	print("Reviewed ",files.size()," graphics from ",originals.size()," paintings. ",error_string(result))
	quit(0 if result==OK else 1)
