extends MultiMeshInstance3D
## A single, bounded instance buffer shared by the merchants, riders and infantry.
const Surface=preload("res://valley/surface.gd")
const LIMIT:=128
const PUFF:=0
const RING:=1
const DROP:=2
var life:=PackedFloat32Array()
var origins: Array[Transform3D]=[]
var stamps:=PackedColorArray()
var used:=0
var sequence:=0
var coating:=ShaderMaterial.new()
var enabled:=true
var sight:=Vector2.ZERO
var zoom:=500.
var cold:=0.
var season:=0

func prepare(map: Surface) -> void:
	name="Footfalls"
	cast_shadow=SHADOW_CASTING_SETTING_OFF
	var plane:=QuadMesh.new()
	coating.shader=preload("res://valley/tread.gdshader")
	coating.set_shader_parameter("grain",map.detail)
	plane.material=coating
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data=true
	multimesh.mesh=plane
	multimesh.instance_count=LIMIT
	life.resize(LIMIT)
	origins.resize(LIMIT)
	stamps.resize(LIMIT)
	extra_cull_margin=3.6
	map.stepped.connect(touch)
	clear()

func clear() -> void:
	used=0
	multimesh.visible_instance_count=0
	hide()

func mark(kind: int,p: Vector3,dir: Vector3,force: float,duration: float) -> void:
	if used>=LIMIT: return
	sequence=(sequence+385)%1009
	var transform_at:=Transform3D(Basis(dir,Vector3.UP,dir.cross(Vector3.UP)),p)
	origins[used]=transform_at
	life[used]=1./duration
	stamps[used]=Color(.0,float(sequence)/1009.,force,.5*kind)
	multimesh.set_instance_transform(used,transform_at)
	multimesh.set_instance_custom_data(used,stamps[used])
	used+=1

func touch(p: Vector3,dir: Vector3,walker: StringName,kind: int) -> void:
	if not enabled or zoom>87. or kind==Surface.Terrain.TIMBER: return
	if Vector2(p.x,p.z).distance_squared_to(sight)>pow(zoom*1.61+8.,2): return
	var strength:=.55 if walker==&"Guard" else (.83 if walker==&"Camel" else 1.)
	if kind==Surface.Terrain.WATER:
		p.y=.016
		mark(RING,p,dir,strength,.679)
		for i in (5 if strength>.81 else 3): mark(DROP,p,dir,strength,.371)
	else:
		# Dry tracks lift a larger puff than fresh pasture or exposed stone.
		var amount:=1. if kind==Surface.Terrain.ROAD else (.396 if kind==Surface.Terrain.ROCK else .736)
		if season==1 or season==2: amount=lerpf(amount,1.,.36)
		mark(PUFF,p,dir,amount*strength,.593 if cold>.7 else .961)

func advance(dt: float,focus: Vector2,size: float,frost: float,quarter: int) -> void:
	zoom=size
	sight=focus
	cold=frost
	season=quarter%4
	if not used: return
	if not enabled or zoom>87.:
		clear()
		return
	coating.set_shader_parameter("frost",frost)
	coating.set_shader_parameter("strength",1.-smoothstep(53.,87.,zoom))
	var i:=0
	while i<used:
		stamps[i].r+=dt*life[i]
		if stamps[i].r>=1.:
			used-=1
			if i!=used:
				origins[i]=origins[used]
				life[i]=life[used]
				stamps[i]=stamps[used]
				multimesh.set_instance_transform(i,origins[i])
			continue
		multimesh.set_instance_custom_data(i,stamps[i])
		i+=1
	multimesh.visible_instance_count=used
	visible=used>0
