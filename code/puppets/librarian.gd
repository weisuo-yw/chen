extends "res://code/puppets/portrait.gd"

const TAGS := ["red","green","gold"]
var beard_swing := Vector2.ZERO
var beard_curl := Vector2.ZERO
var plume := Vector2.ZERO
var silk := [Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]

func _init() -> void:
	art = "librarian"
	eye_shader = preload("res://code/puppets/librarian_eyes.gdshader")
	glance_hold = 1.36
	tilt_curve = Vector4(.20,.62,1.48,1.97)

func reset_parts() -> void:
	beard_swing = Vector2.ZERO
	beard_curl = Vector2.ZERO
	plume = Vector2.ZERO
	silk.fill(Vector2.ZERO)

func build() -> void:
	joint("root",ANCHOR)
	joint("chest",Vector2(602,601),"root")
	joint("shoulder_left",Vector2(280,712),"chest")
	joint("shoulder_right",Vector2(970,696),"chest")
	joint("head",Vector2(602,601),"chest")
	joint("beard_root",Vector2(599,584),"head")
	joint("beard_tip",Vector2(610,697),"beard_root")
	joint("nib",Vector2(309,204),"head")
	joint("red",Vector2(826,1082),"chest")
	joint("green",Vector2(856,1080),"chest")
	joint("gold",Vector2(888,1086),"chest")
	skeleton.get_bone_count()

	mesh("torso",12,cloth)
	mesh("contact",4,shade)
	for tag in ["red","gold","green"]:
		mesh("ribbon_"+tag,4,ribbon.bind(tag))
	mesh("head",800,rigid.bind("head"))
	for side in SIDES:
		mesh("hair_"+side,800,rigid.bind("head"))
	mesh("quill",5,quill)
	mesh("beard",7,beard)
	expressions()

func cloth(p: Vector2) -> Dictionary:
	# Bind the neck and the hidden chin shadow to the skull. The lapel and
	# pouch follow the chest, without bending the rectangular leather flap.
	var dx := absf(p.x-602.)
	var up := 1.-smoothstep(1100.,1295.,p.y)
	var neck := (1.-smoothstep(552.,661.,p.y))*(1.-smoothstep(297.,385.,dx))
	var arm := smoothstep(247.,386.,dx)*(1.-smoothstep(796.,880.,p.y))*(1.-neck)
	var side := "shoulder_left" if p.x<602. else "shoulder_right"
	return {"root":1.-up, "chest":up-neck-arm, "head":neck, side:arm}

func beard(p: Vector2) -> Dictionary:
	var free := smoothstep(582.,689.,p.y)
	var tip := smoothstep(684.,786.,p.y)
	return {"head":1.-free,"beard_root":free*(1.-tip),"beard_tip":free*tip}

func quill(p: Vector2) -> Dictionary:
	# Only the protruding plume clears the hair. Lock the ink seam under
	# the ear and all along the shaft where it lies over the white curls.
	var free := 1.-smoothstep(218.,274.,p.x)
	return {"head":1.-free,"nib":free}

func ribbon(p: Vector2, tag: String) -> Dictionary:
	var free := smoothstep(1096.,1143.,p.y)
	return {"chest":1.-free, tag:free}

func shade(p: Vector2) -> Dictionary:
	var free := smoothstep(1096.,1143.,p.y)
	var red := 1.-smoothstep(836.,846.,p.x)
	var gold := smoothstep(867.,877.,p.x)
	return {"chest":1.-free,"green":free*(1.-red-gold),"red":free*red,"gold":free*gold}

func pose(dt: float, glance: float, breath: float, relax: float, release: float) -> void:
	var goal := glance*1.92 + smoothstep(.04,.88,brow)*1.07 - smoothstep(.0,.86,smile)*1.21
	goal += .32*relax
	if play=="leave":
		goal = -1.4
	head_angle = spring(head_angle,goal,12.6,.87,dt)
	shoulder_angle = spring(shoulder_angle,head_angle.x*.23,8.1,.82,dt)
	var height := -4.4*breath-2.8*relax+3.6*release
	var rise := breath+relax*.91-release
	var speed := breathe(dt,height,rise,Vector2(1.6,-1.9))

	# The large white locks stay rooted under the jaw. Their tips settle a
	# little later, without transferring any flex into the moustache.
	var drag := -.73*head_angle.x-.109*head_angle.y+.033*speed
	beard_swing = spring(beard_swing,drag,9.4,.69,dt)
	beard_curl = spring(beard_curl,beard_swing.x,10.6,.57,dt)
	bones.beard_root.rotation_degrees = 2.15*tanh(beard_swing.x/2.15)
	bones.beard_tip.rotation_degrees = 1.65*tanh((beard_curl.x-.55*beard_swing.x)/1.65)
	# Only the feather vane, beyond the contact with the hair, is free.
	plume = spring(plume,-head_angle.y*.29+.048*speed,15.1,.44,dt)
	bones.nib.rotation_degrees = 2.8*tanh(plume.x/2.8)
	# Drape the three bookmarks from one pouch. Slightly different lengths
	# produce a small lead or lag without pulling their common seam apart.
	var drive := -.91*shoulder_angle.x-.62*shoulder_angle.y+.062*speed
	for i in TAGS.size():
		silk[i] = spring(silk[i],drive,[10.5,9.25,11.6][i],[.57,.49,.59][i],dt)
		bones[TAGS[i]].rotation_degrees = 1.92*tanh(silk[i].x/1.92)
