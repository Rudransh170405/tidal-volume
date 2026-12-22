extends SceneTree
## godot --headless --path . -s tests/units.gd   (set XDG_DATA_HOME to a scratch folder: this writes a save)

var bad := 0
func check(n: String, ok: bool) -> void:
	print("%s  %s" % ["ok  " if ok else "FAIL", n])
	bad += 0 if ok else 1

func _initialize() -> void:
	var S = load("res://scripts/state.gd")
	var a = S.new()
	a.save.put_down_at = int(Time.get_unix_time_from_system()) - (9 * 3600 + 12 * 60)
	check("counts the time since the bag was put down", a.since_put_down() == "9 hours and 12 minutes")
	a.save.put_down_at = 0
	check("first launch says nothing", a.since_put_down() == "")
	a.finish("speak"); a.finish("speak"); a.finish("wait")
	var b = S.new()
	b.load_record()
	check("record survives a relaunch", b.save.runs == 3 and b.save.ending == "wait" and b.save.endings.size() == 2)
	check("relaunch knows when you left", b.since_put_down() != "")
	var f := FileAccess.open("user://record.json", FileAccess.WRITE); f.store_string("{broken"); f.close()
	var c = S.new()
	c.load_record()
	check("a damaged record is ignored", c.save.runs == 0)
	a.free(); b.free(); c.free()
	quit(bad)
