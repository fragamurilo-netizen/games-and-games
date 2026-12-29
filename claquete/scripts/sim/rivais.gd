class_name Rivais
extends RefCounted
## O resto do mercado. Até 2026 são os filmes reais, estreando no ano em que existiram. De 2027 em diante o jogo
## inventa a temporada com os estúdios e as pessoas que estão na ativa. "Obra" é o formato comum aos dois e aos do jogador.

const Circuito = preload("res://scripts/sim/circuito.gd")
const ULTIMO_REAL := 2026
static var _calend := {}   ## ano -> [linhas de F em destaque naquele ano]


## Todas as estreias entram na mesma rodada antes de qualquer repasse.
static func preparar_semana(m: Mundo) -> void:
	if m.mercado_vivo.get("semana", -1) == m.semana: return
	m.mercado_vivo.semana = m.semana
	var ativos := _em_disputa(m)
	var filmes := m.meus("pronto").filter(func(f): return f.data >= 0 and f.data <= m.semana)
	filmes.sort_custom(func(a, b): return a.id < b.id)
	for f in filmes:
		f.lembranca = Nomes.avalia(m, f.titulo, f).v
		Critica.resenhar(m, f)
		Bilheteria.estrear(m, f)
		f.fase = "pronto"
	filmes.append_array(m.meus("cartaz"))
	filmes.sort_custom(func(a, b): return a.id < b.id)
	Circuito.rodar(m, filmes, ativos)
	for o in ativos: _fechar_semana(m, o)
	for f in filmes:
		var ingressos := 0.0
		for sala in f.get("em_sala", {}).values(): ingressos += sala.ingressos
		Critica.ouvir(m, f, ingressos)


## Semana de estreia estável para cada filme real (a base só tem o ano).
static func semana_de(i: int) -> int:
	var f: Array = Banco.F[i]
	var h := absi(hash("s%d" % int(f[0])))
	var r := (h % 1000) / 1000.0
	var forte := absf(f[14]) / Banco.indice(f[3])
	var g: String = Banco.GEN[int(f[6][0])] if not f[6].is_empty() else "drama"
	if g == "terror" and r < 0.45: return 38 + h / 1000 % 6
	if forte > 220.0: return (17 + h / 1000 % 15) if r < 0.6 else (45 + h / 1000 % 6 if r < 0.9 else 8 + h / 1000 % 8)
	if int(f[5]) >= 86 and g in ["drama", "historico", "romance"]: return 38 + h / 1000 % 13
	return h / 1000 % 51


static func genero_de(i: int) -> String:
	var g: Array = Banco.F[i][6]
	return Banco.GEN[int(g[0])] if not g.is_empty() else "drama"


static func retencao(genero: String, nota: float, ano: int) -> float:
	var r := clampf(float(Banco.generos[genero].pernas) + ((nota if nota > 0 else 60.0) - 58.0) / 140.0, 0.3, 0.86)
	return r if ano >= 1975 else lerpf(r, 0.88, 0.45)


## O registro de arquivo continua intacto. A partida pode ter outra data e outro elenco.
static func estreia_real(m: Mundo, i: int) -> int:
	var f: Array = Banco.F[i]
	return m.semana_abs(int(f[3]), semana_de(i)) + int(m.alterados.get("Q%d" % int(f[0]), {}).get("atraso", 0))


static func real(m: Mundo, i: int) -> Dictionary:
	var f: Array = Banco.F[i]
	var id := "Q%d" % int(f[0])
	var alt: Dictionary = m.alterados.get(id, {})
	var d: Dictionary = m._obras.get(id, {})
	if d.is_empty():
		var el := []
		var trocas: Dictionary = alt.get("trocas", {})
		for p in f[8]:
			var q := Banco.id_de(int(p))
			if alt.get("perdeu", []).has(q): q = trocas.get(q, "")
			if q and q not in el: el.append(q)
		var dir := Banco.id_de(int(f[9][0])) if f[9] else ""
		if alt.get("perdeu", []).has(dir): dir = trocas.get(dir, "")
		var gen := genero_de(i)
		var ab := estreia_real(m, i)
		d = {"id": id, "i": i, "real": true, "titulo": f[1], "ano": int(f[3]),
			"semana": posmod(ab, 52), "semana_abs": ab, "genero": gen,
			"genero2": Banco.GEN[int(f[6][1])] if f[6].size() > 1 else "", "elenco": el, "diretor": dir,
			"critica": clampf(float(f[5]) + alt.get("critica", 0.0), 0, 99) if f[5] > 0 else 0.0,
			"pais": String(f[7]).get_slice(",", 0), "estudio": Banco.nomes.produtoras[int(f[18][0])] if f[18] else "",
			"n": int(f[4]), "lingua": f[17], "dur": int(f[16]), "custo": f[15], "meu": false,
			"alternativa": not alt.is_empty(), "escala": maxf(float(f[15]), float(f[4]) * Banco.indice(f[3]) * 0.7)}
		d.ret = retencao(gen, d.critica, d.ano)
		m._obras[id] = d
	if d.get("corte_semana", -99999) != m.semana:
		d.corte_semana = m.semana
		d.bil = acumulado(m, d, m.semana)
		d.est = f[14] < 0.0 or not alt.is_empty() or m.semana - d.semana_abs < 26
	return d


