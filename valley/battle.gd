extends RefCounted
## A contact is a snapshot. Forecasts never write to either live formation.
const Commanders=preload("res://valley/commanders.gd")
const Squads=preload("res://valley/squads.gd")
enum { BALANCED, AGGRESSIVE, DEFENSIVE }
const NAMES:=["Сбалансированная","Агрессивная","Защитная"]
const POWER:=[100,120,85]
const RISK:=[100,125,75]
var duel: Commanders.Duel
var region:=-1
var ward:=-1
var rescue:=-1
var stronghold:=false
var actor: int
var enemy: int
const KIN:=-2
var kin: bool
var siege: bool
var high: bool
var incoming:=false
var at_home:=false
var ours: Dictionary
var theirs: Dictionary
var withdrawal:=PackedVector2Array()
var rout:=PackedVector2Array()
var result: Dictionary={}
var title: String:
	get:
		if ward>=0: return "Оборона. "+ours.title
		if rescue>=0: return "Освобождение. "+preload("res://valley/occupation.gd").title(rescue)
		if region>=0:
			var place: String=preload("res://valley/geography.gd").info[region].title
			return ("Бой за кочевье. " if kin else "Штурм. ")+place
		if incoming: return "Оборона ставки" if at_home else ("Защита обоза" if actor==0 else "Нападение дозора")
		return "Бой за кочевье Бозтау" if kin else "Штурм Аккалы" if siege else ("Защита обоза" if actor==0 else "Встреча с дозором")
var can_leave: bool:
	get: return kin or siege or not withdrawal.is_empty()

func _init(unit: Dictionary,opponent: int,rows: Array,mountain: bool,commander: Dictionary={},rival: Dictionary={}) -> void:
	actor=unit.id
	enemy=opponent
	kin=enemy==KIN
	siege=enemy==-1
	high=mountain
	ours=formation(unit.rows,commander.get("army","Охрана Орды" if actor==0 else "Войско хана"),commander)
	theirs=formation(rows,"Охрана Бозтау" if kin else "Гарнизон Аккалы" if siege else "Дозор Аккалы",rival)

static func formation(rows: Array,title_text: String,commander: Dictionary) -> Dictionary:
	var side:={"commander":commander.duplicate(true),"title":title_text,"full":0,"count":Squads.amount(rows)}
	Squads.assign_rows(side,rows.duplicate(true))
	for row: Dictionary in rows: side.full+=row.full
	return side

static func defence(highland: bool,walls: bool) -> int:
	return 135 if highland else (125 if walls else 100)

func forecast(tactic: int) -> Dictionary:
	# Compare in hundredths. A rounding tie in the UI cannot decide the battle.
	var attack:=Commanders.strength(ours,POWER[tactic],siege or rescue>=0)
	var multiplier:=defence(high,siege or stronghold)
	var defend: int=theirs.count*(100 if incoming else multiplier)
	if incoming: attack=roundi(attack*multiplier/100.)
	if duel and duel.morale:
		attack=roundi(attack*(100+duel.morale)/100.)
		defend=roundi(defend*(100-duel.morale)/100.)
	var won: bool=attack>defend or (incoming and attack==defend and ours.count>0)
	var risk: int=RISK[tactic]
	var exposure: int=risk*(100-Commanders.saved(ours.commander))
	var own_loss:=ceili(defend*45*exposure/100000000.*(100./multiplier if incoming else 1.)) if won else ceili(ours.count*60*exposure/1000000.)
	var enemy_loss:=ceili(theirs.count*.60) if won else ceili(attack*.45/(100 if incoming else multiplier))
	var a:=account(ours,own_loss,won,actor!=0 and not withdrawal.is_empty())
	var b:=account(theirs,enemy_loss,not won,not rout.is_empty())
	return {"won":won,"tactic":tactic,"attack":attack,"defence":defend,"ours":a,"theirs":b,
		"gold":floori((b.dead+b.captured)/20.) if won else 0}

static func account(side: Dictionary,loss: int,victory: bool,escape: bool) -> Dictionary:
	var before: int=side.count
	loss=clampi(loss,0,maxi(0,before-int(victory)))
	var dead:=loss if victory else roundi(loss*2./3.)
	if not victory and not escape: loss=before
	var left:=before-loss
	var report:={"count":before,"dead":dead,"captured":loss-dead,
		"retreated":0 if victory else left,"held":left if victory else 0,"rows":[],"survivors":[]}
	# Allocate losses proportionally, then divide them into dead and captured.
	# Carry both remainders forward so every company and both totals reconcile.
	for row: Dictionary in side.rows:
		var n: int=row.size_now
		var gone:=roundi(float(n)*loss/before)
		var killed:=roundi(float(gone)*dead/loss) if loss else 0
		before-=n
		loss-=gone
		dead-=killed
		report.rows.append({"id":row.id,"mounted":row.mounted,"count":n,"dead":killed,
			"captured":gone-killed,"retreated":0 if victory else n-gone,"held":n-gone if victory else 0})
		if n>gone:
			var survivor:=row.duplicate()
			survivor.size_now=n-gone
			report.survivors.append(survivor)
	return report

static func summary(side: Dictionary) -> String:
	return "%d всего, погибли %d, в плену %d, отступили %d, в строю %d."%[
		side.count,side.dead,side.captured,side.retreated,side.held]

func journal() -> String:
	var outcome: String="Победа" if result.won else "Поражение"
	var line:="%s. %s %s. %s тактика."%[outcome,result.effect,title,NAMES[result.tactic]]
	line+="\n%s (%s) — %s\n%s (%s) — %s"%[ours.title,ours.commander.name,summary(result.ours),theirs.title,theirs.commander.name,summary(result.theirs)]
	line+="\nАвторитет %+d."%result.authority
	if result.gold: line+=" Трофеи +%d золота."%result.gold
	if result.gain: line+="\n"+Commanders.progress(result.gain)
	return line
