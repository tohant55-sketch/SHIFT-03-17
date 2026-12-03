extends Node
## Main — стартовый бутстрап SHIFT 03:17 (каркас W1.1).
## Временная точка входа: инициализирует сюжет и показывает заголовок/часы.
## Будет заменена связкой MainMenu → World в Week 1–4 (см. docs/ROADMAP.md).

var _clock_label: Label

func _ready() -> void:
	_build_bootstrap_ui()
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.chapter_changed.connect(_on_chapter_changed)
	var game := get_node_or_null("/root/Game")
	if game:
		game.start_new_game()
	else:
		_update_clock("intro", "23:00")

func _build_bootstrap_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var label := Label.new()
	label.name = "BootstrapLabel"
	label.text = "SHIFT 03:17 — каркас проекта (W1.1)\nГлава: intro · 23:00"
	label.position = Vector2(40, 40)
	label.add_theme_font_size_override("font_size", 24)
	layer.add_child(label)
	_clock_label = label

func _on_chapter_changed(chapter_id: String, clock: String) -> void:
	_update_clock(chapter_id, clock)

func _update_clock(chapter_id: String, clock: String) -> void:
	if _clock_label:
		_clock_label.text = "SHIFT 03:17 — каркас проекта (W1.1)\nГлава: %s · %s" % [chapter_id, clock]
