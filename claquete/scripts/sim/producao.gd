class_name Producao
extends RefCounted
## Do roteiro comprado ao corte final: equipe, verbas, locações, cenas filmadas, imprevistos, montagem e nota.

const Negativo := preload("res://scripts/sim/negativo.gd")
const FASES := ["pre", "filmagem", "pos"]
const NOME_FASE := {"desenvolvimento": "Em desenvolvimento", "pre": "Pré-produção", "filmagem": "Filmagem", "pos": "Pós-produção", "pronto": "Pronto para lançar", "cartaz": "Em cartaz", "catalogo": "Catálogo", "cancelado": "Cancelado"}
const FINAIS := {"roteiro": ["Como no roteiro", 0, 0], "feliz": ["Final feliz", -2, 4], "aberto": ["Final aberto", 3, -4], "amargo": ["Final amargo", 2, -3]}


static func criar(m: Mundo, r: Dictionary) -> Dictionary:
	var f := r.duplicate(true)
	f.id = m.novo_id("f")
	f.estudio = "jogador"
	Roteiro.construir_arco(f)
	f.roteiro_preco = r.preco
	f.merge({"equipe": {}, "alocacao": Banco.generos[r.genero].pesos.duplicate(), "formato": formato_padrao(m), "tecnica": "live", "locais": [], "ensaio": 1,
		"fase": "desenvolvimento", "semana_fase": 0, "prazo": {}, "gasto": float(r.preco), "fomento": 0.0, "ajuste": 0.0, "aj_critica": 0.0, "aj_publico": 0.0,
		"hype": 0.0, "acaso": 1.0, "marketing": {}, "gancho_campanha": "historia", "alcance": "mundo", "estreia": "amplo", "data": -1, "festival": "", "trailer": {}, "capa": {}, "capa_nota": 0.0,
		"qualidade": 0.0, "critica": 0.0, "publico_nota": 0.0, "comp": {}, "seg": {}, "eventos_vistos": [], "corte": {}, "bilheteria": 0.0, "receita": 0.0, "receita_salas": 0.0, "cartaz_semana": 0, "semanas_bil": [],
		"por_pais": {}, "potencial": 0.0, "premios": [], "indicacoes": [], "resenhas": [], "histograma": [], "refilmou": false, "testado": {}, "janela": "", "saiu": false, "lancado": -1, "sequencia": false, "diario": [], "ingressos": 0.0, "socio": {"nome": "", "iso": "", "parte": 0.0, "fica": 0.0}}, true)
	for k in ["direcao", "fotografia", "musica", "montagem"]:
		f.equipe[k] = {"id": "", "cache": 0.0, "pct": 0.0, "bonus": 0.0}
	f.orcamento = snappedf(orc_ideal(m, f) * 0.6, 0.001)
	Mirins.regular(m, f)
	Mirins.agencia(m, f)
	return f


static func formato_padrao(m: Mundo) -> String:
	if m.ano() < 1929: return "mudo"
	return "pb" if m.ano() < 1962 else "cor"


# ---------------------------------------------------------------- contas

static func cargos(f: Dictionary) -> Array:
	var v := ["direcao", "fotografia", "musica", "montagem"]
	for i in f.papeis.size(): v.append("p%d" % i)
	return v


static func quem(f: Dictionary, cargo: String) -> String:
	return f.papeis[cargo.substr(1).to_int()].ator if cargo.begins_with("p") else f.equipe[cargo].id


static func contrato(f: Dictionary, cargo: String) -> Dictionary:
	return f.papeis[cargo.substr(1).to_int()] if cargo.begins_with("p") else f.equipe[cargo]


static func nome_cargo(f: Dictionary, cargo: String) -> String:
	return f.papeis[cargo.substr(1).to_int()].nome if cargo.begins_with("p") else Elenco.NOME_CARGO[cargo]


