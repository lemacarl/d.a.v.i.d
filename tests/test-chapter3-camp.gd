extends RefCounted
## Stage 3.5, the cave of Adullam: food and water, the people in trouble, the soldiers who search for
## David and attack him, the spear, the last day's waves, and what each mode changes.

const U := preload("res://tests/ch3-camp-util.gd")
const OPEN: Vector2 = Vector2(1240, 540)

var _made: Array[Node] = []


func run(t: TestRunner) -> void:
	_data(t)
	_gather(t)
	_welcome(t)
	_seen_means_attacked(t)
	_hiding(t)
	_spear(t)
	_frightened_groups(t)
	_guard(t)
	_scatter(t)
	_hidden_in_the_rock(t)
	_modes(t)
	_bounded_nodes(t)
	for n in _made:
		n.free()


func _make(day: int, mode: RunModel.Mode = RunModel.Mode.NORMAL, blessing: String = "", followers: int = 0) -> Array:
	var s: StageSurvivalCamp = StageSurvivalCamp.new()
	_made.append(s)
	var rm: RunModel = RunModel.new()
	rm.followers = followers
	var rec: Dictionary = U.build(s, U.stage_def("3-5-day-%d" % day, mode), mode, blessing, rm)
	s.begin()
	return [s, rec]


## One soldier standing guard next to David; the others are off the field.
func _one_soldier(s: StageSurvivalCamp, at: Vector2, david_at: Vector2) -> ActorSoldier:
	for g in s.soldiers:
		g.state = ActorSoldier.State.GONE
		g.visible = false
	var one: ActorSoldier = s.soldiers[0]
	one.visible = true
	one.state = ActorSoldier.State.PATROL
	one.start_route(PackedVector2Array([at]))
	s.david.position = david_at
	return one


func _data(t: TestRunner) -> void:
	var jobs: Array = []
	for n in [1, 2, 3]:
		var d: StageDef = U.stage_def("3-5-day-%d" % n, RunModel.Mode.NORMAL)
		t.eq(StageHost._scene_key(d), "survival-camp", "day %d uses the survival-camp scene" % n)
		jobs.append(d.param_string("task"))
		for key in (["goalLine", "alarmLine"] if n < 3 else ["goalLine"]):
			var line: Dictionary = LineBook.line(StringName(d.param_string(key)))
			t.eq(line.get("speaker"), "ui", "day %d: %s is a prompt" % [n, key])
			t.truthy(not str(line.get("text", "")).is_empty(), "day %d: %s has words" % [n, key])
	t.eq(jobs, ["gather", "welcome", "guard"], "each day has its own job")
	t.eq(U.stage_def("3-5-day-3", RunModel.Mode.NORMAL).param_int("menAtDayEnd"), 400, "day 3 ends with 400 men")


func _gather(t: TestRunner) -> void:
	var pair: Array = _make(1)
	var s: StageSurvivalCamp = pair[0]
	var rec: Dictionary = pair[1]
	t.truthy((rec["ids"] as Array).has(&"c3-5-tut-gather"), "the prompt names the job at the start")
	t.eq(s.david.costume, &"fugitive", "David is dressed as a fugitive")
	t.truthy(s.david.has_spear(), "...and carries a spear")
	t.truthy(s._marker.visible, "the gold arrow shows")
	t.truthy(s._marker.position.distance_to(s._spots[s._nearest_spot()]) < 100.0, "...over the nearest food or water")
	for g in s.soldiers:
		g.state = ActorSoldier.State.GONE
	s.david.position = s._spots[0]
	s.tick(U.STEP)
	t.eq(s.carried, [&"food"] as Array[StringName], "walking onto food picks it up")
	t.eq(s.done, 0, "it does not count yet")
	s.david.position = s._spots[3]
	s.tick(U.STEP)
	t.eq(s.carried.size(), 2, "he can carry water too")
	t.truthy(s._marker.position.distance_to(StageSurvivalCamp.MOUTH) < 100.0, "with full hands the arrow points at the cave")
	s.david.position = s._spots[1]
	s.tick(U.STEP)
	t.eq(s.carried.size(), 2, "his hands are full")
	s.david.position = StageSurvivalCamp.MOUTH
	s.tick(U.STEP)
	t.eq(s.done, 2, "both are brought home")
	t.eq(s.carried.size(), 0, "his hands are free again")
	t.eq(s.men, 45, "more men have come (2 of 6 steps to 135)")
	U.play_camp(s)
	t.eq(int(rec["won"]), 1, "bringing everything home wins the day")
	t.eq(s.men, 135, "day 1 ends with 135 men")
	t.eq(U.story(rec["ids"]), [&"c3-5-narr-cave", &"c3-5-follower", &"c3-5-david-come"], "the day's story lines")


