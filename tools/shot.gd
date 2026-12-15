extends SceneTree
## Screenshot helper for development (not part of the game): starts a chapter, jumps to a stage,
## optionally holds a direction and taps OK, waits, and saves PNG frames of the viewport.
## Run with a real renderer, for example under Xvfb:
##   xvfb-run -s "-screen 0 1920x1080x24" godot --rendering-driver opengl3 --fixed-fps 30 --path . \
##     -s res://tools/shot.gd -- ch=1 stage=1 at=3,8 out=/tmp/shot hold=ui_right mode=normal
## `at` lists the seconds of game time at which frames are saved (<out>-<seconds>.png).

var _args: Dictionary = {}
var _main: Node = null
var _frame: int = 0
var _times: Array[float] = []
var _taps: Array[float] = []
var _fps: float = 30.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else ""
	for t in str(_args.get("at", "2")).split(","):
		_times.append(float(t))
	if _args.has("tap"):
		for t in str(_args["tap"]).split(","):
			_taps.append(float(t))
	_main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(_main)


func _process(_delta: float) -> bool:
	_frame += 1
	var t: float = float(_frame) / _fps
	if _frame == 2:
		var rs: Node = root.get_node("RunState")
		rs.call("set_seed", int(_args.get("seed", "7")))
		var mode: int = (load("res://model/run-model.gd") as GDScript).call("mode_from_key", str(_args.get("mode", "normal")))
		rs.call("start_chapter", int(_args.get("ch", "1")), mode)
		var idx: int = int(_args.get("stage", "0"))
		if idx > 0:
			rs.call("_enter_stage", idx)
		if _args.has("hold"):
			Input.action_press(StringName(_args["hold"]))
	for tap in _taps:
		if absf(t - tap) < 0.5 / _fps:
			var host: Node = _find_host()
			if host != null and host.get("_stage") != null:
				(host.get("_stage") as Object).call("on_action_tap")
	for at in _times:
		if absf(t - at) < 0.5 / _fps:
			var img: Image = root.get_viewport().get_texture().get_image()
			var path: String = "%s-%s.png" % [str(_args.get("out", "/tmp/shot")), str(at)]
			img.save_png(path)
			print("saved ", path)
	if t > _times.max() + 0.1:
		return true
	return false


func _find_host() -> Node:
	var slot: Node = _main.get_node("ScreenSlot")
	for c in slot.get_children():
		if c.has_method("load_stage"):
			return c
	return null
