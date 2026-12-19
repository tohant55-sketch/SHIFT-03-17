class_name EnemyProbe
extends RefCounted
## EnemyProbe — отчёт экспортной проверки данных противника (§12.2).
## Смысл шага CI: доказать, что enemy_events.json ФАКТИЧЕСКИ находится в PCK
## собранного EXE и валиден против реальной планировки, а не подменён рантаймом
## (урок F12/EV-D7). Отчёт собирается из EnemyData и EnemyContext, поэтому
## production-fallback в нём виден сразу: fallback_used / data_error / errors.

const GameScript := preload("res://autoload/game.gd")
const LayoutScript := preload("res://world/station_layout.gd")
const FigureScript := preload("res://enemy/presence_figure.gd")

## Покрытие шести пунктов GDD §6.2 идентификаторами проявлений.
const GDD_COVERAGE := {
	"6.2.1": "ev_window_living",
	"6.2.2": "ev_corridor_steps",
	"6.2.3": "ev_door_slam",
	"6.2.4": "ev_computer_message",
	"6.2.5": "ev_radio_self_on",
	"6.2.6": "ev_finale_figure",
}


static func build(data: RefCounted, ctx: RefCounted) -> Dictionary:
	var events: Array = data.events
	var ids: Array = []
	var kinds: Dictionary = {}
	var extra: Array = []
	for entry: Variant in events:
		var ev := entry as Dictionary
		var eid := String(ev.get("id", ""))
		ids.append(eid)
		var kind := String(ev.get("kind", ""))
		kinds[kind] = int(kinds.get(kind, 0)) + 1
		if not data.REQUIRED_EVENTS.has(eid):
			extra.append(eid)
	var coverage: Dictionary = {}
	for point: String in GDD_COVERAGE.keys():
		var want := String(GDD_COVERAGE[point])
		coverage[point] = want if data.has_event(want) else ""
	var windows := _windows_valid(data, events)
	var doors := _doors_valid(data, events)
	var zones := _zones_valid(data, events)
	var geometry := _geometry_valid(data, events)
	var presence := _presence_report(data)
	var policy_ok := _policy_ok(data)
	var audio_present := bool(ctx.audio_system_present())
	var pending := events.size()
	if audio_present:
		pending = 0
		for entry: Variant in events:
			if String((entry as Dictionary).get("audio_cue", "")) == "":
				pending += 1
	var missing: Array = data.missing_required.duplicate()
	var events_valid: bool = not data.data_error and bool(data.valid) and missing.is_empty() \
			and events.size() >= data.REQUIRED_EVENTS.size()
	var found := FileAccess.file_exists(String(data.path))
	var report := {
		"probe": "enemy",
		"schema": int(data.schema_version),
		"enemy_json": String(data.path),
		"enemy_json_found": found,
		"fallback_used": String(data.source) != "file",
		"data_error": bool(data.data_error),
		"errors": data.errors.duplicate(),
		"events": events.size(),
		"event_ids": ids,
		"extra_events": extra,
		"events_valid": events_valid,
		"missing_required": missing,
		"required_events": data.REQUIRED_EVENTS.duplicate(),
		"kinds": kinds,
		"gdd_coverage": coverage,
		"layout_ok": windows and doors and zones and geometry,
		"windows_valid": windows,
		"doors_valid": doors,
		"zones_valid": zones,
		"geometry_valid": geometry,
		"presence": presence,
		"policy_ok": policy_ok,
		"figure_height": float(FigureScript.FIGURE_HEIGHT),
		"audio_system_present": audio_present,
		"audio_pending": pending,
	}
	report["ok"] = bool(report["events_valid"]) and found \
			and not bool(report["fallback_used"]) and not bool(report["data_error"]) \
			and bool(report["layout_ok"]) and bool(presence["thresholds_ok"]) \
			and int(presence["floor_chapters"]) == GameScript.CHAPTER_ORDER.size() \
			and policy_ok and int(report["events"]) == events.size() \
			and _coverage_complete(coverage)
	return report