func _welcome(t: TestRunner) -> void:
	var pair: Array = _make(2, RunModel.Mode.NORMAL, "", 135)
	var s: StageSurvivalCamp = pair[0]
	for g in s.soldiers:
		g.state = ActorSoldier.State.GONE
	s.david.position = StageSurvivalCamp.GROUPS[0]
	s.tick(U.STEP)
	t.eq(s.following.size(), 1, "walking up to people makes them follow")
	t.truthy((pair[1]["ids"] as Array).has(&"c3-5-follower"), "...and they ask to come along")
	var el: float = 0.0
	while el < 15.0 and s.done == 0:
		s.input_dir = s.david.position.direction_to(StageSurvivalCamp.MOUTH)
		s.tick(U.STEP)
		el += U.STEP
	t.eq(s.done, 1, "they walk behind David into the cave")
	t.eq(s.men, 162, "one of five groups on the way from 135 to 270")
	# David stands a step short of the cave mouth: the people still go in.
	s.david.position = StageSurvivalCamp.GROUPS[1]
	s.tick(U.STEP)
	s.input_dir = Vector2.ZERO
	s.david.position = StageSurvivalCamp.MOUTH + Vector2(35, 0)
	U.run_for(s, 6.0)
	t.eq(s.done, 2, "people who follow go in while David stands at the mouth")
	U.play_camp(s)
	t.eq(int(pair[1]["won"]), 1, "bringing every group home wins the day")
	t.eq(s.men, 270, "day 2 ends with 270 men")


func _seen_means_attacked(t: TestRunner) -> void:
	var pair: Array = _make(1)
	var s: StageSurvivalCamp = pair[0]
	var g: ActorSoldier = _one_soldier(s, OPEN + Vector2(190, 0), OPEN)
	var from: float = g.position.distance_to(OPEN)
	var music: Array = []
	s.music_requested.connect(func(cue: StringName) -> void: music.append(cue))
	U.run_for(s, 1.2)
	t.eq(s.alarms, 1, "a soldier who sees David raises the alarm")
	t.truthy((pair[1]["ids"] as Array).has(&"c3-5-tut-alarm"), "...and the prompt says what to do")
	t.truthy(g.position.distance_to(OPEN) < from, "he runs at David")
	U.run_for(s, 1.5)
	t.eq(int(pair[1]["hits"]), 1, "his spear costs a heart")
	t.truthy(s.david.position != OPEN, "...and pushes David back")
	U.run_for(s, 12.0)
	t.eq(music[0], &"music-chase", "the chase music plays")
	t.truthy(int(pair[1]["hits"]) >= 3, "standing still, David is struck again and again")
	var d: StageDef = U.stage_def("3-5-day-1", RunModel.Mode.NORMAL)
	t.eq(d.on_lose_for(&"hearts-zero")["target"], "restart-stage", "out of hearts replays the day, not the chapter")


func _hiding(t: TestRunner) -> void:
	var pair: Array = _make(1)
	var s: StageSurvivalCamp = pair[0]
	var brush: Vector2 = StageSurvivalCamp.BRUSHES[0]
	var g: ActorSoldier = _one_soldier(s, brush + Vector2(170, 0), brush + Vector2(20, 0))
	t.truthy(s.david_hidden(), "David by a bush is hidden")
	U.run_for(s, 5.0)
	t.eq(s.alarms, 0, "a hidden David is not seen")
	s.david.position = StageSurvivalCamp.CAVE_CENTER
	t.truthy(s.david_hidden(), "the cave hides him too")
	s.david.position = OPEN
	t.falsy(s.david_hidden(), "in the open he is not hidden")
	# Chased, he hides: the soldier gives up and goes back.
	g.raise_alarm()
	s.david.position = brush
	U.run_for(s, 1.0)
	t.falsy(g.is_hunting(), "the soldier loses David in the bushes")
	U.run_for(s, 4.0)
	t.eq(int(pair[1]["hits"]), 0, "nobody was hurt")


func _spear(t: TestRunner) -> void:
	var pair: Array = _make(1)
	var s: StageSurvivalCamp = pair[0]
	var g: ActorSoldier = _one_soldier(s, OPEN + Vector2(500, 0), OPEN)
	s.on_action_tap()
	t.eq(s.spear_hits_landed, 0, "a jab at nobody hits nobody")
	U.run_for(s, 1.0)
	g.position = OPEN + Vector2(120, 0)
	s.on_action_tap()
	t.eq(s.spear_hits_landed, 1, "OK jabs the soldier in reach")
	t.eq(g.state, ActorSoldier.State.DOWN, "he sits down, dizzy")
	for st in s._stones:
		t.falsy(st.active, "no stone flies")
	U.run_for(s, 2.0)
	t.eq(int(pair[1]["hits"]), 0, "a dizzy soldier hurts nobody")
	s.david.position = StageSurvivalCamp.CAVE_CENTER
	U.run_for(s, BalanceData.feel("soldierDizzySec"))
	t.truthy(g.can_be_hit(), "he gets up again")


func _frightened_groups(t: TestRunner) -> void:
	var s: StageSurvivalCamp = _make(2)[0]
	_one_soldier(s, Vector2(1700, 540), StageSurvivalCamp.GROUPS[0])
	s.tick(U.STEP)
	t.eq(s.following.size(), 1, "a group follows")
	s.soldiers[0].position = s.following[0].position + Vector2(60, 0)
	s.tick(U.STEP)
	t.eq(s.following.size(), 0, "a soldier close by scares them back")
	t.truthy(s._groups[0].active, "...and David can fetch them again")


