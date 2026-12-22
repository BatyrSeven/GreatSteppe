extends SubViewport
## The duel takes place in a private world. All poses are sampled from one
## clock, including after a resize. The campaign camera never moves.
const Rider=preload("res://valley/duel_rider.gd")
const Kit=preload("res://valley/company.gd")
const HIT:=1.53
const DURATION:=3.65
var paint:=StandardMaterial3D.new()
var lens:=Camera3D.new()
var riders: Array[Rider]=[]
var won:=false

func build(victory: bool,first: int,second: int) -> void:
	won=victory
	own_world_3d=true
	size=Vector2i(1728,704)
	msaa_3d=Viewport.MSAA_2X
	transparent_bg=false
	paint.vertex_color_use_as_albedo=true
	paint.vertex_color_is_srgb=true
	paint.roughness=.86
	paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	paint.specular_mode=BaseMaterial3D.SPECULAR_DISABLED
	add_child(lens)
	lens.current=true
	lens.fov=26
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("f5bd76")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("ffe5cb")
	env.ambient_light_energy=.55
	lens.environment=env
	var sun:=DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees=Vector3(-28,-36,0)
	sun.light_color=Color("ffdea9")
	sun.light_energy=.78
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=27.
	sun.shadow_normal_bias=.45
	panorama()
	field()
	for i in 2:
		var figure:=Rider.new()
		add_child(figure)
		figure.build(paint,i==1,first if i==0 else second)
		figure.rotation.y=PI*i
		riders.append(figure)
	pose(0.)

func batch(kit: Kit,unlit:=false) -> void:
	var inst:=MeshInstance3D.new()
	inst.mesh=kit.mesh()
	inst.material_override=paint
	if unlit:
		var ink:=paint.duplicate() as StandardMaterial3D
		ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		inst.material_override=ink
		inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)

func panorama() -> void:
	var kit:=Kit.new()
	for j in 128:
		var h: float=j*.129
		var col:=Color("ffd492").lerp(Color("528b9a"),smoothstep(0.,12.,h))
		kit.quad(Vector3(-45,h,-38),Vector3(45,h,-38),Vector3(45,h+.13,-38),Vector3(-45,h+.13,-38),Vector3.BACK,col)
	kit.oval(Vector3(-3.2,5.06,-33),Vector3(1.75,1.75,.1),Color("fff1b0"),48,12)
	for i in 12:
		kit.oval(Vector3(kit.rng.randf_range(-21,21),kit.rng.randf_range(3.,7.),-35),Vector3(kit.rng.randf_range(1.,4.),.09,.11),Color("fbe0b0"))
	for layer in 3:
		var z: float=-29+layer*7
		var span: float=5.-layer*.9
		var base: Color=[Color("a98678"),Color("856e64"),Color("4d5850")][layer]
		for i in range(-10,11):
			var x:=i*span
			var height:=kit.rng.randf_range(.50,1.07)*(4.9-layer*1.6)
			var peak:=Vector3(x,height,z+i*.054)
			var left:=Vector3(x-span*1.4,0,peak.z)
			var right:=Vector3(x+span*1.4,0,peak.z)
			var ridge:=Vector3(x+span*.22,0,peak.z+.3)
			kit.quad(peak,left,ridge,peak,Vector3.UP,base.lightened(.14))
			kit.quad(peak,ridge,right,peak,Vector3.UP,base)
			if layer==0 and height>3.:
				var snow:=Vector3.BACK*.03
				kit.quad(peak+snow,peak.lerp(left,.26)+snow,peak.lerp(ridge,.17)+snow,peak.lerp(right,.28)+snow,Vector3.UP,Color("f6daa3"))
	batch(kit,true)

