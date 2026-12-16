extends RefCounted
## Statically batch a whole settlement, including its small trim, into one surface.
var vertices:=PackedVector3Array()
var normals:=PackedVector3Array()
var colors:=PackedColorArray()
var indices:=PackedInt32Array()
var footprints: Array[Vector4]=[]
var rng:=RandomNumberGenerator.new()

func _init() -> void:
	rng.seed=1465

func mesh() -> ArrayMesh:
	var a: Array=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=vertices
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_COLOR]=colors
	a[Mesh.ARRAY_INDEX]=indices
	var model:=ArrayMesh.new()
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	model.set_meta("footprints",footprints)
	return model

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3,col: Color) -> void:
	var i:=vertices.size()
	vertices.append_array([a,b,c,d])
	normals.append_array([n,n,n,n])
	colors.append_array([col,col,col,col])
	indices.append_array([i,i+1,i+2,i,i+2,i+3])

func block(p: Vector3, span: Vector3, color: Color, frame: Basis) -> void:
	var x:=frame.x*span.x*.5
	var y:=frame.y*span.y*.5
	var z:=frame.z*span.z*.5
	for signum in [-1.,1.]:
		var a: Vector3=x*signum
		var b: Vector3=y*signum
		var c: Vector3=z*signum
		quad(p+a-y-z,p+a+y-z,p+a+y+z,p+a-y+z,frame.x*signum,color)
		quad(p+b-z-x,p+b-z+x,p+b+z+x,p+b+z-x,frame.y*signum,color)
		quad(p+c-x-y,p+c+x-y,p+c+x+y,p+c-x+y,frame.z*signum,color)

func box(p: Vector3,span: Vector3,color: Color,yaw:=0.) -> void:
	if p.y-span.y*.5<.08 and span.y>.15 and span.x>.25:
		var bounds: Vector3=Basis(Vector3.UP,yaw)*span
		footprints.append(Vector4(p.x,p.z,absf(bounds.x)*.62+.21,absf(bounds.z)*.62+.21))
	block(p,span,color,Basis(Vector3.UP,yaw))

func beam(a: Vector3,b: Vector3,w: float,col: Color) -> void:
	var axis:=(b-a).normalized()
	var guide:=Vector3.UP if absf(axis.y)<.96 else Vector3.RIGHT
	block((a+b)*.5,Vector3(w,w,a.distance_to(b)),col,Basis.looking_at(axis,guide))

# A turned shape with independent top and bottom radius. Suitable for a tapered
# tower, a pottery kiln, a yurt roof or a thin ring of tilework.
func turn(p: Vector3,h: float,base: float,top: float,col: Color,sides:=20,ribs:=0.) -> void:
	if p.y<.1 and base>.18:
		footprints.append(Vector4(p.x,p.z,base+.17,base+.17))
	var start:=vertices.size()
	for i in sides+1:
		var phi:=TAU*i/sides
		var radial:=Vector3(cos(phi),0,sin(phi))
		var normal:=(radial*h+Vector3.UP*(base-top)).normalized()
		var k:=1.-ribs*(i%2)
		var shade:=col*(1.-2.6*ribs*(i%2))
		vertices.append(p+radial*(base*k))
		vertices.append(p+Vector3.UP*h+radial*(top*k))
		normals.append_array([normal,normal])
		colors.append_array([shade,shade])
		if i>0:
			var j:=start+2*i
			indices.append_array([j-2,j,j+1,j-2,j+1,j-1])
	if top<=0.: return
	var center:=p+Vector3.UP*h
	for i in sides:
		quad(center,vertices[start+2*i+1],vertices[start+2*i+3],center,Vector3.UP,col)

func oval(p: Vector3,r: Vector3,col: Color,sides:=10,rings:=7,angle:=0.) -> void:
	var start:=vertices.size()
	var frame:=Basis(Vector3.BACK,angle)
	if p.y-r.y<.17 and r.x>.13:
		footprints.append(Vector4(p.x,p.z,r.x+.07,r.z+.08))
	for row in rings+1:
		var lat:=PI*(float(row)/rings-.5)
		for j in sides:
			var dir:=Vector3(cos(lat)*cos(j*TAU/sides),sin(lat),cos(lat)*sin(j*TAU/sides))
			vertices.append(p+frame*(r*dir))
			normals.append(frame*(dir/r).normalized())
			colors.append(col)
			if row==0: continue
			var a:=start+row*sides+j
			var b:=start+row*sides+(j+1)%sides
			indices.append_array([a-sides,b-sides,b,a-sides,b,a])

func arch(p: Vector3,w: float,h: float,col: Color) -> void:
	# Inlaid pointed niche in the local +Z facade.
	var left:=p-Vector3.RIGHT*w*.5
	var right:=p+Vector3.RIGHT*w*.5
	for i in 9:
		var t: float=i/8.
		var rise:=h*(.52+.48*t)
		var side:=Vector3.RIGHT*w*.5*(1.-t*t)
		var l:=p+Vector3.UP*rise-side
		var r:=p+Vector3.UP*rise+side
		quad(left,right,r,l,Vector3.BACK,col)
		left=l
		right=r
