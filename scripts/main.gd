extends Node
## Assembles the scene, owns the title, pause and settings screens, and hands the night to the Director.

var box := SubViewportContainer.new()
var view := SubViewport.new()
var world := Node3D.new()
var house := House.new()
var player := Player.new()
var ivo := Ivo.new()
var walker := Walker.new()
var bag := Bag.new()
var hose := Hose.new()
var ui := GameUI.new()
var board := Letterboard.new()
var director := Director.new()
var hud := Hud.new()
var scares := Scares.new()
var shake := 0.0
var post := ShaderMaterial.new()
var env := Environment.new()
var playing := false
var dread := 0.0

func _ready() -> void:
	randomize()
	get_tree().auto_accept_quit = false
	post.shader = load("res://shaders/post.gdshader")
	box.material = post
	box.stretch = true
	box.stretch_shrink = 2
	box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.audio_listener_enable_3d = true
	view.positional_shadow_atlas_size = 2048
	add_child(box)
	box.add_child(view)
	view.add_child(world)
	Sfx.world = world
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.34, 0.42, 0.52)
	env.ambient_light_energy = 0.13
	env.fog_enabled = true
	env.fog_light_color = Color(0.01, 0.014, 0.018)
	env.fog_density = 0.045
	var we := WorldEnvironment.new()
	we.environment = env
	for n in [we, house, walker, ivo, player, hose]:
		world.add_child(n)
	ivo.position = Vector3(8.75, 1.045, -4.72)
	ivo.gaze = player.cam
	walker.player = player
	add_child(bag)
	add_child(ui)
	board.ivo = ivo
	board.font = ui.type
	board.pen = ui.pen
	ui.root.add_child(board)
	ui.root.move_child(board, 2)
	hud.m = self
	hud.font = ui.type
	ui.root.add_child(hud)
	ui.root.move_child(hud, 2)
	scares.m = self
	add_child(scares)
	bag.breath.connect(func(v: float, _over: bool) -> void:
		ivo.chest = minf(1.0, v)
		Sfx.play("exhale", ivo.stoma(), -8)
		walker.borrow(v))
	bag.beeped.connect(func(p: float) -> void: Sfx.play("beep", Vector3(8.12, 1.17, -4.7), -9, p))
	director.m = self
	add_child(director)
	title()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autoplay") and OS.is_debug_build():
			var t: Node = load("res://tests/%s.gd" % ("checks" if a.ends_with("=checks") else "autoplay")).new()
			t.main = self
			t.plan = a.get_slice("=", 1)
			add_child(t)

func title() -> void:
	playing = false
	State.new_run()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	house.power(false)
	player.cam.top_level = true
	player.cam.global_transform = Transform3D(Basis.IDENTITY, Vector3(7.5, 1.45, 1.75)).looking_at(Vector3(8.5, 0.95, -4.4))
	Sfx.loop("rain", "rain", null, -14)
	Sfx.loop("drone", "drone", null, -12)
	ui.sat.visible = false
	var h := Label.new()
	h.text = "TIDAL VOLUME"
	h.add_theme_font_size_override("font_size", 66)
	h.modulate = GameUI.PAPER
	h.z_index = 1
	h.name = "TitleText"
	ui.root.add_child(h)
	h.anchor_left = 0.09
	h.anchor_top = 0.16
	var s := Label.new()
	s.name = "TitleSub"
	s.anchor_left = 0.092
	s.anchor_top = 0.30
	s.modulate = Color(GameUI.PAPER, 0.62)
	ui.root.add_child(s)
	var v := Label.new()
	v.name = "TitleVersion"
	v.text = "v" + str(ProjectSettings.get_setting("application/config/version"))
	v.modulate = Color(GameUI.PAPER, 0.35)
	v.anchor_left = 0.935
	v.anchor_top = 0.94
	ui.root.add_child(v)
	_title_menu()

func _since() -> String:
	var t := State.since_put_down()
	match String(State.save.ending):
		"wait":
			return "He stopped %s ago.\nThere's no hurry now." % t if t else ""
		"saint":
			return "You haven't looked at his eyes for %s." % t if t else ""
		"speak":
			return "It has been %s since anyone breathed for him who loved him." % t if t else ""
	return "You put the bag down %s ago.\nHe doesn't have %s." % [t, "that long"] if t else ""

func _title_menu() -> void:
	var items := [["Begin" if not State.again() else "Play again from the start", _begin]]
	if State.again():
		items.append(["The last minute: choose another ending", _last_minute])
		items.append(["Endings  (%d of 3)" % State.save.endings.size(), _endings])
	items.append_array([
		["Settings", func() -> void: _settings(_title_menu, false)],
		["Put the bag down", _quit]])
	ui.show_menu(items)

func _last_minute() -> void:
	director.start_at = "final"
	_begin()

