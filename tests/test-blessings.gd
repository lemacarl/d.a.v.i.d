extends RefCounted
## The Blessing offers: three cards at every pick, each one of use in the next played scene, and what each does.

const U := preload("res://tests/ch3-camp-util.gd")
const Host := preload("res://screens/stage-host/stage-host.gd")
const MODES: Array = [RunModel.Mode.NORMAL, RunModel.Mode.SHEPHERD, RunModel.Mode.LAMB, RunModel.Mode.HARD]

## Rebuilt per stage; remembers every key the stage asks its modifier stack for.
class SpyStack extends ModifierStack:
	var asked: Dictionary = {}

	func apply(key: StringName, base: float, ctx: Variant = null) -> float:
		asked[key] = true
		return super(key, base, ctx)

	func feature(key: StringName, default: Variant = null) -> Variant:
		asked[key] = true
		return super(key, default)

var _made: Array = []


func run(t: TestRunner) -> void:
	_offers(t)
	_no_dead_ends(t)
	_mode_changes_keep_three(t)
	_run_state_offers(t)
	_old_saves(t)
	_merging(t)
	_relevant(t)
	_chapter1(t)
	_chapter2(t)
	_chapter3(t)
	_chapter4(t)
	_lamb_companion(t)
	_stealth_hint(t)
	_fight_cards_by_mode(t)
	_mode_change_on_a_pick(t)
	for n in _made:
		n.free()


static func _defs(chapter: int, mode: RunModel.Mode) -> Array[StageDef]:
	return StageDef.load_chapter(chapter, mode)


static func _def(id: String, mode: RunModel.Mode) -> StageDef:
	for d in _defs(int(id.left(1)), mode):
		if String(d.id) == id:
			return d
	return null


func _stage(id: String, mode: RunModel.Mode, card: String = "", ms: ModifierStack = null) -> StageBase:
	var d: StageDef = _def(id, mode)
	var s: StageBase = (load(Host.scene_path(d)) as PackedScene).instantiate() as StageBase
	_made.append(s)
	var rm: RunModel = RunModel.new()
	rm.mode = mode
	rm.rng_seed = 7
	rm.stones = 5
	s.setup(d, rm, ms if ms != null else U.stack(mode, card))
	return s


func _offers(t: TestRunner) -> void:
	var picks: int = 0
	for mode in MODES:
		for ch in range(1, 6):
			var seen: Dictionary = {}
			for d in _defs(ch, mode):
				var tag: String = "%s %s" % [d.id, RunModel.mode_key(mode)]
				t.eq(d.blessing_cards.size() >= 3, d.blessing_after, "%s: three or more cards exactly where a Blessing is offered" % tag)
				picks += int(d.blessing_after)
				var names: Dictionary = {}
				for id in d.blessing_cards.slice(0, 3):
					var card: Dictionary = BalanceData.blessing_card(id)
					t.falsy(card.is_empty(), "%s: %s is a card" % [tag, id])
					names[card.get("name")] = true
					t.falsy(mode == RunModel.Mode.NORMAL and seen.has(id), "%s: %s is new in this chapter" % [tag, id])
					seen[id] = true
				t.truthy(names.size() == 3 or not d.blessing_after, "%s: three different names" % tag)
	t.eq(picks, 24 * 4, "24 picks in every mode")


## Whatever is picked before, every pick still has three cards.
func _no_dead_ends(t: TestRunner) -> void:
	for mode in MODES:
		for ch in range(1, 6):
			var paths: Array = [[]]
			for d in _defs(ch, mode):
				if not d.blessing_after:
					continue
				var next: Dictionary = {}
				var worst: int = 99
				for held in paths:
					var open: Array = []
					for id in d.blessing_cards:
						if not held.has(id):
							open.append(id)
					open = open.slice(0, BalanceData.offer_count())
					worst = mini(worst, open.size())
					for id in open:
						var h: Array = held + [id]
						h.sort()
						next[h] = true
				t.eq(worst, 3, "%s %s: always three cards" % [d.id, RunModel.mode_key(mode)])
				paths = next.keys()


