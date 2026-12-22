class_name Bag
extends Node
## THE verb. Hold to squeeze, let go before it's too much, let it refill.
## Every breath reports its volume, and something else in the house moves by exactly that amount.

signal breath(volume: float, over: bool)
signal emptied

const LAST := 45.0            ## seconds from full to nothing
const GIVE := 0.145           ## air returned by one full breath

var held := false
var locked := false           ## cutscenes
var drain := 0.0              ## 0 = stopped, 1 = real
var floor_air := 0.0
var air := 1.0
var pressure := 0.0
var refill := 1.0
var given := 0                ## proper breaths this run
var _spent := false
var _beat := 0.0

func sat() -> int:
	return int(round(68 + 31 * pow(air, 0.7)))

func _process(dt: float) -> void:
	if drain > 0.0:
		var was := air
		air = maxf(floor_air if was >= floor_air else was, air - dt * drain / LAST)
		if air <= 0.0 and was > 0.0:
			emptied.emit()
	refill = minf(1.0, refill + dt / 1.15)
	var want := held and not locked and Input.is_action_pressed("squeeze")
	if not want:
		if pressure > 0.0 and not _spent:
			_deliver(false)
		pressure = maxf(0.0, pressure - dt * 3.0)
		_spent = false
	elif not _spent:
		if pressure == 0.0:
			Sfx.play("squeeze", null, -5, lerpf(1.25, 0.95, refill))
		pressure += dt / 1.0
		if pressure > 1.42:
			_deliver(true)
			_spent = true
	else:
		pressure = maxf(0.0, pressure - dt * 3.0)
	if air > 0.0 and drain > 0.0:
		_beat -= dt
		if _beat <= 0.0:
			_beat = lerpf(0.62, 1.15, air)
			beeped.emit(lerpf(0.62, 1.0, air))

signal beeped(pitch: float)

func _deliver(over: bool) -> void:
	var v := minf(pressure, 1.0) * refill
	pressure = minf(pressure, 1.0)
	refill = 0.0
	if v < 0.08:
		return
	air = minf(1.0, air + (GIVE * v if not over else GIVE * 0.3))
	if v > 0.55 and not over:
		given += 1
	Sfx.play("overpressure" if over else "refill", null, -6)
	breath.emit(v, over)
