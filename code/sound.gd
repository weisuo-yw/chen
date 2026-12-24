extends Node

const Mix = preload("res://code/mix.gd")
const SLOSH := ["slosh_01","slosh_02","slosh_03","slosh_04"]
const SLOSH_COOLDOWN := .56
const SLOSH_RELEASE := .14
# The four water recordings are matched to -32 LUFS. Keep the soda layer independent.
const SLOSH_MAX_DB := -15.9
const SWIRL_MAX_DB := -29.9
const FIZZ := "sparkling_fizz_01"
const SWIRLS := ["sparkling_swirl_01","sparkling_swirl_02"]
const FIZZ_LEVEL := -27.
const FIZZ_ATTACK := .105
const FIZZ_RELEASE := 1.5
const SHALLOW := .15
const DROP := "drop_01"
const VAT_BUBBLE := "vat_bubble_01"
const FOLEY := ["ice_clack","ice_drop_water","pickup_bottle","pickup_cup","pickup_fruit",
	"pickup_ice","place","place_bottle","pour_liquid","vat_pour",VAT_BUBBLE,"pulp",DROP]
const ICE_PAIR := ["ice_clink_ice_01","ice_clink_ice_02","ice_clink_ice_03","ice_clink_ice_04"]
const ICE_WALL := ["ice_clink_wall_01","ice_clink_wall_02","ice_clink_wall_03","ice_clink_wall_04"]
# Measured integrated LUFS with short takes padded to a 400 ms window.
const PAIR_LUFS := [-18.6,-18.7,-19.7,-19.3]
const WALL_LUFS := [-20.3,-19.7,-20.9,-19.7]
const MIN_IMPULSE := 13.
const POUR_ICE_DB := -22.5
const EMPTY_ICE := ["ice_drop_empty_01","ice_drop_empty_02"]
const POUR_ICE := "pour_over_ice"
const ICE_STIR := [preload("res://assets/audio/ice_stir_01.wav"),preload("res://assets/audio/ice_stir_02.wav")]
const STIR_DB := -18.
var stirring: AudioStreamPlayer
var next_stir := 0
var stir_tail := 0.
const BANKS := 3
const FLOW_LEVEL := -20.
const FLOW_FADE := .04
const FLOW_OVERLAP := .1
const INAUDIBLE := -54.0
var samples: Dictionary = {}
var rng := RandomNumberGenerator.new()
var contacts: Array[AudioStreamPlayer] = []
var last_pair := -1
var last_wall := -1
var clink_wait := 0.
var last_landing := -1
var ice_pour: AudioStreamPlayer
var ice_tail := 0.
const ICE_TAIL := .18
var fizz: AudioStreamPlayer
var fizz_left := 0.
var fizz_rise := 0.
var carbonated := false
var swirl_slot := 0
var crest := 0.
var recent_speed := 0.
var crest_wait := 0.
var slosh_deck: Array[String] = []
var last_slosh := ""
var voices: Array[AudioStreamPlayer] = []
var strokes: Array[AudioStreamPlayer] = []
var slot := 0
var idle_age := 0.
const MOTION_BUS := &"VesselMotion"
const SURGE_BUS := &"Surge"
var tail_gain := 1.
var surge_bus := -1
var last_motion := {}
var flow: AudioStreamPlayer
var voice_index := 0
var flowing := false
var fade_shake := false
var flow_pitch := 1.0
var flow_level := 0.0

func _ready() -> void:
	rng.randomize()
	for clip in FOLEY+ICE_PAIR+ICE_WALL+EMPTY_ICE+SWIRLS+SLOSH+[POUR_ICE,FIZZ]:
		samples[clip] = load("res://assets/audio/"+clip+".wav")
	for i in 8:
		voices.append(player())
	build_motion_bus()
	# Alternate banks to preserve natural tails.
	for bank in BANKS:
		var voice := player()
		voice.bus = SURGE_BUS
		strokes.append(voice)
	# Separate from empty_ice_landing / ice_clack and from the wrist fade.
	for i in 4:
		contacts.append(player())
	# Short soda accents share the wrist release. The pour trail is independent.
	for clip in SWIRLS:
		var accent := player()
		accent.bus = SURGE_BUS
		strokes.append(accent)
	stirring = player()
	fizz = player()
	fizz.stream = looped(samples[FIZZ])
	fizz.volume_db = INAUDIBLE
	flow = player()
	flow.stream = looped(samples.pour_liquid,FLOW_OVERLAP)
	ice_pour = player()
	ice_pour.stream = samples[POUR_ICE]
	ice_pour.volume_db = POUR_ICE_DB

