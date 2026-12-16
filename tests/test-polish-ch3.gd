extends RefCounted
## Chapter 3 scene polish: hiding from the boy behind the stone (3.3) and the new 3.2b escape through
## Michal's window (lantern guards, dark gardens, the town gate).

const P := preload("res://tests/polish-util.gd")

var _made: Array[Node] = []


func run(t: TestRunner) -> void:
	_hide_well(t)
	_hide_seen(t)
	_hide_lamb(t)
	_window_layout(t)
	_window_seen_and_shadow(t)
	_window_modes(t)
	_window_order(t)
	for n in _made:
		n.free()


func _arrows(mode: RunModel.Mode = RunModel.Mode.NORMAL) -> Array:
	var s: StageCutscene = StageCutscene.new()
	_made.append(s)
	var rec: Dictionary = P.build(s, 3, "3-3-arrows", mode)
	s.begin()
	var g: float = 0.0
	while g < 60.0 and not s.hiding():
		s.tick(P.STEP)
		if s.waiting == StageCutscene.Wait.LINE:
			s.on_action_tap()
		g += P.STEP
	return [s, rec]


## Plays the hiding game well: always on the side of the stone away from the boy.
func _play_hide(s: StageCutscene) -> void:
	var g: float = 0.0
	while g < 120.0 and s.hiding():
		var want: int = -1 if s.runner_x() > StageCutscene.HIDE_STONE_X else 1
		if want != s.hide_side:
			s.hide_move(want)
		s.tick(P.STEP)
		g += P.STEP


func _hide_well(t: TestRunner) -> void:
	var pair: Array = _arrows()
	var s: StageCutscene = pair[0]
	var rec: Dictionary = pair[1]
	t.truthy(s.hiding(), "after Jonathan's line David hides")
	t.truthy(s.david.visible, "David crouches by the stone")
	t.truthy((rec["ids"] as Array).has(&"c3-3-tut-hide"), "the hiding prompt shows")
	_play_hide(s)
	t.eq(s.hide_seen, 0, "keeping the stone between them: never seen")
	t.eq(s.hide_round, 3, "three practice arrows fetched")
	t.eq(s.waiting, StageCutscene.Wait.WATCH, "then the last arrow flies past the boy")
	t.falsy((rec["ids"] as Array).has(&"c3-3-seen"), "no reminder needed")


func _hide_seen(t: TestRunner) -> void:
	var pair: Array = _arrows()
	var s: StageCutscene = pair[0]
	var rec: Dictionary = pair[1]
	# David stays on the right; the boy runs right past the stone toward him.
	var g: float = 0.0
	while g < 10.0 and s.hide_seen == 0:
		s.tick(P.STEP)
		g += P.STEP
	t.eq(s.hide_seen, 1, "on the boy's side David is nearly seen")
	t.eq(s.hide_round, 0, "that arrow is shot again")
	t.truthy((rec["ids"] as Array).has(&"c3-3-seen"), "Jonathan whispers the reminder")
	# Not moving at all still gets through (the boy stops looking after a few tries).
	var g2: float = 0.0
	while g2 < 200.0 and not s.is_finished():
		s.tick(P.STEP)
		if s.waiting == StageCutscene.Wait.LINE:
			s.on_action_tap()
		g2 += P.STEP
	t.eq(rec["won"], 1, "the scene ends even if David never moves")
	t.eq(rec["failed"], 0, "never a failure")


func _hide_lamb(t: TestRunner) -> void:
	var pair: Array = _arrows(RunModel.Mode.LAMB)
	var s: StageCutscene = pair[0]
	var g: float = 0.0
	while g < 60.0 and s.hiding():
		s.tick(P.STEP)
		g += P.STEP
	t.eq(s.hide_seen, 0, "Lamb: the boy never notices")


func _window(mode: RunModel.Mode = RunModel.Mode.NORMAL) -> Array:
	var s: StageStealth = StageStealth.new()
	_made.append(s)
	var rec: Dictionary = P.build(s, 3, "3-2-window", mode)
	s.begin()
	return [s, rec]


func _window_layout(t: TestRunner) -> void:
	var pair: Array = _window()
	var s: StageStealth = pair[0]
	var rec: Dictionary = pair[1]
	t.eq(s.kind, StageStealth.Kind.STREETS, "3.2b uses the streets layout")
	t.eq(s.guards.size(), 4, "four lantern guards")
	for g in s.guards:
		t.truthy(g.lantern, "a guard carries a lantern")
	t.eq(s.shadows.size(), 6, "six dark gardens")
	t.eq(rec["ids"], [&"c3-2w-narr-watch", &"c3-2w-michal", &"c3-2w-narr-window", &"c3-2w-tut"], "the watchers, Michal, the window, the prompt")
	# The guards walk their streets.
	var x0: float = s.guards[0].position.x
	s.tick(0.5)
	t.truthy(absf(s.guards[0].position.x - x0) > 30.0, "the guards patrol")
	# The gate wins.
	s.david.position = s.gate_rect.get_center()
	s.tick(P.STEP)
	t.eq(rec["won"], 1, "the town gate ends the escape")
	t.truthy((rec["ids"] as Array).has(&"c3-2w-david"), "God is my refuge")


func _window_seen_and_shadow(t: TestRunner) -> void:
	var pair: Array = _window()
	var s: StageStealth = pair[0]
	var g: ActorScout = s.guards[1]
	g.speed = 0.0
	s.david.position = g.position + Vector2(40, 0)
	P.run_for(s, s.notice_sec + 0.3)
	t.eq(s.pushbacks, 1, "in the lantern light David is seen and sent back")
	t.truthy(s.david.position.distance_to(s._start) < 1.0, "...to the window")
	t.eq(pair[1]["failed"], 0, "never a failure")
	# In a dark garden the lantern does not find him.
	var p2: Array = _window()
	var s2: StageStealth = p2[0]
	var r: Rect2 = s2.shadows[2]
	s2.david.position = r.get_center()
	for gg in s2.guards:
		gg.speed = 0.0
	s2.guards[1].position = r.get_center() + Vector2(60, 0)
	P.run_for(s2, 3.0)
	t.eq(s2.pushbacks, 0, "hidden in a dark garden right beside a lantern")
	t.truthy(s2.in_shadow(), "in_shadow is true there")


func _window_modes(t: TestRunner) -> void:
	var l: Array = _window(RunModel.Mode.LAMB)
	t.eq((l[0] as StageStealth).guards.size(), 0, "Lamb: no guards")
	var sh: Array = _window(RunModel.Mode.SHEPHERD)
	t.truthy((sh[0] as StageStealth).notice_sec > (_window()[0] as StageStealth).notice_sec, "Shepherd: guards notice more slowly")
	for mode in P.modes():
		var p: Array = _window(mode)
		P.run_for(p[0], 120.0)
		t.eq(p[1]["failed"], 0, "%s: waiting never fails" % RunModel.mode_key(mode))


func _window_order(t: TestRunner) -> void:
	var ch: Dictionary = BalanceData.read_json("res://data/chapters/ch3.json")
	var order: Array = ch["stages"] as Array
	t.eq(order.find("3-2-window"), order.find("3-2-spear") + 1, "3.2b comes right after the spear")
	t.eq(order.find("3-3-arrows"), order.find("3-2-window") + 1, "...and before Jonathan's arrows")