## The same when the mode changes along the way: picks made in any mode still leave three cards in every mode.
func _mode_changes_keep_three(t: TestRunner) -> void:
	for ch in range(1, 6):
		var by_mode: Array = []
		for mode in MODES:
			by_mode.append(_defs(ch, mode).filter(func(d: StageDef) -> bool: return d.blessing_after))
		var paths: Dictionary = {[]: true}
		for i in by_mode[0].size():
			var next: Dictionary = {}
			var worst: int = 99
			for held in paths:
				for defs in by_mode:
					var open: Array = Array(defs[i].blessing_cards).filter(func(id: StringName) -> bool: return not held.has(id))
					worst = mini(worst, open.size())
					for id in open.slice(0, 3):
						var h: Array = held + [id]
						h.sort()
						next[h] = true
			t.truthy(worst >= 3, "%s: three cards after any change of mode (%d)" % [by_mode[0][i].id, worst])
			paths = next


func _run_state_offers(t: TestRunner) -> void:
	var rs: Node = U.new_run_state()
	rs.call("start_chapter", 1, RunModel.Mode.LAMB)
	U.go_to(rs, "1-2-night-1")
	rs.call("advance")
	rs.call("add_blessing", &"happy-harp")
	rs.call("advance")
	var ids: Array = []
	for c in rs.call("offer_blessings"):
		ids.append(str(c["id"]))
	t.eq(ids, ["come-little-sheep", "a-friend-comes-along", "quick-feet"], "a held card is replaced by the next one")
	rs.free()


func _old_saves(t: TestRunner) -> void:
	for id in ["smooth-stones", "song-of-courage", "hidden-in-the-rock", "faithful-friend", "goliaths-sword", "mighty-men", "mercy"]:
		t.falsy(BalanceData.blessing_card(StringName(id)).is_empty(), "%s from an older save still loads" % id)
		t.truthy(U.stack(RunModel.Mode.NORMAL, id).blessing_modifiers.size() == 1, "...and still works")


func _merging(t: TestRunner) -> void:
	var ms: ModifierStack = ModifierStack.new()
	for id in ["mighty-man", "a-friend-comes-along", "goliaths-sword-thorns", "goliaths-sword-ropes", "michals-warning", "watchmen", "the-egyptian-guide", "come-little-sheep", "open-door"]:
		ms.add_blessing(BalanceData.blessing_card(StringName(id)))
	t.eq(int(ms.feature(&"companionCount", 0)), 2, "two companions from two cards")
	t.eq(ms.feature(&"companionThrowsStones", false), true, "a flag stays on")
	t.eq(ms.feature(&"actionClearsObstacles", []), ["thorns", "ropes"], "both Sword cards work")
	t.near(float(ms.feature(&"enemyTelegraphSec", 0.0)), 2.0, "warning glows add up to two seconds at most")
	t.near(float(ms.feature(&"gatherRadiusMult", 1.0)), 2.5, "a reach multiplies, up to two and a half times")
	t.near(float(ms.feature(&"hitWindowMult", 1.0)), 1.0, "nothing where no card is held")
	t.eq(BalanceData.blessing_card(&"goliaths-sword-thorns")["modifiers"]["actionClearsObstacles"], ["thorns"], "joining does not change the card data")
	var fast: ModifierStack = ModifierStack.new()
	for id in ["quick-feet", "slip-away", "feet-like-a-deer", "through-the-camp", "run-to-ziklag"]:
		fast.add_blessing(BalanceData.blessing_card(StringName(id)))
	t.near(fast.apply(&"walk-speed", 100.0), 173.0, "walking never gets faster than 1.73 times")
	var close: ModifierStack = ModifierStack.new()
	for id in ["captain-of-the-cave", "come-home-together", "shepherds-staff"]:
		close.add_blessing(BalanceData.blessing_card(StringName(id)))
	t.near(close.apply(&"follow-distance", 100.0), 49.0, "followers never come closer than about half")


