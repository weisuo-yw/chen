extends Node2D

# The tavern positions the bottom centre of the 1212 x 1298 painting.
const ART := "res://assets/art/guests/courier/"
const ANCHOR := Vector2(606, 1298)
const BORDER := Vector2(24, 24)
const CANVAS := Vector2(1212, 1298) + 2.0 * BORDER
const SAMPLE := 1490. / ANCHOR.y # Twice the guest's height on a 1080p screen.
const SIDES := ["left","right"]
var room := SubViewport.new()
var figure := Node2D.new()
var skeleton := Skeleton2D.new()
var bones := {}
var rest := {}
var pieces := {}
var sheets := {}
var meta := {}
var light := ShaderMaterial.new()

# Brow and smile are independent of blinking. No head translation, scaling
# or face mesh interpolation. Only the irises travel inside the open eyes.
var mood := "calm"
var play := ""
var time := 0.0
var brow := 0.0
var smile := 0.0
var blink := -1.0
var shut_for := 0.0
var next_blink := 3.1
var glance_age := 10.0
var direction := 0.0
var gaze := 0.0
var exhale := 10.0
var savour := 0.0
var idle_time := 4.2
var shoulder_angle := Vector2.ZERO
var head_angle := Vector2.ZERO
var hair_swing := Vector2.ZERO
var hair_tip := Vector2.ZERO
var cloth_swing := [Vector2.ZERO,Vector2.ZERO]
var cloth_tip := [Vector2.ZERO,Vector2.ZERO]
var last_height := 0.0
var travel_time := 0.0
var pending := "calm"

static func picture(file: String) -> ImageTexture:
	var image := Image.load_from_file(ProjectSettings.globalize_path(file))
	image.fix_alpha_edges()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func joint(id: String, point: Vector2, parent := "") -> void:
	var b := Bone2D.new()
	b.name = id
	b.set_autocalculate_length_and_angle(false)
	b.length = 24
	var up: Node = skeleton if parent.is_empty() else bones[parent]
	b.position = point if parent.is_empty() else point - rest[parent]
	b.rest = b.transform
	up.add_child(b)
	bones[id] = b
	rest[id] = point

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	room.size = Vector2i((CANVAS * SAMPLE).ceil())
	room.transparent_bg = true
	room.disable_3d = true
	room.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(room)
	figure.position = BORDER * SAMPLE
	figure.scale = Vector2.ONE * SAMPLE
	figure.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	room.add_child(figure)
	figure.add_child(skeleton)
	light.shader = preload("res://code/puppet_light.gdshader")
	light.set_shader_parameter("rise",ANCHOR.y*.035*SAMPLE)
	light.set_shader_parameter("nib",3.4*SAMPLE)
	material = light

	meta = JSON.parse_string(FileAccess.get_file_as_string(ART+"meta.json"))
	for id in meta:
		sheets[id] = picture(ART+id+".png")
	joint("root", ANCHOR)
	joint("chest", Vector2(606,610), "root")
	joint("shoulder_left", Vector2(305,762), "chest")
	joint("shoulder_right", Vector2(912,762), "chest")
	joint("head", Vector2(606,610), "chest")
	joint("iris_left", Vector2(525,374), "head")
	joint("iris_right", Vector2(674,373), "head")
	joint("lock", Vector2(557,195), "head")
	joint("lock_tip", Vector2(592,252), "lock")
	joint("fold_left", Vector2(425,858), "chest")
	joint("end_left", Vector2(415,971), "fold_left")
	joint("fold_right", Vector2(735,744), "chest")
	joint("end_right", Vector2(745,908), "fold_right")
	skeleton.get_bone_count()

	mesh("torso", 14, cloth)
	for side in SIDES:
		mesh("scarf_"+side, 8, hanging.bind(side))
	mesh("strap", 14, cloth)
	mesh("head", 800, rigid.bind("head"))
	for side in SIDES:
		mesh("iris_"+side, 100, rigid.bind("iris_"+side))
		mesh("lash_"+side, 100, rigid.bind("head"))
	mesh("eyes", 400, rigid.bind("head"), "half")
	mesh("brows", 400, rigid.bind("head"), "brow_1")
	mesh("mouth", 400, rigid.bind("head"), "mouth_smile")
	mesh("curl", 5, hair)
	for id in ["iris_left","iris_right","lash_left","lash_right","eyes","brows","mouth"]:
		pieces[id].hide()

