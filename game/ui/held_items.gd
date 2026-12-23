class_name HeldItems
extends CanvasLayer
## Separate first-person render pass: physically scaled equipment never clips
## through doors, and doesn't obstruct interaction rays or cast false shadows.
var _player: PlayerController
var _flash: FlashlightSystem
var _viewport: SubViewport
var _image: TextureRect
var _rig: Node3D
var _torch: Node3D
var _book: Node3D
var _key: OmniLight3D
var _selected := 1
var motion_strength := 0.8
var _clock := 0.0
var _turn := Vector2.ZERO
var _shown := false
var _base := Vector3(0.156,-0.154,-0.415)

func setup(player: PlayerController, flashlight: FlashlightSystem) -> void:
	_player = player
	_flash = flashlight
	layer = 1
	process_mode = Node.PROCESS_MODE_ALWAYS
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_viewport)
	var camera := Camera3D.new()
	camera.fov = 65
	camera.near = 0.025
	camera.far = 4
	_viewport.add_child(camera)
	camera.make_current()
	var atmosphere := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.63,0.70,0.77)
	env.ambient_light_energy = 0.52
	atmosphere.environment = env
	_viewport.add_child(atmosphere)
	_key = OmniLight3D.new()
	_key.position = Vector3(-0.2,0.5,-0.05)
	_key.omni_range = 1.8
	_key.light_color = Color(0.87,0.91,1.0)
	_key.light_energy = 1.2
	_viewport.add_child(_key)
	_rig = Node3D.new()
	_rig.position = _base
	_viewport.add_child(_rig)
	_torch = (load("res://assets/held/flashlight.glb") as PackedScene).instantiate()
	_book = (load("res://assets/held/notebook.glb") as PackedScene).instantiate()
	_rig.add_child(_torch)
	_rig.add_child(_book)
	_finish_glove(_torch)
	_finish_glove(_book)
	_book.visible = false
	_image = TextureRect.new()
	_image.name = "EquipmentOverlay"
	_image.texture = _viewport.get_texture()
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_SCALE
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_image)
	_image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_image.hide()
	get_viewport().size_changed.connect(_resize)
	_resize()

func _finish_glove(model: Node3D) -> void:
	var materials: Dictionary = {}
	for node in model.find_children("*","MeshInstance3D",true,false):
		var mi := node as MeshInstance3D
		for surface in range(mi.mesh.get_surface_count()):
			var mat := mi.mesh.surface_get_material(surface) as StandardMaterial3D
			if mat == null: continue
			var key := mat.resource_name
			if key not in ["Storm jacket","Ribbed cuff","Work glove canvas","Suede palm"]: continue
			if not materials.has(key):
				var replacement := mat.duplicate() as StandardMaterial3D
				match key:
					"Storm jacket": DetailMaterial.apply(replacement,"rough_linen",12.0,Color(0.19,0.25,0.26),0.35)
					"Ribbed cuff": DetailMaterial.apply(replacement,"rough_linen",25.0,Color(0.13,0.16,0.15),0.55)
					"Work glove canvas": DetailMaterial.apply(replacement,"rough_linen",18.0,Color(0.43,0.45,0.35),0.45)
					"Suede palm": DetailMaterial.apply(replacement,"brown_leather",18.0,Color(0.51,0.43,0.35),0.44)
				materials[key] = replacement
			mi.set_surface_override_material(surface,materials[key])

func _resize() -> void:
	_viewport.size = Vector2i(get_viewport().get_visible_rect().size).max(Vector2i(64,64))

func _input(event: InputEvent) -> void:
	if not _shown:
		return
	if event is InputEventMouseMotion:
		_turn += (event as InputEventMouseMotion).relative * 0.0004
		_turn = _turn.clamp(Vector2(-0.045,-0.045),Vector2(0.045,0.045))
	elif event.is_action_pressed("equip_flashlight") or event.is_action_pressed("flashlight"):
		_select(1)
	elif event.is_action_pressed("equip_notebook"):
		_select(2)
		_flash.turn_off()

func _select(item: int) -> void:
	if _selected == item:
		return
	_selected = item
	_torch.visible = item == 1
	_book.visible = item == 2
	_rig.position.y = _base.y - 0.13

func _process(delta: float) -> void:
	if not is_instance_valid(_player) or _image == null:
		return
	var show_equipment := _player.active and not get_tree().paused and Game.state == Game.State.PLAYING
	if show_equipment != _shown:
		_shown = show_equipment
		_image.visible = _shown
		_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _shown else SubViewport.UPDATE_DISABLED
	if not _shown:
		return
	var speed := Vector2(_player.velocity.x,_player.velocity.z).length()
	_clock += delta * (2.1 + speed * 1.2)
	var walking := minf(speed * 0.0022, 0.0075) * motion_strength
	var goal := _base + Vector3(sin(_clock) * walking, cos(_clock * 2.0) * walking + sin(_clock * 0.5) * 0.0025 * motion_strength, 0)
	if _selected == 2:
		goal += Vector3(-0.035,0.025,-0.055)
	if _player.sprinting:
		goal += Vector3(0.018,-0.060,0.025)
	elif _player.crouching:
		goal += Vector3(-0.008,0.015,-0.006)
	goal += Vector3(-_turn.x * 0.3,_turn.y * 0.25,0) * motion_strength
	_rig.position = _rig.position.lerp(goal, 1.0 - exp(-10.0 * delta))
	_rig.rotation = _rig.rotation.lerp(Vector3(-_turn.y * motion_strength - (0.12 if _player.sprinting else 0.0),0.22-_turn.x * motion_strength,0.025 + sin(_clock)*walking*2.0), 1.0 - exp(-8.0 * delta))
	_turn = _turn.lerp(Vector2.ZERO,1.0 - exp(-8.0 * delta))
	_key.light_energy = move_toward(_key.light_energy, 1.35 if _flash.is_on else 0.85, delta * 4)
