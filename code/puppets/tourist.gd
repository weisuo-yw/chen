extends Node2D

# The goblin tourist as a jointed cut-out, made like Astarion: painted pieces on a 2D skeleton.
# Positions are in the pixels of the 1212x1298 drawing; the origin is the middle of its lower edge.
const ART := "res://assets/art/guests/tourist/"
var glance := Vector4.ZERO # where the head goes once the eyes are there
var glance_delay := 0.
const SIZE := Vector2(1212,1298)
const SHUT := .06   # seconds for the lids to close, stay closed and open again
const DARK := .035
const OPEN := .13
# He is put together in a room of his own, at twice the size he has on a 1080 screen, and shown as one
# picture. A CanvasGroup would do, but in the Compatibility renderer it keeps only four steps of
# transparency, and then his whole outline comes out jagged.
const FINE := 1490./1298.
const ROOM := Rect2(-666,-1358,1332,1398)
var room := SubViewport.new()
var figure := Node2D.new()
var skeleton := Skeleton2D.new()
var bones := {}
var rest := {}
var pieces := {}
var film := {}
var meta := {}
var light := ShaderMaterial.new()

var t := 0.
var mood := "calm"   # calm, brow or smile
var worn := "calm"   # the eyes now on the face; they change behind a blink
var brow := 0.
var mouth := {"brow":0.,"smile":0.}
var blink := -1.
var hold := 0.       # keeps the eyes shut a little longer
var asleep := false  # keeps them shut until the gold has done its work
var open := OPEN
var next_blink := 2.
var gaze := Vector2.ZERO

# What he is doing: x looks aside, y up, z tilts, w shifts his weight. In degrees.
var act := Vector4.ZERO
var peek := Vector2.ZERO
var act_left := 3.
var busy := false
var last := ""
var head := {"at":Vector3.ZERO,"v":Vector3.ZERO,"lead":Vector3.ZERO}
var torso := {"at":Vector3.ZERO,"v":Vector3.ZERO,"lead":Vector3.ZERO}

# The crystal ball sets him down and fetches him again, see code/arrive.gd.
const WAKE := 1.36   # the gold is over his head and has gone out
const FACE := 1.98   # he has seen the ball, now he turns to the hostess
var play := ""       # arrive, leave or nothing
var since := 0.
var after := ""      # a mood asked for while he was still arriving
var ring := -9999.   # height of the gold thread in the drawing, and which way it runs
var wind := 0.
var airy := 0.       # how much the hair may float just now
var joy := -1.      # counts down to the little hop he gives when a drink is good
var lift := Vector2.ZERO # height off his feet, and its speed
var loose := {}      # name -> point trailing behind its anchor
var swing := {}      # name -> angle and speed of a hanging piece
var before := Vector2.INF
var pace := Vector2.ZERO

# name: tip, reach, stiffness, looseness
const LOCKS := {
	"tuft_left":[Vector2(478,78),74.,95.,.9],
	"tuft_mid":[Vector2(548,34),66.,85.,.9],
	"tuft_right":[Vector2(654,96),74.,105.,.9],
	"side_left":[Vector2(384,282),50.,130.,.45],
	"side_right":[Vector2(806,268),50.,130.,.45]}
# What hangs on his string of souvenirs, and how quickly it swings.
const CHARMS := {"shell":[Vector2(492,931),62.],"bell":[Vector2(601,1017),48.],"tower":[Vector2(713,949),40.]}
var ears := {"left":Vector2.ZERO,"right":Vector2.ZERO} # angle and speed, up is positive
var tips := {"left":Vector2.ZERO,"right":Vector2.ZERO}
var flick := {"left":0.,"right":0.}
var next_flick := 2.5

