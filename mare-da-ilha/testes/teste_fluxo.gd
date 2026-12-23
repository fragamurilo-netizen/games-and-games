extends Node
## Sem tela: joga pelos mesmos caminhos do jogador e confere o que saiu.
## bash: godot --headless --fixed-fps 20 --path . -- --tool=teste_fluxo --parte=telas,aula,livre,ilha,tubarao,bateria,circuito
var j: Jogo
var erros := 0
var feitos := 0


func _ready() -> void:
	var a := {"parte": "telas,aula,ilha,tubarao,livre,bateria,circuito", "pico": "noronha"}
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--") and "=" in s:
			a[s.substr(2).get_slice("=", 0)] = s.get_slice("=", 1)
	j = Jogo.new()
	add_child(j)
	await get_tree().process_frame
	for p: String in str(a["parte"]).split(","):
		var t0 := Time.get_ticks_msec()
		var e0 := erros
		await call("_" + p, str(a["pico"]))
		print("%s %-9s %5.1f s" % ["OK    " if erros == e0 else "FALHOU", p, (Time.get_ticks_msec() - t0) / 1000.0])
	print("%d conferidos, %d erros" % [feitos, erros])
	get_tree().quit(1 if erros > 0 else 0)


func confere(ok: bool, oque: String) -> void:
	feitos += 1
	if not ok:
		erros += 1
		print("  ERRO: ", oque)


## Dá a prancha do jogador para a IA surfar.
func _automatico() -> void:
	var se := j.se
	var i := se.meu_i
	var p := Piloto.new()
	p.ligar(se.eu, 5)
	se.pilotos[i] = p
	se.ctrl = null
	if se.bateria != null:
		se.bateria.gente[i]["piloto"] = p
		p.pode_ir = func(o: Mar.Onda) -> bool: return se.bateria.pode(i, o)
	else:
		p.pode_ir = func(o: Mar.Onda) -> bool: return se._onda_livre(i, o)


func _espera(seg: float, ate := Callable()) -> bool:
	for k in int(seg * 20.0):
		await get_tree().process_frame
		if ate.is_valid() and ate.call():
			return true
	return not ate.is_valid()


# ------------------------------------------------------------------ partes

## A IA faz a aula de surf; o que ela não aprende sozinha (câmera) é apertado aqui.
func _aula(_p: String) -> void:
	var antes := int(Perfil.d["dinheiro"])
	Perfil.d["tutorial"] = false
	await j.aula()
	confere(j.se != null and j.se.aula != null, "a escola não abriu")
	_automatico()
	var u := j.se.aula
	var t := 0.0
	var feitas := {}
	j.se.juiz.manobra.connect(func(m: Dictionary) -> void: feitas[m["nome"]] = int(feitas.get(m["nome"], 0)) + 1)
	while u.i < 7 and t < 260.0:
		await _espera(1.0)
		t += 1.0
		if int(t) % 40 == 0:
			print("  aula aos %d s: lição %d (%s)  manobras %s  ondas %d" % [int(t), u.i + 1, Aula.LICOES[mini(u.i, 7)][0], feitas, j.se.melhores.size()])
	confere(u.i >= 5, "a IA parou na lição %d" % (u.i + 1))
	while u.i < 7:
		u.cumpre()
	j.se.cam.proxima()
	await _espera(0.5)
	confere(u.pronta(), "a troca de câmera não fechou a aula")
	confere(int(Perfil.d["dinheiro"]) >= antes + Aula.PREMIO, "a escola não pagou o prêmio")
	await j.abrir_menu()


## Abre todas as telas, mexe em todos os controles de escolha e volta.
func _telas(_p: String) -> void:
	Perfil.d = JSON.parse_string(JSON.stringify(Perfil.d))     # como fica depois de salvar e abrir: tudo vira float
	var m := j.menu
	var t := j.telas
	m.trocar(t.inicio())
	for modo: String in ["bateria", "livre", "praia"]:
		m.abrir(t.picos(modo))
		await _mexe(t.picos(modo)["id"])
		for p: Dictionary in Dados.picos:
			m.abrir(t.preparar(modo, p))
			await _mexe("preparar " + modo)
			m.voltar()
		m.voltar()
	for f: Callable in [t.circuito, t.ajustes, t.controles, t.modelos]:
		m.abrir(f.call())
		await _mexe(str(m.tela().get("id", "?")))
		m.voltar()
	confere(m.pilha.size() == 1, "sobrou tela aberta na pilha: %d" % m.pilha.size())
	Circuito.nova("medina")
	Perfil.d = JSON.parse_string(JSON.stringify(Perfil.d))
	m.abrir(t.circuito())
	await _mexe("circuito em andamento")
	m.abrir(t.ranking())
	await _mexe("ranking")
	m.voltar()
	m.voltar()


