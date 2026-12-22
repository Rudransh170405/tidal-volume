extends Node
## What survives the night: settings, endings, and the moment you last put the bag down.

const PATH := "user://record.json"

var save := {
	"runs": 0, "ending": "", "endings": [], "put_down_at": 0,
	"sens": 1.0, "volume": 0.9, "gamma": 1.0, "show_sat": true, "warned2": false,
	"guide": true, "scares": true,
}

# this run only
var lies := 0
var truths := 0
var clock := 139              ## minutes past midnight: 02:19. It ends at 03:00, forty-one minutes later.
var facts := {}               ## what Nell has told the operator; the house obeys these
var persist := true

const KEYS := {
	"fwd": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "left": [KEY_A, KEY_LEFT], "right": [KEY_D, KEY_RIGHT],
	"interact": [KEY_E, KEY_ENTER], "torch": [KEY_F], "journal": [KEY_TAB, KEY_J], "drop": [KEY_Q], "pause": [KEY_ESCAPE], "squeeze": [KEY_SPACE],
}
const PAD := {"interact": JOY_BUTTON_A, "torch": JOY_BUTTON_Y, "drop": JOY_BUTTON_B, "journal": JOY_BUTTON_X, "pause": JOY_BUTTON_START}
const AXES := {
	"fwd": [JOY_AXIS_LEFT_Y, -1.0], "back": [JOY_AXIS_LEFT_Y, 1.0], "left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
	"look_up": [JOY_AXIS_RIGHT_Y, -1.0], "look_down": [JOY_AXIS_RIGHT_Y, 1.0], "look_left": [JOY_AXIS_RIGHT_X, -1.0], "look_right": [JOY_AXIS_RIGHT_X, 1.0],
	"squeeze": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
}

func _enter_tree() -> void:
	for a in KEYS:
		InputMap.add_action(a, 0.25)
		for k in KEYS[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("squeeze", m)
	for a in PAD:
		var b := InputEventJoypadButton.new()
		b.button_index = PAD[a]
		InputMap.action_add_event(a, b)
	for a in AXES:
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.2)
		var j := InputEventJoypadMotion.new()
		j.axis = AXES[a][0]
		j.axis_value = AXES[a][1]
		InputMap.action_add_event(a, j)
	if OS.is_debug_build() and " ".join(OS.get_cmdline_user_args()).contains("autoplay"):
		persist = false       # tests never touch a real player's record
	load_record()

func new_run() -> void:
	lies = 0
	truths = 0
	clock = 139
	facts = {}

func again() -> bool:
	return int(save.runs) > 0

func clock_text() -> String:
	return "%02d:%02d" % [clock / 60, clock % 60]

func load_record() -> void:
	if not persist or not FileAccess.file_exists(PATH):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if d is Dictionary:
		for k in save:
			if d.has(k) and typeof(d[k]) == typeof(save[k]) or (d.has(k) and d[k] is float and save[k] is int):
				save[k] = d[k]

func store() -> void:
	if not persist:
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(save, "\t"))

func put_down() -> void:
	save.put_down_at = int(Time.get_unix_time_from_system())
	store()

func finish(ending: String) -> void:
	save.runs = int(save.runs) + 1
	save.ending = ending
	if not ending in save.endings:
		save.endings.append(ending)
	put_down()

## "9 hours and 12 minutes". Empty when there is nothing to count from.
func since_put_down() -> String:
	if int(save.put_down_at) <= 0:
		return ""
	var s := maxi(0, int(Time.get_unix_time_from_system()) - int(save.put_down_at))
	var parts := []
	for u in [[86400, "day"], [3600, "hour"], [60, "minute"], [1, "second"]]:
		var n: int = s / u[0]
		if n > 0:
			parts.append("%d %s%s" % [n, u[1], "" if n == 1 else "s"])
			s -= n * u[0]
	return " and ".join(parts.slice(0, 2)) if parts else "a moment"
