extends RefCounted
## Correct the flat-ground animation on ramps. Every pose starts from the baked clip.
const Surface=preload("res://valley/surface.gd")
var ground: Surface
var rig: Skeleton3D
var legs: Array[PackedInt32Array]=[]
var sole: Array[Vector3]=[]
# Treat feet already on the ground when the clip starts as planted.
var planted:=-1
var chest: int
var chest_offset:=Vector3.ZERO
var lengths:=PackedFloat32Array()
var targets:=PackedFloat32Array()
var saved: Dictionary[int,Quaternion]={}

func _init(bones: Skeleton3D,field: Surface) -> void:
	rig=bones
	chest=rig.find_bone("Trunk")
	ground=field
	var names:=["FrontRight","FrontLeft","HindRight","HindLeft"] if rig.find_bone("FrontRightFoot")>=0 else ["Left","Right"]
	targets.resize(names.size())
	for leg in names:
		var end:=rig.find_bone(leg+"Foot")
		var shin:=rig.get_bone_parent(end)
		var fore:=rig.get_bone_parent(shin)
		var upper:=rig.get_bone_parent(fore)
		var links:=PackedInt32Array([fore,shin,end] if upper==chest else [upper,fore,shin,end])
		legs.append(links)
		var reach:=0.
		for member in links.slice(1):
			reach+=rig.get_bone_rest(member).origin.length()
		lengths.append(reach)
		var bind:=rig.get_bone_global_rest(end)
		var p:=bind.origin
		p.y=0.
		sole.append(bind.affine_inverse()*p)

func clear() -> void:
	for i: int in saved: rig.set_bone_pose_rotation(i,saved[i])
	saved.clear()
	if chest_offset!=Vector3.ZERO:
		rig.set_bone_pose_position(chest,rig.get_bone_pose_position(chest)-chest_offset)
		chest_offset=Vector3.ZERO

static func joint(a: Vector3,b: Vector3,elbow: Vector3,d1: float,d2: float) -> Vector3:
	var direction:=b-a
	var d:=maxf(.001,direction.length())
	direction/=d
	var forward:=(d*d+d1*d1-d2*d2)/(2.*d)
	var height:=sqrt(maxf(0.,d1*d1-forward*forward))
	var across:=(elbow-a).slide(direction)
	if across.length_squared()<.000001: across=direction.cross(Vector3.BACK)
	return a+direction*forward+across.normalized()*height

func adjust(frame: Transform3D,walker: StringName=&"") -> void:
	var contacts:=0
	var up:=frame.basis.inverse()*Vector3.UP
	var down:=0.
	for k in legs.size():
		var ids:=legs[k]
		var ankle:=rig.get_bone_global_pose(ids[-1])
		var foot:=ankle*sole[k]
		# Measure the strike on the flat clip, then emit the corrected position.
		if not walker.is_empty():
			var bit:=1<<k
			if foot.y>.031: planted&=~bit
			elif foot.y<.009 and (planted&bit)==0:
				contacts|=bit
				planted|=bit
		var expected:=frame*Vector3(foot.x,0.,foot.z)
		var p:=Vector2(expected.x,expected.z)
		targets[k]=clampf(ground.support(p).y-expected.y,-.184,.204)
		if targets[k]>=-.001: continue
		# Lower the whole load if even a straight leg could not reach the road.
		var delta:=ankle.origin+up*targets[k]-rig.get_bone_global_pose(ids[0]).origin
		var height:=-delta.dot(up.normalized())
		var flat_sq:=delta.length_squared()-height*height
		var max_y:=sqrt(maxf(.0001,pow(lengths[k]-.002,2)-flat_sq))
		down=maxf(down,height-max_y)
	if down>0.:
		chest_offset=-up.normalized()*minf(.14,down)
		rig.set_bone_pose_position(chest,rig.get_bone_pose_position(chest)+chest_offset)
	for k in legs.size():
		var dy:=targets[k]+chest_offset.length()/up.length()
		if absf(dy)<.002: continue
		var ids:=legs[k]
		var ankle:=rig.get_bone_global_pose(ids[-1])
		var a:=rig.get_bone_global_pose(ids[0])
		var b:=rig.get_bone_global_pose(ids[1])
		var ab:=a.origin.distance_to(b.origin)
		var goal: Vector3=ankle.origin+dy*up
		if ids.size()==3:
			var shank:=b.origin.distance_to(ankle.origin)
			var knee:=joint(a.origin,goal,b.origin,ab,shank)
			orient(ids,[a,b,ankle],[a.origin,knee,goal])
			continue
		var c:=rig.get_bone_global_pose(ids[2])
		var bc:=b.origin.distance_to(c.origin)
		var cd:=c.origin.distance_to(ankle.origin)
		var reach:=a.origin.distance_to(goal)
		var flex:=clampf((bc+cd-b.origin.distance_to(ankle.origin))/maxf(.001,ab+bc+cd-a.origin.distance_to(ankle.origin)),.03,.96)
		if reach>ab+bc+cd-.001:
			goal=a.origin+a.origin.direction_to(goal)*(ab+bc+cd-.001)
			reach=ab+bc+cd-.001
		var middle:=bc+cd-flex*(ab+bc+cd-reach)
		var u:=joint(a.origin,goal,b.origin,ab,middle)
		var v:=joint(u,goal,c.origin,bc,cd)
		orient(ids,[a,b,c,ankle],[a.origin,u,v,goal])

	if contacts:
		for k in legs.size():
			if contacts&(1<<k):
				var pos:=frame*rig.get_bone_global_pose(legs[k][-1])*sole[k]
				ground.footfall(pos,frame.basis.x,walker)

func orient(ids: PackedInt32Array,rest: Array[Transform3D],next: Array[Vector3]) -> void:
	var parent:=rig.get_bone_global_pose(rig.get_bone_parent(ids[0])).basis.get_rotation_quaternion()
	for i in ids.size():
		var rot:=rest[i].basis.get_rotation_quaternion()
		if i+1<ids.size():
			var prev:=rest[i].origin.direction_to(rest[i+1].origin)
			var aim:=next[i].direction_to(next[i+1])
			rot=Quaternion(prev,aim)*rot
		saved[ids[i]]=rig.get_bone_pose_rotation(ids[i])
		rig.set_bone_pose_rotation(ids[i],(parent.inverse()*rot).normalized())
		parent=rot
