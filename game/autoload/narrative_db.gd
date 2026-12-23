extends Node
## NarrativeDB — read-only реестр нарративных данных (W2.7).
## ARCHITECTURE §2/§3: autoload, грузит JSON из `data/` до `Game`, чтобы
## `Game.key_documents_total` заполнялся из данных (закрывает риск RK-15:
## без total условие `documents_key` и концовка «03:17» недостижимы).
##
## Прогресс не хранит: находки документов живут в `Game`
## (`examined:<doc_id>`, `found_key_documents`) и сериализуются его
## `get_state()/set_state()` (GDD §10.3 «Найденные документы»).
## Контент — только принятый ранее (мир W1.3/W1.4) и дословные факты GDD;
## значения головоломок W2.5/W2.6 не утверждены (Q-3) и здесь не появляются.
##
## **Ограничение B-6 (не решён пользователем):** GDD §8.3 требует «найти все
## важные документы», но полный перечень важных документов канон не задаёт.
## Поэтому `get_key_documents_total()` — это только факт данных (сколько записей
## помечено `key_document` в принятом контенте W1.3/W1.4), а НЕ канонический
## полный набор: NarrativeDB намеренно не применяет его к
## `Game.key_documents_total` (нет метода применения), условие `documents_key`
## (W2.3) и концовка «03:17» остаются недостижимы, риск RK-15 открыт.
## Подключение выполнится отдельным решением после ответа на B-6.

const ItemScript := preload("res://narrative/narrative_item.gd")
const DOCUMENTS_PATH := "res://data/documents.json"
const PHOTOS_PATH := "res://data/photos.json"
const RECORDINGS_PATH := "res://data/recordings.json"

var _documents: Dictionary = {}
var _photos: Dictionary = {}
var _recordings: Dictionary = {}
var _doc_order: Array[String] = []
var _photo_order: Array[String] = []
var _rec_order: Array[String] = []

func _ready() -> void:
	load_all()

# --- Загрузка ---

func load_all() -> void:
	_apply(_read(DOCUMENTS_PATH, "documents"), _read(PHOTOS_PATH, "photos"),
			_read(RECORDINGS_PATH, "recordings"))

## Тест-хук (как у QuestSystem/RadioSystem): подмена данных без диска,
## `null` — вернуть реальные данные.
func load_data_for_test(data: Variant) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		load_all()
		return
	var d: Dictionary = data
	_apply(d.get("documents", []), d.get("photos", []), d.get("recordings", []))

func _read(path: String, key: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_warning("NarrativeDB: файл не найден '%s'" % path)
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		push_warning("NarrativeDB: '%s' — не словарь JSON" % path)
		return []
	return (parsed as Dictionary).get(key, [])

func _apply(documents: Variant, photos: Variant, recordings: Variant) -> void:
	_documents = _index(documents, ItemScript.KIND_DOCUMENT, _doc_order)
	_photos = _index(photos, ItemScript.KIND_PHOTO, _photo_order)
	_recordings = _index(recordings, ItemScript.KIND_RECORDING, _rec_order)

func _index(list: Variant, kind: String, order: Array[String]) -> Dictionary:
	var out: Dictionary = {}
	order.clear()
	if typeof(list) != TYPE_ARRAY:
		return out
	for entry: Variant in list:
		var item: NarrativeItem = ItemScript.from_data(entry, kind)
		if not item.is_valid():
			push_warning("NarrativeDB: запись '%s' без id пропущена" % kind)
			continue
		if out.has(item.id):
			push_warning("NarrativeDB: дубликат id '%s' пропущен" % item.id)
			continue
		out[item.id] = item
		order.append(item.id)
	return out

# --- Read-only доступ ---

func is_loaded() -> bool:
	return not _documents.is_empty()

func get_document(id: String) -> NarrativeItem:
	return _documents.get(id, null)

func get_documents() -> Array:
	return _collect(_documents, _doc_order)

func get_documents_by_room(room: String) -> Array:
	var out: Array = []
	for id: String in _doc_order:
		var item: NarrativeItem = _documents.get(id)
		if item != null and item.room == room:
			out.append(item)
	return out

func get_photo(id: String) -> NarrativeItem:
	return _photos.get(id, null)

func get_photos() -> Array:
	return _collect(_photos, _photo_order)

func get_recording(id: String) -> NarrativeItem:
	return _recordings.get(id, null)

func get_recordings() -> Array:
	return _collect(_recordings, _rec_order)

func get_ids(kind: String) -> Array[String]:
	match kind:
		ItemScript.KIND_DOCUMENT:
			return _doc_order.duplicate()
		ItemScript.KIND_PHOTO:
			return _photo_order.duplicate()
		ItemScript.KIND_RECORDING:
			return _rec_order.duplicate()
		_:
			return [] as Array[String]

## Структурные данные (payload) документа — для будущих головоломок (W2.5).
func get_payload(id: String, key: String, default: Variant = null) -> Variant:
	var item: NarrativeItem = _documents.get(id, null)
	if item == null:
		return default
	return item.get_payload(key, default)

func get_counts() -> Dictionary:
	return {"documents": _documents.size(), "photos": _photos.size(),
			"recordings": _recordings.size()}

# --- Ключевые документы (GDD §8.3, условие documents_key W2.3) ---

func get_key_document_ids() -> Array[String]:
	var out: Array[String] = []
	for id: String in _doc_order:
		var item: NarrativeItem = _documents.get(id)
		if item != null and item.key_document:
			out.append(id)
	return out

## Факт данных (не канонический total §8.3 — см. ограничение B-6 в шапке).
func get_key_documents_total() -> int:
	return get_key_document_ids().size()

func _collect(source: Dictionary, order: Array[String]) -> Array:
	var out: Array = []
	for id: String in order:
		var item: Variant = source.get(id)
		if item != null:
			out.append(item)
	return out