static func gente(f: Dictionary) -> Array:
	var v := []
	for c in cargos(f):
		var id := quem(f, c)
		if id != "" and id not in v: v.append(id)
	return v


static func custo_pessoas(f: Dictionary) -> float:
	var t := 0.0
	for c in cargos(f): t += contrato(f, c).cache
	return t


static func percentual(f: Dictionary) -> float:
	var t := 0.0
	for c in cargos(f): t += contrato(f, c).pct
	return t


static func custo_total(f: Dictionary) -> float:
	return f.orcamento + custo_pessoas(f) + (Conjunto.custo(f) if not f.has("apoio") else 0.0)


## Verba que resolve bem a história, na moeda do ano: gênero, época da trama, imagem, técnica e país.
static func orc_ideal(m: Mundo, f: Dictionary) -> float:
	var fm: Dictionary = Banco.mercado.formatos[f.formato]
	var v := float(Banco.generos[f.genero].orc)
	if f.genero2 != "": v = v * 0.82 + float(Banco.generos[f.genero2].orc) * 0.18
	v *= float(Banco.roteiros.epocas[f.epoca].custo) * float(fm.custo)
	if fm.has("extra"): v *= 1.0 + Banco.entre(fm.extra, m.ano_f())
	v *= float(Banco.mercado.tecnicas[f.tecnica].custo)
	return v * m.indice() * custo_local(m, f)


## Quanto custa trabalhar onde o filme é feito (1 = Estados Unidos).
static func custo_local(m: Mundo, f: Dictionary) -> float:
	var casa: float = Sedes.rodagem(m) * (1.0 + Vivencia.efeito(m, "custo"))
	if f.locais.is_empty() or f.tecnica != "live": return casa
	var v := 0.0
	for id in f.locais:
		var l := Banco.locacao(id)
		v += Viagens.fator(m, id) * float(l.custo) * (0.12 + 0.88 * Banco.custo_pais(l.iso)) * (1.0 if Sedes.presente(m, l.iso) else 1.12)
	return casa * 0.45 + v / f.locais.size() * 0.55 * (1.0 + Vivencia.efeito(m, "custo"))


## A locação conta a favor quando é o próprio lugar da história ou um dublê convincente.
static func autenticidade(f: Dictionary) -> float:
	if f.tecnica != "live": return 70.0
	if f.locais.is_empty(): return 66.0 if f.epoca in ["fabula", "espaco", "futuro"] else 54.0
	var alvo := Banco.locacao(f.loc)
	var melhor := 0.0
	for id in f.locais:
		var l := Banco.locacao(id)
		var v := 60.0
		if id == f.loc: v = 94.0
		elif l.iso == alvo.get("iso", ""): v = 82.0
		elif l.visual == alvo.get("visual", ""): v = 78.0
		if f.epoca in ["fabula", "espaco"]: v = 84.0 if f.genero in l.bom else 70.0
		elif f.genero in l.bom: v += 5.0
		melhor = maxf(melhor, v)
	return minf(98.0, melhor + (3.0 if f.locais.size() > 1 else 0.0))


static func fomento_parte(m: Mundo, f: Dictionary) -> float:
	var fo: Dictionary = Banco.paises[m.estudio.pais].get("fomento", {})
	if fo.is_empty() or m.ano() < int(fo.desde): return 0.0
	var v := float(fo.parte)
	if f.lingua != Banco.paises[m.estudio.pais].lingua: v *= 0.4
	if f.genero in ["drama", "historico", "musical"]: v *= 1.15
	return v


static func nota_verba(m: Mundo, f: Dictionary, k: String) -> float:
	var ideal := float(Banco.generos[f.genero].pesos[k]) * orc_ideal(m, f)
	var tem: float = f.orcamento * float(f.alocacao[k])
	if ideal <= 0.0001: return 60.0
	var x := tem / ideal
	return clampf(66.0 * pow(x, 0.42) + m.nivel("producao") * 2.2 + (m.nivel("pos") * 1.6 if k in ["efeitos", "musica"] else 0.0) - 2.0, 4, 99)


