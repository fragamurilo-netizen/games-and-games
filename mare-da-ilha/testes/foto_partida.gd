extends Node
## Bateria inteira pelo jogo de verdade: fotografa o resultado, o replay da melhor onda e um mergulho.
## --pico= --eu= --tempo=segundos de bateria --partes=resultado,replay,mergulho
var a := {"pico": "pipeline", "eu": "medina", "tempo": "150", "partes": "resultado,replay,mergulho", "out": "/tmp/p"}
var j: Jogo


func _ready() -> void:
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--") and "=" in x:
			a[x.substr(2).get_slice("=", 0)] = x.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(a["out"])
	j = Jogo.new()
	add_child(j)
	var partes := Array(str(a["partes"]).split(","))
	if "resultado" in partes or "replay" in partes:
		await j.jogar({"modo": "bateria", "pico": a["pico"], "jogador": Dados.surfista(a["eu"]), "cond": {"altura": 2.4}, "tempo": float(a["tempo"]), "rivais": ["pupo", "florence", "colapinto"]})
		_robo()
		_corre()
		await _quadros(26)
		_foto("resultado")
	if "replay" in partes:
		# sem quadros desenhados os relógios da sessão não andam: recorta aqui a última cena marcada (tubo ou aéreo)
		var gr := j.se.grava
		var tm: float = gr.marcos[-1]["t"] if not gr.marcos.is_empty() else j.se.mar.t - 8.0
		j.ver_replay({"g": gr.recorte(tm - 1.2, tm + 6.0)}, func() -> void: pass)
		for i in 3:
			await _quadros(28)
			_foto("replay_%d" % i)
			if a.has("mostra"):
				var mr := j.se.mar
				print("t ", mr.t, " foco ", mr.foco, " ondas ", mr.ondas.map(func(o: Mar.Onda) -> String: return "z%.0f l%d%s" % [o.zc, o.linha, "" if mr._tem_linha(o) else " sem linha"]), " livres ", mr._livre.size(), " rep ", j.se.rep.get("t", -1.0), " quadros ", j.se.rep["g"].quadros.size() if not j.se.rep.is_empty() else 0)
	if "mergulho" in partes:
		await j.jogar({"modo": "livre", "pico": a["pico"], "jogador": Dados.surfista(a["eu"]), "cond": {"altura": 1.6}, "rivais": []})
		var s := j.se.eu
		j.se.ctrl = null
		s.por(Vector3(20, 0, j.se.mar.praia_z(20.0) - 90.0), Vector3(0, 0, -1), Surfista.NADANDO)
		s.cmd.mergulhar = true
		s.cmd.andar = Vector2(0.4, -1).normalized()
		await _quadros(30)
		_foto("mergulho_0")
		await _quadros(30)
		s.cmd.mergulhar = false
		_foto("mergulho_1")
	get_tree().quit()


## Passa o controle do jogador para a IA.
func _robo() -> void:
	var p := Piloto.new()
	p.ligar(j.se.eu, 5)
	j.se.pilotos[0] = p
	j.se.bateria.gente[0]["piloto"] = p
	p.pode_ir = func(o: Mar.Onda) -> bool: return j.se.bateria.pode(0, o)
	j.se.ctrl = null


## Anda o jogo sem desenhar até a bateria fechar; depois abre a tela do resultado sem esperar a sirene.
func _corre() -> void:
	j.se.set_process(false)
	var t := 0.0
	var t0 := Time.get_ticks_msec()
	while t < float(a["tempo"]) + 60.0 and j.se.bateria.ativa:
		j.se._process(0.0333)
		for tw in get_tree().get_processed_tweens():
			tw.custom_step(0.0333)
		t += 0.0333
	print("correu ", snappedf(t, 1.0), " s em ", (Time.get_ticks_msec() - t0) / 1000, " s")
	j.se.set_process(true)
	j.se.terminou.emit({"bateria": j.se.bateria, "melhores": j.se.melhores, "meu": j.se.meu_i})


func _quadros(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _foto(nome: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [a["out"], nome], 0.9)
	print("foto ", nome)
