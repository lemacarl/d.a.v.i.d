extends RefCounted
## Chapter 2 scene polish: the new 2.2b camp search (find the three brothers among marching ranks, on a
## clock) and the brook's current.

const P := preload("res://tests/polish-util.gd")
const CAMP: String = "2-2-camp"

var _made: Array[Node] = []


func run(t: TestRunner) -> void:
	_camp_setup(t)
	_camp_find_all(t)
	_camp_marchers(t)
	_camp_clock(t)
	_brook_current(t)
	for n in _made:
		n.free()


func _camp(mode: RunModel.Mode = RunModel.Mode.NORMAL) -> Array:
	var s: StageSearch = StageSearch.new()
	_made.append(s)
	var rec: Dictionary = P.build(s, 2, CAMP, mode)
	return [s, rec]


func _camp_setup(t: TestRunner) -> void:
	var pair: Array = _camp()
	var s: StageSearch = pair[0]
	var rec: Dictionary = pair[1]
	s.begin()
	t.truthy(s.clue_mode, "the camp is a clue search")
	t.eq(s.villagers.size(), 6, "six soldiers in the camp")
	t.eq(s.targets, [1, 3, 5] as Array[int], "three of them are the brothers")
	for i in s.villagers.size():
		t.truthy(s.villagers[i].soldier, "everyone wears armour")
		var brother: bool = s.targets.has(i)
		t.eq(s.villagers[i].robe_index != ActorVillager.SOLDIER_ROBE, brother, "only the brothers wear robes from home (%d)" % i)
	t.falsy(s.house.visible, "no house to knock on in the camp")
	t.eq(s.marchers.size(), 8, "two ranks of four marching soldiers")
	t.eq(rec["ids"], [&"c2-2c-narr", &"c2-2c-tut"], "the army shouts, then the prompt")
	t.truthy((rec["counters"] as Array).has([&"time", 80]), "an 80 second clock on the HUD")


func _camp_find_all(t: TestRunner) -> void:
	var pair: Array = _camp()
	var s: StageSearch = pair[0]
	var rec: Dictionary = pair[1]
	s.begin()
	s.marchers.clear()  # no pushing in this test
	s.david.position = s.villagers[0].position + Vector2(50, 0)
	s.on_action_tap()
	t.eq((rec["ids"] as Array).back(), &"c2-2c-soldier-robes", "a soldier gives the robe clue")
	t.eq(s.found.size(), 0, "a soldier is not a brother")
	for i in [5, 1]:
		s.david.position = s.villagers[i].position + Vector2(50, 0)
		s.on_action_tap()
	t.eq(s.found.size(), 2, "two brothers found, in any order")
	t.eq(rec["won"], 0, "not done yet")
	s.on_action_tap()
	t.eq(s.found.size(), 2, "talking twice to a brother counts once")
	s.david.position = s.villagers[3].position + Vector2(50, 0)
	s.on_action_tap()
	t.eq(rec["won"], 1, "the third brother ends the stage")
	t.eq((rec["ids"] as Array).slice(-2), [&"c2-2c-abinadab", &"c2-2-arrival"], "Abinadab greets him, then the giant's shout")
	t.falsy(s.table_shown, "no long table in the camp")
	t.truthy((rec["counters"] as Array).back() == [&"time", -1], "the clock is hidden at the end")


func _camp_marchers(t: TestRunner) -> void:
	var pair: Array = _camp()
	var s: StageSearch = pair[0]
	s.begin()
	var m: ActorVillager = s.marchers[0]
	var x0: float = m.position.x
	s.tick(0.5)
	t.truthy(absf(m.position.x - x0) > 50.0, "the ranks march")
	s.david.position = m.position + Vector2(0, 20)
	var y0: float = s.david.position.y
	s.tick(P.STEP)
	t.truthy(s.david.position.y - y0 > 100.0, "walking into a rank pushes David aside")
	t.eq(pair[1]["hits"], 0, "a push is never a hit")
	# Every marcher wraps round and keeps marching.
	P.run_for(s, 30.0)
	for mm in s.marchers:
		t.truthy(mm.position.x >= StagePlayBase.FIELD.position.x - 61.0 and mm.position.x <= StagePlayBase.FIELD.end.x + 61.0, "a marcher stays on the field")


func _camp_clock(t: TestRunner) -> void:
	var pair: Array = _camp()
	var s: StageSearch = pair[0]
	s.begin()
	P.run_for(s, 85.0)
	t.eq(pair[1]["failed"], 1, "Normal: the clock running out fails the stage")
	t.eq(pair[1]["reason"], &"timeout", "...with timeout")
	t.eq(s.def.on_lose.get("target", ""), "restart-stage", "...which restarts the camp")
	for mode in [RunModel.Mode.SHEPHERD, RunModel.Mode.LAMB]:
		var p2: Array = _camp(mode)
		(p2[0] as StageSearch).begin()
		P.run_for(p2[0], 120.0)
		t.eq(p2[1]["failed"], 0, "%s: no clock" % RunModel.mode_key(mode))
		t.falsy((p2[1]["counters"] as Array).any(func(c: Array) -> bool: return c[0] == &"time"), "%s: no clock on the HUD" % RunModel.mode_key(mode))
	var l: Array = _camp(RunModel.Mode.LAMB)
	(l[0] as StageSearch).begin()
	(l[0] as StageSearch).tick(P.STEP)
	t.truthy((l[0] as StageSearch)._guide.visible, "Lamb: the guide arrow shows the way")


func _brook_current(t: TestRunner) -> void:
	var s: StageStealth = StageStealth.new()
	_made.append(s)
	P.build(s, 2, "2-5-brook")
	s.begin()
	var push: float = s.def.param_float("current.pxPerSec", 0.0)
	t.truthy(push > 0.0, "the brook has a current (data)")
	s.david.position = Vector2(900, StageStealth.STREAM.get_center().y)
	var x0: float = s.david.position.x
	s.tick(0.5)
	t.truthy(s.david.position.x - x0 > push * 0.4, "standing in the stream drifts David downstream")
	s.david.position = Vector2(900, StageStealth.STREAM.end.y + 60.0)
	var x1: float = s.david.position.x
	s.tick(0.5)
	t.eq(s.david.position.x, x1, "on the bank there is no current")
	var sh: StageDef = P.stage_def(2, "2-5-brook", RunModel.Mode.LAMB)
	t.truthy(sh.param_float("current.pxPerSec", 0.0) < push, "Lamb: a gentler current")
