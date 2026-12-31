extends RefCounted
## Cliques de verdade, com o ponteiro, nas telas em que a pessoa escolhe e prende. --tool=cliques roda tudo; --so=decisoes, só uma parte.
## Cada parte começa numa partida nova: o ci.sh roda todas ao mesmo tempo.

const PARTES := ["sorteio", "tarefas", "conforto", "agenda", "visual", "visual2", "visual3", "marca", "decisoes", "carreira", "lugares", "mesa", "cabine", "criacao", "campanha"]

var jogo: Node
var falhas := 0
var feitos := 0


func ok(cond: bool, nome: String) -> void:
	feitos += 1
	if not cond:
		falhas += 1
		print("FALHOU: ", nome)


func passa(n := 3) -> void:
	for i in n: await jogo.get_tree().process_frame


func tecla(k: Key) -> void:
	for desce in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.pressed = desce
		jogo.get_viewport().push_input(e, true)
	await passa(2)


func clica(c: Control) -> void:
	var pai := c.get_parent()
	while pai and not pai is ScrollContainer: pai = pai.get_parent()
	if pai:
		pai.ensure_control_visible(c)
		await passa(2)
	await clica_em(c.get_global_transform() * (c.size * 0.5))


func clica_em(p: Vector2) -> void:
	var v := jogo.get_viewport()
	var mv := InputEventMouseMotion.new()
	mv.position = p
	mv.global_position = p
	v.push_input(mv, true)
	await passa(1)
	for desce in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = p
		e.global_position = p
		e.pressed = desce
		v.push_input(e, true)
		await passa(1)
	await passa(4)


func botoes(raiz: Node, dica: String) -> Array:
	return raiz.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and (String(b.tooltip_text).begins_with(dica) or b.text == dica))


func rodar(raiz: Node, so := "") -> int:
	jogo = raiz
	Mundo.PASTA = "user://teste_cliques"
	jogo.PREFS = "user://teste_cliques.cfg"
	for p in PARTES:
		if so not in ["", p]: continue
		jogo.iniciar(Mundo.novo("Cliques", "medio", 2027, "US", 11, 2 if p == "decisoes" else 0))
		await call("_" + p)
	jogo._fecha_camada()
	await passa(6)
	while Fabrica.ocupada(): await passa(1)   # sair com um desenho pela metade acusa vazamento
	print("Cliques: %d verificações, %d falhas" % [feitos, falhas])
	return mini(falhas, 1)


## Sortear uma ideia, com cadeado em cada peça.
func _sorteio() -> void:
	jogo.ir("roteiros")
	await passa()
	await clica(botoes(jogo, "Sortear uma ideia")[0])
	var est: Dictionary = jogo.estado("roteiros")
	ok(est.aba == "surpresa", "a aba abre")
	var bs := botoes(jogo, "Prender")
	ok(bs.size() == Sorteio.PECAS.size(), "um cadeado por peça: %d" % bs.size())
	await clica(bs[0])
	ok(est.travas == ["genero"], "o cadeado prende: %s" % str(est.travas))
	await clica(botoes(jogo, "Prender")[3])
	ok(est.travas.size() == 2, "prende o segundo: %s" % str(est.travas))
	ok(botoes(jogo, "Sortear uma ideia")[0].get_theme_stylebox("normal").border_color.a > 0.5, "a aba aberta é a sublinhada")
	var g: String = est.ideia.genero
	await clica(botoes(jogo, "Sortear o resto")[0])
	ok(est.ideia.genero == g and est.travas.size() == 2, "o preso continua depois de sortear")
	await clica(botoes(jogo, "Soltar tudo")[0])
	ok(est.travas.is_empty(), "solta tudo")
	for x in Sorteio.PECAS:
		var antes: Dictionary = est.ideia
		var i := Sorteio.PECAS.find(x)
		await clica(botoes(jogo, "Sortear só isto")[i])
		var d: Dictionary = est.ideia
		var mudou: bool = d.gancho != antes.gancho if x[0] == "enredo" else str(d[x[0]]) != str(antes[x[0]])
		ok(mudou, "o dado de %s muda a peça: %s" % [x[1], str(antes.get(x[0], ""))])
	est.travas = ["enredo"]
	jogo.tela_no.refaz()
	await passa()
	ok(botoes(jogo, "Preso junto").size() == 3, "prender o enredo mostra o que veio junto")


## Os botões que fazem a tarefa, com o ponteiro.
func _tarefas() -> void:
	var m: Mundo = jogo.m
	jogo._fecha_camada()
	jogo.ir("roteiros")
	await passa()
	var antes: int = m.meus().size()
	await clica(botoes(jogo.corpo.get_parent().get_parent(), "\"")[0])
	if m.meus().size() == antes: await clica(botoes(jogo.corpo.get_parent().get_parent(), "\"")[0])   # gasto alto pede o segundo clique
	ok(m.meus().size() == antes + 1, "comprar a melhor história com um clique")
	var f: Dictionary = m.meus("desenvolvimento")[-1]
	jogo.filme_sel = f.id
	jogo.ir("filmes")
	await passa()
	await clica(botoes(jogo, "Mostra um nome")[0])
	var es: Array = jogo.camada.find_children("*", "Escalacao", true, false)
	ok(es.size() == 1, "a janela de contratar abre")
	if es.is_empty(): return
	var e: Escalacao = es[0]
	var n := e.fora.size()
	ok(n >= 8, "um nome por cargo: %d" % n)
	await clica(botoes(e, "Segurar")[0])
	var c: String = e.presos.keys()[0]
	var id: String = e.fora[c].id
	await clica(botoes(e, "Troca quem não está preso")[0])
	ok(e.fora[c].id == id, "o cadeado segura a pessoa")
	await clica(botoes(e, Atalhos.ESTILOS.estrelas[1])[0])
	ok(e.estilo == "estrelas" and e.fora[c].id == id, "mudar o estilo respeita o cadeado")
	await clica(botoes(e, Atalhos.ESTILOS.economia[1])[0])
	var vai: Array = e.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with("Contratar "))
	await clica(vai[0])
	ok(Producao.falta(f).size() <= 1 and not jogo.camada.visible, "um clique contrata todo mundo (faltam %d)" % Producao.falta(f).size())


