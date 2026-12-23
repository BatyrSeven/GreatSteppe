extends SceneTree

func _initialize() -> void:
	call_deferred("test")

func test() -> void:
	var bank:=preload("res://ui/sounds.gd").new()
	root.add_child(bank)
	bank.enabled=true
	var fail:=false
	var capture:=AudioEffectCapture.new()
	capture.buffer_length=2.0
	var hook:=AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0,capture)
	# Start timing after the driver has actually mixed a block. A long first
	# frame can consume a short SceneTreeTimer before the first audio callback.
	var deadline:=Time.get_ticks_msec()+1800
	while not capture.get_frames_available() and Time.get_ticks_msec()<deadline: await process_frame
	if not capture.get_frames_available():
		push_error("Audio backend did not produce a block")
		fail=true
	for id: String in bank.players:
		var p: AudioStreamPlayer=bank.players[id]
		if p.bus!=(&"UI" if id=="tap" else &"SFX"): fail=true
		capture.clear_buffer()
		bank.play(id)
		await create_timer(p.stream.get_length()+0.14).timeout
		var peak:=0.0
		var buffer:=capture.get_buffer(capture.get_frames_available())
		for sample: Vector2 in buffer: peak=maxf(peak,absf(sample.x))
		print(id," frames ",buffer.size()," peak ",snappedf(peak,0.001))
		if peak<0.002 or peak>=0.95 or p.playing: fail=true
	AudioServer.remove_bus_effect(0,hook)
	await bank.drain()
	print("SOUND ","FAIL" if fail else "OK")
	quit(1 if fail else 0)
