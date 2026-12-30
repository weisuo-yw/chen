extends SceneTree
# Hands for scripted play: real mouse events, so everything is done as a player
# would. Points are those of the working side.
var SAVE := "user://check-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var bench
var cursor := Vector2.ZERO
var bad := 0
func _initialize() -> void:
	DisplayServer.window_set_input_event_callback(func(_e): pass)
	root.size = Vector2i(1280,720)
	# All five nights and open house together exceed 900 simulated seconds.
	create_timer(1500.,true,false,true).timeout.connect(quit.bind(3))
	# Nothing needs to be seen, and undrawn frames are fast. Needs --fixed-fps 60.
	RenderingServer.render_loop_enabled = false
	DirAccess.make_dir_recursive_absolute(OS.get_user_data_dir())
	await run()
	DirAccess.remove_absolute(SAVE)
	print("RESULT failures=",bad)
	bench.shutdown(bad)
func run() -> void:
	pass
func ok(v: bool, s: String) -> void:
	print("ok   " if v else "FAIL ",s)
	if not v: bad += 1
func frames(n: int) -> void:
	for i in n: await process_frame
func move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p; e.relative = p-cursor; cursor = p
	root.push_input(e,true)
func glide(p: Vector2, n := 14) -> void:
	var a := cursor
	for i in n:
		move(a.lerp(p,(i+1.)/n)); await process_frame
func button(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = cursor; e.button_index = MOUSE_BUTTON_LEFT; e.pressed = down
	root.push_input(e,true)
func click(p: Vector2) -> void:
	await glide(p,8); button(true); await frames(2); button(false); await frames(2)
func pick(id: String) -> void:
	await click(Vector2(640,551)); await frames(24)
	await click(bench.conjure.ghost_box(id).get_center()); await frames(56)
func pour(id: String, at: Vector2, n: int) -> void:
	await glide(bench.table.centers[id],10); button(true); await glide(at,20); await frames(n)
	await glide(bench.table.centers[id]+Vector2(0,30),14); button(false); await frames(34)
func spot(id: String) -> Vector2:
	if id in ["spoon","shaker"]: return Vector2(416,378) if id=="spoon" else bench.tools.SHAKER
	if id in bench.table.BUNDLES: return bench.table.BUNDLES[id].get_center()
	if id=="muddler": return bench.table.MUDDLER_GRIP.get_center()
	return bench.table.centers[id]
func portion(id: String, at: Vector2) -> void:
	await glide(spot(id),10); button(true); await glide(at,16); button(false); await frames(42)
func lip() -> Vector2: return bench.cup.position
func over() -> Vector2: return lip()+Vector2(4,-12)
func tin() -> Vector2: return bench.tools.RIM+Vector2(0,-14)
func fill(id: String) -> void:
	for i in 4:
		if bench.cup.volume>=.702: break
		await pour(id,over(),100)
func stir() -> void:
	await glide(Vector2(409,432),10); button(true)
	var c = bench.cup
	await glide(c.to_global(Vector2(0,-40)),12)
	for i in 340:
		if c.stirred>=1.: break
		var w: float = c.wave.wall_width(c.wave.bottom*.7)*.55
		var deep: float = lerpf(c.wave.mean_height,c.wave.bottom,.72)
		move(c.to_global(Vector2(sin(i*.32)*w,deep))); await process_frame
	await glide(c.to_global(Vector2(0,-60)),8)
	await glide(Vector2(409,432),12); button(false); await frames(20)
func shake() -> void:
	await glide(bench.tools.SHAKER,10); button(true)
	var a := Vector2(520,330)
	await glide(a,10)
	for i in 10:
		await glide(a+Vector2(0,60 if i%2==0 else -20),9)
	await glide(lip()+Vector2(0,30),14); button(false); await frames(110)
func mash() -> void:
	await glide(spot("muddler"),10); button(true); await glide(tin()+Vector2(0,-6),14)
	for i in 6:
		await glide(tin()+Vector2(0,22),6); await glide(tin()+Vector2(0,-4),6)
	await glide(spot("muddler"),12); button(false); await frames(20)
func empty() -> void:
	await glide(lip()+Vector2(0,60),10); button(true); await glide(bench.Vat.TARGET.get_center(),16); await frames(6); button(false); await frames(150)
func drink(id: String) -> void:
	match id:
		"emerald_door":
			await pick("flute"); await portion("lime",over()); await pour("gin",over(),44); await fill("sparkling")
		"library_martini":
			await pick("rocks"); await pour("gin",over(),44); await pour("aromatic",over(),24); await portion("ice",over()); await portion("ice",over()); await stir()
			await click(lip()+Vector2(0,60)); await frames(70); await portion("sage",over())
		"inkpot_negroni":
			await pick("rocks"); await pour("gin",over(),44); await pour("aromatic",over(),24); await pour("bitter",over(),24); await portion("ice",over()); await portion("ice",over()); await stir(); await portion("tarragon",over())
		"necromancer":
			await pick("rocks"); await portion("fennel",tin()); await pour("gin",tin(),44); await pour("lemon",tin(),24); await portion("ice",tin()); await portion("ice",tin()); await shake()
		"astral_plane":
			await pick("rocks"); await pour("gin",over(),44); await portion("pea",over()); await stir()
			await glide(Vector2(409,432),10); button(true); await glide(lip()+Vector2(-40,-6),14); button(false); await frames(20)
			var s: int = bench.spoon.side()
			var m = bench.cup.to_global(Vector2(bench.spoon.lip_tip(s).x-s*bench.spoon.CATCH_SPAN*.5,0)) if s!=0 else over()
			await pour("lemon",Vector2(m.x,lip().y-12),70)
			await frames(60)
		"magic_jar":
			await pick("punch"); await portion("berry",tin()); await mash(); await pour("gin",tin(),44); await pour("bitter",tin(),24); await shake(); await fill("sparkling")
		"candlekeep_tea":
			await pick("teacup"); await portion("sugar",over()); await portion("sage",over()); await pour("gin",over(),44); await fill("tea")
func hit(id: String) -> void:
	for i in 60:
		if bench.paper.lay_buttons().has(id): break
		await frames(1)
	await click(bench.paper.lay_buttons()[id].get_center())
func swap() -> void:
	await hit("tab"); await frames(26)
# In front of the guest nothing is done by hand. Wait until the drink is judged.
func offered() -> void:
	for i in 420:
		if bench.offered: break
		await frames(1)
func story() -> void:
	while bench.state in ["story","part"]:
		await frames(20)
		await click(Vector2(640,400))
func key(code: int) -> void:
	var e := InputEventKey.new()
	e.keycode = code; e.pressed = true
	root.push_input(e,true)
	await frames(2)
# Leave this copy of the game and open another from the given save.
func open_from(text := "") -> void:
	if bench!=null:
		bench.queue_free()
		await frames(3)
	if text!="":
		var file := FileAccess.open(SAVE,FileAccess.WRITE)
		file.store_string(text)
		file.close()
	bench = load("res://tavern.tscn").instantiate()
	bench.save_path = SAVE
	root.add_child(bench)
	await frames(8)
