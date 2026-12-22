class_name Letterboard
extends Control
## Partner-assisted spelling, the way it is really done: you move a finger, he blinks when it's right.
## W/S pick the row, A/D the letter, E asks. One blink is yes. Two is no.
## You still have to breathe for him while he talks.

signal wrote(text: String)

const ROWS := ["ABCD", "EFGH", "IJKLMN", "OPQRST", "UVWXYZ"]
var ivo: Ivo
var font: Font
var pen: Font
var target := ""              ## remaining letters he wants
var written := ""
var row := 0
var col := 0
var in_row := false
var active := false
var _dwell := 0.0
var _hinted := false
var _busy := false

func _ready() -> void:
	anchor_left = 0.05
	anchor_right = 0.41
	anchor_top = 0.16
	anchor_bottom = 0.90
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false

func spell(word: String) -> void:
	target = word
	active = true
	visible = true
	while target != "":
		await get_tree().process_frame
	active = false

func _want() -> Vector2i:
	for r in ROWS.size():
		var c: int = ROWS[r].find(target[0])
		if c >= 0:
			return Vector2i(c, r)
	return Vector2i.ZERO

func _move(d: int) -> void:
	_dwell = 0.0
	_hinted = false
	if in_row:
		col = posmod(col + d, ROWS[row].length())
	else:
		row = posmod(row + d, ROWS.size())
	Sfx.play("pencil", null, -14, 1.3)

func _process(dt: float) -> void:
	queue_redraw()
	if not active or target == "" or _busy or get_tree().paused:
		return
	if in_row:
		if Input.is_action_just_pressed("right"): _move(1)
		elif Input.is_action_just_pressed("left"): _move(-1)
		elif Input.is_action_just_pressed("fwd") or Input.is_action_just_pressed("back"): in_row = false
	else:
		if Input.is_action_just_pressed("back"): _move(1)
		elif Input.is_action_just_pressed("fwd"): _move(-1)
	_dwell += dt
	var w := _want()
	var right := (row == w.y) if not in_row else (row == w.y and col == w.x)
	if right and _dwell > 0.45 and not _hinted:
		_hinted = true
		ivo.blink(1)
	if Input.is_action_just_pressed("interact"):
		_ask(right)

func _ask(right: bool) -> void:
	_busy = true
	if not right:
		await ivo.blink(2, 0.2)
		in_row = false
	elif not in_row:
		in_row = true
		col = 0
	else:
		written += target[0]
		target = target.substr(1)
		in_row = false
		row = 0
		Sfx.play("pencil")
		wrote.emit(written)
	_dwell = 0.0
	_hinted = false
	_busy = false

func _draw() -> void:
	draw_rect(Rect2(Vector2(10, 12), size), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.78, 0.74, 0.62))
	var ink := Color(0.12, 0.10, 0.10)
	var top := size.y * 0.06
	var rh := size.y * 0.115
	var cw := size.x * 0.145
	for r in ROWS.size():
		if r == row:
			draw_rect(Rect2(size.x * 0.045, top + r * rh, cw * 6.25, rh * 0.94), Color(0.55, 0.28, 0.2, 0.16 if in_row else 0.32))
		for c in ROWS[r].length():
			var p := Vector2(size.x * 0.06 + c * cw, top + r * rh)
			if in_row and r == row and c == col:
				draw_rect(Rect2(p, Vector2(cw * 0.9, rh * 0.94)), Color(0.55, 0.22, 0.15, 0.5))
			draw_string(font, p + Vector2(cw * 0.24, rh * 0.72), ROWS[r][c], HORIZONTAL_ALIGNMENT_LEFT, -1, int(rh * 0.62), ink)
	draw_line(Vector2(size.x * 0.05, size.y * 0.67), Vector2(size.x * 0.95, size.y * 0.67), Color(ink, 0.4), 2)
	draw_string(pen, Vector2(size.x * 0.07, size.y * 0.80), written + ("_" if active and fmod(Time.get_ticks_msec() / 500.0, 2.0) < 1.0 else ""), HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.9, 58, Color(0.14, 0.16, 0.34))
	var tip := "A / D  letter     E  ask     W / S  back" if in_row else "W / S  row     E  ask"
	draw_string(font, Vector2(size.x * 0.07, size.y * 0.895), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(ink, 0.65))
	draw_string(font, Vector2(size.x * 0.07, size.y * 0.95), "one blink: yes      two: no", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(ink, 0.65))
