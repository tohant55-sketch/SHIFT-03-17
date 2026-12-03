extends Node
## EventBus — глобальная шина сигналов SHIFT 03:17.
## Системы излучают события сюда и подписываются на нужные.
## Контракты сигналов зафиксированы в docs/ARCHITECTURE.md §4.
## Автоload без зависимостей (загружается первым).

# --- Сюжет / главы ---
signal chapter_changed(chapter_id: String, clock: String)
signal story_flag_set(flag: String, value: bool)
signal objective_changed(text: String)
signal journal_entry_added(entry: Dictionary)

# --- Радио ---
signal radio_message_started(msg_id: String, speaker: String, text: String, audio: String)
signal radio_message_finished(msg_id: String)
signal radio_frequency_changed(freq: float)

# --- Находки / предметы ---
signal document_found(doc_id: String)
signal photo_found(photo_id: String)
signal recording_found(rec_id: String)
signal item_added(item_id: String, count: int)
signal item_used(item_id: String)

# --- Механики ---
signal flashlight_charge_changed(percent: float)
signal puzzle_solved(puzzle_id: String)
signal interactable_focused(prompt: String)
signal interactable_unfocused()
signal power_state_changed(is_on: bool)

# --- Взаимодействие (W1.4) ---
signal interaction_performed(target_id: String, action: String)
signal interaction_blocked(target_id: String, reason: String)
signal door_state_changed(door_id: String, state: String)
signal inspection_requested(title: String, body: String)
signal inspection_closed()

# --- Противник / события ---
signal enemy_event(event_id: String)

# --- UI / диалоги ---
signal subtitle_requested(speaker: String, text: String, duration: float)
signal ending_reached(ending_id: String)

# --- Сохранение ---
signal request_autosave(reason: String)
signal game_saved(slot: int)
signal game_loaded(slot: int)
