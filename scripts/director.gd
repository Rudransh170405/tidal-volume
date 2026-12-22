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
var start_at := ""            ## debug: "loft" or "final" skips straight there
var _denied := 0
var _touch_line := 0
var _done := ""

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

func _ready() -> void:
	var th: Dictionary = {}
	await get_tree().process_frame
	th = house.things
	th.bag.used.connect(func() -> void:
		if bag.held: drop_bag()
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
		elif ivo.openness > 0.3: ui.say("NELL", "It's a reflex. They told me it's a reflex.")
		else: ui.say("NELL", "He's asleep. He's always sort of asleep."))
	for k in ["tin", "mam_door", "notebook", "loft", "suitcase", "edge"]:
		th[k].used.connect(func() -> void: _done = k)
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
	elif phase in ["hall", "hold", "errand", "return"]:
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
		if _denied < House.DENIALS.size():
			var d: Array = House.DENIALS[_denied]
			house.erase(d[0])
			await say("NELL", d[1])
		else:
			await say("NELL", "There's nobody. There's nobody. There's nobody.")
		_denied += 1
	elif c == 1:
		State.truths += 1
		await say("OPERATOR", "Can you put him on?")
		await say("NELL", "…I didn't say him.")
	hang_up()

# ------------------------------------------------- when it goes wrong --
## There is no game over. There's only Nell, correcting the record.
func strike(wrong: String, right: String) -> void:
	busy = true
	player.locked = true
	bag.locked = true
	var d := 1.0
	bag.drain = 0.0
	Sfx.play("lapse", null, -3)
	await ui.fade(1.0, 0.25)
	await ui.card(["[s]%s[/s]" % wrong, right])
	bag.air = 0.8
	walker.reset(minf(walker.x, 6.0) if walker.x < END_X - 0.1 else Walker.START)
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
		strike("He stopped breathing at %s." % State.clock_text(), "He was breathing. He was breathing the whole time. I want that written down.")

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
		strike("Someone else in the house picked up the telephone.", "No. That isn't how it went. Nobody touched the telephone but me.")

func _touched() -> void:
	if busy or phase == "final" or on_line:
		return
	busy = true
	player.locked = true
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
	ui.say("NELL", "I only shut my eyes. I only shut them for a second.")
	player.locked = false
	busy = false

