extends Node
## Teste sem tela dos corpos: monta 24 pessoas aleatórias e passa por todas as poses, pares, danças,
## emoções, trocas de roupa e transições. Confere NaN, pés no chão, joelho e cotovelo no sentido
## certo e a distância das mãos ao alvo. Termina com "OK" (código 0) ou "FALHOU" (1).
##   godot --headless --path . -- --tool=reality/avatar_test [--n=24] [--semente=7]

const Avatar = preload("res://scripts/reality/view/avatar.gd")
const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")
const Pair = preload("res://scripts/reality/view/pair_motion.gd")
const Dance = preload("res://scripts/reality/view/dance.gd")
const Emotion = preload("res://scripts/reality/view/avatar_emotion.gd")
const Portrait = preload("res://scripts/reality/view/portrait.gd")
const B = preload("res://scripts/actors/human_builder.gd")
const POSES := ["em_pe", "conversar", "ouvir", "discutir", "chorar", "rir", "andar", "sentado", "sentado_falando", "sentado_triste", "comer",
	"beber", "cozinhar", "lavar_louca", "escovar", "espelho", "banho", "dormir", "deitado", "sol", "nadar", "boiar", "treinar", "esteira",
	"dancar", "dj", "limpar", "lavar_roupa", "relaxar", "celebrar", "prova_equilibrio", "prova_segurar", "sentado_borda", "jogar_cartas", "apontar", "saco", "bicicleta", "abdominal", "supino", "deitado_junto", "fumar", "vomitar"]
const EMOTIONS := ["felicidade", "tristeza", "ansiedade", "raiva", "medo", "vergonha", "culpa", "orgulho", "esperanca", "frustracao", "solidao",
	"saudade", "tedio", "entusiasmo", "desconfianca", "alivio", "estresse", "euforia", "exaustao"]
const NO_CHAO := ["desmaio", "flexao", "bananeira", "agachado"]        # a cabeça perto do piso faz parte
const DT := 1.0 / 30.0

var fails: Array = []
var checks := 0
var worst := {}
var palms := {}
var palm_error := {}


