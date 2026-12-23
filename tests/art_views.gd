extends SceneTree
# GPU-only capture of the live scene, with the same camera in each iteration.
# args after -- are directory name under builds, width, height and one or more views.
var game: Node
var shots: Dictionary={
	"cranes":[Vector2.ZERO,0.,13.,48.,-.017,28.97,0],
	"low-cranes":[Vector2.ZERO,0.,13.,34.,1.146,29.28,0],
	"autumn-cranes":[Vector2.ZERO,0.,13.,52.,.76,29.22,0],
	"autumn-talas":[Vector2.ZERO,0.,24.,57.,1.284,66.33,1],
	"flyway":[Vector2.ZERO,0.,44.,44.,.078,29.51,0],
	"eagle":[Vector2.ZERO,0.,13.,52.,.46,3.14,-1],
	"soaring":[Vector2.ZERO,0.,13.,67.,.175,8.49,-2],
	"winter-eagle":[Vector2.ZERO,0.,13.,34.,-1.179,4.92,-1],
	"camp":[Vector2(-24,6.4),3.,13.,36.,-.33],
	"ruins-free":[Vector2(-24,6.4),3.,13.,34.,.52],
	"far-camp":[Vector2(-85,13),3.,13.,34.,.52],
	"winter-far":[Vector2(-85,13),3.,13.,34.,.52],
	"steppe-clan":[Vector2(151.,31.),3.5,13.,41.,.413],
	"winter-steppe-clan":[Vector2(151.,31.),3.5,13.,41.,.413],
	"market":[Vector2(-24,6.4),3.,13.,34.,.52],
	"ewe":[Vector2(-18.25,9.23),2.33,13.,36.,-.64],
	"lamb":[Vector2(-18.25,9.23),2.33,13.,36.,-.64],
	"low-flock":[Vector2(-18.25,9.23),2.33,13.,36.,-.64],
	"no-flock":[Vector2(-18.25,9.23),2.33,13.,36.,-.64],
	"winter-pen":[Vector2(-19.12,9.08),2.33,13.,36.,.23],
	"clan":[Vector2(-51,-14),3.5,13.,39.,.42],
	"city":[Vector2(26,-8.8),3.1,13.,34.,-.48],
	"gate":[Vector2(26,-8.8),3.1,13.,34.,.59],
	"capital":[Vector2(26,-8.8),3.35,13.,45.,-.37],
	"winter-city":[Vector2(26,-8.8),3.12,13.,39.,.46],
	"closed":[Vector2(26,-8.8),3.1,13.,34.,.09],
	"south-approach":[Vector2(-10.,137.),1.47,39.,39.,-.36],
	"syr-ford":[Vector2(-253.,118.),.92,26.,48.,1.34],
	"akbura":[Vector2(-211.,-70.),3.47,24.,44.,-.27],
	"karasai":[Vector2(193.,-98.),4.15,21.,36.,-.34],
	"otyrar-road":[Vector2(-136.,139.),3.27,31.,43.,.379],
	"taraz-road":[Vector2(-123.,-23.),3.21,36.,42.,-.38],
	"sygnak-road":[Vector2(-264.,53.),3.16,35.,38.,.23],
	"northern-pass":[Vector2(39.,-39.),5.43,33.,42.,-.31],
	"taraz":[Vector2(-123,-23),4.32,13.,37.,.26],
	"sygnak":[Vector2(-268,52),3.8,13.,37.,-.46],
	"sauran":[Vector2(-216,85),4.3,13.,39.,-.04],
	"otyrar":[Vector2(-136,139),4.2,13.,37.,.51],
	"koksu":[Vector2(170,-87),4.21,13.,35.,-.33],
	"winter-craft":[Vector2(46.2,-2.1),3.1,13.,38.,.124],
	"potter":[Vector2(46.2,-2.1),3.1,13.,34.,.712],
	"idle-kilns":[Vector2(46.2,-2.1),3.1,13.,34.,.712],
	"basket":[Vector2(-26.,9.3),2.64,13.,34.,.264],
	"summer-cross":[Vector2(19.4,20.1),2.45,13.,34.,.375],
	"lane":[Vector2(22.2,-5.4),3.12,13.,47.,-.098],
	"craft":[Vector2(48,-4.5),3.7,13.,34.,.5],
	"wagon":[Vector2(-24.98,6.4),3.15,13.,34.,-.41],
	"wagon-front":[Vector2(-24.98,6.4),3.15,13.,34.,.507],
	"wagon-road":[Vector2(-14.,0.),2.43,13.,36.,-.21],
	"wagon-span":[Vector2(.221,.0),2.61,13.,34.,.231],
	"camels":[Vector2(-15.,0.),1.55,13.,34.,-.252],
	"camels-close":[Vector2(-15.,0.),1.55,13.,34.,.581],
	"camels-pass":[Vector2(39.,-32.),1.55,13.,36.,-.41],
	"camels-cross":[Vector2(0.,0.),2.2,13.,34.,.221],
	"camels-rest":[Vector2(22.,.7),1.69,13.,34.,.376],
	"spring-lake":[Vector2(216.,-147.),1.1,56.,44.,.263],
	"winter-inlet":[Vector2(207.,-158.),1.,32.,44.,.84],
	"winter-lake":[Vector2(224.,-133.),1.1,17.,37.,.182],
	"winter-shallows":[Vector2(-4.,26.),.71,13.,41.,.164],
	"winter-bridge":[Vector2(0,0),1.73,13.,34.,-.513],
	"lake":[Vector2(0.,90.),1.,95.,66.,.034],
	"shoals":[Vector2(6.,91.),1.28,35.,38.,.497],
	"bank":[Vector2(-15.,91.),1.28,35.,34.,-1.224],
	"summer-lake":[Vector2(0.,90.),1.,84.,51.,.034],
	"winter-bay":[Vector2(-6.,69.),1.25,31.,39.,.117],
	"bend":[Vector2(-5.,-10.),1.7,13.,38.,-.151],
	"sun-glare":[Vector2(0.,0.),1.87,13.,44.,1.243],
	"talas-end":[Vector2(-142.,-155.),1.12,28.,45.,-.21],
	"wading":[Vector2(-4.84,26.),1.38,13.,34.,-.216],
	"river-foot":[Vector2(-4.84,26.),1.13,13.,34.,.286],
	"winter-syr":[Vector2(-253.,118.),1.1,17.,41.,.867],
	"ledge":[Vector2(217.878,-75.182),7.13,13.,34.,-1.98],
	"hillside":[Vector2(-36.863,116.572),7.68,13.,34.,-2.13],
	"pebbles":[Vector2(-23.47,94.064),.77,13.,34.,2.43],
	"winter-pebbles":[Vector2(-23.47,94.064),.77,13.,34.,2.43],
	"pebbles-high":[Vector2(-23.47,94.064),.77,13.,64.,1.22],
	"winter-rockpool":[Vector2(-157.895,176.997),.44,13.,34.,2.47],
	"rockpool":[Vector2(-157.895,176.997),.44,13.,34.,2.47],
	"winter-bank":[Vector2(-157.895,176.997),.44,13.,34.,2.47],
	"reeds":[Vector2(-10.,137.),1.48,13.,36.,-.23],
	"summer-reeds":[Vector2(-10.,137.),1.48,13.,36.,-.23],
	"autumn-reeds":[Vector2(-10.,137.),1.48,13.,36.,-.23],
	"winter-reeds":[Vector2(-10.,137.),1.48,13.,36.,-.23],
	"winter-south":[Vector2(-10.,137.),1.5,18.,37.,-.23],
	"winter-north":[Vector2(.7,-115.),1.5,18.,36.,-.515],
	"winter-talas":[Vector2(-144.,-115.),1.23,18.,38.,.843],
	"winter-ford":[Vector2(-4.84,26.),1.38,13.,34.,-.216],
	"bridge":[Vector2(0,0),1.73,13.,34.,-.513],
	"talas":[Vector2(-148,-5),1.29,14.,34.,.322],
	"otyrar-crossing":[Vector2(-171,159),1.7,17.,39.,-1.13],
	"summer-farm":[Vector2(20,18.5),2.8,13.,34.,-.44],
	"autumn-farm":[Vector2(20,18.5),2.8,13.,34.,-.44],
	"winter-farm":[Vector2(20,18.5),2.8,13.,34.,-.44],
	"grain":[Vector2(20,18.5),2.8,13.,34.,-.44],
	"summer-heading":[Vector2(20,18.5),2.8,13.,34.,-.44],
	"summer-tiller":[Vector2(20,18.5),2.8,13.,34.,-.44],
	"summer-farm-mid":[Vector2(20,18.5),2.8,63.,44.,-.44],
	"summer-farm-far":[Vector2(20,18.5),2.8,168.,65.,-.44],
	"willow":[Vector2(-6.7,-3.7),1.78,13.,35.,.94],
	"autumn-willow":[Vector2(-6.7,-3.7),1.78,13.,35.,.94],
	"winter-willow":[Vector2(-6.7,-3.7),1.78,13.,35.,.94],
	"standing-wood":[Vector2(-7.12,-3.7),2.24,13.,34.,-.66],
	"forest-ride":[Vector2(-7.12,-3.7),2.24,13.,34.,-.66],
	"forest-turn":[Vector2(-7.12,-3.7),2.24,13.,34.,2.472],
	"bracken":[Vector2(27.,-22.),4.,17.,34.,-.61],
	"orchard-atlas":[Vector2(26.6,18.5),2.9,162.,65.,.87],
	"orchard-village":[Vector2(26.6,18.5),2.9,64.,42.,.87],
	"orchard-mid":[Vector2(26.6,18.5),2.9,27.,34.,.87],
	"orchard-high":[Vector2(26.6,18.5),2.9,44.,34.,.87],
	"summer-orchard":[Vector2(26.6,18.5),2.9,13.,34.,.87],
	"winter-orchard":[Vector2(26.6,18.5),2.9,13.,34.,.87],
	"autumn-orchard":[Vector2(26.6,18.5),2.9,13.,34.,.87],
	"orchard":[Vector2(26.6,18.5),2.9,13.,34.,.87],
	"ford":[Vector2(0,2),.9,22.,37.,-.28],
	"winter":[Vector2(-23,5),2.5,23.,39.,.21],
	"grass":[Vector2(-10,5),1.2,13.,37.,.5],
	"bluff":[Vector2(33.,-41.),6.8,13.,34.,.317],
	"moraine":[Vector2(-5.,-57.),8.1,41.,39.,.24],
	"shallows":[Vector2(-4.,26.),.71,13.,41.,.164],
	"estuary":[Vector2(-4.,26.),1.,29.,44.,-.611],
	"summer-valley":[Vector2(0,-6),1.5,64.,44.,0.],
	"winter-valley":[Vector2(0,-6),1.5,64.,44.,0.],
	"autumn-valley":[Vector2(0,-6),1.5,64.,44.,0.],
	"gorge":[Vector2(3,-39),4.,32.,37.,-.08],
	"canter":[Vector2(-11,10),2.52,13.,34.,-.61],
	"winter-ride":[Vector2(-11,10),2.59,13.,34.,-.61],
	"on-foot":[Vector2(13,-7),1.75,13.,34.,.65],
	"camels-dust":[Vector2(-15.,0.),1.55,13.,34.,-.252],
	"wake":[Vector2(-6.34,26.),1.13,13.,39.,.614],
	"riders":[Vector2(-11,10),2.98,13.,34.,.611],
	"mixed":[Vector2(-11,10),2.53,13.,34.,.27],
	"leader":[Vector2(-11,10),2.73,13.,34.,-.81],
	"infantry":[Vector2(13,-7),2.21,13.,34.,-.293],
	"marching":[Vector2(0,0),2.63,13.,34.,-.251],
	"crossed":[Vector2(1.,0.),2.69,13.,36.,.391],
	"patrol":[Vector2(1.,0.),2.26,13.,34.,-.48],
	"knights":[Vector2(-11,10),1.85,13.,34.,-.78],
	"guards":[Vector2(13,-7),1.3,13.,34.,.67],
	"right-of-way":[Vector2(0,-6),1.5,64.,44.,0.],
	"convoy-range":[Vector2(-24.,7.),1.5,39.,46.,-.444],
	"reach":[Vector2(0,-6),1.5,64.,44.,0.],
	"edge":[Vector2(-22.6,-6.7),1.64,13.,38.,.426],
	"summer-edge":[Vector2(-11,10),1.7,39.,48.,0.],
	"winter-edge":[Vector2(-11,10),1.7,54.,46.,0.],
	"reach-ink":[Vector2(-11,10),1.7,136.,63.,.05],
	"valley":[Vector2(0,-6),1.5,64.,44.,0.],
	"range":[Vector2(2,-21),2.7,124.,58.,.13],
	"vellum":[Vector2(0,-6),1.5,64.,44.,0.],
	"ink":[Vector2(12,-4),1.4,24.,38.,-.14],
	"junction":[Vector2(-124.,-16.66),2.7,14.,57.,.1],
	"ink-ford":[Vector2(-4.,26.),1.04,24.,48.,.15],
	"ink-camp":[Vector2(-24.,6.4),2.76,16.,38.,.52],
	"ink-pass":[Vector2(37.,-32.),5.51,33.,47.,-.14],
	"ink-syr":[Vector2(-253.,118.),.92,34.,48.,1.22],
	"silk-road":[Vector2(-123.,-23.),3.21,47.,48.,-.34],
	"atlas":[Vector2(-52,-3),2.7,495.,72.,0.]
}
func _initialize() -> void:
	call_deferred("shoot")

