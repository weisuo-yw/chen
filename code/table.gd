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
	"cup":"宽口杯","vat":"软泥缸   ·   清空","lime":"青柠角","ice":"方冰","spoon":"吧勺   ·   搅拌 / 挂壁",
	"drawer":"橡木抽屉   ·   点击开合"}
var bench
var cup_shadow := Vector2.INF # Where the glass stood before a guest raised it.
var art := {}
var bounds := {}
var centers := {}
var lifts := {}
var hover := ""
var tip := ""
var notice_left := 0.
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

func on_cup(p: Vector2) -> bool:
	return bench.cup.visible and Rect2(-89,-12,178,187).has_point(bench.cup.to_local(p))

func identify(p: Vector2) -> String:
	if bench.drawer.on_face(p):
		return "drawer"
	var stored: String = bench.drawer.item_at(p)
	if stored!="":
		return stored
	if bench.spoon.hit(p):
		return "spoon"
	if on_cup(p):
		return "cup"
	for id in ["lime","ice","sparkling","gin","lemon"]:
		var rect: Rect2 = bounds[id]
		if rect.grow(5.).has_point(p-centers[id]):
			return id
	if bench.vat.box.has_point(p):
		return "vat"
	return ""

func notice(message: String) -> void:
	tip = message
	notice_left = 1.35

func update_view(dt: float) -> void:
	if home_time>0.:
		home_time = maxf(0.,home_time-dt/.235)
		if home_time<=0.:
			returning = ""
			bench.sound.play("place_bottle",-11.,randf_range(.96,1.04))
	hover = identify(bench.pointer) if bench.held=="" else ""
	notice_left = maxf(0.,notice_left-dt)
	var hinting := notice_left>0.
	if not hinting:
		if bench.held=="spoon":
			tip = bench.spoon.hint()
			hinting = true
		elif bench.drawer.accepts(bench.pointer,bench.held):
			tip = "松手收进抽屉"
			hinting = true
		elif hover!="":
			tip = TIPS[hover]
			hinting = true
	fade = move_toward(fade,1. if hinting else 0.,dt*8.)
	Input.set_default_cursor_shape(Input.CURSOR_DRAG if bench.held!="" else (
		Input.CURSOR_POINTING_HAND if hover!="" and hover!="vat" else Input.CURSOR_ARROW))
	for id in lifts:
		lifts[id] = lerpf(lifts[id],7. if id==hover and bench.drawer.item_at(bench.pointer)=="" else 0.,1.-exp(-dt*19.))
	queue_redraw()
	hand.queue_redraw()

func _draw() -> void:
	# Preserve the working surface pixel-for-pixel down to the feet of the
	# objects. Bring the carved front edge up to the drawer's fixed sill.
	var sill: float = bench.drawer.OPENING.position.y
	var wood_size := WOOD.get_size()
	var join := 551.
	var source_y := join*wood_size.y/720.
	draw_texture_rect_region(WOOD,Rect2(0,0,1280,join),Rect2(0,0,wood_size.x,source_y))
	draw_texture_rect_region(WOOD,Rect2(0,join,1280,sill-join),Rect2(0,source_y,wood_size.x,890.-source_y))
	var apron := Rect2(0,890,wood_size.x,51)
	draw_texture_rect_region(WOOD,Rect2(0,sill,1280,51),apron)
	draw_set_transform(Vector2(0,720),0.,Vector2(1,-1))
	draw_texture_rect_region(WOOD,Rect2(0,0,1280,50),apron)
	draw_set_transform(Vector2.ZERO)
	Shadow.paint(self,Vector2(648,563),Vector2(349,17))
	bench.props.draw(self,"mat",Rect2(449,301,396,282))
	bench.spoon.draw_on_mat(self)
	Shadow.paint(self,Vector2(1028,591),Vector2(194,18))
	for id in ["gin","lemon","sparkling","ice","lime"]:
		if id in bench.liquids and id!="lime" and (bench.held==id or returning==id):
			continue
		var region: Rect2 = bounds[id]
		var lift: float = lifts[id]
		Shadow.paint(self,HOMES[id]-Vector2(0,3),Vector2(region.size.x*.88,15),lift)
		draw_texture_rect(art[id],Rect2(centers[id]+region.position-Vector2(0,lift),region.size),false)
	if cup_shadow!=Vector2.INF:
		var raised: Vector2 = bench.cup.to_global(Vector2(0,bench.cup.foot))
		var height := 16.*smoothstep(0.,180.,cup_shadow.y-raised.y)
		Shadow.paint(self,cup_shadow,Vector2(bench.cup.cup.base,14)*bench.cup.scale,height)
	elif bench.cup.visible:
		var foot: Vector2 = bench.cup.to_global(Vector2(0,164))
		Shadow.paint(self,foot,Vector2(162,17),7. if bench.held=="cup" else 0.)

func draw_hand() -> void:
	if fade>.01:
		var txt := tip
		var w := FONT.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x
		hand.draw_string(FONT,Vector2(roundf(640.-w*.5),81),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,23,Color("#55331d",fade))
	if returning!="":
		var f := smoothstep(0.,1.,home_time)
		var pos: Vector2 = centers[returning].lerp(return_pos,f)-Vector2(0,24*sin(f*PI))
		bottle(returning,pos,return_angle*f,f>.12)
	var id: String = bench.held
	if id in ["gin","lemon","sparkling"]:
		bottle(id,bench.grip,bench.angle,true)
	elif id=="spoon":
		bench.spoon.draw_hand(hand)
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
