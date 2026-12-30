class_name StageCutscene
extends StagePlayBase
## Plays a cutscene's data beats in order. Lines wait for OK or a short auto-advance.
## `tutorial` beats hand control to the player (walk, return a sheep, sling a stone) until
## their `until` event happens. All text comes from LineBook through the data beats.
##
## Chapter 3 beats: `interactive` kind `watch-then-ok` (3.3): the arrow flies for `arrowFlightSec`
## (beat `seconds` overrides) and lands far past the boy; OK is ignored while it flies and once it has
## landed OK ends the beat ("come out"); D-pad does nothing; no failure is possible (after
## `arrowWaitSec` the beat moves on by itself). The beat's `then` list plays next. Faithful Friend
## (`arrowHintPerStage`) shows a faint trail behind the arrow: drawing only, never read by the beat.
## `unlock` {id} and `grant` {resource, amount} are reported through `grant_requested` (the host applies them).
##
## `visual` beats: the 3D view acts the scene out (StorySets). `holdSec` keeps a beat on screen that long
## before the next one; the stone in flight (2.7) holds for `cutawaySec`.
##
## Chapter 4: `quiet-moment` {seconds, music, line, okAfterSec} (4.1): David sits and plays his harp
## (the visual beat before it) while the song plays. The `line` prompt says what is happening and that OK goes on; OK works after
## `okAfterSec` (without it there is no skip), and the time also runs out by itself. The D-pad does nothing.
## Its `music` cue goes to the host through `music_requested`; an empty cue asks the host for the stage's own
## music again when the moment ends. The 4.8 final shot is the `visual` cue `bethlehem-night-star` (hills at
## night, resting sheep, a star) and stays behind the `end-card`; the 4.6 gold light and the 4.8 caption
## use the existing `gold-light` and `caption` beats (the host line queue gates the stage win).

enum Wait { NONE, LINE, TUTORIAL, QUIET, CUTAWAY, WATCH, OK, CHOOSE, HIDE }
enum SlowPhase { NONE, IN, HOLD, OUT }

## A `visual` beat was shown (tests and tools watch this; the stage itself draws it).
signal visual_requested(cue: StringName)
## The prompt with this line id no longer applies (OK ended the quiet moment): the host takes it away.
signal prompt_done(line_id: StringName)
## OK went past the line on screen: the host takes it away, so words and picture stay together.
signal line_skipped

## Placeholder scenes owned by this stage (visual cue id -> [kind, action]).
const LOCAL_CUE_SCENES: Dictionary = {
	"bethlehem-night-star": [&"night-hills", &"show"],
}

const SHEEP_SCENE: PackedScene = preload("res://actors/actor-sheep.tscn")
const ARROW_FROM: Vector2 = Vector2(420, 640)
const ARROW_TO: Vector2 = Vector2(1700, 790)
const ARROW_ARC: float = 220.0
const BOY_POS: Vector2 = Vector2(1060, 800)
const OK_GLYPH_POS: Vector2 = Vector2(960, 880)
## The throw tutorial: seconds the scene stays after the throw, and after the stone lands.
const AFTER_THROW_SEC: float = 1.5
const AFTER_HIT_SEC: float = 0.8
const TARGET_DISTANCE: float = 560.0
## The returned stray walks back to the flock, then stays this long before the step ends.
const RETURN_SPEED: float = 300.0
const RETURN_HOLD_SEC: float = 0.5
const RETURN_MAX_SEC: float = 6.0
## Lowest y a lost sheep may stand at in the 1.1 hills (above it is sky and far hills).
const STRAY_MIN_Y: float = 640.0
## The hiding game (3.3): the big stone (where the field diorama puts it), David's two hiding spots
## beside it, the boy's start beside Jonathan, and the arrow's flight time to a landing spot.
const HIDE_STONE_X: float = 760.0
const HIDE_SIDE_DX: float = 190.0
const HIDE_Y: float = 700.0
const RUNNER_Y: float = 800.0
const RUNNER_HOME_X: float = 420.0
const ARCHER_X: float = 230.0
const ARCHER_Y: float = 820.0
## Where the arrow leaves Jonathan's bow.
const BOW_POS: Vector2 = Vector2(ARCHER_X + 110.0, ARCHER_Y - 175.0)
## Jonathan bends the bow this long before the arrow flies.
const HIDE_DRAW_SEC: float = 0.7
## The share of the last arrow's time in which he bends it.
const DRAW_SHARE: float = 0.3
## A grown man and the boy, in canvas pixels at their feet, to one scale with David.
const ARCHER_H: float = 228.0
const RUNNER_H: float = 150.0
## The arrow lands this short of the boy; the ring moves over when he is this close to the stone.
const ARROW_SHORT_PX: float = 90.0
const RING_LEAD_PX: float = 170.0
const HIDE_ARROW_SEC: float = 0.9
const HIDE_PICK_SEC: float = 0.6

var beats: Array = []
var beat_index: int = -1
var waiting: Wait = Wait.NONE

