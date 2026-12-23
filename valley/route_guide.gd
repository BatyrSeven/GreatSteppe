extends RefCounted
## A* for a distant order. Each distance difference on the static landscape
## bounds the remaining cost from below, even with new camps in the way.
## The one-season movement mask is independent and can still be inspected.
const DATA:="res://valley/landmarks.bin"
static var policies: Array=[]
static var terrain_digest:=PackedByteArray()
var price:=PackedFloat64Array()
var parent:=PackedInt32Array()
var lower:=PackedByteArray()
var upper:=PackedByteArray()
var near_target:=0
var far_target:=0
var estimate:=PackedInt32Array()
var expanded:=0
var width:=0
var moves: Array

static func load_tables(raw: PackedByteArray,n: int) -> bool:
	var calc:=HashingContext.new()
	calc.start(HashingContext.HASH_SHA256)
	calc.update(raw)
	var digest:=calc.finish()
	if digest==terrain_digest and policies.size()==2: return true
	var stream:=FileAccess.open(DATA,FileAccess.READ)
	if not stream or stream.get_buffer(4).get_string_from_ascii()!="ALT2": return false
	if stream.get_32()!=n or stream.get_buffer(32)!=digest: return false
	var decoded: Array=[]
	for policy in 2:
		var tables: Array[PackedByteArray]=[]
		var count:=stream.get_32()
		if count<1 or count>64: return false
		for i in count:
			var size:=stream.get_32()
			if size>stream.get_length()-stream.get_position(): return false
			var page:=stream.get_buffer(size).decompress(n*n*2,FileAccess.COMPRESSION_DEFLATE)
			if page.size()!=n*n*2: return false
			tables.append(page)
		decoded.append(tables)
	policies=decoded
	terrain_digest=digest
	return true

# Prefer a beacon ahead of the destination and one behind the start. Rounding
# at either end loses less than 1/64 of a point, subtracted before queueing.
func choose(start: int,goal: int,access: bool) -> bool:
	var smallest:=100000
	var largest:=-100000
	for page: PackedByteArray in policies[int(access)]:
		var target:=page.decode_u16(goal*2)
		var diff:=target-page.decode_u16(start*2)
		if diff<smallest or (diff==smallest and target<near_target):
			lower=page
			near_target=target
			smallest=diff
		if diff>largest or (diff==largest and target<far_target):
			upper=page
			far_target=target
			largest=diff
	# From a known landmark, the reverse search has an exact lower bound.
	return largest-.08*(far_target-largest)>-smallest-.08*near_target

func search(nav: RefCounted,start: int,goal: int,initial: float) -> void:
	expanded=0
	width=nav.N
	moves=nav.STEPS
	var weights: PackedByteArray=nav.weights
	var links: Dictionary=nav.links
	var count:=weights.size()
	if price.size()!=count:
		price.resize(count)
		parent.resize(count)
		estimate.resize(count)
	var backward: bool=choose(start,goal,nav.allowed)
	if backward:
		var tmp:=start
		start=goal
		goal=tmp
		near_target=lower.decode_u16(goal*2)
		far_target=upper.decode_u16(goal*2)
	var baseline:=maxi(0,maxi(absi(lower.decode_u16(start*2)-near_target),absi(upper.decode_u16(start*2)-far_target))-1)>>3
	price.fill(INF)
	price[start]=initial
	parent[start]=-1
	var bins: Array[Array]=[[start]]
	var k:=0
	while k<bins.size() and (k+baseline)*.125<price[goal]:
		var pending: Array=bins[k]
		var index:=0
		# Consistent lower bounds keep successive keys monotone before
		# quantisation. Newly relaxed edges can share this very bucket.
		while index<pending.size():
			var i: int=pending[index]
			index+=1
			if i==goal: continue
			expanded+=1
			var portal:=links.has(i)
			for slot in (9 if portal else 8):
				var j: int
				var d: float
				if slot==8:
					j=links[i]
					if not weights[j]: continue
					d=price[i]+nav.crossing_cost(i,j)
				else:
					var delta: int=moves[slot]
					j=i+delta
					if not weights[j] or price[j]<=price[i]: continue
					if slot>=4:
						var side:=delta-signi(delta)*width
						if not weights[i+side] or not weights[j-side]: continue
					d=price[i]+(.1767766952966369 if slot>=4 else .125)*(weights[i]+weights[j])
				if d>=price[j] or d>=price[goal]: continue
				if price[j]==INF:
					estimate[j]=maxi(0,maxi(absi(lower.decode_u16(2*j)-near_target),absi(upper.decode_u16(2*j)-far_target))-1)
				price[j]=d
				parent[j]=i
				var key:=maxi(k,int(d*8.+estimate[j]*.125)-baseline)
				while bins.size()<=key: bins.append([])
				bins[key].append(j)
		pending.clear()
		k+=1
	if backward:
		if price[goal]==INF:
			price[start]=INF
			return
		# Turn only the winning chain around. Prefix costs include the
		# fractional step from the true origin to the first grid centre.
		var total:=price[goal]
		var cursor:=goal
		var previous:=-1
		while cursor!=-1:
			var next:=parent[cursor]
			parent[cursor]=previous
			price[cursor]=total-price[cursor]+initial
			previous=cursor
			cursor=next
