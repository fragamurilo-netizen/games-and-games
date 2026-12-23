extends Node
## Sem tela: um novato surfa no controle fácil. --pico= --seg= --jeito=novato|parado|aereo|errado --detalhe=1
## novato aperta manobra de vez em quando e sobe e desce sem ritmo; parado só pega a onda; aereo segura o botão;
## errado mexe em tudo ao acaso.
func _ready() -> void:
	var a := {"pico": "pipeline", "seg": "240", "sem": "1", "jeito": "novato", "detalhe": "0", "alt": ""}
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--") and "=" in q:
			a[q.substr(2).get_slice("=", 0)] = q.get_slice("=", 1)
	var m := Mar.new()
	m.montar(Dados.pico(a["pico"]), {"semente": int(a["sem"])}.merged({"altura": float(a["alt"])} if a["alt"] != "" else {}))
	m.set_process(false)
	var s := Surfista.new()
	s.montar(m, {"base": "regular", "peso_kg": 75, "atributos": {}}, {})
	s.dano.ligado = false
	s.assist = 0.95
	var f := Facil.new()
	f.ligar(s)
	f.piloto.rng.seed = int(a["sem"])
	s.por(Vector3(f.piloto.x_pico(), 0, f.piloto.pico_z()), Vector3(0, 0, -1), Surfista.SENTADO)
	var j := Juiz.new()
	j.ligar(s)
	var r := RandomNumberGenerator.new()
	r.seed = int(a["sem"]) + 50
	var volta := [0.0]
	var notas: Array = []
	var quedas := [0]
	var pegou := [0]
	var aereos := [0]
	var tempo := [0.0]
	s.evento.connect(func(n: String, d: Dictionary) -> void:
		if n == "em_pe": pegou[0] += 1
		if n == "aereo": aereos[0] += 1
		if n in ["fim", "voltou"]: volta[0] = 2.0
		if n == "caiu": quedas[0] += 1
		if a["detalhe"] == "1" and n in ["drop", "em_pe", "caiu", "fim", "decola", "aereo", "tubo_sai"]:
			print("%6.1f %-9s %s" % [m.t, n, d])
		if n in ["caiu", "fim"] and j.t > 0.0:
			var nf := j.nota_final(n == "fim")
			notas.append(nf["nota"])
			tempo[0] += nf["tempo"]
			if a["detalhe"] == "1":
				print("        nota %.2f  %.1fs  %s" % [nf["nota"], nf["tempo"], ", ".join((nf["manobras"] as Array).map(func(q: Dictionary) -> String: return "%s %.1f" % [q["nome"], q["valor"]]))])
			j.t = 0.0)
	var dt := 1.0 / 90.0
	var v := Vector2.ZERO
	var tv := 0.0
	var aperta := 0.0
	var prox := 1.0
	for i in int(float(a["seg"]) / dt):
		m.foco = s.pos
		m.avancar(dt)
		var ja := false
		var tubo := false
		var na_onda := s.estado in [Surfista.SURFANDO, Surfista.VOANDO]
		tv -= dt
		prox -= dt
		if tv <= 0.0:
			tv = r.randf_range(0.5, 2.0)
			v = Vector2.ZERO
			if na_onda and a["jeito"] != "parado":
				v = Vector2(r.randf_range(-1, 1) if a["jeito"] == "errado" else 0.0, [0.0, 1.0, -1.0][r.randi() % 3])
				tubo = a["jeito"] == "errado" and r.randf() < 0.3
		if not na_onda:
			v = Vector2.ZERO
			if s.estado == Surfista.SENTADO and not f.quer_onda:
				ja = true
		elif prox <= 0.0 and a["jeito"] != "parado":
			ja = true
			aperta = r.randf_range(0.7, 1.4) if a["jeito"] == "aereo" else r.randf_range(0.05, 0.6)
			prox = aperta + r.randf_range(0.8, 2.2)
		aperta -= dt
		f.passo(dt, {"v": v, "acao": ja or aperta > 0.0, "acao_ja": ja, "tubo": tubo, "girar": 0.0, "mira": Vector3(m.lado, 0, 0), "lado_tela": Vector3(0, 0, m.lado)})
		s.passo(dt)
		j.passo(dt)
		if volta[0] > 0.0:
			volta[0] -= dt
			if volta[0] <= 0.0:
				s.carona(Vector3(f.piloto.x_pico(), 0, f.piloto.pico_z()))
		if a["detalhe"] == "3" and i % 45 == 0 and s.estado < 4:
			print("  %.1f %s z%.1f (pico %.1f) x%.1f fz%.2f falta %.1f alvo %s fase %.2f rem %.1f h%.2f nz%.2f vz%.1f" % [m.t, Surfista.NOMES[s.estado], s.pos.z, m.z_pico, s.pos.x, s.frente.z, f.falta(), f.piloto.alvo.id if f.piloto.alvo != null else -1, s.est.p if s.est != null else -9.0, s.cmd.remar, s.altura_parede, s.normal.z, s.vel.z])
		if a["detalhe"] == "2" and i % 14 == 0 and s.estado >= 4 and s.estado < 7:
			print("  %.2f %s %s h%.2f p%.2f v%.1f eq%.2f fx%.2f tb%.1f" % [m.t, Surfista.NOMES[s.estado], f.fase, s.altura_parede, s.est.p if s.est != null else -9.0, s.vel_rel, s.equilibrio, s.frente.x * m.lado, s.no_tubo])
	var med := 0.0
	for n: float in notas:
		med += n / notas.size()
	print("%-10s %-7s ondas %2d  quedas %2d  aéreos %2d  nota média %.1f  tempo médio %.1f s" % [a["pico"], a["jeito"], pegou[0], quedas[0], aereos[0], med, tempo[0] / maxf(notas.size(), 1)])
	get_tree().quit()
