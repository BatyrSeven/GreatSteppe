extends RefCounted
## Cells use the same grid and clearings as the simulation. Only the visual
## layer changes with camera height. Collision remains the strategic ground.
const Surface=preload("res://valley/surface.gd")
const DATA:="res://valley/groves.bin"
const SPECIES:=["Pine","Poplar","Willow","Apple","Shrub","Rush","Flowers","Grass","Crag","Pebble"]
const GRADES:=["Near","Village","Far"]
const ROCK:=8
const FINE:=["Flowers","Grass","Shrub","Rush","Pebble"]
var shader:=ShaderMaterial.new()
var stone:=ShaderMaterial.new()
var bands: Dictionary[String,Node3D]={}
var sets: Array[Dictionary]=[]
var layers: Array[Node3D]=[]
var templates: Dictionary[String,ArrayMesh]={}
var counts: Dictionary[String,int]={}
var level:=-1
var sight:=Vector2.INF
var centres:=PackedVector4Array()
var autumn:=0.
var bloom:=1.
var summer:=0.

func build(root: Node3D, field: Surface, art: RefCounted) -> void:
	shader.shader=preload("res://valley/scenery.gdshader")
	shader.set_shader_parameter("foliage",preload("res://valley/art/workshop/thicket.png"))
	shader.set_shader_parameter("relief",preload("res://valley/art/workshop/veins.png"))
	stone.shader=preload("res://valley/stone.gdshader")
	stone.set_shader_parameter("pigment",art.fabric.get_shader_parameter("pigment"))
	stone.set_shader_parameter("strata",preload("res://valley/art/workshop/strata.png"))
	stone.set_shader_parameter("cleavage",preload("res://valley/art/workshop/cleavage.png"))
	art.register(preload("res://valley/art/workshop/woods.glb"))
	art.register(preload("res://valley/art/workshop/outcrops.glb"))
	for grade: String in GRADES:
		var layer:=Node3D.new()
		layer.name=grade
		layer.visible=grade=="Village"
		root.add_child(layer)
		layers.append(layer)
		var groups: Dictionary[String,Node3D]={}
		for name: String in SPECIES:
			var group:=Node3D.new()
			group.name=name
			group.visible=grade!="Far" or name not in FINE
			groups[name]=group
			counts[name]=0
			layer.add_child(group)
			templates[name+grade]=art.library[name+grade]
		sets.append(groups)
	bands=sets[1]
	if not populate(field):
		push_error("Invalid scenery data")
	bridge(root,art)

