extends RefCounted
## Rolls survive transfers. Each row is a persistent company, even after losses.
var serial:=0

func muster(horse: int,foot: int) -> Array:
	var rows: Array=[]
	for mounted in [true,false]:
		var full:=100 if mounted else 200
		var people:=horse if mounted else foot
		while people>0:
			serial+=1
			rows.append({"id":serial,"mounted":mounted,"size_now":mini(people,full),"full":full})
			people-=full
	return rows

static func assign_rows(u: Dictionary,rows: Array) -> void:
	u.rows=rows
	u.horse=0
	u.foot=0
	for row: Dictionary in rows:
		if row.mounted: u.horse+=row.size_now
		else: u.foot+=row.size_now

static func amount(rows: Array) -> int:
	var n:=0
	for row: Dictionary in rows: n+=row.size_now
	return n

static func chosen(rows: Array,ids: Array,include: bool) -> Array:
	var result: Array=[]
	for row: Dictionary in rows:
		if ids.has(row.id)==include: result.append(row)
	return result

static func casualties(u: Dictionary,losses: int) -> void:
	# Proportional losses, with rounding remainders carried to the next row.
	var strength:=amount(u.rows)
	var survivors: Array=[]
	for row: Dictionary in u.rows:
		var old: int=row.size_now
		var fallen:=roundi(float(old)*losses/strength)
		strength-=old
		losses-=fallen
		row.size_now-=fallen
		if row.size_now>0: survivors.append(row)
	assign_rows(u,survivors)