var _wait_left: float = 0.0
var _wait_total: float = 0.0
var _until: String = ""
var _moved: float = 0.0
var _last_pos: Vector2 = Vector2.ZERO
var _thrown: bool = false
var _stray: ActorSheep = null
var _line_sec: float = 0.0
# Effects: bounded screen shake, slow motion (Engine.time_scale, always restored), cut-aways.
var _shake_left: float = 0.0
var _shake_total: float = 0.0
var _shake_amp: float = 0.0
var _shaken: bool = false
var _slow_phase: SlowPhase = SlowPhase.NONE
var _slow_clock: float = 0.0
var _slow_target: float = 1.0
var _slow_hold: float = 0.0
var _slow_ramp: float = 0.0
var _cutaway: StringName = &""
var _scene: ActorScene = null
var _scene_kind: StringName = &""
var _practice: ActorTarget = null
var _since_throw: float = 0.0
var _since_hit: float = 0.0
var _landed: bool = false
var _returning: bool = false
var _return_hold: float = 0.0
var _return_clock: float = 0.0
var _clock: float = 0.0
var _arrow: Node2D = null
var _trail: Line2D = null
## A plain "OK" button shape (no words) that pulses while OK ends the arrow beat.
var _ok_glyph: Node2D = null
var _arrow_from: Vector2 = ARROW_FROM
## A music cue is playing for the quiet moment (4.1).
var _quiet_music: bool = false
## Seconds before OK may end the quiet moment (-1: OK never does).
var _quiet_ok_after: float = -1.0
## `choose-brother` (1.5): the beat, the marker over the brother Samuel faces, and the D-pad edge.
var _choose_beat: Dictionary = {}
var _choose_marker: ActorReachRing = null
var _choose_idle: float = 0.0
var _choose_lines: int = 0
var _choose_done_left: float = -1.0
## True from asking about a son until the host has shown (and spoken) every line of it.
var _choose_talking: bool = false
var _prev_x: float = 0.0
## `hide-from-boy` (3.3): rounds of arrows the boy runs to fetch while David keeps the stone between them.
enum HidePhase { RUN, DRAW, ARROW, PICK, BACK }
var hide_round: int = 0
var hide_seen: int = 0
var hide_side: int = 1
var hide_exposure: float = 0.0
var runner: ActorFigure = null
## Jonathan with his bow, at the left of the field (3.3).
var archer: ActorFigure = null
## The gold ring on the side of the stone the boy cannot see: where David should be next.
var hide_ring: ActorReachRing = null
var _hide_beat: Dictionary = {}
var _hide_phase: HidePhase = HidePhase.RUN
var _hide_timer: float = 0.0
var _hide_spots: Array = []
var _hide_land: Vector2 = Vector2.ZERO
var _hide_told: bool = false
var _hide_retries: int = 0
var _ok_line: String = ""


func setup(stage_def: StageDef, run_model: RunModel, stack: ModifierStack) -> void:
	super(stage_def, run_model, stack)
	_blank_throws = true
	# A copy: an interactive beat splices its `then` beats in, and the LineBook cache must stay intact.
	beats = def.cutscene_beats().duplicate()
	beat_index = -1
	waiting = Wait.NONE
	_line_sec = def.param_float("lineSec", 0.0)
	david.visible = false
	_stray = SHEEP_SCENE.instantiate() as ActorSheep
	_stray.visible = false
	world.add_child(_stray)
	restore_time_scale()
	_shake_left = 0.0
	_shaken = false
	_cutaway = &""
	_scene = null
	_scene_kind = &""
	_practice = ActorTarget.new()
	_practice.visible = false
	world.add_child(_practice)
	_build_arrow()
	_quiet_music = false
	_choose_beat = {}
	_choose_done_left = -1.0
	_choose_marker = ActorReachRing.new()
	_choose_marker.solid = true
	_choose_marker.radius = 34.0
	_choose_marker.visible = false
	world.add_child(_choose_marker)
	runner = ActorFigure.new().setup(RUNNER_H, Color(0.4, 0.55, 0.32), Color(0.3, 0.2, 0.1))
	runner.visible = false
	# Placed before it joins the tree: the 3D view sizes a figure for the spot it first stands on.
	runner.position = Vector2(RUNNER_HOME_X, RUNNER_Y)
	world.add_child(runner)
	archer = ActorFigure.new().setup(ARCHER_H, Color(0.5, 0.2, 0.3), Color(0.32, 0.18, 0.1))
	archer.bow = true
	archer.position = Vector2(ARCHER_X, ARCHER_Y)
	archer.visible = false
	world.add_child(archer)
	hide_ring = ActorReachRing.new()
	hide_ring.solid = true
	hide_ring.radius = 74.0
	hide_ring.visible = false
	world.add_child(hide_ring)
	hide_round = 0
	hide_seen = 0
	_hide_beat = {}
	_ok_line = ""


func _build_arrow() -> void:
	_trail = Line2D.new()
	_trail.width = 10.0
	_trail.default_color = Color(1.0, 0.9, 0.5, BalanceData.feel("arrowTrailAlpha"))
	_trail.add_point(ARROW_FROM)
	_trail.add_point(ARROW_FROM)
	_trail.visible = false
	world.add_child(_trail)
	_arrow = Node2D.new()
	_arrow.visible = false
	var shaft: Line2D = Line2D.new()
	shaft.width = 9.0
	shaft.default_color = Color(0.5, 0.35, 0.2)
	shaft.add_point(Vector2(-60, 0))
	shaft.add_point(Vector2(50, 0))
	_arrow.add_child(shaft)
	for side in [-1.0, 1.0]:
		var fletch: Line2D = Line2D.new()
		fletch.width = 6.0
		fletch.default_color = Color(0.95, 0.93, 0.86)
		fletch.add_point(Vector2(-64, 12.0 * side))
		fletch.add_point(Vector2(-40, 0))
		_arrow.add_child(fletch)
	var head: Polygon2D = Polygon2D.new()
	head.polygon = PackedVector2Array([Vector2(50, -12), Vector2(80, 0), Vector2(50, 12)])
	head.color = Color(0.75, 0.75, 0.8)
	_arrow.add_child(head)
	world.add_child(_arrow)
	_ok_glyph = Node2D.new()
	_ok_glyph.position = OK_GLYPH_POS
	_ok_glyph.visible = false
	_ok_glyph.add_child(_disc(64.0, Color(1.0, 1.0, 1.0, 0.35)))
	_ok_glyph.add_child(_disc(44.0, Color(0.15, 0.15, 0.2, 0.9)))
	_ok_glyph.add_child(_disc(26.0, Color(1.0, 0.9, 0.5, 0.95)))
	world.add_child(_ok_glyph)


