extends Node
## Plays the whole night the way a person would: walks with real collision, looks at things, presses real keys.
##   godot --headless --path . -- --autoplay=speak|wait|lie   (exit code 0 = reached that ending)
## Options after the plan: ",at:loft" / ",at:final" start late, ",deny" lies whenever it can, ",shots" saves screenshots, ",twice" replays after the ending, ",fail" lets him run out once.

var main
var plan := "speak"
var opt := []
var want := ""
var shots := false
var time := 0.0
var _next := 0.0
var _path: Array = []
var _last_goal := ""
var _phase := ""
var _stuck := 0.0
var _old := Vector3.ZERO
var _deny := false
var _back := false
var _shot := {}
var _seen := {}
var _fails := 0
var _was_busy := false

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	opt = plan.split(",")
	want = opt[0]
	main.walker.reached.connect(func() -> void: log_("REACHED line=%s busy=%s x=%.1f goal=%s bag=%s pos=%s" % [main.director.on_line, main.director.busy, main.walker.x, main.director.goal, main.bag.held, main.player.global_position.snappedf(0.1)]))
	shots = "shots" in opt
	Engine.time_scale = 5.0
	Engine.max_physics_steps_per_frame = 40
	await get_tree().create_timer(1.0).timeout
	if shots:
		await snap("title2" if State.again() else "title")
		if State.again():
			main._endings()
			await get_tree().create_timer(0.5).timeout
			await snap("title_endings")
			main._title_menu()
	for o in ["pages", "loft", "final"]:
		if "at:" + o in opt and not State.again(): main.director.start_at = o
	main._begin()

func room(p: Vector3) -> String:
	if p.y > 10: return "loft"
	if p.z < -0.02: return "old" if p.x < 5 else ("ivo" if p.x < 10 else "front")
	if p.z > 2.25: return "kitchen" if p.x < 5 else ("bath" if p.x < 9 else "mam")
	return "hall"

const DOORS := {"old": [Vector3(2.5, 0, -0.75), Vector3(2.5, 0, 0.5)], "front": [Vector3(12, 0, -0.75), Vector3(12, 0, 0.5)], "bath": [Vector3(7, 0, 3.0), Vector3(7, 0, 1.5)], "ivo": [Vector3(7.5, 0, -0.75), Vector3(7.5, 0, 0.5)], "kitchen": [Vector3(2.5, 0, 3.0), Vector3(2.5, 0, 1.5)], "mam": [Vector3(11.5, 0, 3.0), Vector3(11.5, 0, 1.5)]}

func route(to: Vector3) -> Array:
	var a := room(main.player.global_position)
	var b := room(to)
	var out := []
	if a != b:
		if DOORS.has(a): out.append_array(DOORS[a])
		if DOORS.has(b): out.append_array([DOORS[b][1], DOORS[b][0]])
		if b == "kitchen": out.append(Vector3(1.4, 0, 3.7))     # round the table
	out.append(to)
	return out

func tap(a: String) -> void:
	for on in [true, false]:
		var e := InputEventAction.new()
		e.action = a
		e.pressed = on
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame

func snap(n: String) -> void:
	if _shot.has(n): return
	_shot[n] = true
	main.view.render_target_update_mode = SubViewport.UPDATE_ALWAYS   # only draw the frames we keep
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://build/shots")
	get_viewport().get_texture().get_image().save_png("res://build/shots/%s.png" % n)
	main.view.render_target_update_mode = SubViewport.UPDATE_DISABLED

func log_(s: String) -> void:
	print("[%6.1f] %s" % [time, s])

var _tapping := false
func press(a: String) -> void:
	if _tapping: return
	_tapping = true
	await tap(a)
	_tapping = false

