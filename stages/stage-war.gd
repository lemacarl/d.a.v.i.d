class_name StageWar
extends StageFight
## Stage type `war`: a long battle in parts (the King's battles). `parts` lists them in order; each is played by a
## WarPart of its `kind` (stages/war/). A part begins with David's banner going up, a line or two and a short rest;
## from then on a fallen David starts again there (`part_reached`). One heart comes back between parts (not in Hard).
##
## Keys every part may have: `kind`, `set` (the place, view3d/war-sets.gd), `start` [x, y], `banner` [x, y], `prompt`
## (param key of the ui line), `rocks` [[x, y, r]], `strip` [top, bottom] (where people can walk), `hero` (whom the player
## is), `allies` (how many of David's men), `story` (events told somewhere in the part) and `lamb` [x, y].
## Events: `enter`, `part-1` ... as a part begins, `part-1-end` ... as it ends, the names in `story`, and `win`.
##
## Lamb has no enemies: every part is a walk to `lamb`, or its own story action (kind `act`), and all its lines are told.

const REST_SEC: float = 2.2
## The next part waits no longer than this for the lines to end.
const REST_MAX_SEC: float = 16.0
## The lines at the start of the battle may take longer. Till they end the hero stays near his place, and OK
## goes on to the next line.
const OPENING_MAX_SEC: float = 60.0
const OPENING_PX: float = 170.0
const KINDS: Dictionary = {
	"fight": preload("res://stages/war/war-fight.gd"),
	"wall": preload("res://stages/war/war-wall.gd"),
	"act": preload("res://stages/war/war-act.gd"),
	"walk": preload("res://stages/war/war-walk.gd"),
	"run": preload("res://stages/war/war-run.gd"),
	"hold": preload("res://stages/war/war-hold.gd"),
	"lines": preload("res://stages/war/war-lines.gd"),
	"duel": preload("res://stages/war/war-duel.gd"),
	"giant": preload("res://stages/war/war-giant.gd"),
	"sneak": preload("res://stages/war/war-sneak.gd"),
}

signal line_skipped

var parts: Array = []
var part: int = 0
var job: WarPart = null
## Between two parts: nobody attacks, the banner goes up and someone speaks.
var resting: bool = false
var banner: ActorBanner = null
var props: Array[ActorProp] = []
var standing: Array[ActorProp] = []
## David's men stand behind him and do not strike.
var allies_wait: bool = false
var foe_share: float = 1.0
## Seconds a man wards off every blow after one has hit him (param `wardSec`).
var _ward_sec: float = 0.8
var captain: ActorSoldier = null
var parts_lost: int = 0
var _strip: Vector2 = Vector2(FIELD.position.y + 40.0, FIELD.end.y - 20.0)
## People walk no farther right than this (param `right`: tents and walls begin there).
var _right: float = FIELD.end.x
var _marker: ActorGoalMarker = null
var _badge: Node2D = null
var _boss_bar: ActorMeter = null
var _boss_max: int = 1
var _rallies: int = 0
var _rally_men: int = 0
var _rest_t: float = 0.0
var _quiet: bool = true
var _told: Dictionary = {}
var _rocks: Array[ColorRect] = []
var _set: String = ""
var _veil: ColorRect = null
var _opening: bool = false
var _from: Vector2 = Vector2.ZERO
## The slide of a man who was pushed (ActorSoldier.slide), px a second.
## So long the words stay that say why the part begins again (Shepherd).
const LOST_SEC: float = 3.0
const SLIDE: float = 1100.0


