extends RefCounted
## Chapter 1 scene polish: the sling's reach, wolves that take two stones, strays, wolf packs, the
## all-safe sunrise line, the lion's pounce, the angry bear, Samuel asking about each son, and the
## harp's rhythm and dark notes.

const P := preload("res://tests/polish-util.gd")

var _made: Array[Node] = []


func run(t: TestRunner) -> void:
	_sling_reach(t)
	_wolf_two_stones(t)
	_strays(t)
	_packs(t)
	_all_safe(t)
	_lion_pounce(t)
	_bear_enrage(t)
	_samuel_chooses(t)
	_harp_patterns(t)
	_harp_strings(t)
	for n in _made:
		n.free()


func _night(id: String, mode: RunModel.Mode = RunModel.Mode.NORMAL, d: StageDef = null) -> Array:
	var s: StageProtectFlock = StageProtectFlock.new()
	_made.append(s)
	var rec: Dictionary = P.build(s, 1, id, mode, "", d)
	return [s, rec]


func _sling_reach(t: TestRunner) -> void:
	var pair: Array = _night("1-2-night-1")
	var s: StageProtectFlock = pair[0]
	var rec: Dictionary = pair[1]
	s.begin()
	t.truthy(s.sling_range > 0.0, "the nights have a sling reach (data slingRangePx)")
	t.truthy(s.reach_ring != null, "a ring shows the reach")
	var p: ActorPredator = s._predators[0]
	s._activate_predator(p, &"jackal", s.david.position + Vector2(s.sling_range + 120.0, 0), 0.0)
	s.on_action_tap()
	t.eq(rec["thrown"] if rec.has("thrown") else s._stones.filter(func(x: ActorStone) -> bool: return x.active).size(), 0, "a jackal beyond the reach is not aimed at")
	t.truthy(s.reach_ring.pulsing(), "the reach ring pulses when nothing is in reach")
	p.position = s.david.position + Vector2(s.sling_range - 60.0, 0)
	s._throw_cd = 0.0
	s.on_action_tap()
	var flying: int = s._stones.filter(func(x: ActorStone) -> bool: return x.active).size()
	t.eq(flying, 1, "inside the reach the stone flies")
	var sh: Array = _night("1-2-night-1", RunModel.Mode.SHEPHERD)
	(sh[0] as StageProtectFlock).begin()
	t.truthy((sh[0] as StageProtectFlock).sling_range > s.sling_range, "Shepherd has a longer reach")


func _wolf_two_stones(t: TestRunner) -> void:
	var pair: Array = _night("1-2-night-1")
	var s: StageProtectFlock = pair[0]
	s.begin()
	var w: ActorPredator = s._predators[0]
	s._activate_predator(w, &"wolf", s.david.position + Vector2(300, 0), 100.0)
	t.eq(w.hits_left, 2, "a wolf needs two stones (data hits)")
	s._on_stone_hit(w)
	t.eq(w.state, ActorPredator.State.CHASE, "the first stone only staggers the wolf")
	t.truthy(w.stagger > 0.0, "it stands still for a moment")
	var at: Vector2 = w.position
	s.tick(0.2)
	t.eq(w.position, at, "a staggered wolf does not move")
	s._on_stone_hit(w)
	t.eq(w.state, ActorPredator.State.FLEE, "the second stone sends it running")
	var j: ActorPredator = s._predators[1]
	s._activate_predator(j, &"jackal", s.david.position + Vector2(-300, 0), 90.0)
	t.eq(j.hits_left, 1, "a jackal still needs one stone")
	s._on_stone_hit(j)
	t.eq(j.state, ActorPredator.State.FLEE, "one stone sends a jackal running")
	# A staggered wolf drops the sheep it carries.
	var w2: ActorPredator = s._predators[2]
	s._activate_predator(w2, &"wolf", s.david.position + Vector2(0, 300), 100.0)
	var sheep: ActorSheep = s._sheep[0]
	sheep.set_state(ActorSheep.State.LOST)
	w2.carry = sheep
	w2.state = ActorPredator.State.DRAG
	s._on_stone_hit(w2)
	t.truthy(w2.carry == null, "a staggered wolf lets go of its sheep")
	t.eq(sheep.state, ActorSheep.State.LOST, "the sheep can be brought back")


