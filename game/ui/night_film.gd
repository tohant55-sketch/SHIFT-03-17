class_name NightFilm
extends CanvasLayer
## Real-time dolly shots. Gameplay, scripted time, and radio remain paused.
const SHOTS := {
	"yard":[Vector3(3.2,2.1,21),Vector3(0.5,2.4,7.8),52.0],
	"tower":[Vector3(-11,1.8,-19),Vector3(-19,4.6,-15),58.0],
	"desk":[Vector3(-6.9,1.56,-5.27),Vector3(-7.86,1.08,-7.0),43.0],
	"clock":[Vector3(-7.00,2.08,-6.17),Vector3(-7.18,1.97,-7.57),32.0],
	"hall":[Vector3(-9.7,1.48,0.12),Vector3(8,1.43,-0.12),52.0],
	"board":[Vector3(2.2,1.51,0.65),Vector3(2.60,1.54,-1.20),38.0],
	"bench":[Vector3(7.7,1.60,5.64),Vector3(7.28,1.04,7.08),45.0],
	"shelf":[Vector3(-1.04,1.52,-3.8),Vector3(-2.2,1.39,-5.05),46.0],
	"dawn":[Vector3(0.48,1.56,9.40),Vector3(2.5,2.54,28.0),53.0]
}
const TITLES := {"intro":"17 февраля 2026   /   22:54","outage":"Запись от 17 февраля 2016   /   03:17","archive":"Последние секунды ленты","leave":"Уход","answer":"Ответ","0317":"03:17"}
var camera := Camera3D.new()
var speech := AudioStreamPlayer.new()
var wind := AudioStreamPlayer.new()
var wash := ColorRect.new()
var caption := Label.new()
var heading := Label.new()
var scenes: Dictionary
var playing := false
var _lines: Array
var _index := 0
var _elapsed := 0.0
var _duration := 0.0
var _return: Callable
var _player: PlayerController
var _settings: ShiftSettings
var _key := OmniLight3D.new()
var _hidden: Array[CanvasLayer] = []
var _shot: Array
var _previous_pause := false
var _was_active := false

func setup(player: PlayerController, settings: ShiftSettings) -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = player
	_settings = settings
	scenes = JSON.parse_string(FileAccess.get_file_as_string("res://data/cinema.json"))
	add_child(camera)
	camera.current = false
	camera.add_child(_key)
	_key.omni_range = 4.5
	_key.visible = false
	add_child(speech)
	speech.bus = "Voice"
	add_child(wind)
	wind.stream = load("res://assets/audio/ambient/wind.wav")
	for bottom in [false,true]:
		var bar := ColorRect.new()
		bar.color = Color("05080a")
		add_child(bar)
		bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE if bottom else Control.PRESET_TOP_WIDE)
		if bottom: bar.offset_top = -112
		else: bar.offset_bottom = 69
	add_child(heading)
	heading.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	heading.offset_left = 48
	heading.offset_top = 21
	heading.add_theme_color_override("font_color",Color("d9c596"))
	heading.add_theme_font_size_override("font_size",19)
	add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_top = -112
	caption.offset_left = 76
	caption.offset_right = -76
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var skip := Label.new()
	skip.text = "Пробел  /  Пропустить"
	add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	skip.offset_left = -241
	skip.offset_top = 22
	skip.modulate = Color("919c9a")
	add_child(wash)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wash.color = Color.BLACK
	hide()

func play(id: String, done: Callable) -> void:
	if playing: return
	_previous_pause = get_tree().paused
	_was_active = _player.active
	_player.set_active(false)
	get_tree().paused = true
	for item in get_parent().get_children():
		if item is CanvasLayer and item != self and item.visible:
			_hidden.append(item)
			item.hide()
	_return = done
	_lines = scenes[id]
	_index = 0
	playing = true
	heading.text = TITLES[id]
	caption.visible = _settings.values["subtitles"]
	caption.add_theme_font_size_override("font_size",int(_settings.values["subtitle_size"])+2)
	camera.make_current()
	wind.play()
	show()
	_cut()

func _cut() -> void:
	var line: Dictionary = _lines[_index]
	_shot = SHOTS[line.shot]
	_elapsed = 0.0
	speech.stream = load("res://assets/cinema/" + line.clip + ".ogg")
	_duration = speech.stream.get_length() + (2.4 if line.clip == "0317_1" else 1.0)
	caption.text = line.speaker + "   /   " + line.text
	var outside: bool = line.shot in ["yard","tower","dawn"]
	wind.volume_db = -21 if outside else -34
	_key.visible = not outside
	_key.light_color = Color("efddbd") if line.shot == "desk" else Color("afc6db")
	_key.light_energy = 0.55
	var env := get_parent().get_node("Station/StationEnvironment").environment as Environment
	camera.environment = null
	if line.shot == "dawn":
		var dawn := env.duplicate(true) as Environment
		dawn.fog_density = 0.034
		dawn.fog_light_color = Color("d3bca4")
		dawn.ambient_light_color = Color("b4bcc9")
		dawn.ambient_light_energy = 0.89
		dawn.background_mode = Environment.BG_COLOR
		dawn.background_color = Color("d2b79d")
		camera.environment = dawn
	_frame()

func _frame() -> void:
	var progress := smoothstep(0.0,1.0,_elapsed/_duration)
	var start: Vector3 = _shot[0]
	var aim: Vector3 = _shot[1]
	camera.global_position = start.lerp(aim,progress*0.105)
	camera.look_at(aim)
	camera.fov = float(_shot[2])-progress*1.6
	wash.color.a = 1.0 - smoothstep(0.0,0.44,minf(_elapsed,_duration-_elapsed))

func _process(delta: float) -> void:
	if not playing: return
	if _elapsed < 0.43 and _elapsed + delta >= 0.43: speech.play()
	_elapsed += delta
	_frame()
	if _elapsed >= _duration and not speech.playing:
		_index += 1
		if _index >= _lines.size(): finish()
		else: _cut()

func _input(event: InputEvent) -> void:
	if playing:
		get_viewport().set_input_as_handled()
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE,KEY_ESCAPE]:
			finish()

func finish() -> void:
	if not playing: return
	playing = false
	speech.stop()
	wind.stop()
	hide()
	_key.visible = false
	camera.environment = null
	_player.get_camera().make_current()
	for item in _hidden:
		if is_instance_valid(item) and not item.is_queued_for_deletion(): item.show()
	_hidden.clear()
	get_tree().paused = _previous_pause
	_player.set_active(_was_active)
	var done := _return
	_return = Callable()
	if done.is_valid(): done.call()
