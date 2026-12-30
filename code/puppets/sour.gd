extends RefCounted

# Each row gives the three exposure times, then their reversal. The animation
# is timed from the instant the lip of the glass starts to come away.
const CUES := {
	"tourist": {
		"eyes": [.015,.126,.226,1.95,2.112,2.32],
		"mouth":[.046,.185,.302,1.66,1.796,2.18]},
	"astarion": {
		"mouth":[.044,.177,.338,2.39,2.56,2.73],
		"eyes": [.088,.232,.390,2.125,2.28,2.54],
		"nose": [.076,.246,.373,2.05,2.19,2.39]},
	"courier": {
		"eyes": [.015,.129,.216,1.86,2.01,2.23],
		"mouth":[.018,.145,.265,1.69,1.85,2.18]},
	"librarian": {
		"mouth":[.060,.207,.415,2.17,2.32,2.52],
		"eyes": [.113,.264,.467,2.01,2.20,2.44]},
	"guard": {
		"far_eye":[.005,.08,.158,1.97,2.163,2.51],
		"near_eye":[.005,.08,.158,1.97,2.163,2.51],
		"far_nose":[.037,.146,.246,1.44,1.63,1.90],
		"near_nose":[.037,.146,.246,1.44,1.63,1.90],
		"mouth":[.042,.184,.30,1.72,1.95,2.22]}
}
const LIP := {
	"tourist":Vector2(612,482), "astarion":Vector2(623,466),
	"courier":Vector2(613,494), "librarian":Vector2(598,495),
	"guard":Vector2(493,447)
}
const ANCHOR := Vector2(606,1298)
const TASTE := 1.28
const END := 5.2
const ART := "res://assets/art/guests/sour/"
var id: String
var actor
var bands := {}
var frames := {}
var levels := {}
var elapsed := -3.
var legacy := false

# Bind once, alongside the normal expressions. Only the guest who is
# tasting a wrong drink will have their idle movement interrupted.
static func bind_cast(puppets: Dictionary) -> Dictionary:
	var faces: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ART+"faces.json"))
	var cast := {}
	for who in faces:
		if puppets.has(who):
			cast[who] = new(puppets[who].doll,who,faces[who])
	return cast

func _init(p, who: String, data: Dictionary) -> void:
	actor = p
	id = who
	legacy = who in ["tourist","astarion"]
	for part in data:
		var r: Array = data[part]
		var pos := Vector2(r[0],r[1])
		var ext := Vector2(r[2],r[3])
		var path: String = ART+id+"/"+part+".png"
		var strip := Image.load_from_file(ProjectSettings.globalize_path(path))
		frames[part] = [null]
		for n in 3:
			var shot := strip.get_region(Rect2i(n*int(r[2]),0,int(r[2]),int(r[3])))
			shot.fix_alpha_edges()
			shot.generate_mipmaps()
			frames[part].append(ImageTexture.create_from_image(shot))
		var layer := Polygon2D.new()
		layer.name = "sour_"+part
		var rect := PackedVector2Array([Vector2.ZERO,Vector2(ext.x,0),ext,Vector2(0,ext.y)])
		var verts := PackedVector2Array()
		for pt in rect:
			verts.append(pos+pt)
		layer.polygon = verts
		layer.uv = rect
		layer.position = p.pieces.head.position
		layer.hide()
		p.figure.add_child(layer)
		layer.skeleton = layer.get_path_to(p.skeleton)
		layer.add_bone(p.skeleton.get_path_to(p.bones.head),PackedFloat32Array([1.,1.,1.,1.]))
		# Forelocks move separately. The white moustache is rigid to the head
		# at lip height, so the painted lip edge must cover that layer.
		var lock: String = {"tourist":"hair","astarion":"hair_front","courier":"curl"}.get(id,"")
		if lock!="":
			p.figure.move_child(layer,p.pieces[lock].get_index())
		bands[part] = layer
		levels[part] = 0

func start() -> void:
	elapsed = -TASTE
	# A guest can be looking away when the drink reaches the counter.
	# Let the ordinary springs settle before tilting the glass.
	if legacy:
		actor.glance_delay = 0.
		actor.act = Vector4.ZERO
		actor.busy = false
	else:
		actor.glance_age = 10.

