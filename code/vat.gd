extends Node2D
# Rear glass, moving gel and front rim retain the original art's UV crop.
const Glass = preload("res://code/vat_glass.gdshader")
const Gel = preload("res://code/vat_gel.gdshader")
const Stream = preload("res://code/vat_stream.gdshader")
const LIFT := .235
const FALL := .144
const RETURN := .29
const box := Rect2(925,436,205,160)
const mouth := Vector4(.5,.089,.357,.062)
const cavity := Vector4(.5,.483,.465,.321)
const jade := Color("#82ad66")
const TARGET := Rect2(901,405,253,212)
var bench
var aperture := box.position+box.size*Vector2(mouth.x,mouth.y)
var clock := 0.
var anticipation := 0.
var height := 0.
var speed := 0.
var age := 99.
var meal := jade
var ice := 0
var back := Sprite2D.new()
var jet := Polygon2D.new()
var pet := Polygon2D.new()
var front := Sprite2D.new()
var cover := ShaderMaterial.new()
var body := ShaderMaterial.new()
var flow := ShaderMaterial.new()
var pour := ShaderMaterial.new()
var vessel := Node2D.new()
var start := Vector2.ZERO
var elapsed := 0.
var duration := 0.
var volume := 0.
var pending := false
var incoming: Color
var solids := 0

func _ready() -> void:
	back.name = "RearGlassAndOak"
	front.name = "BrassAndGlints"
	pet.name = "Ooze"
	for sheet in [back,front]:
		var mat := ShaderMaterial.new()
		mat.shader = Glass
		mat.set_shader_parameter("front",sheet==front)
		mat.set_shader_parameter("mouth",mouth)
		mat.set_shader_parameter("cavity",cavity)
		sheet.material = mat
		sheet.centered = false
		sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cover = front.material
	flow.shader = Stream
	flow.set_shader_parameter("flight",FALL)
	jet.material = flow
	jet.position = box.position
	jet.polygon = quad(Rect2(Vector2(0,-box.size.y),box.size*Vector2(1,2)))
	jet.visible = false
	body.shader = Gel
	body.set_shader_parameter("mouth",mouth)
	body.set_shader_parameter("cavity",cavity)
	body.set_shader_parameter("jade",jade)
	body.set_shader_parameter("pops",4)
	pet.material = body
	pet.position = box.position
	pet.polygon = quad(Rect2(Vector2(0,-.6*box.size.y),box.size*Vector2(1,1.6)))
	body.set_shader_parameter("vat_size",box.size)
	pour.shader = preload("res://code/vat_decant.gdshader")
	vessel.draw.connect(draw_container)
	vessel.visible = false
	for item in [back,jet,pet,front,vessel]:
		add_child(item)
	var tex := preload("res://assets/art/ooze_vat.png")
	var original := tex.get_size()
	var region := Rect2(74,111,1242,968)
	var uv := region.position/original
	var ratio := region.size/original
	for sheet in [back,front]:
		sheet.texture = tex
		sheet.scale = box.size/region.size
		sheet.position = box.position-region.position*sheet.scale
		sheet.material.set_shader_parameter("window",Vector4(uv.x,uv.y,ratio.x,ratio.y))

static func quad(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)])

func step(dt: float, near: bool) -> void:
	if vessel.visible:
		step_toss(dt)
	var wish := 1. if near or pending else 0.
	var orient := clampf((bench.pointer.x-aperture.x)/box.size.x,-.45,.45)
	anticipation = lerpf(anticipation,wish,1.-exp(-dt*13.))
	age += dt
	if age>=1.5:
		ice = 0
	var tint := smoothstep(0.,.16,age)*(1.-smoothstep(.54,3.3,age))
	clock += dt*(1.+anticipation*1.38)
	var target := .142*anticipation+.016*sin(clock*2.1)+anticipation*.009*sin(clock*5.3)
	var remaining := minf(dt,.10)
	while remaining>0.:
		var h := minf(remaining,1./120.)
		speed += ((target-height)*184.-speed*13.)*h
		height += speed*h
		remaining -= h
	var lamp := anticipation+.36*exp(-age*4.)
	cover.set_shader_parameter("lantern",lamp)
	back.material.set_shader_parameter("lantern",lamp)
	body.set_shader_parameter("seconds",clock)
	body.set_shader_parameter("anticipation",anticipation)
	body.set_shader_parameter("stretch",clampf(height,-.185,.19))
	body.set_shader_parameter("sway",.012*sin(clock*1.7)+anticipation*(orient*.11+.017*sin(clock*4.5)))
	body.set_shader_parameter("meal",meal)
	body.set_shader_parameter("tint",tint)
	body.set_shader_parameter("age",age)
	body.set_shader_parameter("ice",float(ice))
	body.set_shader_parameter("smoke",false)
	body.set_shader_parameter("quiet",false)

func feed(cup) -> void:
	volume = cup.mix.level()
	solids = cup.pieces.size()
	incoming = cup.mix.color if volume>0. else Color("#91c2cf")
	pending = true
	elapsed = 0.
	start = cup.position
	duration = .15+.32*volume
	vessel.material = pour if volume>0. else null
	vessel.scale = cup.scale
	vessel.visible = true
	vessel.queue_redraw()
	var wall := PackedVector2Array(cup.wave.wall)
	pour.set_shader_parameter("wall_count",wall.size())
	wall.resize(16)
	pour.set_shader_parameter("wall",wall)
	pour.set_shader_parameter("shade",incoming)
	pour.set_shader_parameter("level",cup.wave.mean_height)
	flow.set_shader_parameter("colorant",incoming)
	flow.set_shader_parameter("duration",duration)
	flow.set_shader_parameter("radius",4.+volume*3.)
	cup.hide()
	cup.clear()
	step_toss(0.)

func step_toss(dt: float) -> void:
	if volume>0. and elapsed<LIFT and elapsed+dt>=LIFT:
		bench.sound.vat_pour(volume)
	elapsed += dt
	if pending and elapsed>=LIFT+FALL:
		pending = false
		age = 0.
		meal = incoming
		ice = solids
		speed = -5.72
		bench.sound.vat_absorb()
	var arrive := smoothstep(0.,LIFT,elapsed)
	var t := smoothstep(LIFT+duration,LIFT+duration+RETURN,elapsed)
	var drained := smoothstep(LIFT,LIFT+duration,elapsed)
	var tip := deg_to_rad(lerpf(111.,147.,drained))
	var spout := aperture+Vector2(-22,-68)
	var target := spout-Vector2(78,0).rotated(tip)
	vessel.position = start.lerp(target,arrive).lerp(bench.cup.REST,t)
	vessel.position.y -= sin(arrive*PI)*20.+sin(t*PI)*30.
	vessel.rotation = tip*arrive*(1.-t)
	pour.set_shader_parameter("tilt",vessel.rotation)
	pour.set_shader_parameter("drain",drained)
	jet.visible = volume>0. and elapsed>=LIFT and elapsed<LIFT+duration+FALL
	if jet.visible:
		flow.set_shader_parameter("start",spout-box.position)
		flow.set_shader_parameter("finish",aperture-box.position+Vector2(0,box.size.y*(.45-height)))
		flow.set_shader_parameter("time",elapsed-LIFT)
	if t>=1.:
		vessel.hide()
		bench.cup.position = bench.cup.REST
		bench.cup.rotation = 0.
		bench.cup.show()
		bench.sound.play("place",-12.)

func draw_container() -> void:
	bench.props.draw(vessel,"glass",bench.cup.BODY)
