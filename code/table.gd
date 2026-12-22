extends Node2D

const Shadow = preload("res://code/ground_shadows.gd")
const FONT = preload("res://assets/fonts/LXGWWenKaiGBLite-Medium.ttf")
const WOOD = preload("res://assets/art/workshop.png")
const HOMES := {
	"lemon": Vector2(128,445), "gin":Vector2(267,401), "sparkling":Vector2(391,442),
	"lime": Vector2(1111,381), "ice": Vector2(945,321)
}
const HEIGHTS := {"lemon":211., "gin":238., "sparkling":225., "ice":176., "lime":97.}
const TIPS := {"lemon":"柠檬汁   ·   滴","gin":"杜松子酒   ·   注","sparkling":"气泡水   ·   满",
	"cup":"宽口杯","vat":"软泥缸   ·   清空","lime":"青柠角","ice":"方冰","spoon":"吧勺   ·   占位"}
const SPOON := Vector2(791,434)
const SPOON_ANGLE := .27
var bench
var art := {}
var bounds := {}
var centers := {}
var lifts := {}
var hover := ""
var tip := ""
var fade := 0.
var hand := Node2D.new()
var returning := ""
var home_time := 0.
var return_pos := Vector2.ZERO
var return_angle := 0.

func _ready() -> void:
	art.ice = preload("res://assets/art/prop_ice_bucket.png")
	art.lime = preload("res://assets/art/prop_lime_dish.png")
	for id in HOMES:
		if not art.has(id):
			art[id] = load("res://assets/art/"+id+".png")
			art[id+"_open"] = load("res://assets/art/"+id+"_open.png")
		var tex: Texture2D = art[id]
		var used := Rect2(tex.get_image().get_used_rect())
		var factor: float = HEIGHTS[id]/used.size.y
		centers[id] = HOMES[id]-Vector2(0,HEIGHTS[id]*.5)
		bounds[id] = Rect2(-used.get_center()*factor,tex.get_size()*factor)
		lifts[id] = 0.
	hand.draw.connect(draw_hand)
	hand.z_index = 8
	add_child(hand)

func mouth(id: String) -> Vector2:
	var uv: Array = bench.pour_visual.spouts[id]
	var rect: Rect2 = bounds[id]
	return rect.position+rect.size*Vector2(uv[0],uv[1])

func identify(p: Vector2) -> String:
	if bench.cup.visible and Rect2(-89,-12,178,187).has_point(bench.cup.to_local(p)):
		return "cup"
	for id in ["lime","ice","sparkling","gin","lemon"]:
		var rect: Rect2 = bounds[id]
		if rect.grow(5.).has_point(p-centers[id]):
			return id
	if bench.vat.box.has_point(p):
		return "vat"
	if Rect2(-16,-102,32,204).has_point((p-SPOON).rotated(-SPOON_ANGLE)):
		return "spoon"
	return ""

func update_view(dt: float) -> void:
	if home_time>0.:
		home_time = maxf(0.,home_time-dt/.235)
		if home_time<=0.:
			returning = ""
			bench.sound.play("place_bottle",-11.,randf_range(.96,1.04))
	hover = identify(bench.pointer) if bench.held=="" else ""
	if hover!="":
		tip = hover
	fade = move_toward(fade,1. if hover!="" else 0.,dt*8.)
	Input.set_default_cursor_shape(Input.CURSOR_DRAG if bench.held!="" else (
		Input.CURSOR_POINTING_HAND if hover!="" and hover not in ["vat","spoon"] else Input.CURSOR_ARROW))
	for id in lifts:
		lifts[id] = lerpf(lifts[id],7. if id==hover else 0.,1.-exp(-dt*19.))
	queue_redraw()
	hand.queue_redraw()

