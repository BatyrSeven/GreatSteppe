extends Node3D
## Distant ridges, grass, two ranks of witnesses and deterministic dust.
const Soldier=preload("res://valley/soldier.gd")
var grain: Texture2D
var frost:=0.
var impact:=Vector3.ZERO
var dust: MultiMesh
var glints: MultiMesh
var grass: ShaderMaterial
var rng:=RandomNumberGenerator.new()
var present:=0
var faction_cloth: ShaderMaterial
var sun: DirectionalLight3D
var paints: Array[ShaderMaterial]=[]
const PER_SIDE:=26
const PER_FRAME:=8

func material(shader: Shader) -> ShaderMaterial:
	var paint:=ShaderMaterial.new()
	paint.shader=shader
	paint.set_shader_parameter("grain",grain)
	paint.set_shader_parameter("frost",frost)
	paints.append(paint)
	return paint

func begin(lens: Camera3D,detail: Texture2D,art: RefCounted,winter: float) -> void:
	frost=winter
	grain=detail
	rng.seed=1465
	var env:=Environment.new()
	env.background_mode=Environment.BG_SKY
	# A challenge can be skipped before its first render. On GLES3 freeing
	# a dirty Sky that early leaks both pending radiance textures. The game
	# only runs one duel at a time, so retain its sky with the other artwork.
	if not art.duel_sky:
		var sky:=Sky.new()
		sky.radiance_size=Sky.RADIANCE_SIZE_128
		sky.sky_material=material(preload("res://valley/duel_sky.gdshader"))
		art.duel_sky=sky
	env.sky=art.duel_sky
	env.sky.sky_material.set_shader_parameter("frost",frost)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("bdc6da").lerp(Color("dee6f1"),winter)
	env.ambient_light_energy=.716
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	lens.environment=env
	sun=DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees=Vector3(-21,-151,0)
	sun.light_color=Color("ffd293").lerp(Color("ffe3cc"),winter)
	sun.light_energy=1.192
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=31.
	sun.directional_shadow_fade_start=.914
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_normal_bias=1.26
	var fill:=DirectionalLight3D.new()
	add_child(fill)
	fill.rotation_degrees=Vector3(-23,36,0)
	fill.light_color=Color("ffe3c7")
	fill.light_energy=.546

func weather(lens: Camera3D,winter: float) -> void:
	if is_equal_approx(frost,winter): return
	frost=winter
	lens.environment.ambient_light_color=Color("bdc6da").lerp(Color("dee6f1"),winter)
	lens.environment.sky.sky_material.set_shader_parameter("frost",winter)
	sun.light_color=Color("ffd293").lerp(Color("ffe3cc"),winter)
	for paint in paints: paint.set_shader_parameter("frost",winter)

func prepare(art: RefCounted) -> bool:
	if not dust:
		# Only the half beyond the arena rises above the ground. Keep its
		# original vertex spacing and reuse the same grid for later duels.
		if not art.duel_hills:
			var hills:=PlaneMesh.new()
			hills.size=Vector2(226.,133.)
			hills.center_offset=Vector3(0.,0.,-66.5)
			hills.subdivide_width=412
			hills.subdivide_depth=143
			art.duel_hills=hills
		bed(art.duel_hills,preload("res://valley/duel_ridge.gdshader"),AABB(Vector3(-114,-1,-134),Vector3(228,46,134)))
		var soil:=PlaneMesh.new()
		soil.size=Vector2(72.,33.)
		bed(soil,preload("res://valley/duel_soil.gdshader"),AABB(Vector3(-36,-.2,-16.5),Vector3(72,.5,33)))
		dust=puffs()
		return false
	if present<2*PER_SIDE:
		witnesses(art)
		return false
	if not glints:
		verge()
		glints=sparks()
	return true

func bed(mesh: PlaneMesh,shader: Shader,bounds: AABB) -> void:
	var body:=MeshInstance3D.new()
	body.mesh=mesh
	body.custom_aabb=bounds
	body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.material_override=material(shader)
	add_child(body)

