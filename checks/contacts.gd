extends "res://checks/play.gd"
# Run the actual scene with Godot --path . --script res://checks/contacts.gd --max-fps 60
var impacts := {}
var splash_count := 0

func frames(n: int) -> void:
	for i in n:
		var before: Array = []
		for voice in bench.sound.contacts:
			if voice.playing and voice.stream==bench.sound.samples.ice_drop_water:
				before.append(voice)
		await super.frames(1)
		for voice in bench.sound.contacts:
			if voice.playing and voice.stream==bench.sound.samples.ice_drop_water and not before.has(voice):
				splash_count += 1

func play() -> void:
	DisplayServer.window_set_input_event_callback(func(_event): pass)
	bench = load("res://bench.tscn").instantiate()
	root.add_child(bench)
	var snd = bench.sound
	var cup = bench.cup
	AudioServer.add_bus_effect(0,capture)
	AudioServer.add_bus_effect(snd.surge_bus,water_meter)
	await frames(8)
	var keys: Array = ["ice_drop_water"]+snd.ICE_PAIR+snd.ICE_WALL+["pour_liquid","vat_pour"]
	var counts := [7497,16802,5821,9791,14773,10010,8114,8203,6703,38808,14200]
	for i in keys.size():
		var clip: AudioStreamWAV = snd.samples[keys[i]]
		var raw := FileAccess.get_file_as_bytes(clip.resource_path).slice(44)
		var amplitude := 0
		for j in range(0,raw.size(),2):
			amplitude = maxi(amplitude,absi(raw.decode_s16(j)))
		check(clip.mix_rate==44100 and not clip.stereo and clip.format==AudioStreamWAV.FORMAT_16_BITS and raw.size()==counts[i]*2 and clip.data==raw and absf(linear_to_db(amplitude/32768.)+1.5)<.001,"PCM matches import, -1.5 dBFS "+keys[i])
	check(snd.flow.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and snd.flow.stream.loop_begin==4410 and snd.flow.stream.loop_end==38808,"pour wraps past the 100 ms overlap")
	for key in ["ice_glass","ice_splash","ice_shake_01","ice_stir_01","pour","vat_trickle","vat_bloop"]:
		check(not snd.samples.has(key),"not loaded "+key)
	snd.ice_clink(true,100.,0)
	snd.ice_clink(false,100.,1)
	snd.ice_clink(false,10.,2)
	check(not snd.last_motion.has("ice") and snd.clink_wait==0.,"count and impulse gates")
	cup.add_liquid("gin",.58,0.)
	await frames(40)
	pick(ICE)
	move(MOUTH)
	button(false)
	await frames(1)
	var cube: RigidBody2D = cup.pieces[0]
	cube.impact.connect(func(kind, _force, _spot): impacts[kind]=impacts.get(kind,0)+1)
	await frames(80)
	check(splash_count==1 and impacts.has("water"),"real drop crosses water once")
	var bottoms: int = events.get("ice_clack",0)
	motion_hits.clear()
	pick(CUP)
	for step in 26:
		move(CUP-Vector2((step+1)*6.,0.))
		await frames(1)
	button(false)
	await frames(4)
	check(impacts.has("wall") and str(motion_hits).contains("ice_clink_wall_") and not str(motion_hits).contains("ice_clink_ice_") and events.get("ice_clack",0)==bottoms,"hand motion sends one ice cube to side glass only")
	await frames(40)
	motion_hits.clear()
	bottoms = events.get("ice_clack",0)
	PhysicsServer2D.body_set_state(cube.get_rid(),PhysicsServer2D.BODY_STATE_TRANSFORM,Transform2D(0.,Vector2(0.,106.)))
	await frames(6)
	cube.apply_central_impulse(Vector2(0.,175.))
	await frames(16)
	check(impacts.has("glass") and events.get("ice_clack",0)>bottoms and not str(motion_hits).contains("ice_clink_"),"real floor still triggers ice_clack")
	check(splash_count==1,"no splash replay on bobbing")
	print("OBS impacts ",impacts," events ",events)
	cup.clear()
	await frames(24)
	pick(SODA)
	move(MOUTH)
	await frames(70)
	check(snd.flow.playing and is_equal_approx(snd.flow.volume_db,snd.FLOW_LEVEL) and not snd.ice_pour.playing,"plain soda is at the loop gain after one cycle")
	button(false)
	await frames(6)
	check(not snd.flow.playing,"plain pour has released")
	await frames(42)
	cup.clear()
	for side in [-1.,1.]:
		cup.add_ice(Vector2(side*30.,-20.))
		await frames(65)
	pick(CUP)
	move(CUP+Vector2(0.,54.))
	await frames(24)
	snd.last_motion.clear()
	button(false)
	check(str(snd.last_motion.get("ice","")).begins_with("ice_clink_ice_"),"two cubes respond to putting the cup down")
	cup.clear()
	await frames(30)
	for wall in [true,false]:
		var previous := ""
		for force in [18.,112.,42.]:
			snd.ice_clink(wall,force,2)
			var key: String = snd.last_motion.ice
			var index: int = snd.last_wall if wall else snd.last_pair
			var lufs: float = (snd.WALL_LUFS if wall else snd.PAIR_LUFS)[index]
			var ok := false
			for voice in snd.contacts:
				if voice.playing and voice.stream==snd.samples[key]:
					ok = voice.pitch_scale>=.93999 and voice.pitch_scale<=1.06001 and absf(voice.volume_db+lufs-lerpf(-49.,-42.5,smoothstep(13.,110.,force)))<.001 and voice not in snd.voices
			snd.ice_clink(not wall,130.,2)
			check(ok and key!=previous and key==snd.last_motion.ice and snd.clink_wait>=.18 and snd.clink_wait<=.30,"independent player, level, pitch, no repeat, shared cooldown "+key)
			previous = key
			await frames(20)
	print("RESULT failures=",failed)
	AudioServer.remove_bus_effect(snd.surge_bus,0)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	bench.shutdown(1 if failed else 0)
