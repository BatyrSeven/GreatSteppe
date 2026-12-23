extends SceneTree
const Settings=preload("res://valley/preferences.gd")
const Archives=Settings.Archives
var checks:=0
var errors:=0
var folder:="user://test-options-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
var pref:=Settings.new(folder)

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(why)

func _initialize() -> void:
	pref.restore(false)
	expect(pref.data.Mix==0,"Respect the previous sound switch on first launch")
	pref.restore()
	expect(pref.data==Settings.defaults() and pref.message=="","Clean installation")
	validate()
	input()
	storage()
	outputs()
	faces()
	catalog_marks()
	cleanup()
	print("Settings: %d checks, %d failed"%[checks,errors])
	quit(1 if errors else 0)

func faces() -> void:
	const Type=preload("res://valley/typefaces.gd")
	# Check the font bytes returned by Godot itself in both the source project
	# and release pack, independently of the import cache integrity checks.
	const ORIGINALS:={
		"PT_Serif-Web-Bold.ttf":"038ba7336bd7ea14f12ad155bed51a4345cac5153275d521dec3ba04021c526e",
		"PT_Serif-Web-Regular.ttf":"a4951fade06ff8f09b7673aa81ffb65a8cd409e24d3289a6dc670bc4dda2557a",
		"PT_Sans-Web-Bold.ttf":"3128bd5ecf01816e59a23d54c57a7a6b14615b07db53ff277c77376010265b05",
		"PT_Sans-Web-Regular.ttf":"9cc831490532009bae2b3ce0d39c62adfc889060beb421593bfd9d2396d0f10a",
		"SteppeMarks.ttf":"70b14509043ef3f6bedb59c31b967cb0489510601af219e445294e9d3eda8723"}
	const WORDS:="АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯӘҒҚҢӨҰҮҺІABCDEFGHIJKLMNOPQRSTUVWXYZ"
	const KEYS:="0123456789«±·»× –—…‹›№→−≈■●✓ :,.?!/()[]%+-"
	for face: FontFile in [Type.MARKS,Type.SERIF,Type.BOLD,Type.SANS,Type.STRONG]:
		var path:=face.resource_path.get_file()
		var hash:=HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(face.data)
		var key:=hash.finish().hex_encode()
		print("Typeface ",path," ",face.data.size()," bytes ",key)
		expect(key==ORIGINALS.get(path,""),"Font file differs "+path)
		expect(not face.allow_system_fallback,"Depends on the operating system "+path)
		if face==Type.MARKS:
			for mark in "  →■●✓": expect(face.has_char(mark.unicode_at(0)),"Missing sign "+mark)
			continue
		expect(face.fallbacks==[Type.MARKS],"Unexpected fallback "+path)
		for c in WORDS+WORDS.to_lower()+KEYS:
			expect(face.has_char(c.unicode_at(0)),path+" missing "+c)
		var thin:=face.get_string_size(" ",HORIZONTAL_ALIGNMENT_LEFT,-1,32).x
		var normal:=face.get_string_size(" ",HORIZONTAL_ALIGNMENT_LEFT,-1,32).x
		expect(thin>0 and thin<normal,"Thin digit spacing "+path)

func catalog_marks() -> void:
	# A late-game message or rare symbol might not be in a screenshot.
	# The catalog stays outside the pack and uses one JSON-quoted msgid per line.
	const Type=preload("res://valley/typefaces.gd")
	var filename:=OS.get_environment("GREAT_STEPPE_QA_CATALOG")
	if filename.is_empty(): filename="res://docs/localization/GreatSteppe.pot"
	var catalog:=FileAccess.get_file_as_string(filename)
	var printed: Dictionary={}
	var lines:=0
	for line in catalog.split("\n",false):
		if not line.begins_with("msgid "): continue
		var key: Variant=JSON.parse_string(line.substr(6))
		if not key is String:
			expect(false,"Malformed msgid in the language template")
			return
		if key.is_empty(): continue
		lines+=1
		for c in key:
			var code: int=c.unicode_at(0)
			if code>=32: printed[code]=true
	expect(lines>0 and printed.size()>0,"Missing Russian source catalog")
	for face: FontFile in [Type.SERIF,Type.BOLD,Type.SANS,Type.STRONG]:
		for code: int in printed:
			expect(face.has_char(code),"Missing U+%04X in %s"%[code,face.resource_path.get_file()])
	print("Coverage ",lines," messages, ",printed.size()," distinct characters on all four text faces")