## O arquivo conhece o total da carreira, mas não fornece a curva por semana.
## A distribuição geométrica é normalizada para fechar exatamente no registro.
static func fracao(ret: float, k: int) -> float:
	if k < 0: return 0.0
	if k >= 26: return 1.0
	return (1.0 - pow(ret, k + 1)) / (1.0 - pow(ret, 27))


static func acumulado(m: Mundo, o: Dictionary, semana: int) -> float:
	if o.get("serie", false): return 0.0
	var k: int = mini(semana, m.semana) - o.semana_abs
	if k < 0: return 0.0
	if o.real:
		return absf(Banco.F[o.i][14]) * float(m.alterados.get(o.id, {}).get("mult", 1.0)) * fracao(o.ret, k)
	var lista: Array = m.filmes[o.id].semanas_bil if o.meu else o.get("semanas_bil", [])
	if k >= lista.size() - 1: return o.bil
	var t := 0.0
	for i in k + 1: t += lista[i]
	return t


static func _na_data(m: Mundo, o: Dictionary, semana: int) -> Dictionary:
	var d := o.duplicate()
	d.bil = acumulado(m, o, semana)
	d.corte_semana = semana
	if semana < m.semana:
		d.erase("em_sala")
		d.erase("ingressos")
	if o.real and semana - o.semana_abs < 26: d.est = true
	if o.has("semanas_bil"): d.semanas_bil = o.semanas_bil.slice(0, maxi(0, semana - o.semana_abs + 1))
	return d


## Converte só filmes do formato anterior, preservando o que já foi aos livros.
## A parte ainda não realizada volta para a competição da próxima semana.
static func migrar(m: Mundo) -> void:
	# Uma migração não inventa faturamento retroativo nem consome sorteios.
	var historia: Array = m.fundador.get("empresas", []).duplicate()
	historia.reverse()
	for empresa in historia:
		if not empresa.has("rival"): desmembrar(m, empresa, true)
	for a in m.gerados:
		for o in m.gerados[a]:
			if o.bil > 0 and not o.has("ingressos"): o.ingressos_parciais = true
			if o.has("semanas_bil"): continue
			o.semanas_bil = []
			var n := clampi(m.semana - o.semana_abs + 1, 0, 27)
			for k in n: o.semanas_bil.append(o.bil * (1.0 - o.ret) * pow(o.ret, k))
			o.bil = o.bil * (1.0 - pow(o.ret, n)) if n < 27 else o.bil
			if n == 27: o.semanas_bil[-1] += o.bil * pow(o.ret, n)
			o.escala = o.custo
			o.elo = 0.35


## Nota para comparar: a real quando existe, senão uma estimativa pela projeção do filme.
static func nota(o: Dictionary) -> float:
	if o.critica > 0: return o.critica
	return clampf(48.0 + sqrt(float(o.get("n", 8))) * 2.6, 40, 80)


## Os filmes do ano que entram nas paradas: renda alta, crítica alta ou muita projeção.
static func calendario(m: Mundo, ano: int) -> Array:
	if ano > ULTIMO_REAL:
		return m.gerados.get(ano, [])
	if not _calend.has(ano):
		var v: Array = Banco.filmes_do_ano(ano).duplicate()
		v.sort_custom(func(a, b): return _peso(a) > _peso(b))
		_calend[ano] = v.slice(0, 170)
	var obras: Array = _calend[ano].map(func(i): return real(m, i))
	if m.gerados.has(ano): obras.append_array(m.gerados[ano])
	return obras


static func _peso(i: int) -> float:
	var f: Array = Banco.F[i]
	return absf(f[14]) / Banco.indice(f[3]) + float(f[4]) * 1.2 + (maxf(0.0, f[5] - 70.0) * 1.5)


## Obras que estreiam a até n semanas da data (as minhas também).
static func proximos(m: Mundo, semana: int, n: int) -> Array:
	var v := []
	var a := m.ano0 + int(floor(semana / 52.0))
	for ano in [a - 1, a, a + 1]:
		if (ano < a and semana % 52 > n) or (ano > a and semana % 52 < 52 - n): continue
		for o in calendario(m, ano):
			if absi(o.semana_abs - semana) <= n: v.append(o)
	for f in m.filmes.values():
		if f.data >= 0 and absi(int(f.data) - semana) <= n: v.append(m.obra(f.id))
	return v


## Renda da obra concorrente numa semana de exibição (0 = estreia).
static func renda_semana(o: Dictionary, k: int) -> float:
	if k < 0: return 0.0
	if o.has("semanas_bil"): return o.semanas_bil[k] if k < o.semanas_bil.size() else 0.0
	var corte: int = int(o.get("corte_semana", o.semana_abs + 26)) - o.semana_abs
	if k > corte or k > 26: return 0.0
	return o.bil * (fracao(o.ret, k) - fracao(o.ret, k - 1)) / fracao(o.ret, corte)


## Parada de uma edição. Até a obra que acompanha a linha tem o valor daquele dia.
static func parada(m: Mundo, semana: int, quantos := 15) -> Array:
	if semana > m.semana: return []
	var v := []
	var a := m.ano0 + floori(semana / 52.0)
	for ano in [a - 1, a]:
		if ano < a and posmod(semana, 52) > 26: continue
		for o in calendario(m, ano):
			var k: int = semana - o.semana_abs
			if k < 0 or k > 26: continue
			var r := renda_semana(o, k)
			if r <= 0.0: continue
			var d := _na_data(m, o, semana)
			v.append({"obra": d, "renda": r, "total": d.bil, "semanas": k + 1})
	for f in m.filmes.values():
		var k: int = semana - f.lancado
		if f.lancado >= 0 and k >= 0 and k < f.semanas_bil.size():
			var d := _na_data(m, m.obra(f.id), semana)
			v.append({"obra": d, "renda": f.semanas_bil[k], "total": d.bil, "semanas": k + 1})
	v.sort_custom(func(x, y): return x.renda > y.renda)
	return v.slice(0, quantos)