## Quem topa dividir a conta deste projeto. O sócio paga a parte dele em tudo e leva essa fatia da receita, com uma taxa.
static func socios(m: Mundo, f: Dictionary) -> Array:
	var v := []
	var nota: float = f.leitura.geral * 0.6 + f.leitura.comercial * 0.2 + m.estudio.prestigio * 0.2 + Bilheteria.estrela(m, f) * 14.0
	var ests := Rivais.estudios()
	var h := absi(hash(f.id))
	var perto := ests.filter(func(e): return e[1] == m.estudio.pais and f.genero in e[2])
	var longe := ests.filter(func(e): return e[1] != m.estudio.pais and f.genero in e[2])
	if nota >= 46.0:
		v.append({"nome": perto[h % perto.size()][0] if perto and m.ano() >= 1990 else "Distribuidora nacional", "iso": m.estudio.pais, "parte": 0.25, "fica": 0.27, "txt": "Paga um quarto de tudo e distribui no país."})
	if nota >= 54.0 and longe:
		var e: Array = longe[(h / 7) % longe.size()]
		v.append({"nome": e[0] if m.ano() >= 1990 else "Coprodutora " + Banco.do_pais(e[1]), "iso": e[1], "parte": 0.4, "fica": 0.42, "txt": "Coprodução: o filme estreia mais forte em %s." % Banco.pais(e[1])})
	if nota >= 50.0:
		v.append({"nome": "Fundo de investidores", "iso": "", "parte": 0.5, "fica": 0.54, "txt": "Metade do risco sai do seu cofre. Mais da metade do ganho também."})
	v.append_array(Sedes.coprodutores(m))
	return v


# ---------------------------------------------------------------- sinal verde e semanas

static func falta(f: Dictionary) -> Array:
	return cargos(f).filter(func(c): return quem(f, c) == "").map(func(c): return nome_cargo(f, c))


static func falta_cargos(f: Dictionary) -> Array:
	return cargos(f).filter(func(c): return quem(f, c) == "")


static func prazos(m: Mundo, f: Dictionary) -> Dictionary:
	var esc := clampf(f.orcamento / (100.0 * m.indice()), 0.04, 2.2)
	var velho := (0.6 if m.ano() < 1950 else (0.8 if m.ano() < 1975 else 1.0)) * (1.0 + Vivencia.efeito(m, "prazo"))
	var tec := float(Banco.mercado.tecnicas[f.tecnica].tempo)
	return {"pre": maxi(2, int(round((3 + esc * 4.0 + int(f.ensaio) * 1.5) * velho))), "filmagem": maxi(4, int(round((6 + esc * 7.0 + f.locais.size()) * velho * tec))) + Mirins.semanas(f),
		"pos": maxi(4, int(round((8 + esc * 10.0) * velho * tec)) - m.nivel("pos"))}


static func semanas_ate_filmar(m: Mundo, f: Dictionary) -> int:
	if f.fase == "desenvolvimento":
		var p := prazos(m, f)
		return int(p.pre) + int(p.filmagem)
	return int(f.prazo.get("pre", 0)) + int(f.prazo.get("filmagem", 0)) - int(f.semana_fase)


static func sinal_verde(m: Mundo, f: Dictionary) -> void:
	f.prazo = prazos(m, f)
	Constituicao.preparar(m,f)
	f.fase = "pre"
	f.semana_fase = 0
	f.sinal = m.semana
	var ini: int = m.semana + int(f.prazo.pre)
	var fim: int = ini + int(f.prazo.filmagem)
	for c in cargos(f):
		var id := quem(f, c)
		var a := {"direcao": [m.semana, fim + int(f.prazo.pos) / 2], "montagem": [fim, fim + int(f.prazo.pos)], "musica": [fim, fim + int(f.prazo.pos)]}.get(c, [ini - (2 if f.ensaio > 1 else 0), fim]) as Array
		m.compromisso(id, a[0], a[1], f.titulo, f.id)
	Conjunto.escalar(m, f)
	Fundador.agendar(m, f)
	Rivais.trocar_elenco(m, f)