func stop() -> void:
	# Turning around, returning to the menu and retrying may all cut the
	# performance short. Restore the joints not driven by the idle pose.
	expose(END)
	actor.next_blink = 3.4
	if legacy:
		actor.peek = Vector2.ZERO
		actor.bones.chest.rotation = 0.
		actor.act_left = 4.
	else:
		actor.idle_time = 4.
	if id=="tourist":
		actor.next_flick = 2.5
	if id=="guard":
		actor.swallow(END)

func glass_lip() -> Vector2:
	var to_canvas: Transform2D = actor.skeleton.global_transform.affine_inverse()*actor.bones.head.global_transform
	var at: Vector2 = to_canvas*(LIP[id]-actor.rest.head)
	return actor.transform*(at-ANCHOR)

# Use the actual glass and its actual rim. Its parent is the tavern, while
# the guest's drawing is in the 1920-wide hearth scene.
func lift(cup, front: Node2D, foot: Vector2, standing_size: float, time: float) -> float:
	var sip := smoothstep(.32,1.04,time)-smoothstep(1.286,1.93,time)
	var angle := beat(time,.845,1.188,1.279,1.57)
	var tilt := -.222*angle
	var size := lerpf(standing_size,.486*front.scale.x,sip)
	var stance := foot-Vector2(0,cup.foot*size)
	var contact: Vector2 = cup.cup.lip*Vector2(-47./88.*angle,-7./16.)
	var lip := front.transform*glass_lip()-contact.rotated(tilt)*size
	cup.position = stance.lerp(lip,sip)+Vector2(24.,-10.)*front.scale*sin(PI*sip)
	cup.rotation = tilt
	cup.scale = Vector2.ONE*size
	return -1400.*tilt/.16-310.*sin(sip*TAU)

# Tip the visible surface toward the rim without consuming ingredients,
# changing the wave solver or ticking the cup twice.
func tip_surface(cup) -> void:
	if cup.rotation>=0. or cup.volume<=0. or cup.opaque():
		return
	var level: float = cup.wave.mean_height
	var rim := minf(level,cup.wave.bottom*.1085)
	cup.wave.mean_height = lerpf(level,rim,-cup.rotation/.222)
	cup.update_glass()
	cup.wave.mean_height = level

static func beat(t: float, a: float,b: float,c: float,d: float) -> float:
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

func before(time: float) -> void:
	var prev := elapsed
	elapsed = time - TASTE
	# close_eyes() draws a fresh idle timer. Its shortest interval would
	# trigger a second blink just before the scheduled recovery blink.
	actor.next_blink = END
	var shut := -.45 if id=="guard" else -.392
	if prev<shut and elapsed>=shut:
		if legacy:
			actor.close_eyes()
		else:
			actor.close_eyes(.195)
	# Hold the closed exposure for the sip without the automatic smile lift.
	if legacy and elapsed>=-.34 and elapsed<-.134:
		actor.blink = actor.SHUT
	if prev<2.87 and elapsed>=2.87:
		actor.close_eyes()
	if legacy:
		actor.peek = Vector2(0,1.9*beat(elapsed,-1.16,-.91,-.61,-.47))
		actor.act_left = 10.
	else:
		actor.idle_time = 10.
	if id=="tourist":
		actor.next_flick = 10.

func expose(at: float) -> void:
	for part in bands:
		var cues: Array = CUES[id][part]
		var level := 0
		for k in 6:
			if at<cues[k]:
				break
			level += 1 if k<3 else -1
		if level==levels[part]:
			continue
		var mesh: Polygon2D = bands[part]
		mesh.visible = level!=0
		mesh.texture = frames[part][level]
		levels[part] = level

