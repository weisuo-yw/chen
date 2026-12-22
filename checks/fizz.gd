extends "res://checks/play.gd"
# Run with --fixed-fps 60 and an audio device.
var snd
var fizz_starts := 0
var on := false
var wrong_start := false
var last_arrival := 0.
var stopped := 0.
var pitches := {}

func frames(n: int) -> void:
	for j in n:
		await super.frames(1)
		var soda: bool = bench.cup.mix.amounts.get("sparkling",0.)>0.
		if snd.fizz.playing:
			if not on:
				fizz_starts += 1
			if not soda:
				wrong_start = true
			if is_equal_approx(snd.fizz_left,snd.FIZZ_RELEASE):
				last_arrival = bench.running_time
		elif on:
			stopped = bench.running_time
		on = snd.fizz.playing
		if snd.last_motion.has("pitch"):
			pitches[snd.last_motion.pitch] = true

func gentle() -> void:
	pick(CUP)
	await frames(16)
	wave_frames = 0
	wave_energy = 0.
	motion_hits.clear()
	for i in 132:
		move(CUP+Vector2(sin(TAU*float(i)/36.)*12.,0.))
		await frames(1)
	await frames(12)
	var rms := linear_to_db(sqrt(wave_energy/maxi(1,wave_frames)))
	print("Measured gentle RMS ",rms," dBFS, fill ",bench.cup.volume/bench.Mix.TOP," last ",snd.last_motion)
	check(heard_slosh() and rms > -70. and snd.last_motion.level<=snd.SLOSH_MAX_DB,"normal gentle motion audible at 12px / 1.67Hz")
	button(false)
	await frames(20)

func play() -> void:
	DisplayServer.window_set_input_event_callback(func(_e): pass)
	bench = load("res://bench.tscn").instantiate()
	root.add_child(bench)
	snd = bench.sound
	AudioServer.add_bus_effect(0,capture)
	AudioServer.add_bus_effect(snd.surge_bus,water_meter)
	await frames(12)
	for clip in snd.SLOSH+["sparkling_fizz_01","sparkling_swirl_01","sparkling_swirl_02"]:
		var stream: AudioStreamWAV = snd.samples[clip]
		var raw := FileAccess.get_file_as_bytes("res://assets/audio/"+clip+".wav")
		check(stream.format==AudioStreamWAV.FORMAT_16_BITS and not stream.stereo and stream.mix_rate==44100 and stream.data==raw.slice(44) and stream.loop_mode==AudioStreamWAV.LOOP_DISABLED,"imported PCM16 "+clip)
	pick(GIN)
	move(MOUTH)
	button(false)
	await frames(90)
	await gentle()
	check(fizz_starts==0 and not str(motion_hits).contains("sparkling") and not str(motion_hits).contains("ice_"),"no bubbles or ice for neat gin")
	pick(CUP)
	move(VAT)
	button(false)
	await frames(85)
	pick(LEMON)
	move(MOUTH)
	button(false)
	await frames(76)
	pick(CUP)
	await shake()
	button(false)
	await frames(20)
	check(fizz_starts==0 and not str(motion_hits).contains("sparkling"),"no bubbles for lemon")
	pick(SODA)
	move(MOUTH)
	await frames(13)
	check(not on and not snd.carbonated,"no hiss before first soda contact")
	await frames(39)
	check(on and fizz_starts==1 and is_equal_approx(snd.fizz.volume_db,snd.FIZZ_LEVEL),"soda contact reaches target once")
	var release_at: float = bench.running_time
	button(false)
	await frames(53)
	print("Measured early fade dB ",snd.fizz.volume_db," since impact ",bench.running_time-last_arrival)
	check(on and snd.fizz.volume_db<snd.FIZZ_LEVEL-2.,"soft release after early stop")
	await frames(69)
	print("Measured manual release from impact ",stopped-last_arrival," from input ",stopped-release_at)
	check(not on and absf(stopped-last_arrival-1.5)<.04 and stopped-release_at<=2.02,"manual release tail")
	await gentle()
	check(motion_hits.has("sparkling_swirl_01") and motion_hits.has("sparkling_swirl_02"),"both accents for mixed soda")
	check(pitches.size()>1 and pitches.keys().min()>=.95 and pitches.keys().max()<=1.05,"changing pitch within five percent")
	pick(SODA)
	move(MOUTH)
	await frames(89)
	check(on and not bench.flowing and fizz_starts==2,"auto-stop while held")
	await frames(93)
	print("Measured full release ",stopped-last_arrival)
	check(not on and absf(stopped-last_arrival-1.5)<.04,"no endless hiss after auto-stop")
	button(false)
	await frames(24)
	pick(CUP)
	move(VAT)
	button(false)
	await frames(91)
	pick(SODA)
	move(MOUTH)
	await frames(45)
	button(false)
	await frames(12)
	check(on,"fresh pour has hiss")
	pick(CUP)
	move(VAT)
	button(false)
	await frames(10)
	check(not on and not snd.carbonated and not wrong_start,"discard cancels tail, no early contact")
	print("Audio ",AudioServer.get_driver_name()," peak ",peak," pitches ",pitches.keys())
	check(peak>0. and peak<1.,"master audio present with headroom")
	AudioServer.remove_bus_effect(snd.surge_bus,0)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	print("RESULT failures=",failed)
	bench.shutdown(1 if failed else 0)
