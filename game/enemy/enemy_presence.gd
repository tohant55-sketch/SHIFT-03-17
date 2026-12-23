class_name EnemyPresence
extends RefCounted
## EnemyPresence — скаляр присутствия (§3.3, решение D-3): «напряжение смены».
## Это ядро «преследования» в терминах GDD: фигура не идёт за игроком, а
## появляется всё ближе по мере роста напряжения (§7.2). Никакого perception/
## behavior tree, навигации и урона (§1.3).
##
## Модель: presence = max(floor[глава], presence ± события); рост — бег (шум),
## открытая входная дверь, активный блекаут, замеченная фигура; спад — покой,
## ходьба, незамеченное проявление («потеря цели», §7.3). Все коэффициенты —
## из данных (presence в enemy_events.json), в коде значений нет (D-10).

const PlayerScript := preload("res://player/player_controller.gd")

var cfg: Dictionary = {}
var value: float = 0.0
var exit_gain_used: bool = false
var blackout_gain_used: bool = false
var seen_gain_used: Dictionary = {}


func configure(presence_cfg: Dictionary) -> void:
	cfg = presence_cfg


func reset() -> void:
	value = 0.0
	exit_gain_used = false
	blackout_gain_used = false
	seen_gain_used.clear()


func num(key: String) -> float:
	if not cfg.has(key) or not _is_num(cfg[key]):
		return 0.0
	return float(cfg[key])


func cap() -> float:
	var c := num("cap")
	return c if c > 0.0 else 1.0


func floor_for(chapter: String) -> float:
	var fl: Variant = cfg.get("floor", {})
	if typeof(fl) != TYPE_DICTIONARY or not (fl as Dictionary).has(chapter):
		return 0.0
	return float((fl as Dictionary)[chapter])


## Порог пула (§7.2): ambient — фон, close — «он рядом», climax — финал.
func pool_threshold(pool: String) -> float:
	match pool:
		"close":
			return num("threshold_close")
		"climax":
			return num("threshold_climax")
		_:
			return num("threshold_ambient")


func apply_floor(chapter: String) -> void:
	value = maxf(value, floor_for(chapter))


func clamp_value() -> void:
	value = clampf(value, 0.0, cap())


## Шаг модели. unseen_active — идёт проявление, которое игрок не заметил:
## тогда спад идёт по decay_unseen (§7.3) вместо походного.
func update(delta: float, move_state: int, unseen_active: bool) -> void:
	if unseen_active:
		value -= num("decay_unseen") * delta
	elif move_state == PlayerScript.MoveState.RUNNING:
		value += num("gain_run") * delta
	elif move_state == PlayerScript.MoveState.WALKING \
			or move_state == PlayerScript.MoveState.AIRBORNE:
		value -= num("decay_walk") * delta
	else:
		value -= num("decay_idle") * delta
	clamp_value()


## Разовый прирост: игрок открыл входную дверь (§3.3, канон part1).
func add_exit_gain() -> void:
	if exit_gain_used:
		return
	exit_gain_used = true
	value += num("gain_exit_opened")
	clamp_value()


## Разовый прирост: начался блекаут (§3.3, §2.3 ч.3).
func add_blackout_gain() -> void:
	if blackout_gain_used:
		return
	blackout_gain_used = true
	value += num("gain_blackout")
	clamp_value()


## Разовый прирост за событие: игрок заметил проявление (§3.3, §7.1).
func add_seen_gain(event_id: String) -> void:
	if event_id == "" or seen_gain_used.has(event_id):
		return
	seen_gain_used[event_id] = true
	value += num("gain_seen")
	clamp_value()


func set_for_test(target: float) -> void:
	value = clampf(target, 0.0, cap())


func _is_num(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT
