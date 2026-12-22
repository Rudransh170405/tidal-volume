class_name Director
extends Node
## The night, in order. Forty-one minutes, told by someone who would like it written down properly.

const BEDSIDE := Vector3(7.55, 0, -3.95)
const END_X := Walker.END
const DOOR_REACH := 6.0       ## metres of hose: the doorway and one step of hall

var m                         ## main.gd
var goal := ""                ## which Interactable moves the night on (read by the test harness)
var phase := ""
var busy := true              ## a scripted moment: nothing may fail
var ringing := false
var on_line := false
var start_at := ""            ## debug: "pages", "loft" or "final" skips straight there
var _denied := 0
var _gone: Array = []
var _touch_line := 0
var _done := ""

var tracker := false          ## show how close It is
var journal: Array = []       ## "What I know", on Tab
var progress_from := 0.0
var covers := 0
var _cover_ready := 0.0       ## breath count at which his eyes can be covered again
var _hung := false            ## she put the bag down on purpose
var _touched_once := false

const COVER := 3.8            ## metres It loses when his eyes are covered
const PLACES := {"bag": "the bag", "phone": "telephone", "tin": "tea tin (key)", "mam_door": "Mam's room", "notebook": "notebook", "face": "Ivo", "loft": "the ladder",
	"old_room": "Ivo's old room", "front_room": "front room", "bathroom": "bathroom", "page_1": "torn page", "page_2": "torn page", "page_3": "torn page", "suitcase": "suitcase", "edge": "look down"}
## id, name, what it was, how to get it
const ENDINGS := [
	["speak", "ONE FOR YES", "You let Ivo reach the telephone. He told them himself.", "in the last minute, stay with him and keep squeezing until it reaches the telephone."],
	["saint", "CARER OF THE YEAR", "You told them no one was there. He's still awake. Nobody will ever know.", "in the last minute, go to the telephone and lie."],
	["wait", "FORTY-ONE MINUTES", "You stopped, and sat with him until he did. Again.", "in the last minute, stop squeezing and stay in the room until his air runs out."],
]

var ui: GameUI:
	get: return m.ui
var house: House:
	get: return m.house
var bag: Bag:
	get: return m.bag
var player: Player:
	get: return m.player
var ivo: Ivo:
	get: return m.ivo
var walker: Walker:
	get: return m.walker
var scares: Scares:
	get: return m.scares

## What the markers point at.
func goals_now() -> Array:
	if phase == "final":
		return ["phone"] if bag.held else ["phone", "bag"]
	if goal and goal != "bag":
		if not bag.held and bag.drain > 0.0 and bag.air < 0.4 and not ringing:
			return [goal, "bag"]
		return [goal]
	if phase == "pages" and not _pages_left().is_empty():
		return _pages_left() if bag.air > 0.4 or bag.held else ["bag"]
	if not bag.held and bag.drain > 0.0:
		return ["bag"]
	return []

func know(line: String) -> void:
	journal.append(line)

func _read_journal() -> void:
	var b := "[b]What I know[/b]\n"
	for l in journal:
		b += "\n— " + l + "\n"
	note(b if journal else "Nothing yet.", true)

func breaths(n: int, label: String) -> void:
	var from := bag.given
	ui.progress = func() -> String: return "%s: %d of %d" % [label, mini(n, int(bag.given - from)), n]
	await until(func() -> bool: return bag.given >= from + n)
	ui.progress = Callable()

func t(sec: float) -> void:
	await get_tree().create_timer(sec, false).timeout

func until(f: Callable) -> void:
	while not f.call():
		await get_tree().process_frame

func say(who: String, s: String, extra := 0.0) -> void:
	await ui.say(who, s, extra)

# ------------------------------------------------------------- the bag --
func take_bag() -> void:
	bag.held = true
	_hung = false
	player.hand.visible = true
	house.things.bag.prompt = "hang the bag up"
	Sfx.play("refill", null, -8)

func drop_bag(why := "") -> void:
	if not bag.held:
		return
	bag.held = false
	bag.pressure = 0.0
	player.hand.visible = false
	house.things.bag.prompt = "take the bag"
	Sfx.play("door", house.hook, -14, 1.7)
	if why:
		ui.say("NELL", why)

func _process(_dt: float) -> void:
	if not m.playing or bag == null:
		return
	if not player.locked and Input.is_action_just_pressed("journal"):
		_read_journal()
	var f: Interactable = house.things.face
	if phase == "board": f.prompt = "hold up the board"
	elif walker.shown and phase != "final": f.prompt = "cover his eyes" if bag.given >= _cover_ready else "his eyes are watering. Give him %d more breaths" % ceili(_cover_ready - bag.given)
	else: f.prompt = "look at him"
	if bag.held and not player.locked:
		# the hose has to go round the door frame, not through the wall
		var at := player.global_position
		var neck := Vector3(8.75, 0, -4.5)
		var door := Vector3(7.5, 0, 0)
		var far := at.distance_to(neck) if at.z < 0.0 else neck.distance_to(door) + door.distance_to(at)
		if far > DOOR_REACH:
			drop_bag("The hose won't reach any further.")
		elif Input.is_action_just_pressed("drop"):
			drop_bag()
			_hung = true

