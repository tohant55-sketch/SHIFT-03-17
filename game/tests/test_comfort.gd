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
	var map := _main.get_node("StationMap") as StationMap
	map.open()
	check.call(map.is_open() and get_tree().paused and not _player.active,"director: map opens and pauses")
	map._mode(true)
	check.call(map._plan.outside and map._yard.disabled,"director: actual map area switch")
	map.close()
	check.call(not get_tree().paused and _player.active,"director: map closes and restores movement")
	check.call(ShiftGuide.goal().contains("график"),"director: contextual intro objective")
	var speech := CharacterVoice.new()
	_main.add_child(speech)
	speech.setup(_player)
	check.call(speech.next_line() == "arrival","director: arrival line eligible")
	speech._played["arrival"] = true
	check.call(speech.next_line().is_empty(),"director: arrival line never repeats")
	for line: Dictionary in speech._lines:
		var spoken := load(str(line["audio"])) as AudioStream
		check.call(spoken != null and spoken.get_length() > 0.2,"director: playable speech " + str(line["id"]))
	speech.free()
	var mats := StationMaterials.new()
	for material: String in ["wall_tile","floor_metal","linen","fabric"]:
		var pbr := mats.get_mat(material)
		check.call(pbr.albedo_texture != null and pbr.normal_texture != null and pbr.roughness_texture != null,"director: PBR " + material)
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
	check.call(Game.state == Game.State.PLAYING, "weather: missing report blocks final decision")
	case_ui._close()
	for id: String in WeatherPost.READINGS:
		var obj := _find(id)
		check.call(obj != null, "weather: physical post " + id)
		if obj == null:
			continue
		var found := false
		for pos: Vector3 in _candidates(obj.global_position):
			await _aim(pos, obj.global_position)
			if _controller.get_current() == obj and _controller.try_interact():
				found = true
				break
		check.call(found and Game.has_flag("read:" + id), "weather: real ray reads " + id)
		if _inspect.is_open():
			_inspect.close_inspection()
	var terminal_weather := _find("weather_terminal")
	var entered_weather := false
	for pos: Vector3 in _candidates(terminal_weather.global_position):
		await _aim(pos,terminal_weather.global_position)
		if _controller.get_current() == terminal_weather and _controller.try_interact():
			entered_weather = true
			break
	check.call(entered_weather and case_ui.is_open(), "weather: computer opens report")
	if not case_ui.is_open():
		case_ui._show_weather()
	check.call(WeatherPost.collected() and not WeatherPost.validate(["wrong"]), "weather: inputs verified")
	var fields: Array[OptionButton] = []
	var submit_weather: Button
	for control in case_ui._column.get_children():
		if control is OptionButton:
			fields.append(control)
		elif control is Button and control.text == "Сохранить сводку":
			submit_weather = control
	check.call(fields.size() == 3 and submit_weather != null, "weather: three UI inputs")
	for field in fields:
		field.selected = 2
	submit_weather.pressed.emit()
	check.call(Game.has_flag("weather_report_sent") and Game.has_flag("weather_anomaly_seen"), "weather: correct UI report submitted and duplicate read")
	case_ui._close()
	var snow := _station.get_node("Exterior/SnowTerrain/SnowSurface") as MeshInstance3D
	var normals: PackedVector3Array = snow.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	check.call(normals[0].y > 0.9, "weather: snow front face points upwards")
	var vertices: PackedVector3Array = snow.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var indoors := 0
	for i in range(0,vertices.size(),3):
		var center := (vertices[i]+vertices[i+1]+vertices[i+2])/3.0
		if SnowTerrain.BUILDING.has_point(Vector2(center.x,center.z)):
			indoors += 1
	check.call(indoors == 0, "immersion: no snow triangles inside station")
	var held := HeldItems.new()
	_main.add_child(held)
	var flash := get_tree().get_first_node_in_group("flashlight_system") as FlashlightSystem
	held.setup(_player,flash)
	check.call(held._torch.visible and not held._book.visible,"immersion: held flashlight instantiated")
	held._select(2)
	check.call(held._book.visible and not held._torch.visible,"immersion: notebook switch")
	held.free()
	RadioSystem.enable_drama()
	check.call(RadioSystem.has_message("drama_dispatch") and RadioSystem.has_message("drama_restore"),"immersion: extra narrative loaded")
	for id: String in ["r_part3_maxim","drama_dispatch","drama_intercept","drama_door","drama_restore","drama_duplicate","archive_tape_a","archive_tape_b","archive_tape_c"]:
		var voice := load("res://assets/audio/voice/" + id + ".ogg") as AudioStream
		check.call(voice != null and voice.get_length() > 0.1, "immersion: playable Russian voice " + id)
	RadioSystem.reset_for_new_playthrough()
	var trees := _station.get_node("Exterior/WinterForest/ForestTrees") as MultiMeshInstance3D
	check.call(trees.multimesh.instance_count >= 30, "weather: forest uses real instanced trees")
	case_ui._show_case()
	case_ui._decide()
	check.call(Game.state == Game.State.DECISION, "comfort: actual decision UI")
	case_ui._ending("leave")
	check.call(Game.last_ending == "leave" and Game.state == Game.State.ENDING, "comfort: actual ending")
	case_ui._close()
	_cleanup()
