extends Node
## Teste do corpo novo (corpo contínuo, cabeça esculpida, cabelo): monta gente de todas as idades,
## corpos, cortes de cabelo, tipos de fio e barbas, e confere que a malha é válida (posições e
## normais finitas, ossos dentro dos 60, pesos somando 1, índices dentro da malha) e mostra o tempo.
## godot --headless --path . -- --tool=anatomy_test

const STYLES := ["raspado", "curto", "militar", "cacheado_curto", "careca", "topete", "black", "medio",
	"longo", "rabo", "coque", "cacheado", "chanel", "trancas"]
const TEXTURES := ["liso", "ondulado", "cacheado", "crespo"]
const BEARDS := ["nenhuma", "rala", "cheia", "bigode", "cavanhaque"]
const TOPS := ["camiseta", "regata", "camisa_polo", "camisa", "blusa_social", "farda", "nenhuma", "moletom", "vestido", "blusa_alca", "cropped", "camisa_curta"]
const BOTTOMS := ["calca_jeans", "calca_social", "bermuda", "short", "saia_social", "legging", "saia_rodada", "saia_longa", "short_jeans"]


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	HumanBuilder.warm_up()
	print("topologia: %d ms" % (Time.get_ticks_msec() - t0))
	var fails := 0
	var total_ms := 0
	var n := 0
	var worst := 0
	var ages := [0.8, 2.0, 5.0, 9.0, 13.0, 16.0, 21.0, 30.0, 45.0, 62.0, 78.0, 92.0]
	for i in 36:
		var sexo := "f" if i % 2 == 0 else "m"
		var age: float = ages[i % ages.size()]
		var p := {
			"sexo": sexo, "idade": age, "altura": Anatomy.height_for(sexo, age, float(i % 5 - 2) * 0.5),
			"peso": [0.1, 0.35, 0.6, 0.9][i % 4], "musculo": [0.2, 0.5, 0.85][i % 3],
			"cabelo": STYLES[i % STYLES.size()], "textura": TEXTURES[(i / 3) % TEXTURES.size()],
			"barba": BEARDS[i % BEARDS.size()], "blusa": TOPS[i % TOPS.size()], "calca": BOTTOMS[(i / 2) % BOTTOMS.size()],
			"pele": ["#f0c9a8", "#c68a63", "#7a4b31", "#4a2c1d"][i % 4], "cabelo_cor": ["#1b1410", "#7a5232", "#e2c27e", "#b8b4ad"][i % 4],
			"chinelo": i % 7 == 0, "cinto": i % 5 == 0, "chapeu": ["", "", "bone", "boina"][i % 4],
		}
		if i == 11:
			p["corpo"] = {"gravidez": 0.9}
		var t1 := Time.get_ticks_msec()
		var r := HumanBuilder.build_arrays(p)
		var ms := Time.get_ticks_msec() - t1
		total_ms += ms
		worst = maxi(worst, ms)
		n += 1
		var err := ""
		for sf: Dictionary in r["surfaces"]:
			if err == "":
				err = _check(sf["arrays"])
		if err != "":
			fails += 1
			print("FALHOU %s %d anos (%s, %s): %s" % [sexo, int(age), p["cabelo"], p["textura"], err])
		if i == 8:
			fails += _expressions(r)
	# genética: pais e filhos, cidades
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for city: String in ["porto_aurora", "nova_paulania", "ribeira_do_norte"]:
		var mae := Anatomy.generate(rng, "f", 34, {}, {}, city)
		var pai := Anatomy.generate(rng, "m", 36, {}, {}, city)
		var filho := Anatomy.generate(rng, "m", 8, mae, pai, city)
		for g: Dictionary in [mae, pai, filho]:
			if not (float(g["altura"]) > 0.5 and float(g["altura"]) < 2.3):
				fails += 1
				print("FALHOU altura fora do normal: ", g["altura"])
	print("%d pessoas, média %d ms, pior %d ms" % [n, total_ms / maxi(n, 1), worst])
	if fails > 0:
		push_error("anatomy_test: %d falhas" % fails)
		get_tree().quit(1)
		return
	print("anatomy_test OK")
	get_tree().quit(0)


func _check(arrays: Array) -> String:
	var V: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var B: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var W: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var I: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var C0: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	if C0.size() != V.size() * 4:
		return "camada de roupa com tamanho errado"
	for i in V.size():
		if not V[i].is_finite() or not N[i].is_finite():
			return "vértice %d não é finito" % i
		if absf(V[i].x) > 1.5 or V[i].y < -0.2 or V[i].y > 2.4 or absf(V[i].z) > 1.5:
			return "vértice %d fora do corpo: %s" % [i, V[i]]
		var s := 0.0
		for k in 4:
			s += W[i * 4 + k]
			if B[i * 4 + k] < 0 or B[i * 4 + k] >= HumanBuilder.Bn.TOTAL:
				return "osso inválido no vértice %d" % i
		if absf(s - 1.0) > 0.01:
			return "pesos somam %.3f no vértice %d" % [s, i]
	for x in I:
		if x < 0 or x >= V.size():
			return "índice fora da malha"
	if I.size() % 3 != 0:
		return "índices não formam triângulos"
	return ""

## Confere o vínculo entre a fala simulada e os ossos, inclusive ao voltar a escutar.
func _expressions(result: Dictionary) -> int:
	var world := SimWorld.new()
	var actor := NpcBody.new()
	var p := Person.new()
	var partner := Person.new()
	partner.pos = Vector3(0.65, 0, 1.0)
	partner.looks = {"altura": 1.23}
	world.people = [p, partner]
	p.talk_to = 1
	actor.person = p
	actor.sim = world
	actor._apply_body(HumanBuilder.finish(result))
	var anim := actor.anim
	var sk := anim.sk
	var bn = HumanBuilder.Bn
	anim.set_pose("em_pe_conversar", 0.01)
	anim._blink_in = 0.0
	p.say("Oi")
	actor._update_expression(0.06)
	anim.update(0.06)
	var failures := 0
	for b: int in [bn.PALPEBRA_E, bn.PALPEBRA_D, bn.OLHO_E, bn.OLHO_D, bn.MANDIBULA]:
		if sk.get_bone_pose_rotation(b).get_angle() < 0.005:
			print("FALHOU movimento de ", sk.get_bone_name(b))
			failures += 1
	if not anim.focused or anim.focus.x < 10.0 or anim.focus.y > -5.0:
		print("FALHOU olhar para o interlocutor")
		failures += 1
	p.line_t = 0.0
	actor._update_expression(0.35)
	anim.update(0.35)
	for b: int in [bn.MANDIBULA, bn.PALPEBRA_E, bn.PALPEBRA_D]:
		if sk.get_bone_pose_rotation(b).get_angle() > 0.005:
			print("FALHOU repouso de ", sk.get_bone_name(b))
			failures += 1
	for pose: String in ["car_driver", "em_pe"]:
		anim.set_pose(pose, 0.01)
		anim.update(0.3)
		for side: int in [1, -1]:
			for finger in 5:
				var angle := sk.get_bone_pose_rotation(bn.finger(side, finger, 1)).get_angle()
				if (angle > 0.2) != (pose == "car_driver"):
					print("FALHOU pegada na pose ", pose)
					failures += 1
	actor.free()
	world.free()
	return failures