func _disc(radius: float, color: Color) -> Polygon2D:
	var d: Polygon2D = Polygon2D.new()
	var pts: PackedVector2Array = PackedVector2Array()
	for i in 24:
		pts.append(Vector2.from_angle(TAU * float(i) / 24.0) * radius)
	d.polygon = pts
	d.color = color
	return d


## True while the OK button shape is on screen (the arrow has landed and OK ends the beat).
func ok_glyph_shown() -> bool:
	return _ok_glyph != null and _ok_glyph.visible


## True while the faint Faithful Friend trail is drawn behind the arrow.
func arrow_trail_shown() -> bool:
	return _trail != null and _trail.visible


## Where the arrow is (tests: it must end far past the boy).
func arrow_x() -> float:
	return _arrow.position.x if _arrow != null else 0.0


func boy_x() -> float:
	return BOY_POS.x


func _on_begin() -> void:
	_apply_visuals(play_event(&"start"))
	_next_beat()


func report_stone_thrown() -> void:
	super()
	_note_throw()


func _note_throw() -> void:
	if not _thrown:
		_since_throw = 0.0
		_since_hit = 0.0
		_landed = false
	_thrown = true


## During the stone step the practice target is what the stone flies at.
func _pick_target() -> Node2D:
	if _practice != null and _practice.visible:
		return _practice
	return null


func _on_stone_hit(target: Node2D) -> void:
	if target == _practice and _practice != null:
		_practice.hit()
		request_sfx(&"hit")
		_landed = true
		_since_hit = 0.0


## OK in the tutorial throws a stone; in Lamb mode it plays the harp ring instead (no stone),
## which satisfies the stone-thrown step.
func on_action_tap() -> void:
	if _finished:
		return
	match waiting:
		Wait.TUTORIAL:
			if lamb_harp_mode():
				play_harp_tap()
				if _until == "stone-thrown":
					_note_throw()
					_landed = true
					if _practice != null and _practice.visible:
						_practice.hit(Color(1.0, 0.88, 0.45))
			else:
				super()
		Wait.LINE:
			if _wait_total - _wait_left >= BalanceData.feel("cutsceneMinLineSec"):
				line_skipped.emit()
				_next_beat()
		Wait.QUIET:
			if _quiet_ok_after >= 0.0 and _wait_total - _wait_left >= _quiet_ok_after:
				prompt_done.emit(StringName(str((beats[beat_index] as Dictionary).get("line", ""))))
				_next_beat()
		Wait.OK:
			_next_beat()
		Wait.CHOOSE:
			_ask_brother()
		Wait.HIDE:
			_hide_ok()


## The hold has no use in a cutscene.
func on_action_hold() -> void:
	pass


func _step(delta: float) -> void:
	_clock += delta
	if _scene_kind == &"hills":
		# David walks on the grass, not up into the sky.
		david.position.y = maxf(david.position.y, STRAY_MIN_Y - 40.0)
	_fx_step(delta)
	if _scene != null:
		_scene.advance(delta)
	if _practice != null:
		_practice.advance(delta)
	match waiting:
		Wait.LINE:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_next_beat()
		Wait.QUIET:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_next_beat()
		Wait.CUTAWAY:
			_wait_left -= delta
			if _wait_left <= 0.0:
				_next_beat()
		Wait.TUTORIAL:
			_check_tutorial(delta)
		Wait.WATCH:
			_fly_arrow(delta)
		Wait.OK:
			_wait_left -= delta
			_ok_glyph.scale = Vector2.ONE * (1.0 + 0.12 * sin(elapsed * 6.0))
			if _wait_left <= 0.0:
				_next_beat()
		Wait.CHOOSE:
			_choose_step(delta)
		Wait.HIDE:
			_hide_step(delta)
	_prev_x = input_dir.x


## David stays put while the cutscene drives him (choosing, hiding, the arrow flight).
func _move_david(delta: float) -> void:
	if waiting == Wait.CHOOSE or waiting == Wait.HIDE or waiting == Wait.WATCH or waiting == Wait.OK or waiting == Wait.QUIET:
		return
	super._move_david(delta)


func _check_tutorial(delta: float) -> void:
	_moved += david.position.distance_to(_last_pos)
	_last_pos = david.position
	var done: bool = false
	match _until:
		"david-moved":
			done = _moved >= BalanceData.feel("tutorialMovedDistance")
		"sheep-returned":
			done = _check_return(delta)
		"stone-thrown":
			done = _check_throw(delta)
		_:
			done = true
	if done:
		_next_beat()


## The stray is picked up when David is near, then visibly walks back to the flock; the step ends once it is there.
func _check_return(delta: float) -> bool:
	if not _returning:
		if _stray.state == ActorSheep.State.LOST and _stray.position.distance_to(david.position) <= BalanceData.feel("tutorialReturnRadius"):
			_stray.rescue(return_spot(), BalanceData.feel("sheepReturnSpeed"))
			report_sheep_saved()
			_returning = true
			_return_hold = 0.0
			_return_clock = 0.0
		return false
	_return_clock += delta
	# In the tree the sheep walks itself; outside it (tests) the stage steps it.
	if not _stray.is_inside_tree():
		_stray.advance_return(delta)
	if _stray.returning and _return_clock < RETURN_MAX_SEC:
		_stray.scale.x = -1.0 if return_spot().x < _stray.position.x else 1.0
		return false
	_stray.position = return_spot()
	if _scene != null:
		_scene.sheep_returned()
	_return_hold += delta
	return _return_hold >= RETURN_HOLD_SEC


