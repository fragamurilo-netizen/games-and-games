extends Node
## Sem tela: a IA surfa `n` ondas no pico e mostra o que saiu. --pico= --seg= --detalhe=1
func _ready() -> void:
	var a := {"pico": "pipeline", "seg": "240", "detalhe": "0", "sem": "1", "aj": "-0.35", "ar": ""}
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--") and "=" in s:
			a[s.substr(2).get_slice("=", 0)] = s.get_slice("=", 1)
	var t0 := Time.get_ticks_msec()
	var m := Mar.new()
	m.montar(Dados.pico(a["pico"]), {"semente": int(a["sem"])})
	m.set_process(false)
	var s := Surfista.new()
	s.montar(m, {"base": "regular", "peso_kg": 75, "atributos": {}, "estilo": {} if a["ar"] == "" else {"aereo": float(a["ar"])}}, {})
	s.dano.ligado = false
	var p := Piloto.new()
	p.ligar(s, int(a["sem"]))
	p.fase_entrada = float(a["aj"])
	if a.has("bx"): Piloto.BAIXO = float(a["bx"])
	if a.has("tp"): Piloto.TP = float(a["tp"])
	if a.has("om"): Piloto.OMBRO = float(a["om"])
	if a.has("so"): Piloto.SOBRA = float(a["so"])
	s.por(Vector3(p.x_pico(), 0, p.pico_z()), Vector3(0, 0, -1), Surfista.SENTADO)
	var j := Juiz.new()
	j.ligar(s)
	var cont := {}
	var notas: Array = []
	s.evento.connect(func(n: String, d: Dictionary) -> void:
		cont[n] = int(cont.get(n, 0)) + 1
		if n in ["caiu", "fim", "drop", "em_pe", "tubo_sai", "decola", "aereo", "aereo_errado"]:
			print("%6.1f %-9s %s" % [m.t, n, d])
		if n in ["caiu", "fim"] and j.t > 0.0:
			var nf := j.nota_final(n == "fim")
			notas.append(nf["nota"])
			print("        nota %.2f  %.1fs  %.0f km/h  %.0f m  %s" % [nf["nota"], nf["tempo"], nf["vel"], nf["dist"], ", ".join((nf["manobras"] as Array).map(func(q: Dictionary) -> String: return "%s %.1f" % [q["nome"], q["valor"]]))])
			j.t = 0.0)
	var dt := 1.0 / 120.0
	var tv := [0.0]
	var teto := 0.0            # segundos surfando de cabeça para baixo dentro do tubo: tem que ficar perto de zero
	s.evento.connect(func(n: String, _d: Dictionary) -> void:
		if n in ["fim", "voltou"]: tv[0] = 3.0)
	for i in int(float(a["seg"]) / dt):
		m.foco = s.pos
		m.avancar(dt)
		p.passo(dt)
		s.passo(dt)
		j.passo(dt)
		if s.estado == Surfista.SURFANDO and s.est != null and s.est.p > 0.6 and s.normal.y < -0.3:
			teto += dt
		if tv[0] > 0.0:
			tv[0] -= dt
			if tv[0] <= 0.0:
				s.carona(Vector3(p.x_pico(), 0, p.pico_z())); p.alvo = null
		if a["detalhe"] == "1" and i % 18 == 0 and s.estado >= 4 and s.estado < 7:
			print("  %.2f %s %s x%.1f z%.1f y%.2f col%.0f h%.2f p%.2f v%.1f us%.1f g%.1f eq%.2f f(%.2f %.2f %.2f) n(%.2f %.2f %.2f) tb%.1f cam%.2f H%.1f" % [m.t, Surfista.NOMES[s.estado], p.fase, s.pos.x, s.pos.z, s.pos.y, s.col, s.altura_parede, s.est.p if s.est != null else -9.0, s.vel_rel, s.deslize, s.carga, s.equilibrio, s.frente.x, s.frente.y, s.frente.z, s.normal.x, s.normal.y, s.normal.z, s.no_tubo, s.est.cam if s.est != null else 0.0, s.est.H if s.est != null else 0.0])
		elif a["detalhe"] == "2" and i % 60 == 0:
			print("  %.1f %s x%.1f z%.1f v%.2f vr%.2f alvo %s d %.1f" % [m.t, Surfista.NOMES[s.estado], s.pos.x, s.pos.z, s.vel.z, s.vel_rel, p.alvo.id if p.alvo != null else -1, s.pos.z - p.alvo.zc if p.alvo != null else 0.0])
		if not s.pos.is_finite():
			print("NAN!"); break
	print("resumo ", cont, " teto ", snappedf(teto, 0.1), " s notas ", notas, " em ", Time.get_ticks_msec() - t0, " ms")
	get_tree().quit()
