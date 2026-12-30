class_name UiFocus
extends RefCounted
## Shared focus behaviour: gold outline comes from the theme; this adds the subtle scale
## and enforces the 96 px minimum target height.

const SCALE_ON: float = 1.05
const TWEEN_SEC: float = 0.12
const MIN_HEIGHT: float = 96.0


static func bind(c: Control) -> void:
	c.custom_minimum_size.y = maxf(c.custom_minimum_size.y, MIN_HEIGHT)
	c.focus_entered.connect(_scale_to.bind(c, SCALE_ON))
	c.focus_exited.connect(_scale_to.bind(c, 1.0))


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