func _ready() -> void:
	var n := 24
	var seed_v := 7
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--semente="):
			seed_v = int(a.substr(10))
	var vis := preload("res://scripts/reality/view/articulation.gd").new()
	vis.line("Pá!", 0.0)
	check(vis.sample(0.07).w > 0.85, "fecha a boca no P")
	check(vis.sample(0.3).x > 0.88, "abre a mandíbula no A")
	check(vis.sample(0.91).length() < 0.05, "pausa na exclamação")
	vis.line("U", 0.0)
	check(vis.sample(0.4).z > 0.8, "projeção do lábio no U")
	Wardrobe.data()
	_test_looks()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var avs: Array = []
	var t0 := Time.get_ticks_msec()
	for i in n:
		var p := Wardrobe.random_looks("f" if i % 2 == 0 else "m", rng.randi_range(21, 70), rng)
		var a := Avatar.new()
		add_child(a)
		a.setup(p, int(p["semente"]))
		a.set_outfit(Wardrobe.OCCASIONS[i % 6])
		avs.append(a)
	while true:
		var ready_n := 0
		for a: Node3D in avs:
			a.tick({}, 0.0, 0.0)
			if a.ready_body() and a.outfit_id == a._wanted:
				ready_n += 1
		if ready_n == n or Time.get_ticks_msec() - t0 > 60000:
			break
		await get_tree().process_frame
	for a: Node3D in avs:
		check(a.ready_body(), "corpo não montou")
	print("%d corpos em %d ms" % [n, Time.get_ticks_msec() - t0])
	var all: Array = POSES + Avatar.Anim.Acts.POSES + Avatar.Anim.Poses.Use.POSES
	var only := ""
	var frames := 12
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pares="):        # confere só esses pares
			only = a.substr(8)
			all = ["em_pe"]
		elif a.begins_with("--poses="):      # só essas poses, por um ciclo inteiro
			only = "nenhum"
			all = Array(a.substr(8).split(","))
			frames = 64
	var cost := 0
	for i in avs.size():
		var a: Node3D = avs[i]
		for k in all.size():
			var pose: String = all[k]
			for f in frames:
				var t1 := Time.get_ticks_usec()
				a.tick({"pos": Vector3(i * 3.0, 0, 0), "yaw": 0.4, "pose": pose, "warp": f == 0, "talking": k % 2 == 0, "emotion": EMOTIONS[(k + i) % 19], "emo_w": 0.8,
					"drunk": 0.5 if k % 5 == 0 else 0.0, "look_at": Vector3(i * 3.0 + 1.0, 1.5, 2.0), "energy": 0.3 + 0.07 * (k % 10), "seat": 0.97 if pose == "bicicleta" else 0.46}, 0.31, DT)
				cost += Time.get_ticks_usec() - t1
				_body_ok(a, pose)
				if pose == "cozinhar" and f == 11:
					_check_pan(a.anim)
		for s: String in Dance.STYLES:
			a.dance_style = s
			for f in 10:
				a.tick({"pos": Vector3(i * 3.0, 0, 0), "pose": "dancar", "warp": f == 0}, 0.17, DT)
				_body_ok(a, "danca_" + s)
				_feet_ok(a, "danca_" + s, 0.13)
	print("pose por quadro: %.0f us" % (float(cost) / (avs.size() * all.size() * frames)))
	for i in range(0, n, 1):
		var a: Node3D = avs[i]
		var b: Node3D = avs[(i + 1 + i % 5) % n]
		if a == b:
			continue
		for kind: String in Pair.KINDS:
			if only == "" or kind in only.split(","):
				_pair(a, b, kind)
	_transitions(avs[0])
	_chair_round(avs[0])
	_reactions(avs[1])
	await _swap(avs[1])
	await _portrait(avs[2])
	for kind: String in palms:
		if kind in ["abraco", "maos_dadas", "danca_junto"]:
			check(palms[kind] < 0.045, "contato das palmas em " + kind)
		print("distância palma-alvo %s em mm, média %.2f, maior %.2f" % [kind, (palm_error[kind] as Array).reduce(func(a: float, b: float) -> float: return a + b, 0.0) * 1000.0 / palm_error[kind].size(), palms[kind] * 1000.0])
	for k: String in worst:
		print("mão até o alvo, pior caso %s: %.1f cm" % [k, worst[k] * 100.0])
	if fails.is_empty():
		print("%d checagens" % checks)
		print("OK")
		get_tree().quit(0)
	else:
		var seen := {}
		for f: String in fails:
			seen[f] = int(seen.get(f, 0)) + 1
		for f: String in seen:
			print("FALHA (%dx): %s" % [seen[f], f])
		print("FALHOU %d de %d" % [fails.size(), checks])
		get_tree().quit(1)


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		fails.append(msg)


func _check_pan(anim: Object) -> void:
	# a mão só segura o cabo enquanto mexe, prova ou tempera, depois de chegar e antes de sair
	var step: Array = preload("res://scripts/reality/view/avatar_use.gd").cook_step(anim.t, anim._var)
	if step[0] == "picar" or step[1] < 0.15 or step[1] > 0.85 or anim._blend < 1.0 or anim.pose_t < 1.0:
		return
	for item: Array in anim.items:
		if item[0] == "frigideira":
			var hand := -int(anim.style.get("mao", -1))
			var palm: Transform3D = anim.palm_at(anim._cur_rot, anim._cur_root, hand)
			var local: Vector3 = (item[1] as Transform3D).affine_inverse() * palm.origin
			var axis := Vector3(0, 0.016, clampf(local.z, -0.276, -0.155))
			var distance := axis.distance_to(local)
			worst["frigideira"] = maxf(distance, float(worst.get("frigideira", 0.0)))
			check(distance < 0.05, "mão fora do cabo da frigideira " + str(local))
			return
	check(false, "pose de cozinha sem frigideira")