## Every card on offer changes something the next played stage really asks for.
func _relevant(t: TestRunner) -> void:
	for mode in MODES:
		for ch in range(1, 6):
			var defs: Array[StageDef] = _defs(ch, mode)
			for i in defs.size():
				if not defs[i].blessing_after:
					continue
				var j: int = i + 1
				while defs[j].type == &"cutscene":
					j += 1
				var ms: SpyStack = SpyStack.new(mode)
				for id in defs[i].blessing_cards:
					ms.add_blessing(BalanceData.blessing_card(id))
				var s: StageBase = _stage(String(defs[j].id), mode, "", ms)
				s.begin()
				# David wanders about and presses OK.
				for k in 250:
					if s.is_finished():
						break
					if s is StagePlayBase:
						(s as StagePlayBase).input_dir = Vector2.from_angle(float(k) * 0.05)
					s.tick(0.1)
					if k % 5 == 0:
						s.on_action_tap()
					if k % 50 == 49:
						s.on_action_hold()
				for id in defs[i].blessing_cards:
					for k in (BalanceData.blessing_card(id)["modifiers"] as Dictionary):
						var key: StringName = StringName(str(k))
						key = BlessingModifier.MULT_MAP.get(key, BlessingModifier.ADD_MAP.get(key, key))
						# Hearts are given back by the run; the rest are read on a hit or a find and have their own checks.
						if key in [&"heart-regen", &"stun-time", &"harpRings", &"actionClearsObstacles", &"markWrongDoors", &"soldierRestSec", &"throwWindowSec", &"notice-time", &"enemyTelegraphSec"]:
							continue
						t.truthy(ms.asked.has(key), "%s %s: %s (%s) is used in %s" % [defs[i].id, RunModel.mode_key(mode), id, k, defs[j].id])


func _chapter1(t: TestRunner) -> void:
	var n: RunModel.Mode = RunModel.Mode.NORMAL
	var plain: StageBoss = _stage("1-3-lion", n) as StageBoss
	var saved: StageBoss = _stage("1-3-lion", n, "save-the-lamb") as StageBoss
	t.eq(saved.hits_to_drop, plain.hits_to_drop - 1, "Save the Lamb: one hit sooner")
	var harp: StageRhythm = _stage("1-6-harp", n) as StageRhythm
	t.eq((_stage("1-6-harp", n, "strong-strings") as StageRhythm).strings_max, harp.strings_max + 1, "Strong Strings: one more string")
	t.near((_stage("1-6-harp", n, "skilful-hands") as StageRhythm)._window_px, harp._window_px * 1.3, "Skilful Hands: a wider window")
	var peace: StageRhythm = _stage("1-6-harp", n, "song-of-peace") as StageRhythm
	t.near(peace._step_gain, harp._step_gain * 1.5, "Song of Peace: brightens faster")
	t.near(peace._dim_step, harp._step_gain, "...and dims as before")
	t.eq(peace._dim_amount, harp._dim_amount, "...for missed notes too")
	var l: RunModel.Mode = RunModel.Mode.LAMB
	t.eq((_stage("1-6-harp", l, "starry-song") as StageRhythm)._stars, 30, "Starry Song: more stars")
	t.near((_stage("1-2-night-2", l, "come-little-sheep") as StageProtectFlock)._rescue_radius, (_stage("1-2-night-2", l) as StageProtectFlock)._rescue_radius * 2.0, "Come, Little Sheep: twice the reach")
	var arms: StageBoss = _stage("1-4-bear", l, "open-arms") as StageBoss
	t.near(arms._gather_radius, (_stage("1-4-bear", l) as StageBoss)._gather_radius * 2.0, "Open Arms: twice the reach")
	t.truthy(arms._lamb_arrow == null, "no arrow without its card")
	for id in ["1-3-lion", "1-4-bear"]:
		var w: StageBoss = _stage(id, l, "where-is-the-lamb") as StageBoss
		w.begin()
		w.tick(0.1)
		t.truthy(w._lamb_arrow.visible, "%s: an arrow points to the lamb" % id)
		var near: ActorLamb = w.lambs[0]
		for lamb in w.lambs:
			if lamb.position.distance_to(w.david.position) < near.position.distance_to(w.david.position):
				near = lamb
		t.near(angle_difference(w._lamb_arrow.rotation, w.david.position.angle_to_point(near.position)), 0.0, "...the nearest one")
	var quiet: StagePlayBase = _stage("1-2-night-2", l) as StagePlayBase
	var happy: StagePlayBase = _stage("1-2-night-2", l, "happy-harp") as StagePlayBase
	t.root.add_child(quiet)
	t.root.add_child(happy)
	var a: int = quiet.world.get_child_count()
	var b: int = happy.world.get_child_count()
	quiet.play_harp_tap()
	happy.play_harp_tap()
	t.eq(happy.world.get_child_count() - b, quiet.world.get_child_count() - a + 3, "Happy Harp: three more rings")


