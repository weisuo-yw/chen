extends "res://checks/hands.gd"

# Run at 60 fps. Each row is an actual order, one of the five glasses,
# and the ingredient the guest did not ask for.
const ORDERS := [
	["tourist",3,1,"punch","aromatic"],
	["astarion",4,4,"rocks","sparkling"],
	["courier",0,0,"flute","bitter"],
	["librarian",3,3,"teacup","bitter"],
	["guard",0,4,"martini","bitter"]
]
var film: FileAccess
var film_size := Vector2i.ZERO
var written := 0

func run() -> void:
	await open_from()
	if "capture" in OS.get_cmdline_user_args():
		var dir := OS.get_environment("QA")
		if dir.is_empty() or DisplayServer.get_name()=="headless":
			quit(2)
			return
		film = FileAccess.open(dir.path_join("service.rgba"),FileAccess.WRITE)
		if film==null:
			quit(2)
			return
		bench.cheat.hide()
	for row in ORDERS:
		await serve_wrong(row)
	if film:
		film.close()
		ok(written==312*5,"captured %d game frames"%written)
	await interrupt()
	await open_house()

func serve_wrong(row: Array) -> void:
	var id: String = row[0]
	bench.to_title()
	bench.seat = row[2]
	bench.open_night(row[1],"seats")
	await frames(225)
	ok(bench.guest_id==id and bench.state=="waiting" and bench.sour==null,id+" ordered")
	var saved := FileAccess.get_file_as_string(SAVE)
	await swap()
	await pick(row[3])
	await pour("gin",over(),44)
	if id=="astarion":
		await portion("ice",over())
		await pour("bitter",over(),36)
	await pour(row[4],over(),54)
	if id=="librarian":
		await pour("tea",over(),54)
	var cup = bench.cup
	var amounts: Dictionary = cup.mix.amounts.duplicate()
	var volume: float = cup.volume
	var ice: int = cup.pieces.size()
	ok(bench.chapter.verdict(bench.drink,cup)=="wrong" and cup.kind==row[3],id+" wrong "+cup.kind)
	if film:
		RenderingServer.render_loop_enabled = true
	await swap()
	await offered()
	var clip = bench.sour
	ok(clip!=null and clip.id==id and bench.refusal=="wrong" and bench.enchant.drink=="",id+" tastes the wrong drink")
	if clip==null:
		return
	var doll = clip.actor
	var changes := {}
	for part in clip.bands:
		changes[part] = [0]
	var clean := true
	var contact := false
	var throat := Vector2.ZERO
	var drop := Vector2.ZERO
	for i in 312:
		await process_frame
		if i==54 and not film:
			# The shortest possible random interval after the sip blink.
			doll.next_blink = 3.
		if film:
			await RenderingServer.frame_post_draw
			var frame := root.get_texture().get_image()
			if frame.get_format()!=Image.FORMAT_RGBA8:
				frame.convert(Image.FORMAT_RGBA8)
			if written==0:
				film_size = frame.get_size()
				print("CAPTURE ",film_size," RGBA at 60 fps")
			if frame.get_size()==film_size and film.store_buffer(frame.get_data()):
				written += 1
		for part in changes:
			if changes[part].back()!=clip.levels[part]:
				changes[part].append(clip.levels[part])
		clean = clean and bench.state=="waiting" and bench.seat==row[2] and bench.pose().x==0. and cup.present
		if clip.elapsed>.02 and clip.elapsed<2.76:
			clean = clean and doll.blink<0. and doll.brow==0. and doll.mood=="calm"
		if cup.rotation<-.2219:
			var rim: Vector2 = cup.cup.lip*Vector2(-47./88.,-7./16.)
			contact = contact or cup.to_global(rim).distance_to(bench.front.to_global(clip.glass_lip()))<.05
		if id=="guard":
			for j in 2:
				var name_ := "throat_high" if j==0 else "throat_low"
				if throat[j]==0. and doll.bones[name_].position.y<doll.rest[name_].y-doll.rest.head.y-6.:
					throat[j] = clip.elapsed
		if id=="tourist" and absf(clip.elapsed-.71)<.01:
			for j in 2:
				var tip := "tip_left" if j==0 else "tip_right"
				var local := Vector2(-149 if j==0 else 149,-46)
				var p: Vector2 = doll.bones.head.global_transform.affine_inverse()*doll.bones[tip].global_transform*local
				drop[j] = p.y-(doll.rest[tip].y+local.y-doll.rest.head.y)
	if film:
		RenderingServer.render_loop_enabled = false
	await frames(6)
	ok(clean and contact,id+" rim meets mouth, no blink or shake over the reaction")
	for part in changes:
		var mesh: Polygon2D = clip.bands[part]
		ok(changes[part]==[0,1,2,3,2,1,0] and not mesh.visible and mesh.get_bone_count()==1 and
			mesh.get_node(mesh.skeleton)==doll.skeleton,id+" "+part+" all exposures and recovery")
	if id=="tourist":
		ok(drop.x>56. and drop.y>56. and drop.x<92. and drop.y<92.,"ears droop from tips "+str(drop))
	if id=="guard":
		ok(throat.x>.5 and absf(throat.y-throat.x-.145)<.02,"swallow follows the eyes "+str(throat))
	ok(bench.sour==null and bench.refusal=="wrong" and bench.waiting_line()==bench.chapter.guests[id].wrong[0] and
		bench.wrong_index[id]==0 and bench.table.cup_shadow==Vector2.INF,id+" same reply, no looping")
	ok(cup.rotation==0. and cup.position==bench.standing(bench.FRONT_FOOT) and cup.volume==volume and
		cup.mix.amounts==amounts and ice==cup.pieces.size(),id+" glass and ingredients returned")
	ok(FileAccess.get_file_as_string(SAVE)==saved,id+" same checkpoint")

