extends Node
## Run as standalone test in an isolated user-data directory (test saves & gallery).
var checks := 0
var failures := 0

func verify(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ",what)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_environment("SHIFT_TEST_PROFILE") != "isolated" or FileAccess.file_exists(ShiftRecord.SLOT) or FileAccess.file_exists(ShiftRecord.HISTORY):
		get_tree().quit(2)
		return
	OS.set_environment("SHIFT_MENU_FORCE","1")
	var main: Node = load("res://main.tscn").instantiate()
	add_child(main)
	var film: NightFilm = main._film
	var fx: Array = main._menu._root.get_children().filter(func(node): return node is MenuSnow)
	verify(fx.size() == 1,"menu snow")
	main._on_menu_start()
	verify(film.playing and get_tree().paused and not main._player.active,"intro blocks input")
	await get_tree().process_frame
	for frame in range(500):
		if film._elapsed >= 0.6: break
		await get_tree().process_frame
	verify(film.speech.playing and film.camera.current,"live opening voice and camera")
	film.finish()
	verify(not get_tree().paused and main._player.active and main._player.get_camera().current,"camera restored")
	var mini: MiniMap = main._hud._mini
	main._hud._apply_visibility()
	mini._process(0.3)
	verify(mini.visible and mini.target != null and mini.target.interactable_id == "duty_board","initial objective pin")
	var key_lights := []
	for lamp in get_tree().get_nodes_in_group("station_lamps"):
		if lamp.shadow_enabled: key_lights.append(lamp)
	verify(key_lights.size()==3,"fixed shadow lights in headless mode")
	for id: String in film.scenes:
		for line: Dictionary in film.scenes[id]:
			var audio := load("res://assets/cinema/"+line.clip+".ogg") as AudioStream
			verify(audio != null and audio.get_length() > 0.6 and NightFilm.SHOTS.has(line.shot),line.clip)
	for chapter: String in ["outage","archive"]:
		film.play(chapter,Callable())
		film.finish()
		verify(main._player.active and not get_tree().paused,chapter)
	Game.set_chapter("finale")
	for flag in ["weather_report_sent","weather_anomaly_seen","archive_order_solved","archive_cipher_solved","read:case_letter","read:archive_manifest"]:
		Game.set_flag(flag)
	for doc in ["doc_locker_note","doc_logbook","doc_photo"]: Game.register_key_document(doc)
	main._case._show_case()
	for letter in ["A","C","B"]: main._case._select(letter)
	verify(film.playing and not main._case.visible,"archive scene before decision")
	film.finish()
	verify(main._case.visible and get_tree().paused,"return to archive panel")
	main._case._close()
	var door: Door
	for obj in get_tree().get_nodes_in_group("interactables"):
		if obj is Door and obj.interactable_id == "d_archive": door = obj
		if obj is ItemPickup and obj.interactable_id == "pickup_spare_fuse": obj._perform(main._player)
	door.set_open_immediate(true)
	verify(ShiftRecord.save(main),"write record")
	var record := ShiftRecord.read_slot()
	verify(not record.is_empty(),"load record")
	door.close()
	Game.story_flags.clear()
	main._inventory.set_state({})
	ShiftRecord.restore(main,record)
	verify(door.is_open() and Game.has_flag("read:case_letter") and main._inventory.has_item("spare_fuse"),"restore world and inventory")
	for choice: String in ["leave","answer","stay"]:
		Game.state = Game.State.PLAYING
		main._case._decide()
		verify(main._case._secret_available(),"secret requirements")
		main._case._confirm(choice)
		verify(Game.state == Game.State.DECISION and not film.playing,"choice requires confirmation")
		main._case._ending(choice)
		verify(film.playing and Game.last_ending == ("0317" if choice=="stay" else choice),"final choice "+choice)
		for index in range(film._lines.size()):
			film.speech.stop()
			film._elapsed = film._duration
			film._process(0.1)
		verify(not film.playing and get_tree().paused and main._case.is_open(),"ending screen "+choice)
		main._case._close()
	verify(ShiftRecord.endings().size()==3,"all endings unlocked")
	await get_tree().create_timer(0.25,true,false,true).timeout
	main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.35,true,false,true).timeout
	var resumed: Node = load("res://main.tscn").instantiate()
	add_child(resumed)
	resumed._menu._start_or_confirm()
	verify(resumed._menu._page == "restart","new game confirmation")
	resumed._menu._home()
	resumed._menu._gallery()
	resumed._menu.replay_requested.emit("0317")
	verify(resumed._film.playing and not resumed._menu.visible,"gallery replay")
	resumed._film.finish()
	verify(resumed._menu.visible and get_tree().paused,"return to gallery")
	resumed._menu._home()
	resumed._menu.resume_requested.emit()
	verify(resumed._player.active and not get_tree().paused and Game.chapter == "finale" and Game.state == Game.State.PLAYING,"resume before decision")
	verify(resumed._case._secret_available() and resumed._inventory.has_item("spare_fuse"),"fresh scene retains all clues")
	await get_tree().create_timer(0.25,true,false,true).timeout
	resumed.queue_free()
	await get_tree().process_frame
	await get_tree().create_timer(0.35,true,false,true).timeout
	print("FINALE_CHECKS ",checks," FAILED ",failures)
	get_tree().quit(0 if failures==0 else 1)