## Opções, destino no calendário, volta de semana e cerimônias desligadas.
func _conforto() -> void:
	var m: Mundo = jogo.m
	m.comprar_roteiro(m.roteiros[0].id)
	for a in Opcoes.ABAS:
		jogo.opcoes(a[0])
		await passa()
		ok(jogo.camada.visible, "opções: " + a[1])
	await clica(jogo.camada.find_children("*", "Button", true, false).filter(func(b): return b.text == "Pronto")[0])
	ok(not jogo.camada.visible, "Pronto fecha as opções")
	jogo._preferencia("noites", "nunca")
	jogo._preferencia("seguir", true)
	for k in 6:
		jogo._passa_semana()
		await passa(1)
		while m.pendencias: m.decidir(0)
		jogo.atualizar()
	var s: int = m.semana
	ok(Opcoes.copias(m).any(func(x): return x.vaga == "semana" and x.semana == s - 1), "a cópia da semana anterior existe")
	var caixa: float = m.estudio.caixa
	jogo.desfaz_semana()
	await passa()
	ok(jogo.m.semana == s - 1, "desfazer volta uma semana")
	m = jogo.m
	var d: Array = jogo.destinos()
	ok(d.size() >= 6 and d.all(func(x): return x[1] > m.semana), "destinos no futuro")
	jogo.ir_ate(d[0][0], d[0][1])
	ok(jogo.veloc == 3, "o tempo corre até o destino")
	for k in 80:
		if m.semana >= d[0][1]: break
		if jogo.veloc == 0:
			while m.pendencias: m.decidir(0)
			jogo.atualizar()
			jogo.pular()
		jogo._passa_semana()
	ok(m.semana == d[0][1] and jogo.veloc == 0, "e para no dia: %d de %d" % [m.semana, d[0][1]])
	m.pendencias.append({"tipo": "estreia", "filme": m.meus()[0].id, "titulo": "Teste", "texto": "", "opcoes": [{"t": "Continuar", "det": "", "custo": 0.0, "r": ""}]})
	jogo.atualizar()
	await passa()
	ok(m.pendencias.is_empty() and not jogo.camada.visible, "cerimônia desligada não abre")
	var ini := Time.get_ticks_msec()
	Opcoes.guarda(jogo)
	print("    cópia da semana em %d ms" % (Time.get_ticks_msec() - ini))


## A folha do ano com o ponteiro: escolher a semana, correr até ela, parar, retomar, desistir e voltar por uma lata.
func _agenda() -> void:
	var m: Mundo = jogo.m
	jogo._preferencia("noites", "nunca")
	jogo._preferencia("seguir", true)
	for k in 5:
		jogo._passa_semana()
		await passa(1)
		while m.pendencias: m.decidir(0)
		jogo.atualizar()
	var abre := func() -> Folhinha:
		jogo.agenda()
		await passa()
		return jogo.camada.find_children("*", "Folhinha", true, false)[0]
	var f: Folhinha = await abre.call()
	var hoje: int = m.semana
	ok(f.sel == hoje and f._latas.size() >= 1 and f._canhotos.size() >= 6, "abre na semana de hoje com latas e canhotos: %d e %d" % [f._latas.size(), f._canhotos.size()])
	await tecla(KEY_DOWN)
	ok(f.sel == hoje + 1, "a seta para baixo anda uma semana")
	await tecla(KEY_PAGEDOWN)
	ok(f.sel == hoje + 53 and f.ano == m.ano() + 1, "Page Down vai para o outro ano")
	await tecla(KEY_HOME)
	ok(f.sel == hoje, "Home volta para hoje")
	var alvo := hoje + 8
	var folha: Folhinha.Folha = f._folha
	var casa: Rect2 = folha.caixas[posmod(alvo, 52)]
	await clica_em(folha.get_global_transform() * casa.get_center())
	ok(f.sel == alvo and not botoes(f, "Avançar até aqui").is_empty(), "clicar na folha escolhe a semana: %d" % (f.sel - hoje))
	await clica(botoes(f, "Avançar até aqui")[0])
	ok(not jogo.camada.visible and jogo.veloc == 3 and int(jogo.destino.get("ate", -1)) == alvo, "o tempo corre até a semana escolhida")
	var c: Contagem = jogo.find_children("*", "Contagem", true, false)[0]
	ok(c.visible and c._falta.text.contains("8 semanas"), "o contador mostra quanto falta: %s" % c._falta.text)
	await clica(c._botao)
	ok(jogo.veloc == 0 and c.visible and c._botao.text == "Seguir", "Parar segura a viagem sem perder a data")
	await clica(c._botao)
	ok(jogo.veloc == 3, "Seguir retoma")
	jogo.define_veloc(0)
	await clica(c.get_children()[-1])
	await passa(20)
	ok(jogo.destino.is_empty() and not c.visible, "o X desiste da data")
	f = await abre.call()
	var velha: Folhinha.Lata = f._latas.filter(func(l): return int(l.dados.semana) < m.semana)[0]
	var s: int = velha.dados.semana
	await clica(velha)
	ok(f.sel == s, "a lata mostra a sua semana")
	await clica(botoes(f, "Voltar para esta semana")[0])
	await passa()
	ok(jogo.m.semana == s, "e volta para ela: %d" % jogo.m.semana)
	f = await abre.call()
	ok(f.copias.values().any(func(x): return x.vaga == "depois"), "o presente fica na lata azul")
	await tecla(KEY_ESCAPE)
	ok(not jogo.camada.visible, "Esc fecha a agenda")


