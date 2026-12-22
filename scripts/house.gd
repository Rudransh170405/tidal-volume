class_name House
extends Node3D
## 14 Harrow Lane, built from boxes. x runs down the hall, from the loft ladder (0) to the telephone (14).
## Anything Nell denies on the telephone is removed here by erase().

const H := 2.6
const T := 0.12
const LOFT := Vector3(0, 20, 0)

var things := {}              ## name -> Interactable
var parts := {}               ## name -> Node3D that a lie can remove
var candle: OmniLight3D
var window_light: OmniLight3D
var ceiling_lamp: OmniLight3D
var phone_light: OmniLight3D
var ox_label: Label3D
var clock_label: Label3D
var mam_door: Node3D
var leaves := {}              ## closed doors, by thing name -> [leaf, open angle]
var tv: OmniLight3D
var handset: Node3D
var hook := Vector3(8.02, 0.98, -4.0)
var _mats := {}
var _t := 0.0
var _flash := 6.0

static func model(n: String) -> Node3D:
	var s: Node3D = load("res://assets/models/%s.glb" % n).instantiate()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.72
	for c in s.find_children("*", "MeshInstance3D", true, false):
		c.material_override = m
	return s

func mat(tex: String, scale_ := 0.75, tint := Color.WHITE) -> StandardMaterial3D:
	var k := "%s%s%s" % [tex, scale_, tint]
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = tint
		m.roughness = 0.92
		if tex != "":
			m.albedo_texture = load("res://assets/textures/%s.png" % tex)
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE * scale_
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		_mats[k] = m
	return _mats[k]

func box(pos: Vector3, size: Vector3, m: Material, solid := true, parent: Node3D = self) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	i.mesh = b
	i.material_override = m
	i.position = pos
	parent.add_child(i)
	if solid:
		var s := StaticBody3D.new()
		var c := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		c.shape = sh
		s.add_child(c)
		i.add_child(s)
	return i

func cyl(pos: Vector3, r: float, h: float, m: Material, parent: Node3D = self, r2 := -1.0) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r if r2 < 0 else r2
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 14
	i.mesh = c
	i.material_override = m
	i.position = pos
	parent.add_child(i)
	return i

