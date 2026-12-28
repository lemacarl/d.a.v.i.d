extends SceneTree
## Draws the picture behind the menus (ui/menu-backdrop.webp) with the game's own 3D kit. Development only:
##   xvfb-run -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --path . \
##     -s res://tools/draw-menu-backdrop.gd -- ui/menu-backdrop.webp

var _frame: int = 0
var _view: Node3D = null


## Runs on the first frame: scripts that name the autoloads only compile once those exist.
func _draw_scene() -> void:
	var Sets3D: GDScript = load("res://view3d/sets-3d.gd")
	var Kit3D: GDScript = load("res://view3d/kit-3d.gd")
	_view = (load("res://view3d/view-3d.gd") as GDScript).new()
	root.add_child(_view)
	_view.set_camera_horizon(45.0, 560.0, 2.0)
	Sets3D.look(_view, &"dusk")
	_view.env.ambient_light_energy = 1.1
	_view.sun.light_energy = 1.4
	_view.sun.rotation = Vector3(deg_to_rad(-28.0), deg_to_rad(50.0), 0)
	var s: Node3D = _view.scenery
	Sets3D.sky(_view, s, Color(0.2, 0.22, 0.42), Color(1.0, 0.68, 0.45))
	Sets3D.far_hills(_view, s, Color(0.52, 0.42, 0.52), Color(0.4, 0.38, 0.4))
	Sets3D.ground_plane(s, Color(0.38, 0.42, 0.24))
	Sets3D.scatter_grass(_view, s, Rect2(20, 800, 1880, 270), 46, Color(0.36, 0.42, 0.22))
	# Bethlehem on the far slope, trees on both sides, David and his flock in front.
	for i in 9:
		var h: Node3D = Kit3D.house(3.0 + 0.5 * float(i % 3), 2.2 + 0.7 * float((i * 2) % 3), 3.0, Color(0.72, 0.6, 0.48))
		_put(h, Vector2(1080.0 + 62.0 * float(i), 596.0 + 5.0 * float(i % 3)), 0.2 * float(i % 4) - 0.3)
	for t in [[Vector2(90, 760), 5.0, 0.3], [Vector2(330, 660), 5.2, 1.2], [Vector2(1840, 790), 4.6, 0.8]]:
		_put(Kit3D.tree(float(t[1]), Color(0.3, 0.4, 0.22)), t[0], t[2])
	for p in [Vector2(1660, 665), Vector2(1725, 680)]:
		_put(Kit3D.cypress(6.0), p, 0.0)
	_put(Kit3D.boulder(1.1, Color(0.55, 0.5, 0.48)), Vector2(1560, 860), 0.4)
	_put(Kit3D.person({"height": 1.5, "robe": Color(0.25, 0.42, 0.78), "hair": Color(0.45, 0.22, 0.1), "staff": true, "sling": true, "sash": Color(0.85, 0.7, 0.35)}), Vector2(420, 930), 0.6)
	for q in [[Vector2(600, 960), 1.9], [Vector2(250, 1000), 1.1], [Vector2(720, 850), -1.2], [Vector2(1330, 900), -1.9], [Vector2(1480, 990), 1.4], [Vector2(1180, 830), 0.7], [Vector2(560, 820), 2.4]]:
		var sh: Node3D = Kit3D.sheep()
		sh.scale = Vector3.ONE * 1.35
		_put(sh, q[0], q[1])


func _put(n: Node3D, at: Vector2, turn: float) -> void:
	n.position = _view.ground(at)
	n.rotation.y = turn
	_view.scenery.add_child(n)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_draw_scene()
	_view.call(&"_light") # no stage is attached, so the view does not do it by itself
	if _frame < 8:
		return false
	var args: PackedStringArray = OS.get_cmdline_user_args()
	root.get_texture().get_image().save_webp(args[0] if not args.is_empty() else "/tmp/menu-backdrop.webp", true, 0.86)
	return true
