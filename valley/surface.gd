extends RefCounted
## The mesh, map cursor and scattering sample the same metre grid.
const Pages=preload("res://valley/terrain_pages.gd")
const DATA:=Pages.DATA
const Routes=preload("res://valley/routes.gd")
const MARKS:=Pages.MARKS
const Limits=preload("res://valley/terrain_limits.gd")
const CHUNK:=Limits.CHUNK
var prepared: Pages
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
var mesh_level:=0
var layers: Array[Node3D]=[]

static func _read(file: FileAccess) -> PackedByteArray:
	return Pages.block(file)

static func _texture(data: PackedByteArray, size: int, format: Image.Format, mip: bool) -> ImageTexture:
	var img := Image.create_from_data(size,size,false,format,data)
	if mip: img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# Simulations can read the same commercial route without creating textures.
static func trade_route() -> Curve2D:
	var file:=FileAccess.open(DATA,FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii()!="SHU5": return Curve2D.new()
	file.seek(12)
	for i in 5:
		if file.get_length()-file.get_position()<8: return Curve2D.new()
		file.get_32()
		var compressed:=file.get_32()
		if compressed>file.get_length()-file.get_position(): return Curve2D.new()
		file.seek(file.get_position()+compressed)
	return curve(Pages.points(file))

static func curve(points: PackedVector2Array) -> Curve2D:
	var route:=Curve2D.new()
	for p: Vector2 in points: route.add_point(p)
	route.bake_interval=.12
	return route

func load_fields() -> bool:
	var data:=prepared
	prepared=null
	if not data:
		data=Pages.new()
		if not data.read(): return false
	if data.navigation.size()!=Routes.COUNT: return false
	steps=Pages.STEPS
	half=Pages.HALF
	biomes=data.biomes
	routes=data.routes
	navigation=data.navigation
	height=data.elevation.to_float32_array()
	sites=JSON.parse_string(FileAccess.get_file_as_string("res://valley/sites.json"))
	trail=curve(data.road)
	var elevation := _texture(data.elevation,steps+1,Image.FORMAT_RF,false)
	detail=_texture(data.grain,1024,Image.FORMAT_RGBA8,true)
	land.shader=preload("res://valley/pasture.gdshader")
	stream.shader=preload("res://valley/river.gdshader")
	for mat: ShaderMaterial in [land,stream]:
		mat.set_shader_parameter("elevation",elevation)
		mat.set_shader_parameter("grain",detail)
		mat.set_shader_parameter("extent",half)
	land.set_shader_parameter("strata",preload("res://valley/art/workshop/strata.png"))
	land.set_shader_parameter("cleavage",preload("res://valley/art/workshop/cleavage.png"))
	land.set_shader_parameter("sward",preload("res://valley/art/workshop/sward.png"))
	land.set_shader_parameter("litter",preload("res://valley/art/workshop/litter.png"))
	land.set_shader_parameter("shingle",preload("res://valley/art/workshop/shingle.png"))
	land.set_shader_parameter("gravel",preload("res://valley/art/workshop/gravel.png"))
	stream.set_shader_parameter("ripple",preload("res://valley/art/workshop/riffles.png"))
	stream.set_shader_parameter("ice",preload("res://valley/art/workshop/frazil.png"))
	for key: String in ["shingle","gravel"]:
		stream.set_shader_parameter(key,land.get_shader_parameter(key))
	var spans:=PackedVector4Array([water_span(Routes.BRIDGE[0],Routes.BRIDGE[1])])
	var fords:=PackedVector4Array([water_span(Routes.FORD[0],Routes.FORD[1])])
	for crossing: Dictionary in Routes.World.crossings:
		if crossing.ford: fords.append(water_span(crossing.a,crossing.b))
		else: spans.append(water_span(crossing.a,crossing.b))
	stream.set_shader_parameter("spans",spans)
	stream.set_shader_parameter("fords",fords)
	land.set_shader_parameter("biome",_texture(biomes,steps+1,Image.FORMAT_RGBA8,true))
	land.set_shader_parameter("paths",_texture(routes,steps+1,Image.FORMAT_RGBA8,true))
	var tiles:=Image.create_from_data(1024,768,false,Image.FORMAT_RGBA8,data.dots)
	land.set_shader_parameter("road_marks",ImageTexture.create_from_image(tiles))
	return true

static func water_span(a: Vector2,b: Vector2) -> Vector4:
	var centre:=(a+b)*.5
	var axis:=(b-a)*.1
	return Vector4(centre.x,centre.y,axis.x,axis.y)

## Purely visual and audio contacts. The strategic move already has its cost.
signal stepped(point: Vector3,forward: Vector3,walker: StringName,material: int)
enum Terrain { GRASS, ROAD, ROCK, WATER, TIMBER }

func footfall(point_on_ground: Vector3,forward: Vector3,walker: StringName) -> void:
	var p:=Vector2(point_on_ground.x,point_on_ground.z)
	var y:=support(p).y
	var kind:=Terrain.GRASS
	if y<-.012:
		kind=Terrain.WATER
	elif y<1.3:
		var frame:=Routes.World.deck(p)
		if absf(frame.x)<4.69 and absf(frame.y)<1.19: kind=Terrain.TIMBER
	if kind==Terrain.GRASS:
		var cell:=navigation[Routes.cell(p)]&15
		if cell==3: kind=Terrain.ROAD
		elif cell>=6: kind=Terrain.ROCK
	var flat:=Vector3(forward.x,0.,forward.z).normalized()
	stepped.emit(Vector3(p.x,y,p.y),flat,walker,kind)

# Match both borders of every neighbouring patch. Even where a coarse outer
# strip meets the fine grid, the shared edge always has identical vertices.
func ground_mesh(span: Vector2,level: int,block: int) -> PlaneMesh:
	var plane:=PlaneMesh.new()
	plane.size=span
	plane.subdivide_width=((CHUNK*block)>>(level if span.x==20.*block else maxi(0,level-1)))-1
	plane.subdivide_depth=((CHUNK*block)>>(level if span.y==20.*block else maxi(0,level-1)))-1
	plane.material=land
	return plane

func detail_for(size: float) -> void:
	var next:=mesh_level
	if size>352.: next=2
	elif size<116.: next=0
	elif mesh_level==0 and size>128.: next=1
	elif mesh_level==2 and size<322.: next=1
	if next==mesh_level: return
	layers[mesh_level].hide()
	mesh_level=next
	layers[mesh_level].show()

# The vertex shader displaces a flat plane. Bound the displacements, including
# mobile camp clearings, so invisible terrain leaves the camera and shadow
# passes. A coarser patch must cover the union of all of its finer patches.
func ground_box(span: Vector2,x: int,z: int,block: int) -> AABB:
	var bottom:=INF
	var top:=-INF
	for i in range(x,x+block):
		var pairs: Array=Limits.BANDS[i]
		for j in range(z*2,(z+block)*2,2):
			bottom=minf(bottom,pairs[j]*.25)
			top=maxf(top,pairs[j+1]*.25)
	return AABB(Vector3(-span.x*.5,bottom,-span.y*.5),Vector3(span.x,top-bottom,span.y))

func relief(parent: Node3D, level: int) -> void:
	var layer:=Node3D.new()
	layer.name="Terrain"+str(level)
	layer.visible=mesh_level==level
	parent.add_child(layer)
	layers.append(layer)
	var meshes: Dictionary[Vector2,PlaneMesh]={}
	# The change of lattice pitch at ±80 always falls on a patch edge.
	# Joining 2×2 and 4×4 outer patches leaves the visible triangles identical.
	var block:=1<<level
	var step:=CHUNK*block
	for x in range(0,steps,step):
		for z in range(0,steps,step):
			var tile:=MeshInstance3D.new()
			var corner:=Vector2(axis(x),axis(z))
			var span:=Vector2(axis(x+step),axis(z+step))-corner
			if not meshes.has(span):
				meshes[span]=ground_mesh(span,level,block)
			tile.mesh=meshes[span]
			tile.position=Vector3(corner.x+span.x*.5,0.,corner.y+span.y*.5)
			@warning_ignore("integer_division")
			tile.custom_aabb=ground_box(span,x/CHUNK,z/CHUNK,block)
			layer.add_child(tile)

func build(parent: Node3D) -> void:
	for level in 3: relief(parent,level)
	var channel:=PlaneMesh.new()
	channel.size=Vector2.ONE*half*2
	channel.material=stream
	var water:=MeshInstance3D.new()
	water.name="Shu"
	water.mesh=channel
	water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(water)

# Mirror grid_uv in field.gdshaderinc. The valley keeps 6.4 samples per unit.
func axis(i: int) -> float:
	var q:=float(i)-steps*.5
	var fine:=clampf(q,-512.,512.)
	return fine*.15625+(q-fine)*.5

func lattice(a: float) -> float:
	var linear:=clampf(a,-80.,80.)
	return clampf(steps*.5+linear*6.4+(a-linear)*2.,0.,steps)

func index(x: float,z: float) -> int:
	return roundi(lattice(x))+roundi(lattice(z))*(steps+1)

func altitude(x: float,z: float) -> float:
	var u:=lattice(x)
	var v:=lattice(z)
	var i:=mini(int(u),steps-1)
	var j:=mini(int(v),steps-1)
	var n:=i+j*(steps+1)
	return lerpf(lerpf(height[n],height[n+1],u-i),lerpf(height[n+steps+1],height[n+steps+2],u-i),v-j)

func support(p: Vector2) -> Vector3:
	# Walk on the riverbed at fords. A formation can overhang the deeper edge.
	var y:=maxf(-.271,altitude(p.x,p.y))
	var deck:=Routes.World.deck(p)
	if absf(deck.x)<4.65 and absf(deck.y)<1.14:
		y=maxf(y,1.256-.031*deck.x*deck.x)
	return Vector3(p.x,y,p.y)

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