func populate(field: Surface) -> bool:
	var file:=FileAccess.open(DATA,FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii()!="GSF1": return false
	var cells:=file.get_32()
	var total:=file.get_32()
	var span:=file.get_32()
	if cells==0 or cells>10240 or total>1000000 or span!=2048: return false
	file.seek(112) # Source digests for the offline verification pass.
	var table:=file.get_buffer(cells*8).to_int32_array()
	if table.size()!=cells*2: return false
	var transforms:=Surface._read(file).to_float32_array()
	var shade:=Surface._read(file)
	if transforms.size()!=total*12 or shade.size()!=span*span: return false
	var cover:=Surface._texture(shade,span,Image.FORMAT_R8,true)
	field.land.set_shader_parameter("canopy",cover)
	field.stream.set_shader_parameter("canopy",cover)
	# Distant objects share five large draws. Keep both close-range meshes
	# resident to avoid rebuilding buffers at the instant the wheel turns.
	var offset:=0
	var horizon: Dictionary[String,PackedFloat32Array]={}
	for i in cells:
		var id:=table[2*i]>>10
		var count:=table[2*i+1]
		if id<0 or id>=SPECIES.size() or count<1 or offset+count*12>transforms.size(): return false
		var name: String=SPECIES[id]
		var section:=transforms.slice(offset,offset+count*12)
		offset+=count*12
		counts[name]+=count
		var material:=stone if id>=ROCK else shader
		for tier in [0,1]:
			var casts: bool=name not in FINE or (tier==0 and name in ["Rush","Pebble","Shrub"])
			block(sets[tier][name],templates[name+GRADES[tier]],section,material,casts)
		if name not in FINE:
			if name not in horizon: horizon[name]=PackedFloat32Array()
			horizon[name].append_array(section)
	for name: String in horizon:
		block(sets[2][name],templates[name+"Far"],horizon[name],stone if name=="Crag" else shader,false)
	level=1
	return offset==transforms.size()

func block(parent: Node3D, mesh: ArrayMesh, data: PackedFloat32Array, material: ShaderMaterial, shade: bool) -> void:
	var many:=MultiMesh.new()
	many.transform_format=MultiMesh.TRANSFORM_3D
	many.mesh=mesh
	@warning_ignore("integer_division")
	many.instance_count=data.size()/12
	many.buffer=data
	var cell:=MultiMeshInstance3D.new()
	cell.multimesh=many
	cell.material_override=material
	if not shade: cell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(cell)

func detail_for(size: float, pixels: float) -> void:
	shader.set_shader_parameter("meadow",1.-smoothstep(23.,81.,size))
	var next:=level
	if size<34. or (size<56. and pixels>=34.): next=0
	elif size>149. or pixels<=6.4: next=2
	# A jump can land inside the other pair's hysteresis interval.
	# Retain an old grade only within its own exit thresholds.
	elif level==2 and size<138. and pixels>7.5: next=1
	elif level==0 and size>39. and (size>62. or pixels<29.): next=1
	if next==level: return
	layers[level].hide()
	level=next
	bands=sets[level]
	layers[level].show()

func sightlines(camera: Camera3D, columns: Node3D) -> void:
	var axis:=camera.global_basis.z
	var slope:=Vector2(axis.x,axis.z)/maxf(.1,axis.y)
	var fresh:=PackedVector4Array()
	if level!=2:
		var radius:=camera.size*1.44+13.
		for id: int in columns.columns:
			var group: Node3D=columns.columns[id]
			var p:=group.position
			if not group.visible or Vector2(p.x,p.z).distance_to(camera.focus)>radius: continue
			if fresh.size()>=24: break
			fresh.append(Vector4(p.x,p.z,1.52 if id else 1.84,2.86 if id else 3.36))
			if id==0 and fresh.size()<24:
				var trailer: Vector3=group.get_child(2).global_position
				fresh.append(Vector4(trailer.x,trailer.z,1.78,3.24))
	if fresh==centres and sight.is_equal_approx(slope): return
	var count:=fresh.size()
	centres=fresh
	sight=slope
	var buffer:=fresh.duplicate()
	buffer.resize(24)
	for mat: ShaderMaterial in [shader,stone]:
		mat.set_shader_parameter("sight",sight)
		mat.set_shader_parameter("column_count",count)
		mat.set_shader_parameter("companies",buffer)

func weather(dt: float, season: int) -> void:
	var blend:=1. if dt<0. else dt*1.75
	autumn=move_toward(autumn,float(season%4==2),blend)
	bloom=move_toward(bloom,float(season%4==0),blend)
	summer=move_toward(summer,float(season%4==1),blend)
	shader.set_shader_parameter("autumn",autumn)
	shader.set_shader_parameter("bloom",bloom)
	shader.set_shader_parameter("summer",summer)

func bridge(root: Node3D,art: RefCounted) -> void:
	wooden_span(root,art,"TimberBridge",Vector2(-5,0),Vector2(5,0))
	for span: Dictionary in Surface.Routes.World.crossings:
		if not span.ford: wooden_span(root,art,span.title,span.a,span.b)

func wooden_span(root: Node3D,art: RefCounted,title: String,a: Vector2,b: Vector2) -> void:
	var bridge_mesh: MeshInstance3D=art.part(root,"Bridge")
	bridge_mesh.name=title
	art.planks.append(bridge_mesh)
	var centre:=(a+b)*.5
	var delta:=b-a
	bridge_mesh.position=Vector3(centre.x,0.,centre.y)
	bridge_mesh.rotation.y=-delta.angle()
	bridge_mesh.scale.x=delta.length()/10.
	for side in [-1.,1.]:
		pennant(root,bridge_mesh.transform*Vector3(side*4.61,.46,-1.35),.71,false,-1)

func pennant(root: Node3D, foot: Vector3, factor:=1., red:=false,crest:=0) -> MeshInstance3D:
	var fabric:=MeshInstance3D.new()
	var cloth:=PlaneMesh.new()
	cloth.size=Vector2(1.81,.98)*factor
	cloth.orientation=PlaneMesh.FACE_Z
	cloth.subdivide_width=19
	cloth.subdivide_depth=8
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://valley/silk.gdshader")
	mat.set_shader_parameter("phase",foot.x)
	mat.set_shader_parameter("ochre",red)
	mat.set_shader_parameter("boztau",red and not crest)
	mat.set_shader_parameter("crest",crest)
	cloth.material=mat
	fabric.mesh=cloth
	fabric.rotation.y=-.34
	fabric.position=foot+fabric.basis*Vector3(.905*factor,2.893 if crest<0 else 4.93,0)
	root.add_child(fabric)
	return fabric