func cleanup() -> void:
	for suffix: String in ["",".bak",".tmp"]:
		var path:=pref.path()+suffix
		if FileAccess.file_exists(path):
			expect(DirAccess.remove_absolute(path)==OK,"Clean up isolated settings")
	if DirAccess.dir_exists_absolute(folder):
		expect(DirAccess.remove_absolute(folder)==OK,"Clean up isolated directory")

func validate() -> void:
	var original:=Settings.defaults()
	expect(Settings.validated(original)==original,"Valid defaults")
	for name: String in Settings.FIELDS:
		var spec: Variant=Settings.FIELDS[name]
		var test:=original.duplicate(true)
		if spec is Array:
			for value: Variant in [spec[1],spec[2]]:
				test[name]=float(value)
				var clean:=Settings.validated(test)
				test[name]=value
				expect(clean==test and clean[name] is int,"Boundary "+name)
			for value: Variant in [spec[1]-1,spec[2]+1,spec[1]+.3,true,NAN,INF,{},[],"0",null]:
				test[name]=value
				expect(Settings.validated(test).is_empty(),"Invalid option "+name)
		else:
			test[name]=not test[name]
			expect(Settings.validated(test)==test,"Switch "+name)
			for value: Variant in [0,1,"true",{},[],null]:
				test[name]=value
				expect(Settings.validated(test).is_empty(),"Invalid flag "+name)
		test.erase(name)
		expect(Settings.validated(test).is_empty(),"Missing option "+name)
	for bad: Variant in [[],{},0,"",null]:
		var test:=original.duplicate(true)
		test.bindings=bad
		expect(Settings.validated(test).is_empty(),"Missing bindings")
	for key: Variant in [KEY_ESCAPE,KEY_CTRL,KEY_ALT,KEY_META,KEY_ENTER,KEY_TAB,KEY_SHIFT,KEY_F5,KEY_NONE,KEY_PAGEUP,-1,1e15,null,"F4",KEY_A+.5]:
		var test:=original.duplicate(true)
		test.bindings.season=key
		expect(Settings.validated(test).is_empty(),"Reject reserved or invalid keys")
	expect(Settings.validated(original)==original,"No mutation during validation")

func input() -> void:
	var event:=InputEventKey.new()
	event.pressed=true
	var draft:=pref.data.duplicate(true)
	for name: String in Settings.COMMANDS:
		event.physical_keycode=draft.bindings[name]
		expect(pref.command(event)==event.physical_keycode,"Physical position "+name)
		var old:=event.physical_keycode
		event.physical_keycode=KEY_NONE
		event.keycode=old
		expect(pref.command(event)==old,"Fallback "+name)
		expect(Settings.rebind(draft,name,old),"Current binding "+name)
		expect(Settings.rebind(draft,name,KEY_X),"Use free binding "+name)
		expect(Settings.rebind(draft,name,old),"Restore "+name)
		expect(not Settings.rebind(draft,name,KEY_ESCAPE),"Escape always returns "+name)
	expect(not Settings.rebind(draft,"season",KEY_A) and draft==pref.data,"Reject conflict")
	expect(Settings.rebind(draft,"season",KEY_A,true) and draft.bindings.left==KEY_T,"Confirmed swap with a camera key")
	expect(Settings.rebind(draft,"income",KEY_F11,true),"Swap F3 and F11")
	expect(Settings.rebind(draft,"skip",KEY_X),"Change Space")
	pref.data=draft
	pref.use_keyboard()
	for command: String in Settings.STEER:
		var events:=InputMap.action_get_events(Settings.STEER[command])
		expect(events.size()==1 and events[0].physical_keycode==draft.bindings[command],"Apply "+command)
	event.keycode=KEY_T
	event.physical_keycode=KEY_A
	expect(pref.command(event)==KEY_T,"Physical priority")
	event.alt_pressed=true
	expect(pref.command(event)==KEY_NONE,"Ignore system shortcut")
	event.alt_pressed=false
	event.physical_keycode=KEY_SPACE
	expect(pref.command(event)==KEY_NONE,"Released key does not still skip")
	expect(pref.hint("F3   /   F11  T   ·   A, Пробел  F13  T1")=="F11   /   F3  A   ·   T, X  F13  T1","Translate shortcuts once")
	pref.data=Settings.defaults()
	pref.use_keyboard()
	expect(pref.hint("F3 T")=="F3 T","Restore original captions")

