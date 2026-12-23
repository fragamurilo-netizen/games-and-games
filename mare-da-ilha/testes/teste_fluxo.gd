extends Node
## Sem tela: joga pelos mesmos caminhos do jogador e confere o que saiu.
## bash: godot --headless --fixed-fps 20 --path . -- --tool=teste_fluxo --parte=telas,controle,escola,ilha,jipe,tubarao,livre,facil,mergulho,bateria,circuito
var j: Jogo
var erros := 0
var feitos := 0


func _ready() -> void:
	var a := {"parte": "telas,controle,escola,ilha,jipe,tubarao,livre,facil,mergulho,bateria,circuito", "pico": "noronha"}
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
func _escola(_p: String) -> void:
	var antes := int(Perfil.d["dinheiro"])
	Perfil.d["escola"] = false
	await j.escola()
	confere(j.se != null and j.se.escola != null, "a escola não abriu")
	_automatico()
	var u := j.se.escola
	var t := 0.0
	var feitas := {}
	j.se.juiz.manobra.connect(func(m: Dictionary) -> void: feitas[m["nome"]] = int(feitas.get(m["nome"], 0)) + 1)
	while u.i < 7 and t < 260.0:
		await _espera(1.0)
		t += 1.0
		if int(t) % 40 == 0:
			print("  escola aos %d s: lição %d (%s)  manobras %s  ondas %d" % [int(t), u.i + 1, Escola.LICOES[mini(u.i, 7)][0], feitas, j.se.melhores.size()])
	confere(u.i >= 5, "a IA parou na lição %d" % (u.i + 1))
	while u.i < 7:
		u.cumpre()
	j.se.cam.proxima()
	await _espera(0.5)
	confere(u.pronta(), "a troca de câmera não fechou a aula")
	confere(int(Perfil.d["dinheiro"]) >= antes + Escola.PREMIO, "a escola não pagou o prêmio")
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


