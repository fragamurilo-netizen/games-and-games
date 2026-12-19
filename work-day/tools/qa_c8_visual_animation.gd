extends Node
## Teste da frente "nova geração": expressões e linguagem corporal, troca de apoio de pé, passada,
## luz do dia, níveis de gráfico e as câmeras de cinema e de observação, com o jogo de verdade.
## godot --headless --path . -- --tool=nova_geracao_test --empresa=agencia

var fails := 0
var checks := 0


func ok(cond: bool, label: String) -> void:
	checks += 1
	if cond:
		print("  ok   ", label)
	else:
		fails += 1
		print("  FALHA ", label)


func _ready() -> void:
	var cid := "agencia"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--empresa="):
			cid = a.substr(10)
	print("== expressões (data/expressoes.json)")
	ok(DB.errors.is_empty(), "dados carregados sem erro")
	for emo: String in NpcExpression.EMOTIONS:
		var p := NpcExpression.params_for(emo, 1.0)
		var diff := 0.0
		var n := NpcExpression.neutral()
		for k: String in p:
			diff += absf(float(p[k]) - float(n[k]))
		ok((emo == "neutro") == (diff < 0.001), "%s tem rosto e postura próprios (%.2f)" % [emo, diff])
	var base := {"humor": 0.55, "estresse": 0.3, "energia": 0.7, "motivacao": 0.55, "satisfacao": 0.6, "respeito": 0.55,
		"medo": 0.2, "simpatia": 0.55, "trabalhando": 0.0, "conversando": 0.0, "falando": 0.0, "bronca": 0.0, "elogio": 0.0}
	for t: Dictionary in DB.traits.values():
		base["t_" + str(t["id"])] = 0.5
	var cases := [
		[{"estresse": 0.92, "medo": 0.85}, "ansioso"],
		[{"energia": 0.08}, "cansado"],
		[{"bronca": 1.0, "t_temperamento": 0.95, "simpatia": 0.2}, "irritado"],
		[{"humor": 0.95}, "feliz"],
		[{"elogio": 1.0, "humor": 0.85, "motivacao": 0.9, "falando": 1.0}, "entusiasmado"],
		[{"trabalhando": 1.0, "t_disciplina": 0.9, "motivacao": 0.7}, "concentrado"],
		[{"motivacao": 0.05, "t_disciplina": 0.2}, "desinteressado"],
		[{"satisfacao": 0.05, "humor": 0.15}, "frustrado"],
		[{"t_orgulho": 0.95, "motivacao": 0.9, "respeito": 0.9, "humor": 0.5}, "confiante"],
	]
	for c: Array in cases:
		var v := base.duplicate()
		v.merge(c[0], true)
		var got: Array = NpcExpression.choose(v)
		ok(got[0] == c[1], "estado %s vira %s (saiu %s %.2f)" % [JSON.stringify(c[0]), c[1], got[0], got[1]])
	var calm: Array = NpcExpression.choose(base)
	ok(calm[0] == "neutro" or float(calm[1]) < 0.6, "dia comum não força emoção forte (%s %.2f)" % [calm[0], calm[1]])
	# mistura gradual: meio segundo depois ainda não chegou no alvo
	var ex := NpcExpression.new()
	ex.forced = "irritado"
	ex.update(null, 0.0, 0.1)
	var s1 := float(ex.params["sorriso"])
	ok(s1 < 0.0 and s1 > -0.7, "rosto muda aos poucos (%.2f depois de 0,1 s)" % s1)

	print("== corpo: rosto, postura, apoio e passada")
	var cast := []
	DB.use_company(cid)
	var lay := OfficeLayout.new()
	lay.build(DB.office)
	cast = NpcStore.cast(DB.company, lay)
	var d: Dictionary = cast[0]
	var p: Dictionary = (d["aparencia"] as Dictionary).duplicate()
	p["idade"] = d["idade"]
	p["sexo"] = d["sexo"]
	var body := HumanBuilder.instantiate(p)
	add_child(body)
	var an := HumanAnimator.new()
	var sk: Skeleton3D = body.get_node("esqueleto")
	an.setup(sk, body.get_meta("j"), 3)
	an.snap_pose("em_pe")
	var Bn = HumanBuilder.Bn
	var faces := {}
	for emo: String in ["neutro", "feliz", "irritado", "preocupado", "cansado"]:
		an.emo = NpcExpression.params_for(emo, 1.0)
		an._blink_in = 99.0
		an._blink_t = -1.0
		for k in 6:
			an.update(0.05)
		faces[emo] = {"boca": sk.get_bone_pose_position(Bn.BOCA_E), "sob": sk.get_bone_pose_position(Bn.SOBRANCELHA_E),
			"sob_rot": sk.get_bone_pose_rotation(Bn.SOBRANCELHA_E), "pal": sk.get_bone_pose_rotation(Bn.PALPEBRA_E),
			"coluna": sk.get_bone_pose_rotation(Bn.COLUNA)}
	ok((faces["feliz"]["boca"] as Vector3).y > (faces["neutro"]["boca"] as Vector3).y + 0.001, "sorriso sobe o canto da boca")
	ok((faces["irritado"]["boca"] as Vector3).y < (faces["neutro"]["boca"] as Vector3).y - 0.001, "raiva baixa o canto da boca")
	ok((faces["irritado"]["sob"] as Vector3).x < (faces["neutro"]["sob"] as Vector3).x - 0.0005, "raiva franze (sobrancelhas se aproximam)")
	var rz_w := (faces["preocupado"]["sob_rot"] as Quaternion).get_euler().z
	var rz_a := (faces["irritado"]["sob_rot"] as Quaternion).get_euler().z
	ok(signf(rz_w) != signf(rz_a) and absf(rz_w) > 0.05 and absf(rz_a) > 0.05, "preocupação e raiva inclinam a sobrancelha para lados opostos")
	ok((faces["cansado"]["pal"] as Quaternion).get_euler().x > deg_to_rad(8.0), "cansaço pesa a pálpebra")
	ok((faces["cansado"]["coluna"] as Quaternion).get_euler().x > (faces["neutro"]["coluna"] as Quaternion).get_euler().x + deg_to_rad(4.0), "cansaço curva a coluna")
	# troca de apoio: o quadril vai de um lado para o outro, pouco, e nunca dá salto
	an.emo = NpcExpression.params_for("neutro", 0.0)
	an.snap_pose("em_pe")
	var xs: Array = []
	var last := Vector3.INF
	var jump := 0.0
	for k in 600:
		an.update(0.05)
		var rp := sk.get_bone_pose_position(HumanBuilder.RAIZ)
		if last != Vector3.INF:
			jump = maxf(jump, rp.distance_to(last))
		last = rp
		xs.append(an._stand_off.x)
	ok(xs.min() < -0.008 and xs.max() > 0.008, "de pé troca o apoio de perna (%.3f a %.3f m)" % [xs.min(), xs.max()])
	ok(jump < 0.01, "troca de apoio sem salto (máx %.4f m por quadro)" % jump)
	# passada: mais devagar, passo mais curto (mais passos por metro)
	an.set_pose("andar", 0.0)
	var cyc := []
	for sp: float in [0.6, 1.4]:
		an.speed = sp
		an._phase = 0.0
		for k in 20:
			an.update(0.05)
		cyc.append(an._phase / (sp * 1.0))
	ok(float(cyc[0]) > float(cyc[1]), "andar devagar dá passos mais curtos")
	body.queue_free()

	print("C8_ANIMATION ", cid, " ", checks, " ", fails)
	get_tree().quit(1 if fails else 0)
