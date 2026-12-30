extends "res://checks/hands.gd"

# --path . --script res://checks/five_guests.gd --fixed-fps 60
# Use the chapter's own scenes and seats, including its real pause and F2.
const PARTS := {
	"keeper":["forelock","ponytail","key"],
	"student_a":["curl_left","curl_right","stars"],
	"student_b":["hat","feather","tassel"],
	"smith":["braid_left","braid_center","braid_right"],
	"librarian":["quill","beard","ribbon_red","ribbon_green","ribbon_gold"]
}
var rigs := {}

func run() -> void:
	await open_from()
	for id in PARTS:
		var present: bool = bench.front.puppets.has(id)
		ok(present,id+" registered at startup")
		if not present:
			return
		var doll = bench.front.puppets[id].doll
		rigs[id] = doll
		ok(not doll.visible and doll.skeleton.get_bone_count()==doll.bones.size() and
			doll.bones.size()>=9,id+" jointed and offstage")
		for part in ["torso","head"]+PARTS[id]:
			var piece = doll.pieces.get(part)
			ok(piece is Polygon2D and piece.texture!=null and piece.get_bone_count()>0 and
				piece.get_node_or_null(piece.skeleton)==doll.skeleton,id+" bound "+part)
	if bad:
		return
	await scene(0,["keeper"])
	await scene(2,["student_a","student_b"])
	await scene(3,["smith"])
	await service()

func jump(night: int, stop: int) -> void:
	bench.cheat.jump(bench.cheat.visit.bind(night,stop))

func check_seats(ids: Array, action: String) -> void:
	var front = bench.front
	var people: Array = bench.people()
	ok(people.size()==ids.size(),action+" cast size")
	for i in ids.size():
		var id: String = ids[i]
		var doll = rigs[id]
		var slot = front.guests[i]
		var x: float = front.MIDDLE
		if ids.size()==2:
			x += (-1. if i==0 else 1.)*bench.CLOSE_PAIR*1.5
		var pos := Vector2(x,front.FLOOR+14.+bench.chapter.guests[id].sink)
		ok(i<people.size() and people[i].art==id and doll.is_visible_in_tree() and
			doll.get_parent()==slot.body and doll.position.is_equal_approx(pos) and
			doll.scale.is_equal_approx(Vector2.ONE*front.TALL/1298.),id+" "+action+" in seat "+str(i))
		ok(doll.play==action and doll.light.get_shader_parameter("seat")==x and
			doll.light.get_shader_parameter("ring")==slot.arrive.edge() and
			(slot.arrive.edge().z< -800. if action=="" else slot.arrive.live() and
			slot.arrive.edge().z>0. and slot.arrive.edge().z<905.),id+" follows own gold ring")

func check_reset(ids: Array) -> void:
	for id in ids:
		var doll = rigs[id]
		ok(doll.play=="arrive" and doll.mood=="calm" and doll.gaze==0. and
			doll.smile==0. and doll.brow==0. and absf(doll.head_angle.x)<.01 and
			absf(doll.shoulder_angle.x)<.01,id+" return starts at rest")

func check_pair() -> void:
	var a = rigs.student_a
	var b = rigs.student_b
	ok(a.room!=b.room and a.light!=b.light and a.skeleton!=b.skeleton and
		a.position.x<b.position.x,"students have independent lighting and skeletons")
	if DisplayServer.get_name()=="headless":
		return
	# hands.gd normally suppresses drawing. Render the actual pair together
	# and compare their occupied bounds in the front's coordinate system.
	RenderingServer.render_loop_enabled = true
	await frames(3)
	await RenderingServer.frame_post_draw
	var left: Rect2i = a.room.get_texture().get_image().get_used_rect()
	var right: Rect2i = b.room.get_texture().get_image().get_used_rect()
	RenderingServer.render_loop_enabled = false
	var edge_a: float = a.position.x+(left.end.x/a.SAMPLE-a.BORDER.x-a.ANCHOR.x)*a.scale.x
	var edge_b: float = b.position.x+(right.position.x/b.SAMPLE-b.BORDER.x-b.ANCHOR.x)*b.scale.x
	ok(left.has_area() and right.has_area() and edge_a<edge_b,"both students drawn without overlap")

func scene(night: int, ids: Array) -> void:
	jump(night,0)
	await frames(48)
	check_seats(ids,"arrive")
	await key(KEY_ESCAPE)
	var before: float = rigs[ids[0]].travel_time
	var edge: Vector3 = bench.front.guests[0].arrive.edge()
	await frames(12)
	ok(bench.paused and before==rigs[ids[0]].travel_time and
		edge==bench.front.guests[0].arrive.edge(),"pause holds arrival and gold together")
	await key(KEY_ESCAPE)
	await frames(105)
	check_seats(ids,"")
	if ids.size()==2:
		await check_pair()
	for i in ids.size():
		var doll = rigs[ids[i]]
		ok(doll.mood=="calm" and doll.brow==0. and doll.smile==0.,ids[i]+" no order in story")
		doll.look(1. if i==0 else -1.)
	await frames(53)
	for i in ids.size():
		var doll = rigs[ids[i]]
		ok(doll.head_angle.x*(1. if i==0 else -1.)>1.5 and doll.bones.head.position.is_zero_approx(),
			ids[i]+" turns about own collar")
	# Cut the glance short by revisiting the same cast in the closing scene.
	jump(night,bench.chapter.nights[night].seats.size()+1)
	await frames(8)
	check_reset(ids)
	await frames(143)
	check_seats(ids,"")
	for i in bench.story.size():
		await key(KEY_ENTER)
		await frames(13)
	ok(bench.state=="part","closing dialogue sends the cast away")
	check_seats(ids,"leave")
	await frames(85)
	ok(bench.state=="notes" and ids.all(func(id): return not rigs[id].visible),
		"cast clears the bar before the next night")

func service() -> void:
	var doll = rigs.librarian
	jump(0,2)
	await frames(48)
	check_seats(["librarian"],"arrive")
	await frames(110)
	ok(bench.guest_id=="librarian" and bench.state=="waiting" and doll.play=="" and
		doll.brow==1. and doll.pieces.brow_2.visible,"librarian orders after arriving")
	await frames(202)
	ok(doll.mood=="calm" and not doll.pieces.brow_2.visible,"order expression settles")
	await key(KEY_F2)
	await offered()
	ok(bench.state=="sip" and bench.refusal=="" and doll.smile==0.,"correct drink starts sip")
	await frames(82)
	ok(bench.state=="talk" and doll.smile==0.,"savour before the smile")
	await frames(62)
	ok(doll.smile==1. and doll.pieces.eyes_smile.visible and doll.pieces.mouth_smile.visible,
		"librarian smiles with eyes and mouth")
	await key(KEY_ENTER)
	await frames(22)
	check_seats(["librarian"],"leave")
	await frames(72)
	ok(not doll.visible and bench.guest_id=="tourist","next guest replaces the librarian")
	jump(1,2)
	await frames(8)
	check_reset(["librarian"])
