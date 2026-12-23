extends RefCounted
## Tagged JSON for passive campaign data. Handles integer keys, exact 64-bit
## counters and movement fractions without allowing native objects or scripts.
const MAX_DEPTH:=22
const MAX_ITEMS:=8192
const MAX_STRING:=8192
var invalid:=false

func reject() -> Variant:
	invalid=true
	return null

static func number_key(s: String) -> bool:
	return s.length()<=20 and s.is_valid_int() and str(s.to_int())==s

func encode(v: Variant,depth:=0) -> Variant:
	if invalid or depth>MAX_DEPTH: return reject()
	match typeof(v):
		TYPE_INT:
			if v>9007199254740991 or v< -9007199254740991: return {"~i":str(v)}
			return v
		TYPE_BOOL: return v
		TYPE_STRING_NAME,TYPE_STRING:
			if v.length()>MAX_STRING: return reject()
			return str(v)
		TYPE_FLOAT:
			if not is_finite(v): return reject()
			var bytes:=PackedByteArray()
			bytes.resize(8)
			bytes.encode_double(0,v)
			return {"~d":bytes.hex_encode()}
		TYPE_VECTOR2:
			if not v.is_finite(): return reject()
			return {"~v":[v.x,v.y]}
		TYPE_PACKED_VECTOR2_ARRAY:
			if v.size()>MAX_ITEMS: return reject()
			var pairs: Array=[]
			for point: Vector2 in v:
				if not point.is_finite(): return reject()
				pairs.append(point.x)
				pairs.append(point.y)
			return {"~p":pairs}
		TYPE_ARRAY:
			if v.size()>MAX_ITEMS: return reject()
			var result: Array=[]
			for item: Variant in v: result.append(encode(item,depth+1))
			return result
		TYPE_DICTIONARY:
			if v.size()>MAX_ITEMS: return reject()
			var result: Dictionary={}
			for k: Variant in v:
				var key:=str(k)
				if k is int: key="~"+key
				elif (not k is String and not k is StringName) or key.begins_with("~") or key.length()>128: return reject()
				result[key]=encode(v[k],depth+1)
			return result
	return reject()

static func numeric(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(v) and absf(v)<=9007199254740991.

func decode(v: Variant,depth:=0) -> Variant:
	if invalid or depth>MAX_DEPTH: return reject()
	match typeof(v):
		TYPE_INT,TYPE_FLOAT:
			if not numeric(v) or floorf(v)!=v: return reject()
			return int(v)
		TYPE_STRING:
			if v.length()>MAX_STRING: return reject()
			return v
		TYPE_BOOL: return v
		TYPE_ARRAY:
			if v.size()>MAX_ITEMS: return reject()
			var result: Array=[]
			for item: Variant in v: result.append(decode(item,depth+1))
			return result
		TYPE_DICTIONARY:
			if v.size()>MAX_ITEMS: return reject()
			if v.size()==1:
				var tag: String=v.keys()[0]
				var data: Variant=v[tag]
				match tag:
					"~i":
						if not data is String or not number_key(data): return reject()
						return data.to_int()
					"~d":
						if not data is String or data.length()!=16 or data.begins_with("+") or data.begins_with("-") or not data.is_valid_hex_number(false): return reject()
						var bytes: PackedByteArray=data.hex_decode()
						if bytes.size()!=8: return reject()
						var value:=bytes.decode_double(0)
						if not is_finite(value): return reject()
						return value
					"~v","~p":
						if not data is Array or data.size()>2*MAX_ITEMS or data.size()%2: return reject()
						if tag=="~v" and data.size()!=2: return reject()
						var points:=PackedVector2Array()
						for i in range(0,data.size(),2):
							if not numeric(data[i]) or not numeric(data[i+1]): return reject()
							points.append(Vector2(data[i],data[i+1]))
						if tag=="~v": return points[0]
						return points
			var result: Dictionary={}
			for key: String in v:
				if key.length()>128: return reject()
				if key.begins_with("~"):
					var id:=key.substr(1)
					if not number_key(id): return reject()
					result[id.to_int()]=decode(v[key],depth+1)
				else: result[key]=decode(v[key],depth+1)
			return result
	return reject()

func write(data: Dictionary) -> String:
	invalid=false
	var packed: Variant=encode(data)
	return "" if invalid else JSON.stringify(packed,"",false,true)

func read(source: String) -> Dictionary:
	invalid=false
	var json:=JSON.new()
	if json.parse(source)!=OK or not json.data is Dictionary: return {}
	var decoded: Variant=decode(json.data)
	if invalid or not decoded is Dictionary: return {}
	return decoded
