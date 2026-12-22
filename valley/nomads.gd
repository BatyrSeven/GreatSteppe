extends "res://valley/model_kit.gd"

const FELT:=Color("fff1cc")
const CREAM:=Color("e4c197")
const RED:=Color("b43524")
const WOOD:=Color("6f4225")
const GOLD:=Color("e8ad41")
const TEAL:=Color("0b6771")
const BLACK:=Color("412d21")

func yurt(p: Vector3,k: float,royal:=false) -> void:
	var band:=TEAL if royal else RED
	turn(p,k*.895,k*1.08,k*1.06,FELT,32)
	for y in [.09,.68,.86]:
		turn(p+Vector3.UP*y*k,.056*k,1.093*k,1.091*k,band,32)
	for i in 24:
		var angle:=i*TAU/24.
		var radial:=Vector3(sin(angle),0,cos(angle))
		var basis:=Basis(Vector3.UP,angle)*Basis(Vector3.BACK,PI*.25)
		var mark:=p+k*(radial*1.083+Vector3.UP*.406)
		block(mark,Vector3(.19,.19,.028)*k,band,basis)
		block(mark+radial*k*.023,Vector3(.086,.086,.029)*k,GOLD,basis)
	turn(p+Vector3.UP*.89*k,.22*k,1.126*k,1.04*k,CREAM,32)
	turn(p+Vector3.UP*1.108*k,.42*k,1.04*k,.46*k,FELT,32)
	turn(p+Vector3.UP*1.52*k,.089*k,.46*k,.31*k,CREAM,32)
	turn(p+Vector3.UP*1.609*k,.046*k,.294*k,.29*k,WOOD,24)
	for i in 12:
		var d:=Vector3(cos(i*TAU/12.),0,sin(i*TAU/12.))
		beam(p+(d*1.079+Vector3.UP*1.082)*k,p+(d*.42+Vector3.UP*1.561)*k,.028*k,WOOD if not royal else RED)
	var door:=p+k*Vector3(0,.435,1.091)
	box(door,Vector3(.633,.87,.15)*k,WOOD)
	box(door+Vector3.BACK*.097*k,Vector3(.47,.77,.07)*k,BLACK)
	for side in [-1,1]: box(door+k*Vector3(side*.253,0,.144),Vector3(.046,.79,.064)*k,GOLD)
	box(p+Vector3.BACK*1.526*k,Vector3(.714,.068,.95)*k,band)
	for z in [1.44,1.62]: box(p+Vector3(0,.042,z)*k,Vector3(.66,.023,.04)*k,CREAM)

func sheep(p: Vector3,facing: float) -> void:
	var dir:=Vector3(cos(facing),0,sin(facing))
	var sideways:=dir.cross(Vector3.UP)
	var fleece:=FELT.lerp(CREAM,rng.randf())
	oval(p+Vector3.UP*.36,Vector3(.401,.254,.30),fleece,8,6)
	var skull:=p+dir*.341+Vector3.UP*.401
	oval(skull,Vector3(.173,.195,.162),WOOD,7,5)
	for i in [-1,1]:
		oval(skull+sideways*i*.14+Vector3.UP*.091,Vector3(.091,.055,.078),BLACK,6,4)
		for j in [-1,1]:
			box(p+dir*i*.18+sideways*j*.119+Vector3.UP*.119,Vector3(.072,.30,.069),BLACK)

func camp(player: bool,market:=false,pen:=false) -> ArrayMesh:
	yurt(Vector3(0,0,-.36),1.93,player)
	for i in 7:
		var a:=TAU*(i-3)/8.
		yurt(Vector3(sin(a)*5.88,0,-cos(a)*3.71),rng.randf_range(.923,1.254))
	var pole:=Vector3(-1.8,0,-.67)
	turn(pole,5.97,.094,.072,WOOD,10)
	turn(pole+Vector3.UP*5.86,.18,.17,.16,GOLD)
	oval(pole+Vector3.UP*6.12,Vector3(.13,.22,.13),GOLD)
	if market:
		for x in [-2.93,-.95]:
			for z in [3.21,4.49]: turn(Vector3(x,0,z),1.71,.065,.065,WOOD,8)
		for i in 8:
			box(Vector3(-2.93+i*.281,1.72,3.85),Vector3(.281,.13,1.77),TEAL if i%2 else FELT)
			box(Vector3(-2.93+i*.281,1.58,4.72),Vector3(.281,.24,.063),TEAL if i%2 else FELT)
	if pen:
		for z in [1.1,5.37]:
			for x in [5.47,6.98,8.5]: turn(Vector3(x,0,z),.89,.06,.06,WOOD,7)
			for h in [.26,.66]: box(Vector3(6.985,h,z),Vector3(3.11,.089,.06),WOOD)
		for x in [5.47,8.5]:
			for h in [.26,.66]: box(Vector3(x,h,3.24),Vector3(.08,.10,4.28),WOOD)
	for i in 12:
		var spot:=Vector3(5.98+(i%3)*.99,0.,1.96+floori(i/3.)*.94)
		spot.x+=rng.randf_range(-.13,.13)
		spot.z+=rng.randf_range(-.18,.22)
		sheep(spot,rng.randf()*TAU)
	for i in 4:
		var p:=Vector3(-3.07+i*.63,0,1.96)
		box(p+Vector3.UP*.29,Vector3(.54,.576,.78),RED if i%2==0 else TEAL)
		box(p+Vector3.UP*.35,Vector3(.082,.53,.8),GOLD)
	return mesh()