## As opções na cabine de projeção: latas, chaves, tiras, discos e a mesa de som, com e sem partida aberta.
## A mesa da presidência, o prédio dos setores e o palco da sabatina respondem ao clique.
func _mesa() -> void:
	var m: Mundo = jogo.m
	jogo._preferencia("noites", "nunca")
	jogo.ir("escritorio")
	await passa(6)
	var t: Tela = jogo.tela_no
	var mesa: MesaPresidencia = t.find_children("*", "MesaPresidencia", true, false)[0]
	ok(mesa._p.objetos.size() == 4 and mesa.metas.size() == m.metas.size(), "a mesa abre com quatro objetos e a carta do conselho")
	var fone: Control = mesa._p.objetos[2]
	await clica(fone._g)
	await passa(4)
	ok(jogo.local == "diretoria" and jogo.estado("diretoria").aba == "selecao", "o telefone leva a contratar")
	jogo.ir("escritorio")
	await passa(6)
	t = jogo.tela_no
	mesa = t.find_children("*", "MesaPresidencia", true, false)[0]
	var recados := mesa.find_children("*", "PanelContainer", true, false).filter(func(x): return x is MesaPresidencia.Recado)
	ok(recados.size() == mesa.avisos.size(), "cada aviso vira um recado na bandeja: %d" % recados.size())
	var folha: Control = mesa.find_children("*", "Control", true, false).filter(func(x): return x is MesaPresidencia.Pagina)[0]
	await clica(folha)
	await passa(4)
	ok(t.est.aba == "contas", "a folha do caixa abre as contas")
	t.muda("aba", "setores")
	await passa(4)
	m.estudio.caixa = 9000.0
	t.refaz()
	await passa(4)
	var k: String = Banco.mercado.departamentos.keys()[0]
	var antes := m.nivel(k)
	await clica(t.find_children("*", "Button", true, false).filter(func(x): return x.text.begins_with("Ampliar por"))[0])
	await passa(4)
	ok(m.nivel(k) == antes + 1, "ampliar acende mais uma luz na sala: %d" % m.nivel(k))
	t = jogo.tela_no             # a obra redesenha o lugar inteiro
	for a in ["historia", "trofeus"]:
		t.muda("aba", a)
		await passa(4)
		ok(t._raiz.get_combined_minimum_size().x < 1500.0, "%s cabe na página" % a)
	jogo.estado("acervo").aba = "sabatina"
	jogo.ir("acervo")
	await passa(6)
	t = jogo.tela_no
	await clica(t.find_children("*", "Button", true, false).filter(func(x): return x.text == "Começar")[0])
	await passa(4)
	ok(t.est.has("quiz") and t.est.quiz.n == 0, "Começar abre a primeira pergunta no palco")
	jogo.estado("viagens").aba = "passaporte"
	jogo.ir("viagens")
	await passa(6)
	ok(jogo.tela_no.find_children("*", "AspectRatioContainer", true, false).size() == 1, "o passaporte abre")


func _cabine() -> void:
	var abre := func(aba: String) -> Cabine:
		jogo.opcoes(aba)
		await passa()
		return jogo.camada.find_children("*", "Cabine", true, false)[0]
	var c: Cabine = await abre.call("tela")
	for l in c._latas:
		await clica(l)
		ok(c.aba == l.get_meta("aba") and c._corpo.get_child_count() > 0 and c._visor.get_child_count() > 0 and c._titulo.text == String(l.nome).to_upper(), "a lata %s abre a ficha e muda o aparelho" % l.nome)
	c = await abre.call("tempo")
	var antes: bool = Opcoes.ler(jogo, "pausa_vermelho")
	var chave: Cabine.Chave = c._corpo.find_children("*", "Button", true, false).filter(func(x): return x is Cabine.Chave)[1]
	await clica(chave)
	ok(Opcoes.ler(jogo, "pausa_vermelho") != antes and chave.ligada != antes, "a chave do caixa negativo vira e guarda")
	await clica(chave)
	ok(Opcoes.ler(jogo, "pausa_vermelho") == antes, "e volta")
	await clica(botoes(c, "Curta")[0])
	ok(int(Opcoes.ler(jogo, "ritmo")) == 60, "a tira escolhe o ritmo da semana")
	c = await abre.call("som")
	var fader: Cabine.Fader = c._visor.find_children("*", "Control", true, false).filter(func(x): return x is Cabine.Fader)[1]
	await clica(fader)
	ok(absi(int(Opcoes.ler(jogo, "musica")) - 50) <= 10 and fader.valor == int(Opcoes.ler(jogo, "musica")), "clicar no meio do trilho põe a música perto da metade: %d" % fader.valor)
	fader.grab_focus()
	var v: int = fader.valor
	await tecla(KEY_UP)
	ok(fader.valor == v + 5, "a seta sobe o volume de 5 em 5")
	var discos := c._corpo.find_children("*", "Control", true, false).filter(func(x): return x is Cabine.Disco)
	ok(discos.size() == Trilha.FAIXAS.size() + 1, "um disco por banda e um para acompanhar a época")
	var neon: Array = discos.filter(func(d): return d.id == "neon")
	await clica(neon[0])
	ok(Opcoes.ler(jogo, "banda") == "neon" and Trilha.vez(1950) == "neon", "o disco prende a banda")
	await clica(botoes(jogo.camada, "Voltar ao padrão")[0])
	await passa()
	ok(Opcoes.ler(jogo, "banda") == "" and int(Opcoes.ler(jogo, "ritmo")) == 100 and int(Opcoes.ler(jogo, "musica")) == Opcoes.PADRAO.musica, "voltar ao padrão desfaz tudo")
	await tecla(KEY_ESCAPE)
	ok(not jogo.camada.visible, "Esc fecha as opções")
	jogo.mostrar_menu()
	await passa()
	for a in Opcoes.ABAS:
		c = await abre.call(a[0])
		ok(c.aba == a[0] and c._corpo.get_child_count() > 0, "sem partida aberta, a ficha %s funciona" % a[1])
	ok(botoes(jogo.camada, "Voltar à pausa").is_empty(), "sem partida não há pausa para voltar")


