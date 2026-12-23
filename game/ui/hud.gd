class_name Hud
extends CanvasLayer
## Hud — базовый HUD метеостанции (W1.7): часы главы, заряд фонаря,
## текущая цель, строка инвентаря, строка управления.
## Состав — ROADMAP W1.7 и ARCHITECTURE §UI; подсказка взаимодействия
## остаётся за InteractionPrompt (W1.4), панель осмотра — InspectPanel.
##
## Пассивность: все Control с mouse_filter = MOUSE_FILTER_IGNORE, собственного
## ввода нет. Видимость — только Game.state == PLAYING (опрос в _process).
## Начальная синхронизация (решение пользователя): при создании HUD читает
## актуальные часы (Game.chapter), заряд (FlashlightSystem.charge), инвентарь
## (InventorySystem.get_items()) и цель (канон-таблица GDD §2.3); далее обновляется
## сигналами. Скрытый HUD продолжает обновлять данные.

const GameScript := preload("res://autoload/game.gd")
const FlashConfig := preload("res://systems/flashlight/flashlight_config.gd")
const InvConfig := preload("res://systems/inventory/inventory_config.gd")

## Канонические цели глав — точные цитаты GDD §2.3 (docs/W1-7-PLAN.md §4.1).
const OBJECTIVES := {
	"intro": "Необходимо проверить генератор, включить освещение, " \
		+ "изучить инструкции и подготовить оборудование.",
	"part1": "Игрок начинает получать странные радиосигналы.",
	"part2": "Игрок обнаруживает старые документы и фотографии сотрудников, " \
		+ "работавших на станции в 2016 году.",
	"part3": "Игрок должен самостоятельно восстановить питание и проверить " \
		+ "состояние генератора.",
	"finale": "Игрок должен решить, что делать с работающей радиосистемой.",
}

const CONTROLS_TEXT := "WASD · Shift · Ctrl/C · мышь · E — взаимодействие · " \
	+ "F — фонарь · J — журнал · Esc — пауза"

var show_minimap := true
var _mini: MiniMap
var _root: Control
var _clock_label: Label
var _objective_label: Label
var _charge_label: Label
var _charge_bar_bg: ColorRect
var _charge_bar_fill: ColorRect
var _inventory_label: Label
var _controls_label: Label
var _location_label: Label
var _objective_header: Label
var _fps_label: Label
var _reticle: ColorRect
var _objective_back: Panel
var _status_back: Panel
var _clock_back: Panel
var mode := 0
var show_fps := false
var show_reticle := false
var _tick := 0.0

var _clock: String = ""
var _chapter: String = ""
var _charge: float = FlashConfig.INITIAL_CHARGE
var _objective_override: String = ""
var _inventory_model: Dictionary = {}   # id -> count (без инвентаря в сцене)
var _visible: bool = false
var _vp_size: Vector2 = Vector2.ZERO

func _ready() -> void:
	layer = 2  # ниже InteractionPrompt (5) и InspectPanel (6)
	_build()
	_sync_initial()
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.chapter_changed.connect(_on_chapter)
		bus.flashlight_charge_changed.connect(_on_charge)
		bus.objective_changed.connect(_on_objective)
		bus.item_added.connect(_on_item_added)
		bus.item_used.connect(_on_item_used)
	_refresh()

## Начальная синхронизация: актуальное состояние без ожидания сигналов.
func _sync_initial() -> void:
	var game: Node = get_node_or_null("/root/Game")
	if game != null:
		_chapter = str(game.get("chapter"))
		_clock = GameScript.clock_for_chapter(_chapter)
	var fl: FlashlightSystem = _flashlight()
	if fl != null:
		_charge = fl.charge
	var inv: InventorySystem = _inventory()
	if inv != null:
		_read_inventory(inv)
	_objective_override = ""

## Инвентарь и фонарь ищутся по группам; тип приводится явно, чтобы обращения
## к их API были статически типизированы (Godot строже gdparse).
func _inventory() -> InventorySystem:
	return get_tree().get_first_node_in_group(
		"inventory_system") as InventorySystem

func _flashlight() -> FlashlightSystem:
	return get_tree().get_first_node_in_group(
		"flashlight_system") as FlashlightSystem

func _read_inventory(inv: InventorySystem) -> void:
	_inventory_model.clear()
	for entry: Dictionary in inv.get_items():
		_inventory_model[str(entry.get("id"))] = int(entry.get("count", 0))