## Ranking por ano de estreia. "corte" permite folhear edições antigas.
static func maiores(m: Mundo, de: int, ate: int, quantos := 20, corrigido := false, corte := 2147483647) -> Array:
	var v := []
	var s := mini(corte, m.semana)
	for ano in range(de, mini(ate, m.ano()) + 1):
		for o in calendario(m, ano):
			if o.semana_abs <= s: v.append(_na_data(m, o, s))
	for f in m.lancados():
		if f.lancado > s: continue
		var o := m.obra(f.id)
		if o.ano >= de and o.ano <= ate: v.append(_na_data(m, o, s))
	if corrigido: v.sort_custom(func(a, b): return Banco.corrige(a.bil, a.ano) > Banco.corrige(b.bil, b.ano))
	else: v.sort_custom(func(a, b): return a.bil > b.bil)
	return v.slice(0, quantos)


# ---------------------------------------------------------------- e se...

## As datas permanecem vivas nos registros. Só é necessário reindexar
## na virada do ano e quando um integrante troca de produção.
static func agenda(m: Mundo, id: String) -> Array:
	if m.ano() < ULTIMO_REAL and not m.mercado_vivo.has("sucessoras") and not m.mercado_vivo.has("rivais"): return []
	var ano := m.ano()
	if m._agenda_rivais.get("ano", -1) != ano:
		var indice := {}
		for safra in [ano, ano + 1]:
			for o in m.gerados.get(safra, []):
				for quem in o.elenco: indice.get_or_add(quem, []).append(o)
				if o.diretor: indice.get_or_add(o.diretor, []).append(o)
		m._agenda_rivais = {"ano": ano, "por_pessoa": indice}
	return m._agenda_rivais.por_pessoa.get(id, [])


## Conflito de agenda em uma história alternativa. A escolha de substituto usa
## os contratos da partida e preserva os nomes da ficha de arquivo.
static func trocar_elenco(m: Mundo, f: Dictionary) -> void:
	for id in Producao.gente(f):
		var c: Dictionary = {}
		for x in m.vivo(id).get("agenda", []):
			if x.filme == f.id: c = x
		if c.is_empty(): continue
		for o in agenda(m, id):
			if id != o.diretor and id not in o.elenco: continue
			if o.semana_abs - 38 > c.ate or o.semana_abs - 26 < c.de or o.semana_abs <= m.semana: continue
			var outro := _substituto(m, id == o.diretor, o, f)
			if id == o.diretor: o.diretor = outro
			elif outro: o.elenco[o.elenco.find(id)] = outro
			else: o.elenco.erase(id)
			m._agenda_rivais.clear()
			o.critica = maxf(5.0, o.critica - (2.0 if outro else 6.0))
			o.elo *= 0.92 if outro else 0.75
			_adiar(m, o, 2 if outro else 4, "mudança de elenco")
			m.noticia("elenco", "%s altera a equipe de %s após a contratação para %s." % [o.estudio, o.titulo, f.titulo], o.id, outro)
		var i := Banco.linha(id)
		if i < 0 or not m.estudio.get("historia_alternativa", true): continue
		for papel in Banco.filmes_da(i):
			var linha := int(papel[0])
			var r: Array = Banco.F[linha]
			if int(r[3]) < m.ano() or int(r[3]) > m.ano() + 1: continue
			var ab := estreia_real(m, linha)
			if ab - 38 > int(c.ate) or ab - 26 < int(c.de) or ab <= m.semana: continue
			var q := "Q%d" % int(r[0])
			var alt: Dictionary = m.alterados.get(q, {"perdeu": [], "mult": 1.0, "critica": 0.0, "por": f.id})
			if alt.perdeu.has(id): continue
			var lugar: int = r[8].find(float(i))
			var direcao := bool(int(papel[1]) & 2)
			var peso := 0.3 if direcao else (0.24 if lugar == 0 else (0.12 if lugar == 1 else 0.05))
			var outro := _substituto(m, direcao, real(m, linha), f) if lugar >= 0 or direcao else ""
			alt.perdeu.append(id)
			alt.get_or_add("trocas", {})[id] = outro
			alt.atraso = mini(51 - semana_de(linha), int(alt.get("atraso", 0)) + (1 if outro else 3))
			alt.mult *= 1.0 - peso * (0.4 if outro else 1.0)
			alt.critica -= peso * (9.0 if outro else 22.0)
			m.alterados[q] = alt
			m._obras.erase(q)
			if outro:
				m.compromisso(outro, ab - 38, ab - 26 + alt.atraso, r[1], q)
				if q not in m.mexe(outro).filmes: m.mexe(outro).filmes.append(q)
			if peso >= 0.12 or int(r[4]) > 25:
				m.noticia("elenco", "Na partida, %s muda de elenco com a contratação para %s. %s" % [r[1], f.titulo, "%s assume o posto." % m.pessoa(outro).nome if outro else "A produção busca um nome."], q, outro)


