class_name WarHold
extends WarFight
## Hold the banner (kind `hold`, 5.2) for `sec` seconds, or until all `total` men are driven off. They come from the
## left, the right and the far end, at most `atOnce` at a time, and make for the banner, not for David. Whoever stands at it
## pulls (`pull` of its bar a second); when the bar is empty the part is lost. A jar of water (`jar` [x, y]) gives one heart back, once.

const PULL_PX: float = 135.0
const SIDES: Array[String] = ["left", "right", "top", "right", "left", "top", "right", "left"]

var bar: ActorMeter = null
var left: float = 90.0
var coming: int = 0
var pulling: int = 0
var _wait: float = 0.0
var _jar: ActorProp = null
var _over: float = -1.0


func prepare() -> void:
	super()
	left = float(cfg.get("sec", 90.0))
	coming = war.share(int(cfg.get("total", 16)))
	bar = ActorMeter.new()
	bar.width = 190.0
	bar.color = ActorBanner.BLUE.lightened(0.25)
	bar.position = war.banner.position + Vector2(40, -300)
	war.world.add_child(bar)
	if cfg.has("jar"):
		_jar = ActorProp.new(&"jar", at("jar"))
		war.world.add_child(_jar)
		war.props.append(_jar)


func leave() -> void:
	super()
	bar.queue_free()


func step(delta: float) -> void:
	if _over >= 0.0:
		_over -= delta
		if _over < 0.0:
			tell_all()
			done = true
		return
	left -= delta
	if ceili(left) != _last_sec:
		_last_sec = ceili(left)
		war.report_counter(&"time", _last_sec)
	_wait -= delta
	if coming > 0 and _wait <= 0.0 and foes() < int(cfg.get("atOnce", 6)):
		coming -= 1
		_wait = float(cfg.get("everySec", 3.0)) if coming % 2 == 0 else 0.6
		_come(&"", SIDES[coming % SIDES.size()])
	if left <= 25.0 or coming <= 3:
		tell_all()
	pulling = 0
	for s in war.soldiers:
		if s.can_be_hit() and not s.is_hunting() and s.position.distance_to(war.banner.position) <= PULL_PX:
			pulling += 1
			s.thrust = 0.5 + 0.5 * sin(left * 9.0)
	bar.calling = pulling > 0
	bar.value += (-float(cfg.get("pull", 0.045)) * float(pulling) if pulling > 0 else 0.02) * delta
	if _jar != null and _jar.state <= 0.0 and war.david.position.distance_to(_jar.position) <= 95.0 and war.run != null and war.run.hearts < war.run.hearts_max:
		_jar.state = 1.0
		war.request_sfx(&"pickup")
		war.report_heal(1)
	if bar.value <= 0.01:
		war.lose_part(&"banner-falls")
		return
	if left <= 0.0 or coming <= 0 and foes() == 0:
		_over = 1.4
		bar.calling = false
		war.report_counter(&"time", -1)
		for s in war.soldiers:
			if s.can_be_hit():
				s.run_away(war.banner.position)


## Every second man has eyes only for the banner; he turns on David when he stands right before him.
func engages(s: ActorSoldier) -> bool:
	return war.soldiers.find(s) % 2 == 0 or s.position.distance_to(war.david.position) < 150.0


func post(s: ActorSoldier, index: int) -> Vector2:
	var side: float = war.banner.position.angle_to_point(s.position)
	return war.banner.position + Vector2.from_angle(side + 0.4 * float(index % 3 - 1)) * 95.0


func goal() -> Vector2:
	return Vector2.INF


## For the test player: whoever pulls at the banner first.
func hint(me: Vector2) -> Variant:
	if war.spear_target() != null:
		return null
	var best: ActorSoldier = null
	for s in war.soldiers:
		if s.can_be_hit() and (best == null or s.position.distance_to(war.banner.position) < best.position.distance_to(war.banner.position)):
			best = s
	if best == null or me.distance_to(best.position) < 260.0:
		return null
	return best.position