func _ready() -> void:
	var th: Dictionary = {}
	await get_tree().process_frame
	th = house.things
	th.bag.used.connect(func() -> void:
		if bag.held:
			drop_bag()
			_hung = true
		else: take_bag())
	th.phone.used.connect(_phone)
	th.manual.used.connect(func() -> void: note("[b]VENTILATOR — PATIENT AT HOME[/b]\n\nTIDAL VOLUME: the amount of air moved in one breath.\n\nIN THE EVENT OF POWER FAILURE\nconnect the resuscitation bag to the tracheostomy tube.\nSqueeze for one second. Release fully. Let it refill.\nOne breath every five seconds.\n\nDo not stop until relieved by a trained person.\n\n[color=#803026]The patient may be awake.[/color]"))
	th.chart.used.connect(func() -> void: note("[b]CARE CHART — I. MARSH[/b]\n\nTurned 22:00  [i]E.M.[/i]\nSuction 23:30  [i]E.M.[/i]\nEyes: open, no response  [i]E.M.[/i]\nEyes: open, no response  [i]E.M.[/i]\nEyes: open, no response  [i]E.M.[/i]\nEyes: open, no response  [i]E.M.[/i]\n\nEvery line for nine years is in the same hand. The pen has gone through the paper at \"no\"."))
	th.photo.used.connect(func() -> void: note("Three people on a beach.\n\nMam. Me.\n\nIvo's face has been rubbed pale by a thumb. Somebody has stood here and done that, a little at a time, for years.\n\nOn the back: [i]Ivo's last summer before London![/i]"))
	th.dishes.used.connect(func() -> void: note("[b]Nell love —[/b]\n\nShepherd's pie. 40 mins at 180.\n\nI said to Alan, if I ever go that way I hope there's a Nell for me. You're a saint. I don't know how you sit there.\n\nJean at No. 9", true))
	th.paper.used.connect(func() -> void: note("[b]NINE YEARS AT HIS BEDSIDE[/b]\n\nHarrow Lane's Eleanor Marsh, 38, is this year's Carer of the Year.\n\nHer brother Ivo, then 24, fell from a loft ladder the night before he was due to leave for a job in London. He has not moved or spoken since.\n\n\"People ask how I do it,\" says Nell. \"I just didn't want him to be on his own.\"\n\nDoctors say that had help come sooner, Ivo might have"))
	th.bell.used.connect(func() -> void: note("Mam's handbell.\n\nShe rang it the night her chest went bad. She asked had I phoned the doctor.\n\nI said I had.\n\nI sat with her. I'm good at sitting with people."))
	th.battery.used.connect(func() -> void: note("BACKUP BATTERY — VENTILATOR\n\nThe case is open. The foam has a battery-shaped hole in it.\n\nThere's a receipt tucked in the lid. Somebody sold it back to the shop. In March.\n\nMy signature."))
	th.front_door.used.connect(func() -> void:
		Sfx.play("door", Vector3(13.9, 1, 1.3), -4)
		ui.say("NELL", "Locked. I keep it locked. He might— somebody might come in."))
	th.face.used.connect(func() -> void:
		if phase == "board": _done = "face"
		elif walker.shown and phase != "final": _cover()
		elif ivo.openness > 0.3: ui.say("NELL", "It's a reflex. They told me it's a reflex.")
		else: ui.say("NELL", "He's asleep. He's always sort of asleep."))
	var early := {"tin": "Tea. And the key to Mam's room. I don't need it yet.", "mam_door": "Mam's room. It's locked. The key's in the tea tin in the kitchen.",
		"old_room": "Ivo's old room. Not now. He needs me.", "front_room": "The front room. Not now.", "bathroom": "I don't go in the bathroom at night."}
	for k in ["tin", "mam_door", "notebook", "loft", "suitcase", "edge", "old_room", "front_room", "bathroom", "page_1", "page_2", "page_3"]:
		th[k].used.connect(func() -> void:
			if phase == "pages" and k in ["old_room", "front_room", "bathroom"]: _enter(k)
			elif phase == "pages" and k.begins_with("page"): _take_page(k)
			elif goal == k: _done = k
			elif early.has(k): ui.say("NELL", early[k]))
	th.letter.used.connect(func() -> void: note("[b]Dear Ivo,[/b]\n\nWe're delighted to offer you the post. We look forward to seeing you in London on Monday.\n\n\nIt has been opened, and read, and folded back up, by somebody who then put it at the bottom of a drawer for a week before she let him see it."))
	th.awards.used.connect(func() -> void: note("CARER OF THE YEAR\nCARER OF THE YEAR (REGIONAL)\nPRIDE OF HARROW\nLOCAL HERO\n\nSix of them. She's dusted these today.\n\nThere isn't one photograph of Ivo in this room."))
	th.pills.used.connect(func() -> void: note("[b]MRS M. MARSH[/b]\nTake ONE when you have chest pain. Call 999.\n\nThe seal isn't broken.\n\nThe date on it is the day before she died."))
	bag.emptied.connect(_stopped_breathing)
	walker.reached.connect(_reached)
	walker.touched.connect(_touched)
	bag.breath.connect(_on_breath)

## Reading stops the clock. Everything else in this house keeps going.
func note(s: String, hand := false) -> void:
	if player.locked:
		return
	player.locked = true
	var d := bag.drain
	bag.drain = 0.0
	await ui.read(s, hand)
	bag.drain = d
	player.locked = false

func used(k: String) -> void:
	goal = k
	_done = ""
	await until(func() -> bool: return _done == k)
	goal = ""

# --------------------------------------------------------- the telephone --
func ring() -> void:
	ringing = true
	goal = "phone"
	while ringing:
		Sfx.play("ring", Vector3(13.55, 0.9, 0.36), 3)
		await t(3.6)

func _phone() -> void:
	if player.locked:
		return
	if ringing:
		_done = "phone"
	elif phase == "final":
		_done = "lie"
	elif phase in ["hall", "hold", "errand", "return", "pages"]:
		_deny()
	else:
		ui.say("NELL", "It'll ring when they're close.")

func pick_up() -> void:
	on_line = true
	player.locked = true
	bag.floor_air = 0.16
	bag.drain = 0.3334
	Sfx.play("pickup", null, -4)
	Sfx.loop("line", "line", null, -20)
	player.aim(Vector3(13.5, 1.0, 0.3))
	await t(0.6)

func hang_up() -> void:
	Sfx.stop("line")
	Sfx.play("pickup", null, -6, 0.9)
	bag.drain = 1.0
	bag.floor_air = 0.0
	player.locked = false
	on_line = false

## Deny it, any time, as often as you like. It goes back to the ladder. The house agrees with you.
## It comes back heavier.
func _deny() -> void:
	await pick_up()
	await say("OPERATOR", ["Still here, Miss Marsh. Is there somebody with you?", "Miss Marsh. I can hear somebody else on this line.", "Who's that behind you, Miss Marsh?", "He's breathing very loudly now, Miss Marsh."][mini(_denied, 3)])
	var c := await ui.choose(["\"No. There's no one here.\"", "\"Yes.\"", "Put the receiver down."])
	if c == 0:
		State.lies += 1
		await say("OPERATOR", "I'll write that down.")
		walker.reset()
		walker.weight = minf(1.9, walker.weight + 0.14)
		var left := House.DENIALS.filter(func(x): return not x[0] in _gone and (x[0] != "kitchen" or house.things.mam_door.collision_layer == 0))
		if not left.is_empty():
			var d: Array = left[0]
			_gone.append(d[0])
			house.erase(d[0])
			await say("NELL", d[1])
		else:
			await say("NELL", "There's nobody. There's nobody. There's nobody.")
		_denied += 1
		if _denied == 2 or _denied == 4:
			scares.behind()
	elif c == 1:
		State.truths += 1
		await say("OPERATOR", "Can you put him on?")
		await say("NELL", "…I didn't say him.")
	hang_up()

