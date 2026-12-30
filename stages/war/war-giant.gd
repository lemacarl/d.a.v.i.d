class_name WarGiant
extends WarFight
## Ishbi-benob (kind `giant`, 5.6). He walks up, a red circle shows where his spear will come down (`aimSec`), and with luck
## (`stick`, 0..1) it sticks in the ground for `stuckSec`: only then does a blow count. `hits` end the part. `adds`
## Philistines keep coming. `guard` [x, y]: tired David kneels there; when the giant reaches him the hero loses a heart and pushes
## him back. `falls`: the last hit brings him down.

const WALK: float = 78.0

var giant: ActorGiant = null
var taken: int = 0
var misses: int = 0
var _left: float = 0.0
var _adds_wait: float = 2.0
var _fresh: bool = true


func prepare() -> void:
	super()
	giant = ActorGiant.new()
	giant.position = at("giantAt", Vector2(1560, 470))
	war.world.add_child(giant)


func leave() -> void:
	super()
	giant.queue_free()


func step(delta: float) -> void:
	super(delta)
	_adds_wait -= delta
	if giant.state != ActorGiant.State.FALL and _adds_wait <= 0.0 and foes() < war.share(int(cfg.get("adds", 0))):
		_adds_wait = 3.5
		_come(&"")
	giant.rang = maxf(0.0, giant.rang - delta * 4.0)
	_giant_step(delta)
	giant.queue_redraw()


func cleared() -> bool:
	return false


## Whom he goes for.
func _prey() -> Vector2:
	var hero: Vector2 = war.david.position
	if cfg.has("guard") and hero.distance_to(giant.position) > 300.0:
		return at("guard")
	return hero


func _giant_step(delta: float) -> void:
	var prey: Vector2 = _prey()
	_left -= delta
	match giant.state:
		ActorGiant.State.WALK:
			giant.heading = giant.position.direction_to(prey)
			var d: float = giant.position.distance_to(prey)
			if d > 190.0:
				giant.position = _hold(giant.position + giant.heading * WALK * float(cfg.get("pace", 1.0)) * delta)
			if cfg.has("guard") and giant.position.distance_to(at("guard")) < 200.0:
				_reached_david()
			elif war.david.position.distance_to(giant.position) < 330.0 and _left <= 0.0:
				giant.state = ActorGiant.State.AIM
				giant.spot = war.david.position
				_left = _aim_sec()
				giant.t = 0.0
		ActorGiant.State.AIM:
			giant.heading = giant.position.direction_to(giant.spot)
			giant.t = 1.0 - _left / _aim_sec()
			if _left <= 0.0:
				_stab()
		ActorGiant.State.STUCK:
			if _left <= 0.0:
				giant.state = ActorGiant.State.WALK
				_left = 0.5
				war.show_prompt(prompt())
		ActorGiant.State.HURT:
			giant.t = minf(1.0, giant.t + delta * 1.4)
			if _left <= 0.0:
				giant.state = ActorGiant.State.WALK
				_left = 0.6
		ActorGiant.State.FALL:
			giant.t = minf(1.0, giant.t + delta * 0.75)
			if giant.t >= 1.0 and _fresh:
				_fresh = false
				war.request_sfx(&"thud")
				_shake()
			if _left <= 0.0:
				tell_all()
				done = true


func _aim_sec() -> float:
	return float(cfg.get("aimSec", 1.15)) + float(war.get_feature(&"enemyTelegraphSec", 0.0)) * 0.5


func _hold(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, 200.0, 1720.0), clampf(p.y, war._strip.x + 60.0, war._strip.y - 30.0))


func _stab() -> void:
	war.request_sfx(&"thud")
	giant.t = 0.0
	if war.david.position.distance_to(giant.spot) <= ActorGiant.SPOT and war._contact_hit(1):
		var away: Vector2 = giant.position.direction_to(war.david.position)
		war.david.position = war._keep_in(war.david.position + away * BalanceData.feel("bumpKnockbackPx"))
	# He never misses the ground more than twice running.
	if war._rng.randf() < float(cfg.get("stick", 0.6)) or misses >= 2:
		misses = 0
		giant.state = ActorGiant.State.STUCK
		_left = float(cfg.get("stuckSec", 2.2)) + float(war.get_feature(&"soldierRestSec", 0.0))
		if cfg.has("stuckPrompt"):
			war.show_prompt(str(cfg["stuckPrompt"]))
	else:
		misses += 1
		giant.state = ActorGiant.State.WALK
		_left = 0.8


func _reached_david() -> void:
	war._hit_cd = 0.0
	war._contact_hit(1)
	giant.position = _hold(giant.position + at("guard").direction_to(giant.position) * 420.0)
	_left = 0.8
	war.david.position = war._keep_in(giant.position + giant.position.direction_to(at("guard")) * 230.0)


func act() -> bool:
	if giant.state == ActorGiant.State.FALL:
		return true
	if war._throw_cd > 0.0 or war.david.position.distance_to(giant.position) > ActorGiant.REACH or war.spear_target() != null and giant.state != ActorGiant.State.STUCK:
		return false
	if not may_strike():
		return true
	war._throw_cd = war._spear_cooldown
	war.david.thrust = 1.0
	war.david.set_facing(war.david.position.direction_to(giant.position))
	if giant.state != ActorGiant.State.STUCK:
		giant.rang = 1.0
		war.blocked += 1
		war.request_sfx(&"bounce")
		return true
	taken += 1
	war.spear_hits_landed += 1
	war._hit_feedback(giant.position + Vector2(0, -120))
	giant.t = 0.0
	war.show_prompt(prompt())
	if taken >= int(cfg.get("hits", 3)):
		_beaten()
	else:
		giant.state = ActorGiant.State.HURT
		_left = 0.9
		giant.position = _hold(giant.position + war.david.position.direction_to(giant.position) * 90.0)
	return true


func _beaten() -> void:
	for s in war.soldiers:
		if s.can_be_hit():
			s.run_away(war.david.position)
	if not bool(cfg.get("falls", false)):
		tell_all()
		done = true
		return
	giant.state = ActorGiant.State.FALL
	_left = 3.4
	war.show_prompt("downLine")


func _shake() -> void:
	if not war.is_inside_tree():
		return
	var tw: Tween = war.create_tween()
	for i in 6:
		tw.tween_property(war.world, "position", Vector2(0, (14.0 - 2.0 * float(i)) * (1.0 if i % 2 == 0 else -1.0)), 0.05)
	tw.tween_property(war.world, "position", Vector2.ZERO, 0.05)


func ally_at(_i: int) -> Vector2:
	return Vector2.INF


func hint(me: Vector2) -> Variant:
	if giant.state == ActorGiant.State.AIM and _left < _aim_sec() - 0.25 and me.distance_to(giant.spot) < ActorGiant.SPOT + 30.0:
		var out: Vector2 = giant.spot.direction_to(me) if me.distance_to(giant.spot) > 3.0 else giant.heading.orthogonal()
		return war._keep_in(me + out * 100.0)
	for s in war.soldiers:
		if s.can_be_hit() and s.is_hunting() and giant.state != ActorGiant.State.STUCK:
			return null
	var to: float = 170.0 if giant.state == ActorGiant.State.STUCK else 290.0
	var side: Vector2 = giant.position.direction_to(at("guard") if cfg.has("guard") else me)
	if giant.state == ActorGiant.State.STUCK:
		side = giant.position.direction_to(me)
		if me.distance_to(giant.position) < ActorGiant.REACH - 10.0:
			war.on_action_tap()
			return me
	return war._keep_in(giant.position + side * to)
