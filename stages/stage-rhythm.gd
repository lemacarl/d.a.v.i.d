class_name StageRhythm
extends StageBase
## Rhythm stage with the single OK input (Chapter 1 harp). Notes float toward a gold line;
## OK while one is in the hit zone is a hit and brightens the room. Misses never end the stage.
## OK registers on PRESS here (the host's release-tap and any hold are ignored after a press).
##
## Harp challenge (all optional params): `pattern` is a list of gaps, in beats, cycled for the note spacing
## (so the song has a rhythm, not a metronome); `shadowEvery` makes every Nth note a dark shadow note that
## must be let through: OK on it is a sour note (the room dims by `shadowDim` steps, the streak breaks);
## letting it pass is right and never a miss. `minBrightness`: when the song ends with the room darker than
## that, the stage fails with `too-dark` (the mode decides; Shepherd and Lamb never fail). Events: `streak`
## plays once when `streakGoal` notes in a row were hit.
##
## Harp strings (`strings`, 1.6): the harp has that many strings. Every dark note played and every bright
## note missed snaps one (from the moment the opening lines are read); `mendStreak` bright notes in a row
## tie one on again. With no string left David must start again (`too-dark`); where the mode cannot fail
## (Shepherd) the last string holds. OK between the notes costs nothing. 0 = no strings (Lamb, 3.2).
##
## 3.2 spear dodge (`params.spearDodge`): two parts, never at once. First David plays the harp (OK) for
## `firstSpearSec`. Then the music stops: Saul stands up (`turnSec`, his line plays), the notes are gone,
## David is on his feet, and OK does nothing. David stands in one of the lanes (D-pad left / right steps
## between them). A spear is aimed at David's lane: the lane glows for `glowSec`, then the spear flies from
## Saul's hand for `spearFlightSec` (feel, or `spearDodge.flightSec`) and lands. Prompts: params `harpLine`
## and `dodgeLine`. Out of the lane = a dodge; in it = a hit (`take_hit`). `intervalSec` is the
## pause between spears; `count` dodges win (the win kind `count-reached`, key `dodges`). `count` 0 or
## enemies off (Lamb) = no spears and the stage wins when `durationSec` ends. `spear-hits` in `lose`
## ends the stage after that many hits (`fail` is vetoed in Shepherd and Lamb, and absent from Shepherd
## data). Events: `spear-1` (Saul's line) when he stands up, `spear-N` at the Nth glow after that, and `win`.
##
## 4.5 arrow mode (`params.inputs` "arrows"): the same note pipeline, but each note is an arrow (up,
## down, left or right) and OK does nothing. Pressing the matching D-pad direction while an arrow is
## in the hit window is a hit (`press_arrow`): David dances and every hit adds one dancer or
## musician to the ark parade (`maxDancers` and `maxMusicians` cap the visible figures; the nodes are
## drawn by one actor, never added per hit). A wrong direction or an empty press changes nothing and
## a missed arrow only fades: nothing in this mode can fail the stage, and every mode plays it
## the same. Params: `notesPerMinute, noteSpeed, hitWindowSec, approachSec?, maxDancers, maxMusicians`.
## While the host line queue shows the entry line (`wait_for_lines`) the arrows wait.

const NOTE_POOL: int = 16
const LINE_X: float = 620.0
const LINE_Y: float = 540.0
## The arrow notes of the ark parade (4.5) run high, so the ark and the dancers are in full view.
const PARADE_Y: float = 330.0
const LANE_MAX: int = 3
const LANE_Y: float = 840.0
## Saul's hand by his throne, and where on David's body a spear is aimed.
const SAUL_HAND: Vector2 = Vector2(1400, 500)
const AIM_UP: float = 70.0
## 3.2: how much larger David is drawn, so that he is a grown man beside Saul.
const COURT_TALL: float = 1.4
const LANE_SIZE: Vector2 = Vector2(320, 110)
const DAVID_SCENE: PackedScene = preload("res://actors/actor-david.tscn")
const SPAWN_X: float = 1560.0
const TRACK_X0: float = 480.0
const TRACK_X1: float = 1620.0
const DARK: Color = Color(0.045, 0.035, 0.08)
const WARM: Color = Color(0.42, 0.27, 0.17)
const MISS_FADE_SEC: float = 0.6
const SKY_START: Color = Color(0.3, 0.42, 0.7)
const SKY_END: Color = Color(0.98, 0.8, 0.5)
const ARROW_NAMES: Array[StringName] = [&"up", &"down", &"left", &"right"]
const ARROW_ACTIONS: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right"]
const DEFAULT_MAX_DANCERS: int = 16
const DEFAULT_MAX_MUSICIANS: int = 6

