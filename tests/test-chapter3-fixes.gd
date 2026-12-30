extends RefCounted
## Chapter 3 fix round: Watchful Eyes in every Chapter 3 stage, food in 3.9, the 3.9 hearts-zero restart,
## the En-gedi prompt, the 3.3 OK glyph, the scatter signal through the host, the HUD pulse.

const U := preload("res://tests/ch3-camp-util.gd")
const S := preload("res://tests/ch3-stages-util.gd")

var _made: Array[Node] = []


func run(t: TestRunner) -> void:
	_watchful_ziklag(t)
	_watchful_sleepers(t)
	_watchful_spear(t)
	_food_in_ziklag(t)
	_gift_reaches_ziklag_in_the_flow(t)
	_ziklag_hearts_zero_restarts_the_stage(t)
	_en_gedi_prompt(t)
	_arrow_ok_glyph(t)
	_scatter_through_the_host(t)
	_hud_pulse(t)
	for n in _made:
		n.free()
	RunState.end_run()
	RunState.set_followers(0)


func _ziklag(mode: RunModel.Mode, blessing: String = "", rm: RunModel = null) -> Array:
	var s: StageZiklag = StageZiklag.new()
	_made.append(s)
	var rec: Dictionary = U.build(s, U.stage_def("3-9-ziklag", mode), mode, blessing, rm)
	return [s, rec]


func _run(s: StagePlayBase, seconds: float) -> void:
	var el: float = 0.0
	while el < seconds and not s.is_finished():
		s.tick(U.STEP)
		el += U.STEP


# --- Watchful Eyes (R3-1, D-3) ---

func _watchful_ziklag(t: TestRunner) -> void:
	var plain: StageZiklag = (_ziklag(RunModel.Mode.NORMAL))[0]
	var eyes: StageZiklag = (_ziklag(RunModel.Mode.NORMAL, "watchful-eyes"))[0]
	plain.begin()
	eyes.begin()
	var tele: float = float(eyes.get_feature(&"enemyTelegraphSec", 0.0))
	t.near(tele, 1.0, "Watchful Eyes carries a 1 s warning")
	# The same raider comes in sight: with the Blessing he needs a second longer before he turns on David.
	var took: Array[float] = []
	for s: StageZiklag in [plain, eyes]:
		var r: ActorSoldier = s.soldiers[0]
		for o in s.soldiers:
			o.state = ActorSoldier.State.GONE
			o.visible = false
		s._send(r, PackedVector2Array([s.david.position + Vector2(250, 0)]))
		var el: float = 0.0
		while not r.is_hunting() and el < 5.0:
			s.tick(U.STEP)
			el += U.STEP
		took.append(el)
	t.truthy(took[1] - took[0] > 0.8, "Watchful Eyes: a raider warns a second longer (%s)" % [took])
	# The rescue is won the same way with or without it.
	for blessing in ["", "watchful-eyes"]:
		var pair: Array = _ziklag(RunModel.Mode.LAMB, blessing)
		var s2: StageZiklag = pair[0]
		s2.begin()
		s2.david.position = StageZiklag.SAFE
		for i in s2.families.size():
			s2.free_family(i)
		_run(s2, 10.0)
		t.eq(pair[1]["won"], 1, "Ziklag is won (%s)" % blessing)


func _watchful_sleepers(t: TestRunner) -> void:
	var out: Array = []
	for blessing in ["", "watchful-eyes"]:
		var s: StageStealth = StageStealth.new()
		_made.append(s)
		var rec: Dictionary = S.build(s, S.camp_dict(0), RunModel.Mode.NORMAL, blessing)
		s.begin()
		var sl: ActorSleeper = s.sleepers[0]
		# On the path, a few steps toward the sleeper: inside his wake radius but never off the path.
		var spot: Vector2 = s.path_points[0]
		var best: float = INF
		for i in s.path_points.size() - 1:
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(sl.position, s.path_points[i], s.path_points[i + 1])
			if q.distance_to(sl.position) < best:
				best = q.distance_to(sl.position)
				spot = q
		spot += (sl.position - spot).normalized() * 15.0
		t.truthy(s.path_distance(spot) <= s.path_half and spot.distance_to(sl.position) < 130.0, "the test spot is on the path and inside the wake radius")
		var secs: float = 0.0
		var glowed: bool = false
		while s.sleepers_woken == 0 and secs < 8.0:
			s.david.position = spot
			s.tick(U.STEP)
			secs += U.STEP
			glowed = glowed or sl.glow
		out.append([snappedf(secs, 0.1), glowed])
		t.eq(s.sleepers_woken, 1, "the soldier wakes after the notice time (%s)" % blessing)
		t.eq(rec["failed"], 0, "waking a soldier is never a failure (%s)" % blessing)
		t.eq(s.pushbacks, 1, "...it sends David back to the start (%s)" % blessing)
	t.eq(out[0][1], false, "no glow without the Blessing")
	t.eq(out[1][1], true, "Watchful Eyes: the soldier glows before he can notice David")
	t.truthy(absf((float(out[1][0]) - float(out[0][0])) - 1.0) < 0.15, "...and the warning adds one second before he can notice (%s vs %s)" % [out[0][0], out[1][0]])


