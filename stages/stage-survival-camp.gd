class_name StageSurvivalCamp
extends StagePlayBase
## Stage type `survival-camp` (3.5, the cave of Adullam). Three days, one clear job each (`task`), no clock:
## the day ends when the job is done. A gold arrow always stands over the next place to go, and the pips
## over the cave show how much is left (`goal`).
##
##  - "gather" (day 1): David walks onto food and water to pick them up (up to `carryMax`) and brings them
##    to the cave. A spot that was used grows back after `spotSec`.
##  - "welcome" (day 2): people in trouble hide around the wilderness (`groups`). David walks up to them, they
##    follow him, and he brings them to the cave. A soldier who gets close to a group scares it back to
##    its hiding place.
##  - "guard" (day 3): Saul's soldiers have found the cave and come in waves (`waves`, soldiers in each).
##    David drives them off with his spear (`courage` hits each). One who reaches the cave scatters some of the
##    men (`scatterFraction`) and does not count, so another one comes.
##
## Soldiers (`soldiers` [{route [[fx, fy], ...], speed, sightPx}]) search the field on days 1 and 2. One who sees
## David in the open for `noticeSec` (notice-time) attacks him: each strike costs a heart (`hearts-zero` in
## `lose` replays the day). David is hidden by a brush (`hidingSpots`) or in the cave; OK jabs his spear, which
## sits a soldier down for a while. No soldiers when enemies are off (Lamb; its data also gives day 3
## another job).
##
## Men are `RunModel.followers`: they rise from `minMenAtDayStart` to `menAtDayEnd` as the job gets done, so day 3
## always ends with 400. Changes are reported through `follower_added` / `followers_scattered`.
## Events: `enter`, `new-follower` (the first people to join that day), `win`. Prompts (params): `goalLine` at the
## start, `alarmLine` at the first attack. Food (`take_food_bonus()`) heals hearts and shows on the HUD.

enum Task { GATHER, WELCOME, GUARD }

const SPOT_MAX: int = 6
const BRUSH_MAX: int = 5
const GROUP_MAX: int = 6
const SOLDIER_MAX: int = 6
const CAVE_RECT: Rect2 = Rect2(96, 400, 200, 280)
const CAVE_CENTER: Vector2 = Vector2(200, 540)
const CROWD_CENTER: Vector2 = Vector2(250, 840)
const MOUTH: Vector2 = Vector2(340, 540)
const BRUSHES: Array[Vector2] = [Vector2(760, 540), Vector2(1080, 360), Vector2(1060, 740), Vector2(1400, 540), Vector2(620, 260)]
const GROUPS: Array[Vector2] = [Vector2(900, 240), Vector2(1240, 850), Vector2(1640, 260), Vector2(1660, 800), Vector2(1330, 240), Vector2(840, 850)]
const ENTRY_ROWS: Array[float] = [540.0, 300.0, 780.0, 420.0, 660.0]
const FOOD_Y: float = 230.0
const WATER_Y: float = 840.0
const SPOT_X0: float = 860.0
const SPOT_X1: float = 1660.0
const START: Vector2 = Vector2(400, 600)
const WAKE_PX: float = 200.0
const PICK_RADIUS: float = 85.0
const SCARE_RADIUS: float = 110.0
const GROUP_GAP: float = 95.0

var task: Task = Task.GATHER
var goal: int = 1
var done: int = 0
var men: int = 0
var day: int = 1
var food: int = 0
## GATHER: what David carries now (&"food" / &"water"), oldest first.
var carried: Array[StringName] = []
## WELCOME: the groups following David, in line behind him.
var following: Array[ActorCampNewcomers] = []
var soldiers: Array[ActorSoldier] = []
var alarms: int = 0
var scatters: int = 0
var driven_off: int = 0
var wave: int = 0

