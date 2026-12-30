class_name UiFocus
extends RefCounted
## Shared focus behaviour: the parchment box comes from the theme; this adds the subtle scale, dark words
## on the parchment and the menu sounds, and enforces the 96 px minimum target height.

const SCALE_ON: float = 1.05
const TWEEN_SEC: float = 0.12
const MIN_HEIGHT: float = 96.0
const INK: Color = Color(0.2, 0.11, 0.07)
const RUST: Color = Color(0.55, 0.2, 0.1)
const MOVES: Array[StringName] = [&"ui_left", &"ui_right", &"ui_up", &"ui_down"]


static func bind(c: Control) -> void:
	c.custom_minimum_size.y = maxf(c.custom_minimum_size.y, MIN_HEIGHT)
	c.focus_entered.connect(_scale_to.bind(c, SCALE_ON))
	c.focus_exited.connect(_scale_to.bind(c, 1.0))
	c.focus_entered.connect(_darken.bind(c, true))
	c.focus_exited.connect(_darken.bind(c, false))
	if c is BaseButton:
		(c as BaseButton).pressed.connect(Audio.play_menu.bind(&"menu-ok"))


## Dark words while the box is parchment. Ticks only while an arrow is down, so not when OK opens a screen.
static func _darken(c: Control, on: bool) -> void:
	if on and MOVES.any(func(m: StringName) -> bool: return Input.is_action_pressed(m)):
		Audio.play_menu(&"menu-move")
	for key in [&"font_pressed_color", &"font_hover_color", &"font_hover_pressed_color"]:
		_tint(c, key, INK, on)
	for l in c.find_children("*", "Label", true, false):
		_tint(l as Control, &"font_color", RUST if (l as Label).theme_type_variation == &"CardText" else INK, on)


static func _tint(c: Control, key: StringName, color: Color, on: bool) -> void:
	if on:
		c.add_theme_color_override(key, color)
	else:
		c.remove_theme_color_override(key)


static func _scale_to(c: Control, s: float) -> void:
	if not c.is_inside_tree():
		return
	if c.has_meta(&"focus_tween"):
		var old: Variant = c.get_meta(&"focus_tween")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	c.pivot_offset = c.size * 0.5
	var tw: Tween = c.create_tween()
	tw.tween_property(c, "scale", Vector2(s, s), TWEEN_SEC)
	c.set_meta(&"focus_tween", tw)


## LEFT and RIGHT walk along these controls in order and stay put at the ends, instead of jumping to
## another row. The controls must already be in the tree.
static func stop_at_ends(row: Array) -> void:
	if row.is_empty():
		return
	var first: Control = row[0]
	var last: Control = row[row.size() - 1]
	first.focus_neighbor_left = first.get_path_to(first)
	last.focus_neighbor_right = last.get_path_to(last)
	for i in range(1, row.size()):
		var a: Control = row[i - 1]
		var b: Control = row[i]
		a.focus_neighbor_right = a.get_path_to(b)
		b.focus_neighbor_left = b.get_path_to(a)


## The same for every line of a grid.
static func stop_at_grid_ends(grid: GridContainer) -> void:
	var keys: Array = grid.get_children()
	for i in range(0, keys.size(), grid.columns):
		stop_at_ends(keys.slice(i, i + grid.columns))