func _build() -> void:
	_root = Control.new()
	_root.name = "HudRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_mini = MiniMap.new()
	_mini.player = get_parent().get_node_or_null("Player") as PlayerController
	_root.add_child(_mini)
	_objective_back = _panel()
	_status_back = _panel()
	_clock_back = _panel()
	_clock_label = _label("ClockLabel", Vector2.ZERO, 29)
	_clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_location_label = _label("Location",Vector2.ZERO,15)
	_location_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_objective_header = _label("ObjectiveHeader",Vector2.ZERO,13)
	_objective_header.text = "ЗАДАЧА"
	_objective_header.add_theme_color_override("font_color",Color(0.82,0.70,0.46))
	_objective_label = _label("ObjectiveLabel", Vector2.ZERO, 19)
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_charge_label = _label("ChargeLabel", Vector2.ZERO, 17)
	_charge_bar_bg = ColorRect.new()
	_charge_bar_bg.name = "ChargeBarBg"
	_charge_bar_bg.size = Vector2(188, 5)
	_charge_bar_bg.color = Color(0.20, 0.26, 0.26, 0.9)
	_charge_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_charge_bar_bg)
	_charge_bar_fill = ColorRect.new()
	_charge_bar_fill.name = "ChargeBarFill"
	_charge_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_charge_bar_fill)
	_inventory_label = _label("InventoryLabel", Vector2.ZERO, 14)
	_controls_label = _label("ControlsLabel", Vector2.ZERO, 14)
	_controls_label.text = "M  Карта     J  Журнал"
	_controls_label.add_theme_color_override("font_color",Color(0.73,0.79,0.78))
	_fps_label = _label("FPS",Vector2.ZERO,14)
	_reticle = ColorRect.new()
	_reticle.color = Color(0.88,0.93,0.91,0.55)
	_reticle.size = Vector2(3,3)
	_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_reticle)

func _panel() -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.019,0.033,0.037,0.72)
	box.border_color = Color(0.33,0.47,0.44,0.60)
	box.border_width_left = 2
	box.set_corner_radius_all(2)
	panel.add_theme_stylebox_override("panel",box)
	_root.add_child(panel)
	return panel

func _label(node_name: String, pos: Vector2, size: int) -> Label:
	var l := Label.new()
	l.name = node_name
	l.position = pos
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(l)
	return l

func _process(delta: float) -> void:
	var game: Node = get_node_or_null("/root/Game")
	var want: bool = game != null \
		and int(game.get("state")) == int(GameScript.State.PLAYING)
	if want != _visible:
		_visible = want
		_root.visible = want
	var vp := get_viewport()
	if vp != null and vp.get_visible_rect().size != _vp_size:
		_layout()
	_tick += delta
	if _tick >= 0.16:
		_tick = 0.0
		var player := get_parent().get_node_or_null("Player") as PlayerController
		if player != null:
			_location_label.text = ShiftGuide.room_name(player.global_position)
		_objective_label.text = ShiftGuide.goal() if _objective_override.is_empty() or _objective_override == str(OBJECTIVES.get(_chapter,"")) else _objective_override
		_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
		_apply_visibility()

func _apply_visibility() -> void:
	var full := mode == 0
	var any := mode < 2
	_objective_back.visible = full
	_objective_header.visible = full
	_objective_label.visible = full
	_clock_back.visible = any
	_clock_label.visible = any
	_location_label.visible = any
	_status_back.visible = any
	_charge_label.visible = any
	_charge_bar_bg.visible = any
	_charge_bar_fill.visible = any
	_inventory_label.visible = full
	_controls_label.visible = full
	_mini.visible = any and show_minimap and is_instance_valid(_mini.player) and _mini.player.active
	_fps_label.visible = show_fps
	_reticle.visible = show_reticle

# --- Сигналы ---

func _on_chapter(chapter_id: String, clock: String) -> void:
	_chapter = chapter_id
	_clock = clock
	# Новая глава возвращает каноническую цель (приоритет objective_changed — до
	# следующего события цели или смены главы).
	_objective_override = ""
	_refresh()

func _on_charge(percent: float) -> void:
	_charge = percent
	_refresh()

func _on_objective(text: String) -> void:
	_objective_override = text
	_refresh()