var _men_start: int = 0
var _men_end: int = 0
var _carry_max: int = 1
var _spot_sec: float = 0.0
var _notice: float = 1.0
var _telegraph_sec: float = 0.0
## Open Door (Lamb mode): people come to David from this much farther away.
var _welcome_reach: float = 1.0
var _scatter_fraction: float = 0.0
var _shelter: float = 0.0
var _brush_radius: float = 0.0
var _waves: Array = []
var _attackers_max: int = 1
var _wave_timer: float = 0.0
var _awake: bool = true
var _joined_told: bool = false
var _crowd_radius: float = 0.0
var _crowd_max: int = 0
var _per_figure: int = 1

var _spots: PackedVector2Array = PackedVector2Array()
var _spot_kind: Array[StringName] = []
var _spot_wait: PackedFloat32Array = PackedFloat32Array()
var _spot_rects: Array[ColorRect] = []
var _brush: PackedVector2Array = PackedVector2Array()
var _groups: Array[ActorCampNewcomers] = []
var _group_home: PackedVector2Array = PackedVector2Array()
var _crowd: Array[ActorFollower] = []
var _load: Array[ActorCampLoad] = []
var _marker: ActorGoalMarker = null
var _tally: ActorGoalMarker = null


func setup(stage_def: StageDef, run_model: RunModel, stack: ModifierStack) -> void:
	super(stage_def, run_model, stack)
	_read_params()
	done = 0
	men = 0
	food = 0
	alarms = 0
	scatters = 0
	driven_off = 0
	wave = 0
	_wave_timer = 0.0
	_awake = true
	_joined_told = false
	carried.clear()
	following.clear()
	soldiers.clear()
	_spots.clear()
	_spot_kind.clear()
	_spot_wait.clear()
	_spot_rects.clear()
	_groups.clear()
	_group_home.clear()
	_load.clear()
	_build_scenery()
	match task:
		Task.GATHER:
			_build_spots()
		Task.WELCOME:
			_build_groups()
	_build_crowd()
	_build_soldiers()
	_build_markers()
	david.position = START
	david.facing = Vector2.RIGHT
	world.move_child(david, -1)


func _read_params() -> void:
	day = def.param_int("day", 1)
	match def.param_string("task", "gather"):
		"welcome":
			task = Task.WELCOME
		"guard":
			task = Task.GUARD
		_:
			task = Task.GATHER
	goal = maxi(def.param_int("goal", 1), 1)
	_men_start = def.param_int("minMenAtDayStart", 0)
	_men_end = def.param_int("menAtDayEnd", 0)
	_carry_max = maxi(def.param_int("carryMax", 1), 1)
	_spot_sec = def.param_float("spotSec", 0.0)
	_notice = def.param_float("noticeSec", 1.0)
	_scatter_fraction = def.param_float("scatterFraction", 0.0)
	_waves = def.param_array("waves") if task == Task.GUARD else []
	_attackers_max = maxi(def.param_int("attackersMax", 1), 1)
	if task == Task.GUARD:
		goal = 0
		for n in _waves:
			goal += int(n)
	elif task == Task.WELCOME:
		goal = mini(goal, GROUP_MAX)
	_telegraph_sec = maxf(float(get_feature(&"enemyTelegraphSec", 0.0)), 0.0)
	_welcome_reach = float(get_feature(&"gatherRadiusMult", 1.0))
	_shelter = BalanceData.feel("campShelterRadius")
	_brush_radius = BalanceData.feel("campBrushRadius")
	# Followers stay closer with Shepherd's Staff (follow-distance); the ring is data-scaled once.
	_crowd_radius = BalanceData.feel("campCrowdRadiusPx") * get_modifier(&"follow-distance", 1.0)
	_crowd_max = int(BalanceData.feel("campCrowdMax"))
	_per_figure = maxi(int(BalanceData.feel("campMenPerFigure")), 1)


# --- Building the day ---

