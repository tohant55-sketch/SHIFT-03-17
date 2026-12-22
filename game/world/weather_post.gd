class_name WeatherPost
extends RefCounted
## Метеорологические приборы: показания читаются в мире, а отчёт нужно заполнить в радиорубке.
const FACTORY := preload("res://interaction/interactable_factory.gd")
const KIT := preload("res://world/blockout_kit.gd")
const READINGS := {
	"weather_temp": ["Температурный пост", "Западная метеобудка у станции", "−18 °C", "Столбик остановился на −18 °C. Внизу видна отметка поверки: 17.02.2016.", ["−23 °C", "−18 °C", "−12 °C"]],
	"weather_pressure": ["Барометр", "У служебного выхода", "1014 гПа", "Давление 1014 гПа. Стрелка чуть дрожит, но не сдвигается. На крышке: «проверить часы обоих постов».", ["1004 гПа", "1014 гПа", "1024 гПа"]],
	"weather_wind": ["Анемометр", "На южной стороне вышки", "7 м/с", "Ветер 7 м/с. На корпусе царапина: «в 03:17 показания остановятся».", ["3 м/с", "7 м/с", "12 м/с"]],
}
const POSITIONS := {
	"weather_temp": Vector3(-16.5, 0, 7.5),
	"weather_pressure": Vector3(15.1, 0, 4.5),
	"weather_wind": Vector3(-19.0, 0, -11.2),
}

static func build(host: Node3D, body: StaticBody3D, mats: StationMaterials) -> void:
	for id: String in POSITIONS:
		var p: Vector3 = POSITIONS[id]
		var data: Array = READINGS[id]
		var metal := mats.get_mat("metal_painted")
		var dark := mats.get_mat("metal_dark")
		KIT.box(host, body, Vector3(0.58, 0.18, 0.55), p + Vector3(0,0.07,0), mats.get_mat("floor_metal"))
		KIT.pipe(host, p + Vector3(0,0.14,0), p + Vector3(0,1.22,0), 0.065, dark)
		var instrument := FACTORY.examinable(host, p + Vector3(0,1.36,0), Vector3(0.5,0.42,0.26),
			Color(0.27,0.34,0.31), id, data[0], data[3], "", false, true)
		instrument.use_custom_visual()
		KIT.decor(instrument, Vector3(0.54,0.44,0.28), Vector3.ZERO, metal)
		KIT.decor(instrument, Vector3(0.40,0.21,0.025), Vector3(0,0.025,0.146), dark)
		PropKit.print_on(instrument, data[2], Vector3(0,0.04,0.163), Vector3.ZERO, 0.0016, Color(0.76,0.84,0.65))
		PropKit.print_on(instrument, "ПОСТ 17", Vector3(0,-0.13,0.154), Vector3.ZERO, 0.0009, Color(0.7,0.74,0.67))
		for x in [-0.23,0.23]:
			KIT.decor(instrument, Vector3(0.07,0.035,0.04), Vector3(x,0.19,0.15), dark)
		# Ветрозащитный козырёк, приборы не светятся на всю территорию.
		PropKit.part(instrument, Vector3(0.68,0.06,0.46), Vector3(0,0.25,0.04), mats.get_mat("snow"))
		if id == "weather_wind":
			var rotor := Node3D.new()
			rotor.position = Vector3(0,0.57,0)
			instrument.add_child(rotor)
			KIT.pipe(instrument, Vector3(0,0.28,0), Vector3(0,0.57,0), 0.022, dark)
			for i in range(3):
				var t := float(i) * TAU / 3.0
				var endpoint := Vector3(cos(t),0,sin(t)) * 0.24
				KIT.pipe(rotor, Vector3.ZERO, endpoint, 0.014, dark)
				var cap := MeshInstance3D.new()
				var sphere := SphereMesh.new()
				sphere.radius = 0.077
				sphere.height = 0.10
				cap.mesh = sphere
				cap.material_override = metal
				cap.position = endpoint
				rotor.add_child(cap)
			var tween := rotor.create_tween().set_loops()
			tween.tween_property(rotor, "rotation:y", TAU, 1.7).from(0.0)
		# Distinctive instrument housings and physical labels, no floating HUD icons.
		if id == "weather_temp":
			for i in range(5):
				KIT.decor(instrument, Vector3(0.055,0.037,0.25), Vector3(-0.299,-0.16+i*0.075,0), mats.get_mat("snow"))
				KIT.decor(instrument, Vector3(0.055,0.037,0.25), Vector3(0.299,-0.16+i*0.075,0), mats.get_mat("snow"))
		elif id == "weather_pressure":
			for x: float in [-0.20,0.20]:
				KIT.pipe(instrument,Vector3(x,-0.17,-0.17),Vector3(x,-0.17,0.14),0.022,dark)
		PropKit.print_on(instrument, data[0].to_upper(), Vector3(0,0.17,0.156), Vector3.ZERO, 0.00072, Color(0.69,0.78,0.73))

static func collected() -> bool:
	for id: String in READINGS:
		if not Game.has_flag("read:" + id):
			return false
	return true

static func validate(values: Array) -> bool:
	if values.size() != READINGS.size():
		return false
	var i := 0
	for id: String in READINGS:
		if values[i] != READINGS[id][2]:
			return false
		i += 1
	return true