func field() -> void:
	var kit:=Kit.new()
	kit.box(Vector3(0,-.062,-8),Vector3(70,.12,42),Color("a98353"))
	for i in 3000:
		var p:=Vector3(kit.rng.randf_range(-12,12),.003,kit.rng.randf_range(-9,4))
		var grass:=absf(p.z)>1.8
		var color:=Color("89723e") if grass else Color("ad8552")
		var c:=color.lightened(kit.rng.randf()*.17)
		var a:=Vector3.RIGHT*kit.rng.randf_range(.05,.42)
		var b:=Vector3.BACK*.085
		kit.quad(p-a,p+b,p+a,p-b,Vector3.UP,c)
		if grass:
			var h:=kit.rng.randf_range(.07,.25)
			kit.quad(p,p+Vector3(.055,h,0),p+Vector3(.048,0,0),p,Vector3.UP,Color("d9b55f"))
	for side: int in [-1,1]:
		var tint: Color=(Kit.COAT if side<0 else Kit.RUST).darkened(.28)
		for i in 28:
			var x: float=side*(1.65+(i%14)*.6)
			var z: float=-5.9-float(i%3)*.21-(1.07 if i>=14 else 0.)
			var p:=Vector3(x,0,z)
			var height:=kit.rng.randf_range(.96,1.19)
			var coat:=tint.lerp(Color("675340"),kit.rng.randf_range(.05,.58))
			for boot: float in [-.106,.106]:
				kit.beam(p+Vector3(boot,.01,0),p+Vector3(boot,.46,0),.118,Kit.BOOT)
				kit.beam(p+Vector3(boot,.90,0),p+Vector3(boot*2,.65,.085),.119,coat)
			kit.turn(p+Vector3.UP*.27,height-.27,.225,.146,coat,10)
			kit.turn(p+Vector3.UP*.65,.06,.196,.199,Kit.BOOT,10)
			kit.oval(p+Vector3(-.1,.74,.156),Vector3(.233,.233,.068),Color("484440"),10,6)
			kit.oval(p+Vector3(-.1,.74,.224),Vector3(.055,.055,.034),Kit.GOLD,8,5)
			kit.oval(p+Vector3.UP*(height+.114),Vector3(.13,.164,.135),Kit.SKIN.darkened(.21))
			kit.turn(p+Vector3.UP*(height+.173),.19,.18,.035,Kit.BOOT)
			kit.beam(p+Vector3(.195,0,0),p+Vector3(.081,2.13+.16*sin(i*31.),0),.029,Kit.BOOT)
		for i in 4:
			var root:=Vector3((3.25+i*1.94)*side,0,-6.5)
			var tip:=root+Vector3.UP*(3.26+.39*cos(5.*i))
			kit.beam(root,tip,.049,Kit.BOOT)
			kit.oval(tip,Vector3(.076,.132,.076),Kit.GOLD)
			for j in 8:
				var a:=tip+Vector3(.16*j,-.18+.074*sin(j*.9),.165*sin(j*.68))
				var b:=tip+Vector3(.16*(j+1),-.18+.074*sin((j+1)*.9),.165*sin((j+1)*.68))
				kit.quad(a,b,b-Vector3.UP*.68,a-Vector3.UP*.68,Vector3.BACK,tint)
				kit.quad(a-Vector3.UP*.68,b-Vector3.UP*.68,b-Vector3.UP*.73,a-Vector3.UP*.73,Vector3.BACK,Kit.GOLD)
	batch(kit)

func pose(t: float) -> void:
	var zoom:=smoothstep(.1,HIT,t)-smoothstep(HIT+.43,DURATION,t)
	var slide:=smoothstep(HIT+.29,DURATION,t)*(1. if won else -1.)
	lens.position=Vector3(.62*slide,1.93-.33*zoom,12.6-4.65*zoom)
	lens.look_at(Vector3(1.77*slide,1.42,-.16))
	var d:=2.6*t+.24*t*t
	var rest:=maxf(0.,t-HIT)
	d-=.81*rest*rest
	for i in 2:
		var victor:=won==(i==0)
		var side:=1 if i==0 else -1
		var travel:=d+(.20 if victor else -.16)*rest*rest
		riders[i].position=Vector3(side*(travel-5.74),0,side*.565)
		riders[i].pose(travel,t,victor)