## Uma casa do começo ao fim: a sala de viagens, a mesa do contrato, o jornal da estreia e a partida que nasce disso.
func _criacao() -> void:
	jogo.mostrar_menu()
	await passa(4)
	var menu: Node = jogo.get_children().filter(func(x): return x.has_method("etapa"))[-1]
	menu._criar()
	menu.etapa(2)
	await passa(8)
	var acha := func(tipo: String) -> Node: return menu.pagina.find_children("*", tipo, true, false)[0]
	var v: MesaViagem = acha.call("MesaViagem")
	v.busca.text = "toquio"
	v.busca.text_changed.emit("toquio")
	await passa(3)
	ok(v._linhas.filter(func(x): return x[1].visible).size() == 1, "a busca sem acento acha Tóquio")
	await clica(botoes(v, "Tóquio")[0])
	ok(menu.onde.cidade == "toquio" and menu.onde.iso == "JP" and menu.opt.cidade == "toquio", "o fichário escolhe a cidade: %s" % menu.onde.cidade)
	v.busca.text = ""
	v.busca.text_changed.emit("")
	var paris: Dictionary = Sedes.cidades().paris
	await clica_em(v.mapa.get_global_transform() * v.mapa.ponto(paris.lat, paris.lon))
	ok(menu.onde.cidade == "paris" and menu.onde.iso == "FR", "a tachinha do mapa escolhe a cidade: %s" % menu.onde.cidade)
	await clica(botoes(v, "1950")[0])
	ok(menu.onde.ano == 1950, "a década no calendário: %d" % menu.onde.ano)
	await clica(botoes(v, "Um ano depois")[0])
	ok(menu.onde.ano == 1951, "um ano depois: %d" % menu.onde.ano)
	await clica(botoes(v, "Fixar e comparar")[0])
	ok(menu.onde.pinos == ["paris"] and menu.onde.cidade != "paris", "fixar abre a comparação: %s" % str(menu.onde.pinos))
	await clica(botoes(v, "Ficar aqui")[0])
	ok(menu.onde.cidade == "paris" and menu.onde.pinos.size() == 1, "ficar aqui troca as duas: %s" % menu.onde.cidade)
	await clica(botoes(v, "Soltar")[0])
	ok(menu.onde.pinos.is_empty() and menu.onde.cidade == "paris", "soltar volta à ficha de uma cidade só")
	ok(v.get_global_rect().encloses(v._ficha.get_global_rect()), "a ficha cabe na tela")

	menu.etapa(3)
	await passa(8)
	var t: MesaContrato = acha.call("MesaContrato")
	await clica(t._modelos.gigante)
	ok(menu.criacao.porte == "gigante" and not menu.opt.sala, "a maquete escolhe o tamanho: %s" % menu.criacao.porte)
	await clica(t._papeis.socio)
	ok(menu.opt.capital == "socio" and t._clausula.capital.text.contains("65%"), "o papel escolhe o capital e o contrato muda")
	var passo: float = t._carimbos.size.x / Selo.MANIFESTOS.size()
	var no_segundo: Vector2 = t._carimbos.get_global_transform() * Vector2(passo * 1.5, 60)
	await clica_em(no_segundo)
	ok(menu.opt.selo == Selo.MANIFESTOS.keys()[1], "o carimbo escolhe o selo: %s" % menu.opt.selo)
	await clica_em(no_segundo)
	ok(menu.opt.selo == "", "o mesmo carimbo de novo tira o selo")
	await clica_em(no_segundo)
	await clica(botoes(t, Bastidores.NIVEIS[0][1])[0])
	ok(menu.criacao.bastidor == 0, "o quadradinho muda os bastidores")
	await clica(botoes(t, "Os filmes da história real")[0])
	ok(not menu.opt.historia_alternativa, "o quadradinho muda a agenda histórica")
	t.nome.text = "Casa do Teste Comprido de Trinta e Um"
	t.nome.text_changed.emit(t.nome.text)
	ok(menu.criacao.estudio.begins_with("Casa do Teste"), "o nome vai do contrato para a casa")
	ok(t.get_global_rect().encloses(t._folha.get_global_rect()), "o contrato cabe na tela")

	menu.etapa(menu.FIM)
	await passa(8)
	var j: PrimeiraPagina = acha.call("PrimeiraPagina")
	ok(j.find_children("*", "Label", true, false).any(func(l): return l.text.contains("Casa do Teste")), "o jornal dá o nome da casa na manchete")
	ok(j.get_global_transform().origin.y + j.size.y * j.scale.y < jogo.get_viewport().get_visible_rect().size.y - 40.0, "o jornal não passa da barra de baixo")
	await clica(botoes(menu, "Abrir o estúdio")[0])
	await passa(8)
	var m: Mundo = jogo.m
	ok(m != null and m.estudio.nome.begins_with("Casa do Teste") and m.estudio.pais == "FR" and m.ano() == 1951, "a partida nasce com o nome, o país e o ano")
	ok(m.estudio.porte == "gigante" and m.fundador.votos == 65 and m.estudio.selo.id == Selo.MANIFESTOS.keys()[1], "a partida nasce com o tamanho, o sócio e o selo")


