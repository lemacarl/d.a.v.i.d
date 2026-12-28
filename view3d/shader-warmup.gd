class_name ShaderWarmup
extends Control
## The loading screen: builds the 3D view's shaders behind the menu picture and a filling bar. The driver
## compiles a shader the first time something uses it, and that froze the picture for seconds when the
## first stage opened. Here each kind of material draws once in a tiny hidden 3D world, with frames in
## between for the bar to move.

signal finished

const SIZE: Vector2i = Vector2i(16, 16)
## Frames for each material: one to add it, one to draw it (and compile), one to show the bar.
const GAP: int = 3
const BAR: Vector2 = Vector2(560, 14)

static var done: bool = false

var _view: SubViewport = null
var _todo: Array[Callable] = []
var _all: int = 1
var _wait: int = GAP
var _bar: ColorRect = null


## False once it ran, and where nothing is drawn (tests).
static func needed() -> bool:
	return not done and DisplayServer.get_name() != "headless"


func _ready() -> void:
	done = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(MenuBackdrop.new(0.35))
	var back: ColorRect = ColorRect.new()
	back.color = Color(0.05, 0.06, 0.1, 0.8)
	add_child(back)
	back.set_anchors_preset(Control.PRESET_CENTER)
	back.position = Vector2(960, 1000) - BAR * 0.5
	back.size = BAR
	_bar = ColorRect.new()
	_bar.color = Color(0.96, 0.8, 0.36)
	back.add_child(_bar)
	_bar.size = Vector2(0, BAR.y)
	_view = SubViewport.new()
	_view.size = SIZE
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	# The same kind of camera, sun and sky as a stage: they are part of what the driver compiles for.
	var world: View3D = View3D.new()
	_view.add_child(world)
	world.set_camera(40.0, 45.0, 5.0)
	# Lines on the 2D plane (sight rings, paths) have a shader of their own too.
	_todo = [_ink, _many, _shape.bind(Ink3D.shadow_material()), _shape.bind(Ink3D.bare(Color.WHITE)), _shape.bind(Ink3D.glass(Color(1, 1, 1, 0.5))), _line]
	_all = _todo.size()


func _process(_delta: float) -> void:
	_wait -= 1
	if _wait > 0:
		return
	_wait = GAP
	_bar.size.x = BAR.x * float(_all - _todo.size()) / float(_all)
	if _todo.is_empty():
		set_process(false)
		finished.emit()
		queue_free()
		return
	var n: Node = (_todo.pop_front() as Callable).call()
	if n is Node3D:
		_view.get_child(0).add_child(n)
	else:
		add_child(n)


func _ink() -> Node3D:
	return Ink3D.instance(Kit3D.tuft_mesh(Color.GREEN))


## Grass is one mesh drawn many times, which the driver compiles separately.
func _many() -> Node3D:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Kit3D.tuft_mesh(Color.GREEN)
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	var m: MultiMeshInstance3D = MultiMeshInstance3D.new()
	m.multimesh = mm
	m.material_override = Ink3D.material()
	return m


func _shape(m: Material) -> Node3D:
	var i: MeshInstance3D = MeshInstance3D.new()
	i.mesh = Kit3D.box_mesh()
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return i


func _line() -> Node:
	var l: Control = Control.new()
	l.draw.connect(func() -> void: l.draw_line(Vector2.ZERO, Vector2(1, 1), Color(0, 0, 0, 0.01)))
	return l