static func texture(file: String) -> ImageTexture:
	var image := Image.load_from_file(ProjectSettings.globalize_path(ART+file+".png"))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func bone(id: String, at: Vector2, parent := "") -> void:
	var b := Bone2D.new()
	b.name = id
	b.set_autocalculate_length_and_angle(false)
	b.set_length(20.)
	var up: Node = skeleton if parent=="" else bones[parent]
	b.position = at if parent=="" else at-rest[parent]
	b.rest = b.transform
	up.add_child(b)
	bones[id] = b
	rest[id] = at

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	room.transparent_bg = true
	room.disable_3d = true
	room.size = Vector2i((ROOM.size*FINE).ceil())
	room.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	add_child(room)
	figure.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	figure.scale = Vector2.ONE*FINE
	figure.position = -ROOM.position*FINE
	room.add_child(figure)
	light.shader = load("res://code/puppet_light.gdshader")
	light.set_shader_parameter("rise",SIZE.y*.035*FINE) # height of the hearth's rim light, in pixels of the room
	light.set_shader_parameter("nib",3.4*FINE)
	material = light
	meta = JSON.parse_string(FileAccess.get_file_as_string(ART+"meta.json"))
	skeleton.position = Vector2(-SIZE.x*.5,-SIZE.y)
	figure.add_child(skeleton)
	bone("root",Vector2(612,1298))
	bone("chest",Vector2(612,900),"root")
	bone("arm_left",Vector2(190,840),"chest")
	bone("arm_right",Vector2(1035,840),"chest")
	for id in CHARMS:
		bone(id,CHARMS[id][0],"chest")
		swing[id] = Vector2.ZERO
	bone("head",Vector2(612,655),"chest") # the root of the neck, down in the collar
	bone("iris_left",Vector2(530,364),"head")
	bone("iris_right",Vector2(695,364),"head")
	bone("ear_left",Vector2(412,405),"head")
	bone("ear_right",Vector2(808,405),"head")
	bone("tip_left",Vector2(250,340),"ear_left")
	bone("tip_right",Vector2(970,340),"ear_right")
	for id in LOCKS:
		bone(id,LOCKS[id][0],"head")
		loose[id] = {"p":Vector2.INF,"v":Vector2.ZERO}
	skeleton.get_bone_count() # settles the rest pose before the skins are bound
	piece("torso",22.,torso_weights)
	for id in ["shell","tower","bell"]:
		piece(id,60.,func(_p): return {id:1.})
	piece("ear_left",9.,ear_weights.bind("left"))
	piece("ear_right",9.,ear_weights.bind("right"))
	piece("head",60.,head_weights)
	piece("mouth",60.,head_weights,"mouth_brow")
	piece("brow",60.,head_weights,"brow")
	piece("eyes",8.,eye_weights,"eyes_calm")
	piece("hair",14.,hair_weights)
	for id in ["eyes_calm","eyes_smile","brow","mouth_brow","mouth_smile"]:
		# A strip of frames, cut apart so that mipmaps never mix two of them.
		film[id] = []
		var strip := Image.load_from_file(ProjectSettings.globalize_path(ART+id+".png"))
		for i in int(meta[id][4]):
			var frame := strip.get_region(Rect2i(i*int(meta[id][2]),0,int(meta[id][2]),int(meta[id][3])))
			frame.generate_mipmaps()
			film[id].append(ImageTexture.create_from_image(frame))
	film.eyes_brow = film.eyes_calm
	dress()

# One painted piece as a grid of points, each following a few bones.
func piece(id: String, cell: float, weights: Callable, source := "") -> void:
	var area: Array = meta[id if source=="" else source]
	var from := Vector2(area[0],area[1])
	var size := Vector2(area[2],area[3])
	var nx := maxi(1,ceili(size.x/cell))
	var ny := maxi(1,ceili(size.y/cell))
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var faces := []
	var pull := {}
	for y in ny+1:
		for x in nx+1:
			var uv := Vector2(size.x*x/nx,size.y*y/ny)
			points.append(from+uv)
			uvs.append(uv)
			var share: Dictionary = weights.call(from+uv)
			for who in share:
				if not pull.has(who):
					var empty := PackedFloat32Array()
					empty.resize((nx+1)*(ny+1))
					pull[who] = empty
				pull[who][points.size()-1] = share[who]
	for y in ny:
		for x in nx:
			var a := y*(nx+1)+x
			faces.append(PackedInt32Array([a,a+1,a+nx+2]))
			faces.append(PackedInt32Array([a,a+nx+2,a+nx+1]))
	var skin := Polygon2D.new()
	skin.name = id
	skin.polygon = points
	skin.uv = uvs
	skin.polygons = faces
	if source=="":
		skin.texture = texture(id)
	figure.add_child(skin)
	skin.position = skeleton.position
	skin.skeleton = skin.get_path_to(skeleton)
	for who in pull:
		skin.add_bone(skeleton.get_path_to(bones[who]),pull[who])
	pieces[id] = skin

