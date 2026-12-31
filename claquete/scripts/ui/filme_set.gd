class_name FilmeSet
extends RefCounted
## O que está acontecendo com o filme agora: pré, set ao vivo, ilha de edição ou a lata pronta na prateleira.

static func monta(t: Tela, f: Dictionary) -> Control:
	var m: Mundo = t.m
	match f.fase:
		"pronto": return _pronto(t, f)
		"pos":
			var c := Ui.coluna([_quadro(t, f, _ultima(f)), lata(t, f), Ui.rot("O material está na ilha de edição. Dá para mexer no corte e testar com o público antes de ficar pronto.", 16, Ui.CINZA, false, true), Ui.linha([Ui.bot("Abrir a ilha de edição", func(): t.jogo.ir("montagem"), true), Ui.bot("Desenhar a capa", func(): t.jogo.ir("atelie"))])], 12)
			return Ui.linha([Ui.enche(c, 1.5), Ui.enche(_diario(m, f), 1.0)], 22)
	# set ao vivo: a cena da vez, ou outra que se queira visitar
	var vez := _proxima(f)
	var k: int = clampi(int(t.est.get("cena_" + f.id, vez)), 0, f.cenas.size() - 1)
	var c: Dictionary = f.cenas[k]
	var monitor: bool = t.est.get("monitor", false)
	var palco: Control = visor(t, f, k, 960, {"livre": true}) if monitor else SetIso.novo(t.jogo, f, k)
	Ui.enche(palco)
	var ir := func(d: int): t.muda("cena_" + f.id, posmod(k + d, f.cenas.size()))
	var sit := "próxima da fila" if k == vez and int(c.filmada) < 0 else ("nota %d" % int(c.nota) if int(c.filmada) >= 0 else "a filmar")
	var tx := Ui.coluna([Ui.corta(Ui.rot("%d / %d   %s" % [k + 1, f.cenas.size(), c.nome], 17, Ui.TINTA, true)), Ui.corta(Ui.rot(("Externa" if c.ext else "Interna") + (" à noite" if c.noite else " de dia") + " · " + sit, 14, Ui.CINZA))], 0)
	var troca := Ui.bot("Bastidores" if monitor else "Ver pela lente", func(): t.muda("monitor", not monitor))
	var base: Control = Ui.linha([Ui.bot_ic("voltar", ir.bind(-1), "Cena anterior", 18), Ui.bot_ic("avante", ir.bind(1), "Próxima cena", 18), Ui.cresce(tx), troca], 7)
	var ambiente := Button.new()
	ambiente.text = "Ouvir set"
	ambiente.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var gravador := AudioStreamPlayer.new()
	gravador.volume_db = -20.0
	gravador.bus = Sons.canal("Cena")
	ambiente.add_child(gravador)
	ambiente.tooltip_text = "Monitorar o microfone da locação"
	ambiente.pressed.connect(func():
		if gravador.playing:
			gravador.stop()
			ambiente.text = "Ouvir set"
		else:
			var d := Producao.Negativo.direcao(c)
			if not gravador.stream:
				gravador.stream = Som.amostra("projetor") if d.luz == "projetor" else TocaTrailer.Ambiente.ambiente("vento" if c.ext else "sala", hash(f.id))
			gravador.play()
			ambiente.text = "Silenciar")
	base.add_child(ambiente)
	if Ui.cel:
		palco.custom_minimum_size = Vector2(0, 216 if monitor else 300)
		base = _base_cel(base, tx, troca, ambiente)
	var esq := Ui.coluna([palco, base, Ui.rot(c.texto, 15, Ui.TINTA, false, true)], 8)
	var escolhas := Ui.coluna([], 7)
	if not monitor: escolhas.add_child(visor(t, f, k, 480, {"livre": true}, 172))
	escolhas.add_child(direcao(t, f, k))
	var dir := Ui.coluna([Tela.rola("controle", escolhas), Ui.pe(comando(t, f, k))], 7)
	dir.custom_minimum_size.x = 324
	return Ui.linha([Ui.enche(esq, 2.0), dir], 16)


static func _base_cel(base: Control, tx: Control, troca: Control, ambiente: Control) -> Control:
	var v := base.get_children()
	for x in v: base.remove_child(x)
	base.free()
	return Ui.coluna([Ui.linha([v[0], Ui.cresce(tx), v[1]], 10), Ui.linha([Ui.cresce(troca), Ui.cresce(ambiente)], 8)], 9)


