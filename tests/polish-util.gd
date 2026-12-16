extends RefCounted
## Shared helpers for the scene-polish tests (any chapter). Stages are built from the real data files
## through the Chapter 3 recorder (`ids`, `sfx`, `counters`, `won`, `failed`, `reason`, `hits` ...).

const U3 := preload("res://tests/ch3-camp-util.gd")
const STEP: float = 0.1


static func stage_def(chapter: int, stage_id: String, mode: RunModel.Mode = RunModel.Mode.NORMAL) -> StageDef:
	for d in StageDef.load_chapter(chapter, mode):
		if d.id == StringName(stage_id):
			return d
	return null


## Runs setup on `s` with the stage's data (or `d` when given) and returns the recorder.
static func build(s: StageBase, chapter: int, stage_id: String, mode: RunModel.Mode = RunModel.Mode.NORMAL, blessing: String = "", d: StageDef = null) -> Dictionary:
	return U3.build(s, d if d != null else stage_def(chapter, stage_id, mode), mode, blessing)


static func run_for(s: Object, seconds: float) -> void:
	U3.run_for(s, seconds)


static func walk_to(s: StagePlayBase, target: Vector2, max_secs: float = 30.0) -> void:
	var t: float = 0.0
	while t < max_secs and not s.is_finished() and s.david.position.distance_to(target) > 4.0:
		var reach: float = s.walk_speed() * STEP
		s.input_dir = ((target - s.david.position) / reach).limit_length(1.0)
		s.tick(STEP)
		t += STEP
	s.input_dir = Vector2.ZERO


static func modes() -> Array:
	return [RunModel.Mode.NORMAL, RunModel.Mode.SHEPHERD, RunModel.Mode.LAMB, RunModel.Mode.HARD]
