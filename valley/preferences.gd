extends RefCounted
## Game settings are independent from campaigns. Only an accepted profile is
## ever persisted. Draft controls, volume previews and trial window modes
## can all be discarded together.
const Archives=preload("res://valley/archives.gd")
const VERSION:=1
const FILENAME:="settings.json"
const LIMIT:=65536
const FUTURE:="Эти настройки сохранены в более новой версии игры."
const INVALID:="Не удалось прочитать настройки."
const BLANK:="Нет файла настроек"
const SAVE_ERROR:="Не удалось сохранить настройки. Проверьте доступ к папке игры."
const RESOLUTIONS:=[Vector2i.ZERO,Vector2i(1280,720),Vector2i(1360,803),
	Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1080),
	Vector2i(2560,1440),Vector2i(3440,1440),Vector2i(3840,2160)]
const CAPS:=[0,30,60,75,90,120,144,165,240]
const LEVELS:={"Mix":0.,"Music":0.,"Ambience":0.,"SFX":-3.,"UI":-5.}
const TARGETS:={"Mix":"Общая громкость","Music":"Музыка","Ambience":"Окружение","SFX":"Действия и сражения","UI":"Интерфейс"}
const FIELDS:={
	"mode":[0,0,2],"resolution":[0,0,8],"vsync":true,"fps":[0,0,8],
	"shadows":[2,0,2],"antialias":[1,0,3],
	"Mix":[100,0,100],"Music":[100,0,100],"Ambience":[100,0,100],"SFX":[100,0,100],"UI":[100,0,100],
	"background":true,"pan":[100,40,200],"turn":[100,40,200],"zoom":[100,40,200],
	"invert_zoom":false,"invert_tilt":false,"calm":false,"fast_turns":false
}
# Columns contain the original command key and the player-facing description.
# Only physical key positions are saved. This remains usable after a change
# between Cyrillic and Latin keyboard layouts.
const COMMANDS:={
	"left":[KEY_A,"Камера влево"],"right":[KEY_D,"Камера вправо"],
	"up":[KEY_W,"Камера вперёд"],"down":[KEY_S,"Камера назад"],
	"near":[KEY_1,"Вблизи"],"valley":[KEY_2,"Долина"],
	"region":[KEY_3,"Регион"],"overview":[KEY_4,"Обзор"],
	"home":[KEY_HOME,"К началу карты"],"north":[KEY_N,"Север вверх"],
	"layers":[KEY_M,"Вид карты"],"borders":[KEY_G,"Границы"],
	"road":[KEY_P,"Шёлковый путь"],"names":[KEY_L,"Названия мест"],
	"hud":[KEY_H,"Скрыть панели"],"screen":[KEY_F11,"Полный экран"],
	"army":[KEY_Q,"Следующее войско"],"season":[KEY_T,"Выбрать завершение сезона"],
	"skip":[KEY_SPACE,"Пропуск показа и караван"],"book":[KEY_B,"Летопись"],
	"goals":[KEY_J,"Цели похода"],"pasture":[KEY_V,"Земли для выпаса"],
	"help":[KEY_F1,"Справка"],"diplomacy":[KEY_F2,"Дипломатия"],
	"income":[KEY_F3,"Хозяйство"],"court":[KEY_F4,"Совет и полномочия"],
	"lands":[KEY_F6,"Мои земли"],"trade":[KEY_F7,"Торговля"],
	"stories":[KEY_F8,"Просители"],"save":[KEY_F5,"Быстрая запись"],
	"load":[KEY_F9,"Быстрая загрузка"]
}
const STEER:={"left":"valley_west","right":"valley_east","up":"valley_north","down":"valley_south"}
var folder:="user://"
var data:=defaults()
var message:=""
var locked:=false
var cues: Dictionary={}
var prompt: RegEx

func _init(directory: String="user://") -> void:
	folder=directory

static func defaults() -> Dictionary:
	var profile:={"bindings":{}}
	for name: String in FIELDS:
		var spec: Variant=FIELDS[name]
		profile[name]=spec if spec is bool else spec[0]
	for name: String in COMMANDS: profile.bindings[name]=COMMANDS[name][0]
	return profile

static func allowed(key: int) -> bool:
	return (key>=KEY_A and key<=KEY_Z) or (key>=KEY_0 and key<=KEY_9) or \
		(key>=KEY_F1 and key<=KEY_F12) or key in [KEY_SPACE,KEY_HOME,KEY_END,
			KEY_INSERT,KEY_DELETE,KEY_MINUS,KEY_EQUAL,KEY_BRACKETLEFT,KEY_BRACKETRIGHT,
			KEY_COMMA,KEY_PERIOD,KEY_SLASH,KEY_SEMICOLON,KEY_APOSTROPHE]

static func whole(n: Variant) -> bool:
	return (n is float or n is int) and is_finite(n) and n==floorf(n) and absf(n)<2147483648.

static func validated(raw: Variant) -> Dictionary:
	if not raw is Dictionary or raw.size()!=FIELDS.size()+1: return {}
	var out:={"bindings":{}}
	for name: String in FIELDS:
		var value: Variant=raw.get(name)
		var spec: Variant=FIELDS[name]
		if spec is bool:
			if not value is bool: return {}
			out[name]=value
		else:
			if not whole(value) or value<spec[1] or value>spec[2]: return {}
			out[name]=int(value)
	var keys: Variant=raw.get("bindings")
	if not keys is Dictionary or keys.size()!=COMMANDS.size(): return {}
	var assigned: Dictionary={}
	for name: String in COMMANDS:
		var code: Variant=keys.get(name)
		if not whole(code) or not allowed(int(code)) or assigned.has(int(code)): return {}
		assigned[int(code)]=true
		out.bindings[name]=int(code)
	return out

