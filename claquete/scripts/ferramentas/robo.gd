extends RefCounted
## Joga sozinho para medir equilíbrio: competente, sem ser perfeito. Uso: --tool=robo --anos=10 --ano0=1974 --pais=US --porte=medio --partidas=3

static func jogar(ano0: int, pais: String, porte: String, anos: int, semente: int, habil := 1.0, carreira := false) -> Dictionary:
	Banco.carregar()
	var configuracao := Fundador.opcoes(pais, ano0) if carreira else {}
	if carreira: configuracao.sala = false
	var m := Mundo.novo("Robô", porte, ano0, pais, semente, 0, configuracao)
	if carreira and porte != "gigante":
		var vaga := Diretoria.abrir_vaga(m, "desenvolvimento")
		var ideia := Pauta.criar(m, true)
		Diretoria.entrevistar(m, vaga.lista[0], ideia, true)
		Diretoria.propor(m, vaga, vaga.lista[0])
	var tempos := []
	var t := Time.get_ticks_msec()
	for s in anos * 52:
		if m.fim != "": break
		_decide(m, habil)
		if s % 2 == 0: _projetos(m, habil)
		var inicio := Time.get_ticks_usec()
		if not m.avancar(): break
		tempos.append((Time.get_ticks_usec() - inicio) / 1000.0)
	tempos.sort()
	if tempos and carreira:
		print("Carreira %s %d a %d · %d semanas · mediana %.2f ms · p95 %.2f ms · máximo %.2f ms · pico estático %.1f MiB" % [pais, ano0, m.ano(), tempos.size(), tempos[tempos.size()/2], tempos[ceili(tempos.size()*0.95)-1], tempos[-1], OS.get_static_memory_peak_usage()/1048576.0])
	var ls := m.lancados()
	var fechados := ls.filter(func(f): return f.fase == "catalogo")
	var d := {"m": m, "ms_ano": (Time.get_ticks_msec() - t) / float(anos), "filmes": ls.size(), "lucro": fechados.filter(func(f): return m.lucro(f) > 0).size() / maxf(1.0, fechados.size()), "critica": 0.0, "publico": 0.0, "roi": 0.0, "topo": 0.0, "premios": 0}
	var g := 0.0
	var r := 0.0
	for f in ls:
		d.critica += f.critica / ls.size()
		d.publico += f.publico_nota / ls.size()
		d.topo = maxf(d.topo, f.bilheteria)
		d.premios += f.premios.size()
	for f in fechados:
		g += f.gasto
		r += f.receita
	d.roi = r / maxf(0.001, g)
	return d


static func _decide(m: Mundo, _habil: float) -> void:
	while not m.pendencias.is_empty():
		var p: Dictionary = m.pendencias[0]
		var k := 0
		for i in p.opcoes.size():
			if p.opcoes[i].get("custo", 0.0) <= m.estudio.caixa * 0.2: k = i; break
		if p.tipo == "janela": k = 0 if m.estudio.caixa < m.indice() * 30 else 1
		if p.tipo == "campanha": k = 1 if m.estudio.caixa > p.opcoes[1].custo * 6 else 2
		m.decidir(k)


## O mesmo caminho usado no lote. O robô paga a manutenção, espera a reabertura
## e só delega a produção de fato quando o titular está ocupado.
static func _lote(m: Mundo, livre: float) -> void:
	for p in Fundador.Palcos.lista(m):
		if p.uso >= 38 and not Fundador.Palcos.reserva(m, p.n):
			Fundador.Palcos.gerir(m, "revisar", p.n)
	if livre > 100.0 * Diretoria.escala(m) and Fundador.Palcos.lista(m).size() < 2:
		Fundador.Palcos.gerir(m, "proprio")