# Polygon2D weights are per vertex in the original painting's coordinate system.
func mesh(id: String, cell: int, weights: Callable, first := "") -> void:
	var key := id if first=="" else first
	var r: Array = meta[key]
	var start := Vector2(r[0],r[1])
	var size := Vector2(r[2],r[3])
	var cols := ceili(size.x/cell)
	var rows := ceili(size.y/cell)
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var faces := []
	var influences := {}
	for y in rows+1:
		for x in cols+1:
			var uv := size * Vector2(float(x)/cols, float(y)/rows)
			var p := start + uv
			var mix: Dictionary = weights.call(p)
			for b in mix:
				if mix[b]<=0.0:
					continue
				if not influences.has(b):
					var data := PackedFloat32Array()
					data.resize((cols+1)*(rows+1))
					influences[b] = data
				influences[b][verts.size()] = mix[b]
			if x<cols and y<rows:
				var a := verts.size()
				faces.append(PackedInt32Array([a,a+1,a+cols+2]))
				faces.append(PackedInt32Array([a,a+cols+2,a+cols+1]))
			verts.append(p)
			uvs.append(uv)
	var piece := Polygon2D.new()
	piece.name = id
	piece.polygon = verts
	piece.uv = uvs
	piece.polygons = faces
	piece.texture = sheets[key]
	figure.add_child(piece)
	piece.skeleton = piece.get_path_to(skeleton)
	for b in influences:
		piece.add_bone(skeleton.get_path_to(bones[b]),influences[b])
	pieces[id] = piece

func rigid(_p: Vector2, bone: String) -> Dictionary:
	return {bone:1.0}

func cloth(p: Vector2) -> Dictionary:
	var top := 1.0-smoothstep(830.,1292.,p.y)
	var neck := (1.0-smoothstep(576.,611.,p.y))*(1.0-smoothstep(52.,86.,absf(p.x-606.)))
	var arm := top * smoothstep(183.,374.,absf(p.x-606.)) * smoothstep(600.,745.,p.y)
	var side := "shoulder_left" if p.x<606 else "shoulder_right"
	return {"root":1.-top, "chest":top-arm-neck, "head":neck, side:arm}

func hanging(p: Vector2, side: String) -> Dictionary:
	# The left tail tucks under the leather. Free it as the strap recedes
	# towards the buckle, keeping the seam and the top folds fastened.
	var free := smoothstep(751.,905.,p.y)
	if side=="left":
		var from_leather := 399.5 + .635*(p.y-792.) - p.x
		free = smoothstep(847.,977.,p.y)*smoothstep(12.,62.,from_leather)
	var end := smoothstep(932.,1103.,p.y) if side=="left" else smoothstep(865.,1035.,p.y)
	var mix := cloth(p)
	for id in mix:
		mix[id] *= 1.-free
	mix["fold_"+side] = free*(1.-end)
	mix["end_"+side] = free*end
	return mix

func hair(p: Vector2) -> Dictionary:
	var free := smoothstep(197.,258.,p.y)*smoothstep(540.,578.,p.x)
	var tip := smoothstep(236.,293.,p.y)
	return {"head":1.-free, "lock":free*(1.-tip), "lock_tip":free*tip}

func plate(id: String, frame: String) -> void:
	pieces[id].visible = not frame.is_empty()
	if not frame.is_empty():
		pieces[id].texture = sheets[frame]

func _draw() -> void:
	draw_texture_rect(room.get_texture(), Rect2(-ANCHOR-BORDER,Vector2(room.size)/SAMPLE), false)

func feel(what: String, hold := 0.) -> void:
	if play=="arrive":
		pending = what
		return
	mood = what
	glance_age = 10.0
	idle_time = 4.8
	if what=="smile":
		savour = hold
		exhale = 0.
		close_eyes(hold)
	elif what=="brow":
		exhale = 10.
		close_eyes(.045)
	else:
		exhale = 10.
		if smile>.05:
			close_eyes(.08)

func close_eyes(wait := .043) -> void:
	blink = 0.
	shut_for = maxf(wait,.043)
	next_blink = randf_range(3.2,5.6)

func look(way: float) -> void:
	if play!="":
		return
	if mood!="calm":
		feel("calm")
	direction = signf(way)
	glance_age = -maxf(smile*.31,brow*.23)
	next_blink = maxf(next_blink, 2.2)
	idle_time = randf_range(5.6,8.2)

func appear() -> void:
	# A return visit starts from rest, even if the last one was cut short.
	time = 0.
	last_height = 0.
	head_angle = Vector2.ZERO
	shoulder_angle = Vector2.ZERO
	hair_swing = Vector2.ZERO
	hair_tip = Vector2.ZERO
	cloth_swing.fill(Vector2.ZERO)
	cloth_tip.fill(Vector2.ZERO)
	gaze = 0.
	pending = "calm"
	mood = "calm"
	play = "arrive"
	travel_time = 0.
	brow = 0.
	smile = 0.
	exhale = 10.
	glance_age = 10.
	close_eyes(1.28)

func vanish() -> void:
	play = "leave"
	travel_time = 0.
	glance_age = 10.
	close_eyes(5.)

func follow_thread(arrive: Node) -> void:
	light.set_shader_parameter("ring",arrive.edge())
	light.set_shader_parameter("seat",arrive.seat)

# Integrate the springs at most 1/120 s at a time, even at low frame rates.
static func spring(state: Vector2, goal: float, rate: float, damping: float, dt: float) -> Vector2:
	state.y += ((goal-state.x)*rate*rate - state.y*2.*rate*damping)*dt
	state.x += state.y*dt
	return state

func step(dt: float) -> void:
	if dt<=0.:
		return
	var n := maxi(1,ceili(dt*120. - .00001))
	for i in n:
		advance(dt/n)
	dress()