func footfalls(label: String,s: Array) -> void:
	var army: Node=game.columns
	var caravan: Node=game.places.caravan
	var creek:=label in ["wading","winter-ford","river-foot","wake"]
	var guard:=label in ["river-foot","on-foot"]
	var drag:=label=="camels-dust"
	if not creek and not drag and label not in ["canter","winter-ride","on-foot"]: return
	var centre: Vector2=Vector2(-4.,26.) if creek else s[0]
	var distance: float=caravan.distance
	var angle:=PI if guard else .0
	var actor:=2 if guard else 1
	var speed:=16. if creek else 14.
	var dt:=1./60.
	var phase:=.373 if label=="wake" else 1.31
	for i in range(-36,1):
		if drag:
			caravan.distance=distance+i*dt*caravan.SPEED
			caravan.pose(true)
		else:
			var p:=centre+Vector2.from_angle(-angle)*i*dt*speed
			army.progress=phase+i*dt*(1.364*2.38 if guard else 2.08*2.84)
			army.pose(actor,p,angle,true)
		game.traces.advance(dt,s[0],s[2],game.frost,game.march.season)
	print("STEP ",label," instances ",game.traces.used)

func branch_masks() -> bool:
	var leaves: Image=game.scenery.shader.get_shader_parameter("foliage").get_image()
	var timber: Image=game.scenery.shader.get_shader_parameter("relief").get_image()
	if leaves==null or timber==null or leaves.get_size()!=Vector2i(2048,2048) or timber.get_size()!=leaves.get_size(): return false
	if leaves.is_compressed() and leaves.decompress()!=OK: return false
	if timber.is_compressed() and timber.decompress()!=OK: return false
	for i in range(3,9):
		var green:=.0
		var wood:=.0
		var rough:=.0
		var n:=0
		for x in range((i%4)*512+16,(i%4+1)*512-16,4):
			for y in range(floori(i/4.)*512+16,(floori(i/4.)+1)*512-16,4):
				green+=leaves.get_pixel(x,y).a
				var tone:=timber.get_pixel(x,y)
				wood+=maxf(0.,(tone.a-.03137)*1.03239)
				rough+=tone.b
				n+=1
		var ratio:=wood/maxf(.01,green)
		print("Branch mask ",i," winter to spring ",ratio," roughness ",rough/n)
		if ratio<.028 or ratio>.195 or rough/n<.663 or rough/n>.814: return false
	return true

