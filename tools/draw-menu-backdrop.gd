extends SceneTree
## Draws the pictures of the menus with the game's own 3D kit: the evening scene behind every menu and the
## portrait on each chapter card. Development only, one picture per run:
##   xvfb-run -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --path . \
##     -s res://tools/draw-menu-backdrop.gd -- ui/menu-backdrop.webp
##   ... -s res://tools/draw-menu-backdrop.gd -- ui/chapter-1.webp 1      (1 to 5)

const PORTRAIT_SIZE: Vector2i = Vector2i(320, 210)

var _frame: int = 0
var _view: Node3D = null
var _sets: GDScript = null
var _kit: GDScript = null


## Runs on the first frame: scripts that name the autoloads only compile once those exist.
func _start() -> void:
	_sets = load("res://view3d/sets-3d.gd")
	_kit = load("res://view3d/kit-3d.gd")
	_view = (load("res://view3d/view-3d.gd") as GDScript).new()
	root.add_child(_view)
	if _chapter() > 0:
		_draw_portrait(_chapter())
	else:
		_draw_scene()


func _chapter() -> int:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	return int(args[1]) if args.size() > 1 else 0


## The horizon is low: the sky holds the menu, and David and his flock stay in view below it.
func _draw_scene() -> void:
	_view.set_camera_horizon(45.0, 735.0, 1.6)
	_sets.look(_view, &"dusk")
	_view.env.ambient_light_energy = 0.95
	_view.env.ambient_light_color = Color(0.55, 0.52, 0.78)
	_view.sun.light_energy = 1.4
	_view.sun.rotation = Vector3(deg_to_rad(-28.0), deg_to_rad(50.0), 0)
	var s: Node3D = _view.scenery
	_sets.sky(_view, s, Color(0.03, 0.04, 0.14), Color(0.62, 0.34, 0.4))
	_sets.stars(_view, s, 90)
	_sets.far_hills(_view, s, Color(0.52, 0.42, 0.52), Color(0.4, 0.38, 0.4))
	_sets.ground_plane(s, Color(0.38, 0.42, 0.24))
	_sets.scatter_grass(_view, s, Rect2(20, 850, 1880, 225), 46, Color(0.36, 0.42, 0.22))
	for i in 9:
		var h: Node3D = _kit.house(3.0 + 0.5 * float(i % 3), 2.2 + 0.7 * float((i * 2) % 3), 3.0, Color(0.72, 0.6, 0.48))
		_put(h, Vector2(1090.0 + 52.0 * float(i), 762.0 + 4.0 * float(i % 3)), 0.2 * float(i % 4) - 0.3)
	for t in [[Vector2(60, 835), 3.4, 0.3], [Vector2(250, 790), 3.4, 1.2], [Vector2(1870, 840), 3.2, 0.8]]:
		_put(_kit.tree(float(t[1]), Color(0.3, 0.4, 0.22)), t[0], t[2])
	for p in [Vector2(1690, 790), Vector2(1745, 798)]:
		_put(_kit.cypress(4.2), p, 0.0)
	_put(_kit.boulder(0.9, Color(0.55, 0.5, 0.48)), Vector2(1640, 925), 0.4)
	_put(_kit.person({"height": 1.45, "robe": Color(0.25, 0.42, 0.78), "hair": Color(0.45, 0.22, 0.1), "staff": true, "sling": true, "sash": Color(0.85, 0.7, 0.35)}), Vector2(470, 1010), 0.5)
	for q in [[Vector2(700, 1025), 1.9], [Vector2(240, 1030), 1.1], [Vector2(850, 930), -1.2], [Vector2(1290, 960), -1.9], [Vector2(1500, 1035), 1.4], [Vector2(1090, 895), 0.7], [Vector2(640, 900), 2.4]]:
		var sh: Node3D = _kit.sheep()
		sh.scale = Vector3.ONE * 1.2
		_put(sh, q[0], q[1])


