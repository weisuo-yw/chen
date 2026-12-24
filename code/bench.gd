extends Node2D

const Table = preload("res://code/table.gd")
const Glass = preload("res://code/glass.gd")
const Vat = preload("res://code/vat.gd")
const Jet = preload("res://code/pour.gd")
const Motion = preload("res://code/flow_profile.gd")
const Mix = preload("res://code/mix.gd")
const liquids := Motion.LIQUIDS
const pour_visual := Motion.JET
const SHOT_TIME := .47
const OPEN_TIME := .18
const RIGHT_TIME := .16
# Wrist space in pixels. The cursor guides the stream, never a point on the table.
const WRIST_LIFT := 84.
const RIM_INSET := 25.
const HYSTERESIS := 15.
const SODA_RATE := .43
const DROP_RADIUS := {"lemon": 5.8, "lime": 6.25} # Glass pixels, independent of the dose.
const ICE_SPEED := 420. # cup-local pixels/sec, seven pixels per 60 Hz physics step
const BOTTLES := ["gin","lemon","sparkling"]

var props = preload("res://code/prop_atlas.gd").new()
var sound = preload("res://code/sound.gd").new()
var cup := Glass.new()
var table := Table.new()
var drawer := preload("res://code/oak_drawer.gd").new()
var spoon := preload("res://code/bar_spoon.gd").new()
var vat := Vat.new()
var jet := Jet.new()

var pointer := Vector2(-100,-100)
var held := ""
var down := false
var origin := Vector2.ZERO
var offset := Vector2.ZERO
var moved := false
var picked_by_click := false
var angle := 0.
var grip := Vector2.ZERO
var nozzle := Vector2.ZERO
var aim := Vector2.ZERO
var tilt := 0.
var over_lip := false
var tipped := false
var turn_from := 0.
var turn_age := 0.
var action_age := 0.
var committed := false
var squeezing := false
var flowing := false
var one_shot := false
var last_hand := Vector2.ZERO
var velocity := Vector2.ZERO
var stroke := Vector2.ZERO
var stroke_age := 0.
var droplets: Array[Dictionary] = []
# The current droplet remains available to the original bench inspector.
var drop: Dictionary:
	get: return {} if droplets.is_empty() else droplets.back()
var in_flight: Array[Dictionary] = []
var reserved := 0.
var film_head := 0.
var film_tail := 0.
var film_x := 0.
var film_id := ""
var running_time := 0.

func _ready() -> void:
	get_tree().auto_accept_quit = false
	get_window().close_requested.connect(shutdown)
	props.cut("glass",preload("res://assets/art/tavern-containers.png"),Rect2(606,666,314,318))
	props.cut("ice",preload("res://assets/art/tavern-ingredients.png"),Rect2(94,606,311,324))
	props.cut("lime",preload("res://assets/art/garnishes-m4.png"),Rect2(892,483,310,273))
	props.cut("mat",preload("res://assets/art/workbench-fixtures.png"),Rect2(535,107,460,328))
	add_child(sound)
	spoon.bench = self
	for node in [table,drawer,vat,jet,cup]:
		node.bench = self
		add_child(node)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		move_hand(event.position)
	elif event is InputEventMouseButton:
		move_hand(event.position)
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				press()
			else:
				release()
		elif event.pressed and event.button_index==MOUSE_BUTTON_RIGHT:
			cancel()
	elif event.is_action_pressed("ui_cancel"):
		cancel()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_node_ready():
		cancel()

func move_hand(at: Vector2) -> void:
	pointer = at
	if held=="spoon":
		spoon.sample(at)
	if at.distance_to(origin)>6.:
		moved = true

func wrist_offset() -> Vector2:
	# Over a spoon the jet falls vertically. Keep the spout's visible X
	# throughout the wrist turn, even with an off-centre grip.
	if spoon.side()!=0:
		return Vector2(offset.x+table.mouth(held).x,-WRIST_LIFT)
	return Vector2(0. if held=="lemon" else -30.,-WRIST_LIFT)