static func _substituto(m: Mundo, direcao: bool, o: Dictionary, f: Dictionary) -> String:
	var ocupados: Array = Producao.gente(f) + o.elenco + [o.diretor, "fundador"]
	var op := {"cargo": "direcao" if direcao else "ator", "pais": o.pais, "quantos": 36}
	for a in Elenco.procurar(m, op):
		if a in ocupados or m.olheiros.get("casa", {}).has(a): continue
		if Elenco.conflito(m, a, o.semana_abs - 38, o.semana_abs - 24).is_empty(): return a
	return ""


## O antigo dono guarda os créditos, mas não leva o caixa nem os contratos
## da marca. Duas casas homônimas (até da mesma praça) têm livros distintos.
static func desmembrar(m: Mundo, empresa: Dictionary, migracao := false) -> Dictionary:
	var casas: Dictionary = m.mercado_vivo.get_or_add("casas", {})
	var antigas: Array = m.mercado_vivo.get_or_add("sucessoras", [])
	var id: String = empresa.get("rival", "legado#%d" % (antigas.size() + 1))
	if casas.has(id): return casas[id]
	var marca: Dictionary = empresa.get("marca", {}).duplicate(true)
	var iso: String = marca.get("pais", m.estudio.pais) if migracao else m.estudio.pais
	empresa.rival = id
	if id not in antigas: antigas.append(id)
	var c := {"id": id, "nome": empresa.nome, "pais": iso, "estrategia": "prestígio",
		"caixa": empresa.saldo, "divida": 0.0, "catalogo": [], "carteira": {}, "relacoes": {}, "memoria": {}, "ultimos": [],
		"fundado": empresa.inicio, "saida": empresa.s, "gestao": empresa.gestao, "marca": marca, "prestigio": float(empresa.prestigio),
		"inicial": empresa.saldo, "anterior": [], "series": [], "renda_anterior": 0.0, "proxima": m.semana + 1,
		"bil": 0.0, "ingressos": 0.0, "investiu": 0.0, "reprises": 0.0, "juros": 0.0, "lancados": 0, "disputas": 0}
	casas[id] = c
	var partes := {}
	for f in m.lancados():
		if f.has("casa_origem") or f.lancado > empresa.s or f.get("marca", {}).get("nome", empresa.nome) != empresa.nome: continue
		f.casa_origem = id
		f.empresa_anterior = true
		c.anterior.append(f.id)
		c.renda_anterior += f.bilheteria
		var volta: float = f.get("receita", 0.0) / maxf(0.000001, f.get("gasto", 0.0))
		var raiz: String = f.franquia if f.get("franquia", "") else f.titulo
		partes[raiz] = maxi(partes.get(raiz, 1), f.get("parte", 1))
		if volta > c.memoria.get(f.genero, {}).get("retorno", -1.0):
			c.memoria[f.genero] = {"raiz": raiz, "parte": 1, "retorno": volta}
		for pessoa in Producao.gente(f):
			if pessoa and pessoa != Fundador.ID: c.relacoes[pessoa] = mini(8, c.relacoes.get(pessoa, 0) + 2)
	for lembranca in c.memoria.values(): lembranca.parte = partes[lembranca.raiz]
	for s in m.series.values():
		if s.has("casa_origem") or s.get("criada", 0) > empresa.s: continue
		if s.temporadas and s.temporadas[0].get("estudio", empresa.nome) != empresa.nome: continue
		s.casa_origem = id
		s.empresa_anterior = true
		if s.temporadas: c.series.append(s.id)
	if c.memoria.values().any(func(x): return x.retorno > 1.05): c.estrategia = "franquias"
	elif c.prestigio < 40.0: c.estrategia = "volume"
	if not migracao:
		m.noticia("mercado", "%s passa a disputar salas com sua nova produtora." % empresa.nome)
	return c


## Escolhe profissionais livres para a filmagem, com preferência pelos nomes
## que trabalharam na casa. Mercados pequenos também podem revelar estreantes.
static func _equipe_local(m: Mundo, c: Dictionary, cargo: String, estreia: int, n: int) -> Array:
	var lista := Elenco.procurar(m, {"cargo": cargo, "pais": c.pais, "quantos": 70})
	var livres := []
	for id in lista:
		if id == Fundador.ID or m.olheiros.get("casa", {}).has(id): continue
		if Elenco.agenda(m, id).any(func(x): return x.de <= estreia - 26 and x.ate >= estreia - 38): continue
		var peso: float = m.rng.randf() + 0.11 * c.relacoes.get(id, 0) + m.fama(id) / 300.0
		livres.append([id, peso])
	livres.sort_custom(func(a, b): return a[1] > b[1])
	var equipe: Array = livres.slice(0, n).map(func(x): return x[0])
	while equipe.size() < n:
		var novato := m.novo_talento(cargo, c.pais, "F" if m.rng.randf() < 0.5 else "M", m.rng.randi_range(23, 52))
		novato.id = m.novo_id("n")
		m.novatos[novato.id] = novato
		equipe.append(novato.id)
	return equipe