func advance(dt: float) -> void:
	time += dt
	travel_time += dt
	if play=="arrive" and travel_time>=1.98:
		play = ""
		feel(pending,.55 if pending=="smile" else 0.)
	if play=="":
		idle_time -= dt
		next_blink -= dt
		if next_blink<=0.:
			close_eyes()
		if idle_time<=0. and mood=="calm" and blink<0.:
			look(-1. if randf()<.5 else 1.)
	var previous := glance_age
	glance_age += dt
	if previous<1.30 and glance_age>=1.30:
		close_eyes()
	if blink>=0.:
		blink += dt
		if blink>.185+shut_for:
			blink = -1.
	exhale += dt
	var lifting := mood=="brow" and smile<=0.
	brow = move_toward(brow,1. if lifting else 0.,dt/(.255 if lifting else .23))
	var relieved := mood=="smile" and exhale>savour+.015 and brow<=0.
	smile = move_toward(smile,1. if relieved else 0.,dt/(.36 if relieved else .31))
	var wanting := direction * smoothstep(.01,.123,glance_age)*(1.-smoothstep(1.31,1.42,glance_age))
	gaze = move_toward(gaze,6.65*wanting,dt*106.)

	# Eye, neck pivot, then shoulders. The head's local origin stays at the collar.
	var glance := direction * smoothstep(.145,.414,glance_age)*(1.-smoothstep(1.445,1.78,glance_age))
	var reaction := smoothstep(.02,.36,brow)*1.88 - smoothstep(.0,.7,smile)*1.52
	var relax := smoothstep(.11,.44,exhale)*(1.-smoothstep(savour+.05,savour+.63,exhale))
	var goal := glance*2.10 + reaction - .64*relax
	if play=="leave":
		goal = -1.9
	head_angle = spring(head_angle,goal,14.,.78,dt)
	shoulder_angle = spring(shoulder_angle,head_angle.x*.27,8.7,.77,dt)
	var phase := fposmod(time,4.8)/4.8
	var breath := .5-.5*cos(PI*phase/.39) if phase<.39 else .5+.5*cos(PI*(phase-.39)/.61)
	var release := smoothstep(savour*.85,savour+.46,exhale)*(1.-smoothstep(savour+.54,savour+1.96,exhale))
	var height := -6.3*breath - 5.5*relax + 5.3*release
	var velocity := (height-last_height)/dt
	last_height = height
	bones.chest.position = rest.chest-rest.root + Vector2(0,height)
	bones.chest.rotation = deg_to_rad(shoulder_angle.x)
	bones.head.rotation = deg_to_rad(head_angle.x-shoulder_angle.x)
	var rise := breath+relax*.88-release*1.08
	for i in 2:
		var side: String = SIDES[i]
		var way := float(2*i-1)
		var arm := "shoulder_"+side
		bones[arm].position = rest[arm]-rest.chest + Vector2(way*2.8,-3.5)*rise
		var eye := "iris_"+side
		bones[eye].position = rest[eye]-rest.head + Vector2(gaze,0)
		# A heavier, shorter swing at the trapped end. The free fringe
		# carries on after its first fold has come to rest.
		var drive := -shoulder_angle.x - .68*shoulder_angle.y + way*.052*velocity
		drive *= .78 if i==0 else 1.12
		var sweep := spring(cloth_swing[i],drive,9.1 if i==0 else 7.9,.40,dt)
		var tip := spring(cloth_tip[i],sweep.x,12. if i==0 else 10.,.54,dt)
		cloth_swing[i] = sweep
		cloth_tip[i] = tip
		bones["fold_"+side].rotation = deg_to_rad(1.85*tanh(sweep.x/1.85))
		bones["end_"+side].rotation = deg_to_rad(1.4*tanh((tip.x-.44*sweep.x)/1.4))
	# The root of the lock is fully attached. Velocity drives a short follow-through.
	hair_swing = spring(hair_swing,.43*head_angle.y+.04*velocity,15.,.38,dt)
	hair_tip = spring(hair_tip,hair_swing.x,17.,.45,dt)
	bones.lock.rotation = deg_to_rad(3.8*tanh(hair_swing.x/3.8))
	bones.lock_tip.rotation = deg_to_rad(3.0*tanh((hair_tip.x-.52*hair_swing.x)/3.))

func dress() -> void:
	var eyelid := ""
	if blink>=.024 and blink<.137+shut_for:
		eyelid = "blink" if blink>=.059 and blink<.059+shut_for else "half"
	var smiling := "" if smile<.133 else ("smile_1" if smile<.41 else ("smile_2" if smile<.78 else "smile"))
	var asking := "" if brow<.22 else ("brow_1" if brow<.68 else "brow_2")
	var expression := asking if smiling=="" else smiling
	plate("brows",asking)
	plate("mouth","" if expression=="" else "mouth_"+expression)
	if smiling!="" and eyelid=="":
		eyelid = "eyes_"+smiling
	plate("eyes",eyelid)
	for side in SIDES:
		var looking := absf(gaze)>.001 and eyelid==""
		pieces["iris_"+side].visible = looking
		pieces["lash_"+side].visible = looking