## Where the returned sheep rejoins the flock.
func return_spot() -> Vector2:
	return ActorHills.RETURN_SPOT


## The throw step ends only after the stone has flown, landed and popped (or the harp ring has played).
func _check_throw(delta: float) -> bool:
	if not _thrown:
		return false
	_since_throw += delta
	if _landed:
		_since_hit += delta
	if _since_throw >= AFTER_THROW_SEC * 3.0:
		return true
	return _since_throw >= AFTER_THROW_SEC and _landed and _since_hit >= AFTER_HIT_SEC


func _next_beat() -> void:
	waiting = Wait.NONE
	_end_quiet()
	_ok_glyph.visible = false
	_hide_cutaways()
	david.visible = false
	_stray.visible = false
	runner.visible = false
	hide_ring.visible = false
	archer.visible = false
	_stray.scale.x = 1.0
	_stray.rotation = 0.0
	_practice.visible = false
	if _scene != null:
		_scene.set_glow(false)
	while not _finished:
		beat_index += 1
		if beat_index >= beats.size():
			_finish()
			return
		if not beats[beat_index] is Dictionary:
			continue
		if _start_beat(beats[beat_index] as Dictionary):
			return


## Starts a beat. Returns true when it waits (so the loop stops), false to continue at once.
func _start_beat(beat: Dictionary) -> bool:
	var t: String = str(beat.get("type", ""))
	match t:
		"visual":
			return _start_visual(str(beat.get("cue", "")), float(beat.get("holdSec", 0.0)))
		"sfx":
			_start_sfx(str(beat.get("cue", "")), beat)
			return false
		"shake":
			_start_shake(float(beat.get("amount", 0.0)), float(beat.get("seconds", 0.0)))
			return false
		"slow-motion":
			_start_slowmo(float(beat.get("scale", 0.0)), float(beat.get("seconds", 0.0)))
			return false
		"narration", "dialogue", "caption":
			_show_line(beat, false)
			_wait_line(beat)
			return true
		"gold-light":
			if _scene != null:
				_scene.set_glow(true)
			_show_line(beat, true)
			_wait_line(beat)
			return true
		"end-card":
			StageUtil.set_backdrop(backdrop, "end-card")
			_show_line(beat, false)
			_wait_line(beat)
			return true
		"quiet-moment":
			_start_quiet(beat)
			return true
		"tutorial":
			_show_line(beat, false)
			_begin_tutorial(str(beat.get("until", "")))
			return true
		"interactive":
			return _start_interactive(beat)
		"unlock":
			report_grant(StringName(str(beat.get("id", ""))), 1)
			return false
		"grant":
			report_grant(StringName(str(beat.get("resource", ""))), int(beat.get("amount", 0)))
			return false
	return false


## The quiet moment: OK goes on once `okAfterSec` has passed, or the time runs out by itself. The beat's music cue is handed to the host.
func _start_quiet(beat: Dictionary) -> void:
	_wait(Wait.QUIET, float(beat.get("seconds", BalanceData.feel("cutsceneQuietSec"))))
	_quiet_ok_after = float(beat.get("okAfterSec", -1.0))
	_show_line(beat, false)
	var music: String = str(beat.get("music", ""))
	if not music.is_empty():
		_quiet_music = true
		music_requested.emit(StringName(music))


func _end_quiet() -> void:
	if _quiet_music:
		_quiet_music = false
		music_requested.emit(&"")


## True while the quiet moment runs (tests).
func quiet_active() -> bool:
	return waiting == Wait.QUIET


func _wait(kind: Wait, seconds: float) -> void:
	waiting = kind
	_wait_left = seconds
	_wait_total = seconds


## How long a line stays when nobody presses OK: never shorter than the subtitle box holds its words
## or than it takes to say them.
func _wait_line(beat: Dictionary) -> void:
	var text: String = str(StageUtil.line_of(str(beat.get("line", ""))).get("text", ""))
	var hold: float = maxf(float(beat.get("seconds", _line_sec)), LineQueue.hold_for(text))
	_wait(Wait.LINE, LineQueue.hold_with_voice(hold, voice_seconds, StringName(str(beat.get("line", "")))))


func _show_line(beat: Dictionary, gold: bool) -> void:
	var l: Dictionary = StageUtil.line_of(str(beat.get("line", "")))
	if l.is_empty():
		return
	if gold:
		request_gold_light(str(l.get("text", "")), str(l.get("reference", "")), float(beat.get("seconds", 0.0)), StringName(str(l.get("id", ""))))
	else:
		emit_story_line(l)


func _begin_tutorial(until: String) -> void:
	waiting = Wait.TUTORIAL
	_until = until
	_moved = 0.0
	_thrown = false
	_landed = false
	_returning = false
	_since_throw = 0.0
	_since_hit = 0.0
	_last_pos = david.position
	david.visible = true
	if _scene != null:
		_scene.begin_play()
	if until == "sheep-returned":
		_stray.set_state(ActorSheep.State.LOST)
		var p: Vector2 = (david.position + Vector2(420, -120)).clamp(FIELD.position, FIELD.end)
		if _scene_kind == &"hills":
			p.y = maxf(p.y, STRAY_MIN_Y)
		_stray.position = p
		_stray.visible = true
	elif until == "stone-thrown":
		_place_practice()


## The practice target stands a long throw away, on the side of David with more room.
func _place_practice() -> void:
	var side: float = 1.0 if david.position.x < FIELD.get_center().x else -1.0
	var x: float = clampf(david.position.x + side * TARGET_DISTANCE, FIELD.position.x + 80.0, FIELD.end.x - 80.0)
	# On the open grass in front of the flock, level with David.
	var y: float = clampf(david.position.y, 830.0, 860.0)
	_practice.position = Vector2(x, y)
	_practice.rotation = 0.0
	_practice.visible = true
	david.set_facing(Vector2(side, 0.0))


func _finish() -> void:
	waiting = Wait.NONE
	_end_quiet()
	_hide_arrow()
	_hide_cutaways()
	_end_effects()
	david.visible = false
	for b in play_event(&"win"):
		if b is Dictionary and str((b as Dictionary).get("type", "")) == "visual":
			StageUtil.set_backdrop(backdrop, str((b as Dictionary).get("cue", "")))
	win()


# --- Interactive beat: watch the arrow, then OK (3.3) ---

## `watch-then-ok`: starts the arrow flight. Other kinds are skipped. The beat's `then` beats are
## spliced in right after it and play once OK ends the beat.
func _start_interactive(beat: Dictionary) -> bool:
	var kind: String = str(beat.get("kind", ""))
	if kind == "choose-brother":
		return _start_choose(beat)
	if kind == "hide-from-boy":
		return _start_hide(beat)
	if kind != "watch-then-ok":
		return false
	return _start_watch(beat)


func _fly_arrow(delta: float) -> void:
	_wait_left = maxf(_wait_left - delta, 0.0)
	# Jonathan bends his bow, then the arrow flies.
	var at: float = clampf(1.0 - _wait_left / maxf(_wait_total, 0.01), 0.0, 1.0)
	var k: float = clampf((at - DRAW_SHARE) / (1.0 - DRAW_SHARE), 0.0, 1.0)
	archer.bow_pull = clampf(at / DRAW_SHARE, 0.0, 1.0) if k <= 0.0 else 0.0
	_arrow.visible = k > 0.0
	_arrow.position = _arrow_from.lerp(ARROW_TO, k) + Vector2(0.0, -sin(k * PI) * ARROW_ARC)
	_arrow.rotation = _arrow_angle(_arrow_from, ARROW_TO, ARROW_ARC, k)
	_trail.set_point_position(1, _arrow.position)
	if k >= 1.0:
		waiting = Wait.OK
		_wait_left = BalanceData.feel("arrowWaitSec")
		_wait_total = _wait_left
		_ok_glyph.visible = true
		var l: Dictionary = StageUtil.line_of(_ok_line)
		if not l.is_empty():
			emit_story_line(l)


func _hide_arrow() -> void:
	if _arrow == null:
		return
	_arrow.visible = false
	_trail.visible = false
	runner.visible = false
	_ok_glyph.visible = false


# --- Visual cues and effects (2.3, 2.4, 2.7) ---

## Shows a visual cue and holds it `hold` seconds. A cue that would show a corpse is dropped (Goliath's
## fall in 2.7 is the one death that is acted out, without blood). The stone in flight holds the scene for
## `cutawaySec`. Returns true when it waits.
func _start_visual(cue: String, hold: float = 0.0) -> bool:
	if StageUtil.is_body_cue(cue):
		return false
	StageUtil.set_backdrop(backdrop, cue)
	_play_scene(cue)
	if _arrow != null and StorySets.scene_of(cue) != StorySets.scene_of("arrow-lands-past-boy"):
		_arrow.visible = false
		_trail.visible = false
	visual_requested.emit(StringName(cue))
	var kind: StringName = StageUtil.cutaway_kind(cue)
	if kind != &"":
		_cutaway = kind
		_wait(Wait.CUTAWAY, BalanceData.feel("cutawaySec"))
		return true
	if hold > 0.0:
		_cutaway = &"hold"
		_wait(Wait.CUTAWAY, hold)
		return true
	return false


## Draws the placeholder scene a visual cue stands for (see StageUtil.CUE_SCENES) and starts its action.
func _play_scene(cue: String) -> void:
	var kind: StringName = _scene_kind_of(cue)
	if kind == &"":
		return
	if _scene == null or _scene_kind != kind:
		if _scene != null:
			world.remove_child(_scene)
			_scene.queue_free()
		match kind:
			&"hills":
				_scene = ActorHills.new()
			&"night-hills":
				_scene = ActorArkNightHills.new()
			_:
				_scene = ActorHouse.new()
		_scene_kind = kind
		if _scene is ActorHouse:
			(_scene as ActorHouse).wait_for_choice = _has_interactive("choose-brother")
		world.add_child(_scene)
		world.move_child(_scene, backdrop.get_index() + 1)
	_scene.play(_scene_action_of(cue))


func _has_interactive(kind: String) -> bool:
	for b in beats:
		if b is Dictionary and str((b as Dictionary).get("type", "")) == "interactive" and str((b as Dictionary).get("kind", "")) == kind:
			return true
	return false


func _scene_kind_of(cue: String) -> StringName:
	if LOCAL_CUE_SCENES.has(cue):
		return (LOCAL_CUE_SCENES[cue] as Array)[0] as StringName
	return StageUtil.scene_kind(cue)


func _scene_action_of(cue: String) -> StringName:
	if LOCAL_CUE_SCENES.has(cue):
		return (LOCAL_CUE_SCENES[cue] as Array)[1] as StringName
	return StageUtil.scene_action(cue)


