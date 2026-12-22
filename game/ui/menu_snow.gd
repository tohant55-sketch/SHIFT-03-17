class_name MenuSnow
extends Control
## Wind speed varies gently, with independent flake depths and no camera shake.
var time := 0.0
var seeds: Array[Vector3] = []
var photo: TextureRect

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 317
	for i in 168: seeds.append(Vector3(rng.randf(),rng.randf(),rng.randf_range(0.25,1.0)))

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	time += minf(delta,0.06)
	photo.pivot_offset = size*0.5
	photo.scale = Vector2.ONE*(1.042+0.013*sin(time*0.13))
	photo.position = Vector2(0.008*size.x*sin(time*0.19),0)
	queue_redraw()

func _draw() -> void:
	for seed in seeds:
		var t := time*(0.25+seed.z)
		var x := fposmod(seed.x*size.x-32*t+14*sin(seed.y*19+t*0.8),size.x+12)-6
		var y := fposmod(seed.y*size.y+61*t,size.y+12)-6
		var p := Vector2(x,y)
		draw_line(p,p+Vector2(-1,2.2)*seed.z,Color(0.78,0.87,0.94,seed.z*0.36),0.6+seed.z,true)
	var font := get_theme_default_font()
	var anchor := size-Vector2(234,47)
	draw_string(font,anchor+Vector2(0,-25),"ЭФИР    /    СТАНЦИЯ 17",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("c4d2cc"))
	for i in 42:
		var height := 1.0+absf(sin(i*0.43+time*2)*cos(i*0.2-time))*9
		var p := anchor+Vector2(i*4,0)
		draw_line(p-Vector2.DOWN*height,p+Vector2.DOWN*height,Color("d4b37b"),1.5)