var duration: float = 60.0
var elapsed: float = 0.0
var hits: int = 0
var misses: int = 0
var brightness: float = 0.0
var shown_brightness: float = 0.0
var miss_streak: int = 0
## Spear dodge state (3.2).
enum Spear { OFF, HARP, TURN, WAIT, GLOW, FLY }
var dodges: int = 0
var spear_hits: int = 0
var spears_thrown: int = 0
var lane: int = 0
var spear_phase: Spear = Spear.OFF
var spear_lane: int = 0

var world: Node2D = null
var backdrop: ColorRect = null
var room: ActorHarpRoom = null
## Arrow mode (4.5): the parade actor and its counts.
var parade: ActorParade = null
var dancers: int = 0
var musicians: int = 0

## 1 = live note, 2 = missed note fading out (cannot be hit).
var _notes: Array[ActorNote] = []
var _note_x: PackedFloat32Array = PackedFloat32Array()
var _note_on: PackedByteArray = PackedByteArray()
var _note_fade: PackedFloat32Array = PackedFloat32Array()
var _spawn_gap: float = 1.5
var _spawn_timer: float = 0.0
var _note_speed: float = 0.0
var _window_px: float = 0.0
var _step_gain: float = 0.0
var _dodge_goal: int = 0
var _hit_limit: int = 0
var _glow_sec: float = 0.0
var _flight_sec: float = 0.0
var _interval_sec: float = 0.0
var _harp_sec: float = 0.0
var _spear_timer: float = 0.0
var _lane_count: int = 0
var _lane_x: PackedFloat32Array = PackedFloat32Array()
var _lane_glow: Array[Polygon2D] = []
var _turn_sec: float = 0.0
var _david: ActorDavid = null
var _spear: ActorSpear = null
## Without spears (Lamb) Saul's scripted line still plays once, at the first spear time.
var _story_sec: float = -1.0
var _dim_amount: float = 0.0
var _dim_step: float = 0.0
var _stars: int = 12
var _dim_after: int = 3
var _approach_px: float = 1.0
var _press_pending: bool = false
var _arrows: bool = false
var _gated: bool = false
var _extra_dancers: int = 0
var _extra_musicians: int = 0
var _max_dancers: int = DEFAULT_MAX_DANCERS
var _max_musicians: int = DEFAULT_MAX_MUSICIANS
var _note_dir: PackedByteArray = PackedByteArray()
var _dir_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _dir_prev: int = -1
var _dir_run: int = 0
var _pattern: Array = []
var _pattern_i: int = 0
var _shadow_every: int = 0
var _shadow_from: int = 0
var _shadow_dim: float = 1.0
var _spawned: int = 0
var _note_shadow: PackedByteArray = PackedByteArray()
var _streak_goal: int = 0
var _streak_told: bool = false
var sour_notes: int = 0
var shadows_passed: int = 0
var streak: int = 0
var best_streak: int = 0
var min_brightness: float = 0.0
## Harp strings left (1.6) and whether mistakes count yet.
var strings: int = 0
var strings_max: int = 0
var _mend_streak: int = 6
var _mend_run: int = 0
var _strict: bool = false


