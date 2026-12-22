class_name Walker
extends Node3D
## It has no breath of its own. It borrows. Each breath given to Ivo moves it, by that much and
## no more; between breaths it is a statue. It never turns to look at you, until the last minute.

signal reached
signal touched

const START := 1.7
const END := 12.75
const STEP := 0.62

var x := START
var weight := 1.0             ## denials make it heavier
var active := false
var shown := false
var steps := 0
var player: Player
var watching := false         ## turned to face the player, once
var _poses: Array[Node3D] = []
var _busy := false
var _queue := 0.0
var _grace := 0.0

func _ready() -> void:
	for i in 4:
		var m := House.model("walker_%d" % i)
		_poses.append(m)
		add_child(m)
	rotation.y = PI / 2
	_settle()

func reveal(on: bool) -> void:
	shown = on
	active = on
	_settle()

## Bedside defence: cover his eyes and it loses ground.
func shove(metres: float) -> void:
	_queue = 0.0
	x = maxf(START, x - metres)
	_grace = 1.0
	_settle()
	Sfx.any("step", 4, position, 0)

func reset(at := START) -> void:
	x = at
	_queue = 0.0
	_grace = 1.0
	_settle()

func _settle() -> void:
	visible = shown
	position = Vector3(x, 0, lerpf(1.62, 1.05, smoothstep(10.5, END, x)))
	rotation.y = PI if watching else PI / 2
	var p := 3 if watching or x > END - 0.7 else (0 if x < 3.4 else 1 + steps % 2)
	for i in 4:
		_poses[i].visible = i == p

func mouth() -> Vector3:
	return Vector3(x, 1.5 if x > 3.4 else 0.6, position.z)

func borrow(volume: float) -> void:
	if not active:
		return
	_queue += volume * STEP * weight
	if _busy:
		return
	_busy = true
	await get_tree().create_timer(0.45, false).timeout
	Sfx.any("answer", 3, mouth(), 1)
	await get_tree().create_timer(0.75, false).timeout
	var d := _queue
	_queue = 0.0
	if active and d > 0.0:
		Sfx.any("step", 4, position, 2)
		for i in 3:                         # three frames, like something filmed badly
			x = minf(END, x + d / 3.0)
			steps += 1 if i == 2 else 0
			_settle()
			_poses[0].rotation.z = randf_range(-0.03, 0.03)
			await get_tree().create_timer(0.09, false).timeout
		if x >= END and active:
			active = false
			reached.emit()
	_busy = false

func _process(dt: float) -> void:
	_grace = maxf(0.0, _grace - dt)
	if not active or player == null:
		return
	var d := Vector2(player.global_position.x - x, player.global_position.z - position.z).length()
	if d < 0.44 and _grace <= 0.0 and not player.locked:
		_grace = 3.0
		touched.emit()
