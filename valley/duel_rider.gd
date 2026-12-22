extends Node3D
## Local +X faces the other rider. Hooves follow the distance travelled, so
## slowing down the camera at the crossing also slows the stride and the dust.
const Kit=preload("res://valley/company.gd")
const GOLD:=Kit.GOLD
const BOOT:=Kit.BOOT
const STEEL:=Color("b8ccc9")
var mount: MeshInstance3D
var rider: MeshInstance3D
var lance: MeshInstance3D
var legs: Array[MeshInstance3D]=[]
var dust: Array[MeshInstance3D]=[]
var paint: Material

func part(parent: Node3D,kit: Kit) -> MeshInstance3D:
	var inst:=MeshInstance3D.new()
	inst.mesh=kit.mesh()
	inst.material_override=paint
	parent.add_child(inst)
	return inst

func build(mat: Material,enemy: bool,portrait: int) -> void:
	paint=mat
	var coat:=Kit.RUST if enemy else Kit.COAT
	if portrait==6: coat=Color("2a5b8b")
	if portrait==7: coat=Color("39795b")
	var hide:=Color("6b3926") if enemy else Color("cda86e")
	var kit:=Kit.new()
	kit.horse(1 if enemy else 2,coat)
	for side: int in [-1,1]:
		var z:=.344*side
		kit.beam(Vector3(.5,1.29,z),Vector3(.42,.8,z),.06,BOOT)
		kit.oval(Vector3(.5,1.15,z),Vector3(.07,.07,.028),GOLD)
		kit.oval(Vector3(1.17,1.54,.12*side),Vector3(.066,.058,.042),BOOT)
		kit.beam(Vector3(.98,1.99,.12*side),Vector3(1.15,1.55,.147*side),.043,BOOT)
		kit.beam(Vector3(1.2,1.747,.16*side),Vector3(1.06,1.50,.12*side),.035,GOLD)
		kit.oval(Vector3(1.04,1.83,.167*side),Vector3.ONE*.037,Color("191517"))
		kit.oval(Vector3(1.051,1.841,.195*side),Vector3.ONE*.011,Color.WHITE)
		for i in 4:
			kit.oval(Vector3(-.42+.20*i,1.00,.349*side),Vector3(.041,.056,.02),GOLD)
	mount=part(self,kit)
	kit=Kit.new()
	kit.person(true,enemy)
	# Helmet, belt, cloak and a round shield on the outside arm.
	kit.turn(Vector3(0,2.194,0),.072,.242,.23,GOLD)
	kit.turn(Vector3(0,2.266,0),.214,.224,.042,STEEL if portrait in [0,4,6] else coat)
	kit.oval(Vector3(-.114,2.53,0),Vector3(.195,.05,.045),coat,10,6,-.25)
	kit.oval(Vector3(.066,1.606,.312),Vector3(.357,.369,.084),GOLD,18,11)
	kit.oval(Vector3(.066,1.606,.332),Vector3(.323,.336,.091),coat.darkened(.35),18,11)
	kit.oval(Vector3(.066,1.606,.413),Vector3(.105,.106,.053),GOLD)
	for i in 10:
		var phi:=TAU*i/10.
		kit.oval(Vector3(.066+.26*cos(phi),1.606+.26*sin(phi),.39),Vector3.ONE*.026,GOLD)
	kit.oval(Vector3(-.30,1.57,0),Vector3(.55,.084,.306),coat,12,6,.45)
	for side: int in [-1,1]:
		kit.oval(Vector3(.119,2.125,.154*side),Vector3(.045,.022,.023),BOOT)
		kit.beam(Vector3(.011,2.28,.207*side),Vector3(-.036,2.01,.187*side),.055,BOOT)
		kit.oval(Vector3(-.02,1.837,.216*side),Vector3(.186,.098,.117),Color("566670"))
	rider=part(mount,kit)
	kit=Kit.new()
	kit.beam(Vector3(-.93,0,0),Vector3(2.08,0,0),.045,Color("62361f"))
	for x: float in [-.91,.12,1.62,1.87]:
		kit.beam(Vector3(x,0,0),Vector3(x+.09,0,0),.061,GOLD)
	kit.oval(Vector3(2.09,0,0),Vector3(.245,.061,.049),STEEL)
	kit.quad(Vector3(1.84,0,0),Vector3(1.76,-.251,.025),Vector3(1.18,-.19,.08),Vector3(1.34,-.105,0),Vector3.BACK,coat)
	lance=part(rider,kit)
	lance.position=Vector3(.344,1.606,-.191)
	for leg in 4:
		for j in 4:
			kit=Kit.new()
			if j==3: kit.oval(Vector3.ZERO,Vector3(.105,.07,.084),Color("281b19"))
			else:
				var width: float=[.117,.069,.052][j]
				kit.oval(Vector3.ZERO,Vector3(width,width,.63),hide if j<2 else BOOT,9,6)
			legs.append(part(self,kit))
	for i in 9:
		kit=Kit.new()
		kit.oval(Vector3.ZERO,Vector3.ONE,Color("b4936b"),7,5)
		var puff:=part(self,kit)
		puff.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var particle:=paint.duplicate() as StandardMaterial3D
		particle.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		particle.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		puff.material_override=particle
		dust.append(puff)

func bone(index: int,a: Vector3,b: Vector3) -> void:
	var orientation:=Basis.looking_at(b-a,Vector3.BACK)
	legs[index].transform=Transform3D(orientation*Basis.from_scale(Vector3(1,1,a.distance_to(b))),a.lerp(b,.5))

func pose(distance: float,t: float,victor: bool) -> void:
	var phase:=distance/2.26
	var roll:=sin(phase*TAU)
	var crossed:=smoothstep(1.53,2.12,t)
	var recoil:=sin(crossed*PI)
	mount.position.y=.052*roll
	mount.rotation.z=.039*cos(phase*TAU)
	rider.position.y=.038*sin(phase*TAU-.8)
	rider.rotation.z=.018*roll+(.018 if victor else .122)*recoil
	rider.position.x=rider.rotation.z*1.35
	var aim:=smoothstep(.1,1.19,t)
	lance.rotation=Vector3(0,.265*aim,.85-.72*aim+crossed*(0.77 if victor else -.63))
	for i in 4:
		var s:=1. if i<2 else -1.
		var z:=.183 if i%2 else -.183
		var beat:=fposmod(phase+(0.46 if s<0 else 0.)+.137*(i%2),1.)
		var air:=clampf((beat-.35)/.65,0.,1.)
		var reach:=.395-2.26*beat if beat<=.35 else -.396+.791*smoothstep(0.,1.,air)
		var p:=mount.transform*Vector3(.528*s,.97,z)
		var hoof:=Vector3(.52*s+reach,.066+.285*sin(PI*air),z)
		var knee:=p.lerp(hoof,.48)+Vector3.RIGHT*s*(.093+.194*sin(PI*air))
		var joint:=knee.lerp(hoof,.77)-Vector3.RIGHT*.067
		bone(i*4,p,knee)
		bone(i*4+1,knee,joint)
		bone(i*4+2,joint,hoof)
		legs[i*4+3].position=hoof
	for i in dust.size():
		var age:=fposmod(phase*.9+i/9.,1.)
		dust[i].position=Vector3(-.44-2.*age,.10+age*.29,sin(i*17.)*.36)
		dust[i].scale=Vector3(.22,.12,.145)*(.35+age)
		var particle:=dust[i].material_override as StandardMaterial3D
		particle.albedo_color.a=.245*(1.-age)