func _mexe(nome: String) -> void:
	var m := j.menu
	var t := m.tela()
	confere(t.has("itens") and t["itens"].size() > 0, "tela vazia: " + nome)
	for i in t["itens"].size():
		var it: Dictionary = t["itens"][i]
		if str(it.get("k", "b")) in ["e", "r", "c"] and it.get("t", "") != "Tela cheia":
			t["sel"] = i
			var antes: Variant = it.get("i", it.get("v"))
			m._ajusta(1)
			m._ajusta(-1)
			if str(it["k"]) != "r":
				confere(int(it["i"]) == int(antes), "%s: %s não voltou ao valor" % [nome, it.get("t", "")])
	await get_tree().process_frame


## Começa na areia: loja, prancha nova, quiosque, salva-vidas, e entra na água.
func _ilha(pico: String) -> void:
	Perfil.d["dinheiro"] = 9000
	var n := (Perfil.d["pranchas"] as Array).size()
	await j.jogar({"modo": "livre", "pico": pico, "cond": {}, "rivais": ["pupo"], "comeca": "praia"})
	var se := j.se
	confere(se.eu.estado == Surfista.TERRA, "não começou em terra")
	confere(se.mundo.cenario.lugares.size() == 3, "faltam lugares na praia: %s" % [se.mundo.cenario.lugares.keys()])
	for l: String in se.mundo.cenario.lugares:
		var q: Vector3 = se.mundo.cenario.lugares[l]
		se.eu.por(q, Vector3(0, 0, 1), Surfista.TERRA)
		await _espera(0.3)
		confere(se.perto_de() == l, "%s não abre estando ao lado" % l)
		confere(absf(se.eu.pos.y - se.mundo.relevo.altura(q.x, q.z)) < 1.2 or se.mundo.relevo == null, "%s: pé longe do chão (%.1f e %.1f)" % [l, se.eu.pos.y, se.mundo.relevo.altura(q.x, q.z)])
		confere(not se.dicas().is_empty(), "%s sem dica na tela" % l)
		j._usar()
		await get_tree().process_frame
		if l != "salva_vidas":
			confere(j.menu.tela().get("id", "") == l, "%s não abriu a tela" % l)
			if l == "loja":
				j.menu.abrir(j.telas.modelos())
				j.menu.tela()["sel"] = 1
				j.menu._aceita()
				confere(j.menu.tela().get("id", "") == "shaper", "modelo não abre o shaper: %s" % j.menu.tela().get("id", ""))
				await _mexe("shaper")
				j.telas._compra()
				confere(not j.menu._pergunta.is_empty(), "comprar não pede confirmação")
				(j.menu._pergunta["f"] as Callable).call()
				j.menu._pergunta = {}
				confere((Perfil.d["pranchas"] as Array).size() == n + 1, "prancha comprada não entrou no quiver")
				confere(int(Perfil.d["dinheiro"]) < 9000, "a compra não custou nada")
				confere(str(se.eu.prancha.get("modelo", "")) == str(Perfil.prancha().get("modelo", "?")), "a prancha nova não foi para a mão")
			else:
				se.eu.energia = 0.2
				j.menu.tela()["sel"] = 0
				j.menu._aceita()
				confere(se.eu.energia > 0.95, "água de coco não deu energia")
			j.continuar()
			await get_tree().process_frame
	# anda para o mar, monta e rema
	var x := se.mar.lado * 12.0
	se.eu.por(Vector3(x, 0, se.mar.praia_z(x) + 6.0), Vector3(0, 0, -1), Surfista.TERRA)
	se.ctrl = null
	var remou := await _espera(40.0, func() -> bool:
		se.eu.cmd.andar = Vector2(0, -1)
		se.eu.cmd.remar = 1.0
		return se.eu.estado == Surfista.REMANDO)
	confere(remou, "não conseguiu entrar no mar andando (parou em %s, z %.1f)" % [Surfista.NOMES[se.eu.estado], se.eu.pos.z - se.mar.praia_z(x)])


func _tubarao(_pico: String) -> void:
	var d0 := int(Perfil.d["dinheiro"])
	await j.jogar({"modo": "livre", "pico": "jbay", "cond": {}, "rivais": []})
	var se := j.se
	confere(se.tubarao != null, "J-Bay sem tubarão")
	if se.tubarao == null:
		return
	se.ctrl = null
	var tb := se.tubarao
	for vez in 2:
		se.eu.por(se._lugar(0), Vector3(0, 0, -1), Surfista.SENTADO)
		tb.chamar(true)
		tb.interesse = 1.0
		var veio := await _espera(60.0, func() -> bool:
			tb.interesse = maxf(tb.interesse, 0.95)
			return tb.estado == Tubarao.INVESTE)
		confere(veio, "ele não investiu")
		if vez == 0:
			var deu := await _espera(8.0, func() -> bool: return tb.soco())
			confere(deu and tb.estado == Tubarao.FOGE, "o soco não espantou")
			confere(int(Perfil.d["dinheiro"]) == d0 + 1500, "o soco não pagou")
		else:
			var mordeu := await _espera(8.0, func() -> bool: return se.eu.dano.sangrando > 0.5)
			confere(mordeu, "a mordida não machucou")
			await _espera(8.0)
			confere(se.eu.estado == Surfista.TERRA, "o resgate não levou para a areia: %s" % Surfista.NOMES[se.eu.estado])