func after() -> void:
	var p = actor
	var t := elapsed
	expose(t)
	var sip := beat(t,-.92,-.28,-.06,.43)
	var tilt := -.84*sip
	var down := 5.1*sip
	var brace := 0.
	var roll := -.17*beat(t,-.78,-.17,.02,.45)
	match id:
		"tourist":
			var flinch := beat(t,.03,.32,.39,.83)
			var wince := beat(t,.15,.52,1.67,2.42)
			tilt += 1.76*wince-.54*beat(t,1.73,2.03,2.10,2.61)
			down += -6.4*flinch+4.3*wince
			roll += .32*wince
			brace = 4.2*flinch+1.6*wince
			for i in 2:
				var side := "left" if i==0 else "right"
				var way := 1. if i==0 else -1.
				var u := t-.042*i
				var perk := .023*beat(u,-.14,.038,.048,.22)
				# Base weights remain attached to the head. The distal joint
				# starts and releases later than the inner bend.
				var fold := beat(u,.072,.426,1.74,2.39)
				var end := beat(u,.149,.552,1.86,2.53)
				var w := beat(u,-.27,-.02,2.53,2.83)
				var inner: Bone2D = p.bones["ear_"+side]
				var tip: Bone2D = p.bones["tip_"+side]
				inner.rotation = lerpf(inner.rotation,way*(perk-(.191-.009*i)*fold),w)
				tip.rotation = lerpf(tip.rotation,-way*.091*end,w)
		"astarion":
			var quiet := beat(t,.21,.73,2.11,2.78)
			tilt -= 1.58*quiet
			roll -= .26*beat(t,.36,.95,2.29,2.96)
			down -= 2.20*beat(t,.095,.46,1.70,2.71)
			brace = 1.26*quiet
			p.pieces.hair_back.material.set_shader_parameter("back",Vector2(-tilt*1.2,0))
			p.pieces.torso.material.set_shader_parameter("slip",Vector2(tilt*.90,0))
		"courier":
			var suck := beat(t,.025,.245,.365,.74)
			var cough := beat(t,.31,.49,.507,.85)
			var tight := beat(t,.20,.46,1.71,2.33)
			tilt += 2.05*tight-1.08*cough
			down += -6.8*suck + 5.8*cough + 2.2*tight
			brace = 5.55*suck + 2.7*tight
			roll += .41*beat(t,.20,.51,1.74,2.42)
			# Scarf tails hang behind the strap, with less travel on the
			# trapped side. The two root seams have zero influence there.
			var lag := beat(t,.18,.42,.44,.72)-.63*beat(t,.49,.77,.79,1.23)
			for i in 2:
				var side := "left" if i==0 else "right"
				p.bones["fold_"+side].rotation_degrees += (.46 if i==0 else .94)*lag
				p.bones["end_"+side].rotation_degrees += (.34 if i==0 else .66)*lag
			p.bones.lock.rotation_degrees += 1.35*lag
			p.bones.lock_tip.rotation_degrees -= .78*lag
		"librarian":
			var soft := beat(t,.29,.98,2.05,2.84)
			tilt += 1.12*soft
			roll += .18*beat(t,.48,1.21,2.25,2.9)
			down += 2.55*beat(t,.34,1.07,1.51,2.35)
			p.bones.beard_root.rotation_degrees -= .54*beat(t,.51,1.18,2.31,2.98)
			p.bones.beard_tip.rotation_degrees += .28*soft
		"guard":
			var alert := beat(t,.0,.225,1.62,2.58)
			var gulp := beat(t,.61,.858,.91,1.28)
			tilt += .71*alert-.62*gulp
			brace = 3.85*alert+1.85*gulp
			down += -4.6*alert+5.45*gulp
			roll += .22*alert
			p.swallow(t-.485)
			p.bones.tie.rotation_degrees += 1.22*beat(t,.12,.36,.4,.69)-.49*gulp
			p.bones.drape_fold.rotation_degrees += .38*gulp
	# Only rotate about the existing collar. Raise or lower the chest and
	# shoulders together, never slide the head or shear a facial feature.
	var neck: Vector2 = p.rest.head-p.rest.chest
	var offset := deg_to_rad(roll)
	p.bones.chest.position += Vector2(0,down) + neck - neck.rotated(offset)
	p.bones.chest.rotation = offset if legacy else p.bones.chest.rotation+offset
	p.bones.head.rotation += deg_to_rad(tilt-roll)
	for side in ["left","right"]:
		var arm: Bone2D = p.bones[("arm_" if legacy else "shoulder_")+side]
		arm.position.y -= brace