static func bump(p: Vector2, at: Vector2, reach: Vector2) -> float:
	var d := ((p-at)/reach).length()
	return 1.-smoothstep(0.,1.,d)

func torso_weights(p: Vector2) -> Dictionary:
	var up := 1.-smoothstep(760.,1290.,p.y)
	var left := .8*bump(p,Vector2(150,820),Vector2(230,330))*up
	var right := .8*bump(p,Vector2(1065,820),Vector2(230,330))*up
	# The whole neck goes with the head and comes to rest inside the collar.
	var nod := .85*(1.-smoothstep(560.,655.,p.y))*(1.-smoothstep(97.,118.,absf(p.x-612.)))
	return {"root":1.-up,"chest":maxf(0.,up-left-right-nod),"arm_left":left,"arm_right":right,"head":nod}

func head_weights(_p: Vector2) -> Dictionary:
	return {"head":1.}

# The root of the ear is grown to the cheek and never leaves it; from there the ear bends out to its tip.
func ear_weights(p: Vector2, side: String) -> Dictionary:
	var out := absf(p.x-610.)
	var free := smoothstep(206.,330.,out)
	var far := smoothstep(290.,490.,out)
	return {"head":1.-free,"ear_"+side:free*(1.-far),"tip_"+side:free*far}

func eye_weights(p: Vector2) -> Dictionary:
	var left := .95*bump(p,Vector2(530,364),Vector2(68,54))
	var right := .95*bump(p,Vector2(695,364),Vector2(68,54))
	return {"head":1.-left-right,"iris_left":left,"iris_right":right}

func hair_weights(p: Vector2) -> Dictionary:
	var share := {}
	var sum := 0.
	for id in LOCKS:
		var w := bump(p,LOCKS[id][0],Vector2.ONE*LOCKS[id][1])
		if w>.001:
			share[id] = w
			sum += w
	if sum>.95:
		for id in share:
			share[id] *= .95/sum
		sum = .95
	share["head"] = 1.-sum
	return share

# ---- What the game asks for -------------------------------------------------

func feel(what: String, shut := 0.) -> void:
	glance_delay = 0.
	if play=="arrive":
		after = what
		return
	mood = what
	hold = shut
	close_eyes()
	busy = false
	act = Vector4.ZERO
	peek = Vector2.ZERO
	act_left = randf_range(3.5,5.5)
	if what=="smile":
		joy = shut+.12
	elif what=="brow":
		joy = -1.
		lift.y -= 34.

func close_eyes() -> void:
	if blink<0.:
		blink = 0.
	elif blink>SHUT+DARK: # already opening: close again from where the lids are
		blink = SHUT*(1.-(blink-SHUT-DARK)/open)
	next_blink = randf_range(3.,6.)

# Call this when the ball starts to spin its thread. He is there with closed eyes,
# still turning with the gold, and wakes when it has gone.
func appear() -> void:
	glance_delay = 0.
	play = "arrive"
	since = 0.
	after = "calm"
	mood = "calm"
	worn = "calm"
	brow = 0.
	mouth = {"brow":0.,"smile":0.}
	hold = 0.
	asleep = true
	blink = SHUT
	gaze = Vector2.ZERO
	peek = Vector2.ZERO
	busy = false
	act = Vector4.ZERO
	t = 4.8-1.05 # his first breath comes with the gold on his chest
	for one in [head,torso]:
		one.at = Vector3(9.,-7.,2.5) if one==head else Vector3(7.,0.,1.)
		one.lead = one.at
		one.v = Vector3.ZERO
	lift = Vector2(-9.,0.)
	before = Vector2.INF
	pace = Vector2.ZERO
	for id in loose:
		loose[id].p = Vector2.INF
		loose[id].v = Vector2.ZERO
	for id in swing:
		swing[id] = Vector2.ZERO