## Mudar o visual no meio da carreira, em duas partes: modelo pronto, desfazer, refazer e abas; depois cor, miniatura e confirmar.
func _visual() -> void: await _espelho(1)
func _visual2() -> void: await _espelho(2)
func _visual3() -> void:
	# Trocar de tela com retratos na fila: os que ninguém segura saem, e a oficina não fica girando à toa.
	var f := Fisico.sortear(RandomNumberGenerator.new(), {})
	for i in 12: Fabrica.busto(f, {"idade": 20.0 + i, "expr": "neutro", "roupa": "camisa"}, 300, 380, "retrato")
	var ate := Time.get_ticks_msec() + 20000
	while Fabrica.ocupada() and Time.get_ticks_msec() < ate: await jogo.get_tree().process_frame
	ok(not Fabrica.ocupada(), "retratos abandonados saem da fila")
	await _espelho(3)


func _espelho(qual: int) -> void:
	var m: Mundo = jogo.m
	if not m.fundador: Fundador.comecar(m, Fundador.opcoes("US", m.ano()), true)
	jogo.ir("fundador")
	jogo.estado("fundador").aba = "perfil"
	jogo.atualizar()
	await passa()
	await clica(botoes(jogo, "Mudar meu visual")[0])
	var p: Node = jogo.camada.get_child(0)
	var ed: EditorFundador = p.find_children("*", "EditorFundador", true, false)[0]
	var comando := func(n: String) -> Button: return p.find_children(n, "Button", true, false)[0]
	await passa()
	var chapeu: String = ed.d.ficha.chapeu
	var miniaturas := func() -> Array: return ed.find_children("*", "TextureRect", true, false).filter(func(t): return t.get_parent() is PanelContainer and t.get_parent().clip_contents)
	var fotos: Array = miniaturas.call()
	if qual > 1:
		await _espelho2(ed, miniaturas, qual)
		return
	ok(fotos.size() == Visual.modelos(m.ano()).size(), "uma foto por visual pronto (%d de %d)" % [fotos.size(), Visual.modelos(m.ano()).size()])
	await clica(fotos[0])
	await passa()
	ok(ed.d.ficha.chapeu == "bone" and not comando.call("Desfazer").disabled, "o visual pronto veste e o desfazer acende")
	await clica(comando.call("Desfazer"))
	await passa()
	ok(ed.d.ficha.chapeu == chapeu and comando.call("Desfazer").disabled and not comando.call("Refazer").disabled, "desfazer volta ao que era")
	await clica(comando.call("Refazer"))
	await passa()
	ok(ed.d.ficha.chapeu == "bone", "refazer veste de novo")
	for x in EditorFundador.ABAS:
		if x[0] not in EditorFundador.DO_VISUAL: continue
		await clica(botoes(ed, x[1])[0])
		ok(ed.est.aba_pessoa == x[0], "abre " + x[1])


func _espelho2(ed: EditorFundador, miniaturas: Callable, qual: int) -> void:
	var m: Mundo = jogo.m
	var fotos: Array = miniaturas.call()
	await clica(fotos[0])
	await passa()
	for x in [["Rosto", ["Escolher", "Traços", "Pele e olhos", "Maquiagem", "Marcas e tatuagens"]], ["Cabelo", ["Corte", "Barba e bigode", "Com o tempo"]]] if qual == 2 else [["Roupa", ["Guarda-roupa", "Cores e calçado", "Óculos", "Chapéus", "Joias", "Do ofício"]], ["Foto", ["Luz e fundo", "Expressão e pose"]]]:
		await clica(botoes(ed, x[0])[0])
		for k in x[1]:
			await clica(botoes(ed, k)[0])
			ok(ed._rola.get_child_count() > 0, "abre %s, %s" % [x[0], k])
	if qual == 2:
		await _espelho_olhos(ed)
		return
	await clica(botoes(ed, "Roupa")[0])
	await clica(botoes(ed, "Óculos")[0])
	fotos = miniaturas.call()
	ok(fotos.size() == Marcas.OCULOS.size(), "uma miniatura por óculos (%d de %d)" % [fotos.size(), Marcas.OCULOS.size()])
	await clica(fotos[1])
	ok(ed.d.ficha.oculos == Marcas.OCULOS.keys()[1], "a miniatura põe os óculos")