func _guard(t: TestRunner) -> void:
	var pair: Array = _make(3, RunModel.Mode.NORMAL, "", 270)
	var s: StageSurvivalCamp = pair[0]
	t.eq(s.goal, 8, "eight soldiers in three waves (2, 3, 3)")
	U.run_for(s, 0.5)
	t.eq(s.wave, 1, "the first wave comes")
	t.eq(s._spear_enemies().size(), 2, "...two soldiers")
	var g: ActorSoldier = s.soldiers[0]
	s.david.position = g.position + Vector2(-120, 0)
	s.on_action_tap()
	t.eq(s.driven_off, 0, "one jab pushes him back")
	U.run_for(s, 0.6)
	s.david.position = g.position + Vector2(-120, 0)
	s.on_action_tap()
	t.eq(s.driven_off, 1, "the second drives him off")
	t.eq(g.state, ActorSoldier.State.FLEE, "...he runs away")
	U.play_camp(s)
	t.eq(int(pair[1]["won"]), 1, "driving every soldier off wins the day")
	t.eq(s.wave, 3, "there were three waves")
	t.eq(s.men, 400, "day 3 ends with 400 men")
	t.eq((U.story(pair[1]["ids"]) as Array).back(), &"c3-5-day3-end", "the narrator closes the day")


func _scatter(t: TestRunner) -> void:
	var pair: Array = _make(3, RunModel.Mode.NORMAL, "", 300)
	var s: StageSurvivalCamp = pair[0]
	s.david.position = Vector2(1700, 980)
	var el: float = 0.0
	while el < 40.0 and s.scatters == 0:
		s.tick(U.STEP)
		el += U.STEP
	t.truthy(s.scatters > 0, "a soldier nobody stops reaches the cave (%.0f s)" % el)
	t.eq((pair[1]["scattered"] as Array)[0], 45, "15% of the 300 men scatter")
	t.eq((pair[1]["run"] as RunModel).followers, s.men, "the run's followers follow")
	t.eq(s.driven_off, 0, "he does not count as driven off")
	s.david.position = StageSurvivalCamp.MOUTH
	U.play_camp(s, 300.0)
	t.eq(int(pair[1]["won"]), 1, "the day can still be won")
	t.eq(s.men, 400, "...with 400 men")


func _hidden_in_the_rock(t: TestRunner) -> void:
	var secs: Array = []
	for blessing in ["", "hidden-in-the-rock", "watchful-eyes"]:
		var s: StageSurvivalCamp = _make(1, RunModel.Mode.NORMAL, blessing)[0]
		_one_soldier(s, OPEN + Vector2(190, 0), OPEN)
		var el: float = 0.0
		while el < 10.0 and s.alarms == 0:
			s.tick(0.05)
			el += 0.05
		secs.append(el)
	var notice: float = U.stage_def("3-5-day-1", RunModel.Mode.NORMAL).param_float("noticeSec")
	t.truthy(absf(secs[1] - secs[0] - notice * 0.5) < 0.15, "Hidden in the Rock: half as long again before he is noticed %s" % str(secs))
	t.truthy(absf(secs[2] - secs[0] - 1.0) < 0.15, "Watchful Eyes: one second more warning %s" % str(secs))


func _modes(t: TestRunner) -> void:
	for day in [1, 2, 3]:
		var lamb: Array = _make(day, RunModel.Mode.LAMB)
		t.eq((lamb[0] as StageSurvivalCamp).soldiers.size(), 0, "Lamb: no soldiers on day %d" % day)
		U.play_camp(lamb[0])
		t.eq(int(lamb[1]["won"]), 1, "Lamb: day %d is won" % day)
		t.eq(int(lamb[1]["hits"]), 0, "Lamb: nobody is hurt")
	t.eq((_make(3, RunModel.Mode.LAMB)[0] as StageSurvivalCamp).task, StageSurvivalCamp.Task.WELCOME, "Lamb: day 3 is about people, not soldiers")
	var sh: StageDef = U.stage_def("3-5-day-1", RunModel.Mode.SHEPHERD)
	var nm: StageDef = U.stage_def("3-5-day-1", RunModel.Mode.NORMAL)
	t.truthy(sh.param_float("noticeSec") > nm.param_float("noticeSec"), "Shepherd: soldiers take longer to notice")
	t.eq(U.stage_def("3-5-day-3", RunModel.Mode.SHEPHERD).param_int("courage"), 1, "Shepherd: one jab drives a soldier off")


func _bounded_nodes(t: TestRunner) -> void:
	for day in [1, 2, 3]:
		var s: StageSurvivalCamp = _make(day)[0]
		var before: int = s.world.get_child_count()
		U.play_camp(s)
		t.eq(s.world.get_child_count(), before, "day %d: no node is created while it plays" % day)
