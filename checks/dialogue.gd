extends "res://checks/hands.gd"
# --headless --path . --script res://checks/dialogue.gd --fixed-fps 60

func run() -> void:
	await open_from()
	bench.cheat.jump(bench.cheat.visit.bind(0,0))
	await frames(20)
	ok(bench.speaker=="narr" and bench.people().size()==1,"the keeper arrives during the narration")
	await click(Vector2(640,400))
	ok(bench.speaker=="keeper" and bench.clock<0.,"an early click still lets the keeper arrive")
	await frames(60)
	ok(bench.clock>0. and bench.story[bench.line][1]=="晚上好，女士。我……刚才还在门外。","the new opening follows the arrival")
	for seat in 5:
		await check_replies(seat)
	await check_tea()

func visit(night: int, seat: int) -> void:
	bench.cheat.jump(bench.cheat.visit.bind(night,seat+1))
	await frames(100)
	ok(bench.waiting_line()==bench.order_text and bench.order_text!="",bench.guest_id+" starts with the order")
	await swap()

func check_replies(seat: int) -> void:
	await visit(0,seat)
	var id: String = bench.guest_id
	var guest: Dictionary = bench.chapter.guests[id]
	await pick("rocks")
	await pour("gin",over(),44)
	await swap()
	await offered()
	ok(bench.refusal=="short" and bench.waiting_line()==guest.short and guest.short!="",id+" asks for the rest")
	await swap()
	await portion("sage" if bench.drink=="inkpot_negroni" else "tarragon",over())
	var seen := {}
	for i in 4:
		await swap()
		await offered()
		var words: String = bench.waiting_line()
		await frames(12)
		ok(bench.refusal=="wrong" and bench.seat==seat and words==guest.wrong[i%3] and words==bench.waiting_line(),id+" rejection %d"%(i+1))
		seen[words] = true
		await swap()
		ok(bench.waiting_line()==bench.order_text,id+" clears the refusal on return")
	ok(seen.size()==3 and not seen.has(guest.short),id+" has three distinct wrong-drink replies")

func check_tea() -> void:
	await visit(3,0)
	await pick("teacup")
	await frames(420)
	ok(bench.aside_on=="tea" and bench.aside_start<0.,"no tea remark while the cup sits empty")
	await portion("sugar",over())
	ok(bench.paper.aside_strength()>0.,"adding sugar starts the tea remark")
	await portion("sage",over())
	await pour("gin",over(),44)
	await swap()
	await offered()
	ok(bench.refusal=="short" and bench.waiting_line()==bench.chapter.guests.courier.short,"the courier waits for tea")
	await swap()
	await fill("tea")
	await swap()
	await offered()
	await frames(75)
	ok(bench.state=="talk" and bench.refusal=="" and bench.after_text==bench.chapter.nights[3].seats[0].after,"finishing the same cup earns the tea reply")
