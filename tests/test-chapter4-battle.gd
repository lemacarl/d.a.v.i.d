extends RefCounted
## Stage type `battle`: taking Jerusalem (4.3) and the water of Bethlehem (4.4b), on the real data.

const P := preload("res://tests/ch4-play-util.gd")
const Bot := preload("res://tests/fight-util.gd")

var _made: Array[Node] = []


func run(t: TestRunner) -> void:
	_city_setup(t)
	_city_waves(t)
	_city_shaft(t)
	_city_rocks(t)
	_wall(t)
	_soldiers_strike(t)
	_well_setup(t)
	_well_water(t)
	_well_guard(t)
	_lamb(t)
	_prompt_and_music(t)
	_fails(t)
	_played(t)
	for n in _made:
		n.free()


func _make(id: String, mode: RunModel.Mode = RunModel.Mode.NORMAL, blessing: String = "") -> Array:
	var s: StageBattle = StageBattle.new()
	_made.append(s)
	var rec: Dictionary = P.build(s, id, mode, blessing)
	s.begin()
	return [s, rec]


func _clear(s: StageBattle) -> void:
	for e in s.soldiers:
		e.state = ActorSoldier.State.GONE
		e.visible = false


func _city_setup(t: TestRunner) -> void:
	var s: StageBattle = _make("4-3-jerusalem")[0]
	t.truthy(s.city != null, "the city stands there")
	t.eq(s.david.costume, &"king", "David is the king")
	t.truthy(s.david.has_spear(), "with a spear")
	t.eq(s.allies.size(), 3, "three of his men fight beside him")
	t.eq(s.foes_left(), 0, "the gate is still shut")


func _city_waves(t: TestRunner) -> void:
	var s: StageBattle = _make("4-3-jerusalem")[0]
	for a in s.allies:
		a.visible = false
	s.david.position = Vector2(200, 950)
	P.run_for(s, 6.0)
	t.eq(s.wave, 1, "the first wave")
	t.eq(s.foes_left(), 4, "four men come out of the gate")
	var inside: ActorSoldier = s.soldiers[0]
	inside.state = ActorSoldier.State.PATROL
	inside.position = StageBattle.GATE
	inside.notice = 0.0
	s.david.position = StageBattle.GATE + Vector2(0, 60)
	t.truthy(not s._spear_enemies().has(inside), "nobody is struck while he is still inside the gate")
	# The next wave comes out whole although the last men of this one are still running away.
	for e in s.soldiers:
		e.position = Vector2(960, 700)
		e.run_away(Vector2(960, 1000))
	s.david.position = Vector2(200, 950)
	P.run_for(s, 9.0)
	t.eq(s.wave, 2, "then the second wave")
	t.eq(s.foes_left(), 5, "all five of it")


func _city_shaft(t: TestRunner) -> void:
	var pair: Array = _make("4-3-jerusalem")
	var s: StageBattle = pair[0]
	s.wave = s._waves.size()
	s.tick(P.STEP)
	t.eq(s.phase, StageBattle.Phase.SHAFT, "the field is clear: the gate shuts")
	t.eq(s.city.open, 0.0, "it is shut")
	t.truthy((pair[1]["ids"] as Array).has(&"c4-3-shut"), "the narrator says so")
	s.david.position = StageBattle.GATE + Vector2(0, 60)
	s.tick(P.STEP)
	t.eq(pair[1]["won"], 0, "no way in through the shut gate")
	s._rock_left = 999.0
	s.david.position = StageBattle.SHAFT + Vector2(0, 40)
	s.tick(P.STEP)
	t.eq(s.phase, StageBattle.Phase.CLIMB, "David climbs the water shaft")
	t.falsy(s.david.visible, "out of sight")
	P.run_for(s, StageBattle.CLIMB_SEC + 0.2)
	t.eq(s.phase, StageBattle.Phase.LAST, "the gate opens from inside")
	t.truthy(s.david.visible and s.city.open == 1.0, "David stands before it")
	t.eq(pair[1]["won"], 0, "he still has to walk in")
	_clear(s)
	s._queue = 0
	s.wave = s._waves.size() + 1
	s.david.position = Vector2(960, 700)
	s.tick(P.STEP)
	t.eq(s.phase, StageBattle.Phase.ENTER, "the last guard is gone")
	s.david.position = StageBattle.GATE + Vector2(0, 50)
	s.tick(P.STEP)
	t.eq(pair[1]["won"], 1, "David walks in: the city is taken")
	t.eq(s.city.banner, 1.0, "his banner flies")