func setup(stage_def: StageDef, run_model: RunModel, stack: ModifierStack) -> void:
	super(stage_def, run_model, stack)
	parts = def.param_array("parts")
	foe_share = clampf(def.param_float("foeShare", 1.0), 0.1, 1.0)
	_spear_cooldown = def.param_float("jabSec", _spear_cooldown)
	_ward_sec = def.param_float("wardSec", 0.8)
	_right = def.param_float("right", FIELD.end.x)
	job = null
	props.clear()
	_rocks.clear()
	_told.clear()
	captain = null
	parts_lost = 0
	_set = ""
	banner = ActorBanner.new()
	world.add_child(banner)
	if enemies_enabled():
		for i in FIGHTER_MAX:
			_new_soldier(&"philistine").windup_sec = def.param_float("windupSec", ActorSoldier.WINDUP_SEC)
	_marker = ActorGoalMarker.new()
	world.add_child(_marker)
	_badge = StageUtil.make_ok_badge(world)
	# Things that stand there from the beginning (the idols): a part of kind `act` may use them.
	standing.clear()
	for q in def.param_array("props"):
		var p: ActorProp = ActorProp.new(StringName(str(q["kind"])), spot(q["at"], Vector2.ZERO), float(q.get("size", 1.0)))
		world.add_child(p)
		standing.append(p)
	_boss_bar = ActorMeter.new()
	_boss_bar.color = Color(0.95, 0.55, 0.25)
	_boss_bar.visible = false
	world.add_child(_boss_bar)
	_veil = StageUtil.make_rect(self, Rect2(Vector2.ZERO, StageUtil.SCREEN), Color.BLACK)
	_veil.modulate.a = 0.0
	_build_allies(ALLY_MAX)
	for a in allies:
		a.visible = false
	var from: int = clampi(run.stage_part if run != null else 0, 0, maxi(parts.size() - 1, 0))
	# Starting at a later banner: the place and the hero's spot carry over from the parts before.
	for i in from:
		if (parts[i] as Dictionary).has("set"):
			def.params["set"] = parts[i]["set"]
		if (parts[i] as Dictionary).has("hero"):
			def.params["costume"] = parts[i]["hero"]
	if from > 0 and not (parts[from] as Dictionary).has("start"):
		# He gets up beside the banner he reached.
		david.position = _keep_in(spot((parts[from] as Dictionary).get("banner"), david.position) + Vector2(130, 90))
		for i in allies.size():
			allies[i].position = _keep_in(david.position + _ally_slot(i))
	_lay_out(from)
	world.move_child(david, -1)


func _on_begin() -> void:
	_eat_food()
	spawn_companion_if_blessed()
	if part == 0:
		_apply_visuals(play_event(&"enter"))
	_announce()
	_opening = part == 0 and not _quiet
	_from = david.position


## Parameters of the part that is played now.
func cfg() -> Dictionary:
	return BalanceData.as_dict(parts[part]) if part < parts.size() else {}


static func spot(v: Variant, fallback: Vector2) -> Vector2:
	if v is Array and (v as Array).size() >= 2:
		return Vector2(float((v as Array)[0]), float((v as Array)[1]))
	return fallback


# --- Parts ---

## Puts the field of part `i` in place: the set, rocks, the banner and David.
func _lay_out(i: int) -> void:
	part = i
	var c: Dictionary = cfg()
	var place: String = str(c.get("set", _set if not _set.is_empty() else def.param_string("set")))
	var moved: bool = place != _set
	_clear_field(moved or job == null)
	_right = float(c.get("right", def.param_float("right", FIELD.end.x)))
	if moved:
		if not _set.is_empty():
			_veil.modulate.a = 1.0
		_set = place
		StageUtil.set_backdrop(backdrop, "war-" + place)
	var strip: Variant = c.get("strip", def.param_array("strip"))
	_strip = spot(strip, Vector2(FIELD.position.y + 40.0, FIELD.end.y - 20.0))
	for r in (c.get("rocks", def.param_array("rocks")) as Array):
		_rocks.append(add_rock(Vector2(float(r[0]), float(r[1])), float(r[2])))
	banner.position = spot(c.get("banner"), Vector2(200, 540))
	banner.up = 0.0
	banner.visible = c.get("banner") != null
	var hero: StringName = StringName(str(c.get("hero", def.param_string("costume", "king"))))
	if david.costume != hero:
		david.costume = hero
		david.queue_redraw()
	if c.has("start"):
		if david.position.distance_to(spot(c["start"], david.position)) > 200.0 and job != null:
			_veil.modulate.a = 1.0
		if bool(c.get("veil", false)) and job != null:
			_veil.modulate.a = 1.0
		david.position = spot(c["start"], david.position)
		david.set_facing(Vector2.RIGHT if david.position.x < 960.0 else Vector2.LEFT)
	david.visible = true
	david.lift = 0.0
	allies_wait = false
	var placed: Array[int] = []
	var n: int = int(c.get("allies", def.param_int("allies", 0)))
	for k in allies.size():
		var a: ActorSoldier = allies[k]
		var looks: Array = c.get("allyLooks", def.param_array("allyLooks")) as Array
		a.look = StringName(str(looks[k])) if k < looks.size() else &"israel"
		var was: bool = a.visible
		a.visible = k < n
		if a.visible and (moved or not was or c.has("start")):
			a.position = _keep_in(david.position + _ally_slot(k))
			placed.append(k)
	var kind: String = str(c.get("kind", "fight"))
	if not enemies_enabled() and not ["act", "walk"].has(kind):
		kind = "walk"
	job = (KINDS[kind] as GDScript).new() as WarPart
	job.war = self
	job.cfg = c
	job.prepare()
	for k in placed:
		allies[k].position = _keep_in(_ally_post(k))
	resting = true
	_rest_t = 0.0
	_quiet = not wait_for_lines
	_update_marker()


