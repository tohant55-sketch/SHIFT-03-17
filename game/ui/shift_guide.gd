class_name ShiftGuide
extends RefCounted

## Every objective is paired with its actual interaction node.
static func step() -> Array:
	match Game.chapter:
		"intro":
			if not Game.has_flag("examined:doc_duty_board"): return ["duty_board","Коридор · изучите график дежурств [E]"]
			return ["genset_plate","Генераторная · осмотрите табличку АД-30 [E]"]
		"part1":
			return ["radio_receiver","Радиорубка · смените частоту [T] у приёмника" if RadioSystem.is_on() else "Радиорубка · подойдите к радио и включите его [R]"]
		"part2":
			if not Game.has_flag("examined:doc_logbook"): return ["logbook","Радиорубка · прочитайте журнал на столе"]
			if not Game.has_flag("examined:doc_photo"): return ["crew_photo","Жилой блок · осмотрите фото на столе"]
			if not Game.has_flag("examined:doc_locker_note"): return ["locker_note","Жилой блок · прочтите записку на шкафу"]
			return ["crew_photo","Жилой блок · проверьте подписи на фото"]
		"part3":
			if not Game.has_flag("blackout_part3"): return ["","Дослушайте передачу в 03:17"]
			var tree := Engine.get_main_loop() as SceneTree
			var inv := tree.get_first_node_in_group("inventory_system") as InventorySystem
			var ready := inv != null and inv.has_item("spare_fuse")
			for node in tree.get_nodes_in_group("interactables"):
				if node is ServicePanel and node.is_open(): ready = true
			if not ready: return ["pickup_spare_fuse","Мастерская · возьмите предохранитель с верстака"]
			return ["switchboard_panel","Генераторная · откройте верхнюю панель щита [E]"]
		"finale":
			if not Game.has_flag("archive_cipher_solved"):
				if not Game.has_flag("read:archive_cipher"): return ["archive_cipher","Архив · найдите таблицу шифра на полке"]
				if not Game.has_flag("read:case_signal"): return ["case_signal","Радиорубка · прочтите перехват у окна"]
				if not Game.has_flag("read:case_tower"): return ["case_tower","У вышки · найдите журнал наружного поста"]
				return ["archive_terminal","Архив · расшифруйте цифры по журналу [J] и откройте шкаф"]
			if not Game.has_flag("archive_order_solved"):
				for letter in ["a","b","c"]:
					if not Game.has_flag("read:archive_tape_"+letter): return ["archive_tape_"+letter,"Архив · прослушайте катушку "+letter.to_upper()]
				return ["archive_terminal","Архив · расставьте записи по времени у шкафа"]
			if not Game.has_flag("weather_report_sent"):
				for id: String in WeatherPost.POSITIONS:
					if not Game.has_flag("read:"+id): return [id,"Снимите показания · "+WeatherPost.READINGS[id][0]+" · "+WeatherPost.READINGS[id][1]]
				return ["weather_terminal","Радиорубка · введите показания из журнала [J]"]
			if not Game.has_flag("weather_anomaly_seen"): return ["weather_terminal","Радиорубка · откройте сводку и сверьте даты"]
			if Game.has_flag("explore_history"):
				if not Game.has_flag("read:archive_manifest"): return ["archive_manifest","Архив · изучите список сотрудников"]
				if not Game.has_flag("read:case_letter"): return ["case_letter","Жилой блок · найдите письмо"]
			return ["archive_terminal","Архив · вернитесь к шкафу для последнего решения"]
	return ["",""]

static func goal() -> String:
	return step()[1]

static func target(player: PlayerController) -> Node3D:
	var id: String = step()[0]
	if not id.is_empty():
		for node in player.get_tree().get_nodes_in_group("interactables"):
			if node is Interactable and node.interactable_id == id and player.get_parent().is_ancestor_of(node): return node
	return null

static func room_name(p: Vector3) -> String:
	for id: String in StationLayout.ROOMS:
		if StationLayout.room_rect(id).has_point(Vector2(p.x,p.z)):
			return {"radio":"Радиорубка","archive":"Архив","generator":"Генераторная","corridor":"Коридор","living":"Жилой блок","vestibule":"Тамбур","workshop":"Мастерская"}[id]
	return "Территория станции"