func _chapter2(t: TestRunner) -> void:
	var n: RunModel.Mode = RunModel.Mode.NORMAL
	t.eq((_stage("2-2-camp", n) as StageSearch).person_to_guide(), -1, "no arrow without Jesse's Errand")
	var s: StageSearch = _stage("2-2-camp", n, "jesses-errand") as StageSearch
	var i: int = s.person_to_guide()
	t.truthy(s.targets.has(i), "Jesse's Errand points to a brother")
	s.begin()
	s.tick(0.1)
	t.truthy(s._guide.visible, "...with an arrow")
	s.found.append(i)
	t.eq(s.person_to_guide(), -1, "...only to one")
	for card in ["", "cheese-for-the-captain"]:
		var m: StageSearch = _stage("2-2-camp", n, card) as StageSearch
		t.eq(m._let_pass, card != "", "marchers let David pass only with the cheese (%s)" % card)
	var g: StageGoliath = _stage("2-6-goliath", n, "five-smooth-stones") as StageGoliath
	var g0: StageGoliath = _stage("2-6-goliath", n) as StageGoliath
	g._enter_glow()
	g0._enter_glow()
	t.near(g._phase_left, g0._phase_left + 0.75, "Five Smooth Stones: a longer moment to throw")
	g._enter_laugh(false)
	g0._enter_laugh(false)
	t.near(g._phase_left, g0._phase_left, "...with the same laugh before it")


func _chapter3(t: TestRunner) -> void:
	var n: RunModel.Mode = RunModel.Mode.NORMAL
	t.near((_stage("3-5-day-2", n, "goliaths-sword-reach") as StagePlayBase).spear_reach, (_stage("3-5-day-2", n) as StagePlayBase).spear_reach * 1.3, "Goliath's Sword: a longer reach")
	var door: StageSurvivalCamp = _stage("3-5-day-3", RunModel.Mode.LAMB, "open-door") as StageSurvivalCamp
	t.near(door._welcome_reach, 1.6, "Open Door: people come from farther away")
	for spec in [["3-2-window", "the-bed-trick"], ["3-6-en-gedi", "quiet-steps"], ["3-8-camp", "deep-sleep"]]:
		var sharp: StageStealth = _stage(spec[0], n) as StageStealth
		var slow: StageStealth = _stage(spec[0], n, spec[1]) as StageStealth
		t.near(slow._notice_threshold(), sharp._notice_threshold() * 1.5, "%s: %s gives more time before David is noticed" % spec)
	var rest: Array = []
	for card in ["", "shelter-in-the-cave"]:
		var c: StageSurvivalCamp = _stage("3-5-day-3", n, card) as StageSurvivalCamp
		c.begin()
		c.soldiers[0].courage = 3
		c._strike_soldier(c.soldiers[0])
		rest.append(c.soldiers[0].timer)
	t.near(rest[1], rest[0] + 2.0, "Shelter in the Cave: a soldier who is hit stays back two seconds longer")
	for mode in MODES:
		t.truthy((_stage("3-8-camp", mode) as StageStealth).thorns.size() > 0, "%s: Saul's camp has thorns for the Sword" % RunModel.mode_key(mode))
		var z: StageZiklag = _stage("3-9-ziklag", mode) as StageZiklag
		t.truthy(z.ropes.any(func(x: Variant) -> bool: return x != null), "%s: Ziklag has ropes for the Sword" % RunModel.mode_key(mode))


