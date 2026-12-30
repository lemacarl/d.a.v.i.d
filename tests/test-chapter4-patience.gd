extends RefCounted
## 4.4 Rephaim (patience): OK before the rustle makes David's men say "Not yet!", the army marches three
## times (two in Shepherd, one in Lamb) with a shorter window each time, false signs light only some trees,
## three missed signs in a row start the stage again (never in Shepherd or Lamb), and no mode or Blessing
## changes the story.

const U := preload("res://tests/ch4-play-util.gd")
const ID: String = "4-4-rephaim"
const NOT_YET: StringName = &"c4-4-not-yet"

var _made: Array[Node] = []


func run(t: TestRunner) -> void:
	_early_press(t)
	_never_fails(t)
	_window_per_mode(t)
	_miss_repeats(t)
	_press_and_tap(t)
	_charge(t)
	_sounds_and_visuals(t)
	_seeded(t)
	_outcome_matrix(t)
	for n in _made:
		n.free()


func _make(mode: RunModel.Mode, blessing: String = "") -> Array:
	var s: StagePatience = StagePatience.new()
	_made.append(s)
	var rec: Dictionary = U.build(s, ID, mode, blessing)
	return [s, rec]


func _count(ids: Array, id: StringName) -> int:
	var n: int = 0
	for i in ids:
		if i == id:
			n += 1
	return n


## Ticks until the rustle starts (at most 30 s). Returns the seconds it took.
func _to_rustle(s: StagePatience) -> float:
	var secs: float = 0.0
	while s.phase != StagePatience.Phase.RUSTLE and secs < 30.0 and not s.is_finished():
		s.tick(U.STEP)
		secs += U.STEP
	return secs


## Answers every sign until the stage is won.
func _march_on(s: StagePatience) -> void:
	for i in s.marches:
		_to_rustle(s)
		s.on_action_press()
		s.on_action_tap()
		U.run_for(s, 4.0 if i == s.marches - 1 else 0.2)


func _early_press(t: TestRunner) -> void:
	var pair: Array = _make(RunModel.Mode.NORMAL)
	var s: StagePatience = pair[0]
	var rec: Dictionary = pair[1]
	s.begin()
	t.eq(_count(rec["ids"], NOT_YET), 0, "no 'Not yet!' before OK is pressed")
	s.tick(U.STEP)
	s.on_action_tap()
	t.eq(_count(rec["ids"], NOT_YET), 1, "an early OK makes David's men say 'Not yet!'")
	t.eq(rec["failed"], 0, "an early OK never fails")
	t.eq(rec["won"], 0, "an early OK does not win")
	t.eq(rec["hits"], 0, "an early OK costs nothing")
	t.eq(s.phase, StagePatience.Phase.WAIT, "the stage keeps waiting")
	# Mashing OK inside the cooldown adds no more lines.
	for i in 5:
		s.on_action_tap()
		s.tick(U.STEP)
	t.eq(_count(rec["ids"], NOT_YET), 1, "mashing OK does not flood the line queue")
	U.run_for(s, 1.6)
	s.on_action_tap()
	t.eq(_count(rec["ids"], NOT_YET), 2, "after the cooldown 'Not yet!' can be said again")
	var l: Dictionary = LineBook.line(NOT_YET)
	t.eq(str(l.get("speaker", "")), "david-men", "the line is spoken by David's men (data)")
	t.eq(str(l.get("text", "")), "Not yet!", "the line text is the data text")