func _process(dt: float) -> void:
	time += dt
	var d: Director = main.director
	var ui: GameUI = main.ui
	if d.phase != _phase:
		_phase = d.phase
		log_("phase %s  clock %s  x %.1f  air %.2f  lies %d" % [_phase, State.clock_text(), main.walker.x, main.bag.air, State.lies])
	if not main.playing: return
	if ui.mode == "card" and "[s]" in ui.card_text.text and not _seen.has(ui.card_text.text):
		_seen[ui.card_text.text] = true
		log_("struck: " + ui.card_text.text.substr(8, 60))
		_fails += 1
	if d.phase == "over" or "endings found" in ui.card_text.text:
		var got := String(State.save.ending)
		var ok := got == (want if want != "lie" else "saint")
		log_("ENDING %s  denials %d  covers %d  scares %d  struck %d  %s" % [got, d._denied, d.covers, main.scares.count, _fails, "OK" if ok else "WRONG"])
		set_process(false)
		if "twice" in opt and ok and int(State.save.runs) < 2:
			return            # let the title come back; main starts a fresh harness for the second telling
		get_tree().quit(0 if ok else 1)
		return
	if time > 1500.0:
		log_("TIMEOUT phase=%s goal=%s mode=%s pos=%s target=%s" % [d.phase, d.goal, ui.mode, main.player.global_position, main.player.target])
		get_tree().quit(2)
		return
	if shots: _shots(d)
	_breathe(d)
	_next -= dt
	match ui.mode:
		"hold":
			Input.action_press("interact")
			return
		"choose":
			if _next <= 0:
				_next = 0.6
				if "receiver" in str(ui.options): ui.picked = 0
				elif "deny" in opt: ui.picked = 0
				else: ui.picked = ui.options.size() - 1
			return
		"read", "card":
			Input.action_release("interact")
			if _next <= 0:
				_next = 1.0
				press("interact")
			return
		"blink":
			press("squeeze")
			return
	if main.board.active and not main.board._busy and main.board.target != "":
		if _next <= 0:
			_next = 0.25
			var w: Vector2i = main.board._want()
			var b: Letterboard = main.board
			if not b.in_row: press("interact" if b.row == w.y else "back")
			else: press("interact" if b.col == w.x else "right")
		return
	if not Input.is_action_pressed("squeeze") and Input.is_action_pressed("interact") and not _tapping:
		Input.action_release("interact")
	_walk(d, dt)

func _breathe(d: Director) -> void:
	var bag: Bag = main.bag
	if main.ui.mode == "blink": return
	if d.phase == "final" and want == "wait":
		Input.action_release("squeeze")
		if "hang" in opt and main.bag.held and not main.player.locked and ui_free(): press("drop")
		return
	if "fail" in opt and d.phase == "hall" and _fails == 0:
		Input.action_release("squeeze"); return
	if not bag.held:
		Input.action_release("squeeze"); return
	if bag.pressure >= 0.95 or bag._spent: Input.action_release("squeeze")
	elif bag.pressure == 0.0 and bag.refill >= 1.0 and (bag.air < 0.86 or d.phase in ["learn", "hall", "return", "hold", "final"] or _back) and not bag.locked: Input.action_press("squeeze")

func ui_free() -> bool:
	return main.ui.mode in ["", "say"]

func _walk(d: Director, dt: float) -> void:
	var p: Player = main.player
	if p.locked:
		p.auto_dir = Vector3.ZERO
		_path = []
		_last_goal = ""
		return
	var g := d.goal
	if d.phase == "final" and want == "lie": g = "phone"
	# refill him before leaving, and run to deny it when it gets close
	if d.phase == "pages" and g == "" and d._pages_left(): g = d._pages_left()[0]
	if _back and (main.bag.air > 0.93 and main.bag.held): _back = false
	if main.bag.drain > 0.5 and not main.bag.held and main.bag.air < 0.42 and d.phase != "final" and not d.on_line: _back = true
	if _back: g = "" if main.bag.held else "bag"
	# from the bedside, cover his eyes; "deny" plans run to the telephone instead
	_deny = main.walker.shown and main.walker.x > 9.0 and d.phase in ["hold", "hall", "return", "pages"] and not d.ringing and main.bag.held
	if _deny and not _back:
		if "deny" not in opt and main.bag.given >= d._cover_ready: g = "face"
		elif main.walker.x > 10.6: g = "phone"
	if g == "phone" and main.bag.held and main.bag.air < 0.85 and d.phase != "final" and not _deny: g = ""
	if g == "" and not main.bag.held and d.phase not in ["loft", "final", ""]: g = "bag"
	if g == "":
		p.auto_dir = Vector3.ZERO
		_last_goal = ""
		return
	var it: Interactable = main.house.things[g]
	if g != _last_goal:
		_last_goal = g
		_path = route(it.global_position)
		_stuck = 0.0
	var tgt: Vector3 = _path[0]
	var to := tgt - p.global_position
	to.y = 0
	var last := _path.size() == 1
	if p.target == it:
		p.auto_dir = Vector3.ZERO
		if _next <= 0:
			_next = 1.0
			log_("use %s (air %.2f)" % [g, main.bag.air])
			press("interact")
		return
	if last: p.aim(it.global_position)
	else: p.rotation.y = lerp_angle(p.rotation.y, atan2(-to.x, -to.z), 0.3)
	if to.length() < (0.2 if not last else 0.5):
		if not last: _path.pop_front()
		else: p.auto_dir = Vector3.ZERO
	else:
		var dir := to.normalized()
		var wk := Vector2(main.walker.x - p.global_position.x, main.walker.position.z - p.global_position.z)
		if main.walker.shown and wk.length() < 0.95 and room(p.global_position) == "hall":
			dir = (dir + Vector3(0, 0, -1.2 if p.global_position.z > 0.36 else 0.0)).normalized()
		p.auto_dir = dir
	if int(time) % 5 == 0 and int(time - dt) % 5 != 0 and "trace" in opt:
		log_("  %s at %s -> %s sees %s" % [g, p.global_position.snappedf(0.1), tgt.snappedf(0.1), p.target.prompt if p.target else "-"])
	_stuck = _stuck + dt if p.global_position.distance_to(_old) < 0.01 else 0.0
	_old = p.global_position
	if _stuck > 12.0:
		log_("STUCK phase=%s goal=%s pos=%s path=%s target=%s" % [d.phase, g, p.global_position, _path, p.target])
		get_tree().quit(3)