func _build_scenery() -> void:
	backdrop.color = Color(0.34, 0.4, 0.26)
	StageUtil.make_rect(world, CAVE_RECT, Color(0.14, 0.11, 0.1), &"cave")
	StageUtil.make_rect(world, Rect2(CAVE_RECT.position - Vector2(24, 24), Vector2(CAVE_RECT.size.x + 24, 24)), Color(0.35, 0.3, 0.27), &"ledge")
	_brush.clear()
	var n: int = clampi(int(def.param("hidingSpots.count", 0)), 0, BRUSH_MAX)
	for i in n:
		_brush.append(BRUSHES[i])
		StageUtil.make_rect(world, Rect2(BRUSHES[i] - Vector2(80, 50), Vector2(160, 100)), Color(0.2, 0.42, 0.2), &"brush")


func _build_spots() -> void:
	_add_spots(def.param_int("foodSpots", 0), FOOD_Y, &"food", Color(0.35, 0.65, 0.3), &"food")
	_add_spots(def.param_int("waterSpots", 0), WATER_Y, &"water", Color(0.3, 0.55, 0.85), &"water-pool")
	for i in _carry_max:
		var l: ActorCampLoad = ActorCampLoad.new()
		l.visible = false
		world.add_child(l)
		_load.append(l)


func _add_spots(count: int, y: float, kind: StringName, color: Color, role: StringName) -> void:
	var n: int = clampi(count, 0, SPOT_MAX)
	for i in n:
		var k: float = 0.5 if n == 1 else float(i) / float(n - 1)
		var p: Vector2 = Vector2(lerpf(SPOT_X0, SPOT_X1, k), y)
		_spots.append(p)
		_spot_kind.append(kind)
		_spot_wait.append(0.0)
		_spot_rects.append(StageUtil.make_rect(world, Rect2(p - Vector2(55, 40), Vector2(110, 80)), color, role))


func _build_groups() -> void:
	for i in goal:
		var g: ActorCampNewcomers = ActorCampNewcomers.new()
		g.reset(GROUPS[i], GROUPS[i], 0)
		g.advance(1.0, 0.0)
		world.add_child(g)
		_groups.append(g)
		_group_home.append(GROUPS[i])


func _build_crowd() -> void:
	_crowd.clear()
	for i in _crowd_max:
		var f: ActorFollower = ActorFollower.new()
		f.tone = i
		# Golden-angle spiral: even spread around the cave, filled from the middle out.
		var r: float = sqrt((float(i) + 0.5) / float(maxi(_crowd_max, 1)))
		f.ring = Vector2.from_angle(float(i) * 2.39996) * r
		f.visible = false
		world.add_child(f)
		_crowd.append(f)
	_layout_crowd()


func _build_soldiers() -> void:
	if not enemies_enabled():
		return
	if task == Task.GUARD:
		var most: int = 0
		for n in _waves:
			most = maxi(most, int(n))
		for i in mini(most, SOLDIER_MAX):
			var g: ActorSoldier = _new_soldier(def.param_float("soldierSpeed", 90.0), 0.0)
			g.state = ActorSoldier.State.GONE
			g.visible = false
		return
	for e in def.param_array("soldiers").slice(0, SOLDIER_MAX):
		var c: Dictionary = BalanceData.as_dict(e)
		var s: ActorSoldier = _new_soldier(float(c.get("speed", 90.0)), float(c.get("sightPx", 240.0)))
		var pts: PackedVector2Array = PackedVector2Array()
		for f in (c.get("route", []) as Array):
			pts.append(FIELD.position + FIELD.size * Vector2(float((f as Array)[0]), float((f as Array)[1])))
		s.start_route(pts, float(c.get("from", 0.0)))


func _new_soldier(walk: float, sight: float) -> ActorSoldier:
	var s: ActorSoldier = ActorSoldier.new()
	s.speed = get_modifier(&"enemy-speed", walk)
	s.chase_speed = get_modifier(&"enemy-speed", def.param_float("chaseSpeed", 215.0))
	s.sight_px = sight
	world.add_child(s)
	soldiers.append(s)
	return s