static func _coverage_complete(coverage: Dictionary) -> bool:
	for point: String in coverage.keys():
		if String(coverage[point]) == "":
			return false
	return true


static func _windows_valid(data: RefCounted, events: Array) -> bool:
	for entry: Variant in events:
		var m := (entry as Dictionary).get("manifest", {}) as Dictionary
		if not m.has("window"):
			continue
		var w := m["window"] as Dictionary
		var point: Vector3 = data.window_anchor(String(w.get("wall", "")), int(w.get("index", 0)),
				float(w.get("offset", 0.0)))
		if LayoutScript.zone_at(point) != LayoutScript.ZONE_EXTERIOR:
			return false
		if float(FigureScript.FIGURE_HEIGHT) <= LayoutScript.WIN_SILL:
			return false
	return true


static func _doors_valid(data: RefCounted, events: Array) -> bool:
	for entry: Variant in events:
		var ev := entry as Dictionary
		var m := ev.get("manifest", {}) as Dictionary
		var door_id := String(m.get("door_id", ""))
		if door_id == "":
			continue
		var dw: Dictionary = data.doorway_dict(door_id)
		if dw.is_empty() or bool(dw.get("locked", false)):
			return false
	return true


static func _zones_valid(data: RefCounted, events: Array) -> bool:
	for entry: Variant in events:
		var ev := entry as Dictionary
		var t := ev.get("trigger", {}) as Dictionary
		for key: String in ["player_zone", "player_zone_not"]:
			if t.has(key) and not data.TRIGGER_ZONES.has(String(t[key])):
				return false
		var m := ev.get("manifest", {}) as Dictionary
		if m.has("zone") and not data.TRIGGER_ZONES.has(String(m["zone"])):
			return false
	return true


## Каждая точка проявления реально существует в планировке (§4.3), в том числе
## intercept: цель — существующий проём, standoff и минимальная дистанция > 0.
static func _geometry_valid(data: RefCounted, events: Array) -> bool:
	for entry: Variant in events:
		var ev := entry as Dictionary
		if String(ev.get("kind", "")) != "figure":
			continue
		var m := ev.get("manifest", {}) as Dictionary
		if String(m.get("placement", "fixed")) == "intercept":
			var ic := m.get("intercept", {}) as Dictionary
			if data.doorway_dict(String(ic.get("goal_door", ""))).is_empty():
				return false
			if data.num_or(ic, "standoff", 0.0) < 2.0:
				return false
			if data.num_or(ic, "min_player_goal_distance", 0.0) <= 0.0:
				return false
			continue
		if not bool(data.resolve_static_point(m).get("ok", false)):
			return false
	return true


static func _presence_report(data: RefCounted) -> Dictionary:
	var cfg: Dictionary = data.presence_cfg
	var fl: Variant = cfg.get("floor", {})
	var chapters := 0
	if typeof(fl) == TYPE_DICTIONARY:
		for chapter: Variant in GameScript.CHAPTER_ORDER:
			if (fl as Dictionary).has(String(chapter)):
				chapters += 1
	var a: float = data.num_or(cfg, "threshold_ambient", -1.0)
	var c: float = data.num_or(cfg, "threshold_close", -1.0)
	var x: float = data.num_or(cfg, "threshold_climax", -1.0)
	var cap: float = data.num_or(cfg, "cap", -1.0)
	return {
		"floor_chapters": chapters,
		"thresholds_ok": a > 0.0 and a < c and c < x and x <= cap and cap <= 1.0,
		"thresholds": {"ambient": a, "close": c, "climax": x, "cap": cap},
	}


static func _policy_ok(data: RefCounted) -> bool:
	var p: Dictionary = data.policy
	return int(p.get("max_concurrent", 0)) == 1 \
			and data.num_or(p, "min_spawn_distance", 0.0) >= 2.5 \
			and data.num_or(p, "door_guard_distance", 0.0) > 0.0 \
			and data.num_or(p, "door_guard_timeout", 0.0) > 0.0