## The lines and the prompt of the part that begins.
func _announce() -> void:
	_quiet = not wait_for_lines
	_apply_visuals(play_event(StringName("part-%d" % (part + 1))))
	show_prompt(job.prompt())
	if banner.visible:
		request_sfx(&"harp")


## Beaten men who are still running keep running, unless the battle moves to another place (`all`).
func _clear_field(all: bool = true) -> void:
	for s in soldiers:
		if not all and s.state == ActorSoldier.State.FLEE:
			continue
		s.state = ActorSoldier.State.GONE
		s.visible = false
		s.guarded = false
	for a in arrows:
		a.visible = false
	for r in _rocks:
		r.queue_free()
	_rocks.clear()
	covers.clear()
	for p in props:
		p.queue_free()
	props.clear()
	captain = null
	_boss_bar.visible = false
	_badge.visible = false
	report_counter(&"time", -1)


func _next_part() -> void:
	_apply_visuals(play_event(StringName("part-%d-end" % (part + 1))))
	job.leave()
	if part + 1 >= parts.size():
		_marker.visible = false
		_badge.visible = false
		if not def.param_array("winBanner").is_empty():
			banner.position = spot(def.param_array("winBanner"), banner.position)
			banner.up = 0.0
			banner.visible = true
		_apply_visuals(play_event(&"win"))
		win()
		return
	if run == null or run.mode != RunModel.Mode.HARD:
		report_heal(1)
	_lay_out(part + 1)
	part_reached.emit(part)
	_announce()


## This part is lost although David stands (the banner fell, the time ran out): from the banner again. Where nothing can
## fail (Shepherd) the part itself begins again.
func lose_part(reason: StringName) -> void:
	parts_lost += 1
	if fail(reason):
		return
	job.leave()
	_veil.modulate.a = 1.0
	report_heal(1)
	_lay_out(part)
	_announce()
	if not def.param_string("lostLine").is_empty():
		# Time to read why it begins again.
		show_tip("lostLine")
		_rest_t = -LOST_SEC


## Tells a story event once in this stage.
func tell(event: StringName) -> void:
	if _told.has(event):
		return
	_told[event] = true
	_apply_visuals(play_event(event))


func on_lines_drained() -> void:
	_quiet = true
	_opening = false
	restore_prompt()


# --- One frame ---

func _step(delta: float) -> void:
	for s in soldiers:
		s.slide = s.slide.move_toward(Vector2.ZERO, SLIDE * delta)
	_veil.modulate.a = maxf(0.0, _veil.modulate.a - delta * 1.6)
	if banner.visible:
		banner.raise(delta)
	if resting:
		_rest_t += delta
		_arrows_step(delta)
		_allies_step(delta)
		_run_off(delta)
		job.waiting(delta)
		var most: float = OPENING_MAX_SEC if _opening else REST_MAX_SEC
		if (_quiet and (_rest_t >= REST_SEC or not enemies_enabled())) or _rest_t >= most:
			resting = false
			_opening = false
			job.enter()
	else:
		job.step(delta)
		if _finished:
			return
		job.before_fight(delta)
		_fight(delta)
		_captain_step()
	if job.done and not resting:
		_next_part()
	if not _finished:
		_update_marker()


