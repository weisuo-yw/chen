extends SceneTree
# Windowed regression for bottle tracking; use --fixed-fps 60.
const LIP := Vector2(645,286)
var scene
var failures := 0
var pos := Vector2.ZERO

func _initialize() -> void:
	call_deferred("test")

func expect(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:
		failures += 1

func move(p: Vector2) -> void:
	pos = p
	var e := InputEventMouseMotion.new()
	e.position = p
	root.push_input(e,true)

func button(on: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = pos
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = on
	root.push_input(e,true)

func frames(n: int) -> void:
	for i in n:
		await process_frame

func test() -> void:
	DisplayServer.window_set_input_event_callback(func(_e): pass)
	scene = load("res://bench.tscn").instantiate()
	root.add_child(scene)
	await frames(6)
	for id in ["lemon","gin","sparkling"]:
		move(scene.table.centers[id])
		button(true)
		move(LIP)
		await frames(13)
		var old: Vector2 = scene.grip
		var delta := Vector2(22.,-9.)
		move(LIP+delta)
		await frames(1)
		var error: float = (scene.grip-old-delta).length()
		expect(error<.1,id+" pointer displacement error "+str(snappedf(error,.01))+" px")
		if id!="sparkling":
			await frames(60)
			var total: float = scene.cup.volume
			var angle: float = scene.angle
			move(LIP-Vector2(160,0))
			await frames(14)
			move(LIP)
			await frames(18)
			expect(angle==0. and scene.angle==0. and scene.cup.volume==total,id+" stays upright / no repeat; end angle "+str(roundi(rad_to_deg(angle))))
		else:
			move(LIP-Vector2(118,0))
			await frames(15)
			var boundary := 0
			for x in range(118,0,-2):
				move(LIP-Vector2(x,0))
				await frames(1)
				if scene.angle>.0001:
					boundary = x
					break
			await frames(15)
			var breaks := 0
			var touched := false
			for i in 20:
				move(LIP-Vector2(boundary+(-3 if i%2==0 else 9),0))
				await frames(1)
				if not scene.flowing or not scene.jet.running:
					breaks += 1
				touched = touched or scene.tilt<.9999
			expect(boundary>0 and not touched and breaks==0,"soda edge +/- jitter at "+str(boundary)+" px, interrupted frames "+str(breaks))
			move(LIP-Vector2(140,0))
			await frames(14)
			expect(not scene.flowing and scene.angle==0.,"clear exit ends flow and rights bottle")
		button(false)
		await frames(24)
	# Interrupt an active measured dose while still holding the mouse.
	for release_now in [false,true]:
		var total: float = scene.cup.volume
		move(scene.table.centers.gin)
		button(true)
		move(LIP)
		await frames(16)
		expect(scene.flowing,"gin starts before pull-away")
		move(LIP+Vector2(165,10))
		if release_now:
			button(false)
		await frames(15)
		expect(not scene.flowing and scene.angle==0.,"no off-target stream; release on same frame="+str(release_now))
		move(LIP)
		await frames(34)
		expect(is_equal_approx(scene.cup.volume-total,scene.Mix.SHOT) and is_zero_approx(scene.reserved) and not scene.one_shot,"one complete shot on early exit")
		button(false)
		await frames(25)
	move(scene.table.centers.lemon)
	button(true)
	for k in 5:
		move(LIP)
		await frames(4)
		move(LIP+Vector2(130,0))
		await frames(12)
		expect(not scene.committed and scene.angle==0.,"crossing before tilt completes does not commit")
	button(false)
	await frames(18)
	print("RESULT failures=",failures)
	scene.shutdown(1 if failures else 0)