func _eixo(eixo: int, v: float, ap := 0) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = ap
	e.axis = eixo
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _botao(b: int, sim: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = sim
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _tecla(k: int, sim: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = sim
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## Um toque anda um item, no analógico, no direcional e no teclado; segurar repete devagar.
func _controle(_p: String) -> void:
	var hd := Vector2i(1920, 1080)
	confere(Perfil.partida(RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, hd) == [2, 1.0], "placa dedicada em Full HD não abre na alta")
	confere(is_equal_approx(float(Perfil.partida(RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, hd * 2)[1]), 0.7), "tela 4K não abre com resolução interna menor")
	confere(Perfil.partida(RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, hd)[0] == 1, "placa integrada não abre na média")
	var antes := [Perfil.d["qualidade"], Perfil.d["escala"]]
	Perfil.d["qualidade"] = 2; Perfil.d["escala"] = 1.0
	for i in Perfil.degraus_a_descer(12.0):
		Perfil.descer_qualidade()
	confere(int(Perfil.d["qualidade"]) == 1 and is_equal_approx(float(Perfil.d["escala"]), 0.6), "a 12 quadros por segundo não desceu três degraus")
	for i in 9:
		Perfil.descer_qualidade()
	confere(int(Perfil.d["qualidade"]) == 0 and is_equal_approx(float(Perfil.d["escala"]), 0.5), "não parou no degrau mais leve")
	Perfil.d["qualidade"] = antes[0]; Perfil.d["escala"] = antes[1]
	Perfil.aplicar_qualidade()
	var m := j.menu
	var conta := [0, 0]
	var itens: Array = []
	for i in 40:
		itens.append({"k": "b", "t": "Item %d" % i, "f": func() -> void: conta[0] += 1})
	m.trocar({"id": "teste", "titulo": "Teste", "itens": itens, "atalhos": [["tubo", "Atalho", func() -> void: conta[1] += 1]]})
	var sel := func() -> int: return int(m.tela()["sel"])
	for v: float in [0.2, 0.4, 0.7, 0.9, 1.0, 0.98, 1.0, 0.6, 0.5, 0.58, 0.45, 0.6]:
		_eixo(JOY_AXIS_LEFT_Y, v)
		_eixo(JOY_AXIS_LEFT_X, 0.1 * v)
		_eixo(JOY_AXIS_LEFT_Y, 0.02, 1)                # outro controle parado, tremendo
	confere(sel.call() == 1, "um toque no analógico andou %d itens" % sel.call())
	for v: float in [0.3, 0.1, -0.2, 0.0]:
		_eixo(JOY_AXIS_LEFT_Y, v)
	await _espera(1.0)
	confere(sel.call() == 1, "andou sozinho depois de soltar: %d" % sel.call())
	_eixo(JOY_AXIS_LEFT_Y, 1.0)
	await _espera(0.35)
	confere(sel.call() == 2, "repetiu cedo demais: %d" % sel.call())
	await _espera(1.15)
	confere(sel.call() >= 6 and sel.call() <= 9, "segurar 1,5 s foi parar no item %d" % sel.call())
	# abrir outra tela com a alavanca ainda presa não anda nela
	m.abrir({"id": "teste2", "titulo": "Teste", "itens": itens.duplicate()})
	await _espera(1.0)
	confere(sel.call() == 0, "a tela nova andou sozinha: %d" % sel.call())
	_eixo(JOY_AXIS_LEFT_Y, 0.0)
	m.voltar()
	m.tela()["sel"] = 10
	for q: Array in [[JOY_BUTTON_DPAD_DOWN, 11], [JOY_BUTTON_DPAD_DOWN, 12], [JOY_BUTTON_DPAD_UP, 11]]:
		_botao(q[0], true)
		_botao(q[0], false)
		confere(sel.call() == q[1], "direcional: item %d, esperado %d" % [sel.call(), q[1]])
	for q: Array in [[KEY_DOWN, 12], [KEY_S, 13], [KEY_W, 12]]:
		_tecla(q[0], true)
		_tecla(q[0], false)
		confere(sel.call() == q[1], "teclado: item %d, esperado %d" % [sel.call(), q[1]])
	for v: float in [0.2, 0.5, 0.8, 1.0, 0.97, 1.0, 0.0]:
		_eixo(JOY_AXIS_TRIGGER_RIGHT, v)
	confere(conta[1] == 1, "o gatilho disparou o atalho %d vezes" % conta[1])
	_botao(JOY_BUTTON_A, true)
	_botao(JOY_BUTTON_A, false)
	confere(conta[0] == 1, "o botão A escolheu %d vezes" % conta[0])
	m.perguntar("Teste", "", "Sim", func() -> void: pass)
	for v: float in [0.5, 0.8, 1.0, 0.95, 1.0]:
		_eixo(JOY_AXIS_LEFT_X, v)
	confere(int(m._pergunta["i"]) == 0, "a pergunta trocou de botão mais de uma vez")
	_eixo(JOY_AXIS_LEFT_X, 0.0)
	m._pergunta = {}
	m.trocar(j.telas.inicio())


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


func _jipe(pico: String) -> void:
	await j.jogar({"modo": "livre", "pico": pico, "cond": {}, "rivais": [], "comeca": "praia"})
	var se := j.se
	var cen := se.mundo.cenario
	confere(cen.jipes.size() == 2, "faltam jipes: %d" % cen.jipes.size())
	if cen.jipes.size() < 2:
		return
	var jp: Jipe = cen.jipes[0]
	var ta: Jipe = cen.jipes[1]
	se.eu.por(jp.porta(), Vector3(0, 0, 1), Surfista.TERRA)
	await _espera(0.3)
	confere(se.perto_de() == "jipe", "ao lado do jipe aparece '%s'" % se.perto_de())
	j._usar()
	confere(se.jipe == jp and se.meu.carona == jp, "não entrou no jipe")
	se.ctrl = null
	var guia := func(fr: float, lado := 0.0, mao := false) -> Callable:
		return func() -> bool:
			se.eu.cmd.tela = Vector2(lado, fr); se.eu.cmd.subir = mao
			return false
	# gente na frente: para, não atravessa
	var povo := cen.vivos.gente.duplicate()
	var g: GentePraia.Pessoa = povo[0]
	cen.vivos.gente.assign([g])
	g.p = Vector2(-20.0, se.mar.praia_z(-20.0) + se.mar.linha_alta + 4.0); g.roteiro = [{"pose": "em_pe", "dura": 999.0, "rumo": 0.0}]; g.i = -1; g.t = 0.0
	jp.por(g.p.x - 8.0, g.p.y, PI * 0.5)
	await _espera(3.0, guia.call(1.0))
	confere(Vector2(jp.pos.x, jp.pos.z).distance_to(g.p) > 1.1, "passou por cima de alguém")
	cen.vivos.gente.clear()
	# areia seca: anda, vira e para sem capotar
	jp.por(-20.0, se.mar.praia_z(-20.0) + se.mar.linha_alta + 4.0, PI * 0.5)
	var p0 := jp.pos
	await _espera(5.0, guia.call(1.0))
	var v := jp.vel.length()
	print("  jipe: 5 s de areia, %.1f m a %.1f m/s" % [jp.pos.distance_to(p0), v])
	confere(v > 6.0 and v < 20.0, "velocidade na areia: %.1f" % v)
	confere(jp.global_basis.y.y > 0.93 and absf(jp.pos.y - jp.chao(jp.pos.x, jp.pos.z)) < 0.35, "saiu do chão ou tombou (cima %.2f, altura %.2f)" % [jp.global_basis.y.y, jp.pos.y - jp.chao(jp.pos.x, jp.pos.z)])
	confere(se.eu.pos.distance_to(jp.pos) < 0.1, "o surfista ficou para trás")
	var r0 := jp.rumo
	await _espera(1.2, guia.call(0.3, 1.0))
	confere(wrapf(jp.rumo - r0, -PI, PI) < -0.3, "virar para a direita girou %.2f" % wrapf(jp.rumo - r0, -PI, PI))
	await _espera(3.0, guia.call(0.0, 0.0, true))
	confere(jp.vel.length() < 0.1, "não parou: %.2f" % jp.vel.length())
	await _espera(2.0, guia.call(-1.0))
	confere(jp.vel.dot(jp.frente()) < -1.0, "não dá ré")
	# água: para antes de afundar
	jp.por(0.0, se.mar.praia_z(0.0) + 8.0, PI)
	await _espera(8.0, guia.call(1.0))
	confere(se.mar.praia_z(jp.pos.x) - jp.pos.z < 9.5, "o jipe foi para o fundo: %.1f m" % (se.mar.praia_z(jp.pos.x) - jp.pos.z))
	await _espera(6.0, guia.call(-1.0))
	confere(jp.pos.z - se.mar.praia_z(jp.pos.x) > -7.0, "ficou preso na água")
	cen.vivos.gente.assign(povo)
	# batida: não entra na loja nem nas casas
	var cs: Array = cen.solidos[0]
	jp.por(cs[0], cs[1] - 16.0, 0.0)
	await _espera(5.0, guia.call(1.0))
	var q := (Vector2(jp.pos.x, jp.pos.z) - Vector2(cs[0], cs[1])).rotated(cs[4])
	confere(absf(q.x) > float(cs[2]) or absf(q.y) > float(cs[3]), "atravessou a parede: %s" % q)
	await _espera(2.0, guia.call(0.0, 0.0, true))
	var desce := InputEventAction.new()
	desce.action = "usa"; desce.pressed = true
	se._unhandled_input(desce)
	confere(se.jipe == null and se.eu.estado == Surfista.TERRA, "não desceu do jipe")
	# a pé também não atravessa parede
	se.eu.por(Vector3(cs[0], 0, cs[1] - 9.0), Vector3(0, 0, 1), Surfista.TERRA)
	await _espera(8.0, func() -> bool:
		se.eu.cmd.andar = Vector2(0, 1)
		return false)
	q = (Vector2(se.eu.pos.x, se.eu.pos.z) - Vector2(cs[0], cs[1])).rotated(cs[4])
	confere(absf(q.x) > float(cs[2]) or absf(q.y) > float(cs[3]), "a pé atravessou a parede: %s" % q)
	se.eu.cmd.andar = Vector2.ZERO
	# o outro anda sozinho pela estrada
	var ta0 := ta.pos
	await _espera(12.0)
	var fora := absf(ta.pos.z - se.mar.praia_z(ta.pos.x) - se.mundo.relevo.estrada_r)
	print("  jipe da estrada: %.1f m em 12 s, %.1f m do meio" % [ta.pos.distance_to(ta0), fora])
	confere(ta.pos.distance_to(ta0) > 20.0 and fora < 2.5, "o jipe da estrada não anda direito")
	ta.por(Relevo.ESTRADA_X - 14.0, se.mar.praia_z(Relevo.ESTRADA_X - 14.0) + se.mundo.relevo.estrada_r, PI * 0.5)
	ta.sentido = 1.0
	confere(await _espera(40.0, func() -> bool: return ta.sentido < 0.0 and ta.pos.x < Relevo.ESTRADA_X - 30.0), "não fez a volta no fim da estrada (x %.0f)" % ta.pos.x)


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


func _aperta(acao: String, seg := 0.1) -> void:
	Input.action_press(acao)
	await _espera(seg)
	Input.action_release(acao)
	await get_tree().process_frame


## Controle fácil de verdade, com as teclas: aula, onda, manobra, volta ao pico.
func _facil(pico: String) -> void:
	Perfil.d["controle"] = 0
	Perfil.d["ondas"] = 0
	Aula.recomecar()
	await j.jogar({"modo": "livre", "pico": pico, "cond": {"altura": 2.0}, "rivais": ["pupo"]})
	var se := j.se
	confere(se.ctrl != null and se.ctrl.facil != null, "não ligou o controle fácil")
	confere(se.aula.atual() == 0, "a aula não começou do início")
	for n in 3:
		confere(await _espera(12.0, func() -> bool: return se.eu.estado == Surfista.SENTADO), "onda %d: não está sentado no pico" % n)
		await _aperta("levanta")
		confere(se.ctrl.facil.quer_onda, "o botão não pediu a onda")
		var ok := await _espera(300.0, func() -> bool: return se.eu.estado == Surfista.SURFANDO)
		confere(ok, "onda %d: não ficou em pé (%s)" % [n, Surfista.NOMES[se.eu.estado]])
		if not ok:
			return
		await _aperta("baixo", 1.0)
		await _aperta("levanta", 0.1)
		await _espera(1.4)
		await _aperta("cima", 0.8)
		await _aperta("levanta", 1.4)
		confere(await _espera(90.0, func() -> bool: return int(Perfil.d["ondas"]) > n), "a onda %d não terminou" % n)
	confere(se.aula.atual() < 0 or se.aula.atual() >= 3, "a aula não andou: passo %d" % se.aula.atual())
	var modo := int(Perfil.d["controle"])
	for m in [1, 2, 0]:
		Perfil.d["controle"] = m
		se.trocar_controle()
		confere((se.ctrl.facil != null) == (m == 0), "troca de controle %d" % m)
	Perfil.d["controle"] = modo


## Larga a prancha, mergulha, pega uma concha, volta e monta; depois deixa a prancha na areia.
func _mergulho(pico: String) -> void:
	Perfil.d["controle"] = 0
	Perfil.d["caderno"] = {}
	await j.jogar({"modo": "livre", "pico": pico, "cond": {"altura": 1.5}, "rivais": []})
	var se := j.se
	var s := se.eu
	await _espera(0.3)
	await _aperta("fura")
	confere(s.estado == Surfista.MERGULHO and s.longe, "não mergulhou: %s" % Surfista.NOMES[s.estado])
	se.cam._inc = -0.7
	await _aperta("cima", 1.5)
	confere(s.prof > 0.8, "não desceu para onde olha: %.2f m" % s.prof)
	confere(se.cam.global_position.y < se.mar.altura_em(se.cam.global_position.x, se.cam.global_position.z), "a câmera ficou fora da água")
	confere(se.vida != null and se.vida.conchas.size() == 6, "sem conchas no fundo")
	var c: Vector3 = se.vida.conchas[0]["pos"]
	s.pos = c + Vector3(0.4, 0.6, 0)
	s.vel = Vector3.ZERO
	await _espera(0.1)
	confere(se.vida.perto != "", "concha ao lado sem aviso")
	var d0 := int(Perfil.d["dinheiro"])
	se.vida.pegar()
	confere(int(Perfil.d["dinheiro"]) == d0 + 80 and se.vida.conchas.size() == 5, "a concha não foi guardada")
	await _aperta("levanta", 0.2)
	Input.action_press("levanta")
	confere(await _espera(12.0, func() -> bool: return s.estado == Surfista.NADANDO), "não voltou à tona")
	Input.action_release("levanta")
	var pr := se.meu.prancha.global_position
	confere(pr.is_finite() and Vector2(pr.x - s.boia.x, pr.z - s.boia.z).length() < 12.0, "a prancha fugiu: %s" % [pr - s.boia])
	s.pos = Vector3(s.pos_prancha.x + 1.0, 0, s.pos_prancha.z)
	confere(s.pode_montar(), "ao lado da prancha e não pode montar")
	s.montar_de_novo()
	await _espera(0.3)
	confere(s.estado in [Surfista.SENTADO, Surfista.REMANDO] and not s.longe, "não montou de volta")
	# areia
	var x := se.mar.lado * 12.0
	s.por(Vector3(x, 0, se.mar.praia_z(x) + 8.0), Vector3(0, 0, -1), Surfista.TERRA)
	s.na_mao = true
	await _espera(0.2)
	s.soltar_na_areia()
	confere(not s.na_mao and s.longe, "não deixou a prancha na areia")
	await _espera(1.0)
	confere(absf(se.meu.prancha.global_position.y - se.mar.chao(s.boia.x, s.boia.z)) < 0.6, "prancha longe da areia")
	s.soltar_na_areia()
	confere(s.na_mao, "não pegou a prancha de volta")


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