func _strays(t: TestRunner) -> void:
	var d: StageDef = P.stage_def(1, "1-2-night-2")
	d.params["predators"] = []
	var pair: Array = _night("1-2-night-2", RunModel.Mode.NORMAL, d)
	var s: StageProtectFlock = pair[0]
	var rec: Dictionary = pair[1]
	s.begin()
	var every: float = d.param_float("strays.everySec", 0.0)
	t.truthy(every > 0.0, "night 2 has strays (data)")
	P.run_for(s, every + 0.2)
	t.eq(s.strays_started, 1, "a sheep wanders off on its own")
	t.truthy((rec["ids"] as Array).has(&"c1-2-stray"), "David calls it back (the stray line)")
	var stray: ActorSheep = null
	for sh in s._sheep:
		if sh.stray_dir != Vector2.ZERO:
			stray = sh
	t.truthy(stray != null, "the stray walks off by itself")
	var start: Vector2 = stray.position
	s.tick(1.0)
	t.truthy(stray.position.distance_to(start) > 20.0, "...toward the edge")
	s.david.position = stray.position
	s.tick(P.STEP)
	t.eq(stray.stray_dir, Vector2.ZERO, "walking to it brings it back")
	t.eq(stray.state, ActorSheep.State.FLOCK, "back in the flock")
	# A stray nobody fetches walks off the field and is gone.
	var pair2: Array = _night("1-2-night-2", RunModel.Mode.NORMAL, d)
	var s2: StageProtectFlock = pair2[0]
	s2.begin()
	s2.david.position = StagePlayBase.FIELD.get_center()
	P.run_for(s2, every + 20.0)
	t.truthy(s2.alive_sheep() < 10, "an unfetched stray is lost")
	t.eq((pair2[1]["ids"] as Array).count(&"c1-2-stray"), 1, "the stray line plays only once")
	# Night 1 has none.
	var n1: StageDef = P.stage_def(1, "1-2-night-1")
	t.eq(n1.param_float("strays.everySec", 0.0), 0.0, "night 1 has no strays")


func _packs(t: TestRunner) -> void:
	var d: StageDef = P.stage_def(1, "1-2-night-3")
	d.params["predators"] = []
	var pair: Array = _night("1-2-night-3", RunModel.Mode.NORMAL, d)
	var s: StageProtectFlock = pair[0]
	var rec: Dictionary = pair[1]
	s.begin()
	var first: float = float((d.param_array("packs")[0] as Dictionary)["atSec"])
	P.run_for(s, first + 0.2)
	t.eq(s.packs_started, 1, "the first pack is announced on time")
	t.eq(s.telegraphing_predators(), 3, "three pairs of eyes glow at the edge")
	t.truthy((rec["ids"] as Array).has(&"c1-2-pack"), "the narrator warns of the pack")
	P.run_for(s, d.param_float("packWarnSec", 2.0) + 0.3)
	t.eq(s.telegraphing_predators(), 0, "after the warning...")
	t.eq(s.live_predators(), 3, "...the pack comes in together")
	for p in s._predators:
		if p.is_live():
			t.eq(p.hits_left, 2, "pack wolves take two stones")
	# Lamb: no packs.
	var l: Array = _night("1-2-night-3", RunModel.Mode.LAMB)
	(l[0] as StageProtectFlock).begin()
	P.run_for(l[0], first + 3.0)
	t.eq((l[0] as StageProtectFlock).packs_started, 0, "Lamb: no wolf packs")


func _all_safe(t: TestRunner) -> void:
	for keep_all in [true, false]:
		var d: StageDef = P.stage_def(1, "1-2-night-1")
		d.params["predators"] = []
		var pair: Array = _night("1-2-night-1", RunModel.Mode.NORMAL, d)
		var s: StageProtectFlock = pair[0]
		s.begin()
		if not keep_all:
			s.remove_sheep(1)
		P.run_for(s, 100.0)
		t.eq(pair[1]["won"], 1, "the night is won")
		t.eq((pair[1]["ids"] as Array).has(&"c1-2-all-safe"), keep_all, "the all-safe line plays only with every sheep alive (%s)" % keep_all)