# ------------------------------------------------- when it goes wrong --
## There is no game over. There's only Nell, correcting the record.
func strike(wrong: String, right: String, why := "") -> void:
	busy = true
	player.locked = true
	bag.locked = true
	var d := 1.0
	bag.drain = 0.0
	Sfx.play("lapse", null, -3)
	await ui.fade(1.0, 0.25)
	await ui.card(["[s]%s[/s]" % wrong, right] + (["[color=#8a8372]%s[/color]" % why] if why else []), 2.6)
	bag.air = 0.8
	walker.reset(4.2 if phase == "final" else (minf(walker.x, 6.0) if walker.x < END_X - 0.1 else Walker.START))
	walker.active = walker.shown
	drop_bag()
	take_bag()
	player.place(BEDSIDE, -90, -12)
	await ui.fade(0.0, 1.2)
	bag.drain = d
	bag.locked = false
	player.locked = false
	busy = false

func _stopped_breathing() -> void:
	if phase == "final":
		_done = "wait"
	elif not busy:
		strike("He stopped breathing at %s." % State.clock_text(), "He was breathing. He was breathing the whole time. I want that written down.", "He ran out of air, so Nell crossed it out and started again. He lasts forty-five seconds without you. Go back and squeeze before the number turns red.")

func _reached() -> void:
	if phase == "final":
		_done = "speak"
	elif busy:
		walker.reset(END_X - 1.2)      # never during a scripted moment
		walker.active = walker.shown
	else:
		Sfx.play("pickup", Vector3(13.5, 0.9, 0.4), 4)
		Sfx.any("voice_ivo", 6, Vector3(13.5, 1.2, 0.4), 4, 0.7)
		walker.reset(END_X)
		walker.active = false
		await t(0.8)
		strike("Someone else in the house picked up the telephone.", "No. That isn't how it went. Nobody touched the telephone but me.", "It reached the telephone, so Nell crossed it out and started again. Before it gets there: cover Ivo's eyes from the bedside, or go to the telephone and say no one's here.")

func _touched() -> void:
	if busy or phase == "final" or on_line:
		return
	busy = true
	player.locked = true
	if not _touched_once:
		_touched_once = true
		await scares.face(0.6)
	Sfx.play("lapse", null, -4)
	await ui.close_eyes(1.0, 0.18)
	var lines := ["nell", "nell. my legs.", "nell. ring someone.", "you're only sitting there"]
	ui.say("IVO", lines[mini(_touch_line, 3)])
	_touch_line += 1
	await t(2.4)
	bag.air = maxf(0.22, bag.air - 0.25)
	walker.reset(minf(walker.x, 7.0))
	drop_bag()
	player.place(BEDSIDE, -90, -12)
	await ui.close_eyes(0.0, 1.2)
	ui.say("NELL", "Don't touch it. Keep to the wall and go round.")
	player.locked = false
	busy = false

func _on_breath(v: float, over: bool) -> void:
	if ui.mode or player.locked:
		return
	if over:
		ui.say("NELL", "Too much. Let go when it's green.")
	elif v < 0.5:
		ui.say("NELL", "Too shallow. Hold it longer, and let it refill.")

## From the bedside, any time his eyes are open: hide the hall from him and It loses its way.
func _cover() -> void:
	if busy or bag.given < _cover_ready:
		return
	busy = true
	var d := bag.drain
	bag.drain = 0.0
	covers += 1
	var f := ivo.face()
	await player.lean(f + Vector3(-0.30, 0.34, 0.30), f, 0.5)
	ivo.covered = true
	Sfx.play("exhale", ivo.stoma(), -2, 1.3)
	walker.shove(COVER)
	ui.say("NELL", ["Shh. Don't look. There's nothing out there.", "Shh, shh. Close them. Good boy.", "Stop looking at it. Stop it."][mini(covers - 1, 2)])
	await t(1.3)
	if covers == 3:                                  # she takes her hand away
		await scares.face(0.8)
	ivo.covered = false
	await player.unlean(0.4)
	bag.drain = d
	_cover_ready = bag.given + 5.0
	busy = false

# ------------------------------------------------- the three torn pages --
const PAGES := {
	"page_1": "[b]p. 41[/b]\n\nAsked him: did you slip?  [i]One blink. Yes.[/i]\n\nAsked him: were you on your own?\n\n[i]Two blinks. No.[/i]\n\nWho was with you, love?\n\nN — E — L",
	"page_2": "[b]p. 42[/b]\n\nAsked him: did Nell ring for help?\n\n[i]Yes.[/i]\n\nStraight away?\n\n[i]No. No. No. No.[/i]\n\nHow many minutes? I counted and he stopped me when I got there.\n\nThe doctor said twenty would have been all right. He said at twenty he'd have walked.\n\n[b]I got to forty-one.[/b]",
	"page_3": "[b]p. 43[/b]\n\nI've told Nell I know. I thought she'd shout. She was so calm. She ran me a bath.\n\nMy chest is bad tonight. I've rung the bell and she's come and sat with me. She says she's phoned the doctor.\n\nShe's just sitting there.\n\nIvo, if you ever get anybody to hold this up for you — [b]tell them[/b]",
}
var _found: Array = []

func _pages_left() -> Array:
	var out := []
	for k in [["old_room", "page_1"], ["front_room", "page_2"], ["bathroom", "page_3"]]:
		if not k[1] in _found:
			out.append(k[0] if house.things[k[0]].collision_layer else k[1])
	return out

func _enter(k: String) -> void:
	house.open(k)
	match k:
		"old_room":
			ui.say("NELL", "I change his sheets every Sunday. In case.")
			scares.glimpse(Vector3(2.6, 0, -3.9), 0, "walker_3", 20.0)
		"front_room":
			ui.say("NELL", "This is where they took the photographs. For the paper.")
			await until(func() -> bool: return player.global_position.z < -1.2 and player.global_position.x > 10 or phase != "pages")
			if phase == "pages":
				house.tv_on(true)
				ui.caption("the television comes on. There is no power")
				Sfx.play("sting", null, -6)
		"bathroom":
			Sfx.loop("drip", "drip", Vector3(5.5, 0.7, 5.5), 0)
			ui.say("NELL", "I haven't run that bath since Mam.")