func _build_markers() -> void:
	_marker = ActorGoalMarker.new()
	world.add_child(_marker)
	_tally = ActorGoalMarker.new()
	_tally.arrow = false
	_tally.total = goal
	_tally.position = Vector2(270, 320)
	world.add_child(_tally)


func _on_begin() -> void:
	_awake = not wait_for_lines
	_apply_visuals(play_event(&"enter"))
	show_prompt("goalLine")
	men = maxi(run.followers, _men_start)
	if men > run.followers:
		add_followers(men - run.followers)
	food = take_food_bonus()
	if food > 0:
		report_heal(food)
		report_counter(&"food", food)
	spawn_companion_if_blessed()
	_layout_crowd()
	_update_marker()


## The entry lines were read: the soldiers start looking for David.
func on_lines_drained() -> void:
	_awake = true
	restore_prompt()


# --- Frame ---

func _step(delta: float) -> void:
	# Setting off before the lines are read wakes the soldiers too.
	_awake = _awake or david.position.distance_to(START) > WAKE_PX
	match task:
		Task.GATHER:
			_step_gather(delta)
		Task.WELCOME:
			_step_welcome(delta)
		Task.GUARD:
			if _awake:
				_step_waves(delta)
	if task == Task.GUARD:
		_step_attackers(delta)
	else:
		_step_searchers(delta)
	var hunted: bool = false
	for s in soldiers:
		hunted = hunted or s.is_hunting()
	_set_chase_music(hunted)
	_update_marker()
	if done >= goal:
		_end_of_day()


## The gold arrow: the nearest thing to fetch, or the cave when David has something to bring there.
func _update_marker() -> void:
	_tally.done = done
	var at: Vector2 = MOUTH
	match task:
		Task.GATHER:
			if carried.size() < mini(_carry_max, goal - done):
				var i: int = _nearest_spot()
				if i >= 0:
					at = _spots[i]
		Task.WELCOME:
			if following.is_empty():
				var g: ActorCampNewcomers = _nearest_waiting_group()
				if g != null:
					at = g.position
		Task.GUARD:
			_marker.visible = false
			return
	_marker.position = at + Vector2(0, -80)
	_marker.visible = not _finished


## One more step of the day's job is done: more men have come.
func _progress(steps: int = 1) -> void:
	done = mini(done + steps, goal)
	var want: int = _men_start + int(round(float(_men_end - _men_start) * float(done) / float(goal)))
	if want > men:
		add_followers(want - men)
		men = want
	_layout_crowd()


func _end_of_day() -> void:
	for s in soldiers:
		s.notice = 0.0
	_prompt_line = {}
	_set_chase_music(false)
	_marker.visible = false
	_tell_joined()
	_apply_visuals(play_event(&"win"))
	win()


## "Can I follow you?" "Come." Once a day, when the first people join.
func _tell_joined() -> void:
	if _joined_told:
		return
	_joined_told = true
	_apply_visuals(play_event(&"new-follower"))


# --- Day 1: food and water ---

func _step_gather(delta: float) -> void:
	for i in _spots.size():
		if _spot_wait[i] > 0.0:
			_spot_wait[i] = maxf(0.0, _spot_wait[i] - delta)
			_spot_rects[i].visible = _spot_wait[i] <= 0.0
		elif carried.size() < _carry_max and _spots[i].distance_to(david.position) <= PICK_RADIUS:
			carried.append(_spot_kind[i])
			_spot_wait[i] = _spot_sec
			_spot_rects[i].visible = _spot_sec <= 0.0
			request_sfx(&"pickup")
	if not carried.is_empty() and david.position.distance_to(MOUTH) <= PICK_RADIUS * 1.3:
		_progress(carried.size())
		carried.clear()
		request_sfx(&"harp")
	for i in _load.size():
		_load[i].visible = i < carried.size()
		if _load[i].visible:
			_load[i].kind = carried[i]
			_load[i].position = david.position + Vector2(0, -118.0 - 40.0 * float(i))