# And this when it comes to take him away: eyes shut, a small bow, gone.
func vanish() -> void:
	glance_delay = 0.
	play = "leave"
	since = 0.
	hold = 0.
	asleep = true
	close_eyes()
	busy = false
	act = Vector4.ZERO
	peek = Vector2.ZERO

# The gold thread as the scene has it now: how high it is on him, which way it runs.
func follow_thread(arrive: Node) -> void:
	var edge: Vector3 = arrive.edge()
	ring = (edge.z-position.y)/scale.y+SIZE.y
	var u: float = arrive.road
	wind = 0. if u<arrive.FLY or u>arrive.ALL else clampf((arrive.spot(u+.01)[0].x-arrive.spot(u-.01)[0].x)/60.,-1.,1.)
	light.set_shader_parameter("ring",edge)
	light.set_shader_parameter("seat",arrive.seat)

# ---- Movement ---------------------------------------------------------------

# He stands still and breathes. Now and then he does one clear thing, holds it, and comes back.
# A look to one side: the eyes go, the head comes after, a little, and the face stays as it was drawn.
func look(way: float) -> void:
	if play!="":
		return
	last = "aside"
	busy = true
	peek = Vector2(way*8.,-.4)
	glance = Vector4(way*6.,.4,way*.6,act.w)
	glance_delay = .12
	next_blink = maxf(next_blink,2.6)
	act_left = randf_range(1.7,2.4)

# He stands still and breathes. Now and then he does one clear thing, holds it, and comes back.
func decide(dt: float) -> void:
	if glance_delay>0.:
		glance_delay -= dt
		if glance_delay<=0.:
			act = glance
	act_left -= dt
	if act_left>0.:
		return
	if busy:
		busy = false
		act = Vector4.ZERO if last!="weight" else Vector4(0,0,0,act.w)
		peek = Vector2.ZERO
		if last=="aside":
			close_eyes()
		act_left = randf_range(3.2,6.)
		return
	var choices := ["aside","aside","glass","weight"]
	choices.erase(last)
	match choices.pick_random():
		"aside":
			look([-1.,1.].pick_random())
		"glass":
			last = "glass"
			busy = true
			act = Vector4(1.2,-4.,0.,act.w)
			peek = Vector2(.8,2.6)
			act_left = randf_range(1.1,1.7)
		"weight":
			last = "weight"
			busy = true
			act = Vector4(0,0,0,-.75 if act.w>=0. else .75)
			act_left = 1.2

# A weighted follow: slow off the mark, a slight overshoot, then rest.
static func follow(one: Dictionary, goal: Vector3, quick: float, firm: float, dt: float) -> void:
	one.lead += (goal-one.lead)*(1.-exp(-dt*quick*1.9))
	one.v += ((one.lead-one.at)*quick*quick-one.v*2.*firm*quick)*dt
	one.at += one.v*dt