## Avança uma semana. Devolve o gasto da semana.
static func avancar(m: Mundo, f: Dictionary) -> float:
	var parte := {"pre": 0.15, "filmagem": 0.6, "pos": 0.25}
	var gasto: float = f.orcamento * parte[f.fase] / float(f.prazo[f.fase])
	if f.fase == "filmagem": gasto += custo_pessoas(f) / float(f.prazo.filmagem) + Mirins.custo_semana(m, f)
	if f.semana_fase >= int(f.prazo[f.fase]): gasto *= 0.35
	gasto *= 1.0 - fomento_parte(m, f) * (0.0 if f.fase == "pos" else 1.0)
	if f.fase == "filmagem":
		for k in f.cenas.size():
			if f.cenas[k].filmada < 0 and int(float(k) / f.cenas.size() * int(f.prazo.filmagem)) <= f.semana_fase:
				filmar_cena(m, f, k)
				break
	f.semana_fase += 1
	if f.semana_fase >= int(f.prazo[f.fase]):
		match f.fase:
			"pre":
				f.fase = "filmagem"
				f.filmado = m.semana
			"filmagem":
				for k in f.cenas.size():
					if f.cenas[k].filmada < 0: filmar_cena(m, f, k)
				if f.semana_fase < f.prazo.filmagem: return gasto
				f.fase = "pos"
				if f.corte.is_empty(): f.corte = corte_padrao(m, f)
			"pos":
				finalizar(m, f)
				f.fase = "pronto"
				f.copia = Negativo.copia(m, f)
		f.semana_fase = 0
	return gasto


# ---------------------------------------------------------------- cenas

static func habilidade(m: Mundo, f: Dictionary, k: String, em_cena: Array) -> float:
	match k:
		"visao", "elenco", "ritmo", "tecnica": return Elenco.atrib(m, f.equipe.direcao.id, k) * 0.7 + Elenco.genero(m, f.equipe.direcao.id, f) * 0.3
		"foto": return Elenco.encaixe(m, f.equipe.fotografia.id, f, "fotografia")
		"estrutura", "dialogos": return f.partes[k]
		"quimica":
			return 58.0 + quimica(m, f) * 4.0
		"v_acao": return nota_verba(m, f, "acao")
		"v_efeitos": return nota_verba(m, f, "efeitos")
		"v_musica": return nota_verba(m, f, "musica") * 0.5 + Elenco.encaixe(m, f.equipe.musica.id, f, "musica") * 0.5
		"v_cenarios": return nota_verba(m, f, "cenarios") * 0.75 + autenticidade(f) * 0.25
	var s := 0.0
	var p := 0.0
	for i in em_cena:
		var w: float = f.papeis[i].peso
		s += Elenco.atrib(m, f.papeis[i].ator, k) * w
		p += w
	return s / maxf(0.01, p)


## Valor esperado da cena com cada jeito de filmar. A escolha certa depende de quem está no set.
static func valor_cena(m: Mundo, f: Dictionary, c: Dictionary, ab: String) -> float:
	var T: Dictionary = Banco.roteiros.tipos[c.tipo].pede
	var A: Dictionary = Banco.roteiros.abordagens[ab].pede
	var a := 0.0
	var b := 0.0
	for k in T: a += habilidade(m, f, k, c.quem) * float(T[k])
	for k in A: b += habilidade(m, f, k, c.quem) * float(A[k])
	return clampf((a * 0.52 + b * 0.48 - 60.0) * 1.12 + 55.0 + m.nivel("producao") * 0.8 + Vivencia.efeito(m, "cena"), 3, 98)


