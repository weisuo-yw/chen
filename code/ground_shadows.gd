extends RefCounted

const BROWN := Color("#4a2e1b")
const CONTACT_ALPHA := .38
const AMBIENT_ALPHA := .18
const OFFSET := Vector2(6,8)
static var contact: Texture2D
static var ambient: Texture2D

static func ambient_texture() -> Texture2D:
	if not is_instance_valid(ambient):
		ambient = make_shadow(.29)
	return ambient

static func paint(canvas: CanvasItem, foot: Vector2, size: Vector2, lift: float = 0.) -> void:
	if not is_instance_valid(contact):
		contact = make_shadow(.69)
	var spread := size*Vector2(1.21,2.35)+Vector2(1.8,.52)*lift
	var tight := Vector2(size.x,clampf(size.y*.4,2.,4.))
	canvas.draw_texture_rect(ambient_texture(),Rect2(foot+OFFSET+Vector2(.55,.28)*lift-spread*.5,spread),false,Color(BROWN,AMBIENT_ALPHA))
	canvas.draw_texture_rect(contact,Rect2(foot-tight*.5,tight),false,Color(BROWN,CONTACT_ALPHA*(1.-.06*lift)))

static func make_shadow(core: float) -> ImageTexture:
	var mask := Image.create_empty(128,64,false,Image.FORMAT_RGBA8)
	for y in mask.get_height():
		for x in mask.get_width():
			var p := Vector2((float(x)+.5)/64.0-1.0,(float(y)+.5)/32.0-1.0)
			var alpha := 1.0-smoothstep(core,1.0,p.length())
			mask.set_pixel(x,y,Color(1,1,1,alpha))
	return ImageTexture.create_from_image(mask)