func _city_rocks(t: TestRunner) -> void:
	var pair: Array = _make("4-3-jerusalem")
	var s: StageBattle = pair[0]
	s._waves = [0]
	s._queue = 1  # keeps the field phase open with nobody in it
	s._spawn_left = 999.0
	s.david.position = Vector2(500, 520)
	P.run_for(s, 3.2)
	t.eq(s.rocks_dropped, 1, "a rock is dropped where David stands by the wall")
	t.eq(pair[1]["hits"], 0, "he is warned first")
	P.run_for(s, 1.4)
	t.eq(pair[1]["hits"], 1, "standing still costs a heart")
	t.truthy((pair[1]["ids"] as Array).has(&"c4-3-rock"), "the first rock is called out")
	s.david.position = Vector2(500, 900)
	P.run_for(s, 1.5)
	var n: int = s.rocks_dropped
	P.run_for(s, 6.0)
	t.eq(s.rocks_dropped, n, "no rocks far from the wall")


func _wall(t: TestRunner) -> void:
	var s: StageBattle = _make("4-3-jerusalem", RunModel.Mode.LAMB)[0]
	s.david.position = Vector2(400, 600)
	s.input_dir = Vector2.UP
	P.run_for(s, 3.0)
	t.near(s.david.position.y, StageBattle.WALL_Y, "nobody walks through the wall")


func _soldiers_strike(t: TestRunner) -> void:
	for id in ["4-3-jerusalem", "4-4-well"]:
		var pair: Array = _make(id)
		var s: StageBattle = pair[0]
		for a in s.allies:
			a.visible = false
		s.david.position = Vector2(1100, 640)
		P.run_for(s, 20.0)
		t.truthy(int(pair[1]["hits"]) >= 1, "%s: the soldiers come at David and strike" % id)


func _well_setup(t: TestRunner) -> void:
	var pair: Array = _make("4-4-well")
	var s: StageBattle = pair[0]
	t.eq(s.david.costume, &"mighty", "the player is one of the mighty men")
	t.eq(s.allies.size(), 2, "with two comrades")
	t.eq(s.foes_left(), 6, "four Philistines and two archers on their feet")
	t.eq((pair[1]["ids"] as Array).slice(0, 3), [&"c4-4w-heard", &"c4-4w-narr", &"c4-4w-david-thirst"], "the war begins, the stronghold and David's wish")
	var order: Array = BalanceData.read_json("res://data/chapters/ch4.json")["stages"]
	t.eq(order.find("4-4-well"), order.find("4-5-perazim") - 1, "4.4 comes right before Baal-perazim")


func _well_water(t: TestRunner) -> void:
	var pair: Array = _make("4-4-well", RunModel.Mode.LAMB)
	var s: StageBattle = pair[0]
	s.david.position = StageBattle.HOME
	s.tick(P.STEP)
	t.eq(pair[1]["won"], 0, "home without water is not a win")
	P.walk_to(s, StageBattle.WELL + Vector2(0, 80))
	P.run_for(s, 0.7)
	t.truthy(s.drawing > 0.2 and not s.has_water, "drawing water takes a moment")
	P.run_for(s, 1.2)
	t.truthy(s.has_water, "got it")
	P.walk_to(s, StageBattle.HOME)
	t.eq(pair[1]["won"], 1, "carrying it home wins")
	var ids: Array = pair[1]["ids"]
	t.eq(ids.count(&"c4-4w-got-it"), 1, "said once")
	t.eq(ids.slice(-2), [&"c4-4w-narr-pour", &"c4-4w-david-pour"], "David pours it out")