func in_pour_zone(hand: Vector2, staying: bool) -> bool:
	if not cup.visible:
		return false
	# Predict where the lip will pour when fully turned. Using the same
	# projection in both directions prevents rotation from retriggering aim.
	var tip := hand+wrist_offset()
	var gap := cup.position.y-tip.y
	var extra := HYSTERESIS if staying else 0.
	if gap<39.-extra or gap>222.+extra:
		return false
	if spoon.side()!=0:
		return spoon.catch_side(tip,not staying)!=0
	var reach := tip.x-cup.position.x
	if held!="lemon":
		var velocity_out := Jet.launch(pour_visual,held,deg_to_rad(pour_visual.tiltDegrees))
		reach += velocity_out.x*Jet.flight(gap,velocity_out.y,pour_visual.gravity)
	var radius: float = cup.wave.wall[0].x*cup.scale.x
	return absf(reach)<=radius-RIM_INSET+extra

func aimed() -> bool:
	# Input is the finger / cursor, never the bottle centre or the mat.
	var p := cup.to_local(pointer)
	return absf(p.x)<=cup.wave.wall[0].x+9. and p.y>=-130. and p.y<=50. and cup.visible

func can_squeeze() -> bool:
	if not (aimed() or table.on_cup(pointer)):
		return false
	return spoon.side()==0 or spoon.catch_side(pointer,true)!=0

func press() -> void:
	if vat.vessel.visible or one_shot or squeezing:
		return
	if picked_by_click:
		if not in_pour_zone(pointer,false):
			cancel()
			return
		down = true
		aim = pointer
		return
	if held!="":
		return
	var id := table.identify(pointer)
	if id in ["","vat"]:
		return
	table.notice_left = 0.
	if id=="drawer":
		drawer.opened = not drawer.opened
		return
	if drawer.item_at(pointer)==id:
		drawer.take(id)
	down = true
	origin = pointer
	held = id
	moved = false
	committed = false
	action_age = 0.
	angle = 0.
	tilt = 0.
	if id in BOTTLES:
		over_lip = false
		tipped = false
		turn_from = 0.
		turn_age = 0.
		if table.returning==id:
			table.returning = ""
			table.home_time = 0.
		offset = table.centers[id]-pointer-Vector2(0,table.lifts[id])
		grip = pointer+offset
		sound.play("pickup_bottle",-8.,randf_range(.97,1.03))
	elif id=="spoon":
		spoon.begin()
	elif id=="cup":
		offset = cup.position-pointer
		last_hand = pointer
		velocity = Vector2.ZERO
		stroke = Vector2.ZERO
		sound.begin_motion()
		sound.play("pickup_cup",-9.)
	elif id=="ice":
		sound.play("pickup_ice",-9.)
	else:
		sound.play("pickup_fruit",-16.)

func release() -> void:
	if not down:
		return
	down = false
	if held in BOTTLES:
		if one_shot:
			aim = pointer
		if not moved and not picked_by_click and not committed:
			picked_by_click = true
			return
		picked_by_click = false
		if held!="sparkling" and not committed and in_pour_zone(pointer,over_lip):
			# A quick release over the lip still gets a complete dash or shot.
			commit()
		if not one_shot:
			put_back()
	elif held=="spoon":
		spoon.release(pointer)
		held = ""
	elif held=="cup":
		sound.quiet_shaker()
		if Vat.TARGET.has_point(pointer) and can_empty():
			# Finish any liquid already in the air before taking the colour snapshot.
			for packet in in_flight:
				cup.add_liquid(packet.id,packet.amount,0.)
			in_flight.clear()
			reserved = 0.
			for bead in droplets:
				cup.add_liquid(bead.id,bead.amount,0.)
			droplets.clear()
			jet.reset_flow()
			vat.feed(cup)
		else:
			sound.play("place",-11.)
			# Transfer the landing jolt only when the glass actually moved.
			var settling := maxf(velocity.length(),cup.position.distance_to(Glass.REST)*5.)
			sound.ice_clink(false,settling*.115,cup.pieces.size())
		held = ""
	elif held in ["ice","lime"]:
		var used := can_squeeze() if held=="lime" else ((aimed() or table.on_cup(pointer)) and cup.pieces.size()<Glass.MAX_ICE)
		drawer.finish(held,used,drawer.accepts(pointer,held))
		if not used:
			held = ""
		elif held=="ice":
			cup.add_ice(cup.to_local(pointer))
			held = ""
		else:
			aim = pointer
			squeezing = true
			action_age = 0.
			nozzle = squeeze_tip()
			sound.play("pulp",-21.)
			start_drop("lime",Mix.LIME)

