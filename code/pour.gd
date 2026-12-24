extends Node2D
# Simulation uses kitchen-world pixels and seconds. The cup draws this ribbon in
# its own coordinate space between the dye mesh and the surface/foreground.
class Drop:
	var kind := -1
	var at := Vector2.ZERO
	var v := Vector2.ZERO
	var age := 0.0
	var life := 0.0
	var size := 0.0
	var launch_level := 0.0

enum { BUBBLE, SPRAY, TAIL, WAKE }
const POOL_SIZE := 44
const reduced_motion := false
var bench
var cfg: Dictionary
var style: Dictionary
var drink := ""
var unit
var running := false
var hue := Color.TRANSPARENT
var column_alpha := 0.0
var nozzle := Vector2.ZERO
var velocity := Vector2.ZERO
var inertia := Vector2.ZERO
var point := Vector2.ZERO
var radius := 0.0
var elapsed := 0.0
var released := 0.0
var ripple := 0.0
var next_splash := 0.
var crest_age := 1.0
var pressure := 0.0
var impact := 0.0
var bubble_budget := 0.0
var spray_budget := 0.0
var flight_end := 0.0
var guided := 0
var vertical := false
var batch := {}
var flow_id := 0
var front := 0.0
var rear := 0.0
var moving := false
var gravity := 0.0
var segments := 48
var indices := PackedInt32Array()
var vertices := PackedVector2Array()
var uv := PackedVector2Array()
var white := PackedColorArray([Color.WHITE])
var arc := PackedVector2Array()
var crest := PackedVector2Array()
var pool: Array[Drop] = []
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	cfg = bench.pour_visual
	gravity = cfg.gravity
	segments = clampi(int(cfg.segments),36,96)
	vertices.resize(2*(segments+1))
	uv.resize(vertices.size())
	arc.resize(37)
	crest.resize(25)
	for i in segments:
		var j := 2*i
		indices.append_array(PackedInt32Array([j,j+1,j+2,j+2,j+1,j+3]))
	for i in POOL_SIZE:
		pool.append(Drop.new())
	reset_flow()

static func launch(config: Dictionary, id: String, angle: float) -> Vector2:
	var p: Dictionary = config.profiles[config.liquids[id].profile]
	var amount := smoothstep(float(config.startDegrees)-2.0,115.0,rad_to_deg(angle))
	return Vector2.UP.rotated(angle)*float(p.speed)*lerpf(.56,1.05,amount)

static func flight(dy: float, vy: float, g: float) -> float:
	return (sqrt(vy*vy+2.0*g*maxf(0.0,dy))-vy)/g

func reset_flow() -> void:
	hide()
	unit = null
	guided = 0
	vertical = false
	batch = {}
	drink = ""
	running = false
	moving = false
	pressure = 0.0
	impact = 0.0
	inertia = Vector2.ZERO
	ripple = 0.0
	spray_budget = 0.0
	bubble_budget = 0.0
	for d in pool:
		d.kind = -1

func start_flow(id: String, receiver) -> void:
	reset_flow()
	flow_id += 1
	unit = receiver
	next_splash = 0.
	crest_age = 1.0
	drink = id
	var visual: Dictionary = cfg.liquids[id]
	style = cfg.profiles[visual.profile]
	# Same pigment and absorption as the receiver. A thin jet traverses only
	# a fraction of the optical depth of a full serving (Beer–Lambert).
	var liquid: Dictionary = bench.liquids[id]
	var alpha := clampf(float(liquid.alpha),0.0,1.0)
	var film := 1.0-pow(1.0-alpha,float(style.opticalDepth))
	# The continuous core has a longer optical path than the spray and thin tail.
	column_alpha = 1.0-pow(1.0-alpha,float(style.columnDepth))
	hue = Color(liquid.color_hex)
	hue.a = minf(alpha*.72,clampf(film,.22,.56))
	elapsed = 0.0
	released = 0.0
	running = true
	nozzle = bench.nozzle
	show()

func spawn(kind: int, pos: Vector2, speed: Vector2, lifetime: float, size: float, delay: float = 0.0) -> void:
	for d in pool:
		if d.kind >= 0:
			continue
		d.kind = kind
		d.at = pos
		d.v = speed
		d.age = -delay
		d.life = lifetime
		d.size = size
		d.launch_level = unit.wave.mean_height
		return