func _lion(mode: RunModel.Mode = RunModel.Mode.NORMAL) -> Array:
	var s: StageBoss = StageBoss.new()
	_made.append(s)
	var rec: Dictionary = P.build(s, 1, "1-3-lion", mode)
	return [s, rec]


func _lion_pounce(t: TestRunner) -> void:
	var pair: Array = _lion()
	var s: StageBoss = pair[0]
	var rec: Dictionary = pair[1]
	s.begin()
	var every: float = s.def.param_float("pounce.everySec", 0.0)
	t.truthy(every > 0.0, "the lion pounces (data)")
	s.david.position = StagePlayBase.FIELD.get_center()
	P.run_for(s, every + 0.05)
	t.eq(s.lion_move, StageBoss.LionMove.CROUCH, "the lion crouches")
	t.truthy(s.pounce_marker.visible, "a red ring marks the spot")
	t.truthy(s.pounce_marker.position.distance_to(s.david.position) < 1.0, "...where David stands")
	t.truthy((rec["ids"] as Array).has(&"c1-3-pounce-tip"), "the tip shows at the first crouch")
	var spot: Vector2 = s.pounce_marker.position
	# David steps out of the ring: the leap lands on empty ground.
	s.david.position = spot + Vector2(0, 160)
	P.run_for(s, s.def.param_float("pounce.windupSec", 0.9) + s.def.param_float("pounce.leapSec", 0.45) + 0.05)
	t.truthy(s.boss.position.distance_to(spot) < 2.0, "the lion lands on the ring")
	t.eq(rec["hits"], 0, "stepping aside dodges the pounce")
	# A second pounce that David does not dodge hurts him.
	var pair2: Array = _lion()
	var s2: StageBoss = pair2[0]
	s2.begin()
	s2.david.position = StagePlayBase.FIELD.get_center() + Vector2(0, 250)
	P.run_for(s2, every + 0.05)
	P.run_for(s2, 1.5)
	t.truthy(int(pair2[1]["hits"]) >= 1, "standing in the ring is a hit")
	# A stone during the crouch stops the leap.
	var pair3: Array = _lion()
	var s3: StageBoss = pair3[0]
	s3.begin()
	s3.david.position = StagePlayBase.FIELD.get_center() + Vector2(0, 250)
	P.run_for(s3, every + 0.05)
	s3._on_stone_hit(s3.boss)
	t.eq(s3.lion_move, StageBoss.LionMove.RETURN, "a stone in the crouch cancels the leap")
	t.falsy(s3.pounce_marker.visible, "the ring goes away")
	t.eq(s3.hits, 1, "and it counts as a hit")
	# Faster pounces after the lamb is dropped.
	t.truthy(s.def.param_float("pounce.everySecAfterDrop", every) < every, "pounces come faster after the drop")
	# The lamb line plays at the drop.
	s3.register_hits(s3.hits_to_drop - s3.hits)
	t.truthy((pair3[1]["ids"] as Array).has(&"c1-3-lamb-free"), "David sends the lamb home at the drop")
	# Lamb mode: no lion at all.
	var l: Array = _lion(RunModel.Mode.LAMB)
	(l[0] as StageBoss).begin()
	t.truthy((l[0] as StageBoss).boss == null, "Lamb: no lion")


func _bear_enrage(t: TestRunner) -> void:
	var s: StageBoss = StageBoss.new()
	_made.append(s)
	var rec: Dictionary = P.build(s, 1, "1-4-bear")
	s.begin()
	var after: int = s.def.param_int("enrage.afterHits", 0)
	t.truthy(after > 0, "the bear gets angry (data)")
	s.register_hits(after - 1)
	t.falsy(s.enraged, "not angry yet")
	s.register_hits(1)
	t.truthy(s.enraged, "angry after the data hits")
	t.truthy((rec["ids"] as Array).has(&"c1-4-bear-angry"), "the narrator says so")
	s._begin_windup(s.boss as ActorBear)
	t.truthy(absf(s._windup_total - s._windup_sec * s.def.param_float("enrage.windupMult", 1.0)) < 0.001, "an angry bear warns for less time")
	var sh: StageBoss = StageBoss.new()
	_made.append(sh)
	P.build(sh, 1, "1-4-bear", RunModel.Mode.SHEPHERD)
	sh.begin()
	sh.register_hits(5)
	t.falsy(sh.enraged, "Shepherd: the bear never gets angry")