## Obras da antiga empresa seguem o mesmo contrato, calendário, negociação
## de elenco e sessões das demais. O intervalo e a escala dependem da venda
## e, depois, da dívida, da reputação e do retorno dos próprios lançamentos.
static func _pautar(m: Mundo, c: Dictionary) -> void:
	var estreia := m.semana + m.rng.randi_range(39, 45)
	var ano := m.ano0 + estreia / 52
	var g: String = m.sortear(Banco.GEN)
	var melhor := -1.0
	for genero in Banco.GEN:
		var lembranca: Dictionary = c.memoria.get(genero, {})
		var afinidade := clampf(lembranca.get("retorno", 0.0), 0.0, 1.5) if lembranca else 0.2
		var valor: float = m.rng.randf() + 0.28 * m.demanda[genero] + 0.38 * afinidade
		if valor > melhor: melhor = valor; g = genero
	var orc: float = float(Banco.generos[g].orc) * Banco.indice(ano) * Banco.custo_pais(c.pais)
	var caixa := maxf(0.0, c.caixa - c.divida)
	var custo := maxf(orc * 0.045, minf(caixa * 0.28, orc * (0.46 + c.prestigio / 110.0)))
	var diretor: String = _equipe_local(m, c, "direcao", estreia, 1)[0]
	var elenco := _equipe_local(m, c, "ator", estreia, 4)
	elenco.erase(diretor)
	var elo := 0.0
	for id in elenco: elo += pow(m.fama(id) / 100.0, 2.4)
	var q := clampf(m.pessoa(diretor).talento * 0.44 + m.pessoa(elenco[0]).talento * 0.22 + m.rng.randfn(13.0, 11.0) + c.prestigio * 0.08, 12, 97)
	var r := {"genero": g, "loc": m.sortear(Banco.locacoes).id, "pais": c.pais, "papeis": Nomes.dupla(m, c.pais)}
	var o := {"id": m.novo_id("g"), "casa_id": c.id, "real": false, "meu": false, "est": false, "estudio": c.nome,
		"titulo": Roteiro.titulo(m, r), "ano": ano, "semana": estreia % 52, "semana_abs": estreia, "genero": g, "genero2": "",
		"elenco": elenco, "diretor": diretor, "critica": roundf(q), "ret": retencao(g, q, ano), "n": 20, "bil": 0.0, "semanas_bil": [],
		"pais": c.pais, "lingua": Banco.paises[c.pais].lingua, "dur": int(Banco.generos[g].duracao),
		"elo": elo / elenco.size(), "escala": custo, "custo": custo}
	m.gerados.get_or_add(ano, []).append(o)
	m._obras[o.id] = o
	m._agenda_rivais.clear()
	c.carteira[o.id] = estreia
	c.proxima = m.semana + (59 if c.divida > c.caixa else (34 if c.estrategia == "volume" else 46))
	_registrar(m, c, o, "Anunciou a estreia para " + m.data_curta(estreia))
	m.noticia("mercado", "%s anuncia %s para %s. A antiga produtora volta a disputar salas." % [c.nome, o.titulo, m.data_curta(estreia)], o.id)


## A ficha da companhia é só da simulação. Nunca representa as finanças reais da marca.
static func companhia(m: Mundo, o: Dictionary) -> Dictionary:
	var id: String = o.get("casa_id", o.estudio + "|" + o.pais)
	var casas: Dictionary = m.mercado_vivo.get_or_add("casas", {})
	if not casas.has(id):
		var base := m.indice() * (0.08 + Banco.custo_pais(o.pais))
		var estilo := absi(hash(id)) % 3
		casas[id] = {"nome": o.estudio, "pais": o.pais, "estrategia": ["franquias", "prestígio", "volume"][estilo],
			"caixa": base * [360.0, 95.0, 210.0][estilo], "divida": 0.0, "catalogo": [],
			"carteira": {}, "relacoes": {}, "memoria": {}, "ultimos": []}
	return casas[id]


static func _registrar(m: Mundo, c: Dictionary, o: Dictionary, acao: String) -> void:
	c.ultimos.push_front({"s": m.semana, "id": o.id, "titulo": o.titulo, "acao": acao})
	if c.ultimos.size() > 6: c.ultimos.pop_back()


static func _adiar(m: Mundo, o: Dictionary, semanas: int, motivo: String) -> void:
	var n := mini(51 - int(o.semana), semanas)
	if n <= 0: return
	o.semana_abs += n
	o.semana += n
	o.adiado = motivo
	var c := companhia(m, o)
	c.carteira[o.id] = o.semana_abs
	_registrar(m, c, o, "Estreia adiada por " + motivo)
	m.noticia("mercado", "%s adia %s para %s por %s." % [o.estudio, o.titulo, m.data_txt(o.semana_abs), motivo], o.id)


## Só informações públicas entram na escolha de data. A casa não sabe a
## nota, o acaso, a demanda ou a renda futura dos adversários.
static func _reagir(m: Mundo, o: Dictionary, c: Dictionary, estreias: Array) -> void:
	if o.has("adiado") or o.has("disputa"): return
	for f in estreias:
		if f.genero != o.genero or absi(f.data - o.semana_abs) > 1: continue
		if o.pais not in Bilheteria.praca(m, f) or f.estreia == "limitado" and o.pais != m.estudio.pais: continue
		if o.has("casa_id"):
			c.disputas += 1
			o.disputa = f.id
		var risco := 0.36 if c.estrategia == "franquias" else 0.74
		if m.rng.randf() < risco and (not o.has("casa_id") or o.semana < 51): _adiar(m, o, 3, "disputa de salas com " + f.titulo)
		else:
			o.extras = minf(maxf(c.caixa, 0.0) * 0.08, o.custo * 0.06)
			c.caixa -= o.extras
			if o.has("casa_id"):
				c.investiu += o.extras
				m.noticia("mercado", "%s mantém a estreia de %s na mesma época de %s." % [c.nome, o.titulo, f.titulo], o.id)
			_registrar(m, c, o, "Reforçou a publicidade" if not o.has("casa_id") else "Manteve a data diante de %s · Verba extra de %s" % [f.titulo, m.dinheiro(o.extras)])
		return