func setup(stage_def: StageDef, run_model: RunModel, stack: ModifierStack) -> void:
	super(stage_def, run_model, stack)
	if world != null:
		world.queue_free()
	duration = def.param_float("durationSec", 60.0)
	if def.win_kind() == &"duration-elapsed" and def.win.has("seconds"):
		duration = float(def.win["seconds"])
	var npm: float = maxf(1.0, def.param_float("notesPerMinute", 1.0))
	_spawn_gap = 60.0 / npm
	_spawn_timer = 0.0
	_note_speed = def.param_float("noteSpeed", 0.0)
	_window_px = _note_speed * def.param_float("hitWindowSec", 0.0) * float(get_feature(&"hitWindowMult", 1.0))
	_approach_px = maxf(1.0, _note_speed * def.param_float("approachSec", 1.2))
	var full_fraction: float = clampf(def.param_float("fullBrightHitFraction", 0.7), 0.05, 1.0)
	# Shadow notes are not for playing: only the light ones count toward a fully bright room.
	var light_share: float = 1.0
	var every: int = maxi(0, def.param_int("shadowEvery", 0))
	if every > 1:
		light_share = float(every - 1) / float(every)
	var mean_gap: float = 1.0
	var pat: Array = def.param_array("pattern")
	if not pat.is_empty():
		var sum: float = 0.0
		for g in pat:
			sum += maxf(0.05, float(g))
		mean_gap = sum / float(pat.size())
	_step_gain = 1.0 / maxf(1.0, duration * npm / 60.0 / mean_gap * light_share * full_fraction)
	_dim_amount = _step_gain * maxf(0.0, def.param_float("missDimFraction", 0.0))
	_dim_after = maxi(1, def.param_int("missDimAfter", 3))
	_dim_step = _step_gain
	# Song of Peace: hits brighten the room more; mistakes dim it as before.
	_step_gain *= float(get_feature(&"brightenMult", 1.0))
	_stars = roundi(12.0 * float(get_feature(&"starsMult", 1.0)))
	_press_pending = false
	_pattern = []
	for g in def.param_array("pattern"):
		if (g is int or g is float) and float(g) > 0.0:
			_pattern.append(float(g))
	_pattern_i = 0
	_shadow_every = maxi(0, def.param_int("shadowEvery", 0))
	# The first shadow note waits until the intro lines (and the shadow tip) have been read.
	_shadow_from = maxi(0, def.param_int("shadowFrom", 0))
	_shadow_dim = maxf(0.0, def.param_float("shadowDim", 1.0))
	_spawned = 0
	_streak_goal = maxi(0, def.param_int("streakGoal", 0))
	_streak_told = false
	sour_notes = 0
	shadows_passed = 0
	streak = 0
	best_streak = 0
	min_brightness = clampf(def.param_float("minBrightness", 0.0), 0.0, 1.0)
	_arrows = def.param_string("inputs", "ok") == "arrows"
	strings_max = maxi(0, def.param_int("strings", 0))
	if strings_max > 0:
		strings_max += int(get_feature(&"extraStrings", 0))
	strings = strings_max
	_mend_streak = maxi(1, def.param_int("mendStreak", 6))
	_mend_run = 0
	_strict = false
	_gated = false
	dancers = 0
	musicians = 0
	_dir_prev = -1
	_dir_run = 0
	_dir_rng.seed = run.rng_seed if run != null else 1
	elapsed = 0.0
	hits = 0
	misses = 0
	miss_streak = 0
	brightness = 0.0
	shown_brightness = 0.0
	world = Node2D.new()
	world.name = "World"
	add_child(world)
	backdrop = StageUtil.make_backdrop(world)
	room = null
	parade = null
	if _arrows:
		_extra_dancers = int(get_feature(&"extraDancers", 0))
		_extra_musicians = int(get_feature(&"extraMusicians", 0))
		_max_dancers = clampi(def.param_int("maxDancers", DEFAULT_MAX_DANCERS) + 12 * _extra_dancers, 0, ActorParade.FIGURE_HARD_CAP)
		_max_musicians = clampi(def.param_int("maxMusicians", DEFAULT_MAX_MUSICIANS) + _extra_musicians, 0, ActorParade.FIGURE_HARD_CAP)
		parade = ActorParade.new()
		parade.line_x = LINE_X
		parade.line_y = PARADE_Y
		parade.track_x0 = TRACK_X0
		parade.track_x1 = TRACK_X1
		parade.zone_radius = maxf(70.0, _window_px)
		parade.max_dancers = _max_dancers
		parade.max_musicians = _max_musicians
		world.add_child(parade)
	else:
		room = ActorHarpRoom.new()
		room.grown = def.chapter >= 3
		room.line_x = LINE_X
		room.line_y = LINE_Y
		room.track_x0 = TRACK_X0
		room.track_x1 = TRACK_X1
		room.zone_radius = maxf(70.0, _window_px)
		room.strings_max = strings_max
		room.strings = strings
		world.add_child(room)
	_notes.clear()
	_note_x.resize(NOTE_POOL)
	_note_on.resize(NOTE_POOL)
	_note_fade.resize(NOTE_POOL)
	_note_dir.resize(NOTE_POOL)
	_note_shadow.resize(NOTE_POOL)
	_note_shadow.fill(0)
	for i in NOTE_POOL:
		var n: ActorNote = ActorArrowNote.new() if _arrows else ActorNote.new()
		n.visible = false
		world.add_child(n)
		_notes.append(n)
		_note_x[i] = 0.0
		_note_on[i] = 0
		_note_fade[i] = 0.0
		_note_dir[i] = 0
	_setup_spears()
	_apply_backdrop()


