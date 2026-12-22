class_name ShiftGuide
extends RefCounted
## Concise actionable goals, derived from actual story state (no quest progression here).
static func goal() -> String:
	match Game.chapter:
		"intro":
			if not Game.has_flag("examined:doc_duty_board"):
				return "Изучить график дежурств в коридоре"
			return "Осмотреть табличку на генераторе"
		"part1":
			return "Включить радио и сменить частоту"
		"part2":
			var missing: Array[String] = []
			if not Game.has_flag("examined:doc_photo"): missing.append("фотографию")
			if not Game.has_flag("examined:doc_locker_note"): missing.append("записку")
			if not Game.has_flag("examined:doc_logbook"): missing.append("журнал")
			return "Найти " + ", ".join(missing) if not missing.is_empty() else "Изучить найденные материалы"
		"part3":
			return "Восстановить питание в генераторной" if Game.has_flag("blackout_part3") else "Дослушать передачу по радио"
		"finale":
			if not Game.has_flag("archive_cipher_solved"): return "Найти части шифра и открыть шкаф архива"
			if not Game.has_flag("archive_order_solved"): return "Восстановить последовательность записей"
			if not Game.has_flag("weather_report_sent"): return "Снять показания трёх постов и отправить сводку"
			if not Game.has_flag("weather_anomaly_seen"): return "Сверить сводку на терминале радиорубки"
			return "Вернуться к архивному терминалу"
	return ""

static func room_name(p: Vector3) -> String:
	for id: String in StationLayout.ROOMS:
		if StationLayout.room_rect(id).has_point(Vector2(p.x,p.z)):
			return {"radio":"Радиорубка","archive":"Архив","generator":"Генераторная","corridor":"Коридор","living":"Жилой блок","vestibule":"Тамбур","workshop":"Мастерская"}[id]
	return "Территория станции"