func _take_page(k: String) -> void:
	if player.locked:
		return
	_found.append(k)
	house.show_page(k, false)
	ui.progress = func() -> String: return "torn pages: %d of 3" % _found.size()
	await note(PAGES[k], true)
	match k:
		"page_1":
			know("Ivo wasn't alone when he fell. I was there.")
			Sfx.play("slam", Vector3(2.6, 1, -4.4), 4)
			ui.caption("the wardrobe door slams")
			scares.behind_room(Vector3(2.5, 0, -1.0), 180)
		"page_2":
			know("Help at twenty minutes would have saved him. I took forty-one.")
			house.tv_on(false)
			Sfx.play("power_down", null, -8)
			await t(1.2)
			if phase == "pages": scares.behind_room(Vector3(12.0, 0, -1.6), 180)
		"page_3":
			know("Mam found out. Then her chest went bad, and I sat with her too.")
			Sfx.stop("drip")
			var mam := House.model("nell")                      # she has her mother's face
			mam.position = Vector3(5.45, 0.92, 5.9)
			mam.rotation_degrees.y = 72
			m.world.add_child(mam)
			ui.caption("water, moving, in the bath behind you")
			Sfx.play("whisper", Vector3(5.5, 1, 5.8), 4)
			var limit := 8.0
			while limit > 0.0 and phase == "pages":
				limit -= get_process_delta_time()
				var cam := player.cam
				if (-cam.global_basis.z).dot((mam.position - cam.global_position).normalized()) > 0.82 and not ui.page.visible:
					await t(0.7)
					if not player.locked and phase == "pages": await scares.face(0.75, "nell" if not State.save.scares else "scream")
					break
				await get_tree().process_frame
			mam.queue_free()

## A microsleep. The clock moves and so does everything else.
func lapse(minutes: int, change: Callable) -> void:
	busy = true
	player.locked = true
	var d := bag.drain
	bag.drain = 0.0
	await ui.close_eyes(0.55, 1.1)
	await ui.close_eyes(0.2, 0.5)
	await ui.close_eyes(1.0, 1.3)
	State.clock += minutes
	change.call()
	await t(1.6)
	bag.drain = d
	await ui.close_eyes(0.0, 0.5)
	player.locked = false
	busy = false

# --------------------------------------------------------------- the night --
func chapter(n: String) -> void:
	ui.chapter(n)