func interrupt() -> void:
	# Re-offer the guard's glass. Freeze it both at the mouth and mid-swallow.
	await swap()
	await swap()
	await offered()
	var clip = bench.sour
	if clip==null:
		ok(false,"second tasting")
		return
	await frames(72)
	await key(KEY_ESCAPE)
	var glass: Transform2D = bench.cup.transform
	var time: float = bench.refusal_age
	await frames(24)
	ok(bench.paused and time==bench.refusal_age and glass==bench.cup.transform,"pause holds the raised glass")
	await key(KEY_ESCAPE)
	await frames(44)
	bench.open_book()
	var high: Bone2D = clip.actor.bones.throat_high
	var at := high.position
	await frames(24)
	ok(bench.book and at==high.position and clip.levels.mouth==3,"book holds the swallow")
	await key(KEY_ESCAPE)
	await key(KEY_SPACE)
	await frames(27)
	ok(bench.view=="back" and bench.refusal=="" and bench.sour==null and
		bench.cup.position==bench.cup.rest and bench.cup.rotation==0. and
		clip.bands.values().all(func(p): return not p.visible) and high.position==high.rest.origin,
		"turning away clears layers, glass and throat")
	await empty()
	await key(KEY_F2)
	await swap()
	await offered()
	await frames(144)
	ok(bench.state=="talk" and bench.sour==null and clip.actor.smile==1. and
		clip.actor.pieces.eyes_smile.visible,"correct retry gets the approved smile")

func open_house() -> void:
	bench.to_title()
	bench.open_house()
	await frames(140)
	await swap()
	await pick("rocks")
	await pour("aromatic" if bench.drink!="inkpot_negroni" and bench.drink!="library_martini" else "sparkling",over(),60)
	await swap()
	await offered()
	await frames(119)
	var clip = bench.sour
	ok(bench.free and clip!=null and clip.levels.mouth==3,"free play uses the same reactions")
	bench.to_title()
	ok(bench.sour==null and bench.refusal=="" and bench.cup.rotation==0. and
		clip!=null and clip.bands.values().all(func(p): return not p.visible),"title clears an interrupted expression")
