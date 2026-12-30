extends "res://code/puppets/portrait.gd"

var pendulum := Vector2.ZERO
var tail := Vector2.ZERO
var leather_swing := Vector2.ZERO
var leather_tip := Vector2.ZERO

func _init() -> void:
	art = "guard"
	eye_shader = preload("res://code/puppets/guard_eyes.gdshader")

func reset_parts() -> void:
	pendulum = Vector2.ZERO
	tail = Vector2.ZERO
	leather_swing = Vector2.ZERO
	leather_tip = Vector2.ZERO

func build() -> void:
	joint("root",ANCHOR)
	joint("chest",Vector2(610,604),"root")
	joint("shoulder_left",Vector2(335,687),"chest")
	joint("shoulder_right",Vector2(961,724),"chest")
	joint("head",Vector2(610,604),"chest")
	joint("blade",Vector2(299,606),"shoulder_left")
	joint("tie",Vector2(149,443),"blade")
	joint("tip",Vector2(141,530),"tie")
	joint("drape_fold",Vector2(390,806),"chest")
	joint("drape_hem",Vector2(405,960),"drape_fold")
	joint("throat_high",Vector2(555,551),"head")
	joint("throat_low",Vector2(555,592),"head")
	skeleton.get_bone_count()

	mesh("torso",8,armor)
	mesh("drape",8,cloth)
	mesh("sword_tie",5,leather)
	mesh("head",800,rigid.bind("head"))
	# The far brow edge lies behind the horns. The other expressions cover it.
	mesh("brow_edge",800,rigid.bind("head"))
	for key in meta:
		if key.begins_with("horn_"):
			mesh(key,800,rigid.bind("head"))
		elif not pieces.has(key):
			mesh(key,800,rigid.bind("head"))
			exposures.append(key)

func armor(p: Vector2) -> Dictionary:
	# Upper scales follow the jaw. The crossguard moves with the left shoulder.
	var rise := 1.-smoothstep(922.,1295.,p.y)
	var neck := (1.-smoothstep(535.,614.,p.y)) * (1.-smoothstep(175.,215.,absf(p.x-610.)))
	var to_blade := (1.-smoothstep(370.,425.,p.x))*(1.-smoothstep(569.,713.,p.y))
	var left := (1.-smoothstep(261.,436.,p.x)) * (1.-to_blade)
	var right := smoothstep(795.,952.,p.x)
	var chest := rise*(1.-neck)
	var mix := {"root":1.-rise, "head":neck*rise, "chest":chest*(1.-left-right-to_blade),
		"shoulder_left":left*chest, "shoulder_right":right*chest, "blade":to_blade*chest}
	# A narrow band follows the diagonal scales under the jaw, clear of the collar.
	var q := Vector2(p.x,p.y+(p.x-556.)*.26)
	var w := (1.-smoothstep(38.,94.,absf(q.x-555.))) * smoothstep(502.,543.,q.y) * (1.-smoothstep(599.,637.,q.y))
	if w<.0001:
		return mix
	var low := smoothstep(534.,601.,q.y)
	for key in mix:
		mix[key] *= 1.-w
	mix.throat_high = w*(1.-low)
	mix.throat_low = w*low
	return mix

func cloth(p: Vector2) -> Dictionary:
	var free := smoothstep(826.,1007.,p.y)
	var end := smoothstep(943.,1110.,p.y)
	var mix := armor(p)
	for id in mix:
		mix[id] *= 1.-free
	mix.drape_fold = free*(1.-end)
	mix.drape_hem = free*end
	return mix

func leather(p: Vector2) -> Dictionary:
	var free := smoothstep(452.,507.,p.y)
	var tip := smoothstep(515.,603.,p.y)
	return {"blade":1.-free, "tie":free*(1.-tip), "tip":free*tip}

func dress() -> void:
	super.dress()
	pieces.brow_edge.visible = not (pieces.brow_1.visible or pieces.brow_2.visible)

func pose(dt: float, glance: float, breath: float, relax: float, release: float) -> void:
	var goal := glance*1.98 + smoothstep(.04,.88,brow)*1.42 - smoothstep(.0,.86,smile)*1.28
	goal += .42*relax
	if play=="leave":
		goal = -1.4
	head_angle = spring(head_angle,goal,13.1,.83,dt)
	shoulder_angle = spring(shoulder_angle,head_angle.x*.225,8.3,.79,dt)
	var height := -4.7*breath-3.9*relax+4.75*release
	var rise := breath+relax*.91-release
	var speed := breathe(dt,height,rise,Vector2(1.9,-2.2))
	# A reaction can be interrupted at any point in the swallow.
	bones.throat_high.position = rest.throat_high-rest.head
	bones.throat_low.position = rest.throat_low-rest.head

	# The blade rides on the shoulder. The knot is fixed to the pommel.
	bones.blade.rotation = deg_to_rad(.24*rise-.16*shoulder_angle.x)
	var drive := -shoulder_angle.x-.65*shoulder_angle.y+.042*speed
	leather_swing = spring(leather_swing,drive*1.85,10.1,.39,dt)
	leather_tip = spring(leather_tip,leather_swing.x,12.2,.47,dt)
	bones.tie.rotation = deg_to_rad(3.4*tanh(leather_swing.x/3.4))
	bones.tip.rotation = deg_to_rad(2.3*tanh((leather_tip.x-.61*leather_swing.x)/2.3))
	# Heavy wool moves less than the loose leather and settles earlier.
	pendulum = spring(pendulum,drive*.80,8.3,.64,dt)
	tail = spring(tail,pendulum.x,10.,.62,dt)
	bones.drape_fold.rotation = deg_to_rad(1.22*tanh(pendulum.x/1.22))
	bones.drape_hem.rotation = deg_to_rad(.92*tanh((tail.x-.45*pendulum.x)/.92))

func swallow(elapsed: float) -> void:
	for i in 2:
		var id := "throat_high" if i==0 else "throat_low"
		var s := elapsed - .145*i
		var rise := smoothstep(.04,.20,s)*(1.-smoothstep(.22,.46,s))
		var fall := smoothstep(.22,.46,s)*(1.-smoothstep(.46,.71,s))
		var offset := rise*8.-fall*4.6
		bones[id].position = rest[id]-rest.head-Vector2(.21,1.)*offset
