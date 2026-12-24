extends RefCounted

# One utensil, one resting place. While it is held the previous dock is
# remembered only for cancellation, never drawn or hit-tested.
enum Dock { LEFT = -1, MAT = 0, RIGHT = 1, DRAWER = 2 }
const HOME := Vector2(791,434)
const ANGLE := .27
# Shared scale for the working spoon. The drawer keeps its fitted icon.
const SIZE_FACTOR := 1.35
const INSIDE_SCALE := .82*SIZE_FACTOR
const CATCH_SPAN := 40.*SIZE_FACTOR
const TRICKLE_TIME := .16
const BOWL_CENTER := 78.
const BOWL_RADIUS := 15.
const BOWL_ASPECT := 1.52
const TIP_REACH := (BOWL_CENTER+BOWL_RADIUS*BOWL_ASPECT)*INSIDE_SCALE
# Source pixels on the two transparent illustrations. Anchor the metal,
# never the padded canvas. The working tip is also the depth probe.
const MAIN_ART := preload("res://assets/art/spoon_main.png")
const HANG_ART := preload("res://assets/art/spoon_hang.png")
const MAIN_TIP := Vector2(443,1739)
const MAIN_COLLAR := Vector2(443,1260)
const MAIN_FINIAL := Vector2(443,99)
const MAIN_REACH := BOWL_CENTER+BOWL_RADIUS*BOWL_ASPECT
const MAIN_SCALE := (94.+MAIN_REACH)/(MAIN_TIP.y-36.)
# Both poses use the same painted handle at the same scale. Match the
# reverse bowl's major axis (448 source px from collar to rounded tip)
# to the front. The forgiving catch zone is independent of the artwork.
const CUP_SCALE := MAIN_SCALE*INSIDE_SCALE
const HANG_TIP := Vector2(976,1332)
const HANG_SCALE := CUP_SCALE*(MAIN_TIP.y-MAIN_COLLAR.y)/448.
const LENGTH := HANG_SCALE*360.
const CLIP_SEAT := Vector2(231,426)
const COLLAR := Vector2(616,1073)
const SHAFT_AXIS := Vector2(503,959)
const HOOK_PIVOT := Vector2(246,426)
const HOOK_SCALE := 1.5
const BOWL_CENTRE_PX := Vector2(792,1246)
const BOWL_AXES_PX := Vector2(218,107)
# Match the warmer reverse painting to the handle's yellow brass.
const BACK_BRASS := Color(1.,1.04,1.11)
# Join just beneath the brass collar. The overlap hides the seam during rotation.
const MAIN_HANDLE := Rect2(370,20,146,1259)
const BOWL_OUTLINE := [Vector2(557,1123),Vector2(685,1056),Vector2(1000,1056),
	Vector2(1000,1410),Vector2(557,1410)]
const HOOK_OUTLINE := [Vector2(182,394),Vector2(215,394),Vector2(224,401),
	Vector2(255,409),Vector2(261,426),Vector2(228,444),Vector2(228,529),Vector2(182,529)]
# Contact path over the crown of the metal, x=616..976 in 20 px steps.
const BACK_Y := [1138.,1136.,1136.,1139.,1144.,1151.,1159.,1168.,1178.,1189.,
	1201.,1213.,1226.,1240.,1255.,1271.,1288.,1307.,1332.]
const STIR_SPEED := 135. # cup pixels per second at normal stirring speed
const STROKE_WINDOW := .070
var stroke_age := 0.
var glint := 0.
var bench
var dock := Dock.MAT
var tracking := false
var last := Vector2.ZERO
var reference := Vector2.ZERO
var turning := false
var travel := 0.
var sweep := 0.
var last_dx := 0.
var carried := HOME
var tilt := ANGLE
var immersed := false

func stored() -> bool:
	return bench.held!="spoon" and dock==Dock.DRAWER

func side() -> int:
	if bench.held!="spoon" and dock in [Dock.LEFT,Dock.RIGHT]:
		return dock
	return 0

func near_cup(p: Vector2) -> bool:
	return bench.cup.visible and p.y>=-26. and p.y<=162. and absf(p.x)<=bench.cup.wave.wall_width(clampf(p.y,0.,152.))+13.