func _chapter4(t: TestRunner) -> void:
	var n: RunModel.Mode = RunModel.Mode.NORMAL
	var p: StagePatience = _stage("4-4-rephaim", n) as StagePatience
	var ask: StagePatience = _stage("4-4-rephaim", n, "ask-the-lord") as StagePatience
	t.eq(ask._false_limit, p._false_limit + 1, "Ask the LORD: one more mistake")
	var far: StagePatience = _stage("4-4-rephaim", n, "behind-the-trees") as StagePatience
	t.eq(far._miss_limit, p._miss_limit + 1, "Behind the Trees: one more missed sign")
	t.near(far.foes[0].position.x, p.foes[0].position.x + StagePatience.CREEP_PX, "...because they start one step farther away")
	t.truthy(far.foes[-1].position.x < 1900.0, "...and still on the screen")
	var ears: StagePatience = _stage("4-4-rephaim", n, "listening-ears") as StagePatience
	t.near(ears.window_sec, p.window_sec * 1.35, "Listening Ears: a longer sign")
	p._start_push()
	ears._start_push()
	t.near(ears.window_sec, p.window_sec * 1.35, "...after every march")
	var l: RunModel.Mode = RunModel.Mode.LAMB
	t.near((_stage("4-4-rephaim", l, "hear-us-lord") as StagePatience).delay_range.y, (_stage("4-4-rephaim", l) as StagePatience).delay_range.y * 0.5, "Hear Us, LORD: a shorter wait")
	t.near((_stage("4-4-well", l, "deep-bucket") as StageBattle)._draw_sec, (_stage("4-4-well", l) as StageBattle)._draw_sec * 0.5, "Deep Bucket: twice as fast")
	var rest: Array = []
	for card in ["", "like-rushing-water"]:
		var w: StageBattle = _stage("4-4-well", n, card) as StageBattle
		w.begin()
		w.soldiers[0].courage = 3
		w._strike_soldier(w.soldiers[0], w.david.position)
		rest.append(w.soldiers[0].timer)
	t.near(rest[1], rest[0] + 2.0, "Like Rushing Water: a Philistine who is hit stays back two seconds longer")
	var ark: StageRhythm = _stage("4-5-ark", n) as StageRhythm
	var dance: StageRhythm = _stage("4-5-ark", n, "linen-ephod") as StageRhythm
	ark.hits = 1
	dance.hits = 1
	ark._add_figure()
	dance._add_figure()
	t.eq([ark.dancers, dance.dancers], [1, 2], "Linen Ephod: two dancers a step")
	t.truthy(dance._max_dancers > ark._max_dancers, "...and room for more of them")
	var music: StageRhythm = _stage("4-5-ark", n, "shouts-and-trumpets") as StageRhythm
	for k in 60:
		for r in [ark, dance, music]:
			r.hits = k + 2
			r._add_figure()
	t.truthy(music.musicians > ark.musicians, "Shouts and Trumpets: more musicians")
	for r in [dance, music]:
		t.truthy(r.dancers <= ActorParade.FIGURE_HARD_CAP and r.musicians <= ActorParade.FIGURE_HARD_CAP, "the parade stays within its limit")
	var q: StageSearch = _stage("5-3-lo-debar", n, "zibas-help") as StageSearch
	var first: int = q.person_to_guide()
	t.truthy(first >= 0, "Ziba's Help points to someone")
	q.villagers[first].talked = true
	t.truthy(q.person_to_guide() != first, "...and then to the next person")
	var doors: StageSearch = _stage("5-3-lo-debar", n, "for-jonathans-sake") as StageSearch
	doors.begin()
	doors._talk(0)
	for h in doors.houses.size():
		t.eq(doors.houses[h].knocked, h != doors.target_house, "door %d is marked only if it is wrong" % h)
	var plain: StageSearch = _stage("5-3-lo-debar", n) as StageSearch
	plain.begin()
	plain._talk(0)
	t.falsy(plain.houses.any(func(x: Variant) -> bool: return x.knocked), "no door is marked without the card")


## In Lamb mode the friend walks along in every played stage of the chapter, not only in the next one.
func _lamb_companion(t: TestRunner) -> void:
	for id in ["1-2-night-3", "1-3-lion", "1-4-bear", "3-2-window", "3-5-day-2", "3-6-en-gedi", "3-8-camp", "4-4-rephaim"]:
		var card: String = "the-kings-men" if id.begins_with("4") else "a-friend-comes-along"
		var s: StagePlayBase = _stage(id, RunModel.Mode.LAMB, card) as StagePlayBase
		s.begin()
		t.eq(s.companion_count(), 1, "%s: a friend walks with David" % id)
	var sneak: StagePlayBase = _stage("3-6-en-gedi", RunModel.Mode.NORMAL, "mighty-man") as StagePlayBase
	sneak.begin()
	t.eq(sneak.companion_count(), 0, "David is alone beside Saul in Normal")


