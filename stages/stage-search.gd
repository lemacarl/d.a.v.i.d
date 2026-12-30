class_name StageSearch
extends StagePlayBase
## Stage type `search` (4.7, Lo-debar). David walks the village (D-pad) and talks to the villagers with OK
## when he stands near one. They are met in a chain: talking to the next villager in the chain points the way
## to the following one, the last one points to Mephibosheth's house. There are no hint words (the script has
## none): the hint is a pointing arrow over the villager and a soft guide arrow beside David. OK beside a
## villager who is not next in the chain, or one already met, shows that arrow again. No enemies, never fails.
## Once every villager has been met, reaching the house wins: the `win` event lines play and the `visual`
## cue (long table in the palace) swaps the village for the long-table scene.
## Params: walkSpeed, villagers (default 4), hints (optional list of villager numbers: the chain order),
## goal. Events: `enter`, `win`.
##
## Clue mode (`clueLines` given, one data line id per villager): no chain and no free pointing. Talking to a
## villager (in any order) says that villager's clue. The goal is worked out from the clues:
##  - Houses (`houses` [{spot [fx, fy], door "blue"|"red"|"green"|"yellow"}], `targetHouse`): OK at a door
##    knocks. The right door wins; a wrong one says the next of `wrongLines` and its door goes dark. After
##    `guideAfterWrong` wrong knocks (-1 never, 0 from the start) the soft guide arrow points at the right
##    door. `landmarks` [{kind "well"|"tree"|"tent", spot}] give the clues something to point at.
##  - People (`findPeople` {targets [villager numbers]}): the villagers are soldiers in a busy camp
##    (`soldiers` true) and the targets wear their own robes (`targetRobes`, ActorVillager robe numbers).
##    Talking to every target wins. `marchers` {rows [fy...], count, speed, gapPx, pushPx} are ranks of
##    soldiers marching across the field; walking into one pushes David back (never a hit).
##  - `timeLimitSec`: a HUD clock; at zero the stage fails with `timeout` where the mode allows it
##    (Shepherd and Lamb ignore the clock).
## Never a hit, never a fail except the timeout.
## An OK badge shows over whoever (or whichever door) OK would act on now, until it has been tried.

const VILLAGER_MAX: int = 6
const TALK_REACH: float = 150.0
const HOUSE_REACH: float = 130.0
const POINT_SEC: float = 4.0
const GUIDE_IDLE_SEC: float = 8.0
const GUIDE_RADIUS: float = 110.0
const DEFAULT_WALK: float = 240.0
const CHAIR_COUNT: int = 8
## Villager spots as fractions of the field, then the house and David's start.
const SPOTS: Array[Vector2] = [Vector2(0.22, 0.66), Vector2(0.38, 0.3), Vector2(0.54, 0.72), Vector2(0.7, 0.3), Vector2(0.32, 0.88), Vector2(0.62, 0.12)]
const HOUSE_SPOT: Vector2 = Vector2(0.9, 0.62)
const START_SPOT: Vector2 = Vector2(0.07, 0.5)

var villagers: Array[ActorVillager] = []
var house: ActorVillagerHouse = null
var talked_count: int = 0
var chain: Array[int] = []
var table_shown: bool = false

var _village: Node2D = null
var _table: Node2D = null
var _guide: Polygon2D = null
var _pointer: Polygon2D = null
var _point_left: float = 0.0
var _point_owner: int = -1

## Clue mode.
var clue_mode: bool = false
var houses: Array[ActorVillagerHouse] = []
var target_house: int = 0
var wrong_knocks: int = 0
var guide_after_wrong: int = -1
var targets: Array[int] = []
var found: Array[int] = []
var marchers: Array[ActorVillager] = []
var time_left: float = -1.0
## The clock waits until the host has shown the entry lines (the player first reads who to find).
var _clock_gated: bool = false
var _gate_held: float = 0.0
const CLOCK_HOLD_MAX_SEC: float = 10.0
var _clue_ids: Array = []
var _wrong_ids: Array = []
var _wrong_next: int = 0
var _march_speed: float = 0.0
var _march_push: float = 0.0
## Cheese for the Captain: the ranks let David through.
var _let_pass: bool = false
var _march_dir: Array[float] = []
var _shown_sec: int = -1
var _timed_out: bool = false
var _ok_badge: Node2D = null
const DOOR_COLORS: Dictionary = {"blue": Color(0.2, 0.35, 0.75), "red": Color(0.7, 0.18, 0.15), "green": Color(0.2, 0.5, 0.25), "yellow": Color(0.85, 0.7, 0.2)}
const MARCH_RADIUS: float = 70.0