func _samuel_chooses(t: TestRunner) -> void:
	var s: StageCutscene = StageCutscene.new()
	_made.append(s)
	var rec: Dictionary = P.build(s, 1, "1-5-samuel")
	s.begin()
	var guard: float = 0.0
	while guard < 60.0 and not s.choosing():
		s.tick(P.STEP)
		if s.waiting == StageCutscene.Wait.LINE:
			s.on_action_tap()
		guard += P.STEP
	t.truthy(s.choosing(), "Samuel waits for the player to choose")
	var house: ActorHouse = s._scene as ActorHouse
	t.eq(s.choose_index(), 0, "he starts at Eliab")
	s.on_action_tap()
	t.eq((rec["ids"] as Array).back(), &"c1-5-eliab-tall", "asking about Eliab: so tall and strong")
	s.choose_move(-1)
	t.eq(s.choose_index(), 0, "the row ends at Eliab")
	s.input_dir = Vector2.RIGHT
	s.tick(P.STEP)
	s.input_dir = Vector2.ZERO
	s.tick(P.STEP)
	t.eq(s.choose_index(), 1, "D-pad right walks to the next son (one step per press)")
	s.on_action_tap()
	t.eq((rec["ids"] as Array).back(), &"c1-5-samuel-not-this-one", "the others: not this one")
	t.eq(house.asked_count(), 2, "two sons asked")
	s.on_action_tap()
	t.eq(house.asked_count(), 3, "OK on a son already asked moves on to the next one not asked")
	t.eq(s.choose_index(), 2, "...which is the third son")
	for i in range(3, 7):
		s.choose_move(1)
		s.on_action_tap()
	t.eq(house.asked_count(), 7, "all seven asked")
	P.run_for(s, 5.0)
	t.falsy(s.choosing(), "the scene goes on after the seventh")
	var rest: float = 0.0
	while rest < 120.0 and not s.is_finished():
		s.tick(P.STEP)
		s.on_action_tap()
		rest += P.STEP
	t.eq(rec["won"], 1, "the cutscene ends")
	t.truthy((rec["ids"] as Array).has(&"c1-5-samuel-this-one"), "...with David anointed")
	# Idle: Samuel asks by himself, so the scene never stalls.
	var s2: StageCutscene = StageCutscene.new()
	_made.append(s2)
	var rec2: Dictionary = P.build(s2, 1, "1-5-samuel")
	s2.begin()
	var el: float = 0.0
	while el < 200.0 and not s2.is_finished():
		s2.tick(P.STEP)
		el += P.STEP
	t.eq(rec2["won"], 1, "with no input at all the scene still ends")