static func visor(t: Tela, f: Dictionary, k: int, largura: int, op := {}, altura := 0) -> Control:
	var q := TextureRect.new()
	q.texture = Quadro.textura(t.m, f, k, largura, op)
	q.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	q.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	q.custom_minimum_size = Vector2(86, altura)
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if op.get("livre", false) and Producao.Negativo.direcao(f.cenas[k]).plano == "cobertura":
		var par: Array = [q.texture, Quadro.textura(t.m, f, k, largura, {"livre": true, "plano": "detalhe"})]
		var pausa := Ui.escolha(["Reação", "Imagem"], 0, func(i): q.texture = par[i], 13)
		pausa.alignment = BoxContainer.ALIGNMENT_CENTER
		return Ui.coluna([Ui.enche(q), pausa], 4)
	return q


static func direcao(t: Tela, f: Dictionary, k: int) -> Control:
	var m: Mundo = t.m
	var c: Dictionary = f.cenas[k]
	var d := Producao.Negativo.direcao(c)
	var muda := func(chave: String, v: Variant):
		d[chave] = v
		c.direcao = d
		c.sua = true
		m.salvar()
		t.refaz()
	var escolhe := func(nome: String, chave: String, op: Dictionary):
		var ks := op.keys()
		var o := Ui.opcoes(op.values(), ks.find(d[chave]), func(i): muda.call(chave, ks[i]))
		o.clip_text = true
		if Ui.cel: return Ui.cresce(Ui.coluna([Ui.rot(nome, 13, Ui.CINZA), o], 1))
		return Ui.linha([Ui.larg(Ui.rot(nome, 14, Ui.CINZA), 98), Ui.cresce(o)], 6)
	var fora := Ui.coluna([], 8)
	var col: Container = Ui.grade(2, [], 8) if Ui.cel else fora
	var titulo := "REFILMAGEM" if c.filmada >= 0 else "DIREÇÃO"
	fora.add_child(Ui.linha([Ui.cresce(Ui.rot(titulo, 14, Ui.TINTA, true)), Ui.bot("Storyboard", func(): t.est.cena = k; t.muda("aba", "cenas"))]))
	var planos: Dictionary = Producao.Negativo.PLANOS.duplicate()
	if c.quem.size() < 2:
		planos.erase("dois")
		planos.erase("ombro")
	col.add_child(escolhe.call("Plano", "plano", planos))
	var aviso := "Só vemos a reação. A imagem continua em segredo."
	if d.plano == "detalhe": aviso = "O público vê a pista junto com a personagem."
	elif d.plano == "cobertura": aviso = "Uma diária a mais. A ilha escolhe quando mostrar a pista."
	if d.plano in ["close", "detalhe", "cobertura"]:
		fora.add_child(Ui.rot(aviso, 14, Ui.MEDIO, false, true))
	if Ui.cel: fora.add_child(col)
	if c.quem.size() >= 2:
		var pessoas := {}
		for i in c.quem.size(): pessoas[i] = Nomes.chama(f.papeis[c.quem[i]])
		col.add_child(escolhe.call("Foco", "foco", pessoas))
	col.add_child(escolhe.call("Intenção", "intencao", Producao.Negativo.INTENCAO))
	col.add_child(escolhe.call("Luz", "luz", Producao.Negativo.LUZ))
	col.add_child(escolhe.call("Lente", "lente", {28: "28 mm · aberta", 50: "50 mm · normal", 85: "85 mm · retrato"}))
	col.add_child(escolhe.call("Câmera", "camera", {-1: "Esquerda", 0: "Central", 1: "Direita"}))
	col.add_child(escolhe.call("Marca", "marca", {-1: "Aproximar", 0: "No centro", 1: "Afastar"}))
	col.add_child(escolhe.call("Objeto", "mao", {-1: "Mão direita", 1: "Mão esquerda"}))
	col.add_child(escolhe.call("Ritmo", "ritmo", {0.8: "Com pausas", 1.0: "Natural", 1.25: "Acelerado"}))
	col.add_child(escolhe.call("Ensaio", "ensaio", {false: "Sem diária extra", true: "+1 diária · menos risco"}))
	var abs_ := Producao.abordagens(m, c)
	var atual: String = c.get("nova_abordagem", c.abordagem)
	if atual == "": abs_.push_front("")
	var o := Ui.opcoes(abs_.map(func(a): return Banco.roteiros.abordagens[a].nome if a else "Delegar à direção"), abs_.find(atual), func(i):
		if c.filmada >= 0: c.nova_abordagem = abs_[i]
		else: c.abordagem = abs_[i]
		m.salvar()
		t.refaz())
	o.clip_text = true
	col.add_child(Ui.coluna([Ui.rot("Abordagem", 13, Ui.CINZA), o], 1) if Ui.cel else Ui.linha([Ui.larg(Ui.rot("Abordagem", 14, Ui.CINZA), 98), Ui.cresce(o)], 6))
	if c.abordagem == "": fora.add_child(Ui.rot("Ao avançar, a direção escolhe a abordagem e seus custos. Defina uma para filmar agora.", 13, Ui.CINZA, false, true))
	return fora


