extends RefCounted
## DevTools stage picker (debug builds only): chapter select gains a jump button and opens every
## chapter; the picker lists every stage; choosing one starts its chapter on that stage.


func run(t: TestRunner) -> void:
	_off_by_default_in_tests(t)
	_chapter_select_with_tools(t)
	_picker_jumps_to_stage(t)
	DevTools.enabled = false
	RunState.end_run()


func _off_by_default_in_tests(t: TestRunner) -> void:
	t.falsy(DevTools.enabled, "the runner turns dev tools off")
	var before: int = SaveData.model.chapters_unlocked
	SaveData.model.chapters_unlocked = 1
	var cs: Control = (load("res://screens/chapter-select/chapter-select.tscn") as PackedScene).instantiate() as Control
	t.root.add_child(cs)
	t.eq(_count_jump(cs), 0, "no jump button without dev tools")
	t.truthy(((cs.get("_cards") as Array)[1] as Button).disabled, "chapter 2 stays locked without dev tools")
	cs.free()
	SaveData.model.chapters_unlocked = before


func _chapter_select_with_tools(t: TestRunner) -> void:
	DevTools.enabled = true
	var before: int = SaveData.model.chapters_unlocked
	SaveData.model.chapters_unlocked = 1
	var cs: Control = (load("res://screens/chapter-select/chapter-select.tscn") as PackedScene).instantiate() as Control
	t.root.add_child(cs)
	t.eq(_count_jump(cs), 1, "dev tools add the jump button")
	for c in (cs.get("_cards") as Array):
		t.falsy((c as Button).disabled, "dev tools open every chapter with data")
	cs.free()
	SaveData.model.chapters_unlocked = before
	DevTools.enabled = false


func _picker_jumps_to_stage(t: TestRunner) -> void:
	DevTools.enabled = true
	var main: Node = (load("res://main.tscn") as PackedScene).instantiate()
	t.root.add_child(main)
	main.call("_show_chapter_select")
	main.call("_show_stage_select")
	t.eq(main.get("_screen"), 6, "the picker screen is up")
	var picker: Control = main.get("_current") as Control
	var buttons: Array = []
	_collect_buttons(picker, buttons)
	var total: int = 0
	for n in range(1, 5):
		total += StageDef.load_chapter(n).size()
	t.eq(buttons.size(), total, "one button per stage in every chapter")
	t.eq(picker.get_viewport().gui_get_focus_owner(), buttons[0], "the first stage has focus")
	main.call("_handle_back")
	t.eq(main.get("_screen"), 2, "Back from the picker returns to the chapter select")
	main.call("_show_stage_select")
	picker = main.get("_current") as Control
	buttons.clear()
	_collect_buttons(picker, buttons)
	for b in buttons:
		if (b as Button).get_meta(&"stage_id") == &"2-6-goliath":
			(b as Button).pressed.emit()
			break
	t.eq(main.get("_screen"), 3, "choosing a stage opens the stage host")
	t.eq(RunState.model.chapter, 2, "the chosen stage's chapter is running")
	t.eq(RunState.current_stage.id, &"2-6-goliath", "play starts on the chosen stage")
	main.free()
	RunState.end_run()
	DevTools.enabled = false


func _count_jump(n: Node) -> int:
	var c: int = 0
	if n is Button and (n as Button).text.begins_with("Jump to a stage"):
		c += 1
	for ch in n.get_children():
		c += _count_jump(ch)
	return c


func _collect_buttons(n: Node, out: Array) -> void:
	if n is Button and (n as Button).has_meta(&"stage_id"):
		out.append(n)
	for ch in n.get_children():
		_collect_buttons(ch, out)
