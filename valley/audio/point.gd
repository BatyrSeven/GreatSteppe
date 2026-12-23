extends AudioStreamPlayer3D
## The perspective of a listener hovering over the visible part of an
## orthographic map. Position each voice in the listener's coordinate system.
var location:=Vector3.ZERO
var level:=.0
var impact:=false
var theatre:=false
var follow: Node3D

func _ready() -> void:
	attenuation_model=ATTENUATION_DISABLED
	attenuation_filter_db=-3.
	attenuation_filter_cutoff_hz=10400.
	panning_strength=1.53
	max_db=.0
	bus=&"SFX"

static func screen(camera: Camera3D,p: Vector3,aspect: float) -> Vector2:
	var delta:=p-Vector3(camera.focus.x,0.,camera.focus.y)
	return Vector2(camera.basis.x.dot(delta)/aspect,camera.basis.y.dot(delta))*2./camera.size

static func gain(offset: Vector2,zoom: float) -> float:
	var edge:=maxf(absf(offset.x),absf(offset.y))
	var falloff:=1.-smoothstep(.67,1.43,edge)
	var focus:=.39+.61/(1.+.99*offset.length_squared())
	return focus*falloff*(1.-smoothstep(19.,87.,zoom))

func target(offset: Vector2,amount: float) -> void:
	var dx:=clampf(offset.x,-1.24,1.24)
	position=Vector3(dx*10.,clampf(offset.y,-1.,1.)*3.5,-7.)
	volume_db=level+linear_to_db(maxf(.0001,amount))

func track(camera: Camera3D,aspect: float,amount: float) -> void:
	if is_instance_valid(follow): location=follow.global_position
	var offset:=screen(camera,location,aspect)
	target(offset,gain(offset,camera.size)*amount)
