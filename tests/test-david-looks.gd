extends RefCounted
## David looks his age in every play stage: boy, captain and fugitive, king.

const U := preload("res://tests/ch3-camp-util.gd")


func run(t: TestRunner) -> void:
	var looks: Dictionary = {1: [&""], 2: [&""], 3: [&"fugitive"], 4: [&"king", &"mighty"]}
	for ch in looks:
		for def in StageDef.load_chapter(ch):
			if def.type in [&"cutscene", &"rhythm"]:
				continue
			var worn: StringName = StringName(def.param_string("costume", ""))
			if ch == 4:
				t.eq(worn, &"mighty" if def.id == &"4-4-well" else &"king", "%s: king, or one of his mighty men at the well" % def.id)
			t.truthy(worn in looks[ch], "%s: David's costume '%s' fits chapter %d" % [def.id, worn, ch])
	_palace(t)
	_well(t)
	t.truthy(StorySets.KING.has("beard") and StorySets.KING["hat"] == &"crown", "the king has a beard and a crown")
	t.truthy(StorySets.GROWN.has("beard") and not StorySets.GROWN.has("hat"), "4.1: bearded, not yet crowned")


## 1.6 is the boy with the harp; 3.2 is a grown man, and he keeps his size when he leaves the harp.
func _palace(t: TestRunner) -> void:
	for id in ["1-6-harp", "3-2-spear"]:
		var s: StageRhythm = StageRhythm.new()
		_setup(s, 1 if id.begins_with("1") else 3, id)
		t.eq(s.room.grown, id == "3-2-spear", "%s: boy or man at the harp" % id)
		if id == "3-2-spear":
			t.eq(s._david.costume, &"court", "3.2: no weapon in the palace")
			t.truthy(s._david.tall > 1.2, "3.2: a grown man beside Saul")
		s.free()


## 4.4b: the player is one of the mighty men; the king waits at the cave.
func _well(t: TestRunner) -> void:
	var s: StageBattle = StageBattle.new()
	_setup(s, 4, "4-4-well")
	var king: ActorFigure = s.world.get_node_or_null("King") as ActorFigure
	t.truthy(king != null and king.crown and king.beard, "4.4b: the waiting David is the bearded king")
	s.free()


func _setup(s: StageBase, chapter: int, id: String) -> void:
	for d in StageDef.load_chapter(chapter):
		if d.id == StringName(id):
			U.build(s, d, RunModel.Mode.NORMAL, "")
