extends RefCounted
## Which Blessing cards a chapter's stages offer, read from the stage data.


## Every card id a chapter offers in any mode, each once, in stage order.
static func offered(chapter: int) -> Array:
	var out: Array = []
	for s in (BalanceData.read_json("res://data/stages/ch%d.json" % chapter)["stages"] as Array):
		var lists: Dictionary = (s as Dictionary).get("blessingCards", {})
		for k in lists:
			for id in (lists[k] as Array):
				if not out.has(str(id)):
					out.append(str(id))
	return out


## The same, preceded by "" (no Blessing), for tests that run a stage with each card.
static func with_none(chapter: int) -> Array:
	return [""] + offered(chapter)
