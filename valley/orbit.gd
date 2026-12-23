extends Camera3D

const HEIGHTS := [25.0,80.0,183.0,476.0]
const TILTS := [38.0,47.0,68.0,72.0]
const Surface=preload("res://valley/surface.gd")
const KEY_SPEED:=660.0
const BOOST:=2.15
var speed:=1.
var calm:=false
var velocity:=Vector2.ZERO
var ground: Surface
var focus:=Vector2.ZERO
var goal:=Vector2(0,-15)
var bearing:=0.0
var tilt:=52.0
var zoom_goal:=80.0
var scale_height:=80.0
var tilt_goal:=52.0
var yaw_goal:=0.0
var anchor:=Vector3.ZERO
var anchor_px:=Vector2.ZERO
var lock_zoom:=false
var drag:=0
var pressed:=Vector2.ZERO
var last:=Vector2.ZERO
var travelled:=false

func at(screen: Vector2) -> Vector3:
	return ground.hit(project_ray_origin(screen),project_ray_normal(screen))

func plane_offset(screen: Vector2, y: float) -> Vector2:
	var rect:=get_viewport().get_visible_rect().size
	var offset:=(screen-rect*.5)*size/rect.y
	var rad:=deg_to_rad(tilt)
	offset.y=offset.y/sin(rad)+y/tan(rad)
	return offset.rotated(-bearing)

func limit_center(v: Vector2) -> Vector2:
	# Keep the entire viewport on the relief, also at oblique angles.
	var rect:=get_viewport().get_visible_rect().size
	var diagonal:=Vector2(size*rect.x/rect.y,size/sin(deg_to_rad(tilt)))*.5
	var ext:=Vector2(absf(cos(bearing)),absf(sin(bearing)))
	# The near edge intersects elevated terrain sooner than a flat plane.
	diagonal.y+=30.0/tan(deg_to_rad(tilt))
	var bounds:=Vector2(ground.half-2,ground.half-2)-Vector2(ext.dot(diagonal),ext.dot(Vector2(diagonal.y,diagonal.x)))
	bounds=bounds.max(Vector2.ZERO).min(Vector2(335,220))
	return v.clamp(-bounds,bounds)

func aim() -> void:
	var aspect:=get_viewport().get_visible_rect().size.aspect()
	var max_size:=(ground.half-3.0-30.0/tan(deg_to_rad(tilt)))*2.0/sqrt(aspect*aspect+1.0/pow(sin(deg_to_rad(tilt)),2))
	size=minf(scale_height,max_size)
	if lock_zoom:
		goal=Vector2(anchor.x,anchor.z)-plane_offset(anchor_px,anchor.y)
		focus=goal
	focus=limit_center(focus)
	if lock_zoom: goal=focus
	rotation=Vector3(-deg_to_rad(tilt),bearing,0)
	# Only the slab between the highest crest and the bed of the river can be seen.
	# Tightening both planes also keeps the sun's orthogonal shadow map local.
	var slope:=deg_to_rad(tilt)
	var half_depth:=size*.5/tan(slope)
	var front:=half_depth+39./sin(slope)
	var distance:=maxf(243.,front+1.)
	var next_far:=distance+half_depth+3./sin(slope)
	var next_near:=distance-front
	if not is_equal_approx(far,next_far): far=next_far
	if not is_equal_approx(near,next_near): near=next_near
	position=Vector3(focus.x,0,focus.y)+basis.z*distance

func preset(level: int, instant:=false) -> void:
	lock_zoom=false
	velocity=Vector2.ZERO
	zoom_goal=HEIGHTS[level]
	tilt_goal=TILTS[level]
	if instant:
		tilt=tilt_goal
		scale_height=zoom_goal
		bearing=yaw_goal
		focus=goal
		aim()

# A call to arms starts with two distant standards. Frame the actual route,
# leaving room for the roster and badges even after rotating the map.
func frame_march(line: PackedVector2Array,sidebar: float) -> void:
	if line.is_empty(): return
	preset(2)
	var viewport:=get_viewport().get_visible_rect().size
	var bounds:=Rect2(line[0].rotated(yaw_goal),Vector2.ZERO)
	for point in line: bounds=bounds.expand(point.rotated(yaw_goal))
	var horizontal:=bounds.size.x*viewport.y/maxf(1.,viewport.x-sidebar-250.)
	var vertical:=(bounds.size.y+16.)*viewport.y/maxf(1.,viewport.y-325.)
	zoom_goal=clampf(maxf(horizontal,vertical),95.,476.)
	goal=(bounds.get_center()-Vector2(zoom_goal*sidebar*.5/viewport.y,3.)).rotated(-yaw_goal)

func home() -> void:
	goal=Vector2(0,-15)
	yaw_goal=0
	preset(1)

func zoom(k: float, pos: Vector2) -> void:
	var next:=clampf(zoom_goal*k,13.,510.)
	if next==zoom_goal: return
	velocity=Vector2.ZERO
	anchor=at(pos)
	anchor_px=pos
	lock_zoom=true
	tilt_goal=clampf(tilt_goal+(next-zoom_goal)*.25,34,78)
	zoom_goal=next

func keyboard(dir: Vector2, boost: bool, dt: float) -> void:
	if drag==MOUSE_BUTTON_LEFT or (velocity==Vector2.ZERO and dir==Vector2.ZERO): return
	# Integrate the exponential exactly, including the ramp up/down between frames.
	var target:=dir.normalized()*KEY_SPEED*speed*(BOOST if boost else 1.)
	var rate:=12. if dir!=Vector2.ZERO else 16.
	var change:=(target-velocity)*(1.-exp(-rate*dt))
	var shift:=target*dt-change/rate
	velocity+=change
	if velocity.length()<.45 and dir==Vector2.ZERO: velocity=Vector2.ZERO
	slide(shift)

func slide(delta_px: Vector2) -> void:
	lock_zoom=false
	goal=limit_center(focus+(plane_offset(delta_px,0)-plane_offset(Vector2.ZERO,0)))
	focus=goal
	aim()

func step(dt: float) -> void:
	var w:=1. if calm else 1.-exp(-dt*11.)
	bearing=lerp_angle(bearing,yaw_goal,w)
	tilt=lerpf(tilt,tilt_goal,w)
	scale_height=lerpf(scale_height,zoom_goal,w)
	focus=focus.lerp(goal,w)
	aim()
	if absf(scale_height-zoom_goal)<.001 and absf(tilt-tilt_goal)<.001:
		lock_zoom=false
