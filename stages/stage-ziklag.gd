class_name StageZiklag
extends StageFight
## Stage type `boss`, variant `rescue` (3.9, Ziklag). The families sit tied in the raiders' camp. David unties one
## (OK beside it), it walks behind him in a line, and he leads it to his men on the left (`SAFE`), as he did with the
## people at Adullam. He is the one who protects: raiders come at him, and those he does not keep busy go for
## the families behind him. A raider who reaches one frightens it back to where it sat (event `scared`, the
## first time); it needs no untying again, David only has to fetch it. His spear (OK) drives raiders off; they
## come back after `raiderReturnSec` while families are still out there.
##
## `obstacles` (kind ropes, count n) draws a rope on n families. With Goliath's Sword (`clears_obstacle(ropes)`) OK
## cuts the nearest rope from `ropeRangePx`. Food heals hearts. The Mighty Men throw stones with David.
## Win: every family is safe, in every mode. Normal and Hard: `timeLimitSec` runs out -> fail(&"timeout").
## Lamb has no raiders.

const FAMILY_MAX: int = 6
const SAFE: Vector2 = Vector2(215, 560)
const SAFE_RADIUS: float = 150.0
const START: Vector2 = Vector2(400, 600)
const HOMES: Array[Vector2] = [Vector2(840, 300), Vector2(900, 800), Vector2(1190, 540), Vector2(1330, 240), Vector2(1600, 460), Vector2(1500, 810)]
## Raiders walk between these pairs until there is somebody to go for.
const BEATS: Array[int] = [2, 0, 3, 5, 4, 2, 1, 2, 0, 3, 5, 4]
## Where the families stand once they are home, back row first.
const SEATS: Array[Vector2] = [Vector2(-60, -60), Vector2(60, -70), Vector2(-5, 10), Vector2(-75, 85), Vector2(50, 95), Vector2(115, 20)]
const JOIN_PX: float = 110.0
const FREE_PX: float = 120.0
const SCARE_PX: float = 85.0
const GAP_PX: float = 92.0

var families: Array[ActorFamily] = []
## One entry per family; null where the family has no rope.
var ropes: Array[ActorRope] = []
var roped_count: int = 0
## The untied families behind David, first in line first.
var following: Array[ActorFamily] = []
var freed: int = 0
var rescued: int = 0
var family_total: int = 0
var scares: int = 0
var followers_added: int = 0
var time_left: float = 0.0
var food: int = 0

var _per_family: int = 1
var _time_limit: float = 0.0
var _timer_on: bool = false
var _last_counter: int = -2
var _return_sec: float = 0.0
var _away: Dictionary = {}
var _rope_range: float = 0.0
var _gated: bool = false
var _marker: ActorGoalMarker = null
var _tally: ActorGoalMarker = null


func setup(stage_def: StageDef, run_model: RunModel, stack: ModifierStack) -> void:
	super(stage_def, run_model, stack)
	families.clear()
	ropes.clear()
	following.clear()
	_away.clear()
	roped_count = 0
	freed = 0
	rescued = 0
	scares = 0
	followers_added = 0
	food = 0
	_last_counter = -2
	_gated = false
	_per_family = maxi(0, def.param_int("helperPerFamily", 1))
	_time_limit = def.param_float("timeLimitSec", 0.0)
	_timer_on = timer_enabled() and _time_limit > 0.0
	time_left = _time_limit
	_return_sec = def.param_float("raiderReturnSec", 5.0)
	_rope_range = def.param_float("ropeRangePx", 420.0)
	backdrop.color = Color(0.36, 0.3, 0.22)
	StageUtil.make_rect(world, Rect2(SAFE - Vector2(120, 120), Vector2(240, 240)), Color(0.45, 0.37, 0.27), &"goal-camp")
	david.position = START
	david.facing = Vector2.RIGHT
	_build_families()
	if enemies_enabled():
		for i in clampi(def.param_int("raiders", 0), 0, FIGHTER_MAX):
			_send(_new_soldier(&"raider"), _beat(i), 0.5)
	_marker = ActorGoalMarker.new()
	world.add_child(_marker)
	_tally = ActorGoalMarker.new()
	_tally.arrow = false
	_tally.total = family_total
	_tally.position = Vector2(300, 370)
	world.add_child(_tally)
	world.move_child(david, -1)
	_update_marker()


func _build_families() -> void:
	family_total = clampi(def.param_int("families", 0), 0, FAMILY_MAX)
	var rope_n: int = mini(_obstacle_count(&"ropes"), family_total)
	for i in family_total:
		var f: ActorFamily = ActorFamily.new()
		f.home = HOMES[i]
		f.position = HOMES[i]
		f.tone = i
		world.add_child(f)
		families.append(f)
		var rope: ActorRope = null
		# Ropes go on evenly spread families.
		if floori(float(i + 1) * float(rope_n) / float(family_total)) > floori(float(i) * float(rope_n) / float(family_total)):
			rope = ActorRope.new()
			rope.position = f.position
			world.add_child(rope)
			roped_count += 1
		ropes.append(rope)


func _beat(i: int) -> PackedVector2Array:
	var k: int = i * 2 % BEATS.size()
	return PackedVector2Array([HOMES[BEATS[k]] + Vector2(-90, 20), HOMES[BEATS[k + 1]] + Vector2(90, 20)])


## Number of obstacles of a kind in `obstacles` (`[{kind, count}]`).
func _obstacle_count(obstacle_kind: StringName) -> int:
	var n: int = 0
	for e in def.param_array("obstacles"):
		if e is Dictionary and str((e as Dictionary).get("kind", "")) == String(obstacle_kind):
			n += int((e as Dictionary).get("count", 1))
	return n