func witnesses(art: RefCounted) -> void:
	# Keep the order of samples identical for immediate and deferred starts.
	for index in range(present,mini(2*PER_SIDE,present+PER_FRAME)):
		var faction:=int(index>=PER_SIDE)
		var side:=1. if faction==1 else -1.
		var j:=index%PER_SIDE
		if j==0:
			faction_cloth=Soldier.appearance(art.livestock,4 if faction==1 else 3,1)
			faction_cloth.set_shader_parameter("atlas",0.)
			faction_cloth.set_shader_parameter("haze",.319)
		var guard:=Soldier.new()
		add_child(guard)
		var rank:=j%13
		var second:=j>=13
		guard.position=Vector3((4.61+rank*.954+rng.randf_range(-.125,.125)-(.526 if second else 0.))*side,
			0.,-9.61+rng.randf_range(-.76,.23)-(1.648 if second else 0.)+.147*rank)
		guard.scale=Vector3.ONE*rng.randf_range(.86,1.046)
		guard.rotation.y=-PI*.5-side*(.171+.051*rank)+rng.randf_range(-.11,.11)
		var flag: Node3D
		var key: String="Pike" if j%3 and j%7!=1 else "Saber"
		if j in [4,14,23]:
			flag=standard(faction,j)
			key="Standard"
		guard.enlist(art,null,faction_cloth,2*j+faction,false,key,flag)
		guard.detail_for(1)
		guard.equipment.mesh=art.library[key+"Village"]
		guard.shield.mesh=art.library["ShieldVillage"]
		present+=1

func standard(faction: int,index: int) -> Node3D:
	var flag:=Node3D.new()
	add_child(flag)
	var silk:=PlaneMesh.new()
	silk.orientation=PlaneMesh.FACE_Z
	silk.size=Vector2(1.598,.861)
	silk.subdivide_width=18
	silk.subdivide_depth=4
	var cloth:=MeshInstance3D.new()
	cloth.mesh=silk
	cloth.position=Vector3(.799,2.358,0.)
	var paint:=ShaderMaterial.new()
	paint.shader=preload("res://valley/silk.gdshader")
	paint.set_shader_parameter("ochre",faction==1)
	paint.set_shader_parameter("exposure",.361)
	paint.set_shader_parameter("phase",float(index)*.361+faction*3.)
	cloth.material_override=paint
	flag.add_child(cloth)
	return flag

func puffs() -> MultiMesh:
	var body:=MultiMeshInstance3D.new()
	var sheet:=QuadMesh.new()
	sheet.size=Vector2(1.,1.)
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=sheet
	batch.instance_count=24
	body.multimesh=batch
	body.custom_aabb=AABB(Vector3(-16,-.2,-3.),Vector3(32,2.,6.))
	body.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.material_override=material(preload("res://valley/duel_dust.gdshader"))
	add_child(body)
	return batch

static func contact_phase(k: int) -> float:
	return (.311 if k%4<2 else 0.)+(.137 if k%2==1 else 0.)+.208

func hooves(index: int,rider: Node3D,d: float) -> void:
	var cycle: float=d/rider.STRIDE+rider.offset
	for k in 12:
		var front: bool=k%4<2
		var left: bool=k%2==1
		var time:=fposmod(cycle-contact_phase(k),1.)+floorf(k*.25)
		var age:=time/3.
		var x: float=(.531 if front else -.661)-rider.STRIDE*(.086+time)
		var z:=(-.181 if left else .181)+age*sin(11.*k+cycle)
		var p:=rider.to_global(Vector3(x,.067+.482*age,z))
		var span:=.218+2.383*sqrt(age)
		dust.set_instance_transform(index*12+k,Transform3D(Basis.from_scale(Vector3(span,span*.671,1.)),p))
		dust.set_instance_custom_data(index*12+k,Color(age,k*.379,0.,1.))

func wind(after: float) -> void:
	grass.set_shader_parameter("time",after)
	scatter(after)


