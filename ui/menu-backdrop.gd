class_name MenuBackdrop
extends TextureRect
## The drawn evening scene behind the menus (a still picture, made by tools/draw-menu-backdrop.gd).
## `shade` darkens it so that text and cards stay easy to read.

const PICTURE: Texture2D = preload("res://ui/menu-backdrop.webp")


func _init(shade: float = 0.0) -> void:
	texture = PICTURE
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var k: float = 1.0 - shade
	modulate = Color(k, k, k)
