extends Node2D

# The guest side, laid out in 1920x1080: hearth, guest, one narrow bar.
const ART := "res://assets/art/"
const FLOOR := 845.
const MIDDLE := 960.
const HALF := 455.
const TALL := 745. # height of a guest's drawing
const Arrive := preload("res://code/arrive.gd")
const Glints := preload("res://code/glints.gd")
var bench
var t := 0.
var fires: Array[ShaderMaterial] = []
var glows := []
var runes: Sprite2D
var guests := [] # Two people at most: each has a body, its skin and a way to arrive.
var sparks := Node2D.new()
var shade := Node2D.new()
var orb := preload("res://code/orb.gd").new()
var embers := []
var faces := {}
var puppets := {} # art name -> jointed guest, for those who have one in code/puppets

# Read straight from disk, so the project needs no new import.
static func picture(file: String) -> ImageTexture:
	var image := Image.load_from_file(ProjectSettings.globalize_path(ART+file+".png"))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func layer(file: String) -> Sprite2D:
	var sheet := Sprite2D.new()
	sheet.texture = picture("candlekeep/front/"+file)
	sheet.centered = false
	add_child(sheet)
	return sheet

func quad(area: Rect2, shader: String) -> ShaderMaterial:
	var sheet := ColorRect.new()
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.position = area.position
	sheet.size = area.size
	var material_ := ShaderMaterial.new()
	material_.shader = load("res://code/"+shader+".gdshader")
	sheet.material = material_
	add_child(sheet)
	return material_

func glow(area: Rect2, at: Vector2, spread: Vector2, power: float) -> void:
	var light := quad(area,"glow")
	light.set_shader_parameter("at",(at-area.position)/area.size)
	light.set_shader_parameter("spread",spread/area.size)
	light.set_shader_parameter("power",power)
	glows.append([light,power])

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	layer("front_wall")
	glow(Rect2(MIDDLE-HALF,130,HALF*2,FLOOR-130),Vector2(MIDDLE,FLOOR-40),Vector2(HALF*.9,420),.20)
	for i in 3:
		var tall: float = [700.,620.,430.][i]
		var flame := quad(Rect2(MIDDLE-HALF-4,FLOOR-tall,HALF*2+8,tall),"fire")
		flame.set_shader_parameter("aspect",(HALF*2+8)/tall)
		flame.set_shader_parameter("seed",i*3.7+1.)
		flame.set_shader_parameter("depth",[1.,.35,0.][i])
		fires.append(flame)
	sparks.draw.connect(draw_sparks)
	add_child(sparks)
	layer("front_frame")
	runes = layer("front_runes")
	glow(Rect2(0,0,1920,FLOOR),Vector2(MIDDLE,600),Vector2(760,560),.07)
	# Soft light from the room in front, no visible source.
	glow(Rect2(0,0,1920,FLOOR),Vector2(MIDDLE,300),Vector2(1150,760),.03)
	glows[-1][0].set_shader_parameter("hue",Vector3(1.,.84,.62))
	shade.draw.connect(draw_shade)
	orb.position = Vector2(186,428)
	add_child(orb)
	for i in 2:
		var skin := ShaderMaterial.new()
		skin.shader = load("res://code/lit.gdshader")
		skin.set_shader_parameter("side",Vector2(0,-1))
		skin.set_shader_parameter("noise",Glints.art("noise"))
		var body := Node2D.new()
		body.material = skin
		body.draw.connect(draw_guest.bind(i))
		var arrive := Arrive.new()
		add_child(arrive)
		arrive.setup(self)
		guests.append({"body":body,"skin":skin,"arrive":arrive})
	for part in ["behind","body","before"]:
		for one in guests:
			add_child(one.body if part=="body" else one.arrive.get(part))
	call_puppets()
	layer("bar").position.y = 838
	add_child(shade)
	glow(Rect2(0,842,1920,238),Vector2(MIDDLE,842),Vector2(700,120),.07)

# A guest with a script of their name in code/puppets moves; the others stay the one drawing they are.
# All are put together at the start, so nobody's first visit makes the evening stumble.
func call_puppets() -> void:
	var book = bench.get("chapter") if bench!=null else null
	if book==null:
		return
	for id in book.guests:
		var art: String = book.guests[id].art
		var script := "res://code/puppets/"+art+".gd"
		if puppets.has(art) or not ResourceLoader.exists(script):
			continue
		var doll: Node2D = load(script).new()
		doll.hide()
		doll.scale = Vector2.ONE*TALL/1298.
		guests[0].body.add_child(doll)
		doll.light.set_shader_parameter("noise",Glints.art("noise"))
		puppets[art] = {"doll":doll,"road":99.,"going":true,"mood":"calm"}