func _espelho_olhos(ed: EditorFundador) -> void:
	var m: Mundo = jogo.m
	await clica(botoes(ed, "Rosto")[0])
	await clica(botoes(ed, "Pele e olhos")[0])
	await clica(botoes(ed, "#4c7fa8")[0])
	ok(ed.d.ficha.olhos == "4c7fa8", "a amostra pinta os olhos")
	ok(m.fundador.ficha.olhos != "4c7fa8", "nada muda antes de confirmar")
	await clica(botoes(jogo.camada, "Usar este visual")[0])
	ok(m.fundador.ficha.olhos == "4c7fa8" and m.pessoa(Fundador.ID).ficha_propria.chapeu == "bone" and not jogo.camada.visible, "confirmar vale para a carreira")


## Ateliê do logotipo: abas, cadeado, sorteio, desfazer e confirmar, pela tela do selo.
func _marca() -> void:
	var m: Mundo = jogo.m
	jogo.ir("selo")
	jogo.atualizar()
	await passa()
	await clica(botoes(jogo, "Mudar o logotipo")[0])
	var at: OficinaMarca = jogo.camada.find_children("*", "OficinaMarca", true, false)[0]
	for x in OficinaMarca.ABAS:
		await clica(botoes(jogo.camada, x[1]).filter(func(b): return str(b.get_meta("valor", "")) == x[0])[0])
		ok(at.est.aba_marca == x[0] and at._miolo.get_child_count() > 0, "abre " + x[1])
	var era: Dictionary = at.marca()
	await clica(botoes(jogo.camada, "Letra").filter(func(b): return str(b.get_meta("valor", "")) == "letra")[0])
	await clica(botoes(jogo.camada, "Prender")[0])
	ok(at.est.presos.get("letra", false), "o cadeado das letras prende")
	await clica(botoes(jogo.camada, "Sortear")[0])
	ok(at.d.letra == era.letra and hash(at.marca()) != hash(era), "sortear troca o resto e respeita o cadeado")
	await clica(at._volta)
	ok(hash(at.marca()) == hash(era), "desfazer volta à marca de antes")
	await clica(at._refaz)
	await clica(botoes(jogo.camada, "Abertura").filter(func(b): return str(b.get_meta("valor", "")) == "abertura")[0])
	at._escolhe("abertura", "livre")
	at.est.da_abertura = "efeitos"
	at._monta()
	await passa()
	at.d.enfeites = []
	for k in ["neve", "flare", "anel", "poeira", "confete"]: at._liga_efeito(k)
	ok(at.d.enfeites == ["flare", "anel", "poeira", "confete"], "até quatro efeitos juntos; o quinto tira o primeiro")
	var nova: Dictionary = at.marca()
	ok(Marca.completa(m.estudio.get("marca", {})).enfeites != nova.enfeites, "nada muda antes de confirmar")
	await clica(botoes(jogo.camada, "Usar esta marca")[0])
	ok(m.estudio.marca.simbolo == nova.simbolo and m.estudio.marca.enfeites == nova.enfeites and not jogo.camada.visible, "confirmar troca a marca da casa")


## Decisões: bilhete, tecla, olhar o estúdio antes e responder depois.
func _decisoes() -> void:
	var D := load("res://scripts/ferramentas/decisoes.gd")
	var m: Mundo = jogo.m
	var bilhetes := func() -> Array: return jogo.camada.find_children("*", "Bilhete", true, false)
	var abre := func(nome: String):
		D.por(m, nome)
		jogo.atualizar()
		await passa(4)
	await abre.call("producao:chuva")
	ok(jogo.camada.visible and bilhetes.call().size() == 3, "um bilhete por saída")
	var f: Dictionary = m.filmes[m.pendencias[0].filme]
	var prazo: int = f.prazo.filmagem
	await tecla(KEY_1)
	await passa(2)
	ok(m.pendencias.size() == 1, "tecla nos primeiros instantes não responde sem querer")
	await clica(bilhetes.call()[0])
	ok(m.pendencias.is_empty() and not jogo.camada.visible and f.prazo.filmagem == prazo + 2, "o clique no bilhete responde e atrasa o filme")
	ok(jogo.aviso.visible and jogo._aviso_g.visible, "a resposta aparece com a ilustração")
	await abre.call("favor:sobrinho")
	var carta: Decisao = jogo.camada.find_children("*", "Decisao", true, false)[0]
	while carta._vista <= Decisao.ESPERA: await passa(1)
	await tecla(KEY_3)
	await passa(4)
	ok(m.pendencias.is_empty(), "a tecla do número responde")
	await abre.call("crise:briga")
	await clica(botoes(jogo.camada, "Olhar o estúdio antes")[0] if botoes(jogo.camada, "Olhar o estúdio antes") else jogo.camada.find_children("*", "Button", true, false)[-1])
	ok(not jogo.camada.visible and m.pendencias.size() == 1 and is_instance_valid(jogo._lembrete), "olhar o estúdio guarda a decisão e deixa um lembrete")
	jogo.ir("filmes")
	await passa()
	ok(jogo.tela_no != null and not jogo.camada.visible, "as telas ficam livres enquanto a decisão espera")
	var s: int = m.semana
	jogo.define_veloc(2)
	await passa(3)
	ok(m.semana == s and jogo.camada.visible, "o tempo não anda e a decisão volta")
	await tecla(KEY_O)
	await passa(3)
	ok(not jogo.camada.visible, "a tecla O também olha o estúdio")
	await clica(jogo._lembrete.find_children("*", "Button", true, false)[0])
	ok(jogo.camada.visible, "o lembrete reabre a decisão")
	await clica(bilhetes.call()[-1])
	ok(m.pendencias.is_empty() and not is_instance_valid(jogo._lembrete), "respondida, o lembrete some")
	# Quem está sem caixa não fecha acordo com casa rival.
	await abre.call("rival:assedio")
	m.pendencias[0].opcoes[0].custo = m.estudio.caixa * 2.0
	jogo.atualizar()
	await passa(4)
	await clica(bilhetes.call()[0])
	ok(m.pendencias.size() == 1, "bilhete sem dinheiro não abre")
	for w in [Vector2i(1280, 720), Vector2i(1600, 900)]:
		jogo.get_window().size = w
		for nome in ["janela:muitas", "campanha", "vida:gato", "serie:renovar"]:
			await abre.call(nome)
			var tela := Rect2(Vector2.ZERO, jogo.get_viewport().get_visible_rect().size)
			ok(bilhetes.call().all(func(b): return tela.encloses(b.get_global_rect().grow(-2.0))), "%s cabe em %d x %d" % [nome, w.x, w.y])


