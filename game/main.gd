extends Node
## Main — точка входа SHIFT 03:17.
## W1.3: единая локация метеостанции вместо песочницы.
## W1.4: система взаимодействия (луч из камеры, подсказка, E, осмотр предметов).
## W1.5: фонарь (SpotLight3D, заряд, батареи) на креплении камеры.
## W3.1: сцен-локальный EventSystem (сюжетные вехи GDD §2.3) и режим
## экспортной проверки данных STORY_PROBE.
## W3.2: сцен-локальный EnemyDirector (проявления «Неизвестного», GDD §6) и режим
## экспортной проверки данных ENEMY_PROBE.
## Автоload EventBus / Game / InputDefaults сохранены без изменений;
## порядок autoload не меняется (EventSystem — не autoload).

const PlayerScene := preload("res://player/player_controller.tscn")
const StationScene := preload("res://world/station.tscn")
const PromptScript := preload("res://ui/interaction_prompt.gd")
const InspectScript := preload("res://ui/inspect_panel.gd")
const SubtitleScript := preload("res://ui/subtitle_label.gd")
const FlashlightScript := preload("res://systems/flashlight/flashlight_system.gd")
const InventoryScript := preload("res://systems/inventory/inventory_system.gd")
const EventScript := preload("res://systems/events/event_system.gd")
const EnemyScript := preload("res://enemy/enemy_director.gd")

var _station: Station
var _player: PlayerController
var _interaction: InteractionController
var _flashlight: FlashlightSystem
var _inventory: InventorySystem
var _inspect: CanvasLayer
var _hud: Hud
var _events: EventSystem
var _enemy: EnemyDirector
var _menu: MainMenu = null
var _settings := ShiftSettings.new()
var _started := false
var _case: ArchiveCase
var _map: StationMap
var _film: NightFilm
var _pending_scene := ""
var _save_pending := false

func _ready() -> void:
	if _run_story_probe():
		return
	if _run_enemy_probe():
		return
	var game := get_node_or_null("/root/Game")
	if game:
		game.start_new_game()
	var radio := get_node_or_null("/root/RadioSystem")
	if radio and radio.has_method("reset_for_new_playthrough"):
		# F16 (W3.1): состояние приёмника не должно переживать новую игру —
		# иначе во втором прохождении нет ни авто-включения, ни реплики 03:17.
		radio.call("reset_for_new_playthrough")
	_load_station()
	_spawn_player()
	_setup_inventory()
	_setup_interaction()
	_setup_flashlight()
	_setup_events()
	_setup_enemy()
	_build_ui()
	# V6: главное меню — только в обычном запуске (main.tscn корневая сцена).
	# Тесты и capture-сцены вкладывают main в свой узел и меню не получают.
	if get_parent() == get_tree().root or OS.get_environment("SHIFT_MENU_FORCE") == "1":
		var ambience := StationAudio.new()
		add_child(ambience)
		ambience.setup(_station, _player)
		var thoughts := CharacterVoice.new()
		thoughts.name = "CharacterVoice"
		add_child(thoughts)
		thoughts.setup(_player)
		RadioSystem.enable_drama()
		var held := HeldItems.new()
		held.name = "HeldItems"
		add_child(held)
		held.setup(_player, _flashlight)
		_settings.read()
		_settings.apply(self)
		_film = NightFilm.new()
		_film.name = "NightFilm"
		add_child(_film)
		_film.setup(_player,_settings)
		EventBus.story_flag_set.connect(_flag_changed)
		EventBus.request_autosave.connect(func(_reason: String): _save_pending = true)
		EventBus.interaction_performed.connect(func(_id: String,_verb: String): _save_pending = true)
		_open_menu()

func _flag_changed(flag: String,value: bool) -> void:
	if not value or not _started: return
	if flag == "blackout_part3": _pending_scene = "outage"
	_save_pending = true

func _process(_delta: float) -> void:
	if not _started or _film == null or _film.playing or not _player.active or Game.state != Game.State.PLAYING: return
	if _pending_scene != "" and not RadioSystem.is_playing():
		var id := _pending_scene
		_pending_scene = ""
		_film.play(id,Callable())
		return
	if _save_pending and not RadioSystem.is_playing():
		_save_pending = not ShiftRecord.save(self)
		if _save_pending:
			_save_pending = false
			EventBus.subtitle_requested.emit("","Не удалось записать контрольную точку.",3.0)

