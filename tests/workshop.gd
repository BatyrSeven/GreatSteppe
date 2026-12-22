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

func group(key: String,budget: int,base:=.12) -> void:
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
		expect(bounds.position.y<=base and bounds.end.y>.27,key+" base in "+level)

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
	expect(tribe.mesh==places.clan_cart and places.wheels.visible and tribe.material_override==places.art.fabric,"Cart during zoom")
	var flag: MeshInstance3D=places.standards[10]
	var fastener:=flag.transform*Vector3(-flag.mesh.size.x*.5,0.,0.)
	var post: Vector3=places.Wagon.POST
	expect(Vector2(fastener.x,fastener.z).distance_to(Vector2(post.x,post.z))<.005,"Cloth meets the post")
	expect(fastener.y+flag.mesh.size.y*flag.scale.y*.5<post.y+3.52,"Cloth fastened below the finial")
	places.update_camp(realm,demo.field,demo.scenery)
	expect(tribe.mesh==places.clan_tents and not places.wheels.visible and tribe.material_override==places.art.fabric,"Unpacked during zoom")
	for slot in ["pigment","weave","orm"]:
		var tex: Texture2D=places.art.fabric.get_shader_parameter(slot)
		expect(tex.get_size()==Vector2(2048,2048),"Atlas "+slot)

func cities() -> void:
	var places: Node=demo.places
	var art: RefCounted=places.art
	var realm: RefCounted=demo.march.realm
	for wall in ["ShuWall","TradeWall"]:
		group(wall,102000)
	for key in ["GateLeft","GateRight"]:
		group(key,1200)
	for id: int in art.COURT:
		group(art.COURT[id],57500)
		var town: MeshInstance3D=art.towns[id]
		var bounds: AABB=town.transform*town.get_aabb()
		expect(bounds.size.x<=10.8 and bounds.size.z<=8.,"Wall footprint "+str(id))
		var pos: Vector3=(art.gates[id][0].global_position+art.gates[id][1].global_position)*.5
		var gate: Vector2=realm.place(id)
		expect(absf(gate.x-pos.x)<.02 and gate.y>pos.z+1.,"Align gate with road "+str(id))
	art.guard(1.,realm,false)
	expect(art.gates[6][0].rotation.y>1.2,"Open to travellers")
	art.guard(.15,realm,true)
	expect(art.gates[6][0].rotation.y<1.2 and art.gates[6][0].rotation.y>.5,"Gate in motion")
	places.detail_for(3.)
	art.guard(.8,realm,true)
	expect(is_zero_approx(art.gates[6][0].rotation.y) and is_zero_approx(art.gates[6][1].rotation.y),"Closed at war across LOD")
	realm.lands.seats[15].war=true
	art.guard(.8,realm,false)
	expect(art.gates[6][0].rotation.y>1.2 and is_zero_approx(art.gates[15][0].rotation.y),"War in another district only")
	realm.lands.seats[15].war=false
	for i in [4,5,6,7,8,9,10,4]:
		realm.level=i
		art.guard(.8,realm,false)
		for j in 6:
			expect(art.annexes[j].is_visible_in_tree()==(i>=5+j),"Building "+str(j)+" at "+str(i))
			expect(art.annexes[j].mesh.surface_get_array_index_len(0)<=5900*3,"Small annex budget")


func rural() -> void:
	var places: Node=demo.places
	var art: RefCounted=places.art
	group("Farm",34000)
	group("Wheat",49000)
	group("Pottery",41800)
	group("Bridge",24000)
	expect(art.fields.size()==6 and art.workshops.size()==6 and art.crops.size()==6,"Two villages per city")
	expect(art.planks.size()==3,"Three timber crossings")
	expect(art.wisps.size()==13,"Smoke at the hearth and twelve working kilns")
	for pixels in [46.,12.,4.,45.]:
		places.detail_for(pixels)
		for i in 6:
			expect(art.fields[i].mesh==art.model("Farm") and art.crops[i].mesh==art.model("Wheat"),"Field and crop LOD")
			expect(art.workshops[i].mesh==art.model("Pottery"),"Kiln LOD")
		for planks: MeshInstance3D in art.planks:
			expect(planks.mesh==art.model("Bridge"),"Bridge LOD")
			var points: PackedVector3Array=planks.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var board: Dictionary={}
			for v: Vector3 in points:
				if absf(v.x)>4.32 or absf(v.z)<1.152 or absf(v.z)>1.25: continue
				if absf(v.y-1.256+.031*v.x*v.x)>.01: continue
				var world:=planks.global_transform*v
				var p:=Vector2(world.x,world.z)
				var local: Vector2=places.World.deck(p)
				if not is_finite(local.x): continue
				var axis:=planks.global_transform*Vector3(v.x,0.,0.)
				var surface: Vector3=demo.columns.surface(Vector2(axis.x,axis.z))
				if absf(local.x-v.x)<.01 and absf(surface.y-world.y)<.016:
					board[roundi(v.x*10.)]=true
			expect(board.size()>=12,"Top planks over army path "+str([planks.name,art.level,board.size()]))
	var levels: Array[float]=[]
	for phase in 4:
		art.weather(-1.,phase,float(phase==3),0.,13.)
		levels.append(art.ears.get_shader_parameter("growth"))
		expect(art.wisps[0].visible,"Hearth close-up")
		if phase==0:
			art.weather(.05,1,0.,0.,13.)
			expect(art.growth>.59 and art.growth<1.12 and art.ripe<.25,"Gradual ripening")
	expect(levels[1]>levels[0] and levels[0]>levels[2] and levels[2]>levels[3],"Seasonal crops")
	art.weather(.5,4,0.,1.,185.)
	for veil: MeshInstance3D in art.wisps: expect(not veil.visible,"No distant smoke")


