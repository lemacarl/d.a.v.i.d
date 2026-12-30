class_name Mirror3D
extends RefCounted
## One 3D stand-in for one 2D stage node. The base places a model standing on the ground at the
## node's play-plane position, shows it while the node is visible, blinks it while the node is
## see-through (hurt), and gives walking models a little bob and a turn toward where they walk.
## Subclasses build the model (`build`) and copy extra state (`update`).

var src: CanvasItem = null
var view: View3D = null
var node: Node3D = null
## The 2D node stops drawing (it still exists, stays `visible` and keeps every rule).
var hide_2d: bool = true
## Turn toward the direction of travel (models face +z).
var face_motion: bool = true
## Bob and swing arms while moving.
var walk_anim: bool = true
## Keep the on-screen size steady with depth (View3D.size_at). Off for models sized at build time.
var auto_scale: bool = true
## Heading used when nothing moved yet (0 = facing the camera).
var yaw: float = 0.0
var speed_px: float = 0.0
var _last: Vector2 = Vector2.INF
var _phase: float = 0.0
var _moving: bool = false
var _body: Node3D = null
## Limbs that swing while walking: [pivot, direction, reach] (see `rig`).
var _limbs: Array = []


func _init(source: CanvasItem, v: View3D) -> void:
	src = source
	view = v


## Builds the model and adds it to the view.
func attach() -> void:
	node = build()
	if node == null:
		node = Node3D.new()
	_body = node.get_node_or_null("Body") as Node3D
	view.add_child(node)
	rig()
	sync(0.0)


## Builds the model again: the 2D actor has changed clothes or become someone else.
func rebuild() -> void:
	var old: Node3D = node
	node = build()
	_body = node.get_node_or_null("Body") as Node3D
	view.add_child(node)
	if old != null:
		node.transform = old.transform
		old.queue_free()
	rig()


## Finds the legs and arms of the model, so they swing as it walks. Call again after changing `_body`.
func rig() -> void:
	_limbs.clear()
	if _body == null or not walk_anim:
		return
	for l in _body.find_children("Leg*", "Node3D", true, false):
		var first: bool = l.name.begins_with("LegL") or l.name.begins_with("LegA")
		_limbs.append([l, 1.0 if first else -1.0, 0.5])
	for l in _body.find_children("Arm*", "Node3D", true, false):
		_limbs.append([l, -1.0 if l.name == &"ArmL" else 1.0, 0.3])


## Override: the 3D model (root at the feet, facing +z).
func build() -> Node3D:
	return null


## Override: copies extra state each frame (after the base placed the model).
func update(_delta: float) -> void:
	pass


func release() -> void:
	if node != null and is_instance_valid(node):
		node.queue_free()
	node = null
	if hide_2d and is_instance_valid(src):
		src.visibility_layer = 1


## The play-plane point that stands for this node's feet.
func feet() -> Vector2:
	return view.plane_pos(src)


func sync(delta: float) -> void:
	if node == null:
		return
	var a: float = alpha()
	var shown: bool = src.is_visible_in_tree() and a > 0.02
	if shown and a < 0.6:
		# Hurt or fading: blink, which reads on a TV and needs no see-through materials.
		shown = fmod(view.clock, 0.2) < 0.13
	node.visible = shown
	var p: Vector2 = feet()
	node.position = view.ground(p)
	if auto_scale:
		node.scale = Vector3.ONE * view.size_at(p)
	if delta > 0.0 and _last.x != INF:
		var step: Vector2 = p - _last
		speed_px = lerpf(speed_px, step.length() / delta, minf(1.0, delta * 10.0))
		if face_motion and step.length_squared() > 0.25:
			var want: float = view.yaw_for(p, step)
			yaw = lerp_angle(yaw, want, minf(1.0, delta * 10.0))
	_last = p
	node.rotation.y = yaw
	if walk_anim and _body != null:
		var k: float = clampf(speed_px / 120.0, 0.0, 1.0)
		_phase += delta * (6.0 + 6.0 * k)
		_body.position.y = absf(cos(_phase)) * 0.04 * k
		if k > 0.01 or _moving:
			_moving = k > 0.01
			for l in _limbs:
				(l[0] as Node3D).rotation.x = sin(_phase) * float(l[1]) * float(l[2]) * k if _moving else 0.0
	update(delta)


## Effective see-through of the 2D node (its modulate and its parents', up to the stage).
func alpha() -> float:
	var a: float = src.modulate.a * src.self_modulate.a
	var n: Node = src.get_parent()
	while n != null and n != view.stage:
		if n is CanvasItem:
			a *= (n as CanvasItem).modulate.a
		n = n.get_parent()
	return a


## Scale for models sized in metres so they keep their on-screen size if a stage's camera is closer
## or farther than the standard field camera.
func k() -> float:
	return view.m_ref / 0.0102 * 1.8
