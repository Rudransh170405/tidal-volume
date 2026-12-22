class_name Hose
extends MeshInstance3D
## Corrugated tube from his throat to wherever the bag is. Rebuilt every frame so it drags and sags.

const SEG := 22
const SIDES := 7
var a := Vector3.ZERO
var b := Vector3.ZERO
var slack := 5.8
var _im := ImmediateMesh.new()

func _ready() -> void:
	mesh = _im
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.40, 0.46, 0.46)
	m.roughness = 0.45
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = m
	custom_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 40, 40))

func _process(_dt: float) -> void:
	var sag := clampf((slack - a.distance_to(b)) * 0.16, 0.05, 0.7)
	var pts := PackedVector3Array()
	for i in SEG + 1:
		var t := i / float(SEG)
		var p := a.lerp(b, t)
		p.y = maxf(0.03, p.y - sag * 4.0 * t * (1.0 - t) + 0.05 * sin(t * PI) * sin(t * 9.0))
		pts.append(p)
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in SEG:
		for k in SIDES + 1:
			for j in [i, i + 1]:
				var d := (pts[mini(j + 1, SEG)] - pts[maxi(j - 1, 0)]).normalized()
				var s := d.cross(Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).normalized()
				var n := s.rotated(d, TAU * k / SIDES)
				_im.surface_set_normal(n)
				_im.surface_add_vertex(pts[j] + n * (0.0105 if j % 2 else 0.0130))
	_im.surface_end()
