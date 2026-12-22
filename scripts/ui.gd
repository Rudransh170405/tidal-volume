class_name GameUI
extends CanvasLayer
## Every word on screen. Methods named like verbs are awaitable.

const PAPER := Color(0.86, 0.82, 0.72)
const RED := Color(0.72, 0.20, 0.16)
var type: Font = load("res://assets/fonts/SpecialElite-Regular.ttf")
var pen: Font = load("res://assets/fonts/ReenieBeanie.ttf")

var mode := ""                 ## what the player is being asked for right now
var options: Array = []
var picked := -1
var _sel := 0
var _skip := false
var _said := 0
var root := Control.new()
var lid_top := ColorRect.new()
var lid_bot := ColorRect.new()
var black := ColorRect.new()
var card_text := RichTextLabel.new()
var sub := RichTextLabel.new()
var cap := Label.new()
var obj := Label.new()
var prompt := Label.new()
var sat := Label.new()
var dot := Label.new()
var hint := Label.new()
var choice_box := VBoxContainer.new()
var page := Panel.new()
var page_text := RichTextLabel.new()
var menu := VBoxContainer.new()
var menu_back := ColorRect.new()
var _cap_t := 0.0
var _obj_t := 0.0
var _obj_base := ""
var progress := Callable()     ## returns e.g. "breaths 4 of 13", shown under the objective
var _tw: Tween

func _ready() -> void:
	layer = 10
	process_mode = PROCESS_MODE_ALWAYS
	var th := Theme.new()
	th.default_font = type
	th.default_font_size = 22
	root.theme = th
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	for l in [lid_top, lid_bot]:
		l.color = Color.BLACK
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(l)
	eyes(0.0)
	_rich(sub, 24)
	_put(sub, 0.14, 0.80, 0.86, 0.97)
	_put(cap, 0.14, 0.745, 0.86, 0.79)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_theme_font_size_override("font_size", 19)
	cap.modulate = Color(0.62, 0.70, 0.70, 0)
	_put(obj, 0.035, 0.05, 0.30, 0.30)
	obj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	obj.add_theme_font_size_override("font_size", 20)
	obj.add_theme_constant_override("outline_size", 7)
	obj.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	obj.modulate = Color(PAPER, 0)
	_put(prompt, 0.3, 0.55, 0.7, 0.60)
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_put(dot, 0.45, 0.47, 0.55, 0.53)
	dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dot.text = "·"
	dot.modulate = Color(1, 1, 1, 0.45)
	_put(sat, 0.86, 0.05, 0.965, 0.13)
	sat.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sat.add_theme_font_size_override("font_size", 34)
	_put(hint, 0.50, 0.93, 0.965, 0.98)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.add_theme_font_size_override("font_size", 17)
	hint.modulate = Color(PAPER, 0.5)
	hint.text = "Q   put the bag down"
	_put(choice_box, 0.22, 0.60, 0.78, 0.79)
	choice_box.alignment = BoxContainer.ALIGNMENT_END
	black.color = Color.BLACK
	black.modulate.a = 0.0
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_put(black, 0, 0, 1, 1)
	_rich(card_text, 28)
	card_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_put(card_text, 0.16, 0.15, 0.84, 0.85)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.80, 0.76, 0.65)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 18
	page.add_theme_stylebox_override("panel", sb)
	_put(page, 0.26, 0.05, 0.74, 0.95)
	page_text.scroll_active = false
	page.visible = false
	page_text.bbcode_enabled = true
	page_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	for m in ["left", "right", "top", "bottom"]:
		page_text.set("offset_" + m, 38 if m in ["left", "top"] else -38)
	page_text.add_theme_color_override("default_color", Color(0.13, 0.11, 0.12))
	page.add_child(page_text)
	menu_back.color = Color(0, 0, 0, 0.72)
	_put(menu_back, 0, 0, 1, 1)
	menu_back.visible = false
	_put(menu, 0.09, 0.40, 0.75, 0.95)
	menu.add_theme_constant_override("separation", 8)
	menu.visible = false

func _put(c: Control, l: float, t: float, r: float, b: float) -> void:
	c.anchor_left = l
	c.anchor_top = t
	c.anchor_right = r
	c.anchor_bottom = b
	if c.get_parent() == null:
		root.add_child(c)
	if c is Label or c is RichTextLabel:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _rich(r: RichTextLabel, size: int) -> void:
	r.bbcode_enabled = true
	r.scroll_active = false
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for k in ["normal", "italics", "bold"]:
		r.add_theme_font_size_override(k + "_font_size", size)
	r.add_theme_color_override("default_color", PAPER)
	r.add_theme_constant_override("outline_size", 8)
	r.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))

