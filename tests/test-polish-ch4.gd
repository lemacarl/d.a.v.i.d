extends RefCounted
## Chapter 4 scene polish: the marching in the treetops, false signs and false starts at Rephaim (4.4).

const P := preload("res://tests/polish-util.gd")

var _made: Array[Node] = []


func run(t: TestRunner) -> void:
	_gusts(t)
	_false_starts(t)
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
	s.tick(P.STEP)
	s.tick(P.STEP)
	t.truthy(s.men[0].position.x > s._men_home[0].x, "his men lurch forward")
	t.eq(s.david.position.x, 470.0, "David holds them back: he does not move")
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
