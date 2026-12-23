extends Control
## The still boot plate and the live menu use the same artwork. The still
## is taken from the engine in tools/art/cover.gd. No timer on first load.

const WEAVE = preload("res://valley/art/loom.gdshader")
const GLINT = preload("res://valley/art/glint.gdshader")
const LETTERS = preload("res://valley/art/logotype.png")
const INK = Color("87673f")
const LEAF = Color("d4ab60")
const LIGHT = Color("f7dc9f")

var curtain:=false
var die: ShaderMaterial

func build(parent: Control,box: Vector2,center: Vector2,width: float,menu: bool) -> void:
	curtain=menu
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(self)
	size=box
	var loom:=ShaderMaterial.new()
	loom.shader=WEAVE
	loom.set_shader_parameter("curtain",menu)
	loom.set_shader_parameter("span",size)
	var cloth:=ColorRect.new()
	cloth.show_behind_parent=true
	cloth.mouse_filter=Control.MOUSE_FILTER_IGNORE
	cloth.material=loom
	add_child(cloth)
	cloth.size=size
	var title:=TextureRect.new()
	title.texture=LETTERS
	title.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	title.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	title.mouse_filter=Control.MOUSE_FILTER_IGNORE
	die=ShaderMaterial.new()
	die.shader=GLINT
	die.set_shader_parameter("stroke",560./width)
	title.material=die
	add_child(title)
	title.size=Vector2(width,width*368./560.)
	title.position=(center-title.size*.5).round()

func illuminate(seconds: float) -> void:
	if die: die.set_shader_parameter("phase",minf(1.2,fposmod(seconds,17.)*.55-.49))

func gem(c: Vector2,u: Vector2,a: float,b: float,col: Color) -> void:
	var v:=Vector2(-u.y,u.x)
	draw_colored_polygon(PackedVector2Array([c-u*a,c-v*b,c+u*a,c+v*b]),col)
	draw_line(c-u*a,c-v*b,LIGHT,.72,true)

func chain(c: Vector2,u: Vector2,w: float) -> void:
	var v:=Vector2(-u.y,u.x)
	for s: float in [-1.,1.]:
		draw_line(c+v*s*4.-u*(w-5.),c+v*s*4.+u*(w-5.),Color("846139af"),.86,true)
	draw_line(c-u*w,c+u*w,INK,1.35,true)
	draw_line(c-u*(w-.5),c+u*(w-.5),Color("ffe5a65b"),.58,true)
	for sign_x: float in [-1.,1.]:
		var arrow:=u*sign_x
		var end:=c+arrow*w
		gem(end,u,7.,7.,LEAF)
		gem(end,u,3.9,3.9,Color("184145"))
		gem(end-arrow*14.,u,5.,3.,INK)
		draw_line(end-arrow*18.,end-arrow*99.,Color("e2b261aa"),1.64,true)
		for d: float in [26.,32.,38.]:
			draw_circle(end-arrow*d,1.28,LEAF,true,-1,true)
		gem(c+arrow*21.,u,8.,4.,INK)
		for d: float in [34.,40.,46.]:
			draw_circle(c+arrow*d,1.35,LEAF,true,-1,true)
	gem(c,u,17.,9.,LEAF)
	gem(c,u,13.,6.5,Color("142c2e"))
	gem(c,u,7.,3.68,Color("357773"))

func _draw() -> void:
	var h:=size*.5
	if curtain:
		chain(Vector2(22.,h.y),Vector2.DOWN,h.y-22.)
	else:
		for sign_x: float in [-1.,1.]:
			chain(h+sign_x*Vector2(h.x-58.,0.),Vector2.DOWN,h.y-58.)
			chain(h+sign_x*Vector2(0.,h.y-58.),Vector2.RIGHT,h.x-58.)
