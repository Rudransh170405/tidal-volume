class_name Scares
extends Node
## Everything that jumps, stands where it shouldn't, or lies to you through the interface.
## Settings > Jump scares: off keeps the glimpses and drops the faces and the screaming.

var m
var mischief := false          ## interface lies are allowed right now
var _next := 22.0
var count := 0                 ## how many have actually fired (read by the tests)

func t(s: float) -> void:
	await get_tree().create_timer(s, false).timeout

## It, in your face, with a mouth. One frame of warning.
func face(time := 0.75, model := "scream") -> void:
	count += 1
	if not State.save.scares:
		Sfx.play("lapse", null, -8)
		await m.ui.fade(1.0, 0.3)
		await t(0.4)
		await m.ui.fade(0.0, 0.5)
		return
	var cam: Camera3D = m.player.cam
	var f := House.model(model)
	var l := OmniLight3D.new()
	l.omni_range = 1.6
	l.light_energy = 0.32
	l.light_color = Color(0.85, 0.92, 1.0)
	l.position = Vector3(0.20, -0.30, -0.08)          # from below
	cam.add_child(f)
	cam.add_child(l)
	Sfx.play("scream", null, 0)
	var was: bool = m.player.hand.visible
	m.player.hand.visible = false
	var s := 0.0
	while s < time:
		s += get_process_delta_time()
		var k := minf(1.0, s / 0.10)
		f.position = Vector3(randf_range(-1, 1) * 0.008, 0.04 + randf_range(-1, 1) * 0.008, lerpf(-0.95, -0.34, k))
		f.rotation = Vector3(0.05, randf_range(-0.03, 0.03), 0.10 + randf_range(-0.05, 0.05))
		m.shake = 1.0
		await get_tree().process_frame
	f.queue_free()
	l.queue_free()
	m.player.hand.visible = was and m.bag.held
	m.shake = 0.0

## A figure stands somewhere. The moment you have really seen it, it's gone.
func glimpse(at: Vector3, yaw_deg: float, model := "walker_3", wait := 14.0, sound := "sting", hold := 0.45) -> void:
	var f := House.model(model)
	f.position = at
	f.rotation_degrees.y = yaw_deg
	m.world.add_child(f)
	var l := OmniLight3D.new()
	l.omni_range = 1.8
	l.light_energy = 0.35
	l.light_color = Color(0.7, 0.8, 1.0)
	l.position = Vector3(0, 1.7, 0.7)
	f.add_child(l)
	var eye := at + Vector3(0, 1.1, 0)
	while wait > 0.0:
		wait -= get_process_delta_time()
		var cam: Camera3D = m.player.cam
		var to: Vector3 = eye - cam.global_position
		if not m.ui.page.visible and to.length() < 9.0 and (-cam.global_basis.z).dot(to.normalized()) > 0.80 and _clear(cam.global_position, eye):
			count += 1
			Sfx.play(sound, null, -1 if State.save.scares else -14)
			m.shake = 0.5 if State.save.scares else 0.0
			await t(hold)
			break
		await get_tree().process_frame
	m.shake = 0.0
	f.queue_free()

func _clear(a: Vector3, b: Vector3) -> bool:
	return m.world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()

## Turn round.
func behind() -> void:
	var p: Player = m.player
	var back := p.global_basis.z
	back.y = 0
	var at := p.global_position + back.normalized() * 1.25
	at.z = clampf(at.z, 0.45, 1.75)
	Sfx.play("whisper", at + Vector3(0, 1.6, 0), 2)
	m.ui.caption("someone is whispering, right behind you")
	await glimpse(at, rad_to_deg(atan2(p.global_position.x - at.x, p.global_position.z - at.z)), "walker_3", 9.0, "scream" if State.save.scares else "sting", 0.35)

## It has come in after you and is standing in the doorway.
func behind_room(at: Vector3, yaw: float) -> void:
	await glimpse(at, yaw, "walker_3", 12.0, "sting", 0.5)

func _process(dt: float) -> void:
	if not mischief or m.player.locked or get_tree().paused:
		return
	_next -= dt
	if _next > 0.0:
		return
	_next = randf_range(16, 34)
	match randi() % 5:
		0: _swap(m.ui.hint, "Q   let him go", 0.5)
		1: _swap(m.ui.obj, "he can hear you", 0.55)
		2:
			Sfx.play("knock", m.player.global_position + Vector3(randf_range(-3, 3), 1.3, 3.0), 0)
			m.ui.caption("knocking, inside the wall")
		3:
			m.bag.lie = 1.1                    # the oximeter
		4: Sfx.any("voice_ivo", 6, m.player.global_position + m.player.global_basis.z * 1.5 + Vector3(0, 1.5, 0), 0, 0.7)

func _swap(l: Label, s: String, time: float) -> void:
	l.set_meta("lie", s)
	await t(time)
	l.remove_meta("lie")

## For three seconds the game pretends it was never running.
func false_title() -> void:
	count += 1
	var ui: GameUI = m.ui
	m.player.locked = true
	m.bag.drain = 0.0
	Sfx.play("power_down", null, -6)
	ui.fade(1.0, 0.0)
	await t(1.3)
	ui.card_text.visible_characters = -1
	ui.card_text.text = "[center][font_size=60]TIDAL VOLUME[/font_size]\n\nYou put the bag down 9 years ago.[/center]"
	await t(2.8)
	ui.card_text.text = "[center][font_size=60]TIDAL VOLUME[/font_size]\n\n[color=#b83a2c]pick it up[/color][/center]"
	await t(1.1)
	ui.card_text.text = ""
	ui.fade(0.0, 0.0)
	Sfx.play("sting", null, -2)
	m.bag.drain = 1.0
	m.player.locked = false
