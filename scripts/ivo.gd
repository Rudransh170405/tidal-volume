class_name Ivo
extends Node3D
## Nine years in this bed. One blink for yes, two for no.

const SKIN := Color(0.50, 0.38, 0.34)
var openness := 0.0           ## 0 shut .. 1 wide
var gaze: Node3D              ## who he is looking at
var chest := 0.0
var _lid := 0.0
var _shut := 0.0
var _eyes: Array[Node3D] = []
var _lids: Array[Node3D] = []
var bust: Node3D
var _t := 0.0

func _ready() -> void:
	bust = House.model("ivo")
	add_child(bust)
	bust.rotation.x = deg_to_rad(-58)
	for sx in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(0.034 * sx, 0.0125, 0.0715)
		bust.add_child(pivot)
		var ball := MeshInstance3D.new()
		var s := SphereMesh.new()
		s.radius = 0.0148
		s.height = 0.0296
		s.radial_segments = 24
		s.rings = 14
		ball.mesh = s
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/eye.gdshader")
		ball.material_override = m
		pivot.add_child(ball)
		_eyes.append(ball)
		var lid := MeshInstance3D.new()
		var h := SphereMesh.new()
		h.radius = 0.0163
		h.height = 0.0163
		h.is_hemisphere = true
		h.radial_segments = 20
		h.rings = 8
		lid.mesh = h
		var lm := StandardMaterial3D.new()
		lm.albedo_color = SKIN
		lm.roughness = 0.7
		lm.cull_mode = BaseMaterial3D.CULL_DISABLED
		lid.material_override = lm
		pivot.add_child(lid)
		_lids.append(lid)

## Nell's hand over his eyes.
var covered := false

func face() -> Vector3:
	return bust.to_global(Vector3(0, -0.005, 0.09))

func stoma() -> Vector3:
	return bust.to_global(Vector3(0, -0.165, 0.02))

## Await it: n deliberate blinks, with a small dry click for each.
func blink(n: int, gap := 0.34) -> void:
	for i in n:
		_shut = 1.0
		Sfx.play("blink", null, 0)
		await get_tree().create_timer(0.2, false).timeout
		_shut = 0.0
		await get_tree().create_timer(gap, false).timeout

func _process(dt: float) -> void:
	_t += dt
	_lid = move_toward(_lid, (0.0 if covered else openness) * (1.0 - _shut), dt * 9.0)
	chest = move_toward(chest, 0.0, dt * 0.5)
	for l in _lids:
		l.rotation.x = lerpf(deg_to_rad(96), deg_to_rad(18), _lid)
	for e in _eyes:
		var want := Vector3.ZERO
		if gaze and is_instance_valid(gaze):
			var d: Vector3 = (bust.global_basis.inverse() * (gaze.global_position - e.global_position)).normalized()
			want = Vector3(clampf(-d.y, -0.55, 0.6), clampf(atan2(d.x, maxf(d.z, 0.05)), -0.75, 0.75), 0)
		# eyes don't glide. they jump.
		if e.rotation.distance_to(want) > 0.09:
			e.rotation = want
