extends SceneTree
## Check the meshes as imported by Godot, as well as behaviour through everyday orders.
var demo: Node
var checks:=0
var failures:=0

func _initialize() -> void:
	call_deferred("test")

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(why)

func group(key: String,budget: int) -> void:
	var library: Dictionary=demo.places.art.library
	var near_bounds:=AABB()
	var previous:=budget*3+1
	for level in ["Near","Village","Far"]:
		var mesh: ArrayMesh=library[key+level]
		expect(mesh.get_surface_count()==1,key+" single surface")
		var info:=mesh.surface_get_format(0)
		var flags:=Mesh.ARRAY_FORMAT_VERTEX|Mesh.ARRAY_FORMAT_NORMAL|Mesh.ARRAY_FORMAT_TANGENT|Mesh.ARRAY_FORMAT_TEX_UV|Mesh.ARRAY_FORMAT_COLOR
		expect((info&flags)==flags,key+" normals, tangents, colours and UVs")
		var count:=mesh.surface_get_array_index_len(0)
		expect(count>0 and count<previous,key+" decreasing triangles within budget")
		previous=count
		var bounds:=mesh.get_aabb()
		if level=="Near": near_bounds=bounds
		expect((near_bounds.size-bounds.size).abs().length()<near_bounds.size.length()*.24,key+" silhouette in "+level)
		expect(bounds.position.y<=.12 and bounds.end.y>.27,key+" touches ground in "+level)

func sites() -> void:
	var places: Node=demo.places
	var realm: RefCounted=demo.march.realm
	var camp: MeshInstance3D=places.models[3]
	var tribe: MeshInstance3D=places.models[4]
	for entry in [[40.,0],[25.,0],[18.,1],[5.,2],[7.,2],[27.,1],[44.,0]]:
		places.detail_for(entry[0])
		expect(places.art.level==entry[1],"LOD hysteresis "+str(entry))
		expect(camp.mesh==places.art.model("Royal") and places.herd.mesh==places.art.model("Flock"),"Royal camp details")
		expect(tribe.mesh==places.art.model("Clan") and places.clan_tents==tribe.mesh,"Clan camp details")
		for id in places.World.KIN:
			expect(places.outposts[id].mesh==tribe.mesh,"Shared seasonal lodges "+str(id))
	for changes in [{2:true},{3:true},{2:true,3:true},{}]:
		realm.buildings=changes
		places.update_camp(realm,demo.field,demo.scenery)
		expect(places.stall.visible==(2 in changes) and places.fold.visible==(3 in changes),"Changed buildings "+str(changes))
	# A clan on the winter road must not revert to tents as the camera withdraws.
	places.update_camp(realm,demo.field,demo.scenery,true)
	places.detail_for(4.)
	expect(tribe.mesh==places.clan_cart and places.wheels.visible and tribe.material_override==places.clay,"Cart during zoom")
	places.update_camp(realm,demo.field,demo.scenery)
	expect(tribe.mesh==places.clan_tents and not places.wheels.visible and tribe.material_override==places.art.fabric,"Unpacked during zoom")
	for slot in ["pigment","weave","orm"]:
		var tex: Texture2D=places.art.fabric.get_shader_parameter(slot)
		expect(tex.get_size()==Vector2(2048,2048),"Atlas "+slot)

func test() -> void:
	demo=load("res://valley/valley.tscn").instantiate()
	root.add_child(demo)
	await process_frame
	await process_frame
	group("Royal",60000)
	group("Clan",70000)
	group("Flock",24000)
	group("Stall",8000)
	group("Fold",8000)
	sites()
	print("Workshop: ",checks," checks, ",failures," failed")
	quit(1 if failures else 0)
