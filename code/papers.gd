extends Node2D

# Everything written on paper: speech, the order ticket, the recipe book, the
# title and the pause slip. All of it sits in window pixels above both views.
const Cups = preload("res://code/cups.gd")
const Table = preload("res://code/table.gd")
const Suitcase = preload("res://code/suitcase.gd")
const TEXT := "res://assets/fonts/LXGWWenKaiGBLite-Medium.ttf"
const BRUSH := "res://assets/fonts/MaShanZheng-Regular.ttf"
const PAPER := Color("#f4e3bd")
const INK := Color("#5b3116")
const SOFT := Color("#8a6038")
const DONE := Color("#3f8a3a")
const EDGE := Color("#925f34")
const NIGHTS := ["第一夜","第二夜","第三夜","第四夜","第五夜"]
const HER := "塞蕾丝"
const TICKET := Rect2(1036,-1,236,0) # The height follows the recipe.
const STRIP := 22.
const SHEET := .36 # The painted parchment is much larger than it is shown.
const SMALL := .29
const BOOK := Rect2(330,70,620,570)
const WIDE := 900. # The longest line of speech.
const SPOKEN := Color("#fff1d6")
const TOLD := Color("#d9b98c")
const NAME_TONE := Color("#f0b95c")

var tavern
var hot := "" # The button under the hand.
var warmth := {}
var buttons := {}
var text_font := face(TEXT)
var brush := face(BRUSH)
var slanted := lean(text_font)
var shade := 0. # How far the front of the bar has darkened for speech.
var sheet := StyleBoxTexture.new()
var keepsake: Texture2D
var suitcase := Suitcase.new()
var methods := preload("res://code/methods.gd").new(self)
var chosen := -1 # The sticker whose chapter fills the menu of the title.
var confirming_restart := false

static func face(path: String) -> FontFile:
	var font := FontFile.new()
	font.data = FileAccess.get_file_as_bytes(path)
	return font

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sheet.texture = Table.picture("order_ticket")
	sheet.region_rect = Rect2(20,14,600,772)
	sheet.set_texture_margin_all(70)
	sheet.texture_margin_top = 110
	keepsake = Table.picture("bookmark")

func step(dt: float) -> void:
	methods.time = methods.time+dt if tavern.book else 0.
	buttons = lay_buttons()
	hot = ""
	if tavern.fade>=1. and tavern.held=="":
		for id in buttons:
			if buttons[id].has_point(tavern.screen):
				hot = id
	for id in buttons:
		warmth[id] = move_toward(warmth.get(id,0.),1. if id==hot else 0.,dt*8.)
	shade = move_toward(shade,1. if heard() else 0.,dt*5.)
	queue_redraw()

# ---- What can be clicked ---------------------------------------------------

func menu() -> Array:
	if tavern.paused:
		return [["go","继续"],["book","翻酒谱"],["window","窗口 / 全屏"],["title","收工"],["quit","退出游戏"]]
	if confirming_restart:
		return [["cancel_restart","取消"],["confirm_restart","重新开始"]]
	return suitcase_menu()

func suitcase_menu() -> Array:
	if chosen>=0:
		var stay := [["again","重新开张"],["leave","收起"]]
		if tavern.finished:
			stay.push_front(["free","自由营业"])
		if not tavern.saved.is_empty():
			stay.push_front(["resume","继续"])
		return stay
	var list := []
	if not tavern.saved.is_empty():
		list.append(["resume","继续"])
	list.append(["new","新开始"])
	if tavern.finished:
		list.append(["free","自由营业"])
	list.append(["quit","退出游戏"])
	return list

func lay_buttons() -> Dictionary:
	var all := {}
	if tavern.book:
		if tavern.page>0:
			all.back = Rect2(BOOK.position.x-74,310,64,90)
		if tavern.page<tavern.pages.size()-1:
			all.next = Rect2(BOOK.end.x+10,310,64,90)
		all.shut = Rect2(BOOK.end.x-66,BOOK.position.y+30,44,44)
	elif tavern.paused:
		var list := menu()
		for i in list.size():
			all[list[i][0]] = Rect2(530,250.+i*60.,220,50)
	elif tavern.state=="title":
		if confirming_restart:
			return {"cancel_restart":Rect2(454,393,172,50),"confirm_restart":Rect2(654,393,172,50)}
		var list := menu()
		for i in list.size():
			all[list[i][0]] = suitcase.row(i)
		for i in suitcase.opened():
			all["place%d"%i] = suitcase.place(i)
	elif tavern.state=="waiting" and tavern.fade>=1.:
		if tavern.enchant.drink=="":
			all.tab = Rect2(1206,300,74,120) if tavern.view=="front" else Rect2(0,322,60,108)
		all.ticket = ticket_box()
	return all