## O álbum da carreira: contar a história, trocar a ambição e abrir um momento.
func _carreira() -> void:
	var m: Mundo = jogo.m
	Fundador.comecar(m, Fundador.opcoes("US", m.ano()), true)
	jogo.estado("fundador").aba = "perfil"
	jogo.ir("fundador")
	await passa()
	await clica(botoes(jogo, "Temperamento")[0])
	var ed: EditorFundador = jogo.camada.find_children("*", "EditorFundador", true, false)[0]
	ok(ed.so == ["historia", "jeito"], "contar a história abre só história e jeito")
	ed.d.tracos = ["carisma", "risco"]
	ed.d.capitulos = {"infancia": "circo", "trabalho": "teatro", "virada": "curta"}
	await clica(botoes(jogo.camada, "É a minha história")[0])
	await passa()
	ok(m.fundador.tracos.size() == 2 and not jogo.camada.visible and botoes(jogo, "Temperamento").is_empty(), "a história entra na carreira e o convite some")
	var al: AlbumCarreira = jogo.tela_no.find_children("*", "AlbumCarreira", true, false)[0]
	ok(al._fotos.size() == 3, "um quadro por capítulo")
	await clica(al._fotos[0])
	ok(jogo.camada.find_children("*", "Decisao", true, false).size() == 1, "clicar no quadro abre a página")
	var b: Array = jogo.camada.find_children("*", "Bilhete", true, false)
	ok(b.size() == 2, "com o momento seguinte à mão")
	await clica(b[1])
	ok(jogo.camada.find_children("*", "Bilhete", true, false).size() == 3, "e segue para o próximo")
	await clica(jogo.camada.find_children("*", "Bilhete", true, false)[0])
	ok(not jogo.camada.visible, "fechar volta ao álbum")
	await clica(botoes(jogo, "Escolher um objetivo")[0] if botoes(jogo, "Escolher um objetivo") else botoes(jogo, "Trocar")[0])
	var metas: Array = jogo.camada.find_children("*", "PanelContainer", true, false).filter(func(p): return p.has_meta("acao") and p.find_children("*", "Gravura", true, false).size() == 1)
	ok(metas.size() == Vivencia.AMBICOES.size(), "dez ambições para escolher (%d)" % metas.size())
	await clica(metas[8])
	ok(m.fundador.meta == Vivencia.AMBICOES.keys()[8] and not jogo.camada.visible, "a nova ambição vale na hora")


## Carretéis, película e Central: chegar a qualquer lugar pelo menu novo, por clique e por teclado.
func _lugares() -> void:
	var calma := Ui.calmo
	Ui.calmo = true        # sem animação, as medidas já são as finais
	await passa()          # a barra e os carretéis tomam o lugar deles
	var c: Carreteis = jogo.hud.carreteis
	ok(c != null and c.rolos.size() == Carreteis.N + 2, "sete carretéis na faixa: lote, cinco etapas e Central")
	var vistos := {}
	for i in Carreteis.N:
		await clica(c.rolos[i + 1])
		await passa()
		ok(is_instance_valid(c.fita) and c.fita.etapa == i and c.presa, "o carretel %s solta a película" % Carreteis.ETAPAS[i][0])
		for q in c.fita.quadros:
			vistos[q.id] = true
			if q.fala == "": ok(false, "quadro sem notícia: " + q.id)
		ok(jogo.get_viewport_rect().encloses(c.fita.get_global_rect().grow(-4)), "a película cabe na tela")
	ok(vistos.size() == jogo.LUGARES.size(), "os %d lugares aparecem" % vistos.size())
	await clica(c.rolos[2])
	await passa()
	await clica(c.fita.quadros[1])
	await passa()
	ok(jogo.local == "olheiros" and not is_instance_valid(c.fita), "o quadro abre o lugar e a película se recolhe")
	await tecla(KEY_M)
	await passa()
	var ce: Central = jogo.camada.find_children("*", "Central", true, false)[0]
	ok(ce.quadros.size() == jogo.LUGARES.size() and ce.foco == "olheiros", "a Central abre no lugar em que a pessoa está")
	for q in ce.quadros: ce.mostra(q.id)
	await clica(ce.quadros[0])
	await passa()
	ok(jogo.local == "escritorio" and not jogo.camada.visible, "escolher na Central leva para lá")
	await tecla(KEY_ESCAPE)
	ok(jogo.local == "olheiros", "Esc volta para o lugar anterior")
	await clica(c.rolos[0])
	await passa()
	ok(jogo.local == "", "o primeiro carretel volta ao lote")
	for j in ["lista", "icones", "carretel"]:
		jogo._preferencia("menu", j)
		jogo.remonta()
		await passa()
		ok(jogo.hud.lado() == {"lista": Hud.LADO, "icones": Hud.LADO_CURTO, "carretel": Carreteis.LARGO}[j] and (jogo.hud.carreteis != null) == (j == "carretel"), "menu do lado: " + j)
	await tecla(KEY_ESCAPE)
	await passa()
	ok(jogo.camada.find_children("*", "Bilhete", true, false).size() == (8 if Campanha.ativa(jogo.m) else 7), "Esc no lote abre o intervalo")
	await tecla(KEY_1)
	ok(not jogo.camada.visible, "a tecla 1 volta ao jogo")
	Ui.calmo = calma