func _test_looks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var styles := {}
	var builds := {}
	var skins := {}
	var tones := [0, 0, 0]
	for i in 200:
		var sx := "f" if i % 2 == 0 else "m"
		var p := Wardrobe.random_looks(sx, 21 + i % 50, rng)
		check(int(p["idade"]) >= 21 and p["sexo"] == sx, "idade ou sexo errado")
		check(p.has("rosto") and p.has("corpo") and p.has("blusa") and p.has("estilo"), "aparência incompleta")
		styles[p["cabelo"]] = true
		builds[p["biotipo"]] = true
		skins[p["pele"]] = true
		tones[0 if float(p["melanina"]) < 0.3 else (1 if float(p["melanina"]) < 0.58 else 2)] += 1
		for o: String in Wardrobe.OCCASIONS:
			var q := Wardrobe.outfit(p, i, o)
			for slot: String in ["blusa", "calca"]:
				check(q[slot] == "nenhuma" or (DB.clothes["pecas"] as Dictionary).has(q[slot]), "peça desconhecida: " + str(q[slot]))
			check((DB.clothes["calcados"] as Dictionary).has(q["calcado"]), "calçado desconhecido: " + str(q["calcado"]))
			check(q == Wardrobe.outfit(p, i, o), "look não se repete com a mesma semente")
	check(styles.size() >= 14, "poucos penteados: %d" % styles.size())
	check(builds.size() == 20, "faltou biotipo: %d" % builds.size())
	check(skins.size() > 150, "tons de pele repetidos")
	for k in 3:
		check(tones[k] >= 30, "tons desequilibrados: %s" % str(tones))
	print("aparências: %d penteados, pele clara/média/escura %s" % [styles.size(), str(tones)])
	for e: String in EMOTIONS:
		check(Emotion.MAP.has(e), "emoção sem mapa: " + e)


func _body_ok(a: Node3D, tag: String) -> void:
	var an: Object = a.anim
	var good: bool = (an._cur_root as Vector3).is_finite() and a.position.is_finite()
	for q: Quaternion in an._cur_rot:
		good = good and q.is_finite() and absf(q.length() - 1.0) < 0.02
	check(good, "NaN ou giro inválido em " + tag)
	# joelho dobra para trás, cotovelo para a frente (direção no osso de cima)
	for b: int in [B.CANELA_E, B.CANELA_D]:
		var d := (an._cur_rot[b] as Quaternion) * Vector3.DOWN
		check(d.z < 0.22, "joelho ao contrário em %s" % tag)
	if tag not in Avatar.Anim.LYING and tag not in Avatar.Anim.WATER and not tag.begins_with("transição"):
		var top: Vector3 = an.fk(an._cur_rot, an._cur_root, B.CABECA).origin
		check(top.y > 0.55 or tag in NO_CHAO, "cabeça no chão em %s (%.2f m)" % [tag, top.y])


func _feet_ok(a: Node3D, tag: String, up: float) -> void:
	for b: int in [B.PE_E, B.PE_D]:
		var y: float = a.anim.fk(a.anim._cur_rot, a.anim._cur_root, b).origin.y - float(a.anim.j["ankle"])
		check(y > -0.03 and y < up, "pé fora do chão em %s (%.2f)" % [tag, y])


## Cada reação do começo ao fim, em pé e sentado: corpo inteiro válido, pé no chão e nenhum tranco entre dois quadros.
func _reactions(a: Node3D) -> void:
	for pose: String in ["em_pe", "sentado"]:
		for kind: String in Avatar.Anim.React.KIND:
			var last: Array = []
			var peak := 0.0
			for f in 270:
				a.tick({"pos": Vector3.ZERO, "pose": pose, "warp": f == 0, "seat": 0.46}, 1.0 / 60.0, 1.0 / 60.0)
				if f == 20:
					a.anim.react._queue.clear()
					a.anim.react.id = ""
					a.react(kind, 1.0, 0.0)
				var now: Array = a.anim._cur_rot
				if f > 21:
					for b in 19:
						peak = maxf(peak, rad_to_deg((last[b] as Quaternion).angle_to(now[b])))
				last = now.duplicate()
				if f % 6 == 0:
					_body_ok(a, "reação " + kind)
					if pose == "em_pe":
						_feet_ok(a, "reação " + kind, 0.13)
			check(peak < 26.0, "tranco de %.0f graus na reação %s (%s)" % [peak, kind, pose])