func release_flow() -> void:
	running = false
	released = 0.0
	# The last bead clings to the wetted lip, then peels off separately.
	if guided!=0:
		return
	var count := 1 if style.viscosity > .6 or reduced_motion else 2
	for i in count:
		var delay := float(cfg.tailDelay)*(1.0+.55*float(style.surfaceTension))*(1.0+i)
		spawn(TAIL,nozzle,velocity*lerpf(.92,.77,float(i)),.62,radius*(.66-i*.21),delay)

func stream_point(t: float) -> Vector2:
	var p := nozzle + velocity*t + Vector2(0.0,.5*gravity*t*t)
	if vertical:
		return p
	var tension: float = style.surfaceTension
	var wet := 1.0-exp(-t/float(cfg.wetting))
	p.y += wet*tension*1.4
	var delay := .092*(1.0-exp(-t/.092))
	p -= inertia*delay
	if not reduced_motion:
		p.x += wet*(1.0-tension)*.85*sin((elapsed-t)*30.0+sin(12.0*t))
	return p

func update_display(dt: float) -> void:
	dt = minf(dt,.065)
	var id: String = bench.held
	var angle: float = bench.angle
	if bench.flowing:
		if not running or id!=drink or unit!=bench.cup:
			start_flow(id,bench.cup)
		var source: Vector2 = bench.nozzle
		var motion := (source-nozzle)/maxf(dt,.001)
		inertia = inertia.lerp(motion.limit_length(74.0),1.0-exp(-dt*14.0))
		if reduced_motion:
			inertia = Vector2.ZERO
		nozzle = source
		velocity = launch(cfg,id,angle)
		vertical = bench.spoon.side()!=0
		var edge: int = bench.spoon.catch_side(nozzle)
		if guided!=edge or batch.is_empty():
			batch = {"side":edge}
		guided = edge
		if vertical:
			velocity.x = 0.
		pressure = smoothstep(cfg.startDegrees-3.0,115.0,rad_to_deg(angle))
		radius = float(style.radius)*lerpf(.54,1.04,sqrt(pressure))
	elif running:
		release_flow()
	if not visible:
		return
	if unit == null or bench.held=="cup":
		reset_flow()
		return
	elapsed += dt
	if not running:
		released += dt
	var home: Vector2 = unit.position
	var axes: Vector2 = unit.scale
	var wave = unit.wave
	var height: float = minf(wave.mean_height,wave.wall.back().y)
	flight_end = flight(home.y+height*axes.y-nozzle.y,velocity.y,gravity)
	# Refine intersection against the current spring surface, including hand inertia.
	for i in 2:
		var local := (stream_point(flight_end)-home)/axes
		height = minf(wave.height_at(local.x),wave.wall.back().y)
		flight_end = maxf(.001,flight_end+(height-local.y)*axes.y/maxf(20.0,velocity.y+gravity*flight_end))
	if guided!=0 and guided==bench.spoon.side():
		var contact: Vector2 = bench.spoon.catch_point(guided,(nozzle.x-home.x)/axes.x)
		height = contact.y
		flight_end = flight(home.y+height*axes.y-nozzle.y,velocity.y,gravity)
	else:
		guided = 0
	point = (stream_point(flight_end)-home)/axes
	point.y = height
	var swell := float(cfg.swellTime)*(.55+.65*float(style.surfaceTension))
	front = minf(flight_end,maxf(0.0,elapsed-swell))
	rear = minf(flight_end,released)
	moving = front-rear>.001
	var touching: bool = guided==0 and moving and front>=flight_end and unit.volume>0
	impact = move_toward(impact,pressure if touching else 0.0,dt*(15.0 if touching else 4.6))
	ripple += dt*float(style.rippleHz)
	crest_age += dt
	if touching:
		if elapsed>=next_splash:
			beat_splash()
			next_splash = elapsed+.44
		var x := point.x
		var impulse := lerpf(760.0,340.0,style.viscosity)*pressure*(.77+.23*sin(ripple*TAU))
		wave.disturb(x,impulse*dt*(.42 if reduced_motion else 1.0))
		if not reduced_motion:
			emit_contact(dt)
	var any := tick_drops(dt,home,axes)
	if not running and not moving and not any and impact<=0.0:
		reset_flow()