func camel(variant: int) -> ArrayMesh:
	var hair: Color=[Color("b47138"),Color("d7a35a"),Color("976039"),Color("cc884a")][variant%4]
	var rug: Color=[TEAL,RED,Color("2e5574"),Color("873c29")][variant%4]
	oval(Vector3(0,1.04,0),Vector3(.768,.369,.317),hair,14)
	for side in [-1,1]:
		oval(Vector3(side*.41,1.35,0),Vector3(.276,.424,.263),hair,12,8,-side*.17)
		oval(Vector3(side*.474,.921,0),Vector3(.23,.29,.30),hair)
		var bag:=Vector3(0,1.043,side*.373)
		box(bag,Vector3(.756,.67,.148),rug)
		box(bag+Vector3.UP*.259,Vector3(.843,.11,.176),GOLD)
		oval(bag+Vector3.UP*.123,Vector3(.37,.28,.168),CREAM)
		for j in [-1,1]:
			box(bag+Vector3(j*.173,.109,0),Vector3(.056,.601,.334),WOOD)
		beam(bag+Vector3.UP*.3,Vector3(0,1.53,0),.087,rug)
	oval(Vector3(.677,1.065,0),Vector3(.39,.237,.221),hair)
	oval(Vector3(.971,1.404,0),Vector3(.168,.515,.156),hair,10,7,-.285)
	oval(Vector3(1.178,1.877,0),Vector3(.228,.192,.146),hair)
	oval(Vector3(1.398,1.822,0),Vector3(.188,.112,.111),hair.darkened(.18),10,7,-.26)
	beam(Vector3(-.68,1.1,0),Vector3(-.85,.556,.049),.065,hair)
	for side in [-1,1]:
		oval(Vector3(1.062,2.034,.075*side),Vector3(.056,.11,.038),hair,6,4,.3)
		oval(Vector3(1.227,1.919,.136*side),Vector3.ONE*.031,BLACK)
		beam(Vector3(.961,1.136,.14*side),Vector3(1.366,1.822,.113*side),.023,RED)
	return mesh()

const WAGON_POST:=Vector3(-1.,.68,-.70)
func cart(royal: bool,post:=false) -> ArrayMesh:
	if post:
		turn(WAGON_POST,3.52,.049,.042,WOOD,10)
		oval(WAGON_POST+Vector3.UP*3.555,Vector3(.082,.129,.082),GOLD)
	box(Vector3(0,.65,0),Vector3(2.21,.19,1.78),WOOD)
	for side in [-1,1]:
		box(Vector3(1.47,.73,.53*side),Vector3(2.15,.096,.12),WOOD)
		box(Vector3(0,.79,.844*side),Vector3(2.34,.205,.13),GOLD)
	if royal:
		var start:=vertices.size()
		yurt(Vector3(0,.74,0),.88,true)
		for i in range(start,vertices.size()):
			vertices[i]=vertices[i].rotated(Vector3.UP,-PI*.5)
			normals[i]=normals[i].rotated(Vector3.UP,-PI*.5)
	else:
		for i in 3:
			var p:=Vector3(-.72+i*.71,1.03,0)
			box(p,Vector3(.69,.6,1.49),TEAL if i==1 else RED)
			box(p,Vector3(.099,.62,1.52),GOLD)
		oval(Vector3(0,1.54,0),Vector3(1.08,.44,.69),FELT)
	return mesh()

func axle() -> ArrayMesh:
	beam(Vector3(0,0,-1.09),Vector3(0,0,1.09),.14,BLACK)
	for side in [-1,1]:
		var hub:=Vector3(0,0,side*.97)
		for i in 16:
			var a:=Vector3.RIGHT.rotated(Vector3.BACK,i*TAU/16.)
			var b:=Vector3.RIGHT.rotated(Vector3.BACK,(i+1)*TAU/16.)
			beam(hub+a*.525,hub+b*.525,.097,WOOD)
			if i%2==0: beam(hub,hub+a*.525,.052,CREAM)
		oval(hub,Vector3(.136,.136,.161),GOLD)
	return mesh()
