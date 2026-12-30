extends "res://code/bench.gd"

# The whole evening. The bench it inherits is the working side at x 0. The guest
# side lies next to it at x -1280, and a short fade cuts between the two.
# A finished drink is conjured straight onto the bar in front of the guest.
const Front = preload("res://code/front.gd")
const Chapter = preload("res://code/chapter.gd")
const Papers = preload("res://code/papers.gd")
const Enchant = preload("res://code/enchant.gd")
const Glints = preload("res://code/glints.gd")
const Arrive = preload("res://code/arrive.gd")
const Sour = preload("res://code/puppets/sour.gd")
const FOLDER := "res://chapters/01_hearth/"
const FADE := .34
const FRONT_SIZE := .62 # Beside a face the glass is drawn as a guest would hold it.
const FRONT_FOOT := Vector2(-640,592)
const OFFER := .8 # The drink has stopped glittering before the guest takes it.
const NOWHERE := Vector2(-9999,-9999)
const HUSH := 1.1 # Nobody speaks before they are there.
const SIP := 1.1
const TALK := 2.8
const ASKS := 4. # The face that goes with an order.
const CARD := 1.9
const CLOSE_PAIR := 200. # Two people at the bar stand this far off the middle.

var save_path := "user://candlekeep.json" # The checks play with a file of their own.
var chapter := Chapter.new(FOLDER)
var night := 0
var seat := 0
var finished := false # The chapter has been played through once.
var saved := {}
var free := false # Open house: no story, the seven drinks in shuffled rounds.
var bag := []
var guest_id := ""
var drink := ""
var order_text := ""
var after_text := ""
var aside := ""
var aside_on := ""
var aside_start := 6.

var state := "title" # title, card, story, part, enter, waiting, sip, talk, leave, notes, keepsake
var clock := 0.
var story := []
var line := -1
var phase := "" # open or close
var cast := [] # Who is at the bar during a scene.
var speaker := ""

var view := "front"
var next_view := "front"
var fade := 1. # 1 is settled. The cut happens halfway, in the dark.
var screen := Vector2(640,360)
var cup_front := false
var offered := false # The guest has already looked at what stands there.
var reply_requested := false
var away := 0. # Time spent at the working side for this guest.
var refusal := ""
var refusal_age := 9.
var wrong_index := {} # Each guest cycles through their own replies.
var reactions := {}
var sour: Sour
var puff := 9.
var paused := false
var book := false # The recipe book lies open over everything.
var page := 0
var pages := []
var notes := [] # Tonight's remaining notes survive a visit to the recipe book.
var magic := Glints.new() # The glass shines into being in golden dust.
var enchant := Enchant.new() # The finished drink shows its magic, see enchant.gd.
var front := Front.new()
var overlay := CanvasLayer.new()
var paper := Papers.new()
var cheat # The testing sheet, see cheat.gd. Null in an exported game.
var testing := false # Jumped here with it, so the save is left alone.

func _ready() -> void:
	super()
	front.bench = self
	front.position = Vector2(-1280,0)
	front.scale = Vector2.ONE*2./3.
	front.z_index = -2
	add_child(front)
	reactions = Sour.bind_cast(front.puppets)
	magic.z_index = 9
	add_child(magic)
	enchant.bench = self
	add_child(enchant)
	add_child(overlay)
	paper.tavern = self
	overlay.add_child(paper)
	if OS.is_debug_build():
		cheat = load("res://code/cheat.gd").new()
		cheat.tavern = self
		overlay.add_child(cheat)
	recall()
	place_view()

# ---- Saving -------------------------------------------------------------

func recall() -> void:
	var text := FileAccess.get_file_as_string(save_path) if FileAccess.file_exists(save_path) else ""
	var data = JSON.parse_string(text) if text!="" else null
	if not data is Dictionary:
		return
	finished = data.get("finished",false)
	var at := int(data.get("night",-1))
	if at<0 or at>=chapter.nights.size() or not data.get("phase","") in ["open","seats","close"]:
		return
	saved = {"night":at,"seat":clampi(int(data.get("seat",0)),0,chapter.nights[at].seats.size()-1),"phase":data.phase}

