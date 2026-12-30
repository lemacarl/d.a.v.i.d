extends RefCounted
## Scene polish, review fixes: OK during intro lines, pressing OK in Samuel's line-up, David held still
## in the hiding game, the well's line said once, the camp clock waiting for the prompt, the lion's ring
## cleared when it flees, and the harp's first shadow note after the tip.

const P := preload("res://tests/polish-util.gd")

var _made: Array[Node] = []


func run(t: TestRunner) -> void:
	_rephaim_intro_presses(t)
	_samuel_ok_only(t)
	_hide_holds_david(t)
	_well_line_once(t)
	_camp_clock_waits(t)
	_harp_first_shadow(t)
	for n in _made:
		n.free()


func _rephaim_intro_presses(t: TestRunner) -> void:
	var s: StagePatience = StagePatience.new()
	_made.append(s)
	var rec: Dictionary = P.build(s, 4, "4-4-rephaim")
	s.wait_for_lines = true
	s.begin()
	for i in 6:
		s.on_action_tap()
		P.run_for(s, 2.0)
	t.eq(rec["failed"], 0, "OK while the intro lines show is not a false start")
	t.eq(s.false_starts, 0, "...and is not counted")
	s.on_lines_drained()
	P.run_for(s, 0.5)
	if s.phase != StagePatience.Phase.RUSTLE:
		s.on_action_tap()
		t.eq(s.false_starts, 1, "after the lines, an early OK is a false start")


## A player who only presses OK still goes through all seven sons.
func _samuel_ok_only(t: TestRunner) -> void:
	var s: StageCutscene = StageCutscene.new()
	_made.append(s)
	var rec: Dictionary = P.build(s, 1, "1-5-samuel")
	s.begin()
	var g: float = 0.0
	while g < 60.0 and not s.choosing():
		s.tick(P.STEP)
		if s.waiting == StageCutscene.Wait.LINE:
			s.on_action_tap()
		g += P.STEP
	g = 0.0
	while g < 40.0 and s.choosing():
		s.on_action_tap()
		P.run_for(s, 2.0)
		g += 2.0
	t.falsy(s.choosing(), "OK every two seconds finishes the line-up well before the idle helper would")
	t.truthy((rec["ids"] as Array).has(&"c1-5-not-chosen"), "Samuel asks about the sons in turn")


func _hide_holds_david(t: TestRunner) -> void:
	var s: StageCutscene = StageCutscene.new()
	_made.append(s)
	P.build(s, 3, "3-3-arrows")
	s.begin()
	var g: float = 0.0
	while g < 60.0 and not s.hiding():
		s.tick(P.STEP)
		if s.waiting == StageCutscene.Wait.LINE:
			s.on_action_tap()
		g += P.STEP
	t.truthy(s.hiding(), "the hiding game starts")
	var at: Vector2 = s.david.position
	s.input_dir = Vector2.UP
	P.run_for(s, 1.0)
	t.eq(s.david.position, at, "holding up does not walk David out from behind the stone")
	s.input_dir = Vector2.ZERO
	s.tick(P.STEP)
	s.input_dir = Vector2.LEFT
	s.tick(P.STEP)
	P.run_for(s, 1.0)
	s.input_dir = Vector2.ZERO
	t.eq(s.hide_side, -1, "left moves him to the other side of the stone")
	t.eq(s.david.position.x, StageCutscene.HIDE_STONE_X - StageCutscene.HIDE_SIDE_DX, "...and he stays there")
	var g2: float = 0.0
	while g2 < 120.0 and s.waiting != StageCutscene.Wait.OK:
		var want: int = -1 if s.runner_x() > StageCutscene.HIDE_STONE_X else 1
		if want != s.hide_side:
			s.hide_move(want)
		s.tick(P.STEP)
		g2 += P.STEP
	t.eq(s.waiting, StageCutscene.Wait.OK, "after the last arrow: OK to come out")
	var held: Vector2 = s.david.position
	s.input_dir = Vector2.RIGHT
	P.run_for(s, 1.0)
	s.input_dir = Vector2.ZERO
	t.eq(s.david.position, held, "David waits behind the stone until OK")


func _well_line_once(t: TestRunner) -> void:
	var s: StageStealth = StageStealth.new()
	_made.append(s)
	var rec: Dictionary = P.build(s, 4, "4-4-well")
	s.begin()
	for round in 3:
		for it in s.items:
			it.taken = false
		s.items_taken = 0
		s.david.position = s.items[0].position
		s._take_items()
	var said: int = (rec["ids"] as Array).count(&"c4-4w-got-it")
	t.eq(said, 1, "retaking the jug does not repeat the line")
	t.eq((rec["grants"] as Array).size() + (rec["heals"] as Array).size(), 0, "no 'spared' reward where nobody sleeps under a spear")


func _camp_clock_waits(t: TestRunner) -> void:
	var s: StageSearch = StageSearch.new()
	_made.append(s)
	P.build(s, 2, "2-2-camp")
	s.wait_for_lines = true
	s.begin()
	var start: float = s.time_left
	P.run_for(s, 5.0)
	t.eq(s.time_left, start, "the clock waits while the prompt is read")
	s.on_lines_drained()
	P.run_for(s, 1.0)
	t.truthy(s.time_left < start, "then it runs")
	# Talking without the queue ever going quiet still starts the clock (fallback hold).
	var s2: StageSearch = StageSearch.new()
	_made.append(s2)
	P.build(s2, 2, "2-2-camp")
	s2.wait_for_lines = true
	s2.begin()
	P.run_for(s2, StageSearch.CLOCK_HOLD_MAX_SEC + 2.0)
	t.truthy(s2.time_left < start, "the clock never waits more than its hold")


func _harp_first_shadow(t: TestRunner) -> void:
	var s: StageRhythm = StageRhythm.new()
	_made.append(s)
	var d: StageDef = P.stage_def(1, "1-6-harp")
	t.truthy(d.param_int("shadowFrom", 0) >= 10, "the harp's first shadow note comes after the tip")
	P.build(s, 1, "1-6-harp")
	s.strings_max = 0
	s.begin()
	var g: float = 0.0
	var first: int = -1
	while g < 40.0 and first < 0:
		s.tick(P.STEP)
		for i in s._note_shadow.size():
			if s._note_shadow[i] == 1 and s._note_on[i] == 1:
				first = s._spawned
		g += P.STEP
	t.truthy(first >= d.param_int("shadowFrom", 0), "no shadow note before then")