static func abordagens(m: Mundo, c: Dictionary) -> Array:
	return Banco.roteiros.tipos[c.tipo].abordagens.filter(func(a): return m.ano() >= int(Banco.roteiros.abordagens[a].desde))


## Quando o estúdio não escolhe, a direção filma do jeito que domina, com alguma teimosia.
static func escolha_da_direcao(m: Mundo, f: Dictionary, c: Dictionary) -> String:
	var melhor := ""
	var nota := -1.0
	for a in abordagens(m, c):
		var v := valor_cena(m, f, c, a) + m.rng.randfn(0.0, 19.0 - Elenco.atrib(m, f.equipe.direcao.id, "visao") * 0.13)
		if v > nota:
			nota = v
			melhor = a
	return melhor


## Uma diária extra é paga imediatamente. Sete diárias acumuladas ocupam outra semana de calendário.
## Quem volta para uma reação usa a sala pequena. Recriar uma estação exige equipe, figurantes e agenda.
static func previa(m: Mundo, f: Dictionary, k: int, ab := "") -> Dictionary:
	var c: Dictionary = f.cenas[k]
	var d := Negativo.direcao(c)
	var refaz: bool = c.filmada >= 0
	var dupla: bool = d.plano == "cobertura"
	var pequeno: bool = d.plano in ["close", "detalhe"]
	var grande: bool = not pequeno and (c.multidao or c.set in ["estacao", "aeroporto", "palco", "teatro"])
	if ab == "": ab = c.get("nova_abordagem", c.abordagem)
	var abordagem: Dictionary = Banco.roteiros.abordagens.get(ab, {})
	var diarias := int(dupla) + int(d.ensaio)
	var dias := int(f.get("diarias", 0)) + diarias
	var semanas := int(abordagem.get("semanas", 0)) + dias / 7
	var ids := []
	for cargo in ["direcao", "fotografia"]:
		var id := quem(f, cargo)
		if id != "": ids.append(id)
	var equipe := 0.0
	if refaz:
		semanas += 2 if grande else 1
		for i in c.quem:
			if pequeno and i != c.quem[d.foco]: continue
			var p: Dictionary = f.papeis[i]
			equipe += float(p.cache) * 0.018
			if p.ator != "": ids.append(p.ator)
		equipe += float(f.equipe.direcao.cache + f.equipe.fotografia.cache) * 0.012
	var conflito := ""
	if refaz:
		for id in ids:
			for a in m.vivo(id).get("agenda", []):
				if a.filme != f.id and int(a.ate) >= m.semana and int(a.de) < m.semana + semanas:
					conflito = "%s tem compromisso em %s." % [m.pessoa(id).nome, a.txt]
	var remontar := (0.065 if grande else (0.012 if pequeno else 0.035)) if refaz else 0.0
	var taxa := float(abordagem.get("custo", 0.0)) + remontar + (0.009 if dupla else 0.0) + (0.003 if d.ensaio else 0.0)
	var custo: float = f.orcamento * taxa + equipe
	return {"custo": custo, "casa": custo * (1.0 - float(f.socio.parte)), "semanas": semanas, "diarias": diarias, "resto": dias % 7,
		"grupo": "Reconstrução do cenário" if grande else ("Equipe reduzida" if pequeno else "Equipe completa"), "conflito": conflito, "ids": ids}