func rim(p: Vector2) -> int:
	if near_cup(p) and absf(p.x)>=bench.cup.wave.wall_width(clampf(p.y,0.,152.))*.74:
		return 1 if p.x>0. else -1
	return 0

func center_for(bowl: Vector2, angle: float) -> Vector2:
	return bowl-Vector2(0,BOWL_CENTER*INSIDE_SCALE).rotated(angle)

# All geometry is in glass coordinates. The outer point follows the local
# wave, while the shallow convex back extends inward under the bottle.
func lip_tip(edge: int) -> Vector2:
	var cup = bench.cup
	var y: float = cup.wave.mean_height
	for i in 2:
		y = cup.wave.height_at(edge*(cup.wave.wall_width(y)-5.))
	# Stay clear of the front lip at high fill, even with a fresh foam cap.
	y = clampf(y-8.-cup.foam*7.,42.,134.)
	return Vector2(edge*(cup.wave.wall_width(y)-3.4),y)

func on_back(tip: Vector2, u: float) -> Vector2:
	# Project the painted ridge first, then intersect it with the vertical jet.
	var pose := hang_pose(tip)
	var edge := signf(tip.x)
	var x := tip.x-edge*LENGTH*(1.-u)
	var right := tip
	for i in range(BACK_Y.size()-2,-1,-1):
		var left := pose*Vector2(616.+i*20.,BACK_Y[i])
		if (x-left.x)*edge>=0.:
			return left.lerp(right,inverse_lerp(left.x,right.x,x))
		right = left
	return Vector2(x,right.y)

func hang_pose(tip: Vector2) -> Transform2D:
	var edge := signf(tip.x)
	# Use the mean level for tilt so tiny waves never whip the finial.
	var pitch := -edge*deg_to_rad(19.)*(1.-smoothstep(44.,120.,bench.cup.wave.mean_height))
	var pose := Transform2D(pitch,Vector2(edge,1.)*HANG_SCALE,0.,tip)
	return pose.translated_local(-HANG_TIP)

func handle_pose(pose: Transform2D) -> Transform2D:
	# Rotate the same handle on either wall without reversing its twist.
	var axis := pose.basis_xform(SHAFT_AXIS).normalized()*CUP_SCALE
	return Transform2D(axis.orthogonal(),axis,pose*COLLAR).translated_local(-MAIN_COLLAR)

func clip_pose(pose: Transform2D) -> Transform2D:
	# Slide the hook along the twisted shaft to meet the painted rear lip.
	# Its inner saddle follows the rim ellipse even as the bowl rises.
	var axis := pose.basis_xform(SHAFT_AXIS)
	var hook := Transform2D(pose.x*HOOK_SCALE,pose.y*HOOK_SCALE,pose*HOOK_PIVOT).translated_local(-HOOK_PIVOT)
	for i in 4:
		var seat := hook*CLIP_SEAT
		var x := seat.x/91.
		var rim_y := 11.-19.5*sqrt(maxf(0.,1.-x*x))
		hook = hook.translated(axis*((rim_y-seat.y)/axis.y))
	return hook

func catch_side(source: Vector2, entering := false) -> int:
	var edge := side()
	if edge==0 or not bench.cup.visible:
		return 0
	var p: Vector2 = bench.cup.to_local(source)
	var tip := lip_tip(edge)
	# Both the entry band and its slightly wider hold band stay entirely
	# above the painted back and inside the mouth's clear aperture.
	var pad := 2.5 if entering else 0.
	var u := 1.-(tip.x-p.x)*edge/CATCH_SPAN
	if absf(p.x)>bench.cup.wave.wall[0].x-5.-pad:
		return 0
	if u<.04+pad/CATCH_SPAN or u>.93-pad/CATCH_SPAN or p.y>catch_point(edge,p.x).y-5.:
		return 0
	return edge

func catch_point(edge: int, x: float) -> Vector2:
	var tip := lip_tip(edge)
	return on_back(tip,clampf(1.-(tip.x-x)*edge/LENGTH,0.,1.))

