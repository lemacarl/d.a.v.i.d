class_name WarDuel
extends WarFight
## Captain Shobach on foot (kind `duel`, 5.5). `hits` blows; he comes at David with a long thrust down a red lane and a wide
## swing inside a red ring, one after the other, and is open while he recovers. After every third hit he
## calls `rally` men, and nothing reaches him while they stand. `army` more look on from behind him: when he is beaten he
## falls, and they drop their flags and run. `bossSlow` (stage param): so many seconds more warning, and twice that to recover.

const RING: float = 205.0
const LUNGE: float = 460.0

var boss: ActorSoldier = null
var taken: int = 0
var _next_ring: bool = false
var _fallen: ActorProp = null
var _down: float = -1.0
var _pause: float = 1.0
var _army: Array[ActorSoldier] = []
var _flags: Array[ActorProp] = []
var _fall_at: Vector2 = Vector2.ZERO


func prepare() -> void:
	super()
	var n: int = war.share(int(cfg.get("army", 0)))
	for i in n:
		var p: Vector2 = Vector2(1690.0 + 60.0 * float(i % 2), lerpf(330.0, 800.0, (float(i) + 0.5) / float(n)))
		var s: ActorSoldier = war.send(&"", _look, p, p)
		if s != null:
			_army.append(s)
		if i % 2 == 0:
			var f: ActorProp = ActorProp.new(&"syrian-flag", p + Vector2(50, 40))
			war.world.add_child(f)
			war.props.append(f)
			_flags.append(f)


func counts(s: ActorSoldier) -> bool:
	return not _army.has(s)


func foes() -> int:
	var n: int = super()
	for s in _army:
		n -= 1 if s.can_be_hit() else 0
	return n


func ally_at(i: int) -> Vector2:
	return _fall_at + Vector2(-330.0, -150.0 + 150.0 * float(i)) if _down >= 0.0 else Vector2.INF


func enter() -> void:
	super()
	boss = war.send_captain(StringName(str(cfg.get("bossLook", "shobach"))), at("captainAt", Vector2(1500, 540)), at("captainAt", Vector2(1500, 540)), int(cfg.get("hits", 8)), 0, 0)
	boss.lane_px = LUNGE
	boss.rooted = true


func leads(s: ActorSoldier) -> bool:
	return s != boss and not _army.has(s)


## He fights in his own way (`_boss_step`), not like the others.
func engages(s: ActorSoldier) -> bool:
	return s != boss and not _army.has(s)


func targets(s: ActorSoldier) -> bool:
	return not _army.has(s)


func takes_hit(s: ActorSoldier, _from: Vector2) -> bool:
	return not _army.has(s) and (s != boss or _down < 0.0)


func step(delta: float) -> void:
	super(delta)
	if _down >= 0.0:
		_down -= delta
		if _fallen != null:
			_fallen.state = minf(1.0, _fallen.state + delta * 0.9)
		for f in _flags:
			f.state = minf(1.0, f.state + delta * 1.2)
		if war.david.position.distance_to(_fall_at) < 200.0:
			war.david.position = war._keep_in(war.david.position + _fall_at.direction_to(war.david.position) * 260.0 * delta)
		if _down < 0.0:
			tell_all()
			done = true
		return
	if boss != null:
		_boss_step(delta)


func cleared() -> bool:
	return false


func _boss_step(delta: float) -> void:
	var d: Vector2 = war.david.position - boss.position
	boss.route = PackedVector2Array([boss.position])
	boss._leg = 0
	if boss.state == ActorSoldier.State.WINDUP:
		return
	if boss.guarded or boss.state == ActorSoldier.State.REST:
		if boss.guarded or boss.timer < 1.0:
			boss.heading = d.normalized()
		return
	if boss.state != ActorSoldier.State.DOWN:
		boss.state = ActorSoldier.State.PATROL
	boss.heading = d.normalized()
	_pause -= delta
	var want: float = 150.0 if _next_ring else 330.0
	if d.length() > want:
		boss.position = war._keep_in(boss.position + d.normalized() * boss.chase_speed * 0.8 * delta)
	elif _pause <= 0.0:
		boss.lunge = not _next_ring
		boss.ring_px = RING
		boss.lane_px = LUNGE
		boss.aim_dir = d.normalized()
		boss.windup_sec = 0.85 if boss.lunge else 0.95
		boss.windup_sec += float(war.get_feature(&"enemyTelegraphSec", 0.0)) * 0.5
		boss.windup_sec += war.def.param_float("bossSlow", 0.0)
		boss.timer = boss.windup_sec
		boss.state = ActorSoldier.State.WINDUP
		_pause = 0.7
		_next_ring = not _next_ring


## The blow has come down.
func before_fight(delta: float) -> void:
	if boss == null or boss.state != ActorSoldier.State.WINDUP or boss.guarded:
		return
	if boss.timer - delta > 0.0:
		return
	var to: Vector2 = war.david.position - boss.position
	var hit: bool = to.length() <= RING
	if boss.lunge:
		var along: float = to.dot(boss.aim_dir)
		hit = along > -20.0 and along < LUNGE and absf(to.cross(boss.aim_dir)) < ActorSoldier.LANE_HALF
		var was: Vector2 = boss.position
		boss.position = war._keep_in(boss.position + boss.aim_dir * (LUNGE - 190.0))
		boss.slide += was - boss.position
	war.request_sfx(&"thud")
	boss.thrust = 1.0
	boss.state = ActorSoldier.State.REST
	boss.timer = 1.5 + 2.0 * war.def.param_float("bossSlow", 0.0)
	if hit and war._contact_hit(1):
		war.david.position = war._keep_in(war.david.position + to.normalized() * BalanceData.feel("bumpKnockbackPx"))


func on_hit(s: ActorSoldier) -> void:
	if s != boss:
		return
	taken += 1
	if s.courage <= 0:
		_fall()
	elif taken % 3 == 0:
		war.tell(&"shout")
		war.show_prompt(str(cfg.get("prompt", "goalLine")))
		rally(war.share(int(cfg.get("rally", 2))))
		boss.guarded = true


func rally(n: int) -> void:
	for i in n:
		_come(&"", "right" if boss.position.x > 700.0 else "left")


## He sways and falls, without a wound to see; everyone else runs.
func _fall() -> void:
	_down = 3.4
	war.show_prompt("downLine")
	_fall_at = boss.position
	war.allies_wait = true
	boss.state = ActorSoldier.State.GONE
	boss.visible = false
	_fallen = ActorProp.new(&"shobach-falls", boss.position)
	war.world.add_child(_fallen)
	war.props.append(_fallen)
	war.request_sfx(&"thud")
	for s in war.soldiers:
		if s != boss and s.can_be_hit():
			s.run_away(war.david.position)
	boss = null


func hint(me: Vector2) -> Variant:
	if boss == null or boss.guarded:
		return null
	if boss.state == ActorSoldier.State.WINDUP and boss.timer < boss.windup_sec - 0.25:
		var to: Vector2 = me - boss.position
		if boss.lunge:
			if absf(to.cross(boss.aim_dir)) < 75.0:
				return war._keep_in(me + boss.aim_dir.orthogonal() * (-90.0 if boss.aim_dir.cross(to) < 0.0 else 90.0))
			return me
		return war._keep_in(me + to.normalized() * 120.0) if to.length() < RING + 30.0 else me
	if boss.state == ActorSoldier.State.REST and boss.parry <= 0.0:
		return null
	return war._keep_in(boss.position + boss.position.direction_to(me) * 260.0)