func step(dt: float) -> void:
	if dt<=0.:
		return
	t += dt
	var goal := Vector3.ZERO
	if play=="":
		decide(dt)
	else:
		goal = travel(dt)
	faces_step(dt)
	var here := position/scale
	if before==Vector2.INF:
		before = here
	var speed := (here-before)/dt
	var push := ((speed-pace)/dt).limit_length(9000.)
	pace = speed
	before = here

	goal += Vector3(act.x,act.y,act.z)
	if mood=="brow":
		goal += Vector3(4.,2.6,1.6)
	elif mood=="smile":
		goal += Vector3(-3.,-1.6,-1.5)
	if hold>0.:
		goal.y -= 1.5
	# The head leads; the shoulders come along later and less.
	follow(head,goal,8.5 if play=="" else (6.2 if play=="arrive" else 9.),.80,dt)
	follow(torso,Vector3(0.,0.,act.w+goal.z*.15+goal.x*.07),5.2,.8,dt)
	# While the gold runs round him he hangs a finger's breadth above the floor.
	var up := -9. if play=="arrive" and since<1.22 or play=="leave" else 0.
	lift.y += ((up-lift.x)*64.-lift.y*9.6)*dt
	lift.x += lift.y*dt
	if joy>=0.:
		joy -= dt
		if joy<0. and play=="":
			lift.y -= 120.
			ears.left.y += 2.2
			ears.right.y += 2.2

	var phase := fposmod(t/4.8,1.)
	var breath := .5-.5*cos(PI*phase/.4) if phase<.4 else .5+.5*cos(PI*(phase-.4)/.6)
	# The head moves whole, as one drawing. It leans over from the root of the neck and the shoulders lean
	# along; it never slides sideways or up out of the collar, or the neck looks stretched.
	var shift := Vector2(head.at.x*.12,-head.at.y*(.35 if head.at.y>0. else 1.))
	var tilt: float = head.at.z+head.at.x*.2
	bones.root.rotation = deg_to_rad(torso.at.z)
	bones.root.position = rest.root+Vector2(0,lift.x)
	bones.chest.position = rest.chest-rest.root+Vector2(0,-6.*breath)
	bones.arm_left.position = rest.arm_left-rest.chest+Vector2(-1.5,-2.5*breath)*Vector2(breath,1.)
	bones.arm_right.position = rest.arm_right-rest.chest+Vector2(1.5,-2.5*breath)*Vector2(breath,1.)
	bones.head.position = rest.head-rest.chest+shift
	bones.head.rotation = deg_to_rad(tilt-torso.at.z)
	listen(dt)
	bones.iris_left.position = rest.iris_left-rest.head+gaze
	bones.iris_right.position = rest.iris_right-rest.head+gaze
	hang(dt,here,push)

# The way in and the way out. Gives back where his face wants to be.
func travel(dt: float) -> Vector3:
	var from := since
	since += dt
	if play=="leave":
		return Vector3(5.,-7.,2.)
	if from<WAKE and since>=WAKE:
		asleep = false
		open = .30
		peek = Vector2(-5.5,.8)
	if since>=FACE:
		play = ""
		act_left = randf_range(3.,4.5)
		peek = Vector2.ZERO
		if after=="calm":
			close_eyes()
		else:
			feel(after)
		return Vector3.ZERO
	# He turns with the thread and comes out of it facing the ball.
	var turn := smoothstep(.55,1.30,since)
	var chin := smoothstep(1.02,1.42,since)
	return Vector3(lerpf(9.,-6.5,turn),lerpf(-7.,.4,chin),lerpf(2.5,-1.,turn))

# How strongly the thread pulls at something this high up.
func gust(y: float) -> float:
	return exp(-pow((y-ring)/190.,2.)) if play!="" else 0.

# Tips of hair, frill and chain lag behind whatever carries them, then come to rest.
func hang(dt: float, here: Vector2, push: Vector2) -> void:
	var to_drawing: Transform2D = skeleton.global_transform.affine_inverse()
	airy = maxf(airy*exp(-dt*2.2),gust(230.))
	for id in loose:
		var stiff: float = LOCKS[id][2]
		var frame: Transform2D = to_drawing*bones.head.global_transform
		var home: Vector2 = rest[id]-rest.head
		var anchor: Vector2 = frame*home+here
		var one: Dictionary = loose[id]
		if one.p==Vector2.INF:
			one.p = anchor
		one.v += ((anchor-one.p)*stiff-one.v*sqrt(stiff)*.62)*dt
		one.v += Vector2(wind*2600.,-3400.)*gust(rest[id].y)*dt
		one.p += one.v*dt
		var lag: Vector2 = (one.p-anchor)*LOCKS[id][3]
		lag = lag/(1.+lag.length()/(13.+20.*airy))
		if id.begins_with("tuft"):
			lag += Vector2(1.5*sin(t*1.1+rest[id].x*.02),.6*sin(t*.8+1.)) # it stirs in the warm air
		bones[id].position = home+lag.rotated(-frame.get_rotation())
	for id in swing:
		var s: Vector2 = swing[id]
		# The string goes with his chest, and what hangs on it comes after.
		var kick: float = push.x/900.+gust(rest[id].y)*wind*1.6-torso.v.z*.11
		s.y += (-s.x*CHARMS[id][1]-s.y*2.6+kick)*dt
		s.x = clampf(s.x+s.y*dt,-.3,.3)
		swing[id] = s
		bones[id].rotation = .13*tanh(s.x/.13)-bones.root.rotation

