class_name ActorSoldier
extends ActorScout
## A soldier who hunts David (3.2b streets, 3.5 cave of Adullam, and the raiders and armies of StageFight). He walks his route; when
## he has seen David for long enough he calls out and runs at him, stops within reach, raises his spear
## and strikes. He loses David when David hides, looks around, and walks back to his route. A hit from
## David's spear sits him down, dizzy, or sends him running: nobody is badly hurt.
## The stage says what he can see and applies the strike; this node only moves and keeps its state.

enum State { PATROL, CHASE, WINDUP, REST, SEARCH, DOWN, BACK, FLEE, GONE }

const STOP_AT: float = 95.0
const STRIKE_REACH: float = 130.0
const WINDUP_SEC: float = 0.8
const WINDUP_PACE: float = 0.85
const CLOSE_PX: float = 80.0
const REST_SEC: float = 1.1
const SEARCH_SEC: float = 1.6
const FLEE_SPEED: float = 620.0
## Half the width of an archer's lane: an arrow hits a man whose feet are inside it.
const LANE_HALF: float = 34.0

## Whose man he is (3D clothes): "" one of Saul's, &"raider", &"jebusite", &"philistine", or &"israel" (an ally).
var look: StringName = &""
var state: State = State.PATROL:
	set(v):
		if state != v:
			state = v
			queue_redraw()
## Where he walks: points on the play plane, there and back. With fewer than two he stands guard.
var route: PackedVector2Array = PackedVector2Array()
var chase_speed: float = 215.0
## Seconds out of sight before he gives up the chase.
var lose_sec: float = 0.8
## 0..1: how sure he is that he has seen David (the meter over his head).
var notice: float = 0.0
## How he fights (the King's battles): &"" a spear, &"shield" (nothing hurts him from the front until his own strike
## has come down), &"archer" (keeps away and shoots along a red lane), &"captain" (untouchable while his men stand).
var kind: StringName = &""
## Shield man: seconds his shield is still down after his strike.
var open_left: float = 0.0
## Captain: seconds in which nothing reaches him after a blow.
var parry: float = 0.0
## Captain: his men still stand beside him.
var guarded: bool = false
## The weak place in a wall of shields: a pale ring shows where it is while the shields are shut.
var marked: bool = false:
	set(v):
		if marked != v:
			marked = v
			queue_redraw()
## The weak place stands open now: a blow counts.
var glow: bool = false:
	set(v):
		if glow != v:
			glow = v
			queue_redraw()
## A blow just rang off his shield (1 fading to 0).
var rang: float = 0.0
## Archer: the way his arrow will fly, and how far his red lane reaches.
var aim_dir: Vector2 = Vector2.LEFT
var lane_px: float = 0.0
## A long thrust (Shobach): his red lane shows while he lifts the spear.
var lunge: bool = false
## He stands still while he lifts his spear.
var rooted: bool = false
## How far his strike reaches.
var ring_px: float = STRIKE_REACH
## 0..1: his own spear thrust (the 3D view moves the spear arm).
var thrust: float = 0.0
## Spear hits he takes before he gives up (3.5 day 3).
var courage: int = 1
var timer: float = 0.0
## Seconds his spear is lifted before it comes down.
var windup_sec: float = WINDUP_SEC
var away: Vector2 = Vector2.RIGHT
var heading: Vector2 = Vector2.LEFT
var _leg: int = 1
var _step: int = 1
var _unseen: float = 0.0


func start_route(points: PackedVector2Array, at: float = 0.0) -> void:
	route = points
	_leg = 1 if points.size() > 1 else 0
	_step = 1
	if points.size() > 1:
		position = points[0].lerp(points[1], clampf(at, 0.0, 1.0))
	elif points.size() == 1:
		position = points[0]


## A new route while he walks: he goes on from where he is.
func retarget(points: PackedVector2Array) -> void:
	route = points
	_leg = clampi(_leg, 0, maxi(points.size() - 1, 0))
	_step = 1


## He is after David right now (running, striking, or catching his breath).
func is_hunting() -> bool:
	return state == State.CHASE or state == State.WINDUP or state == State.REST


## David's spear can reach him: he is on the field and on his feet.
func can_be_hit() -> bool:
	return visible and state != State.DOWN and state != State.FLEE and state != State.GONE


## Starts the chase at once (he saw David, or a friend called him).
func raise_alarm() -> void:
	if can_be_hit() and not is_hunting():
		notice = 1.0
		_unseen = 0.0
		state = State.CHASE


## Knocked down, dizzy, for `sec` seconds; then he goes back to his route.
func knock_down(sec: float) -> void:
	state = State.DOWN
	timer = sec
	notice = 0.0
	thrust = 0.0


