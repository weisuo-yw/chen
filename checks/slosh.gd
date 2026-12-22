extends "res://checks/play.gd"
# Windowed real-time audio test: --script res://checks/slosh.gd --max-fps 60
var snd
var clips: Array[String] = []
var times: Array[float] = []
var pitches: Array[float] = []
var levels: Array[float] = []
var last_bank := 0
var previous: AudioStreamPlayer
var overlap_ok := true
var ends := 0

func frames(n: int) -> void:
	for i in n:
		await process_frame
		if snd.slot==last_bank:
			continue
		var voice: AudioStreamPlayer = snd.strokes[last_bank]
		if previous and previous.playing:
			overlap_ok = overlap_ok and previous!=voice and previous.get_playback_position()>=previous.stream.get_length()-.141
		previous = voice
		last_bank = snd.slot
		clips.append(voice.stream.resource_path.get_file().get_basename())
		times.append(bench.running_time)
		pitches.append(voice.pitch_scale)
		levels.append(voice.volume_db)

func hold(seconds: float, amplitude: Vector2, frequency: float) -> void:
	var start: float = bench.running_time
	while bench.running_time-start<seconds:
		move(CUP+amplitude*sin((bench.running_time-start)*TAU*frequency))
		await frames(1)
	move(CUP)

func play() -> void:
	DisplayServer.window_set_input_event_callback(func(_event): pass)
	bench = load("res://bench.tscn").instantiate()
	root.add_child(bench)
	snd = bench.sound
	await frames(16)
	for i in snd.BANKS:
		snd.strokes[i].finished.connect(func(): ends+=1)
	for i in 4:
		var sample: AudioStreamWAV = snd.samples[snd.SLOSH[i]]
		var count: int = [39690,35280,44100,31311][i]
		var data := sample.data
		check(sample.mix_rate==44100 and sample.format==AudioStreamWAV.FORMAT_16_BITS and data.size()==2*count and data.decode_s16(0)==0 and data.decode_s16(data.size()-2)==0,"sample count and silent boundaries "+snd.SLOSH[i])
	bench.cup.add_liquid("gin",bench.Mix.TOP,0.)
	await frames(60)
	pick(CUP)
	await hold(.8,Vector2(0,32),2.)
	await hold(.7,Vector2(1,0),1.5)
	check(times.is_empty(),"vertical and small pointer noise stay quiet")
	var recorder := AudioEffectRecord.new()
	recorder.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0,recorder)
	recorder.set_recording_active(true)
	await hold(6.2,Vector2(16,0),1.75)
	var light := times.size()
	check(light>=4,"regular gentle sway triggers")
	await hold(5.1,Vector2(80,0),3.4)
	var finish_count := times.size()
	await hold(1.4,Vector2.ZERO,0.)
	check(times.size()==finish_count and ends==times.size(),"each voice finishes once, no retrigger while resting")
	button(false)
	await frames(32)
	recorder.set_recording_active(false)
	var take := recorder.get_recording()
	check(take.save_to_wav(output+"slosh-game.wav")==OK,"save mix with glass placement for reference")
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	var gap := INF
	var doubles := 0
	var consecutive := 0
	var decks := true
	for i in clips.size():
		if i>0:
			gap = minf(gap,times[i]-times[i-1])
			if clips[i]==clips[i-1]: consecutive+=1
		if i>=2 and times[i]-times[i-2]<1.: doubles+=1
		if i%4==3:
			for key in snd.SLOSH:
				decks = decks and key in clips.slice(i-3,i+1)
	print("RATE light ",light," total ",times.size()," min gap ",gap," sec, max gain ",levels.max()," dB, sequence ",clips)
	check(times.size()>=8 and decks and consecutive==0,"each full deck plays all four once, boundaries never repeat")
	check(gap>=.55 and doubles==0 and overlap_ok,"cooldown, no more than two per rolling second, no cut-off")
	check(pitches.min()>=.94999 and pitches.max()<=1.05001 and pitches.min()!=pitches.max(),"random pitch within five percent")
	check(levels.max()<=snd.SLOSH_MAX_DB+.01 and levels.max()>snd.SLOSH_MAX_DB-.6,"full motion gain ceiling")
	# Test an immediate re-grab, while the previous voice is releasing.
	pick(CUP)
	await hold(.27,Vector2(74,0),3.)
	var remaining: float = snd.crest_wait
	button(false)
	pick(CUP)
	check(remaining>0. and snd.crest_wait==remaining,"re-grab preserves cooldown")
	button(false)
	await frames(18)
	print("RESULT failures=",failed)
	bench.shutdown(1 if failed else 0)