func build_motion_bus() -> void:
	var motion := AudioServer.get_bus_index(MOTION_BUS)
	if motion<0:
		motion = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(motion,MOTION_BUS)
		# Keep the original bandwidth of the recordings. Bus gain and
		# dynamics still follow the gesture without EQ or resampling.
		var compressor := AudioEffectCompressor.new()
		compressor.threshold = -12.
		compressor.ratio = 3.2
		compressor.attack_us = 900.
		compressor.release_ms = 75.
		AudioServer.add_bus_effect(motion,compressor)
		if not AudioServer.get_bus_effect_count(0) or not AudioServer.get_bus_effect(0,AudioServer.get_bus_effect_count(0)-1) is AudioEffectHardLimiter:
			var safety := AudioEffectHardLimiter.new()
			safety.ceiling_db = -1.
			AudioServer.add_bus_effect(0,safety)
	var surge := AudioServer.get_bus_index(SURGE_BUS)
	if surge<0:
		surge = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(surge,SURGE_BUS)
		AudioServer.set_bus_send(surge,MOTION_BUS)
	surge_bus = surge
	AudioServer.set_bus_volume_db(motion,0.)

func looped(clip: AudioStream, crossfade: float = 0.) -> AudioStream:
	var copy := clip.duplicate() as AudioStream
	if copy is AudioStreamWAV:
		copy.loop_mode = AudioStreamWAV.LOOP_FORWARD
		copy.loop_begin = roundi(copy.mix_rate*crossfade)
		copy.loop_end = roundi(copy.get_length()*copy.mix_rate)
	elif copy is AudioStreamOggVorbis:
		copy.loop = true
	return copy

func silence() -> void:
	for voice in voices:
		voice.stop()
	for voice in strokes:
		voice.stop()
	for voice in contacts:
		voice.stop()
	for voice in [flow,ice_pour,fizz,stirring]:
		if is_instance_valid(voice):
			voice.stop()

func _exit_tree() -> void:
	silence()

func player() -> AudioStreamPlayer:
	var node := AudioStreamPlayer.new()
	add_child(node)
	return node

func play(clip: String, db: float = -12.0, pitch: float = 1.0) -> void:
	if not samples.has(clip) or DisplayServer.get_name() == "headless":
		return
	var voice := voices[voice_index]
	voice_index = (voice_index + 1) % voices.size()
	voice.stream = samples[clip]
	voice.volume_db = db
	voice.pitch_scale = pitch
	voice.play()

func begin_motion() -> void:
	crest = 0.
	recent_speed = 0.
	idle_age = 0.
	last_motion.clear()

func track_motion(wave_speed: float, cup_speed: float, volume: float, dt: float) -> void:
	var fill := clampf(volume/Mix.TOP,0.,1.)
	var depth := smoothstep(.05,SHALLOW,fill)
	# A real wave changes direction as it climbs a wall. Integrate its
	# run-up, then wait for a signed crossing outside the quiet band.
	idle_age = idle_age+dt if cup_speed<20. else 0.
	recent_speed = maxf(cup_speed,recent_speed*exp(-dt*4.7))
	# Apply loudness at the crest, never gate the bus on the zero crossing.
	if absf(wave_speed)<2.:
		return
	if crest*wave_speed<0.:
		var previous := absf(crest)
		crest = wave_speed
		var wave_gate := lerpf(24.,14.,depth)
		var drive_gate := lerpf(650.,65.,depth)
		if previous>=wave_gate and recent_speed>=drive_gate and idle_age<.09 and crest_wait<=0. and not slosh_busy():
			play_wave(previous,fill)
			crest_wait = SLOSH_COOLDOWN
	elif absf(wave_speed)>absf(crest):
		crest = wave_speed

func enable_motion() -> void:
	fade_shake = false
	tail_gain = 1.
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(MOTION_BUS),0.)