func _resume_slot() -> void:
	var data := ShiftRecord.read_slot()
	if data.is_empty(): return
	ShiftRecord.restore(self,data)
	_started = true
	_on_menu_start()

func _replay(id: String) -> void:
	if not _film.playing: _film.play(id,Callable())

func _open_menu() -> void:
	_player.set_active(false)
	_menu = MainMenu.new()
	_menu.settings = _settings
	_menu.in_game = _started
	_menu.name = "MainMenu"
	add_child(_menu)
	_menu.start_requested.connect(_on_menu_start)
	_menu.resume_requested.connect(_resume_slot)
	_menu.replay_requested.connect(_replay)
	_menu.quit_requested.connect(func() -> void: get_tree().quit())
	if _hud != null:
		_hud.visible = false
	# Сюжетные часы и директор не тикают, пока игрок в меню
	# (capture-съемка меню идёт без паузы: SHIFT_NO_PAUSE=1).
	if OS.get_environment("SHIFT_NO_PAUSE") == "":
		get_tree().paused = true

func _on_menu_start() -> void:
	var first := not _started
	_started = true
	get_tree().paused = false
	if _hud != null:
		_hud.visible = true
	if _menu != null:
		_menu.hide()
		_menu.queue_free()
		_menu = null
	_player.set_active(true)
	if first and _film != null:
		_film.play("intro",Callable())

func _load_station() -> void:
	_station = StationScene.instantiate()
	_station.name = "Station"
	add_child(_station)

func _spawn_player() -> void:
	_player = PlayerScene.instantiate()
	_player.name = "Player"
	_player.position = _station.get_zone_spawn("corridor")
	add_child(_player)
	_player.set_active(true)
	# V1: автоэкспозиция камеры — глаз привыкает к темноте станции.
	var cam := _player.get_camera()
	if cam != null and cam.attributes == null:
		var ca := CameraAttributesPractical.new()
		ca.auto_exposure_enabled = false
		ca.exposure_multiplier = 0.82
		cam.attributes = ca

func _setup_inventory() -> void:
	_inventory = InventoryScript.new()
	_inventory.name = "Inventory"
	add_child(_inventory)

func _setup_interaction() -> void:
	_interaction = InteractionController.new()
	_interaction.name = "InteractionController"
	add_child(_interaction)
	_interaction.setup(_player)
	# Мост W1.4 -> W1.6: гейт required_item_id и расходование через инвентарь.
	_interaction.set_item_provider(Callable(_inventory, "has_item"))
	_interaction.set_item_consumer(Callable(_inventory, "consume_item"))

func _setup_flashlight() -> void:
	_flashlight = FlashlightScript.new()
	_flashlight.name = "Flashlight"
	_player.get_flashlight_mount().add_child(_flashlight)
	_flashlight.setup(_player)

## W3.1: EventSystem создаётся после игровых систем и до UI — к этому моменту
## существуют Station, Player, Inventory и InteractionController, то есть все
## источники наблюдаемых событий. Узел сцен-локальный: порядок autoload в
## project.godot не меняется. Начальную синхронизацию EventSystem выполняет сам
## (chapter_changed("intro") он не получает: start_new_game() уже отработал).
func _setup_events() -> void:
	_events = EventScript.new()
	_events.name = "EventSystem"
	add_child(_events)


## W3.2: EnemyDirector создаётся после EventSystem и до UI — к этому моменту
## существуют Station, Player и все источники наблюдаемых сигналов. Узел
## сцен-локальный: новый autoload НЕ добавляется (docs/ARCHITECTURE.md §3,
## docs/W3-2-PLAN.md §1.3, решение D-1). Порядок восстановления сохранения:
## … → EventSystem → EnemyDirector.resync_after_restore() (§8.3).
func _setup_enemy() -> void:
	_enemy = EnemyScript.new()
	_enemy.name = "EnemyDirector"
	add_child(_enemy)
	_enemy.setup(_player)
	if _enemy.has_method("reset_for_new_playthrough"):
		# Симметрия с RadioSystem (F16): состояние проявлений не должно переживать
		# новую игру. Main пересоздаётся на каждую партию, поэтому вызов —
		# страховка, а не необходимость (§8.2).
		_enemy.call("reset_for_new_playthrough")