func hit(point: Vector2) -> bool:
	if bench.held=="spoon":
		return false
	if dock==Dock.MAT:
		return Rect2(-16,-102,32,204).has_point((point-HOME).rotated(-ANGLE)/SIZE_FACTOR)
	var edge := side()
	if edge==0 or not bench.cup.visible:
		return false
	var p: Vector2 = bench.cup.to_local(point)
	var tip := lip_tip(edge)
	var pose := hang_pose(tip)
	var finial := handle_pose(pose)*MAIN_FINIAL
	var collar := pose*COLLAR
	var socket := clip_pose(pose)*CLIP_SEAT
	var bowl_point := (pose.affine_inverse()*p-BOWL_CENTRE_PX).rotated(-.53)/BOWL_AXES_PX
	return (p.distance_to(Geometry2D.get_closest_point_to_segment(p,finial,collar))<11.*SIZE_FACTOR
		or p.distance_to(socket)<14.
		or p.distance_to(Geometry2D.get_closest_point_to_segment(p,collar,on_back(tip,0.)))<10.
		or bowl_point.length_squared()<=1.
		or p.distance_to(catch_point(edge,p.x))<12.*SIZE_FACTOR)

func begin() -> void:
	stroke_age = 0.
	tracking = false
	sweep = 0.
	last_dx = 0.
	immersed = false
	if dock==Dock.MAT:
		carried = HOME
		tilt = ANGLE
	elif dock==Dock.DRAWER:
		carried = bench.drawer.OPENING.position+bench.drawer.SLOTS.spoon.get_center()+Vector2(0,4)
		tilt = -PI*.5+.05
	else:
		tilt = -.48*dock
		carried = bench.cup.to_global(center_for(on_back(lip_tip(dock),.5),tilt))
		immersed = true
	sample(bench.pointer)

func sample(point: Vector2) -> void:
	var p: Vector2 = bench.cup.to_local(point)
	if not near_cup(p) or (bench.cup.volume<=0. and bench.cup.pieces.is_empty()):
		tracking = false
		return
	if not tracking:
		stroke_age = 0.
		tracking = true
		last = p
		reference = Vector2.ZERO
		turning = false
		travel = 0.
		return
	var delta := p-last
	if delta.length()<2.:
		return
	last = p
	# A straight approach to the lip must not count as a stir. Require a
	# deliberate change of direction, either a circle or a return stroke.
	if reference.length()<13.:
		reference += delta
		return
	if not turning:
		if reference.normalized().dot(delta.normalized())>.25:
			return
		turning = true
	travel += delta.length()
	if travel<9.:
		return
	sweep += travel
	travel = 0.
	if absf(delta.x)>.6:
		last_dx = signf(delta.x)

