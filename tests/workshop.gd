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
		expect(camp.mesh==places.art.model("Royal") and places.flocks[9].skins[entry[1]].mesh==places.art.model("Flock"),"Royal camp details")
		expect(tribe.mesh==places.art.model("Clan") and places.clan_tents==tribe.mesh,"Clan camp details")
		for id in places.World.KIN:
			expect(places.outposts[id].mesh==tribe.mesh,"Shared seasonal lodges "+str(id))
	for changes in [{2:0},{3:0},{2:0,3:0},{}]:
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


func wheat_meshes() -> void:
	var library: Dictionary=demo.places.art.library
	for level in ["Near","Village","Far"]:
		var mesh: ArrayMesh=library["Wheat"+level]
		var arrays:=mesh.surface_get_arrays(0)
		var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray=arrays[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var stems:=0
		var leaves:=0
		var ears:=0
		var roots:=0
		var beds: Dictionary={}
		var tallest:=0.
		var shortest_ear:=1.
		var anchor:=Vector3.ZERO
		var spread:=0.
		for k in indices.size():
			var i:=indices[k]
			var p:=points[i]
			var mark:=colors[i].a
			tallest=maxf(tallest,p.y)
			if mark<.48:
				ears+=1
				shortest_ear=minf(shortest_ear,p.y)
				# At zero fill the entire head must collapse onto its joint.
				var c:=colors[i]
				var joint:=p-(Vector3(c.r,c.g,c.b)-Vector3.ONE*.5)/1.718
				if k%3==0: anchor=joint
				else: spread=maxf(spread,anchor.distance_to(joint))
			elif mark<.85:
				leaves+=1
			else:
				stems+=1
				if p.y<.12:
					roots+=1
					var bed:=Vector2i(roundi((p.x-.032)/4.192),roundi((p.z-.647)/2.364))
					beds[bed]=beds.get(bed,0)+1
		var stalks: int={"Near":2184,"Village":702,"Far":312}[level]
		print("Wheat ",level," beds ",beds.size()," stem/leaf/ear indices ",stems,"/",leaves,"/",ears," rooted ",roots," highest ",tallest," ear base ",shortest_ear," joint spread ",spread)
		expect(spread<.0042,"No disconnected head during growth "+level)
		expect(stems==stalks*12 and roots==stalks*6,"Two planes entering the soil per stem "+level)
		expect(leaves==stalks*24 and ears==stalks*(12 if level=="Far" else 24),"Two leaves and one ear per stem "+level)
		expect(shortest_ear>.37 and tallest<1.05,"Ears above the soil "+level)
		for x in range(-1,2):
			for z in 2:
				expect(beds.get(Vector2i(x,z),0)==stalks,"Every raised bed planted "+level)

func rural() -> void:
	wheat_meshes()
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


func character(figure: Node,budget: int,clips:=["Pace","Rest"]) -> void:
	var rig: Skeleton3D=figure.bones
	var player: AnimationPlayer=figure.player
	var previous:=budget*3+1
	for level in figure.skins.size():
		var body: MeshInstance3D=figure.skins[level]
		var info: int=body.mesh.surface_get_format(0)
		var flags:=Mesh.ARRAY_FORMAT_BONES|Mesh.ARRAY_FORMAT_WEIGHTS|Mesh.ARRAY_FORMAT_TANGENT|Mesh.ARRAY_FORMAT_TEX_UV
		expect((info&flags)==flags,"Armature and PBR")
		expect(body.skin.get_bind_count()==rig.get_bone_count(),"All skins follow the same rig")
		var indices: int=body.mesh.surface_get_array_index_len(0)
		expect(body.mesh.get_surface_count()==1 and indices<previous,"One surface with decreasing budget")
		previous=indices
	for clip: String in clips:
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

func shade_index(shade: RefCounted,where: Vector2) -> int:
	for i in shade.count:
		var p: Vector4=shade.visible[i]
		if Vector2(p.x,p.y).distance_to(where)<.001: return i
	return -1

func ground_shadows() -> void:
	var sim: RefCounted=demo.march
	var places: Node=demo.places
	var terrain: RefCounted=demo.field
	var shade: RefCounted=places.shade
	var old:=shade.contact as ImageTexture
	var cam: Camera3D=demo.view
	var saved: Array=[cam.focus,cam.bearing,cam.scale_height,cam.tilt]
	sim.campaign(1415)
	places.update_camp(sim.realm,terrain,demo.scenery)
	places.detail_for(71.)
	expect(shade.anchors.size()==26 and shade.ids.size()==26,"All twenty six locations")
	expect(old.get_width()==768 and old.get_height()==384 and shade.ink.is_empty(),"One mask atlas")
	cam.scale_height=13.
	for i in shade.anchors.size():
		var body: Node3D=shade.anchors[i]
		var p:=body.position
		var id: int=shade.ids[i]
		cam.focus=Vector2(p.x,p.z)
		cam.bearing=.56+i*1.78
		cam.tilt=34.+float(i%4)*12.
		cam.aim()
		places.lighting(cam)
		var slot:=shade_index(shade,cam.focus)
		expect(slot>=0,"Anchor visible "+str(id))
		if slot>=0:
			var q: Vector4=shade.visible[slot]
			var kind:=3 if id==9 else (4 if id==10 or id>=27 else id%3)
			expect(is_equal_approx(q.z*body.scale.x,1.) and floori(q.w)==kind,"Scale and tile "+str(id))
			if kind>=3:
				var sheep: Node=places.flocks[id]
				var count:=roundi(16.*fposmod(q.w,1.))
				expect(sheep.head_count==count,"Contact count "+str(id))
		if id in places.World.KIN:
			places.standard_at(id,true)
			places.lighting(cam)
			expect(shade_index(shade,cam.focus)<0,"No shadows from tents that have left")
			places.standard_at(id,false)
	var city: RefCounted=sim.realm
	for n in [1,6000,0,711]:
		city.livestock[9]=n
		city.buildings[2]=0
		places.update_camp(city,terrain,demo.scenery)
		cam.focus=city.camp
		cam.aim()
		places.lighting(cam)
		var k:=shade_index(shade,city.camp)
		var heads:=ceili(n/300.)
		expect(k>=0 and shade.visible[k].w==5.+.0625*mini(10,heads),"Royal market and flock "+str(n))
	city.packed=true
	places.update_camp(city,terrain,demo.scenery)
	places.lighting(cam)
	expect(shade_index(shade,city.camp)<0,"Vacated plot")
	city.packed=false
	var previous: Vector2=city.camp
	city.pitch(Vector2(-85.,13.),sim.season)
	places.update_camp(city,terrain,demo.scenery)
	cam.bearing=0.
	cam.focus=(city.camp+previous)*.5
	cam.scale_height=64.
	cam.aim()
	places.lighting(cam)
	expect(shade_index(shade,city.camp)>=0 and shade_index(shade,previous)<0,"Follow a camp beyond the original valley")
	cam.scale_height=110.
	cam.aim()
	places.lighting(cam)
	expect(shade.count==0 and terrain.land.get_shader_parameter("footprint_count")==0,"No survey pass in the distance")
	expect(terrain.land.get_shader_parameter("contact")==old,"Moving a camp does not allocate new masks")
	cam.focus=saved[0]
	cam.bearing=saved[1]
	cam.scale_height=saved[2]
	cam.tilt=saved[3]
	cam.aim()
	sim.campaign(1465)
	places.update_camp(sim.realm,terrain,demo.scenery)
	places.lighting(cam)

func held(body: Node3D,joint: String,point: Vector3) -> Vector3:
	var bones: Skeleton3D=body.bones
	var index:=bones.find_bone(joint)
	return body.transform*bones.get_bone_global_pose(index)*bones.get_bone_global_rest(index).affine_inverse()*point

func handwork(baker: Node3D,potter: Node3D,wheel: Node3D) -> void:
	var grip:=0.
	var slip:=0.
	var step:=0.
	var gap:=0.
	for f in 120:
		baker.pose(1.2*f/120.,false)
		potter.pose(8.6*f/120.,false)
		for side in [-1.,1.]:
			var digit: String="Right" if side>0 else "Left"
			var p:=Vector3(.393,1.097,.191*side)
			grip=maxf(grip,held(baker,digit+"Hand",p).distance_to(held(baker,"Parcel",p)))
			var q:=held(potter,digit+"Hand",p)-wheel.position
			var h:=(q.y-.641)/.536
			var radius:=remap(h,.385,.56,.344,.359)
			if h>.56: radius=remap(h,.56,.704,.359,.313)
			if h>.704: radius=remap(h,.704,.81,.313,.154)
			var error:=absf(Vector2(q.x,q.z).length()-radius*.536-.028)
			gap=maxf(gap,error)
			expect(h>.53 and h<.81 and q.z*side>0.,"Shaping clay on opposite sides")
	# No shoe sliding on either leg of the trip. Test positions in yard coordinates.
	for leg in [0.,.5]:
		for s in [-1.,1.]:
			var bind:=Vector3(.012,0.,s*.113)
			var shoe: String="LeftFoot" if s<0. else "RightFoot"
			var first:=Vector3.ZERO
			for i in 49:
				baker.pose(baker.period*leg+(.6 if s<0. else 0.)+.014+.013*i,false)
				var sole:=held(baker,shoe,bind)
				if i==0: first=sole
				step=maxf(step,sole.distance_to(first))
				expect(absf(sole.y-.23)<.0035,"Boardwalk surface")
		for i in 6:
			var shoe: String="RightFoot" if i%2==0 else "LeftFoot"
			var sign_z:=.113 if i%2==0 else -.113
			var first:=Vector3.ZERO
			for f in 24:
				baker.pose(baker.period*leg+baker.trip+baker.WAIT+baker.TURN*(i+(f+.1)/24.)/6.,false)
				var sole:=held(baker,shoe,Vector3(.012,.0,sign_z))
				if f==0: first=sole
				slip=maxf(slip,sole.distance_to(first))
	print("Basket grip ",grip,". Clay gap error ",gap,". Foot slip, walk ",step," and turn ",slip)
	expect(grip<.003 and gap<.003,"Palms follow moving goods")
	expect(slip<.003 and step<.003,"Pivot and walk with anchored feet")

func craftsmanship() -> void:
	group("Wheel",1950)
	var places: Node=demo.places
	var yard: RefCounted=places.life
	var art: RefCounted=places.art
	var campaign: RefCounted=demo.march
	campaign.campaign(1465)
	var city: RefCounted=campaign.realm
	places.update_camp(city,demo.field,demo.scenery)
	var local: Dictionary={}
	var totals: Dictionary={}
	for body: Node3D in yard.people:
		if body.site<=9: local[body.job]=body
		totals[body.job]=totals.get(body.job,0)+1
		expect(body.skins.size()==2 and body.bones.get_bone_count()==17,"Village rig "+body.name)
	expect(yard.people.size()==34 and yard.wheels.size()==6 and totals.Bread==8,"Town, craft, clan and court")
	for person: Node3D in [local.Grain,local.Wheel,local.Cloth]:
		character(person,8200,["Carry","Wait","Pivot","Shape"])
	var wheel: MeshInstance3D=yard.wheels[local.Wheel]
	var kiln: Node3D=art.kilns[6]
	for detail in [5.,19.,44.]:
		places.detail_for(detail)
		expect(wheel.mesh==art.model("Wheel") and wheel.visible==(detail>6.2),"Wheel LOD")
	handwork(local.Grain,local.Wheel,wheel)
	var view: Camera3D=demo.view
	var prev:=[view.focus,view.size]
	view.focus=Vector2(kiln.position.x,kiln.position.z)
	view.size=minf(13.,root.size.y/50.)
	art.guard(1.,city,false)
	var start:=wheel.rotation.y
	yard.tick(.1,places,city,view,0.,0.)
	expect(local.Wheel.visible and local.Pitcher.visible and not local.Bread.visible,"Camera distance")
	expect(not is_equal_approx(start,wheel.rotation.y),"Wheel in motion")
	var angle:=wheel.rotation.y
	city.craft_blocked=true
	art.guard(1.,city,false)
	art.weather(.04,0,0.,0.,13.)
	yard.tick(.1,places,city,view,0.,0.)
	expect(not local.Wheel.visible and not local.Pitcher.visible and is_equal_approx(angle,wheel.rotation.y),"Stopped kiln")
	for veil: MeshInstance3D in art.smoke_sources:
		expect(veil.visible==(art.smoke_sources[veil]!=kiln),"No firing at a blocked kiln")
	city.craft_blocked=false
	expect(yard.at_work(local.Grain,places,city,.3) and not yard.at_work(local.Grain,places,city,.64),"Fields in winter")
	city.grain_blocked=true
	expect(not yard.at_work(local.Grain,places,city,0.),"No field labour during blockade")
	city.grain_blocked=false
	art.guard(1.,city,true)
	expect(not yard.at_work(local.Lane,places,city,0.),"Stay clear of closed gates")
	art.guard(1.,city,false)
	expect(yard.at_work(local.Lane,places,city,0.),"Return after gate swings open")
	view.focus=city.camp
	yard.tick(.1,places,city,view,0.,0.)
	expect(local.Bread.visible and not local.Cloth.visible,"No bazaar until built")
	city.buildings[2]=0
	places.update_camp(city,demo.field,demo.scenery)
	yard.tick(.1,places,city,view,0.,0.)
	expect(local.Cloth.is_visible_in_tree(),"Open stall")
	expect(campaign.pack(),"Packing up")
	places.update_camp(city,demo.field,demo.scenery)
	yard.tick(.1,places,city,view,0.,0.)
	expect(not local.Cloth.visible and not local.Bread.visible,"No figures in transit")
	yard.tick(.1,places,city,view,1.,0.)
	for body: Node3D in yard.people: expect(not body.visible,"Quiet atlas")
	view.focus=prev[0]
	view.size=prev[1]
	campaign.campaign(1465)
	places.update_camp(campaign.realm,demo.field,demo.scenery)

func sheepfold() -> void:
	var places: Node=demo.places
	var sheep: Node3D=places.flocks[9]
	var sim: RefCounted=demo.march
	var city: RefCounted=sim.realm
	var original: Dictionary=city.livestock.duplicate()
	expect(places.flocks.size()==8,"All eight nomad camps have a flock")
	character(sheep,17000,["Graze"])
	expect(sheep.bones.get_bone_count()==61 and is_equal_approx(sheep.player.current_animation_length,15.),"Ten animated animals")
	const SCALE:=[1.01,.91,.75,.73,1.09,.98,1.06,1.,.69,.67]
	var lo:=PackedFloat32Array()
	var hi:=PackedFloat32Array()
	for index in 10:
		lo.append(10.)
		hi.append(-10.)
	for frame in 155:
		sheep.player.seek(15.*frame/155.,true)
		for index in 10:
			var bone: int=sheep.bones.find_bone("Head"+str(index))
			var q: Transform3D=sheep.bones.get_bone_global_pose(bone)
			var y: float=(q*Vector3(0.,.20309*SCALE[index],0.)).y
			lo[index]=minf(lo[index],y)
			hi[index]=maxf(hi[index],y)
	for i in 10: expect(lo[i]>.03 and lo[i]<.078 and hi[i]-lo[i]>.289,"Variable head height "+str(i))
	print("Grazing head samples ",lo," to ",hi)
	for i in 3:
		var pieces: Dictionary={}
		var arrays: Array=sheep.skins[i].mesh.surface_get_arrays(0)
		for col: Color in arrays[Mesh.ARRAY_COLOR]: pieces[floori(col.a*10.)]=true
		expect(pieces.size()==(6 if i==2 else 10),"Flock tiers "+str(i))
		for rank in pieces.size(): expect(pieces.has(rank),"Ram and ewes precede lambs")
	for check in [[6000,10],[0,0],[1,1],[300,1],[610,3],[2700,9],[2701,10]]:
		city.livestock[9]=check[0]
		places.update_camp(city,demo.field,demo.scenery)
		expect(sheep.head_count==check[1] and sheep.visible==(check[1]>0),"Stock changes "+str(check))
		expect(sheep.local_ink.size()==check[1],"Only present animals cast contact shadows")
		expect(is_equal_approx(sheep.wool.get_shader_parameter("flock"),check[1]*.1),"Shader matches herd size")
	for id: int in places.flocks:
		if id==9: continue
		city.livestock[id]=0
		places.update_camp(city,demo.field,demo.scenery)
		var group: Node3D=places.flocks[id]
		expect(not group.visible and sheep.visible,"Independent flocks "+str(id))
		city.livestock[id]=original[id]
		places.update_camp(city,demo.field,demo.scenery)
		expect(group.visible,"Stock restored "+str(id))
		if id!=10:
			places.standard_at(id,true)
			expect(not group.visible,"Pack clan "+str(id))
			places.standard_at(id,false)
			expect(group.visible,"Return clan "+str(id))
	city.livestock[9]=original[9]
	places.update_camp(city,demo.field,demo.scenery,true)
	expect(not places.flocks[10].visible and sheep.visible,"Boztau on the move")
	places.update_camp(city,demo.field,demo.scenery)
	expect(places.flocks[10].visible,"Boztau arrives")
	sim.campaign(1465)
	expect(sim.pack(),"Load royal carts")
	places.update_camp(sim.realm,demo.field,demo.scenery)
	expect(not sheep.visible and not sheep.is_visible_in_tree(),"No stationary herd during travel")
	sim.campaign(1465)
	places.update_camp(sim.realm,demo.field,demo.scenery)
	expect(sheep.visible and sheep.is_visible_in_tree(),"New campaign restores stock")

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


# Optional full survey. Vary the bearing once per open cell and check
# six approaches at the edges of cliffs, water and built-up ground.
func field_survey() -> void:
	var m: RefCounted=demo.march
	var army: Node=demo.columns
	var rng:=RandomNumberGenerator.new()
	rng.seed=140
	var count_cells:=0
	var shifted:=0
	var layouts:=0
	var invalid:=0
	var min_gap:={3:INF,5:INF,6:INF}
	var mount_gap:=INF
	var furthest:=0.
	for index in m.nav.terrain.size():
		if (m.nav.terrain[index]&15)<3: continue
		var p: Vector2=m.Routes.center(index)
		if not m.World.inside(p): continue
		count_cells+=1
		var edge:=false
		for step: int in m.Routes.STEPS:
			if (m.nav.terrain[index+step]&15)<3:
				edge=true
				break
		for variant in (6 if edge else 1):
			var point:=p
			if variant>=4:
				shifted+=1
				point+=Vector2(rng.randf_range(-.49,.49),rng.randf_range(-.49,.49))
			var angle:=float(variant)*PI*.5 if variant<4 and edge else rng.randf()*TAU
			for count: int in [3,5,6]:
				var stance: RefCounted=army.standing(point,count,angle)
				var slots: PackedVector2Array=stance.slots
				layouts+=1
				for i in count:
					var q:=slots[i]
					if point.distance_squared_to(q)>maxf(furthest,18.01):
						print("Spread ",count," at ",point," direction ",angle," slots ",slots)
					furthest=maxf(furthest,point.distance_squared_to(q))
					if (m.nav.terrain[m.Routes.cell(q)]&15)<3 or army.ground.altitude(q.x,q.y)<.025:
						invalid+=1
						if invalid<=12: print("Failed ",count," at ",point," direction ",angle," #",i," slots ",slots)
						break
					for j in i:
						var gap:=q.distance_squared_to(slots[j])
						if gap<min_gap[count] and gap<=.84*.84:
							print("Narrow ",count," at ",point," direction ",angle," slots ",slots)
						min_gap[count]=minf(min_gap[count],gap)
						if count==5 and i==1: mount_gap=minf(mount_gap,gap)
	print("Field survey cells ",count_cells," shifted ",shifted," layouts ",layouts," invalid ",invalid," radius ",sqrt(furthest))
	print("Closest cavalry ",sqrt(min_gap[3])," mixed ",sqrt(min_gap[5])," escort riders ",sqrt(mount_gap)," foot ",sqrt(min_gap[6]))
	expect(count_cells>230000 and shifted>55000 and layouts>1100000,"Survey all regions")
	expect(invalid==0 and furthest<=18.01,"No invalid centre in the field survey")
	expect(min_gap[3]>1.93*1.93 and mount_gap>1.66*1.66,"Space for horses")
	expect(min_gap[5]>.84*.84 and min_gap[6]>.84*.84,"Space for infantry")

func standing_space(world: bool) -> void:
	# Repeat the same stress sample before and after changing the shape of a
	# company. Positions are campaign anchors, including ends of real links.
	var army: Node=demo.columns
	var m: RefCounted=demo.march
	var points: Array[Vector2]=[]
	for span: Dictionary in m.World.crossings:
		points.append(span.a)
		points.append(span.b)
	points.append_array([m.forces[1].p,Vector2(-5,0),Vector2(5,0),Vector2(-12,26),Vector2(4,26),
		m.Homes.GATE,m.realm.camp+Vector2(0,6),m.realm.camp+Vector2(9,0),Vector2(13,-7)])
	var rng:=RandomNumberGenerator.new()
	rng.seed=20579
	for trial in (13500 if world else 3600):
		var p:=Vector2(rng.randi_range(-301,301),rng.randi_range(-270,270)) if world else Vector2(rng.randi_range(-55,55),rng.randi_range(-35,42))
		if world and not m.World.inside(p): continue
		if (m.nav.terrain[m.Routes.cell(p)]&15)>=3: points.append(p)
	expect(points.size()>(8200 if world else 2700),"Representative passable ground")
	for count: int in [3,5,6]:
		var cases:=0
		var moved:=0
		var clearance:=INF
		var horse_gap:=INF
		var furthest:=0.
		for p in points:
			for angle: float in [0.,PI*.5,PI,PI*1.5]:
				var stance: RefCounted=army.standing(p,count,angle)
				var slots: PackedVector2Array=stance.slots
				for i in count:
					var q:=slots[i]
					if (m.nav.terrain[m.Routes.cell(q)]&15)<3 or army.ground.altitude(q.x,q.y)<.025:
						expect(false,"Bad footing at %s for %d in %d looking %.2f"%[p,i,count,angle])
						return
					if not q.is_equal_approx(p+army.formation(count,i).rotated(-angle)): moved+=1
					furthest=maxf(furthest,q.distance_squared_to(p))
					for j in i:
						var distance:=q.distance_squared_to(slots[j])
						clearance=minf(clearance,distance)
						if count==3 or (count==5 and i==1): horse_gap=minf(horse_gap,distance)
				cases+=1
		print("Stance ",count," world ",world," layouts ",cases," invalid 0 changed slots ",moved," minimum gap ",sqrt(clearance)," mounted ",sqrt(horse_gap) if count!=6 else "-"," radius ",sqrt(furthest))
		expect(furthest<=18.01 and clearance>.84*.84,"Stay together without stacking")
		if count==3: expect(horse_gap>1.93*1.93,"Leave room for the horses")
		if count==5: expect(horse_gap>1.66*1.66,"Keep the escort clear")
		if count==6 and not world: expect(moved>0,"Exercise a narrow shoulder")

func troops() -> void:
	var m: RefCounted=demo.march
	var army: Node=demo.columns
	var places: Node=demo.places
	m.choose(1)
	var hides: Array[Vector3]=[]
	for id in [0,1,2,-1]:
		expect(m.appoint(id),"Appoint a new commander")
		army.refresh()
		var company: Node3D=army.columns[1]
		var lead: Node3D=company.get_child(0)
		var leader: Dictionary=m.leaders.leading(m.forces[1])
		expect(company.get_meta("standard")[2]==leader.portrait,"Identity under the standard")
		var palette: Array=lead.Faces.PALETTES[leader.portrait]
		var tint: Color=lead.dye.get_shader_parameter("coat")
		expect(tint.is_equal_approx(Color(palette[1])),"Officer palette")
		var horse: Vector3=lead.dye.get_shader_parameter("hair")
		if horse not in hides: hides.append(horse)
		for enemy in [false,true]:
			var veteran:=preload("res://valley/duel_rider.gd").new()
			root.add_child(veteran)
			veteran.build(places.art,enemy,leader.portrait,false)
			var hide: Vector3=veteran.lance.material_override.get_shader_parameter("hair")
			expect(horse.is_equal_approx(hide),"Same horse in the field and on either side of the challenge")
			veteran.free()
	expect(hides.size()>=3,"Different officers have recognizable horses")
	var mixed: int=m.spawn(Vector2(-14,0),100,200)
	m.forces[mixed].rows[0].clan=10
	m.forces[mixed].rows[1].clan=10
	army.refresh()
	character(army.columns[1].get_child(0),19452)
	character(army.columns[2].get_child(0),9100)
	for id in [1,2,mixed]:
		var company: Node3D=army.columns[id]
		var count:=company.get_child_count()-1
		expect(count==army.group_size(m.forces[id]),"Formation size")
		if id==mixed: expect(company.get_meta("standard")[1]==10,"Boztau crest")
		for pixels in [35.,13.,4.,41.]:
			places.detail_for(pixels)
			army.detail_for()
			for i in count:
				var person: Node3D=company.get_child(i)
				var body: MeshInstance3D=person.skins[person.level]
				var weapon: MeshInstance3D=person.equipment
				var polys: int=body.mesh.surface_get_array_index_len(0)+weapon.mesh.surface_get_array_index_len(0)
				if person.shield:
					polys+=person.shield.mesh.surface_get_array_index_len(0)
					expect(person.shield.mesh==places.art.model("Shield"),"Shield detail")
				expect(person.level==places.art.level and body.visible and weapon.mesh==places.art.model(weapon.name),"Equipment LOD")
				expect(polys<=(20000 if person.mounted else 9200)*3,"Figure and armament budget")
		var worst:=0.
		var touches:=0
		var grip_error:=0.
		var clearance:=INF
		for i in 151:
			army.progress=13.5*i/150.
			army.pose(id,Vector2(-5.2+army.progress,0.),0.,true)
			for j in count:
				var figure: Node3D=company.get_child(j)
				var bones: Skeleton3D=figure.bones
				var wrist: Vector3=figure.global_transform*bones.get_bone_global_pose(figure.grip).origin
				grip_error=maxf(grip_error,wrist.distance_to(figure.equipment.global_position))
				var loc:=figure.global_position
				if absf(loc.x)>4.64 or absf(loc.z)>.02: continue
				if j>0:
					var other: Node3D=company.get_child(j-1)
					clearance=minf(clearance,loc.distance_to(other.global_position))
				var feet: RefCounted=figure.feet
				var soles: Array[Vector3]=[]
				for k in feet.legs.size():
					soles.append(figure.global_transform*bones.get_bone_global_pose(feet.legs[k][-1])*feet.sole[k])
				feet.clear()
				for k in feet.legs.size():
					var foot: Vector3=bones.get_bone_global_pose(feet.legs[k][-1])*feet.sole[k]
					if absf(foot.y)>.003: continue
					var q:=soles[k]
					var support: Vector3=army.surface(Vector2(q.x,q.z))
					worst=maxf(worst,absf(support.y-q.y))
					touches+=1
		print("Formation ",count," contacts ",touches," max ",worst," socket drift ",grip_error," spacing ",clearance)
		expect(grip_error<.001,"Weapons remain in hand")
		expect(touches>350 and worst<.013,"Boots and hooves on deck "+str(count))
		expect(clearance>(2.831 if count==3 else .994),"Single file on the bridge")
		var turn:=PackedVector2Array([Vector2(-12,-3),Vector2(-6,0),Vector2(-5,0),
			Vector2(5,0),Vector2(6,0),Vector2(6,2)])
		m.forces[id].p=turn[-1]
		army.play_orders([{"path":turn,"actor":id}])
		var seen:=0
		var drift:=0.
		var closest:=INF
		for frame in 106:
			army.tick(.01)
			if army.progress<7.5: continue
			for j in count:
				var current: Vector3=company.get_child(j).global_position
				if absf(current.x)<4.53:
					seen+=1
					drift=maxf(drift,absf(current.z))
				for k in j:
					var neighbour: Vector3=company.get_child(k).global_position
					closest=minf(closest,current.distance_to(neighbour))
		var rear: Node3D=company.get_child(count-1)
		var arrival:=rear.global_position
		army.refresh()
		expect(army.active<0 and arrival.is_equal_approx(rear.global_position) and not rear.moving,"Halt on far bank")
		expect(seen>80 and drift<.001 and arrival.x<3.1,"Trail follows the deck round a corner")
		expect(closest>(2.03 if count==3 else .72),"No overlap across the corner")
		print("Turn ",count," deck samples ",seen," drift ",drift," separation ",closest)
	# A mixed detachment may arrive in a garrison before it is ever rendered.
	army.play_orders([{"path":PackedVector2Array([Vector2(-12.,1.),Vector2(-6.,0.)]),
		"actor":881,"mounted":true,"departing":m.forces[mixed].rows}])
	expect(army.columns[881].get_child_count()==6,"Temporary mixed company")
	army.finish()
	expect(not army.columns.has(881),"Retired detachment cleaned up")
	m.campaign(1465)
	army.refresh()


func footsteps() -> void:
	const S=preload("res://valley/surface.gd")
	var f: RefCounted=demo.field
	var fx: MultiMeshInstance3D=demo.traces
	var army: Node=demo.columns
	var camel: Node=demo.places.caravan
	var events: Array[Array]=[]
	var on_step:=func(p: Vector3,d: Vector3,w: StringName,k: int) -> void: events.append([p,d,w,k])
	f.stepped.connect(on_step)
	demo.places.detail_for(65.)
	army.detail_for()
	fx.clear()
	var samples: Dictionary={}
	# Exact cycles of the imported clips, including duplicate seeks and stopping.
	expect(demo.march.pack(),"Assemble the wagons for the contact test")
	army.refresh()
	for tuple in [[army.columns[1].get_child(0),"Rider",4],[army.columns[2].get_child(0),"Guard",2],
			[camel.animals[0],"Camel",4],[army.columns[0].get_child(1),"Draught",4]]:
		var figure: Node3D=tuple[0]
		var at:=figure.global_transform
		figure.global_transform=Transform3D(Basis.IDENTITY,f.support(Vector2(-11.,10.)))
		figure.detail_for(0)
		figure.walk(0.)
		events.clear()
		for i in range(1,121):
			figure.walk(figure.step*i/60.)
			figure.walk(figure.step*i/60.)
		samples[tuple[1]]=events.size()
		expect(events.size()==2*tuple[2],"One landing per leg per gait "+tuple[1]+" got "+str(events.size()))
		for e in events:
			expect(e[1].is_equal_approx(Vector3.RIGHT) and e[2]==tuple[1],"Correct stride and heading")
			expect(absf(f.support(Vector2(e[0].x,e[0].z)).y-e[0].y)<.001,"Impact on terrain")
		events.clear()
		figure.rest()
		for i in 30: figure._process(.04)
		figure.detail_for(2)
		for i in 16: figure.walk(figure.step*i/7.)
		expect(events.is_empty(),"Rest and distant animation are quiet "+tuple[1])
		figure.rest()
		figure.detail_for(0)
		figure.global_transform=at
	demo.march.campaign(1465)
	army.refresh()
	var types: Dictionary={}
	for id in [1,2]:
		for start in [Vector2(-6.,0.),Vector2(-12.,26.),Vector2(-27.,0.),Vector2(-35.,14.)]:
			var end: Vector2=start+Vector2(16.,0.)
			events.clear()
			fx.clear()
			fx.advance(.1,(start+end)*.5,20.,.0,0)
			demo.march.forces[id].p=end
			demo.march.nav.access(true)
			var crossing: Dictionary=demo.march.nav.travel(start,end,90.,false)
			expect(crossing.has("path"),"Get route for the real crossing")
			army.play_orders([{"actor":id,"path":crossing.path}])
			var maximum:=0
			for frame in 103:
				if army.active<0: break
				army.tick(.01)
				fx.advance(.01,(start+end)*.5,20.,.0,0)
				maximum=maxi(maximum,fx.used)
			expect(army.active<0 and events.size()>8 and maximum>2,"React to an ordinary move")
			expect(fx.multimesh.visible_instance_count==fx.used and maximum<=fx.LIMIT,"Instance budget")
			fx.advance(1.01,(start+end)*.5,20.,.0,0)
			expect(fx.used==0 and not fx.visible and fx.multimesh.visible_instance_count==0,"Expire all effects")
			for event in events:
				var kind: int=event[3]
				types[kind]=types.get(kind,0)+1
				if kind==S.Terrain.WATER: expect(event[0].y<-.01 and start.y==26.,"Splash only in the ford")
				if kind==S.Terrain.TIMBER: expect(event[0].y>.5,"Wood impact on deck")
	for key in [S.Terrain.WATER,S.Terrain.TIMBER,S.Terrain.GRASS,S.Terrain.ROAD]:
		expect(types.get(key,0)>6,"Audible surface "+str(key))
	print("Foot strikes over two cycles ",samples,". Surfaces over eight orders ",types)
	fx.advance(.1,Vector2.ZERO,15.,.0,0)
	fx.touch(Vector3(64.,1.,5.),Vector3.RIGHT,&"Guard",S.Terrain.GRASS)
	fx.touch(Vector3.ZERO,Vector3.RIGHT,&"Rider",S.Terrain.TIMBER)
	expect(fx.used==0,"Cull distant effects and avoid dust on wood")
	for i in 120: fx.touch(Vector3.ZERO,Vector3.RIGHT,&"Rider",S.Terrain.WATER)
	fx.advance(.05,Vector2.ZERO,15.,.9,3)
	expect(fx.used==fx.LIMIT and fx.visible,"Bounded wakes")
	fx.advance(.01,Vector2.ZERO,120.,.9,3)
	expect(fx.used==0 and not fx.visible,"Clear wakes in atlas")
	f.stepped.disconnect(on_step)
	demo.march.campaign(1465)
	army.refresh()

func crossing_water() -> void:
	var army: Node=demo.columns
	var field: RefCounted=demo.field
	var m: RefCounted=demo.march
	const Routes=preload("res://valley/routes.gd")
	var fords: PackedVector4Array=field.stream.get_shader_parameter("fords")
	expect(fords.size()==5,"Winter shoals at five fords")
	var span_ford:=0
	var spans: PackedVector4Array=field.stream.get_shader_parameter("spans")
	expect(spans.size()==3,"Water displacement at three timber crossings")
	for key in ["shingle","gravel","canopy"]:
		expect(field.stream.get_shader_parameter(key)==field.land.get_shader_parameter(key),"Match land and river "+key)
	for key in ["ripple","ice"]:
		var map: Texture2D=field.stream.get_shader_parameter(key)
		expect(map.get_size()==Vector2(1024,1024),"Channel texture "+key)
	demo.places.detail_for(64.)
	army.detail_for()
	var links: Array=[{"a":Routes.BRIDGE[0],"b":Routes.BRIDGE[1],"ford":false,"title":"Мост Шу"},
		{"a":Routes.FORD[0],"b":Routes.FORD[1],"ford":true,"title":"Брод Шу"}]+Routes.World.crossings
	var timber:=0
	for span: Dictionary in links:
		var start: Vector2=span.a
		var end: Vector2=span.b
		var across:=start.direction_to(end)
		if span.ford:
			var crossing: Vector4=fords[span_ford]
			span_ford+=1
			var mid:=Vector2(crossing.x,crossing.y)
			var axis:=Vector2(crossing.z,crossing.w)
			expect(start.distance_to(mid-5.*axis)<.0001 and end.distance_to(mid+5.*axis)<.0001,"Ford at "+span.title)
		else:
			var map: Vector4=spans[timber]
			timber+=1
			for i in range(-4,5):
				var post:=Vector2(map.x,map.y)+Vector2(map.z,map.w)*i
				var deck:=Routes.World.deck(post)
				expect(absf(deck.x-i)<.001 and absf(deck.y)<.001,"Post "+str(i)+" "+span.title)
		var walked:=0
		var lowest:=INF
		var dry:=0
		var wet:=0
		var deepest:=0.
		var supported:=0
		for id in [1,2]:
			var a: Vector2=start if id==1 else end
			var b: Vector2=end if id==1 else start
			var after:=b+across*(4. if id==1 else -4.)
			var path:=PackedVector2Array([a,b,after])
			m.forces[id].p=after
			army.facing[id]=-a.direction_to(b).angle()
			army.play_orders([{"path":path,"actor":id}])
			var group: Node3D=army.columns[id]
			for frame in 121:
				if army.active<0: break
				army.tick(.01)
				if army.active<0: break
				for j in group.get_child_count()-1:
					var person: Node3D=group.get_child(j)
					var feet: RefCounted=person.feet
					for k in feet.legs.size():
						var q: Vector3=person.global_transform*person.bones.get_bone_global_pose(feet.legs[k][-1])*feet.sole[k]
						if field.altitude(q.x,q.z)>-.04: continue
						walked+=1
						var p:=Vector2(q.x,q.z)
						var support: Vector3=army.surface(p)
						if absf(q.y-support.y)<.015: supported+=1
						deepest=maxf(deepest,support.y-q.y)
						lowest=minf(lowest,q.y)
						if q.y<-.045: wet+=1
						elif q.y>.44: dry+=1
			expect(army.active<0 and group.global_position.distance_to(army.surface(after))<.001,"Arrive on shore "+span.title)
			for j in group.get_child_count()-1:
				var person: Node3D=group.get_child(j)
				expect(not person.moving and person.global_position.y>0.,"Dry halt "+span.title)
		print("Crossing ",span.title," samples ",walked," grounded ",supported," wet ",wet," on deck ",dry," lowest ",lowest," penetration ",deepest)
		expect(walked>100 and supported>walked*.28 and deepest<.052,"Ground contact "+span.title)
		expect(wet>walked*.31 and lowest>-.312 if span.ford else dry==walked,"Surface level "+span.title)
	m.campaign(1465)
	army.refresh()


func equine_cycle(scene: PackedScene,clip: StringName) -> void:
	# Sample between exported keyframes too. The joint by itself cannot
	# reveal a tilted toe through the ground or a heel hitting the other leg.
	var figure:=scene.instantiate()
	root.add_child(figure)
	var rig: Skeleton3D=figure.find_children("*","Skeleton3D",true,false)[0]
	var animator: AnimationPlayer=figure.get_node("AnimationPlayer")
	animator.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	animator.play(clip)
	var sole:=INF
	var narrow:=INF
	var below:=INF
	var sweep:=0.
	var fan_l:=rig.find_bone("FanL")
	var fan_r:=rig.find_bone("FanR")
	var gallop:=clip==&"Gallop"
	for i in 421:
		animator.seek(animator.current_animation_length*i/420.,true)
		if fan_l>=0 and fan_r>=0:
			sweep=maxf(sweep,rig.get_bone_pose_rotation(fan_l).angle_to(rig.get_bone_pose_rotation(fan_r)))
		for side in ["Left","Right"]:
			var fore:=Vector3.ZERO
			for prefix: String in ["Front"+side,"Hind"+side]:
				var foot:=rig.find_bone(prefix+"Foot")
				var rest:=rig.get_bone_global_rest(foot)
				var pose:=rig.get_bone_global_pose(foot)*rest.affine_inverse()
				for edge in [-.035,.161]:
					var base:=pose*Vector3(rest.origin.x+edge,0.,rest.origin.z)
					sole=minf(sole,base.y)
				var center:=pose*Vector3(rest.origin.x+.063,.05,rest.origin.z)
				if prefix.begins_with("Front"):
					fore=center
					continue
				narrow=minf(narrow,fore.distance_to(center))
				var stifle:=rig.get_bone_global_pose(rig.find_bone(prefix+"Fore")).origin
				var hock:=rig.get_bone_global_pose(rig.find_bone(prefix+"Cannon")).origin
				below=minf(below,stifle.y-hock.y)
	print("Stride ",clip," lowest shoe ",sole," closest hooves ",narrow," hock drop ",below," tail ",sweep)
	expect(sole>-.002 and sole<.001,"Both ends of the horseshoe clear the ground")
	expect(narrow>.22,"No overlap between fore and hind hooves on the same side")
	expect(below>.01,"Folded hock below stifle")
	if gallop: expect(sweep>.15 and sweep<.65,"Separate tail locks in the gallop")
	figure.free()


func duel_preparation() -> void:
	const Stage=preload("res://valley/duel_stage.gd")
	var art: RefCounted=demo.places.art
	var first: Array=[]
	var hills: PlaneMesh
	for frames: int in [0,1,2,5,9,10,15]:
		var stage:=Stage.new(720)
		root.add_child(stage)
		for i in frames: stage.prepare(art,demo.field.detail,.19)
		expect(stage.riders.is_empty(),"No participants before accepting")
		if frames>=10: expect(stage.prepared,"Finished the field while choosing")
		stage.build(true,2,5,art,demo.field.detail,.92,true,1080)
		var field:=stage.field
		var signatures: Array=[field.rng.state,field.get_child_count(),stage.contact]
		var witnesses:=0
		var meadows:=0
		var slopes:=0
		var guards:=0
		for child in field.get_children():
			if child is Stage.Field.Soldier:
				signatures.append(child.transform)
				witnesses+=1
				if child.equipment.mesh==art.library["StandardVillage"]: guards+=1
			elif child is MultiMeshInstance3D and child.material_override==field.grass:
				meadows+=1
				expect(child.multimesh.instance_count==2700,"Grass count")
				for i in [0,816,2699]: signatures.append(child.multimesh.get_instance_transform(i))
			elif child is MeshInstance3D and child.mesh==art.duel_hills:
				slopes+=1
				if frames==0: hills=child.mesh
				var bounds:=hills.get_aabb()
				expect(child.mesh==hills and is_zero_approx(bounds.end.z) and is_equal_approx(bounds.size.z,133.),"Reusable background behind the field")
		expect(field.present==52 and witnesses==52 and guards==6,"Two companies of spectators, six standards")
		expect(slopes==1 and meadows==1,"Exactly one hillside and meadow")
		for paint in field.paints:
			expect(is_equal_approx(paint.get_shader_parameter("frost"),.92),"Final season for all field materials")
		var sky:=stage.lens.environment.sky.sky_material
		expect(is_equal_approx(sky.get_shader_parameter("frost"),.92),"Season on cached sky")
		expect(stage.size==Vector2i(1728,704) and stage.riders.size()==2,"Final window and riders")
		if frames==0: first=signatures
		else: expect(signatures==first,"Same scene at every point of preparation, frame "+str(frames))
		stage.free()

func duel_motion(won: bool,unfit: bool) -> void:
	const Stage=preload("res://valley/duel_stage.gd")
	var stage:=Stage.new()
	root.add_child(stage)
	var start:=Time.get_ticks_usec()
	stage.build(won,0,5,demo.places.art,demo.field.detail,float(unfit),unfit)
	var load_ms:=(Time.get_ticks_usec()-start)/1000.
	var a:=stage.riders[0 if won else 1]
	var b:=stage.riders[1 if won else 0]
	var body: MeshInstance3D=a.bones.get_node("RiderClose")
	expect(a.bones.get_bone_count()==33 and body.mesh.surface_get_array_index_len(0)<52500*3,"Duel rig and geometry")
	stage.pose(Stage.HIT)
	var contact:=a.tip().distance_to(b.boss())
	expect(contact<.0001 and a.tip().is_equal_approx(stage.contact),"Tip at the centre of opposing shield")
	var previous:=Vector3.ZERO
	var step:=0.
	var touches:=0
	var slide:=0.
	var high:=0.
	var hand:=0.
	var face:=INF
	var ear:=INF
	var depth:=0.
	var toe:=INF
	var lower:=INF
	for i in 366:
		var t:=i*.01
		stage.pose(t)
		if i>0: step=maxf(step,previous.distance_to(b.tip()))
		previous=b.tip()
		var axis:=-b.shield.global_basis.z
		var delta:=a.tip()-b.boss()
		if delta.slide(axis).length()<.315:
			depth=minf(depth,axis.dot(delta))
		for rider in stage.riders:
			var start_point:=rider.lance.to_global(Vector3(-.952,0.,0.))
			var tip:=rider.tip()
			lower=minf(lower,minf(start_point.y,tip.y))
			if not rider.unfit or t-Stage.HIT<=stage.Rider.RELEASE:
				var fist:=rider.to_global(rider.bones.get_bone_global_pose(rider.grip).origin)
				var wrap:=Geometry3D.get_closest_point_to_segment(fist,rider.lance.to_global(Vector3(-.172,0.,0.)),rider.lance.to_global(Vector3(.143,0.,0.)))
				hand=maxf(hand,wrap.distance_to(fist))
			for mount in stage.riders:
				var bones:=mount.bones
				var idx:=bones.find_bone("Head")
				var horse:=mount.global_transform*bones.get_bone_global_pose(idx)*bones.get_bone_global_rest(idx).affine_inverse()
				for sign_z: float in [-1.,1.]:
					var base:=horse*Vector3(.94,1.946,sign_z*.073)
					var end:=horse*Vector3(.93,2.113,sign_z*.143)
					var pair:=Geometry3D.get_closest_points_between_segments(start_point,tip,base,end)
					ear=minf(ear,pair[0].distance_to(pair[1]))
				idx=bones.find_bone("Rider")
				var center:=mount.global_transform*bones.get_bone_global_pose(idx)*bones.get_bone_global_rest(idx).affine_inverse()*Vector3(-.073,2.219,0.)
				face=minf(face,center.distance_to(Geometry3D.get_closest_point_to_segment(center,start_point,tip)))
			var cycle:=stage.travel(t-stage.HIT,rider.victor)/rider.STRIDE+rider.offset
			for front in [true,false]:
				for left in [true,false]:
					var leg:=("Front" if front else "Hind")+("Left" if left else "Right")+"Foot"
					var idx:=rider.bones.find_bone(leg)
					var bind:=rider.bones.get_bone_global_rest(idx)
					var pos:=rider.bones.get_bone_global_pose(idx)*bind.affine_inverse()*Vector3(bind.origin.x,0.,bind.origin.z)
					toe=minf(toe,pos.y)
					var tick:=fposmod(cycle-(.311 if front else 0.)-(.137 if left else 0.),1.)
					if tick>=.244: continue
					touches+=1
					slide=maxf(slide,absf(pos.x-bind.origin.x-rider.STRIDE*(.122-tick)))
					high=maxf(high,absf(pos.y))
	print("Duel win ",won," unfit ",unfit," ms ",load_ms," contact ",contact," penetration ",depth,
			" grip ",hand," to head ",face," to ears ",ear," step ",step," lower ",lower)
	print("Gallop contacts ",touches," horizontal ",slide," vertical ",high," lowest ",toe)
	expect(depth>-.0001 and hand<.0001,"Deflected spear stays within grip and outside shield")
	expect(face>.185 and ear>.12,"No shaft through a rider or horse head")
	expect(step<.233 and lower>.025,"Lance follows a continuous arc above ground")
	expect(toe>-.003 and touches>650 and slide<.003 and high<.003,"No slipping or sunken hoof on the gallop")
	expect((b.tip().y<.11)==unfit,"Only an incapacitated rider loses the weapon")
	var end_pose:=b.tip()
	stage.pose(Stage.HIT)
	expect(a.tip().distance_to(b.boss())<.0001,"Repeatable impact after rewind")
	stage.pose(stage.DURATION)
	expect(b.tip().distance_to(end_pose)<.0001,"Rewind to ending")
	stage.free()


# The shader moves vertices off the flat plane. Check each box using the
# actual node's position (independent of node order) and every finest grid
# height. Coarser layers must enclose all four children, including the extra
# footprint used when pitching the Khan's camp just outside a tile.
func ground_limits(field: RefCounted) -> void:
	var previous: Dictionary={}
	var width: int=field.steps+1
	var heights: PackedFloat32Array=field.height
	for grade in 3:
		var step: int=field.CHUNK<<grade
		var boxes: Dictionary={}
		var thickness:=0.
		for node: MeshInstance3D in field.layers[grade].get_children():
			var plane: PlaneMesh=node.mesh
			var first:=Vector2(node.position.x,node.position.z)-plane.size*.5
			var bounds:=node.custom_aabb
			if Vector2(bounds.size.x,bounds.size.z)!=plane.size or Vector2(bounds.position.x,bounds.position.z)!=plane.size*-.5:
				expect(false,"Culling box must match its ground footprint")
				return
			boxes[first]=bounds
			thickness+=bounds.size.y
		expect(thickness/boxes.size()<[18.,21.,25.][grade],"Limit unnecessary terrain work for grade "+str(grade))
		for x in range(0,field.steps,step):
			for z in range(0,field.steps,step):
				var bounds: AABB=boxes[Vector2(field.axis(x),field.axis(z))]
				var low:=bounds.position.y
				var high:=bounds.end.y
				if grade==0:
					for j in range(z,z+step+1):
						var start:=j*width+x
						for k in range(start,start+step+1):
							if heights[k]<low or heights[k]>high:
								expect(false,"Ground outside its box "+str(Vector2i(x,z)))
								return
				else:
					for u in [x,x+(step>>1)]:
						for v in [z,z+(step>>1)]:
							var child: AABB=previous[Vector2(field.axis(u),field.axis(v))]
							if child.position.y<low or child.end.y>high:
								expect(false,"Missing ground at detail change "+str(Vector2i(x,z)))
								return
		previous=boxes
		expect(true,"Conservative height intervals at grade "+str(grade))

func tiled_ground() -> void:
	var field: RefCounted=demo.field
	for grade in 3:
		var layer: Node3D=field.layers[grade]
		var block:=1<<grade
		var vertices:=0
		var area:=0.
		var corners:={}
		var valid:=true
		for node: MeshInstance3D in layer.get_children():
			var tile: PlaneMesh=node.mesh
			var offset:=Vector2(node.position.x,node.position.z)-tile.size*.5
			corners[offset]=true
			area+=tile.size.x*tile.size.y
			for axis in 2:
				var pitch:=tile.size[axis]/block
				var width:=tile.subdivide_width if axis==0 else tile.subdivide_depth
				var count: int=field.CHUNK>>(grade if pitch==20. else maxi(0,grade-1))
				valid=valid and pitch in [20.,64.] and (width+1)==count*block
			vertices+=(tile.subdivide_width+1)*(tile.subdivide_depth+1)
		var steps: int=field.CHUNK*block
		for x in range(0,field.steps,steps):
			for z in range(0,field.steps,steps):
				valid=valid and corners.has(Vector2(field.axis(x),field.axis(z)))
		expect(area==float(field.half*field.half*4.) and layer.get_child_count()==[576,144,36][grade],"Coverage grade "+str(grade))
		expect(valid and vertices==[9437184,6553600,1638400][grade],"All subdivisions and shared edges "+str(grade))
	for entry in [[80.,0],[121.,0],[131.,1],[362.,2],[339.,2],[316.,1],[80.,0],
			[322.,1],[352.,1],[411.,2],[128.,1],[116.,1],[80.,0]]:
		field.detail_for(entry[0])
		for i in 3:
			expect(field.layers[i].visible==(i==entry[1]),"Continuous ground "+str(entry))


func materials() -> void:
	var field: RefCounted=demo.field
	var sun: DirectionalLight3D=demo.get_node("Sun")
	var sky: Environment=demo.get_node("World").environment
	for slot in ["strata","cleavage","sward","litter","shingle","gravel"]:
		var tile: Texture2D=field.land.get_shader_parameter(slot)
		expect(tile.get_size()==Vector2(1024,1024),"Full terrain channels "+slot)
	var m: RefCounted=demo.march
	var season: int=m.season
	var original: bool=demo.winter
	for step in [0,1,2,3,4]:
		m.season=step
		demo.winter=step%4==3
		demo.scenery.weather(-1.,step)
		demo._process(.82)
		expect(is_equal_approx(sun.rotation_degrees.x,[-44.,-49.,-38.,-33.][step%4]),"Sun pitch "+str(step))
		expect(is_equal_approx(sky.ambient_light_energy,.808 if step==3 else .681),"Skylight "+str(step))
		for mat: ShaderMaterial in [field.land,field.stream,demo.scenery.shader,demo.scenery.stone,demo.places.art.fabric]:
			expect(mat.get_shader_parameter("frost")==float(step==3),"Shared snow transition "+str(step))
		expect(field.land.get_shader_parameter("summer")==float(step==1) and field.land.get_shader_parameter("autumn")==float(step==2),"Seasons wrap around")
	m.season=season
	demo.winter=original
	demo.scenery.weather(-1.,season)
	demo._process(.82)


func ink_roads() -> void:
	var field: RefCounted=demo.field
	var texture: Texture2D=field.land.get_shader_parameter("road_marks")
	expect(is_instance_valid(texture) and texture.get_size()==Vector2(1024,768),"Silk road ink texture")
	var file:=FileAccess.open(field.MARKS,FileAccess.READ)
	if not file:
		expect(false,"Atlas directory is in the game")
		return
	expect(file.get_buffer(4).get_string_from_ascii()=="DOT3","Ink version")
	var count:=file.get_32()
	var checksum:=HashingContext.new()
	checksum.start(HashingContext.HASH_SHA256)
	checksum.update(field.routes)
	expect(file.get_buffer(32)==checksum.finish(),"Marks and commercial field match")
	var data: PackedByteArray=field._read(file)
	var limit:=768*768
	var slots:=0
	var peak:=0
	var beads: Dictionary={}
	for address in 768*768:
		var block:=data.decode_u32(address*4)
		var length:=block>>24
		if not length: continue
		var first:=block&0xffffff
		if first!=limit or length>64 or first+length>1024*768:
			expect(false,"Unsafe dot index %d"%address)
			return
		limit=first+length
		peak=maxi(peak,length)
		slots+=1
		@warning_ignore("integer_division")
		var origin:=Vector2i(address%768-384,address/768-384)
		for i in range(first,limit):
			var packed:=data.decode_u32(i*4)
			if packed>>16==(packed&65535):
				beads[origin*64+Vector2i((packed&255)-96,((packed>>8)&255)-96)]=true
	expect(count>1700 and beads.size()==count,"All distinct gold markers")
	var miss:=0.
	var checked:=0
	var trail: Curve2D=field.trail
	for i in trail.point_count:
		var p:=trail.get_point_position(i)
		var key:=Vector2i(p.floor())+Vector2i(384,384)
		var block:=data.decode_u32((key.y*768+key.x)*4)
		var start:=block&0xffffff
		var pos:=p-p.floor()-Vector2(.5,.5)
		var gap:=3.
		for j in range(start,start+(block>>24)):
			var a:=Vector2(data[j*4],data[j*4+1])/64.-Vector2(2.,2.)
			var b:=Vector2(data[j*4+2],data[j*4+3])/64.-Vector2(2.,2.)
			if a!=b: gap=minf(gap,pos.distance_to(Geometry2D.get_closest_point_to_segment(pos,a,b)))
		miss=maxf(miss,gap)
		checked+=1
	print("Ink ",count," gold markers, ",slots," cells, max ",peak," records, ",checked," caravan points, worst ",miss)
	expect(checked>1000 and miss<.012,"Unbroken caravan line")

func groves() -> void:
	var forest: RefCounted=demo.scenery
	var art: RefCounted=demo.places.art
	for species: String in forest.SPECIES:
		var previous:=3251*3
		for grade: String in forest.GRADES:
			var mesh: ArrayMesh=art.library[species+grade]
			var flags:=Mesh.ARRAY_FORMAT_VERTEX|Mesh.ARRAY_FORMAT_NORMAL|Mesh.ARRAY_FORMAT_TANGENT|Mesh.ARRAY_FORMAT_TEX_UV|Mesh.ARRAY_FORMAT_COLOR
			expect((mesh.surface_get_format(0)&flags)==flags and mesh.get_surface_count()==1, species+grade+" atlas")
			var n:=mesh.surface_get_array_index_len(0)
			expect(n>0 and n<previous,species+grade+" decreasing triangles")
			previous=n
			var bounds:=mesh.get_aabb()
			expect(bounds.position.y<0. and bounds.end.y>.17,species+grade+" anchored")
			if species=="Apple":
				var channels:=mesh.surface_get_arrays(0)
				var colors: PackedColorArray=channels[Mesh.ARRAY_COLOR]
				var coords: PackedVector2Array=channels[Mesh.ARRAY_TEX_UV]
				var points:=0
				var outside:=0
				for idx: int in channels[Mesh.ARRAY_INDEX]:
					if colors[idx].a>.85: continue
					points+=1
					var tile:=(coords[idx]*4.).floor()
					if tile!=Vector2(3,1): outside+=1
				print("Apple petals ",grade," marked indices ",points," outside ",outside)
				expect(points=={"Near":1620,"Village":300,"Far":0}[grade] and outside==0,"Cups marked in the blossom tile")
	for entry in [[22.,48.,0],[37.,27.,0],[45.,22.,1],[145.,8.,1],[157.,6.,2],[144.,9.,2],[120.,10.,1],
			[476.,4.,2],[36.,22.5,1],[34.,33.,1],[34.,34.,0],[39.,26.,0],[40.,28.,1],
			[500.,8.,2],[38.,54.,0],[145.,9.,1],[137.,7.,1],[140.,6.4,2],
			[47.,29.,1],[13.,65.,0],[114.,7.5,1],[145.,7.1,1]]:
		forest.detail_for(entry[0],entry[1])
		for i in 3:
			expect(forest.layers[i].visible==(i==entry[2]),"Only one tree layer "+str(entry))
		expect(forest.level==entry[2],"Tree hysteresis "+str(entry))
		for species: String in forest.SPECIES:
			var band: Node3D=forest.bands[species]
			var shown: bool=forest.level!=2 or species not in forest.FINE
			expect(band.visible==shown,species+" visibility "+str(entry))
			if not shown: continue
			var count:=0
			var model: ArrayMesh=art.library[species+forest.GRADES[forest.level]]
			for cell: MultiMeshInstance3D in band.get_children():
				if cell.multimesh.mesh==model: count+=cell.multimesh.instance_count
			expect(count>80 and count==forest.counts[species],species+" all batches "+str(entry))
	var field: RefCounted=demo.field
	var file:=FileAccess.open(forest.DATA,FileAccess.READ)
	file.seek(4)
	var cells:=file.get_32()
	var count:=file.get_32()
	expect(file.get_32()==2048,"Ground contact resolution")
	expect(file.get_buffer(32).hex_encode()==FileAccess.get_sha256(field.DATA),"Matching terrain")
	for text_file in ["res://valley/sites.json","res://valley/regions.json"]:
		var digest:=FileAccess.get_file_as_string(text_file).replace("\r\n","\n").sha256_text()
		expect(digest==file.get_buffer(32).hex_encode(),"Matching "+text_file)
	var table:=file.get_buffer(cells*8).to_int32_array()
	var buf: PackedFloat32Array=field._read(file).to_float32_array()
	var placed:=0
	var max_error:=.0
	var in_road:=0
	var zones:={}
	var roots:=PackedVector3Array()
	var rush: ArrayMesh=forest.templates["RushNear"]
	var vertices: PackedVector3Array=rush.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for point: Vector3 in vertices:
		if point.y<-.245: roots.append(point)
	var tips:=0
	var exposed:=0
	var offset_max:=-INF
	var steep_banks:=0
	for i in cells:
		var kind:=table[2*i]>>10
		for j in table[i*2+1]:
			var x:=buf[placed*12+3]
			var y:=buf[placed*12+7]
			var z:=buf[placed*12+11]
			if forest.SPECIES[kind] in ["Rush","Pebble"]:
				var dx: float=field.altitude(x+.18,z)-field.altitude(x-.18,z)
				var dz: float=field.altitude(x,z+.18)-field.altitude(x,z-.18)
				var slope:=Vector2(dx,dz).length()/.36
				if slope>(.9601 if forest.SPECIES[kind]=="Rush" else .7791): steep_banks+=1
			if forest.SPECIES[kind]=="Rush":
				var a:=buf[placed*12]
				var b:=buf[placed*12+2]
				for root_pos in roots:
					var pos:=Vector3(x+a*root_pos.x+b*root_pos.z,y+buf[placed*12+5]*root_pos.y,z-b*root_pos.x+a*root_pos.z)
					var diff:=pos.y-maxf(0.,field.altitude(pos.x,pos.z))
					if diff>0.: exposed+=1
					offset_max=maxf(offset_max,diff)
					tips+=1
			if kind<4: zones[Vector2i(int(floor(x/143.)),int(floor(z/124.)))]=true
			max_error=maxf(max_error,absf(y-field.altitude(x,z)))
			if field.routes[4*field.index(x,z)+1]<62: in_road+=1
			placed+=1
	expect(steep_banks==0,"No steep bank planting")
	print("Rush anchors ",tips," exposed ",exposed," max delta ",offset_max)
	expect(tips>0 and exposed==0,"Rush roots meet the bank")
	print("Vegetation and stones ",placed,", occupied forest zones ",zones.size(),", max elevation error ",max_error,", in road ",in_road)
	expect(placed==count and placed>100000 and zones.size()>=21,"Living regions")
	expect(max_error<.001,"Heights after float conversion")
	expect(in_road==0,"Road and bridge clearance")
	for season in [0,1,2,3,4]:
		forest.weather(-1.,season)
		expect(forest.bloom==float(season%4==0) and forest.autumn==float(season==2),"Growing season "+str(season))
	forest.detail_for(26.,52.)
	forest.sightlines(demo.view,demo.columns)
	expect(forest.centres.size()>=2,"Visible formations under the canopy")
	forest.detail_for(500.,3.)
	forest.sightlines(demo.view,demo.columns)
	expect(forest.centres.is_empty(),"Distant map excludes individual openings")


func wingpoints(bird: Node3D) -> PackedVector3Array:
	var mesh: ArrayMesh=bird.skins[0].mesh
	var vertices: PackedVector3Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var ends:=PackedVector3Array([Vector3.ZERO,Vector3.ZERO])
	for v in vertices:
		if v.z<ends[0].z: ends[0]=v
		if v.z>ends[1].z: ends[1]=v
	var spread:=Vector2(INF,0.)
	var altitude:=Vector2(INF,-INF)
	var symmetry:=0.
	for i in 451:
		bird.pose(Transform3D.IDENTITY,i*bird.player.current_animation_length/450./bird.speed,true)
		var l:=held(bird,"LeftHand",ends[0])
		var r:=held(bird,"RightHand",ends[1])
		symmetry=maxf(symmetry,l.distance_to(r*Vector3(1.,1.,-1.)))
		var w:=r.distance_to(l)
		spread=Vector2(minf(spread.x,w),maxf(spread.y,w))
		altitude=Vector2(minf(altitude.x,r.y),maxf(altitude.y,r.y))
	print(bird.player.current_animation," spread ",spread,", vertical motion ",altitude,", asymmetry ",symmetry)
	expect(symmetry<.004 and spread.x>.72 and spread.y<1.79 and spread.y>1.19,"Opposed wingtips")
	expect(altitude.x<-.15 and altitude.y>.301,"Downstroke and recovery")
	return ends

func height_margin(bird: Node3D,tips: PackedVector3Array,pose: Transform3D,t: float) -> float:
	bird.pose(pose,t,true)
	var l:=held(bird,"LeftHand",tips[0])
	var r:=held(bird,"RightHand",tips[1])
	return minf(l.y-demo.field.altitude(l.x,l.z),r.y-demo.field.altitude(r.x,r.z))

func birds() -> void:
	var sky: Node3D=demo.flight
	expect(sky.eagles.size()==6 and sky.cranes.size()==21,"Three migrating flocks and six thermals")
	character(sky.cranes[0],5800,["Passage"])
	character(sky.eagles[0],5800,["Soar"])
	var wings:=wingpoints(sky.cranes[0])
	var fan:=wingpoints(sky.eagles[0])
	var spacing:=INF
	var clearance:=INF
	var altitude:=0.
	var drift:=0.
	var n:=0
	for i in sky.eagles.size():
		for tick in 522:
			var t:=tick*.05
			var eagle: Transform3D=sky.soar(i,t)
			clearance=minf(clearance,height_margin(sky.eagles[i],fan,eagle,t))
			altitude=maxf(altitude,eagle.origin.y)
			n+=1
	for north in [true,false]:
		for lane in sky.TRACKS.size():
			for tick in 1120:
				var t:=tick*.1
				var flock:=PackedVector3Array()
				for i in sky.GROUP:
					var p: Transform3D=sky.passage(lane,i,t,north)
					for other in flock: spacing=minf(spacing,other.distance_to(p.origin))
					flock.append(p.origin)
					var bird: Node3D=sky.cranes[lane*sky.GROUP+i]
					clearance=minf(clearance,height_margin(bird,wings,p,t))
					altitude=maxf(altitude,p.origin.y)
					drift=maxf(drift,p.basis.x.angle_to(Vector3.FORWARD if north else Vector3.BACK))
					n+=1
	print("Flight poses ",n,", min wing clearance ",clearance,", flock spacing ",spacing,", highest body ",altitude,", heading delta ",rad_to_deg(drift))
	expect(clearance>3.9 and altitude<38.1,"Room between terrain and near plane")
	expect(spacing>1.42 and drift<deg_to_rad(30.),"No collisions or accidental change of course")
	var cam: Camera3D=demo.view
	sky.locked=true
	sky.seconds=29.
	sky.north=true
	sky.migration=1.
	cam.preset(0,true)
	var p: Vector3=sky.passage(0,0,sky.seconds,true).origin
	cam.focus=Vector2(p.x,p.z)-Vector2(0.,p.y/tan(deg_to_rad(cam.tilt))).rotated(-cam.bearing)
	cam.aim()
	sky.advance(.6,cam,0,0.)
	expect(sky.cranes[0].is_visible_in_tree() and not sky.cranes[7].visible,"Spring, cull distant flyways")
	sky.advance(.6,cam,1,0.)
	expect(sky.migration==.0 and not sky.cranes[0].visible,"Summer departure")
	sky.advance(.6,cam,2,0.)
	expect(sky.cranes[0].visible and not sky.north,"Autumn return")
	sky.advance(.6,cam,2,1.)
	expect(not sky.visible,"Hide over the atlas")
	sky.enabled=false
	sky.advance(.6,cam,2,0.)
	expect(not sky.visible,"Hide on request")
	sky.enabled=true
	sky.locked=false
	sky.seconds=0.

func winter_air() -> void:
	var cam: Camera3D=demo.view
	var air: MultiMeshInstance3D=demo.air
	cam.preset(0,true)
	expect(air.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"No weather shadows")
	expect(air.multimesh.instance_count==air.LIMIT and air.multimesh.use_custom_data,"Particle pool")
	expect(air.coating.get_shader_parameter("elevation")==demo.field.land.get_shader_parameter("elevation"),"Same hills under snow")
	for entry in [[0.,0.,true,false],[1.,1.,true,false],[1.,0.,false,false],[1.,0.,true,true]]:
		air.enabled=entry[2]
		air.advance(1./60.,cam,entry[0],entry[1])
		expect(air.visible==entry[3],"View or season "+str(entry))
	for p in [Vector2(-303.,174.),Vector2(240.,83.),Vector2(-16.,5.)]:
		cam.focus=p
		cam.aim()
		air.advance(air.PERIOD,cam,1.,0.)
		expect(air.seconds<air.PERIOD and air.visible,"Wrapped clock")
		expect(air.multimesh.custom_aabb.has_point(Vector3(p.x,0.,p.y)-air.position),"Culling volume covers terrain")
	cam.preset(1,true)
	air.advance(1./60.,cam,1.,0.)
	expect(not air.visible,"Hide weather at distance")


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
	if "--field" in OS.get_cmdline_user_args(): field_survey()
	group("Royal",60000)
	group("Clan",70000)
	group("Flock",24000)
	group("Stall",8000)
	group("Fold",8000)
	tiled_ground()
	ground_limits(demo.field)
	materials()
	ink_roads()
	groves()
	sites()
	sheepfold()
	ground_shadows()
	cities()
	rural()
	craftsmanship()
	caravans()
	wagons()
	standing_space(false)
	standing_space(true)
	troops()
	crossing_water()
	footsteps()
	equine_cycle(preload("res://valley/art/workshop/riders.glb"),&"Pace")
	equine_cycle(preload("res://valley/art/workshop/champion.glb"),&"Gallop")
	duel_preparation()
	for outcome in [false,true]:
		for unfit in [false,true]: duel_motion(outcome,unfit)
	winter_air()
	birds()
	load_old_city()
	await demo.sounds.drain()
	print("Workshop: ",checks," checks, ",failures," failed")
	quit(1 if failures else 0)
