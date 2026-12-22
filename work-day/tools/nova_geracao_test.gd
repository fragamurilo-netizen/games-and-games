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

	print("== luz do dia e gráficos")
	var m := OfficeBuilder.day_key(8.0)
	var e := OfficeBuilder.day_key(18.6)
	var n2 := OfficeBuilder.day_key(21.5)
	ok(float(m["sol"]) > 0.7 and float(n2["sol"]) < 0.01, "sol de manhã, sem sol à noite")
	ok((e["sol_cor"] as Color).b < (OfficeBuilder.day_key(12.0)["sol_cor"] as Color).b - 0.1, "fim de tarde mais alaranjado que meio-dia")
	ok(float(n2["luminaria"]) > float(OfficeBuilder.day_key(12.0)["luminaria"]) * 2.0, "à noite as luminárias carregam o escritório")
	var vp := get_viewport()
	for q: String in GraphicsQuality.ORDER:
		GraphicsQuality.apply(vp, null, GraphicsQuality.levels()[q])
		var lv: Dictionary = GraphicsQuality.levels()[q]
		ok(is_equal_approx(vp.scaling_3d_scale, float(lv["escala"])) and is_equal_approx(vp.mesh_lod_threshold, 1.0 / float(lv["lod_bias"])), "nível %s aplica resolução e detalhe" % q)
	ok(vp.msaa_3d == Viewport.MSAA_4X and vp.use_taa, "ultra liga MSAA 4x e TAA")
	ok(GraphicsQuality.next_id("ultra") == "baixa", "F8 dá a volta nos níveis")

	print("== no jogo: escritório, NPCs e câmeras")
	var g: Node = (load("res://scripts/game.gd") as Script).new()
	g.set_process(false)
	add_child(g)
	await get_tree().process_frame
	g._start(cid)
	g.hud.set_speed(0)
	var rig: CameraRig = g.rig
	rig.set_process(false)
	for k in 120:
		g.sim.tick(0.5)
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 120000:
		var ready := true
		for w: Worker in g.workers.values():
			if not w.ready_body():
				ready = false
		if ready and g.boss_w.ready_body():
			break
		await get_tree().process_frame
	ok(g.builder.has_meta("detalhes_node"), "teto com sprinklers e detectores")
	for q: String in GraphicsQuality.ORDER:
		g.builder.apply_quality(GraphicsQuality.levels()[q])
	var env: Environment = g.builder.env
	ok(env.volumetric_fog_enabled and env.ssr_enabled, "ultra liga raios de luz e reflexos")
	g.builder.apply_quality(GraphicsQuality.levels()["baixa"])
	ok(not env.ssao_enabled and not (g.builder.get_meta("detalhes_node") as Node3D).visible, "baixa desliga SSAO e miúdos")
	GraphicsQuality.apply(vp, g.builder)
	# NPCs andando, sentando e com emoção, vários quadros de jogo
	var emos := {}
	var worst := 0.0
	var prev := {}
	# em 1x, um minuto de jogo dura 1,5 s: cada passo de 0,25 min são ~22 quadros a 60 fps
	for k in 100:
		g.sim.tick(0.25)
		_unblock(g)
		for f in 22:
			for w: Worker in g.workers.values():
				w.tick(1.0 / 60.0, 1.0 / 60.0)
				if w.visible and w.anim != null and w._display_ready:
					emos[w.expr.emotion] = true
					var r := w.anim._cur_root
					if prev.has(w):
						var jd := r.distance_to(prev[w])
						if jd > 0.03 and OS.get_environment("WD_DEBUG") != "":
							print("    salto %.3f %s pose=%s from=%s blend=%.2f lod=%d speed=%.2f" % [jd, w.emp.apelido, w.anim.pose, w.anim._from_pose, w.anim._blend, w.anim.lod, w.anim.speed])
						worst = maxf(worst, jd)
					prev[w] = r
				else:
					prev.erase(w)
			g.boss_w.tick(1.0 / 60.0, 1.0 / 60.0)
	ok(emos.size() >= 2, "o elenco mostra emoções diferentes ao longo do dia (%s)" % ", ".join(PackedStringArray(emos.keys())))
	ok(worst < 0.035, "corpo sem salto no quadril a 60 fps durante a simulação (máx %.3f m por quadro)" % worst)
	var pick: Worker = null
	for w: Worker in g.workers.values():
		if w.visible and w.ready_body():
			pick = w
			break
	ok(pick != null, "tem alguém no escritório para mostrar")
	_unblock(g)
	if pick != null:
		g._select(pick.emp.id)
		ok(rig.subject == pick, "a ficha aberta vira o assunto da câmera")
		ok(rig.set_mode(CameraRig.Mode.OBSERVAR), "liga a câmera de observação")
		rig._apply_show_view(0.0)
		var head := pick.global_position + Vector3(0, pick.head_h * 0.9, 0)
		ok(not CameraRig.cutaway_enabled and rig.cam.global_position.distance_to(head) < 2.0, "observação fica perto do ombro, paredes inteiras")
		ok(rig._wall_clear(rig.cam.global_position, head), "observação não atravessa parede")
		ok(rig.set_mode(CameraRig.Mode.CINEMA), "liga a câmera de cinema")
		for k in 30:
			rig._apply_show_view(1.0 / 30.0)
		var cp := rig.cam.global_position
		ok(cp.is_finite() and cp.distance_to(head) < 3.6 and rig._wall_clear(cp, head), "cinema orbita perto e sem atravessar parede")
		rig._blend_t = 0.0
		rig._blend_from = Transform3D(Basis.IDENTITY, cp + Vector3(5, 0, 0))
		rig._apply_show_view(1.0 / 30.0)
		var before := rig.cam.global_position
		rig._blend_transition(1.0 / 30.0)
		ok(rig.cam.global_position.distance_to(before) > 0.5, "troca de câmera desliza em vez de cortar seco")
		ok(rig.set_mode(CameraRig.Mode.GERENCIAL) and CameraRig.cutaway_enabled, "volta à gerencial com recorte")
	print("nova_geracao_test: %d checagens, %d falhas" % [checks, fails])
	print("nova_geracao_test: TUDO OK" if fails == 0 else "nova_geracao_test: COM FALHAS")
	get_tree().quit(1 if fails > 0 else 0)


## Evento ou conversa que a IA abre no meio do teste trava o mundo (como no jogo): resolve e segue.
func _unblock(g: Node) -> void:
	if not g.sim.pending_event.is_empty():
		g.sim.choose(0)
	if g._chat_overlay != null:
		g._close_chat()
	if g._desk_overlay != null:
		g._close_desk()
	g.rig.set_world_input_blocked(false)
