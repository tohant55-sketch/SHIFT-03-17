extends "res://tests/event_test_base.gd"

func run(check: Callable) -> void:
	prepare(check)
	_main = MainScene.instantiate()
	add_child(_main)
	_bind_main()
	await _settle()
	var total := 0
	for child in _station.find_children("Door_*", "Door", true, false):
		var door := child as Door
		if door == null:
			continue
		var visual := door.get_node("Hinge/Leaf/LeafVisual") as Node3D
		check.call(absf(visual.global_position.y-door.global_position.y) < 0.001, "comfort: door bottom " + door.name)
		total += 1
	# Native script classes may not match the built-in type filter.
	if total == 0:
		for child in _station.find_children("Door_*", "Area3D", true, false):
			if child is Door:
				var visual := child.get_node("Hinge/Leaf/LeafVisual") as Node3D
				check.call(absf(visual.global_position.y-child.global_position.y) < 0.001, "comfort: door bottom " + child.name)
				total += 1
	check.call(total >= 5, "comfort: real doors tested")
	var settings := ShiftSettings.new()
	check.call(settings.values["vsync"] and ShiftSettings.LIMITS[settings.values["fps"]] == 60, "comfort: VSync and 60 FPS defaults")
	settings.values["fov"] = 89.0
	settings.values["mouse"] = 1.5
	settings.apply(_main, false)
	check.call(is_equal_approx(_player.get_camera().fov,89) and is_equal_approx(_player.mouse_sensitivity,1.5), "comfort: settings change camera")
	var menu := MainMenu.new()
	menu.settings = settings
	_main.add_child(menu)
	menu._options()
	check.call(menu._column.get_child_count() >= 10, "comfort: settings menu built")
	menu.free()
	ShiftSettings.new().apply(_main,false)
	Game.set_chapter("finale")
	var case_ui := _main.get_node("ArchiveCase") as ArchiveCase
	for id: String in ArchiveCase.NOTES:
		var obj := _find(id)
		check.call(obj != null, "comfort: physical clue " + id)
		if obj == null:
			continue
		var found := false
		for pos: Vector3 in _candidates(obj.global_position):
			await _aim(pos, obj.global_position)
			if _controller.get_current() == obj and _controller.try_interact():
				found = true
				break
		check.call(found and Game.has_flag("read:" + id), "comfort: readable via real ray " + id)
		if _inspect.is_open():
			_inspect.close_inspection()
	case_ui.show_journal()
	check.call(case_ui.is_open() and get_tree().paused and not _player.active, "comfort: journal pauses game")
	case_ui._close()
	check.call(not get_tree().paused and _player.active, "comfort: journal restores input")
	check.call(ArchiveCase.verify_code("4719") and not ArchiveCase.verify_code("0317"), "comfort: code validation")
	check.call(ArchiveCase.verify_sequence(["A","C","B"]) and not ArchiveCase.verify_sequence(["A","B","C"]), "comfort: sequence validation")
	var terminal := _find("archive_terminal")
	var entered := false
	for pos: Vector3 in _candidates(terminal.global_position):
		await _aim(pos, terminal.global_position)
		if _controller.get_current() == terminal and _controller.try_interact():
			entered = true
			break
	check.call(entered and case_ui.is_open() and not _inspect.is_open(), "comfort: real archive terminal opens modal")
	if not case_ui.is_open():
		case_ui._show_case()
	var edit := case_ui._column.get_child(1) as LineEdit
	var submit := case_ui._column.get_child(2) as Button
	edit.text = "4719"
	submit.pressed.emit()
	check.call(Game.has_flag("archive_cipher_solved"), "comfort: correct code submitted via UI")
	case_ui._select("A")
	case_ui._select("C")
	case_ui._select("B")
	check.call(Game.has_flag("archive_order_solved"), "comfort: ordered evidence unlocks finale")
	case_ui._decide()
	check.call(Game.state == Game.State.DECISION, "comfort: actual decision UI")
	case_ui._ending("leave")
	check.call(Game.last_ending == "leave" and Game.state == Game.State.ENDING, "comfort: actual ending")
	case_ui._close()
	_cleanup()