func _well_guard(t: TestRunner) -> void:
	var s: StageBattle = _make("4-4-well")[0]
	_clear(s)
	s._reserve = 0
	var e: ActorSoldier = s.soldiers[0]
	e.visible = true
	e.state = ActorSoldier.State.REST
	e.timer = 99.0
	e.position = StageBattle.WELL + Vector2(150, 0)
	s.david.position = StageBattle.WELL + Vector2(0, 80)
	t.truthy(s._well_guarded(), "a Philistine beside the well guards it")
	_clear(s)
	P.run_for(s, 1.7)
	t.truthy(s.has_water, "with the guard gone the water is drawn")
	t.eq(s._reserve + s.foes_left(), 6, "and six more men come after him")


func _lamb(t: TestRunner) -> void:
	for id in ["4-3-jerusalem", "4-4-well"]:
		var pair: Array = _make(id, RunModel.Mode.LAMB)
		var s: StageBattle = pair[0]
		t.eq(s.soldiers.size() + s.rocks.size(), 0, "%s Lamb: no soldiers, no rocks" % id)
		Bot.play(s, 60.0)
		t.eq(pair[1]["won"], 1, "%s Lamb: the walk wins" % id)


## The fighting tip stays long enough to read, then the goal comes back; the battle music never changes.
func _prompt_and_music(t: TestRunner) -> void:
	for id in ["4-3-jerusalem", "4-4-well"]:
		var s: StageBattle = _make(id)[0]
		var cues: Array = []
		s.music_requested.connect(func(c: StringName) -> void: cues.append(c))
		s.show_prompt("alarmLine")
		s._alarm_left = StageFight.ALARM_LINE_SEC
		s.alarms = 1
		for a in s.allies:
			a.visible = false
		s.david.position = Vector2(150, 950)
		P.run_for(s, 5.0)
		t.eq(str(s._prompt_line["id"]), s.def.param_string("alarmLine"), "%s: the tip is still there after 5 s" % id)
		P.run_for(s, 4.0)
		t.eq(str(s._prompt_line["id"]), s.def.param_string("goalLine"), "%s: then the goal" % id)
		s.phase = StageBattle.Phase.HOME if id == "4-4-well" else StageBattle.Phase.LAST
		t.eq(s._goal_prompt(), "homeLine" if id == "4-4-well" else "lastLine", "%s: ...the goal of that moment" % id)
		s.phase = StageBattle.Phase.OUT if id == "4-4-well" else StageBattle.Phase.FIELD
		Bot.play(s, 90.0)
		t.eq(cues, [], "%s: the music does not flip" % id)
	var l: StageBattle = _make("4-3-jerusalem", RunModel.Mode.LAMB)[0]
	P.run_for(l, 0.5)
	l.david.position = StageBattle.SHAFT + Vector2(0, 40)
	P.run_for(l, 10.0)
	t.falsy(l.is_finished(), "Lamb: out of the shaft, the walk through the gate is still to do")
	t.falsy(str(l.def.param_string("shaftLine")) == "c4-3-tut-shaft", "Lamb: no word of falling rocks")


func _fails(t: TestRunner) -> void:
	for id in ["4-3-jerusalem", "4-4-well"]:
		var d: Dictionary = P.stage_def(id, RunModel.Mode.NORMAL).on_lose_for(&"hearts-zero")
		t.eq(d["target"], "restart-stage", "%s: out of hearts starts the stage again" % id)
		t.eq(d["message"], "pool:david-falls", "%s: with a kind word" % id)


func _played(t: TestRunner) -> void:
	for id in ["4-3-jerusalem", "4-4-well"]:
		for mode in [RunModel.Mode.NORMAL, RunModel.Mode.HARD, RunModel.Mode.SHEPHERD]:
			for blessing in (P.blessings() if mode == RunModel.Mode.NORMAL else [""]):
				var pair: Array = _make(id, mode, blessing)
				var s: StageBattle = pair[0]
				var sec: float = Bot.play(s, 150.0)
				var tag: String = "%s %s" % [id, P.tag(mode, blessing)]
				t.eq(pair[1]["won"], 1, "%s: won (%.0f s)" % [tag, sec])
				if id == "4-3-jerusalem" and mode == RunModel.Mode.NORMAL:
					t.truthy(s.driven_off >= 13, "%s: all fourteen Jebusites were driven off (%d)" % [tag, s.driven_off])