## After the win the banner still goes up and beaten men still run.
func _idle(delta: float) -> bool:
	if banner == null:
		return false
	banner.raise(delta)
	return _run_off(delta) or banner.visible and banner.up < 1.0


## Beaten men run on while nobody fights. True while one is still on the field.
func _run_off(delta: float) -> bool:
	var some: bool = false
	for s in soldiers:
		if s.state == ActorSoldier.State.FLEE:
			s.hunt(delta, david.position, false, 1.0, FIELD)
			some = true
	return some


func _fight(delta: float) -> void:
	for i in soldiers.size():
		var s: ActorSoldier = soldiers[i]
		if s.kind != &"archer" and (s.state == ActorSoldier.State.PATROL or s.state == ActorSoldier.State.BACK) and job.leads(s):
			s.route = PackedVector2Array([job.post(s, i)])
			s._leg = 0
	super(delta)


func _update_marker() -> void:
	var at: Vector2 = job.goal()
	_marker.visible = at != Vector2.INF and not _finished
	if _marker.visible:
		_marker.position = at + Vector2(0, -95)


func _keep_in(p: Vector2) -> Vector2:
	var q: Vector2 = super(p)
	q.y = clampf(q.y, _strip.x, _strip.y)
	q.x = minf(q.x, _right)
	return _round_rocks(q) if not covers.is_empty() else q


func _move_david(delta: float) -> void:
	if job.holds_david():
		return
	super(delta)
	david.position = job.bound(_keep_in(david.position))
	if _opening:
		david.position = _from + (david.position - _from).limit_length(OPENING_PX)


func walk_speed() -> float:
	return super() * job.pace()


func on_action_tap() -> void:
	if _finished:
		return
	if _opening:
		line_skipped.emit()
		return
	if job.act():
		return
	if job.may_strike():
		super()


func _goal_prompt() -> String:
	if captain != null and captain.guarded and not def.param_string("guardedLine").is_empty():
		return "guardedLine"
	return job.prompt()


## A story line from the part's own params: the lamb line where nobody fights.
func prompt_of(c: Dictionary) -> String:
	if not enemies_enabled() and not def.param_string("lambLine").is_empty():
		# While the thing to do is still ahead the line only says where to walk (`walkLine`).
		if c.has("lambPrompt"):
			return str(c["lambPrompt"])
		return "walkLine" if part < parts.size() - 1 and not def.param_string("walkLine").is_empty() else "lambLine"
	return str(c.get("prompt", "goalLine"))


# --- Sending men ---

## How many of `n` men come in this mode.
func share(n: int) -> int:
	return maxi(1, ceili(float(n) * foe_share)) if n > 0 else 0


## A place for a new man: one who has left the field, or else one who is running off it.
func _take_soldier() -> ActorSoldier:
	var s: ActorSoldier = free_soldier()
	for r in (soldiers if s == null else []):
		if r.state == ActorSoldier.State.FLEE:
			return r
	return s


func free_soldier() -> ActorSoldier:
	for s in soldiers:
		if s.state == ActorSoldier.State.GONE:
			return s
	return null


## A man of `kind` comes in at `from` and goes to `to`. Null when eight are on the field already.
func send(kind: StringName, look: StringName, from: Vector2, to: Vector2, courage: int = 0) -> ActorSoldier:
	var s: ActorSoldier = _take_soldier()
	if s == null:
		return null
	s.arm(kind, look)
	_send(s, PackedVector2Array([from]))
	s.route = PackedVector2Array([to])
	s._leg = 0
	s.heading = from.direction_to(to)
	s.courage = courage if courage > 0 else (1 if kind == &"archer" else int(cfg().get("courage", _courage)))
	s.timer = _rng.randf_range(0.3, 1.2) if kind == &"archer" else 0.0
	return s


## A captain with his bar. He stands back while his men fight, and calls `rally` of them back `rallies` times.
func send_captain(look: StringName, from: Vector2, to: Vector2, courage: int, rallies: int, rally: int) -> ActorSoldier:
	captain = send(&"captain", look, from, to, courage)
	if captain == null:
		return null
	captain.guarded = true
	_boss_max = courage
	_rallies = rallies
	_rally_men = rally
	return captain


