class_name MirrorFactory
extends RefCounted
## Picks the 3D stand-in for a 2D stage node, or none (the node then keeps drawing in 2D: notes,
## sparkles, warning bands, prompts and other on-screen markers).


static func make(ci: CanvasItem, view: View3D) -> Mirror3D:
	var m: Mirror3D = _pick(ci, view)
	if m != null:
		m.attach()
	return m


static func _pick(ci: CanvasItem, v: View3D) -> Mirror3D:
	# Scenes first (they are Node2Ds that own other actors).
	if ci is ActorHills:
		return MirrorScenes.Hills.new(ci, v)
	if ci is ActorArkNightHills:
		return MirrorScenes.NightHills.new(ci, v)
	if ci is ActorHouse:
		return MirrorScenes.House.new(ci, v)
	if ci is ActorHarpRoom:
		return MirrorScenes.HarpRoom.new(ci, v)
	if ci is ActorParade:
		return MirrorScenes.Parade.new(ci, v)
	if ci is ActorChargeLane:
		return MirrorShapes.ChargeLane.new(ci, v)
	if ci is ActorNote or ci is ActorSparkles:
		return null
	if ci is ActorArrow:
		return MirrorWar.Arrow.new(ci, v)
	if ci is ActorBanner:
		return MirrorWar.Banner.new(ci, v)
	if ci is ActorChariot:
		return MirrorWar.Chariot.new(ci, v)
	if ci is ActorGiant:
		return MirrorWar.Giant.new(ci, v)
	if ci is ActorProp:
		return MirrorWar.Prop.new(ci, v)
	if ci is ActorDavid:
		return MirrorActors.David.new(ci, v)
	if ci is ActorLamb:
		return MirrorActors.Sheep.new(ci, v, true)
	if ci is ActorSheep:
		return MirrorActors.Sheep.new(ci, v, false)
	if ci is ActorPredator:
		return MirrorActors.Predator.new(ci, v)
	if ci is ActorLion:
		return MirrorActors.Lion.new(ci, v)
	if ci is ActorBear:
		return MirrorActors.Bear.new(ci, v)
	if ci is ActorStone:
		return MirrorActors.Stone.new(ci, v)
	if ci is ActorSpear:
		# Saul's spear in the harp room (3.2) drops straight down the screen: it is not on the
		# ground plane, so it stays a 2D sprite over the 3D room.
		if v.look_key == &"rhythm":
			return null
		return MirrorActors.Spear.new(ci, v)
	if ci is ActorRocks:
		return MirrorActors.Rocks.new(ci, v)
	if ci is ActorTarget:
		return MirrorActors.Target.new(ci, v)
	if ci is ActorGoliath:
		return MirrorActors.Goliath.new(ci, v)
	if ci is ActorShield:
		return MirrorActors.Shield.new(ci, v)
	if ci is ActorCompanion:
		return MirrorActors.Person.new(ci, v, {"height": (ci as ActorCompanion).tall, "robe": Color(0.3, 0.55, 0.35), "beard": Color(0.2, 0.14, 0.1), "spear": true, "shield": true})
	if ci is ActorFamily:
		return MirrorActors.Family.new(ci, v)
	if ci is ActorRope:
		return MirrorActors.Rope.new(ci, v)
	if ci is ActorSoldier:
		return MirrorActors.Soldier.new(ci, v)
	if ci is ActorScout:
		return MirrorActors.Scout.new(ci, v)
	if ci is ActorGlowStone:
		return MirrorActors.GlowStone.new(ci, v)
	if ci is ActorSaul:
		return MirrorActors.Saul.new(ci, v)
	if ci is ActorSleeper:
		return MirrorActors.Sleeper.new(ci, v)
	if ci is ActorSleeperItem:
		return MirrorActors.SleeperItem.new(ci, v)
	if ci is ActorThorn:
		return MirrorActors.Thorn.new(ci, v)
	if ci is ActorFollower:
		return MirrorActors.Follower.new(ci, v)
	if ci is ActorCampNewcomers:
		return MirrorActors.Newcomers.new(ci, v)
	if ci is ActorHazard:
		return MirrorActors.Hazard.new(ci, v)
	if ci is ActorCity:
		return MirrorShapes.City.new(ci, v)
	if ci is ActorRockFall:
		return MirrorShapes.RockFall.new(ci, v)
	if ci is ActorVillager:
		return MirrorActors.Villager.new(ci, v)
	if ci is ActorVillagerHouse:
		return MirrorShapes.VillagerHouse.new(ci, v)
	if ci is ActorTree:
		return MirrorShapes.ValleyTree.new(ci, v)
	if ci is ActorFigure:
		return MirrorActors.Figure.new(ci, v)
	var role: StringName = StringName(ci.get_meta(&"role", &""))
	if ci is ColorRect:
		if ci.get_parent() is ActorDavid:
			return MirrorShapes.Basket.new(ci, v)
		if role != &"":
			return MirrorShapes.Patch.new(ci, v, role)
		return null
	if ci is Line2D and role == &"path":
		return MirrorShapes.Path.new(ci, v)
	if ci is Polygon2D and role == &"tent":
		return MirrorShapes.Tent.new(ci, v)
	return null