func setup(stage_def: StageDef, run_model: RunModel, stack: ModifierStack) -> void:
	super(stage_def, run_model, stack)
	_walk_speed_base = def.param_float("walkSpeed", DEFAULT_WALK)
	talked_count = 0
	table_shown = false
	_point_left = 0.0
	_point_owner = -1
	villagers.clear()
	chain.clear()
	houses.clear()
	found.clear()
	targets.clear()
	marchers.clear()
	_march_dir.clear()
	wrong_knocks = 0
	_wrong_next = 0
	_shown_sec = -1
	_timed_out = false
	var n: int = clampi(def.param_int("villagers", 4), 1, VILLAGER_MAX)
	_clue_ids = def.param_array("clueLines")
	clue_mode = not _clue_ids.is_empty()
	_wrong_ids = def.param_array("wrongLines")
	guide_after_wrong = def.param_int("guideAfterWrong", -1)
	time_left = def.param_float("timeLimitSec", -1.0) if timer_enabled() else -1.0
	_make_chain(n)
	backdrop.color = Color(0.55, 0.72, 0.85)
	_village = Node2D.new()
	world.add_child(_village)
	StageUtil.make_rect(_village, Rect2(0, 330, StageUtil.SCREEN.x, 750), Color(0.62, 0.55, 0.38), &"ground")
	_build_landmarks()
	var hs: Array = def.param_array("houses") if clue_mode else []
	if hs.is_empty():
		house = ActorVillagerHouse.new()
		house.position = field_point(HOUSE_SPOT)
		_village.add_child(house)
		if not clue_mode or def.param_dict("findPeople").is_empty():
			houses.append(house)
		else:
			house.visible = false
		target_house = 0
	else:
		target_house = clampi(def.param_int("targetHouse", 0), 0, hs.size() - 1)
		for h in hs:
			var hd: Dictionary = BalanceData.as_dict(h)
			var hv: ActorVillagerHouse = ActorVillagerHouse.new()
			hv.position = field_point(_frac(hd.get("spot", [0.9, 0.62])))
			hv.door = DOOR_COLORS.get(str(hd.get("door", "")), ActorVillagerHouse.DOOR) as Color
			_village.add_child(hv)
			houses.append(hv)
		house = houses[target_house]
	var spots: Array = def.param_array("villagerSpots")
	var soldiers: bool = def.param_bool("soldiers", false)
	for t in def.param_array("findPeople.targets"):
		if int(t) >= 0 and int(t) < n and not targets.has(int(t)):
			targets.append(int(t))
	var robes: Array = def.param_array("targetRobes")
	for i in n:
		var v: ActorVillager = ActorVillager.new()
		v.robe_index = i
		v.soldier = soldiers
		if soldiers:
			v.robe_index = ActorVillager.SOLDIER_ROBE
			var ti: int = targets.find(i)
			if ti >= 0 and ti < robes.size():
				v.robe_index = int(robes[ti])
		v.position = field_point(_frac(spots[i])) if i < spots.size() else field_point(SPOTS[i])
		_village.add_child(v)
		villagers.append(v)
	_build_marchers()
	_guide = StageUtil.make_arrow(world, Color(1.0, 0.88, 0.45, 0.85))
	_pointer = StageUtil.make_arrow(world, Color(1.0, 0.95, 0.6, 0.95))
	_pointer.scale = Vector2(1.6, 1.6)
	_pointer.visible = false
	_ok_badge = StageUtil.make_ok_badge(world)
	_build_table()
	david.position = field_point(START_SPOT)
	world.move_child(david, -1)


func _on_begin() -> void:
	spawn_companion_if_blessed()
	_apply_visuals(play_event(&"enter"))
	_clock_gated = wait_for_lines
	_gate_held = 0.0
	if time_left >= 0.0:
		_shown_sec = int(ceilf(time_left))
		report_counter(&"time", _shown_sec)


func on_lines_drained() -> void:
	_clock_gated = false


static func _frac(v: Variant) -> Vector2:
	if v is Array and (v as Array).size() >= 2:
		return Vector2(float((v as Array)[0]), float((v as Array)[1]))
	return Vector2(0.5, 0.5)


