extends Node2D

# Coordinates in the 1212 x 1298 painting. The node's origin is between the feet.
const ANCHOR := Vector2(606, 1298)
const BORDER := Vector2(24, 24)
const CANVAS := Vector2(1212, 1298) + 2.0 * BORDER
const SAMPLE := 2.0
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
var gaze_material := ShaderMaterial.new()
var exposures: Array[String] = []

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
var last_height := 0.0
var travel_time := 0.0
var pending := "calm"

# All five characters use the same canvas and the tavern's reveal shader.
# Subclasses provide the joints, draw order, and individual spring responses.
var art: String
var eye_shader: Shader
var breath_period := 4.8
var first_look := 4.8
var first_blink := 3.9
var glance_hold := 1.30
var tilt_curve := Vector4(.16,.47,1.46,1.87)
var brow_time := Vector2(.28,.25)
var pending_hold := 0.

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
	room.size = Vector2i(CANVAS * SAMPLE)
	room.transparent_bg = true
	room.disable_3d = true
	room.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(room)
	figure.position = BORDER * SAMPLE
	figure.scale = Vector2.ONE * SAMPLE
	# Supersample silhouettes before filtering the assembled figure. Nearest
	# texels keep shared ink boundaries from losing alpha across two draws.
	figure.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	room.add_child(figure)
	figure.add_child(skeleton)
	light.shader = preload("res://code/puppet_light.gdshader")
	light.set_shader_parameter("supersampled",true)
	light.set_shader_parameter("rise",ANCHOR.y*.035*SAMPLE)
	light.set_shader_parameter("nib",3.4*SAMPLE)
	material = light

	var folder := "res://assets/art/guests/"+art+"/"
	meta = JSON.parse_string(FileAccess.get_file_as_string(folder+"meta.json"))
	for id in meta:
		var image := Image.load_from_file(ProjectSettings.globalize_path(folder+id+".png"))
		# Preserve the low-alpha contact shadows in the exported layers.
		sheets[id] = ImageTexture.create_from_image(image)
	build()
	gaze_material.shader = eye_shader
	gaze_material.set_shader_parameter("eye_texture",sheets.head)
	gaze_material.set_shader_parameter("origin",Vector2(meta.head[0],meta.head[1]))
	pieces.head.material = gaze_material
	dress()

func build() -> void:
	pass

func expressions() -> void:
	for id in meta:
		if id in ["half","blink"] or id.begins_with("brow_") or id.begins_with("mouth_") or id.begins_with("eyes_"):
			mesh(id,800,rigid.bind("head"))
			exposures.append(id)
			pieces[id].hide()

# Polygon2D weights are per vertex in the original painting's coordinate system.
func mesh(id: String, cell: int, weights: Callable) -> void:
	var r: Array = meta[id]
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
	piece.texture = sheets[id]
	figure.add_child(piece)
	piece.skeleton = piece.get_path_to(skeleton)
	for b in influences:
		piece.add_bone(skeleton.get_path_to(bones[b]),influences[b])
	pieces[id] = piece

func rigid(_p: Vector2, bone: String) -> Dictionary:
	return {bone:1.0}

func _draw() -> void:
	draw_texture_rect(room.get_texture(), Rect2(-ANCHOR-BORDER,CANVAS), false)

func follow_thread(arrive: Node) -> void:
	light.set_shader_parameter("ring",arrive.edge())
	light.set_shader_parameter("seat",arrive.seat)

func feel(what: String, hold := 0.) -> void:
	if play=="arrive":
		pending = what
		pending_hold = hold
		return
	mood = what
	glance_age = 10.0
	idle_time = first_look
	if what=="smile":
		savour = hold
		exhale = 0.
		if art=="student_a":
			close_eyes(.16)
		else:
			blink = -1.
		next_blink = 4.5
	elif what=="brow":
		exhale = 10.
		next_blink = 3.7
	else:
		exhale = 10.
		next_blink = first_blink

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

func reset_parts() -> void:
	pass

