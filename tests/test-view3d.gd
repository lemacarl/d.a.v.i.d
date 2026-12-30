extends RefCounted
## The 3D view: the play-plane to 3D mapping is screen-exact, every stage of every chapter builds its
## 3D view through the real StageHost, and the view never changes a rule (positions and `visible` stay).


func run(t: TestRunner) -> void:
	_mapping_is_screen_exact(t)
	_every_stage_builds(t)
	RunState.end_run()


## A camera that projects a 3D point the same way View3D maps it (vertical FOV, 1920 x 1080).
func _project(v: View3D, w: Vector3) -> Vector2:
	var local: Vector3 = v.cam.transform.affine_inverse() * w
	var f: float = v.focal()
	return Vector2(960.0 + local.x / -local.z * f, 540.0 - local.y / -local.z * f)


func _mapping_is_screen_exact(t: TestRunner) -> void:
	var v: View3D = View3D.new()
	v.set_camera(Sets3D.FIELD_FOV, Sets3D.FIELD_PITCH, Sets3D.FIELD_DIST)
	var worst: float = 0.0
	for p in [Vector2(96, 54), Vector2(1824, 54), Vector2(960, 540), Vector2(96, 1026), Vector2(1824, 1026), Vector2(400, 800)]:
		worst = maxf(worst, _project(v, v.ground(p)).distance_to(p))
	t.truthy(worst < 0.5, "field camera: ground(p) is seen at p (worst %.3f px)" % worst)
	v.set_camera_horizon(45.0, 430.0, 1.7)
	worst = 0.0
	for p in [Vector2(100, 700), Vector2(960, 880), Vector2(1800, 1000)]:
		worst = maxf(worst, _project(v, v.ground(p)).distance_to(p))
	t.truthy(worst < 0.5, "side camera: ground(p) is seen at p (worst %.3f px)" % worst)
	t.truthy(v.ground(Vector2(960, 100)).distance_to(v.ray_origin()) >= View3D.FAR - 0.01, "a ray above the horizon goes to the sky")
	v.free()


func _every_stage_builds(t: TestRunner) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for ch in [1, 2, 3, 4]:
		RunState.start_chapter(ch, RunModel.Mode.NORMAL)
		var defs: Array = RunState.stage_defs.duplicate()
		for def in defs:
			var host: StageHost = StageHost.new()
			tree.root.add_child(host)
			host.load_stage(def)
			var view: View3D = host.get("_view") as View3D
			t.truthy(view != null and view.stage != null, "%s: 3D view attached" % def.id)
			if view != null:
				t.truthy(view.cam.current or not view.is_inside_tree(), "%s: 3D camera is current" % def.id)
				var stage: StageBase = host.get("_stage") as StageBase
				var david: Variant = stage.get("david")
				if david is ActorDavid and (david as ActorDavid).visible:
					var pos: Vector2 = (david as ActorDavid).position
					view._process(0.016)
					t.eq((david as ActorDavid).position, pos, "%s: the view never moves David" % def.id)
					t.truthy((david as ActorDavid).visible, "%s: the view leaves David visible to the rules" % def.id)
					t.truthy(view.mirrors.has((david as ActorDavid).get_instance_id()), "%s: David has a 3D stand-in" % def.id)
				# Play a few seconds so cues fire and actors spawn, then check nothing went invisible.
				for i in 90:
					host._process(1.0 / 30.0)
					view._process(1.0 / 30.0)
				t.eq(_hidden_unmirrored(view, stage), [], "%s: no 2D drawing is hidden without a 3D stand-in" % def.id)
				if StringName(view.look_key) == &"cutscene" and Sets3D.opening_cue(def) != "":
					t.truthy(view.scenery.get_node_or_null("Diorama") != null, "%s: the cutscene opens on its diorama" % def.id)
			host.clear_stage()
			tree.root.remove_child(host)
			host.free()
	t.falsy(View3D.active, "View3D.active is off once no host is on screen")
	_feast_is_in_the_palace(t)


## 4.7: the king's table stands in his palace, not in the streets of Lo-debar.
func _feast_is_in_the_palace(t: TestRunner) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	RunState.start_chapter(4, RunModel.Mode.NORMAL)
	for def in RunState.stage_defs.duplicate():
		if def.id != &"4-7-lo-debar":
			continue
		var host: StageHost = StageHost.new()
		tree.root.add_child(host)
		host.load_stage(def)
		var view: View3D = host.get("_view") as View3D
		var stage: StageSearch = host.get("_stage") as StageSearch
		view._process(0.03)
		stage.knock(stage.target_house)
		view._process(0.03)
		var feast: StorySets.Story = view.scenery.get_node_or_null("Diorama") as StorySets.Story
		t.truthy(feast != null and feast.kind == &"table", "4.7: the palace scene is shown")
		t.eq(view.scenery.get_child_count(), 1, "4.7: nothing of the village is left around the table")
		t.truthy(feast != null and feast.who("david") != null and feast.who("meph") != null, "4.7: David and Mephibosheth sit at it")
		t.falsy(stage._table.visible, "4.7: the flat table is not drawn over it")
		host.clear_stage()
		tree.root.remove_child(host)
		host.free()


## CanvasItems that no longer draw (an ancestor's layer was cleared by the view) and have no mirror.
func _hidden_unmirrored(view: View3D, stage: Node) -> Array:
	var out: Array = []
	_walk_hidden(view, stage, false, out)
	return out


func _walk_hidden(view: View3D, n: Node, parent_cleared: bool, out: Array) -> void:
	var cleared: bool = parent_cleared
	if n is CanvasItem:
		var ci: CanvasItem = n as CanvasItem
		var mirrored: bool = view.mirrors.has(ci.get_instance_id())
		if parent_cleared and not mirrored and ci.visible and ci.visibility_layer != 0:
			out.append(str(ci.get_path()).get_file())
		cleared = cleared or (ci.visibility_layer == 0 and mirrored)
	for c in n.get_children():
		_walk_hidden(view, c, cleared, out)