func _captain_step() -> void:
	if captain == null:
		return
	if not captain.can_be_hit():
		_boss_bar.visible = false
		captain = null
		return
	var men: int = 0
	for s in soldiers:
		if s != captain and job.counts(s) and (s.can_be_hit() or s.state == ActorSoldier.State.DOWN):
			men += 1
	if men == 0 and not job.may_rally():
		# The rest of his men are still on their way.
		men = 1
	if men == 0 and _rallies > 0 and job.may_rally():
		_rallies -= 1
		request_sfx(&"thud")
		job.rally(_rally_men)
		men = _rally_men
	var was: bool = captain.guarded
	captain.guarded = men > 0
	if was != captain.guarded and _alarm_left <= 0.0:
		show_prompt(_goal_prompt())
	_boss_bar.color = Color(0.6, 0.6, 0.6) if captain.guarded else Color(0.95, 0.55, 0.25)
	_boss_bar.visible = true
	_boss_bar.position = captain.position + Vector2(0, -238)
	_boss_bar.value = float(captain.courage) / float(_boss_max)


# --- Hits ---

func _can_engage(s: ActorSoldier) -> bool:
	return not resting and FIELD.grow(-10.0).has_point(s.position) and not (s == captain and s.guarded) and job.engages(s)


## A captain behind his men and a man who cannot be hurt now draw no blow.
func _spear_enemies() -> Array[Node2D]:
	return super().filter(func(e: Node2D) -> bool: return not (e as ActorSoldier).guarded and job.targets(e as ActorSoldier))


func _may_shoot(s: ActorSoldier) -> bool:
	return not resting and FIELD.has_point(s.position) and job.may_shoot(s)


func _stands(s: ActorSoldier) -> bool:
	return job.stands(s)


func _ally_post(i: int) -> Vector2:
	var at: Vector2 = job.ally_at(i)
	return at if at != Vector2.INF else super(i)


func _on_aim(s: ActorSoldier) -> void:
	job.on_aim(s)


func _on_blocked(s: ActorSoldier, from: Vector2) -> void:
	job.on_blocked(s, from)


func _strike_soldier(s: ActorSoldier, from: Vector2) -> void:
	if s.blocks(from):
		super(s, from)
		return
	if resting or not job.takes_hit(s, from):
		s.rang = 1.0
		request_sfx(&"bounce")
		return
	var was: Vector2 = s.position
	super(s, from)
	if s.courage > 0:
		# These are no easy men: he springs back and comes again, and for a moment he wards off every blow. So
		# hammering OK does not win: David has to wait for the next strike and step in after it.
		s.parry = _ward_sec * (1.4 if s.kind == &"captain" else 1.0)
		s.timer = _ward_sec * 0.5 + float(get_feature(&"soldierRestSec", 0.0))
		if s.kind == &"captain":
			s.position = _keep_in(s.position + from.direction_to(s.position) * 60.0)
		elif s.kind != &"archer" and _hunters() > _attackers_max:
			# Others are at David already: he waits for his turn again.
			s.state = ActorSoldier.State.PATROL
			s.notice = 0.0
		s.slide += was - s.position
	job.on_hit(s)


func _hunters() -> int:
	var n: int = 0
	for s in soldiers:
		n += 1 if s.kind != &"archer" and s.is_hunting() else 0
	return n


## `fleeTo` (of the part or the stage) {look: [x, y]}: these run there when they are beaten, home through their gate.
func _on_driven_off(s: ActorSoldier) -> void:
	var to: Variant = BalanceData.as_dict(cfg().get("fleeTo", def.param_dict("fleeTo"))).get(String(s.look))
	if to != null:
		s.away = s.position.direction_to(spot(to, s.position + Vector2.RIGHT))


func _foe_for(a: ActorSoldier, index: int) -> ActorSoldier:
	return null if allies_wait or resting else super(a, index)


func _knock_direction(s: ActorSoldier) -> Vector2:
	return job.knock(super(s))
