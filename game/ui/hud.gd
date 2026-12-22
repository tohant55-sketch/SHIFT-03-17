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

var _root: Control
var _clock_label: Label
var _objective_label: Label
var _charge_label: Label
var _charge_bar_bg: ColorRect
var _charge_bar_fill: ColorRect
var _inventory_label: Label
var _controls_label: Label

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
	_clock_label = _label("ClockLabel", Vector2(28, 20), 26)
	_objective_label = _label("ObjectiveLabel", Vector2(0, 26), 17)
	_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_charge_label = _label("ChargeLabel", Vector2(28, 600), 17)
	_charge_bar_bg = ColorRect.new()
	_charge_bar_bg.name = "ChargeBarBg"
	_charge_bar_bg.position = Vector2(28, 630)
	_charge_bar_bg.size = Vector2(220, 10)
	_charge_bar_bg.color = Color(0.12, 0.13, 0.15, 0.85)
	_charge_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_charge_bar_bg)
	_charge_bar_fill = ColorRect.new()
	_charge_bar_fill.name = "ChargeBarFill"
	_charge_bar_fill.position = Vector2(28, 630)
	_charge_bar_fill.size = Vector2(220, 10)
	_charge_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_charge_bar_fill)
	_inventory_label = _label("InventoryLabel", Vector2(28, 652), 15)
	_controls_label = _label("ControlsLabel", Vector2(28, 52), 14)
	_controls_label.text = CONTROLS_TEXT
	_controls_label.modulate = Color(1, 1, 1, 0.75)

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

func _process(_delta: float) -> void:
	var game: Node = get_node_or_null("/root/Game")
	var want: bool = game != null \
		and int(game.get("state")) == int(GameScript.State.PLAYING)
	if want != _visible:
		_visible = want
		_root.visible = want
	var vp := get_viewport()
	if vp != null and vp.get_visible_rect().size != _vp_size:
		_layout()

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
	_charge_bar_fill.size = Vector2(220.0 * clampf(_charge, 0.0, 100.0) / 100.0, 10.0)
	_objective_label.text = get_objective_text()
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
	_objective_label.size = Vector2(rect.size.x - 240.0, 60.0)
	_objective_label.position = Vector2(120.0, 24.0)
	_charge_label.position = Vector2(28.0, rect.size.y - 108.0)
	_charge_bar_bg.position = Vector2(28.0, rect.size.y - 78.0)
	_charge_bar_fill.position = Vector2(28.0, rect.size.y - 78.0)
	_inventory_label.position = Vector2(28.0, rect.size.y - 56.0)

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
