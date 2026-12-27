extends Node

const Props := preload("res://scripts/reality/view/avatar_props.gd")
const Avatar := preload("res://scripts/reality/view/avatar.gd")
const Wardrobe := preload("res://scripts/reality/view/avatar_wardrobe.gd")
const ITEMS := ["protetor", "toalha", "assadeira", "bolo", "fatia_bolo", "migalha", "jarra", "pegar_cafe", "controle", "regador", "mantimentos", "gota", "taco", "faca", "tabua", "pepino", "fatia", "espuma", "garfada", "pente", "estojo", "pincel", "maca"]
const ACTIONS := [["sentado_borda", "protetor", "protetor"], ["sentado_borda", "toalha", "toalha"],
	["em_pe", "abano", ""], ["sentado", "testa", ""], ["sol", "testa", ""], ["nadar", "", ""], ["boiar", "", ""],
	["fornada", "fornada", "assadeira"], ["servir_bolo", "servir_bolo", "bolo"], ["comer", "comer_bolo", "fatia_bolo"],
	["sinuca", "sinuca", "taco"], ["sentado", "sessao", "controle"], ["sentado", "roda_fogo", ""], ["relaxar", "descanso_rede", ""],
	["cafe_passado", "cafe_passado", "jarra"], ["beber", "pegar_cafe", "pegar_cafe"], ["regar", "regar", "regador"],
	["secar_roupa", "secar_roupa", "roupa"], ["recolher_roupa", "recolher_roupa", "roupa"], ["arrumar_mala", "arrumar_mala", "roupa"], ["repor", "repor", "mantimentos"],
	["cozinhar", "lanche", "faca"], ["cozinhar", "refeicao", "frigideira"], ["espelho", "cabelo", "pente"],
	["espelho", "figurino", "pincel"], ["lavar_louca", "", "esponja"], ["lavar_roupa", "guardar_roupa", "roupa"],
	["limpar", "arrumar_cama", "roupa"], ["em_pe", "beliscar", "maca"], ["beber", "taca", "taca"], ["comer", "", "garfo"], ["treinar", "alongar", ""]]
var failures := 0
var checks := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 10: print("FALHA ", what)


func _ready() -> void:
	for id: String in ITEMS:
		for far_view in [false, true]:
			var mesh := Props.mesh(id, far_view)
			var box := mesh.get_aabb()
			check(mesh == Props.mesh(id, far_view) and mesh.get_surface_count() > 0, "malha e cache " + id)
			check(box.is_finite() and box.has_volume() and box.size.length() < (1.47 if id == "taco" else 0.6), "escala em metros " + id)
	Wardrobe.data()
	var rng := RandomNumberGenerator.new()
	rng.seed = 302
	var p := Wardrobe.random_looks("m", 31, rng)
	var actor := Avatar.new()
	add_child(actor)
	actor.setup(p, int(p.semente))
	for i in 600:
		actor._poll_job()
		if actor.ready_body(): break
		await get_tree().process_frame
	if not actor.ready_body():
		check(false, "corpo")
		get_tree().quit(1)
		return
	actor.selected = true
	for hand in [-1, 1]:
		actor.anim.style["mao"] = hand
		for action in ACTIONS:
			var st := {"pos": Vector3.ZERO, "pose": action[0], "yaw": 0.0, "emotion": "neutro", "seat": 0.45, "prop": action[1]}
			var visible := {}
			for i in 58:
				st.warp = i == 0
				actor.tick(st, 0.05, 0.05)
				for item: Array in actor.anim.items:
					visible[item[0]] = true
					if item[1] is Transform3D:
						check(item[1].is_finite(), item[0] + " válido")
					if item[0] == "taca" and actor.anim.meal.sip > 0.99:
						var rim: Vector3 = item[1] * Vector3(0, 0.084, -0.0286)
						check(rim.distance_to(actor.anim.meal.mouth) < 0.015, "borda da taça")
					if item[0].begins_with("pf"):
						check(item[1].basis.get_scale().is_equal_approx(Vector3.ONE), "louça rígida")
			check(visible.is_empty() if action[2] == "" else visible.has(action[2]), "objeto de " + str(action))
			if action[1] == "lanche": check(visible.has("fatia") and visible.has("tabua"), "corte")
	print("Contato e manuseio: ", checks, " verificações, ", failures, " falhas")
	get_tree().quit(1 if failures else 0)