func character(figure: Node,budget: int) -> void:
	var rig: Skeleton3D=figure.bones
	var player: AnimationPlayer=figure.player
	var previous:=budget*3+1
	for level in 3:
		var body: MeshInstance3D=figure.skins[level]
		var info: int=body.mesh.surface_get_format(0)
		var flags:=Mesh.ARRAY_FORMAT_BONES|Mesh.ARRAY_FORMAT_WEIGHTS|Mesh.ARRAY_FORMAT_TANGENT|Mesh.ARRAY_FORMAT_TEX_UV
		expect((info&flags)==flags,"Armature and PBR")
		expect(body.skin.get_bind_count()==rig.get_bone_count(),"All three skins follow the same rig")
		var indices: int=body.mesh.surface_get_array_index_len(0)
		expect(body.mesh.get_surface_count()==1 and indices<previous,"One surface with decreasing budget")
		previous=indices
	for clip in ["Pace","Rest"]:
		var a:=player.get_animation(clip)
		expect(a.loop_mode==Animation.LOOP_LINEAR and a.length>=.5 and a.get_track_count()>9,"Loop "+clip)
		for i in a.get_track_count():
			var n:=a.track_get_key_count(i)
			if n<2: continue
			var first: Variant=a.track_get_key_value(i,0)
			var last: Variant=a.track_get_key_value(i,n-1)
			if first is Quaternion:
				expect(absf(first.dot(last))>.99999,"Rotation seam "+str(a.track_get_path(i)))
			elif first is Vector3:
				expect(first.distance_to(last)<.001,"Translation seam "+str(a.track_get_path(i)))

func caravans() -> void:
	var group: Node=demo.places.caravan
	var lead: Node=group.animals[0]
	character(lead,18500)
	for pixels in [48.,17.,3.,59.]:
		demo.places.detail_for(pixels)
		for camel: Node in group.animals:
			expect(camel.bones.get_bone_count()==22,"Bactrian joints")
			for k in 3:
				expect(camel.skins[k].visible==(k==demo.places.art.level),"Bactrian LOD")
	var worst:=0.
	var total:=0.
	var count:=0
	var placements: Array[Transform3D]=[]
	for index in 571:
		group.distance=lerpf(group.start,group.finish,index/570.)
		group.pose(true)
		for camel: Node in group.animals:
			var rig: Skeleton3D=camel.bones
			var feet: RefCounted=camel.feet
			placements.clear()
			for ids: PackedInt32Array in feet.legs:
				placements.append(rig.get_bone_global_pose(ids[3]))
			feet.clear()
			for i in 4:
				var original: Vector3=rig.get_bone_global_pose(feet.legs[i][3])*feet.sole[i]
				if absf(original.y)>.003: continue
				var sole: Vector3=camel.global_transform*placements[i]*feet.sole[i]
				var floor_point: Vector3=demo.columns.surface(Vector2(sole.x,sole.z))
				var error:=absf(sole.y-floor_point.y)
				total+=error
				count+=1
				worst=maxf(worst,error)
	print("Sole anchors ",count," max ",worst," mean ",total/maxi(count,1))
	expect(count>5700 and worst<.018 and total/count<.002,"No sliding through bridge or slope")
	group.restart()
	for i in 16: lead._process(.05)
	expect(not lead.moving and lead.player.current_animation=="Rest","Settled onto all four legs")
	group.accompany(.74,Vector2(23.6,-2.65))
	expect(lead.moving and lead.player.current_animation=="Pace","Escorted journey")
	group.arrive(.14,false)
	expect(lead.skins[0].transparency>.61,"Exit after a raid")
	group.restart()
	expect(lead.skins[0].transparency==0. and not lead.moving,"Return to starting point")


