extends RefCounted
## The rules of the long battles: banners save the place, a lost part starts again, one heart between two parts,
## the 45-second clock, and what each part asks for.

const W := preload("res://tests/war-util.gd")
const U := preload("res://tests/ch3-camp-util.gd")
const M := RunModel.Mode


func run(t: TestRunner) -> void:
	_resume_at_every_banner(t)
	_run_state_keeps_the_banner(t)
	_heart_between_parts(t)
	_clock(t)
	_lookouts(t)
	_wall(t)
	_banner_and_lines(t)
	_river(t)
	_giant(t)
	_saves(t)
	_runners(t)
	_sneak(t)
	_lost_line(t)


func _resume_at_every_banner(t: TestRunner) -> void:
	for id in ["4-3-zion", "4-5-perazim", "4-6-chase", "5-1-zobah", "5-2-salt", "5-4-two-armies", "5-5-helam", "5-6-giant"]:
		var n: int = (W.stage_def(id, M.SHEPHERD).params["parts"] as Array).size()
		for part in range(1, n):
			var pair: Array = W.make(id, M.SHEPHERD, "", 7, part)
			var s: StageWar = pair[0]
			t.eq(s.part, part, "%s starts at banner %d" % [id, part])
			W.play(s, 100.0)
			t.eq(pair[1]["won"], 1, "%s: won from banner %d" % [id, part])
			s.free()


func _run_state_keeps_the_banner(t: TestRunner) -> void:
	var rs: Node = U.new_run_state()
	rs.call("start_chapter", 5, M.NORMAL)
	t.eq(U.cur(rs), "5-1-zobah", "Chapter 5 starts with the chariots")
	var m: RunModel = rs.get("model")
	m.stage_part = 2
	rs.call("fail_stage", &"hearts-zero")
	t.eq(m.stage_part, 2, "a fall keeps the banner")
	t.eq(int((rs.call("snapshot") as Dictionary).get("stage_part", -1)), 2, "...and so does the save")
	rs.call("advance")
	rs.call("skip_blessing")
	t.eq(m.stage_part, 0, "the next battle starts at its beginning")
	rs.free()


func _heart_between_parts(t: TestRunner) -> void:
	for mode in [M.NORMAL, M.HARD]:
		var s: StageWar = W.make("5-1-zobah", mode)[0]
		var healed: Array = []
		s.heal_requested.connect(func(n: int) -> void: healed.append(n))
		s._next_part()
		t.eq(healed.size(), 1 if mode == M.NORMAL else 0, "%s: a heart comes back between two parts" % RunModel.mode_key(mode))
		s.free()


## 5.6 part 3: Andrew keeps the clock in Shepherd mode too.
func _clock(t: TestRunner) -> void:
	for mode in [M.NORMAL, M.HARD, M.SHEPHERD]:
		var s: StageWar = W.make("5-6-giant", mode, "", 7, 2)[0]
		U.run_for(s, 48.0)
		t.truthy(s.parts_lost >= 1, "5.6 %s: when the 45 seconds are over the part starts again" % RunModel.mode_key(mode))
		t.eq(s.part, 2, "...the same part")
		if mode == M.SHEPHERD:
			t.falsy(s.is_finished(), "...and Shepherd never sees a failure")
		s.free()
	var free: StageWar = W.make("4-6-chase", M.SHEPHERD)[0]
	U.run_for(free, 60.0)
	t.eq(free.parts_lost, 0, "4.6 Shepherd: the chase has no clock")
	free.free()


func _lookouts(t: TestRunner) -> void:
	var pair: Array = W.make("4-6-behind")
	var s: StageWar = pair[0]
	U.run_for(s, 4.0)
	var sneak: WarSneak = s.job as WarSneak
	s.david.position = sneak.bushes[0]
	s.tick(W.DT)
	for i in 60:
		if sneak.seen > 0:
			break
		s.david.position = sneak.lookouts[1].position + Vector2(0, 90)
		s.tick(W.DT)
	t.eq(sneak.seen, 1, "a lookout beside David sees him")
	t.near(s.david.position.distance_to(sneak.bushes[0]), 0.0, "...and he is back at his last bush")
	t.eq(pair[1]["hits"], 0, "...and nobody strikes him")
	s.free()


func _wall(t: TestRunner) -> void:
	var s: StageWar = W.make("4-5-perazim", M.NORMAL, "", 7, 1)[0]
	U.run_for(s, 4.0)
	var standing: Array = s.soldiers.filter(func(x: ActorSoldier) -> bool: return x.can_be_hit())
	t.eq(standing.size(), 6, "six shield men make the wall")
	for e in standing:
		t.falsy(s.job.takes_hit(e, s.david.position) and not e.glow, "only the glowing shield gives way")
	s.free()