func _on_begin() -> void:
	_gated = _arrows and wait_for_lines
	_strict = not wait_for_lines
	_handle_rest(play_event(&"enter"))
	show_prompt("harpLine")
	_apply_backdrop()


func _process(delta: float) -> void:
	if _arrows:
		for d in 4:
			if Input.is_action_just_pressed(ARROW_ACTIONS[d]):
				press_arrow(ARROW_NAMES[d])
	elif Input.is_action_just_pressed(&"ui_left"):
		step_lane(-1)
	elif Input.is_action_just_pressed(&"ui_right"):
		step_lane(1)
	tick(minf(delta, 0.1))


## Advances the stage by `delta` seconds (tests call this directly).
func tick(delta: float) -> void:
	if _finished or def == null:
		set_process(false)
		return
	if _gated:
		return
	elapsed += delta
	if harp_time():
		_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer += _spawn_gap * _next_gap()
		_spawn_note()
	var nearest: float = INF
	for i in NOTE_POOL:
		if _note_on[i] == 0:
			continue
		_note_x[i] -= _note_speed * delta
		var n: ActorNote = _notes[i]
		n.position = Vector2(_note_x[i], _line_y())
		if _note_on[i] == 2:
			_note_fade[i] -= delta / MISS_FADE_SEC
			n.modulate.a = maxf(0.0, _note_fade[i])
			if _note_fade[i] <= 0.0:
				_retire(i)
			continue
		var d: float = _note_x[i] - LINE_X
		n.scale = Vector2.ONE * (1.0 + 0.06 * sin(elapsed * 6.0 + float(i)))
		if d >= 0.0:
			nearest = minf(nearest, d)
		if d < -_window_px:
			_note_on[i] = 2
			_note_fade[i] = 1.0
			if _note_shadow[i] != 0:
				shadows_passed += 1
			else:
				_register_miss()
	_spear_step(delta)
	if _finished:
		return
	shown_brightness += (brightness - shown_brightness) * minf(1.0, delta * 4.0)
	var near_k: float = 0.0 if nearest == INF else clampf(1.0 - maxf(0.0, nearest - _window_px) / _approach_px, 0.0, 1.0)
	var done_k: float = clampf(elapsed / maxf(0.001, duration), 0.0, 1.0)
	if parade != null:
		parade.shown = shown_brightness
		parade.approach = near_k
		parade.progress = done_k
		parade.step(delta)
	else:
		room.shown = shown_brightness
		room.approach = near_k
		room.progress = done_k if _david == null else clampf(elapsed / maxf(_harp_sec, 0.001), 0.0, 1.0)
		room.step(delta)
	_apply_backdrop()
	if elapsed >= duration:
		_win_stage()


