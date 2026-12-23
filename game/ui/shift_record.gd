class_name ShiftRecord
extends RefCounted
## One progress slot with fallback. Only primitives and inventory IDs are stored.
const SLOT := "user://night_v1.json"
const HISTORY := "user://endings.cfg"

static func read_slot(path := SLOT) -> Dictionary:
	for file_name: String in [path,path+".bak"]:
		if not FileAccess.file_exists(file_name): continue
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file_name))
		if not data is Dictionary or data.get("format") != 1: continue
		var valid := true
		for k in ["game","quests","radio","power","inventory","flash","enemy","world","spoken"]:
			if not data.get(k) is Dictionary: valid = false
		if valid and data.game.get("chapter") in Game.CHAPTER_ORDER and data.game.get("state") == Game.State.PLAYING:
			return data
	return {}

static func save(main: Node,path := SLOT) -> bool:
	if Game.state != Game.State.PLAYING: return false
	var power := main.find_child("PuzzlePower",true,false) as PuzzlePower
	var spoken := main.get_node_or_null("CharacterVoice") as CharacterVoice
	var world := {}
	for item in main.get_tree().get_nodes_in_group("interactables"):
		if not main.is_ancestor_of(item): continue
		var id: String = item.interactable_id
		if item is Door: world[id] = item.get_state_name()
		elif item is ItemPickup or item is BatteryPickup: world[id] = item.is_taken()
		elif item is ServicePanel: world[id] = item.is_open()
		elif item is SwitchInteractable: world[id] = item.is_on
	var p: Vector3 = main._player.global_position
	var data := {"format":1,"game":Game.get_state(),"quests":QuestSystem.get_state(),
		"radio":RadioSystem.get_state(),"power":power.get_state(),"inventory":main._inventory.get_state(),
		"flash":main._flashlight.get_state(),"enemy":main._enemy.get_state(),"world":world,
		"spoken":spoken._played if spoken else {},"pos":[p.x,p.y,p.z],"yaw":main._player.rotation.y}
	var f := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f: return false
	f.store_string(JSON.stringify(data))
	f.flush()
	var ok := f.get_error() == OK
	f.close()
	if not ok or read_slot(path+".tmp").is_empty(): return false
	var dir := DirAccess.open("user://")
	if FileAccess.file_exists(path) and dir.rename(path,path+".bak") != OK: return false
	return dir.rename(path+".tmp",path) == OK

static func restore(main: Node,data: Dictionary) -> void:
	Game.set_state(data.game)
	main._inventory.set_state(data.inventory)
	main._flashlight.set_state(data.flash)
	QuestSystem.set_state(data.quests)
	RadioSystem.enable_drama()
	RadioSystem.set_state(data.radio)
	for item in main.get_tree().get_nodes_in_group("interactables"):
		if not main.is_ancestor_of(item) or not data.world.has(item.interactable_id): continue
		var state: Variant = data.world[item.interactable_id]
		if item is Door:
			if state == "locked": item.lock()
			else:
				item.unlock()
				item.set_open_immediate(state == "open")
		elif (item is ItemPickup or item is BatteryPickup) and state:
			item._taken = true
			item.enabled = false
			item.hide()
		elif item is ServicePanel and state: item._perform(main._player)
		elif item is SwitchInteractable:
			item.is_on = state
			item._apply()
	var power := main.find_child("PuzzlePower",true,false) as PuzzlePower
	power.set_state(data.power)
	power.get_parent()._sync_lights()
	main._events.resync_after_restore()
	main._enemy.set_state(data.enemy)
	main._enemy.resync_after_restore()
	var voice := main.get_node_or_null("CharacterVoice") as CharacterVoice
	if voice: voice._played = data.spoken
	var pos: Array = data.get("pos",[])
	if pos.size() == 3:
		main._player.global_position = Vector3(pos[0],pos[1],pos[2])
		main._player.rotation.y = float(data.get("yaw",0))
	main._hud._sync_initial()
	main._hud._refresh()

static func endings() -> Dictionary:
	var cfg := ConfigFile.new()
	cfg.load(HISTORY)
	return cfg.get_value("shift","seen",{})

static func unlock(id: String) -> void:
	var seen := endings()
	seen[id] = true
	var cfg := ConfigFile.new()
	cfg.set_value("shift","seen",seen)
	cfg.save(HISTORY)
