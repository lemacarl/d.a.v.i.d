extends RefCounted
## A simple player for the battle stages (3.9, 4.3, 4.4b): walks where the gold arrow points, turns on a soldier
## who comes close, jabs when the spear can reach, and steps back while a spear is raised over him.


## What the player holds down this frame. Presses OK by itself.
static func steer(s: StageFight) -> Vector2:
	var marker: ActorGoalMarker = s.get("_marker") as ActorGoalMarker
	var goal: Vector2 = marker.position + Vector2(0.0, 95.0)
	var foe: ActorSoldier = null
	for e in s.soldiers:
		if e.can_be_hit() and (foe == null or e.position.distance_to(s.david.position) < foe.position.distance_to(s.david.position)):
			foe = e
	if foe != null:
		var d: float = foe.position.distance_to(s.david.position)
		if s.spear_target() != null and s._throw_cd <= 0.0:
			s.on_action_tap()
		if foe.state == ActorSoldier.State.WINDUP and foe.timer < 0.45 and d < ActorSoldier.STRIKE_REACH + 40.0:
			return foe.position.direction_to(s.david.position)
		if d < 340.0 or not marker.visible:
			return s.david.position.direction_to(foe.position) if d > 100.0 else Vector2.ZERO
	if marker.visible and s.david.position.distance_to(goal) > 25.0:
		return s.david.position.direction_to(goal)
	s.on_action_tap()
	return Vector2.ZERO


## Plays until the stage ends or `max_sec` pass. Returns the seconds it took.
static func play(s: StageFight, max_sec: float, dt: float = 1.0 / 30.0) -> float:
	var t: float = 0.0
	while t < max_sec and not s.is_finished():
		s.input_dir = steer(s)
		s.tick(dt)
		t += dt
	s.input_dir = Vector2.ZERO
	return t
