extends RefCounted
## Chapter 4 scene polish: wind gusts and false starts at Rephaim (4.4) and the new 4.4b water from the
## well of Bethlehem (fetch the jug past the sleeping camp and carry it home).

const P := preload("res://tests/polish-util.gd")

var _made: Array[Node] = []


func run(t: TestRunner) -> void:
	_gusts(t)
	_false_starts(t)
	_well_layout(t)
	_well_round_trip(t)
	_well_past_thorns(t)
	_well_drop_on_wake(t)
	_well_modes(t)
	for n in _made:
		n.free()


func _rephaim(mode: RunModel.Mode = RunModel.Mode.NORMAL) -> Array:
	var s: StagePatience = StagePatience.new()
	_made.append(s)
	var rec: Dictionary = P.build(s, 4, "4-4-rephaim", mode)
	s.begin()
	return [s, rec]


func _gusts(t: TestRunner) -> void:
	var pair: Array = _rephaim()
	var s: StagePatience = pair[0]
	var rec: Dictionary = pair[1]
	var seen_gust: bool = false
	var lit_in_gust: bool = false
	var g: float = 0.0
	var most: int = 0
	var marching: int = 0
	while g < 40.0 and s.rustles == 0:
		s.tick(P.STEP)
		if s.decoying():
			most = maxi(most, s.trees.filter(func(x: Node2D) -> bool: return x.lit).size())
			marching = (rec["sfx"] as Array).count(&"marching")
		if s.gusting():
			seen_gust = true
			lit_in_gust = lit_in_gust or s.trees[0].lit
		g += P.STEP
	t.truthy(seen_gust, "the wind gusts while David waits")
	t.falsy(lit_in_gust, "a gust never lights the treetops")
	t.truthy((rec["ids"] as Array).has(&"c4-4-gust"), "the narrator says it is only the wind")
	t.eq(s.rustles, 1, "the real sign still comes")
	t.truthy(s.trees[0].lit, "and the treetops glow")
	t.truthy(s._ok_badge.visible, "an OK badge says this is the moment")
	P.run_for(s, s.window_sec + 0.2)
	t.falsy(s._ok_badge.visible, "the badge goes with the sign")
	t.truthy((rec["ids"] as Array).has(&"c4-4-missed"), "a missed sign is explained")
	s.on_action_press()
	t.eq(s.false_starts, 0, "OK just after the sign is late, not a false start")
	t.eq((rec["ids"] as Array).back(), &"c4-4-missed", "...and does not talk over the explanation")
	for i in s.marches:
		while s.phase != StagePatience.Phase.RUSTLE:
			s.tick(P.STEP)
			if s.decoying():
				most = maxi(most, s.trees.filter(func(x: Node2D) -> bool: return x.lit).size())
		t.eq(s._ok_badge.visible, i == 0, "only the first march shows the OK badge")
		s.on_action_press()
		s.tick(P.STEP)
	P.run_for(s, 5.0)
	t.truthy(s.decoys > 0, "false signs come too")
	t.truthy(most >= 1 and most < s.trees.size(), "a false sign never lights all the trees")
	t.eq(marching, 0, "and nobody marches in it")
	t.truthy((rec["ids"] as Array).has(&"c4-4-decoy"), "the narrator explains the first one")
	t.eq(rec["won"], 1, "OK on the marching wins")
	var hard: StagePatience = _rephaim(RunModel.Mode.HARD)[0]
	while hard.rustles == 0:
		hard.tick(P.STEP)
	t.falsy(hard._ok_badge.visible, "no badge in Hard")


func _false_starts(t: TestRunner) -> void:
	var pair: Array = _rephaim()
	var s: StagePatience = pair[0]
	var rec: Dictionary = pair[1]
	s.tick(P.STEP)
	s.on_action_press()
	t.eq(s.false_starts, 1, "OK too soon is a false start")
	s.on_action_press()
	t.eq(s.false_starts, 1, "a burst of presses counts once (cooldown)")
	t.eq(rec["failed"], 0, "one false start is forgiven")
	P.run_for(s, 2.0)
	s.on_action_press()
	P.run_for(s, 2.0)
	s.on_action_press()
	t.eq(s.false_starts, 3, "three false starts")
	t.eq(rec["failed"], 1, "Normal: three false starts start the stage again")
	t.eq(rec["reason"], &"too-early", "...too early")
	for mode in [RunModel.Mode.SHEPHERD, RunModel.Mode.LAMB]:
		var p2: Array = _rephaim(mode)
		var s2: StagePatience = p2[0]
		for i in 5:
			s2.on_action_press()
			P.run_for(s2, 2.0)
		t.eq(p2[1]["failed"], 0, "%s: false starts never fail" % RunModel.mode_key(mode))