func night() -> void:
	var again := State.again()
	bag.locked = false
	ui.black.modulate.a = 1.0
	walker.reveal(false)
	player.unlean(0.0)
	player.locked = true
	player.place(BEDSIDE, -70, -14)
	if start_at:
		house.power(false)
		player.torch.set_meta("have", true)
		Sfx.loop("dread", "dread", null, -60)
		know("The thing in the hall is Ivo's voice. It moves on the breath I give him.")
		if start_at == "pages":
			ui.black.modulate.a = 0.0
			player.locked = false
			player.torch.visible = true
			ivo.openness = 1.0
			bag.drain = 1.0
			busy = false
			walker.reveal(true)
			tracker = true
			await _from_pages()
		elif start_at == "loft":
			ui.black.modulate.a = 0.0
			await loft()
		await finale(again)
		return
	house.power(true)
	Sfx.level("rain", -20.0)
	Sfx.loop("hum", "hum", null, -34)
	Sfx.loop("dread", "dread", null, -60)
	if not State.save.warned2:
		await ui.card(["This game is about medical care, neglect, guilt and the death of family members. It is not kind.", "It has loud, sudden jump scares. You can turn them off in Settings.\nHeadphones. A dark room.", "[color=#8a8372]He'll wait.[/color]"], 3.0)
		State.save.warned2 = true
		State.store()
	await ui.card(["You are Nell Marsh. Your brother Ivo fell nine years ago and has not moved or spoken since.", "A machine breathes for him. You look after the machine."], 2.6)
	await ui.card(["[color=#8a8372]STATEMENT OF ELEANOR MARSH\n14 HARROW LANE[/color]", "\"I'd like it written down that I never put the bag down.\"" if not again else "\"I've told you all this. I'll tell it again. It'll be the same.\""], 2.2)
	Sfx.loop("vent", "ventilator", Vector3(9.6, 1.1, -4.4), 0)
	await ui.fade(0.0, 3.0)
	await say("", "02:19. The machine breathes. You were nearly asleep.")
	await t(1.2)
	house.lightning()
	await t(0.4)
	Sfx.stop("vent", 0.1)
	Sfx.stop("hum", 0.1)
	Sfx.play("power_down", null, 0)
	house.power(false)
	await t(2.4)

	# --- 1
	await chapter("1.  THE BAG")
	bag.drain = 0.5
	bag.floor_air = 0.3
	player.locked = false
	player.torch.set_meta("have", true)
	player.torch.visible = true
	Sfx.play("tick")
	phase = "learn"
	ui.objective("The machine is dead. Take the breathing bag from its hook.")
	ui.say("NELL", "The power. The machine's off. The bag, Nell. It's on the hook. Get the bag.")
	goal = "bag"
	await until(func() -> bool: return bag.held)
	goal = ""
	ui.objective("Breathe for him.\nHOLD left mouse. LET GO in the green.")
	know("Ivo can't breathe alone. Hold to squeeze the bag, let go in the green. He lasts about forty-five seconds without me.")
	bag.drain = 1.0
	await breaths(4, "breaths")
	bag.floor_air = 0.0
	busy = false
	ring()
	ui.objective("Answer the telephone at the end of the hall. Then hurry back.")
	ui.say("NELL", "The hose won't reach that far. He'll be all right for a bit. The number's how much air he's got.")
	await used("phone")
	ringing = false
	busy = true
	await pick_up()
	await say("OPERATOR", "Emergency, which service?" if not again else "Hello again, Miss Marsh.")
	await say("NELL", "My brother's on a ventilator and the power's gone. I'm bagging him by hand.")
	await say("OPERATOR", "All right. The bridge is under water, so they're coming the long way round. Forty-one minutes.")
	await say("NELL", "…What did you say?")
	await say("OPERATOR", "About forty minutes, I said. Who's in the house with you?")
	var c := await ui.choose(["\"Just me and Ivo.\"", "\"My mother. She's asleep.\"", "\"I don't know.\""])
	State.facts.home = c
	if c == 0:
		State.truths += 1
		house.parts.cardigan.visible = true
	elif c == 1:
		State.lies += 1
		house.parts.mam_shape.visible = true
	await say("OPERATOR", ["Just the two of you. I'll write that down.", "Don't wake her, then. I'll write that down.", "I'll leave that blank for now."][c])
	await say("OPERATOR", "Is he conscious, your brother?")
	c = await ui.choose(["\"No. Not for nine years.\"", "\"His eyes open. It doesn't mean anything.\""])
	State.facts.awake = c
	State.lies += 1
	await say("OPERATOR", "Then he won't be frightened. That's a mercy. Go back to him, Miss Marsh. I'll ring you.")
	hang_up()
	busy = false

	# --- 2
	phase = "hall"
	State.clock = 146
	ui.objective("Go back to Ivo and pick up the bag.")
	await until(func() -> bool: return bag.held)
	await chapter("2.  SOMETHING IN THE HALL")
	ui.objective("Keep him breathing.")
	await breaths(3, "breaths")
	await t(0.7)
	Sfx.play("answer_2", Vector3(3.0, 1.2, 1.2), 5)
	ui.caption("in the hall, something breathes in after you")
	await t(2.2)
	ui.say("NELL", "That's the hose. That's just the hose.")
	house.lightning()
	scares.glimpse(Vector3(6.6, 0, -4.55), 0, "walker_3", 6.0, "sting", 0.6)      # inside the window, not outside it
	await breaths(2, "breaths")
	Sfx.play("fall", Vector3(1.2, 0.5, 1.1), 4)
	ui.caption("something comes down the loft ladder, all at once")
	ivo.openness = 0.45
	walker.reset(3.6)
	walker.reveal(true)
	tracker = true
	await breaths(3, "breaths")
	ui.say("NELL", "It only moves when I… no. It moves when he breathes.")
	await breaths(1, "breaths")
	know("There's something in the hall. It moves every time I give Ivo a breath, and ONLY then. When I stop, it stops.")
	know("It wants the telephone. I must not let it get there. The line at the top shows how close it is.")
	know("If I cover Ivo's eyes, it loses its way and slides back. I can do that from the bed, every five breaths.")
	await until(func() -> bool: return not player.locked and not busy)
	await note("[b]It's in the hall.[/b]\n\n1.  It moves [b]only when I breathe for him[/b].\n\n2.  It's going to the [b]telephone[/b]. It mustn't get there.\n\n3.  If I [b]cover Ivo's eyes[/b] it slides back.\n\n4.  If I tell the telephone [b]\"no one's here\"[/b], it goes all the way back to the ladder.\n\n5.  It can't move if I'm not breathing for him. So I can always walk past it. Mustn't touch it.\n\n[i](Tab: read this again)[/i]", true)
	ui.objective("Look at Ivo and cover his eyes.")
	goal = "face"
	var n := covers
	await until(func() -> bool: return covers > n)
	goal = ""
	await until(func() -> bool: return not busy)
	ui.objective("Keep him breathing. Don't let it reach the telephone.")
	await breaths(5, "breaths")
	ui.objective("Now the other way. Go to the telephone and say no one's here.")
	ui.say("NELL", "If I tell them nobody's here, then nobody's here. That's how it works. That's how it's always worked.")
	goal = "phone"
	n = _denied
	await until(func() -> bool: return _denied > n and not on_line)
	goal = ""
	know("If I tell the telephone there's no one here, it goes back to the ladder. But the house loses something every time I lie.")
	ui.objective("It worked. It's back at the ladder. Get back to Ivo.")
	await until(func() -> bool: return bag.held)
	ui.objective("Keep him breathing until they ring.")
	await breaths(4, "breaths")

	# --- 3
	ring()
	ui.objective("Answer the telephone.")
	await used("phone")
	ringing = false
	busy = true
	await pick_up()
	await say("OPERATOR", "Miss Marsh. A machine like that has a backup battery. Where's yours?")
	await say("NELL", "Mam's room. It's locked. The key's in the tea tin, in the kitchen.")
	await say("OPERATOR", "You'd better fetch it. He'll keep for a moment. Won't he?")
	hang_up()
	busy = false
	phase = "errand"
	State.clock = 153
	await chapter("3.  MAM'S ROOM")
	ui.objective("Get the key from the tea tin in the kitchen.\nGo back and give him air whenever you need to.")
	await used("tin")
	Sfx.play("key")
	ui.say("NELL", "Got it. Why did I hide it from myself?")
	house.things.mam_door.prompt = "unlock"
	ui.objective("Unlock Mam's room, across the hall.")
	_kitchen_scare()
	await used("mam_door")
	house.open("mam_door")
	ui.objective("Find the backup battery in Mam's room.")
	ui.say("NELL", "I haven't been in here since the funeral." if State.facts.home != 1 else "Mam? …I told them you were asleep. I shouldn't have told them that.")
	goal = "notebook"
	await used("notebook")
	busy = true
	await note("[b]Letters[/b]\n\nHe is AWAKE. One blink yes, two blinks no. I hold up the board and he tells me when.\n\nEleanor says it's reflex. A reflex doesn't know its own birthday.\n\nMon: H-E-L-L-O M-A-M. I cried all over him.\nTues: asked was he in pain. Two.\nWed: asked him about the night he fell. I only got\n\nI-T W-A-S-N-T T-H-E F-A-L-L\n\n[i]Three pages after this are torn out. The letter board is folded in the back.[/i]", true)
	await t(0.5)
	await scares.face(0.7)
	busy = false
	know("Mam's notebook: Ivo is AWAKE. He can blink. One for yes, two for no.")
	phase = "return"
	ui.objective("There's no battery. Take the letter board back to Ivo, and breathe for him.")
	ui.say("NELL", "He's awake. She knew he was awake. She never told me she knew.")
	goal = "bag"
	await until(func() -> bool: return bag.held)
	goal = ""
	await breaths(2, "breaths")
	await until(func() -> bool: return not busy)

	# --- 4
	await lapse(5, func() -> void:
		ivo.openness = 1.0
		player.place(BEDSIDE, -90, -12)
		walker.reset(minf(walker.x, 7.0)))
	phase = "board"
	await chapter("4.  ONE FOR YES")
	ui.objective("Hold up the letter board. Let him spell what he wants to say.")
	ui.say("NELL", "He's looking at me. He doesn't do that.")
	await used("face")
	await _board()

	await _from_pages()
	await finale(again)

