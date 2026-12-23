extends SceneTree
## Internal visual inspection at the two reduced small-capsule sizes.
## Hero and title are still separate files. This proof is not a store asset.
var sheet: SubViewport
var directory: String
var cache:={}

func plate(name: String,x: int,y: int,w: int,h: int,crop:=Rect2()) -> void:
	if not cache.has(name):
		var pixels:=Image.load_from_file(directory.path_join(name+".png"))
		pixels.generate_mipmaps()
		cache[name]=ImageTexture.create_from_image(pixels)
	var tile:=TextureRect.new()
	tile.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	tile.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tile.position=Vector2(x,y)
	tile.size=Vector2(w,h)
	if crop.has_area():
		var region:=AtlasTexture.new()
		region.atlas=cache[name]
		region.region=crop
		tile.texture=region
	else:
		tile.texture=cache[name]
	sheet.add_child(tile)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or FileAccess.file_exists(args[1]):
		quit(2)
		return
	directory=args[0]
	sheet=SubViewport.new()
	sheet.size=Vector2i(1440,898)
	sheet.disable_3d=true
	sheet.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(sheet)
	var paper:=ColorRect.new()
	paper.size=Vector2(sheet.size)
	paper.color=Color("151f28")
	sheet.add_child(paper)
	plate("library_hero",0,0,1440,465)
	plate("library_logo",26,279,252,166)
	plate("library_hero",26,491,860,380,Rect2(1490,430,860,380))
	plate("small",928,491,462,174)
	plate("small",928,698,184,69)
	plate("small",938,800,120,45)
	plate("shortcut",1188,680,128,128)
	plate("shortcut",1348,680,32,32)
	plate("shortcut",1356,736,16,16)
	await process_frame
	await RenderingServer.frame_post_draw
	var result:=sheet.get_texture().get_image().save_png(args[1])
	print("Steam layout proof ",error_string(result))
	quit(0 if result==OK else 1)
