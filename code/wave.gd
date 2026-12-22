extends RefCounted

const POINTS := 24
const HALF_SPAN := 98.0
# Painted tumbler inner wall in pixels, relative to the centre of the lip.
const BOTTOM := 152.
const WALL: Array[Vector2] = [
	Vector2(71,0), Vector2(83,18), Vector2(82,42),
	Vector2(75,90), Vector2(69,130), Vector2(63,152)
]
const cavity_offset := 0.
var wall := WALL
var offsets := PackedFloat32Array()
var velocities := PackedFloat32Array()
var force := PackedFloat32Array()
var mean_height := BOTTOM

func _init() -> void:
	offsets.resize(POINTS)
	velocities.resize(POINTS)
	force.resize(POINTS)

func reset() -> void:
	offsets.fill(0.)
	velocities.fill(0.)
	mean_height = BOTTOM

func step(dt: float, fill: float, horizontal_accel: float) -> void:
	mean_height = lerpf(mean_height, BOTTOM * (1. - fill), 1. - exp(-dt*23.))
	var push := clampf(horizontal_accel / 1500.0, -1.0, 1.0) * 16.0
	for i in POINTS:
		var h := offsets[i]
		var left := offsets[maxi(0, i-1)]
		var right := offsets[mini(POINTS-1, i+1)]
		var lean := push * (point_x(i)-cavity_offset) / HALF_SPAN
		force[i] = (lean - h) * 125.0 + (left + right - 2.0*h) * 435.0 - velocities[i] * 12.5
	for i in POINTS:
		velocities[i] = clampf(velocities[i] + force[i] * dt, -560.0, 560.0)
		var limit := minf(19.,maxf(0.,minf(mean_height - 10., BOTTOM - mean_height)*.68))
		offsets[i] = clampf(offsets[i] + velocities[i] * dt, -limit, limit)

func disturb(x: float, speed: float) -> void:
	var local_x := x - cavity_offset
	var index := clampi(roundi((local_x + HALF_SPAN) / (HALF_SPAN * 2.0) * (POINTS-1)), 0, POINTS-1)
	velocities[index] += speed
	if index > 0:
		velocities[index-1] += speed * .36
	if index < POINTS-1:
		velocities[index+1] += speed * .36

func point_x(index: int) -> float:
	return cavity_offset + lerpf(-HALF_SPAN, HALF_SPAN, float(index)/(POINTS-1))

func height_at(x: float) -> float:
	var local_x := x - cavity_offset
	var index := clampf((local_x + HALF_SPAN)/(HALF_SPAN*2.0)*(POINTS-1), 0.0, POINTS-1)
	var left := floori(index)
	return mean_height + lerpf(offsets[left], offsets[mini(left+1, POINTS-1)], index-left)

func silhouette() -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in wall:
		result.append(Vector2(cavity_offset + p.x, p.y))
	var bot: Vector2 = wall.back()
	var bot_ry := clampf(bot.x * 0.08, 2.0, 4.8)
	for s in range(1, 8):
		var a := PI * float(s) / 8.0
		result.append(Vector2(cavity_offset + cos(a) * bot.x, bot.y + sin(a) * bot_ry))
	for i in range(wall.size()-1, -1, -1):
		result.append(Vector2(cavity_offset - wall[i].x, wall[i].y))
	return result

# Same symmetric profile on the CPU and in the fragment shaders, including
# the rounded foot. Physics keeps the painted collision silhouette.
func inner_wall(inset: float) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in wall:
		result.append(Vector2(p.x-inset,p.y))
	result[0].y += inset
	var base := result[-1]
	var rise := clampf(wall.back().x*.08,2.,4.8)
	for i in range(1,5):
		var a := PI*.125*i
		result.append(Vector2(maxf(0.,cos(a)*base.x),base.y+sin(a)*rise))
	return result

func intersections(cavity: PackedVector2Array) -> Vector2:
	var path := PackedVector2Array()
	for i in POINTS:
		path.append(Vector2(point_x(i),mean_height+offsets[i]))
	# Intersection includes every wave knot and wall segment. Never join
	# separate runs with a line across a dry pocket at low fill.
	var span := Vector2(cavity_offset,cavity_offset)
	for run in Geometry2D.intersect_polyline_with_polygon(path,cavity):
		var a: float = run[0].x
		var b: float = run[-1].x
		if absf(b-a)>span.y-span.x:
			span = Vector2(minf(a,b),maxf(a,b))
	return span

func wall_right(height: float) -> float:
	return cavity_offset + wall_width(height)

func wall_left(height: float) -> float:
	return cavity_offset - wall_width(height)

func wall_width(height: float) -> float:
	for i in range(1, wall.size()):
		if height <= wall[i].y:
			return lerpf(wall[i-1].x, wall[i].x, inverse_lerp(wall[i-1].y, wall[i].y, height))
	return wall.back().x

# Opposing, weighted velocities of the wet spring nodes isolate the first
# lateral mode. A rising level or a drop striking the centre cancels out.
func lateral_speed() -> float:
	var width := wall_width(mean_height)-1.5
	var velocity := 0.
	var weights := 0.
	for i in range(POINTS/2):
		var arm := absf(point_x(i))
		if arm<=width:
			velocity += arm*(velocities[POINTS-1-i]-velocities[i])
			weights += 2.*arm
	return velocity/maxf(1.,weights)