func _from_pages() -> void:
	# --- 5
	var c := 0
	phase = "pages"
	ring()
	ui.objective("Answer the telephone.")
	await used("phone")
	ringing = false
	busy = true
	await pick_up()
	await say("OPERATOR", "They're past the church. Has he tried to communicate with you?")
	c = await ui.choose(["\"No.\"", "\"He says he wants to sleep.\"", "\"He said… let me speak.\""])
	State.facts.said = c
	if c == 2:
		State.truths += 1
		await say("OPERATOR", "And did you?")
	else:
		State.lies += 1
		await say("OPERATOR", "I'll write that down.")
	await say("OPERATOR", "They'll go through the house, you know. They always do. Is there anything in it they shouldn't see?")
	await say("NELL", "…Three pages. Out of Mam's notebook. I hid them. I can't remember where I hid them.")
	hang_up()
	busy = false
	State.clock = 162
	await chapter("5.  THREE PAGES")
	for k in PAGES:
		house.show_page(k, true)
	for k in ["old_room", "front_room", "bathroom"]:
		house.things[k].prompt = "open"
	know("I tore three pages out of Mam's notebook and hid them: Ivo's old room, the front room, the bathroom.")
	ui.objective("Find Mam's three torn pages: Ivo's old room, the front room, the bathroom.\nGo back and give him air between rooms.")
	ui.progress = func() -> String: return "torn pages: %d of 3" % _found.size()
	scares.mischief = true
	while _found.size() < 3 or player.locked or busy:
		await get_tree().process_frame
	ui.objective("You have all three. Get back to Ivo.")
	await until(func() -> bool: return bag.held)
	phase = "hold"
	await breaths(2, "breaths")
	await until(func() -> bool: return not player.locked and not busy)
	await scares.false_title()
	State.clock = 169

	# --- 6
	ring()
	ui.objective("Answer the telephone.")
	await used("phone")
	ringing = false
	busy = true
	await pick_up()
	await say("OPERATOR", "Nearly there, Miss Marsh. Is there a loft at the property?")
	c = await ui.choose(["\"No. There's no loft.\"", "\"Yes. That's where he fell from.\""])
	State.facts.loft = c
	if c == 0:
		State.lies += 1
		house.erase("loft")
		await say("OPERATOR", "No loft. Then what is he lying underneath?")
	else:
		State.truths += 1
		await say("OPERATOR", "And how long was it, that time, before you rang us?")
		await say("NELL", "Straight away. I rang straight away.")
	hang_up()
	busy = false
	ui.objective("Get back to Ivo. Keep him breathing, and keep it off the telephone.")
	await until(func() -> bool: return bag.held)
	await breaths(7, "breaths")
	await until(func() -> bool: return not player.locked and not busy)
	scares.mischief = false
	Sfx.play("knock", house.things.loft.global_position + Vector3(0, 1.4, 0), 5)
	ui.caption("three knocks, from above")
	phase = "loft"
	walker.reveal(false)
	tracker = false
	State.clock = 174
	house.things.loft.enabled = true
	await chapter("6.  THE LOFT")
	ui.objective("Climb the ladder in the hall." if State.facts.loft == 1 else "You said there was no loft. The ladder is in his room now. Climb it.")
	ui.say("NELL", "It's gone. The hall's empty. …The ladder's down." if State.facts.loft == 1 else "I said there wasn't one. I said. So why is it in here with us?")
	bag.floor_air = 0.2
	await used("loft")
	await loft()

func _kitchen_scare() -> void:
	await t(1.0)
	Sfx.play("crash", Vector3(3.6, 1.0, 6.5), 4)
	ui.caption("every dish on the counter goes over at once")
	house.lightning()
	await scares.glimpse(Vector3(2.5, 0, 2.5), 0, "walker_3", 9.0)

func _board() -> void:
	busy = true
	bag.floor_air = 0.12
	if not bag.held:
		take_bag()
	var f := ivo.face()
	player.hand.position.x = 0.24
	await player.lean(f + Vector3(-0.20, 0.40, 0.42), f + Vector3(-0.13, -0.02, 0))
	ui.objective("")
	await say("NELL", "Ivo. If you can hear me. Blink.")
	await t(0.8)
	await ivo.blink(1)
	await t(0.7)
	ui.say("NELL", "Move the finger down the rows. He'll blink when it's the right one. Then ask.", 2.0)
	await m.board.spell("LET")
	m.board.written = "LET ME "
	Sfx.play("pencil")
	await say("NELL", "\"Let me.\" All right. All right. Let you what?")
	await m.board.spell("SPEAK")
	await t(1.6)
	ivo.blink(1)
	await t(1.2)
	ui.eyes(1.0)
	Sfx.play("lapse", null, -8)
	m.board.written = "LET ME SLEEP"
	walker.reset(minf(walker.x, 7.0))
	State.clock += 4
	await t(1.4)
	ui.eyes(0.0)
	await t(1.8)
	await say("NELL", "\"Let me sleep.\"")
	await say("NELL", "Oh, love. You're tired. Of course you're tired.")
	ivo.blink(2)
	await t(1.4)
	ivo.blink(2, 0.15)
	await t(1.2)
	await say("NELL", "It's a reflex.")
	m.board.visible = false
	know("He spelled LET ME SPEAK. I wrote down LET ME SLEEP.")
	await t(1.3)                                   # just him, looking
	await scares.face(0.8)
	player.hand.position.x = 0.16
	await player.unlean()
	bag.floor_air = 0.0
	busy = false