func _stealth_hint(t: TestRunner) -> void:
	for spec in [["3-2-window", "show-the-way", RunModel.Mode.LAMB], ["3-6-en-gedi", "deep-in-the-cave", RunModel.Mode.NORMAL], ["3-6-en-gedi", "deep-in-the-cave", RunModel.Mode.LAMB], ["3-8-camp", "abishai-goes-too", RunModel.Mode.NORMAL], ["3-8-camp", "abishai-goes-too", RunModel.Mode.LAMB]]:
		var s: StageStealth = _stage(spec[0], spec[2], spec[1]) as StageStealth
		s.begin()
		U.run_for(s, 0.5)
		t.eq(s.hint_uses, 1, "%s: %s shows the arrow" % [spec[0], spec[1]])
		t.truthy(s.hint_arrow.visible, "...on the screen")


## Cards about fighting are offered only where the next stage, with that mode's own numbers, makes them true.
func _fight_cards_by_mode(t: TestRunner) -> void:
	for mode in MODES:
		for ch in range(1, 6):
			var defs: Array[StageDef] = _defs(ch, mode)
			for i in defs.size():
				for id in defs[i].blessing_cards:
					var m: Dictionary = BalanceData.blessing_card(id)["modifiers"]
					var j: int = i + 1
					while defs[j].type == &"cutscene":
						j += 1
					var tag: String = "%s %s in %s" % [RunModel.mode_key(mode), id, defs[j].id]
					if m.has("soldierRestSec"):
						t.truthy(defs[j].param_int("courage", 1) > 1, "%s: soldiers survive a hit" % tag)
					if m.has("companionThrowsStones") or m.has("enemyTelegraphSec") or m.has("patrolNoticeTimeMult"):
						t.truthy(mode != RunModel.Mode.LAMB, "%s: there are enemies" % tag)
	for mode in [RunModel.Mode.NORMAL, RunModel.Mode.SHEPHERD, RunModel.Mode.HARD]:
		for spec in [["3-5-day-3", "watchmen"], ["3-9-ziklag", "the-egyptian-guide"]]:
			var plain: float = _alarm_sec(spec[0], mode, "")
			var warned: float = _alarm_sec(spec[0], mode, spec[1])
			t.truthy(plain < 10.0 and warned >= plain + 0.8 and warned < 10.0, "%s %s: %s gives time before an attack (%.1f, %.1f)" % [spec[0], RunModel.mode_key(mode), spec[1], plain, warned])


## Seconds until a soldier close to David goes for him.
func _alarm_sec(id: String, mode: RunModel.Mode, card: String) -> float:
	var s: StagePlayBase = _stage(id, mode, card) as StagePlayBase
	s.begin()
	var soldiers: Array = s.get("soldiers")
	var sec: float = 0.0
	while sec < 10.0:
		s.david.position = soldiers[0].position + Vector2(-200.0, 0.0)
		s.tick(0.05)
		sec += 0.05
		if soldiers[0].is_hunting():
			break
	return sec


func _mode_change_on_a_pick(t: TestRunner) -> void:
	var rs: Node = U.new_run_state()
	var offered: Array = []
	rs.connect("blessing_offered", func(cards: Array) -> void:
		offered.clear()
		for c in cards:
			offered.append(str(c["id"])))
	var save: Dictionary = RunModel.new().to_dict()
	save.merge({"chapter": 1, "stage_id": "1-2-night-2", "offer": ["watchful-eyes", "song-in-the-night", "still-waters"]}, true)
	rs.call("resume_run", save, RunModel.Mode.NORMAL)
	t.eq(offered, ["watchful-eyes", "song-in-the-night", "still-waters"], "the same cards after coming back")
	rs.call("resume_run", save, RunModel.Mode.LAMB)
	t.eq(offered, ["come-little-sheep", "a-friend-comes-along", "happy-harp"], "the gentle cards when the mode is now Lamb")
	save["offer"] = ["hidden-in-the-rock", "mercy", "strength-of-the-lord"]
	rs.call("resume_run", save, RunModel.Mode.NORMAL)
	t.eq(offered, ["watchful-eyes", "song-in-the-night", "still-waters"], "a pick saved by an older version shows the new cards")
	rs.free()
