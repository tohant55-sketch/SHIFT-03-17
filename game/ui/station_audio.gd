class_name StationAudio
extends Node
## Непрерывный монофонный ветер и низкий гул оборудования. Без резких пиков.
var _wind: AudioStreamPlayer
var _hum: AudioStreamPlayer3D
var _radio: AudioStreamPlayer
var _station: Station
var _player: PlayerController
var _puzzle: PuzzlePower

func setup(station: Station, player: PlayerController) -> void:
	_station = station
	_puzzle = station.find_child("PuzzlePower", true, false) as PuzzlePower
	_player = player
	_wind = AudioStreamPlayer.new()
	_wind.stream = _loop("wind")
	_wind.volume_db = -22
	add_child(_wind)
	_wind.play()
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = _loop("hum")
	_hum.volume_db = -24
	_hum.max_distance = 15
	add_child(_hum)
	_hum.position = Vector3(7.6,1,-5.2)
	_hum.play()
	_radio = AudioStreamPlayer.new()
	_radio.stream = _loop("radio")
	_radio.volume_db = -32
	add_child(_radio)
	EventBus.radio_message_started.connect(func(_id: String, _speaker: String, _text: String, _audio: String): _radio.play())
	EventBus.radio_message_finished.connect(func(_id: String): _radio.stop())

func _loop(id: String) -> AudioStreamWAV:
	var stream := load("res://assets/audio/ambient/" + id + ".wav") as AudioStreamWAV
	return stream

func _process(delta: float) -> void:
	if not is_instance_valid(_player) or _wind == null:
		return
	var outside := _station.get_zone_at(_player.global_position) == "exterior"
	_wind.volume_db = move_toward(_wind.volume_db, -15.0 if outside else -27.0, delta * 8)
	var powered := _puzzle == null or not _puzzle.is_blackout_active()
	_hum.volume_db = move_toward(_hum.volume_db, -23.0 if powered else -75.0, delta * 24)