func _watchful_spear(t: TestRunner) -> void:
	var glow: Array = []
	for blessing in ["", "watchful-eyes"]:
		var s: StageRhythm = StageRhythm.new()
		_made.append(s)
		U.build(s, U.stage_def("3-2-spear", RunModel.Mode.NORMAL), RunModel.Mode.NORMAL, blessing)
		s.begin()
		var ticks: int = 0
		var el: float = 0.0
		while el < 40.0 and s.spear_phase != StageRhythm.Spear.FLY:
			s.tick(U.STEP)
			el += U.STEP
			if s.spear_phase == StageRhythm.Spear.GLOW:
				ticks += 1
		glow.append(float(ticks) * U.STEP)
	t.truthy(absf((glow[1] - glow[0]) - 1.0) < 0.25, "Watchful Eyes: the spear lane glows one second longer (%s vs %s)" % [glow[0], glow[1]])


# --- Food (R3-2, D-4) ---

func _food_in_ziklag(t: TestRunner) -> void:
	var none_rm: RunModel = RunModel.new()
	none_rm.hearts = 1
	var none: Array = _ziklag(RunModel.Mode.NORMAL, "", none_rm)
	(none[0] as StageZiklag).begin()
	t.eq(none[1]["heals"], [], "no food, no heal")
	t.falsy((none[1]["counters"] as Array).has([&"food", 3]), "...and no food counter")
	var rm: RunModel = RunModel.new()
	rm.hearts = 1
	var gift: Array = _ziklag(RunModel.Mode.NORMAL, "gift-of-abigail", rm)
	var s: StageZiklag = gift[0]
	s.begin()
	t.eq(s.food, 3, "Gift of Abigail: the stage starts with 3 food")
	t.eq(gift[1]["heals"], [2], "...food heals the two missing hearts")
	t.truthy((gift[1]["counters"] as Array).has([&"food", 3]), "...and the HUD gets the food counter")
	# The scripted grant (3.7) is consumed once by whichever stage starts next.
	var rm2: RunModel = RunModel.new()
	rm2.hearts = 2
	rm2.next_stage_food = 2
	var granted: Array = _ziklag(RunModel.Mode.NORMAL, "", rm2)
	(granted[0] as StageZiklag).begin()
	t.eq(granted[1]["heals"], [1], "a scripted grant heals what is missing")
	t.eq(rm2.next_stage_food, 0, "...and is used up")
	# The camp days and 3.8 show the counter too.
	var camp_rm: RunModel = RunModel.new()
	var camp: StageSurvivalCamp = StageSurvivalCamp.new()
	_made.append(camp)
	var crec: Dictionary = U.build(camp, U.stage_def("3-5-day-1", RunModel.Mode.NORMAL), RunModel.Mode.NORMAL, "gift-of-abigail", camp_rm)
	camp.begin()
	t.truthy((crec["counters"] as Array).has([&"food", 3]), "3.5 days show the food counter")
	var sd: StageStealth = StageStealth.new()
	_made.append(sd)
	var srm: RunModel = RunModel.new()
	srm.hearts = 2
	srm.next_stage_food = 3
	var srec: Dictionary = U.build(sd, U.stage_def("3-8-camp", RunModel.Mode.NORMAL), RunModel.Mode.NORMAL, "", srm)
	sd.begin()
	t.truthy((srec["counters"] as Array).has([&"food", 3]), "3.8 shows the food counter")
	t.eq(srec["heals"], [1], "3.8 food heals the missing heart")