## OK went down: the hit lands now, whatever the mode. The release tap that follows is ignored.
func on_action_press() -> void:
	if _arrows:
		return
	_press_pending = true
	_try_hit()


## Lamb sends only this (on press); other modes send it on release after on_action_press.
func on_action_tap() -> void:
	if _arrows:
		return
	if _press_pending:
		_press_pending = false
		return
	_try_hit()


func _try_hit() -> void:
	if _arrows or _finished or room == null or not harp_time():
		return
	var best: int = -1
	var best_d: float = _window_px
	for i in NOTE_POOL:
		if _note_on[i] != 1:
			continue
		var d: float = absf(_note_x[i] - LINE_X)
		if d <= best_d:
			best_d = d
			best = i
	if best < 0:
		room.flash = maxf(room.flash, 0.3)
		return
	if _note_shadow[best] != 0:
		_sour(best)
		return
	_retire(best)
	hits += 1
	miss_streak = 0
	_count_streak()
	_mend_string()
	brightness = minf(1.0, brightness + _step_gain)
	room.flash = 1.0
	room.pluck = 1.0
	room.burst(Vector2(LINE_X, LINE_Y), _stars)
	request_sfx(&"harp")


func _line_y() -> float:
	return PARADE_Y if parade != null else LINE_Y


## The host line queue ran dry: the arrows may start (arrow mode only; the other modes never wait).
func on_lines_drained() -> void:
	if not def.param_string("harpLine").is_empty():
		restore_prompt()
	_gated = false
	_strict = true


# --- Arrow mode (4.5) ---

## True when this stage plays arrow prompts instead of the single OK button.
func arrows_enabled() -> bool:
	return _arrows


## A D-pad direction (`&"up"`, `&"down"`, `&"left"`, `&"right"`) went down. A hit when an arrow of that
## direction is in the window; otherwise nothing is lost. Returns true on a hit.
func press_arrow(dir: StringName) -> bool:
	if not _arrows or _finished or parade == null or _gated:
		return false
	var d: int = ARROW_NAMES.find(dir)
	if d < 0:
		return false
	parade.pressed(d)
	var best: int = -1
	var best_d: float = _window_px
	for i in NOTE_POOL:
		if _note_on[i] != 1 or int(_note_dir[i]) != d:
			continue
		var dist: float = absf(_note_x[i] - LINE_X)
		if dist <= best_d:
			best_d = dist
			best = i
	if best < 0:
		parade.flash = maxf(parade.flash, 0.2)
		return false
	_retire(best)
	hits += 1
	miss_streak = 0
	brightness = minf(1.0, brightness + _step_gain)
	parade.flash = 1.0
	parade.dance = 1.0
	parade.burst(Vector2(LINE_X, PARADE_Y), 12)
	_add_figure()
	request_sfx(&"harp")
	return true


## Every hit adds one figure to the parade: a musician on every third hit while there is room for one,
## otherwise a dancer. Both stop at their caps (the figures are only counted; one actor draws them).
func _add_figure() -> void:
	var every: int = 2 if _extra_musicians > 0 else 3
	if musicians < _max_musicians and (hits % every == 0 or dancers >= _max_dancers):
		musicians += 1
	elif dancers < _max_dancers:
		dancers = mini(dancers + 1 + _extra_dancers, _max_dancers)
	parade.dancers = dancers
	parade.musicians = musicians


## Direction (0 up, 1 down, 2 left, 3 right) of the arrow nearest the hit line inside the window, or -1.
func arrow_in_window() -> int:
	var best: int = -1
	var best_d: float = _window_px
	for i in NOTE_POOL:
		if _note_on[i] != 1:
			continue
		var dist: float = absf(_note_x[i] - LINE_X)
		if dist <= best_d:
			best_d = dist
			best = i
	return int(_note_dir[best]) if best >= 0 else -1


