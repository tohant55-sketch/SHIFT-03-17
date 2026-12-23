class_name StationAudio
extends Node
## Непрерывный монофонный ветер и низкий гул оборудования. Без резких пиков.
var _wind: AudioStreamPlayer
var _hum: AudioStreamPlayer3D
var _radio: AudioStreamPlayer
var _voice: AudioStreamPlayer
var _tape: AudioStreamPlayer
var _station: Station
var _player: PlayerController
var _puzzle: PuzzlePower
var _feet: AudioStreamPlayer
var _spatial: AudioStreamPlayer3D
var _hall: AudioStreamPlayer3D
var _stride := 0.0
var _last_step := -1
var _step_samples: Dictionary = {}
var _random := RandomNumberGenerator.new()

func setup(station: Station, player: PlayerController) -> void:
	_station = station
	_puzzle = station.find_child("PuzzlePower", true, false) as PuzzlePower
	_player = player
	_wind = AudioStreamPlayer.new()
	_wind.stream = _loop("wind")
	_wind.volume_db = -22
	add_child(_wind)
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = _loop("hum")
	_hum.volume_db = -24
	_hum.max_distance = 15
	add_child(_hum)
	_hum.position = Vector3(7.6,1,-5.2)
	_radio = AudioStreamPlayer.new()
	_radio.stream = _loop("radio")
	_radio.volume_db = -32
	add_child(_radio)
	if AudioServer.get_bus_index("Voice") < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "Voice")
		var eq := AudioEffectEQ6.new()
		eq.set_band_gain_db(0,-5.0)
		eq.set_band_gain_db(1,-1.5)
		eq.set_band_gain_db(3,1.3)
		AudioServer.add_bus_effect(AudioServer.bus_count - 1,eq)
		var dynamics := AudioEffectCompressor.new()
		dynamics.threshold = -16.0
		dynamics.ratio = 2.2
		dynamics.gain = 1.8
		AudioServer.add_bus_effect(AudioServer.bus_count - 1,dynamics)
	_voice = AudioStreamPlayer.new()
	_voice.bus = "Voice"
	_voice.volume_db = -3
	add_child(_voice)
	_tape = AudioStreamPlayer.new()
	_tape.bus = "Voice"
	_tape.volume_db = -3
	add_child(_tape)
	_feet = AudioStreamPlayer.new()
	_feet.volume_db = -14
	add_child(_feet)
	_spatial = AudioStreamPlayer3D.new()
	_spatial.max_distance = 15
	_spatial.volume_db = -17
	add_child(_spatial)
	_hall = AudioStreamPlayer3D.new()
	_hall.max_distance = 18
	_hall.volume_db = -17
	add_child(_hall)
	for clip in ["door_latch","distant_steps","presence"]:
		_step_samples[clip] = _loop(clip)
	for surface in ["snow","wood","carpet","concrete"]:
		for n in range(5):
			var key := "%s_%03d" % [surface,n]
			_step_samples[key] = load("res://assets/audio/foley/footstep_" + key + ".ogg")
	_random.randomize()
	EventBus.door_state_changed.connect(_door_noise)
	EventBus.enemy_event.connect(_enemy_noise)
	EventBus.radio_message_started.connect(_radio_started)
	EventBus.radio_message_finished.connect(func(_id: String):
		_radio.stop()
		_voice.stop())
	EventBus.interaction_performed.connect(_play_tape)
	EventBus.inspection_closed.connect(func(): _tape.stop())

func _radio_started(_id: String, _speaker: String, _text: String, audio: String) -> void:
	_radio.play()
	_tape.stop()
	if not audio.is_empty() and ResourceLoader.exists(audio):
		_voice.stream = load(audio) as AudioStream
		_voice.play()

func _play_tape(id: String, _action: String) -> void:
	if id not in ["archive_tape_a", "archive_tape_b", "archive_tape_c"] or _voice.playing:
		return
	_tape.stream = load("res://assets/audio/voice/" + id + ".ogg") as AudioStream
	_tape.play()

func _loop(id: String) -> AudioStreamWAV:
	var stream := load("res://assets/audio/ambient/" + id + ".wav") as AudioStreamWAV
	return stream

func _process(delta: float) -> void:
	if not is_instance_valid(_player) or _wind == null:
		return
	if not _wind.playing:
		_wind.play()
	if not _hum.playing:
		_hum.play()
	var outside := _station.get_zone_at(_player.global_position) == "exterior"
	var speaking := _voice.playing or _tape.playing or AudioServer.get_bus_peak_volume_left_db(AudioServer.get_bus_index("Voice"),0) > -50.0
	var duck := 7.0 if speaking else 0.0
	_wind.volume_db = move_toward(_wind.volume_db, (-15.0 if outside else -27.0) - duck, delta * (36 if speaking else 6))
	var powered := _puzzle == null or not _puzzle.is_blackout_active()
	_hum.volume_db = move_toward(_hum.volume_db, -23.0 - duck if powered else -75.0, delta * 24)
	if not _player.active or not _player.is_on_floor():
		_stride = 0.0
		return
	var speed := Vector2(_player.velocity.x,_player.velocity.z).length()
	if speed < 0.15:
		_stride = 0.0
		return
	_stride += speed * delta
	var interval := 0.83 if _player.sprinting else (0.50 if _player.crouching else 0.68)
	if _stride < interval:
		return
	_stride = fmod(_stride,interval)
	var zone := _station.get_zone_at(_player.global_position)
	var surface := "snow" if outside else ("wood" if zone == "living" else ("carpet" if zone == "radio" else "concrete"))
	var sample := _random.randi_range(0,3)
	if sample >= _last_step and _last_step >= 0: sample += 1
	_last_step = sample
	var clip := "%s_%03d" % [surface,sample]
	_feet.stream = _step_samples[clip]
	_feet.pitch_scale = _random.randf_range(0.91,1.12)
	_feet.volume_db = -17 if _player.crouching else (-7 if _player.sprinting else -11)
	_feet.play()

func _door_noise(id: String, state: String) -> void:
	if not _player.active or state not in ["open","closed","OPEN","CLOSED"]:
		return
	for door in get_tree().get_nodes_in_group("interactables"):
		if door is Door and _station.is_ancestor_of(door) and door.interactable_id == id:
			_spatial.global_position = door.global_position + Vector3.UP
			_spatial.stream = _step_samples["door_latch"]
			_spatial.pitch_scale = _random.randf_range(0.93,1.07)
			_spatial.play()
			return

func _enemy_noise(id: String) -> void:
	# Quiet diegetic sounds; no loud stingers and no additional events.
	if id == "ev_radio_self_on" or id == "ev_door_slam":
		return
	var p := _player.global_position
	if id.begins_with("ev_corridor"):
		p = Vector3(clampf(p.x + (5.0 if p.x < 0 else -5.0),-10,10),1.2,0.0)
		_hall.stream = _step_samples["distant_steps"]
	else:
		p += _player.global_basis.z * 4.5
		p.y = 1.0
		_hall.stream = _step_samples["presence"]
	_hall.global_position = p
	_hall.pitch_scale = _random.randf_range(0.94,1.05)
	_hall.play()
