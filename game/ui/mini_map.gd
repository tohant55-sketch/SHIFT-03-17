class_name MiniMap
extends Control
## North-up local plan. Door apertures and goal positions come from the playable world.
const L := preload("res://world/station_layout.gd")
const AMBER := Color("f6bf66")
const ICE := Color("95c8c9")
var player: PlayerController
var target: Node3D
var doors := {}
var center: Vector2
var pos: Vector2
var scale_m := 9.0
var refresh := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_right = -24
	offset_bottom = -44
	offset_left = -258
	offset_top = -213

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(player): return
	refresh -= delta
	if refresh <= 0:
		refresh = 0.23
		target = ShiftGuide.target(player)
		if doors.is_empty():
			for item in get_tree().get_nodes_in_group("interactables"):
				if item is Door and player.get_parent().is_ancestor_of(item): doors[item.interactable_id] = item
	queue_redraw()

func local_point(v: Vector2) -> Vector2:
	return center+(v-pos)*scale_m

func _draw() -> void:
	if not is_instance_valid(player): return
	center = size*0.5
	pos = Vector2(player.global_position.x,player.global_position.z)
	scale_m = 9.8 if SnowTerrain.BUILDING.has_point(pos) else 4.7
	draw_rect(Rect2(Vector2.ZERO,size),Color("0a161de0"))
	for i in range(-30,31,5):
		draw_line(local_point(Vector2(i,-30)),local_point(Vector2(i,30)),Color("28434a88"))
		draw_line(local_point(Vector2(-30,i)),local_point(Vector2(30,i)),Color("28434a88"))
	for id: String in L.ROOMS:
		var r := L.room_rect(id)
		var rect := Rect2(local_point(r.position),r.size*scale_m)
		draw_rect(rect,Color("36565a") if r.has_point(pos) else Color("203238"))
		draw_rect(rect,Color("728989"),false,1.3)
	for d: Dictionary in L.DOORWAYS:
		var along: bool = d.axis=="x"
		var c := local_point(Vector2(d.pos,d.at) if along else Vector2(d.at,d.pos))
		var e := (Vector2.RIGHT if along else Vector2.DOWN)*float(d.w)*scale_m*0.48
		var door := doors.get(d.id) as Door
		draw_line(c-e,c+e,Color("da735d") if door and door.state == Door.DoorState.LOCKED else ICE,3.0)
	if is_instance_valid(target):
		var dest := Vector2(target.global_position.x,target.global_position.z)
		var diff := local_point(dest)-center
		var factor := maxf(absf(diff.x)/(center.x-12),absf(diff.y)/(center.y-12))
		var mark := center+diff/maxf(1.0,factor)
		if factor>1:
			var v := diff.normalized()
			draw_colored_polygon(PackedVector2Array([mark+v*7,mark-v*4+v.orthogonal()*6,mark-v*4-v.orthogonal()*6]),AMBER)
		else:
			draw_arc(mark,7,0,TAU,24,AMBER,2,true)
			draw_circle(mark,3,AMBER)
		draw_string(get_theme_default_font(),Vector2(9,size.y-9),"%d м" % ceili(pos.distance_to(dest)),HORIZONTAL_ALIGNMENT_LEFT,-1,14,AMBER)
	var forward := -player.global_basis.z
	var dir := Vector2(forward.x,forward.z).normalized()
	draw_circle(center,9,Color("0b1922"))
	draw_colored_polygon(PackedVector2Array([center+dir*9,center-dir*6+dir.orthogonal()*6,center-dir*3,center-dir*6-dir.orthogonal()*6]),Color("f1faf9"))
	draw_rect(Rect2(Vector2.ONE,size-Vector2.ONE*2),Color("749193ab"),false,1)
	draw_string(get_theme_default_font(),Vector2(size.x-22,19),"С",HORIZONTAL_ALIGNMENT_LEFT,-1,14,ICE)
