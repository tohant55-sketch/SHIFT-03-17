extends Node
## Тесты PlayerController (W1.2). Юнит-тесты математики + интеграция с реальной физикой.
## Вызывается из test_runner.gd: await run(Callable(self, "_check")).

const PlayerScene := preload("res://player/player_controller.tscn")

var _check: Callable

func run(check: Callable) -> void:
	_check = check
	_unit_tests()
	await _integration_tests()

func _unit_tests() -> void:
	var p: PlayerController = PlayerScene.instantiate()
	add_child(p)
	# Выбор скорости
	_check.call(p.target_speed(false, false) == p.walk_speed, "speed: walk")
	_check.call(p.target_speed(true, false) == p.run_speed, "speed: run")
	_check.call(p.target_speed(false, true) == p.crouch_speed, "speed: crouch")
	_check.call(p.target_speed(true, true) == p.crouch_speed, "speed: crouch overrides run")
	# Ускорение из покоя вперёд
	var v := p.step_velocity(Vector3.ZERO, Vector2(0, -1), false, false, 0.1, true)
	_check.call(v.z < 0.0, "accel: forward gives -z")
	_check.call(absf(v.z) <= p.walk_speed + 0.001, "accel: capped by walk speed")
	# Достижение целевой скорости
	var vv := Vector3.ZERO
	for i in range(60):
		vv = p.step_velocity(vv, Vector2(0, -1), false, false, 0.05, true)
	_check.call(absf(vv.z + p.walk_speed) < 0.01, "accel: reaches walk speed")
	# Замедление до нуля без ввода
	var dv := Vector3(0, 0, -p.walk_speed)
	for i in range(60):
		dv = p.step_velocity(dv, Vector2.ZERO, false, false, 0.05, true)
	_check.call(absf(dv.z) < 0.01, "decel: settles to ~0")
	# Гравитация в воздухе
	var gv := p.step_velocity(Vector3.ZERO, Vector2.ZERO, false, false, 0.1, false)
	_check.call(is_equal_approx(gv.y, -p.gravity * 0.1), "gravity: applied airborne")
	# На земле отрицательная vy обнуляется
	var gy := p.step_velocity(Vector3(0, -5, 0), Vector2.ZERO, false, false, 0.1, true)
	_check.call(is_equal_approx(gy.y, 0.0), "gravity: grounded zeroes downward vy")
	# Ограничение тангажа
	var pitch_up := PlayerController.clamp_pitch(deg_to_rad(120), 89)
	_check.call(is_equal_approx(pitch_up, deg_to_rad(89)), "pitch: clamp upper")
	var pitch_dn := PlayerController.clamp_pitch(deg_to_rad(-120), 89)
	_check.call(is_equal_approx(pitch_dn, deg_to_rad(-89)), "pitch: clamp lower")
	# Логика приседа
	_check.call(PlayerController.resolve_crouch(true, true) == true, "crouch: want -> crouch")
	_check.call(PlayerController.resolve_crouch(false, true) == false, "crouch: stand with headroom")
	var blocked := PlayerController.resolve_crouch(false, false)
	_check.call(blocked == true, "crouch: blocked without headroom")
	# Мышь: yaw и чувствительность
	p.set_active(true)
	p.rotation = Vector3.ZERO
	p.mouse_sensitivity = 2.0
	p.apply_mouse_look(Vector2(100, 0))
	var d2 := absf(p.rotation.y)
	p.rotation = Vector3.ZERO
	p.mouse_sensitivity = 4.0
	p.apply_mouse_look(Vector2(100, 0))
	var d4 := absf(p.rotation.y)
	_check.call(d2 > 0.0, "mouse: yaw changes")
	_check.call(d4 > d2 * 1.8, "mouse: sensitivity scales yaw")
	# Мышь: тангаж ограничен
	p.apply_mouse_look(Vector2(0, 100000))
	var head_pitch: float = p.get_node("Head").rotation.x
	var lo := -deg_to_rad(89.0) - 0.001
	var hi := deg_to_rad(89.0) + 0.001
	_check.call(head_pitch >= lo and head_pitch <= hi, "mouse: pitch clamped")
	# Неактивный игрок игнорирует мышь
	p.set_active(false)
	p.rotation = Vector3.ZERO
	p.apply_mouse_look(Vector2(500, 0))
	_check.call(is_equal_approx(p.rotation.y, 0.0), "mouse: inactive ignores look")
	p.free()

func _integration_tests() -> void:
	var floor := _make_static_box(Vector3(20, 1, 20), Vector3(0, -0.5, 0))
	var wall := _make_static_box(Vector3(20, 4, 1), Vector3(0, 2, -3))
	var p: PlayerController = PlayerScene.instantiate()
	p.position = Vector3(0, 1.0, 0)
	add_child(p)
	p.set_active(true)
	# Гравитация + коллизия с полом
	for i in range(40):
		await get_tree().physics_frame
	_check.call(p.is_on_floor(), "physics: settles on floor")
	_check.call(p.position.y < 0.2 and p.position.y > -0.2, "physics: rests near y=0")
	# Ходьба вперёд и упор в стену
	Input.action_press("move_forward")
	for i in range(90):
		await get_tree().physics_frame
	Input.action_release("move_forward")
	_check.call(p.position.z < -0.5, "physics: walked forward (-z)")
	_check.call(p.position.z > -3.0, "physics: wall blocks pass-through")
	# Присед снижает высоту камеры
	var stand_eye := p.get_eye_height()
	Input.action_press("crouch")
	for i in range(40):
		await get_tree().physics_frame
	var crouch_eye := p.get_eye_height()
	_check.call(p.crouching, "physics: crouch state while held")
	_check.call(crouch_eye < stand_eye - 0.3, "physics: crouch lowers eye height")
	Input.action_release("crouch")
	p.free()
	floor.free()
	wall.free()

func _make_static_box(size: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)
	return body
