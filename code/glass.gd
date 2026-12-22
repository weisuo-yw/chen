extends Node2D

const Wave = preload("res://code/wave.gd")
const Mix = preload("res://code/mix.gd")
const Piece = preload("res://code/piece.gd")
const BODY := Rect2(-94,-10,188,183)
const ICE := Vector2(32,32)
const REST := Vector2(645,327)

var wave := Wave.new()
var mix := Mix.new()
var volume: float:
	get: return mix.volume
var display_color := Color("#eff6f7")
var bench
var pieces: Array[RigidBody2D] = []
var dye: Array[Dictionary] = []
const SPREAD := .25
const BLOOM := .90
var floor_x := 0.
var floor_age := SPREAD
var blend_age := BLOOM
var start_lab := Vector3.ZERO
var start_alpha := 0.
var juice := 0.
var start_juice := 0.
var arc := PackedVector2Array()
var bubbles := 0.
var foam := 0.
var charge := 0.
var cling := Vector2.ZERO
var phase := 0.
var shape := PackedVector2Array()
var entry := PackedVector2Array()
var layers: Array[Node2D] = []
var water := Polygon2D.new()
var head := Polygon2D.new()
var tank := Node2D.new()
var wall_body := StaticBody2D.new()
var side_segments := {}
var grain := ShaderMaterial.new()
var tint := ShaderMaterial.new()
var corona := ShaderMaterial.new()
var jet := ShaderMaterial.new()
var pane := ShaderMaterial.new()
var delay := 0.

func layer(action: Callable, mat: ShaderMaterial) -> Node2D:
	var node := Node2D.new()
	add_child(node)
	node.draw.connect(action.bind(node))
	node.material = mat
	layers.append(node)
	return node

func _ready() -> void:
	arc.resize(45)
	position = REST
	scale = Vector2.ONE*1.19
	# Physics lives in cup-local pixels. Moving the painted glass must not move its collision space.
	bench.add_child.call_deferred(tank)
	tank.add_child(wall_body)
	build_collision_cup()
	var wall := wave.inner_wall(1.5)
	for p in wall:
		shape.append(p)
	for i in range(wall.size()-2,-1,-1):
		shape.append(Vector2(-wall[i].x,wall[i].y))
	entry = shape.duplicate()
	entry.append_array(PackedVector2Array([Vector2(-98,1.5),Vector2(-98,-360),Vector2(98,-360),Vector2(98,1.5)]))
	grain.shader = preload("res://code/dye.gdshader")
	water.polygon = shape
	water.material = grain
	add_child(water)
	jet.shader = preload("res://code/pour_jet.gdshader")
	layer(draw_stream,jet)
	var inside := ShaderMaterial.new()
	inside.shader = preload("res://code/cavity_fx.gdshader")
	layer(fizz,inside)
	corona.shader = preload("res://code/crema.gdshader")
	corona.set_shader_parameter("opacity",1.)
	head.polygon = shape
	head.material = corona
	add_child(head)
	var impact := ShaderMaterial.new()
	impact.shader = inside.shader
	impact.set_shader_parameter("allow_air",true)
	layer(draw_impacts,impact)
	layer(ice_layer,null)
	tint.shader = preload("res://code/solid_tint.gdshader")
	layer(ice_layer,tint)
	pane.shader = preload("res://code/cup_glaze.gdshader")
	layer(front,pane)
	var n := wall.size()
	wall.resize(16)
	for mat: ShaderMaterial in [grain,jet,inside,impact,pane]:
		mat.set_shader_parameter("wall_count",n)
		mat.set_shader_parameter("wall",wall)
		mat.set_shader_parameter("cx",0.)
	update_glass()

func build_collision_cup() -> void:
	for old in wall_body.get_children():
		wall_body.remove_child(old)
		old.queue_free()
	side_segments.clear()
	var bowl := wave.silhouette()
	for i in range(bowl.size() - 1):
		var shape := SegmentShape2D.new()
		shape.a = bowl[i]
		shape.b = bowl[i + 1]
		var part := CollisionShape2D.new()
		# The curved floor and the side walls share one StaticBody2D.
		var span := shape.b-shape.a
		if absf(span.y)>absf(span.x):
			side_segments[i] = true
		part.shape = shape
		wall_body.add_child(part)