# Written beside the old one first, so a crash never leaves half a file.
func keep(where: String, at_seat := -1) -> void:
	if testing:
		return
	saved = {} if where=="" else {"night":night,"seat":seat if at_seat<0 else at_seat,"phase":where}
	var data := saved.duplicate()
	data.finished = finished
	var file := FileAccess.open(save_path+".new",FileAccess.WRITE)
	if file==null:
		push_warning("The game could not be saved.")
		return
	file.store_string(JSON.stringify(data,"\t"))
	file.close()
	if DirAccess.rename_absolute(save_path+".new",save_path)!=OK:
		push_warning("The game could not replace its save.")

# ---- The course of an evening --------------------------------------------

func enter_state(next: String) -> void:
	state = next
	clock = 0.

func start_over() -> void:
	seat = 0
	open_night(0)

func resume() -> void:
	seat = saved.seat
	open_night(saved.night,saved.phase)

func open_night(which: int, where := "open") -> void:
	free = false
	night = which
	if where=="open":
		seat = 0
	lay_out(chapter.stock(night),chapter.nights[night].cups)
	keep(where)
	phase = where
	enter_state("card")

func open_house() -> void:
	free = true
	bag.clear()
	guest_id = ""
	drink = ""
	night = chapter.nights.size()-1
	lay_out(chapter.stock(night),chapter.nights[night].cups)
	next_guest()

func lay_out(stock: Array, cups: Array) -> void:
	table.stock = stock
	tools.visible = "shaker" in stock
	conjure.set_offer(cups)
	clear_bench()

func clear_bench() -> void:
	end_refusal()
	enchant.stop()
	in_flight.clear()
	droplets.clear()
	reserved = 0.
	jet.reset_flow()
	cup.clear()
	cup.hide()
	cup.formed = false
	cup.scale = Vector2.ONE*Glass.DISPLAY_SCALE
	cup.position = cup.rest
	cup_front = false
	conjure.enter(conjure.State.EMPTY)
	spoon.dock = spoon.Dock.CROCK
	tools.empty()

func play_story(lines: Array) -> void:
	story = lines
	line = -1
	cast.clear()
	speaker = ""
	for entry in story:
		if entry[0]!="" and entry[0]!="narr" and not cast.any(func(one): return one.id==entry[0]):
			cast.append({"id":entry[0],"age":-1.,"gone":-1.})
	enter_state("story")
	next_line()
	# The opening narration describes the arrival itself.
	if speaker=="narr" or cast.size()>1:
		for one in cast:
			one.age = 0.

func next_line() -> void:
	line += 1
	if line>=story.size():
		part()
		return
	clock = 0.
	speaker = story[line][0]
	for one in cast:
		if one.id==speaker and one.age<HUSH:
			one.age = maxf(one.age,0.)
			clock = one.age-HUSH
		if one.id==speaker and one.gone>=0. and story[line].size()<3:
			one.gone = -1.
			one.age = 0.
			clock = -HUSH
	if story[line].size()>2:
		for one in cast:
			if one.id==speaker:
				one.gone = 0.

# Whoever is still at the bar goes before the evening moves on.
func part() -> void:
	var left := false
	for one in cast:
		if one.age>=0. and one.gone<0.:
			one.gone = 0.
			left = true
	if left:
		enter_state("part")
	else:
		end_story()

func end_story() -> void:
	if phase=="open":
		phase = "seats"
		seat = 0
		keep("seats")
		next_guest()
	elif night<chapter.nights.size()-1:
		notes = chapter.fresh(night)
		# Tomorrow is safe before the last page is turned.
		var today := night
		night += 1
		seat = 0
		keep("open")
		night = today
		enter_state("notes")
	else:
		finished = true
		keep("")
		enter_state("keepsake")

func close_night() -> void:
	phase = "close"
	play_story(chapter.nights[night].close)

func next_guest() -> void:
	aside_on = ""
	if free:
		pick_free()
	else:
		var item: Dictionary = chapter.nights[night].seats[seat]
		guest_id = item.guest
		drink = item.drink
		order_text = item.order
		after_text = item.after
		aside = item.get("aside","")
		aside_on = item.get("aside_on","")
	aside_start = 6. if aside_on=="" else -1.
	var cups: Array = chapter.nights[night].cups
	if chapter.has(chapter.recipes[drink],"guide"):
		cups = cups.filter(func(id): return conjure.Cups.ALL[id].hang)
	conjure.set_offer(cups)
	refusal_age = 9.
	refusal = ""
	away = 0.
	enter_state("enter")