static func rebind(draft: Dictionary,name: String,code: int,swap:=false) -> bool:
	if not COMMANDS.has(name) or not allowed(code): return false
	var b: Dictionary=draft.bindings
	var other: Variant=b.find_key(code)
	if other!=null and other!=name:
		if not swap: return false
		b[other]=b[name]
	b[name]=code
	return true

func path() -> String:
	return folder.path_join(FILENAME)

static func read_profile(file: String) -> Dictionary:
	if not FileAccess.file_exists(file): return {"error":BLANK}
	var stream:=FileAccess.open(file,FileAccess.READ)
	if not stream: return {"error":INVALID}
	var size:=stream.get_length()
	if size<=0 or size>LIMIT: return {"error":INVALID}
	var bytes:=stream.get_buffer(size)
	stream.close()
	if bytes.size()!=size or bytes.find(0)!=-1: return {"error":INVALID}
	var json:=JSON.new()
	if json.parse(bytes.get_string_from_utf8())!=OK or not json.data is Dictionary: return {"error":INVALID}
	var document: Dictionary=json.data
	if not whole(document.get("version")): return {"error":INVALID}
	if document.version>VERSION: return {"error":FUTURE}
	if document.version!=VERSION or not document.get("check") is String: return {"error":INVALID}
	var profile:=validated(document.get("profile"))
	if profile.is_empty() or JSON.stringify(profile).sha256_text()!=document.get("check"): return {"error":INVALID}
	return {"profile":profile}

func restore(legacy_sound:=true) -> void:
	message=""
	locked=false
	data=defaults()
	if not legacy_sound: data.Mix=0
	var used:=false
	for suffix in ["",".bak",".tmp"]:
		var snapshot:=read_profile(path()+suffix)
		if snapshot.get("error")==FUTURE:
			locked=true
			message=FUTURE
			return
		if used or snapshot.get("error")==BLANK: continue
		if snapshot.has("profile"):
			data=snapshot.profile
			if suffix: message="Настройки восстановлены из копии."
			used=true
		else: message=INVALID+" Выбраны стандартные значения."

func accept(draft: Dictionary) -> bool:
	var profile:=validated(draft)
	if profile.is_empty():
		message=INVALID
		return false
	var file:=path()
	var tmp:=file+".tmp"
	var backup:=file+".bak"
	message=SAVE_ERROR
	var previous:=read_profile(file)
	var copy:=read_profile(backup)
	var pending:=read_profile(tmp)
	for state: Dictionary in [previous,copy,pending]:
		if state.get("error")==FUTURE:
			locked=true
			message=FUTURE
			return false
	if DirAccess.make_dir_recursive_absolute(folder)!=OK: return false
	if pending.has("profile") and not previous.has("profile") and not copy.has("profile"):
		if DirAccess.rename_absolute(tmp,backup)!=OK: return false
	var content:=JSON.stringify({"version":VERSION,"profile":profile,"check":JSON.stringify(profile).sha256_text()},"\t")
	if not Archives.write_file(tmp,content) or read_profile(tmp).get("profile")!=profile: return false
	if previous.has("profile") and DirAccess.rename_absolute(file,backup)!=OK: return false
	if DirAccess.rename_absolute(tmp,file)!=OK: return false
	data=profile
	message=""
	locked=false
	return true

static func key_name(code: Key) -> String:
	if code>=32 and code<=126 and code!=KEY_SPACE: return String.chr(code)
	match code:
		KEY_SPACE: return "Пробел"
		KEY_INSERT: return "Ins"
		KEY_DELETE: return "Del"
	return OS.get_keycode_string(code)

func key_for(name: String) -> String:
	return key_name(data.bindings[name])

func command(event: InputEventKey) -> Key:
	var physical:=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
	if physical in [KEY_ESCAPE,KEY_PAGEUP,KEY_PAGEDOWN,KEY_SHIFT]: return physical
	if event.alt_pressed or event.ctrl_pressed or event.meta_pressed: return KEY_NONE
	var name: Variant=data.bindings.find_key(physical)
	return COMMANDS[name][0] if name!=null else KEY_NONE

func use_keyboard() -> void:
	for key: String in STEER:
		var action: StringName=STEER[key]
		Input.action_release(action)
		InputMap.action_erase_events(action)
		var event:=InputEventKey.new()
		event.physical_keycode=data.bindings[key]
		InputMap.action_add_event(action,event)
	cues.clear()
	for name: String in COMMANDS:
		if data.bindings[name]!=COMMANDS[name][0]:
			cues[key_name(COMMANDS[name][0])]=key_for(name)
	if not cues.is_empty() and not prompt:
		prompt=RegEx.create_from_string("(?<![A-Za-z0-9_])(F[1-9]|F11|Home|Пробел|[A-Z])(?![A-Za-z0-9_])")

func hint(caption: String) -> String:
	if not caption or cues.is_empty(): return caption
	var text:=caption
	# Substitute from the original string exactly once, even when two
	# actions trade places. Digits are rendered explicitly by the HUD.
	var hits:=prompt.search_all(caption)
	hits.reverse()
	for hit in hits:
		var key:=hit.get_string()
		if cues.has(key):
			text=text.left(hit.get_start())+cues[key]+text.substr(hit.get_end())
	return text
