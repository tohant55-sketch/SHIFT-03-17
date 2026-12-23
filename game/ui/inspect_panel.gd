extends CanvasLayer
## InspectPanel — панель осмотра предмета (W1.4).
## Реальный результат взаимодействия с Examinable: показывает заголовок и текст,
## на время осмотра отключает ввод игрока и взаимодействия, закрывается по E/Esc.
## Оформление сдержанное: тёмная подложка, тонкая рамка, без «оконности».

signal opened(title: String)
signal closed()

var _root: Control
var _panel: PanelContainer
var _title: Label
var _body: Label
var _hint: Label
var _player: PlayerController
var _controller: InteractionController
var _is_open: bool = false
var _restore_active: bool = false

func _ready() -> void:
	layer = 6
	# W3.1: группа для RadioSystem — старт реплики 03:17 откладывается, пока
	# панель открыта (layer 6 перекрывает SubtitleLabel layer 3).
	add_to_group("inspect_panel")
	_build()
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.inspection_requested.connect(_on_inspection_requested)

func bind(player: PlayerController, controller: InteractionController) -> void:
	_player = player
	_controller = controller

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.visible = false
	add_child(_root)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.03, 0.05, 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(620, 0)
	_panel.position = Vector2(-310, -110)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.07, 0.09, 0.94)
	style.border_color = Color(0.32, 0.38, 0.46, 0.8)
	style.set_border_width_all(1)
	style.set_content_margin_all(22)
	_panel.add_theme_stylebox_override("panel", style)
	_root.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	_panel.add_child(col)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 20)
	_title.add_theme_color_override("font_color", Color(0.84, 0.87, 0.92))
	col.add_child(_title)
	_body = Label.new()
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(576, 0)
	_body.add_theme_font_size_override("font_size", 16)
	_body.add_theme_color_override("font_color", Color(0.72, 0.76, 0.82))
	col.add_child(_body)
	_hint = Label.new()
	_hint.text = "E / Esc — закрыть"
	_hint.add_theme_font_size_override("font_size", 13)
	_hint.add_theme_color_override("font_color", Color(0.50, 0.55, 0.62))
	col.add_child(_hint)

func _on_inspection_requested(title: String, text: String) -> void:
	show_inspection(title, text)

func show_inspection(title: String, text: String) -> void:
	_title.text = title
	_body.text = text
	_root.visible = true
	_is_open = true
	if _controller:
		_controller.set_input_enabled(false)
	if _player:
		_restore_active = _player.active
		_player.set_active(false)
	opened.emit(title)

func close_inspection() -> void:
	if not _is_open:
		return
	_is_open = false
	_root.visible = false
	if _controller:
		_controller.set_input_enabled(true)
	if _player and _restore_active:
		_player.set_active(true)
	closed.emit()
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.inspection_closed.emit()

func is_open() -> bool:
	return _is_open

func get_body_text() -> String:
	return _body.text

func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("pause"):
		close_inspection()
		get_viewport().set_input_as_handled()