func _never_fails(t: TestRunner) -> void:
	for mode in U.modes():
		var pair: Array = _make(mode)
		var s: StagePatience = pair[0]
		var rec: Dictionary = pair[1]
		s.begin()
		U.run_for(s, 400.0)
		var harsh: bool = mode == RunModel.Mode.NORMAL
		t.eq(rec["failed"], 1 if harsh else 0, "%s: missing every sign fails only where failing is allowed" % RunModel.mode_key(mode))
		if harsh:
			t.eq(rec["reason"], &"too-late", "...too late")
			t.eq(s.misses, 3, "...after three missed signs")
			continue
		t.eq(rec["hits"], 0, "%s: nothing hurts David" % RunModel.mode_key(mode))
		t.truthy(s.rustles >= 20, "%s: the rustle keeps coming (%d)" % [RunModel.mode_key(mode), s.rustles])
		t.eq(s.misses, s.rustles - (1 if s.phase == StagePatience.Phase.RUSTLE else 0), "%s: each unanswered rustle is a miss" % RunModel.mode_key(mode))
	# False starts are in test-polish-ch4.
	var d: StageDef = U.stage_def(ID, RunModel.Mode.NORMAL)
	t.eq(d.lose.size(), 2, "two lose conditions: false starts and missed signs")
	t.eq(str((d.lose[0] as Dictionary).get("cond", "")), "too-early", "...too-early")
	t.eq(str((d.lose[1] as Dictionary).get("cond", "")), "too-late", "...too-late")


func _window_per_mode(t: TestRunner) -> void:
	var expect: Dictionary = {RunModel.Mode.NORMAL: 1.2, RunModel.Mode.SHEPHERD: 2.5, RunModel.Mode.LAMB: 3.0}
	var marches: Dictionary = {RunModel.Mode.NORMAL: 3, RunModel.Mode.SHEPHERD: 2, RunModel.Mode.LAMB: 1}
	for mode in U.modes():
		var w: float = expect[mode]
		var s: StagePatience = _make(mode)[0]
		t.eq(s.marches, marches[mode], "%s: marches (data)" % RunModel.mode_key(mode))
		t.near(s.window_sec, w, "%s: rustle window %s s (data)" % [RunModel.mode_key(mode), w])
		# OK just inside the window wins.
		var pair: Array = _make(mode)
		var s2: StagePatience = pair[0]
		s2.begin()
		var took: float = _to_rustle(s2)
		t.truthy(took >= 4.0 - U.STEP and took <= 9.0 + StagePatience.WIND_PERIOD_SEC, "%s: rustle after 4 to 9 s (got %s)" % [RunModel.mode_key(mode), took])
		U.run_for(s2, w - 0.3)
		t.eq(s2.phase, StagePatience.Phase.RUSTLE, "%s: still inside the window" % RunModel.mode_key(mode))
		s2.on_action_tap()
		t.eq(s2.march, 1, "%s: OK inside the window sends the army forward" % RunModel.mode_key(mode))
		_march_on(s2)
		U.run_for(s2, 4.0)
		t.eq(pair[1]["won"], 1, "%s: every sign answered wins" % RunModel.mode_key(mode))
		if s2.marches > 1:
			t.truthy(s2.window_sec < w, "%s: the last sign is shorter" % RunModel.mode_key(mode))
		t.eq(_count(pair[1]["ids"], NOT_YET), 0, "%s: no 'Not yet!' for the right press" % RunModel.mode_key(mode))
		# OK just after the window is late: no win, no scolding, and the rustle comes again.
		var pair3: Array = _make(mode)
		var s3: StagePatience = pair3[0]
		s3.begin()
		_to_rustle(s3)
		U.run_for(s3, w + 0.25)
		t.truthy(s3.phase != StagePatience.Phase.RUSTLE, "%s: the window has closed" % RunModel.mode_key(mode))
		s3.on_action_tap()
		t.eq(pair3[1]["won"], 0, "%s: a late OK does not win" % RunModel.mode_key(mode))
		t.eq(pair3[1]["failed"], 0, "%s: a late OK does not fail" % RunModel.mode_key(mode))
		t.eq(_count(pair3[1]["ids"], NOT_YET), 0, "%s: a late OK leaves the 'That was the sign' line on screen" % RunModel.mode_key(mode))
		U.run_for(s3, StagePatience.LATE_GRACE_SEC + 0.2)
		s3.on_action_tap()
		t.eq(_count(pair3[1]["ids"], NOT_YET), 1, "%s: after that, OK too soon is 'Not yet!' again" % RunModel.mode_key(mode))
	t.truthy(expect[RunModel.Mode.SHEPHERD] > expect[RunModel.Mode.NORMAL], "Shepherd's window is wider")


