extends RefCounted
## The drawn look (Ink3D, Kit3D): models keep the named limbs that stages animate, painted faces and
## outline shells wind the right way, and a person stays cheap to draw.


func run(t: TestRunner) -> void:
	_people_have_limbs(t)
	_shapes_wind_outward(t)
	_crowds_share_meshes(t)
	_legs_ignore_the_robe(t)


func _people_have_limbs(t: TestRunner) -> void:
	var robed: Node3D = Kit3D.person({"beard": Color.BLACK, "hat": &"wrap"})
	for limb in ["Body", "Body/Head", "Body/ArmL", "Body/ArmR"]:
		t.truthy(robed.get_node_or_null(limb) != null, "a robed person has %s" % limb)
	Kit3D.arms_up(robed, 1.0)
	t.truthy((robed.get_node("Body/ArmR") as Node3D).rotation.z > 2.0, "arms_up raises the arm")
	var soldier: Node3D = Kit3D.person({"armor": Color.BROWN, "hat": &"helmet", "spear": true, "shield": true})
	t.truthy(soldier.get_node_or_null("Body/LegL") != null, "a soldier has legs to walk with")
	var draws: int = soldier.find_children("*", "MeshInstance3D", true, false).size()
	t.truthy(draws <= 8, "a soldier is at most 8 meshes (%d)" % draws)
	var still: Node3D = Kit3D.person({"spear": true, "still": true})
	t.eq(still.find_children("*", "MeshInstance3D", true, false).size(), 2, "a far soldier is one mesh and its shadow")
	for n in [robed, soldier, still]:
		(n as Node3D).free()


## Godot's front faces wind clockwise. Paint must face away from the shape's middle, its shell inward.
func _shapes_wind_outward(t: TestRunner) -> void:
	var makers: Dictionary = {
		"ball": func(p: Ink3D.Pen) -> void: p.ball("c", Vector3.ZERO, Vector3.ONE),
		"box": func(p: Ink3D.Pen) -> void: p.box("c", Vector3.ZERO, Vector3(1, 2, 3), Vector3(0.3, 0.5, 0)),
		"rod": func(p: Ink3D.Pen) -> void: p.rod("c", Vector3.ZERO, 1.0, 0.2, 0.1),
		"loft up": func(p: Ink3D.Pen) -> void: p.loft("c", [[Vector3(0, -1, 0), 0.5, 0.5], [Vector3(0, 1, 0), 0.4, 0.4]]),
		"loft down": func(p: Ink3D.Pen) -> void: p.loft("c", [[Vector3(0, 1, 0), 0.5, 0.5], [Vector3(0, -1, 0), 0.4, 0.4]]),
		"loft along z": func(p: Ink3D.Pen) -> void: p.loft("c", [[Vector3(0, 0, -1), 0.5, 0.5], [Vector3(0, 0, 1), 0.4, 0.4]], 10, 0, true),
		"loft back along z": func(p: Ink3D.Pen) -> void: p.loft("c", [[Vector3(0, 0, 1), 0.5, 0.5], [Vector3(0, 0, -1), 0.4, 0.4]], 10, 0, true),
	}
	for key in makers:
		var a: Array = Ink3D.mesh("test|" + key, makers[key], {"c": Color.RED}).surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var uv2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
		var wrong: int = 0
		var shells: int = 0
		for i in range(0, idx.size(), 3):
			var p: Vector3 = v[idx[i]]
			var q: Vector3 = v[idx[i + 1]]
			var r: Vector3 = v[idx[i + 2]]
			var out: float = -(q - p).cross(r - p).dot(p + q + r)
			var shell: bool = uv2[idx[i]].x > 0.5
			shells += 1 if shell else 0
			if (out < -0.0001) != shell and absf(out) > 0.0001:
				wrong += 1
		t.eq(wrong, 0, "%s: every face winds the right way" % key)
		t.truthy(shells > 0, "%s: has an outline shell" % key)


func _crowds_share_meshes(t: TestRunner) -> void:
	var a: Node3D = Kit3D.person({"robe": Color(0.3, 0.4, 0.5), "height": 1.0})
	var b: Node3D = Kit3D.person({"robe": Color(0.3, 0.4, 0.5), "height": 2.0})
	var ma: Mesh = (a.get_node("Body").get_child(0) as MeshInstance3D).mesh
	var mb: Mesh = (b.get_node("Body").get_child(0) as MeshInstance3D).mesh
	t.truthy(ma == mb, "people dressed alike share one mesh at any height")
	a.free()
	b.free()


func _legs_ignore_the_robe(t: TestRunner) -> void:
	var a: Node3D = Kit3D.person({"robe": Color(0.3, 0.4, 0.5), "spear": true})
	var b: Node3D = Kit3D.person({"robe": Color(0.6, 0.2, 0.1), "spear": true})
	var same: Callable = func(path: String) -> bool:
		return (a.get_node(path).get_child(0) as MeshInstance3D).mesh == (b.get_node(path).get_child(0) as MeshInstance3D).mesh
	t.truthy(same.call("Body/LegL"), "a robe's colour makes no new legs")
	t.falsy(same.call("Body"), "robes of two colours are two meshes")
	a.free()
	b.free()