# Only the baked release may overlap the next voice, on another player.
func slosh_busy() -> bool:
	for bank in BANKS:
		var voice := strokes[bank]
		if voice.playing and voice.get_playback_position()<voice.stream.get_length()-SLOSH_RELEASE:
			return true
	return false

func next_slosh() -> String:
	if slosh_deck.is_empty():
		slosh_deck.assign(SLOSH)
		slosh_deck.shuffle()
		if slosh_deck.back()==last_slosh:
			slosh_deck.push_front(slosh_deck.pop_back())
	last_slosh = slosh_deck.pop_back()
	return last_slosh

func play_wave(speed: float, fill: float) -> void:
	var strength := smoothstep(12.,84.,speed)*smoothstep(100.,470.,recent_speed)
	var thin := 1.-smoothstep(.05,SHALLOW,fill)
	var attenuation := 2.5*(1.-strength)+1.5*(1.-smoothstep(SHALLOW,.7,fill))+36.*thin
	var level := SLOSH_MAX_DB-attenuation
	var pitch := rng.randf_range(.95,1.05)
	var lap := next_slosh()
	enable_motion()
	play_stroke(strokes[slot],lap,level,pitch)
	slot = (slot+1)%BANKS
	last_motion.surge = lap
	last_motion.pitch = pitch
	last_motion.peak = speed
	last_motion.level = level
	if carbonated:
		var clip: String = SWIRLS[swirl_slot]
		# Leave room for any hiss still decaying after a recent pour.
		var accent_db := SWIRL_MAX_DB-attenuation-3.*smoothstep(0.,FIZZ_RELEASE,fizz_left)
		play_stroke(strokes[BANKS+swirl_slot],clip,accent_db,pitch)
		swirl_slot = (swirl_slot+1)%SWIRLS.size()

# Called once per simulation step after impacts, even when the bottle is back.
# Only an arriving packet refreshes the timer. Being full never sustains it.
func soda_surface(arrived: bool, in_cup: bool, dt: float) -> void:
	carbonated = in_cup
	if not in_cup:
		fizz_left = 0.
	elif arrived:
		fizz_left = FIZZ_RELEASE
		if not fizz.playing and DisplayServer.get_name()!="headless":
			fizz.volume_db = INAUDIBLE
			fizz.play()
	else:
		fizz_left = 0. if fizz_left<=dt+.00001 else fizz_left-dt
	if fizz_left<=0.:
		fizz_rise = 0.
		if fizz.playing:
			fizz.stop()
		return
	fizz_rise = minf(fizz_left/FIZZ_RELEASE,fizz_rise+dt/FIZZ_ATTACK)
	var envelope := pow(smoothstep(0.,1.,fizz_rise),1.6)
	fizz.volume_db = maxf(INAUDIBLE,FIZZ_LEVEL+linear_to_db(maxf(.0001,envelope)))

func empty_ice_landing(impulse: float) -> void:
	last_landing = rng.randi_range(0,EMPTY_ICE.size()-1) if last_landing<0 else (last_landing+1)%EMPTY_ICE.size()
	play(EMPTY_ICE[last_landing],lerpf(-16.,-10.,clampf(impulse/145.,0.,1.)))

func free_contact() -> AudioStreamPlayer:
	for voice in contacts:
		if not voice.playing:
			return voice
	# Up to eight simultaneous entries plus two decaying clinks.
	if contacts.size()<10:
		contacts.append(player())
		return contacts.back()
	return null

func water_entry() -> void:
	var voice := free_contact()
	if voice:
		play_stroke(voice,"ice_drop_water",-17.2)

func ice_clink(wall: bool, impulse: float, count: int) -> void:
	if count<(1 if wall else 2) or impulse<=MIN_IMPULSE or clink_wait>0.:
		return
	var voice := free_contact()
	if not voice:
		return
	var clips := ICE_WALL if wall else ICE_PAIR
	var levels := WALL_LUFS if wall else PAIR_LUFS
	var last := last_wall if wall else last_pair
	var i := rng.randi_range(0,clips.size()-1)
	if i==last:
		i = (i+rng.randi_range(1,clips.size()-1))%clips.size()
	if wall:
		last_wall = i
	else:
		last_pair = i
	var force := smoothstep(MIN_IMPULSE,110.,impulse)
	var gain := lerpf(-49.,-42.5,force)-float(levels[i])
	play_stroke(voice,clips[i],gain,rng.randf_range(.94,1.06))
	clink_wait = lerpf(.29,.19,force)
	last_motion.ice = clips[i]