func _on_begin() -> void:
	_gated = wait_for_lines
	report_counter(&"time", int(ceilf(_time_limit)) if _timer_on else -1)
	food = _eat_food()
	spawn_companion_if_blessed()
	_apply_visuals(play_event(&"enter"))
	show_prompt("goalLine")


## The host line queue showed the entry lines: the timer and the raiders start now.
func on_lines_drained() -> void:
	_gated = false
	restore_prompt()


func _step(delta: float) -> void:
	_gated = _gated and david.position.distance_to(START) < 200.0
	_families_step(delta)
	if not _gated:
		_send_raiders(delta)
		_fight(delta)
		_timer_step(delta)
	if _finished:
		return
	_update_marker()
	if rescued >= family_total:
		_finish()


func _finish() -> void:
	_marker.visible = false
	var rest: Array = play_event(&"win")
	for b in rest:
		if b is Dictionary and str((b as Dictionary).get("type", "")) == "end-card":
			var l: Dictionary = LineBook.line(StringName(str((b as Dictionary).get("line", ""))))
			if not l.is_empty():
				emit_story_line(l)
	_apply_visuals(rest)
	win()


func _timer_step(delta: float) -> void:
	if not _timer_on:
		return
	time_left = maxf(0.0, time_left - delta)
	var shown: int = int(ceilf(time_left))
	if shown != _last_counter:
		_last_counter = shown
		report_counter(&"time", shown)
	if time_left <= 0.0:
		fail(&"timeout")


## The gold arrow: David's men while somebody follows him, else the nearest family.
func _update_marker() -> void:
	_tally.done = rescued
	var at: Vector2 = SAFE
	if following.is_empty():
		var best: float = INF
		for f in families:
			var d: float = f.position.distance_to(david.position)
			if not f.safe and d < best:
				best = d
				at = f.position
	_marker.position = at + Vector2(0, -95)


func _goal_prompt() -> String:
	return "goalLine" if following.is_empty() else "followLine"


# --- Families ---

func _nearest_tied(limit: float, roped_only: bool = false) -> int:
	var best: int = -1
	var best_d: float = limit
	for i in families.size():
		if families[i].freed or (roped_only and ropes[i] == null):
			continue
		var d: float = families[i].position.distance_to(david.position)
		if d <= best_d:
			best_d = d
			best = i
	return best


func on_action_tap() -> void:
	if _finished:
		return
	var idx: int = _nearest_tied(FREE_PX)
	if idx < 0 and spear_target() == null and clears_obstacle(&"ropes"):
		idx = _nearest_tied(_rope_range, true)
	if idx >= 0:
		free_family(idx)
		return
	if lamb_harp_mode():
		play_harp_tap()
		return
	super()


## Unties family `idx`: it gets up and follows David. Public for tests.
func free_family(idx: int) -> void:
	var f: ActorFamily = families[idx]
	if f.freed:
		return
	f.freed = true
	if ropes[idx] != null:
		ropes[idx].visible = false
	freed += 1
	following.append(f)
	request_sfx(&"pickup")
	if freed == 1:
		show_prompt("followLine")


func _families_step(delta: float) -> void:
	var home: bool = david.position.distance_to(SAFE) <= SAFE_RADIUS + 60.0
	var pace: float = walk_speed() * 1.06 * delta
	for f in families:
		if not f.freed or f.safe:
			continue
		var place: int = following.find(f)
		if place < 0:
			f.position = f.position.move_toward(f.home, walk_speed() * delta)
			if f.position.distance_to(david.position) <= JOIN_PX and not _raider_near(f.position):
				following.append(f)
				request_sfx(&"pickup")
			continue
		var ahead: Vector2 = david.position if place == 0 else following[place - 1].position
		if home:
			f.position = f.position.move_toward(SAFE, pace)
		elif f.position.distance_to(ahead) > GAP_PX * get_modifier(&"follow-distance", 1.0):
			f.position = f.position.move_toward(ahead, pace)
		if f.position.distance_to(SAFE) <= SAFE_RADIUS:
			_bring_home(f)
		elif _raider_near(f.position):
			following.erase(f)
			scares += 1
			request_sfx(&"bump")
			if scares == 1:
				_apply_visuals(play_event(&"scared"))


func _bring_home(f: ActorFamily) -> void:
	following.erase(f)
	f.safe = true
	f.position = SAFE + SEATS[rescued % SEATS.size()]
	f.queue_redraw()
	rescued += 1
	request_sfx(&"harp")
	if _per_family > 0:
		followers_added += _per_family
		add_followers(_per_family)


func _raider_near(p: Vector2) -> bool:
	for s in soldiers:
		if s.can_be_hit() and s.position.distance_to(p) <= SCARE_PX:
			return true
	return false


# --- Raiders ---

## Raiders go for the families in David's line, and walk their rounds while there is none. Those who were
## driven off come back from the right while families are still out there.
func _send_raiders(delta: float) -> void:
	for i in soldiers.size():
		var s: ActorSoldier = soldiers[i]
		if s.state == ActorSoldier.State.GONE:
			_away[i] = float(_away.get(i, _return_sec)) - delta
			if float(_away[i]) <= 0.0:
				_away.erase(i)
				var gate: Vector2 = Vector2(FIELD.end.x + 60.0, 220.0 + 160.0 * float(i % 4))
				_send(s, PackedVector2Array([gate, _beat(i)[0], _beat(i)[1]]))
			continue
		var prey: ActorFamily = null
		var best: float = INF
		for f in following:
			var d: float = f.position.distance_to(s.position)
			if d < best:
				best = d
				prey = f
		if prey != null:
			s.retarget(PackedVector2Array([prey.position]))
		elif s.route.size() == 1:
			s.retarget(_beat(i))
