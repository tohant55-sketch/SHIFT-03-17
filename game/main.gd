extends Node
## Main — точка входа SHIFT 03:17.
## W1.2: временная «песочница движения» (пол + стены + свет) для проверки контроллера.
## Это НЕ станция (W1.3 заменит эту среду полноценной локацией).
## Сохраняет инициализацию сюжета (Game) и отображение часов из W1.1.

const PlayerScene := preload("res://player/player_controller.tscn")

var _player: PlayerController
var _hint_label: Label
var _clock: String = "23:00"

func _ready() -> void:
	var game := get_node_or_null("/root/Game")
	if game:
		game.start_new_game()
	var bus := get_node_or_null("/root/EventBus")
	if bus:
		bus.chapter_changed.connect(_on_chapter_changed)
	_build_environment()
	_build_sandbox()
	_spawn_player()
	_build_ui()

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.27, 0.32)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 40, 0)
	sun.light_energy = 0.5
	add_child(sun)

func _make_box(body_size: Vector3, pos: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var shape := BoxShape3D.new()
	shape.size = body_size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	var mesh := BoxMesh.new()
	mesh.size = body_size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)

func _build_sandbox() -> void:
	# Пол (верхняя грань на y=0), стены по периметру и препятствие — для проверки коллизий.
	_make_box(Vector3(40, 1, 40), Vector3(0, -0.5, 0), Color(0.12, 0.12, 0.14))
	_make_box(Vector3(40, 4, 1), Vector3(0, 2, -20), Color(0.18, 0.18, 0.2))
	_make_box(Vector3(40, 4, 1), Vector3(0, 2, 20), Color(0.18, 0.18, 0.2))
	_make_box(Vector3(1, 4, 40), Vector3(-20, 2, 0), Color(0.18, 0.18, 0.2))
	_make_box(Vector3(1, 4, 40), Vector3(20, 2, 0), Color(0.18, 0.18, 0.2))
	_make_box(Vector3(2, 2, 2), Vector3(4, 1, -4), Color(0.22, 0.2, 0.18))

func _spawn_player() -> void:
	_player = PlayerScene.instantiate()
	_player.position = Vector3(0, 0.2, 6)
	add_child(_player)
	_player.set_active(true)
	_player.stance_changed.connect(_on_stance_changed)

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_hint_label = Label.new()
	_hint_label.position = Vector2(30, 30)
	_hint_label.add_theme_font_size_override("font_size", 18)
	layer.add_child(_hint_label)
	_refresh_hint()

func _refresh_hint() -> void:
	if _hint_label == null:
		return
	var stance := "присед" if (_player and _player.crouching) else "стоя"
	_hint_label.text = "SHIFT 03:17 — песочница движения (W1.2, временно)\n" \
		+ "Глава: intro · %s · %s\n" % [_clock, stance] \
		+ "WASD — ходьба · Shift — бег · Ctrl/C — присед · мышь — обзор · Esc — курсор"

func _on_chapter_changed(_chapter_id: String, clock: String) -> void:
	_clock = clock
	_refresh_hint()

func _on_stance_changed(_is_crouching: bool) -> void:
	_refresh_hint()

func _unhandled_input(event: InputEvent) -> void:
	# Временное удобство песочницы: Esc освобождает/захватывает курсор.
	if event.is_action_pressed("pause") and _player:
		_player.set_active(not _player.active)
	elif event is InputEventMouseButton and _player and not _player.active:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_player.set_active(true)