## `sfx` beat: the cue goes to the host. The cues `slow-motion` and `screen-shake` also start the effect.
func _start_sfx(cue: String, beat: Dictionary) -> void:
	request_sfx(StringName(cue))
	if cue == "slow-motion":
		_start_slowmo(float(beat.get("scale", 0.0)), float(beat.get("seconds", 0.0)))
	elif cue == "screen-shake":
		_start_shake(float(beat.get("amount", 0.0)), float(beat.get("seconds", 0.0)))


func _hide_cutaways() -> void:
	_cutaway = &""


## Bounded screen shake of the scene. 0 for amount or seconds uses the data defaults (balance feel).
func _start_shake(amount: float, seconds: float) -> void:
	var amp: float = amount if amount > 0.0 else BalanceData.feel("shakePx")
	var sec: float = seconds if seconds > 0.0 else BalanceData.feel("shakeSec")
	_shaken = true
	_shake_amp = clampf(amp, 0.0, BalanceData.feel("shakeMaxPx"))
	_shake_total = maxf(sec, 0.0)
	_shake_left = maxf(_shake_left, _shake_total)


## Slow motion: Engine.time_scale eases to `scale`, holds `seconds` of real time, eases back to 1.0.
## 0 for either uses the data defaults. Every way out of the stage restores 1.0.
func _start_slowmo(scale: float, seconds: float) -> void:
	_slow_target = clampf(scale if scale > 0.0 else BalanceData.feel("slowMotionScale"), 0.05, 1.0)
	_slow_hold = seconds if seconds > 0.0 else BalanceData.feel("slowMotionSec")
	_slow_ramp = maxf(BalanceData.feel("slowMotionRampSec"), 0.01)
	_slow_clock = 0.0
	_slow_phase = SlowPhase.IN


func _fx_step(delta: float) -> void:
	if _shake_left > 0.0:
		_shake_left = maxf(_shake_left - delta, 0.0)
		var a: float = _shake_amp * (_shake_left / _shake_total) if _shake_total > 0.0 else 0.0
		world.position = Vector2(_rng.randf_range(-a, a), _rng.randf_range(-a, a))
		if _shake_left <= 0.0:
			world.position = Vector2.ZERO
	if _slow_phase == SlowPhase.NONE:
		return
	# `delta` already carries the time scale; real seconds are delta / scale.
	_slow_clock += delta / maxf(Engine.time_scale, 0.01)
	match _slow_phase:
		SlowPhase.IN:
			var k: float = minf(_slow_clock / _slow_ramp, 1.0)
			Engine.time_scale = lerpf(1.0, _slow_target, k)
			if k >= 1.0:
				_slow_phase = SlowPhase.HOLD
				_slow_clock = 0.0
		SlowPhase.HOLD:
			Engine.time_scale = _slow_target
			if _slow_clock >= _slow_hold:
				_slow_phase = SlowPhase.OUT
				_slow_clock = 0.0
		SlowPhase.OUT:
			var k2: float = minf(_slow_clock / _slow_ramp, 1.0)
			Engine.time_scale = lerpf(_slow_target, 1.0, k2)
			if k2 >= 1.0:
				restore_time_scale()


func is_slow_motion() -> bool:
	return _slow_phase != SlowPhase.NONE


## Puts the engine clock back to normal and cancels any slow motion. Safe to call at any time.
func restore_time_scale() -> void:
	_slow_phase = SlowPhase.NONE
	Engine.time_scale = 1.0


func _end_effects() -> void:
	restore_time_scale()
	_shake_left = 0.0
	if world != null:
		world.position = Vector2.ZERO


func _exit_tree() -> void:
	_end_effects()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_PREDELETE:
		if _slow_phase != SlowPhase.NONE:
			restore_time_scale()


# --- Interactive beat: Samuel asks about each brother (1.5) ---

## `choose-brother` {lines, eliabLine, idleSec}: D-pad left / right walks Samuel along the row, OK asks
## about the brother he faces. Every answer is "not this one" (the `lines`, in turn; Eliab, the tallest,
## gets `eliabLine`), and that brother steps back. When all seven were asked the beat ends. After
## `idleSec` with no OK Samuel asks the next brother himself, so the beat can never stall.
func _start_choose(beat: Dictionary) -> bool:
	var house: ActorHouse = _scene as ActorHouse
	if house == null:
		return false
	_choose_beat = beat
	_choose_talking = false
	_choose_idle = 0.0
	_choose_lines = 0
	_choose_done_left = -1.0
	_prev_x = input_dir.x
	house.start_choosing()
	_choose_marker.visible = true
	_choose_marker.position = house.brother_top(0)
	waiting = Wait.CHOOSE
	return true


func choosing() -> bool:
	return waiting == Wait.CHOOSE


func choose_index() -> int:
	var house: ActorHouse = _scene as ActorHouse
	return house.choose_index if house != null else -1


## D-pad step for the choosing beat (tests call it; in play `_choose_step` reads the D-pad edge).
func choose_move(dir: int) -> void:
	var house: ActorHouse = _scene as ActorHouse
	if waiting != Wait.CHOOSE or house == null:
		return
	house.move_choice(dir)
	_choose_idle = 0.0


func _choose_step(delta: float) -> void:
	var house: ActorHouse = _scene as ActorHouse
	if house == null:
		_next_beat()
		return
	if _choose_done_left >= 0.0:
		_choose_done_left -= delta
		if _choose_done_left < 0.0 and wait_for_lines and _choose_talking:
			_choose_done_left = 0.0
		elif _choose_done_left < 0.0:
			_end_choose()
			_next_beat()
		return
	if input_dir.x > 0.5 and _prev_x <= 0.5:
		choose_move(1)
	elif input_dir.x < -0.5 and _prev_x >= -0.5:
		choose_move(-1)
	_choose_marker.position = house.brother_top(house.choose_index)
	_choose_marker.modulate.a = 0.7 + 0.3 * sin(_clock * 6.0)
	_choose_idle += delta
	if _choose_idle >= float(_choose_beat.get("idleSec", 10.0)):
		var n: int = house.next_unasked()
		if n >= 0:
			house.choose_index = n
		_ask_brother()