func _pair(a: Node3D, b: Node3D, kind: String) -> void:
	var pa := Vector3(0, 0, 0)
	var pb := Vector3(0.75, 0, 0.1)
	a.tick({"pos": pa, "yaw": 1.4, "warp": true}, DT, DT)
	b.tick({"pos": pb, "yaw": -1.6, "warp": true}, DT, DT)
	for f in 24:
		var t := 0.5 if kind != "high_five" else 0.485
		a.tick({"pos": pa, "yaw": 1.4, "pose": "em_pe", "warp": f == 0, "pair": {"kind": kind, "role": "a", "partner": b, "t": t}}, DT, DT)
		b.tick({"pos": pb, "yaw": -1.6, "pose": "em_pe", "warp": f == 0, "pair": {"kind": kind, "role": "b", "partner": a, "t": t}}, DT, DT)
	for q: Node3D in [a, b]:
		_body_ok(q, kind)
		var an: Object = q.anim
		for c: Dictionary in an.contacts:
			var miss: float = an.palm_at(an._cur_rot, an._cur_root, c.side).origin.distance_to(c.at)
			if not palm_error.has(kind):
				palm_error[kind] = []
			palm_error[kind].append(miss)
			palms[kind] = maxf(palms.get(kind, 0.0), miss)
			var hand: Transform3D = an.fk(an._cur_rot, an._cur_root, B.MAO_E if c["side"] == 1 else B.MAO_D)
			var d := absf(hand.origin.distance_to(c["at"]) - sqrt(pow(0.05 * an.H, 2.0) + 0.022 * 0.022))
			worst[kind] = maxf(float(worst.get(kind, 0.0)), d)
			check(d < 0.09, "mão longe do alvo em %s" % kind)
	# os corpos não ocupam o mesmo lugar
	var gap := Vector2(a.position.x - b.position.x, a.position.z - b.position.z).length()
	check(gap > 0.2, "corpos um dentro do outro em %s (%.2f)" % [kind, gap])
	if kind == "beijo":
		var ma: Vector3 = a.global_transform * a.anim.mouth_at(a.anim._cur_rot, a.anim._cur_root)
		var mb: Vector3 = b.global_transform * b.anim.mouth_at(b.anim._cur_rot, b.anim._cur_root)
		worst["bocas"] = maxf(float(worst.get("bocas", 0.0)), ma.distance_to(mb))
		check(ma.distance_to(mb) < 0.09, "bocas longe no beijo (%.2f)" % ma.distance_to(mb))
	if kind in ["aperto_mao", "high_five"]:
		var ha: Vector3 = a.global_transform * (a.anim.palm_at(a.anim._cur_rot, a.anim._cur_root, -1) as Transform3D).origin
		var hb: Vector3 = b.global_transform * (b.anim.palm_at(b.anim._cur_rot, b.anim._cur_root, -1) as Transform3D).origin
		check(ha.distance_to(hb) < 0.13, "mãos não se encontram em %s (%.2f)" % [kind, ha.distance_to(hb)])