# His ears say as much as his face: up when he wants something or likes it, back when he goes,
# and now and then one of them twitches.
func listen(dt: float) -> void:
	next_flick -= dt
	if next_flick<=0. and play=="":
		var one: String = ["left","right"].pick_random()
		flick[one] = .16
		next_flick = randf_range(3.5,8.)
	for side in ears:
		var way: float = 1. if side=="left" else -1.
		var goal: float = .02*sin(t*.9+way)+.10*brow+.13*mouth.smile-.035*float(blink>=0. and hold>0.)
		if play=="leave" or asleep:
			goal -= .12
		goal += way*head.at.x*.006 # the ear on the side he looks to goes up
		if flick[side]>0.:
			flick[side] -= dt
			goal += .24
		var e: Vector2 = ears[side]
		e.y += ((goal-e.x)*190.-e.y*15.+lift.y*.035*8.-head.v.z*way*.05)*dt
		e.x = clampf(e.x+e.y*dt,-.26,.30)
		ears[side] = e
		var tip: Vector2 = tips[side]
		tip.y += (-tip.x*120.-tip.y*9.-e.y*9.)*dt
		tip.x = clampf(tip.x+tip.y*dt,-.2,.2)
		tips[side] = tip
		bones["ear_"+side].rotation = e.x*way
		bones["tip_"+side].rotation = tip.x*way

func faces_step(dt: float) -> void:
	gaze = gaze.lerp(peek,1.-exp(-dt*26.)) # eyes go first
	next_blink -= dt
	if next_blink<=0. and blink<0.:
		blink = 0.
		next_blink = .32 if randf()<.12 else randf_range(3.,6.)
	if blink<0. and worn!=mood:
		blink = 0.
	if blink>=0.:
		if blink>=SHUT and blink<SHUT+DARK:
			worn = mood
			if hold>0.:
				hold -= dt
				blink -= dt
		blink += dt
		if blink>=SHUT and blink<SHUT+DARK:
			worn = mood
			if hold>0.:
				hold -= dt
				blink -= dt
		blink += dt
		if asleep:
			blink = minf(blink,SHUT)
		if blink>=SHUT+DARK+open:
			blink = -1.
			open = OPEN
	var ready := worn==mood
	brow = move_toward(brow,1. if mood=="brow" and ready else 0.,dt/.22)
	var other := "smile" if mood=="brow" else "brow"
	mouth[other] = move_toward(mouth[other],0.,dt/.14)
	if mood=="calm":
		mouth.brow = move_toward(mouth.brow,0.,dt/.3)
		mouth.smile = move_toward(mouth.smile,0.,dt/.32)
	elif mouth[other]<=0.:
		mouth[mood] = move_toward(mouth[mood],1.,dt/(.36 if mood=="smile" else .24))
	dress()

func dress() -> void:
	var lid := 0
	if blink>=0.:
		var down := 1.
		if blink<SHUT:
			down = smoothstep(-.35,1.,blink/SHUT)
		elif blink>SHUT+DARK:
			down = 1.-smoothstep(0.,1.15,(blink-SHUT-DARK)/open)
		lid = clampi(roundi(down*5.),0,5)
	pieces.eyes.texture = film["eyes_"+worn][lid]
	pieces.brow.texture = film.brow[roundi(smoothstep(0.,1.,brow)*16.)]
	var which := "smile" if mouth.smile>0. else "brow"
	pieces.mouth.texture = film["mouth_"+which][roundi(smoothstep(0.,1.,mouth[which])*16.)]

func _draw() -> void:
	draw_texture_rect(room.get_texture(),Rect2(ROOM.position,Vector2(room.size)/FINE),false)