func advance(dt: float) -> void:
	var aligned := false
	if side()!=0:
		if bench.held=="lime" and not bench.squeezing:
			aligned = bench.can_squeeze()
		elif bench.held in bench.BOTTLES:
			aligned = bench.over_lip or (bench.picked_by_click and not bench.down and bench.in_pour_zone(bench.pointer,false))
	glint = lerpf(glint,1. if aligned else 0.,1.-exp(-dt*24.))
	# Preserve the existing ripple and ice impulses. Only active stroke
	# time can blend pigment; a fast jump cannot buy extra mixing time.
	var work := 0.
	stroke_age = minf(STROKE_WINDOW,stroke_age+dt)
	if sweep>0.:
		bench.cup.stir(minf(sweep,90.),last.x,last_dx,dt)
		work = minf(stroke_age,sweep/STIR_SPEED)
		stroke_age = 0.
		sweep = 0.
	if bench.held!="spoon":
		return
	# Ease the bowl down into the drink and up towards the rim. Crossing
	# the wall band mid-stroke must not teleport the handle to its hook.
	var p: Vector2 = bench.cup.to_local(bench.pointer)
	var target: Vector2 = bench.pointer-Vector2(0,36.*SIZE_FACTOR).rotated(ANGLE)
	var angle := ANGLE
	var inside := near_cup(p)
	if inside:
		var edge := rim(p)
		var wave = bench.cup.wave
		var x := clampf(p.x,-44.,44.)
		var surface_y: float = wave.height_at(x)
		var depth := maxf(0.,wave.BOTTOM-surface_y)
		# Guide the distal end of the painted bowl. Skimming is possible even
		# with a thin float, and a low layer is reachable in a shallow drink.
		var reach := clampf((p.y-surface_y)/maxf(1.,depth*.93),.018,1.)
		var tip_y := surface_y+reach*depth
		angle = clampf(p.x*.0016+.09,-.10,.16)
		if edge!=0:
			var near_rim := smoothstep(.74,1.,absf(p.x)/wave.wall_width(clampf(p.y,0.,152.)))
			var back := on_back(lip_tip(edge),.5)
			x = lerpf(x,back.x,near_rim)
			tip_y = lerpf(tip_y,back.y,near_rim)
			angle = lerpf(angle,-edge*.48,near_rim)
		var bowl := Vector2(x,tip_y-BOWL_RADIUS*BOWL_ASPECT*INSIDE_SCALE*cos(angle))
		target = bench.cup.to_global(center_for(bowl,angle))
	carried.x = lerpf(carried.x,target.x,1.-exp(-dt*34.))
	carried.y = lerpf(carried.y,target.y,1.-exp(-dt*(19. if inside else 32.)))
	tilt = lerp_angle(tilt,angle,1.-exp(-dt*22.))
	var local: Vector2 = bench.cup.to_local(carried)
	immersed = inside and absf(local.x)<76.
	if work>0. and immersed and tracking and turning:
		# Use the eased pose actually drawn this frame, not the cursor target.
		var tip := local+Vector2(0,TIP_REACH).rotated(tilt)
		bench.cup.mix_at(tip,work)

func release(point: Vector2) -> void:
	var edge := rim(bench.cup.to_local(point))
	if bench.drawer.accepts(point,"spoon"):
		dock = Dock.DRAWER
	elif edge!=0:
		dock = edge
		bench.table.notice("吧勺已挂好   ·   对准勺背上方缓流")
	else:
		dock = Dock.MAT

func hint() -> String:
	if bench.drawer.accepts(bench.pointer,"spoon"):
		return "松手收进抽屉"
	var p: Vector2 = bench.cup.to_local(bench.pointer)
	if rim(p)!=0:
		return "松手挂勺   ·   沿杯壁滴入"
	if near_cup(p):
		if bench.cup.volume<=0.:
			return "靠近杯壁松手挂勺"
		if bench.cup.stirred>=1.:
			return "已搅匀"
		return "在杯中绕圈或来回搅动"
	return "拖入杯中搅拌   ·   贴杯壁松手挂勺"

# Follow the same back as the painted spoon, then round the narrow gap
# to the inside of the wall. The increasing tangent ends in the liquid.
func runoff(edge: int, source_x: float, t: float) -> Vector2:
	var tip := lip_tip(edge)
	var start_u := clampf(1.-(tip.x-source_x)*edge/LENGTH,0.,1.)
	var bend := .68
	if t<bend:
		return on_back(tip,lerpf(start_u,.935,t/bend))
	var a := on_back(tip,.935)
	# The near tip can dip into a full glass. End the visible trickle there
	# rather than curling back up from below the surface.
	var y := maxf(a.y+1.,bench.cup.wave.height_at(tip.x)+1.)
	var end := Vector2(edge*(bench.cup.wave.wall_width(y)-4.),y)
	return a.bezier_interpolate(a+Vector2(edge*2.,.8),end-Vector2(0,3.),end,(t-bend)/(1.-bend))

func draw_bead(canvas: Node2D, p: Vector2, hue: Color, r: float) -> void:
	# A single quad and continuous signed contour, including the tapered tip.
	var half := Vector2(1.36,2.)*r
	canvas.draw_polygon(PackedVector2Array([p-half,p+Vector2(half.x,-half.y),p+half,p+Vector2(-half.x,half.y)]),
		PackedColorArray([hue]),PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]))