## Free surf com a IA no lugar do jogador: ondas, notas, recordes, replay.
func _livre(pico: String) -> void:
	Perfil.d["ondas"] = 0
	await j.jogar({"modo": "livre", "pico": pico, "cond": {"altura": 2.0}, "rivais": ["pupo"]})
	_automatico()
	var ok := await _espera(400.0, func() -> bool: return int(Perfil.d["ondas"]) >= 3)
	confere(ok, "menos de 3 ondas em 400 s: %d" % int(Perfil.d["ondas"]))
	await _espera(4.0)
	confere(float((Perfil.d["recordes"].get(pico, {}) as Dictionary).get("nota", 0.0)) > 0.0, "nota não virou recorde")
	confere(not j.se.ultima.is_empty(), "sem gravação da última onda")
	if not j.se.ultima.is_empty():
		var fim := [false]
		var pos := j.se.eu.pos
		j.pausar()
		confere(j.menu.tela().get("id", "") == "pausa", "pausa não abriu")
		j.ver_replay(j.se.ultima, func() -> void: fim[0] = true)
		confere(await _espera(90.0, func() -> bool: return fim[0]), "o replay não terminou")
		confere(j.se.eu.pos.distance_to(pos) < 1.0, "o replay não devolveu o jogador ao lugar")
		j.continuar()


func _bateria(pico: String) -> void:
	await j.jogar({"modo": "bateria", "pico": pico, "cond": {"altura": 2.0}, "tempo": 240.0, "rivais": ["pupo", "florence", "colapinto"]})
	_automatico()
	var ok := await _espera(330.0, func() -> bool: return j.menu.tela().get("id", "") == "resultado")
	confere(ok, "a bateria não chegou ao resultado")
	if j.se.bateria != null:
		var b := j.se.bateria
		for i in 4:
			var o: Array = b.gente[i]["ondas"]
			print("  %-18s total %5.2f  ondas %s%s" % [b.gente[i]["nome"], b.total_de(i), o.map(func(r: Dictionary) -> String: return "%.1f%s" % [r["nota"], "x" if r["queda"] else ""]), "  interferência" if b.gente[i]["interf"] else ""])
		confere(b.classificacao().size() == 4, "classificação incompleta")
	await get_tree().process_frame
	# melhores momentos: as ondas do passado voltam com a linha delas na textura, senão o mar abre um buraco
	confere(not j.se.melhores.is_empty(), "a bateria não guardou melhores momentos")
	if not j.se.melhores.is_empty():
		var velho: Dictionary = j.se.melhores[0]
		for x: Dictionary in j.se.melhores:
			if x["g"].quadros[0].t < velho["g"].quadros[0].t:
				velho = x
		var fim := [false]
		j.ver_replay(velho, func() -> void: fim[0] = true)
		var buraco := 0
		for i in 2400:
			await get_tree().process_frame
			if fim[0]:
				break
			for k in mini(Mar.MAXO, j.se.mar.ondas.size()):
				if not j.se.mar._tem_linha(j.se.mar.ondas[k]):
					buraco += 1
		confere(fim[0], "o replay da bateria não terminou")
		confere(buraco == 0, "replay com %d ondas sem linha" % buraco)


## Uma temporada inteira: joga a primeira bateria de verdade e fecha o resto pelos resultados.
func _circuito(_pico: String) -> void:
	Circuito.nova("medina")
	Perfil.d = JSON.parse_string(JSON.stringify(Perfil.d))
	j.telas._cfg["tempo"] = 0
	j.telas._bateria_circuito()
	await _espera(2.0, func() -> bool: return j.em_jogo)
	confere(j.em_jogo and j.circ, "a bateria do circuito não abriu")
	_automatico()
	confere(await _espera(260.0, func() -> bool: return j.menu.tela().get("id", "") == "resultado"), "a bateria do circuito não terminou")
	var g := 0
	while Circuito.ativa() and not Circuito.t().get("fim", false) and g < 80:
		g += 1
		var mb := Circuito.minha_bateria()
		if mb.is_empty():
			confere(false, "etapa %d, fase %s: o jogador ficou sem bateria" % [int(Circuito.t()["etapa"]), Circuito.t()["chave"]["fase"]])
			break
		var ordem := mb.duplicate()
		if g % 3 != 0:
			ordem.erase("eu")
			ordem.push_front("eu")
		else:
			ordem.erase("eu")
			ordem.append("eu")
		var tot := range(ordem.size()).map(func(i: int) -> float: return 15.0 - i * 2.0)
		Circuito.fechar(ordem, tot)
		Perfil.d = JSON.parse_string(JSON.stringify(Perfil.d))
	confere(bool(Circuito.t().get("fim", false)), "a temporada não terminou em %d baterias" % g)
	var rk := Circuito.ranking()
	confere(rk.size() == 16, "ranking com %d nomes" % rk.size())
	print("  temporada em %d baterias, jogador em %dº com %d pontos" % [g, rk.find("eu") + 1, int(Circuito.t()["pontos"]["eu"])])
	j.menu.trocar(j.telas.ranking())
	await get_tree().process_frame
	j.menu.trocar(j.telas.circuito())
	await get_tree().process_frame
