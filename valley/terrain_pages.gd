extends RefCounted
## Decode only local bytes here. Scene nodes, resources and the graphics
## driver stay on the main thread. A page set belongs to one launch.
const DATA:="res://valley/shu.bin"
const MARKS:="res://valley/road_marks.bin"
const STEPS:=3072
const HALF:=592.
const CHANNEL:=(STEPS+1)*(STEPS+1)*4
var elevation: PackedByteArray
var biomes: PackedByteArray
var routes: PackedByteArray
var grain: PackedByteArray
var navigation: PackedByteArray
var road: PackedVector2Array
var dots: PackedByteArray

static func block(file: FileAccess,expected: int=0) -> PackedByteArray:
	if file.get_length()-file.get_position()<8: return PackedByteArray()
	var bytes:=file.get_32()
	var size:=file.get_32()
	if expected>0 and expected!=bytes: return PackedByteArray()
	if bytes<1 or bytes>64*1024*1024 or size<1 or size>file.get_length()-file.get_position():
		return PackedByteArray()
	return file.get_buffer(size).decompress(bytes,FileAccess.COMPRESSION_DEFLATE)

static func points(file: FileAccess) -> PackedVector2Array:
	var v:=PackedVector2Array()
	var left:=file.get_length()-file.get_position()
	if left<16 or left%8 or left>1024*1024: return v
	while file.get_position()<file.get_length():
		var point:=Vector2(file.get_float(),file.get_float())
		if not point.is_finite(): return PackedVector2Array()
		v.append(point)
	return v

func read(path: String=DATA,marks: String=MARKS) -> bool:
	var file:=FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()<12 or file.get_buffer(4).get_string_from_ascii()!="SHU5": return false
	if file.get_32()!=STEPS or file.get_float()!=HALF: return false
	elevation=block(file,CHANNEL)
	biomes=block(file,CHANNEL)
	routes=block(file,CHANNEL)
	grain=block(file,4194304)
	navigation=block(file)
	if elevation.size()!=CHANNEL or biomes.size()!=CHANNEL or routes.size()!=CHANNEL: return false
	if grain.size()!=4194304 or navigation.is_empty(): return false
	road=points(file)
	if road.is_empty(): return false
	var f:=FileAccess.open(marks,FileAccess.READ)
	if not f or f.get_length()<48 or f.get_buffer(4).get_string_from_ascii()!="DOT3" or f.get_32()<1: return false
	var digest:=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	digest.update(routes)
	if f.get_buffer(32)!=digest.finish(): return false
	dots=block(f,1024*768*4)
	return dots.size()==1024*768*4 and f.get_position()==f.get_length()
