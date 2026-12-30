extends "res://code/puppets/portrait.gd"

var beard := Vector2.ZERO
var braids := [Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]
var ends := [Vector2.ZERO,Vector2.ZERO,Vector2.ZERO]

func _init() -> void:
	art = "smith"
	eye_shader = preload("res://code/puppets/smith_eyes.gdshader")

func reset_parts() -> void:
	beard = Vector2.ZERO
	braids.fill(Vector2.ZERO)
	ends.fill(Vector2.ZERO)

func build() -> void:
	joint("root", ANCHOR)
	joint("chest", Vector2(623,587), "root")
	joint("shoulder_left", Vector2(336,633), "chest")
	joint("shoulder_right", Vector2(933,707), "chest")
	joint("head", rest.chest, "chest")
	joint("beard", Vector2(632,556), "head")
	for side in ["left","center","right"]:
		var x := 509. if side=="left" else (650. if side=="center" else 789.)
		joint("braid_"+side, Vector2(x,711), "beard")
		joint("end_"+side, Vector2(x,892), "braid_"+side)
	skeleton.get_bone_count()
	mesh("torso", 11, cloth)
	mesh("head", 800, rigid.bind("head"))
	mesh("hair",800,rigid.bind("head"))
	mesh("beard", 8, beard_weights)
	for side in ["left","right","center"]:
		var braid := "braid_"+str(side)
		mesh(braid+"_shadow", 8, braid_weights.bind(side))
		mesh(braid, 6, braid_weights.bind(side))
	expressions()

func cloth(p: Vector2) -> Dictionary:
	# Keep the handle attached to the left shoulder as one rigid piece.
	var rise := 1.-smoothstep(778.,1296.,p.y)
	var neck := (1.-smoothstep(508.,603.,p.y))*(1.-smoothstep(157.,203.,absf(p.x-623.)))
	var left := 1.-smoothstep(364.,473.,p.x)
	var right := smoothstep(769.,946.,p.x)
	var upper := rise*(1.-neck)
	return {"root":1.-rise,"chest":upper*(1.-left-right),"head":rise*neck,
		"shoulder_left":upper*left,"shoulder_right":upper*right}

func beard_weights(p: Vector2) -> Dictionary:
	# Keep the moustache and all smile exposures firmly on the skull.
	var free := smoothstep(565.,709.,p.y)
	return {"head":1.-free,"beard":free}

func braid_weights(p: Vector2, side: String) -> Dictionary:
	var braid := smoothstep(736.,821.,p.y)
	var tip := smoothstep(907.,1023.,p.y)
	var mix := beard_weights(p)
	mix.head *= 1.-braid
	mix.beard *= 1.-braid
	mix["braid_"+side] = braid*(1.-tip)
	mix["end_"+side] = braid*tip
	return mix

func pose(dt: float, glance: float, breath: float, relax: float, release: float) -> void:
	var goal := glance*1.94 + smoothstep(.04,.88,brow)*1.68 - smoothstep(.0,.86,smile)*1.62
	goal += .42*relax
	if play=="leave":
		goal = -1.4
	head_angle = spring(head_angle,goal,12.4,.77,dt)
	shoulder_angle = spring(shoulder_angle,head_angle.x*.225,8.3,.79,dt)
	# A short second lift of the shoulders opens into the broad laugh.
	var laugh := smoothstep(.58,.78,exhale)*(1.-smoothstep(.79,1.19,exhale))
	var height := -6.4*breath-4.0*relax+4.25*release-4.6*laugh
	var rise := breath+relax*.91-release+.68*laugh
	var speed := breathe(dt,height,rise,Vector2(1.9,-2.2))

	# The middle plait is longest and settles last. The copper bands are
	# entirely rigid. Only the locks below them receive tip rotation.
	var drive := -head_angle.x-.21*head_angle.y
	beard = spring(beard,drive*.39,9.4,.68,dt)
	bones.beard.rotation = deg_to_rad(1.37*tanh(beard.x/1.37))
	for i in 3:
		var side: String = ["left","center","right"][i]
		var way := float(i-1)
		var force := drive*.77 + .066*way*speed
		var weight := spring(braids[i],force,7.95+absf(way)*1.65+way*.38,.48,dt)
		var tip := spring(ends[i],weight.x,10.2+way*.65,.50,dt)
		braids[i] = weight
		ends[i] = tip
		bones["braid_"+side].rotation = deg_to_rad(2.4*tanh(weight.x/2.4))
		bones["end_"+side].rotation = deg_to_rad(1.72*tanh((tip.x-.5*weight.x)/1.72))