func draw_runoff(canvas: Node2D, edge: int, x: float, hue: Color, head: float, tail: float) -> void:
	const STEPS := 32
	head = minf(head,1.)
	if head-tail<.001:
		return
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var previous := runoff(edge,x,tail)
	for i in STEPS+1:
		var u := float(i)/STEPS
		var t := lerpf(tail,head,u)
		var p := runoff(edge,x,t)
		var after := runoff(edge,x,minf(1.,t+.016))
		var normal := (after-previous).normalized().orthogonal()
		var w := lerpf(2.6,1.65,t)*(.5+.5*smoothstep(0.,.12,head-tail))
		vertices.append(p-normal*w)
		vertices.append(p+normal*w)
		uv.append(Vector2(2.,u))
		uv.append(Vector2(3.,u))
		if i<STEPS:
			var j := i*2
			indices.append_array(PackedInt32Array([j,j+1,j+2,j+2,j+1,j+3]))
		previous = p
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),indices,vertices,PackedColorArray([hue]),uv)

# Submit vertices in glass space so the cavity shader can clip the brass
# against the same walls as the water. Only UVs use artwork coordinates.
func stamp(canvas: Node2D, texture: Texture2D, region: Rect2, pose: Transform2D, color := Color.WHITE) -> void:
	var uv := PackedVector2Array([region.position,Vector2(region.end.x,region.position.y),
		region.end,Vector2(region.position.x,region.end.y)])
	draw_piece(canvas,texture,uv,pose,color)

func draw_piece(canvas: Node2D, texture: Texture2D, pixels: PackedVector2Array, pose: Transform2D, color := Color.WHITE) -> void:
	var points := pose*pixels
	var uv := Transform2D(0.,Vector2.ONE/texture.get_size(),0.,Vector2.ZERO)*pixels
	canvas.draw_polygon(points,PackedColorArray([color]),uv,texture)

func draw_clip(canvas: Node2D) -> void:
	var edge := side()
	if edge!=0:
		var hook := clip_pose(hang_pose(lip_tip(edge)))
		draw_piece(canvas,HANG_ART,PackedVector2Array(HOOK_OUTLINE),hook,BACK_BRASS)

func paint_hook(canvas: Node2D, edge: int) -> void:
	var tip := lip_tip(edge)
	var pose := hang_pose(tip)
	draw_piece(canvas,HANG_ART,PackedVector2Array(BOWL_OUTLINE),pose,BACK_BRASS)
	stamp(canvas,MAIN_ART,MAIN_HANDLE,handle_pose(pose))
	if glint>.01:
		var light := PackedVector2Array()
		for i in range(4,29):
			light.append(on_back(tip,float(i)/32.)+Vector2.DOWN*1.6)
		canvas.draw_polyline(light,Color("#ffae54",.11*glint),11.,true)
		canvas.draw_polyline(light,Color("#ffd181",.24*glint),5.,true)
		canvas.draw_polyline(light,Color("#fff5cf",.46*glint),1.2,true)

func draw_on_mat(canvas: Node2D) -> void:
	if dock==Dock.MAT and bench.held!="spoon":
		paint(canvas,HOME,ANGLE,SIZE_FACTOR,true)

func draw_hand(canvas: Node2D) -> void:
	if not immersed:
		paint(canvas,carried,tilt,SIZE_FACTOR,false)

func draw_in_cup(canvas: Node2D) -> void:
	if bench.held=="spoon":
		if immersed:
			paint(canvas,bench.cup.to_local(carried),tilt,INSIDE_SCALE,false)

func draw_on_surface(canvas: Node2D) -> void:
	var edge := side()
	if edge!=0:
		paint_hook(canvas,edge)

func paint(canvas: Node2D, at: Vector2, angle: float, factor: float, shadow: bool) -> void:
	var tip := at+Vector2.DOWN.rotated(angle)*(MAIN_REACH*factor)
	var pose := Transform2D(angle,Vector2.ONE*(MAIN_SCALE*factor),0.,tip).translated_local(-MAIN_TIP)
	var region := Rect2(295,20,296,1736)
	if shadow:
		stamp(canvas,MAIN_ART,region,pose.translated(Vector2(4,6)),Color("#602e155c"))
	stamp(canvas,MAIN_ART,region,pose)