func _miss_repeats(t: TestRunner) -> void:
	var pair: Array = _make(RunModel.Mode.NORMAL)
	var s: StagePatience = pair[0]
	s.begin()
	_to_rustle(s)
	var near: float = s.foes[0].position.x
	U.run_for(s, 1.7)
	t.eq(s.misses, 1, "a missed window is counted")
	t.truthy(s.phase != StagePatience.Phase.RUSTLE, "...and the stage waits again")
	var again: float = _to_rustle(s)
	t.truthy(again >= 3.4 and again <= 4.5, "the rustle repeats after the shortest delay (got %s)" % again)
	t.eq(s.rustles, 2, "second rustle")
	t.truthy(absf(s.foes[0].position.x - (near - StagePatience.CREEP_PX)) < 1.0, "a miss lets the Philistines come closer")
	_march_on(s)
	t.eq(pair[1]["won"], 1, "OK from the second window on wins")
	t.eq(pair[1]["failed"], 0, "one miss never fails")
	t.truthy((pair[1]["ids"] as Array).has(&"c4-4-pushed"), "the narrator says the Philistines fall back")


func _press_and_tap(t: TestRunner) -> void:
	# Non-Lamb: the press acts at once, the tap that follows on release is dropped.
	var pair: Array = _make(RunModel.Mode.NORMAL)
	var s: StagePatience = pair[0]
	s.begin()
	s.on_action_press()
	s.on_action_tap()
	t.eq(s.early_presses, 1, "press then release counts once")
	_to_rustle(s)
	s.on_action_press()
	t.eq(s.phase, StagePatience.Phase.PUSH, "the first sign only pushes the Philistines back")
	var man_x: float = s.men[0].position.x
	s.on_action_press()
	t.eq(s.march, 1, "OK while they march does nothing")
	U.run_for(s, 0.2)
	_to_rustle(s)
	t.truthy(absf(s.men[0].position.x - (man_x + StagePatience.PUSH_PX)) < 1.0, "David's men take the ground")
	t.truthy(absf(s.david.position.x - (470.0 + StagePatience.PUSH_PX)) < 1.0, "David goes with them")
	s.on_action_press()
	U.run_for(s, 0.2)
	_to_rustle(s)
	s.on_action_press()
	t.eq(s.phase, StagePatience.Phase.CHARGE, "OK on the press inside the last window starts the charge")
	s.on_action_tap()
	t.eq(pair[1]["won"], 0, "the charge plays before the win")
	U.run_for(s, 3.0)
	t.eq(pair[1]["won"], 1, "the stage is won once the army has charged")
	s.on_action_tap()
	s.on_action_press()
	t.eq(pair[1]["won"], 1, "extra presses after the win do nothing")


func _charge(t: TestRunner) -> void:
	var pair: Array = _make(RunModel.Mode.LAMB)
	var s: StagePatience = pair[0]
	s.begin()
	var foe_x: float = s.foes[0].position.x
	var man_x: float = s.men[0].position.x
	_to_rustle(s)
	s.on_action_tap()
	U.run_for(s, 1.0)
	t.truthy(s.men[0].position.x > man_x + 200.0, "David's men run forward")
	t.truthy(s.david.position.x > 470.0 + 200.0, "and David leads them")
	t.eq(s.david.costume, &"king", "David is the king here")
	t.truthy(s.david.has_spear(), "with a spear, not a shepherd's staff")
	t.truthy(s.foes[0].position.x > foe_x + 200.0, "the Philistines run away")
	t.eq(pair[1]["failed"], 0, "no failure")
	t.eq(s.trees.size(), StagePatience.TREE_COUNT, "trees are bounded")


