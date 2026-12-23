extends RefCounted
## A validated temporary file replaces the primary within the same directory.
## Never rotate a damaged primary over a good backup or overwrite a later schema.
const State=preload("res://valley/campaign_state.gd")
const Codec=preload("res://valley/save_codec.gd")
const March=State.March
const VERSION:=17
const OldPasses=preload("res://valley/previous_passes.gd")
const LIMIT:=8*1024*1024
const QUICK:=0
const AUTO_FIRST:=4
const AUTO_COUNT:=3
const FILES:=["quick","campaign-1","campaign-2","campaign-3","auto-1","auto-2","auto-3"]
const NAMES:=["Быстрое","Поход I","Поход II","Поход III","Авто I","Авто II","Авто III"]
const NEWER:="Нужна более новая версия игры"
const BROKEN:="Сохранение повреждено"
const EMPTY:="Пустая ячейка"
const BLOCKED:="Дождитесь завершения действия"
var folder:="user://campaigns"
var last_turn:=-1
var last_notice:=""

func _init(directory: String="user://campaigns") -> void:
	folder=directory

func path(slot: int) -> String:
	if slot<0 or slot>=FILES.size(): return ""
	return folder.path_join(FILES[slot]+".json")

static func digest(version: int,time: int,body: String) -> String:
	return ("%d/%d/"%[version,time]+body).sha256_text()

static func document(state: Dictionary,version: int=VERSION) -> String:
	var body:=Codec.new().write(state)
	if not body: return ""
	var now:=roundi(Time.get_unix_time_from_system()*1000.)
	return JSON.stringify({"version":version,"time":now,"check":digest(version,now,body),"body":body})

static func read_one(file: String) -> Dictionary:
	if not FileAccess.file_exists(file): return {"error":EMPTY}
	var stream:=FileAccess.open(file,FileAccess.READ)
	if not stream: return {"error":"Не удалось открыть файл"}
	var length:=stream.get_length()
	if length>LIMIT or length<=0:
		stream.close()
		return {"error":BROKEN}
	var bytes:=stream.get_buffer(length)
	stream.close()
	if bytes.size()!=length or bytes.find(0)!=-1: return {"error":BROKEN}
	var input:=JSON.new()
	var bad:={"error":BROKEN}
	if input.parse(bytes.get_string_from_utf8())!=OK or not input.data is Dictionary: return bad
	var data: Dictionary=input.data
	if not Codec.numeric(data.get("version")) or data.version!=floorf(data.version): return bad
	if data.version>VERSION: return {"error":NEWER}
	if data.version<1 or not data.get("body") is String or not data.get("check") is String: return bad
	if not Codec.numeric(data.get("time")) or data.time<=0 or data.time!=floorf(data.time): return bad
	var version:=int(data.version)
	var time:=int(data.time)
	if digest(version,time,data.body)!=data.check: return bad
	var snapshot:=Codec.new().read(data.body)
	if not snapshot: return bad
	# Each released schema retains its own test fixture and one-way upgrade.
	if version==1:
		var rivals:=March.Neighbours.new()
		rivals.start(March.Neighbours.TRADER,March.Neighbours.PROTECTOR)
		snapshot.rivals=State.take(rivals,State.NEIGHBOURS)
	if version<=2:
		if not snapshot.get("core") is Dictionary or not snapshot.core.get("season") is int: return bad
		if snapshot.core.season<0 or snapshot.core.season>State.MAX_TURN: return bad
		var court:=March.Court.new()
		court.next_spring=maxi(court.next_spring,(floori(snapshot.core.season/4.)+2)*4)
		snapshot.court=State.take(court,State.COURT)
	if version<=3:
		if not State.add_regions(snapshot): return bad
	if version<=4 and not State.add_meadows(snapshot): return bad
	if version<=5 and not State.add_patrols(snapshot): return bad
	if version<=6 and not State.add_steward(snapshot): return bad
	if version<=7 and not State.add_holds(snapshot): return bad
	if version<=8 and not State.add_grievances(snapshot): return bad
	if version<=9: snapshot.petitions=State.take(March.Petitions.new(),State.STORIES)
	if version<=10 and not State.add_ambitions(snapshot): return bad
	if version<=11:
		if not snapshot.get("centres") is Dictionary: return bad
		snapshot.centres.stockpile=0
	if version<=13:
		if not snapshot.get("core") is Dictionary or not snapshot.core.get("season") is int: return bad
		if not snapshot.get("centres") is Dictionary or not snapshot.centres.get("seasonal_gold") is int: return bad
		snapshot.centres.accounts=March.Homes.Treasury.book(snapshot.core.season,snapshot.centres.seasonal_gold)
	if version<=14:
		if not snapshot.get("centres") is Dictionary: return bad
		snapshot.centres.city_loyalty=March.Councils.ESTABLISHED
		snapshot.centres.tax_orders={}
	if version<=15:
		if not snapshot.get("leaders") is Dictionary: return bad
		snapshot.leaders.posts={}
	if version<=16 and not snapshot.has("politics"):
		snapshot.politics=State.take(March.Sovereignty.new(),State.POLITICS)
	if not State.valid(snapshot): return bad
	var adjusted:=version<=12 and adjust_positions(snapshot)
	if adjusted and not State.valid(snapshot): return bad
	return {"state":snapshot,"time":time,"version":version,"backup":false,"adjusted":adjusted}

