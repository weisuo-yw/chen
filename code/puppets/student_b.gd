extends "res://code/puppets/portrait.gd"

var feather_bend := Vector2.ZERO
var blade_bend := Vector2.ZERO
var tip_bend := Vector2.ZERO
var bead_swing := Vector2.ZERO
var thread_swing := Vector2.ZERO
var lock_swing := Vector2.ZERO

func _init() -> void:
	art = "student_b"
	eye_shader = preload("res://code/puppets/student_b_eyes.gdshader")
	# Stagger the two students when they stand side by side.
	brow_time = Vector2(.26,.25)
	breath_period = 5.35
	first_blink = 4.25
	first_look = 5.55

func reset_parts() -> void:
	feather_bend = Vector2.ZERO
	blade_bend = Vector2.ZERO
	tip_bend = Vector2.ZERO
	bead_swing = Vector2.ZERO
	thread_swing = Vector2.ZERO
	lock_swing = Vector2.ZERO

func build() -> void:
	joint("root", ANCHOR)
	joint("chest", Vector2(607,615), "root")
	joint("shoulder_left", Vector2(346,744), "chest")
	joint("shoulder_right", Vector2(869,744), "chest")
	joint("head", Vector2(607,615), "chest")
	joint("lock_left", Vector2(453,445), "head")
	joint("lock_right", Vector2(755,445), "head")
	joint("hat", Vector2(606,236), "head")
	joint("feather", Vector2(715,205), "hat")
	joint("quill", Vector2(798,89), "feather")
	joint("plume", Vector2(919,66), "quill")
	joint("beads", Vector2(608,780), "chest")
	joint("fringe", Vector2(609,822), "beads")
	skeleton.get_bone_count()
	mesh("torso", 10, coat)
	mesh("head", 800, rigid.bind("head"))
	mesh("hair", 8, locks)
	mesh("hat", 800, rigid.bind("hat"))
	mesh("feather", 6, feather)
	mesh("tassel", 4, tassel)
	# The painted left brow also covers a few pixels of the front lock.
	expressions()

func coat(p: Vector2) -> Dictionary:
	# The shadow belongs to the jaw, not the collar. Follow its curved edge
	# down the middle of the throat and fade to the chest before the trim.
	var dx := absf(p.x-607.)
	var shadow := lerpf(616.,538.,smoothstep(0.,99.,dx))
	var neck := (1.-smoothstep(shadow, shadow+35., p.y))*(1.-smoothstep(102.,114.,dx))
	var left := 1.-smoothstep(314.,508.,p.x)
	var right := smoothstep(706.,899.,p.x)
	var rise := 1.-smoothstep(891.,1297.,p.y)
	var chest := rise*(1.-neck)
	return {"root":1.-rise, "head":neck*rise, "chest":chest*(1.-left-right),
		"shoulder_left":left*chest, "shoulder_right":right*chest}

func locks(p: Vector2) -> Dictionary:
	# Only the freely hanging outer curls can move. No motion over the ears.
	var end := smoothstep(469.,533.,p.y)
	var left := (1.-smoothstep(445.,490.,p.x))*end
	var right := smoothstep(719.,757.,p.x)*end
	return {"head":1.-left-right,"lock_left":left,"lock_right":right}

func feather(p: Vector2) -> Dictionary:
	# The base crosses the hat from (700,118) to (778,175). Lock the
	# entire contact area, including the brooch and both shaft contours.
	var bend := smoothstep(0.,1.,maxf((p.x-788.)/72.,(116.-p.y)/67.))
	var vane := smoothstep(778.,877.,p.x)
	var tip := smoothstep(907.,985.,p.x)
	return {"hat":1.-bend,"feather":bend*(1.-vane),
		"quill":bend*vane*(1.-tip),"plume":bend*vane*tip}

func tassel(p: Vector2) -> Dictionary:
	var loose := smoothstep(783.,799.,p.y)
	var fringe := smoothstep(820.,869.,p.y)
	return {"chest":1.-loose,"beads":loose*(1.-fringe),"fringe":loose*fringe}

func pose(dt: float, glance: float, breath: float, relax: float, release: float) -> void:
	var goal := glance*1.96 - smoothstep(.04,.88,brow)*1.18 + smoothstep(.0,.86,smile)*1.42
	goal -= .53*relax
	if play=="leave":
		goal = -1.4
	head_angle = spring(head_angle,goal,13.9,.85,dt)
	shoulder_angle = spring(shoulder_angle,head_angle.x*.225,8.3,.79,dt)
	var height := -4.1*breath-2.65*relax+3.4*release
	var rise := breath+relax*.91-release
	var speed := breathe(dt,height,rise,Vector2(1.48,-1.9))

	# Light vanes trail the flexible shaft. The hat, pin and feather
	# root use the rigid head transform even at the largest deflection.
	var drag := -.215*head_angle.y-.16*head_angle.x-.018*speed
	feather_bend = spring(feather_bend,drag,11.5,.63,dt)
	blade_bend = spring(blade_bend,feather_bend.x,10.2,.62,dt)
	tip_bend = spring(tip_bend,blade_bend.x,11.7,.57,dt)
	bones.feather.rotation = deg_to_rad(1.65*tanh(feather_bend.x/1.65))
	bones.quill.rotation = deg_to_rad(1.5*tanh((blade_bend.x-.40*feather_bend.x)/1.5))
	bones.plume.rotation = deg_to_rad(1.3*tanh((tip_bend.x-.51*blade_bend.x)/1.3))
	lock_swing = spring(lock_swing,-.15*head_angle.y,13.,.70,dt)
	bones.lock_left.rotation = deg_to_rad(.91*tanh(lock_swing.x+.018*speed))
	bones.lock_right.rotation = deg_to_rad(.88*tanh(lock_swing.x-.018*speed))

	# Follow the clasp, not the head. The heavy beads move before the silk.
	var load_angle := -shoulder_angle.x-1.29*shoulder_angle.y+.058*speed
	bead_swing = spring(bead_swing,load_angle,10.3,.49,dt)
	thread_swing = spring(thread_swing,bead_swing.x,11.9,.54,dt)
	bones.beads.rotation = deg_to_rad(3.6*tanh(bead_swing.x/3.6))
	bones.fringe.rotation = deg_to_rad(2.2*tanh((thread_swing.x-.5*bead_swing.x)/2.2))