func check_reach(label: String) -> bool:
	var m: RefCounted=game.march
	var land: ShaderMaterial=game.field.land
	var surface: Image=land.get_shader_parameter("accessible").get_image()
	var seen: Image=land.get_shader_parameter("reachable").get_image()
	if not land.get_shader_parameter("show_march") or land.get_shader_parameter("closed")==m.nav.allowed: return false
	if not surface or not seen or seen.get_data()!=m.nav.reachable: return false
	if surface.get_format()!=Image.FORMAT_RG8 or surface.get_size()!=Vector2i(m.nav.N,m.nav.N): return false
	var mask:=surface.get_data()
	var costs: PackedByteArray=m.nav.terrain
	var lit:=0
	var closed:=0
	var impassable:=0
	var errors:=0
	for i in costs.size():
		var open: bool=(costs[i]&15)>=3
		var treaty: bool=open and (costs[i]&m.Routes.FOREIGN)!=0
		if mask[2*i]!=(255 if open else 0) or mask[2*i+1]!=(255 if treaty else 0): errors+=1
		if not open: impassable+=1
		if treaty and not m.nav.allowed: closed+=1
		if m.nav.reachable[i]:
			lit+=1
			if not open or (treaty and not m.nav.allowed): errors+=1
	var camp: int=m.Routes.cell(m.realm.camp)
	var gate: int=m.Routes.cell(m.Homes.GATE)
	var can_enter: bool=m.nav.reachable[gate]>0
	print("Footpaths ",label," cells ",costs.size()," errors ",errors," blocked ",impassable," frontier ",closed," reachable ",lit," camp ",mask[2*camp]," gate ",can_enter)
	if can_enter!=(label=="right-of-way"): return false
	if (mask[2*camp]>0)!=(label=="convoy-range"): return false
	return lit>12 and impassable>60 and errors==0 and (closed==0)==m.nav.allowed