# Only the relevant gesture can start these lines. Regular chatter still has
# its original delay. The timestamp belongs to the guest, even on a retry.
func step_aside() -> void:
	if aside_start>=0. or aside=="":
		return
	match aside_on:
		"mash":
			if tools.mash==0: return
		"shake":
			if tools.shakes==0: return
		"colour":
			if not cup.mix.amounts.has("pea") or cup.stirred<=0.: return
			if cup.mix.amounts.has("lemon") or cup.mix.amounts.has("lime"): return
		"tea":
			if not (cup.extras.has("sugar") or cup.extras.has("sage") or cup.mix.amounts.has("tea")): return
		_: return
	aside_start = away

func pick_free() -> void:
	if bag.is_empty():
		bag = chapter.order.duplicate()
		bag.shuffle()
		if bag[0]==drink:
			bag.append(bag.pop_front())
	drink = bag.pop_front()
	var regulars: Array = chapter.guests.keys().filter(func(id): return chapter.guests[id].has("free") and id!=guest_id)
	# He only ever wants the one drink.
	if drink!="inkpot_negroni":
		regulars.erase("astarion")
	guest_id = regulars.pick_random()
	var words: Array = chapter.guests[guest_id].free.pick_random()
	order_text = words[0].replace("{酒}",chapter.recipes[drink].name)
	after_text = words[1]
	aside = ""

# The last word is said, by itself or clicked away.
func send_off() -> void:
	enter_state("leave")
	enchant.stop()
	glitter()
	cup.hide()

func served() -> void:
	clear_bench()
	if not free:
		seat += 1
		if seat>=chapter.nights[night].seats.size():
			seat -= 1
			close_night()
			return
	next_guest()

func to_title() -> void:
	paused = false
	book = false
	cancel()
	clear_bench()
	cast.clear()
	view = "front"
	next_view = "front"
	fade = 1.
	place_view()
	if testing:
		testing = false
		finished = false
		saved = {}
		recall()
	enter_state("title")

# Clicking on through the scenes, the notes and the keepsake.
func advance_scene() -> void:
	match state:
		"waiting":
			# A click during the gold sweep waits for the glass to finish
			# changing. The magic continues to run behind the reply.
			if cup_front and enchant.drink!="":
				reply_requested = true
		"sip":
			enter_state("talk")
		"story":
			if clock>.18:
				sound.play("pickup_fruit",-24.)
				next_line()
		"talk":
			if clock>.18:
				sound.play("pickup_fruit",-24.)
				send_off()
		"notes":
			if clock<.3:
				return
			sound.play("pickup_fruit",-20.,.8)
			notes.pop_front()
			clock = 0.
			if notes.is_empty():
				open_night(night+1)
		"keepsake":
			if clock>1.2:
				to_title()

# ---- Hands ---------------------------------------------------------------

func place_view() -> void:
	get_viewport().canvas_transform = Transform2D(0.,Vector2(1280. if view=="front" else 0.,0))

func world(at: Vector2) -> Vector2:
	return get_viewport().canvas_transform.affine_inverse()*at

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		screen = event.position
	if cheat!=null and not paper.confirming_restart and cheat.take(event):
		return
	if event is InputEventKey:
		if event.pressed and not event.echo:
			type_key(event.keycode)
		return
	if paused or book or state in ["title","card","story","notes","keepsake"]:
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and fade>=1.:
			if not paper.press(screen) and not paused and not book:
				advance_scene()
		return
	if view=="front":
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and fade>=1.:
			if state=="waiting" and paper.press(screen):
				return
			advance_scene()
		return
	super(make_input_local(event))

func type_key(key: int) -> void:
	match key:
		KEY_ESCAPE:
			if state=="title" and paper.confirming_restart:
				paper.confirming_restart = false
			elif book:
				book = false
			elif state!="title":
				cancel()
				paused = not paused
		KEY_SPACE, KEY_ENTER:
			if paused or book or fade<1.:
				return
			if state=="waiting" and key==KEY_SPACE and enchant.drink=="":
				switch_view()
			else:
				advance_scene()
		KEY_F11:
			toggle_window()