func light(pos: Vector3, col: Color, e: float, r: float, shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = e
	l.omni_range = r
	l.shadow_enabled = shadow
	add_child(l)
	return l

func text(s: String, pos: Vector3, yaw: float, size: int, col: Color, parent: Node3D = self) -> Label3D:
	var l := Label3D.new()
	l.text = s
	l.font_size = size
	l.pixel_size = 0.001
	l.modulate = col
	l.outline_size = 0
	l.position = pos
	l.rotation_degrees.y = yaw
	parent.add_child(l)
	return l

func thing(n: String, pos: Vector3, size: Vector3, prompt: String) -> Interactable:
	things[n] = Interactable.make(self, pos, size, prompt)
	return things[n]

## A wall along x (or z when along_z) with door-sized gaps centred on `doors`.
func wall(a: float, b: float, at: float, doors: Array, m: Material, along_z := false) -> void:
	var cuts := [a]
	for d in doors:
		cuts.append_array([d - 0.5, d + 0.5])
	cuts.append(b)
	for i in range(0, cuts.size(), 2):
		var l: float = cuts[i + 1] - cuts[i]
		if l > 0.01:
			_slab((cuts[i] + cuts[i + 1]) / 2.0, l, H / 2.0, H, at, m, along_z)
	for d in doors:
		_slab(d, 1.0, 2.35, 0.5, at, m, along_z)
		for s in [-0.52, 0.52]:
			_slab(d + s, 0.08, 1.05, 2.1, at, mat("wood"), along_z, 0.2)
		_slab(d, 1.12, 2.12, 0.08, at, mat("wood"), along_z, 0.2)

func _slab(c: float, l: float, y: float, h: float, at: float, m: Material, along_z: bool, th := T) -> void:
	if along_z:
		box(Vector3(at, y, c), Vector3(th, h, l), m)
	else:
		box(Vector3(c, y, at), Vector3(l, h, th), m)

func _ready() -> void:
	var paper := mat("wallpaper", 0.8)
	var dark := mat("wood", 0.9)
	# shells
	for r in [[0, 0, 14, 2.2, "carpet"], [5, -5, 10, 0, "boards"], [0, 2.2, 5, 7, "tiles"], [9, 2.2, 14, 7, "boards"],
			[0, -5, 5, 0, "boards"], [10, -5, 14, 0, "carpet"], [5, 2.2, 9, 7, "tiles"]]:
		var c := Vector3((r[0] + r[2]) / 2.0, 0, (r[1] + r[3]) / 2.0)
		var s := Vector3(r[2] - r[0], 0.1, r[3] - r[1])
		box(c + Vector3(0, -0.05, 0), s, mat(r[4], 0.8))
		if r[1] != 0:
			box(c + Vector3(0, H + 0.05, 0), s, mat("plaster", 0.5))
	# hall ceiling leaves a square hole at the ladder
	box(Vector3(7.9, H + 0.05, 1.1), Vector3(12.2, 0.1, 2.2), mat("plaster", 0.5))
	box(Vector3(0.25, H + 0.05, 1.1), Vector3(0.5, 0.1, 2.2), mat("plaster", 0.5))
	for z in [0.35, 1.85]:
		box(Vector3(1.15, H + 0.05, z), Vector3(1.3, 0.1, 0.7), mat("plaster", 0.5))
	wall(0, 14, 0, [2.5, 7.5, 12.0], paper)
	wall(0, 14, 2.2, [2.5, 7.0, 11.5], paper)
	wall(0, 2.2, 0, [], paper, true)
	wall(0, 2.2, 14, [], paper, true)
	var room := mat("plaster", 0.6, Color(0.80, 0.86, 0.82))
	wall(5, 10, -5, [], room)
	wall(-5, 0, 5, [], room, true)
	wall(-5, 0, 10, [], room, true)
	var kit := mat("plaster", 0.6, Color(0.86, 0.80, 0.62))
	wall(0, 5, 7, [], kit)
	wall(2.2, 7, 0, [], kit, true)
	wall(2.2, 7, 5, [], kit, true)
	var mam := mat("wallpaper", 1.0, Color(0.95, 0.78, 0.76))
	wall(9, 14, 7, [], mam)
	wall(2.2, 7, 9, [], mam, true)
	wall(2.2, 7, 14, [], mam, true)
	wall(0, 5, -5, [], mat("plaster", 0.6, Color(0.55, 0.66, 0.80)))
	wall(-5, 0, 0, [], mat("plaster", 0.6, Color(0.55, 0.66, 0.80)), true)
	wall(10, 14, -5, [], mat("wallpaper", 0.6, Color(1.0, 0.86, 0.62)))
	wall(-5, 0, 14, [], mat("wallpaper", 0.6, Color(1.0, 0.86, 0.62)), true)
	wall(5, 9, 7, [], mat("tiles", 1.2))
	for z in [0.075, 2.125]:                         # skirting and dado, both sides of the hall
		for seg in ([[0, 1.98], [3.02, 6.98], [8.02, 11.48], [12.52, 14]] if z < 1 else [[0, 1.98], [3.02, 6.48], [7.52, 10.98], [12.02, 14]]):
			for yh in [[0.08, 0.16], [0.95, 0.05]]:
				box(Vector3((seg[0] + seg[1]) / 2.0, yh[0], z), Vector3(seg[1] - seg[0], yh[1], 0.04), dark, false)
	_ivo_room(dark)
	_hall(dark)
	_kitchen(dark)
	_mam_room(dark)
	_loft(dark)
	_old_room(dark)
	_front_room(dark)
	_bathroom(dark)

func _leaf(hinge: Vector3, yaw: float) -> Node3D:
	var n := Node3D.new()
	n.position = hinge
	n.rotation_degrees.y = yaw
	add_child(n)
	box(Vector3(0.48, 1.04, 0), Vector3(0.95, 2.06, 0.05), mat("wood", 0.9), true, n)
	for y in [0.55, 1.5]:
		box(Vector3(0.48, y, 0), Vector3(0.66, 0.72, 0.065), mat("wood", 0.9, Color(0.8, 0.8, 0.8)), false, n)
	cyl(Vector3(0.88, 1.0, 0), 0.028, 0.14, mat("metal"), n).rotation_degrees.x = 90
	return n

func _ivo_room(dark: Material) -> void:
	_leaf(Vector3(8.0, 0, -0.05), 100)
	var bed := Vector3(8.75, 0, -3.95)
	var metal := mat("metal", 1.2)
	box(bed + Vector3(0, 0.45, 0), Vector3(1.0, 0.14, 2.05), metal)
	box(bed + Vector3(0, 0.60, 0.1), Vector3(0.96, 0.18, 1.9), mat("cloth", 1.4))
	box(bed + Vector3(0, 0.8, -1.0), Vector3(1.0, 0.7, 0.05), metal)
	box(bed + Vector3(0, 0.6, 1.02), Vector3(1.0, 0.45, 0.05), metal)
	for sx in [-0.45, 0.45]:
		for sz in [-0.95, 0.95]:
			box(bed + Vector3(sx, 0.2, sz), Vector3(0.05, 0.4, 0.05), metal, false)
	var pil := box(bed + Vector3(0, 0.79, -0.76), Vector3(0.66, 0.17, 0.44), mat("cloth", 2.0, Color(1, 0.97, 0.9)), false)
	pil.rotation_degrees.x = 24
	_blanket(bed)
	# ventilator: a pale box with a dead face
	box(Vector3(9.6, 0.5, -4.5), Vector3(0.5, 1.0, 0.5), metal)
	box(Vector3(9.6, 1.17, -4.5), Vector3(0.42, 0.34, 0.36), mat("plaster", 1.0, Color(0.8, 0.84, 0.82)))
	parts["vent_screen"] = box(Vector3(9.6, 1.2, -4.31), Vector3(0.28, 0.16, 0.01), _glow(Color(0.25, 0.7, 0.55), 1.6), false)
	# oximeter clipped to the bed head, facing the room
	box(Vector3(8.12, 1.17, -4.82), Vector3(0.24, 0.17, 0.10), mat("", 1, Color(0.10, 0.11, 0.11)), false)
	ox_label = text("98", Vector3(8.12, 1.17, -4.765), 0, 110, Color(0.35, 1.0, 0.5))
	light(Vector3(8.15, 1.2, -4.55), Color(0.3, 1.0, 0.5), 0.35, 1.9)
	# bedside: chair, table, candle, hook
	for sx in [-0.19, 0.19]:
		for sz in [-0.19, 0.19]:
			box(Vector3(6.5 + sx, 0.22, -4.2 + sz), Vector3(0.04, 0.44, 0.04), dark, false)
	box(Vector3(6.5, 0.46, -4.2), Vector3(0.44, 0.05, 0.44), dark)
	box(Vector3(6.29, 0.8, -4.2), Vector3(0.04, 0.6, 0.44), dark, false)
	box(Vector3(7.85, 0.35, -4.72), Vector3(0.42, 0.7, 0.4), dark)
	cyl(Vector3(7.76, 0.75, -4.70), 0.022, 0.10, mat("", 1, Color(0.85, 0.80, 0.65)))
	parts["flame"] = cyl(Vector3(7.76, 0.825, -4.70), 0.010, 0.04, _glow(Color(1, 0.7, 0.3), 4.0), self, 0.001)
	candle = light(Vector3(7.72, 1.02, -4.55), Color(1.0, 0.66, 0.34), 1.5, 5.6, true)
	cyl(hook + Vector3(0, -0.45, 0), 0.012, 1.1, metal)
	thing("bag", hook + Vector3(0, -0.02, 0), Vector3(0.42, 0.42, 0.42), "take the bag")
	thing("face", bed + Vector3(-0.1, 0.98, -0.62), Vector3(0.5, 0.45, 0.6), "look at him")
	thing("manual", Vector3(9.6, 1.05, -4.3), Vector3(0.52, 0.8, 0.3), "ventilator")
	thing("chart", Vector3(5.13, 1.45, -2.4), Vector3(0.12, 0.5, 0.4), "care chart")
	box(Vector3(5.075, 1.45, -2.4), Vector3(0.02, 0.42, 0.3), mat("cloth", 2, Color(1, 0.98, 0.9)), false)
	# window, storm outside
	var w := Node3D.new()
	add_child(w)
	parts["window"] = w
	box(Vector3(6.6, 1.5, -4.935), Vector3(1.0, 1.1, 0.02), _glow(Color(0.10, 0.14, 0.20), 0.7), false, w)
	for o in [[0, 0.56, 1.1, 0.06], [0, -0.56, 1.1, 0.06], [-0.53, 0, 0.06, 1.1], [0.53, 0, 0.06, 1.1], [0, 0, 0.04, 1.1], [0, 0.1, 1.0, 0.04]]:
		box(Vector3(6.6 + o[0], 1.5 + o[1], -4.92), Vector3(o[2], o[3], 0.05), dark, false, w)
	window_light = light(Vector3(6.6, 1.7, -4.3), Color(0.45, 0.6, 0.85), 0.4, 5.0)
	ceiling_lamp = light(Vector3(7.5, 2.35, -2.5), Color(1.0, 0.86, 0.66), 1.3, 7.0, true)
	box(Vector3(5.35, 0.9, -0.7), Vector3(0.55, 1.8, 1.0), dark)
	# what a denied loft does: the hatch moves here, into his room
	var hz := Vector3(6.3, 0, -1.35)
	var moved := Node3D.new()
	add_child(moved)
	parts["moved_hatch"] = moved
	moved.visible = false
	box(hz + Vector3(0, H - 0.005, 0), Vector3(0.9, 0.02, 0.9), mat("", 1, Color(0.004, 0.004, 0.004)), false, moved)
	_ladder(hz, moved)

func _blanket(bed: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 22
	var nz := 34
	var hgt := func(u: float, v: float) -> float:       # u across -1..1, v chest 0 .. feet 1
		var body := exp(-pow(u / 0.42, 2.0)) * lerpf(0.21, 0.09, smoothstep(0.0, 0.5, v))
		var legs := (exp(-pow((u - 0.22) / 0.15, 2.0)) + exp(-pow((u + 0.22) / 0.15, 2.0))) * 0.075 * smoothstep(0.3, 0.6, v)
		var feet := exp(-pow((v - 0.93) / 0.045, 2.0)) * exp(-pow(u / 0.4, 2.0)) * 0.13
		return body + legs + feet + 0.007 * sin(u * 17.0 + v * 23.0) + 0.006 * sin(v * 41.0 - u * 9.0) - 0.24 * smoothstep(0.86, 1.0, absf(u))
	for j in nz + 1:
		for i in nx + 1:
			var u := i / float(nx) * 2.0 - 1.0
			var v := j / float(nz)
			st.set_uv(Vector2(u, v))
			st.add_vertex(Vector3(u * 0.53, hgt.call(u, v), v * 1.52))
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			for k in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]:
				st.add_index(k)
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var bm := mat("cloth", 1.6, Color(0.42, 0.47, 0.50)).duplicate()
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.material_override = bm
	m.position = bed + Vector3(0, 0.69, -0.5)
	add_child(m)
	parts["blanket"] = m

func _ladder(at: Vector3, parent: Node3D) -> void:
	var m := mat("wood", 1.4, Color(1.3, 1.2, 1.05))
	for sx in [-0.2, 0.2]:
		box(at + Vector3(sx, 1.3, 0), Vector3(0.045, 2.6, 0.06), m, false, parent)
	for i in 9:
		box(at + Vector3(0, 0.25 + i * 0.28, 0), Vector3(0.4, 0.035, 0.05), m, false, parent)

func _glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m

func _hall(dark: Material) -> void:
	var hatch := Node3D.new()
	add_child(hatch)
	parts["hatch"] = hatch
	_ladder(Vector3(1.15, 0, 1.1), hatch)
	for o in [[0, 0.42, 1.32, 0.06], [0, -0.42, 1.32, 0.06], [-0.65, 0, 0.06, 0.86], [0.65, 0, 0.06, 0.86]]:
		box(Vector3(1.15 + o[0], H - 0.01, 1.1 + o[1]), Vector3(o[2], 0.05, o[3]), dark, false, hatch)
	box(Vector3(1.15, H + 0.9, 1.1), Vector3(1.4, 0.02, 0.9), mat("", 1, Color(0.004, 0.004, 0.004)), false, hatch)
	parts["hatch_lid"] = box(Vector3(1.15, H + 0.03, 1.1), Vector3(1.32, 0.05, 0.86), mat("plaster", 0.5), false)
	parts["hatch_lid"].visible = false
	thing("loft", Vector3(1.15, 1.2, 1.1), Vector3(0.6, 2.4, 0.5), "climb").enabled = false
	# telephone table at the far end
	box(Vector3(13.55, 0.72, 0.36), Vector3(0.6, 0.04, 0.42), dark)
	for sx in [-0.26, 0.26]:
		for sz in [-0.17, 0.17]:
			box(Vector3(13.55 + sx, 0.35, 0.36 + sz), Vector3(0.04, 0.7, 0.04), dark, false)
	var ph := mat("", 1, Color(0.42, 0.40, 0.33))
	box(Vector3(13.55, 0.79, 0.36), Vector3(0.22, 0.10, 0.20), ph, false)
	cyl(Vector3(13.55, 0.845, 0.38), 0.062, 0.02, mat("", 1, Color(0.7, 0.67, 0.55)))
	handset = Node3D.new()
	handset.position = Vector3(13.55, 0.875, 0.31)
	add_child(handset)
	box(Vector3.ZERO, Vector3(0.20, 0.028, 0.034), ph, false, handset)
	for sx in [-0.095, 0.095]:
		cyl(Vector3(sx, -0.012, 0), 0.027, 0.036, ph, handset)
	phone_light = light(Vector3(13.4, 1.25, 0.6), Color(1.0, 0.62, 0.28), 0.5, 3.2)
	thing("phone", Vector3(13.55, 0.95, 0.38), Vector3(0.6, 0.55, 0.5), "telephone")
	# front door
	var fd := Node3D.new()
	add_child(fd)
	parts["front_door"] = fd
	box(Vector3(13.92, 1.05, 1.35), Vector3(0.05, 2.1, 0.95), mat("wood", 0.9, Color(0.55, 0.72, 0.62)), false, fd)
	box(Vector3(13.89, 1.62, 1.35), Vector3(0.02, 0.4, 0.4), _glow(Color(0.10, 0.14, 0.2), 0.8), false, fd)
	for o in [[1.08, 0.52, 2.16, 0.08], [1.08, -0.52, 2.16, 0.08]]:
		box(Vector3(13.90, o[0], 1.35 + o[1]), Vector3(0.09, o[2], o[3]), dark, false, fd)
	box(Vector3(13.90, 2.14, 1.35), Vector3(0.09, 0.08, 1.12), dark, false, fd)
	thing("front_door", Vector3(13.86, 1.1, 1.35), Vector3(0.16, 2.0, 0.9), "front door")
	# photographs
	var pics := Node3D.new()
	add_child(pics)
	parts["photographs"] = pics
	for p in [[4.2, 1.55, 0.36, 0.46], [5.6, 1.5, 0.5, 0.38], [9.4, 1.6, 0.4, 0.5]]:
		_photo(Vector3(p[0], p[1], 0.07), Vector2(p[2], p[3]), pics)
	thing("photo", Vector3(5.6, 1.5, 0.12), Vector3(0.6, 0.5, 0.12), "photograph")
	# clock
	var ck := Node3D.new()
	add_child(ck)
	parts["clock"] = ck
	box(Vector3(9.0, 1.72, 2.10), Vector3(0.34, 0.24, 0.09), dark, false, ck)
	clock_label = text("02:19", Vector3(9.0, 1.72, 2.05), 180, 90, Color(0.95, 0.35, 0.2), ck)
	# a stool with her cardigan; it turns up only once she's said nobody else lives here
	var cd := Node3D.new()
	add_child(cd)
	parts["cardigan"] = cd
	cd.visible = false
	cyl(Vector3(10.3, 0.25, 1.95), 0.15, 0.5, dark, cd)
	var k := box(Vector3(10.3, 0.55, 1.95), Vector3(0.36, 0.12, 0.30), mat("cloth", 2, Color(0.62, 0.35, 0.36)), false, cd)
	k.rotation_degrees = Vector3(4, 20, 3)
	box(Vector3(10.16, 0.36, 1.82), Vector3(0.09, 0.42, 0.05), mat("cloth", 2, Color(0.62, 0.35, 0.36)), false, cd)

func _photo(at: Vector3, s: Vector2, parent: Node3D) -> void:
	box(at, Vector3(s.x, s.y, 0.03), mat("wood", 2.0), false, parent)
	box(at + Vector3(0, 0, 0.017), Vector3(s.x - 0.07, s.y - 0.07, 0.004), mat("plaster", 1, Color(0.62, 0.55, 0.42)), false, parent)
	for i in 3:                                       # mother, daughter, and someone with the face rubbed away
		var fx := at.x + (i - 1) * s.x * 0.22
		var fy := at.y - s.y * 0.05 + (0.03 if i == 0 else 0.0)
		box(Vector3(fx, fy - 0.07, at.z + 0.021), Vector3(0.07, 0.10, 0.004), mat("", 1, Color(0.16, 0.14, 0.13)), false, parent)
		var hc := Color(0.45, 0.36, 0.28) if i < 2 else Color(0.74, 0.70, 0.60)
		cyl(Vector3(fx, fy + 0.015, at.z + 0.022), 0.026, 0.005, mat("", 1, hc), parent).rotation_degrees.x = 90

func _kitchen(dark: Material) -> void:
	_leaf(Vector3(2.02, 0, 2.3), -95)
	var top := mat("plaster", 1.2, Color(0.7, 0.72, 0.68))
	box(Vector3(2.5, 0.45, 6.68), Vector3(4.8, 0.9, 0.6), dark)
	box(Vector3(2.5, 0.92, 6.66), Vector3(4.86, 0.05, 0.66), top)
	box(Vector3(0.42, 0.9, 3.4), Vector3(0.62, 1.8, 0.66), top)
	box(Vector3(2.7, 0.74, 4.6), Vector3(1.4, 0.05, 0.8), dark)
	for sx in [-0.62, 0.62]:
		for sz in [-0.33, 0.33]:
			box(Vector3(2.7 + sx, 0.36, 4.6 + sz), Vector3(0.05, 0.72, 0.05), dark, false)
	cyl(Vector3(1.5, 1.02, 6.6), 0.07, 0.16, mat("", 1, Color(0.62, 0.22, 0.16)))
	thing("tin", Vector3(1.5, 1.05, 6.58), Vector3(0.34, 0.36, 0.34), "tea tin")
	for i in 5:                                       # the neighbours' casserole dishes, never returned
		cyl(Vector3(3.2 + (i % 3) * 0.36, 0.98 + (i / 3) * 0.09, 6.6), 0.15, 0.08, mat("", 1, Color(0.75, 0.70, 0.6).darkened(i * 0.09)))
	thing("dishes", Vector3(3.55, 1.05, 6.55), Vector3(1.0, 0.3, 0.4), "dishes")
	box(Vector3(2.5, 0.77, 4.6), Vector3(0.34, 0.006, 0.44), mat("cloth", 3, Color(0.95, 0.92, 0.8)), false)
	thing("paper", Vector3(2.5, 0.84, 4.6), Vector3(0.5, 0.18, 0.5), "newspaper")
	box(Vector3(2.4, 1.6, 6.935), Vector3(1.2, 0.8, 0.02), _glow(Color(0.10, 0.14, 0.20), 0.8), false)
	light(Vector3(2.4, 1.7, 6.3), Color(0.45, 0.6, 0.85), 0.35, 5.0)
	# the wall that replaces the doorway if she denies the kitchen
	var plug := box(Vector3(2.5, 1.1, 2.2), Vector3(1.2, 2.2, 0.24), mat("wallpaper", 0.8))
	parts["kitchen_plug"] = plug
	_solid(plug, false)

func _solid(n: Node3D, on: bool) -> void:
	n.visible = on
	for c in n.find_children("*", "CollisionShape3D", true, false):
		c.disabled = not on

func _mam_room(dark: Material) -> void:
	mam_door = _door("mam_door", Vector3(11.02, 0, 2.2), -98.0, "Mam's room")
	box(Vector3(13.0, 0.35, 5.8), Vector3(1.5, 0.5, 2.1), mat("cloth", 1.2, Color(0.85, 0.72, 0.70)))
	box(Vector3(13.0, 0.75, 6.88), Vector3(1.6, 1.1, 0.08), dark)
	# stripped bed; if she says Mam is asleep, there is a shape in it
	var shape := Node3D.new()
	add_child(shape)
	parts["mam_shape"] = shape
	shape.visible = false
	for s in [[0, 0.72, 6.35, 0.16, 0.16], [0, 0.70, 5.85, 0.26, 0.42], [0, 0.66, 5.2, 0.2, 0.5]]:
		var e := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		e.mesh = sm
		e.scale = Vector3(s[3] * 2, 0.34, s[4] * 2)
		e.position = Vector3(13.0 + s[0], s[1], s[2])
		e.material_override = mat("cloth", 1.6, Color(0.8, 0.78, 0.74))
		shape.add_child(e)
	box(Vector3(11.75, 0.3, 6.6), Vector3(0.5, 0.6, 0.45), dark)
	cyl(Vector3(11.85, 0.66, 6.55), 0.045, 0.09, mat("metal", 1, Color(1, 0.85, 0.5)), self, 0.02)
	thing("bell", Vector3(11.85, 0.7, 6.55), Vector3(0.26, 0.26, 0.3), "handbell")
	box(Vector3(9.5, 0.42, 4.7), Vector3(0.8, 0.84, 1.3), dark)
	box(Vector3(9.55, 0.855, 4.5), Vector3(0.24, 0.03, 0.32), mat("", 1, Color(0.28, 0.12, 0.13)), false)
	thing("notebook", Vector3(9.6, 0.95, 4.5), Vector3(0.5, 0.26, 0.5), "a notebook")
	box(Vector3(9.5, 0.95, 5.1), Vector3(0.34, 0.22, 0.3), mat("metal", 1.4), false)
	thing("battery", Vector3(9.6, 1.0, 5.12), Vector3(0.5, 0.34, 0.34), "battery case")
	light(Vector3(12.5, 2.2, 5.0), Color(0.55, 0.50, 0.62), 0.22, 5.0)

func _loft(dark: Material) -> void:
	var o := LOFT
	box(o + Vector3(3, -0.05, 2), Vector3(6.4, 0.1, 4.4), mat("boards", 0.8))
	for s in [-1.0, 1.0]:
		var r := box(o + Vector3(3, 1.25, 2 + s * 1.45), Vector3(6.4, 0.08, 3.6), mat("boards", 0.7, Color(0.62, 0.55, 0.5)))
		r.rotation_degrees.x = s * 42
		for i in 6:
			var b := box(o + Vector3(0.4 + i * 1.05, 1.2, 2 + s * 1.38), Vector3(0.09, 0.14, 3.5), dark, false)
			b.rotation_degrees.x = s * 42
	for x in [-0.15, 6.15]:
		box(o + Vector3(x, 1.3, 2), Vector3(0.1, 2.8, 4.4), mat("plaster", 0.6, Color(0.5, 0.46, 0.42)))
	box(o + Vector3(1.1, 0.005, 2), Vector3(0.9, 0.012, 0.9), mat("", 1, Color(0.004, 0.004, 0.004)), false)
	box(o + Vector3(5.0, 0.2, 1.7), Vector3(0.75, 0.4, 0.5), mat("", 1, Color(0.30, 0.20, 0.13)))
	box(o + Vector3(5.0, 0.42, 1.7), Vector3(0.78, 0.03, 0.05), mat("metal"), false)
	thing("suitcase", o + Vector3(5.0, 0.35, 1.7), Vector3(0.9, 0.7, 0.7), "his suitcase")
	thing("edge", o + Vector3(1.1, 0.12, 2), Vector3(1.0, 0.3, 1.0), "look down").enabled = false
	for b in [[3.6, 0.25, 0.75, 0.6], [4.4, 0.2, 3.2, 0.5], [2.4, 0.22, 3.15, 0.55]]:
		box(o + Vector3(b[0], b[1], b[2]), Vector3(b[3], b[1] * 2, 0.5), mat("cloth", 1, Color(0.5, 0.38, 0.25)))
	light(o + Vector3(4.2, 1.6, 2), Color(1.0, 0.62, 0.3), 0.9, 5.5, true)

# ------------------------------------------------------------------ lies --
## Order in which free denials eat the house, and what Nell tells herself about each.
const DENIALS := [
	["photographs", "There were never any photographs in the hall."],
	["window", "His room never had a window. He'd have liked a window."],
	["front_door", "We don't use the front door. We don't have one."],
	["kitchen", "I haven't been hungry in years. What would we want with a kitchen."],
	["clock", "I couldn't tell you what time it was. There's no clock."],
	["candle", "I was sat in the dark. I told you that. I was sat in the dark the whole time."],
]

func erase(n: String) -> void:
	Sfx.play("erase", null, -4)
	match n:
		"kitchen":
			_solid(parts.kitchen_plug, true)
		"candle":
			candle.visible = false
			parts.flame.visible = false
		"loft":
			parts.hatch.visible = false
			parts.hatch_lid.visible = true
			parts.moved_hatch.visible = true
			things.loft.position = Vector3(6.3, 1.2, -1.35)
		_:
			parts[n].visible = false
			var also := {"photographs": "photo", "front_door": "front_door"}
			if also.has(n):
				things[also[n]].enabled = false
			if n == "window":
				window_light.visible = false

func lightning() -> void:
	_flash = 1.3
	Sfx.play("thunder", null, -2)

func power(on: bool) -> void:
	ceiling_lamp.visible = on
	parts.vent_screen.visible = on

func open(n: String) -> void:
	var it: Interactable = things[n]
	if it.collision_layer == 0:
		return
	it.enabled = false
	it.collision_layer = 0
	Sfx.play("creak", it.global_position)
	create_tween().tween_property(leaves[n][0], "rotation_degrees:y", leaves[n][1], 1.2).set_trans(Tween.TRANS_SINE)

func _door(n: String, hinge: Vector3, angle: float, prompt: String) -> Node3D:
	var l := _leaf(hinge, 0)
	leaves[n] = [l, angle]
	thing(n, hinge + Vector3(0.48, 1.1, 0.08 if angle > 0 else -0.08), Vector3(0.9, 2.0, 0.2), prompt)
	return l

## His room before. Nobody has slept here for nine years and somebody still changes the sheets.
func _old_room(dark: Material) -> void:
	_door("old_room", Vector3(2.02, 0, 0), 98.0, "Ivo's old room")
	box(Vector3(0.75, 0.3, -3.6), Vector3(1.0, 0.6, 2.0), mat("cloth", 1.4, Color(0.42, 0.52, 0.72)))
	box(Vector3(0.75, 0.66, -4.3), Vector3(0.7, 0.14, 0.4), mat("cloth", 2))
	box(Vector3(4.55, 0.74, -3.6), Vector3(0.7, 0.05, 1.4), dark)
	for z in [-4.2, -3.0]:
		box(Vector3(4.55, 0.36, z), Vector3(0.6, 0.72, 0.05), dark, false)
	box(Vector3(4.5, 0.79, -3.9), Vector3(0.3, 0.05, 0.4), mat("", 1, Color(0.2, 0.22, 0.25)), false)
	box(Vector3(3.95, 0.25, -3.6), Vector3(0.4, 0.5, 0.4), dark)
	box(Vector3(2.6, 1.0, -4.66), Vector3(1.2, 2.0, 0.55), dark)
	box(Vector3(2.6, 1.0, -4.37), Vector3(0.02, 1.9, 0.02), mat("metal"), false)
	for b in [[3.7, 0.2, -0.6, 0.4], [4.3, 0.22, -0.55, 0.44], [4.0, 0.58, -0.58, 0.34]]:
		box(Vector3(b[0], b[1], b[2]), Vector3(b[3], b[3], 0.42), mat("cloth", 1, Color(0.55, 0.42, 0.28)))
		text("LONDON", Vector3(b[0], b[1], b[2] - 0.215), 180, 70, Color(0.12, 0.08, 0.06))
	for o in [[0.07, 1.7, -2.6, Color(0.55, 0.2, 0.18)], [0.07, 1.6, -1.7, Color(0.16, 0.3, 0.42)]]:
		box(Vector3(o[0], o[1], o[2]), Vector3(0.01, 0.8, 0.56), mat("cloth", 1, o[3]), false)
	thing("letter", Vector3(4.5, 0.86, -3.25), Vector3(0.45, 0.2, 0.4), "a letter")
	box(Vector3(4.5, 0.77, -3.25), Vector3(0.21, 0.004, 0.3), mat("cloth", 2, Color(1, 0.98, 0.9)), false)
	_page("page_1", Vector3(0.75, 0.61, -3.2), "a torn page")
	light(Vector3(2.5, 2.2, -2.5), Color(0.42, 0.55, 0.85), 0.30, 4.6)

## The best room. It's about her.
func _front_room(dark: Material) -> void:
	_door("front_room", Vector3(11.52, 0, 0), 98.0, "front room")
	var sofa := mat("cloth", 1.2, Color(0.48, 0.30, 0.24))
	box(Vector3(12.0, 0.24, -2.9), Vector3(1.9, 0.48, 0.8), sofa)
	box(Vector3(12.0, 0.62, -2.52), Vector3(1.9, 0.6, 0.2), sofa)
	for x in [11.0, 13.0]:
		box(Vector3(x, 0.4, -2.85), Vector3(0.18, 0.6, 0.8), sofa)
	box(Vector3(12.0, 0.28, -4.65), Vector3(1.1, 0.56, 0.5), dark)
	box(Vector3(12.0, 0.88, -4.68), Vector3(0.82, 0.62, 0.46), mat("", 1, Color(0.09, 0.09, 0.10)))
	parts["tv"] = box(Vector3(12.0, 0.90, -4.445), Vector3(0.62, 0.46, 0.01), _glow(Color(0.60, 0.70, 0.78), 1.3), false)
	parts["tv"].visible = false
	tv = light(Vector3(12.0, 1.0, -4.0), Color(0.6, 0.75, 0.95), 1.1, 4.5, true)
	tv.visible = false
	box(Vector3(10.35, 0.55, -2.6), Vector3(0.45, 1.1, 1.8), dark)
	for i in 6:
		cyl(Vector3(10.35, 1.2 + 0.03 * (i % 3), -3.3 + i * 0.28), 0.045, 0.18 + 0.06 * (i % 3), mat("metal", 1, Color(1.0, 0.78, 0.36)), self, 0.06)
	for z in [-3.2, -2.6, -2.0]:
		box(Vector3(10.08, 1.85, z), Vector3(0.02, 0.44, 0.36), mat("wood", 2), false)
		box(Vector3(10.095, 1.85, z), Vector3(0.01, 0.36, 0.28), mat("cloth", 3, Color(0.95, 0.92, 0.8)), false)
	thing("awards", Vector3(10.42, 1.3, -2.9), Vector3(0.5, 0.45, 0.9), "her awards")
	_page("page_2", Vector3(12.3, 0.49, -3.0), "a torn page")
	light(Vector3(12, 2.2, -1.6), Color(0.75, 0.62, 0.45), 0.20, 4.2)

func _bathroom(dark: Material) -> void:
	_door("bathroom", Vector3(6.52, 0, 2.2), -98.0, "bathroom")
	var white := mat("plaster", 1.4, Color(1.25, 1.27, 1.22))
	box(Vector3(5.45, 0.1, 5.8), Vector3(0.8, 0.2, 1.9), white)
	for o in [[5.09, 5.8, 0.08, 1.9], [5.81, 5.8, 0.08, 1.9], [5.45, 4.89, 0.8, 0.08], [5.45, 6.71, 0.8, 0.08]]:
		box(Vector3(o[0], 0.32, o[1]), Vector3(o[2], 0.64, o[3]), white)
	box(Vector3(5.45, 0.50, 5.8), Vector3(0.66, 0.01, 1.76), mat("", 1, Color(0.03, 0.045, 0.045)), false)
	box(Vector3(8.65, 0.45, 4.2), Vector3(0.5, 0.9, 0.6), white)
	var mir := StandardMaterial3D.new()
	mir.albedo_color = Color(0.12, 0.15, 0.16)
	mir.roughness = 0.12
	mir.metallic = 0.6
	box(Vector3(8.92, 1.6, 4.2), Vector3(0.02, 0.7, 0.55), mir, false)
	box(Vector3(7.4, 0.22, 6.5), Vector3(0.4, 0.44, 0.5), white)
	box(Vector3(7.4, 0.65, 6.82), Vector3(0.46, 0.4, 0.2), white)
	_page("page_3", Vector3(7.4, 0.86, 6.8), "a torn page")
	box(Vector3(8.7, 0.95, 4.35), Vector3(0.07, 0.1, 0.07), mat("", 1, Color(0.55, 0.30, 0.10)), false)
	thing("pills", Vector3(8.68, 1.0, 4.35), Vector3(0.3, 0.3, 0.3), "Mam's tablets")
	light(Vector3(7, 2.2, 4.6), Color(0.50, 0.72, 0.66), 0.26, 4.6)

## Mam's torn-out pages. They only turn up once Nell has admitted there are any.
func _page(n: String, at: Vector3, prompt: String) -> void:
	thing(n, at + Vector3(0, 0.08, 0), Vector3(0.5, 0.22, 0.5), prompt)
	var q := box(at, Vector3(0.2, 0.006, 0.28), mat("cloth", 3, Color(1.0, 0.97, 0.86)), false)
	q.rotation_degrees.y = 17
	parts[n] = q
	show_page(n, false)

func show_page(n: String, on: bool) -> void:
	parts[n].visible = on
	things[n].enabled = on

func tv_on(on: bool) -> void:
	parts.tv.visible = on
	tv.visible = on
	if on: Sfx.loop("static", "static", Vector3(12, 1, -4.4), -4)
	else: Sfx.stop("static", 0.05)

func handset_off(off: bool) -> void:
	handset.position = Vector3(13.32, 0.30, 0.66) if off else Vector3(13.55, 0.875, 0.31)
	handset.rotation_degrees = Vector3(0, 30, 82) if off else Vector3.ZERO

func _process(dt: float) -> void:
	_t += dt
	var f := 0.86 + 0.09 * sin(_t * 11.0) * sin(_t * 3.7) + 0.05 * sin(_t * 23.0)
	candle.light_energy = 1.5 * f
	clock_label.text = State.clock_text()
	_flash -= dt                      # distant sheet lightning: slow swell, never a strobe
	if _flash < 0.0:
		_flash = randf_range(14, 30)
	if tv.visible:
		tv.light_energy = 1.0 + 0.25 * sin(_t * 9.0) * sin(_t * 4.1)
	window_light.light_energy = 0.4 + 1.5 * smoothstep(0.0, 0.5, _flash) * smoothstep(1.4, 0.5, _flash)
