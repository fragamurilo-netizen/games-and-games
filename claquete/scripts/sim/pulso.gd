class_name Pulso
## O que acontece agora em cada lugar do estúdio, numa frase curta. Aparece nos quadros do menu, na Central e no lote.
## Só lê a partida: não sorteia nada nem muda nada.

static func _n(q: int, um: String, varios: String) -> String:
	return "1 " + um if q == 1 else "%d %s" % [q, varios]


## [frase, tom]. O tom é "", "bom" ou "ruim".
static func lugar(m: Mundo, k: String) -> Array:
	match k:
		"lote":
			var n := m.meus("filmagem").size()
			return [_n(n, "set filmando", "sets filmando") if n else "Passeie pelos prédios", ""]
		"escritorio":
			var c: float = m.estudio.caixa
			if c < 0.0: return ["No vermelho há %s" % Mundo.semanas_txt(maxi(1, int(m.estudio.negativo))), "ruim"]
			var s := int(c / maxf(0.0001, m.custo_fixo()))
			var t := Mundo.semanas_txt(s) if s < 104 else ("mais de dez anos" if s > 520 else "%d anos" % int(s / 52.0))
			return ["Caixa parado dura %s" % t, "ruim" if s < 12 else ""]
		"diretoria":
			var d := m.diretoria
			if d.get("vagas", []): return [_n(d.vagas.size(), "vaga aberta", "vagas abertas"), ""]
			var n: int = d.get("equipe", []).size()
			return [_n(n, "executivo na casa", "executivos na casa") if n else "Ninguém contratado ainda", ""]
		"fundador":
			if m.fundador.is_empty(): return ["Comece a sua carreira", ""]
			var n: int = m.fundador.get("agencia", {}).get("ativos", []).filter(func(x): return x.estado == "oferta").size()
			if n: return [_n(n, "convite de trabalho", "convites de trabalho"), "bom"]
			var meta: String = m.fundador.get("meta", "")
			if not Vivencia.AMBICOES.has(meta): return ["Sem objetivo escolhido", ""]
			var a := Vivencia.andamento(m, meta)
			return ["Objetivo: %d de %d" % [int(a[0]), int(a[1])] if a[1] > 1.0 else "Objetivo em aberto", ""]
		"selo": return ["%s fãs" % Selo.fas_txt(m) if Selo.tem(m) else "Falta escolher o rumo", ""]
		"roteiros": return [_n(m.roteiros.size(), "texto à venda", "textos à venda"), ""]
		"elenco":
			var n := 0
			for f in m.meus("desenvolvimento"): n += Producao.falta_cargos(f).size()
			return [_n(n, "cargo vazio", "cargos vazios"), "ruim"] if n else ["%d nomes na agenda" % m.vivos.size(), ""]
		"filmes":
			var g := m.meus("filmagem").size()
			var p := m.meus("desenvolvimento").size() + m.meus("pre").size()
			if g and p: return ["%d filmando, %d em preparo" % [g, p], ""]
			return [_n(g, "filme rodando", "filmes rodando") if g else (_n(p, "filme em preparo", "filmes em preparo") if p else "Nenhum projeto agora"), ""]
		"montagem":
			var n := m.meus("pos").size()
			if n: return [_n(n, "filme na moviola", "filmes na moviola"), ""]
			var s := m.meus("pronto").filter(func(f): return Trailer.pode(f) and f.get("trailer", {}).is_empty()).size()
			return [_n(s, "filme sem trailer", "filmes sem trailer"), "ruim"] if s else ["Mesa livre", ""]
		"atelie":
			var n := m.meus("pronto").filter(func(f): return f.data < 0 and float(f.capa_nota) < 72.0).size()
			return [_n(n, "capa pode vender mais", "capas podem vender mais") if n else "Capas em dia", ""]
		"series":
			var s := m.series.values()
			var ar := s.filter(func(x): return x.fase == "no_ar").size()
			if ar: return [_n(ar, "série no ar", "séries no ar"), "bom"]
			return [_n(s.size(), "série na gaveta", "séries na gaveta") if s else "Nenhuma série ainda", ""]
		"mercado":
			var c := m.meus("cartaz").size()
			if c: return [_n(c, "filme em cartaz", "filmes em cartaz"), "bom"]
			var s := m.meus("pronto").filter(func(f): return f.data < 0).size()
			return [_n(s, "filme sem estreia", "filmes sem estreia"), "ruim"] if s else [_n(m.meus("pronto").size(), "estreia marcada", "estreias marcadas") if m.meus("pronto") else "Nada seu nas salas", ""]
		"viagens":
			var perto := {}
			for c in Banco.festivais:
				if m.ano() < int(c.desde): continue
				if perto.is_empty() or Viagens.semanas_ate(m, c) < Viagens.semanas_ate(m, perto): perto = c
			if perto.is_empty(): return ["Mapa e malas prontos", ""]
			var s := Viagens.semanas_ate(m, perto)
			return ["%s %s" % [perto.nome, "é agora" if s == 0 else "em %s" % Mundo.semanas_txt(s)], ""]
		"premios":
			var n := Premios.estante(m).size()
			return [_n(n, "troféu na estante", "troféus na estante") if n else "Espera o primeiro troféu", "bom" if n else ""]
		"rivais":
			var pior := {}
			for c in Concorrentes.casas(m): if pior.is_empty() or c.rixa > pior.rixa: pior = c
			if pior.is_empty(): return ["Mercado tranquilo", ""]
			return ["%s de olho em você" % pior.nome, "ruim"] if pior.rixa >= 48.0 else [_n(Concorrentes.casas(m).size(), "casa concorrente", "casas concorrentes"), ""]
		"estrelato":
			var v := Estrelato.em_alta(m, 1)
			return ["%s está subindo" % m.pessoa(v[0]).nome if v else "Todo mundo no mesmo degrau", ""]
		"olheiros":
			var n: int = m.olheiros.relatorios.filter(func(r): return r.estado == "novo").size()
			if n: return [_n(n, "relatório para ler", "relatórios para ler"), "bom"]
			var fora: int = m.olheiros.equipe.filter(func(s): return not s.missao.is_empty()).size()
			return [_n(fora, "olheiro na estrada", "olheiros na estrada") if fora else "Ninguém viajando", ""]
		"bastidores":
			if not Bastidores.ligado(m): return ["Fechado nesta partida", ""]
			var n := Bastidores.abertas(m).size()
			return [_n(n, "crise aberta", "crises abertas"), "ruim"] if n else ["Noite calma no clube", ""]
		"jornal": return [m.noticias[0].txt if m.noticias else "Sem manchetes ainda", ""]
		"dados":
			var fs := m.lancados()
			return [_n(fs.size(), "filme no histórico", "filmes no histórico") if fs else "Recordes do mundo todo", ""]
		"cinemateca":
			var n := m.lancados().size()
			return [_n(n, "cópia guardada", "cópias guardadas") if n else "Prateleiras vazias", ""]
		"acervo": return ["De 1920 até hoje", ""]
	return ["", ""]
