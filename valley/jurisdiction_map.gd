extends Control
## The same survey, scale, pins and click targets are used for both the
## initial comparison and the live web of relations. Every pin is an actor.
const P=preload("res://valley/sovereignty.gd")
const Faces=preload("res://valley/dignitaries.gd")
const Crests=preload("res://valley/insignia.gd")
const EXTENT:=Vector2(680,450)
const LEFT=HORIZONTAL_ALIGNMENT_LEFT
const CENTER=HORIZONTAL_ALIGNMENT_CENTER
const LABEL_OFFSETS:={100:Vector2(-.063,.19),101:Vector2(.09,-.31),102:Vector2(.02,-.18)}
var positions: Dictionary={}
var realm: Dictionary={}
var ink: Dictionary={}
var selected:=-1
var pins: Dictionary={}
var selection: Callable
var game: Node
var plate: Control
var diplomatic:=false
var focus:=-1
var seals: Dictionary={}
var active: Array=[]

func begin(g: Node,panel: Control,area: Rect2,choose: Callable,highlight: int,live:=false) -> void:
	game=g
	selected=highlight
	selection=choose
	diplomatic=live
	name="PoliticalMap"
	game.place(self,panel,area.position.x,area.position.y,area.size.x,area.size.y)
	mouse_filter=MOUSE_FILTER_STOP
	clip_contents=true
	plate=game.stripe(self,0,0,size.x,size.y,Color.WHITE)
	plate.material=game.land_window.material_map.duplicate()
	var under:=Control.new()
	under.mouse_filter=MOUSE_FILTER_IGNORE
	under.size=size
	add_child(under)
	under.draw.connect(engrave.bind(under))

func add_pin(id: int,p: Vector2,owner: int,colour: Color,hint: String,enabled:=true,mark: String="") -> void:
	positions[id]=p
	realm[id]=owner
	ink[id]=colour
	if enabled: active.append(id)
	seals[id]=mark
	var side:=45. if id in P.STATES else 34.
	var b: Button=game.button(self,"",0,0,side,side,selection.bind(id),"","bare",hint)
	b.name="Pin%d"%id
	if not enabled:
		b.focus_mode=FOCUS_NONE
		b.mouse_default_cursor_shape=CURSOR_ARROW
		b.pressed.disconnect(selection.bind(id))
		b.button_down.disconnect(game.sounds.play.bind("tap"))
	pins[id]=b

func map_point(p: Vector2) -> Vector2:
	return size*(Vector2.ONE*.5+p/EXTENT)

func render() -> void:
	var points:=PackedVector4Array()
	var washes:=PackedVector4Array()
	var used: Array[Rect2]=[]
	var order:=positions.keys()
	order.erase(selected)
	if selected in positions: order.push_front(selected)
	for id: int in order:
		var p: Vector2=positions[id]
		var point:=map_point(p)
		var c: Color=ink[id]
		var chosen: bool=id==selected or (not diplomatic and realm[id]==selected)
		points.append(Vector4(p.x,p.y,134. if id in P.STATES else 84.,1. if chosen else .83))
		washes.append(Vector4(c.r,c.g,c.b,.87 if chosen else .65))
		var b: Button=pins[id]
		# Keep clustered courts at the Shu ford separately reachable.
		var icons:=String(seals[id]).split(",",false)
		var wide:=0.
		for mark: String in icons: wide+=32. if mark.right(1) in ["←","→","↔"] else 19.
		var footprint:=b.size
		if diplomatic:
			footprint.x=maxf(footprint.x+11.,wide+4.)
			footprint.y+=26. if wide>0. else 10.
		var at: Vector2=place_pin(point,footprint,used)
		b.position=(at-b.size*.5).round()
		used.append(Rect2(at-footprint*.5,footprint).grow(2.))
		var edge: Color=game.MILK if chosen or id==focus else game.DEEP
		var pad: float=3. if chosen else 1.
		var ring: Panel=game.panel(b,-pad,-pad,b.size.x+pad*2.,b.size.y+pad*2.,c,edge,25)
		ring.mouse_filter=MOUSE_FILTER_IGNORE
		var d:=b.size.x
		if id in P.STATES: Faces.face(game,b,id,3,3,d-6.)
		else:
			game.art(b,Crests.plates[Crests.landmark(id)],3,3,d-6,d-6)
		if icons:
			var tag: Panel=game.panel(b,roundf((d-wide)*.5)-1,d-6,wide+2,20,game.DEEP,c,5)
			tag.mouse_filter=MOUSE_FILTER_IGNORE
			var x:=2
			for mark: String in icons:
				var arrow:=mark.right(1) if mark.right(1) in ["←","→","↔"] else ""
				game.icon(tag,mark.trim_suffix(arrow),x,2,16,game.MILK)
				if arrow: tag.draw.connect(draw_direction.bind(tag,x+16,arrow))
				x+=32 if arrow else 19
		if id in active:
			b.mouse_entered.connect(accent.bind(b,true))
			b.mouse_exited.connect(accent.bind(b,false))
	for n: int in P.STATES:
		if n not in pins: continue
		var is_current:=n==selected
		var label: String=P.title(n)
		var width: float=game.strong.get_string_size(label,LEFT,-1,16).x+20.
		var near: Vector2=pins[n].get_rect().get_center()+size*LABEL_OFFSETS[n]
		var label_size:=Vector2(width,30)
		var center:=place_pin(near,label_size,used)
		var button: Button=game.button(self,label,roundf(center.x-width*.5),roundf(center.y-15.),width,30,selection.bind(n),"","active" if is_current else "flat",pins[n].tooltip_text)
		button.add_theme_font_size_override("font_size",16)
		if n not in active: button.mouse_filter=MOUSE_FILTER_IGNORE
		button.focus_mode=FOCUS_NONE
		button.name="Title%d"%n
		used.append(button.get_rect())
		var line:=Control.new()
		line.mouse_filter=MOUSE_FILTER_IGNORE
		add_child(line)
		move_child(line,2)
		var end: Vector2=pins[n].get_rect().get_center()
		line.draw.connect(func() -> void: line.draw_dashed_line(center,end,Color("392313ae"),1.7,4.))
	points.resize(16)
	washes.resize(16)
	plate.material.set_shader_parameter("points",points)
	plate.material.set_shader_parameter("washes",washes)
	plate.material.set_shader_parameter("seats",positions.size())

