extends RefCounted
## A simple player for the long battles (StageWar), and helpers to build them from the real data. It keeps to what a
## boy with a remote can do: one direction or OK at a time, and it reacts `LAG` seconds late.

const U := preload("res://tests/ch3-camp-util.gd")
const DT: float = 1.0 / 30.0
const LAG: float = 0.25


static func stage_def(id: String, mode: RunModel.Mode) -> StageDef:
	for d in StageDef.load_chapter(int(id.left(1)), mode):
		if String(d.id) == id:
			return d
	return null


## Builds a war stage as the host does: [stage, recorder]. The recorder keeps David's hearts too.
static func make(id: String, mode: RunModel.Mode = RunModel.Mode.NORMAL, card: String = "", seed_value: int = 7, part: int = 0) -> Array:
	var s: StageWar = StageWar.new()
	var rm: RunModel = RunModel.new()
	rm.stage_part = part
	rm.hearts_max = BalanceData.hearts_max(RunModel.mode_key(mode))
	rm.hearts = rm.hearts_max
	var rec: Dictionary = U.build(s, stage_def(id, mode), mode, card, rm, seed_value)
	rec["parts"] = []
	rec["falls"] = 0
	rec["log"] = []
	s.part_reached.connect(func(i: int) -> void: (rec["parts"] as Array).append(i))
	s.heal_requested.connect(func(n: int) -> void: rm.hearts = mini(rm.hearts + n, rm.hearts_max))
	s.hit_taken.connect(func(n: int) -> void:
		rm.hearts -= n
		(rec["log"] as Array).append("part %d at %.0f s" % [s.part + 1, s.elapsed])
		if rm.hearts <= 0:
			rec["falls"] = int(rec["falls"]) + 1
			rm.hearts = rm.hearts_max)
	s.begin()
	return [s, rec]


static func steer(s: StageWar) -> Vector2:
	var me: Vector2 = s.david.position
	var dodge: Vector2 = _out_of_lanes(s, me)
	if dodge != Vector2.ZERO:
		return dodge
	if s.job.has_method(&"hint"):
		var h: Variant = s.job.call(&"hint", me)
		if h is Vector2:
			return _toward(s, h)
	var foe: ActorSoldier = _foe(s, me)
	if foe != null:
		return _fight(s, foe, me)
	var goal: Vector2 = s.job.goal()
	if goal != Vector2.INF and me.distance_to(goal) > 40.0:
		var to: Vector2 = _toward(s, goal)
		if s._badge.visible and s._throw_cd <= 0.0:
			s.on_action_tap()
		return to
	if goal != Vector2.INF and s._throw_cd <= 0.0:
		s.on_action_tap()
	return Vector2.ZERO


static func _toward(s: StageWar, at: Vector2) -> Vector2:
	var me: Vector2 = s.david.position
	if me.distance_to(at) < 12.0:
		if s.spear_target() != null and s._throw_cd <= 0.0 and not (s.spear_target() as ActorSoldier).blocks(me):
			s.on_action_tap()
		return Vector2.ZERO
	var dir: Vector2 = me.direction_to(at)
	for c in s.covers:
		var to: Vector2 = Vector2(c.x, c.y) - me
		if to.length() < c.z + 70.0 and to.dot(dir) > 0.0:
			return to.orthogonal().normalized() * (1.0 if to.orthogonal().dot(dir) > 0.0 else -1.0)
	if s.job is WarRun and (s.job as WarRun).current(me) > 0.0:
		# Lean against the river.
		return (dir + Vector2(0.0, -0.6)).normalized()
	return dir


static func _foe(s: StageWar, me: Vector2) -> ActorSoldier:
	var best: ActorSoldier = null
	var best_d: float = INF
	for e in s.soldiers:
		if not e.can_be_hit() or e.guarded or not s.job.targets(e) or e.kind == &"archer" and not s.job.engages(e):
			continue
		var d: float = me.distance_to(e.position) + (250.0 if e.kind == &"archer" else 0.0)
		if d < best_d:
			best = e
			best_d = d
	return best


static func _fight(s: StageWar, foe: ActorSoldier, me: Vector2) -> Vector2:
	var d: float = me.distance_to(foe.position)
	for e in s.soldiers:
		if e.kind != &"archer" and e.state == ActorSoldier.State.WINDUP and e.timer < e.windup_sec - LAG and me.distance_to(e.position) < ActorSoldier.STRIKE_REACH + 45.0:
			return e.position.direction_to(me)
	var hit: ActorSoldier = s.spear_target() as ActorSoldier
	if hit != null and s._throw_cd <= 0.0 and not hit.blocks(me):
		s.on_action_tap()
	if foe.kind == &"shield" or foe.parry > 0.0:
		var want: float = 165.0 if foe.blocks(me) else 120.0
		if absf(d - want) < 15.0:
			return Vector2.ZERO
		return me.direction_to(foe.position) * (1.0 if d > want else -1.0)
	return _toward(s, foe.position) if d > 140.0 else Vector2.ZERO


static func _out_of_lanes(s: StageWar, me: Vector2) -> Vector2:
	for e in s.soldiers:
		if e.kind == &"archer" and e.state == ActorSoldier.State.WINDUP and e.timer < s._aim_sec - LAG:
			var to: Vector2 = me - e.position
			var along: float = to.dot(e.aim_dir)
			var off: float = e.aim_dir.cross(to)
			if along > 0.0 and along < e.lane_px + 20.0 and absf(off) < ActorSoldier.LANE_HALF + 22.0:
				return e.aim_dir.orthogonal() * (-1.0 if off > 0.0 else 1.0) * -1.0
	return Vector2.ZERO


## Plays until the battle ends or `max_sec` pass. Returns the seconds it took.
static func play(s: StageWar, max_sec: float) -> float:
	var t: float = 0.0
	while t < max_sec and not s.is_finished():
		s.input_dir = steer(s)
		s.tick(DT)
		t += DT
	s.input_dir = Vector2.ZERO
	return t