func _nearest_spot() -> int:
	var best: int = -1
	var best_d: float = INF
	for i in _spots.size():
		var d: float = _spots[i].distance_to(david.position)
		if _spot_wait[i] <= 0.0 and d < best_d:
			best_d = d
			best = i
	return best


# --- Day 2: people in trouble ---

func _step_welcome(delta: float) -> void:
	var home: bool = david.position.distance_to(MOUTH) <= PICK_RADIUS * 1.4
	for i in _groups.size():
		var g: ActorCampNewcomers = _groups[i]
		if not g.active:
			continue
		var place: int = following.find(g)
		if place < 0:
			g.position = g.position.move_toward(_group_home[i], walk_speed() * delta)
			if g.position.distance_to(david.position) <= PICK_RADIUS * 1.2 * _welcome_reach:
				following.append(g)
				request_sfx(&"pickup")
				_tell_joined()
			continue
		var ahead: Vector2 = david.position if place == 0 else following[place - 1].position
		if home:
			# David is at the cave: they run in past him.
			g.position = g.position.move_toward(MOUTH, walk_speed() * 1.05 * delta)
		elif g.position.distance_to(ahead) > GROUP_GAP * get_modifier(&"follow-distance", 1.0):
			g.position = g.position.move_toward(ahead, walk_speed() * 1.05 * delta)
		if g.position.distance_to(MOUTH) <= PICK_RADIUS * 1.4:
			following.erase(g)
			g.dismiss()
			request_sfx(&"harp")
			_progress()
		elif _soldier_near(g.position):
			# Frightened: they run back to where they hid.
			following.erase(g)
			request_sfx(&"bump")


func _soldier_near(p: Vector2) -> bool:
	for s in soldiers:
		if s.can_be_hit() and s.position.distance_to(p) <= SCARE_RADIUS:
			return true
	return false


func _nearest_waiting_group() -> ActorCampNewcomers:
	var best: ActorCampNewcomers = null
	var best_d: float = INF
	for g in _groups:
		var d: float = g.position.distance_to(david.position)
		if g.active and d < best_d:
			best_d = d
			best = g
	return best


# --- Soldiers ---

## Days 1 and 2: soldiers walk their routes and attack David when they see him.
func _step_searchers(delta: float) -> void:
	var hidden: bool = david_hidden()
	var notice: float = get_modifier(&"notice-time", _notice) + _telegraph_sec
	for s in soldiers:
		var range_px: float = s.sight_px * (2.2 if s.is_hunting() else 1.0)
		var sees: bool = _awake and not hidden and s.position.distance_to(david.position) <= range_px
		_react(s, s.hunt(delta, david.position, sees, notice, FIELD))


## Day 3: a soldier heads for the cave, but turns on David when David comes near.
func _step_attackers(delta: float) -> void:
	var busy: int = 0
	for s in soldiers:
		busy += 1 if s.is_hunting() else 0
	for s in soldiers:
		if s.state == ActorSoldier.State.GONE:
			continue
		var near: bool = s.position.distance_to(david.position) <= def.param_float("turnOnDavidPx", 330.0)
		# Only `attackersMax` go for David at once; the others press on to the cave.
		var walking: bool = s.state == ActorSoldier.State.PATROL or s.state == ActorSoldier.State.BACK
		if near and busy < _attackers_max and walking:
			busy += 1
			if _telegraph_sec > 0.0:
				# Watchmen: he stops and glows for a moment before he comes for David.
				_react(s, s.hunt(delta, david.position, true, _telegraph_sec, FIELD))
				continue
			s.raise_alarm()
			_react(s, &"alarm")
		_react(s, s.hunt(delta, david.position, near and s.is_hunting(), 0.1, FIELD))
		if s.can_be_hit() and s.position.distance_to(MOUTH) <= PICK_RADIUS and not s.is_hunting():
			_scatter(s)