## A produção consome capital. Se faltar, a casa tenta vender o projeto,
## senão financia a diferença. A carteira é um índice, sem cópias de obras.
static func _financiar(m: Mundo, o: Dictionary) -> void:
	var c := companhia(m, o)
	var custo: float = o.custo * 1.16
	if o.has("casa_id"): c.investiu += custo
	elif c.caixa < custo and c.divida > custo:
		for compradora in m.mercado_vivo.casas.values():
			if compradora.has("id") or compradora.pais != c.pais or compradora.caixa < custo * 2.0 or compradora.nome == c.nome: continue
			var preco: float = custo * 0.08
			c.caixa += preco
			compradora.caixa -= preco
			c.carteira.erase(o.id)
			_registrar(m, c, o, "Projeto vendido")
			m.noticia("mercado", "%s vende o projeto de %s para %s." % [o.estudio, o.titulo, compradora.nome], o.id)
			o.estudio = compradora.nome
			c = compradora
			c.carteira[o.id] = o.semana_abs
			break
	var credito := maxf(0.0, custo - c.caixa)
	c.divida += credito
	c.caixa += credito - custo
	o.financiado = true
	_registrar(m, c, o, "Produção contratada")
	var memoria: Dictionary = c.memoria.get(o.genero, {})
	if memoria and c.estrategia == "franquias" and (memoria.retorno > 1.05 or memoria.parte > 1) and m.semana - int(memoria.get("s", -99)) >= 26 and m.rng.randf() < 0.65:
		memoria.s = o.semana_abs   # a próxima continuação espera esta passar
		o.parte = memoria.parte + 1
		o.raiz = memoria.raiz
		o.titulo = Franquias.titulo_rival(o.raiz, o.parte, o.genero, o.id)
		o.critica = maxf(5, o.critica - mini(20, (o.parte - 1) * 4))
		_registrar(m, c, o, "Continuação encomendada")
	elif o.pais == m.estudio.pais and o.semana_abs - m.semana > 6 and m.rng.randf() < 0.4:
		for r in m.roteiros:
			if r.genero != o.genero or m.semana - r.criado < 6 or r.preco > c.caixa: continue
			c.caixa -= r.preco
			if o.has("casa_id"):
				c.investiu += r.preco
				o.roteiro_pago = r.preco
			o.titulo = r.titulo
			o.critica = 0.7 * o.critica + 0.3 * r.q
			m.roteiros.erase(r)
			m.noticia("mercado", "%s arremata o roteiro de %s." % [o.estudio, o.titulo], o.id)
			break
	o.ret = retencao(o.genero, o.critica, o.ano)


static func _fechar_semana(m: Mundo, o: Dictionary) -> void:
	var c := companhia(m, o)
	var bruto: float = o.semanas_bil[-1]
	var volta := bruto * 0.43
	var parcela := minf(c.divida, volta * 0.45)
	c.divida -= parcela
	c.caixa += volta - parcela
	if o.has("casa_id"):
		c.bil += bruto
		for sala in o.get("em_sala", {}).values(): c.ingressos += sala.ingressos
		if o.semanas_bil.size() == 1: c.lancados += 1
	if o.semanas_bil.size() < 15 and (o.semanas_bil.size() < 4 or bruto >= maxf(o.semanas_bil[0] * 0.025, 0.005 * m.indice())): return
	o.fechado = true
	o.erase("circuitos")
	o.erase("em_sala")
	c.carteira.erase(o.id)
	c.catalogo.append(o.id)
	var mult: float = (o.bil * 0.43) / maxf(0.001, o.custo * 1.16 + o.get("extras", 0.0) + o.get("roteiro_pago", 0.0))
	if o.has("casa_id"):
		c.prestigio = clampf(c.prestigio + (o.critica - 58.0) * 0.12 + clampf((mult - 1.0) * 3.0, -4.0, 5.0), 1.0, 100.0)
		o.resultado = o.bil * 0.43 - o.custo * 1.16 - o.get("extras", 0.0) - o.get("roteiro_pago", 0.0)
		if mult > 1.3: c.estrategia = "franquias"
		elif mult < 0.7: c.estrategia = "prestígio" if o.critica >= 73 else "volume"
		m.noticia("mercado", "%s encerra a carreira de %s nas salas com %s de bilheteria e resultado de %s." % [c.nome, o.titulo, m.dinheiro(o.bil), m.dinheiro(o.resultado)], o.id)
	c.memoria[o.genero] = {"raiz": o.get("raiz", o.titulo), "parte": o.get("parte", 1), "retorno": mult, "s": o.semana_abs}
	_registrar(m, c, o, "Recuperou %d%% do investimento nas salas" % roundi(mult * 100.0))
	for id in o.elenco.slice(0, 2) + [o.diretor]:
		if not id: continue
		c.relacoes[id] = clampi(c.relacoes.get(id, 0) + (2 if mult > 1.0 else -1), -8, 8)
		var v := m.mexe(id)
		if o.id not in v.filmes: v.filmes.append(o.id)
		if m.novatos.has(id): Trajetoria.publicado(m, id, "rival/" + o.id, o.id, o.titulo, o.critica, o.get("publico_nota", 55), clampf((mult - 1) * 3, -4, 6), 0.75)
		m.soma_fama(id, clampf((o.critica - 60.0) * 0.02 + (mult - 1.0) * 0.6, -1.0, 3.0))