## A campanha de ponta a ponta: manual, cabine, sessão, missão, o anel que aponta o caminho e a volta para a cabine.
func _campanha() -> void:
	var arq := Campanha.ARQ
	Campanha.ARQ = "user://teste_cliques_campanha.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Campanha.ARQ))
	Campanha.esquece()
	var sessoes := func() -> Array: return jogo.find_children("*", "Cinejornal", true, false)
	jogo.mostrar_menu()
	await passa(4)
	await tecla(KEY_H)
	ok(jogo.camada.visible and botoes(jogo.camada, "Próximo  ›").size() == 1 and botoes(jogo.camada, "‹  Anterior")[0].disabled, "H abre o manual no primeiro capítulo")
	await clica(botoes(jogo.camada, "Próximo  ›")[0])
	ok(not botoes(jogo.camada, "‹  Anterior")[0].disabled, "o manual passa de capítulo")
	await clica(botoes(jogo.camada, "Fechar")[0])
	await tecla(KEY_N)
	ok(jogo.camada.visible and jogo.camada.find_children("*", "Label", true, false).any(func(l): return l.text == "Tela muda"), "N abre as três portas da nova carreira")
	jogo._fecha_camada()
	await tecla(KEY_A)
	await passa(4)
	ok(sessoes.call().size() == 1 and Campanha.viu("abertura"), "a campanha abre com a sessão de abertura")
	await tecla(KEY_SPACE)
	await tecla(KEY_ESCAPE)
	await passa(8)
	ok(sessoes.call().is_empty() and botoes(jogo, "Abrir a lata").size() == 1, "pulada a abertura, a cabine mostra a primeira lata")
	await tecla(KEY_RIGHT)
	await passa(3)
	ok(botoes(jogo, "Abrir a lata").is_empty(), "a segunda lata está trancada")
	await tecla(KEY_LEFT)
	await passa(3)
	await clica(botoes(jogo, "Abrir a lata")[0])
	await passa(4)
	ok(sessoes.call().size() == 1 and jogo.m == null, "abrir a lata passa a sessão antes da partida")
	await tecla(KEY_ESCAPE)
	await passa(10)
	ok(jogo.m != null and Campanha.e_lata(jogo.m) and jogo.m.estudio.nome == "Lapa Filmes" and jogo.m.ano() == 1958 and jogo.m.casa() == Campanha.VAGA and Mundo.existe(Campanha.VAGA), "a lata abre a Lapa Filmes de 1958, na vaga da campanha")
	ok(jogo.camada.visible and botoes(jogo.camada, "Sair para a cabine").size() == 1, "a lata começa mostrando a missão")
	await clica(botoes(jogo.camada, "Voltar à partida")[0])
	var passo: Passo = jogo.find_children("*", "Passo", true, false)[0]
	ok(Missao.tarefa(jogo.m).lugar == "roteiros" and passo.alvos().size() == 1, "o primeiro passo aponta o carretel Criar")
	await clica(botoes(jogo.hud, "Me leva lá")[0])
	await passa(6)
	ok(jogo.local == "roteiros" and Campanha.proximo(jogo.m).id == "compra", "Me leva lá abre a Casa dos roteiros e cumpre o passo")
	ok(passo.alvos().size() >= 1, "dentro do lugar, o anel aponta o botão de comprar")
	await tecla(KEY_ESCAPE)
	await passa(4)
	await tecla(KEY_ESCAPE)
	await passa(4)
	var bilhetes: Array = jogo.camada.find_children("*", "Bilhete", true, false)
	ok(bilhetes.size() == 8, "a pausa da lata tem a missão e a saída para a cabine: %d" % bilhetes.size())
	jogo._fecha_camada()
	Missao.abrir(jogo)
	await passa(3)
	await clica(botoes(jogo.camada, "Sair para a cabine")[0])
	await passa(8)
	ok(jogo.m == null and botoes(jogo, "Continuar de onde parou").size() == 1, "sair guarda a lata e volta para a cabine")
	await clica(botoes(jogo, "Continuar de onde parou")[0])
	await passa(8)
	ok(jogo.m != null and Campanha.proximo(jogo.m).id == "compra", "a lata continua do passo em que parou")
	jogo.mostrar_menu()
	await passa(4)
	Mundo.apagar(Campanha.VAGA)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Campanha.ARQ))
	Campanha.ARQ = arq
	Campanha.esquece()