func _well(mode: RunModel.Mode = RunModel.Mode.NORMAL) -> Array:
	var s: StageStealth = StageStealth.new()
	_made.append(s)
	var rec: Dictionary = P.build(s, 4, "4-4-well", mode)
	s.begin()
	return [s, rec]


func _well_layout(t: TestRunner) -> void:
	var pair: Array = _well()
	var s: StageStealth = pair[0]
	t.eq(s.kind, StageStealth.Kind.CAMP, "4.4b is a camp stealth stage")
	t.truthy(s.saul == null, "no Saul here")
	t.eq(s.items.size(), 1, "one water jug")
	t.truthy(s.items[0].position.distance_to(s.path_points[s.path_points.size() - 1]) < 150.0, "the jug is at the far end (the well)")
	t.truthy(s.goal_rect.has_point(s.path_points[0]), "the goal is home, at the start of the path")
	t.eq(s.david.costume, &"mighty", "the player is one of the mighty men")
	t.eq(s.sleepers.size(), 8, "eight sleeping Philistines")
	for sl in s.sleepers:
		t.truthy(s.path_distance(sl.position) > sl.wake_px, "the middle of the path wakes nobody")
	t.eq(pair[1]["ids"], [&"c4-4w-narr", &"c4-4w-david-thirst", &"c4-4w-tut"], "the stronghold, David's wish, the prompt")


func _well_round_trip(t: TestRunner) -> void:
	var pair: Array = _well(RunModel.Mode.LAMB)  # nobody wakes: the route itself is under test
	var s: StageStealth = pair[0]
	var rec: Dictionary = pair[1]
	s.tick(P.STEP)
	t.eq(rec["won"], 0, "standing at home without water is not a win")
	for th in s.thorns:
		th.cleared = true
	for p in s.path_points:
		P.walk_to(s, p)
	t.eq(s.items_taken, 1, "the jug is taken at the well")
	t.truthy((rec["ids"] as Array).has(&"c4-4w-got-it"), "got it!")
	var back: PackedVector2Array = s.path_points.duplicate()
	back.reverse()
	for p in back:
		P.walk_to(s, p)
	t.eq(rec["won"], 1, "carrying it home wins")
	t.eq((rec["ids"] as Array).slice(-2), [&"c4-4w-narr-pour", &"c4-4w-david-pour"], "David pours it out")


## The whole trip with the thorns in place, one D-pad direction at a time, in every mode.
func _well_past_thorns(t: TestRunner) -> void:
	for mode in P.modes():
		var pair: Array = _well(mode)
		var s: StageStealth = pair[0]
		var back: PackedVector2Array = s.path_points.duplicate()
		back.reverse()
		for p in s.path_points.slice(1) + back:
			var axis: int = Vector2.AXIS_X if absf(p.x - s.david.position.x) > absf(p.y - s.david.position.y) else Vector2.AXIS_Y
			var clock: float = 0.0
			while not s.is_finished() and clock < 10.0 and absf(p[axis] - s.david.position[axis]) > 15.0:
				s.input_dir = Vector2.ZERO
				s.input_dir[axis] = signf(p[axis] - s.david.position[axis])
				s.tick(P.STEP)
				clock += P.STEP
			t.truthy(clock < 10.0, "%s: holding one direction never gets stuck on thorns" % RunModel.mode_key(mode))
		t.eq(pair[1]["won"], 1, "%s: the trip is won with the thorns there" % RunModel.mode_key(mode))
		t.eq(s.pushbacks, 0, "%s: staying on the path wakes nobody" % RunModel.mode_key(mode))


func _well_drop_on_wake(t: TestRunner) -> void:
	var pair: Array = _well()
	var s: StageStealth = pair[0]
	s.items[0].taken = true
	s.items[0].visible = false
	s.items_taken = 1
	s.david.position = s.sleepers[0].position
	P.run_for(s, 5.0)
	t.truthy(s.pushbacks >= 1, "standing by a sleeper wakes him")
	t.eq(s.items_taken, 0, "the jug is dropped back at the well")
	t.truthy(s.items[0].visible and not s.items[0].taken, "...and lies there again")
	t.eq(pair[1]["won"], 0, "being sent home is not a win")


func _well_modes(t: TestRunner) -> void:
	var sh: Array = _well(RunModel.Mode.SHEPHERD)
	t.truthy((sh[0] as StageStealth).notice_sec > (_well()[0] as StageStealth).notice_sec, "Shepherd: the soldiers wake more slowly")
	for mode in P.modes():
		var p: Array = _well(mode)
		P.run_for(p[0], 60.0)
		t.eq(p[1]["failed"], 0, "%s: never a failure" % RunModel.mode_key(mode))
	var ch: Dictionary = BalanceData.read_json("res://data/chapters/ch4.json")
	var order: Array = ch["stages"] as Array
	t.eq(order.find("4-4-well"), order.find("4-4-rephaim") + 1, "4.4b comes right after Rephaim")
