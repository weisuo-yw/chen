extends Node2D

# Only the tray and its contents slide under the fixed counter. The moving
# front has its own hit area; a partly exposed tray is never actionable.
const OAK = preload("res://assets/art/drawer_oak.png")
const Shadow = preload("res://code/ground_shadows.gd")
const FACE := Rect2(48,134,1441,122)
const BED := Rect2(45,413,1446,150)
const PLATE := Rect2(175,736,617,153)
const BAIL := Rect2(1000,737,300,174)
const OPENING := Rect2(402,619,476,58)
const SLOTS := {"spoon":Rect2(26,0,219,58), "ice":Rect2(249,0,85,58), "lime":Rect2(338,0,107,58)}
var bench
var stock := {"ice":1,"lime":1}
var taken := ""
var opened := false
var travel := 0.
var panel := Node2D.new()
var tray := Node2D.new()
var warmth := 0.

func _ready() -> void:
	var mask := Control.new()
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mask.clip_contents = true
	mask.position = OPENING.position
	mask.size = OPENING.size
	add_child(mask)
	mask.add_child(tray)
	tray.draw.connect(draw_tray)
	panel.draw.connect(draw_panel)
	add_child(panel)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	advance(0.)

func accessible() -> bool:
	return opened and travel == 1.

func on_face(p: Vector2) -> bool:
	return Rect2(panel.position,Vector2(OPENING.size.x,42)).has_point(p)

func item_at(p: Vector2) -> String:
	if not accessible() or not OPENING.has_point(p):
		return ""
	var local := p-OPENING.position
	if bench.spoon.stored() and SLOTS.spoon.has_point(local):
		return "spoon"
	for id in stock:
		if stock[id]>0 and SLOTS[id].has_point(local):
			return id
	return ""

func accepts(p: Vector2, id: String) -> bool:
	return accessible() and OPENING.grow(5.).has_point(p) and (id=="spoon" or stock.has(id))

func take(id: String) -> void:
	if stock.has(id) and accessible() and stock[id]>0:
		stock[id] -= 1
		taken = id

func finish(id: String, used: bool, put_away: bool) -> void:
	# Like the tabletop supplies, the drawer holds loose portions. A missed
	# drop or right-click restores a portion taken from here.
	if not used and (taken==id or put_away):
		stock[id] += 1
	taken = ""

func advance(dt: float) -> void:
	travel = move_toward(travel,1. if opened else 0.,dt/.28)
	var rise := OPENING.size.y*smoothstep(0.,1.,travel)
	tray.position.y = rise-OPENING.size.y
	tray.visible = rise>0.
	panel.position = OPENING.position+Vector2(0,rise)
	var hot: bool = on_face(bench.pointer) and bench.held==""
	warmth = move_toward(warmth,1. if hot else 0.,dt*9.)
	if tray.visible:
		tray.queue_redraw()
	panel.queue_redraw()

func draw_tray() -> void:
	tray.draw_texture_rect_region(OAK,Rect2(Vector2.ZERO,OPENING.size+Vector2(0,2)),BED)
	var glow := Shadow.ambient_texture()
	for id in SLOTS:
		var center: Vector2 = SLOTS[id].get_center()+Vector2(0,4)
		if bench.held==id and accepts(bench.pointer,id):
			tray.draw_texture_rect(glow,Rect2(center-SLOTS[id].size*.5,SLOTS[id].size),false,Color("#ffbd61",.6))
		if id=="spoon":
			if bench.spoon.stored():
				bench.spoon.paint(tray,center,-PI*.5+.05,.94,true)
			continue
		var shown := mini(3,stock[id])
		for i in shown:
			var xy := center+Vector2(13*(i-(shown-1)*.5),-4*(i%2))
			var size := Vector2(37,37) if id=="ice" else Vector2(50,43)
			Shadow.paint(tray,xy+Vector2(0,13),Vector2(size.x,9))
			bench.props.rotated(tray,id,xy,size,-.18+i*.21)

func draw_panel() -> void:
	var width := OPENING.size.x
	var face := Rect2(0,0,width,39)
	panel.draw_texture_rect_region(OAK,face.grow(2.),FACE,Color("#492514",.6))
	panel.draw_texture_rect_region(OAK,face,FACE,Color("#f3e6dc"))
	var center := Vector2(width*.5,16)
	var plaque := Rect2(center-Vector2(42,10.5),Vector2(84,21))
	panel.draw_texture_rect(Shadow.ambient_texture(),plaque.grow(10),false,Color("#e8832a",.54*warmth))
	var metal := Color("#dfc59e").lerp(Color("#fff3d6"),warmth)
	panel.draw_texture_rect_region(OAK,plaque,PLATE,metal)
	var bail := Rect2(center-Vector2(23,3.5),Vector2(46,24.+1.6*sin(travel*PI)))
	panel.draw_texture_rect_region(OAK,Rect2(bail.position+Vector2(1.5,2),bail.size),BAIL,Color("#431d11",.66))
	panel.draw_texture_rect_region(OAK,bail,BAIL,metal)