# Space out impacts independently of volume.
func beat_splash() -> void:
	var strength := float(style.splashStrength)
	unit.wave.disturb(point.x,float(cfg.splash.beatImpulse)*lerpf(.52,1.0,strength)*(.40 if reduced_motion else 1.0))
	if reduced_motion:
		return
	crest_age = 0.0
	ripple = 0.0
	spray_budget = 0.0
	var energy := lerpf(.62,1.0,sqrt(strength))
	var side := -1 if rng.randf()<.5 else 1
	# One high bead and one wider, lower bead on each side, breaking free
	# at slightly different times. The two sides need not be mirror images.
	for j in 4:
		var high := j<2
		var lift := float(cfg.splash.launchSpeed)*energy
		if j==0:
			lift *= rng.randf_range(.95,1.04)
		elif j==1:
			lift *= rng.randf_range(.76,.89)
		else:
			lift *= rng.randf_range(.47,.69)
		var lateral := float(cfg.splash.spread)*energy
		lateral *= rng.randf_range(.52,.90) if high else rng.randf_range(.86,1.42)
		var size := rng.randf_range(2.7,3.5) if high else rng.randf_range(1.52,2.28)
		var delay := j*float(cfg.splash.stagger)*rng.randf_range(.74,1.34)
		spawn(SPRAY,point+Vector2(side*2.8,0),Vector2(lateral*side,-lift),.80,size,delay)
		side = -side

func emit_contact(dt: float) -> void:
	bubble_budget += dt*float(style.bubbleRate)*pressure
	spray_budget += dt*float(style.splashStrength)*4.6*pressure
	if bubble_budget>=1.0:
		bubble_budget -= 1.0
		spawn(BUBBLE,point+Vector2(rng.randf_range(-3,3),1),Vector2(rng.randf_range(-22,22),rng.randf_range(94,158)),.92,rng.randf_range(1.25,2.9))
	if spray_budget>=1.0:
		spray_budget -= 1.0
		var side := -1 if rng.randf()<.5 else 1
		spawn(SPRAY,point,Vector2(side*rng.randf_range(70,105),-rng.randf_range(92,133)),.46,rng.randf_range(1.8,2.6))

# A returned bead gives the moving surface a small, local secondary ring.
func land(d: Drop, at_x: float) -> void:
	unit.wave.disturb(at_x,d.size*6.0)
	d.at = Vector2(at_x,unit.wave.height_at(at_x))
	d.kind = WAKE
	d.age = 0.0
	d.life = .17
	d.v = Vector2.ZERO

func tick_drops(dt: float, home: Vector2, axes: Vector2) -> bool:
	var any := false
	for d in pool:
		if d.kind<0:
			continue
		if reduced_motion and d.kind!=TAIL:
			d.kind = -1
			continue
		d.age += dt
		if d.age<0.0:
			any = true
			continue
		var step := minf(dt,d.age)
		if d.kind==TAIL:
			d.at += d.v*step+Vector2(0,.5*gravity*step*step)
			d.v.y += gravity*step
			var p := (d.at-home)/axes
			if p.y >= unit.wave.height_at(p.x):
				if unit.volume==0 or reduced_motion:
					d.kind = -1
					continue
				land(d,p.x)
		elif d.kind==SPRAY:
			# The 20-23 px rise in the first ~90 ms is faster than the beads.
			# Inherit that displacement only at takeoff, then fly ballistically.
			var floor_y: float = unit.wave.mean_height
			if d.age<.125:
				d.at.y += floor_y-d.launch_level
			d.launch_level = floor_y
			if d.age<=step:
				d.at.y = unit.wave.height_at(d.at.x)-.6
			var g := float(cfg.splash.gravity)
			d.at += d.v*step+Vector2(0,.5*g*step*step)
			d.v.y += g*step
			var half_width: float = unit.wave.wall_width(d.at.y)-d.size-1.0
			var dx: float = d.at.x-unit.wave.cavity_offset
			if absf(dx)>half_width:
				d.at.x = unit.wave.cavity_offset+signf(dx)*half_width
				d.v.x *= -.29
			if d.v.y>0 and d.at.y>=unit.wave.height_at(d.at.x):
				land(d,d.at.x)
		elif d.kind==BUBBLE:
			d.v.y = move_toward(d.v.y,-59.0,step*495.0)
			d.v.x += cos(d.age*18.0)*step*90.0
			d.at += d.v*step
			if d.at.y>=float(unit.wave.wall.back().y)-3.0:
				d.v.y = -40.0
			if d.at.y<unit.wave.height_at(d.at.x):
				d.kind = -1
				continue
		if d.age >= d.life:
			d.kind = -1
		else:
			any = true
	return any