## STORY_PROBE (W3.1, docs/W3-1-PLAN.md §12.3): проверка production-данных в
## собранном PCK. Режим не входит в обычную игру: станция, игрок и UI не
## создаются, процесс завершается штатным get_tree().quit(code).
## Аргументы после "--": --story-probe --story-probe-token=<token>
## --story-probe-out=<путь>. Маркер "STORY_PROBE {json}" печатается в stdout,
## пишется в user://story_probe.txt и в путь из --story-probe-out (stdout у
## Windows-release EXE с export_console_wrapper=0 не гарантирован).
func _run_story_probe() -> bool:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		args = OS.get_cmdline_args()
	if not args.has("--story-probe"):
		return false
	var token := _arg_value(args, "--story-probe-token=")
	var out_path := _arg_value(args, "--story-probe-out=")
	var probe: EventSystem = EventScript.new()
	probe.name = "EventSystemProbe"
	add_child(probe)
	var report: Dictionary = probe.get_probe_report()
	report["probe"] = "story"
	report["token"] = token
	var payload := JSON.stringify(report)
	print("STORY_PROBE " + payload)
	_write_probe(payload, "user://story_probe.txt")
	if out_path != "":
		_write_probe(payload, out_path)
	get_tree().quit(0 if bool(report.get("ok", false)) else 1)
	return true

## ENEMY_PROBE (W3.2, docs/W3-2-PLAN.md §12.2): проверка production-данных
## противника в собранном PCK. Режим не входит в обычную игру: станция, игрок и
## UI не создаются, процесс завершается штатным get_tree().quit(code).
## Аргументы после "--": --enemy-probe --enemy-probe-token=<token>
## --enemy-probe-out=<путь>. Маркер "ENEMY_PROBE {json}" печатается в stdout,
## пишется в user://enemy_probe.txt и в путь из --enemy-probe-out.
func _run_enemy_probe() -> bool:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		args = OS.get_cmdline_args()
	if not args.has("--enemy-probe"):
		return false
	var token := _arg_value(args, "--enemy-probe-token=")
	var out_path := _arg_value(args, "--enemy-probe-out=")
	var probe: EnemyDirector = EnemyScript.new()
	probe.name = "EnemyDirectorProbe"
	add_child(probe)
	var report: Dictionary = probe.get_probe_report()
	report["probe"] = "enemy"
	report["token"] = token
	var payload := JSON.stringify(report)
	print("ENEMY_PROBE " + payload)
	_write_probe(payload, "user://enemy_probe.txt")
	if out_path != "":
		_write_probe(payload, out_path)
	get_tree().quit(0 if bool(report.get("ok", false)) else 1)
	return true


static func _write_probe(payload: String, path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("STORY_PROBE: не удалось записать '%s'" % path)
		return
	f.store_string(payload)
	f.close()

static func _arg_value(args: PackedStringArray, prefix: String) -> String:
	for arg: String in args:
		if arg.begins_with(prefix):
			return arg.substr(prefix.length())
	return ""

func _build_ui() -> void:
	# HUD (W1.7) создаётся до prompt/inspect: layer 2 ниже их 5 и 6.
	_hud = Hud.new()
	_hud.name = "Hud"
	add_child(_hud)
	# Субтитры радио (W1.8): layer 3 — выше HUD, ниже prompt/inspect.
	var subs := SubtitleScript.new()
	subs.name = "Subtitles"
	add_child(subs)
	var prompt := PromptScript.new()
	prompt.name = "InteractionPrompt"
	add_child(prompt)
	_inspect = InspectScript.new()
	_inspect.name = "InspectPanel"
	add_child(_inspect)
	_inspect.bind(_player, _interaction)
	_case = ArchiveCase.new()
	_case.name = "ArchiveCase"
	add_child(_case)
	_case.bind(self)
	_map = StationMap.new()
	_map.name = "StationMap"
	add_child(_map)
	_map.bind(_player)

func _unhandled_input(event: InputEvent) -> void:
	if not _player or not _player.active or _menu != null or _inspect.is_open() or _case.is_open() or _map.is_open():
		return
	if event.is_action_pressed("station_map") and Game.state == Game.State.PLAYING:
		_map.open()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("journal") and Game.state == Game.State.PLAYING:
		_case.show_journal()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause") and Game.state == Game.State.PLAYING:
		_open_menu()
		get_viewport().set_input_as_handled()
