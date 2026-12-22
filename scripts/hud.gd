class_name Hud
extends Control
## The three things a player must be able to see: how full the bag is, how close It is, and where to go.

const GOOD := Color(0.55, 0.85, 0.62)
const BAD := Color(0.86, 0.24, 0.18)
const BLUE := Color(0.50, 0.78, 0.92)
var m                          ## main.gd
var font: Font
var _pulse := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(dt: float) -> void:
	_pulse += dt
	queue_redraw()

func _draw() -> void:
	if not m.playing or m.ui.black.modulate.a > 0.5 or m.ui.page.visible:
		return
	if m.bag.held and not m.bag.locked and m.bag.drain > 0.0:
		_ring()
	if m.walker.shown and m.director.tracker:
		_track()
	if State.save.guide and not m.player.locked:
		_marker()

## Hold until the arc is in the green. Let go there.
func _ring() -> void:
	var b: Bag = m.bag
	var c := Vector2(size.x * 0.5, size.y * 0.5)
	if m.player.locked:
		c = Vector2(size.x * 0.80, size.y * 0.50)
	var r := 30.0
	var a0 := -PI / 2
	var full := TAU / 1.42
	draw_arc(c, r, a0, a0 + TAU, 48, Color(0, 0, 0, 0.35), 7)
	draw_arc(c, r, a0 + full * 0.80, a0 + full * 1.20, 20, Color(GOOD, 0.45), 7)
	if b.pressure > 0.0 and not b._spent:
		var ok := b.pressure >= 0.80 and b.pressure <= 1.20
		draw_arc(c, r, a0, a0 + full * b.pressure, 40, GOOD if ok else (BAD if b.pressure > 1.2 else Color(0.9, 0.88, 0.8)), 5)
		if ok:
			_text("let go", c + Vector2(0, 54), 18, GOOD)
	elif b.refill < 1.0:
		draw_arc(c, r, a0, a0 + TAU * b.refill, 40, Color(0.6, 0.62, 0.62, 0.35), 3)
	elif b.air < 0.80:
		_text("squeeze", c + Vector2(0, 54), 18, Color(0.9, 0.88, 0.8, 0.55 + 0.35 * sin(_pulse * 5.0)))

func _track() -> void:
	var w: Walker = m.walker
	var free: bool = m.director.phase == "final"
	var k := clampf((w.x - Walker.START) / (Walker.END - Walker.START), 0, 1)
	var x0 := size.x * 0.32
	var x1 := size.x * 0.68
	var y := size.y * 0.065
	var hot := k > 0.62
	var c := BLUE if free else GOOD.lerp(BAD, smoothstep(0.25, 0.7, k))
	draw_line(Vector2(x0, y), Vector2(x1, y), Color(0.8, 0.8, 0.75, 0.25), 3)
	draw_line(Vector2(x0, y), Vector2(lerpf(x0, x1, k), y), Color(c, 0.8), 3)
	var rr := 7.0 + (2.5 * sin(_pulse * 7.0) if hot and not free else 0.0)
	draw_circle(Vector2(lerpf(x0, x1, k), y), rr, c)
	draw_rect(Rect2(x1 + 4, y - 9, 6, 18), Color(0.95, 0.72, 0.42))
	_text("ladder", Vector2(x0, y + 26), 15, Color(0.8, 0.8, 0.75, 0.5))
	_text("telephone", Vector2(x1, y + 26), 15, Color(0.95, 0.72, 0.42, 0.8))
	if free:
		_text("LET HIM GET THERE, AND HE CAN SPEAK", Vector2(size.x * 0.5, y + 26), 16, BLUE)
	elif hot:
		_text("TOO CLOSE:  cover Ivo's eyes, or tell the telephone no one's here", Vector2(size.x * 0.5, y + 52), 17, BAD)

func _marker() -> void:
	for g in m.director.goals_now():
		var it: Interactable = m.house.things[g]
		if m.player.target == it:
			continue
		var cam: Camera3D = m.player.cam
		var at := it.global_position + Vector3(0, 0.25, 0)
		var d := cam.global_position.distance_to(at)
		var local := cam.global_transform.affine_inverse() * at
		var p := Vector2.ZERO
		if local.z < -0.1:
			p = cam.unproject_position(at) / Vector2(m.view.size) * size
		else:
			p = Vector2(size.x * (0.02 if local.x < 0 else 0.98), size.y * 0.5)
		p = p.clamp(Vector2(90, size.y * 0.17), Vector2(size.x - 90, size.y * 0.74))
		var c := Color(0.93, 0.78, 0.50, 0.75)
		if g == "bag" and m.bag.air < 0.4:
			c = Color(BAD, 0.95)
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, 7), p + Vector2(-6, -3), p + Vector2(6, -3)]), c)
		_text("%s  %dm" % [m.director.PLACES.get(g, it.prompt), roundi(d)], p + Vector2(0, -12), 16, c)

func _text(s: String, at: Vector2, px: int, c: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string_outline(font, at - Vector2(w / 2, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0, 0.8 * c.a))
	draw_string(font, at - Vector2(w / 2, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)