## Next arrow direction: random from the run seed, never the same three times in a row.
func _next_dir() -> int:
	var d: int = _dir_rng.randi_range(0, 3)
	if d == _dir_prev and _dir_run >= 2:
		d = (d + 1 + _dir_rng.randi_range(0, 2)) % 4
	if d == _dir_prev:
		_dir_run += 1
	else:
		_dir_run = 1
	_dir_prev = d
	return d


func _win_stage() -> void:
	if min_brightness > 0.0 and brightness < min_brightness and not _arrows:
		if fail(&"too-dark"):
			return
	_handle_rest(play_event(&"win"))
	_apply_backdrop()
	win()


# --- Spear dodge (3.2) ---

func _setup_spears() -> void:
	dodges = 0
	spear_hits = 0
	spears_thrown = 0
	lane = 0
	spear_lane = 0
	spear_phase = Spear.OFF
	_lane_glow.clear()
	_david = null
	_spear = null
	_story_sec = -1.0
	var cfg: Dictionary = def.param_dict("spearDodge")
	var lanes: Array = def.param_array("spearDodge.lanes")
	_lane_count = clampi(lanes.size(), 0, LANE_MAX)
	_dodge_goal = int(cfg.get("count", 0))
	if _dodge_goal <= 0 or _lane_count < 2 or not enemies_enabled():
		if cfg.has("firstSpearSec") and not def.beats(&"spear-1").is_empty():
			_story_sec = float(cfg["firstSpearSec"])
		return
	_hit_limit = int(def.lose_for(&"spear-hits").get("count", 0))
	# Watchful Eyes: the lane glows that much longer before the spear flies (the flight is unchanged).
	_glow_sec = float(cfg.get("glowSec", 0.0)) + maxf(float(get_feature(&"enemyTelegraphSec", 0.0)), 0.0)
	_flight_sec = float(cfg.get("flightSec", BalanceData.feel("spearFlightSec")))
	_interval_sec = float(cfg.get("intervalSec", 0.0))
	_harp_sec = float(cfg.get("firstSpearSec", _interval_sec))
	_turn_sec = float(cfg.get("turnSec", 0.0))
	_spear_timer = _harp_sec
	spear_phase = Spear.HARP
	var offset: float = BalanceData.feel("spearLaneOffsetPx")
	_lane_x.resize(_lane_count)
	for i in _lane_count:
		_lane_x[i] = StageUtil.SCREEN.x * 0.5 + (float(i) / float(_lane_count - 1) - 0.5) * offset * 2.0
		var g: Polygon2D = StageUtil.make_disc(world, Vector2(_lane_x[i], LANE_Y), LANE_SIZE.x * 0.5, Color(1.0, 0.25, 0.15, 0.0))
		g.scale.y = LANE_SIZE.y / LANE_SIZE.x
		_lane_glow.append(g)
	_david = DAVID_SCENE.instantiate() as ActorDavid
	_david.costume = &"court"
	_david.tall = COURT_TALL
	_david.position = Vector2(_lane_x[0], LANE_Y)
	_david.visible = false
	world.add_child(_david)
	_spear = ActorSpear.new()
	_spear.visible = false
	world.add_child(_spear)
	if View3D.active:
		_spear.visibility_layer = 0 # the 3D room throws its own spear


## True while David plays: always, except after Saul has stood up in 3.2.
func harp_time() -> bool:
	return spear_phase == Spear.OFF or spear_phase == Spear.HARP


## The music stops: no more notes, David puts the harp down and stands, Saul reaches for his spear.
func _start_turn() -> void:
	spear_phase = Spear.TURN
	_spear_timer = _turn_sec
	for i in NOTE_POOL:
		if _note_on[i] != 0:
			_retire(i)
	room.dodging = true
	_david.visible = true
	_david.set_facing(Vector2.RIGHT)
	_handle_rest(play_event(&"spear-1"))
	show_prompt("dodgeLine")


