extends RefCounted

var textures: Dictionary = {}

func cut(id: String, texture: Texture2D, area: Rect2) -> void:
	var sprite := AtlasTexture.new()
	sprite.atlas = texture
	sprite.region = area
	sprite.filter_clip = true
	textures[id] = sprite

func size_in(id: String, area: Vector2) -> Vector2:
	var sprite: Texture2D = textures[id]
	var source := sprite.get_size()
	return source * minf(area.x/source.x,area.y/source.y)

func centered(id: String, at: Vector2, area: Vector2) -> Rect2:
	var size := size_in(id,area)
	return Rect2(at-size*.5,size)

func draw(canvas: CanvasItem, id: String, rect: Rect2, tint: Color = Color.WHITE) -> void:
	canvas.draw_texture_rect(textures[id],rect,false,tint)

func rotated(canvas: CanvasItem, id: String, at: Vector2, area: Vector2, angle: float, reset: Vector2 = Vector2.ZERO) -> void:
	canvas.draw_set_transform(at+reset,angle)
	draw(canvas,id,centered(id,Vector2.ZERO,area))
	canvas.draw_set_transform(reset)

func draw_clipped(canvas: CanvasItem, id: String, at: Vector2, area: Vector2,
		angle: float, gate: PackedVector2Array, tint: Color = Color.WHITE) -> void:
	if gate.size() < 3:
		return
	var frame: AtlasTexture = textures[id]
	var size := size_in(id,area)
	var half := size*.5
	var local := Transform2D(angle,at)
	var quad := PackedVector2Array([
		local*Vector2(-half.x,-half.y),local*Vector2(half.x,-half.y),
		local*Vector2(half.x,half.y),local*Vector2(-half.x,half.y)
	])
	var unrotate := local.affine_inverse()
	var atlas_size := frame.atlas.get_size()
	for clipped in Geometry2D.intersect_polygons(quad,gate):
		if clipped.size() < 3:
			continue
		var uv := PackedVector2Array()
		for point: Vector2 in clipped:
			var fraction := (unrotate*point+half)/size
			var pixel := frame.region.position+fraction.clamp(Vector2.ZERO,Vector2.ONE)*frame.region.size
			uv.append((pixel.clamp(frame.region.position+Vector2(.5,.5),frame.region.end-Vector2(.5,.5)))/atlas_size)
		canvas.draw_polygon(clipped,PackedColorArray([tint]),uv,frame.atlas)
