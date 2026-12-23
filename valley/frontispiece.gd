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


## Button decoration is deliberately separate from the interactive element.
## The Button still owns focus, shortcuts, accessibility and sounds.
class Plaque extends Control:
	var button: Button
	var primary:=false

	func shape(margin: float,corner: float) -> PackedVector2Array:
		var m:=margin
		var d:=margin+corner
		var x:=size.x
		var y:=size.y
		return PackedVector2Array([Vector2(m,d),Vector2(d,m),Vector2(x-d,m),
			Vector2(x-m,d),Vector2(x-m,y-d),Vector2(x-d,y-m),Vector2(d,y-m),
			Vector2(m,y-d),Vector2(m,d)])

	func diamond(cx: float,r: float,col: Color) -> void:
		var y:=size.y*.5
		draw_colored_polygon(PackedVector2Array([Vector2(cx-r*1.4,y),Vector2(cx,y-r),
			Vector2(cx+r*1.4,y),Vector2(cx,y+r)]),col)

	func _draw() -> void:
		var pressed:=button.get_draw_mode()==BaseButton.DRAW_PRESSED
		var lit:=button.is_hovered() or button.has_focus()
		var ink:=Color("5b3415") if primary else Color("dda65c") if lit else Color("89744a")
		var base:=Color("dfa756") if primary else Color("184443") if lit else Color("0b2426")
		var edge:=Color("edc582") if primary or lit else Color("846d43")
		if pressed: base=base.darkened(.14)
		elif button.is_hovered(): base=base.lightened(.12 if primary else .065)
		var a:=base.lightened(.26 if primary else .036)
		var b:=base.darkened(.05 if primary else .19)
		var corners:=shape(0.,10.)
		draw_polygon(corners.slice(0,8),PackedColorArray([a,a,a,a,b,b,b,b]))
		draw_polyline(corners,edge,1.25,true)
		draw_polyline(shape(3.5,8.),ink if primary or lit else Color("394039"),.95,true)
		for sign_x: float in [-1.,1.]:
			var x: float=size.x*.5+(size.x*.5-25.)*sign_x
			diamond(x,4.7,ink)
			diamond(x,2.,base)
			diamond(x-sign_x*10.,1.87,ink)
		if button.has_focus():
			draw_polyline(shape(-2.5,11.),Color("ffdf93"),1.62,true)
			for x: float in [-14.,size.x+14.]: diamond(x,5.5,Color("f8db99"))

static func finish(b: Button,gold: bool,font: Font) -> void:
	var die_cast:=Plaque.new()
	die_cast.primary=gold
	die_cast.button=b
	die_cast.mouse_filter=Control.MOUSE_FILTER_IGNORE
	die_cast.show_behind_parent=true
	b.add_child(die_cast)
	die_cast.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for style in ["normal","hover","pressed","focus","hover_pressed"]:
		b.add_theme_stylebox_override(style,StyleBoxEmpty.new())
	b.add_theme_font_override("font",font)
	b.add_theme_font_size_override("font_size",23 if gold else 20)
	for event: Signal in [b.focus_entered,b.focus_exited,b.mouse_entered,b.mouse_exited,b.button_down,b.button_up]:
		event.connect(die_cast.queue_redraw)