static func _em_disputa(m: Mundo) -> Array:
	var rivais := []
	var antigas: Array = m.mercado_vivo.get("sucessoras", [])
	if m.ano() <= ULTIMO_REAL and not antigas and not m.mercado_vivo.has("rivais"): return rivais
	for id in antigas:
		var c: Dictionary = m.mercado_vivo.casas[id]
		if m.semana >= c.proxima: _pautar(m, c)
	var marcadas := m.meus("pronto").filter(func(f): return f.data > m.semana and f.data <= m.semana + 4)
	marcadas.sort_custom(func(a, b): return a.id < b.id)
	if m.semana % 4 == 0:
		for c in m.mercado_vivo.get("casas", {}).values():
			if c.has("id"):
				var retorno: float = (c.catalogo.size() + c.anterior.size()) * m.indice() * 0.012 * Banco.custo_pais(c.pais)
				c.reprises += retorno
				c.juros += c.divida * 0.006
				c.caixa += retorno
			elif m.ano() > ULTIMO_REAL: c.caixa += c.catalogo.size() * m.indice() * 0.012
			else: continue
			c.divida *= 1.006
	for ano in [m.ano() - 1, m.ano(), m.ano() + 1]:
		if ano < m.ano() and m.semana % 52 > 15 or ano > m.ano() and m.semana % 52 < 39: continue
		for o in m.gerados.get(ano, []):
			if m.ano() <= ULTIMO_REAL and not o.has("casa_id"): continue
			var falta: int = o.semana_abs - m.semana
			if falta > 12 or falta < -14 or o.get("fechado", false): continue
			rivais.append(o)
	rivais.sort_custom(func(a, b): return a.id < b.id)
	var ativos := []
	for o in rivais:
		if not o.get("financiado", false): _financiar(m, o)
		if o.semana_abs - m.semana == 3 and marcadas: _reagir(m, o, companhia(m, o), marcadas)
		if o.semana_abs <= m.semana: ativos.append(o)
	return ativos


# ---------------------------------------------------------------- temporadas inventadas (2027 em diante)

static func por_pais(m: Mundo, lista: Array) -> Dictionary:
	var mapa := {}
	for id in lista:
		if id != "fundador": mapa.get_or_add(m.pessoa(id).pais, []).append(id)
	return mapa


static func gerar_ano(m: Mundo, ano: int) -> void:
	if ano <= ULTIMO_REAL or m.gerados.has(ano): return
	var ests := estudios()
	var v := []
	var usados := {}
	var astros := Elenco.procurar(m, {"cargo": "ator", "fama_min": 22.0, "quantos": 1700})
	var dirs := Elenco.procurar(m, {"cargo": "direcao", "fama_min": 22.0, "quantos": 420})
	# Além dos grandes, cada país com premiação própria e o país do estúdio têm a sua safra.
	var casas := {m.estudio.pais: 1}
	for c in Banco.cerimonias: if c.so != "" and c.so != "US": casas[c.so] = 1
	var candidatos := {"ator": por_pais(m, astros), "direcao": por_pais(m, dirs)}
	var locais := []
	for iso in casas: for k in 13: locais.append(iso)
	for k in 120 + locais.size():
		var e: Array = ests[m.rng.randi() % ests.size()] if k > 60 else ests[int(pow(m.rng.randf(), 1.6) * 14.0)]
		if k >= 120:
			var iso: String = locais[k - 120]
			var dali := ests.filter(func(x): return x[1] == iso)
			e = m.sortear(dali) if dali and m.rng.randf() < 0.6 else ["Produção independente", iso, Banco.GEN]
		var g: String = m.sortear(e[2]) if m.rng.randf() < 0.7 else m.sortear(Banco.GEN)
		var c := companhia(m, {"estudio": e[0], "pais": e[1]})
		var d: String = _pega(m, candidatos.direcao.get(e[1], dirs), usados, e[1], 0.9, [], c.relacoes)
		if d == "": continue
		var el := []
		for j in m.rng.randi_range(5, 9):
			var a := _pega(m, candidatos.ator.get(e[1], astros), usados, e[1], 0.42 + j * 0.12, el + [d], c.relacoes)
			if a != "": el.append(a)
		if el.is_empty(): continue
		var g2 := ""
		if m.rng.randf() < 0.5: g2 = m.sortear(Banco.GEN)
		var r := {"genero": g, "loc": m.sortear(Banco.locacoes).id, "pais": e[1], "papeis": Nomes.dupla(m, e[1])}
		var q := clampf(float(m.pessoa(d).talento) * 0.45 + float(m.pessoa(el[0]).talento) * 0.2 + m.rng.randfn(16.0, 13.0), 18, 97)
		var est := 0.0
		var puxam := el.slice(0, 5)   # só os primeiros nomes levam gente ao cinema
		for a in puxam: est += pow(m.fama(a) / 100.0, 2.4)
		var orc := float(Banco.generos[g].orc) * clampf(exp(m.rng.randfn(-0.25 if k > 60 else 0.2, 0.5)), 0.15, 2.4) * Banco.custo_pais(e[1])
		var sem := m.rng.randi() % 51
		if orc > 95.0: sem = 17 + m.rng.randi() % 15 if m.rng.randf() < 0.6 else 45 + m.rng.randi() % 6
		var o := {"id": m.novo_id("g"), "real": false, "titulo": Roteiro.titulo(m, r), "ano": ano, "semana": sem, "semana_abs": m.semana_abs(ano, sem), "genero": g, "genero2": g2 if g2 != g else "", "elenco": el, "diretor": d,
			"critica": float(int(q)), "bil": 0.0, "semanas_bil": [], "elo": est / puxam.size(), "escala": orc * Banco.indice(ano), "est": false, "pais": e[1], "estudio": e[0], "n": 20, "lingua": Banco.paises[e[1]].lingua, "dur": int(float(Banco.generos[g].duracao) + m.rng.randfn(0, 10)), "custo": orc * Banco.indice(ano), "meu": false}
		o.ret = retencao(g, q, ano)
		c.carteira[o.id] = o.semana_abs
		v.append(o)
	v.sort_custom(func(a, b): return a.escala > b.escala)
	m.gerados[ano] = v
	for o in v: m._obras[o.id] = o


