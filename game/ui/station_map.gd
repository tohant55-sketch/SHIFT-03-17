class_name StationMap
extends CanvasLayer
## Pausing map derived from the same coordinates as the playable station.
const L := preload("res://world/station_layout.gd")
var _player: PlayerController
var _root: Control
var _plan: MapDrawing
var _floor: Button
var _yard: Button
var _opened := false

func bind(player: PlayerController) -> void:
	_player = player
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 45
	_root = Control.new()
	add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.hide()
	var bg := ColorRect.new()
	bg.color = Color(0.019,0.030,0.036,0.97)
	_root.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	_root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",14)
	margin.add_child(column)
	var bar := HBoxContainer.new()
	column.add_child(bar)
	var title := Label.new()
	title.text = "ПЛАН СТАНЦИИ № 17"
	title.add_theme_font_size_override("font_size",32)
	title.add_theme_color_override("font_color",Color(0.87,0.89,0.84))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(title)
	_floor = _button(bar,"Здание",func(): _mode(false))
	_yard = _button(bar,"Территория",func(): _mode(true))
	_button(bar,"Закрыть  [M]",close)
	var content := HBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",24)
	column.add_child(content)
	_plan = MapDrawing.new()
	_plan.player = _player
	_plan.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_plan.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(_plan)
	var info := VBoxContainer.new()
	info.custom_minimum_size.x = 280
	info.add_theme_constant_override("separation",12)
	content.add_child(info)
	var heading := Label.new()
	heading.text = "ТЕКУЩАЯ ЗАДАЧА"
	heading.add_theme_color_override("font_color",Color(0.81,0.69,0.46))
	info.add_child(heading)
	var goal := Label.new()
	goal.name = "Goal"
	goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal.add_theme_font_size_override("font_size",19)
	info.add_child(goal)
	var location := Label.new()
	location.name = "Location"
	location.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(location)
	var legend := Label.new()
	legend.text = "●   Цель (золотой маркер)\n▶   Ваше положение\n━   Доступный проход\n━   Запертая дверь (красный)\n◆   Метеопост (на территории)\n✓   Показания записаны"
	legend.add_theme_color_override("font_color",Color(0.68,0.77,0.76))
	legend.add_theme_font_size_override("font_size",16)
	info.add_child(legend)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(spacer)
	var report := Label.new()
	report.name = "Report"
	report.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(report)
	_goal = goal
	_location = location
	_report = report

var _goal: Label
var _location: Label
var _report: Label