func _react(s: ActorSoldier, what: StringName) -> void:
	match what:
		&"alarm":
			alarms += 1
			request_sfx(&"thud")
			if alarms == 1:
				show_prompt("alarmLine")
		&"strike":
			_soldier_strikes(s)


func _step_waves(delta: float) -> void:
	for s in soldiers:
		if s.state != ActorSoldier.State.GONE:
			return
	# The field is clear: the soldiers who still have to be driven off come in the next wave.
	_wave_timer -= delta
	if _wave_timer > 0.0:
		return
	_wave_timer = def.param_float("wavePauseSec", 2.0)
	if soldiers.is_empty() or done >= goal:
		return
	var n: int = mini(int(_waves[mini(wave, _waves.size() - 1)]), goal - done)
	wave += 1
	for i in mini(n, soldiers.size()):
		var s: ActorSoldier = soldiers[i]
		s.courage = maxi(def.param_int("courage", 1), 1)
		s.visible = true
		s.state = ActorSoldier.State.PATROL
		var row: float = ENTRY_ROWS[(i + wave - 1) % ENTRY_ROWS.size()]
		s.start_route(PackedVector2Array([Vector2(FIELD.end.x + 60.0 * float(i), row), MOUTH]))
	request_sfx(&"thud")


func _spear_enemies() -> Array[Node2D]:
	var out: Array[Node2D] = []
	for s in soldiers:
		if s.can_be_hit():
			out.append(s)
	return out


func _on_spear_hit(target: Node2D) -> void:
	_strike_soldier(target as ActorSoldier)


## A companion's stone counts like a jab (Mighty Men).
func _on_stone_hit(target: Node2D) -> void:
	var s: ActorSoldier = target as ActorSoldier
	if s != null and s.can_be_hit():
		_strike_soldier(s)


func _strike_soldier(s: ActorSoldier) -> void:
	s.courage -= 1
	if task != Task.GUARD:
		s.knock_down(get_modifier(&"stun-time", BalanceData.feel("soldierDizzySec")))
		return
	if s.courage <= 0:
		s.run_away(david.position)
		driven_off += 1
		_progress()
		return
	# Pushed back a step, he needs a moment before he strikes again.
	s.position = (s.position + david.position.direction_to(s.position) * 90.0).clamp(FIELD.position, FIELD.end)
	s.state = ActorSoldier.State.REST
	s.timer = ActorSoldier.REST_SEC + float(get_feature(&"soldierRestSec", 0.0))


## A soldier got to the cave: some of the men scatter, and he goes back to fetch help.
func _scatter(s: ActorSoldier) -> void:
	scatters += 1
	var lost: int = mini(int(round(float(men) * _scatter_fraction)), men)
	if lost > 0:
		men -= lost
		scatter_followers(lost)
	s.run_away(MOUTH + Vector2.LEFT)
	request_sfx(&"bump")
	_layout_crowd()


## Song of Courage: soldiers near David lose their nerve and sit down for a while.
func _frighten(radius: float, sec: float) -> void:
	for s in soldiers:
		if s.can_be_hit() and s.position.distance_to(david.position) <= radius:
			s.knock_down(sec)


## David is hidden in the cave's shelter or standing by a brush.
func david_hidden() -> bool:
	if david.position.distance_to(CAVE_CENTER) <= _shelter:
		return true
	for b in _brush:
		if david.position.distance_to(b) <= _brush_radius:
			return true
	return false


# --- Display ---

func crowd_radius() -> float:
	return _crowd_radius


func visible_figures() -> int:
	return clampi(ceili(float(men) / float(_per_figure)), 0, _crowd.size())


func _layout_crowd() -> void:
	var shown: int = visible_figures()
	for i in _crowd.size():
		var f: ActorFollower = _crowd[i]
		f.visible = i < shown
		f.position = CROWD_CENTER + f.ring * _crowd_radius