func _on_breath(_v: float, over: bool) -> void:
	if over and phase in ["learn", "hall"]:
		ui.say("NELL", "Too much. Let go sooner. You'll hurt him.")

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
func night() -> void:
	var again := State.again()
	bag.locked = false
	ui.black.modulate.a = 1.0
	walker.reveal(false)
	player.unlean(0.0)
	player.locked = true
	player.place(BEDSIDE, -70, -14)
	if start_at and OS.is_debug_build():
		house.power(false)
		player.torch.set_meta("have", true)
		if start_at == "loft":
			ui.black.modulate.a = 0.0
			await loft()
		await finale(again)
		return
	house.power(true)
	Sfx.level("rain", -20.0)
	Sfx.loop("hum", "hum", null, -34)
	Sfx.loop("dread", "dread", null, -60)
	if not State.save.warned:
		await ui.card(["This game is about medical care, neglect, guilt and the death of family members. It is not kind.", "There are no strobing lights. There are sudden sounds.\nHeadphones. A dark room. Stop whenever you need to.", "[color=#8a8372]He'll wait.[/color]"], 3.0)
		State.save.warned = true
		State.store()
	await ui.card(["[color=#8a8372]STATEMENT OF ELEANOR MARSH\n14 HARROW LANE[/color]", "\"I'd like it written down that I never put the bag down.\"" if not again else "\"I've told you all this. I'll tell it again. It'll be the same.\""], 2.6)
	Sfx.loop("vent", "ventilator", Vector3(9.6, 1.1, -4.4), 0)
	await ui.fade(0.0, 3.0)
	await say("", "02:19. The machine breathes. You were nearly asleep.")
	await t(2.0)
	Sfx.stop("vent", 0.1)
	Sfx.stop("hum", 0.1)
	Sfx.play("power_down", null, 0)
	house.power(false)
	await t(2.6)
	bag.drain = 0.5
	bag.floor_air = 0.3
	player.locked = false
	player.torch.set_meta("have", true)
	player.torch.visible = true
	Sfx.play("tick")
	phase = "learn"
	ui.objective("Breathe for him." if not again else "Keep him quiet.")
	ui.say("NELL", "The power. The machine's off. The bag, Nell. It's on the hook. Get the bag.")
	goal = "bag"
	await until(func() -> bool: return bag.held)
	goal = ""
	ui.say("", "HOLD left mouse to squeeze. Let go when it's full. Let it refill.", 4.0)
	await until(func() -> bool: return bag.given >= 2)
	bag.drain = 1.0
	ui.say("NELL", "There. In. And out. One every five seconds. I've done it before.")
	await until(func() -> bool: return bag.given >= 5)
	bag.floor_air = 0.0
	busy = false

	# --- first call: the house starts to listen
	ring()
	ui.objective("Answer the telephone. He has about forty seconds without you.")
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

	# --- something borrows the breath
	phase = "hall"
	State.clock = 146
	ui.objective("Go back. Pick up the bag. Keep going until they ring." if not again else "Go back to him.")
	var g := bag.given
	await until(func() -> bool: return bag.given >= g + 3)
	await t(0.7)
	Sfx.play("answer_2", Vector3(3.0, 1.2, 1.2), 5)
	ui.caption("in the hall, something breathes in after you")
	await t(2.6)
	ui.say("NELL", "That's the hose. That's just the hose.")
	await until(func() -> bool: return bag.given >= g + 5)
	Sfx.play("fall", Vector3(1.2, 0.5, 1.1), 4)
	ui.caption("something comes down the loft ladder, all at once")
	walker.reset()
	walker.reveal(true)
	await until(func() -> bool: return bag.given >= g + 7)
	ui.say("NELL", "It only moves when I… no. It moves when he breathes.")
	await until(func() -> bool: return bag.given >= g + 13)

	# --- errand
	ring()
	ui.objective("The telephone.")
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
	ui.objective("Kitchen: the key in the tea tin. Then Mam's room.")
	ui.say("NELL", "It doesn't move while I'm not breathing for him. It can't. So go. Go now.")
	await used("tin")
	Sfx.play("key")
	ui.say("NELL", "Got it. Why did I hide it from myself?")
	house.things.mam_door.prompt = "unlock"
	await used("mam_door")
	house.open_mam()
	ui.say("NELL", "I haven't been in here since the funeral." if State.facts.home != 1 else "Mam? …I told them you were asleep. I shouldn't have told them that.")
	await used("notebook")
	busy = true
	await note("[b]Letters[/b]\n\nHe is AWAKE. One blink yes, two blinks no. I hold up the board and he tells me when.\n\nEleanor says it's reflex. A reflex doesn't know its own birthday.\n\nMon: H-E-L-L-O M-A-M. I cried all over him.\nTues: asked was he in pain. Two.\nWed: asked him about the night he fell. He wouldn't stop. I couldn't keep up, I only got\n\nI-T W-A-S-N-T T-H-E F-A-L-L\n\n[i]The rest is torn out. The letter board is folded in the back.[/i]", true)
	busy = false
	phase = "return"
	ui.objective("Take the letter board to him." if not again else "Take the letter board to him. You know what he'll say.")
	ui.say("NELL", "She never told me. She never said she was talking to him.")
	goal = "bag"
	await until(func() -> bool: return bag.held)
	goal = ""
	g = bag.given
	await until(func() -> bool: return bag.given >= g + 2 and not busy)

	# --- the board
	await lapse(5, func() -> void:
		ivo.openness = 1.0
		player.place(BEDSIDE, -90, -12)
		walker.reset(minf(walker.x, 8.0)))
	phase = "board"
	ui.say("NELL", "He's looking at me. He doesn't do that.")
	ui.objective("Ask him.")
	house.things.face.prompt = "hold up the board"
	await used("face")
	busy = true
	bag.floor_air = 0.12
	if not bag.held:
		take_bag()
	var f := ivo.face()
	player.hand.position.x = 0.24
	await player.lean(f + Vector3(-0.20, 0.40, 0.42), f + Vector3(-0.13, -0.02, 0))
	ui.objective("Keep squeezing while he spells.")
	await say("NELL", "Ivo. If you can hear me. Blink.")
	await t(0.8)
	await ivo.blink(1)
	await t(0.7)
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
	walker.reset(minf(walker.x, 8.6))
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
	player.hand.position.x = 0.16
	await player.unlean()
	bag.floor_air = 0.0
	busy = false

	# --- second call: what the house has upstairs
	phase = "hold"
	ring()
	ui.objective("The telephone.")
	await used("phone")
	ringing = false
	busy = true
	await pick_up()
	await say("OPERATOR", "They're past the church. I've some boxes to fill in while we wait. Has he tried to communicate with you?")
	c = await ui.choose(["\"No.\"", "\"He says he wants to sleep.\"", "\"He said… let me speak.\""])
	State.facts.said = c
	if c == 2:
		State.truths += 1
		await say("OPERATOR", "And did you?")
	else:
		State.lies += 1
		await say("OPERATOR", "I'll write that down.")
	await say("OPERATOR", "Is there a loft at the property?")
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
	State.clock = 169
	ui.objective("Keep him breathing. If it gets near the telephone, tell them there's no one here.")
	g = bag.given
	var warned := false
	while bag.given < g + 22:
		if not warned and walker.x > 10.2:
			warned = true
			ui.say("NELL", "It's walked straight past the door. It isn't coming for me. It wants the telephone.")
		await get_tree().process_frame

	# --- the loft
	Sfx.play("knock", house.things.loft.global_position + Vector3(0, 1.4, 0), 5)
	ui.caption("three knocks, from above")
	phase = "loft"
	walker.reveal(false)
	State.clock = 174
	house.things.loft.enabled = true
	ui.objective("Go up." if State.facts.loft == 1 else "There's no loft. Go up.")
	ui.say("NELL", "It's gone. The hall's empty. …The ladder's down." if State.facts.loft == 1 else "I said there wasn't one. I said. So why is it in here with us?")
	await used("loft")
	await loft()
	await finale(again)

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
	ui.objective("Nine years ago.")
	await used("suitcase")
	await note("It's packed. Shirts, still folded round their cardboard. A train ticket.\n\n[b]HARROW — LONDON     SINGLE     07:12[/b]\n\nA note, unfinished:\n\n[i]Nell — don't be angry. I couldn't tell you to your face. You'd have found a way to make me stay.[/i]")
	Sfx.play("fall", House.LOFT + Vector3(1.1, 0.5, 2), 3)
	ui.caption("he has missed the third rung")
	await t(1.6)
	ui.say("IVO", "Nell?")
	house.things.edge.enabled = true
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
		[0.76, "IVO", "nell"], [0.86, "NELL", "He stopped asking at thirty-eight."], [0.95, "NELL", "There. Now you can stay."]]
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
	await t(3.0)
	await ui.fade(1.0, 1.5)
	clk.queue_free()
	body.queue_free()
	lamp.queue_free()
	house.parts.hatch.visible = had
	house.parts.hatch_lid.visible = not had
	await ui.card(["\"[s]I rang straight away.[/s]\"", "\"I rang.\""], 2.0)