static func comando(t: Tela, f: Dictionary, k: int) -> Control:
	var m: Mundo = t.m
	var c: Dictionary = f.cenas[k]
	var p := Producao.previa(m, f, k)
	var refaz: bool = c.filmada >= 0
	var texto := "Refilmar" if refaz else "Rodar agora"
	if f.fase == "pre": texto = "Aguardar filmagem"
	elif c.abordagem == "": texto = "Definir abordagem"
	var acao := Ui.bot(texto, func():
		if c.abordagem == "":
			t.est.cena = k
			t.muda("aba", "cenas")
			return
		var ok := Producao.refazer_cena(m, f, k, c.get("nova_abordagem", c.abordagem)) if refaz else Producao.filmar_cena(m, f, k)
		if ok:
			Campanha.evento(m, "tomada")
			m.salvar()
			t.jogo.avisar("Tomada %s · nota %d" % [String.chr(65 + int(c.escolhida)), int(c.nota)])
			t.jogo.atualizar()
		else: t.jogo.avisar("Não foi possível reservar a tomada."), true)
	acao.disabled = f.fase == "pre" or p.casa > m.estudio.caixa or not p.conflito.is_empty() or c.get("tomadas", []).size() >= Producao.Negativo.MAX_TOMADAS
	var resumo := "%s · +%s
%d diária(s) extra(s) · +%d sem." % [p.grupo, m.dinheiro(p.casa), p.diarias, p.semanas]
	if p.conflito: resumo = p.conflito
	elif p.casa > m.estudio.caixa: resumo = "Faltam %s no caixa." % m.dinheiro(p.casa - m.estudio.caixa)
	elif c.get("tomadas", []).size() >= Producao.Negativo.MAX_TOMADAS: resumo = "Oito tomadas disponíveis para montar."
	return Ui.coluna([Ui.rot(resumo, 14, Ui.MEDIO, false, true), acao], 4)


static func _proxima(f: Dictionary) -> int:
	for k in f.cenas.size(): if int(f.cenas[k].filmada) < 0: return k
	return f.cenas.size() - 1


static func _ultima(f: Dictionary) -> int:
	var b := 0
	for k in f.cenas.size(): if f.cenas[k].nota > f.cenas[b].nota: b = k
	return b


static func _quadro(t: Tela, f: Dictionary, k: int) -> Control:
	var q := TextureRect.new()
	q.texture = Quadro.textura(t.m, f, k, 900)
	q.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	q.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	Ui.enche(q)
	return q


static func _diario(m: Mundo, f: Dictionary) -> Control:
	var c := Ui.coluna([Pecas.maquina_forte("DIÁRIO DE FILMAGEM", 17)], 8)
	for d in f.diario.slice(0, 14): c.add_child(FolhaRoteiro._par(Ui.larg(Pecas.maquina_forte(m.data_curta(d[0]), 13, Color("8a3b2a")), 96), Pecas.maquina(d[1], 14)))
	if f.diario.is_empty(): c.add_child(Pecas.maquina("A equipe ainda está preparando cenários, figurinos e o plano de filmagem.", 15, Pecas.CINZA_PAPEL))
	return Tela.rola("diario", Ui.margem(Pecas.folha(c, 20), 6, 4, 10, 12))