static func _projetos(m: Mundo, habil: float) -> void:
	var ativos := m.meus().filter(func(f): return f.fase not in ["catalogo", "cancelado", "cartaz"])
	var custo_pais: float = 0.04 + 0.96 * Banco.custo_pais(m.estudio.pais)
	var livre: float = m.estudio.caixa - m.comprometido() * 1.35
	for f in ativos: if f.fase == "desenvolvimento" and f.sinopse: livre -= f.orcamento * 0.6
	var u := m.indice() * custo_pais
	if m.fundador: _lote(m, livre)
	var teto := 1 if livre < 14 * u else (2 if livre < 70 * u else (4 if livre < 300 * u else 6))
	if m.fundador: teto = mini(teto, Fundador.Palcos.lista(m).size() + 1)
	if ativos.size() < teto and livre > 5.0 * u:
		var rs := m.roteiros.duplicate()
		rs.sort_custom(func(a, b): return _nota(m, a) > _nota(m, b))
		for r in rs:
			if r.preco > livre * 0.12: continue
			var f := m.comprar_roteiro(r.id)
			f.set("robo", true)
			break
	for f in m.meus("desenvolvimento"):
		if f.get("reescrita_ate", 0) > m.semana: continue
		if f.leitura.geral < 66 and f.reescritas < 2 and habil > 0.5 and m.reescrever(f, _pior(f)): continue
		f.formato = "mudo" if m.ano() < 1928 else ("pb" if m.ano() < 1956 else "cor")
		var bolso: float = (m.estudio.caixa - m.comprometido() * 1.35) * (0.6 if livre < 40.0 * u else 0.42)
		f.orcamento = minf(Producao.orc_ideal(m, f) * (0.95 if habil > 0.5 else 0.6), bolso * 0.55)
		if f.orcamento < Producao.orc_ideal(m, f) * 0.06:
			if m.semana - int(f.criado) > 60: m.cancelar(f)
			continue
		if m.fundador:
			if Fundador.Palcos.planejar(m, f).veto: continue
			if f.get("produtor", Fundador.ID) == Fundador.ID and m.vivo(Fundador.ID).get("agenda", []).any(func(x): return x.ate >= m.semana and x.filme != f.id):
				Fundador.assumir(m, f, "producao")
		m.escalar_tudo(f)
		if m.motivo_sem_sinal(f) == "":
			if m.estudio.caixa < Producao.custo_total(f) * 5.0:
				var ss := Producao.socios(m, f)
				if ss: f.socio = ss[-1]
			if Producao.custo_pessoas(f) > f.orcamento * 1.2: f.orcamento = Producao.custo_pessoas(f) * 0.8
			m.sinal_verde(f)
		elif m.semana - int(f.criado) > 40:
			m.cancelar(f)
		else:
			for c in Producao.cargos(f):
				var id := Producao.quem(f, c)
				if id != "" and not Elenco.conflito(m, id, m.semana, m.semana + 20).is_empty(): m.dispensar(f, c)
	for f in m.meus("pronto"):
		if f.data >= 0: continue
		f.capa_nota = 60.0
		if Trailer.pode(f):
			f.trailer = Trailer.montar(m, f, {"revela": 1 if habil > 0.5 else 2, "semente": int(hash(f.id) & 0xffff)})
			Trailer.soltar(m, f)
		if habil > 0.7 and f.testado.is_empty(): m.testar_publico(f)
		var melhor := -9.0
		var data := m.semana + 3
		for k in range(3, 14):
			var n := Bilheteria.calendario(f, (m.semana + k) % 52) * Bilheteria.concorrencia(m, f, m.semana + k) - k * 0.01
			if n > melhor:
				melhor = n
				data = m.semana + k
		if _lancar(m, f, data, habil): continue
		var custo := Producao.custo_total(f)
		var casa: bool = m.estudio.pais == "US" or f.critica > 74.0 or f.lingua == "en"
		var alc := "mundo" if casa and m.estudio.prestigio >= 40 else ("principais" if casa and m.estudio.prestigio >= 25 else "lingua")
		var est := "limitado" if custo < 4.0 * m.indice() else "amplo"
		if m.ano() >= 1975 and custo > 80 * m.indice(): est = "massivo"
		var mk := maxf(0.0, minf(custo * (0.42 if habil > 0.5 else 0.2), m.estudio.caixa * 0.4))
		var plano := {}
		var cs := Bilheteria.canais(m)
		var bons := cs.filter(func(c): return f.genero in Banco.mercado.canais[c].bom)
		if bons.is_empty(): bons = cs
		for c in bons: plano[c] = mk / bons.size()
		var total := m.custo_lancamento(f, plano, est, alc)
		if total > m.estudio.caixa: m.emprestar(total - m.estudio.caixa + 0.01)
		if total > m.estudio.caixa:
			for c in plano: plano[c] = 0.0
			est = "limitado"
			alc = "casa"
		m.agendar(f, data, est, plano, alc, "historia")
	_talentos(m)
	if m.estudio.divida > 0.0 and m.estudio.caixa > m.estudio.divida * 3.0: m.quitar(m.estudio.divida)
	for d in m.estudio.deps:
		if m.nivel(d) < 5 and m.custo_melhoria(d) < m.estudio.caixa * 0.06: m.melhorar(d)


