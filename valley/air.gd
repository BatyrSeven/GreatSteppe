extends MultiMeshInstance3D
## A wind-blown volume for the map camera. Particle paths are anchored to
## the land. No CPU particles, collisions, or changes to the campaign clock.
const Surface=preload("res://valley/surface.gd")
const Orbit=preload("res://valley/orbit.gd")
const LIMIT:=8192
const PERIOD:=960.
var field: Surface
var coating:=ShaderMaterial.new()
var enabled:=true
var seconds:=0.

func prepare(map: Surface) -> void:
	field=map
	name="Flurries"
	cast_shadow=SHADOW_CASTING_SETTING_OFF
	coating.shader=preload("res://valley/air.gdshader")
	coating.set_shader_parameter("elevation",map.land.get_shader_parameter("elevation"))
	var sheet:=QuadMesh.new()
	sheet.material=coating
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data=true
	multimesh.mesh=sheet
	multimesh.instance_count=LIMIT
	# Match the periodic square used in the vertex shader. Positioning the
	# render object keeps the culling box local even in the distant regions.
	multimesh.custom_aabb=AABB(Vector3(-49.,-3.,-49.),Vector3(98.,48.,98.))
	var rng:=RandomNumberGenerator.new()
	rng.seed=147003
	var particles:=PackedFloat32Array()
	particles.resize(LIMIT*16)
	for i in LIMIT:
		var at:=i*16
		particles[at]=1.
		particles[at+5]=1.
		particles[at+10]=1.
		for j in 4: particles[at+12+j]=rng.randf()
	multimesh.buffer=particles
	hide()

func advance(dt: float,view: Orbit,frost: float,atlas: float) -> void:
	seconds=fposmod(seconds+dt,PERIOD)
	var density:=smoothstep(.2,.96,frost)*(1.-smoothstep(27.,59.,view.size))*(1.-atlas)
	visible=enabled and density>.002
	if not visible: return
	var ground:=maxf(0.,field.altitude(view.focus.x,view.focus.y))
	var centre:=view.focus+Vector2(0.,(ground+5.)/tan(deg_to_rad(view.tilt))).rotated(-view.bearing)
	position=Vector3(centre.x,0.,centre.y)
	coating.set_shader_parameter("clock",seconds)
	coating.set_shader_parameter("density",density)
	coating.set_shader_parameter("pixel",view.size/maxf(1.,get_window().size.y))