func _sounds_and_visuals(t: TestRunner) -> void:
	var pair: Array = _make(RunModel.Mode.NORMAL)
	var s: StagePatience = pair[0]
	var rec: Dictionary = pair[1]
	s.begin()
	t.truthy(rec["sfx"].has(&"wind"), "the wind plays from the start (data windSfx)")
	var before: int = s.world.get_child_count()
	U.run_for(s, 12.0)
	t.truthy(_count(rec["sfx"], &"wind") >= 2, "the wind blows again now and then")
	var tilt: float = 0.0
	for tr in s.trees:
		tilt = maxf(tilt, absf(tr.rotation))
	t.truthy(tilt > 0.0, "the trees sway")
	_to_rustle(s)
	t.truthy(rec["sfx"].has(&"marching"), "the rustle plays a marching sound")
	t.truthy(s.trees[0].lit, "the treetops light up while they rustle")
	s.tick(U.STEP)
	var rustle_tilt: float = 0.0
	for tr in s.trees:
		rustle_tilt = maxf(rustle_tilt, absf(tr.rotation))
	t.truthy(rustle_tilt > 0.05, "the treetops shake harder during the rustle")
	t.eq(s.world.get_child_count(), before, "no nodes are created while waiting")
	U.run_for(s, 2.0)
	t.falsy(s.trees[0].lit, "the glow ends with the window")
	# Enter lines: David's question and the gold light.
	var gold: Array = []
	var p2: Array = _make(RunModel.Mode.NORMAL)
	(p2[0] as StagePatience).gold_light_requested.connect(func(tx: String, _r: String, _sec: float, _id: StringName) -> void: gold.append(tx))
	(p2[0] as StagePatience).begin()
	t.eq(p2[1]["ids"], [&"c4-4-david", &"c4-4-tut"], "David's line plays on entering, then the prompt")
	t.eq(gold.size(), 1, "the gold-light line plays on entering")


func _seeded(t: TestRunner) -> void:
	var a: StagePatience = _make(RunModel.Mode.NORMAL)[0]
	var b: StagePatience = _make(RunModel.Mode.NORMAL)[0]
	a.begin()
	b.begin()
	t.near(_to_rustle(a), _to_rustle(b), "the same seed gives the same delay")
	# The hold while the host shows the opening lines.
	var pair: Array = _make(RunModel.Mode.NORMAL)
	var s: StagePatience = pair[0]
	s.wait_for_lines = true
	s.setup(U.stage_def(ID, RunModel.Mode.NORMAL), pair[1]["run"], U.U3.stack(RunModel.Mode.NORMAL, ""))
	s.begin()
	U.run_for(s, 20.0)
	t.eq(s.rustles, 0, "no rustle while the opening lines are showing")
	s.on_lines_drained()
	U.run_for(s, 15.0)
	t.truthy(s.rustles >= 1, "the rustle comes once the lines are done")
	# And never for ever: the hold ends by itself.
	var p3: Array = _make(RunModel.Mode.NORMAL)
	var s3: StagePatience = p3[0]
	s3.wait_for_lines = true
	s3.setup(U.stage_def(ID, RunModel.Mode.NORMAL), p3[1]["run"], U.U3.stack(RunModel.Mode.NORMAL, ""))
	s3.begin()
	U.run_for(s3, 60.0)
	t.truthy(s3.rustles >= 1, "the stage never stalls if the host never reports the lines")


func _outcome_matrix(t: TestRunner) -> void:
	var baseline: Array = []
	for mode in U.modes():
		for b in U.blessings():
			var pair: Array = _make(mode, b)
			var s: StagePatience = pair[0]
			var rec: Dictionary = pair[1]
			var tag: String = U.tag(mode, b)
			s.begin()
			s.on_action_tap()
			_march_on(s)
			t.eq(rec["won"], 1, "%s: the patience stage is won" % tag)
			t.eq(rec["failed"], 0, "%s: no failure" % tag)
			t.eq(rec["hits"], 0, "%s: no hit" % tag)
			# What the wind and the lines do is not story: fewer marches bring fewer of those words.
			var story: Array = (rec["ids"] as Array).filter(func(id: StringName) -> bool: return not id in [&"c4-4-pushed", &"c4-4-decoy", &"c4-4-gust"])
			if baseline.is_empty():
				baseline = story
			t.eq(story, baseline, "%s: the story lines never change" % tag)