static func _rodar(m: Mundo, f: Dictionary, k: int, previsao: Dictionary, refaz: bool) -> void:
	var c: Dictionary = f.cenas[k]
	var A: Dictionary = Banco.roteiros.abordagens[c.abordagem]
	var d := Negativo.direcao(c)
	var risco := float(A.risco) * (0.6 if d.ensaio else 1.0) * (0.8 if refaz else 1.0)
	var efeito := 1.6 if d.ensaio else 0.0
	if d.intencao == "aberta": efeito += 2.0 if c.tipo in ["humor", "confronto", "acao"] else -1.5
	if d.intencao == "hesita": efeito += 1.6 if c.tipo in ["emocao", "susto", "tensao"] else -0.6
	c.nota = clampf(valor_cena(m, f, c, c.abordagem) + m.rng.randfn(2.0 if refaz else 1.0, risco) + f.ajuste * 0.3 + efeito, 4, 99)
	c.filmada = m.semana
	c.antologica = c.nota >= 90.0
	m.paga_filme(f, previsao.custo)
	f.diarias = previsao.resto
	f.prazo[f.fase] = int(f.prazo[f.fase]) + int(previsao.semanas)
	if previsao.semanas > 0:
		for id in gente(f): m.estender(id, f.id, previsao.semanas)
		if refaz:
			for id in previsao.ids:
				if not m.vivo(id).get("agenda", []).any(func(x): return x.filme == f.id and x.ate >= m.semana + previsao.semanas):
					m.compromisso(id, m.semana, m.semana + previsao.semanas, f.titulo, f.id)
	Negativo.registrar(m, f, k, previsao.casa, previsao.semanas)
	var etiqueta := "%s · tomada %s · %s" % [c.nome, String.chr(65 + int(c.escolhida)), Negativo.PLANOS[d.plano]]
	f.diario.push_front([m.semana, "%s. %s, nota %d. Extra de %s e %d sem." % [etiqueta, A.nome, int(c.nota), m.dinheiro(previsao.casa), previsao.semanas]])
	if not refaz:
		f.aj_critica += float(A.critica) * (c.nota - 45.0) / 110.0
		f.aj_publico += float(A.publico) * (c.nota - 45.0) / 110.0
		if c.antologica:
			f.hype += 5.0
			m.noticia("producao", "Quem viu os copiões de %s só fala da cena “%s”." % [f.titulo, c.nome], f.id)
	else: c.refeita = true


static func filmar_cena(m: Mundo, f: Dictionary, k: int) -> bool:
	if f.fase != "filmagem" or k < 0 or k >= f.cenas.size(): return false
	var c: Dictionary = f.cenas[k]
	if c.filmada >= 0: return false
	if c.abordagem == "": c.abordagem = escolha_da_direcao(m, f, c)
	_rodar(m, f, k, previa(m, f, k), false)
	return true


static func refazer_cena(m: Mundo, f: Dictionary, k: int, ab: String) -> bool:
	if f.fase not in ["filmagem", "pos"] or k < 0 or k >= f.cenas.size(): return false
	var c: Dictionary = f.cenas[k]
	if c.filmada < 0 or ab not in abordagens(m, c) or c.get("tomadas", []).size() >= Negativo.MAX_TOMADAS: return false
	var p := previa(m, f, k, ab)
	if not p.conflito.is_empty() or p.casa > m.estudio.caixa: return false
	if Negativo.tomada(c).is_empty(): Negativo.registrar(m, f, k, 0, 0, true)
	c.abordagem = ab
	_rodar(m, f, k, p, true)
	return true


static func parecer_corte(f: Dictionary) -> Array:
	return Negativo.continuidade(f).avisos.slice(0, 2).map(func(x): return "Aos %d min, %s" % [x.min, String(x.texto).left(1).to_lower() + String(x.texto).substr(1)])


static func quimica(m: Mundo, f: Dictionary) -> float:
	return clampf(Elenco.quimica(m, f.papeis[0].ator, f.papeis[1].ator) + (int(f.ensaio) - 1) * 1.6, -5, 12)


# ---------------------------------------------------------------- montagem

static func corte_padrao(m: Mundo, f: Dictionary) -> Dictionary:
	var g: Dictionary = Banco.generos[f.genero]
	return {"ritmo": clampf(float(g.ritmo) + m.rng.randfn(0, 8), 5, 95), "dur": int(f.dur + m.rng.randfn(6, 7)), "final": "roteiro", "seu": false}


