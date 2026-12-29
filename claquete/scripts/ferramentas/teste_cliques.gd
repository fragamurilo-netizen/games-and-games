extends RefCounted
## Cliques de verdade, com o ponteiro, nas telas em que a pessoa escolhe e prende. Roda com --tool=vagas e com --tool=cliques.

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


func clica(c: Control) -> void:
	var pai := c.get_parent()
	while pai and not pai is ScrollContainer: pai = pai.get_parent()
	if pai:
		pai.ensure_control_visible(c)
		await passa(2)
	var p := c.get_global_rect().get_center()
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


func rodar(raiz: Node) -> int:
	jogo = raiz
	Mundo.PASTA = "user://teste_cliques"
	jogo.PREFS = "user://teste_cliques.cfg"
	jogo.iniciar(Mundo.novo("Cliques", "medio", 2027, "US", 11))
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
	await _tarefas()
	await _conforto()
	print("Cliques: %d verificações, %d falhas" % [feitos, falhas])
	return mini(falhas, 1)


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
	await _visual()
	await _marca()


## Mudar o visual no meio da carreira: modelo pronto, desfazer, refazer, cor, miniatura e confirmar.
func _visual() -> void:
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
	for x in [["Rosto", ["Escolher", "Traços", "Pele e olhos", "Maquiagem", "Marcas e tatuagens"]], ["Cabelo", ["Corte", "Barba e bigode", "Com o tempo"]], ["Roupa", ["Guarda-roupa", "Cores e calçado", "Óculos", "Chapéus", "Joias", "Do ofício"]], ["Foto", ["Luz e fundo", "Expressão e pose"]]]:
		await clica(botoes(ed, x[0])[0])
		for k in x[1]:
			await clica(botoes(ed, k)[0])
			ok(ed._rola.get_child_count() > 0, "abre %s, %s" % [x[0], k])
	await clica(botoes(ed, "Roupa")[0])
	await clica(botoes(ed, "Óculos")[0])
	fotos = miniaturas.call()
	ok(fotos.size() == Marcas.OCULOS.size(), "uma miniatura por óculos (%d de %d)" % [fotos.size(), Marcas.OCULOS.size()])
	await clica(fotos[1])
	ok(ed.d.ficha.oculos == Marcas.OCULOS.keys()[1], "a miniatura põe os óculos")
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