func toggle_window() -> void:
	var full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)

func open_book(id := "") -> void:
	cancel()
	pages = chapter.order.duplicate() if free or finished else chapter.known(night)
	page = maxi(0,pages.find(id))
	book = true
	sound.play("pickup_fruit",-20.,.8)

func busy() -> bool:
	return held!="" or one_shot or squeezing or vat.vessel.visible or tools.serving!="" or not in_flight.is_empty() \
		or not droplets.is_empty() or conjure.state in [conjure.State.FORMING,conjure.State.FADING,conjure.State.TURNING]

func switch_view() -> void:
	if fade<1. or state!="waiting" or busy():
		return
	conjure.close()
	next_view = "back" if view=="front" else "front"
	fade = 0.

func cut() -> void:
	view = next_view
	place_view()
	pointer = world(screen) if view=="back" else NOWHERE
	offered = false
	if view=="back" and refusal=="wrong":
		vat.invited = 1.1
	end_refusal()
	var had := cup_front
	cup_front = view=="front" and cup.present and can_empty()
	# Served as it should be, even if she forgot the glass herself.
	if cup_front and conjure.strains():
		cup.become("martini")
	if cup_front!=had:
		if cup_front:
			spoon.dock = spoon.Dock.CROCK
		appear()

# Where a cup stands in front of the guest, whatever its height.
func standing(foot: Vector2) -> Vector2:
	return foot-Vector2(0,cup.foot*Glass.DISPLAY_SCALE*FRONT_SIZE)

func appear() -> void:
	enchant.stop()
	reply_requested = false
	cup.scale = Vector2.ONE*Glass.DISPLAY_SCALE*(FRONT_SIZE if cup_front else 1.)
	front.orb.wake()
	cup.position = standing(FRONT_FOOT) if cup_front else cup.rest
	cup.rotation = 0.
	glitter()
	if cup_front and chapter.verdict(drink,cup)=="":
		enchant.begin(drink)

func glitter() -> void:
	puff = 0.
	magic.burst(cup.position+Vector2(0,cup.foot*.46)*cup.scale.y,62.*cup.scale.x,cup.foot*cup.scale.y)

func wants_turn() -> bool:
	return drink=="library_martini"

func press() -> void:
	if fade<1. or state!="waiting":
		return
	if held=="" and paper.press(screen):
		return
	super()

# She sets it down and the guest takes it from there. Once for every time the
# hostess turns round with something in the glass.
func offer_drink() -> void:
	offered = true
	refusal = chapter.verdict(drink,cup)
	refusal_age = 0.
	if refusal=="wrong":
		var replies: Array = chapter.guests[guest_id].wrong
		wrong_index[guest_id] = (int(wrong_index.get(guest_id,-1))+1)%replies.size()
		sour = reactions.get(chapter.guests[guest_id].art)
		if sour!=null:
			sour.start()
			table.cup_shadow = FRONT_FOOT
	elif refusal=="":
		# Save the next order now. Keep the current seat on screen through
		# the reaction and departure, including if the player hurries it.
		if not free:
			if seat+1<chapter.nights[night].seats.size():
				keep("seats",seat+1)
			else:
				keep("close")
		sound.play("place",-13.)
		enter_state("talk" if reply_requested else "sip")

func stop_tasting() -> void:
	if sour!=null:
		sour.stop()
		sour = null
		table.cup_shadow = Vector2.INF
		cup.rotation = 0.
		cup.scale = Vector2.ONE*Glass.DISPLAY_SCALE*FRONT_SIZE
		cup.position = standing(FRONT_FOOT)

func end_refusal() -> void:
	stop_tasting()
	refusal = ""
	refusal_age = 9.

func waiting_line() -> String:
	if offered and refusal=="wrong":
		return chapter.guests[guest_id].wrong[wrong_index[guest_id]]
	if offered and refusal=="short":
		return chapter.guests[guest_id].short
	return order_text