func _draw() -> void:
	draw_texture_rect(WOOD,Rect2(0,0,1280,720),false)
	Shadow.paint(self,Vector2(648,563),Vector2(349,17))
	bench.props.draw(self,"mat",Rect2(449,301,396,282))
	draw_spoon()
	Shadow.paint(self,Vector2(1028,591),Vector2(194,18))
	for id in ["gin","lemon","sparkling","ice","lime"]:
		if id in bench.liquids and id!="lime" and (bench.held==id or returning==id):
			continue
		var region: Rect2 = bounds[id]
		var lift: float = lifts[id]
		Shadow.paint(self,HOMES[id]-Vector2(0,3),Vector2(region.size.x*.88,15),lift)
		draw_texture_rect(art[id],Rect2(centers[id]+region.position-Vector2(0,lift),region.size),false)
	if bench.cup.visible:
		var foot: Vector2 = bench.cup.to_global(Vector2(0,164))
		Shadow.paint(self,foot,Vector2(162,17),7. if bench.held=="cup" else 0.)

func draw_hand() -> void:
	if fade>.01:
		var txt: String = TIPS[tip]
		var w := FONT.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x
		hand.draw_string(FONT,Vector2(roundf(640.-w*.5),81),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,23,Color("#55331d",fade))
	if returning!="":
		var f := smoothstep(0.,1.,home_time)
		var pos: Vector2 = centers[returning].lerp(return_pos,f)-Vector2(0,24*sin(f*PI))
		bottle(returning,pos,return_angle*f,f>.12)
	var id: String = bench.held
	if id in ["gin","lemon","sparkling"]:
		bottle(id,bench.grip,bench.angle,true)
	elif id=="ice":
		bench.props.rotated(hand,"ice",bench.pointer,bench.cup.ICE*1.27,-.24)
	elif id=="lime":
		var at: Vector2 = bench.pointer
		var pinch := 0.
		if bench.squeezing:
			pinch = sin(PI*clampf(bench.action_age/.32,0.,1.))
			at = bench.nozzle-Vector2(0,15)
		hand.draw_set_transform(at,-.32,Vector2(1.-.21*pinch,1.+.08*pinch))
		bench.props.draw(hand,"lime",bench.props.centered("lime",Vector2.ZERO,Vector2(62,53)))
		hand.draw_set_transform(Vector2.ZERO)

func bottle(id: String, pos: Vector2, angle: float, opened: bool) -> void:
	hand.draw_set_transform(pos,angle)
	hand.draw_texture_rect(art[id+"_open" if opened else id],bounds[id],false)
	hand.draw_set_transform(Vector2.ZERO)

func put_back(id: String) -> void:
	returning = id
	return_angle = bench.angle
	return_pos = bench.grip
	home_time = 1.

# Temporary small brass spoon. Only a position reference in this prototype.
func draw_spoon() -> void:
	draw_set_transform(SPOON+Vector2(4,6),SPOON_ANGLE)
	draw_line(Vector2(0,-83),Vector2(0,76),Color("#48271752"),8,true)
	draw_set_transform(SPOON+Vector2(4,6)+Vector2(0,78).rotated(SPOON_ANGLE),SPOON_ANGLE,Vector2(1,1.52))
	draw_circle(Vector2.ZERO,16,Color("#48271752"),true,-1,true)
	draw_set_transform(SPOON,SPOON_ANGLE)
	draw_line(Vector2(0,-86),Vector2(0,68),Color("#5e3826"),7,true)
	draw_line(Vector2(0,-86),Vector2(0,68),Color("#bf854d"),4.6,true)
	for i in 32:
		var y := -77.+i*4.2
		draw_line(Vector2(-2,y+2.1),Vector2(2,y),Color("#f9d995"),1.35,true)
	for end in [-88,60]:
		draw_circle(Vector2(0,end),6,Color("#6a402b"),true,-1,true)
		draw_circle(Vector2(-.3,end-1),4.5,Color("#cf9759"),true,-1,true)
		draw_circle(Vector2(-1,end-2),2.2,Color("#ffe8ab"),true,-1,true)
	draw_set_transform(SPOON+Vector2(0,78).rotated(SPOON_ANGLE),SPOON_ANGLE,Vector2(1,1.52))
	for pair in [[15,"#623b26"],[13.5,"#fed390"],[12,"#996139"],[10,"#b87d44"]]:
		draw_circle(Vector2.ZERO,pair[0],Color(pair[1]),true,-1,true)
	draw_arc(Vector2.ZERO,9,.32,2.,19,Color("#ffe4a6"),2.3,true)
	draw_arc(Vector2.ZERO,11,3.,4.7,16,Color("#895239"),1.8,true)
	draw_set_transform(Vector2.ZERO)
