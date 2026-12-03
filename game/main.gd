extends Node
## Main — точка входа SHIFT 03:17.
## W1.3: единая локация метеостанции вместо песочницы.
## W1.4: система взаимодействия (луч из камеры, подсказка, E, осмотр предметов).
## W1.5: фонарь (SpotLight3D, заряд, батареи) на креплении камеры.
## Автоload EventBus / Game / InputDefaults сохранены без изменений.

const PlayerScene := preload("res://player/player_controller.tscn")
const StationScene := preload("res://world/station.tscn")
const PromptScript := preload("res://ui/interaction_prompt.gd")
const InspectScript := preload("res://ui/inspect_panel.gd")
const FlashlightScript := preload("res://systems/flashlight/flashlight_system.gd")
const InventoryScript := preload("res://systems/inventory/inventory_system.gd")

var _station: Station
var _player: PlayerController
var _interaction: InteractionController
var _flashlight: FlashlightSystem
var _inventory: InventorySystem
var _inspect: CanvasLayer
var _hint_label: Label
var _clock: String = "23:00"
var _last_hint: String = ""

func _ready() -> void:
	var game := get_node_or_null("/root/Game")
	if game:
		game.start_new_game()
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.chapter_changed.connect(_on_chapter_changed)
	_load_station()
	_spawn_player()
	_setup_inventory()
	_setup_interaction()
	_setup_flashlight()
	_build_ui()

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
	_player.stance_changed.connect(_on_stance_changed)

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

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hint_label = Label.new()
	_hint_label.position = Vector2(28, 24)
	_hint_label.add_theme_font_size_override("font_size", 17)
	_hint_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_hint_label.add_theme_constant_override("outline_size", 4)
	layer.add_child(_hint_label)
	var prompt := PromptScript.new()
	prompt.name = "InteractionPrompt"
	add_child(prompt)
	_inspect = InspectScript.new()
	_inspect.name = "InspectPanel"
	add_child(_inspect)
	_inspect.bind(_player, _interaction)
	_refresh_hint()

func _refresh_hint() -> void:
	if _hint_label == null:
		return
	var zone := "?"
	if _station and _player:
		zone = _station.get_zone_at(_player.global_position)
	var stance := "присед" if (_player and _player.crouching) else "стоя"
	var text := "SHIFT 03:17 — метеостанция (W1.4)\n" \
		+ "Глава: intro · %s · зона: %s · %s\n" % [_clock, zone, stance] \
		+ "WASD · Shift · Ctrl/C · мышь · E — взаимодействие · F — фонарь · Esc — курсор"
	if text != _last_hint:
		_last_hint = text
		_hint_label.text = text

func _process(_delta: float) -> void:
	_refresh_hint()

func _on_chapter_changed(_chapter_id: String, clock: String) -> void:
	_clock = clock
	_refresh_hint()

func _on_stance_changed(_is_crouching: bool) -> void:
	_refresh_hint()

func _unhandled_input(event: InputEvent) -> void:
	# Esc освобождает курсор (меню паузы — W4.4); при открытом осмотре
	# клавишу обрабатывает InspectPanel и до сюда событие не доходит.
	if event.is_action_pressed("pause") and _player:
		_player.set_active(not _player.active)
	elif event is InputEventMouseButton and _player and not _player.active:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_player.set_active(true)