func draw_direction(tag: Panel,x: int,arrow: String) -> void:
	tag.draw_line(Vector2(x+1,10),Vector2(x+13,10),game.GOLD,1.7,true)
	for signum in [-1,1]:
		if (signum<0 and arrow=="→") or (signum>0 and arrow=="←"): continue
		var end:=Vector2(x+7+6*signum,10)
		for dy in [-4,4]: tag.draw_line(end,end+Vector2(-4*signum,dy),game.GOLD,1.7,true)

func accent(b: Button,hover: bool) -> void:
	b.modulate=Color(1.26,1.22,1.15) if hover else Color.WHITE

func place_pin(start: Vector2,extent: Vector2,used: Array[Rect2]) -> Vector2:
	var pad:=extent*.5+Vector2(12.,11.)
	for i in 65:
		var direction:=Vector2.from_angle(i*PI*.25)
		var offset:=direction*ceilf(i/8.)*19.
		var point: Vector2=(start+offset).clamp(pad,size-pad)
		var area:=Rect2(point-extent*.5,extent)
		if not used.any(func(r: Rect2) -> bool: return r.intersects(area.grow(3.))):
			return point
	return start.clamp(pad,size-pad)

func engrave(canvas: Control) -> void:
	for id: int in pins:
		var spot: Vector2=pins[id].get_rect().get_center()
		if id==selected:
			var radius: float=pins[id].size.x*.5+6.
			canvas.draw_arc(spot,radius,0.,TAU,48,game.DEEP,4.,true)
			canvas.draw_arc(spot,radius,0.,TAU,48,game.GOLD,2.,true)
		var true_point:=map_point(positions[id])
		if spot.distance_to(true_point)>12.:
			canvas.draw_line(spot,true_point,game.DEEP,1.5,true)
			canvas.draw_circle(true_point,3.,game.DEEP)
		var parent: int=realm[id]
		if parent==id or parent not in pins: continue
		var court: Vector2=pins[parent].get_rect().get_center()
		var bright:=id==selected or parent==selected
		canvas.draw_dashed_line(spot,court,Color("1929279f"),3.5 if bright else 2.,6.)
		canvas.draw_dashed_line(spot,court,Color(game.MILK,.9 if bright else .45),1.7 if bright else 1.,6.)
	canvas.draw_rect(Rect2(Vector2.ONE*5.,size-Vector2.ONE*10.),Color("5d4522a8"),false,1.)
	canvas.draw_rect(Rect2(Vector2.ONE*7.,size-Vector2.ONE*14.),Color("ffe6a181"),false,1.)

func origin(nation: int,roles: bool) -> void:
	for id: int in P.ACTORS:
		var parent:=id
		var pos:=Vector2.ZERO
		if id in P.STATES: pos=P.NATIONS[id].camp
		else:
			for state: int in P.STATES:
				if id in P.NATIONS[state].areas: parent=state
			if id==P.Homes.CITY: pos=P.Homes.GATE
			elif id==P.Homes.TRIBE: pos=P.Homes.Clan.HOME
			else: pos=P.World.point(id)
		var tint:=Color(P.NATIONS[parent].colour) if parent in P.STATES else Color("937348")
		var tip:=P.title(id)+"  ·  "+P.rank_of(id)+" "+P.first_leader(id)
		if parent!=id: tip+="\n"+P.title(parent)
		add_pin(id,pos,parent,tint,tip,parent==nation if roles else parent in P.STATES)
	render()