func play_stroke(voice: AudioStreamPlayer, clip: String, db: float, pitch: float = 1.0) -> void:
	if samples.has(clip) and DisplayServer.get_name()!="headless":
		voice.stream = samples[clip]
		voice.volume_db = db
		voice.pitch_scale = pitch
		voice.play()

# This player is driven only by spoon travel, not by moving the glass.
func stir_ice() -> void:
	stir_tail = .24
	if not stirring.playing and DisplayServer.get_name()!="headless":
		stirring.stream = ICE_STIR[next_stir]
		stirring.volume_db = STIR_DB
		stirring.play()
		next_stir = (next_stir+1)%ICE_STIR.size()

func quiet_shaker() -> void:
	fade_shake = true

func pour(active: bool, fill: float) -> void:
	if not flow.stream or DisplayServer.get_name() == "headless":
		return
	flow_pitch = 1.0 + .06 * clampf(fill/Mix.TOP,0.,1.)
	flowing = active
	if active and not flow.playing:
		flow_level = 0.0
		flow.volume_db = FLOW_LEVEL-80.
		flow.pitch_scale = flow_pitch
		flow.play()

# A recorded attack, not a loop. The first packet to reach the ice
# starts it; each subsequent packet merely sustains the release envelope.
func pour_on_ice(first: bool) -> void:
	if DisplayServer.get_name()=="headless":
		return
	ice_tail = ICE_TAIL
	if first:
		ice_pour.volume_db = POUR_ICE_DB
		ice_pour.play()

func drop_contact(dry: bool) -> void:
	play(DROP,-13. if dry else -12.)

func vat_pour(volume: float) -> void:
	play("vat_pour",lerpf(-31.3,-27.3,clampf(volume/Mix.TOP,0.,1.)))

func vat_absorb() -> void:
	play(VAT_BUBBLE,-12.5)

func collision(kind: String, impulse: float, in_liquid: bool, material: String) -> void:
	var volume := lerpf(-19.0,-7.0,clampf(impulse/112.0,0.0,1.0))
	var pitch := rng.randf_range(.93,1.06)
	match kind:
		"glass":
			if material == "ice":
				if in_liquid:
					play("ice_clack",volume-7.0,pitch)
			else:
				play("pickup_fruit",volume-8.0,pitch)

func _process(dt: float) -> void:
	if not is_instance_valid(flow):
		return
	if stirring.playing:
		stir_tail = maxf(0.,stir_tail-dt)
		stirring.volume_db = STIR_DB+linear_to_db(maxf(.001,smoothstep(0.,.14,stir_tail)))
		if stir_tail<=0.:
			stirring.stop()
	# Regrabbing a glass cannot bypass the cooldown.
	crest_wait = maxf(0.,crest_wait-dt)
	clink_wait = maxf(0.,clink_wait-dt)
	if ice_tail>0.:
		ice_tail = maxf(0.,ice_tail-dt)
		var gain := smoothstep(0.,.12,ice_tail)
		ice_pour.volume_db = POUR_ICE_DB+linear_to_db(maxf(gain,.001))
		if ice_tail<=0.:
			ice_pour.stop()
	flow.pitch_scale = move_toward(flow.pitch_scale, flow_pitch, dt * .78)
	if flow.playing:
		flow_level = move_toward(flow_level,1. if flowing else 0.,dt/FLOW_FADE)
		flow.volume_db = FLOW_LEVEL+linear_to_db(maxf(.0001,smoothstep(0.,1.,flow_level)))
		if not flowing and flow_level <= 0.001:
			flow.stop()
	if fade_shake and tail_gain>0.:
		tail_gain = move_toward(tail_gain,0.,dt/.091)
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(MOTION_BUS),maxf(INAUDIBLE,linear_to_db(smoothstep(0.,1.,tail_gain))))
		if tail_gain<=0.:
			for voice in strokes:
				voice.stop()