func blade(tool: SurfaceTool,p: Vector3,t: float,ear: float) -> void:
	tool.set_uv(Vector2(0.,t))
	tool.set_color(Color(ear,0.,0.))
	tool.set_normal(Vector3.UP)
	tool.add_vertex(p)

func verge() -> void:
	var tuft:=SurfaceTool.new()
	tuft.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 18:
		var phi:=rng.randf()*TAU
		var direction:=Vector3(cos(phi),0.,sin(phi))
		var base:=direction*rng.randf_range(.003,.126)-Vector3.UP*.012
		var side:=direction.cross(Vector3.UP)*rng.randf_range(.004,.011)
		var stalk:=Vector3.UP*rng.randf_range(.117,.296)
		var curve:=direction*rng.randf_range(.029,.161)
		var bend:=base+stalk*.49+curve*.22
		var tip:=base+stalk+curve
		for v in [base-side,base+side,bend+side*.71,base-side,bend+side*.71,bend-side*.71,
				bend-side*.71,bend+side*.71,tip]:
			blade(tuft,v,clampf(v.y/stalk.y,0.,1.),0.)
		if i%5==0:
			var seed:=tip+stalk*.296+curve*.317
			blade(tuft,tip-side,.94,1.)
			blade(tuft,tip+side,.94,1.)
			blade(tuft,seed,1.,1.)
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=tuft.commit()
	batch.instance_count=2700
	var k:=0
	while k<batch.instance_count:
		var source:=Vector3(rng.randf_range(-15.,15.),0.,rng.randf_range(-13.,4.82))
		for i in rng.randi_range(3,12):
			var pos:=source+Vector3(rng.randfn(0.,.42),0.,rng.randfn(0.,.37))
			if absf(pos.z)<1.42: continue
			var size:=rng.randf_range(.631,1.646)*smoothstep(1.42,2.51,absf(pos.z))
			if pos.z>0.: size*=.624
			if size<.08: continue
			var basis:=Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*size)
			batch.set_instance_transform(k,Transform3D(basis,pos))
			k+=1
			if k==batch.instance_count: break
	grass=material(preload("res://valley/duel_grass.gdshader"))
	var field:=MultiMeshInstance3D.new()
	field.multimesh=batch
	field.material_override=grass
	field.extra_cull_margin=.36
	add_child(field)

func sparks() -> MultiMesh:
	var spark:=QuadMesh.new()
	spark.size=Vector2.ONE
	var paint:=StandardMaterial3D.new()
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo=true
	paint.vertex_color_is_srgb=true
	paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	var points:=MultiMesh.new()
	points.transform_format=MultiMesh.TRANSFORM_3D
	points.use_colors=true
	points.mesh=spark
	points.instance_count=19
	var batch:=MultiMeshInstance3D.new()
	batch.material_override=paint
	batch.multimesh=points
	batch.custom_aabb=AABB(Vector3(-3.,0.,-2.),Vector3(6.,4.,4.))
	batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(batch)
	return points

func scatter(age: float) -> void:
	if age<0. or age>.41:
		glints.visible_instance_count=0
		return
	glints.visible_instance_count=glints.instance_count
	for i in glints.instance_count:
		var a:=2.39996*i
		var end:=.173+.213*absf(sin(a*1.17))
		var q:=minf(1.,age/end)
		var speed:=1.+2.13*absf(sin(a*1.46))
		var velocity:=Vector3(cos(a),sin(a)+.45,.287*sin(3.*a))*speed
		var p:=impact+velocity*age-Vector3.UP*(4.9*age*age)
		var tangent:=(velocity-Vector3.UP*(9.8*age)).normalized()
		var rotation:=Basis(Quaternion(Vector3.RIGHT,tangent))
		var width:=.014*(1.-q*q)
		var scale:=Basis.from_scale(Vector3(width*(5.+cos(a)*3.),width,1.))
		glints.set_instance_transform(i,Transform3D(rotation*scale,p))
		glints.set_instance_color(i,Color("fff8c4").lerp(Color("d47627"),q))