func clear() -> void:
	mix = Mix.new()
	wave.reset()
	foam = 0.
	charge = 0.
	cling = Vector2.ZERO
	bubbles = 0.
	display_color = mix.color
	dye.clear()
	floor_age = SPREAD
	blend_age = BLOOM
	juice = 0.
	for piece in pieces:
		piece.queue_free()
	pieces.clear()
	update_glass()

func add_ice(local: Vector2) -> void:
	if pieces.size()>=8:
		return
	var cube := Piece.new()
	cube.cup = self
	cube.splash_pending = volume>0.
	cube.position = Vector2(clampf(local.x,-51.,51.),minf(local.y,-16.))
	cube.radius = 14.
	cube.mass = .32
	cube.resting_tilt = randf_range(-.68,.68)
	cube.rotation = randf_range(-.75,.75)
	cube.angular_velocity = randf_range(-1.7,1.7)
	cube.linear_velocity = Vector2(randf_range(-30.,30.),190.)
	cube.contact_monitor = true
	cube.max_contacts_reported = 6
	cube.can_sleep = false
	cube.physics_material_override = PhysicsMaterial.new()
	cube.physics_material_override.bounce = .28
	var block := CollisionShape2D.new()
	block.shape = RectangleShape2D.new()
	block.shape.size = Vector2(23,23)
	cube.add_child(block)
	cube.impact.connect(on_hit.bind(cube))
	tank.add_child(cube)
	pieces.append(cube)

func on_hit(kind: String, strength: float, spot: Vector2, cube: Piece) -> void:
	if not pieces.has(cube):
		return
	if not cube.landed:
		cube.landed = true
		if volume<=0.:
			# The recorded drop already contains the short rebound.
			delay = .15
			bench.sound.empty_ice_landing(strength)
			return
	# Keep the first dry landing and its recorded rebound separate.
	if (kind=="wall" or kind=="pieces") and (volume>0. or delay<=0.):
		bench.sound.ice_clink(kind=="wall",strength,pieces.size())
	if volume<=0.:
		return
	wave.disturb(spot.x,minf(strength,140.))
	if delay<=0. or kind=="water":
		delay = .082
		if kind=="water" and cube.splash_pending:
			cube.splash_pending = false
			bench.sound.water_entry()
		elif kind=="glass":
			bench.sound.collision(kind,strength,volume>0.,"ice")

func add_liquid(id: String, amount: float, x: float) -> void:
	var liquid: Dictionary = bench.liquids[id]
	var was_empty := volume<=0.
	var fresh: bool = not mix.amounts.has(id)
	mix.add(id,amount,liquid)
	if was_empty:
		display_color = mix.color
	if id == "sparkling":
		bubbles = 1.
		charge = minf(1.,charge+amount*2.8)
	var citrus := id in ["lemon","lime"]
	if citrus:
		x = clampf(x, -wave.wall_width(wave.mean_height)+3.,wave.wall_width(wave.mean_height)-3.)
		if was_empty:
			floor_x = x
			floor_age = 0.
		else:
			start_lab = Mix.to_lab(display_color)
			start_alpha = display_color.a
			start_juice = juice
			blend_age = 0.
			wave.disturb(x,72.)
		bench.sound.drop_contact(was_empty)
	elif fresh:
		wave.disturb(x,85.)
	if citrus or (fresh and not was_empty):
		if dye.size()>=12:
			dye.pop_front()
		dye.append({"x":x,"age":0.,"dry":was_empty,"splash":citrus,"seed":randf_range(.1,21.),
			"lab":Mix.to_lab(Color(liquid.color_hex))})