func appear() -> void:
	# A chapter jump can interrupt any expression or an unfinished turn.
	for bone in bones.values():
		bone.transform = bone.rest
	reset_parts()
	head_angle = Vector2.ZERO
	shoulder_angle = Vector2.ZERO
	last_height = 0.
	time = 0.
	direction = 0.
	gaze = 0.
	savour = 0.
	pending_hold = 0.
	pending = "calm"
	mood = "calm"
	play = "arrive"
	travel_time = 0.
	brow = 0.
	smile = 0.
	exhale = 10.
	glance_age = 10.
	close_eyes(1.14 if art=="student_b" else 1.28)
	dress()

func vanish() -> void:
	play = "leave"
	travel_time = 0.
	glance_age = 10.
	close_eyes(5.)

# One damped angular degree of freedom. Fixed maximum integration step
# keeps timing and overlap consistent between the preview and the recording.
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
		feel(pending,pending_hold)
	if play=="" and mood!="smile":
		idle_time -= dt
		next_blink -= dt
		if next_blink<=0.:
			close_eyes()
		if idle_time<=0. and mood=="calm" and blink<0.:
			look(-1. if randf()<.5 else 1.)
	var previous := glance_age
	glance_age += dt
	if previous<glance_hold and glance_age>=glance_hold:
		close_eyes(.063)
	if blink>=0.:
		blink += dt
		if blink>.185+shut_for:
			blink = -1.
	exhale += dt
	var lifting := mood=="brow" and smile<=0.
	brow = move_toward(brow,1. if lifting else 0.,dt/(brow_time.x if lifting else brow_time.y))
	var relieved := mood=="smile" and exhale>savour and brow<=0.
	smile = move_toward(smile,1. if relieved else 0.,dt/(.36 if relieved else .34))
	var wanting := direction*smoothstep(.01,.138,glance_age)*(1.-smoothstep(glance_hold+.01,glance_hold+.14,glance_age))
	gaze = move_toward(gaze,wanting,dt*14.)
	var glance := direction*smoothstep(tilt_curve.x,tilt_curve.y,glance_age)*(1.-smoothstep(tilt_curve.z,tilt_curve.w,glance_age))
	var relax := smoothstep(.04,.33,exhale)*(1.-smoothstep(savour+.04,savour+.69,exhale))
	var release := smoothstep(savour*.88,savour+.63,exhale)*(1.-smoothstep(savour+.79,savour+2.12,exhale))
	var phase := fposmod(time,breath_period)/breath_period
	var breath := .5-.5*cos(PI*phase/.41) if phase<.41 else .5+.5*cos(PI*(phase-.41)/.59)
	pose(dt,glance,breath,relax,release)

func pose(_dt: float, _glance: float, _breath: float, _relax: float, _release: float) -> void:
	pass

func breathe(dt: float, height: float, rise: float, motion: Vector2) -> float:
	var speed := (height-last_height)/dt
	last_height = height
	bones.chest.position = rest.chest-rest.root+Vector2(0,height)
	bones.chest.rotation = deg_to_rad(shoulder_angle.x)
	bones.head.rotation = deg_to_rad(head_angle.x-shoulder_angle.x)
	for i in 2:
		var arm: String = "shoulder_"+SIDES[i]
		bones[arm].position = rest[arm]-rest.chest+Vector2((2*i-1)*motion.x,motion.y)*rise
	return speed

func dress() -> void:
	var eye := ""
	if blink>=.024 and blink<.137+shut_for:
		eye = "blink" if blink>=.059 and blink<.059+shut_for else "half"
	var happy := "" if smile<.12 else ("smile_1" if smile<.43 else ("smile_2" if smile<.78 else "smile"))
	var asking := "" if brow<.22 else ("brow_1" if brow<.68 else "brow_2")
	var mouth := asking if happy=="" else happy
	if happy!="" and eye=="":
		eye = "eyes_"+happy
	for id in exposures:
		pieces[id].visible = id==eye or id==asking or id=="mouth_"+mouth
	gaze_material.set_shader_parameter("gaze",gaze if eye=="" and asking=="" else 0.)