# Reuse the strip buffers. UV.y is flight time, so pigment/highlight features
# accelerate with the liquid instead of travelling at constant screen speed.
func draw_jet(canvas: Node2D, receiver, mat: ShaderMaterial) -> void:
	if not visible or unit!=receiver or not moving:
		return
	var axes: Vector2 = unit.scale
	var home: Vector2 = unit.position
	var speed := maxf(velocity.length(),1.0)
	var mobility := (1.0-float(style.surfaceTension)) if not reduced_motion else 0.0
	for i in segments+1:
		var t := lerpf(rear,front,float(i)/segments)
		var pos := stream_point(t)
		var normal := -(stream_point(t+.001)-stream_point(maxf(0.0,t-.001))).normalized().orthogonal()
		var v := sqrt(speed*speed+2.0*gravity*maxf(0.0,pos.y-nozzle.y))
		var r := radius*pow(speed/v,float(cfg.taper))
		var phase := elapsed-t
		r *= 1.0+mobility*(.115*sin(phase*49.0)+.055*sin(phase*92.0+1.0))
		var offset := normal*(r+1.05)
		var j := i*2
		vertices[j] = (pos+offset-home)/axes
		vertices[j+1] = (pos-offset-home)/axes
		uv[j] = Vector2(-1.0,t)
		uv[j+1] = Vector2(1.0,t)
	mat.set_shader_parameter("pigment",Color(hue,column_alpha))
	mat.set_shader_parameter("pool_tint",receiver.display_color if receiver.volume>0 else hue)
	mat.set_shader_parameter("landing",1.0 if front>=flight_end else 0.0)
	mat.set_shader_parameter("clock_s",elapsed)
	mat.set_shader_parameter("motion",0.0 if reduced_motion else 1.0)
	mat.set_shader_parameter("start_s",rear)
	mat.set_shader_parameter("end_s",front)
	mat.set_shader_parameter("sparkle",style.bubbleRate if not reduced_motion else 0.0)
	mat.set_shader_parameter("pulp",cfg.liquids[drink].get("pulp",0.0) if not reduced_motion else 0.0)
	mat.set_shader_parameter("viscosity",style.viscosity)
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),indices,vertices,white,uv)

func paint_drop(canvas: Node2D, at: Vector2, r: float, col: Color) -> void:
	canvas.draw_circle(at,r,col,true,-1,true)
	canvas.draw_circle(at-Vector2(r*.24,r*.33),r*.34,Color(col.lightened(.78),col.a*.72),true,-1,true)

# Clear beads need their own reflected light. Reusing thin-film alpha for
# the specular edge made water effectively invisible through the front glass.
func draw_bead(canvas: Node2D, at: Vector2, speed: Vector2, r: float, fade: float, dye: Color = hue) -> void:
	var stretch := 1.0+.66*smoothstep(65,214,speed.length())
	var rot := speed.angle()+PI*.5
	var clear := (1.0-smoothstep(.23,.42,dye.a))*(1.0-smoothstep(.03,.29,absf(dye.r-dye.b)))
	var tint := dye.lerp(Color("#66abbc"),.49*clear)
	var glow := tint.lerp(Color("#fffbed"),.86)
	canvas.draw_set_transform(at,rot,Vector2(1.0/sqrt(stretch),stretch))
	canvas.draw_circle(Vector2.ZERO,r,Color(tint,(.29+.55*dye.a)*fade),true,-1,true)
	canvas.draw_arc(Vector2.ZERO,r*.91,.05-rot,2.89-rot,10,Color(tint.darkened(.46),.72*fade),.88,true)
	canvas.draw_arc(Vector2.ZERO,r*.90,2.92-rot,5.12-rot,10,Color(glow,.91*fade),.99,true)
	canvas.draw_circle(Vector2(-.39,-.37).rotated(-rot)*r,r*.29,Color(glow,.96*fade),true,-1,true)
	canvas.draw_set_transform(Vector2.ZERO)

# Small, asymmetric sheets lift on either side of the incoming jet and
# collapse into the pool as the beads separate.
func draw_crest(canvas: Node2D, glint: Color) -> void:
	if reduced_motion:
		return
	var force := sqrt(float(style.splashStrength))
	var pulse := sin(PI*clampf(crest_age/.19,0,1))
	var base := point
	for i in 2:
		var lean := -1.0 if i==0 else 1.0
		var oscillation := .5+.5*sin(ripple*TAU*2.0+lean*1.28)
		var lift := (1.2+3.6*oscillation+7.9*pulse)*(.52+.48*force)
		var reach := 5.3+3.8*pulse+1.1*oscillation
		var tip := Vector2(lean*reach,-lift)
		var root := Vector2(lean,0.8)
		var edge := Vector2(lean*(reach+6.0),0.8)
		var tint := hue.lerp(glint,.31)
		# Increase x monotonically on both curves. The base closes below
		# both segments even at the smallest crest height.
		for j in 13:
			var f := j/12.0
			crest[j] = base+root.bezier_interpolate(Vector2(lean*3.0,-lift*.09),tip*Vector2(.88,1),tip,f)
			crest[12+j] = base+tip.bezier_interpolate(tip+Vector2(lean*1.2,0),edge-Vector2(lean*4.8,1.1),edge,f)
		canvas.draw_colored_polygon(crest,Color(tint,.54*impact))
		canvas.draw_polyline(crest,Color(glint,.76*impact),1.18,true)