func can_empty() -> bool:
	return cup.volume+reserved>0. or not droplets.is_empty() or not cup.pieces.is_empty()

func cancel() -> void:
	down = false
	picked_by_click = false
	if one_shot or squeezing:
		return
	if held in BOTTLES:
		put_back()
	else:
		if held=="cup":
			sound.quiet_shaker()
		elif held in ["ice","lime"]:
			drawer.finish(held,false,false)
		elif held=="spoon":
			spoon.sweep = 0.
		held = ""

func put_back() -> void:
	flowing = false
	table.put_back(held)
	held = ""
	tilt = 0.
	angle = 0.
	sound.pour(false,cup.mix.level())

func commit() -> void:
	aim = pointer
	committed = true
	one_shot = true
	action_age = 0.

func squeeze_tip() -> Vector2:
	var delta := aim-cup.position
	var gap := clampf(92.-delta.y*.52,68.,151.)
	if spoon.side()!=0:
		return Vector2(aim.x,cup.position.y-gap)
	var limit := minf(66.,cup.wave.wall_width(cup.wave.mean_height)-4.)*cup.scale.x
	return cup.position+Vector2(clampf(delta.x,-limit,limit),-gap)

func start_drop(id: String, amount: float) -> void:
	# Wall travel is longer than the wrist reset. A quick second squeeze
	# must not replace an earlier drop still running down the spoon.
	var edge := spoon.catch_side(nozzle)
	if spoon.side()!=0 and edge==0:
		return
	droplets.append({"id":id,"amount":amount,"start":nozzle,"p":nozzle,"t":0.,"side":edge,"slide":0.})

func step_drop(dt: float) -> void:
	for i in range(droplets.size()-1,-1,-1):
		var bead := droplets[i]
		bead.t += dt
		var fall := maxf(0.,bead.t-.07)
		# No lateral travel in air. Check the current back again at contact
		# in case the player has lifted the spoon while the drop is falling.
		bead.p = bead.start+Vector2(0,.5*pour_visual.gravity*fall*fall)
		var p := cup.to_local(bead.p)
		if bead.side!=0 and bead.side!=spoon.side():
			bead.side = 0
			bead.slide = 0.
		if bead.side!=0 and held!="cup":
			var contact := spoon.catch_point(bead.side,p.x)
			if bead.slide<=0. and p.y<contact.y:
				continue
			bead.slide += dt/spoon.TRICKLE_TIME
			if bead.slide<1.:
				continue
			p = spoon.runoff(bead.side,p.x,1.)
		elif p.y<cup.wave.height_at(p.x) and held!="cup":
			continue
		cup.add_liquid(bead.id,bead.amount,p.x,bead.side)
		droplets.remove_at(i)

func draw_drop(canvas: Node2D) -> void:
	for bead in droplets:
		var hue := Color(liquids[bead.id].color_hex)
		var p := cup.to_local(bead.p)
		if bead.slide>0.:
			spoon.draw_runoff(canvas,bead.side,p.x,hue,bead.slide,maxf(0.,bead.slide*1.4-.47))
		else:
			var r := float(DROP_RADIUS[bead.id])*smoothstep(0.,.055,bead.t)
			if r<=.05:
				continue
			# At release the pointed end hangs from the spout. Near contact
			# the rounded end meets the receiver. Keep the flight clock intact.
			var travel := p.y-cup.to_local(bead.start).y
			var target := spoon.catch_point(bead.side,p.x).y if bead.side!=0 else cup.wave.height_at(p.x)
			var pendant := 1.-smoothstep(0.,r*9.,travel)
			var landing := 1.-smoothstep(0.,r*6.,target-p.y)
			p.y += r*(1.55*pendant-1.12*landing)
			spoon.draw_bead(canvas,p,hue,r)
	if film_head>0. and spoon.side()!=0:
		spoon.draw_runoff(canvas,spoon.side(),film_x,Color(liquids[film_id].color_hex),film_head,film_tail)