func _ask_brother() -> void:
	var house: ActorHouse = _scene as ActorHouse
	if house == null or _choose_done_left >= 0.0:
		return
	_choose_idle = 0.0
	if not house.ask_current():
		# OK on a son already asked moves on to the next one not yet asked, so pressing OK always helps.
		var n: int = house.next_unasked()
		if n < 0:
			return
		house.choose_index = n
		if not house.ask_current():
			return
	var id: String = ""
	if house.choose_index == 0 and not str(_choose_beat.get("eliabLine", "")).is_empty():
		id = str(_choose_beat["eliabLine"])
	else:
		var pool: Array = _choose_beat.get("lines", []) as Array
		if not pool.is_empty():
			id = str(pool[_choose_lines % pool.size()])
			_choose_lines += 1
	var l: Dictionary = StageUtil.line_of(id)
	if not l.is_empty():
		_choose_talking = true
		emit_story_line(l)
	request_sfx(&"pickup")
	if house.asked_count() >= ActorHouse.BROTHER_COUNT:
		_choose_marker.visible = false
		_choose_done_left = float(_choose_beat.get("endHoldSec", 1.5))


func _end_choose() -> void:
	_choose_done_left = -1.0
	_choose_marker.visible = false
	var house: ActorHouse = _scene as ActorHouse
	if house != null:
		house.end_choosing()


# --- Interactive beat: hide behind the stone (3.3) ---

## `hide-from-boy` {spots, runnerSpeed, seenSec, sightPx, hideLine, okLine, then}: the boy runs to each x in
## `spots`, Jonathan's arrow lands short of him, and he brings it back (an arrow past the boy is the sign to
## run, so it comes only at the end). A gold ring shows the side of the stone the boy cannot see. The boy must not see David (1 Samuel 20:39): D-pad
## left / right moves David to the other side of the big stone, and he must stay on the side away from
## the boy. On the same side and within `sightPx` the boy notices him after `seenSec` (notice-time
## modifier; Lamb never notices): the boy stops, looks, and that arrow is shot again (never a failure;
## `seenLine` plays the first time). After `maxRetries` sightings in one round the boy stops looking for
## that round, so a child who does not move still gets through. After the last round the beat turns into the old
## `watch-then-ok` flight (the arrow lands far past the boy, OK comes out) with the same `then` beats.
func _start_hide(beat: Dictionary) -> bool:
	_hide_beat = beat
	_hide_spots = beat.get("spots", []) as Array
	if _hide_spots.is_empty():
		return _start_watch(beat)
	_start_visual(str(beat.get("cue", "")))
	hide_round = 0
	hide_seen = 0
	hide_exposure = 0.0
	_hide_retries = 0
	_hide_told = false
	hide_side = 1
	_prev_x = input_dir.x
	david.visible = true
	david.position = Vector2(HIDE_STONE_X + HIDE_SIDE_DX, HIDE_Y)
	david.set_facing(Vector2(-1, 0))
	runner.position = Vector2(RUNNER_HOME_X, RUNNER_Y)
	runner.visible = true
	archer.visible = true
	hide_ring.visible = true
	_start_hide_round()
	_place_hide_ring()
	waiting = Wait.HIDE
	var l: Dictionary = StageUtil.line_of(str(beat.get("hideLine", "")))
	if not l.is_empty():
		emit_story_line(l)
	return true


## The whispered reminder was read: the hiding prompt comes back.
func on_lines_drained() -> void:
	_choose_talking = false
	if waiting == Wait.HIDE:
		restore_prompt()


func hiding() -> bool:
	return waiting == Wait.HIDE


## The boy's x (tests).
func runner_x() -> float:
	return runner.position.x


## D-pad step for the hiding beat (tests call it; in play `_hide_step` reads the D-pad edge).
func hide_move(dir: int) -> void:
	if waiting != Wait.HIDE or dir == 0:
		return
	hide_side = 1 if dir > 0 else -1
	david.position = Vector2(HIDE_STONE_X + HIDE_SIDE_DX * float(hide_side), HIDE_Y)
	david.set_facing(Vector2(-float(hide_side), 0))


## True while the stone is not between David and the boy.
func hide_exposed() -> bool:
	return signf(runner.position.x - HIDE_STONE_X) == float(hide_side) and absf(runner.position.x - david.position.x) <= float(_hide_beat.get("sightPx", 700.0))


func _start_hide_round() -> void:
	_hide_phase = HidePhase.RUN
	hide_exposure = 0.0
	_hide_land = Vector2(float(_hide_spots[hide_round]) - ARROW_SHORT_PX, RUNNER_Y)
	_arrow.visible = false


func _draw_bow() -> void:
	_hide_phase = HidePhase.DRAW
	_hide_timer = HIDE_DRAW_SEC


func _shoot_short() -> void:
	archer.bow_pull = 0.0
	_hide_phase = HidePhase.ARROW
	_hide_timer = HIDE_ARROW_SEC
	_arrow.visible = true
	_arrow.position = BOW_POS
	request_sfx(&"bounce")


