extends RefCounted
## Small irregular ring meshes for stones, trunks and crowns. Units are local.
var rng:=RandomNumberGenerator.new()
var st:=SurfaceTool.new()

func begin(seed_value: int) -> void:
	rng.seed=seed_value
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func vertex(p: Vector3, n: Vector3, c: Color, uv: Vector2) -> void:
	st.set_color(c)
	st.set_normal(n)
	st.set_uv(uv)
	st.add_vertex(p)

func body(origin: Vector3, span: Vector3, c: Color, profile: Array, sides: int, roughness: float, leaf:=false) -> void:
	var prior: Array[Vector3]=[]
	var phase:=0.0
	for k in profile.size():
		var ring: Array[Vector3]=[]
		var h: float=profile[k][0]
		for j in sides:
			var t:=phase+j*TAU/sides
			var radius: float=profile[k][1]*rng.randf_range(1.-roughness,1.+roughness)
			var local:=Vector3(cos(t)*radius,h+rng.randf_range(-1.,1.)*roughness*.22,sin(t)*radius)
			ring.append(origin+span*local)
		if k>0:
			for j in sides:
				var a:=prior[j-1]
				var b:=prior[j]
				var d:=ring[j-1]
				var e:=ring[j]
				var n:=(d-a).cross(b-a).normalized()
				if n.length_squared()<.01: n=(d-e).cross(e-b).normalized()
				var shade:=rng.randf_range(.86,1.09)
				var dark:=c*shade*lerpf(.68,1.,h)
				var lit:=c*shade*lerpf(.8,1.1,h)
				for pt: Vector3 in [a,b,d,b,e,d]:
					var norm:=n
					if leaf:
						var radial:=((pt-origin)/span-Vector3.UP*.41).normalized()
						norm=n.lerp(radial,.8).normalized()
					vertex(pt,norm,lit if pt==d or pt==e else dark,Vector2(float(leaf),.019*maxf(pt.y,0) if leaf else 0.))
		prior=ring
		phase+=roughness*.74

func fir() -> void:
	body(Vector3(0,-.32,0),Vector3(.093,2.76,.093),Color("745037"),[[0,1],[1,.27]],7,.02)
	var dark:=Color("244332")
	var pale:=Color("698548")
	# Asymmetrical whorls of hanging, upturned branch tips break up the silhouette.
	for k in 10:
		var y:=.74+k*.197
		var length:=.891-k*.076
		for i in 11:
			var a:=i*TAU/11.+k*1.736
			var outward:=Vector3(cos(a),0,sin(a))
			var crosswise:=outward.cross(Vector3.UP)
			var base:=Vector3.UP*y
			var end:=base+outward*length*rng.randf_range(.77,1.15)-Vector3.UP*(.13+length*.37)
			var mid:=base.lerp(end,.63)+Vector3.UP*.082
			var span:=crosswise*length*.33
			var col:=dark.lerp(pale,rng.randf_range(.08,.49)+.027*k)
			for side: int in [-1,1]:
				var edge:=mid+span*side-Vector3.UP*.16
				var tip:=end+span*side*.44-Vector3.UP*rng.randf_range(.03,.11)
				var norm:=(Vector3.UP+outward*.74+side*crosswise*.49).normalized()
				for point: Vector3 in [base,mid,edge,mid,tip,edge,mid,end,tip]:
					var uv:=Vector2(1.,.012*y)
					vertex(point,norm,col*.57 if point==base else col,uv)
	body(Vector3(0,2.,0),Vector3(.27,.79,.27),pale,[[0,.2],[.2,1],[.67,.45],[1,.01]],10,.33,true)

func mesh(kind: String) -> ArrayMesh:
	begin(kind.hash())
	match kind:
		"stone":
			body(Vector3.ZERO,Vector3(.72,.9,.53),Color("9e917c"),[[-.4,.67],[.05,1.],[.48,.84],[.73,.37],[.79,0]],6,.27)
		"willow","poplar":
			var tall:=kind=="poplar"
			body(Vector3(0,-.24,0),Vector3(.10,1.88,.1),Color("796042"),[[0,1],[1,.45]],6,.04)
			var shape:=[[0,.05],[.14,.74],[.36,1.],[.62,.86],[.86,.58],[1.,.06]]
			var scale:=Vector3(.46,2.6,.46) if tall else Vector3(.79,1.44,.79)
			var base:=Color("8fa034") if tall else Color("7c9435")
			body(Vector3(0,.5,0),scale,base,shape,11,.20,true)
			for i in 14:
				var turn:=i*2.4
				var cluster:=Vector3(cos(turn)*scale.x*.82,.32+rng.randf_range(.0,scale.y*.48),sin(turn)*scale.z*.82)
				var radius:=Vector3(scale.x*.40,scale.y*rng.randf_range(.37,.58),scale.z*.39)
				body(cluster,radius,base.lerp(Color("b4b340"),rng.randf()*.6),shape,7,.27,true)
		"pine":
			fir()
		"grass","flowers":
			var blossom:=kind=="flowers"
			for i in 8:
				var angle:=TAU*rng.randf()
				var side:=Vector3(cos(angle),0,sin(angle))
				var normal:=Vector3(-side.z,.54,side.x).normalized()
				var root:=side*rng.randf_range(0,.27)-Vector3.UP*.065
				var tip:=root+Vector3.UP*rng.randf_range(.19,.49)+side*.18
				var width:=Vector3(side.z,0,-side.x)*.054
				vertex(root-width,normal,Color("616831"),Vector2(1,0))
				vertex(root+width,normal,Color("62682b"),Vector2(1,0))
				vertex(tip,Vector3.UP,Color("d5bf66"),Vector2(1,.058))
				if blossom and i%2==0:
					var petal:=Color("faab33") if i>0 else Color("fbede4")
					for v in [tip-side*.065,tip+width*1.42,tip-width*1.42]:
						vertex(v,Vector3.UP,petal,Vector2(1,.058))
	return st.commit()