func wait(t: float) -> void:
	await get_tree().create_timer(t, false).timeout

## 0 = open, 1 = shut
func eyes(shut: float) -> void:
	lid_top.anchor_right = 1.0
	lid_top.anchor_bottom = shut * 0.52
	lid_bot.anchor_right = 1.0
	lid_bot.anchor_top = 1.0 - shut * 0.52
	lid_bot.anchor_bottom = 1.0

func close_eyes(to: float, time: float) -> void:
	var from := lid_top.anchor_bottom / 0.52
	var t := create_tween().set_trans(Tween.TRANS_SINE)
	t.tween_method(eyes, from, to, time)
	await t.finished

func fade(to: float, time := 1.0) -> void:
	if time <= 0.0:
		black.modulate.a = to
		return
	var t := create_tween()
	t.tween_property(black, "modulate:a", to, time)
	await t.finished

const VOICES := {"OPERATOR": ["op", Color(0.93, 0.72, 0.42)], "IVO": ["ivo", Color(0.55, 0.80, 0.86)], "MAM": ["", Color(0.85, 0.6, 0.62)], "NELL": ["", PAPER], "": ["", Color(0.72, 0.72, 0.66)]}

## A line of speech. Await it, or don't, and it plays over the action.
func say(who: String, line: String, extra := 0.0) -> void:
	_said += 1
	var id := _said
	var v: Array = VOICES.get(who, VOICES[""])
	var name_ := "[color=#%s]%s[/color]\n" % [v[1].darkened(0.25).to_html(false), who] if who in ["OPERATOR", "IVO", "MAM"] else ""
	sub.text = name_ + ("[i]%s[/i]" % line if who == "" else line)
	sub.add_theme_color_override("default_color", v[1])
	sub.visible_characters = 0
	_skip = false
	if mode == "":
		mode = "say"
	var total := sub.get_total_character_count()
	var t := 0.0
	var next := 0.0
	var dur := 1.1 + line.length() * 0.058 + extra
	while t < dur and id == _said:
		if mode in ["read", "card"]:      # E belongs to the page now. The line waits until it's put down
			await get_tree().process_frame
			continue
		if not get_tree().paused:
			t += get_process_delta_time()
			sub.visible_characters = int(t * 42.0)
			if v[0] != "" and t > next and sub.visible_characters < total:
				next = t + randf_range(0.10, 0.17)
				Sfx.any("voice_" + v[0], 6, null, -9)
		if _skip and t > 0.3 and not mode in ["choose", "hold"]:
			_skip = false
			if sub.visible_characters < total:
				t = maxf(t, total / 42.0)
			else:
				break
		await get_tree().process_frame
	if id == _said:
		sub.text = ""
		if mode == "say":
			mode = ""

## "3.  MAM'S ROOM", briefly, over the game.
func chapter(s: String) -> void:
	var l := Label.new()
	l.text = s
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 40)
	l.add_theme_constant_override("outline_size", 12)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_put(l, 0.1, 0.28, 0.9, 0.40)
	l.modulate = Color(PAPER, 0)
	var tw := create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.5)
	tw.tween_interval(1.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.7)
	tw.tween_callback(l.queue_free)
	await wait(0.6)

func caption(s: String) -> void:
	cap.text = "[ %s ]" % s
	_cap_t = 2.6

func objective(s: String) -> void:
	_obj_t = 6.0
	_obj_base = s
	progress = Callable()
	if s: Sfx.play("pencil", null, -12)

func choose(opts: Array) -> int:
	options = opts
	picked = -1
	_sel = 0
	for i in opts.size():
		var l := Label.new()
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		choice_box.add_child(l)
	mode = "choose"
	while picked < 0:
		for i in opts.size():
			var l: Label = choice_box.get_child(i)
			l.text = ("›  %s  ‹" if i == _sel else "%s") % opts[i]
			l.modulate = Color(PAPER, 1.0 if i == _sel else 0.42)
		await get_tree().process_frame
	for c in choice_box.get_children():
		c.free()
	mode = ""
	options = []
	Sfx.play("tick", null, -6)
	return picked

