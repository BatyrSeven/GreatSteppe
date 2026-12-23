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

func isolate(node: Node) -> void:
	if node.name=="ShuValley" and node.get_parent()==root:
		demo=node
		demo.session.saves.folder="user://qa-quit-%s"%OS.get_process_id()

func run() -> void:
	# Lower only the test process. The system volume stays untouched.
	AudioServer.set_bus_volume_db(0,-28.)
	node_added.connect(isolate)
	var entry: PackedScene=load(ProjectSettings.get_setting_with_override("application/run/main_scene"))
	var start:=entry.instantiate()
	root.add_child(start)
	current_scene=start
	for i in 3200:
		await process_frame
		if demo and not is_instance_valid(start): break
	await process_frame
	node_added.disconnect(isolate)
	if not demo or current_scene!=demo:
		push_error("Configured entry did not open the valley")
		quit(1)
		return
	expect(not is_instance_valid(start),"Opening scene released")
	expect(not demo.field.prepared and demo.field.steps==3072,"Map initialisation completed")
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