## Wells, trees and tents the clues talk about (scenery: David walks past them).
func _build_landmarks() -> void:
	for l in def.param_array("landmarks"):
		var ld: Dictionary = BalanceData.as_dict(l)
		var at: Vector2 = field_point(_frac(ld.get("spot", [0.5, 0.5])))
		match str(ld.get("kind", "")):
			"well":
				StageUtil.make_rect(_village, Rect2(at - Vector2(70, 40), Vector2(140, 80)), Color(0.3, 0.5, 0.8), &"water-pool")
			"tree":
				var tr: ActorTree = ActorTree.new()
				tr.tree_height = 280.0
				tr.position = at
				_village.add_child(tr)
			"tent":
				var tn: Polygon2D = Polygon2D.new()
				tn.polygon = PackedVector2Array([Vector2(-110, 0), Vector2(0, -150), Vector2(110, 0)])
				tn.color = Color(0.75, 0.68, 0.52)
				tn.position = at
				tn.set_meta(&"role", &"tent")
				_village.add_child(tn)


## Ranks of soldiers marching across the camp (they push David aside; never a hit).
func _build_marchers() -> void:
	var cfg: Dictionary = def.param_dict("marchers")
	var rows: Array = cfg.get("rows", []) as Array
	if rows.is_empty():
		return
	var count: int = clampi(int(cfg.get("count", 3)), 1, 8)
	var gap: float = float(cfg.get("gapPx", 240.0))
	_march_speed = float(cfg.get("speed", 150.0))
	_march_push = float(cfg.get("pushPx", 140.0))
	_let_pass = bool(get_feature(&"marchersLetPass", false))
	for r in rows.size():
		var y: float = field_point(Vector2(0.5, float(rows[r]))).y
		var dir: float = 1.0 if r % 2 == 0 else -1.0
		for i in count:
			var m: ActorVillager = ActorVillager.new()
			m.soldier = true
			m.robe_index = ActorVillager.SOLDIER_ROBE
			m.position = Vector2(FIELD.position.x + float(i) * gap + float(r) * gap * 0.5, y)
			_village.add_child(m)
			marchers.append(m)
			_march_dir.append(dir)


static func field_point(frac: Vector2) -> Vector2:
	return FIELD.position + Vector2(FIELD.size.x * frac.x, FIELD.size.y * frac.y)


## The chain order: `hints` as villager numbers when it is a valid list, otherwise 0, 1, 2 ...
func _make_chain(n: int) -> void:
	var raw: Array = def.param_array("hints")
	var seen: Dictionary = {}
	for h in raw:
		if (h is int or h is float) and int(h) >= 0 and int(h) < n and not seen.has(int(h)):
			seen[int(h)] = true
			chain.append(int(h))
	if chain.size() != n:
		chain.clear()
		for i in n:
			chain.append(i)


func _build_table() -> void:
	_table = Node2D.new()
	_table.visible = false
	world.add_child(_table)
	StageUtil.make_rect(_table, Rect2(0, 0, StageUtil.SCREEN.x, StageUtil.SCREEN.y), Color(0.45, 0.32, 0.3), &"ground")
	StageUtil.make_rect(_table, Rect2(260, 420, 1400, 240), Color(0.55, 0.36, 0.2), &"table")
	for i in CHAIR_COUNT:
		var cx: float = 360.0 + float(i / 2) * 400.0
		var cy: float = 350.0 if i % 2 == 0 else 690.0
		StageUtil.make_rect(_table, Rect2(cx, cy, 90, 60), Color(0.35, 0.22, 0.15), &"seat")
		StageUtil.make_disc(_table, Vector2(cx + 45.0, 540.0 + (0.0 if i % 2 == 0 else 20.0)), 28.0, Color(0.9, 0.85, 0.7))


# ---- Play ----------------------------------------------------------------------------------------------

## The chain target now: a villager number, or -1 when every villager has been met (the house).
func current_target() -> int:
	return chain[talked_count] if talked_count < chain.size() else -1


func target_position() -> Vector2:
	var t: int = current_target()
	return house.position if t < 0 else villagers[t].position


func on_action_tap() -> void:
	if _finished:
		return
	if clue_mode:
		_clue_tap()
		return
	var best: int = _villager_in_reach()
	if best < 0:
		return
	request_sfx(&"pickup")
	if best == current_target():
		villagers[best].talked = true
		talked_count += 1
		house.open = talked_count >= chain.size()
	_point_from(best)