func turn_bottle(hand: Vector2, active: bool, dt: float) -> void:
	if active!=tipped:
		tipped = active
		turn_from = tilt
		turn_age = 0.
	turn_age += dt
	var duration := OPEN_TIME if tipped else RIGHT_TIME
	tilt = lerpf(turn_from,1. if tipped else 0.,smoothstep(0.,duration,turn_age))
	angle = deg_to_rad(pour_visual.tiltDegrees)*tilt
	# Only roll the wrist relative to the hand. Translating the mouse by
	# one pixel translates even a fully tilted bottle by exactly one pixel.
	var lip := table.mouth(held)
	nozzle = hand+(offset+lip).lerp(wrist_offset(),tilt)
	grip = nozzle-lip.rotated(angle)

func step_bottle(dt: float) -> void:
	# A tap may release before the wrist finishes its turn. Only then keep
	# the release position while the measured dose runs to completion.
	var hand := aim if one_shot and not down else pointer
	var eligible := one_shot or (down and not committed)
	over_lip = eligible and in_pour_zone(hand,over_lip)
	if held=="sparkling" and cup.volume+reserved>=Mix.TOP-1.e-9:
		over_lip = false
		committed = true
	if one_shot:
		if not over_lip:
			finish_dose()
			if not down:
				return
		elif down:
			aim = pointer
	turn_bottle(hand,over_lip,dt)
	flowing = false
	if tilt<1. or not over_lip:
		return
	# Never turn a missed spoon catch into a direct pour.
	if spoon.side()!=0 and spoon.catch_side(nozzle)==0:
		return
	if held=="sparkling":
		flowing = true
		return
	if not committed:
		commit()
	if action_age==0. and held=="lemon":
		start_drop(held,Mix.DROP)
	flowing = held=="gin"

func finish_dose() -> void:
	# When the player pulls an already metered shot away, detach its tail.
	# Spread the balance across the packets still falling, not one big jump.
	if held=="gin" and action_age>0. and action_age<SHOT_TIME:
		var balance := Mix.SHOT*(1.-action_age/SHOT_TIME)
		var pending := 0.
		for packet in in_flight:
			if packet.id=="gin":
				pending += packet.amount
		if pending>0.:
			for packet in in_flight:
				if packet.id=="gin":
					packet.amount *= 1.+balance/pending
			reserved += balance
	one_shot = false
	over_lip = false
	if not down:
		put_back()

func step_stream(dt: float) -> void:
	var first := flowing and (not jet.running or jet.drink!=held)
	jet.update_display(dt)
	if flowing:
		var amount := 0.
		if held=="gin":
			amount = Mix.SHOT*minf(dt,SHOT_TIME-action_age)/SHOT_TIME
		else:
			amount = minf(dt*SODA_RATE,maxf(0.,Mix.TOP-cup.volume-reserved))
		# Commit fluid at arrival, not when a cork is lifted. Pending soda
		# counts against headspace even if the player releases immediately.
		if amount>0.:
			var eta := jet.flight_end+float(pour_visual.swellTime)*(.55+.65*float(jet.style.surfaceTension))
			in_flight.append({"at":running_time+eta,"amount":amount,"id":held,"first":first,
				"pass":jet.batch,"x":jet.point.x,"flow_id":jet.flow_id,"touched":false})
			reserved += amount
	if one_shot and tilt>=1.:
		action_age += dt
		if action_age>=(SHOT_TIME if held=="gin" else .07):
			finish_dose()
	var soda_arrived := false
	film_head = 0.
	film_tail = 1.
	# A direct stream can arrive ahead of a previous guided packet. Keep
	# each packet's original contact X and the density of its pour.
	var i := 0
	while i<in_flight.size():
		var packet := in_flight[i]
		var age: float = running_time-packet.at
		if age<0.:
			i += 1
			continue
		# The visible vertical column follows the hand. Decide at its actual
		# contact, then leave the wet film on the spoon as the hand moves away.
		if not packet.touched:
			if jet.vertical and jet.flow_id==packet.flow_id and jet.moving:
				packet["pass"] = jet.batch
				packet.x = jet.point.x
			packet.touched = true
		var pour_pass: Dictionary = packet["pass"]
		var side: int = pour_pass.side if pour_pass.side==spoon.side() else 0
		if not pour_pass.has("route"):
			pour_pass.route = cup.mix.route_for(liquids[packet.id],side)
		if side!=0 and age<spoon.TRICKLE_TIME:
			film_head = maxf(film_head,(age+dt)/spoon.TRICKLE_TIME)
			film_tail = minf(film_tail,age/spoon.TRICKLE_TIME)
			film_x = packet.x
			film_id = packet.id
			i += 1
			continue
		in_flight.remove_at(i)
		if not cup.pieces.is_empty():
			sound.pour_on_ice(packet.first)
			if packet.first:
				sound.ice_clink(false,36.,cup.pieces.size())
		var x: float = spoon.runoff(side,packet.x,1.).x if side!=0 else packet.x
		cup.add_liquid(packet.id,packet.amount,x,side,pour_pass.route if side!=0 else Mix.Route.DIRECT)
		soda_arrived = soda_arrived or packet.id=="sparkling"
		reserved = maxf(0.,reserved-float(packet.amount))
	sound.soda_surface(soda_arrived,cup.mix.amounts.get("sparkling",0.)>0.,dt)
	sound.pour(flowing and cup.pieces.is_empty(),cup.mix.level())