static func dur_ideal(m: Mundo, f: Dictionary) -> float:
	return float(Banco.generos[f.genero].duracao) * (0.72 if m.ano() < 1930 else 1.0) + (f.papeis.size() - 7) * 2.0 + (8.0 if f.epoca not in ["atual", "futuro"] else 0.0)


static func nota_corte(m: Mundo, f: Dictionary) -> float:
	var g: Dictionary = Banco.generos[f.genero]
	var alvo: float = float(g.ritmo) + (50.0 - f.tom) * -0.1
	var no := 92.0 - absf(f.corte.ritmo - alvo) * 0.62 - absf(f.corte.dur - dur_ideal(m, f)) * 0.42
	var tem := {}
	for c in f.cenas:
		if c.corte: tem[c.slot] = true
	for s in [0, 1, 3, 5, 6]:
		if not tem.has(s): no -= 9.0
	return clampf(no - float(Negativo.continuidade(f).custo), 8, 96)


static func nota_cenas(f: Dictionary) -> float:
	var s := 0.0
	var p := 0.0
	for c in f.cenas:
		if not c.corte or c.filmada < 0: continue
		var w: float = 1.6 if c.slot == 5 else (1.25 if c.slot in [0, 6] else 1.0)
		s += c.nota * w
		p += w
	return s / p if p > 0 else 50.0


# ---------------------------------------------------------------- nota final

static func componentes(m: Mundo, f: Dictionary) -> Dictionary:
	var d := {}
	d.roteiro = Roteiro.geral(f)
	d.direcao = Elenco.encaixe(m, f.equipe.direcao.id, f, "direcao")
	var e := 0.0
	var peso := 0.0
	for i in f.papeis.size():
		var w: float = maxf(0.16, f.papeis[i].peso)
		e += Elenco.encaixe_papel(m, f.papeis[i].ator, f, f.papeis[i]) * w
		peso += w
	d.elenco = clampf(e / peso + quimica(m, f) * 0.9 + (int(f.ensaio) - 1) * 1.5 + (Elenco.atrib(m, f.equipe.direcao.id, "elenco") - 65.0) * 0.12 + Conjunto.ajuste(m, f), 1, 99)
	d.fotografia = Elenco.encaixe(m, f.equipe.fotografia.id, f, "fotografia") * 0.62 + nota_verba(m, f, "fotografia") * 0.38
	d.arte = nota_verba(m, f, "cenarios") * 0.5 + nota_verba(m, f, "figurino") * 0.22 + autenticidade(f) * 0.28
	d.efeitos = nota_verba(m, f, "efeitos" if float(Banco.generos[f.genero].pesos.efeitos) >= float(Banco.generos[f.genero].pesos.acao) else "acao") * 0.7 + Elenco.atrib(m, f.equipe.direcao.id, "tecnica") * 0.3
	d.musica = Elenco.encaixe(m, f.equipe.musica.id, f, "musica") * 0.65 + nota_verba(m, f, "musica") * 0.35
	d.montagem = Elenco.encaixe(m, f.equipe.montagem.id, f, "montagem") * 0.42 + nota_corte(m, f) * 0.48 + (50.0 + m.nivel("pos") * 8.0) * 0.1
	d.cenas = nota_cenas(f)
	return d


## O que se espera de um filme: sobe com o prestígio do estúdio e com a força do cinema daquela língua naquela época.
static func regua(m: Mundo, f: Dictionary) -> float:
	return 73.0 + (Elenco.forca_do_cinema(f.lingua, m.ano()) - 74.0) * 0.44 + maxf(0.0, m.estudio.prestigio - 40.0) * 0.06


