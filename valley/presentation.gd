extends RefCounted
## Apply game-local settings. The window can be rolled back to the actual
## monitor, placement and size that preceded a trial, including F11 use.
const Settings=preload("res://valley/preferences.gd")
const MODES:=[Window.MODE_WINDOWED,Window.MODE_MAXIMIZED,Window.MODE_FULLSCREEN]
const FSAA:=[Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X,Viewport.MSAA_8X]
const DIM:=.0001
var base: Dictionary={}
var gains: Dictionary={}
var levels: Dictionary={}
var background:=true
var in_front:=true
var changing:=false
var windowed:=Window.MODE_WINDOWED
var last_shadows:=2

static func area(window: Window) -> Rect2i:
	if DisplayServer.get_name()=="headless": return Rect2i(0,0,1920,1080)
	return DisplayServer.screen_get_usable_rect(window.current_screen)

static func fit(area_size: Vector2i,wanted: Vector2i) -> Vector2i:
	var room:=(area_size-Vector2i(20,52)).max(Vector2i(960,560))
	var goal:=Vector2i(1360,803) if wanted==Vector2i.ZERO else wanted
	if room.x>=goal.x and room.y>=goal.y: return goal
	var ratio:=minf(float(room.x)/goal.x,float(room.y)/goal.y)
	return Vector2i(Vector2(goal)*ratio).max(Vector2i(960,560))

static func snapshot(window: Window) -> Dictionary:
	return {"mode":window.mode,"size":window.size,"position":window.position,
		"screen":window.current_screen}

static func changed(old: Dictionary,trial: Dictionary) -> bool:
	return old.mode!=trial.mode or (trial.mode==0 and old.resolution!=trial.resolution)

func display(window: Window,profile: Dictionary) -> void:
	if DisplayServer.get_name()=="headless": return
	var work:=area(window)
	var mode: Window.Mode=MODES[profile.mode]
	if mode==Window.MODE_WINDOWED:
		window.mode=Window.MODE_WINDOWED
		var requested:=fit(work.size,Settings.RESOLUTIONS[profile.resolution])
		window.size=requested
		window.position=work.position+(work.size-requested)/2
	else:
		window.mode=mode
	windowed=Window.MODE_MAXIMIZED if mode==Window.MODE_MAXIMIZED else Window.MODE_WINDOWED

func trial(window: Window,profile: Dictionary) -> void:
	if base.is_empty():
		base=snapshot(window)
		base.restore=windowed
	display(window,profile)

func undo(window: Window) -> void:
	if base.is_empty(): return
	windowed=base.restore
	if DisplayServer.get_name()!="headless":
		window.mode=Window.MODE_WINDOWED
		if base.screen<DisplayServer.get_screen_count():
			window.current_screen=base.screen
			window.size=base.size
			window.position=base.position
		else:
			window.size=fit(area(window).size,base.size)
			window.position=area(window).position+(area(window).size-window.size)/2
		window.mode=base.mode
	base={}

func toggle(window: Window) -> int:
	if window.mode==Window.MODE_FULLSCREEN:
		window.mode=windowed
	else:
		windowed=Window.MODE_MAXIMIZED if window.mode==Window.MODE_MAXIMIZED else Window.MODE_WINDOWED
		window.mode=Window.MODE_FULLSCREEN
	return MODES.find(window.mode)

func graphics(game: Node,profile: Dictionary) -> void:
	var window:=game.get_window()
	window.msaa_3d=FSAA[profile.antialias]
	if profile.shadows!=last_shadows:
		game.get_node("Sun").shadow_enabled=profile.shadows>0
		if profile.shadows>0:
			RenderingServer.directional_shadow_atlas_set_size(4096 if profile.shadows==2 else 2048,true)
		last_shadows=profile.shadows
	if DisplayServer.get_name()!="headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if profile.vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps=Settings.CAPS[profile.fps]
	game.view.speed=profile.pan/100.
	game.view.calm=profile.calm

func audio(profile: Dictionary,instant:=false) -> void:
	background=profile.background
	for name: String in Settings.LEVELS:
		levels[name]=pow(profile[name]/100.,2.)
		if not gains.has(name): gains[name]=0.
	changing=true
	if instant: mix(1.)

func focus(foreground: bool) -> void:
	in_front=foreground
	changing=true

func mix(dt: float) -> void:
	if not changing: return
	if levels.is_empty():
		changing=false
		return
	changing=false
	var w:=minf(1.,dt*16.)
	for name: String in levels:
		var target: float=levels[name]
		if name=="Mix" and not background and not in_front: target=0.
		var gain:=move_toward(gains[name],target,w)
		if gain!=target: changing=true
		gains[name]=gain
		var bus:=AudioServer.get_bus_index(name)
		if gain==0.:
			AudioServer.set_bus_mute(bus,true)
		else:
			AudioServer.set_bus_volume_db(bus,Settings.LEVELS[name]+linear_to_db(maxf(DIM,gain)))
			AudioServer.set_bus_mute(bus,false)
