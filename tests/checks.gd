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
	await t(0.5)
	main.ui.hide_menu()
	main.playing = true
	var p: Player = main.player
	p.unlean(0.0)
	# every readable thing opens with E, closes with E, and stays closed
	for r in [["paper", Vector3(2.5, 0, 3.7)], ["dishes", Vector3(3.55, 0, 5.8)], ["chart", Vector3(6.2, 0, -2.4)], ["photo", Vector3(5.6, 0, 1.0)], ["bell", Vector3(11.4, 0, 5.6)], ["battery", Vector3(10.6, 0, 5.1)], ["manual", Vector3(9.6, 0, -3.2)]]:
		p.locked = false
		p.place(r[1], 0)
		p.aim(main.house.things[r[0]].global_position)
		await t(0.3)
		await key(KEY_E)
		var opened: bool = main.ui.page.visible
		await t(1.0)
		await key(KEY_E)
		await t(0.6)
		check("%s can be read and put down" % r[0], opened and not main.ui.page.visible and not p.locked, "opened=%s still_open=%s" % [opened, main.ui.page.visible])
		while main.ui.page.visible:       # let a stuck page go so the rest can run
			p.place(Vector3(7.5, 0, 1.1), 180)
			main.ui._skip = true
			await get_tree().process_frame
	# the oximeter counts down one at a time, on the beep
	p.locked = true
	main.bag.air = 1.0
	main.bag.drain = 1.0
	main.bag.beeped.connect(func(_x: float) -> void: _beat.call_deferred())
	await t(33.0)
	var gaps := []
	var drops := []
	for i in range(3, beats.size()):
		gaps.append(snappedf(beats[i][0] - beats[i - 1][0], 0.01))
		drops.append(beats[i - 1][1] - beats[i][1])
	print("      numbers: ", beats.map(func(b): return b[1]))
	check("one beep a second", gaps.max() <= 1.08 and gaps.min() >= 0.92, "%s..%s" % [gaps.min(), gaps.max()])
	check("one number per beep", drops.max() == 1 and drops.min() == 1)
	get_tree().quit(1 if bad else 0)

var _clock := 0.0
func _process(dt: float) -> void:
	_clock += dt

func _beat() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	beats.append([_clock, int(main.house.ox_label.text)])
