extends "res://valley/model_kit.gd"

const SAND:=Color("d59354")
const SUN:=Color("efbf7e")
const WALL:=Color("bd7944")
const BRICK:=Color("995431")
const WOOD:=Color("674127")
const DARK:=Color("41291f")
const AZURE:=Color("068c9d")
const GLAZE:=Color("11b6bc")
const BLUE:=Color("125779")
const LAPIS:=Color("133751")
const IVORY:=Color("fbe4ac")
const GOLD:=Color("ffbe43")
const RED:=Color("ba462a")
const LEAF:=Color("657c27")

func poplar(p: Vector3,h: float) -> void:
	turn(p,h*.55,.07,.045,WOOD,6)
	for i in 5:
		var f:=i*2.4
		var r:=h*(.128-.012*i)
		oval(p+Vector3(cos(f)*r*.49,h*(.43+.074*i),sin(f)*r*.48),Vector3(r,h*.253,r),LEAF.lerp(Color("b1ba3b"),i*.135),9,6)

func house(x: float,z: float,w: float,h: float,d: float) -> void:
	var tint:=SAND.lerp(SUN,rng.randf()).lerp(BRICK,rng.randf()*.34)
	box(Vector3(x,h*.5-.04,z),Vector3(w,h+.1,d),tint)
	box(Vector3(x,h+.04,z),Vector3(w+.08,.12,d+.08),SUN)
	box(Vector3(x,h+.112,z),Vector3(w-.15,.035,d-.15),tint.darkened(.12))
	var front:=Vector3(x,.0,z+d*.5+.02)
	arch(front,.41,minf(.88,h*.86),DARK)
	for side in [-1,1]:
		box(front+Vector3(side*w*.32,h*.6,0),Vector3(.158,.27,.074),DARK)
		box(Vector3(x+side*w*.5,h*.65,z),Vector3(.053,.32,.23),WOOD)
	if rng.randf()<.45:
		box(Vector3(x+w*.2,h+.32,z-.22),Vector3(w*.49,.55,d*.53),tint)
		box(Vector3(x+w*.2,h+.63,z-.22),Vector3(w*.49+.09,.11,d*.53+.09),SUN)
	if w>1.77:
		for i in 5:
			box(front+Vector3((i-2)*.27,h*.87,.25),Vector3(.27,.09,.63),IVORY if i%2==0 else RED)

func tower(x: float,z: float,h: float,r: float) -> void:
	var foot:=Vector3(x,-.23,z)
	turn(foot,h,r*1.15,r,SAND)
	turn(foot+Vector3.UP*(h-.25),.13,r+.05,r+.11,WALL)
	turn(foot+Vector3.UP*(h-.12),.2,r+.11,r+.11,SUN)
	turn(foot+Vector3.UP*(h+.08),.04,r*.83,r*.83,BRICK)
	for i in 10:
		var t:=i*TAU/10
		var off:=Vector3(sin(t),0,cos(t))
		box(foot+off*r+Vector3.UP*(h+.21),Vector3(r*.37,.31,.24),SUN,t)
		if i%2==0:
			box(foot+off*(r*1.04)+Vector3.UP*(h-.65),Vector3(.095,.33,.1),DARK,t)

func wall(a: Vector3,b: Vector3) -> void:
	var delta:=b-a
	var angle:=atan2(-delta.z,delta.x)
	var p:=(a+b)*.5
	box(p+Vector3.UP*1.1,Vector3(delta.length(),2.53,.58),WALL,angle)
	box(p+Vector3.UP*2.36,Vector3(delta.length(),.19,.72),SUN,angle)
	var cells:=ceili(delta.length()/.61)
	for i in cells:
		box(a.lerp(b,(i+.5)/cells)+Vector3.UP*2.59,Vector3(.34,.32,.56),SAND,angle)

