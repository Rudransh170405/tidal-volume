class_name Player
extends CharacterBody3D
## Nell. Slow, tired, and always listening to the oximeter.

const SPEED := 2.7
var locked := true
var cam := Camera3D.new()
var torch := SpotLight3D.new()
var hand := Node3D.new()            ## view model holding the bag
var bag_mesh: Node3D
var target: Interactable
var auto_dir := Vector3.ZERO        ## the test harness walks with this
var _fresh := false
var _pitch := 0.0
var _bob := 0.0
var _stride := 0.0
var _view: Tween

func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	var c := CollisionShape3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.24
	s.height = 1.6
	c.shape = s
	c.position.y = 0.8
	add_child(c)
	cam.position.y = 1.52
	cam.fov = 68
	cam.near = 0.03
	cam.far = 40
	add_child(cam)
	torch.spot_range = 9.0
	torch.spot_angle = 27
	torch.spot_angle_attenuation = 1.4
	torch.light_energy = 2.6
	torch.light_color = Color(1.0, 0.89, 0.70)
	torch.shadow_enabled = true
	torch.position = Vector3(0.18, -0.12, 0.05)
	torch.visible = false
	torch.light_cull_mask = 1           # layer 2 is the hands: lit softly, never by the torch
	cam.add_child(torch)
	bag_mesh = House.model("bag")
	hand.add_child(bag_mesh)
	hand.add_child(House.model("hand"))
	for h in hand.find_children("*", "MeshInstance3D", true, false):
		h.layers = 2
	hand.position = Vector3(0.16, -0.22, -0.42)
	hand.rotation_degrees = Vector3(14, 12, 6)
	hand.visible = false
	cam.add_child(hand)
	var glow := OmniLight3D.new()    # so the hands are never pure black
	glow.omni_range = 1.1
	glow.light_energy = 0.10
	glow.light_color = Color(0.75, 0.85, 0.9)
	glow.position = Vector3(0, 0.05, -0.15)
	cam.add_child(glow)

func look(rel: Vector2) -> void:
	if locked:
		return
	rotate_y(-rel.x * 0.0022 * State.save.sens)
	_pitch = clampf(_pitch - rel.y * 0.0022 * State.save.sens, -1.35, 1.35)
	cam.rotation.x = _pitch

func place(pos: Vector3, yaw_deg: float, pitch_deg := 0.0) -> void:
	position = pos
	velocity = Vector3.ZERO
	rotation = Vector3(0, deg_to_rad(yaw_deg), 0)
	_pitch = deg_to_rad(pitch_deg)
	cam.rotation = Vector3(_pitch, 0, 0)
	reset_physics_interpolation()

func aim(at: Vector3) -> void:
	var d := at - cam.global_position
	rotation.y = atan2(-d.x, -d.z)
	_pitch = atan2(d.y, Vector2(d.x, d.z).length())
	cam.rotation = Vector3(_pitch, 0, 0)

## Lean the camera somewhere (his face, the hatch) and come back later.
func lean(pos: Vector3, at: Vector3, time := 1.2, up := Vector3.UP) -> void:
	locked = true
	cam.top_level = true
	if _view: _view.kill()
	var to := Transform3D(Basis.looking_at(at - pos, up), pos)
	if time <= 0.0:
		cam.global_transform = to
	else:
		_view = create_tween().set_trans(Tween.TRANS_SINE)
		_view.tween_property(cam, "global_transform", to, time)
		await _view.finished

func unlean(time := 0.8) -> void:
	if _view: _view.kill()
	var to := global_transform * Transform3D(Basis.from_euler(Vector3(_pitch, 0, 0)), Vector3(0, 1.52, 0))
	if time > 0.0 and cam.top_level:
		_view = create_tween().set_trans(Tween.TRANS_SINE)
		_view.tween_property(cam, "global_transform", to, time)
		await _view.finished
	cam.top_level = false
	cam.transform = Transform3D(Basis.from_euler(Vector3(_pitch, 0, 0)), Vector3(0, 1.52, 0))
	locked = false

func _process(dt: float) -> void:
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if stick:
		look(stick * 1100.0 * dt)
	if not locked and Input.is_action_just_pressed("torch") and torch.has_meta("have"):
		torch.visible = not torch.visible
		Sfx.play("tick", null, -4)
	torch.light_energy = move_toward(torch.light_energy, 0.55 if cam.top_level else 2.6, dt * 3.0)
	_find()
	if target and _fresh and Input.is_action_just_pressed("interact"):
		target.used.emit()
	# the press that closes a page or ends a call must not also open the next one
	if locked:
		_fresh = false
	elif not Input.is_action_pressed("interact"):
		_fresh = true

func _find() -> void:
	target = null
	if locked:
		return
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * 2.1, 3)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.collider is Interactable and hit.collider.enabled:
		target = hit.collider

func _physics_process(dt: float) -> void:
	var d := Vector3.ZERO
	if not locked:
		var v := Input.get_vector("left", "right", "fwd", "back")
		d = (global_basis * Vector3(v.x, 0, v.y)).limit_length(1.0)
		if auto_dir:
			d = auto_dir
	velocity = velocity.lerp(d * SPEED, minf(1.0, dt * 9.0))
	velocity.y = 0.0
	move_and_slide()
	var sp := velocity.length()
	_bob += dt * sp * 3.1
	if not cam.top_level:
		cam.position = Vector3(cos(_bob) * 0.014, 1.52 + sin(_bob * 2.0) * 0.019, 0) if sp > 0.2 else cam.position.lerp(Vector3(0, 1.52, 0), dt * 6.0)
	_stride += sp * dt
	if _stride > 0.78:
		_stride = 0.0
		Sfx.any("foot", 3, global_position, -7)