func _on_item_added(item_id: String, count: int) -> void:
	var inv: InventorySystem = _inventory()
	if inv != null:
		_read_inventory(inv)
	else:
		# Без системы в дереве модель строится по аргументам сигнала.
		_inventory_model[item_id] = count
	_refresh()

func _on_item_used(item_id: String) -> void:
	var inv: InventorySystem = _inventory()
	if inv != null:
		_read_inventory(inv)
	else:
		_inventory_model.erase(item_id)
	_refresh()

func _sync_inventory() -> void:
	var inv: InventorySystem = _inventory()
	if inv == null:
		return
	_read_inventory(inv)

# --- Отображение ---

func _refresh() -> void:
	if _clock_label == null:
		return
	_clock_label.text = _clock
	var low := _charge <= FlashConfig.LOW_CHARGE
	_charge_label.text = "Фонарь: %d%%" % int(roundf(_charge))
	_charge_label.add_theme_color_override("font_color",
		Color(0.95, 0.45, 0.35) if low else Color(0.85, 0.87, 0.90))
	_charge_bar_fill.color = Color(0.95, 0.45, 0.35) if low else Color(0.80, 0.82, 0.55)
	_charge_bar_fill.size = Vector2(188.0 * clampf(_charge, 0.0, 100.0) / 100.0, 5.0)
	_objective_label.text = ShiftGuide.goal() if _objective_override.is_empty() or _objective_override == str(OBJECTIVES.get(_chapter,"")) else _objective_override
	_inventory_label.text = _inventory_text()
	_layout()

## Раскладка по фактическому размеру окна: цель центрируется сверху,
## нижний блок (заряд + инвентарь) прижат к нижней кромке, а не к 720p.
func _layout() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var rect: Rect2 = vp.get_visible_rect()
	_vp_size = rect.size
	var w := minf(440.0,rect.size.x*0.49)
	_objective_back.position = Vector2(24,22)
	_objective_back.size = Vector2(w,91)
	_objective_header.position = Vector2(38,30)
	_objective_label.position = Vector2(38,52)
	_objective_label.size = Vector2(w-28,62)
	_clock_back.position = Vector2(rect.size.x-244,22)
	_clock_back.size = Vector2(220,79)
	_clock_label.position = Vector2(rect.size.x-232,26)
	_clock_label.size = Vector2(192,35)
	_location_label.position = Vector2(rect.size.x-232,63)
	_location_label.size = Vector2(192,30)
	_status_back.position = Vector2(24,rect.size.y-105)
	_status_back.size = Vector2(246,81)
	_charge_label.position = Vector2(37,rect.size.y-98)
	_charge_bar_bg.position = Vector2(37,rect.size.y-66)
	_charge_bar_fill.position = _charge_bar_bg.position
	_inventory_label.position = Vector2(37,rect.size.y-54)
	_controls_label.position = Vector2(rect.size.x-230,rect.size.y-35)
	_fps_label.position = Vector2(rect.size.x-100,110)
	_reticle.position = rect.size*0.5-Vector2(1.5,1.5)
	_apply_visibility()

func _inventory_text() -> String:
	if _inventory_model.is_empty():
		return "Карманы пусты"
	var parts: Array[String] = []
	for key: String in _inventory_model:
		parts.append("%s ×%d" % [_display_name(key), int(_inventory_model[key])])
	return "С собой: " + ", ".join(parts)

## Имя предмета: определение из системы инвентаря, иначе каталог InventoryConfig.
func _display_name(item_id: String) -> String:
	var inv: InventorySystem = _inventory()
	if inv != null:
		var def: InventoryItem = inv.get_definition(item_id)
		if def != null:
			return def.display_name
	var data: Dictionary = InvConfig.definition_for(item_id)
	return str(data.get("display_name", item_id))

# --- API для тестов и будущих систем ---

func get_clock_text() -> String:
	return _clock

func get_charge_percent() -> int:
	return int(roundf(_charge))

func is_charge_low() -> bool:
	return _charge <= FlashConfig.LOW_CHARGE

func get_objective_text() -> String:
	if _objective_override != "":
		return _objective_override
	var chapter := _chapter
	if chapter == "":
		var game: Node = get_node_or_null("/root/Game")
		if game != null:
			chapter = str(game.get("chapter"))
	var text: Variant = OBJECTIVES.get(chapter, "")
	return str(text)

func get_inventory_text() -> String:
	return _inventory_text()

func is_hud_visible() -> bool:
	return _visible
