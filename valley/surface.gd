extends RefCounted
## The mesh, map cursor and scattering sample the same metre grid.
const DATA := "res://valley/shu.bin"
const CHUNK := 128
var steps: int
var half: float
var navigation: PackedByteArray
var sites: Array
var trail:=Curve2D.new()
var height: PackedFloat32Array
var biomes: PackedByteArray
var routes: PackedByteArray
var land := ShaderMaterial.new()
var stream := ShaderMaterial.new()
var detail: Texture2D

static func _read(file: FileAccess) -> PackedByteArray:
	var bytes := file.get_32()
	var size := file.get_32()
	return file.get_buffer(size).decompress(bytes,FileAccess.COMPRESSION_DEFLATE)

static func _texture(data: PackedByteArray, size: int, format: Image.Format, mip: bool) -> ImageTexture:
	var img := Image.create_from_data(size,size,false,format,data)
	if mip: img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# Simulations can read the same commercial route without creating textures.
static func trade_route(file: FileAccess=null) -> Curve2D:
	var route:=Curve2D.new()
	if not file:
		file=FileAccess.open(DATA,FileAccess.READ)
		if not file or file.get_buffer(4).get_string_from_ascii()!="SHU4": return route
		file.seek(12)
		for i in 5:
			file.get_32()
			var compressed:=file.get_32()
			file.seek(file.get_position()+compressed)
	while file.get_position()+8<=file.get_length():
		route.add_point(Vector2(file.get_float(),file.get_float()))
	route.bake_interval=.12
	return route

func load_fields() -> bool:
	var file := FileAccess.open(DATA,FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii() != "SHU4": return false
	steps=file.get_32()
	half=file.get_float()
	var raw := _read(file)
	biomes=_read(file)
	routes=_read(file)
	var grain:=_read(file)
	navigation=_read(file)
	if navigation.size()!=289*289: return false
	var bytes: int=(steps+1)*(steps+1)*4
	if raw.size()!=bytes or routes.size()!=bytes or biomes.size()!=bytes or grain.size()!=4194304: return false
	height=raw.to_float32_array()
	sites=JSON.parse_string(FileAccess.get_file_as_string("res://valley/sites.json"))
	trail=trade_route(file)
	var elevation := _texture(raw,steps+1,Image.FORMAT_RF,false)
	detail=_texture(grain,1024,Image.FORMAT_RGBA8,true)
	land.shader=preload("res://valley/pasture.gdshader")
	stream.shader=preload("res://valley/river.gdshader")
	for mat: ShaderMaterial in [land,stream]:
		mat.set_shader_parameter("elevation",elevation)
		mat.set_shader_parameter("grain",detail)
		mat.set_shader_parameter("extent",half)
	land.set_shader_parameter("biome",_texture(biomes,steps+1,Image.FORMAT_RGBA8,true))
	land.set_shader_parameter("paths",_texture(routes,steps+1,Image.FORMAT_RGBA8,true))
	return true

func build(parent: Node3D) -> void:
	var surfaces: Dictionary={}
	for x in range(0,steps,CHUNK):
		for z in range(0,steps,CHUNK):
			var tile:=MeshInstance3D.new()
			var corner:=Vector2(axis(x),axis(z))
			var span:=Vector2(axis(x+CHUNK),axis(z+CHUNK))-corner
			if not surfaces.has(span):
				var ground:=PlaneMesh.new()
				ground.size=span
				ground.subdivide_width=CHUNK-1
				ground.subdivide_depth=CHUNK-1
				ground.material=land
				surfaces[span]=ground
			tile.mesh=surfaces[span]
			tile.position=Vector3(corner.x+span.x*.5,0,corner.y+span.y*.5)
			tile.custom_aabb=AABB(Vector3(-span.x/2,-1,-span.y/2),Vector3(span.x,40,span.y))
			parent.add_child(tile)
	var channel:=PlaneMesh.new()
	channel.size=Vector2(72,half*2)
	channel.material=stream
	var water:=MeshInstance3D.new()
	water.name="Shu"
	water.mesh=channel
	water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(water)

# Mirror grid_uv in field.gdshaderinc. Middle half of each axis has 3x the sample density.
func axis(i: int) -> float:
	var a: float=(float(i)/steps-.5)*half
	return a+signf(a)*2.*maxf(0,absf(a)-half*.25)

func lattice(a: float) -> float:
	var core:=half*.25
	var linear:=clampf(a,-core,core)
	return clampf((.5+(linear+(a-linear)/3.)/half)*steps,0.,steps)

func index(x: float,z: float) -> int:
	return roundi(lattice(x))+roundi(lattice(z))*(steps+1)

func altitude(x: float,z: float) -> float:
	var u:=lattice(x)
	var v:=lattice(z)
	var i:=mini(int(u),steps-1)
	var j:=mini(int(v),steps-1)
	var n:=i+j*(steps+1)
	return lerpf(lerpf(height[n],height[n+1],u-i),lerpf(height[n+steps+1],height[n+steps+2],u-i),v-j)

func point(x: float,z: float) -> Vector3:
	return Vector3(x,maxf(0,altitude(x,z)),z)

func hit(origin: Vector3, direction: Vector3) -> Vector3:
	# Walk from the eye toward the ground. An alpine ridge can obscure the valley.
	var t:=maxf(0.0,(origin.y-38.0)/-direction.y)
	var end:=origin.y/-direction.y
	while t<end:
		var p:=origin+direction*t
		var gap:=p.y-maxf(0,altitude(p.x,p.z))
		if gap<0.006: return p
		t+=clampf(gap*0.36,0.006,0.45)
	return origin+direction*end
