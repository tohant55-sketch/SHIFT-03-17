class_name CharacterVoice
extends Node
## Spoken thoughts are optional, local to the playthrough, and never advance quests.
## The radio always has priority; no stale lines after a chapter transition.
var _player: PlayerController
var _audio: AudioStreamPlayer
var _lines: Array = []
var _played: Dictionary = {}
var _cooldown := 1.4
var enabled := true

func setup(player: PlayerController) -> void:
	_player = player
	_audio = AudioStreamPlayer.new()
	_audio.bus = "Voice"
	_audio.volume_db = -1.5
	add_child(_audio)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/player_voice.json"))
	if parsed is Array: _lines = parsed
	EventBus.radio_message_started.connect(_on_radio_start)
	EventBus.chapter_changed.connect(_on_chapter)
	EventBus.inspection_requested.connect(func(_title: String,_body: String): _audio.stop())

func _on_radio_start(_id: String,_speaker: String,_text: String,_path: String) -> void:
	_audio.stop()
	_cooldown = 1.1

func _on_chapter(_chapter: String,_clock: String) -> void:
	_audio.stop()
	_cooldown = 1.1

func _process(delta: float) -> void:
	if not enabled or not is_instance_valid(_player) or not _player.active or Game.state != Game.State.PLAYING:
		if _audio.playing: _audio.stop()
		return
	if RadioSystem.is_playing(): return
	if _audio.playing: return
	_cooldown -= delta
	if _cooldown > 0.0: return
	var id := next_line()
	if id.is_empty(): return
	for line: Dictionary in _lines:
		if line["id"] != id: continue
		_played[id] = true
		var path: String = line["audio"]
		if not ResourceLoader.exists(path): return
		_audio.stream = load(path) as AudioStream
		_audio.play()
		EventBus.subtitle_requested.emit("Максим",line["text"],float(line["duration"]))
		_cooldown = 3.2
		return

func next_line() -> String:
	# Recent conditional reactions take precedence over generic entrance lines.
	for i in range(_lines.size()-1,-1,-1):
		var line: Dictionary = _lines[i]
		var id: String = line["id"]
		if _played.has(id) or Game.chapter != line["chapter"]: continue
		var flag: String = line["flag"]
		if not flag.is_empty() and not Game.has_flag(flag): continue
		if id == "arrival" and (Game.has_flag("examined:doc_duty_board") or Game.has_flag("examined:doc_genset")): continue
		if id == "docs" and (Game.has_flag("examined:doc_photo") or Game.has_flag("examined:doc_locker_note") or Game.has_flag("examined:doc_logbook")): continue
		if id == "restored" and Game.has_flag("archive_cipher_solved"): continue
		return id
	return ""
