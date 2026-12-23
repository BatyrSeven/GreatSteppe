extends SubViewport
## Private 3D view. Distance drives the gallop and hoof prints. One clock drives
## the camera, both poses and the impact irrespective of the campaign frame rate.
const Rider=preload("res://valley/duel_rider.gd")
const Field=preload("res://valley/duel_field.gd")
const HIT:=1.53
const DURATION:=3.65
const LANE:=.594
const APPROACH:=5.026
var lens:=Camera3D.new()
var riders: Array[Rider]=[]
var won:=false
var gap:=0.
var contact:=Vector3.ZERO
var field: Field
var prepared:=false

func _init(height:=1080) -> void:
	own_world_3d=true
	gui_disable_input=true
	fit(height)
	msaa_3d=Viewport.MSAA_2X
	transparent_bg=false

func fit(height: int) -> void:
	size=Vector2i(27,11)*clampi(roundi(height/16.875),48,96)

func prepare(art: RefCounted,grain: Texture2D,winter: float) -> void:
	if not field:
		add_child(lens)
		lens.current=true
		lens.near=.4
		lens.far=226.
		lens.fov=26.
		field=Field.new()
		add_child(field)
		field.begin(lens,grain,art,winter)
	elif not prepared:
		prepared=field.prepare(art)

func build(victory: bool,first: int,second: int,art: RefCounted,grain: Texture2D,winter: float,
		injury:=false,height:=1080) -> void:
	won=victory
	fit(height)
	while not prepared: prepare(art,grain,winter)
	field.weather(lens,winter)
	for i in 2:
		var figure:=Rider.new()
		add_child(figure)
		figure.build(art,i==1,first if i==0 else second,won==(i==0))
		figure.unfit=injury and not figure.victor
		figure.rotation.y=PI*i
		figure.position.z=LANE*(1. if i==0 else -1.)
		riders.append(figure)
	align()
	pose(0.)

func align() -> void:
	var champion:=riders[0 if won else 1]
	var rival:=riders[1 if won else 0]
	for figure in riders: figure.sample(APPROACH,0.)
	var delta:=champion.to_local(rival.boss())-champion.hand
	# Moving the two horses changes the longitudinal component alone.
	var reach:=sqrt(Rider.TIP*Rider.TIP-delta.y*delta.y-delta.z*delta.z)
	gap=(reach-delta.x)*.5
	champion.angle=Vector3(reach,delta.y,delta.z).normalized()
	# The weaker attack lifts above the shoulder of the other rider.
	rival.angle=Vector3(.962,.283,-.113).normalized()
	champion.position.x=-gap if won else gap
	rival.position.x=-champion.position.x
	contact=rival.boss()
	field.impact=contact
	if rival.unfit:
		var d:=travel(Rider.RELEASE,false)
		rival.position.x=(-1. if won else 1.)*(d-APPROACH-gap)
		rival.sample(d,Rider.RELEASE)
		rival.present(Rider.RELEASE)
		rival.release_pose=rival.lance.global_transform

static func travel(after: float,victor: bool) -> float:
	# Smooth to a brief slow motion at contact and accelerate back out.
	if after<0.:
		var t:=maxf(0.,-after-.094)
		return APPROACH+.507*after-(APPROACH-.507*HIT)*pow(t/(HIT-.094),1.37)
	var a:=maxf(0.,after-.073)
	return APPROACH+.507*after+(.0 if a==0. else (2.38 if victor else 1.912)*a*a/(a+.579))

func pose(t: float) -> void:
	var after:=t-HIT
	var zoom:=smoothstep(.0,HIT-.017,t)-.528*smoothstep(.29,1.39,after)
	var slide:=smoothstep(.359,DURATION-HIT,after)*(1. if won else -1.)
	var shake:=0. if after<=0. else sin(after*89.)*exp(-after*13.)*.106
	lens.position=Vector3(1.841*zoom+3.24*slide,1.66-.48*zoom+shake,15.41-7.97*zoom)
	lens.look_at(Vector3(3.062*slide-.236*zoom+shake,1.619-.263*zoom+.463*absf(slide),-.16))
	for i in 2:
		var figure:=riders[i]
		var side:=1. if i==0 else -1.
		var d:=travel(after,figure.victor)
		figure.position.x=side*(d-APPROACH-gap)
		figure.sample(d,after)
		figure.present(after)
		if figure.unfit and after>Rider.RELEASE: figure.let_fall(after-Rider.RELEASE)
		field.hooves(i,figure,d)
	if after>0. and after<.168: riders[0 if won else 1].glance(riders[1 if won else 0])
	field.wind(after)