static func _pronto(t: Tela, f: Dictionary) -> Control:
	var m: Mundo = t.m
	var ver := Bilheteria.leitura(m, f)
	var c := Ui.coluna([Ui.linha([Pecas.numero(str(int(ver.critica)), "crítica esperada", Ui.cor_nota(ver.critica), 72), Pecas.numero(str(int(ver.publico)), "público esperado", Ui.cor_nota(ver.publico), 72), Ui.rot("Leitura da casa, com erro de até %d pontos. A sessão-teste diminui essa dúvida." % int(ver.margem), 15, Ui.CINZA, false, true)], 30)], 16)
	var passos := [["tesoura", "Testar com o público", "Uma plateia vê o filme e aponta o que incomoda." if f.testado.is_empty() else "Plateia deu %d. Dá para testar de novo." % f.testado.publico, "montagem", not f.testado.is_empty()],
		["pincel", "Desenhar a capa", "Cartaz atual com nota %d." % int(f.capa_nota) if f.capa_nota > 0 else "Sem cartaz ainda. O departamento de arte cuida se você não quiser.", "atelie", f.capa_nota > 0],
		["play", "Soltar o trailer", ("No ar, com nota %d." % int(f.trailer.nota) if int(f.get("trailer", {}).get("solto", -1)) >= 0 else "Escolha as cenas, a música e o que ele promete."), "montagem", int(f.get("trailer", {}).get("solto", -1)) >= 0],
		["globo", "Inscrever num festival", "Inscrito" if f.get("fest_fase", "") != "" else "Um prêmio antes da estreia muda a carreira do filme.", "viagens", f.get("fest_fase", "") != ""],
		["bilhete", "Marcar a estreia", "Estreia em %s" % m.data_txt(f.data) if f.data >= 0 else "Data, circuito, países e campanha.", "mercado", f.data >= 0]]
	for p in passos:
		var tx := Ui.coluna([Ui.rot(p[1], 19, Ui.TINTA, true), Ui.rot(p[2], 15, Ui.CINZA)], 1)
		Ui.cresce(tx)
		c.add_child(Ui.clicavel(Ui.linha([Icone.no(p[0], 34, Ui.BOM if p[4] else Ui.destaque), tx, Icone.no("avante", 18, Ui.CINZA)], 18), func():
			if p[0] == "play": t.jogo.estado("montagem").ver = "trailer"
			t.jogo.ir(p[3]), false, 14, Ui.PAINEL))
	return Ui.linha([Ui.enche(Tela.rola("lancamento", c), 1.2), Ui.enche(Ui.coluna([_quadro(t, f, _ultima(f)), lata(t, f)], 8))], 24)


static func assistir(t: Tela, f: Dictionary, edicao := "", cena := -1) -> void:
	var tr: Dictionary = f.get("copia", {})
	if edicao != "" and f.get("versoes", {}).has(edicao):
		var x := f.duplicate(true)
		x.fase = "pos"
		Producao.Negativo.restaurar(x, edicao)
		tr = Producao.Negativo.copia(t.m, x)
		if f.has("copia"):
			for chave in ["capa", "marca", "ano", "som"]: tr[chave] = f.copia[chave]
	if tr.is_empty(): tr = Producao.Negativo.copia(t.m, f)
	if tr.is_empty():
		t.jogo.avisar("Falta pelo menos uma tomada no corte.")
		return
	var x := TocaTrailer.abre(t.jogo, f, tr)
	if cena >= 0:
		for i in tr.cortes.size():
			if tr.cortes[i].cena == cena:
				x.volta(x.ini[i])
				return


## Também fica acessível pelo balanço e pela cinemateca, inclusive em partidas da versão anterior.
static func lata(t: Tela, f: Dictionary) -> Control:
	var col := Ui.coluna([], 6)
	if f.get("cenas", []).is_empty(): return col
	var texto := "Assistir ao corte"
	if f.has("copia") and f.copia:
		texto = "Assistir · %d min %02d s" % [int(f.copia.seg) / 60, int(f.copia.seg) % 60]
	elif f.fase in ["pronto", "cartaz", "catalogo"]:
		col.add_child(Ui.rot("Reconstituição com os dados disponíveis na partida antiga.", 13, Ui.CINZA, false, true))
	col.add_child(Ui.bot(texto, func(): assistir(t, f), true))
	var linha := Ui.fluxo([], 4)
	for nome in f.get("versoes", {}):
		linha.add_child(Ui.bot(Producao.Negativo.EDICOES[nome], func(): assistir(t, f, nome)))
	for tr in f.get("campanha_video", []):
		linha.add_child(Ui.bot(Trailer.PECAS[tr.peca], func(): TocaTrailer.abre(t.jogo, f, tr)))
	if linha.get_child_count(): col.add_child(linha)
	else: linha.free()
	return col