func move_cup(dt: float) -> float:
	if sour!=null:
		return sour.lift(cup,front,FRONT_FOOT,Glass.DISPLAY_SCALE*FRONT_SIZE,refusal_age)
	return 0. if cup_front else super(dt)

func _process(delta: float) -> void:
	var dt := minf(delta,.05)
	if fade<1.:
		var before := fade
		fade = minf(1.,fade+dt/FADE)
		if before<.5 and fade>=.5:
			cut()
	paper.step(dt)
	# The wrong drink stays in "waiting" so the player can turn back
	# immediately. The face and the cup share the same pausable clock.
	if sour==null:
		front.step(dt)
	elif not paused and not book and not (cheat!=null and cheat.open):
		sour.before(refusal_age)
		front.step(dt)
		sour.after()
	if cheat!=null:
		cheat.step(dt)
	if paused or book or (cheat!=null and cheat.open and not busy()):
		return
	puff += dt
	enchant.advance(dt)
	magic.step(dt)
	super(delta)
	if sour!=null:
		sour.tip_surface(cup)
		if refusal_age>=Sour.END:
			stop_tasting()
	if state=="waiting" and cup.present and cup.dress=="" and not busy() and chapter.recipes[drink].has("dress") and chapter.verdict(drink,cup)=="":
		cup.wear(chapter.recipes[drink].dress)
	clock += dt
	refusal_age += dt
	if state=="waiting" and view=="back":
		away += dt
		step_aside()
	for one in cast:
		if one.age>=0.:
			one.age += dt
		if one.gone>=0.:
			one.gone += dt
	match state:
		"card":
			if clock>=CARD:
				start_phase()
		"story":
			if story[line].size()>2 and clock>Arrive.GO+.1:
				next_line()
		"part":
			if clock>=Arrive.GO:
				end_story()
		"enter":
			if clock>=Arrive.COME:
				enter_state("waiting")
		"waiting":
			if cup_front and not offered and fade>=1. and puff>=OFFER and (enchant.done() or (reply_requested and enchant.age>=Enchant.SHOW)):
				offer_drink()
		"sip":
			if clock>=SIP:
				enter_state("talk")
		"talk":
			if clock>=TALK:
				send_off()
		"leave":
			if clock>=Arrive.GO:
				served()
	if paper.hot!="":
		Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND)

func start_phase() -> void:
	if phase=="seats":
		next_guest()
	else:
		play_story(chapter.nights[night][phase])

# ---- Who is at the bar -----------------------------------------------------

# Horizontal shift in window pixels, and lean, of the guest being served.
func pose() -> Dictionary:
	var x := 0.
	var lean := 0.
	if state=="sip":
		lean = -.045*sin(PI*clampf(clock/SIP,0.,1.))
	if refusal=="short":
		lean = .045*sin(PI*clampf(refusal_age/.8,0.,1.))
	return {"x":x,"lean":lean}

func person(id: String, x: float, lean := 0.) -> Dictionary:
	var item: Dictionary = chapter.guests[id]
	return {"art":item.art,"mid":item.mid,"sink":item.sink,"x":x,"lean":lean}

# A raised brow with the order, a smile once it has gone down. Only jointed guests show it.
func mood() -> String:
	if state=="waiting" and clock<ASKS and refusal!="wrong":
		return "brow"
	return "smile" if state in ["talk","leave"] else "calm"

func people() -> Array:
	if state in ["enter","waiting","sip","talk","leave"]:
		var now := pose()
		var one := person(guest_id,now.x,now.lean)
		one.mood = mood()
		match state:
			"enter": one.merge(Arrive.coming(clock))
			"waiting": one.merge(Arrive.coming(clock+Arrive.COME))
			"leave": one.merge(Arrive.leaving(clock))
			_: one.merge(Arrive.coming(99.))
		return [one]
	var list := []
	if state in ["story","part"]:
		for i in cast.size():
			var one: Dictionary = cast[i]
			if one.age<0.:
				continue
			var spot := 0. if cast.size()==1 else (CLOSE_PAIR if i%2 else -CLOSE_PAIR)
			var who := person(one.id,spot)
			who.merge(Arrive.leaving(one.gone) if one.gone>=0. else Arrive.coming(one.age))
			list.append(who)
	return list