func _shots(d: Director) -> void:
	var w: Walker = main.walker
	var ui: GameUI = main.ui
	if d.phase == "learn" and main.bag.pressure > 0.7: snap("01_bag")
	if ui.mode == "choose": snap("02_choice_" + d.phase)
	if w.shown and d.phase == "hall" and w.x > 5.5: _look("03_hall_far", Vector3(7.5, 0, 1.0), Vector3(w.x, 1.0, 1.6))
	if w.shown and w.x > 4.5 and w.x < 7.5: _look("04_hall_near", Vector3(w.x + 2.0, 0, 0.6), Vector3(w.x, 1.3, 1.6))
	if d.phase == "errand" and main.player.global_position.z > 3: snap("05_kitchen" if main.player.global_position.x < 6 else "06_mam")
	if ui.mode == "read": snap("07_read_" + d.phase)
	if main.player.cam.get_child_count() > 4 and main.shake > 0.9: snap("21_face_" + d.phase)
	if d.phase == "pages" and room(main.player.global_position) in ["old", "front", "bath"] and not main.player.locked and main.player.velocity.length() > 1.0: snap("22_" + room(main.player.global_position))
	if d.phase == "hall" and d.tracker and main.bag.held and main.bag.pressure > 0.85: snap("23_hud")
	if d.phase == "hall" and d.tracker and not main.bag.held and not main.player.locked: snap("24_marker")
	if main.walker.watching and main.walker.shown and ui.black.modulate.a < 0.05: snap("25_watching")
	if d.phase == "hold" and d._denied >= 2 and room(main.player.global_position) == "ivo": snap("16_erased")
	if d.phase == "final" and d.tracker: _path_shots(d)
	if d.phase == "loft" and State.facts.loft == 0 and main.player.position.y < 5: _look("17_moved_loft", Vector3(8.0, 0, -3.4), Vector3(6.3, 1.4, -1.35))
	if d.phase == "final" and want == "wait" and State.clock == 180 and ui.mode == "choose": snap("18_wait_end")
	if main.board.active: snap("08_board" if main.board.written == "" else ("09_board_col" if main.board.in_row else "10_board_row"))
	if main.board.written == "LET ME SLEEP" and ui.sub.text != "": snap("11_sleep")
	if d.phase == "loft" and main.player.global_position.y > 10 and not main.player.locked: snap("12_loft")
	if ui.mode == "hold" and ui.sub.visible_characters > 20: snap("13_wait")
	if ui.mode == "blink" and ui.black.modulate.a < 0.05: snap("14_ivo_pov")
	if ui.page.visible and not _seen.has(ui.page_text.text):
		_seen[ui.page_text.text] = true
		log_("page fits: %s" % (ui.page_text.get_content_height() <= ui.page_text.size.y))
	if d.phase == "final" and main.player.cam.top_level and main.player.locked and ui.sub.visible_characters > 6 and want != "lie": snap("15_end")

func _path_shots(_d: Director) -> void:
	if main.ui._obj_t < 5.0 and not main.player.locked:
		for k in ["LETTING", "LIE.", "WAITING"]:
			if k in main.ui.obj.text and not "How does" in main.ui.obj.text: snap("20_path_" + k.trim_suffix("."))

var _looking := false
func _look(n: String, from: Vector3, at: Vector3) -> void:
	if _shot.has(n) or _looking: return
	_looking = true
	var c := Camera3D.new()
	c.fov = 68
	main.world.add_child(c)
	c.global_position = from + Vector3(0, 1.52, 0)
	c.look_at(at)
	var l: SpotLight3D = main.player.torch.duplicate()
	c.add_child(l)
	c.current = true
	await get_tree().process_frame
	await get_tree().process_frame
	await snap(n)
	main.player.cam.current = true
	c.queue_free()
	_looking = false