## True when this stage throws spears (Normal and Shepherd 3.2; never in Lamb).
func spears_enabled() -> bool:
	return spear_phase != Spear.OFF


## D-pad left (-1) or right (+1): David steps to the next lane. No-op without spears.
func step_lane(dir: int) -> void:
	if _finished or _david == null or harp_time():
		return
	lane = clampi(lane + dir, 0, _lane_count - 1)
	_david.position.x = _lane_x[lane]
	_david.set_facing(Vector2(float(dir), 0.0))


func _spear_step(delta: float) -> void:
	if _david == null:
		if _story_sec >= 0.0 and elapsed >= _story_sec:
			_story_sec = -1.0
			_handle_rest(play_event(&"spear-1"))
		return
	_spear_timer -= delta
	match spear_phase:
		Spear.HARP:
			if _spear_timer <= 0.0:
				_start_turn()
		Spear.TURN, Spear.WAIT:
			if _spear_timer <= 0.0:
				_start_glow()
		Spear.GLOW:
			var k: float = clampf(1.0 - _spear_timer / maxf(_glow_sec, 0.01), 0.0, 1.0)
			_lane_glow[spear_lane].color.a = 0.35 + 0.4 * k
			room.throwing = k
			if _spear_timer <= 0.0:
				spear_phase = Spear.FLY
				_spear_timer = _flight_sec
				room.throwing = 0.0
				room.armed = false
				room.released = 0.0
				room.flight = 0.0
				room.flight_to = Vector2(_lane_x[spear_lane], LANE_Y)
				_spear.position = SAUL_HAND
				# The spear is drawn pointing left.
				_spear.rotation = SAUL_HAND.angle_to_point(_spear_aim()) + PI
				_spear.visible = true
				request_sfx(&"bounce")
		Spear.FLY:
			var f: float = clampf(1.0 - _spear_timer / maxf(_flight_sec, 0.01), 0.0, 1.0)
			_spear.position = SAUL_HAND.lerp(_spear_aim(), f)
			room.flight = f
			if _spear_timer <= 0.0:
				_land_spear()


func _spear_aim() -> Vector2:
	return Vector2(_lane_x[spear_lane], LANE_Y - AIM_UP)


func _start_glow() -> void:
	spears_thrown += 1
	room.armed = true
	room.flight = -1.0
	_spear.visible = false
	spear_lane = lane
	spear_phase = Spear.GLOW
	_david.set_flash(false)
	_spear_timer = _glow_sec
	_lane_glow[spear_lane].color.a = 0.35
	if spears_thrown > 1:
		_handle_rest(play_event(StringName("spear-%d" % spears_thrown)))


func _land_spear() -> void:
	# A spear that missed stays stuck where it landed until the next one.
	_spear.visible = lane != spear_lane
	room.flight = 2.0 if lane != spear_lane else -1.0
	_spear.position = Vector2(_lane_x[spear_lane], LANE_Y)
	_lane_glow[spear_lane].color.a = 0.0
	spear_phase = Spear.WAIT
	_spear_timer = _interval_sec
	if lane == spear_lane:
		spear_hits += 1
		_david.set_flash(true)
		take_hit(1)
		if _hit_limit > 0 and spear_hits >= _hit_limit:
			fail(&"spear-hits")
		return
	_david.set_flash(false)
	dodges += 1
	request_sfx(&"pickup")
	if dodges >= _dodge_goal and def.win_kind() == &"count-reached":
		_win_stage()


## Gap to the next note, in beats: the `pattern` in turn, or 1.
func _next_gap() -> float:
	if _pattern.is_empty():
		return 1.0
	var g: float = float(_pattern[_pattern_i % _pattern.size()])
	_pattern_i += 1
	return g


