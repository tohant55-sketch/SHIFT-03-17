extends CanvasLayer
## SubtitleLabel — минимальная строка субтитров радио (W1.8, уточнение 5:
## работает без аудиоресурсов). W3.4 расширит (размер из настроек, диалоги).
## layer 3: выше HUD (2), ниже InteractionPrompt (5) и InspectPanel (6).
## Пассивна: mouse_filter IGNORE, логику не дублирует — только показ текста.

var _label: Label
var _left: float = 0.0
var captions_enabled := true
var caption_size := 19
var _background: Panel

func _ready() -> void:
	layer = 3
	_background = Panel.new()
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.015,0.023,0.026,0.85)
	box.set_corner_radius_all(4)
	_background.add_theme_stylebox_override("panel",box)
	_background.hide()
	add_child(_background)
	_label = Label.new()
	_label.name = "SubtitleText"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.modulate = Color(0.95, 0.95, 0.92)
	_label.add_theme_font_size_override("font_size", 18)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_label.add_theme_constant_override("outline_size", 4)
	_label.visible = false
	add_child(_label)
	_layout()
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.subtitle_requested.connect(_on_subtitle)
		bus.radio_message_finished.connect(_on_radio_finished)

func _layout() -> void:
	var vp := get_viewport()
	if vp == null or _label == null:
		return
	var rect: Rect2 = vp.get_visible_rect()
	var width := minf(720.0,rect.size.x-250.0)
	_label.add_theme_font_size_override("font_size",caption_size)
	_label.size = Vector2(width,86.0)
	_label.position = Vector2((rect.size.x-width)*0.5,rect.size.y-139.0)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_background.position = _label.position - Vector2(12,5)
	_background.size = Vector2(width+24,96)
	_background.visible = _label.visible and captions_enabled

func _process(delta: float) -> void:
	if not captions_enabled: _label.hide()
	_layout()
	if _left > 0.0:
		_left = maxf(0.0, _left - delta)
		if _left <= 0.0 and _label != null:
			_label.visible = false
			_background.hide()

func _on_subtitle(speaker: String, text: String, duration: float) -> void:
	if _label == null:
		return
	_label.text = text if speaker == "" else "%s: %s" % [speaker, text]
	_label.visible = captions_enabled
	_left = maxf(duration, 0.0)

func _on_radio_finished(_msg_id: String) -> void:
	_left = 0.0
	if _label != null:
		_label.visible = false
		_background.hide()

func get_subtitle_text() -> String:
	if _label == null:
		return ""
	return _label.text

func is_subtitle_visible() -> bool:
	return _label != null and _label.visible
