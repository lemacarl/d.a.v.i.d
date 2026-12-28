class_name View3D
extends Node3D
## The 3D view of one stage. The stage keeps its rules on the 1920 x 1080 play plane exactly as before
## (every test, radius and speed is unchanged); this node shows that plane as a lit 3D world.
##
## Screen-exact mapping: a play-plane point p is shown at the 3D ground point that the camera sees at
## screen pixel p (the camera ray through p meets the ground). So a sheep's feet, a stone or a scout's
## sight disc appear on screen exactly where the rules have them, while bodies, trees and walls stand up
## in perspective. Things drawn on the 2D plane that are markers (sight discs, rings, prompts) can stay
## 2D and still line up.
##
## Every node under the stage that the 3D kit knows gets a `Mirror3D` (built when the node enters the
## tree, freed when it leaves) that copies position, facing and state each frame. A mirrored node stops
## drawing in 2D (its canvas visibility layer is cleared) but keeps `visible`, which the rules read.

## True while a 3D view is on screen. Actors that draw both a body and markers skip the body then.
static var active: bool = false

const CANVAS: Vector2 = Vector2(1920, 1080)
## Beyond this distance a camera ray counts as sky (it never meets the ground near enough).
const FAR: float = 140.0
## The group of the lamps (OmniLight3D) that light the ink materials.
const LAMPS: StringName = &"ink_lamps"

var stage: Node = null
var cam: Camera3D = null
var sun: DirectionalLight3D = null
var env: Environment = null
var scenery: Node3D = null
var mirrors: Dictionary = {}
## Screen shake of the stage's world node, in canvas pixels (applied to the camera, not the ground).
var shake: Vector2 = Vector2.ZERO
var clock: float = 0.0
var look_key: StringName = &""
## Metres per pixel at the reference row (the field centre, or the floor of a side-on scene): models
## are sized for it.
var m_ref: float = 0.0102
## How much a model keeps its on-screen size when it is nearer or farther than the reference row:
## 0 = plain perspective, 1 = the same size everywhere (as the 2D art was). Field stages use a blend so
## far actors stay readable and every hit radius looks the same across the field.
var depth_comp: float = 0.5

var _f: float = 1000.0
var _cam_basis: Basis = Basis.IDENTITY
var _cam_origin: Vector3 = Vector3.ZERO
var _center_dist: float = 15.0
var _world2d: Node2D = null
var _cue: String = ""
var _backdrop: CanvasItem = null
var _sent_light: Array = []
var _lamps_lit: bool = true


func _init() -> void:
	name = "View3D"
	cam = Camera3D.new()
	cam.name = "Camera"
	cam.near = 0.1
	cam.far = 400.0
	add_child(cam)
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.shadow_enabled = false
	add_child(sun)
	var we: WorldEnvironment = WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment = env
	add_child(we)
	scenery = Node3D.new()
	scenery.name = "Scenery"
	add_child(scenery)


func _enter_tree() -> void:
	cam.make_current()


## Shows `stage`: picks the camera, light and scenery for its type, then mirrors its nodes.
func attach(s: Node) -> void:
	stage = s
	_world2d = s.get("world") as Node2D
	Sets3D.build(self, s)
	_scan(s)
	if not get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.connect(_on_node_added)


func detach() -> void:
	if get_tree() != null and get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	for k in mirrors.keys():
		(mirrors[k] as Mirror3D).release()
	mirrors.clear()
	stage = null
	_world2d = null


func _exit_tree() -> void:
	detach()


# ---------------------------------------------------------------- camera and mapping

## Places the camera: vertical field of view `fov_deg`, looking down at `pitch_deg` below the horizon,
## `dist` metres from the ground point at the screen centre (`target`).
func set_camera(fov_deg: float, pitch_deg: float, dist: float, target: Vector3 = Vector3.ZERO) -> void:
	cam.fov = fov_deg
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_f = (CANVAS.y * 0.5) / tan(deg_to_rad(fov_deg) * 0.5)
	var p: float = deg_to_rad(pitch_deg)
	var fwd: Vector3 = Vector3(0, -sin(p), -cos(p))
	_cam_origin = target - fwd * dist
	_cam_basis = Basis.from_euler(Vector3(-p, 0, 0))
	_center_dist = dist
	cam.transform = Transform3D(_cam_basis, _cam_origin)
	m_ref = m_per_px(CANVAS * 0.5)
	depth_comp = 0.5
	Ink3D.fine = false
	Ink3D.set_ground_tile(1.0 / (512.0 * m_ref))


## Places the camera by height above the ground and the screen row of the horizon (side-on scenes):
## the camera stands at x = 0, z = 0 and looks toward -z.
func set_camera_horizon(fov_deg: float, horizon_y: float, height: float) -> void:
	cam.fov = fov_deg
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_f = (CANVAS.y * 0.5) / tan(deg_to_rad(fov_deg) * 0.5)
	var p: float = atan((CANVAS.y * 0.5 - horizon_y) / _f)
	_cam_origin = Vector3(0, height, 0)
	_cam_basis = Basis.from_euler(Vector3(-p, 0, 0))
	_center_dist = minf(height / sin(maxf(p, 0.02)), 40.0)
	cam.transform = Transform3D(_cam_basis, _cam_origin)
	m_ref = m_per_px(Vector2(CANVAS.x * 0.5, 820.0))
	depth_comp = 1.0
	Ink3D.fine = true
	Ink3D.set_ground_tile(1.0 / (512.0 * m_ref))