func press(at: Vector2) -> bool:
	buttons = lay_buttons()
	for id in buttons:
		if buttons[id].has_point(at):
			act(id)
			return true
	return false

func act(id: String) -> void:
	tavern.sound.play("pickup_fruit",-22.)
	if id in ["new","again"] and not tavern.saved.is_empty():
		confirming_restart = true
		return
	if id=="cancel_restart":
		confirming_restart = false
		return
	if id.begins_with("place"):
		var which := int(id.trim_prefix("place"))
		chosen = -1 if chosen==which else which
		return
	chosen = -1
	match id:
		"tab": tavern.switch_view()
		"ticket": tavern.open_book(tavern.drink)
		"back": tavern.page -= 1
		"next": tavern.page += 1
		"shut": tavern.book = false
		"go": tavern.paused = false
		"book": tavern.open_book(tavern.drink)
		"window": tavern.toggle_window()
		"title": tavern.to_title()
		"quit": tavern.shutdown()
		"resume": tavern.resume()
		"new", "again", "confirm_restart":
			confirming_restart = false
			tavern.start_over()
		"free": tavern.open_house()

# ---- Paper -----------------------------------------------------------------

func slip(box: Rect2, alpha := 1., tone := PAPER) -> void:
	draw_rect(Rect2(box.position+Vector2(3,5),box.size),Color(.16,.09,.05,.35*alpha))
	draw_rect(box,Color(tone,alpha))
	draw_rect(box,Color(EDGE,alpha),false,2.,true)

# The painted parchment, its edges kept at one size however large the page.
func parchment(box: Rect2) -> void:
	draw_set_transform(box.position,0.,Vector2.ONE*SHEET)
	draw_style_box(sheet,Rect2(Vector2.ZERO,box.size/SHEET))
	draw_set_transform(Vector2.ZERO)

func centred(font: Font, words: String, y: float, type: int, color: Color, box := Rect2(0,0,1280,720)) -> void:
	draw_string(font,Vector2(box.position.x,y),words,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,type,color)

# Slanted by hand, the typeface has no italic of its own.
static func lean(base: Font) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = base
	font.variation_transform = Transform2D(Vector2(1,.17),Vector2(0,1),Vector2.ZERO)
	return font

# ---- Speech ------------------------------------------------------------------

# Whether anyone is being heard, so the shade stays put from line to line.
func heard() -> bool:
	match tavern.state:
		"story": return true
		"waiting": return tavern.view=="front" or aside_strength()>0.
		"talk": return true
	return false

# From behind the shoulder, only from guests who would.
func aside_strength() -> float:
	if tavern.view!="back" or tavern.aside=="" or tavern.aside_start<0.:
		return 0.
	var elapsed: float = tavern.away-tavern.aside_start
	return smoothstep(0.,.3,elapsed)*(1.-smoothstep(3.6,4.,elapsed))

# Too long for one line: two even ones, broken after a mark near the middle.
func even(font: Font, words: String, type: int, width := WIDE) -> String:
	if font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,type).x<=width:
		return words
	var best := -1
	for i in words.length()-1:
		if words[i] in "，。；？！" and (best<0 or absi(i*2-words.length())<absi(best*2-words.length())):
			best = i
	while best>=0 and best+1<words.length() and words[best+1] in "”」』）":
		best += 1
	return words if best<0 else words.substr(0,best+1)+"\n"+words.substr(best+1)

# The front of the bar darkens, on either side of it and below every glass.
func draw_shade() -> void:
	var dark := Color(.085,.04,.035,.86*shade)
	var none := Color(dark,0.)
	draw_polygon([Vector2(0,596),Vector2(1280,596),Vector2(1280,646),Vector2(0,646)],[none,none,dark,dark])
	draw_rect(Rect2(0,646,1280,74),dark)

# A line that thins out to nothing at both ends.
func hair(at: Vector2, half: float, color: Color) -> void:
	var none := Color(color,0.)
	for way in [-1.,1.]:
		draw_polygon([at-Vector2(0,.8),at+Vector2(half*way,0),at+Vector2(0,.8)],[color,none,color])