func storage() -> void:
	var file:=pref.path()
	var initial:=pref.data.duplicate(true)
	var trial:=initial.duplicate(true)
	trial.Music=23
	trial.mode=2
	trial.resolution=7
	trial.invert_zoom=true
	Settings.rebind(trial,"season",KEY_Z)
	expect(pref.accept(initial) and pref.accept(trial),"Persist changes")
	var restored:=Settings.new(folder)
	restored.restore()
	expect(restored.data==trial and restored.message.is_empty(),"Reload exact values")
	trial.Music=0
	expect(pref.data==restored.data and pref.data.Music==23,"Draft remains separate")
	trial.mode=17
	expect(not pref.accept(trial) and pref.data==restored.data,"Invalid preview leaves settings unchanged")
	var valid:=FileAccess.get_file_as_string(file)
	expect(Settings.read_profile(file+".bak").profile==initial,"Keep one backup")
	var altered: Dictionary=JSON.parse_string(valid)
	altered.profile.Music=100
	for content: String in ["","[]","{","{}".repeat(Settings.LIMIT),JSON.stringify(altered)]:
		expect(Archives.write_file(file,content),"Damage only QA file")
		restored.restore()
		expect(restored.data==initial and restored.message.contains("копии"),"Use valid backup")
	expect(restored.accept(pref.data) and Settings.read_profile(file+".bak").profile==initial,"Keep good backup on repair")
	expect(DirAccess.remove_absolute(file+".bak")==OK and DirAccess.rename_absolute(file,file+".tmp")==OK,"Interrupted first save")
	restored.restore()
	expect(restored.data==pref.data and restored.message.contains("копии"),"Recover from validated staging copy")
	expect(restored.accept(initial) and Settings.read_profile(file+".bak").profile==pref.data,"Protect staged copy")
	var later:=JSON.stringify({"version":Settings.VERSION+1})
	for suffix: String in ["",".bak",".tmp"]:
		var name:=file+suffix
		expect(Archives.write_file(name,later),"Create future profile")
		restored.restore()
		expect(restored.locked and not restored.accept(initial) and FileAccess.get_file_as_string(name)==later,"Do not replace newer settings")
		expect(DirAccess.remove_absolute(name)==OK,"Remove future QA file")
	expect(Archives.write_file(file,"oops"),"Simulate a failed write")
	restored.restore()
	expect(not restored.locked and restored.data==initial and not restored.message.is_empty(),"Recover defaults without a backup")
	var blocked:=Settings.new(file)
	expect(not blocked.accept(initial) and FileAccess.get_file_as_string(file)=="oops","Refuse a file instead of a directory")

func outputs() -> void:
	var display:=preload("res://valley/presentation.gd").new()
	var profile:=Settings.defaults()
	for screen: Vector2i in [Vector2i(1280,680),Vector2i(1366,728),Vector2i(1920,1040),Vector2i(2560,1040),Vector2i(3840,2100)]:
		for resolution: Vector2i in Settings.RESOLUTIONS:
			var dims:=display.fit(screen,resolution)
			expect(dims.x>=960 and dims.y>=560 and dims.x+20<=screen.x and dims.y+52<=screen.y,"Safe frame "+str(screen)+str(resolution))
			if resolution.x>0 and resolution.x+20<=screen.x and resolution.y+52<=screen.y:
				expect(dims==resolution,"Unchanged resolution within work area")
	var options:=profile.duplicate(true)
	options.resolution=5
	expect(display.changed(profile,options),"Window resolution requires trial")
	options.mode=2
	expect(display.changed(profile,options),"Fullscreen requires trial")
	profile.mode=2
	expect(not display.changed(profile,options),"Ignore resolution when fullscreen")
	for name: String in Settings.LEVELS:
		var bus:=AudioServer.get_bus_index(name)
		var base:=float(Settings.LEVELS[name])
		expect(bus>0 and is_equal_approx(AudioServer.get_bus_volume_db(bus),base),"Authored trim "+name)
		profile[name]=50
		display.audio(profile,true)
		expect(is_equal_approx(AudioServer.get_bus_volume_db(bus),base-12.0412),"Half slider "+name)
		profile[name]=0
		display.audio(profile)
		display.mix(.01)
		expect(not AudioServer.is_bus_mute(bus) and display.changing,"Fade to mute "+name)
		display.mix(.1)
		expect(AudioServer.is_bus_mute(bus),"Mute "+name)
		profile[name]=100
		display.audio(profile,true)
		expect(not AudioServer.is_bus_mute(bus) and is_equal_approx(AudioServer.get_bus_volume_db(bus),base),"Unmute "+name)
	profile.background=false
	display.audio(profile,true)
	display.focus(false)
	display.mix(.1)
	expect(AudioServer.is_bus_mute(1) and not AudioServer.is_bus_mute(0),"Focus mute affects game mix only")
	display.focus(true)
	display.mix(.1)
	expect(not AudioServer.is_bus_mute(1) and not display.changing,"Foreground resumes")