## What you've found, and how to find the rest.
func _endings() -> void:
	var out := []
	for e in Director.ENDINGS:
		var got: bool = e[0] in State.save.endings
		var l := Label.new()
		l.text = "%s\n    %s" % [e[1] if got else "Not found yet", e[2] if got else "How: " + e[3]]
		l.modulate = GameUI.PAPER if got else Color(GameUI.PAPER, 0.62)
		l.add_theme_font_size_override("font_size", 19)
		out.append(l)
	out.append(["Back", _title_menu])
	ui.show_menu(out, true)

func _begin() -> void:
	ui.hide_menu()
	for n in ["TitleText", "TitleSub", "TitleVersion"]:
		ui.root.get_node(n).queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	playing = true
	director.night()

func _settings(back: Callable, dim: bool) -> void:
	var sat := ["Oxygen number on screen: %s" % ("on" if State.save.show_sat else "off"), func() -> void:
		State.save.show_sat = not State.save.show_sat
		_settings(back, dim)]
	var flip := func(label: String, key: String) -> Array:
		return ["%s: %s" % [label, "on" if State.save[key] else "off"], func() -> void:
			State.save[key] = not State.save[key]
			_settings(back, dim)]
	ui.show_menu([
		ui.slider("Mouse", "sens", 0.2, 3.0, func() -> void: pass),
		ui.slider("Volume", "volume", 0.0, 1.0, func() -> void: Sfx.set_volume(State.save.volume)),
		ui.slider("Brightness", "gamma", 0.7, 1.8, func() -> void: pass),
		sat,
		flip.call("Markers showing where to go", "guide"),
		flip.call("Jump scares", "scares"),
		["Fullscreen", func() -> void:
			var w := get_window()
			w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN],
		["Back", func() -> void:
			State.store()
			back.call()]], dim)

func _pause_menu() -> void:
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.show_menu([
		["Pick it back up", _resume],
		["Settings", func() -> void: _settings(_pause_menu, true)],
		["Put the bag down", _quit]], true)

func _resume() -> void:
	ui.hide_menu()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## The game remembers the second you stopped.
func _quit() -> void:
	State.put_down()
	get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()

func restart() -> void:
	Sfx.hush(0.2)
	get_tree().reload_current_scene()

func _unhandled_input(e: InputEvent) -> void:
	if not playing:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.look(e.screen_relative)
	elif e.is_action_pressed("pause") and not get_tree().paused:
		_pause_menu()

func _process(dt: float) -> void:
	if not playing:
		var s := ui.root.get_node_or_null("TitleSub")
		if s:
			s.text = _since()
	var p: float = bag.pressure
	player.bag_mesh.scale = Vector3(1.0 + p * 0.04, 1.0 - p * 0.42, 1.0 - p * 0.34)
	player.hand.position.y = -0.22 - p * 0.012 + 0.004 * sin(Time.get_ticks_msec() * 0.0013)
	hose.a = ivo.stoma()
	hose.b = player.bag_mesh.to_global(Vector3(-0.16, -0.045, 0)) if player.hand.visible else house.hook
	house.parts.blanket.scale.y = 1.0 + ivo.chest * 0.22
	house.ox_label.text = "NELL" if bag.lie > 0.0 else ("%d" % bag.sat() if bag.air > 0.0 else "--")
	house.ox_label.modulate = Color(0.35, 1.0, 0.5) if bag.air > 0.3 else Color(1.0, 0.3, 0.2)
	ui.sat.visible = playing and State.save.show_sat and bag.drain > 0.0
	ui.sat.text = "N E L L" if bag.lie > 0.0 else "%d%%" % bag.sat()
	player.cam.h_offset = randf_range(-1, 1) * 0.02 * shake
	player.cam.v_offset = randf_range(-1, 1) * 0.02 * shake
	ui.sat.modulate = Color(0.6, 0.85, 0.66, 0.55).lerp(Color(1.0, 0.25, 0.18, 1.0), smoothstep(0.6, 0.15, bag.air))
	var near := 0.0
	if walker.shown:
		near = 1.0 - smoothstep(1.0, 7.0, walker.global_position.distance_to(player.global_position))
	dread = move_toward(dread, near, dt * 0.6)
	Sfx.level("dread", lerpf(-46.0, -6.0, sqrt(dread)))
	post.set_shader_parameter("swell", p)
	post.set_shader_parameter("air", bag.air)
	post.set_shader_parameter("dread", dread)
	post.set_shader_parameter("gamma", State.save.gamma)
	post.set_shader_parameter("res", Vector2(view.size))
	if ui.mode != "hold":
		ui.prompt.text = "E   " + player.target.prompt if player.target else ""
	ui.dot.visible = playing and not player.locked
	ui.hint.visible = playing and not player.locked and bag.held