## The nearest villager close enough to talk to, or -1.
func _villager_in_reach() -> int:
	var best: int = -1
	var best_d: float = TALK_REACH * float(get_feature(&"talkReachMult", 1.0))
	for i in villagers.size():
		var d: float = villagers[i].position.distance_to(david.position)
		if d <= best_d:
			best_d = d
			best = i
	return best


## The nearest door close enough to knock on (clue mode with houses), or -1.
func _door_in_reach() -> int:
	var best: int = -1
	var best_d: float = HOUSE_REACH
	if not clue_mode or not targets.is_empty():
		return best
	for i in houses.size():
		var d: float = houses[i].position.distance_to(david.position)
		if d <= best_d:
			best_d = d
			best = i
	return best


## The badge sits over what OK would act on (a villager comes before a door, as in `_clue_tap`).
func _update_badge() -> void:
	var v: int = _villager_in_reach()
	var h: int = _door_in_reach() if v < 0 else -1
	_ok_badge.visible = (v >= 0 and not villagers[v].talked) or (h >= 0 and not houses[h].knocked)
	if not _ok_badge.visible:
		return
	_ok_badge.position = villagers[v].position + Vector2(0.0, -190.0) if v >= 0 else houses[h].position + Vector2(0.0, -150.0)
	_ok_badge.scale = Vector2.ONE * (1.0 + 0.08 * sin(elapsed * 6.0))


## The talking villager points toward what David should find next.
func _point_from(i: int) -> void:
	if _point_owner >= 0:
		villagers[_point_owner].bubble = false
	_point_owner = i
	villagers[i].bubble = true
	_point_left = POINT_SEC


func _step(delta: float) -> void:
	_update_badge()
	if clue_mode:
		_clue_step(delta)
		return
	_update_arrows(delta)
	if talked_count >= chain.size() and house.position.distance_to(david.position) <= HOUSE_REACH:
		_finish()


func _update_arrows(delta: float) -> void:
	var to: Vector2 = target_position()
	var dir: Vector2 = (to - david.position).normalized()
	_guide.visible = talked_count > 0 or elapsed >= GUIDE_IDLE_SEC
	_guide.position = david.position + dir * GUIDE_RADIUS + Vector2(0.0, -40.0)
	_guide.rotation = dir.angle()
	_guide.modulate.a = 0.55 + 0.35 * sin(elapsed * 5.0)
	if _point_left > 0.0:
		_point_left -= delta
		var src: Vector2 = villagers[_point_owner].position
		var pd: Vector2 = (to - src).normalized()
		_pointer.visible = true
		_pointer.position = src + Vector2(0.0, -250.0)
		_pointer.rotation = pd.angle()
		if _point_left <= 0.0:
			_pointer.visible = false
			villagers[_point_owner].bubble = false
			_point_owner = -1


func _finish() -> void:
	_ok_badge.visible = false
	if time_left >= 0.0:
		report_counter(&"time", -1)
	var rest: Array = play_event(&"win")
	for b in rest:
		if b is Dictionary and str((b as Dictionary).get("type", "")) == "visual":
			var cue: String = str((b as Dictionary).get("cue", ""))
			if cue.contains("table"):
				_show_table(cue)
	win()


## The palace with its long table. The 3D view builds its own from the cue; the flat one is drawn without it.
func _show_table(cue: String) -> void:
	table_shown = true
	_village.visible = false
	_guide.visible = false
	_pointer.visible = false
	david.visible = false
	for c in _companions:
		c.visible = false
	_table.visible = not View3D.active
	StageUtil.set_backdrop(backdrop, cue)


# ---- Clue mode ------------------------------------------------------------------------------------------

## OK: talk to the nearest villager in reach, else knock on the nearest door in reach.
func _clue_tap() -> void:
	var best: int = _villager_in_reach()
	if best >= 0:
		_talk(best)
		return
	var hb: int = _door_in_reach()
	if hb >= 0:
		knock(hb)


## Talks to villager `i`: the clue (or the brother's greeting) and a speech bubble.
func _talk(i: int) -> void:
	# Talking means the prompt has been read: the clock starts.
	_clock_gated = false
	request_sfx(&"pickup")
	villagers[i].talked = true
	if _point_owner >= 0:
		villagers[_point_owner].bubble = false
	_point_owner = i
	villagers[i].bubble = true
	_point_left = POINT_SEC
	if i < _clue_ids.size():
		var l: Dictionary = LineBook.line(StringName(str(_clue_ids[i])))
		if not l.is_empty():
			emit_story_line(l)
	if targets.is_empty() and bool(get_feature(&"markWrongDoors", false)):
		# For Jonathan's Sake: the wrong doors go dark after the first clue.
		for h in houses.size():
			houses[h].knocked = houses[h].knocked or h != target_house
	if targets.has(i) and not found.has(i):
		found.append(i)
		talked_count = found.size()
		if found.size() >= targets.size():
			_finish()


