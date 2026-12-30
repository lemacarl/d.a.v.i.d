class_name Hud
extends HBoxContainer
## Hearts, stones and followers. Listens to RunState; shows icons and numbers only.

var _hearts: Array[IconShape] = []
var _hearts_row: HBoxContainer
var _stones_label: Label
var _followers_label: Label
var _stones_box: Control
var _followers_box: Control
var _loaves_label: Label
var _loaves_box: Control
var _time_label: Label
var _time_box: Control
var _food_label: Label
var _food_box: Control
## Hearts shown the last time the row was updated (-1 before the first update): a rise pulses the new hearts.
var _last_hearts: int = -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 64)
	_hearts_row = HBoxContainer.new()
	_hearts_row.add_theme_constant_override("separation", 8)
	add_child(_hearts_row)
	_stones_label = _counter(IconShape.Kind.STONE)
	_stones_box = _stones_label.get_parent() as Control
	_followers_label = _counter(IconShape.Kind.FOLLOWER)
	_followers_box = _followers_label.get_parent() as Control
	_loaves_label = _counter(IconShape.Kind.LOAF)
	_loaves_box = _loaves_label.get_parent() as Control
	_loaves_box.visible = false
	_time_label = _counter(IconShape.Kind.CLOCK)
	_time_box = _time_label.get_parent() as Control
	_time_box.visible = false
	_food_label = _counter(IconShape.Kind.FOOD)
	_food_box = _food_label.get_parent() as Control
	_food_box.visible = false
	RunState.hearts_changed.connect(_on_hearts)
	RunState.stones_changed.connect(_on_stones)
	RunState.followers_changed.connect(_on_followers)
	_on_hearts(RunState.model.hearts, RunState.model.hearts_max)
	_on_stones(RunState.model.stones)
	_on_followers(RunState.model.followers)


func _counter(kind: IconShape.Kind) -> Label:
	var box: HBoxContainer = HBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(IconShape.new(kind, 56.0))
	var label: Label = Label.new()
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Readable on pale sand too.
	label.add_theme_constant_override("outline_size", 14)
	label.add_theme_color_override("font_outline_color", Color(0.1, 0.08, 0.1))
	box.add_child(label)
	add_child(box)
	return label


func _on_hearts(hearts: int, hearts_max: int) -> void:
	while _hearts.size() < hearts_max:
		var h: IconShape = IconShape.new(IconShape.Kind.HEART, 56.0)
		_hearts.append(h)
		_hearts_row.add_child(h)
	while _hearts.size() > hearts_max:
		_hearts.pop_back().queue_free()
	for i in _hearts.size():
		_hearts[i].filled = i < hearts
	# Hearts gained (Mercy, Still Waters, food): a short pop on each new heart. No words.
	if _last_hearts >= 0 and hearts > _last_hearts:
		for i in range(_last_hearts, mini(hearts, _hearts.size())):
			_pulse(_hearts[i])
	_last_hearts = hearts


func _pulse(icon: Control) -> void:
	if not icon.is_inside_tree():
		return
	icon.pivot_offset = icon.custom_minimum_size * 0.5
	if icon.has_meta(&"pulse_tween"):
		var old: Variant = icon.get_meta(&"pulse_tween")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
		icon.scale = Vector2.ONE
	var tw: Tween = icon.create_tween()
	icon.set_meta(&"pulse_tween", tw)
	tw.tween_property(icon, "scale", Vector2(1.5, 1.5), 0.15)
	tw.tween_property(icon, "scale", Vector2.ONE, 0.35)


func _on_stones(n: int) -> void:
	_stones_label.text = str(n)
	# Counters appear only once there is something to count (Chapter 1 has neither).
	_stones_box.visible = n > 0


func _on_followers(n: int) -> void:
	_followers_label.text = str(n)
	_followers_box.visible = n > 0


## Stage-local counters: &"loaves" (delivery, camp meals), &"time" (seconds left) and &"food" (food applied at
## the stage start). A value below 0 hides it.
func set_counter(kind: StringName, value: int) -> void:
	if kind == &"loaves":
		_loaves_label.text = str(value)
		_loaves_box.visible = value >= 0
	elif kind == &"time":
		_time_label.text = "%d:%02d" % [floori(value / 60.0), value % 60]
		_time_box.visible = value >= 0
	elif kind == &"food":
		_food_label.text = str(value)
		_food_box.visible = value >= 0