func advance(dt: float, acceleration: float) -> void:
	phase += dt
	delay -= dt
	floor_age = minf(SPREAD, floor_age+dt)
	var level := mix.level()
	if floor_age<SPREAD:
		level *= lerpf(.27,1.,smoothstep(0.,SPREAD*.82,floor_age))
	var time := dt
	while time>0.:
		var step := minf(time,1./120.)
		wave.step(step,level,acceleration)
		time -= step
	if blend_age<BLOOM:
		blend_age = minf(BLOOM,blend_age+dt)
		var blend := smoothstep(.045,BLOOM,blend_age)
		display_color = Color(Mix.from_lab(start_lab.lerp(Mix.to_lab(mix.color),blend)),
			lerpf(start_alpha,mix.color.a,blend))
	else:
		display_color = display_color.lerp(mix.color,1.-exp(-dt*4.6))
	var citrus: float = mix.amounts.get("lemon",0.)+mix.amounts.get("lime",0.)
	juice = lerpf(start_juice,smoothstep(0.,.12,citrus/maxf(volume,.001)),smoothstep(.04,BLOOM,blend_age))
	for i in range(dye.size()-1,-1,-1):
		dye[i].age += dt
		if dye[i].age>=BLOOM:
			dye.remove_at(i)
	bubbles = maxf(0.,bubbles-dt*.039)
	charge *= exp(-dt*.30)
	var target := minf(charge,mix.level()*1.4)
	foam = lerpf(foam,target,1.-exp(-dt*(8. if target>foam else 1.5)))
	var r := wave.wall_width(wave.mean_height)
	var edges := Vector2(wave.height_at(-r),wave.height_at(r))-Vector2.ONE*wave.mean_height
	cling = cling.lerp(edges,1.-exp(-dt*3.8))
	update_glass()

func update_glass() -> void:
	water.visible = volume>0.
	head.visible = volume>0. and foam>.02
	if water.visible:
		var extent := wave.intersections(shape)
		var rx := wave.wall_width(wave.mean_height)-.6
		var ry := minf(rx*.09, (Wave.BOTTOM-wave.mean_height)*.55)
		for mat: ShaderMaterial in [grain,tint,corona]:
			mat.set_shader_parameter("surface",Vector4(0.,wave.mean_height,rx,ry))
			mat.set_shader_parameter("extent",extent)
			mat.set_shader_parameter("offsets",wave.offsets)
			mat.set_shader_parameter("half_span",Wave.HALF_SPAN)
			mat.set_shader_parameter("wetting",Vector2(floor_x,floor_age/SPREAD))
		var centers := PackedVector4Array()
		var colors := PackedVector3Array()
		for cloud in dye:
			if cloud.dry:
				continue
			centers.append(Vector4(cloud.x,cloud.age,cloud.seed,1. if cloud.splash else .45))
			colors.append(cloud.lab)
		grain.set_shader_parameter("count",centers.size())
		centers.resize(12)
		colors.resize(12)
		grain.set_shader_parameter("juice",juice)
		grain.set_shader_parameter("centers",centers)
		grain.set_shader_parameter("pigments",colors)
		grain.set_shader_parameter("foam",foam)
		grain.set_shader_parameter("tint",display_color)
		grain.set_shader_parameter("surface_tint",display_color.lerp(Color("#88babb"),1.-smoothstep(.43,.62,display_color.a)))
		grain.set_shader_parameter("fill_height",wave.mean_height-ry)
		grain.set_shader_parameter("base_height",Wave.BOTTOM+2.)
		tint.set_shader_parameter("wine_color",display_color)
		tint.set_shader_parameter("floor_height",wave.mean_height)
		corona.set_shader_parameter("dye",display_color)
		corona.set_shader_parameter("phase",phase)
		corona.set_shader_parameter("head",foam)
		corona.set_shader_parameter("cling",cling)
	for node in layers:
		node.queue_redraw()

func _draw() -> void:
	bench.props.draw(self,"glass",BODY)

func front(canvas: Node2D) -> void:
	bench.props.draw(canvas,"glass",BODY)

func draw_stream(canvas: Node2D) -> void:
	bench.jet.draw_jet(canvas,self,jet)

func draw_impacts(canvas: Node2D) -> void:
	bench.jet.draw_fx(canvas,self)
	bench.draw_drop(canvas)
	for hit in dye:
		if hit.splash and hit.age<.42:
			draw_contact(canvas,hit)

