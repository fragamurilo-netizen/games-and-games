extends Node

const House := preload("res://scripts/reality/view/house.gd")
const Plan := preload("res://scripts/reality/sim/plan.gd")
var failures := 0
var checks := 0


func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FALHA ", title)


func _ready() -> void:
	var h := House.new()
	check(h.sunlight() == Vector4.ZERO, "sem sol antes da construção")
	add_child(h)
	h.build(Plan.load_layout())
	var gear := h.pool_gear
	var signals := []
	for hour in [6.0, 10.0, 12.5, 17.4, 22.0]:
		h.set_daylight(hour)
		var light := h.sunlight()
		var direction := Vector3(light.x, light.y, light.z)
		check(direction.is_equal_approx(h.sun.basis.z), "mesma direção do sol")
		# de noite a mesma luz é a lua, que o céu desenha noutro ponto
		check(h._lua or direction.is_equal_approx(h._sky.get_shader_parameter("sol_dir")), "disco solar")
		check(h._water.get_shader_parameter("sol_direto") == light, "lâmina de água")
		check(gear._tile.get_shader_parameter("sol_direto") == light, "caústicas")
		signals.append(light)
	check(signals[1].x > 0.0 and signals[3].x < 0.0, "leste/oeste")
	check(signals[2].w > 0.84 and signals[4].w == 0.0, "meio-dia e noite")
	h.set_daylight(12.5)
	h.jump_weather({"tipo": "nublado", "nuvem": 1.0, "chuva": 0.0, "nevoa": 0.0})
	check(is_zero_approx(h.sunlight().w), "sem brilho direto com céu encoberto")
	h.jump_weather({"tipo": "sol", "nuvem": 0.0, "chuva": 0.0, "nevoa": 0.0})
	check(h.sunlight().w > 0.84, "sol na abertura das nuvens")
	var lens := Camera3D.new()
	add_child(lens)
	lens.look_at_from_position(Vector3(26.4, 1.1, 33.3), Vector3(20.6, -0.1, 28.4))
	check(h.pool_mirror._visible(lens, lens.position), "câmera da água")
	lens.look_at_from_position(Vector3(26.4, 1.1, 33.3), Vector3(26.4, 1.1, 35.8))
	check(not h.pool_mirror._visible(lens, lens.position), "suspende reflexo atrás da câmera")
	lens.look_at_from_position(Vector3(23.5, 1.0, 10), Vector3(24, 0, 29))
	check(not h.pool_mirror._visible(lens, lens.position), "suspende reflexo na sala")
	var camera_mask: int = h.get_node("EspelhoAgua").layers
	check(camera_mask == h.PoolReflection.LAYER and (camera_mask & h.EXT_MASK) == 0, "reflexo sem recursão")
	h.set_swimmers([Vector4(20.0, 28.0, 1, 0.0), Vector4(23.0, 28.0, 1, 1.7)], 0.05)
	h.set_swimmers([Vector4(23.0, 28.0, 1, 1.7), Vector4(20.066, 28.0, 1, 0.0)], 0.05)
	check(gear._wakes[0].z == 0.0 and gear._wakes[1].x > 0.98 and gear._wakes[1].z > 0.28, "esteira individual")
	h.set_swimmers([Vector4(24.0, 28.0, 1, 0.0)], 0.05)
	check(gear._wakes[0].z == 0.0, "avanço instantâneo")
	h.splash(Vector3(21.6, 0, 28.5))
	h.set_swimmers([], 0.1)
	h.set_swimmers([], 0.1)
	check(gear._crowns.visible_instance_count == 1 and gear._spray.visible_instance_count > 0, "impacto e gotas")
	for i in 15: h.set_swimmers([], 0.1)
	check(gear._crowns.visible_instance_count == 0 and gear._spray.visible_instance_count == 0, "dissipação")
	gear.rings[1].node.position = gear.rings[0].node.position
	for i in 30: h.set_swimmers([], 0.05)
	check(gear.rings[0].node.position.distance_to(gear.rings[1].node.position) > 0.98, "afastamento das boias")
	check(gear._ring_field[0].x == gear.rings[0].node.position.x, "interação água e boia")
	check(gear._previous.is_empty(), "liberação dos rastros")
	print("Piscina: ", checks, " verificações, ", failures, " falhas.")
	get_tree().quit(1 if failures else 0)