func move_cup(dt: float) -> float:
	if held!="cup":
		cup.position = cup.position.lerp(Glass.REST,1.-exp(-dt*18.))
		cup.rotation = lerp_angle(cup.rotation,0.,1.-exp(-dt*17.))
		return 0.
	var next := ((pointer-last_hand)/maxf(dt,.001)).limit_length(2200.)
	last_hand = pointer
	var accel := (next.x-velocity.x)/maxf(.001,dt)
	# The ice group lags a reversal. A lone cube needs a real wall contact.
	stroke_age += dt
	if next.length()>100.:
		if stroke_age<.16 and next.dot(stroke)<0.:
			sound.ice_clink(false,(next-stroke).length()*.098,cup.pieces.size())
		stroke = next
		stroke_age = 0.
	var previous_x := velocity.x
	velocity = velocity.lerp(next,1.-exp(-dt*27.))
	var dest := pointer+offset-Vector2(0,7)
	if Vat.TARGET.has_point(pointer) and can_empty():
		dest = vat.aperture-Vector2(75,185)
	cup.position = cup.position.lerp(dest,1.-exp(-dt*30.))
	cup.rotation = lerp_angle(cup.rotation,clampf(-velocity.x*.00009,-.135,.135),1.-exp(-dt*13.))
	# Transfer the change in filtered glass velocity in cup-local pixels.
	# Bound the speed before differencing, so rapid reversals don't lose travel.
	# A crowded glass shares the shove, avoiding a launch up the sloped wall.
	var ice_limit := ICE_SPEED / sqrt(1. + .25*maxi(0,cup.pieces.size()-2))
	var speed_limit := ice_limit*cup.scale.x
	var lag := (clampf(previous_x,-speed_limit,speed_limit)-clampf(velocity.x,-speed_limit,speed_limit)) / cup.scale.x
	for piece in cup.pieces:
		var kick: float = -clampf(accel,-2300.,2300.)*dt*.52
		if piece.landed:
			var vx: float = piece.linear_velocity.x
			kick = clampf(vx+lag,-ice_limit,ice_limit)-vx
		piece.apply_central_impulse(Vector2(kick*piece.mass,0))
	return accel

func _process(delta: float) -> void:
	var dt := minf(delta,.05)
	running_time += dt
	if held in BOTTLES:
		step_bottle(dt)
	if squeezing:
		action_age += dt
		if action_age>.32:
			held = ""
			squeezing = false
	step_stream(dt)
	step_drop(dt)
	var previous_x := cup.position.x
	spoon.advance(dt)
	cup.advance(dt,move_cup(dt))
	if held=="cup" and cup.volume>0.:
		var cup_speed := absf(cup.position.x-previous_x)/maxf(.001,dt)
		sound.track_motion(cup.wave.lateral_speed(),cup_speed,cup.volume,dt)
	vat.step(dt,held=="cup" and Vat.TARGET.has_point(pointer) and can_empty())
	drawer.advance(dt)
	table.update_view(dt)

# Give the audio mixer a few buffers to retire playing WAVs before teardown.
func shutdown(exit_code := 0) -> void:
	process_mode = Node.PROCESS_MODE_DISABLED
	sound.silence()
	await get_tree().create_timer(.14,true,false,true).timeout
	get_tree().quit(exit_code)
