extends Node
## Small regressions, with real key events:  godot --headless --fixed-fps 60 --path . -- --autoplay=checks

var main
var plan := ""
var bad := 0
var beats: Array = []

func check(n: String, ok: bool, extra := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", n, extra])
	bad += 0 if ok else 1

func key(k: Key) -> void:
	for on in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = on
		Input.parse_input_event(e)
		for i in 5:
			await get_tree().process_frame

func t(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _ready() -> void:
	Engine.time_scale = 4.0
	Engine.max_physics_steps_per_frame = 40
	await t(0.5)
	main.ui.hide_menu()
	main.playing = true
	var p: Player = main.player
	p.unlean(0.0)
	await _everything()
	# the oximeter counts down one at a time, on the beep
	p.locked = true
	main.bag.air = 1.0
	main.bag.shown = 99            # settled, not still climbing from the last check
	main.bag.drain = 1.0
	main.bag.beeped.connect(func(_x: float) -> void: _beat.call_deferred())
	await t(33.0)
	var gaps := []
	var drops := []
	for i in range(3, beats.size()):
		gaps.append(snappedf(beats[i][0] - beats[i - 1][0], 0.01))
		drops.append(beats[i - 1][1] - beats[i][1])
	print("      numbers: ", beats.map(func(b): return b[1]))
	check("one beep a second", gaps.max() <= 1.13 and gaps.min() >= 0.87, "%s..%s" % [gaps.min(), gaps.max()])
	check("one number per beep", drops.max() == 1 and drops.min() == 1)
	get_tree().quit(1 if bad else 0)

var _clock := 0.0
func _process(dt: float) -> void:
	_clock += dt

func _beat() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	beats.append([_clock, int(main.house.ox_label.text)])

# ------------------------------------------------ every interactable in the house --
const PAGES := ["paper", "dishes", "chart", "photo", "bell", "battery", "manual", "letter", "awards", "pills"]     ## open a page
const STORY := ["tin", "mam_door", "notebook", "loft", "suitcase", "edge"]            ## move the night on
const ROOMS := ["old_room", "front_room", "bathroom"]                                ## doors that open in chapter 5
const TORN := ["page_1", "page_2", "page_3"]
const LINES := ["front_door", "face"]                                                ## Nell says something

func _everything() -> void:
	var h: House = main.house
	var d: Director = main.director
	var ui: GameUI = main.ui
	var p: Player = main.player
	for n in h.things:
		check("%s is covered by this test" % n, n in PAGES + STORY + LINES + ROOMS + TORN + ["phone", "bag"])
	h.things.loft.enabled = true
	h.things.edge.enabled = true
	var closed := _walkable(Vector3(7.5, 0, 1.1))
	check("Mam's door is locked to begin with", not closed.keys().any(func(c): return c.x > 45 and c.z > 13))
	var spots := {"mam_door": _spot("mam_door", closed)}
	for n in ROOMS:
		spots[n] = _spot(n, closed)
		check("%s: locked until its chapter" % n, spots[n] != null and h.things[n].collision_layer == 2)
	for n in TORN: h.show_page(n, true)
	for n in h.leaves:
		h.leaves[n][0].rotation_degrees.y = h.leaves[n][1]
		h.things[n].collision_layer = 0
	await t(0.3)
	var ground := _walkable(Vector3(7.5, 0, 1.1))
	var loft := _walkable(House.LOFT + Vector3(1.9, 0, 2.0))
	for n in h.things:
		if not h.leaves.has(n):
			spots[n] = _spot(n, loft if n in ["suitcase", "edge"] else ground)
	for n in h.leaves:
		h.things[n].collision_layer = 2
		h.leaves[n][0].rotation_degrees.y = 0.0
	await t(0.2)
	for n in h.things:
		check("%s: you can walk to it" % n, spots[n] != null)
		if spots[n] == null:
			continue
		for style in ["tap", "hold", "mash"]:
			if n in TORN: continue                      # picked up once, below
			d.goal = n if n in STORY else ""
			p.locked = false
			p.place(spots[n], 0)
			p.aim(h.things[n].global_position)
			await t(0.3)
			var tag := "%s [%s]" % [n, style]
			if p.target != h.things[n]:
				check(tag + ": prompt shows", false)
				continue
			d._done = ""
			await _press(style)
			if n in PAGES:
				if style == "mash":
					if ui.page.visible:
						await t(0.6)
						await _press("tap")
				else:
					check(tag + ": page opens", ui.page.visible)
					await t(0.6)
					await _press(style)
				await t(0.5)
				check(tag + ": page closes and stays closed", not ui.page.visible)
			elif n in STORY:
				check(tag + ": the night moves on", d._done == n)
			elif n in LINES + ROOMS:
				check(tag + ": Nell answers", ui.sub.text != "")
			elif n == "bag":
				if style == "mash" and not main.bag.held: await key(KEY_E)
				check(tag + ": picked up", main.bag.held and p.hand.visible)
				await key(KEY_E)
				check(tag + ": E on the hook puts it back", not main.bag.held and not p.hand.visible)
			elif n == "phone":
				check(tag + ": Nell answers when it isn't ringing", ui.sub.text != "")
			check(tag + ": you can move again", not p.locked and ui.mode in ["", "say"])
			await _free(tag)
	# the same pages, opened while Nell is in the middle of a sentence: one press still closes them
	for n in PAGES:
		p.locked = false
		p.place(spots[n], 0)
		p.aim(h.things[n].global_position)
		await t(0.3)
		ui.say("NELL", "It only moves when I… no. It moves when he breathes. It moves when he breathes, and I am still talking.", 6.0)
		await t(0.4)
		await key(KEY_E)
		var opened: bool = ui.page.visible
		await t(0.7)
		await key(KEY_E)
		check("%s [while Nell is talking]: one press closes it" % n, opened and not ui.page.visible and not p.locked)
		check("%s [while Nell is talking]: her line isn't lost" % n, ui.sub.text != "")
		for i in 4:
			if ui.page.visible: await key(KEY_E)
			await t(0.4)
	await _hands(spots.bag)
	d.goal = ""
	# chapter 5: every door opens, every page can be read and put down
	d.phase = "pages"
	for i in 3:
		p.place(spots[ROOMS[i]], 0)
		p.aim(h.things[ROOMS[i]].global_position)
		await t(0.3)
		await key(KEY_E)
		await t(1.6)
		check("%s: opens" % ROOMS[i], h.things[ROOMS[i]].collision_layer == 0)
		p.place(spots[TORN[i]], 0)
		p.aim(h.things[TORN[i]].global_position)
		await t(0.3)
		await key(KEY_E)
		var open_: bool = ui.page.visible
		await t(0.6)
		await key(KEY_E)
		check("%s: read, put down, counted" % TORN[i], open_ and not ui.page.visible and TORN[i] in d._found)
		await t(4.0)
	d.phase = ""
	await t(10.0)
	# cover his eyes: pushes it back from the bedside, and has to recharge
	d.phase = "hall"
	d.busy = false
	main.walker.reveal(true)
	main.walker.reset(11.0)
	p.locked = false
	p.place(Vector3(7.55, 0, -3.95), 0)
	p.aim(h.things.face.global_position)
	await t(0.3)
	check("covering his eyes is offered from the bedside", p.target == h.things.face and p.target.prompt == "cover his eyes")
	await key(KEY_E)
	await t(4.0)
	check("it slides back towards the ladder", absf(main.walker.x - 7.2) < 0.05 and not p.locked, "x=%.1f" % main.walker.x)
	p.aim(h.things.face.global_position)
	await key(KEY_E)
	await t(2.0)
	check("not again until he's had five breaths", absf(main.walker.x - 7.2) < 0.05)
	main.walker.reveal(false)
	# lie on the telephone as often as you like before finding the key: the kitchen must stay
	for i in 8:
		p.locked = false
		d._deny()
		for j in 60:
			if ui.mode == "choose": ui.picked = 0
			else: ui._skip = true
			await t(0.1)
			if j > 5 and not d.on_line: break
	check("eight lies never wall up the key", not h.parts.kitchen_plug.visible, "gone=%s" % [d._gone])
	d.phase = ""
	await t(10.0)
	State.lies = 0
	# the telephone during the night: deny, hang up, and it must not ring itself back open
	d.phase = "hold"
	p.place(spots.phone, 0)
	p.aim(h.things.phone.global_position)
	await t(0.3)
	await key(KEY_E)
	check("phone: a call starts", d.on_line and p.locked)
	for i in 40:
		if not d.on_line: break
		await key(KEY_E)
		await t(0.35)
	await t(1.0)
	check("phone: the call ends and stays ended", not d.on_line and not p.locked, "denials=%d" % d._denied)
	d.phase = ""

## The bag is the only thing Nell ever carries. Every way of letting go of it has to work, every time.
func _hands(at: Vector3) -> void:
	var p: Player = main.player
	var b: Bag = main.bag
	var ways := ["E on the hook", "Q", "Q in the hall", "walking out of reach", "Q in mid-squeeze", "Q while Nell is talking", "E while Nell is talking"]
	for w in ways:
		var ok := true
		for i in 3:
			p.locked = false
			p.place(at, 0)
			p.aim(main.house.things.bag.global_position)
			await t(0.3)
			await key(KEY_E)
			ok = ok and b.held and p.hand.visible and main.ui.hint.visible
			if "talking" in w: main.ui.say("NELL", "In. And out. One every five seconds. I've done it before.", 4.0)
			if "hall" in w: p.place(Vector3(7.5, 0, 0.8), 0)
			if "squeeze" in w:
				Input.action_press("squeeze")
				await t(0.5)
				ok = ok and b.pressure > 0.2
			if "reach" in w: p.place(Vector3(10.5, 0, 0.8), 0)
			elif w.begins_with("E"): await key(KEY_E)
			else: await key(KEY_Q)
			await t(0.4)
			ok = ok and not b.held and not p.hand.visible and not main.ui.hint.visible
			var g := b.given                    # empty hands can't squeeze
			Input.action_press("squeeze")
			await t(0.9)
			Input.action_release("squeeze")
			await t(0.2)
			ok = ok and b.given == g and b.pressure == 0.0
		check("the bag can be put down: %s" % w, ok, "x3")

func _press(style: String) -> void:
	match style:
		"tap": await key(KEY_E)
		"mash":
			for i in 7: await key(KEY_E)
		"hold":
			for on in [true, false]:
				var e := InputEventKey.new()
				e.physical_keycode = KEY_E
				e.keycode = KEY_E
				e.pressed = on
				Input.parse_input_event(e)
				await t(1.2 if on else 0.1)

## Really walk a step, in whichever direction isn't furniture.
func _free(tag: String) -> void:
	var from: Vector3 = main.player.global_position
	for dir in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		main.player.auto_dir = dir
		await t(0.25)
		if main.player.global_position.distance_to(from) > 0.15: break
	main.player.auto_dir = Vector3.ZERO
	if main.player.global_position.distance_to(from) <= 0.15:
		check(tag + ": walked away", false)

## Flood-fill the floor with the player's own body, from a known standing place.
func _walkable(from: Vector3) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = main.player.get_world_3d().direct_space_state
	var s := CapsuleShape3D.new()
	s.radius = 0.24
	s.height = 1.6
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.collision_mask = 1
	var seen := {}
	var todo := [Vector3i(roundi(from.x * 5), roundi(from.y * 5), roundi(from.z * 5))]
	while not todo.is_empty():
		var c: Vector3i = todo.pop_back()
		if seen.has(c): continue
		q.transform.origin = Vector3(c) / 5.0 + Vector3(0, 0.83, 0)
		if not space.intersect_shape(q, 1).is_empty(): continue
		seen[c] = true
		for o in [Vector3i.LEFT, Vector3i.RIGHT, Vector3i.FORWARD, Vector3i.BACK]:
			todo.append(c + o)
	return seen

func _spot(n: String, floor_: Dictionary):
	var it: Interactable = main.house.things[n]
	var space: PhysicsDirectSpaceState3D = main.player.get_world_3d().direct_space_state
	var best = null
	var score := 99.0
	for c in floor_:
		var at := Vector3(c) / 5.0
		var eye := at + Vector3(0, 1.52, 0)
		if eye.distance_to(it.global_position) > 2.4: continue
		var q := PhysicsRayQueryParameters3D.create(eye, eye + (it.global_position - eye).normalized() * 2.0, 3)
		var hit := space.intersect_ray(q)
		if hit and hit.collider == it and absf(eye.distance_to(it.global_position) - 1.4) < score:
			score = absf(eye.distance_to(it.global_position) - 1.4)
			best = at
	return best
