extends SceneTree
## Quit with active playback. Use -- --window-close to exercise the window signal.
var demo: Node
var failed:=false
var checks:=0
var t:=0

func _initialize() -> void:
	call_deferred("run")

func expect(ok: bool,why: String) -> void:
	checks+=1
	if not ok:
		push_error(why)
		failed=true

func run() -> void:
	# Lower only the test process. The system volume stays untouched.
	AudioServer.set_bus_volume_db(0,-28.)
	demo=load("res://valley/valley.tscn").instantiate()
	demo.session.saves.folder="user://qa-quit-%s"%OS.get_process_id()
	root.add_child(demo)
	current_scene=demo
	await process_frame
	await process_frame
	expect(demo.session.front and demo.session.visible and not auto_accept_quit,"Window and title ready")
	var sounds: Node=demo.sounds
	sounds.enabled=true
	for i in 3:
		sounds.play("accord")
		await create_timer(.022).timeout
	for i in 5: sounds.play("coin")
	await create_timer(.038).timeout
	sounds.play("horse")
	await process_frame
	for key in ["accord","coin","horse"]: expect(sounds.players[key].playing,"Active "+key)
	sounds.drained.connect(finished)
	t=Time.get_ticks_msec()
	if "--window-close" in OS.get_cmdline_user_args():
		root.close_requested.emit()
	else:
		demo.session.ask("quit")
		demo.session.confirm()
	expect(demo.quitting and sounds.closing,"Closing in progress")
	root.close_requested.emit()
	sounds.play("accord")
	expect(not sounds.players.accord.playing,"Do not start new audio on exit")

func finished() -> void:
	var sounds: Node=demo.sounds
	expect(sounds.quiet,"Shutdown delivered")
	for player: AudioStreamPlayer in sounds.players.values(): expect(not player.playing,"Voice stopped")
	print("Shutdown wait ",Time.get_ticks_msec()-t," ms, output ",AudioServer.get_driver_name())
	print("ExitTest: ",checks," checks, ",int(failed)," failed")