## OK on a shadow note: a sour note. The room dims and the streak breaks; the note fades away.
func _sour(i: int) -> void:
	_note_on[i] = 2
	_note_fade[i] = 1.0
	sour_notes += 1
	streak = 0
	brightness = maxf(0.0, brightness - _dim_step * _shadow_dim)
	room.flash = 0.0
	_snap_string()
	if strings_max <= 0:
		request_sfx(&"bump")


## A dark note played or a bright one missed: a string snaps. None left: play the song again.
func _snap_string() -> void:
	_mend_run = 0
	if strings_max <= 0 or not _strict or _finished:
		return
	request_sfx(&"bump")
	room.hurt = 1.0
	strings -= 1
	if strings <= 0 and not fail(&"too-dark"):
		strings = 1
	room.strings = strings


## Every `mendStreak` bright notes in a row tie a string on again.
func _mend_string() -> void:
	_mend_run += 1
	if strings >= strings_max or _mend_run < _mend_streak:
		return
	_mend_run = 0
	strings += 1
	room.strings = strings
	room.mended = 1.0
	request_sfx(&"pickup")


func _count_streak() -> void:
	streak += 1
	best_streak = maxi(best_streak, streak)
	if _streak_goal > 0 and streak >= _streak_goal and not _streak_told:
		_streak_told = true
		_handle_rest(play_event(&"streak"))


func _register_miss() -> void:
	streak = 0
	misses += 1
	miss_streak += 1
	if _dim_amount > 0.0 and miss_streak >= _dim_after:
		brightness = maxf(0.0, brightness - _dim_amount)
	_snap_string()


func _apply_backdrop() -> void:
	if backdrop != null:
		if _arrows:
			backdrop.color = SKY_START.lerp(SKY_END, shown_brightness)
		else:
			backdrop.color = DARK.lerp(WARM, shown_brightness)


func _spawn_note() -> void:
	for i in NOTE_POOL:
		if _note_on[i] == 0:
			_note_on[i] = 1
			_note_x[i] = SPAWN_X
			_notes[i].position = Vector2(SPAWN_X, _line_y())
			_notes[i].modulate.a = 1.0
			_notes[i].visible = true
			_spawned += 1
			var shadow: bool = not _arrows and _shadow_every > 1 and _spawned >= _shadow_from and _spawned % _shadow_every == 0
			_note_shadow[i] = 1 if shadow else 0
			_notes[i].shadow = shadow
			if _arrows:
				var d: int = _next_dir()
				_note_dir[i] = d
				(_notes[i] as ActorArrowNote).dir = d as ActorArrowNote.Dir
			return


func _retire(i: int) -> void:
	_note_on[i] = 0
	_notes[i].visible = false


## Notes currently on screen (tests use this to place hits).
func active_notes() -> int:
	var n: int = 0
	for i in NOTE_POOL:
		if _note_on[i] == 1:
			n += 1
	return n


## True when a note is inside the hit window right now.
func note_in_window() -> bool:
	for i in NOTE_POOL:
		if _note_on[i] == 1 and absf(_note_x[i] - LINE_X) <= _window_px:
			return true
	return false


## True when the note nearest the line inside the window is a shadow note (tests: let it pass).
func shadow_in_window() -> bool:
	var best: int = -1
	var best_d: float = _window_px
	for i in NOTE_POOL:
		if _note_on[i] != 1:
			continue
		var d: float = absf(_note_x[i] - LINE_X)
		if d <= best_d:
			best_d = d
			best = i
	return best >= 0 and _note_shadow[best] != 0


func _handle_rest(rest: Array) -> void:
	for b in rest:
		if not b is Dictionary:
			continue
		var beat: Dictionary = b as Dictionary
		var t: String = str(beat.get("type", ""))
		if t == "visual":
			StageUtil.set_backdrop(backdrop, str(beat.get("cue", "")))
		elif t == "end-card":
			var l: Dictionary = StageUtil.line_of(str(beat.get("line", "")))
			if not l.is_empty():
				request_line(StringName(str(l.get("speaker", "ui"))), str(l.get("text", "")), str(l.get("reference", "")))