## The card is offered after 3.8 and the very next stage (3.9) uses its food.
func _gift_reaches_ziklag_in_the_flow(t: TestRunner) -> void:
	var rs: Node = U.new_run_state()
	rs.call("start_chapter", 3, RunModel.Mode.NORMAL)
	U.go_to(rs, "3-8-camp")
	var ids: Array = []
	for c in rs.call("available_blessings"):
		ids.append(str((c as Dictionary).get("id", "")))
	t.truthy(ids.has("gift-of-abigail"), "Gift of Abigail is offerable once 3.7 is cleared")
	rs.call("advance")
	t.truthy(rs.get("awaiting_blessing"), "a Blessing is offered after 3.8")
	rs.call("add_blessing", &"gift-of-abigail")
	t.eq(U.cur(rs), "3-9-ziklag", "3.9 follows")
	var model: RunModel = rs.get("model")
	model.hearts = 1
	var s: StageZiklag = StageZiklag.new()
	_made.append(s)
	var heals: Array = []
	s.heal_requested.connect(func(n: int) -> void: heals.append(n))
	s.setup(rs.get("current_stage"), model, rs.get("mods"))
	s.begin()
	t.eq(heals, [2], "the Gift's food is eaten at the start of 3.9")
	t.eq(s.food, 3, "...3 food in all")
	rs.free()


# --- 3.9 hearts-zero (R3-3, D-2) ---

func _ziklag_hearts_zero_restarts_the_stage(t: TestRunner) -> void:
	var d: StageDef = U.stage_def("3-9-ziklag", RunModel.Mode.NORMAL)
	t.eq(d.on_lose_for(&"hearts-zero")["target"], "restart-stage", "3.9 hearts-zero restarts the stage")
	t.eq(d.on_lose_for(&"hearts-zero")["message"], "pool:david-falls", "...with the David-falls message")
	t.eq(d.on_lose_for(&"timeout")["target"], "restart-stage", "the timeout still restarts the stage")
	var rs: Node = U.new_run_state()
	rs.call("start_chapter", 3, RunModel.Mode.NORMAL)
	U.go_to(rs, "3-8-camp")
	var model: RunModel = rs.get("model")
	rs.call("set_followers", 400)
	model.hearts = 1
	U.go_to(rs, "3-9-ziklag")
	t.eq(U.cur(rs), "3-9-ziklag", "in 3.9")
	var entered_hearts: int = model.hearts
	rs.call("add_followers", 3)
	t.eq(rs.call("fail_stage", &"hearts-zero"), &"restart-stage", "out of hearts: the stage restarts")
	t.eq(U.cur(rs), "3-9-ziklag", "...3.9 again, not the chapter start")
	t.eq(model.followers, 400, "...with the 400 men David entered with")
	t.truthy(model.hearts >= entered_hearts and model.hearts == model.hearts_max, "...and hearts back to full (entered with %d)" % entered_hearts)
	t.eq(model.cleared_stages.has(&"3-7-abigail"), true, "the earlier stages stay cleared")
	# Through apply_hit: three touches in Normal.
	for i in 3:
		rs.call("apply_hit", 1)
	t.eq(U.cur(rs), "3-9-ziklag", "three raider touches replay 3.9, not the chapter")
	# Shepherd and Lamb never fall.
	rs.free()
	for mode in [RunModel.Mode.SHEPHERD, RunModel.Mode.LAMB]:
		var rs2: Node = U.new_run_state()
		rs2.call("start_chapter", 3, mode)
		U.go_to(rs2, "3-9-ziklag")
		t.eq(rs2.call("fail_stage", &"hearts-zero"), &"ignored", "%s: 3.9 hearts-zero is ignored" % RunModel.mode_key(mode))
		rs2.free()


# --- En-gedi and the 3.3 arrow (D-1) ---