## The side of the stone away from the boy, a little ahead of time: it changes just before he runs past.
func _place_hide_ring() -> void:
	var lead: float = RING_LEAD_PX if _hide_phase == HidePhase.RUN else (-RING_LEAD_PX if _hide_phase == HidePhase.BACK else 0.0)
	var side: float = -1.0 if runner.position.x + lead > HIDE_STONE_X else 1.0
	hide_ring.position = Vector2(HIDE_STONE_X + HIDE_SIDE_DX * side, HIDE_Y)
	hide_ring.color = Color(1.0, 0.85, 0.3) if side == float(hide_side) else Color(1.0, 0.45, 0.25)
	hide_ring.queue_redraw()


## Which way the arrow points at `k` of its flight.
func _arrow_angle(from: Vector2, to: Vector2, arc: float, k: float) -> float:
	return Vector2(to.x - from.x, to.y - from.y - cos(k * PI) * PI * arc).angle()


func _hide_ok() -> void:
	pass


func _hide_step(delta: float) -> void:
	if input_dir.x > 0.5 and _prev_x <= 0.5:
		hide_move(1)
	elif input_dir.x < -0.5 and _prev_x >= -0.5:
		hide_move(-1)
	var speed: float = float(_hide_beat.get("runnerSpeed", 420.0))
	match _hide_phase:
		HidePhase.ARROW:
			_hide_timer -= delta
			var k: float = clampf(1.0 - _hide_timer / HIDE_ARROW_SEC, 0.0, 1.0)
			_arrow.position = BOW_POS.lerp(_hide_land, k) + Vector2(0.0, -sin(k * PI) * ARROW_ARC * 0.7)
			_arrow.rotation = _arrow_angle(BOW_POS, _hide_land, ARROW_ARC * 0.7, k)
			if _hide_timer <= 0.0:
				_hide_phase = HidePhase.PICK
				_hide_timer = HIDE_PICK_SEC
		HidePhase.RUN:
			var out_x: float = _hide_land.x + ARROW_SHORT_PX
			runner.position.x = move_toward(runner.position.x, out_x, speed * delta)
			runner.scale.x = 1.0
			if absf(runner.position.x - out_x) < 1.0:
				_draw_bow()
		HidePhase.DRAW:
			_hide_timer -= delta
			archer.bow_pull = clampf(1.0 - _hide_timer / HIDE_DRAW_SEC, 0.0, 1.0)
			if _hide_timer <= 0.0:
				_shoot_short()
		HidePhase.PICK:
			_hide_timer -= delta
			runner.position.x = move_toward(runner.position.x, _hide_land.x, speed * delta)
			runner.scale.x = -1.0
			if _hide_timer <= 0.0:
				_arrow.visible = false
				_hide_phase = HidePhase.BACK
		HidePhase.BACK:
			runner.position.x = move_toward(runner.position.x, RUNNER_HOME_X, speed * delta)
			runner.scale.x = -1.0
			if absf(runner.position.x - RUNNER_HOME_X) < 1.0:
				hide_round += 1
				_hide_retries = 0
				if hide_round >= _hide_spots.size():
					_end_hide()
					return
				_start_hide_round()
	runner.position.y = RUNNER_Y - (absf(sin(_clock * 14.0)) * 10.0 if _hide_phase == HidePhase.RUN or _hide_phase == HidePhase.BACK else 0.0)
	_place_hide_ring()
	if _hide_phase == HidePhase.ARROW or _hide_phase == HidePhase.DRAW or not enemies_enabled() or _hide_retries >= int(_hide_beat.get("maxRetries", 2)):
		hide_exposure = 0.0
		david.set_flash(false)
		return
	if hide_exposed():
		hide_exposure += delta
		david.set_flash(true)
		if hide_exposure >= get_modifier(&"notice-time", float(_hide_beat.get("seenSec", 0.6))):
			_hide_spotted()
	else:
		hide_exposure = maxf(0.0, hide_exposure - delta * 2.0)
		david.set_flash(false)


## The boy almost saw David: he stops, turns, and walks back; Jonathan shoots that arrow again.
func _hide_spotted() -> void:
	hide_seen += 1
	_hide_retries += 1
	hide_exposure = 0.0
	david.set_flash(false)
	request_sfx(&"bump")
	if not _hide_told:
		_hide_told = true
		var l: Dictionary = StageUtil.line_of(str(_hide_beat.get("seenLine", "")))
		if not l.is_empty():
			emit_story_line(l)
	runner.position.x = RUNNER_HOME_X
	_start_hide_round()


func _end_hide() -> void:
	hide_ring.visible = false
	david.set_flash(false)
	_start_watch(_hide_beat)


## The original arrow flight (`watch-then-ok`): splices `then`, flies the arrow far past the boy.
func _start_watch(beat: Dictionary) -> bool:
	var then: Variant = beat.get("then", [])
	if then is Array:
		for i in (then as Array).size():
			beats.insert(beat_index + 1 + i, (then as Array)[i])
	var sec: float = float(beat.get("seconds", 0.0))
	_wait(Wait.WATCH, sec if sec > 0.0 else BalanceData.feel("arrowFlightSec"))
	runner.position = BOY_POS
	runner.scale.x = 1.0
	runner.visible = true
	archer.visible = archer.visible or beat.has("spots")
	david.visible = beat.has("spots")
	_ok_line = str(beat.get("okLine", ""))
	_arrow.visible = false
	_arrow.rotation = 0.0
	# In 3.3 Jonathan stands there with his bow: the arrow leaves from him.
	_arrow_from = BOW_POS if beat.has("spots") else ARROW_FROM
	_arrow.position = _arrow_from
	_trail.set_point_position(0, _arrow_from)
	_trail.set_point_position(1, _arrow_from)
	_trail.visible = int(get_feature(&"arrowHintPerStage", 0)) > 0
	return true
