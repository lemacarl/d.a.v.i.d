class_name WarWall
extends WarPart
## 4.5: a wall of shields (kind `wall`). `men` stand shoulder to shoulder from cliff to cliff and march at David's banner.
## They stop, lift their spears together (a red band before them), strike, and for `openSec` their shields are down. Only
## one man is weak. A pale ring shows where he stands; he glows gold only while a blow counts. A blow then sends him
## running and the wall closes up, a little faster. After `breaks` the wall bursts. At the banner it costs a heart and
## the wall starts again from the tents, without the men who have run.
## Story events: the first break tells `crack`.

enum Step { MARCH, LIFT, OPEN }

const BAND_PX: float = 150.0
const BURST_SEC: float = 1.6

var x: float = 1500.0
var speed: float = 42.0
var breaks: int = 0
var phase: Step = Step.MARCH
var left: float = 0.0
var weak: int = 0
var men: Array[ActorSoldier] = []
var band: ColorRect = null
var _burst: float = -1.0
var _need: int = 3
## Seconds till OK rings off a shut shield again.
var _ring_wait: float = 0.0


func prepare() -> void:
	war.allies_wait = true
	_need = maxi(1, int(cfg.get("breaks", 3)))
	band = StageUtil.make_rect(war.world, Rect2(0, war._strip.x, BAND_PX, war._strip.y - war._strip.x), Color(1.0, 0.15, 0.1, 0.35))
	band.visible = false
	war.world.move_child(band, war.backdrop.get_index() + 1)
	_form()


func leave() -> void:
	band.queue_free()
	war.allies_wait = false


## The wall stands on its line again: the men who have run stay away.
func _form() -> void:
	x = float(cfg.get("from", 1500.0))
	speed = war.get_modifier(&"enemy-speed", float(cfg.get("speed", 42.0))) * pow(float(cfg.get("faster", 1.2)), breaks)
	phase = Step.MARCH
	left = float(cfg.get("marchSec", 2.4))
	men.clear()
	for s in war.soldiers:
		s.state = ActorSoldier.State.GONE
		s.visible = false
	var n: int = mini(int(cfg.get("men", 6)) - breaks, war.soldiers.size())
	for i in n:
		var s: ActorSoldier = war.send(&"shield", StringName(str(cfg.get("look", "philistine"))), Vector2(x, _row(i, n)), Vector2(x, 0))
		s.lane_px = -1.0
		s.heading = Vector2.LEFT
		men.append(s)
	_pick_weak()


func _row(i: int, n: int) -> float:
	return lerpf(war._strip.x + 40.0, war._strip.y - 40.0, (float(i) + 0.5) / float(n))


## Never the same place twice, so David has to move along the wall.
func _pick_weak() -> void:
	var was: int = weak
	weak = war._rng.randi_range(0, men.size() - 1)
	if weak == was:
		weak = (weak + 2) % men.size()
	_show_weak()


## Gold only while a blow counts, or else David is drawn to a shut shield and into their spears.
func _show_weak() -> void:
	for i in men.size():
		men[i].marked = i == weak
		men[i].glow = i == weak and phase == Step.OPEN


func step(delta: float) -> void:
	if _burst >= 0.0:
		_burst -= delta
		if _burst < 0.0:
			tell_all()
			done = true
		return
	left -= delta
	_ring_wait -= delta
	match phase:
		Step.MARCH:
			x -= speed * delta
			if left <= 0.0 or x - war.david.position.x < 110.0 and left < 1.0:
				_next(Step.LIFT, ActorSoldier.WINDUP_SEC + 0.1)
		Step.LIFT:
			if left <= 0.0:
				_strike()
				_next(Step.OPEN, float(cfg.get("openSec", 1.3)))
		Step.OPEN:
			if left <= 0.0:
				_next(Step.MARCH, float(cfg.get("marchSec", 2.4)))
	for i in men.size():
		var s: ActorSoldier = men[i]
		s.state = ActorSoldier.State.WINDUP if phase == Step.LIFT else ActorSoldier.State.REST
		s.timer = 9.0
		s.notice = 0.0
		s.heading = Vector2.LEFT
		s.thrust = maxf(0.0, s.thrust - delta * 3.0)
		s.position = s.position.move_toward(Vector2(x, _row(i, men.size())), delta * 220.0)
		s.queue_redraw()
	band.visible = phase == Step.LIFT
	band.position.x = x - BAND_PX
	if x <= war.banner.position.x + 90.0:
		war._contact_hit(1)
		if not done and not war.is_finished():
			war.request_sfx(&"thud")
			_form()


func _next(p: Step, sec: float) -> void:
	phase = p
	left = sec
	_show_weak()


func _strike() -> void:
	war.request_sfx(&"bounce")
	for s in men:
		s.thrust = 1.0
		s.open_left = float(cfg.get("openSec", 1.3))
	if war.david.position.x > x - BAND_PX and war._contact_hit(1):
		war.david.position.x -= BalanceData.feel("bumpKnockbackPx")


## Nobody steps past the shields.
func bound(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, StagePlayBase.FIELD.position.x, x - 62.0), p.y) if _burst < 0.0 else p


func leads(_s: ActorSoldier) -> bool:
	return false


## They fight as one: nobody hunts David on his own.
func engages(_s: ActorSoldier) -> bool:
	return false


## The spear finds the open man, never his neighbour.
func targets(s: ActorSoldier) -> bool:
	return s.glow


## OK at a shut shield rings, so David hears that it is too soon.
func act() -> bool:
	if _burst < 0.0 and phase != Step.OPEN and _ring_wait <= 0.0:
		var m: ActorSoldier = men[weak]
		if m.position.distance_to(war.david.position) <= war.spear_reach:
			m.rang = 1.0
			_ring_wait = 0.45
			war.request_sfx(&"bounce")
	return false


func takes_hit(s: ActorSoldier, _from: Vector2) -> bool:
	return s.glow


func on_blocked(_s: ActorSoldier, _from: Vector2) -> void:
	pass


func on_hit(s: ActorSoldier) -> void:
	if not men.has(s) or s.courage > 0 and not s.glow:
		return
	s.glow = false
	s.marked = false
	s.run_away(war.david.position)
	men.erase(s)
	breaks += 1
	speed *= float(cfg.get("faster", 1.2))
	war.tell(&"crack")
	if breaks >= _need:
		_break_up()
		return
	for m in men:
		m.open_left = 0.0
	weak = mini(weak, men.size() - 1)
	_next(Step.MARCH, float(cfg.get("marchSec", 2.4)))
	_pick_weak()


## The wall bursts: they throw themselves aside, up and down, and run.
func _break_up() -> void:
	_burst = BURST_SEC
	band.visible = false
	war.request_sfx(&"thud")
	war.allies_wait = false
	for m in men:
		m.marked = false
		m.run_away(Vector2(m.position.x - 120.0, 540.0))
	men.clear()


## For the test player: before the weak place, just out of reach until they strike.
func hint(_me: Vector2) -> Variant:
	if _burst >= 0.0 or men.is_empty():
		return null
	return Vector2(x - 168.0, men[weak].position.y)
