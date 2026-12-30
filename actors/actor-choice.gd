class_name ActorChoice
extends Node2D
## A question with two answers, drawn over the field (3.6 the robe, 3.8 the spear): left or right picks one,
## OK takes it. Nothing is picked at first unless the stage says so, and an arrow that is still held down
## from walking picks nothing. The stage freezes while it is open and decides what the answers do.

const BOX: Vector2 = Vector2(560, 104)
const GAP: float = 40.0
const GOLD: Color = Color(1.0, 0.85, 0.3)
const INK: Color = Color(0.08, 0.06, 0.08, 0.88)

var is_open: bool = false
## -1 nothing yet, 0 the left answer, 1 the right one.
var selected: int = -1
var _armed: bool = false
var _pulse: float = 0.0
var _hint: Label = null
var _labels: Array[Label] = []


func _init() -> void:
	z_index = 8
	visible = false
	for i in 2:
		_labels.append(_label(_box(i), 40))
	_hint = _label(Rect2(-640, -BOX.y * 0.5 - 66, 1280, 56), 34)
	_hint.add_theme_color_override(&"font_color", GOLD)


func _label(r: Rect2, size: int) -> Label:
	var l: Label = Label.new()
	l.theme = load(SafeArea.THEME_PATH) as Theme
	l.position = r.position
	l.size = r.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_outline_color", Color.BLACK)
	l.add_theme_constant_override(&"outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


static func _box(i: int) -> Rect2:
	return Rect2(Vector2(-BOX.x - GAP * 0.5 if i == 0 else GAP * 0.5, -BOX.y * 0.5), BOX)


func ask(hint: String, left: String, right: String, first: int = -1) -> void:
	_hint.text = hint
	_labels[0].text = left
	_labels[1].text = right
	selected = first
	_armed = false
	_pulse = 0.0
	is_open = true
	visible = true
	queue_redraw()


func close() -> void:
	is_open = false
	visible = false


## The D-pad, once per frame: a fresh press to a side picks that answer.
func steer(x: float) -> void:
	if absf(x) < 0.4:
		_armed = true
	elif _armed:
		_armed = false
		selected = 0 if x < 0.0 else 1
		queue_redraw()


## OK with nothing picked: both boxes blink.
func nudge() -> void:
	_pulse = 1.0


func _process(delta: float) -> void:
	if _pulse > 0.0:
		_pulse = maxf(0.0, _pulse - delta * 2.0)
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-640, -BOX.y * 0.5 - 70, 1280, BOX.y + 96), Color(0.05, 0.04, 0.06, 0.55))
	for i in 2:
		var r: Rect2 = _box(i)
		var on: bool = i == selected
		draw_rect(r, Color(0.36, 0.26, 0.08, 0.95) if on else INK)
		draw_rect(r, GOLD if on else Color(1, 0.95, 0.8, 0.45 + 0.55 * _pulse), false, 8.0 if on else 4.0)
