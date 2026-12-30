extends RefCounted
## Stage 3.9 (boss, variant rescue, Ziklag) on the real data: David unties the families, they walk behind him to his
## men, and he protects them: raiders frighten a family he leaves alone, his spear drives raiders off.

const U := preload("res://tests/ch3-camp-util.gd")
const Bot := preload("res://tests/fight-util.gd")

var _made: Array[Node] = []


func run(t: TestRunner) -> void:
	_layout(t)
	_lead_home(t)
	_scared(t)
	_raiders(t)
	_timer(t)
	_ropes(t)
	_blessings(t)
	_gating(t)
	_played(t)
	for n in _made:
		n.free()


func _make(mode: RunModel.Mode = RunModel.Mode.NORMAL, blessing: String = "") -> Array:
	var s: StageZiklag = StageZiklag.new()
	_made.append(s)
	return [s, U.build(s, U.stage_def("3-9-ziklag", mode), mode, blessing)]


func _no_raiders(s: StageZiklag) -> void:
	for r in s.soldiers:
		r.state = ActorSoldier.State.GONE
		r.visible = false
	s._return_sec = 9999.0


func _layout(t: TestRunner) -> void:
	var n: StageZiklag = _make()[0]
	t.eq(n.families.size(), 6, "six families")
	t.eq(n.roped_count, 6, "each one is tied")
	t.eq(n.soldiers.size(), 5, "Normal: five raiders")
	t.eq((_make(RunModel.Mode.SHEPHERD)[0] as StageZiklag).soldiers.size(), 4, "Shepherd: four raiders")
	t.eq((_make(RunModel.Mode.LAMB)[0] as StageZiklag).soldiers.size(), 0, "Lamb: no raiders")
	for a in n.families:
		t.truthy(StagePlayBase.FIELD.has_point(a.position), "a family lies inside the field")
		t.truthy(a.position.distance_to(StageZiklag.SAFE) > 500.0, "a family sits well away from David's men")
		for b in n.families:
			t.truthy(a == b or a.position.distance_to(b.position) > 250.0, "families sit apart")


func _lead_home(t: TestRunner) -> void:
	var pair: Array = _make(RunModel.Mode.LAMB)
	var s: StageZiklag = pair[0]
	s.begin()
	s.on_action_tap()
	t.eq(s.freed, 0, "OK with no family close frees nobody")
	for i in [0, 2]:
		s.david.position = s.families[i].position + Vector2(-60, 0)
		s.on_action_tap()
	t.eq(s.freed, 2, "OK beside a family unties it")
	t.falsy(s.ropes[0].visible, "the rope is gone")
	t.eq(s.following, [s.families[0], s.families[2]], "the families line up behind David")
	t.eq(pair[1]["added"], [], "nobody counts as safe yet")
	s.david.position = Vector2(800, 600)
	U.run_for(s, 4.0)
	t.truthy(s.families[0].position.distance_to(s.david.position) < 130.0, "the first walks right behind him")
	t.truthy(s.families[2].position.distance_to(s.families[0].position) < 130.0, "the second behind the first")
	s.david.position = StageZiklag.SAFE
	U.run_for(s, 4.0)
	t.eq(s.rescued, 2, "both are safe with David's men")
	t.eq(pair[1]["added"], [1, 1], "each adds a follower")
	t.eq(pair[1]["won"], 0, "four families are still out there")
	for i in 6:
		s.free_family(i)
	U.run_for(s, 12.0)
	t.eq(pair[1]["won"], 1, "every family safe: won")
	t.eq((pair[1]["ids"] as Array).slice(-2), [&"c3-9-end", &"c3-9-card-complete"], "the end line and the chapter card")


func _scared(t: TestRunner) -> void:
	var pair: Array = _make()
	var s: StageZiklag = pair[0]
	s.begin()
	_no_raiders(s)
	s.free_family(2)
	s.david.position = Vector2(700, 560)
	U.run_for(s, 2.0)
	var f: ActorFamily = s.families[2]
	var r: ActorSoldier = s.soldiers[0]
	s._send(r, PackedVector2Array([f.position + Vector2(20, 0)]))
	s.tick(U.STEP)
	t.eq(s.scares, 1, "a raider who reaches a family frightens it")
	t.eq(s.following.size(), 0, "it leaves the line")
	t.truthy((pair[1]["ids"] as Array).has(&"c3-9-scared"), "the narrator says so")
	_no_raiders(s)
	s.david.position = Vector2(300, 900)
	U.run_for(s, 4.0)
	t.truthy(f.position.distance_to(f.home) < 5.0, "it runs back to where it sat")
	s.david.position = f.home + Vector2(-60, 0)
	s.tick(U.STEP)
	t.eq(s.following, [f], "David only has to fetch it: no untying again")
	t.eq(s.freed, 1, "it was freed once")


