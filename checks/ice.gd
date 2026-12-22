extends "res://checks/play.gd"
# Godot --path . --script res://checks/ice.gd --fixed-fps 60
const TAKES := ["ice_drop_empty_01","ice_drop_empty_02","ice_stir_01","ice_stir_02",
	"pour_over_ice","ice_shake_01","ice_shake_02","ice_shake_03"]
var starts := 0
var early := false
var playing := false

func frames(n: int) -> void:
	for i in n:
		await super.frames(1)
		var current: bool = bench.sound.ice_pour.playing
		if current and not playing:
			starts += 1
			early = early or bench.cup.volume<=0. or bench.cup.pieces.is_empty()
		playing = current

func play() -> void:
	DisplayServer.window_set_input_event_callback(func(_event): pass)
	bench = load("res://bench.tscn").instantiate()
	root.add_child(bench)
	var snd = bench.sound
	AudioServer.add_bus_effect(0,capture)
	AudioServer.add_bus_effect(snd.surge_bus,water_meter)
	await frames(12)
	for key in TAKES:
		var reserved: bool = key.begins_with("ice_stir") or key.begins_with("ice_shake")
		var path: String = "res://assets/audio/"+key+".wav"
		var stream: AudioStreamWAV = load(path) if reserved else snd.samples[key]
		var src := FileAccess.get_file_as_bytes(path)
		check(stream.mix_rate==44100 and not stream.stereo and stream.format==AudioStreamWAV.FORMAT_16_BITS and stream.loop_mode==AudioStreamWAV.LOOP_DISABLED and stream.data==src.slice(44) and stream.data.decode_s16(0)==0 and stream.data.decode_s16(stream.data.size()-2)==0, "WAV == imported PCM: "+key+" %.6f s"%stream.get_length())
		if reserved:
			check(not snd.samples.has(key),"reserved only "+key)
	pick(GIN)
	move(MOUTH)
	button(false)
	await frames(92)
	check(starts==0 and poured,"plain gin uses only base pour")
	pick(CUP)
	move(VAT)
	await frames(14)
	button(false)
	await frames(87)
	for i in 2:
		pick(ICE)
		move(MOUTH+Vector2(41*i-26,0))
		button(false)
		await frames(72)
		check(events.get("ice_drop_empty_01",0)+events.get("ice_drop_empty_02",0)==i+1,"dry landing once "+str(i+1))
	check(events.has("ice_drop_empty_01") and events.has("ice_drop_empty_02") and not events.has("ice_glass"),"both dry takes / no old rebound")
	pick(CUP)
	await shake()
	button(false)
	await frames(28)
	check(str(motion_hits).contains("ice_clink_ice_") and not motion_hits.has("ice_drop_water"),"two dry cubes clink, no splash")
	motion_hits.clear()
	poured = false
	pick(GIN)
	move(MOUTH)
	button(false)
	await frames(90)
	check(starts==1 and not early and not playing and not poured,"one iced gin recording, no plain pour")
	check(str(motion_hits).contains("ice_clink_ice_"),"pour agitates two cubes")
	check(not motion_hits.has("ice_drop_water"),"rising drink is not a new ice entry")
	pick(SODA)
	move(MOUTH)
	await frames(47)
	check(starts==2 and playing and snd.ice_pour.pitch_scale==1.,"soda over ice starts once at unity pitch")
	button(false)
	await frames(54)
	check(not playing and not poured,"release silences the tail, iced soda has no plain pour")
	motion_hits.clear()
	pick(CUP)
	await shake()
	await shake()
	button(false)
	await frames(32)
	check(str(motion_hits).contains("ice_clink_ice_") and not str(motion_hits).contains("ice_shake_"),"iced drink real contacts only")
	check(not str(motion_hits).contains("ice_stir") and not str(hits).contains("ice_stir"),"no stirring bound")
	print("Audio ",AudioServer.get_driver_name()," events ",events," motions ",motion_hits)
	print("RESULT failures=",failed)
	AudioServer.remove_bus_effect(snd.surge_bus,0)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	bench.shutdown(1 if failed else 0)