func read(body: String, handwritten := false) -> void:
	for k in ["normal", "bold", "italics"]:
		page_text.add_theme_font_override(k + "_font", pen if handwritten else type)
	if handwritten:                  # the pen has no bold: press harder, in red
		body = body.replace("[b]", "[color=#8a2418]").replace("[/b]", "[/color]")
	page_text.text = body + "\n\n[center][color=#6b6250]E[/color][/center]"
	page.visible = true
	var size := 34 if handwritten else 22
	while size > 14:                  # shrink until the whole page fits; no note may be cut off
		for k in ["normal", "bold", "italics"]:
			page_text.add_theme_font_size_override(k + "_font_size", size)
		if page_text.get_content_height() <= page_text.size.y:
			break
		size -= 1
	Sfx.play("paper", null, -4)
	mode = "read"
	_skip = false
	await wait(0.35)
	_skip = false
	while not _skip:
		await get_tree().process_frame
	page.visible = false
	_skip = false                    # used up: it mustn't also skip the line that was waiting
	mode = ""

## Typewritten statement on black. [s]struck[/s] text is Nell editing the record.
func card(lines: Array, hold := 2.2) -> void:
	card_text.text = "[center]%s[/center]" % "\n\n".join(lines)
	card_text.visible_characters = 0
	var total := card_text.get_total_character_count()
	mode = "card"
	_skip = false
	var n := 0.0
	var last := 0
	while n < total and not _skip:
		n += get_process_delta_time() * 26.0
		card_text.visible_characters = int(n)
		if int(n) / 2 != last:
			last = int(n) / 2
			Sfx.play("tick", null, -14, randf_range(0.8, 1.1))
		await get_tree().process_frame
	card_text.visible_characters = -1
	_skip = false
	var t := 0.0
	while t < hold + total * 0.018 and not _skip:
		t += get_process_delta_time()
		await get_tree().process_frame
	card_text.text = ""
	_skip = false
	mode = ""

## Hold E for `time` seconds in total. Letting go is allowed. It changes nothing.
func hold(label: String, time: float, tick: Callable) -> void:
	mode = "hold"
	var t := 0.0
	while t < time:
		var on := Input.is_action_pressed("interact")
		if on and not get_tree().paused:
			t += get_process_delta_time()
		tick.call(t / time, on)
		prompt.text = label if not on else ""
		await get_tree().process_frame
	mode = ""

func _process(dt: float) -> void:
	_cap_t -= dt
	_obj_t -= dt
	cap.modulate.a = clampf(_cap_t, 0, 0.9)
	# the objective never disappears; it only dims
	obj.modulate = Color(PAPER, clampf(_obj_t * 0.2, 0.62, 1.0)) if _obj_t < 5.0 else Color(1, 0.86, 0.55)
	obj.text = obj.get_meta("lie") if obj.has_meta("lie") else _obj_base + ("\n" + str(progress.call()) if progress.is_valid() else "")
	hint.text = hint.get_meta("lie") if hint.has_meta("lie") else "Q   put the bag down        Tab   what I know"

func _unhandled_input(e: InputEvent) -> void:
	if get_tree().paused:
		return
	if e.is_action_pressed("interact"):
		if mode == "choose":
			picked = _sel
		else:
			_skip = true
	elif mode == "choose":
		if e.is_action_pressed("fwd"):
			_sel = posmod(_sel - 1, options.size())
		elif e.is_action_pressed("back"):
			_sel = posmod(_sel + 1, options.size())
		elif e is InputEventKey and e.pressed and e.keycode >= KEY_1 and e.keycode < KEY_1 + options.size():
			picked = e.keycode - KEY_1

# ------------------------------------------------------------------ menus --
func show_menu(items: Array, dim := false) -> void:
	for c in menu.get_children():
		c.queue_free()
	menu_back.visible = dim
	menu.visible = true
	for it in items:
		if it is Control:
			menu.add_child(it)
			continue
		var b := Button.new()
		b.text = it[0]
		b.flat = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 25)
		b.add_theme_color_override("font_color", Color(PAPER, 0.7))
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_focus_color", Color.WHITE)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		b.pressed.connect(func() -> void:
			Sfx.play("tick", null, -4)
			it[1].call())
		menu.add_child(b)
	for c in menu.get_children():
		if c is Button and not c.is_queued_for_deletion():
			c.grab_focus.call_deferred()
			break

func hide_menu() -> void:
	menu.visible = false
	menu_back.visible = false

func slider(label: String, key: String, lo: float, hi: float, done: Callable) -> Control:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size.x = 210
	l.modulate = PAPER
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = State.save[key]
	s.custom_minimum_size = Vector2(210, 24)
	s.value_changed.connect(func(v: float) -> void:
		State.save[key] = v
		done.call())
	h.add_child(l)
	h.add_child(s)
	return h