func wagons() -> void:
	group("RoyalCart",21000,.54)
	group("ClanCart",21000,.54)
	group("Supply",9500,.54)
	group("Axle",5800)
	var places: Node=demo.places
	var army: Node=demo.columns
	var m: RefCounted=demo.march
	m.campaign(1465)
	expect(m.pack(),"Camp before a river crossing")
	army.refresh()
	var caravan: Node3D=army.columns[0]
	character(caravan.get_child(1),17400)
	var turn:=PackedVector2Array([Vector2(-11,5),Vector2(-7,0),Vector2(-5,0),
		Vector2(5,0),Vector2(7,0),Vector2(9,-3)])
	m.forces[0].p=turn[-1]
	m.realm.camp=turn[-1]
	army.play_orders([{"path":turn,"actor":0}])
	var mount_error:=0.
	var wheel_error:=0.
	var samples:=0
	var on_trail:=false
	var post: Vector3=places.Wagon.POST
	var hub_radius: float=places.Wagon.RADIUS
	var spacing: float=places.Wagon.SPACING
	for frame in 100:
		places.detail_for([43.,16.,4.,21.][floori(frame/17.)%4])
		army.detail_for()
		army.tick(.015)
		var royal: MeshInstance3D=caravan.get_child(0)
		var trailer: MeshInstance3D=caravan.get_child(2)
		var flag: MeshInstance3D=caravan.get_child(4).get_child(0)
		for dy: float in [-.5465,.5465]:
			var tip:=flag.global_transform*Vector3(-1.015,dy,0.)
			var expected:=royal.global_transform*(post+Vector3.UP*(2.78+dy))
			mount_error=maxf(mount_error,expected.distance_to(tip))
		for body: MeshInstance3D in [royal,trailer]:
			var axle: MeshInstance3D=body.get_child(0)
			if body.mesh!=places.art.model(body.name) or axle.mesh!=places.art.model("Axle"):
				expect(false,"LOD during relocation")
			if army.active==0:
				var travelled: float=army.progress-(spacing if body==trailer else 0.)
				wheel_error=maxf(wheel_error,absf(angle_difference(axle.rotation.z,-travelled/hub_radius)))
			if absf(body.global_position.x)<4.36:
				samples+=1
				var p:=body.global_position
				expect(absf(p.z)<.005 and absf(p.y-1.256+.031*p.x*p.x)<.009,"Wheels on the deck")
				expect(axle.get_aabb().size.z*.5<.94,"Hub clearance")
		if royal.global_position.z<-.5 and trailer.global_position.x>0. and absf(trailer.global_position.z)<.001:
			on_trail=true
	expect(army.active<0 and samples>40 and on_trail,"Rear wheels follow the route around the bend")
	expect(mount_error<.0001 and wheel_error<.001,"Pennant and rim speed")
	print("Wagon samples ",samples," flag offset ",mount_error," wheel angle error ",wheel_error)
	m.campaign(1465)
	army.refresh()
	expect(not army.columns.has(0),"No leftover convoy")


func load_old_city() -> void:
	const Archive=preload("res://valley/archives.gd")
	var session: Node=demo.session
	var folder:="user://qa-towns-%d-%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	var previous: RefCounted=session.saves
	session.saves=Archive.new(folder)
	demo.march.campaign(950)
	expect(demo.march.realm.level==4 and session.saves.store(1,demo.march,session.view_state()),"Save level IV")
	demo.march.realm.level=10
	demo._process(.61)
	var annex: MeshInstance3D=demo.places.art.annexes[5]
	expect(annex.is_visible_in_tree(),"Late upgrades visible")
	expect(session.saves.store(2,demo.march,session.view_state()),"Save level X")
	for slot in [1,2,1]:
		session.load_from(slot)
		demo._process(.61)
		expect(demo.march.realm.level==(4 if slot==1 else 10),"Loaded city level")
		expect(annex.is_visible_in_tree()==(slot==2),"Load refreshes late quarters")
	for slot in [1,2]:
		expect(DirAccess.remove_absolute(session.saves.path(slot))==OK,"Remove QA record")
	session.saves=previous
	expect(DirAccess.remove_absolute(folder)==OK,"Remove QA folder")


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
	cities()
	rural()
	caravans()
	wagons()
	load_old_city()
	await create_timer(1.05).timeout
	print("Workshop: ",checks," checks, ",failures," failed")
	quit(1 if failures else 0)