func _raiders(t: TestRunner) -> void:
	var pair: Array = _make()
	var s: StageZiklag = pair[0]
	s.begin()
	_no_raiders(s)
	s._return_sec = 6.0
	var r: ActorSoldier = s.soldiers[0]
	s._send(r, PackedVector2Array([s.david.position + Vector2(130, 0)]))
	s.on_action_tap()
	t.eq(s.driven_off, 0, "Normal: one jab only pushes a raider back")
	U.run_for(s, 0.7)
	r.position = s.david.position + Vector2(130, 0)
	s.on_action_tap()
	t.eq(s.driven_off, 1, "the second drives him off")
	t.eq(r.state, ActorSoldier.State.FLEE, "he runs")
	U.run_for(s, 14.0)
	t.truthy(r.visible, "he comes back while families are still tied")
	# He goes for the family behind David.
	var p2: Array = _make()
	var s2: StageZiklag = p2[0]
	s2.begin()
	_no_raiders(s2)
	s2.free_family(0)
	var r2: ActorSoldier = s2.soldiers[1]
	s2._send(r2, PackedVector2Array([Vector2(1700, 300), Vector2(1700, 500)]))
	s2.david.position = Vector2(500, 900)
	s2.tick(U.STEP)
	t.eq(r2.route.size(), 1, "a raider heads for a family in the line")
	# An idle David is attacked, but not in the first seconds.
	var p3: Array = _make()
	(p3[0] as StageZiklag).begin()
	U.run_for(p3[0], 5.0)
	t.truthy(int(p3[1]["hits"]) < 3, "David still stands after five idle seconds")


func _timer(t: TestRunner) -> void:
	var pair: Array = _make()
	var s: StageZiklag = pair[0]
	s.begin()
	t.eq(pair[1]["counters"][0], [&"time", 180], "Normal: the clock starts at 180")
	_no_raiders(s)
	U.run_for(s, 179.0)
	t.eq(pair[1]["failed"], 0, "still running at 179 s")
	U.run_for(s, 2.0)
	t.eq(pair[1]["reason"], &"timeout", "then the time is up")
	for mode in [RunModel.Mode.SHEPHERD, RunModel.Mode.LAMB]:
		var p: Array = _make(mode)
		(p[0] as StageZiklag).begin()
		U.run_for(p[0], 200.0)
		t.eq(p[1]["failed"], 0, "%s: no time limit" % RunModel.mode_key(mode))
		t.eq(p[1]["counters"][0], [&"time", -1], "%s: no clock" % RunModel.mode_key(mode))


func _ropes(t: TestRunner) -> void:
	for blessing in ["", "goliaths-sword"]:
		var s: StageZiklag = _make(RunModel.Mode.LAMB, blessing)[0]
		s.begin()
		s.david.position = s.families[0].position + Vector2(-300, 0)
		s.on_action_tap()
		t.eq(s.freed, 0 if blessing.is_empty() else 1, "a rope cut from range only with Goliath's Sword (%s)" % blessing)


func _blessings(t: TestRunner) -> void:
	var gaps: Array[float] = []
	for blessing in ["", "shepherds-staff"]:
		var s: StageZiklag = _make(RunModel.Mode.LAMB, blessing)[0]
		s.begin()
		s.david.position = Vector2(1000, 560)
		for i in 5:
			s.free_family(i)
		U.run_for(s, 12.0)
		gaps.append(s.families[4].position.distance_to(s.david.position))
	t.truthy(gaps[1] < gaps[0] * 0.85, "Shepherd's Staff keeps the line closer (%s)" % [gaps])
	var m: StageZiklag = _make(RunModel.Mode.NORMAL, "mighty-men")[0]
	m.begin()
	t.eq(m.companion_count(), 1, "Mighty Men: a companion walks with David")
	var c: StageZiklag = _make(RunModel.Mode.NORMAL, "song-of-courage")[0]
	c.begin()
	c._send(c.soldiers[0], PackedVector2Array([c.david.position + Vector2(200, 0)]))
	c.on_action_hold()
	t.eq(c.soldiers[0].state, ActorSoldier.State.DOWN, "Song of Courage: a raider near David sits down")


func _gating(t: TestRunner) -> void:
	var pair: Array = _make()
	var s: StageZiklag = pair[0]
	s.wait_for_lines = true
	s.begin()
	var p0: Vector2 = s.soldiers[0].position
	U.run_for(s, 10.0)
	t.eq(s.soldiers[0].position, p0, "the raiders wait while the entry lines are read")
	t.near(s.time_left, 180.0, "the clock too")
	s.on_lines_drained()
	U.run_for(s, 1.0)
	t.truthy(s.time_left < 180.0 and s.soldiers[0].position != p0, "then both start")


## A simple player wins in every mode with every Blessing.
func _played(t: TestRunner) -> void:
	for mode in U.modes() + [RunModel.Mode.HARD]:
		for blessing in U.blessings():
			var pair: Array = _make(mode, blessing)
			(pair[0] as StageZiklag).begin()
			var sec: float = Bot.play(pair[0], 170.0)
			var tag: String = U.tag(mode, blessing)
			t.eq(pair[1]["won"], 1, "%s: Ziklag is won (%.0f s)" % [tag, sec])
			t.eq((pair[1]["added"] as Array).size(), 6, "%s: a follower per family" % tag)
			if mode == RunModel.Mode.LAMB:
				t.eq(pair[1]["hits"], 0, "%s: nobody touches David" % tag)