func portal(p: Vector3,w: float,h: float) -> void:
	box(p+Vector3.UP*h*.5,Vector3(w,h,.82),SUN)
	var face:=p+Vector3.BACK*.43
	box(face+Vector3.UP*h*.5,Vector3(w*.925,h*.96,.08),BLUE)
	box(face+Vector3.UP*h*.49+Vector3.BACK*.05,Vector3(w*.805,h*.85,.055),AZURE)
	arch(face+Vector3.BACK*.095,w*.765,h*.89,IVORY)
	arch(face+Vector3.BACK*.124,w*.708,h*.858,LAPIS)
	arch(face+Vector3.BACK*.153,w*.59,h*.75,DARK)
	arch(face+Vector3.BACK*.163,w*.52,h*.705,WOOD)
	for s in [-1,1]:
		for j in 9:
			var at:=face+Vector3(s*w*.429,(j+1)*h*.095,.086)
			block(at,Vector3(.125,.125,.07),IVORY if j%2==0 else GLAZE,Basis(Vector3.BACK,PI*.25))
	for i in 11:
		box(face+Vector3((i-5)*w*.076,h*.95,.068),Vector3(.119,.122,.05),GOLD if i%2==0 else IVORY)
	box(p+Vector3.UP*(h+.04),Vector3(w+.14,.16,1.),SUN)

func dome(p: Vector3,r: float) -> void:
	turn(p,r*.49,r*.84,r*.84,BLUE,36)
	for h in [.07,.38]:
		turn(p+Vector3.UP*(r*h),r*.063,r*.86,r*.86,GLAZE,36)
	for i in 32:
		var t:=TAU*i/32
		box(p+Vector3(sin(t),.285,cos(t))*r*.847,Vector3(r*.065,r*.15,r*.052),IVORY if i%2==0 else GLAZE,t)
	var last:=.88
	for j in 10:
		var phi:=(j+1)*PI/20.
		var rad:=cos(phi)*(.88+.36*sin(phi))
		turn(p+Vector3.UP*(r*(.48+j*.12)),.12*r,r*last,r*rad,AZURE.lerp(GLAZE,j*.074),72,.058)
		last=rad
	var fin:=p+Vector3.UP*r*1.68
	turn(fin,.36*r,.1*r,.012*r,GOLD,12)
	oval(fin+Vector3.UP*.15*r,Vector3.ONE*r*.091,GOLD)

func minaret(x: float,z: float,h: float) -> void:
	var p:=Vector3(x,0,z)
	turn(p,h,.65,.348,SAND)
	for band in [.24,.54,.78,.90]:
		var r: float=.68-.302*band
		turn(p+Vector3.UP*h*band,.17,r,r,BLUE)
		turn(p+Vector3.UP*(h*band+.14),.064,r,r,IVORY)
	turn(p+Vector3.UP*h,.23,.4,.638,SUN)
	turn(p+Vector3.UP*(h+.23),.12,.64,.64,GLAZE)
	turn(p+Vector3.UP*(h+.35),.6,.383,.383,DARK)
	for i in 8:
		var t:=TAU*i/8
		box(p+Vector3(.42*sin(t),h+.67,.42*cos(t)),Vector3(.13,.66,.13),SUN,t)
	turn(p+Vector3.UP*(h+.97),.13,.55,.54,SUN)
	turn(p+Vector3.UP*(h+1.1),.62,.49,.03,GLAZE)

func city() -> ArrayMesh:
	box(Vector3(0,-.12,0),Vector3(16.3,.32,11.76),Color("b18756"))
	var corners: Array[Vector3]=[Vector3(-8,0,-5.7),Vector3(8,0,-5.7),Vector3(8,0,5.7),Vector3(-8,0,5.7)]
	for i in 3: wall(corners[i-1],corners[i])
	wall(corners[3],Vector3(-5.6,0,5.7))
	wall(Vector3(-2.4,0,5.7),corners[2])
	for p in corners: tower(p.x,p.z,3.47,.945)
	for side in [-8.,8.]: tower(side,0,3.02,.73)
	tower(-1,-5.7,3.1,.76)
	tower(3.6,5.7,3.17,.78)
	portal(Vector3(-4,0,5.7),3.54,4.18)
	for x in [-5.94,-2.06]: tower(x,5.7,4.41,.797)
	# The high roof and central dome rise over an inner bazaar.
	box(Vector3(1.27,1.91,-1.97),Vector3(5.1,3.82,4.12),SAND)
	box(Vector3(1.27,3.85,-1.97),Vector3(5.4,.27,4.38),SUN)
	dome(Vector3(1.28,3.99,-2.02),2.14)
	portal(Vector3(1.27,0,.12),4.32,4.88)
	minaret(5.,-3.33,5.56)
	minaret(-5.7,-2.84,4.87)
	for z in [-4.,-1.87,.54,3.4]:
		for x in [-6.52,-4.36,-2.36,-.3,1.84,4.12,6.25]:
			if x>-2.7 and x<4 and z<1.: continue
			if x<-4. and z<-1. or (z<-1. and x>4.): continue
			if x< -2. and x> -6. and z>0: continue
			house(x,z,rng.randf_range(1.53,1.93),rng.randf_range(1.55,2.94),rng.randf_range(1.47,1.97))
	house(-3.51,-2.32,2.36,2.25,2.71)
	house(-3.36,.36,1.96,1.37,1.81)
	house(-6.42,-.42,1.56,1.69,2.10)
	house(-.55,1.64,1.43,1.26,1.22)
	house(5.81,-1.77,1.62,1.58,1.64)
	for i in 4:
		box(Vector3(-2.13,1.,1.23+i*.97),Vector3(1.37,.15,.89),[RED,IVORY,AZURE,SUN][i])
		for k in [-1,1]: box(Vector3(-2.13+k*.58,.49,1.23+i*.97),Vector3(.08,.9,.088),WOOD)
	for i in 8: poplar(Vector3(-7.+i*.51,.03,-4.43),rng.randf_range(2.5,4.45))
	for i in 4: poplar(Vector3(5.64+i*.45,.03,-3.19),rng.randf_range(2.63,3.72))
	for i in 4: poplar(Vector3(-7.2-i*.54,0.,-1.66+i*1.21),3.48)
	return mesh()

