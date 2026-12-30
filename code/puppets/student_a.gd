extends "res://code/puppets/portrait.gd"

var upper_swing := Vector2.ZERO
var lower_swing := Vector2.ZERO
var left_lock := Vector2.ZERO
var right_lock := Vector2.ZERO

func _init() -> void:
	art = "student_a"
	eye_shader = preload("res://code/puppets/student_a_eyes.gdshader")
	brow_time = Vector2(.26,.245)
	tilt_curve = Vector4(.15,.435,1.45,1.82)
	first_blink = 2.7
	first_look = 3.45

func reset_parts() -> void:
	upper_swing = Vector2.ZERO
	lower_swing = Vector2.ZERO
	left_lock = Vector2.ZERO
	right_lock = Vector2.ZERO

func build() -> void:
	joint("root", ANCHOR)
	joint("chest", Vector2(574,612), "root")
	joint("shoulder_left", Vector2(350,724), "chest")
	joint("shoulder_right", Vector2(818,739), "chest")
	joint("head", Vector2(574,612), "chest")
	joint("curl_left", Vector2(568,264), "head")
	joint("curl_right", Vector2(651,283), "head")
	joint("star_upper", Vector2(596,786), "chest")
	joint("star_lower", Vector2(596,834), "star_upper")
	skeleton.get_bone_count()

	for id in ["torso","head","hair","nape_left","nape_right","curl_left","curl_right","stars"]:
		match id:
			"torso": mesh(id,10,cloak)
			"curl_left","curl_right": mesh(id,3,curl.bind(id))
			"stars": mesh(id,2,chain)
			_: mesh(id,800,rigid.bind("head"))
	expressions()

func cloak(p: Vector2) -> Dictionary:
	# The original chin shadow reaches y=565. The exposed neck follows
	# the skull down to that edge, then blends back into the shirt collar.
	var rise := 1.-smoothstep(905.,1298.,p.y)
	var neck := (1.-smoothstep(567.,614.,p.y)) * (1.-smoothstep(95.,139.,absf(p.x-574.)))
	var left := 1.-smoothstep(333.,487.,p.x)
	# The scroll case is on the same shoulder as the diagonal strap.
	var right := smoothstep(702.,775.,p.x)
	var chest := rise*(1.-neck)
	return {"root":1.-rise, "head":neck*rise, "chest":chest*(1.-left-right),
		"shoulder_left":left*chest, "shoulder_right":right*chest}

func curl(p: Vector2, id: String) -> Dictionary:
	# Keep the entire seam against the dark mass of hair immobile.
	var free := smoothstep(291.,318.,p.y)
	if id=="curl_right":
		free = smoothstep(298.,320.,p.y)*(1.-smoothstep(639.,662.,p.x))
	return {"head":1.-free, id:free}

func chain(p: Vector2) -> Dictionary:
	# Two solid silver stars pivot independently around their connecting rings.
	var free := smoothstep(787.,795.,p.y)
	var lower := smoothstep(830.,839.,p.y)
	return {"chest":1.-free, "star_upper":free-lower, "star_lower":lower}

func pose(dt: float, glance: float, breath: float, relax: float, release: float) -> void:
	var goal := glance*2.04 - smoothstep(.08,.86,brow)*1.65 + smoothstep(.02,.83,smile)*1.46
	goal -= .64*relax
	if play=="leave":
		goal = -1.4
	head_angle = spring(head_angle,goal,14.3,.82,dt)
	shoulder_angle = spring(shoulder_angle,head_angle.x*.255,8.9,.79,dt)
	var height := -5.15*breath-3.6*relax+3.9*release
	var rise := breath+relax*.91-release
	var speed := breathe(dt,height,rise,Vector2(2.2,-2.85))

	# A short linked chain. The lower star keeps swinging briefly after
	# the upper one stops. Both hang directly below the fixed blue pin.
	var drive := -shoulder_angle.x-1.38*shoulder_angle.y+.062*speed
	upper_swing = spring(upper_swing,drive*1.45,12.2,.34,dt)
	lower_swing = spring(lower_swing,upper_swing.x,14.2,.44,dt)
	bones.star_upper.rotation = deg_to_rad(4.8*tanh(upper_swing.x/4.8))
	bones.star_lower.rotation = deg_to_rad(3.3*tanh((lower_swing.x-.63*upper_swing.x)/3.3))

	# The two forehead curls have different lengths and settling times.
	left_lock = spring(left_lock,.44*head_angle.y+.042*speed,15.2,.42,dt)
	right_lock = spring(right_lock,.33*head_angle.y-.041*speed,17.5,.47,dt)
	bones.curl_left.rotation = deg_to_rad(3.2*tanh(left_lock.x/3.2))
	var clear_brow := 1.-smoothstep(0.,.21,brow)
	bones.curl_right.rotation = deg_to_rad(2.4*tanh(right_lock.x/2.4)*clear_brow)