## David as he is in chapter `n`, from the knees up, with something of that chapter behind him.
func _draw_portrait(n: int) -> void:
	var looks: GDScript = load("res://view3d/story-sets.gd")
	var s: Node3D = _view.scenery
	_view.set_camera_horizon(35.0, 560.0, 1.0)
	_sets.look(_view, [&"day", &"day", &"night", &"dawn", &"smoke"][n - 1])
	_view.sun.rotation = Vector3(deg_to_rad(-35.0), deg_to_rad(40.0), 0)
	var skies: Array = [
		[Color(0.42, 0.62, 0.85), Color(0.95, 0.9, 0.75)], [Color(0.5, 0.62, 0.78), Color(0.98, 0.85, 0.62)],
		[Color(0.1, 0.12, 0.3), Color(0.35, 0.35, 0.6)], [Color(0.55, 0.5, 0.75), Color(1.0, 0.8, 0.5)],
		[Color(0.45, 0.25, 0.25), Color(1.0, 0.6, 0.35)]]
	_sets.sky(_view, s, skies[n - 1][0], skies[n - 1][1])
	_sets.far_hills(_view, s, Color(0.6, 0.6, 0.55), Color(0.5, 0.52, 0.4))
	_sets.ground_plane(s, [Color(0.42, 0.58, 0.28), Color(0.6, 0.56, 0.34), Color(0.36, 0.36, 0.42), Color(0.72, 0.62, 0.44), Color(0.55, 0.42, 0.3)][n - 1])
	var boy: Dictionary = {"height": 1.4, "robe": Color(0.25, 0.42, 0.78), "hair": Color(0.45, 0.22, 0.1), "sling": true, "sash": Color(0.85, 0.7, 0.35)}
	match n:
		1:
			_stand(_kit.person(boy.merged({"staff": true})), Vector3(-0.25, 0, -2.6), 0.2)
			_stand(_kit.sheep(), Vector3(0.75, 0, -3.1), -0.7)
			_stand(_kit.sheep(), Vector3(-1.3, 0, -4.2), 0.8)
			_stand(_kit.tree(4.0, Color(0.3, 0.46, 0.22)), Vector3(3.0, 0, -9.0), 0.0)
		2:
			_stand(_kit.person(boy), Vector3(-0.45, 0, -2.5), 0.35)
			_stand(_kit.person({"height": 3.0, "robe": Color(0.5, 0.36, 0.2), "armor": Color(0.72, 0.52, 0.22), "hat": &"helmet", "beard": Color(0.2, 0.14, 0.1), "hair": Color(0.15, 0.1, 0.08), "spear": true, "sash": Color(0.55, 0.38, 0.18)}), Vector3(1.6, 0, -6.6), -0.35)
		3:
			_sets.stars(_view, s, 60)
			_stand(_kit.person((looks.WARRIOR as Dictionary).merged({"height": 1.55, "spear": true})), Vector3(-0.1, 0, -2.75), 0.25)
			for b in [[Vector3(-2.2, 0, -5.0), 2.6], [Vector3(2.1, 0, -5.4), 3.0], [Vector3(3.6, 0, -6.5), 3.6], [Vector3(-3.9, 0, -6.8), 3.4]]:
				_stand(_kit.boulder(b[1], Color(0.45, 0.43, 0.5)), b[0], float(b[1]))
		4:
			_sets.city(_view, s, 610.0)
			_stand(_kit.person((looks.KING as Dictionary).merged({"height": 1.6})), Vector3(0, 0, -2.8), 0.15)
		5:
			for i in 7:
				var at: Vector3 = Vector3(-3.0 + float(i), 0, -5.6 - 0.5 * float(i % 2))
				if i != 3:
					_stand(_kit.person({"height": 1.6, "robe": Color(0.24, 0.42, 0.66), "armor": Color(0.6, 0.55, 0.45), "hat": &"helmet", "hat_color": Color(0.75, 0.68, 0.45), "beard": Color(0.2, 0.14, 0.1), "spear": true, "shield": true}), at, 0.3)
			_stand(_kit.person((looks.KING as Dictionary).merged({"height": 1.6, "spear": true, "armor": Color(0.72, 0.58, 0.3)})), Vector3(-0.1, 0, -2.75), 0.25)


func _stand(n: Node3D, at: Vector3, turn: float) -> void:
	n.position = at
	n.rotation.y = turn
	_view.scenery.add_child(n)


func _put(n: Node3D, at: Vector2, turn: float) -> void:
	n.position = _view.ground(at)
	n.rotation.y = turn
	_view.scenery.add_child(n)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		_start()
	_view.call(&"_light") # no stage is attached, so the view does not do it by itself
	if _frame < 8:
		return false
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var img: Image = root.get_texture().get_image()
	if _chapter() > 0:
		var w: int = img.get_height() * PORTRAIT_SIZE.x / PORTRAIT_SIZE.y
		img = img.get_region(Rect2i((img.get_width() - w) / 2, 0, w, img.get_height()))
		img.resize(PORTRAIT_SIZE.x, PORTRAIT_SIZE.y, Image.INTERPOLATE_LANCZOS)
	img.save_webp(args[0] if not args.is_empty() else "/tmp/menu-backdrop.webp", true, 0.9)
	return true