## Knocks on house `i`. The right door wins; a wrong one goes dark and says so.
func knock(i: int) -> void:
	if _finished or i < 0 or i >= houses.size() or not targets.is_empty():
		return
	request_sfx(&"bump")
	if i == target_house:
		house.open = true
		_finish()
		return
	if houses[i].knocked:
		return
	houses[i].knocked = true
	wrong_knocks += 1
	if not _wrong_ids.is_empty():
		var l: Dictionary = LineBook.line(StringName(str(_wrong_ids[_wrong_next % _wrong_ids.size()])))
		_wrong_next += 1
		if not l.is_empty():
			emit_story_line(l)


## True when the soft guide arrow may point the way (after enough wrong knocks, or always in Lamb).
func guide_shown() -> bool:
	if run != null and run.mode == RunModel.Mode.LAMB:
		return true
	return guide_after_wrong >= 0 and wrong_knocks >= guide_after_wrong


## Jesse's Errand and Ziba's Help: the villager the guide arrow points to, or -1. In the camp the nearest
## brother until as many are found as the Blessing guides to; in the village the nearest person not asked yet.
func person_to_guide() -> int:
	var n: int = int(get_feature(&"guideToPerson", 0))
	if n <= 0 or (not targets.is_empty() and found.size() >= n):
		return -1
	var best: int = -1
	for i in villagers.size():
		if villagers[i].talked or (not targets.is_empty() and not targets.has(i)):
			continue
		if best < 0 or villagers[i].position.distance_to(david.position) < villagers[best].position.distance_to(david.position):
			best = i
	return best


## Where the guide points: the right door, or the nearest target nobody has found yet.
func clue_goal() -> Vector2:
	if targets.is_empty():
		return house.position
	var best: Vector2 = david.position
	var best_d: float = INF
	for t in targets:
		if found.has(t):
			continue
		var d: float = villagers[t].position.distance_to(david.position)
		if d < best_d:
			best_d = d
			best = villagers[t].position
	return best


func _clue_step(delta: float) -> void:
	if _point_left > 0.0:
		_point_left -= delta
		if _point_left <= 0.0 and _point_owner >= 0:
			villagers[_point_owner].bubble = false
			_point_owner = -1
	_pointer.visible = false
	var to: Vector2 = clue_goal()
	var dir: Vector2 = (to - david.position).normalized()
	var ask: int = -1 if guide_shown() else person_to_guide()
	if ask >= 0:
		dir = (villagers[ask].position - david.position).normalized()
	_guide.visible = (guide_shown() or ask >= 0) and dir != Vector2.ZERO
	_guide.position = david.position + dir * GUIDE_RADIUS + Vector2(0.0, -40.0)
	_guide.rotation = dir.angle()
	_guide.modulate.a = 0.55 + 0.35 * sin(elapsed * 5.0)
	_march(delta)
	if _clock_gated:
		_gate_held += delta
		if _gate_held >= CLOCK_HOLD_MAX_SEC:
			_clock_gated = false
	if time_left >= 0.0 and not _clock_gated:
		time_left = maxf(0.0, time_left - delta)
		var sec: int = int(ceilf(time_left))
		if sec != _shown_sec:
			_shown_sec = sec
			report_counter(&"time", sec)
		if time_left <= 0.0 and not _timed_out:
			_timed_out = true
			fail(&"timeout")


func _march(delta: float) -> void:
	var left: float = FIELD.position.x - 60.0
	var right: float = FIELD.end.x + 60.0
	for i in marchers.size():
		var m: ActorVillager = marchers[i]
		m.position.x += _march_dir[i] * _march_speed * delta
		if m.position.x > right:
			m.position.x = left
		elif m.position.x < left:
			m.position.x = right
		m.scale.x = _march_dir[i]
		if not _let_pass and m.position.distance_to(david.position) < MARCH_RADIUS:
			var side: float = 1.0 if david.position.y >= m.position.y else -1.0
			david.position = (david.position + Vector2(0.0, side * _march_push)).clamp(FIELD.position, FIELD.end)
			request_sfx(&"bump")
