extends RefCounted

const Surface=preload("res://valley/surface.gd")
const Forms=preload("res://valley/forms.gd")
var field: Surface
var rng:=RandomNumberGenerator.new()
var shader:=ShaderMaterial.new()
var batches: Dictionary={}

func scatter(kind: String,pos: Vector3,scale: float) -> void:
	if not batches.has(kind): batches[kind]=[]
	var transform:=Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*scale),pos)
	batches[kind].append(transform)

func build(root: Node3D, map: Surface, art: RefCounted) -> void:
	field=map
	rng.seed=1465
	shader.shader=preload("res://valley/scenery.gdshader")
	shader.set_shader_parameter("grain",field.detail)
	var forms:=Forms.new()
	# Patch centres, not individual blades. A cluster can straddle a river but
	# each plant is independently tested against bed, rock and travel corridors.
	for i in 9000:
		var center:=Vector2(rng.randf_range(-101,101),rng.randf_range(-96,96))
		var n:=field.index(center.x,center.y)
		var fertile:=field.biomes[n*4]/255.
		var crag:=field.biomes[n*4+1]>107
		var kind:="grass"
		var span:=rng.randf_range(1.3,3.6)
		var count:=rng.randi_range(6,16)
		if i<2460:
			if field.height[n]>7 or (fertile<.79 and not crag and rng.randf()>.047): continue
			kind="pine" if field.height[n]>2.8 or crag else ("poplar" if rng.randf()<.42 else "willow")
			count=rng.randi_range(2,7)
		elif i<4300:
			kind="stone"
			span*=.48
			count=rng.randi_range(2,6)
		elif absf(center.x)>80 or absf(center.y)>64: continue
		elif rng.randf()<.09: kind="flowers"
		for j in count:
			var x:=center.x+span*rng.randfn(0,.67)
			var z:=center.y+span*rng.randfn(0,.67)
			var id:=field.index(x,z)
			var h:=field.height[id]
			if reserved(x,z) or field.routes[4*id+1]<89 or h>7. or (absf(x)<6 and absf(z)<2.): continue
			var size:=rng.randf_range(.56,1.28)
			if kind=="stone":
				if h<-.24 or (not crag and (i%3)>0): continue
				size*=rng.randf_range(.14,.54)*(2.2 if crag else 1.)
			else:
				if h<.27 or field.biomes[4*id+1]>166: continue
				if kind=="grass" or kind=="flowers":
					size*=.78
				else:
					size*=1.04 if h>1 else .91
			scatter(kind,Vector3(x,field.altitude(x,z),z),size)
	# Stones break the shoreline at water level and pick out the shallows.
	for i in 5800:
		var x:=rng.randf_range(-16.,16.)
		var z:=rng.randf_range(-83.,83.)
		var h:=field.altitude(x,z)
		if h<-.41 or h>.52 or (absf(z)<1.3 and absf(x)<7): continue
		scatter("stone",Vector3(x,h,z),rng.randf_range(.15,.5))
	for grove in [Vector2(-6.7,-3.7),Vector2(7,4.8),Vector2(4.7,-7.8),Vector2(-12,6.3)]:
		for i in 6:
			var p: Vector2=grove+Vector2(rng.randf_range(-1.4,1.4),rng.randf_range(-1.1,1.1))
			if field.altitude(p.x,p.y)<.28: continue
			scatter("willow" if i%3==0 else "poplar",field.point(p.x,p.y),rng.randf_range(.46,1.04))
	for k: String in batches:
		var list: Array=batches[k]
		var many:=MultiMesh.new()
		many.transform_format=MultiMesh.TRANSFORM_3D
		many.use_colors=true
		many.mesh=forms.mesh(k)
		many.instance_count=list.size()
		for i in list.size():
			many.set_instance_transform(i,list[i])
			var v:=rng.randf_range(.77,1.09)
			many.set_instance_color(i,Color(v,v*rng.randf_range(.951,1.03),v*rng.randf_range(.952,1.055)))
		var instance:=MultiMeshInstance3D.new()
		instance.name=k.capitalize()
		instance.multimesh=many
		instance.material_override=shader
		if k in ["grass","flowers"]:
			instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(instance)
	batches.clear()
	bridge(root,art)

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

func reserved(x: float,z: float) -> bool:
	for s: Dictionary in field.sites:
		if s.id!="silk" and absf(x-s.x)<s.w+.47 and absf(z-s.z)<s.d+.4: return true
	return false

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
