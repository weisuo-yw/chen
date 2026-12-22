extends "res://checks/play.gd"

const BOX := Rect2i(526,309,238,240)
var sheet := Image.create_empty(BOX.size.x*5,BOX.size.y*4,false,Image.FORMAT_RGB8)
var cup
var dry_pre: Image

func play() -> void:
	DisplayServer.window_set_input_event_callback(func(_e): pass)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	bench = load("res://bench.tscn").instantiate()
	root.add_child(bench)
	cup = bench.cup
	var snd = bench.sound
	var takes := ["drop_01","vat_bubble_01"]
	for clip in takes+["pulp"]:
		var rate := 44100 if clip in takes else 48000
		var stream: AudioStreamWAV = snd.samples[clip]
		var raw := FileAccess.get_file_as_bytes(stream.resource_path)
		check(stream.data==raw.slice(44) and stream.loop_mode==AudioStreamWAV.LOOP_DISABLED and stream.mix_rate==rate and stream.format==AudioStreamWAV.FORMAT_16_BITS,"imported PCM16 matches WAV "+clip)
	for j in 6:
		await process_frame
	for case in 4:
		cup.clear()
		var wet := case>=2
		var source := LIME if case%2==0 else LEMON
		if wet:
			cup.add_liquid("sparkling" if case==3 else "gin",.57,0.)
			for j in 75:
				await process_frame
		var before: float = cup.volume
		if not wet:
			await RenderingServer.frame_post_draw
			dry_pre = root.get_texture().get_image()
		pick(source)
		move(MOUTH+Vector2(42 if source==LIME else -17,0))
		button(false)
		var impact := -1
		var frames_to_sample := [0,3,7,11,16] if not wet else [2,8,16,29,57]
		var early := 0
		var mid := 0
		var end := 0
		for j in 112:
			await RenderingServer.frame_post_draw
			if impact<0 and cup.volume>before:
				impact = j
			if impact<0:
				continue
			var idx := frames_to_sample.find(j-impact)
			if idx>=0:
				var screenshot := root.get_texture().get_image()
				if not wet:
					var w := wet_pixels(screenshot)
					if idx==0: early = w
					if idx==2: mid = w
					if idx==4: end = w
				screenshot.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(screenshot,BOX,Vector2i(idx*BOX.size.x,case*BOX.size.y))
				if idx==4:
					break
		check(impact>=0 and cup.volume>before,"landed "+str(case))
		if wet:
			check(cup.display_color.is_equal_approx(cup.mix.color) and cup.dye.is_empty(),"OKLab converged / plume gone at 950 ms")
		else:
			print("Footprint ",early," / ",mid," / ",end)
			check(early<mid and mid<end and end>60,"gradual bottom wetting "+str(case))
		for j in 20:
			await process_frame
	sheet.save_png(output+"citrus.png")
	print("RESULT failures=",failed)
	bench.shutdown(1 if failed else 0)

func wet_pixels(frame: Image) -> int:
	var result := 0
	for x in range(565,725):
		for y in range(481,514):
			var a := dry_pre.get_pixel(x,y)
			var b := frame.get_pixel(x,y)
			if absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)>.1:
				result += 1
				break
	return result
