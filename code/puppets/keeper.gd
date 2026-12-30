extends "res://code/puppets/portrait.gd"

var key_angle := Vector2.ZERO
var tie := Vector2.ZERO
var hair := Vector2.ZERO
var lock := Vector2.ZERO
var point := Vector2.ZERO

func _init() -> void:
	art = "keeper"
	eye_shader = preload("res://code/puppets/keeper_eyes.gdshader")

func reset_parts() -> void:
	key_angle = Vector2.ZERO
	tie = Vector2.ZERO
	hair = Vector2.ZERO
	lock = Vector2.ZERO
	point = Vector2.ZERO

func build() -> void:
	joint("root", ANCHOR)
	joint("chest", Vector2(601,583), "root")
	joint("shoulder_left", Vector2(367,735), "chest")
	joint("shoulder_right", Vector2(933,707), "chest")
	joint("head", rest.chest, "chest")
	joint("ribbon", Vector2(751,510), "head")
	joint("tail", Vector2(778,559), "ribbon")
	joint("lock", Vector2(697,247), "head")
	joint("lock_tip", Vector2(716,303), "lock")
	joint("key", Vector2(389,921), "shoulder_left")
	skeleton.get_bone_count()
	mesh("ponytail", 5, tail_weights)
	mesh("torso", 10, cloth)
	mesh("key_shadow", 6, metal)
	mesh("key", 5, metal)
	mesh("leather_tab", 10, cloth)
	mesh("head", 800, rigid.bind("head"))
	mesh("hair",800,rigid.bind("head"))
	expressions()
	mesh("forelock",4,lock_weights)

func cloth(p: Vector2) -> Dictionary:
	# Keep the high collar below the moving jaw; the chin shadow follows
	# the skull. The ledger and forearm at the bottom right stay planted.
	var rise := 1.-smoothstep(930.,1294.,p.y)
	var book := smoothstep(560.,717.,p.x)*smoothstep(840.,1024.,p.y)
	rise *= 1.-book
	var neck := (1.-smoothstep(521.,570.,p.y))*(1.-smoothstep(124.,155.,absf(p.x-602.)))
	var left := (1.-smoothstep(444.,555.,p.x))*smoothstep(562.,645.,p.y)*(1.-smoothstep(968.,1225.,p.y))
	var right := smoothstep(734.,943.,p.x)*smoothstep(553.,681.,p.y)
	var upper := rise*(1.-neck)
	return {"root":1.-rise,"chest":upper*(1.-left-right),"head":rise*neck,
		"shoulder_left":upper*left,"shoulder_right":upper*right}

func metal(p: Vector2) -> Dictionary:
	# The ring stays in the leather and the rigid key pivots on its hook.
	var t := smoothstep(912.,932.,p.y)
	return {"shoulder_left":1.-t,"key":t}

func lock_weights(p: Vector2) -> Dictionary:
	var free := smoothstep(258.,317.,p.y)
	var tip := smoothstep(304.,343.,p.y)
	return {"head":1.-free,"lock":free*(1.-tip),"lock_tip":free*tip}

func tail_weights(p: Vector2) -> Dictionary:
	var free := smoothstep(518.,579.,p.y)
	var tip := smoothstep(548.,615.,p.y)
	var collar := (1.-smoothstep(745.,773.,p.x))*smoothstep(529.,568.,p.y)
	return {"head":(1.-free)*(1.-collar),"ribbon":free*(1.-tip)*(1.-collar),
		"tail":free*tip*(1.-collar),"chest":collar}

func pose(dt: float, glance: float, breath: float, relax: float, release: float) -> void:
	var goal := glance*1.91 - smoothstep(.03,.87,brow)*1.66 + smoothstep(.0,.86,smile)*1.09
	goal -= .32*relax
	if play=="leave":
		goal = -1.4
	head_angle = spring(head_angle,goal,13.1,.83,dt)
	shoulder_angle = spring(shoulder_angle,head_angle.x*.20,8.3,.79,dt)
	var height := -4.85*breath-3.3*relax+3.5*release
	var rise := breath+relax*.91-release
	var speed := breathe(dt,height,rise,Vector2(1.9,-2.2))

	# The weight of the key resists a turn and settles at the strap.
	var drive := -.82*shoulder_angle.y-.064*speed-shoulder_angle.x
	key_angle = spring(key_angle, drive*1.35, 8.5,.51,dt)
	bones.key.rotation = deg_to_rad(2.25*tanh(key_angle.x/2.25))
	# The tie stays on the nape. The heavy tail lags the short lock.
	tie = spring(tie, -.52*head_angle.x-.29*head_angle.y-.052*speed,10.2,.51,dt)
	hair = spring(hair,tie.x,11.9,.47,dt)
	bones.ribbon.rotation = deg_to_rad(2.7*tanh(tie.x/2.7))
	bones.tail.rotation = deg_to_rad(2.2*tanh((hair.x-.38*tie.x)/2.2))
	lock = spring(lock,.24*head_angle.y+.033*speed,15.5,.46,dt)
	point = spring(point,lock.x,18.,.44,dt)
	bones.lock.rotation = deg_to_rad(1.7*tanh(lock.x/1.7))
	bones.lock_tip.rotation = deg_to_rad(1.35*tanh((point.x-.44*lock.x)/1.35))