func loft() -> void:
	busy = true
	drop_bag()
	bag.drain = 0.0
	player.locked = true
	Sfx.play("creak", null, -4)
	await ui.fade(1.0, 1.0)
	house.things.loft.enabled = false
	player.place(House.LOFT + Vector3(1.9, 0, 2.0), -90)
	player.torch.visible = false
	Sfx.level("rain", -13.0)
	await ui.card(["\"I told them I was in bed. I told them I heard it and came down.\""], 1.6)
	await ui.fade(0.0, 1.5)
	player.locked = false
	ui.objective("Nine years ago. The night he fell.\nLook in his suitcase.")
	await used("suitcase")
	await note("It's packed. Shirts, still folded round their cardboard. A train ticket.\n\n[b]HARROW — LONDON     SINGLE     07:12[/b]\n\nA note, unfinished:\n\n[i]Nell — don't be angry. I couldn't tell you to your face. You'd have found a way to make me stay.[/i]")
	Sfx.play("fall", House.LOFT + Vector3(1.1, 0.5, 2), 3)
	ui.caption("he has missed the third rung")
	await t(1.6)
	ui.say("IVO", "Nell?")
	house.things.edge.enabled = true
	ui.objective("He's fallen. Go to the hatch and look down.")
	await used("edge")
	player.locked = true
	ui.objective("")
	await ui.fade(1.0, 0.5)
	# the hall, from the hatch
	var body := House.model("fallen")
	body.position = Vector3(1.9, 0.0, 1.05)
	body.rotation.y = PI / 2
	m.world.add_child(body)
	var lamp := house.light(Vector3(3.2, 2.2, 1.1), Color(1.0, 0.8, 0.55), 0.9, 6.0)
	var had: bool = house.parts.hatch.visible
	house.parts.hatch.visible = false
	house.parts.hatch_lid.visible = false
	player.lean(Vector3(1.35, 3.0, 1.1), Vector3(2.25, 0, 1.08), 0.0)
	var clk := Label.new()
	clk.add_theme_font_size_override("font_size", 40)
	clk.modulate = Color(0.95, 0.35, 0.2, 0.85)
	ui.root.add_child(clk)
	clk.anchor_left = 0.047
	clk.anchor_top = 0.05
	await ui.fade(0.0, 1.2)
	var lines := [[0.03, "IVO", "Nell. I can't feel my legs."], [0.13, "IVO", "I can see you. Nell, I can see you up there."], [0.25, "IVO", "Ring someone. The phone's just there."],
		[0.38, "NELL", "He was going to leave. In the morning he was going to leave."], [0.50, "IVO", "Please. It's hard to… it's hard to breathe."], [0.63, "NELL", "I thought, if I just wait a bit. If I just sit with him."],
		[0.76, "IVO", "nell"], [0.86, "NELL", "He stopped asking at thirty-eight."], [0.94, "NELL", "I could have rung. Any minute, I could have rung. I just sat there, so he could never leave."]]
	var beat := [0.0]
	await ui.hold("hold  E  to wait", 41.0, func(p: float, on: bool) -> void:
		clk.text = "%02d minutes" % int(p * 41.0)
		beat[0] -= get_process_delta_time() if on else 0.0
		if beat[0] <= 0.0 and p < 0.93:
			beat[0] = lerpf(3.4, 5.2, p)
			Sfx.play("exhale", Vector3(2.5, 0.2, 1.1), lerpf(2, -14, p), lerpf(1.1, 0.75, p))
		if not lines.is_empty() and p >= lines[0][0]:
			var l: Array = lines.pop_front()
			ui.say(l[1], l[2]))
	clk.text = "41 minutes"
	await until(func() -> bool: return ui.sub.text == "")
	await t(1.6)
	lamp.visible = false                       # the bulb goes
	Sfx.play("tick", null, 2)
	await t(1.1)
	body.visible = false
	lamp.visible = true
	Sfx.play("creak", null, 0)
	ui.caption("he isn't there")
	await t(1.5)
	await scares.face(0.95)
	ui.fade(1.0, 0.0)
	clk.queue_free()
	body.queue_free()
	lamp.queue_free()
	house.parts.hatch.visible = had
	house.parts.hatch_lid.visible = not had
	await t(1.2)
	await ui.card(["\"[s]I rang straight away.[/s]\"", "\"I waited forty-one minutes, and then I rang.\""], 2.4)
	know("The thing in the hall was never a ghost. It's Ivo. It's everything he's been trying to say, walking to the telephone on the breath I give him.")

func finale(again: bool) -> void:
	phase = "final"
	goal = ""
	_done = ""
	State.clock = 179
	Sfx.level("rain", -20.0)
	bag.air = 0.9
	bag.drain = 0.0
	bag.floor_air = 0.0
	ivo.openness = 1.0
	player.unlean(0.0)
	player.locked = true
	player.place(Vector3(7.5, 0, -2.6), 180, -2)
	player.torch.visible = true
	walker.weight = 0.9
	walker.watching = true                    # for the first time, it's looking at you
	walker.reset(7.5)
	walker.reveal(true)
	walker.active = false
	house.handset_off(true)
	await ui.fade(0.0, 2.0)
	await chapter("7.  THE LAST MINUTE")
	await t(1.0)
	await say("NELL", "It's looking at me. It's never looked at me.")
	await say("NELL", "…Ivo?")
	Sfx.any("answer", 3, walker.mouth(), 0)
	await t(1.4)
	await say("NELL", "It isn't a ghost. It's you. It's what you've been trying to say.")
	await ui.close_eyes(1.0, 0.5)
	walker.watching = false
	walker.reset(4.2)
	walker.active = true
	tracker = true
	player.place(BEDSIDE, -90, -12)
	take_bag()
	await ui.close_eyes(0.0, 0.6)
	player.locked = false
	Sfx.play("pickup", null, -4)
	await say("OPERATOR", "Miss Marsh, every time it's gone wrong tonight you've had me cross it out and start again.")
	await say("OPERATOR", "I've put my pen down. No more starting again. Whatever happens now is what happened.")
	know("THE RULE HAS CHANGED. There are no more second chances. Whatever I do now is how it ends.")
	await note("[b]One minute. The ambulance is at the gate.[/b]\n\n[b]Nothing starts again now. All three of these are endings.[/b]\n\n[b]LET HIM SPEAK[/b]\nStay here. Keep squeezing. Let Ivo reach the telephone.\n\n[b]LIE[/b]\nGo to the telephone. Tell them there's no one here.\n\n[b]WAIT[/b]\nStop squeezing. Stay with him, and let his air run out.", true)
	house.things.phone.prompt = "lie: \"There's no one here.\""
	bag.drain = 1.0
	busy = false
	var decided := func() -> bool: return _done in ["lie", "wait", "speak"]
	ui.say("OPERATOR", "Miss Marsh. Before they come in: is there anything anybody in that house would like to say?", 1.0)
	# say out loud which ending the player is walking into, and that they can still turn back
	var path := ""
	var last_breath := bag.given
	var still := 0.0
	while not decided.call():
		if bag.given > last_breath:
			last_breath = bag.given
			still = 0.0
		still += get_process_delta_time() if not get_tree().paused else 0.0
		var in_room := player.global_position.z < 0.0
		bag.floor_air = 0.0 if in_room else 0.08       # he can't run out behind your back: waiting is something you do in the room
		var now := "choose"
		if not in_room and player.global_position.x > 9.0: now = "lie"
		elif in_room and (_hung or still > 7.0): now = "wait"
		elif walker.x > 6.4 and bag.held: now = "speak"
		if now != path:
			path = now
			ui.objective({
				"choose": "How does it end?\n\nLET HIM SPEAK: keep squeezing\nLIE: go to the telephone\nWAIT: stop squeezing",
				"speak": "You are LETTING HIM SPEAK.\nKeep squeezing until he reaches the telephone. This is an ending.\n\n(To change your mind: stop, or get to the telephone first.)",
				"lie": "You are going to LIE.\nPick up the telephone and say no one's here. This is an ending.\n\n(To change your mind: go back to him.)",
				"wait": "You are WAITING.\nWhen his air runs out, that's how it ends. It won't start again.\n\n(To change your mind: squeeze the bag.)"}[now])
		await get_tree().process_frame
	ui.sub.text = ""
	tracker = false
	var how := _done
	busy = true
	bag.drain = 0.0
	walker.active = false
	player.locked = true
	ui.objective("")
	State.clock = 180
	match how:
		"lie": await _end_saint()
		"wait": await _end_wait()
		"speak": await _end_speak()
	State.finish(how if how != "lie" else "saint")
	await ui.fade(1.0, 0.1)
	var e: Array = ENDINGS.filter(func(x): return x[0] == State.save.ending)[0]
	await ui.card(["TIDAL VOLUME", "Ending: " + e[1], e[2], "[color=#8a8372]%d of 3 endings found.%s[/color]" % [State.save.endings.size(), "" if State.save.endings.size() == 3 else " Choose \"The last minute\" on the title screen to try another."]], 6.0)
	phase = "over"
	m.restart()

