extends SceneTree
# Run with --path . --script res://checks/play.gd --fixed-fps 60
var bench
var failed := 0
var cursor := Vector2.ZERO
var output := "res://checks/output/"
var hits := {}
var capture := AudioEffectCapture.new()
var peak := 0.
var motion_hits := {}
var events := {}
var water_meter := AudioEffectCapture.new()
var wave_energy := 0.
var wave_frames := 0
var last_slot := 0
var poured := false
const MOUTH := Vector2(646,286)
const CUP := Vector2(646,416)
const VAT := Vector2(1030,504)
const GIN := Vector2(267,290)
const LEMON := Vector2(132,348)
const SODA := Vector2(390,320)
const ICE := Vector2(960,272)
const LIME := Vector2(1110,321)

func _initialize() -> void:
	call_deferred("play")

func check(condition: bool, label: String) -> void:
	print(("PASS " if condition else "FAIL ")+label)
	if not condition:
		failed += 1

func frames(n: int) -> void:
	for _frame in n:
		await process_frame
		if capture.get_frames_available()>0:
			var data := capture.get_buffer(capture.get_frames_available())
			for i in range(0,data.size(),8):
				peak = maxf(peak,data[i].length())
		if water_meter.get_frames_available()>0:
			var water := water_meter.get_buffer(water_meter.get_frames_available())
			for sample in water:
				wave_energy += sample.length_squared()*.5
			wave_frames += water.size()
		while last_slot!=bench.sound.voice_index:
			var clip: String = bench.sound.voices[last_slot].stream.resource_path.get_file().get_basename()
			events[clip] = events.get(clip,0)+1
			last_slot = (last_slot+1)%bench.sound.voices.size()
		poured = poured or bench.sound.flow.playing
		for voice in bench.sound.contacts:
			if voice.playing:
				motion_hits[voice.stream.resource_path.get_file().get_basename()] = true
		for voice in bench.sound.strokes:
			if voice.playing:
				motion_hits[voice.stream.resource_path.get_file().get_basename()] = true
		for voice in bench.sound.voices:
			if voice.playing:
				hits[voice.stream.resource_path.get_file().get_basename()] = true

func snap(label: String) -> void:
	if DisplayServer.get_name()=="headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var result := image.save_png(output+label+".png")
	check(result==OK,"snapshot "+label)

func move(p: Vector2) -> void:
	cursor = p
	var event := InputEventMouseMotion.new()
	event.position = p
	root.push_input(event,true)