func finale(again: bool) -> void:
	phase = "final"
	goal = ""
	_done = ""
	State.clock = 179
	Sfx.level("rain", -20.0)
	bag.air = 0.45
	bag.floor_air = 0.0
	ivo.openness = 1.0
	player.unlean(0.0)
	player.locked = true
	player.place(BEDSIDE, -90, -12)
	player.torch.visible = true
	walker.weight = 1.0
	walker.reset(4.2)
	walker.reveal(true)
	house.handset_off(true)
	await ui.fade(0.0, 2.0)
	bag.drain = 0.5
	take_bag()
	player.locked = false
	ui.objective("")
	house.things.phone.prompt = "\"There's no one here.\""
	var decided := func() -> bool: return _done in ["lie", "wait", "speak"]
	for l in ["Miss Marsh. You've left the telephone off its hook, so I'm just going to talk.", "They're at the gate. Before they come in: is there anything anybody in that house would like to say?"]:
		if not decided.call():
			ui.say("OPERATOR", l, 1.0)
			await until(func() -> bool: return decided.call() or ui.sub.text == "")
	ui.objective("Breathe for him, and let it reach the telephone.\nOr get there first.\nOr wait. You're good at waiting." if not again else "You know how this goes.")
	bag.drain = 1.0
	await until(decided)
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
	await ui.card(["TIDAL VOLUME", "[color=#8a8372]%d of 3 statements on file[/color]" % State.save.endings.size()], 4.0)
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
	ui.objective("SPACE   blink")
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
