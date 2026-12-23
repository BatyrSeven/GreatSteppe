extends Control
## The camera is a spectator. Waiting or skipping advances the same turn cursor.
const March=preload("res://valley/march.gd")
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
var game: Node
var sim: March
var snapshot: Dictionary={}
var panel: Panel
var meter: ColorRect
var elapsed:=0.
var duration:=1.8
var card: Dictionary={}
var path:=PackedVector2Array()
var distance:=0.
var silent:=false

func setup(root: Node,state: March) -> void:
	game=root
	sim=state
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme=game.skin
	mouse_filter=Control.MOUSE_FILTER_STOP
	resized.connect(place)
	hide()

func place() -> void:
	if is_instance_valid(panel): panel.position=Vector2((size.x-panel.size.x)*.5,size.y-panel.size.y-36.)

func begin() -> void:
	if snapshot: return
	snapshot=game.session.view_state()
	silent=game.hidden_ui
	game.hidden_ui=false
	game.get_node("HUD").show()
	game.hud.hide()
	game.follow=false
	game.view.lock_zoom=false
	game.view.velocity=Vector2.ZERO
	game.view.drag=0
	game.orders.cancel_aim()
	get_viewport().gui_release_focus()

func watch() -> void:
	begin()
	card=sim.rivals.scene
	elapsed=0.
	duration=2.05
	if is_instance_valid(panel):
		remove_child(panel)
		panel.queue_free()
	var cam: Camera3D=game.view
	path=card.get("path",PackedVector2Array())
	distance=0.
	for i in range(1,path.size()): distance+=path[i-1].distance_to(path[i])
	cam.goal=card.point
	if distance>.001: cam.goal=path[0]
	elif game.columns.active>=0: cam.goal=game.columns.route[0]
	cam.zoom_goal=clampf(cam.zoom_goal,31.,56.)
	cam.tilt_goal=clampf(cam.tilt_goal,42.,60.)
	var edge: Color=game.RED if sim.encounter or (sim.rivals.warning>=0 and card.site==March.Homes.CITY) else game.GOLD
	panel=game.panel(self,0,0,928,103,Color("0b2022fa"),edge,6)
	place()
	game.art(panel,game.BADGE,20,19,61,61)
	game.label(panel,card.title,97,8,268,38,25,game.MILK,game.bold)
	game.label(panel,"ХОД СОСЕДЕЙ    ·    "+card.motive.to_upper(),361,11,319,30,15,edge,game.strong,HORIZONTAL_ALIGNMENT_RIGHT)
	game.label(panel,card.reason,97,49,610,34,17,game.TEXT,game.sans)
	game.button(panel,"Пропустить  ·  Пробел",719,26,190,46,skip,"","flat")
	meter=game.stripe(panel,9,98,1,3,edge)
	game.orders.tell("")
	game.columns.ground.land.set_shader_parameter("show_march",false)
	if distance>.001:
		game.places.update_camp(sim.realm,game.field,game.scenery,card.site==March.Homes.TRIBE)
		animate_cart(0.)
	else: game.places.update_camp(sim.realm,game.field,game.scenery)
	if distance>.001 or game.columns.active>=0: game.sounds.play("horse" if distance else "foot")
	show()

func animate_cart(t: float) -> void:
	var at:=t*distance
	var remote: bool=card.site in March.World.KIN
	var model: MeshInstance3D=game.places.outposts[card.site] if remote else game.places.models[4]
	var wheels: MeshInstance3D=game.places.travel_wheels[card.site] if remote else game.places.wheels
	model.mesh=game.places.clan_cart
	game.places.standard_at(card.site,true)
	model.scale=Vector3.ONE
	wheels.visible=true
	for i in range(1,path.size()):
		var delta:=path[i]-path[i-1]
		var length:=delta.length()
		if at<=length or i==path.size()-1:
			var p:=path[i-1]+delta.normalized()*at
			game.places.Wagon.position(game.field,model,wheels,game.places.teams[card.site],p,atan2(-delta.y,delta.x),t*distance,t>.0 and t<1.,t*minf(distance,5.17))
			var pos:=model.position
			var data: Dictionary=game.places.specs[card.site-6]
			data.x=pos.x
			data.y=pos.y
			data.z=pos.z
			data.top=4.
			data.title="Обоз "+(March.Frontier.name_of(card.site) if remote else "Бозтау")
			game.view.goal=p
			break
		at-=length

func arrive() -> void:
	if path.size()>=2:
		if card.site==March.Homes.TRIBE:
			game.places.models[4].rotation.y=0.
			game.places.wheels.rotation.z=0.
		game.places.update_camp(sim.realm,game.field,game.scenery)
		path.clear()
		distance=0.

func _process(dt: float) -> void:
	if not visible: return
	elapsed+=minf(.08,dt)
	if is_instance_valid(meter): meter.size.x=910.*minf(1.,elapsed/duration)
	var figures: Node=game.columns
	if distance>.001:
		animate_cart(smoothstep(.19,1.51,elapsed))
		if elapsed>1.58: arrive()
	elif figures.active>=0 and figures.columns.has(figures.active):
		var p: Vector3=figures.columns[figures.active].position
		game.view.goal=Vector2(p.x,p.z)
	else: game.view.goal=card.point
	if elapsed>=duration and figures.active<0: advance()

func skip() -> void:
	if not visible: return
	game.soundscape.cut_turn()
	sim.rivals.observing=false
	sim.finish_meetings()
	game.columns.finish()
	advance()

func advance() -> void:
	arrive()
	hide()
	if sim.encounter:
		restore_view()
		game.battle_window.begin()
		return
	var orders:=sim.continue_season()
	if not sim.rivals.observing:
		sim.finish_meetings()
		orders.clear()
	game.orders.play_motions(orders)

func restore_view() -> void:
	if not snapshot: return
	hide()
	arrive()
	game.view.goal=snapshot.goal
	game.view.zoom_goal=snapshot.zoom
	game.view.tilt_goal=snapshot.tilt
	game.view.yaw_goal=snapshot.yaw
	game.hud.show()
	game.hidden_ui=silent and not sim.encounter and not sim.realm.defeated
	game.get_node("HUD").visible=not game.hidden_ui
	snapshot={}
	card={}