# ----------------------------------------------------------------- endings --
## She tells them there's no one. Then you find out who you've been all along to everyone but her.
func _end_saint() -> void:
	Sfx.play("pickup", null, -4)
	player.aim(Vector3(13.5, 1.0, 0.3))
	await say("NELL", "No. There's nobody here with anything to say.")
	await say("OPERATOR", "Then I'll close it there. You've been marvellous, Miss Marsh. I don't know how you do it.")
	walker.reveal(false)
	Sfx.play("erase", null, 0)
	await ui.fade(1.0, 2.0)
	Sfx.stop("dread", 0.3)
	await ui.card(["\"I never put the bag down.\"", "[color=#8a8372]Statement accepted.[/color]"], 2.4)
	# you are Ivo now
	bag.held = false
	player.hand.visible = false
	player.torch.visible = false
	house.power(true)
	house.ceiling_lamp.light_color = Color(0.9, 0.95, 1.0)
	ivo.visible = false
	m.hose.visible = false
	Sfx.stop("rain")
	Sfx.loop("vent", "ventilator", Vector3(9.6, 1.1, -4.4), 0)
	var eye := ivo.face() + Vector3(0, 0.02, 0)
	player.lean(eye, eye + Vector3(-0.38, 1.0, 0.86), 0.0)
	var nell := House.model("nell")
	m.world.add_child(nell)
	var np := eye + Vector3(-0.17, 0.42, 0.34)
	nell.look_at_from_position(np, np * 2.0 - eye, Vector3(0, 0.3, -1))
	var rim := house.light(eye + Vector3(0.45, 0.25, 0.5), Color(0.8, 0.88, 1.0), 0.5, 1.6)
	ui.eyes(1.0)
	ui.fade(0.0, 0.1)
	await t(1.5)
	await ui.close_eyes(0.12, 2.0)
	await say("NELL", "There he is. Morning, love.")
	ui.prompt.text = ""
	ui.objective("You are Ivo.\nSPACE   blink")
	var lines := ["All that fuss, and here we are.", "They're going to do another piece about us. In the paper.", "Look at you, blinking away.", "It's only a reflex.", "I'm not going anywhere, Ivo.", "And neither are you."]
	for l in lines:
		ui.mode = "blink"
		var limit := 9.0
		var hit := false
		while limit > 0.0 and not hit:
			limit -= get_process_delta_time()
			hit = Input.is_action_just_pressed("squeeze")
			await get_tree().process_frame
		ui.mode = ""
		if hit:
			Sfx.play("blink")
			await ui.close_eyes(1.0, 0.07)
			await ui.close_eyes(0.12, 0.12)
		await t(0.5)
		await say("NELL", l, 0.6)
	await ui.close_eyes(1.0, 3.0)
	rim.queue_free()

## She waits. She has always been good at it.
func _end_wait() -> void:
	drop_bag()
	bag.air = 0.0
	Sfx.stop("dread", 3.0)
	Sfx.stop("rain", 4.0)
	Sfx.stop("drone", 5.0)
	var f := ivo.face()
	await player.lean(f + Vector3(-0.42, 0.42, 0.40), f + Vector3(0, -0.02, 0), 3.0)
	await t(2.0)
	await say("NELL", "I'm here. I'm just going to sit with you.")
	await t(3.0)
	await ivo.blink(2)
	await t(4.0)
	await say("NELL", "I know. I know.")
	await t(5.0)
	ivo.gaze = null                 # the eyes stop following
	await t(5.0)
	Sfx.play("power_up", null, -2)
	house.power(true)
	Sfx.loop("vent", "ventilator", Vector3(9.6, 1.1, -4.4), 2)
	var tw := create_tween().set_loops(3)
	tw.tween_property(ivo, "chest", 1.0, 0.8).from(0.0)
	tw.tween_interval(4.2)
	await t(2.5)
	await say("OPERATOR", "Miss Marsh? They're at the door. How long since he stopped?")
	var c := await ui.choose(["\"Just now.\"", "\"Forty-one minutes.\""])
	await say("OPERATOR", "I'll write that down." if c == 0 else "Yes. We've had that written down for nine years.")
	await ui.fade(1.0, 3.0)
	await ui.card(["\"I was holding his hand.\"", "[color=#8a8372]It was found on the hook, exactly where it is kept.[/color]"], 3.0)

## She keeps breathing for him, and lets him use it.
func _end_speak() -> void:
	Sfx.play("pickup", Vector3(13.5, 0.9, 0.4), 4)
	if not bag.held:
		take_bag()
	Sfx.loop("line", "line", null, -18)
	bag.locked = false
	bag.drain = 0.3334
	bag.floor_air = 0.3
	bag.air = maxf(bag.air, 0.5)
	var f := ivo.face()
	player.lean(f + Vector3(-0.42, 0.42, 0.40), f + Vector3(0, -0.02, 0), 3.0)
	await say("OPERATOR", "Hello? …Take your time, sir. I've got a pen.")
	ui.objective("Keep breathing for him.")
	var word := ""
	for ch in ["S", "H", "E", " ", "W", "A", "I", "T", "E", "D"]:
		word += ch
		if ch == " ":
			continue
		Sfx.any("voice_ivo", 6, null, -6, 0.8)
		ivo.blink(1)
		ui.say("IVO", " ".join(word.split("")), 1.2)
		await t(1.5)
	await t(1.5)
	await say("OPERATOR", "She waited. How long did she wait, sir?")
	await say("IVO", "F O R T Y   O N E")
	await say("OPERATOR", "…Thank you, Ivo. I'll write that down.")
	await say("OPERATOR", "Miss Marsh. Stay where you are and keep squeezing that bag. Somebody is going to take it off you now.")
	Sfx.play("knock", Vector3(13.9, 1.2, 1.3), 5)
	await t(2.4)
	walker.reveal(false)
	await say("NELL", "Ivo.")
	await ui.choose(["\"Do you forgive me?\""])
	await t(2.6)
	await ivo.blink(1)
	await t(4.6)                    # long enough to believe it
	await ivo.blink(1)
	await t(2.6)
	bag.drain = 0.0
	Sfx.stop("line", 0.2)
	await ui.fade(1.0, 0.15)
	await t(1.5)
	await ui.card(["One for yes.", "Two for no."], 3.5)
