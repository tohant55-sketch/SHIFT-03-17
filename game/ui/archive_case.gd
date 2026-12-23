class_name ArchiveCase
extends CanvasLayer
## Финальная часть расследования. Два задания и три итоговых решения.
const CODE := "4719"
const ORDER := ["A", "C", "B"]
const NOTES := {
	"archive_manifest": ["Список сотрудников", "Список на 17.02.2016: Волкова, Громов, Соколов.\n\nПодписи только трёх сотрудников. Однако на обороте четыре отметки о выдаче ключей. Четвёртая не имеет имени.\n\nСоколов: «Ключ не выдавал. Кто его вернул?»"],
	"case_letter": ["Неотправленное письмо", "Волкова, 16 февраля.\n\nНа прошлой неделе часы в спальной остановились на 03:17. Громов снял батарейку, но утром они снова шли. Я нашла в журнале свою подпись под записью следующего дня.\n\nЕсли это письмо найдут, пусть сравнят список дежурных с фотографией."],
	"case_signal": ["Перехват", "Принято на резервной частоте 121.3.

8 — 2 — [помеха] — [помеха].

«Продолжение сигнала записано на наружном посту у вышки. На приборе оставили номер отчёта. Если в эфире слышен собственный голос, не подтверждать приём».

Волкова, 17.02.2016."],
	"case_tower": ["Наружный пост", "Сигнал продолжался даже после отключения передатчика.

Последние цифры: 6 — 4.

Температура: −18, давление: 1014.

На полях: «Громов не мог стоять у вышки. Я только что разговаривала с ним по рации из жилого блока»."] ,
	"archive_cipher": ["Таблица соответствия", "Служебный шифр передачи 2016 года.\n\nПервые две цифры записаны в радиорубке. Последние две — в журнале наружного поста у вышки.\n\n8 → 4    2 → 7    6 → 1    4 → 9\n\n«Не путайте номер передачи с временем на часах».\nГромов"],
	"archive_tape_a": ["Катушка A · начало", "00:30. Волкова: «Ветер утих. Давление не меняется. Громов, проверь резервный канал».\n\nГромов: «Слышу повтор нашего утреннего разговора. Но запись ещё не сделана».\n\nНа футляре пометка: «до отключения генератора»."],
	"archive_tape_b": ["Катушка B · последняя запись", "04:00. На записи слышны три удара по входной двери.\n\nНеизвестный: «Максим, открой. Мы закончили смену».\n\nВолкова: «Если он снова выйдет на связь, не отвечайте».\n\nДальше — тишина."],
	"archive_tape_c": ["Катушка C · авария", "03:17. Громов: «Свет погас. На всех трёх частотах один и тот же голос».\n\nВолкова: «Выключи передатчик».\n\nГромов: «Он говорит моими словами раньше меня».\n\nПод записью приписка: «удалось восстановить питание»."],
}
var _main: Node
var _panel: Control
var _column: VBoxContainer
var _selection: Array[String] = []
var _paused_by_us := false

func bind(main: Node) -> void:
	_main = main
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 40
	EventBus.interaction_performed.connect(_on_interaction)

func _on_interaction(id: String, _action: String) -> void:
	if Game.state != Game.State.PLAYING:
		return
	if WeatherPost.READINGS.has(id):
		Game.set_flag("read:" + id)
		return
	if id == "weather_terminal":
		_main.get_node("InspectPanel").close_inspection()
		_show_weather()
		return
	if NOTES.has(id):
		Game.set_flag("read:" + id)
		return
	if id == "archive_terminal" and Game.chapter == "finale":
		_main.get_node("InspectPanel").close_inspection()
		_show_case()

func _shell(title: String, subtitle: String) -> void:
	if _panel != null:
		remove_child(_panel)
		_panel.queue_free()
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)
	var shade := ColorRect.new()
	shade.color = Color(0.018,0.026,0.031,0.95)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(shade)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top","left","right","bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	_panel.add_child(margin)
	var outer := VBoxContainer.new()
	margin.add_child(outer)
	_label(outer, title, 36)
	_label(outer, subtitle, 19)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	_column = VBoxContainer.new()
	_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_column.add_theme_constant_override("separation", 13)
	scroll.add_child(_column)
	if not _paused_by_us:
		_paused_by_us = true
		_main.get_node("Player").set_active(false)
		get_tree().paused = true

func _label(parent: Control, content: String, px: int) -> Label:
	var l := Label.new()
	l.text = content
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", px)
	parent.add_child(l)
	return l

func _button(caption: String, callback: Callable, disabled := false) -> void:
	var b := Button.new()
	b.text = caption
	b.custom_minimum_size = Vector2(280, 46)
	b.disabled = disabled
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(callback)
	_column.add_child(b)

func _show_case(message := "") -> void:
	_shell("Архив • дело № 17", "04:00   /   восстановите последние минуты смены")
	if not Game.has_flag("archive_cipher_solved"):
		_label(_column, "Шкаф закрыт. Введите четыре цифры служебного кода.", 20)
		var entry := LineEdit.new()
		entry.placeholder_text = "Код шкафа"
		entry.max_length = 4
		entry.custom_minimum_size = Vector2(250,46)
		entry.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_column.add_child(entry)
		_button("Проверить код", func():
			if not Game.has_flag("read:case_signal") or not Game.has_flag("read:case_tower") or not Game.has_flag("read:archive_cipher"):
				_show_case("Сначала соберите три части шифра: перехват в радиорубке, журнал у вышки и таблицу в архиве.")
			elif verify_code(entry.text):
				Game.set_flag("archive_cipher_solved")
				EventBus.puzzle_solved.emit("radio_cipher")
				_show_case("Замок открыт.")
			else:
				_show_case("Код неверный. Таблица соответствия находится в архиве."))
	elif not Game.has_flag("archive_order_solved"):
		_label(_column, "Соедините записи в порядке событий. Сначала найдите все три катушки.", 20)
		_label(_column, "Последовательность: " + " → ".join(_selection), 24)
		for letter: String in ["A","B","C"]:
			_button("Катушка " + letter, _select.bind(letter), not Game.has_flag("read:archive_tape_" + letter.to_lower()) or _selection.has(letter))
		_button("Начать заново", func(): _selection.clear(); _show_case())
	else:
		_label(_column, "В записи слышен ваш голос. Документы подтверждают, что в 2016 году на станции работали трое. Четвёртый голос появился до аварии. Сегодня запись изменилась: она заканчивается вашим именем.", 20)
		if Game.has_flag("weather_report_sent") and Game.has_flag("weather_anomaly_seen"):
			_button("Перейти к финальному решению", _decide)
		else:
			_label(_column, "В записи обнаружен скрытый отчёт. Вернитесь к метеотерминалу в радиорубке, соберите показания трёх постов и восстановите сводку. Без неё невозможно отличить сегодняшний сигнал от записи 2016 года.", 20)
	if message != "":
		_label(_column, message, 17)
	_button("Вернуться к расследованию", _close)

func _select(letter: String) -> void:
	_selection.append(letter)
	if _selection.size() < 3:
		_show_case()
	elif verify_sequence(_selection):
		Game.set_flag("archive_order_solved")
		EventBus.puzzle_solved.emit("archive_order")
		_show_case("Последняя запись восстановлена.")
		var film := _main.get_node_or_null("NightFilm") as NightFilm
		if film: film.play("archive",Callable())
	else:
		_selection.clear()
		_show_case("Порядок неверный. Сравните время на катушках.")

static func verify_code(value: String) -> bool:
	return value.strip_edges() == CODE

static func verify_sequence(items: Array) -> bool:
	return items == ORDER


func _show_weather(message := "") -> void:
	_shell("МЕТЕОСТАНЦИЯ №17", "Локальный терминал • Сводка наблюдений")
	if Game.has_flag("weather_report_sent"):
		_label(_column, "Сводка сохранена. Дата: 17.02.2026. Оператор: Максим Соколов.", 24)
		if Game.chapter in ["part3","finale"]:
			Game.set_flag("weather_anomaly_seen")
			_label(_column, "ОБНАРУЖЕН ДУБЛИКАТ — 17.02.2016, 03:17. Совпадение всех трёх показаний. В старом отчёте поле оператора пустое, а контрольная сумма совпадает с сегодняшней. Станция не предсказывает погоду. Она воспроизводит смену.", 20)
		else:
			_label(_column, "Сводка записана в локальный журнал. Канал передачи ожидает подтверждения. Следующая проверка — при восстановлении связи.", 20)
		if Game.has_flag("archive_order_solved"):
			_label(_column, "Вы восстановили последний разговор. Возвращайтесь к архивному шкафу, чтобы принять решение.", 19)
	else:
		_label(_column, "Осмотрите три прибора на улице. Введите фактические показания; они сохраняются в журнале (J).", 20)
		var selectors: Array[OptionButton] = []
		for id: String in WeatherPost.READINGS:
			var reading: Array = WeatherPost.READINGS[id]
			_label(_column, reading[0] + " · " + reading[1] + (" ✓" if Game.has_flag("read:" + id) else " · не проверен"), 19)
			var option := OptionButton.new()
			option.custom_minimum_size = Vector2(280, 42)
			option.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			option.add_item("Выберите значение")
			for value: String in reading[4]:
				option.add_item(value)
			_column.add_child(option)
			selectors.append(option)
		_button("Сохранить сводку", func():
			var selected: Array = []
			for option: OptionButton in selectors:
				selected.append(option.get_item_text(option.selected))
			if not WeatherPost.collected():
				_show_weather("Не все приборы проверены. Местоположение указано в журнале.")
			elif not WeatherPost.validate(selected):
				_show_weather("Контрольная проверка не пройдена. Сверьте показания с журналом.")
			else:
				Game.set_flag("weather_report_sent")
				EventBus.puzzle_solved.emit("weather_report")
				_show_weather("Отчёт принят."))
	if message != "":
		_label(_column, message, 18)
	_button("Выйти из терминала", _close)

func _secret_available() -> bool:
	return Game.all_key_documents_found() and Game.has_flag("read:archive_manifest") and Game.has_flag("read:case_letter")

func _decide() -> void:
	if not Game.has_flag("weather_report_sent") or not Game.has_flag("weather_anomaly_seen"):
		_show_case("Сначала восстановите метеосводку на компьютере радиорубки.")
		return
	Game.key_documents_total = NarrativeDB.get_key_documents_total()
	if _main.get_node_or_null("NightFilm"):
		ShiftRecord.save(_main)
	Game.enter_decision()
	_shell("Последняя передача", "Радио ждёт ответа. За дверью — шаги.")
	_label(_column,"Ключевое решение. Ваш ответ определит концовку этой смены. До подтверждения можно вернуться за уликами.",19)
	_button("Отключить передатчик и уйти", _confirm.bind("leave"))
	_button("Ответить голосу", _confirm.bind("answer"))
	_button("Остаться и восстановить историю", _confirm.bind("stay"), not _secret_available())
	if not _secret_available():
		_label(_column, "Для восстановления полной истории найдите список сотрудников в архиве и письмо в жилом блоке.", 17)
	_button("Продолжить расследование", _explore)

func _explore() -> void:
	Game.state = Game.State.PLAYING
	if not _secret_available(): Game.set_flag("explore_history")
	_close()

func _confirm(choice: String) -> void:
	var caption := {"leave":"Отключить передатчик и уйти","answer":"Ответить голосу","stay":"Остаться и восстановить историю"}
	_shell("Подтвердить решение?",caption[choice])
	_label(_column,"Смена завершится сразу после подтверждения.",20)
	_button("Назад к вариантам",_decide)
	_button("Подтвердить и завершить смену",_ending.bind(choice))

func _ending(choice: String) -> void:
	if choice == "stay" and not _secret_available():
		return
	var result := Game.resolve_decision(choice)
	if result == "":
		return
	var film := _main.get_node_or_null("NightFilm") as NightFilm
	if film:
		ShiftRecord.unlock(result)
		film.play(result,_epilogue.bind(result))
	else:
		_epilogue(result)

func _epilogue(result: String) -> void:
	var epilogues := {
		"leave": ["Уход", "Вы обесточили станцию и вышли на рассвете. Через десять лет в журнале обнаружат вашу запись. Последняя строка написана не вашим почерком."],
		"answer": ["Ответ", "Вы произнесли своё имя. Из динамика донеслось: «Смена принята». Часы снова показывают 23:00."],
		"0317": ["03:17", "Вы сопоставили документы и записи. Четвёртым голосом была сама станция, научившаяся повторять чужие смены. Вы оставили ей тишину. Впервые часы пошли дальше."],
	}
	var ending: Array = epilogues[result]
	_shell(ending[0], ending[1])
	if _main.get_node_or_null("NightFilm"):
		_label(_column, "Открыто концовок  ·  %d / 3" % ShiftRecord.endings().size(),18)
		_button("Смотреть ещё раз",func(): _main._replay(result))
	_button("В главное меню", func():
		get_tree().paused = false
		get_tree().reload_current_scene())
	_button("Выйти", func(): get_tree().quit())

func show_journal() -> void:
	_shell("Журнал наблюдений", "Найденные документы и записи текущей смены")
	if Game.chapter == "finale":
		_label(_column, "Архив открыт. Найдите служебный шифр, перехват радиорубки, журнал у вышки и три катушки. Сопоставьте улики у архивного шкафа.", 20)
	_label(_column, "Метеосводка: " + ("восстановлена" if Game.has_flag("weather_report_sent") else "соберите показания трёх постов, отправьте отчёт на терминале радиорубки."), 19)
	for id: String in WeatherPost.READINGS:
		var reading: Array = WeatherPost.READINGS[id]
		_label(_column, reading[0] + " · " + reading[1] + " — " + (reading[2] if Game.has_flag("read:" + id) else "нет данных"), 17)
	if Game.has_flag("weather_anomaly_seen"):
		_label(_column, "Аномалия: три показания 2026 года в точности повторяют сводку 2016 года, зафиксированную в 03:17. Дубликат найден на метеотерминале.", 18)
	var found := 0
	for item: NarrativeItem in NarrativeDB.get_documents():
		if Game.has_flag("examined:" + item.id):
			_label(_column, item.title, 22)
			_label(_column, item.text, 17)
			found += 1
	for id: String in NOTES:
		if Game.has_flag("read:" + id):
			_label(_column, NOTES[id][0], 22)
			_label(_column, NOTES[id][1], 17)
			found += 1
	if found == 0:
		_label(_column, "Пока нет записей. Осматривайте документы клавишей E.", 18)
	_button("Закрыть журнал", _close)

func is_open() -> bool:
	return _panel != null

func _close() -> void:
	if _panel != null:
		remove_child(_panel)
		_panel.queue_free()
		_panel = null
	get_tree().paused = false
	_paused_by_us = false
	_main.get_node("Player").set_active(true)

func _input(event: InputEvent) -> void:
	if not visible: return
	if is_open() and Game.state == Game.State.DECISION and event.is_action_pressed("pause"):
		_explore()
		get_viewport().set_input_as_handled()
		return
	if is_open() and Game.state == Game.State.PLAYING and (event.is_action_pressed("pause") or event.is_action_pressed("journal")):
		_close()
		get_viewport().set_input_as_handled()