func move_puppets(people: Array, dt: float) -> void:
	for art in puppets:
		var one: Dictionary = puppets[art]
		var doll: Node2D = one.doll
		var at := -1
		for i in mini(people.size(),2):
			if people[i].get("art","")==art:
				at = i
		doll.visible = at>=0
		if at<0:
			one.going = true
			continue
		var who: Dictionary = people[at]
		var place: Dictionary = guests[at]
		if doll.get_parent()!=place.body:
			doll.reparent(place.body,false)
		doll.position = Vector2(MIDDLE+who.x*1.5,FLOOR+14.+who.sink+260.*absf(who.lean))
		doll.rotation = who.lean
		if who.going and not one.going:
			doll.vanish()
		elif not who.going and (one.going or who.road<one.road-.2):
			doll.appear()
			one.mood = "calm"
		var mood: String = who.get("mood","calm")
		if mood!=one.mood and not who.going:
			one.mood = mood
			doll.feel(mood,.55 if mood=="smile" else 0.) # savours it first
		doll.follow_thread(place.arrive)
		doll.light.set_shader_parameter("origin",global_position)
		doll.light.set_shader_parameter("zoom",global_scale.x)
		# While the game is paused the gold stands still, and so does whoever comes with it.
		var halted: bool = doll.play!="" and who.road==one.road and who.road<Arrive.ALL+1.
		one.road = who.road
		one.going = who.going
		if not halted:
			doll.step(dt)

func step(dt: float) -> void:
	t += dt
	var f := .84+.10*sin(t*7.3)+.07*sin(t*12.7+1.)+.06*sin(t*3.1)
	for i in fires.size():
		fires[i].set_shader_parameter("seconds",t*(1.-.12*i)+i*5.)
		fires[i].set_shader_parameter("gain",.96+.10*f)
	for pair in glows:
		pair[0].set_shader_parameter("power",pair[1]*f)
	runes.modulate = Color(1.,.85+.15*f,.8,.38+.5*f*(.5+.5*sin(t*1.3)))
	if randf()<dt*13.:
		embers.append({"p":Vector2(MIDDLE+randf_range(-HALF,HALF)*.8,randf_range(480,760)),
			"v":Vector2(randf_range(-24,24),-randf_range(130,280)),"a":0.,"l":randf_range(.8,1.9),"r":randf_range(2.,4.8)})
	for e in embers:
		e.a += dt
		e.p += e.v*dt+Vector2(sin(e.a*6.+e.r*9.)*34.*dt,0)
	embers = embers.filter(func(e): return e.a<e.l)
	orb.hearth = f
	orb.step(dt)
	sparks.queue_redraw()
	shade.queue_redraw()
	var people: Array = bench.people()
	for i in 2:
		var one: Dictionary = guests[i]
		one.arrive.step(people[i] if i<people.size() else {},t)
		one.skin.set_shader_parameter("ring",one.arrive.edge())
		one.skin.set_shader_parameter("seat",one.arrive.seat)
		one.skin.set_shader_parameter("origin",global_position)
		one.skin.set_shader_parameter("zoom",global_scale.x)
		one.body.queue_redraw()
	move_puppets(people,dt)

func draw_sparks() -> void:
	for e in embers:
		var k: float = 1.-e.a/e.l
		# A glowing speck with a short tail, cooling as it climbs.
		var way: Vector2 = (e.v+Vector2(sin(e.a*6.+e.r*9.)*34.,0)).normalized()*e.r*(1.2+1.6*k)
		sparks.draw_circle(e.p,e.r*1.7,Color(1.,.42,.1,.13*k))
		sparks.draw_line(e.p-way*1.6,e.p,Color(.93,.40,.12,.55*k),e.r*.45,true)
		sparks.draw_circle(e.p,e.r*(.3+.3*k),Color(1.,.84,.52,k),true,-1.,true)

func draw_guest(which: int) -> void:
	var people: Array = bench.people()
	if which>=people.size():
		return
	var one: Dictionary = people[which]
	if puppets.has(one.art):
		return
	if not faces.has(one.art):
		faces[one.art] = picture("guests/"+one.art)
	var art: Texture2D = faces[one.art]
	var size := Vector2(art.get_width()*TALL/art.get_height(),TALL)
	var body: Node2D = guests[which].body
	body.draw_set_transform(Vector2(MIDDLE+one.x*1.5,FLOOR+14.+one.sink+260.*absf(one.lean)+2.5*sin(t*1.9+one.x)),one.lean)
	body.draw_texture_rect(art,Rect2(Vector2(-size.x*one.mid,-TALL),size),false)
	body.draw_set_transform(Vector2.ZERO)

# What the guests leave on the bar. The glass brings its own shadow.
func draw_shade() -> void:
	for one in bench.people():
		var x: float = MIDDLE+one.x*1.5
		for i in 6:
			shade.draw_set_transform(Vector2(x,FLOOR-3.),0.,Vector2(1.,.075))
			shade.draw_circle(Vector2.ZERO,300.-i*26.,Color(.14,.07,.05,.05*Arrive.weight(one)))
	shade.draw_set_transform(Vector2.ZERO)