static func on_new_road(p: Vector2) -> Vector2:
	var at:=March.Routes.cell(p)
	if not OldPasses.NEAREST.has(at): return p
	return March.Routes.center(OldPasses.NEAREST[at])

static func adjust_positions(snapshot: Dictionary) -> bool:
	var changed:=false
	for unit: Dictionary in snapshot.core.forces.values():
		var target:=on_new_road(unit.p)
		if unit.p!=target:
			unit.p=target
			if unit.id==0: snapshot.centres.camp=target
			changed=true
		var plan: Dictionary=unit.plan
		if plan and plan.p!=on_new_road(plan.p):
			plan.p=on_new_road(plan.p)
			changed=true
	var rally:=on_new_road(snapshot.centres.rally)
	if rally!=snapshot.centres.rally:
		snapshot.centres.rally=rally
		changed=true
	return changed

func find(slot: int) -> Dictionary:
	var file:=path(slot)
	if not file: return {"error":"Нет такой ячейки"}
	var primary:=read_one(file)
	if not primary.has("error") or primary.error==NEWER: return primary
	for suffix in [".bak",".tmp"]:
		var older:=read_one(file+suffix)
		if not older.has("error"):
			older.backup=true
			older.suffix=suffix
			return older
		if older.error==NEWER: return older
		if primary.error==EMPTY and older.error!=EMPTY: primary=older
	return primary

func catalogue() -> Array:
	var list: Array=[]
	for i in FILES.size():
		var entry:=find(i)
		var line:={"id":i,"title":NAMES[i],"time":entry.get("time",0),"backup":entry.get("backup",false),"error":entry.get("error","")}
		if entry.has("state"):
			var state: Dictionary=entry.state
			line.season=state.core.season
			line.state=state.politics.state
			line.office=state.politics.office
			line.gold=state.centres.gold
			line.people=0
			if not state.centres.captive: line.people+=state.centres.population[State.CAMP]
			if state.centres.owned: line.people+=state.centres.population[State.CITY]
			if state.clan.joined: line.people+=state.centres.population[State.TRIBE]
			for site: int in State.Frontier.SEATS:
				if state.lands.seats[site].attached: line.people+=state.centres.population[site]
			line.authority=state.centres.authority
		list.append(line)
	return list

func latest() -> int:
	var slot:=-1
	var time:=0
	for line: Dictionary in catalogue():
		if line.time>time:
			slot=line.id
			time=line.time
	return slot

static func write_file(file: String,content: String) -> bool:
	var stream:=FileAccess.open(file,FileAccess.WRITE)
	if stream==null: return false
	var result:=stream.store_string(content)
	stream.flush()
	var ok:=result and stream.get_error()==OK
	stream.close()
	return ok

func trouble(why: String) -> bool:
	last_notice=why
	return false

func store(slot: int,m: March,view: Dictionary={}) -> bool:
	var file:=path(slot)
	if not file: return trouble("Нет такой ячейки")
	if not State.safe(m): return trouble(BLOCKED)
	var data:=State.capture(m,view)
	if not State.valid(data): return trouble("Ошибка состояния похода. Прежняя запись сохранена.")
	var content:=document(data)
	if content.is_empty() or content.to_utf8_buffer().size()>LIMIT: return trouble("Слишком большой файл похода")
	if DirAccess.make_dir_recursive_absolute(folder)!=OK: return trouble("Нет доступа к папке сохранений")
	var before:=find(slot)
	if before.get("error","")==NEWER: return trouble(NEWER)
	var temp:=file+".tmp"
	var backup:=file+".bak"
	for prior in [backup,temp]:
		if read_one(prior).get("error","")==NEWER: return trouble(NEWER)
	if before.get("suffix","")==".tmp":
		if DirAccess.rename_absolute(temp,backup)!=OK: return trouble("Не удалось закрепить прошлую копию")
	if not write_file(temp,content): return trouble("Не удалось записать поход. Проверьте место на диске.")
	var verified:=read_one(temp)
	if verified.has("error") or verified.state!=data: return trouble("Запись не прошла проверку")
	if not before.has("error") and not before.backup:
		if DirAccess.rename_absolute(file,backup)!=OK: return trouble("Не удалось создать резервную копию")
	if DirAccess.rename_absolute(temp,file)!=OK:
		return trouble("Не удалось завершить запись. Доступна резервная копия.")
	last_notice="Сохранено   ·   "+NAMES[slot]+"   ·   "+m.date()
	return true

func resume(slot: int,m: March) -> Dictionary:
	if m.encounter or m.ending or not m.meetings.is_empty():
		return {"error":BLOCKED}
	var entry:=find(slot)
	if entry.has("error"): return entry
	if not State.restore(m,entry.state): return {"error":BROKEN}
	last_turn=m.season
	last_notice=("Восстановлено из копии" if entry.backup else "Поход загружен")+"   ·   "+m.date()
	if entry.adjusted: last_notice+="   ·   После обновления карты позиции сдвинуты на соседний проход."
	return {"view":entry.state.view,"backup":entry.backup,"notice":last_notice}

func automatic(m: March,view: Dictionary={}) -> bool:
	if last_turn==m.season: return true
	if not State.safe(m): return false
	var slot:=AUTO_FIRST+(m.season%AUTO_COUNT)
	if not store(slot,m,view): return false
	last_turn=m.season
	return true
