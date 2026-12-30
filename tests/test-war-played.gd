extends RefCounted
## The long battles of the King (stage type `war`, 4.3 to 5.6), each played from start to end on the real data by the
## bot in war-util.gd: every part is reached, the story lines are said, no mode gets stuck, and nobody falls too often.

const W := preload("res://tests/war-util.gd")
const M := RunModel.Mode

const STAGES: Array[String] = ["4-3-zion", "4-5-perazim", "4-6-behind", "4-6-chase", "5-1-zobah", "5-2-salt", "5-4-two-armies", "5-5-helam", "5-6-giant"]
## [longest seconds, most falls] for the bot.
const LIMITS: Dictionary = {M.NORMAL: [200.0, 5], M.HARD: [220.0, 10], M.SHEPHERD: [140.0, 0], M.LAMB: [40.0, 0]}


func run(t: TestRunner) -> void:
	for id in STAGES:
		var said: Dictionary = {}
		for mode in LIMITS:
			var tag: String = "%s %s" % [id, RunModel.mode_key(mode)]
			var pair: Array = W.make(id, mode)
			var s: StageWar = pair[0]
			var rec: Dictionary = pair[1]
			var parts: int = s.parts.size()
			var sec: float = W.play(s, float(LIMITS[mode][0]))
			t.eq(rec["won"], 1, "%s: won once (%.0f s)" % [tag, sec])
			t.eq(rec["parts"], range(1, parts), "%s: every part puts up its banner once, in order" % tag)
			t.truthy(int(rec["falls"]) <= int(LIMITS[mode][1]), "%s: %d falls" % [tag, rec["falls"]])
			if mode == M.LAMB:
				t.eq(s.soldiers.filter(func(x: ActorSoldier) -> bool: return x.visible).size(), 0, "%s: no enemies" % tag)
				t.eq(rec["hits"], 0, "%s: no hits" % tag)
			t.truthy(s.soldiers.size() <= StageFight.FIGHTER_MAX, "%s: at most %d enemies" % [tag, StageFight.FIGHTER_MAX])
			var story: Dictionary = {}
			for line in rec["ids"]:
				if str(LineBook.line(line).get("speaker", "")) != "ui":
					story[line] = true
			said[mode] = story.keys()
			(said[mode] as Array).sort()
			s.free()
		for mode in LIMITS:
			t.eq(said[mode], said[M.NORMAL], "%s: everyone hears the same story (%s)" % [id, RunModel.mode_key(mode)])
