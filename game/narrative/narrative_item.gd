class_name NarrativeItem
extends RefCounted
## NarrativeItem — рантайм-обёртка записи нарративных данных (W2.7).
## ARCHITECTURE §2: `narrative/` — рантайм-обёртки документов/фото/аудиозаписей.
##
## Обёртка read-only и не хранит прогресс: факт находки живёт в `Game`
## (флаг `examined:<id>` и `found_key_documents`, контракт Examinable W1.4).
## Осмотр объектов в мире выполняется Examinable (W1.4); `request_view()` —
## просмотр записи из данных/журнала (журнал-UI — W2.2) через тот же сигнал.

const KIND_DOCUMENT := "document"
const KIND_PHOTO := "photo"
const KIND_RECORDING := "recording"

var kind: String = KIND_DOCUMENT
var id: String = ""
var node_id: String = ""
var document_id: String = ""
var title: String = ""
var text: String = ""
var room: String = ""
var chapter: String = ""
var audio: String = ""
var canon: String = ""
var key_document: bool = false
var payload: Dictionary = {}
var data: Dictionary = {}

## Строит обёртку из записи данных. Пустая/некорректная запись → невалидный item.
static func from_data(entry: Variant, kind_hint: String = "") -> NarrativeItem:
	var item := NarrativeItem.new()
	if typeof(entry) != TYPE_DICTIONARY:
		return item
	var d: Dictionary = entry
	item.data = d.duplicate(true)
	item.kind = str(d.get("type", kind_hint))
	if item.kind == "":
		item.kind = kind_hint
	item.id = str(d.get("id", ""))
	item.node_id = str(d.get("node_id", ""))
	item.document_id = str(d.get("document_id", ""))
	item.title = str(d.get("title", ""))
	item.text = str(d.get("text", d.get("description", "")))
	item.room = str(d.get("room", ""))
	item.chapter = str(d.get("chapter", ""))
	item.audio = str(d.get("audio", ""))
	item.canon = str(d.get("canon", ""))
	item.key_document = _to_bool(d.get("key_document", false))
	var pl: Variant = d.get("payload", {})
	if typeof(pl) == TYPE_DICTIONARY:
		item.payload = (pl as Dictionary).duplicate(true)
	return item

## bool из JSON-примитива: bool/int/float/строка «1|true|on|вкл» (устойчиво к данным).
static func _to_bool(value: Variant) -> bool:
	match typeof(value):
		TYPE_BOOL:
			return value as bool
		TYPE_INT, TYPE_FLOAT:
			return int(value) != 0
		TYPE_STRING:
			var s := str(value).strip_edges().to_lower()
			return s == "1" or s == "true" or s == "on" or s == "вкл"
		_:
			return false

func is_valid() -> bool:
	return id != ""

## Найден ли документ/фото/запись: флаг `examined:<id>` в `Game` (контракт W1.4).
func is_found(game: Node) -> bool:
	if game == null or id == "" or not game.has_method("has_flag"):
		return false
	return bool(game.call("has_flag", "examined:" + id))

## Форма записи журнала — та же, что эмитит Examinable (W1.4/W2.2).
func to_journal_entry() -> Dictionary:
	return {"id": id, "title": title, "text": text, "key": key_document}

## Просмотр записи из данных/журнала: тот же сигнал, что использует InspectPanel.
func request_view(bus: Node) -> bool:
	if bus == null or id == "" or not bus.has_signal("inspection_requested"):
		return false
	bus.emit_signal("inspection_requested", title, text)
	return true

## Структурные данные записи (для будущих головоломок, например W2.5).
func get_payload(key: String, default: Variant = null) -> Variant:
	return payload.get(key, default)

func get_field(field: String, default: Variant = null) -> Variant:
	return data.get(field, default)