static func _pega(m: Mundo, lista: Array, usados: Dictionary, iso: String, topo: float, fora: Array, relacoes: Dictionary) -> String:
	if not lista: return ""
	var melhor := ""
	for i in 14:
		var id: String = lista[mini(lista.size() - 1, int(pow(m.rng.randf(), 1.5) * lista.size() * clampf(topo, 0.1, 1.0)))]
		if id in fora or id == "fundador" or usados.get(id, 0) >= (3 if relacoes.get(id, 0) >= 2 else 2) or m.olheiros.get("casa", {}).has(id) or m.vivo(id).get("agenda", []).any(func(c): return c.ate > m.semana + 20): continue
		if m.pessoa(id).pais == iso or (iso == "US" and "en" in m.pessoa(id).linguas):
			usados[id] = usados.get(id, 0) + 1
			return id
		if melhor == "": melhor = id
	if melhor != "" and iso == "US": usados[melhor] = usados.get(melhor, 0) + 1
	return melhor if iso == "US" else ""


## [nome, país, gêneros] dos estúdios que tocam as temporadas inventadas.
static func estudios() -> Array:
	return [["Warner Bros.", "US", ["acao", "ficcao", "suspense", "fantasia"]], ["Universal", "US", ["terror", "comedia", "acao", "aventura"]], ["Walt Disney", "US", ["fantasia", "aventura", "musical"]], ["Paramount", "US", ["acao", "comedia", "terror"]],
		["Columbia", "US", ["acao", "comedia", "drama"]], ["20th Century", "US", ["ficcao", "aventura", "drama"]], ["Netflix", "US", ["suspense", "comedia", "romance", "acao"]], ["Metro-Goldwyn-Mayer", "US", ["acao", "romance", "policial"]],
		["Lionsgate", "US", ["acao", "terror", "suspense"]], ["A24", "US", ["drama", "terror", "ficcao"]], ["Focus", "US", ["drama", "romance", "historico"]], ["Blumhouse", "US", ["terror", "suspense"]], ["Searchlight", "US", ["drama", "comedia"]], ["Apple", "US", ["drama", "ficcao", "historico"]],
		["Working Title", "GB", ["romance", "comedia", "historico"]], ["Film4", "GB", ["drama", "suspense"]], ["Gaumont", "FR", ["comedia", "drama", "policial"]], ["Pathé", "FR", ["historico", "comedia", "drama"]], ["StudioCanal", "FR", ["suspense", "acao", "drama"]],
		["Constantin", "DE", ["comedia", "acao", "historico"]], ["Rai Cinema", "IT", ["drama", "comedia"]], ["El Deseo", "ES", ["drama", "comedia"]], ["Toho", "JP", ["fantasia", "ficcao", "drama"]], ["Toei", "JP", ["acao", "fantasia"]], ["Shochiku", "JP", ["drama", "historico"]],
		["CJ ENM", "KR", ["suspense", "policial", "comedia"]], ["Showbox", "KR", ["policial", "historico", "acao"]], ["Lotte", "KR", ["romance", "acao", "comedia"]], ["China Film", "CN", ["historico", "acao", "ficcao"]], ["Bona Film", "CN", ["acao", "policial"]], ["Huayi Brothers", "CN", ["comedia", "drama"]],
		["Yash Raj", "IN", ["musical", "romance", "acao"]], ["Dharma", "IN", ["romance", "drama", "musical"]], ["Red Chillies", "IN", ["acao", "comedia"]], ["Globo Filmes", "BR", ["comedia", "drama", "romance"]], ["Conspiração", "BR", ["policial", "drama", "musical"]], ["O2 Filmes", "BR", ["drama", "policial"]],
		["Videocine", "MX", ["comedia", "terror", "romance"]], ["Patagonik", "AR", ["policial", "drama", "comedia"]], ["Nordisk", "DK", ["drama", "policial"]], ["SF Studios", "SE", ["policial", "drama"]], ["Mosfilm", "RU", ["historico", "drama"]], ["Hopscotch", "AU", ["drama", "comedia"]], ["EbonyLife", "NG", ["comedia", "drama"]]]