## Anda, senta, levanta, deita e sai: o quadril nunca salta entre quadros e o corpo chega ao lugar.
func _transitions(a: Node3D) -> void:
	var plan := [["em_pe", Vector3.ZERO, 0.0, 0.6], ["andar", Vector3(3, 0, 1), 0.0, 3.0], ["sentado", Vector3(3, 0, 1), 2.0, 5.0], ["comer", Vector3(3, 0, 1), 2.0, 2.0],
		["em_pe", Vector3(3, 0, 1), 2.0, 2.5], ["andar", Vector3(0, 0, 0), 3.0, 4.0], ["dormir", Vector3(0, 0, 0), 1.0, 6.0], ["em_pe", Vector3(1, 0, 0), 1.0, 5.0],
		["dancar", Vector3(1, 0, 0), 0.0, 2.0], ["sentado_borda", Vector3(2, 0, 1), 0.0, 4.0], ["nadar", Vector3(3, -0.3, 1), 0.0, 3.0], ["em_pe", Vector3.ZERO, 0.0, 5.0]]
	var last := Vector3.INF
	var from: Vector3 = Vector3.ZERO
	var first := true
	var prev := ""
	for step: Array in plan:
		var n := int(float(step[3]) / DT)
		for f in n:
			var pos: Vector3 = step[1]
			if step[0] == "andar":
				pos = from.move_toward(step[1], 1.3 * f * DT)
			a.tick({"pos": pos, "yaw": step[2], "pose": step[0], "moving": step[0] == "andar", "warp": first}, DT, DT)
			first = false
			_body_ok(a, "transição " + str(step[0]))
			var hip: Vector3 = a.global_transform * (a.anim._rest_root + a.anim._cur_root)
			if last.is_finite():
				check(hip.distance_to(last) < 0.12, "quadril saltou em %s depois de %s, quadro %d (%.2f m)" % [step[0], prev, f, hip.distance_to(last)])
			last = hip
		from = step[1]
		prev = step[0]
		if step[0] != "andar":
			check(Vector2(a.position.x - from.x, a.position.z - from.z).length() < 0.42, "não chegou ao lugar em %s: %s" % [step[0], str(a.position)])
			check(a.anim.pose == step[0], "pose não entrou: %s ficou %s" % [step[0], a.anim.pose])


## Cadeira de mesa com encosto: quem chega por trás dá a volta, senta, come, levanta e sai sem atravessar o encosto.
func _chair_round(a: Node3D) -> void:
	var seat := Vector3(3, 0, 1)
	var back := seat + Vector3(0, 0, -0.24)          # encosto; a pessoa sentada olha para +z
	var door := Vector3(0.5, 0, -2)
	var behind := seat + Vector3(0, 0, -0.48)
	a.tick({"pos": door, "yaw": 0.0, "pose": "em_pe", "warp": true}, DT, DT)
	var near := INF
	var sat := false
	for step: Array in [["andar", door, behind, 3.4], ["comer", seat, seat, 5.0], ["andar", behind, door, 6.0]]:
		for f in int(float(step[3]) / DT):
			var pos: Vector3 = (step[1] as Vector3).move_toward(step[2], 1.2 * f * DT)
			a.tick({"pos": pos, "yaw": 0.0, "pose": step[0], "moving": step[0] == "andar" and pos != step[2]}, DT, DT)
			if a.anim.pose == "andar" or a.anim.pose == "em_pe":
				near = minf(near, Vector2(a.position.x - back.x, a.position.z - back.z).length())
			sat = sat or a.anim.pose == "comer"
	check(sat, "não sentou na cadeira com encosto")
	check(near > 0.2, "atravessou o encosto da cadeira (%.2f m)" % near)
	check(a.position.distance_to(door) < 0.5, "não saiu da mesa: %s" % str(a.position))


func _swap(a: Node3D) -> void:
	a.set_outfit("festa:2")
	var t0 := Time.get_ticks_msec()
	while a.outfit_id != "festa:2" and Time.get_ticks_msec() - t0 < 20000:
		check(a.ready_body() and a.body.visible, "corpo sumiu na troca de roupa")
		a.tick({"pose": "dancar"}, DT, DT)
		await get_tree().process_frame
	check(a.outfit_id == "festa:2", "roupa não trocou")


func _portrait(a: Node3D) -> void:
	var studio := Portrait.new()
	add_child(studio)
	var got: Array = []
	studio.request(a.looks, 5, Vector2i(64, 64), func(t: Texture2D) -> void: got.append(t))
	studio.request(a.looks, 5, Vector2i(64, 64), func(t: Texture2D) -> void: got.append(t))
	var t0 := Time.get_ticks_msec()
	while got.size() < 2 and Time.get_ticks_msec() - t0 < 20000:
		await get_tree().process_frame
	check(got.size() == 2 and got[0] == got[1], "retrato não voltou")
	check(studio.request(a.looks, 5, Vector2i(64, 64)) != null, "cache do retrato vazio")
	studio.queue_free()