func draw_fx(canvas: Node2D, receiver) -> void:
	if not visible or unit!=receiver:
		return
	var axes: Vector2 = unit.scale
	var home: Vector2 = unit.position
	# A single translucent head grows out of the lip, then joins the surface.
	if (running and front<=.04) or (moving and front<flight_end):
		var swell := smoothstep(0,.034,elapsed)
		var r := radius*lerpf(1.0,.66,smoothstep(.012,.04,front))*swell
		var weight := smoothstep(0.0,.02,flight_end-front)
		paint_drop(canvas,(stream_point(front)-home)/axes,r/axes.x,Color(hue,(hue.a+.045)*weight))
	if not running and moving:
		paint_drop(canvas,(stream_point(rear)-home)/axes,radius*.52/axes.x,Color(hue,hue.a*.78))
	for d in pool:
		if d.kind<0 or d.age<0.0:
			continue
		var p := (d.at-home)/axes if d.kind==TAIL else d.at
		if d.kind==WAKE:
			var age := d.age/d.life
			var spread := minf(2.0+10.0*age,unit.wave.wall_width(unit.wave.height_at(p.x))-absf(p.x-unit.wave.cavity_offset)-2.0)
			ring(canvas,p.x,spread,spread*.20,Color(hue.lightened(.82),.48*(1.0-age)),.98)
			continue
		var size := d.size*(1.0-d.age/d.life)
		if d.kind==TAIL:
			size /= axes.x
		elif d.kind==SPRAY:
			size = d.size*lerpf(1.0,.76,smoothstep(0.0,135.0,d.v.y))
		if p.y>=unit.wave.wall[0].y and (absf(p.x-unit.wave.cavity_offset)+size>unit.wave.wall_width(p.y) or p.y+size>=unit.wave.wall.back().y):
			continue
		if d.kind==BUBBLE:
			var opacity := smoothstep(0,7,p.y-float(unit.wave.height_at(p.x)))
			var light := hue.lightened(.83)
			canvas.draw_circle(p,size,Color(light,.13*opacity),true,-1,true)
			canvas.draw_arc(p,size,PI,1.75*PI,7,Color(light,.72*opacity),1.05,true)
		elif d.kind==SPRAY:
			var fade := 1.0-smoothstep(.83,1.0,d.age/d.life)
			draw_bead(canvas,p,d.v,size,fade)
		else:
			draw_bead(canvas,p,d.v*.34,size,1.0-smoothstep(.65,1.0,d.age/d.life))
	if guided!=0 or impact<=.015 or unit.volume==0:
		return
	var glint := hue.lerp(Color("#fffbef"),.82)
	var reach := maxf(0.0,float(unit.wave.wall_width(point.y))-absf(point.x-unit.wave.cavity_offset)-2)
	var width := minf(reach,31.0)
	draw_crest(canvas,glint)
	for i in (1 if reduced_motion else 2):
		var f := fposmod(ripple+i*.5,1.0)
		var rr := lerpf(3.2,width,f)
		ring(canvas,point.x,rr,rr*.217,Color(glint,.76*impact*(1.0-f)),1.24)
	var foam := minf(width,5.4+.8*sin(ripple*TAU))
	ring(canvas,point.x,foam,foam*.45,Color(glint,.52*impact),1.45)
	ring(canvas,point.x,foam*.64,foam*.26,Color(hue,(hue.a+.02)*impact),1.4)

func ring(canvas: Node2D, center_x: float, rx: float, ry: float, col: Color, thickness: float) -> void:
	if rx<=1.0:
		return
	var center_y: float = unit.wave.height_at(center_x)
	for j in arc.size():
		var a := TAU*j/(arc.size()-1)
		var x := center_x+rx*cos(a)
		var y := lerpf(center_y,unit.wave.height_at(x),.52)+ry*sin(a)
		arc[j] = Vector2(x,minf(y,unit.wave.wall.back().y))
	canvas.draw_polyline(arc,col,thickness,true)
