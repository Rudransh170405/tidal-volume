extends Node
## One-shots and loops. at = null plays flat; a Vector3 plays in the house.

const DIR := "res://assets/audio/"
var world: Node3D
var _cache := {}
var _loops := {}

func _ready() -> void:
	process_mode = PROCESS_MODE_PAUSABLE
	set_volume(State.save.volume)

func set_volume(v: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001)))

func stream(n: String, looped := false) -> AudioStream:
	var key := n + ("~" if looped else "")
	if not _cache.has(key):
		var s: AudioStreamWAV = load(DIR + n + ".wav")
		if looped:
			s = s.duplicate()
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_end = int(s.get_length() * s.mix_rate)
		_cache[key] = s
	return _cache[key]

func _make(at) -> Node:
	if at is Vector3 and is_instance_valid(world):
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 3.0
		p.max_db = 2.0
		p.attenuation_filter_cutoff_hz = 3500.0
		world.add_child(p)
		p.global_position = at
		return p
	var q := AudioStreamPlayer.new()
	add_child(q)
	return q

func play(n: String, at = null, db := 0.0, pitch := 1.0) -> Node:
	var p := _make(at)
	p.stream = stream(n)
	p.volume_db = db
	p.pitch_scale = pitch
	p.finished.connect(p.queue_free)
	p.play()
	return p

func any(n: String, count: int, at = null, db := 0.0, pitch := 1.0) -> Node:
	return play("%s_%d" % [n, randi() % count], at, db, pitch * randf_range(0.95, 1.05))

func loop(id: String, n: String, at = null, db := 0.0, pitch := 1.0) -> void:
	if _loops.has(id) and is_instance_valid(_loops[id]):
		return
	var p := _make(at)
	p.stream = stream(n, true)
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()
	_loops[id] = p

func level(id: String, db: float) -> void:
	if _loops.has(id) and is_instance_valid(_loops[id]):
		_loops[id].volume_db = db

func stop(id: String, fade := 0.4) -> void:
	if not _loops.has(id):
		return
	var p = _loops[id]
	_loops.erase(id)
	if is_instance_valid(p):
		var t := create_tween()
		t.tween_property(p, "volume_db", -60.0, fade)
		t.tween_callback(p.queue_free)

func hush(fade := 0.6) -> void:
	for id in _loops.keys():
		stop(id, fade)