func _en_gedi_prompt(t: TestRunner) -> void:
	for id in ["c3-6-prompt-cut", "c3-8-prompt-take", "c3-choice-strike", "c3-choice-tut"]:
		t.eq(LineBook.line(StringName(id)).get("speaker"), "ui", "%s is a ui line" % id)
	for mode in U.modes():
		var key: String = RunModel.mode_key(mode)
		for pick in 2:
			var s: StageStealth = StageStealth.new()
			_made.append(s)
			var rm: RunModel = RunModel.new()
			var rec: Dictionary = U.build(s, U.stage_def("3-6-en-gedi", mode), mode, "", rm)
			s.begin()
			s.tick(U.STEP)
			t.falsy(s.choosing(), "%s: no question far from Saul" % key)
			s.on_action_tap()
			t.eq(s.saul.reach_glow, 1.0, "%s: OK out of reach flashes the reach ring" % key)
			t.eq(int(rec["won"]), 0, "%s: ...and does not end the stage" % key)
			# Behind Saul, inside the reach, out of his sight, with the right arrow still held down.
			var at: Vector2 = s.saul.position + Vector2(80.0, 0.0)
			s.david.position = at
			s.input_dir = Vector2.RIGHT
			s.tick(U.STEP)
			at = s.david.position
			t.truthy(s.choosing(), "%s: within reach David is asked what he does" % key)
			s.tick(U.STEP)
			var lamb: bool = mode == RunModel.Mode.LAMB
			t.eq(s.choice.selected, 0 if lamb else -1, "%s: a held arrow picks nothing" % key)
			t.eq(s.david.position, at, "%s: David stands still meanwhile" % key)
			if not lamb:
				s.on_action_tap()
				t.truthy(s.choice.is_open, "%s: OK with nothing picked does nothing" % key)
			s.input_dir = Vector2.ZERO
			s.tick(U.STEP)
			s.input_dir = Vector2.LEFT if pick == 0 else Vector2.RIGHT
			s.tick(U.STEP)
			s.input_dir = Vector2.ZERO
			t.eq(s.choice.selected, pick, "%s: a fresh press picks" % key)
			s.on_action_tap()
			if pick == 0:
				t.eq(int(rec["won"]), 1, "%s: cutting the robe wins" % key)
				t.truthy(s.robe_cut, "%s: the corner is gone" % key)
				continue
			for i in 10:
				s.tick(U.STEP)
			var fails: bool = mode == RunModel.Mode.NORMAL or mode == RunModel.Mode.HARD
			t.eq(int(rec["won"]), 0, "%s: striking Saul never wins" % key)
			t.eq(int(rec["failed"]), 1 if fails else 0, "%s: striking Saul fails where failing is allowed" % key)
			t.eq(int(rec["spared"]) if rec.has("spared") else 0, 0, "%s: ...and does not count as sparing him" % key)
			if not fails:
				t.truthy(s.david.position.distance_to(s.saul.position) > 400.0, "%s: David is back at the start" % key)
				t.truthy((rec["ids"] as Array).has(&"c3-choice-struck"), "%s: ...and hears why" % key)


func _arrow_ok_glyph(t: TestRunner) -> void:
	var s: StageCutscene = StageCutscene.new()
	_made.append(s)
	U.build(s, U.stage_def("3-3-arrows", RunModel.Mode.NORMAL), RunModel.Mode.NORMAL)
	s.begin()
	t.falsy(s.ok_glyph_shown(), "no OK shape at the start")
	var el: float = 0.0
	while el < 120.0 and s.waiting != StageCutscene.Wait.OK:
		s.tick(U.STEP)
		if s.waiting == StageCutscene.Wait.LINE:
			s.on_action_tap()
		if s.waiting == StageCutscene.Wait.WATCH:
			t.falsy(s.ok_glyph_shown(), "no OK shape while the arrow flies")
		el += U.STEP
	t.eq(s.waiting, StageCutscene.Wait.OK, "the scene waits for OK")
	t.truthy(s.ok_glyph_shown(), "the OK shape shows when OK is available")
	s.on_action_tap()
	t.falsy(s.ok_glyph_shown(), "...and goes once OK is pressed")


# --- Scatter through the host, HUD ---

func _scatter_through_the_host(t: TestRunner) -> void:
	RunState.start_chapter(3, RunModel.Mode.NORMAL)
	U.go_to(RunState, "3-5-day-3")
	RunState.set_followers(300)
	var host: StageHost = StageHost.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(host)
	host.load_stage(RunState.current_stage)
	var s: StageSurvivalCamp = host._stage as StageSurvivalCamp
	var start: int = RunState.model.followers
	s._scatter(s.soldiers[0])
	t.eq(RunState.model.followers, start - int(round(float(start) * 0.15)), "followers_scattered reaches RunState through the host")
	host.clear_stage()
	host.free()
	Engine.time_scale = 1.0


func _hud_pulse(t: TestRunner) -> void:
	var hud: Hud = Hud.new()
	_made.append(hud)
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	hud._on_hearts(1, 3)
	hud._on_hearts(2, 3)
	t.eq(hud._hearts[1].pivot_offset, Vector2(28.0, 28.0), "a heart gained pulses (the new heart pops)")
	t.eq(hud._hearts[0].pivot_offset, Vector2.ZERO, "...the others do not")
	hud._on_hearts(1, 3)
	t.eq(hud._hearts[1].filled, false, "losing a heart just empties it")