func _banner_and_lines(t: TestRunner) -> void:
	var hold: StageWar = W.make("5-2-salt", M.NORMAL, "", 7, 1)[0]
	hold.david.position = Vector2(200, 860)
	for i in 3000:
		if hold.parts_lost > 0:
			break
		hold.david.position = Vector2(200, 860)
		hold.tick(W.DT)
	t.truthy(hold.parts_lost > 0, "5.2: a banner nobody guards falls")
	hold.free()
	var lines: StageWar = W.make("5-4-two-armies", M.NORMAL, "", 7, 1)[0]
	for i in 3000:
		if lines.parts_lost > 0:
			break
		lines.david.position = Vector2(960, 860)
		lines.tick(W.DT)
	t.truthy(lines.parts_lost > 0, "5.4: a line nobody helps breaks")
	lines.free()


func _river(t: TestRunner) -> void:
	var s: StageWar = W.make("5-5-helam", M.LAMB)[0]
	s.free()
	s = W.make("5-5-helam")[0]
	var run: WarRun = s.job as WarRun
	U.run_for(s, 4.0)
	s.david.position = Vector2(760, 300)
	U.run_for(s, 0.5)
	t.truthy(s.david.position.y > 320.0, "the river carries David down")
	s.david.position = Vector2(760, s._strip.y - 5.0)
	U.run_for(s, 0.2)
	t.truthy(run.washed == 1 and not run.in_water(s.david.position), "...and at last back to the bank")
	s.free()


func _giant(t: TestRunner) -> void:
	var s: StageWar = W.make("5-6-giant", M.NORMAL, "", 7, 3)[0]
	t.eq(s.david.costume, &"abishai", "in the last part the player is Abishai")
	s.free()
	s = W.make("5-6-giant")[0]
	t.eq(s.david.costume, &"old-king", "...and before that the old king")
	U.run_for(s, 4.0)
	for i in 12:
		s._throw_cd = 0.0
		s.on_action_tap()
		s.tick(W.DT)
	t.truthy(s.david.bent, "too many thrusts leave him out of breath")
	U.run_for(s, 2.5)
	t.falsy(s.david.bent, "...for a moment")
	s.free()


## Saves from before Chapter 5 was split off.
func _saves(t: TestRunner) -> void:
	for id in ["4-7-lo-debar", "4-8-ending"]:
		var m: SaveModel = SaveModel.from_dict({"chapters_unlocked": 4, "run": {"chapter": 4, "stage_id": id}})
		t.eq(m.current_chapter(), 5, "a player at %s goes on with Chapter 5" % id)
		t.eq(m.run, {}, "...from its start")
	var on: SaveModel = SaveModel.from_dict({"chapters_unlocked": 4, "run": {"chapter": 4, "stage_id": "4-5-ark"}})
	t.eq([on.current_chapter(), str(on.run.get("stage_id", ""))], [4, "4-5-ark"], "a player before that keeps his place")
	t.truthy(SaveModel.from_dict({"chapters_unlocked": 4, "finished": true}).finished, "who had finished stays finished")


## Beaten men are seen running into the next part, and home through their gate.
func _runners(t: TestRunner) -> void:
	var s: StageWar = W.make("5-4-two-armies", M.NORMAL, "", 7, 3)[0]
	var a: ActorSoldier = s.send(&"", &"ammonite", Vector2(1300, 800), Vector2(1300, 800))
	a.run_away(Vector2(1400, 800))
	s._on_driven_off(a)
	t.truthy(a.away.x > 0.0 and a.away.y < 0.0, "an Ammonite runs for his gate")
	s._lay_out(3)
	t.eq(a.state, ActorSoldier.State.FLEE, "he is still running when the next part begins")
	s.free()


## 4.6: who walks straight through the camp is seen; behind a bush nobody sees him.
func _sneak(t: TestRunner) -> void:
	var s: StageWar = W.make("4-6-behind", M.NORMAL)[0]
	for i in 200:
		s.tick(W.DT)
	s.input_dir = Vector2.RIGHT
	for i in 200:
		if (s.job as WarSneak).seen > 0:
			break
		s.david.position.y = 640.0
		s.tick(W.DT)
	t.truthy((s.job as WarSneak).seen > 0, "a lookout notices David in the open")
	s.free()


## Shepherd: a lost part says why it begins again.
func _lost_line(t: TestRunner) -> void:
	for q in [["5-2-salt", 1, &"banner-falls", "c5-2-falls"], ["5-4-two-armies", 1, &"line-breaks", "c5-4-line-breaks"], ["5-6-giant", 2, &"too-late", "c5-6-late"]]:
		var pair: Array = W.make(q[0], M.SHEPHERD, "", 7, q[1])
		(pair[0] as StageWar).lose_part(q[2])
		t.truthy((pair[1]["ids"] as Array).map(func(x: Variant) -> String: return str(x)).has(q[3]), "%s says why the part begins again" % q[0])
		(pair[0] as StageWar).free()