## Mantém os olheiros na estrada e assina com os melhores nomes que couberem na casa.
static func _talentos(m: Mundo) -> void:
	for s in m.olheiros.equipe:
		if s.missao.is_empty() and m.rng.randf() < 0.3:
			var fs := Olheiros.fontes(m.ano(), "ator")
			Olheiros.enviar(m, s.id, {"iso": m.sortear(s.contatos), "fonte": m.sortear(fs), "papel": "ator", "semanas": 12})
	for r in m.olheiros.relatorios.slice(0, 12):
		if r.estado != "novo" or r.v < 74.0 or m.olheiros.casa.size() >= Olheiros.vagas(m): continue
		var q := Olheiros.pedido(m, r.quem, 3)
		if q.luvas > m.estudio.caixa * 0.03 or q.interesse < Olheiros.INTERESSE_MIN: r.estado = "guardado"; continue
		Olheiros.testar(m, r.quem)
		if Elenco.talento_visto(m, r.quem).v > 72.0 and Olheiros.assinar(m, r.quem, {"anos": 3, "salario": q.salario}).r == "assinado": Olheiros.matricular(m, r.quem, "atuacao")
		else: r.estado = "guardado"


## Compara planos pela projeção, como o jogador faz na mesa de estreia.
static func _lancar(m: Mundo, f: Dictionary, data: int, habil: float) -> bool:
	if habil <= 0.7: return false
	var p := Bilheteria.melhor_plano(m, f, data, m.estudio.caixa * 0.55)
	if p.is_empty(): return false
	if p.saldo < m.oferta_direta(f) * 0.8 and m.ano() >= 1960:
		m.vender_direto(f)
		return true
	f.set("previsto", p.total)
	return m.agendar(f, data, p.estreia, p.plano, p.alcance, "historia")


static func _nota(m: Mundo, r: Dictionary) -> float:
	# História cara demais para o cofre vira filme pobre.
	var custo: float = float(Banco.generos[r.genero].orc) * float(Banco.roteiros.epocas[r.epoca].custo) * m.indice() * Banco.custo_pais(m.estudio.pais)
	return -34.0 * (1.0 - minf(1.0, (m.estudio.caixa - m.comprometido()) * 0.26 / custo)) + r.leitura.geral + r.leitura.comercial * 0.25 + (m.demanda[r.genero] - 1.0) * 20.0 - r.preco / m.indice() * 2.0


static func _pior(f: Dictionary) -> String:
	var k := "estrutura"
	for x in ["personagens", "dialogos"]:
		if f.leitura[x] < f.leitura[k]: k = x
	return k


static func rodar(o: Dictionary) -> int:
	var ano0 := int(o.get("ano0", "2027"))
	var pais: String = o.get("pais", "US")
	var porte: String = o.get("porte", "medio")
	var anos := int(o.get("anos", "8"))
	for k in int(o.get("partidas", "2")):
		var d := jogar(ano0, pais, porte, anos, 100 + k * 17, float(o.get("habil", "1")), o.has("carreira"))
		var m: Mundo = d.m
		print("%d %s %-12s | %2d filmes | lucro %3d%% | retorno %.2f | crítica %4.1f público %4.1f | maior %s | prêmios %d | prestígio %d | caixa %s de %s (x%.1f corrigido) | %s| %d ms/ano" % [ano0, pais, porte, d.filmes, int(d.lucro * 100), d.roi, d.critica, d.publico, m.dinheiro(d.topo), d.premios, int(m.estudio.prestigio), m.dinheiro(m.estudio.caixa), m.dinheiro(m.historico[0].caixa),
			m.estudio.caixa / m.historico[0].caixa * Banco.indice(ano0) / m.indice(), (m.fim + " %d " % m.ano()) if m.fim else "", int(d.ms_ano)])
		if o.has("ver"):
			for f in m.lancados(): print("   %-34s %-9s orc %-12s equipe %-12s gasto %-12s bil %-12s rec %-12s crít %2d púb %2d cenas %2d sem %d con %.2f prev %s %s" % [String(f.titulo).left(34), f.genero, m.dinheiro(f.orcamento), m.dinheiro(Producao.custo_pessoas(f)), m.dinheiro(f.gasto), m.dinheiro(f.bilheteria), m.dinheiro(f.receita), int(f.critica), int(f.publico_nota), int(f.comp.get("cenas", 0)), f.semanas_bil.size(), f.get("con", 0.0), m.dinheiro(f.get("previsto", 0.0)) + " " + f.estreia.left(3) + "/" + f.alcance.left(4), ",".join(f.premios.map(func(p): return p[0]))])
	return 0