## Every dark note played and every bright one missed snaps a string; six good notes mend one.
func _harp_strings(t: TestRunner) -> void:
	var s: StageRhythm = StageRhythm.new()
	_made.append(s)
	var rec: Dictionary = P.build(s, 1, "1-6-harp")
	s.wait_for_lines = true
	s.begin()
	t.eq(s.strings, 6, "the harp starts with six strings")
	P.run_for(s, 8.0)
	t.eq(s.strings, 6, "nothing breaks while the opening lines are read")
	s.on_lines_drained()
	var before: int = s.misses
	while s.misses == before:
		s.tick(P.STEP)
	t.eq(s.strings, 5, "a missed bright note breaks a string")
	t.truthy((rec["sfx"] as Array).has(&"bump"), "...with a sour sound")
	s.on_action_press()
	s.on_action_tap()
	var run_of: int = 0
	var g: float = 0.0
	while run_of < 6 and g < 40.0:
		s.tick(P.STEP)
		g += P.STEP
		if s.note_in_window() and not s.shadow_in_window():
			var h: int = s.hits
			s.on_action_press()
			s.on_action_tap()
			run_of += s.hits - h
	t.eq(s.strings, 6, "six bright notes in a row mend it")
	g = 0.0
	var had: int = 0
	while g < 40.0 and s.sour_notes == 0:
		s.tick(P.STEP)
		g += P.STEP
		if s.note_in_window():
			had = s.strings
			s.on_action_press()
			s.on_action_tap()
	t.eq(s.strings, had - 1, "a dark note played breaks a string")
	P.run_for(s, 30.0)
	t.eq(rec["failed"], 1, "no strings left: the song starts again")
	t.eq(rec["reason"], &"too-dark", "...because the music stopped helping")
	# Shepherd keeps its last string; Lamb has none to lose.
	for mode in [RunModel.Mode.SHEPHERD, RunModel.Mode.LAMB]:
		var m: StageRhythm = StageRhythm.new()
		_made.append(m)
		var r: Dictionary = P.build(m, 1, "1-6-harp", mode)
		m.begin()
		P.run_for(m, 100.0)
		t.eq(r["failed"], 0, "%s: mistakes never end the song" % RunModel.mode_key(mode))
		t.eq(m.strings, 1 if mode == RunModel.Mode.SHEPHERD else 0, "%s: strings at the end" % RunModel.mode_key(mode))


func _harp_patterns(t: TestRunner) -> void:
	var s: StageRhythm = StageRhythm.new()
	_made.append(s)
	var rec: Dictionary = P.build(s, 1, "1-6-harp")
	s.strings_max = 0
	s.begin()
	# Watch the gaps between notes: they follow the pattern, not one fixed beat.
	var gaps: Array = []
	var last: int = 0
	var since: float = 0.0
	var el: float = 0.0
	var sour_tried: bool = false
	while el < 20.0:
		s.tick(0.02)
		el += 0.02
		since += 0.02
		if s._spawned != last:
			last = s._spawned
			gaps.append(snappedf(since, 0.1))
			since = 0.0
		if s.shadow_in_window() and not sour_tried:
			sour_tried = true
			var b: float = s.brightness
			s.on_action_press()
			t.eq(s.sour_notes, 1, "OK on a dark note is a sour note")
			t.truthy(s.brightness <= b, "...the room does not brighten")
	var distinct: Dictionary = {}
	for g in gaps.slice(1):
		distinct[g] = true
	t.truthy(distinct.size() >= 2, "notes come at different gaps (%s)" % [gaps])
	t.truthy(sour_tried, "a dark note came by")
	# Playing well wins and plays the streak line once.
	var g2: StageRhythm = StageRhythm.new()
	_made.append(g2)
	var rec2: Dictionary = P.build(g2, 1, "1-6-harp")
	g2.begin()
	var e2: float = 0.0
	while e2 < 120.0 and not g2.is_finished():
		g2.tick(0.05)
		e2 += 0.05
		if g2.note_in_window() and not g2.shadow_in_window():
			g2.on_action_press()
			g2.on_action_tap()
	t.eq(rec2["won"], 1, "a well played song wins")
	t.eq((rec2["ids"] as Array).count(&"c1-6-streak"), 1, "the streak line plays once")
	t.truthy(g2.brightness >= g2.min_brightness, "the room is bright")
	# Lamb: no dark notes, no fail.
	var l: StageRhythm = StageRhythm.new()
	_made.append(l)
	var rec3: Dictionary = P.build(l, 1, "1-6-harp", RunModel.Mode.LAMB)
	l.begin()
	P.run_for(l, 100.0)
	t.eq(l.shadows_passed + l.sour_notes, 0, "Lamb: no dark notes")
	t.eq(rec3["won"], 1, "Lamb: the song always ends well")
	# Shepherd: a dark room is not a fail.
	var sh: StageRhythm = StageRhythm.new()
	_made.append(sh)
	var rec4: Dictionary = P.build(sh, 1, "1-6-harp", RunModel.Mode.SHEPHERD)
	sh.begin()
	P.run_for(sh, 100.0)
	t.eq(rec4["failed"], 0, "Shepherd: never fails")
	t.eq(rec4["won"], 1, "Shepherd: still wins")
