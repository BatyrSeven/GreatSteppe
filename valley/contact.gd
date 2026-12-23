extends RefCounted
## One texture for all regions. R support, G foot traffic, B animal contacts,
## A premultiplied order within the flock. Packing a camp moves only a uniform.
const World=preload("res://valley/geography.gd")
const Workshop=preload("res://valley/workshop.gd")
const Flock=preload("res://valley/flock.gd")
const Orbit=preload("res://valley/orbit.gd")
const TILES:=["ShuWall","Farm","Pottery","Royal","Clan","Royal"]
const WIDTH:=768
const HEIGHT:=384
const PIXELS:=12.
const PLOTS:=26
const STALL:=Vector4(-2.127,4.207,1.123,.362)
const LANE: Array[Vector4]=[
	Vector4(.282,3.454,1.17,1.481),Vector4(.967,4.344,1.02,1.063),
	Vector4(2.082,3.775,1.983,.577),Vector4(4.205,3.832,1.274,.719),
	Vector4(-3.765,4.055,.763,.779),Vector4(-4.372,2.556,.487,1.336),
	Vector4(-3.564,-.829,1.134,.572),Vector4(-2.748,1.051,.881,.706),
	Vector4(2.853,-1.054,.894,.722),Vector4(3.861,.134,.936,.553),
	Vector4(2.892,1.001,.581,1.128),Vector4(1.679,2.153,1.385,.573)]
var ink:=PackedByteArray()
var contact: ImageTexture
var visible:=PackedVector4Array()
var anchors: Array[MeshInstance3D]=[]
var types:=PackedInt32Array()
var ids:=PackedInt32Array()
var count:=-1

func stamp(tile: int,foot: Vector4,channel: int,value: float,order: int=0) -> void:
	var r:=Vector2(foot.z,foot.w)*PIXELS
	var p:=Vector2(foot.x,foot.y)*PIXELS+Vector2(128+tile%3*256,96+floori(tile/3.)*192)
	var end:=p+r*1.24
	var first:=p-r*1.24
	for y in range(floori(first.y),ceili(end.y)):
		for x in range(floori(first.x),ceili(end.x)):
			var d:=((Vector2(x+.5,y+.5)-p)/r).length()
			var weight:=roundi(255.*value*(1.-smoothstep(.61 if channel==0 else .42,1.22,d)))
			var i:=(y*WIDTH+x)*4+channel
			if weight<=ink[i]: continue
			ink[i]=weight
			if channel==2: ink[i+1]=roundi(weight*(order+.5)*.1)

func setup(sites: Node3D,material: ShaderMaterial) -> void:
	ink.resize(WIDTH*HEIGHT*4)
	for tile in TILES.size():
		var key: String=TILES[tile]
		for item: Vector4 in sites.art.library[key+"Near"].get_meta("footprints"):
			stamp(tile,item,0,1.)
		if tile<3: continue
		for foot: Vector4 in LANE: stamp(tile,foot,1,.648)
		if tile==5:
			stamp(tile,STALL,0,1.)
			stamp(tile,Vector4(-1.621,4.866,2.217,.705),1,.729)
		for i in Flock.PRIORITY.size():
			stamp(tile,Workshop.GROUND[i+10],2,1.,Flock.PRIORITY[i])
	var tex:=Image.create_from_data(WIDTH,HEIGHT,false,Image.FORMAT_RGBA8,ink)
	ink.clear()
	tex.generate_mipmaps()
	contact=ImageTexture.create_from_image(tex)
	material.set_shader_parameter("contact",contact)
	for id in range(6,World.SPAN):
		if id==11: continue
		anchors.append(sites.models[id-6] if id<=10 else sites.outposts[id])
		ids.append(id)
		types.append((3 if id==9 else 4) if sites.flocks.has(id) else id%3)

func project(sites: Node3D,cam: Orbit,material: ShaderMaterial) -> void:
	var next:=PackedVector4Array()
	var fade:=1.-smoothstep(42.,82.,cam.size)
	if fade>0.:
		var extent:=Vector2(cam.get_viewport().get_visible_rect().size.aspect(),1.)*(cam.size*.5)
		for index in anchors.size():
			var model:=anchors[index]
			if not model.visible: continue
			var id:=ids[index]
			var p:=model.global_position
			var k:=model.scale.x
			var local: Vector3=(p-cam.global_position)*cam.global_basis
			var margin:=12.*k
			if absf(local.x)>extent.x+margin or absf(local.y)>extent.y+margin: continue
			var tile:=types[index]
			var heads:=0
			if tile>=3:
				var group: Flock=sites.flocks[id]
				if group.transit: continue
				if id==9 and sites.stall.visible: tile=5
				heads=mini(group.head_count,6 if group.level==2 else 10)
			next.append(Vector4(p.x,p.z,1./k,float(tile)+.0625*heads))
	if next.size()!=count:
		count=next.size()
		material.set_shader_parameter("footprint_count",count)
	if count==0: return
	material.set_shader_parameter("footprint_fade",fade)
	if visible==next: return
	visible=next
	var data:=visible.duplicate()
	data.resize(PLOTS)
	material.set_shader_parameter("footprints",data)