## He stands so many men high above the field (archers on a ledge); only the 3D view shows it.
var lift: float = 0.0
## A sudden push has moved him: the 3D view still shows him this far back and lets him slide.
var slide: Vector2 = Vector2.ZERO


## Fresh for the next fight: no shield down, no weak place, nobody guarding him.
func arm(what: StringName, who: StringName) -> void:
	kind = what
	look = who
	open_left = 0.0
	parry = 0.0
	guarded = false
	glow = false
	marked = false
	rang = 0.0
	timer = 0.0
	lane_px = 0.0
	lunge = false
	rooted = false
	lift = 0.0
	slide = Vector2.ZERO
	ring_px = STRIKE_REACH


func run_away(from: Vector2) -> void:
	var d: Vector2 = position - from
	away = d.normalized() if d.length_squared() > 1.0 else Vector2.RIGHT
	state = State.FLEE
	notice = 0.0
	thrust = 0.0


## A blow from `from` does nothing now: his shield is in the way, or his men are.
func blocks(from: Vector2) -> bool:
	if guarded or parry > 0.0:
		return true
	return kind == &"shield" and open_left <= 0.0 and heading.dot(position.direction_to(from)) > 0.15


## One frame of an archer. He keeps between `near` and `far` px from the target, stands still while his red lane shows
## (`aim_sec`), and rests `rest_sec` after each arrow. Returns &"aim" when the lane appears, &"shoot" when the arrow flies.
func archery(delta: float, target: Vector2, may_shoot: bool, near: float, far: float, aim_sec: float, rest_sec: float, field: Rect2) -> StringName:
	if state == State.FLEE or state == State.DOWN or state == State.GONE:
		hunt(delta, target, false, 1.0, field)
		return &""
	rang = maxf(0.0, rang - delta * 4.0)
	var out: StringName = &""
	var d: float = position.distance_to(target)
	timer -= delta
	match state:
		State.WINDUP:
			if timer <= 0.0:
				state = State.REST
				timer = rest_sec
				thrust = 1.0
				out = &"shoot"
		State.REST:
			heading = position.direction_to(target)
			if timer <= 0.0:
				state = State.PATROL
		_:
			if route.size() > 0 and position.distance_to(route[0]) > 8.0:
				_go(route[0], speed * 1.5 * delta)
			else:
				route = PackedVector2Array()
				heading = position.direction_to(target)
				if d < near and near > 0.0:
					position = (position - heading * speed * delta).clamp(field.position + Vector2(20, 40), field.end - Vector2(20, 40))
				elif d > far and far > 0.0:
					position += heading * speed * delta
				if may_shoot and timer <= 0.0:
					state = State.WINDUP
					timer = aim_sec
					aim_dir = heading
					out = &"aim"
	alert = false
	queue_redraw()
	return out


## One frame. `sees`: he can see David now. Returns &"alarm" when the chase starts, &"strike" when his
## spear comes down (the stage checks `STRIKE_REACH`), &"lost" when he gives up, else &"".
func hunt(delta: float, target: Vector2, sees: bool, notice_sec: float, field: Rect2) -> StringName:
	thrust = maxf(0.0, thrust - delta * 4.0)
	rang = maxf(0.0, rang - delta * 4.0)
	open_left = maxf(0.0, open_left - delta)
	parry = maxf(0.0, parry - delta)
	var out: StringName = &""
	match state:
		State.PATROL, State.BACK:
			if sees:
				heading = position.direction_to(target)
				notice = minf(1.0, notice + delta / maxf(notice_sec, 0.05))
				if notice >= 1.0:
					raise_alarm()
					out = &"alarm"
			else:
				notice = maxf(0.0, notice - delta * 0.7)
				_walk_route(delta)
		State.CHASE:
			_unseen = 0.0 if sees else _unseen + delta
			if _unseen >= lose_sec:
				state = State.SEARCH
				timer = SEARCH_SEC
				out = &"lost"
			elif position.distance_to(target) <= STOP_AT and sees:
				state = State.WINDUP
				timer = windup_sec
			elif sees:
				_go(target, chase_speed * delta)
		State.WINDUP:
			# He keeps coming while he lifts the spear, so only a quick David outruns the strike.
			heading = position.direction_to(target) if not rooted else heading
			if position.distance_to(target) > CLOSE_PX and not rooted:
				position += heading * chase_speed * WINDUP_PACE * delta
			timer -= delta
			if timer <= 0.0:
				thrust = 1.0
				state = State.REST
				timer = REST_SEC
				open_left = REST_SEC if kind == &"shield" else 0.0
				out = &"strike"
		State.REST:
			timer -= delta
			if timer <= 0.0:
				_unseen = 0.0
				state = State.CHASE
		State.SEARCH:
			timer -= delta
			heading = heading.rotated(delta * 2.5)
			notice = maxf(0.0, timer / SEARCH_SEC) * 0.6
			if sees:
				raise_alarm()
				out = &"alarm"
			elif timer <= 0.0:
				notice = 0.0
				state = State.BACK
		State.DOWN:
			timer -= delta
			if timer <= 0.0:
				state = State.BACK
		State.FLEE:
			position += away * FLEE_SPEED * delta
			if not field.grow(160.0).has_point(position):
				state = State.GONE
				visible = false
	alert = is_hunting()
	queue_redraw()
	return out