func shoot() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()<4 or not args[0].is_valid_filename() or args[0].begins_with("."):
		push_error("Expected folder, width, height, views")
		quit(1)
		return
	var output:="res://builds/"+args[0]
	if DirAccess.make_dir_recursive_absolute(output)!=OK:
		push_error("Cannot write "+output)
		quit(1)
		return
	game=load("res://valley/valley.tscn").instantiate()
	root.add_child(game)
	game.get_node("HUD").hide()
	game.hidden_ui=true
	await process_frame
	if args.has("winter-willow") and not branch_masks():
		push_error("Imported branch masks")
		quit(1)
		return
	var cam: Camera3D=game.view
	var viewport:=Vector2i(int(args[1]),int(args[2]))
	root.size=viewport
	await process_frame
	for label: String in args.slice(3):
		if not shots.has(label):
			push_error("No camera for "+label)
			quit(1)
			return
		var s: Array=shots[label].duplicate()
		var moved:=label in ["ruins-free","far-camp","winter-far"]
		if moved:
			var target:=Vector2(-85.,13.)
			game.march.realm.pitch(target,game.march.season)
			game.march.realm.buildings[2]=0
			game.places.update_camp(game.march.realm,game.field,game.scenery)
			if label!="ruins-free": s[1]=game.places.models[3].position.y+.861
		if label.begins_with("wagon"):
			if not game.march.realm.packed:
				game.march.campaign(950)
				if not game.march.pack():
					push_error(game.march.message)
					quit(1)
					return
				game.columns.refresh()
				game.places.update_camp(game.march.realm,game.field,game.scenery)
			var moving:=label in ["wagon-road","wagon-span"]
			var path: Vector2=(s[0]+Vector2(1.24,0.)) if moving else game.march.realm.camp
			game.columns.progress=9.3 if moving else 0.
			game.columns.pose(0,path,0.,moving)
		elif game.march.realm.packed:
			game.march.campaign(950)
			game.columns.refresh()
			game.places.update_camp(game.march.realm,game.field,game.scenery)
		if label.begins_with("camels"):
			var caravan: Node=game.places.caravan
			caravan.playing=false
			caravan.distance=game.field.trail.get_closest_offset(s[0])
			caravan.pose(label!="camels-rest")
			var middle: Vector3=caravan.center()
			s[0]=Vector2(middle.x,middle.z)
			s[1]=middle.y
		else:
			game.places.caravan.restart()
		var army: Node=game.columns
		army.progress=1.31
		if label=="marching": army.pose(1,Vector2(3.,0.),0.,true)
		else: army.pose(1,game.march.forces[1].p,0.)
		if label=="crossed": army.pose(1,Vector2(-.3,0.),PI,true)
		if label.begins_with("forest-"): army.pose(1,Vector2(-7.12,-3.7),.516,true)
		if label in ["wading","winter-ford"]: army.pose(1,Vector2(-4.,26.),0.,true)
		if label=="riders": army.pose(1,game.march.forces[1].p,0.,true)
		if label=="mixed" or label=="leader":
			var force: Dictionary=game.march.forces[1]
			game.march.choose(1)
			game.march.appoint(2)
			if label=="mixed":
				force.rows.append({"id":9999,"mounted":false,"size_now":174,"full":200})
				game.march.Squads.assign_rows(force,force.rows)
			army.refresh()
			army.pose(1,force.p,0.,label=="mixed")
		if label=="patrol": army.pose(2,Vector2(3.7,0.),0.,true)
		elif label=="river-foot": army.pose(2,Vector2(-4.,26.),PI,true)
		else: army.pose(2,game.march.forces[2].p,PI)
		game.march.realm.level=10 if label in ["capital","winter-city"] else 4
		game.march.war=label=="closed"
		game.march.realm.craft_blocked=label=="idle-kilns"
		game.places.art.guard(1.,game.march.realm,game.march.war)
		if label in ["market","basket"] and not game.march.realm.buildings.has(2):
			game.march.purchase(9,2)
			game.march.purchase(9,3)
			game.show_detail()
		var fenced:=label in ["ewe","lamb","low-flock","no-flock","winter-pen"]
		if fenced:
			game.march.realm.buildings[3]=0
			game.march.realm.livestock[9]={"low-flock":610,"no-flock":0}.get(label,6000)
			game.places.update_camp(game.march.realm,game.field,game.scenery)
			game.places.flocks[9].set_process(false)
			game.places.flocks[9].player.seek(4.07 if label=="lamb" else 1.89,true)
		game.winter=label.begins_with("winter")
		game.frost=float(game.winter)
		game.march.season={"summer":1,"autumn":2,"winter":3}.get(label.get_slice("-",0),0)
		var coverage:=label in ["right-of-way","convoy-range","reach","edge","summer-edge","winter-edge","reach-ink"]
		if coverage:
			if label=="right-of-way" and not game.march.treaty(false):
				push_error("Passage "+game.march.message)
				quit(1)
				return
			if label=="convoy-range":
				if not game.march.pack():
					push_error("Cannot pack")
					quit(1)
					return
				game.places.update_camp(game.march.realm,game.field,game.scenery)
			else: game.march.choose(1)
			if label.ends_with("edge"):
				game.march.nav.spread(game.march.forces[1].p,22.,game.winter)
			army.refresh()
		game.scenery.weather(-1.,game.march.season)
		game.places.art.weather(-1.,game.march.season,game.frost,0.,s[2])
		game.layer=2 if label in ["vellum","ink"] or label.begins_with("ink-") else 0
		game.route_mode=1 if label in ["junction","silk-road"] else 0
		game.atlas=1. if game.layer==2 else smoothstep(84.,120.,s[2])
		var sky: Node=game.flight
		sky.locked=s.size()>5
		if sky.locked:
			sky.seconds=s[5]
			sky.north=game.march.season==0
			sky.migration=float(game.march.season in [0,2])
			var pose: Transform3D=sky.soar(-s[6]-1,s[5]) if s[6]<0 else sky.passage(s[6],0,s[5],sky.north)
			var anchor: Vector3=pose.origin if s[6]<0 else pose.origin-pose.basis.x*1.69
			s[0]=Vector2(anchor.x,anchor.z)
			s[1]=anchor.y
		else:
			sky.seconds=0.
		var focus: Vector2=s[0]-Vector2(0.,s[1]/tan(deg_to_rad(s[3]))).rotated(-s[4])
		cam.tilt=s[3]
		cam.tilt_goal=s[3]
		cam.zoom_goal=s[2]
		cam.scale_height=s[2]
		cam.bearing=s[4]
		cam.yaw_goal=s[4]
		cam.goal=focus
		cam.focus=focus
		cam.aim()
		game.sync()
		game.traces.clear()
		for i in 4: await RenderingServer.frame_post_draw
		for resident: Node in game.places.life.people:
			if not resident.visible: continue
			match label:
				"potter","winter-craft","market","basket": resident.pose(1.417,false)
				"summer-cross": resident.pose(resident.trip*3.34/10.93,false)
				"lane": resident.pose(resident.period-3.718,false)
		footfalls(label,s)
		# Freeze one frame after camera and weather settle. Image encoding
		# time must not advance the transition between these staged dates.
		var growing:=label in ["summer-heading","summer-tiller"]
		if growing:
			game.set_process(false)
			game.places.art.weather(-1.,0,0.,0.,s[2])
			game.places.art.weather(.287 if label=="summer-heading" else .182,1,0.,0.,s[2])
		await RenderingServer.frame_post_draw
		if growing: game.set_process(true)
		if label in ["grain","summer-tiller","summer-heading"] or label.contains("farm"):
			var rural: RefCounted=game.places.art
			var maturity: float=rural.ears.get_shader_parameter("ripeness")
			print("Wheat ",label," grade ",rural.level," ripe ",maturity," height ",rural.ears.get_shader_parameter("growth"))
			if (label=="summer-farm-mid" and rural.level!=1) or (label=="summer-farm-far" and rural.level!=2) or (label=="summer-heading" and absf(maturity-.6)>.01) or (label=="summer-tiller" and absf(maturity-.395)>.01):
				push_error("Field state "+label)
				quit(1)
				return
		if label.contains("orchard"):
			var tree: RefCounted=game.scenery
			var sprouting: float=tree.shader.get_shader_parameter("bloom")
			print("Apple ",label," grade ",tree.level," bloom ",sprouting)
			if not is_equal_approx(sprouting,float(game.march.season==0)) or (label=="orchard-atlas" and tree.level!=2) or (label=="orchard-village" and tree.level!=1):
				push_error("Blossom state "+label)
				quit(1)
				return
		if coverage and not check_reach(label):
			push_error("Travel mask "+label)
			quit(1)
			return
		var img:=root.get_texture().get_image()
		if img.get_size()!=viewport or img.save_png(output+"/"+label+".png")!=OK:
			push_error("Image capture "+label)
			quit(1)
			return
		if fenced:
			game.march.realm.buildings.erase(3)
			game.march.realm.livestock[9]=6000
			game.places.update_camp(game.march.realm,game.field,game.scenery)
			game.places.flocks[9].set_process(game.places.art.level<2)
		if moved or coverage or label=="mixed" or label=="leader":
			game.march.campaign(950)
			army.refresh()
			game.places.update_camp(game.march.realm,game.field,game.scenery)
		var draws:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var prims:=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		print("LOOK ",label," ",img.get_size()," draws ",draws," primitives ",prims)
	await game.sounds.drain()
	print("STUDIO COMPLETE")
	quit()