func plots() -> void:
	# Irrigated beds divided by a narrow aryk.
	for i in 3:
		for j in 2:
			var p:=Vector3(-4.16+4.15*i,.062,.75+j*2.17)
			box(p,Vector3(3.95,.125,2.05),Color("816039"))
			for line in 13:
				var plant: Color=[Color("dbab4a"),Color("75902e"),Color("afc448")][(i+j)%3]
				var size:=rng.randf_range(.15,.31)
				box(p+Vector3((line-6)*.295,.095,0),Vector3(.212,size,1.92),plant.lightened(rng.randf()*.09))
	for x in [-2.055,2.09]:
		box(Vector3(x,.083,1.78),Vector3(.16,.08,4.48),Color("438e8a"))
	for i in 3:
		var p:=Vector3(-5.1+i*.82,0,-1.28)
		turn(p,.69,.51,.46,Color("cb8b32"))
		turn(p+Vector3.UP*.68,.59,.55,.021,Color("efbe61"))

func kiln(p: Vector3) -> void:
	turn(p,1.05,1.07,.85,BRICK)
	turn(p+Vector3.UP,1.20,.86,.414,WALL)
	turn(p+Vector3.UP*2.16,.58,.415,.32,BRICK)
	turn(p+Vector3.UP*2.69,.14,.4,.4,SUN)
	turn(p+Vector3.UP*2.83,.02,.29,.29,DARK)
	arch(p+Vector3.BACK*1.05,.72,.91,DARK)
	arch(p+Vector3.BACK*1.077,.48,.48,Color("ef7229"))
	for i in 5:
		var jar:=p+Vector3(1.44,0,(i-1)*.52)
		oval(jar+Vector3.UP*.27,Vector3(.22,.323,.22),RED.lerp(SUN,.41))
		turn(jar+Vector3.UP*.48,.13,.117,.15,BRICK)

func village(grain: bool) -> ArrayMesh:
	for i in 8:
		var post:=Vector3(-4.67+.56*i,.221,-3.67)
		box(post,Vector3(.085,.49,.091),WOOD)
		if i<7: box(post+Vector3(.28,.082,0),Vector3(.57,.069,.062),WOOD)
	house(-2.6,-2.37,2.6,1.63,1.95)
	house(-.14,-2.57,2.1,1.25,1.91)
	house(2.44,-2.14,2.26,2.02,2.22)
	for i in 4: poplar(Vector3(3.96+.31*i,0,-3.48+i*.75),rng.randf_range(2.6,4.3))
	poplar(Vector3(-4.54,0,-3.),3.25)
	if grain: plots()
	else:
		kiln(Vector3(-3.3,0,.44))
		kiln(Vector3(-.37,0,1.84))
		house(2.68,1.34,2.18,1.75,2.19)
		for i in 6: box(Vector3(-3.96+.375*i,1.32,3.0),Vector3(.37,.15,1.1),AZURE if i%2 else IVORY)
		for x in [-4.,-2.1]:
			for z in [2.51,3.49]: box(Vector3(x,.66,z),Vector3(.072,1.32,.071),WOOD)
		for i in 7:
			oval(Vector3(-4.13+.31*i,.24,3.33),Vector3(.165,.234,.165),SAND,8,6)
	return mesh()