func _walk_route(delta: float) -> void:
	if route.is_empty():
		return
	if _go(route[_leg], speed * delta):
		state = State.PATROL
		if route.size() > 1:
			if _leg + _step < 0 or _leg + _step >= route.size():
				_step = -_step
			_leg += _step


func _go(to: Vector2, step: float) -> bool:
	if position.distance_squared_to(to) > 1.0:
		heading = position.direction_to(to)
	position = position.move_toward(to, step)
	return position.is_equal_approx(to)


func _draw() -> void:
	if state == State.DOWN or state == State.FLEE or state == State.GONE:
		if not View3D.active:
			draw_circle(Vector2.ZERO, radius, BODY)
		return
	var light: Color = Color(1.0, 0.8, 0.4) if lantern else Color(1.0, 0.45, 0.3)
	if is_hunting():
		light = Color(1.0, 0.25, 0.15)
	if sight_px > 0.0 and not is_hunting():
		draw_circle(Vector2.ZERO, sight_px, Color(light.r, light.g, light.b, 0.13 + 0.14 * notice))
		draw_arc(Vector2.ZERO, sight_px, 0.0, TAU, 48, Color(light.r, light.g, light.b, 0.35), 3.0)
	if kind == &"archer":
		if state == State.WINDUP:
			_draw_lane()
		if not View3D.active:
			draw_circle(Vector2.ZERO, radius, BODY)
		return
	if glow:
		draw_arc(Vector2(-18, -50), 56.0, 0.0, TAU, 32, Color(1.0, 0.85, 0.25, 0.95), 8.0)
		draw_circle(Vector2(-18, -50), 56.0, Color(1.0, 0.85, 0.25, 0.55))
	elif marked:
		draw_arc(Vector2(-18, -50), 50.0, 0.0, TAU, 32, Color(0.95, 0.95, 1.0, 0.6), 4.0)
	elif open_left > 0.0 and lane_px >= 0.0:
		# Now he can be hit. (The men of the shield wall have lane_px -1: only the glowing one gives way.)
		draw_arc(Vector2(0, 6), 44.0, 0.0, TAU, 32, Color(0.5, 1.0, 0.5, 0.9), 6.0)
	if lunge and state == State.WINDUP:
		_draw_lane()
	elif state == State.WINDUP and lane_px >= 0.0:
		# The strike is coming: a red ring shows how far his spear reaches.
		var k: float = clampf(1.0 - timer / windup_sec, 0.0, 1.0)
		draw_circle(Vector2.ZERO, ring_px * k, Color(1.0, 0.2, 0.1, 0.3))
		draw_arc(Vector2.ZERO, ring_px, 0.0, TAU, 40, Color(1.0, 0.3, 0.15, 0.9), 5.0)
	if not View3D.active:
		draw_rect(Rect2(-radius * 0.7, -radius * 0.2, radius * 1.4, radius * 1.3), BODY)
		draw_circle(Vector2(0, -radius * 0.55), radius * 0.45, Color(0.87, 0.68, 0.5))
	_draw_mark()


## The way the arrow will fly: a red lane with bright edges that fills while he draws the bow.
func _draw_lane() -> void:
	var side: Vector2 = aim_dir.orthogonal() * LANE_HALF
	var end: Vector2 = aim_dir * lane_px
	draw_colored_polygon(PackedVector2Array([side, side + end, end - side, -side]), Color(1.0, 0.15, 0.1, 0.38))
	for k in [-1.0, 1.0]:
		draw_line(side * k, side * k + end, Color(1.0, 0.8, 0.2, 0.9), 4.0)


## Over his head: a filling "!" while he is getting suspicious, bright red while he attacks.
func _draw_mark() -> void:
	if notice <= 0.02:
		return
	var hot: bool = is_hunting()
	var top: Vector2 = Vector2(0, -radius * 5.4)
	var c: Color = Color(1.0, 0.25, 0.15) if hot else Color(1.0, 0.85, 0.2)
	draw_circle(top, 30.0, Color(0.1, 0.08, 0.1, 0.75))
	draw_arc(top, 30.0, -PI * 0.5, -PI * 0.5 + TAU * notice, 32, c, 7.0)
	draw_rect(Rect2(top.x - 4.0, top.y - 17.0, 8.0, 20.0), c)
	draw_circle(top + Vector2(0, 12.0), 5.0, c)