# Spoken lines carry a name. Without one it is the narrator, slanted and dimmer.
func speech(words: String, alpha: float, who := "", words_alpha := 1.) -> void:
	var font: Font = text_font if who!="" else slanted
	var type := 27 if who!="" else 25
	words = even(font,words,type)
	var two := words.contains("\n")
	if two:
		type = 24
	var step_ := font.get_height(type)
	var top := 690. if who!="" else 681.
	if two:
		top += 4.-step_*.5
	if who!="":
		var y := top-step_+(1. if two else -1.)
		var tone := Color(NAME_TONE,alpha)
		var half := brush.get_string_size(who,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x*.5+48.
		centred(brush,who,y,25,tone)
		hair(Vector2(640-half,y-8),34,tone)
		hair(Vector2(640+half,y-8),34,tone)
	var at := Vector2(640-WIDE*.5,top)
	alpha *= words_alpha
	draw_multiline_string_outline(font,at+Vector2(0,1.5),words,HORIZONTAL_ALIGNMENT_CENTER,WIDE,type,-1,6,Color(.10,.04,.03,.45*alpha))
	draw_multiline_string(font,at,words,HORIZONTAL_ALIGNMENT_CENTER,WIDE,type,-1,Color(SPOKEN if who!="" else TOLD,alpha))

func _draw() -> void:
	match tavern.state:
		"title": draw_title()
		"card": draw_card()
		"story": draw_story()
		"part": draw_shade()
		"notes":
			veil(.55)
			if not tavern.notes.is_empty():
				draw_notes(tavern.notes.front())
		"keepsake": draw_keepsake()
		_: draw_service()
	if tavern.fade<1.:
		draw_rect(Rect2(0,0,1280,720),Color(.09,.05,.03,1.-absf(tavern.fade*2.-1.)))
	if tavern.paused and not tavern.book:
		veil(.5)
		slip(Rect2(500,150,280,420))
		centred(brush,"歇一会儿",212,40,INK)
		draw_menu()
	if tavern.book:
		veil(.55)
		draw_page(tavern.pages[tavern.page])
		draw_turners()

func veil(strength: float) -> void:
	draw_rect(Rect2(0,0,1280,720),Color(.09,.05,.03,strength))

func draw_menu() -> void:
	for item in menu():
		if not buttons.has(item[0]):
			continue
		var warm: float = warmth.get(item[0],0.)
		var box: Rect2 = buttons[item[0]]
		slip(box,1.,PAPER.lerp(Color("#fff3d2"),warm))
		centred(text_font,item[1],box.position.y+34,25,INK.lerp(Color("#b8672a"),warm),box)

func draw_title() -> void:
	suitcase.draw(self,suitcase_menu(),hot,warmth,chosen)
	if confirming_restart:
		veil(.55)
		parchment(Rect2(366,226,548,268))
		centred(brush,"从第一夜重新开始？",307,38,INK)
		centred(text_font,"烛堡%s的进度将被覆盖。"%NIGHTS[tavern.saved.night],356,25,INK)
		draw_menu()

func draw_card() -> void:
	var f: float = tavern.clock
	draw_rect(Rect2(0,0,1280,720),Color(.09,.05,.03,1.-smoothstep(tavern.CARD-.45,tavern.CARD,f)))
	var a := smoothstep(.1,.5,f)*(1.-smoothstep(tavern.CARD-.55,tavern.CARD-.15,f))
	centred(brush,NIGHTS[tavern.night],385,84,Color(Color("#ffe6b0"),a))

func draw_story() -> void:
	draw_shade()
	var entry: Array = tavern.story[tavern.line]
	if entry[1]=="":
		return
	var who: String = HER if entry[0]=="" else ("" if entry[0]=="narr" else tavern.chapter.guests[entry[0]].name)
	speech(entry[1],smoothstep(0.,.15,tavern.clock)*shade,who)
	draw_more()

# A click brings the next line.
func draw_more() -> void:
	var beat := .5+.5*sin(tavern.running_time*4.)
	draw_colored_polygon([Vector2(1226,676+beat*4),Vector2(1246,676+beat*4),Vector2(1236,690+beat*4)],Color(1.,.92,.72,.8*smoothstep(.3,.7,tavern.clock)))

# ---- During service ----------------------------------------------------------

func draw_service() -> void:
	draw_shade()
	if tavern.fade>=.5:
		var who: String = tavern.chapter.guests[tavern.guest_id].name
		if tavern.view=="back":
			if aside_strength()>0.:
				speech(tavern.aside,aside_strength(),who)
		elif tavern.state=="waiting":
			# The name stays on the bar through the sip. The words follow the face.
			var reply := smoothstep(1.74,1.94,tavern.refusal_age) if tavern.sour!=null else 1.
			speech(tavern.waiting_line(),shade,who,reply)
		elif tavern.state=="talk":
			speech(tavern.after_text,smoothstep(0.,.2,tavern.clock)*shade,who)
			draw_more()
	if tavern.state not in ["enter","leave"]:
		draw_ticket()
	if buttons.has("tab"):
		draw_tab()

func ticket_box() -> Rect2:
	var box := TICKET
	box.size.y = 73.+STRIP*lines(tavern.chapter.recipes[tavern.drink]).size()
	return box

# A step without words is known only from the shape of the glass.
func lines(recipe: Dictionary) -> Array:
	return recipe.steps.filter(func(step): return step.has("text"))

func cup_mark(id: String, foot: Vector2, scale_: float, color: Color) -> void:
	var points := Transform2D(0.,Vector2.ONE*scale_,0.,foot-Vector2(0,Cups.ALL[id].foot)*scale_)*PackedVector2Array(Cups.ALL[id].outline)
	points.append(points[0])
	draw_polyline(points,color,1.6,true)

func last_cup(recipe: Dictionary) -> String:
	return "martini" if tavern.chapter.has(recipe,"turn") else recipe.cup

func ticket_checks(recipe: Dictionary, steps: Array) -> Array:
	var usable: bool = not tavern.chapter.wrong_mix(recipe,tavern.cup)
	return steps.map(func(step): return usable and tavern.chapter.done(recipe,step,tavern.cup,tavern.tools))

# Bracket only the ingredients that belong in the tin. The soda in a
# Magic Jar goes into the glass, below the bracket and the shaking step.
func draw_tin_group(steps: Array) -> void:
	for batch in steps:
		if batch.do!="shake":
			continue
		var top := INF
		var bottom := -INF
		for i in steps.size():
			if steps[i].do=="add" and tavern.chapter.in_tin(batch,steps[i].id):
				top = minf(top,60.+i*STRIP)
				bottom = maxf(bottom,74.+i*STRIP)
		if bottom<top:
			return
		draw_polyline(PackedVector2Array([Vector2(29,top),Vector2(34,top),Vector2(34,bottom),Vector2(29,bottom)]),SOFT,1.4,true)
		var tin: Texture2D = tavern.props.textures.shaker
		var size := Vector2(38.*tin.get_width()/tin.get_height(),38.)
		draw_texture_rect(tin,Rect2(Vector2(58,(top+bottom)*.5)-size*.5,size),false)
		return

func draw_ticket() -> void:
	var recipe: Dictionary = tavern.chapter.recipes[tavern.drink]
	var box := ticket_box()
	var nudge := 0.
	if tavern.refusal=="short":
		nudge = .05*sin(tavern.refusal_age*22.)*(1.-smoothstep(.3,.8,tavern.refusal_age))
	draw_set_transform(Vector2(box.get_center().x,box.position.y),nudge,Vector2.ONE*SMALL)
	draw_style_box(sheet,Rect2(Vector2(-box.size.x*.5,0)/SMALL,box.size/SMALL))
	draw_set_transform(Vector2(box.get_center().x,box.position.y),nudge)
	var left := -box.size.x*.5+30.
	draw_string(brush,Vector2(-box.size.x*.5,49),recipe.name,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,25,INK)
	var steps := lines(recipe)
	var checks := ticket_checks(recipe,steps)
	draw_tin_group(steps)
	for i in steps.size():
		var at := Vector2(left,73.+i*STRIP)
		var words: String = steps[i].text
		var right: bool = checks[i]
		draw_string(text_font,at,words,HORIZONTAL_ALIGNMENT_LEFT,-1,18,DONE if right else INK)
		if right:
			var length := text_font.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
			draw_line(at+Vector2(-3,-6),at+Vector2(length+3,-6),DONE,1.8,true)
	draw_set_transform(Vector2.ZERO)
	cup_mark(last_cup(recipe),Vector2(box.end.x-46,box.end.y-22),.15,Color(SOFT,.85))

func draw_tab() -> void:
	var box: Rect2 = buttons.tab
	var way := 1. if tavern.view=="front" else -1.
	var warm: float = warmth.get("tab",0.)
	var ready_: bool = tavern.view=="back" and tavern.cup.present and tavern.chapter.verdict(tavern.drink,tavern.cup)==""
	var beat := .5+.5*sin(tavern.running_time*3.4) if ready_ or (tavern.view=="front" and not tavern.cup_front) else 0.
	box.position.x += way*((1.-warm)*10.-beat*4.)
	slip(box)
	var c := box.get_center()-Vector2(way*3.,0)
	var ink := INK.lerp(Color("#b8672a"),maxf(warm,beat*.6))
	# Wordless: the shaker leads to the bench, a speech bubble to the guest.
	if tavern.view=="front":
		var tin: Texture2D = tavern.props.textures.shaker
		var size := Vector2(84.*tin.get_width()/tin.get_height(),84.)
		draw_texture_rect(tin,Rect2(c-size*.5,size),false)
	else:
		var bubble := StyleBoxFlat.new()
		bubble.bg_color = Color("#fff8e4")
		bubble.border_color = ink
		bubble.set_border_width_all(3)
		bubble.set_corner_radius_all(9)
		draw_colored_polygon(PackedVector2Array([c+Vector2(-8,10),c+Vector2(6,10),c+Vector2(-10,24)]),ink)
		draw_style_box(bubble,Rect2(c-Vector2(19,17),Vector2(38,30)))
		for i in 3:
			draw_circle(c+Vector2(i*9.-9.,-2),2.4,ink)

# ---- The recipe book ---------------------------------------------------------

func heading(title: String, subtitle: String) -> void:
	parchment(BOOK)
	centred(brush,title,156,46,INK,BOOK)
	centred(text_font,subtitle,194,20,SOFT,BOOK)
	var gap := text_font.get_string_size(subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x*.5+18.
	for side in [-1.,1.]:
		var middle := (gap+224.)*.5
		hair(Vector2(640+side*middle,186),middle-gap,EDGE)

func handwriting(words: String, y: float, type: int) -> void:
	var ink := Color("#773451")
	var rows := even(brush,words,type,504.).split("\n")
	var spacing := brush.get_height(type)+6.
	draw_set_transform(Vector2(640,y),-.018)
	for i in rows.size():
		var line_y := spacing*(i-(rows.size()-1)*.5)
		draw_string(brush,Vector2(-260,line_y),rows[i],HORIZONTAL_ALIGNMENT_CENTER,520,type,ink)
	draw_set_transform(Vector2.ZERO)

func draw_page(id: String) -> void:
	var recipe: Dictionary = tavern.chapter.recipes[id]
	heading(recipe.name,tavern.table.tag.NAMES[recipe.cup])
	for i in range(recipe.method.size()):
		var step: Array = recipe.method[i]
		var x := 464.+176.*i
		methods.draw_step(step[0],id,Vector2(x,380))
		centred(text_font,step[1],420,21,INK,Rect2(x-86,0,172,0))
	hair(Vector2(640,458),243.,EDGE)
	handwriting(recipe.note,534,28)

# The fresh pages at closing belong to the author, not the workbench.
func draw_notes(id: String) -> void:
	var recipe: Dictionary = tavern.chapter.recipes[id]
	heading(recipe.name,NIGHTS[tavern.night])
	methods.finished_drink(id,Vector2(640,303))
	handwriting(recipe.note,479,34)
	draw_string(brush,Vector2(778,575),HER,HORIZONTAL_ALIGNMENT_LEFT,-1,30,INK)
	draw_more()

func draw_turners() -> void:
	for id in ["back","next"]:
		if not buttons.has(id):
			continue
		var c: Vector2 = buttons[id].get_center()
		var way := -1. if id=="back" else 1.
		var tone := PAPER.lerp(Color("#ffd98a"),warmth.get(id,0.))
		draw_colored_polygon([c+Vector2(-14*way,-24),c+Vector2(16*way,0),c+Vector2(-14*way,24)],tone)
	if buttons.has("shut"):
		var c: Vector2 = buttons.shut.get_center()
		var tone := INK.lerp(Color("#b8672a"),warmth.get("shut",0.))
		draw_line(c-Vector2(9,9),c+Vector2(9,9),tone,3.,true)
		draw_line(c-Vector2(9,-9),c+Vector2(9,-9),tone,3.,true)

func draw_keepsake() -> void:
	var f: float = tavern.clock
	veil(.6*smoothstep(0.,.5,f))
	var tall := 470.
	var size := Vector2(tall*keepsake.get_width()/keepsake.get_height(),tall)
	var rise := 40.*(1.-smoothstep(0.,.8,f))
	var a := smoothstep(0.,.6,f)
	for i in 6:
		draw_circle(Vector2(640,320),120.+i*38.,Color(1.,.82,.45,.045*a))
	draw_set_transform(Vector2(640,320+rise),.06*sin(f*.9))
	draw_texture_rect(keepsake,Rect2(-size*.5,size),false,Color(1,1,1,a))
	draw_set_transform(Vector2.ZERO)
	centred(brush,"烛堡书签",626,44,Color(Color("#ffe6b0"),a))
	centred(text_font,"第一章　完",668,24,Color(Color("#ffe6b0"),smoothstep(.8,1.4,f)))