func draw_contact(canvas: Node2D, hit: Dictionary) -> void:
	var t: float = hit.age
	var x: float = hit.x
	var dry: bool = hit.dry
	var life := .25 if dry else .42
	if t>=life:
		return
	var progress := t/life
	var rx := lerpf(2.,32. if dry else 43.,1.-pow(1.-progress,1.48))
	var ry := rx*(.136 if dry else .17)
	var strength := 1.-smoothstep(.06,1.,progress)
	for i in arc.size():
		var a := TAU*i/(arc.size()-1)
		var px := x+rx*cos(a)
		var y := wave.height_at(px)
		if dry:
			y = lerpf(Wave.BOTTOM-.7,y,progress)
		arc[i] = Vector2(px,y+ry*sin(a))
	canvas.draw_polyline(arc,Color("#fff7d6",(.64 if dry else .43)*strength),.72,true)
	for i in 3:
		var k: float = hit.seed*8.+i*15.74
		var age := t/((.15 if dry else .235)+.044*sin(k))
		if age>=1.:
			continue
		var dx := (1. if i%2 else -1.)*(10.+8.*i+3.*cos(k))*age
		var h := (.48 if dry else 1.)*(14.+5.*sin(k))
		var at := Vector2(x+dx, wave.height_at(x+dx)-4.*h*age*(1.-age))
		var size := (1.11 if dry else 1.38)+.32*cos(8.*k)
		var fade := 1.-smoothstep(.56,1.,age)
		bench.jet.draw_bead(canvas,at,Vector2(dx,35.*(2.*age-1.)),size,fade,Color("#f8edb6",.54))
		if dry:
			canvas.draw_circle(Vector2(at.x,Wave.BOTTOM+sin(k)*2.),.85,Color("#fffbd9",.73*fade),true,-1,true)

func draw_entrained_air(canvas: Node2D, hit: Dictionary) -> void:
	# A brief downward kick gives way to buoyancy; dissolve just below the surface.
	for i in 3:
		var age: float = (hit.age-.043-.045*i)/(.46+.105*i)
		if age<=0. or age>=1.:
			continue
		var x: float = hit.x+(i-1)*16.*sqrt(age)+sin(age*8.+hit.seed+i*2.)*2.3
		var y := wave.height_at(x)
		var depth := minf(12.+8.*i,Wave.BOTTOM-y-2.)*sin(PI*pow(age,.58))
		if depth<=1.:
			continue
		var alpha := smoothstep(1.,6.,depth)*(1.-smoothstep(.7,1.,age))
		var at := Vector2(x,y+depth)
		var r := .78+.30*i
		canvas.draw_circle(at,r,Color("#fbfbe8",.23*alpha),true,-1,true)
		canvas.draw_arc(at,r,PI,PI*1.69,9,Color("#fffee4",.81*alpha),.84,true)

func ice_layer(canvas: Node2D) -> void:
	var wet := canvas.material==tint
	if wet and volume<=0.:
		return
	for cube in pieces:
		var clip := entry if not wet and cube.position.y<22. else shape
		bench.props.draw_clipped(canvas,"ice",cube.position,ICE*cube.entry_scale(),cube.rotation,clip)

func fizz(canvas: Node2D) -> void:
	for hit in dye:
		if hit.splash and not hit.dry:
			draw_entrained_air(canvas,hit)
	if bubbles<=0. or volume<=0.:
		return
	for i in 32:
		var t := phase*(17.+float(i%6)*4.)+23.82*i
		var rise := fposmod(t,153.)
		var y := Wave.BOTTOM-rise
		var x := sin(13.72*i)*55.+sin(t*.053)*2.3
		var depth := wave.height_at(x)
		if y<depth+1.:
			continue
		var fade := smoothstep(1.,9.,y-depth)*smoothstep(0.,9.,rise)*bubbles
		var radius := 1.+.46*float(i%4)
		canvas.draw_circle(Vector2(x,y),radius,Color("#f9f6df",.19*fade),true,-1,true)
		canvas.draw_arc(Vector2(x,y),radius,PI,1.78*PI,9,Color("#fff8ed",.85*fade),.86,true)