func focal() -> float:
	return _f


## World direction of the camera ray through canvas point `p`.
func ray_dir(p: Vector2) -> Vector3:
	var d: Vector3 = Vector3((p.x - CANVAS.x * 0.5) / _f, -(p.y - CANVAS.y * 0.5) / _f, -1.0)
	return (_cam_basis * d).normalized()


func ray_origin() -> Vector3:
	return _cam_origin


## The ground point (height `y`) seen at canvas point `p`; a point on the far sky if the ray misses.
func ground(p: Vector2, y: float = 0.0) -> Vector3:
	var d: Vector3 = ray_dir(p)
	if d.y > -0.0001:
		return _cam_origin + d * FAR
	var t: float = (y - _cam_origin.y) / d.y
	if t > FAR or t < 0.0:
		return _cam_origin + d * FAR
	return _cam_origin + d * t


## The point `dist` metres along the camera ray through `p` (things that fly or float).
func on_ray(p: Vector2, dist: float) -> Vector3:
	return _cam_origin + ray_dir(p) * dist


## How far from the camera the ground point at `p` is.
func depth_at(p: Vector2) -> float:
	return ground(p).distance_to(_cam_origin)


## Metres per canvas pixel at the ground point seen at `p` (to size things like their 2D drawing).
func m_per_px(p: Vector2) -> float:
	var g: Vector3 = ground(p)
	var axis_dist: float = (_cam_basis * Vector3(0, 0, -1)).dot(g - _cam_origin)
	return maxf(axis_dist, 0.1) / _f


## Metres per pixel at the screen centre.
func m_per_px_center() -> float:
	return _center_dist / _f


## Scale for a model standing at `p` (see `depth_comp`).
func size_at(p: Vector2) -> float:
	return lerpf(1.0, m_per_px(p) / m_ref, depth_comp)


## Heading (rotation about y) that makes a model facing +z look along the 2D direction `dir` at `p`.
func yaw_for(p: Vector2, dir: Vector2) -> float:
	if dir.length_squared() < 0.0001:
		return 0.0
	var a: Vector3 = ground(p)
	var b: Vector3 = ground(p + dir.normalized() * 12.0)
	var v: Vector3 = b - a
	return atan2(v.x, v.z)


# ---------------------------------------------------------------- mirrors

func _scan(n: Node) -> void:
	_try_mirror(n)
	for c in n.get_children():
		_scan(c)


func _on_node_added(n: Node) -> void:
	if stage != null and is_instance_valid(stage) and stage.is_ancestor_of(n):
		_try_mirror(n)


func _try_mirror(n: Node) -> void:
	if not n is CanvasItem:
		return
	var id: int = n.get_instance_id()
	if mirrors.has(id):
		return
	var ci: CanvasItem = n as CanvasItem
	if ci.has_meta(&"role") and StringName(ci.get_meta(&"role")) == &"backdrop":
		_backdrop = ci
		ci.visibility_layer = 0
		return
	var m: Mirror3D = MirrorFactory.make(ci, self)
	if m == null:
		return
	mirrors[id] = m
	if m.hide_2d:
		ci.visibility_layer = 0
	ci.tree_exiting.connect(_on_src_exiting.bind(id), CONNECT_ONE_SHOT)


func _on_src_exiting(id: int) -> void:
	if mirrors.has(id):
		(mirrors[id] as Mirror3D).release()
		mirrors.erase(id)


func _process(delta: float) -> void:
	clock += delta
	if stage == null or not is_instance_valid(stage):
		return
	shake = _world2d.position if _world2d != null and is_instance_valid(_world2d) else Vector2.ZERO
	cam.h_offset = -shake.x * m_per_px_center()
	cam.v_offset = shake.y * m_per_px_center()
	if _backdrop != null and is_instance_valid(_backdrop):
		var cue: String = str(_backdrop.get_meta(&"cue", ""))
		if cue != _cue:
			_cue = cue
			Sets3D.on_cue(self, cue)
	Sets3D.tick(self, delta)
	_light()
	for k in mirrors:
		var m: Mirror3D = mirrors[k]
		if is_instance_valid(m.src):
			m.sync(delta)


## Passes the sun, ambient light and lamps to the ink materials. The sun is sent only when it changed;
## lamps flicker and come and go with their scenes, so they are sent each frame while there are any.
func _light() -> void:
	var now: Array = [sun.rotation, sun.light_color, sun.light_energy, env.ambient_light_color, env.ambient_light_energy]
	if now != _sent_light:
		_sent_light = now
		Ink3D.set_light(sun, env.ambient_light_color, env.ambient_light_energy)
	var lamps: Array[OmniLight3D] = []
	for l in get_tree().get_nodes_in_group(LAMPS):
		if is_ancestor_of(l) and (l as OmniLight3D).is_visible_in_tree():
			lamps.append(l as OmniLight3D)
	if not lamps.is_empty() or _lamps_lit:
		Ink3D.set_lamps(lamps)
	_lamps_lit = not lamps.is_empty()


## The play-plane position of a node, without the stage's screen shake.
func plane_pos(ci: CanvasItem) -> Vector2:
	if ci is Node2D:
		return (ci as Node2D).global_position - shake
	if ci is Control:
		return (ci as Control).global_position - shake
	return Vector2.ZERO