func _button(host: Control, caption: String, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = caption
	btn.add_theme_font_size_override("font_size",17)
	for state: String in ["normal","hover","pressed","disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.13,0.20,0.20) if state in ["hover","pressed"] else Color(0.06,0.10,0.12)
		style.border_color = Color(0.71,0.62,0.43) if state == "disabled" else Color(0.25,0.39,0.39)
		style.set_border_width_all(1)
		style.set_corner_radius_all(3)
		btn.add_theme_stylebox_override(state,style)
	btn.custom_minimum_size = Vector2(130,42)
	btn.pressed.connect(action)
	host.add_child(btn)
	return btn

func _mode(outside: bool) -> void:
	_plan.outside = outside
	_floor.disabled = not outside
	_yard.disabled = outside
	_plan.queue_redraw()

func open() -> void:
	if _opened or not _player.active or get_tree().paused:
		return
	_opened = true
	_goal.text = ShiftGuide.goal()
	_location.text = "Вы: " + ShiftGuide.room_name(_player.global_position)
	var count := 0
	for id: String in WeatherPost.POSITIONS:
		if Game.has_flag("read:" + id): count += 1
	_report.text = "Метеосводка: %d / 3 поста\n%s" % [count,"Отправлена" if Game.has_flag("weather_report_sent") else "Не отправлена"]
	_mode(not SnowTerrain.BUILDING.has_point(Vector2(_player.global_position.x,_player.global_position.z)))
	_player.set_active(false)
	get_tree().paused = true
	_root.show()

func close() -> void:
	if not _opened: return
	_opened = false
	_root.hide()
	get_tree().paused = false
	_player.set_active(true)

func is_open() -> bool:
	return _opened

func _input(event: InputEvent) -> void:
	if _opened and (event.is_action_pressed("station_map") or event.is_action_pressed("pause")):
		close()
		get_viewport().set_input_as_handled()

class MapDrawing extends Control:
	const ROOM_LABELS := {"radio":"Радиорубка","archive":"Архив","generator":"Генераторная","corridor":"Коридор","living":"Жилой блок","vestibule":"Тамбур","workshop":"Мастерская"}
	const INK := Color(0.65,0.77,0.76)
	const GOLD := Color(0.87,0.73,0.47)
	var player: PlayerController
	var outside := false
	var _scale := 1.0
	var _center := Vector2.ZERO

	func _ready() -> void:
		resized.connect(queue_redraw)

	func _point(v: Vector2) -> Vector2:
		return _center + v*_scale

	func _rect(r: Rect2) -> Rect2:
		return Rect2(_point(r.position),r.size*_scale)

	func _caption(p: Vector2, text: String, color: Color, font_size := 16) -> void:
		var font := get_theme_default_font()
		var width := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
		draw_string(font,p-Vector2(width/2.0,-5),text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.039,0.066,0.072))
		_center = size*0.5
		_scale = minf((size.x-52)/(64 if outside else 26),(size.y-52)/(64 if outside else 18))
		if _scale <= 0.0: return
		var grid := 5 if outside else 2
		for i in range(-30 if outside else -12,31 if outside else 13,grid):
			draw_line(_point(Vector2(i,-30 if outside else -8)),_point(Vector2(i,30 if outside else 8)),Color(0.14,0.25,0.26,0.50),1)
		for j in range(-30 if outside else -8,31 if outside else 9,grid):
			draw_line(_point(Vector2(-30 if outside else -12,j)),_point(Vector2(30 if outside else 12,j)),Color(0.14,0.25,0.26,0.50),1)
		if outside: _draw_yard()
		else: _draw_floor()
		var north := Vector2(size.x-34,28)
		draw_line(north+Vector2(0,20),north,INK,2,true)
		draw_colored_polygon(PackedVector2Array([north,north+Vector2(-5,9),north+Vector2(5,9)]),INK)
		_caption(north+Vector2(0,-12),"С",INK,14)
		if not is_instance_valid(player): return
		var pos := Vector2(player.global_position.x,player.global_position.z)
		if not outside and not SnowTerrain.BUILDING.has_point(pos):
			_caption(Vector2(size.x/2,size.y-17),"Вы снаружи · выберите «Территория»",GOLD,16)
			return
		var target := ShiftGuide.target(player)
		if target:
			var dest := Vector2(target.global_position.x,target.global_position.z)
			if outside or SnowTerrain.BUILDING.has_point(dest):
				var mark := _point(dest)
				draw_circle(mark,9,Color("182228"))
				draw_arc(mark,8,0,TAU,24,GOLD,2,true)
				draw_circle(mark,4,GOLD)
			else:
				_caption(Vector2(size.x/2,size.y-17),"Цель снаружи · выберите «Территория»",GOLD,16)
		var p := _point(pos)
		var heading := -player.global_basis.z
		var v := Vector2(heading.x,heading.z).normalized()
		draw_circle(p,12,Color(0.07,0.12,0.13))
		draw_arc(p,12,0,TAU,32,GOLD,1.4,true)
		draw_colored_polygon(PackedVector2Array([p+v*11,p-v*7+v.orthogonal()*6,p-v*7-v.orthogonal()*6]),GOLD)

	func _draw_floor() -> void:
		for id: String in L.ROOMS:
			var r := _rect(L.room_rect(id))
			draw_rect(r,Color(0.095,0.15,0.16) if id!="archive" else Color(0.16,0.15,0.12))
			draw_rect(r,INK,false,1.5)
			_caption(r.get_center(),ROOM_LABELS[id],INK,14 if id=="archive" or id=="vestibule" else 16)
		for door: Dictionary in L.DOORWAYS:
			var hor: bool = door["axis"] == "x"
			var c := Vector2(door["pos"],door["at"]) if hor else Vector2(door["at"],door["pos"])
			var extent := (Vector2.RIGHT if hor else Vector2.DOWN) * float(door["w"])*0.5
			var locked: bool = door["locked"]
			for node in get_tree().get_nodes_in_group("interactables"):
				if node is Door and node.interactable_id == door["id"] and player.get_parent().is_ancestor_of(node):
					locked = node.state == Door.DoorState.LOCKED
					break
			draw_line(_point(c-extent),_point(c+extent),Color(0.82,0.40,0.34) if locked else Color(0.73,0.81,0.71),4,true)

	func _draw_yard() -> void:
		draw_rect(_rect(Rect2(-30,-30,60,60)),INK,false,2)
		draw_rect(_rect(SnowTerrain.BUILDING),Color(0.19,0.27,0.28))
		draw_rect(_rect(SnowTerrain.BUILDING),INK,false,2)
		_caption(_point(Vector2.ZERO),"СТАНЦИЯ",INK)
		_caption(_point(Vector2(L.TOWER_POS.x,L.TOWER_POS.z-2)),"Вышка",INK,14)
		draw_circle(_point(Vector2(L.TOWER_POS.x,L.TOWER_POS.z)),5,INK)
		draw_circle(_point(Vector2(L.TANK_POS.x,L.TANK_POS.z)),6,INK)
		_caption(_point(Vector2(L.TANK_POS.x,L.TANK_POS.z-2)),"Топливо",INK,14)
		for id: String in WeatherPost.POSITIONS:
			var p3: Vector3 = WeatherPost.POSITIONS[id]
			var pp := _point(Vector2(p3.x,p3.z))
			var seen := Game.has_flag("read:"+id)
			draw_colored_polygon(PackedVector2Array([pp+Vector2(0,-7),pp+Vector2(7,0),pp+Vector2(0,7),pp+Vector2(-7,0)]),Color(0.55,0.82,0.64) if seen else GOLD)
			_caption(pp+Vector2(0,19),{"weather_temp":"Температура","weather_pressure":"Давление","weather_wind":"Ветер"}[id],INK,14)