func button(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = cursor
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	root.push_input(event,true)

func pick(p: Vector2) -> void:
	move(p)
	button(true)

func play() -> void:
	# Isolate the replay from real desktop pointer motion over the game window.
	DisplayServer.window_set_input_event_callback(func(_event): pass)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var ignore := FileAccess.open(output+".gdignore",FileAccess.WRITE)
	ignore.close()
	bench = load("res://bench.tscn").instantiate()
	root.add_child(bench)
	AudioServer.add_bus_effect(0,capture)
	var surge: int = bench.sound.surge_bus
	AudioServer.add_bus_effect(surge,water_meter)
	await frames(12)
	var cup = bench.cup
	check(bench.sound.samples.size()==31 and cup.wave.offsets.size()==24 and bench.jet.segments==48,"loaded 31 clips / 24 wave nodes / 48 jet strips")
	await snap("01_idle")
	pick(LEMON)
	move(Vector2(531,540))
	await frames(45)
	check(cup.volume==0. and bench.drop.is_empty(),"carry off-target without pouring")
	move(MOUTH)
	await frames(16)
	await snap("02_dash")
	await frames(72)
	check(is_equal_approx(cup.volume,bench.Mix.DROP),"single dash despite long hold")
	check(events.get("drop_01",0)==1,"one recorded drop in empty cup")
	button(false)
	await frames(20)
	var shallow: float = await measure_slosh(true)
	pick(GIN)
	move(MOUTH)
	button(false)
	await frames(32)
	await snap("03_gin")
	await frames(55)
	check(is_equal_approx(cup.mix.amounts.get("gin",0.),bench.Mix.SHOT),"quick-release shot complete")
	pick(CUP)
	await shake()
	check(not str(motion_hits).contains("ice_clink_") and heard_slosh(),"motion player pure liquid channel")
	check(bench.sound.last_motion.get("ice","")=="" and bench.sound.last_motion.get("surge","") in bench.sound.SLOSH,"liquid only")
	button(false)
	await frames(30)
	pick(SODA)
	move(MOUTH)
	await frames(42)
	move(Vector2(432,435))
	await frames(30)
	var paused: float = cup.volume
	await frames(23)
	check(poured,"water loop actually played")
	check(paused>.35 and paused<.77 and cup.volume==paused,"leave opening stops soda")
	move(MOUTH)
	await frames(19)
	button(false)
	await frames(39)
	check(cup.volume>paused and cup.volume<bench.Mix.TOP,"resume and release part way")
	pick(SODA)
	move(MOUTH)
	await frames(90)
	button(false)
	await frames(20)
	print("soda pause=",paused," stop=",cup.volume," reserved=",bench.reserved," foam=",cup.foam)
	check(is_equal_approx(cup.volume,bench.Mix.TOP) and not bench.flowing,"resume to auto stop")
	check(cup.foam>.03,"soda foam present")
	await snap("04_full")
	var full: float = await measure_slosh(false)
	print("Measured at Surge bus (dB RMS): one drop ",shallow," full ",full)
	check(shallow>-95. and full-shallow>25.,"shallow liquid stays quiet when shaken hard")
	pick(LEMON)
	button(false)
	move(MOUTH)
	button(true)
	button(false)
	await frames(55)
	check(is_equal_approx(cup.mix.amounts.lemon,bench.Mix.DROP*2.),"click select and tap at rim after full")
	check(events.get("drop_01",0)==2,"one more recorded drop in full cup")
	pick(GIN)
	move(MOUTH)
	await frames(110)
	move(Vector2(500,560))
	move(MOUTH)
	await frames(36)
	button(false)
	check(is_equal_approx(cup.mix.amounts.gin,2.*bench.Mix.SHOT),"held gin after full never repeats")
	await frames(20)
	pick(LIME)
	move(MOUTH)
	button(false)
	await frames(36)
	check(cup.mix.amounts.has("lime") and cup.mix.level()<.86 and cup.volume>1.,"squeeze after full with freeboard")
	pick(ICE)
	move(MOUTH)
	button(false)
	await frames(56)
	check(cup.pieces.size()==1 and cup.pieces[0].position.y<95.,"ice floats")
	check(motion_hits.has("ice_drop_water"),"ice into water sound")
	await snap("05_ice")
	pick(CUP)
	await shake()
	check(not str(motion_hits).contains("ice_clink_ice_"),"single cube cannot clink with itself")
	check(not str(motion_hits).contains("ice_shake_"),"no generic wrist sample on an isolated cube")
	move(VAT)
	await frames(14)
	button(false)
	await frames(25)
	await snap("06_vat")
	await frames(64)
	check(cup==bench.cup and cup.visible and cup.position.distance_to(cup.REST)<.1 and cup.volume==0. and cup.foam==0. and cup.pieces.is_empty() and cup.mix.amounts.is_empty(),"vat empties original cup")
	pick(CUP)
	move(VAT)
	await frames(10)
	button(false)
	check(not bench.vat.vessel.visible and cup.visible,"empty cup safe")
	await frames(27)
	pick(ICE)
	move(MOUTH)
	button(false)
	await frames(51)
	check(events.get("ice_drop_empty_01",0)+events.get("ice_drop_empty_02",0)==1,"one dry-cup ice recording per landing")
	check(not hits.has("ice_glass"),"dry bounce does not replay legacy recording")
	pick(SODA)
	move(MOUTH)
	await frames(74)
	await snap("07_flow")
	await frames(72)
	check(is_equal_approx(cup.volume,bench.Mix.TOP),"auto stop from empty while held")
	await snap("09_held")
	button(false)
	await frames(20)
	await snap("08_fizz")
	check(events.get("vat_pour",0)==1 and events.get("vat_bubble_01",0)==1,"one vat trickle and one absorption pop")
	check(events.get("drop_01",0)==3 and events.get("pulp",0)==1,"one lime drop and original squeeze layer")
	check(not events.has("vat_bloop") and not str(events).contains("droplet_") and not str(events).contains("wet_glass_"),"no synthesized drop or vat pop")
	check(not events.has("lime_drop") and not events.has("lemon_drop") and not str(motion_hits).contains("ripple_"),"obsolete drops and swishes not played")
	check(not str(hits).contains("ooze_") and not str(hits).contains("bubble_sip") and not str(motion_hits).contains("skim_") and not str(motion_hits).contains("swell_"),"no legacy gulp, pop, hard sip or bass samples")
	check(hits.has("place_bottle") and hits.has("pickup_bottle"),"glass pickup / return")
	check(peak>0.,"master bus has signal")
	# Rush back to the vat before the tail has landed. Nothing should reappear.
	pick(CUP)
	move(VAT)
	button(false)
	await frames(70)
	pick(SODA)
	move(MOUTH)
	await frames(13)
	button(false)
	pick(CUP)
	move(VAT)
	button(false)
	await frames(90)
	check(cup.volume==0. and cup.visible and bench.in_flight.is_empty() and bench.reserved==0.,"no delayed refill after clearing a live stream")
	print("Audio driver ",AudioServer.get_driver_name()," master peak ",peak," voices ",hits)
	print("RESULT failures=",failed)
	AudioServer.remove_bus_effect(surge,AudioServer.get_bus_effect_count(surge)-1)
	AudioServer.remove_bus_effect(0,AudioServer.get_bus_effect_count(0)-1)
	bench.shutdown(1 if failed else 0)

func shake() -> void:
	for j in 3:
		for i in 6:
			move(CUP+Vector2(sin(i*.27)*82.,0))
			await frames(1)
		for i in 6:
			move(CUP-Vector2(sin(i*.27)*82.,0))
			await frames(1)

func heard_slosh() -> bool:
	for clip in bench.sound.SLOSH:
		if motion_hits.has(clip):
			return true
	return false

func measure_slosh(shallow: bool) -> float:
	pick(CUP)
	await frames(20)
	bench.sound.last_motion.clear()
	for _cycle in 2:
		for direction in [-1,1]:
			for k in 5:
				move(cursor+Vector2(direction*7.,0))
				await frames(1)
	check(bench.sound.last_motion.is_empty()==shallow,"420 px/s threshold, shallow="+str(shallow))
	# Let the previous take and cooldown finish before comparing levels.
	await frames(72)
	wave_energy = 0.
	wave_frames = 0
	await shake()
	await frames(20)
	var rms := sqrt(wave_energy/maxi(wave_frames,1))
	if shallow:
		check(heard_slosh() and bench.sound.last_motion.get("level",0.) < -42.,"thin film only below 15%")
	button(false)
	await frames(28)
	return linear_to_db(maxf(rms,.000001))
