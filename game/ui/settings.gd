class_name ShiftSettings
extends RefCounted

const PATH := "user://settings.cfg"
const DEFAULTS := {"resolution": 1, "window": 0, "vsync": true, "fps": 1,
	"quality": 1, "brightness": 1.0, "fov": 75.0, "mouse": 2.0, "volume": 0.8, "voice": 0.85, "antialias": 0, "hud": 0, "mini_map": true, "menu_motion": true, "subtitles": true, "subtitle_size": 19.0, "thoughts": true, "reticle": false, "fps_counter": false, "hand_motion": 0.8}
const RESOLUTIONS := [Vector2i(1280,720), Vector2i(1600,900), Vector2i(1920,1080),
	Vector2i(2560,1440), Vector2i(3840,2160)]
const LIMITS := [30, 60, 120, 144, 0]
var values: Dictionary = DEFAULTS.duplicate()

func read() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	for key: String in DEFAULTS:
		var v: Variant = cfg.get_value("settings", key, DEFAULTS[key])
		if typeof(v) == typeof(DEFAULTS[key]):
			values[key] = v
	values["resolution"] = clampi(values["resolution"], 0, RESOLUTIONS.size()-1)
	values["window"] = clampi(values["window"], 0, 1)
	values["fps"] = clampi(values["fps"], 0, LIMITS.size()-1)
	values["quality"] = clampi(values["quality"], 0, 2)
	values["antialias"] = clampi(values["antialias"],0,3)
	values["hud"] = clampi(values["hud"],0,2)
	for key: String in ["brightness", "fov", "mouse", "volume", "voice", "subtitle_size", "hand_motion"]:
		if not is_finite(float(values[key])):
			values[key] = DEFAULTS[key]
	values["brightness"] = clampf(values["brightness"], 0.65, 1.25)
	values["fov"] = clampf(values["fov"], 65, 100)
	values["mouse"] = clampf(values["mouse"], 0.5, 4)
	values["volume"] = clampf(values["volume"], 0, 1)
	values["voice"] = clampf(values["voice"], 0, 1)
	values["subtitle_size"] = clampf(values["subtitle_size"],16,26)
	values["hand_motion"] = clampf(values["hand_motion"],0,1)

func save() -> Error:
	var cfg := ConfigFile.new()
	for key: String in values:
		cfg.set_value("settings", key, values[key])
	return cfg.save(PATH)

func apply(main: Node, display := true) -> void:
	var root := main.get_tree().root
	if display and DisplayServer.get_name() != "headless":
		var fullscreen: bool = values["window"] == 1
		root.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
		if not fullscreen:
			var screen := DisplayServer.screen_get_usable_rect(root.current_screen)
			root.size = (RESOLUTIONS[values["resolution"]] as Vector2i).min(screen.size - Vector2i(32,64))
			root.position = screen.position + (screen.size-root.size)/2
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values["vsync"] else DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = LIMITS[values["fps"]]
	var quality: int = values["quality"]
	root.scaling_3d_scale = [0.8, 1.0, 1.0][quality]
	var aa: int = values["antialias"]
	var can_taa := RenderingServer.get_rendering_device() != null
	root.use_taa = can_taa and (aa == 3 or (aa == 0 and quality == 2))
	root.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if aa == 1 or root.use_taa else Viewport.SCREEN_SPACE_AA_FXAA
	root.msaa_3d = Viewport.MSAA_DISABLED
	root.texture_mipmap_bias = -0.1 if root.use_taa else 0.0
	var player := main.get_node_or_null("Player") as PlayerController
	if player != null:
		player.mouse_sensitivity = values["mouse"]
		player.get_camera().fov = values["fov"]
	var world := main.get_node_or_null("Station/StationEnvironment") as WorldEnvironment
	if world != null:
		var env := world.environment
		env.adjustment_brightness = values["brightness"]
		env.ssao_enabled = quality > 0
		env.volumetric_fog_enabled = quality == 2
		env.ssil_enabled = quality == 2 and RenderingServer.get_rendering_device() != null
		env.ssil_intensity = 0.6
	var hud := main.get_node_or_null("Hud") as Hud
	if hud != null:
		hud.mode = values["hud"]
		hud.show_minimap = values["mini_map"]
		hud.show_fps = values["fps_counter"]
		hud.show_reticle = values["reticle"]
		hud._apply_visibility()
	var subs := main.get_node_or_null("Subtitles")
	if subs != null:
		subs.captions_enabled = values["subtitles"]
		subs.caption_size = int(values["subtitle_size"])
	var held := main.get_node_or_null("HeldItems") as HeldItems
	if held != null: held.motion_strength = values["hand_motion"]
	var thoughts := main.get_node_or_null("CharacterVoice") as CharacterVoice
	if thoughts != null: thoughts.enabled = values["thoughts"]
	var volume: float = values["volume"]
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))
	AudioServer.set_bus_mute(0, volume <= 0.001)

	var voice_bus := AudioServer.get_bus_index("Voice")
	if voice_bus >= 0:
		AudioServer.set_bus_volume_db(voice_bus, linear_to_db(maxf(values["voice"], 0.001)))
		AudioServer.set_bus_mute(voice_bus, values["voice"] <= 0.001)
