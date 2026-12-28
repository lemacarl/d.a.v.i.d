class_name ShaderWarmup
extends Node
## Builds the 3D view's shaders while the title is on screen. The driver compiles a shader the first
## time something uses it, and on a TV box that froze the picture for seconds when the first stage
## opened. Here each kind of material draws once in a tiny hidden 3D world, a few frames apart, so the
## cost falls behind a still picture.

const SIZE: Vector2i = Vector2i(16, 16)
## Frames between two materials: the menu gets to draw and answer the remote in between.
const GAP: int = 4

static var done: bool = false

var _view: SubViewport = null
var _todo: Array[Callable] = []
var _wait: int = GAP


func _ready() -> void:
	if done or DisplayServer.get_name() == "headless":
		queue_free()
		return
	done = true
	_view = SubViewport.new()
	_view.size = SIZE
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_view)
	# The same kind of camera, sun and sky as a stage: they are part of what the driver compiles for.
	var world: View3D = View3D.new()
	_view.add_child(world)
	world.set_camera(40.0, 45.0, 5.0)
	_todo = [_ink, _shadow, _ground, _sky, _paint.bind(false), _glow, _paint.bind(true), _blob, _many]


func _process(_delta: float) -> void:
	_wait -= 1
	if _wait > 0:
		return
	_wait = GAP
	if _todo.is_empty():
		queue_free()
		return
	_view.get_child(0).add_child((_todo.pop_front() as Callable).call())


func _ink() -> Node3D:
	return Ink3D.instance(Kit3D.tuft_mesh(Color.GREEN))


func _shadow() -> Node3D:
	return _shape(Ink3D.shadow_material())


func _ground() -> Node3D:
	return _shape(Ink3D.ground(Color.GREEN))


func _sky() -> Node3D:
	return _shape(Sets3D.sky_material())


func _paint(see_through: bool) -> Node3D:
	return _shape(Kit3D.mat(Color(1, 1, 1, 0.5 if see_through else 1.0), true))


func _glow() -> Node3D:
	return _shape(Kit3D.glow_mat(Color(1, 1, 1, 0.5)))


func _blob() -> Node3D:
	var n: Node3D = Node3D.new()
	Kit3D.blob_shadow(n, 1.0)
	return n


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


func _shape(m: Material) -> MeshInstance3D:
	var i: MeshInstance3D = MeshInstance3D.new()
	i.mesh = Kit3D.box_mesh()
	i.material_override = m
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return i