static func finalizar(m: Mundo, f: Dictionary) -> void:
	f.comp = componentes(m, f)
	var pesos: Dictionary = Banco.generos[f.genero].qualidade
	var q := 0.0
	for k in pesos: q += f.comp[k] * float(pesos[k])
	q = q * 0.8 + f.comp.cenas * 0.2 + f.ajuste
	if Bastidores.ligado(m): q += (m.bastidores.clima - 62.0) * 0.025
	var solta := 1.0 + Vivencia.efeito(m, "sorte")
	if not f.has("sorte"): f.sorte = m.rng.randfn(0.0, 3.6) * solta
	# Tudo bom ao mesmo tempo é raro: a curva abre as pontas para a obra-prima e o desastre existirem.
	q = 60.0 + (q + f.sorte - regua(m, f)) * 1.5
	f.qualidade = clampf(q, 4.0, 98.0)
	if f.acaso == 1.0: f.acaso = clampf(exp(m.rng.randfn(0.0, 0.26) * solta), 0.55, 1.9)
	Critica.avaliar(m, f)


# ---------------------------------------------------------------- imprevistos

static func sortear_evento(m: Mundo, f: Dictionary) -> Dictionary:
	var chance: float = {"filmagem": 0.16, "pos": 0.1}.get(f.fase, 0.0)
	chance *= (1.12 - 0.08 * m.nivel("producao")) * (1.0 + Vivencia.efeito(m, "imprevisto")) * Regras.f(m, "imprevistos")
	if m.rng.randf() > chance:
		return {}
	var a := m.ano()
	var op := []
	for e in Banco.eventos:
		if e.fase == f.fase and e.id not in f.eventos_vistos and (not e.has("generos") or f.genero in e.generos) and a >= int(e.get("desde", 0)) and a <= int(e.get("ate", 9999)):
			if e.id == "cor_cara" and f.formato != "cor": continue
			if e.id == "som_novo" and f.formato == "mudo": continue
			if e.id == "locacao" and f.locais.is_empty(): continue
			op.append(e)
	if op.is_empty():
		return {}
	return imprevisto(m, f, m.sortear(op))


## Um imprevisto na mesa, com o preço e o atraso de cada saída.
static func imprevisto(m: Mundo, f: Dictionary, e: Dictionary) -> Dictionary:
	f.eventos_vistos.append(e.id)
	var opcoes := []
	for o in e.opcoes:
		var custo := snappedf(float(o.custo) * f.orcamento * (0.7 if Regras.tem(m, "seguro") else 1.0), 0.001)
		var det := []
		if custo > 0: det.append(m.dinheiro(custo))
		if int(o.semanas) > 0: det.append("%d semana%s" % [int(o.semanas), "s" if int(o.semanas) > 1 else ""])
		opcoes.append({"t": o.t, "det": ", ".join(det) if det else "sem custo", "custo": custo, "o": o})
	return {"tipo": "producao", "filme": f.id, "evento": e.id, "titulo": _txt(m, f, e.titulo), "texto": _txt(m, f, e.texto), "opcoes": opcoes}


static func aplicar_evento(m: Mundo, f: Dictionary, op: Dictionary) -> String:
	var o: Dictionary = op.o
	if f.fase in FASES:
		f.prazo[f.fase] = int(f.prazo[f.fase]) + int(o.semanas)
	if int(o.semanas) > 0:
		for id in gente(f): m.estender(id, f.id, int(o.semanas))
	f.ajuste += _faixa(m, o.get("q", 0)) * 0.62
	f.hype += _faixa(m, o.get("hype", 0))
	f.aj_critica += float(o.get("critica", 0))
	f.aj_publico += float(o.get("publico", 0))
	if o.has("rel"): m.mudar_relacao(f.equipe.direcao.id, float(o.rel))
	if o.has("rel_ator"): m.mudar_relacao(f.papeis[0].ator, float(o.rel_ator))
	f.diario.push_front([m.semana, o.r])
	return o.r


static func _faixa(m: Mundo, v: Variant) -> float:
	return m.rng.randf_range(v[0], v[1]) if v is Array else float(v)


static func _txt(m: Mundo, f: Dictionary, t: String) -> String:
	return t.format({"filme": f.titulo, "diretor": m.pessoa(f.equipe.direcao.id).nome, "ator": m.pessoa(f.papeis[0].ator).nome})
