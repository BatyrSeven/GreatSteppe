extends SceneTree
## Native campaign typography and heraldry in separate Steamworks layouts.
## Original paintings, the stamp and the die remain independent assets.
const WIDTHS:={
	"header":Vector2i(920,430),
	"small":Vector2i(462,174),
	"main":Vector2i(1232,706),
	"vertical":Vector2i(748,896),
	"library":Vector2i(600,900),
	"library_header":Vector2i(920,430),
	"library_hero":Vector2i(3840,1240),
	"library_logo":Vector2i(1096,720),
	"shortcut":Vector2i(256,256),
	"app":Vector2i(184,184)
}
const LOGO=preload("res://valley/art/logotype.png")
const COIN=preload("res://valley/art/seal.png")
const GLINT=preload("res://valley/art/glint.gdshader")
const PATH:="res://docs/steam/art/"
var panels: Dictionary={}
var out: String
var viewport: SubViewport
var span: Vector2

func _initialize() -> void:
	call_deferred("run")

func sprite(source: Texture2D,dimensions: Vector2,pos: Vector2) -> TextureRect:
	var tile:=TextureRect.new()
	tile.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	tile.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tile.texture=source
	tile.position=pos.round()
	tile.size=dimensions.round()
	viewport.add_child(tile)
	return tile

func transparent(tile: TextureRect) -> void:
	# The store composites straight-alpha PNGs on arbitrary client themes.
	var program:=Shader.new()
	program.code="shader_type canvas_item; render_mode unshaded,blend_disabled; void fragment(){ COLOR=texture(TEXTURE,UV); }"
	var ink:=ShaderMaterial.new()
	ink.shader=program
	tile.material=ink

func scene(film: String,at: Vector2,amount:=1.) -> void:
	if not panels.has(film):
		var rgb:=Image.load_from_file(PATH+film+".png")
		if rgb==null:
			push_error("Missing art "+film)
			quit(2)
			return
		rgb.generate_mipmaps()
		panels[film]=ImageTexture.create_from_image(rgb)
	var tex: Texture2D=panels[film]
	var natural:=tex.get_size()
	var box:=natural*maxf(span.x/natural.x,span.y/natural.y)*amount
	sprite(tex,box,(span-box)*at)

func mast(width: float,at: Vector2,compact:=false) -> void:
	var print_plate: Texture2D=LOGO
	if compact:
		var nameplate:=AtlasTexture.new()
		nameplate.atlas=LOGO
		nameplate.region=Rect2(0,461,2240,1005)
		print_plate=nameplate
	var box:=print_plate.get_size()*(width/print_plate.get_width())
	var title:=sprite(print_plate,box,span*at-box*.5)
	var die:=ShaderMaterial.new()
	die.shader=GLINT
	die.set_shader_parameter("stroke",minf(1.65,560./width))
	title.material=die

func small_title() -> void:
	# Give the date enough height to survive the 120x45 list thumbnail.
	# Regions follow the four parts of the original die in mint.py.
	var lines:=[
		[Rect2(0,461,2240,752),Vector2(305,102),Vector2(11,9)],
		[Rect2(880,1236,480,190),Vector2(112,44),Vector2(107,116)],
		[Rect2(60,1248,818,170),Vector2(89,20),Vector2(16,128)],
		[Rect2(1362,1248,818,170),Vector2(89,20),Vector2(221,128)]
	]
	for line: Array in lines:
		var region:=AtlasTexture.new()
		region.atlas=LOGO
		region.region=line[0]
		var print_plate:=sprite(region,line[1],line[2])
		var die:=ShaderMaterial.new()
		die.shader=GLINT
		die.set_shader_parameter("stroke",1.5)
		print_plate.material=die

func shade(small: bool) -> void:
	# A shadow beneath the title keeps the brass legible at 120px.
	var veil:=ColorRect.new()
	veil.size=span
	var program:=Shader.new()
	program.code="""
	shader_type canvas_item;
	render_mode unshaded;
	uniform bool reduced;
	void fragment(){
		vec2 p=UV;
		float fade=smoothstep(reduced ? 0.59 : 0.26,reduced ? 0.75 : 0.60,p.x);
		float height=reduced ? 1.0 : 1.0-smoothstep(0.46,0.62,p.y);
		float alpha=(reduced ? 0.75 : 0.56)*(1.0-fade)*height;
		COLOR=vec4(0.014,0.066,0.072,alpha);
	}"""
	var ink:=ShaderMaterial.new()
	ink.shader=program
	ink.set_shader_parameter("reduced",small)
	veil.material=ink
	viewport.add_child(veil)

func flat() -> void:
	var back:=ColorRect.new()
	back.color=Color("0b2829")
	back.size=span
	viewport.add_child(back)

func draw(id: String) -> void:
	match id:
		"library_hero":
			scene("panorama",Vector2(.5,.5))
		"library_logo":
			transparent(sprite(LOGO,span,Vector2.ZERO))
		"app":
			flat()
			emblem(false)
		"shortcut":
			emblem(true)
		"header","library_header":
			scene("rider",Vector2(.5,0))
			shade(false)
			mast(399,Vector2(.244,.355))
		"small":
			scene("rider",Vector2(1.,.164),1.04)
			shade(true)
			small_title()
		"main":
			scene("rider",Vector2(.84,.16))
			shade(false)
			mast(528,Vector2(.249,.296))
		"vertical":
			scene("watch",Vector2(.5,.255))
			mast(618,Vector2(.5,.818),true)
		"library":
			scene("watch",Vector2(.5,.5))
			mast(530,Vector2(.5,.756))

func emblem(clear: bool) -> void:
	var box:=span*(1. if clear else .95)
	var icon:=sprite(COIN,box,(span-box)*.5)
	if clear: transparent(icon)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	out=args[0] if args else "res://builds/capsules"
	var made:=DirAccess.make_dir_recursive_absolute(out)
	if made!=OK:
		quit(2)
		return
	for id: String in WIDTHS:
		if args.size()>1 and not args.has(id): continue
		span=Vector2(WIDTHS[id])
		viewport=SubViewport.new()
		viewport.size=WIDTHS[id]
		viewport.disable_3d=true
		viewport.transparent_bg=id=="library_logo" or id=="shortcut"
		viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
		draw(id)
		await process_frame
		await RenderingServer.frame_post_draw
		var img:=viewport.get_texture().get_image()
		if img.get_size()!=WIDTHS[id]:
			quit(2)
			return
		var write:=img.save_jpg(out.path_join(id+".jpg"),.97) if id=="app" else img.save_png(out.path_join(id+".png"))
		print(id," ",img.get_size()," alpha ",img.detect_alpha()," ",error_string(write))
		if write!=OK:
			quit(2)
			return
		viewport.queue_free()
		await process_frame
	quit(0)
