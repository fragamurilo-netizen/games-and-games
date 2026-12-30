class_name Concorrentes
extends RefCounted
## As casas rivais e o pulso do mercado. São estúdios inventados, com chefe, temperamento, cofre e filmes de verdade: disputam
## as mesmas salas, os mesmos roteiros e o mesmo elenco. Tudo aqui sorteia à parte, sem mexer na sorte do resto da partida.
## As fichas ficam em mercado_vivo.casas; a lista e o que é só desta tela, em mercado_vivo.rivais.

const QUANTAS := 6
const TEMPERS := {
	"tubarao": {"nome": "Tubarão", "nome_f": "Tubarão", "desc": "Compra briga por data, por roteiro e por elenco. Vive de continuação.", "generos": ["acao", "aventura", "ficcao", "fantasia"], "escala": 1.15, "ano": 2.6, "nota": -3.0, "briga": 0.8, "estrategia": "franquias"},
	"esteta": {"nome": "Esteta", "nome_f": "Esteta", "desc": "Quer prêmio, não fila. Só faz o filme que ficaria na estante.", "generos": ["drama", "historico", "romance"], "escala": 0.62, "ano": 1.7, "nota": 9.0, "briga": 0.2, "estrategia": "prestígio"},
	"linha": {"nome": "Dono da fábrica", "nome_f": "Dona da fábrica", "desc": "Filme barato, rápido e toda hora. Um em cada cinco paga os outros quatro.", "generos": ["terror", "comedia", "suspense", "policial"], "escala": 0.34, "ano": 4.0, "nota": -6.0, "briga": 0.45, "estrategia": "volume"},
	"garimpo": {"nome": "Caça-talentos", "nome_f": "Caça-talentos", "desc": "Acha gente nova antes de todo mundo e tenta levar a sua.", "generos": ["drama", "comedia", "suspense", "musical"], "escala": 0.5, "ano": 2.3, "nota": 4.0, "briga": 0.5, "estrategia": "prestígio"},
	"heranca": {"nome": "Herdeiro", "nome_f": "Herdeira", "desc": "Cofre antigo, sobrenome na fachada e pavor de perder o lugar.", "generos": ["historico", "aventura", "musical", "romance"], "escala": 1.35, "ano": 1.6, "nota": 1.0, "briga": 0.35, "estrategia": "franquias"},
	"copia": {"nome": "Copiador", "nome_f": "Copiadora", "desc": "Espera alguém acertar e faz igual em metade do tempo.", "generos": ["acao", "comedia", "terror", "romance"], "escala": 0.55, "ano": 3.0, "nota": -5.0, "briga": 0.6, "estrategia": "volume"}}
const FALAS := {
	"venci": ["%s fez o que a gente esperava. O resto do mercado também foi visto, por algumas pessoas.", "Obrigado a quem escolheu %s. A fila respondeu por nós.", "Não comento a concorrência. A bilheteria de %s já comentou."],
	"perdi": ["Parabéns a quem ganhou esta. %s ainda tem carreira longa.", "%s merecia mais sala. A próxima data eu escolho melhor.", "Perder uma semana ensina. Perder duas, não pretendo."],
	"acerto": ["Disseram que %s era arriscado. Era mesmo.", "%s pagou o ano. Agora dá para errar um pouco.", "Sala cheia para %s. Hoje ninguém volta cedo para casa."],
	"tombo": ["%s não encontrou o público. A culpa é minha e o próximo já está rodando.", "Fizemos %s com carinho. Carinho não vende ingresso.", "Próximo assunto."],
	"cutuca": ["Fui ver %s. O ar-condicionado estava ótimo.", "%s? Achei corajoso lançar.", "Quando %s sair de cartaz, a sala volta a ser nossa."]}


static func dados(m: Mundo) -> Dictionary:
	return m.mercado_vivo.get("rivais", {})


static func casas(m: Mundo) -> Array:
	var todas: Dictionary = m.mercado_vivo.get("casas", {})
	return dados(m).get("casas", []).map(func(id): return todas[id])


static func casa(m: Mundo, id: String) -> Dictionary:
	return m.mercado_vivo.get("casas", {}).get(id, {})


static func chefe(m: Mundo, id: String) -> Dictionary:
	for c in m.mercado_vivo.get("casas", {}).values():
		if c.has("chefe") and c.chefe.id == id: return c.chefe
	return {}


static func temper(c: Dictionary) -> Dictionary:
	return TEMPERS[c.temper]


static func temper_txt(c: Dictionary) -> String:
	return temper(c).nome_f if c.chefe.sexo == "F" else temper(c).nome


## Sorteio próprio: a sorte da partida volta ao ponto em que estava.
static func _a_parte(m: Mundo, sal: Variant, fn: Callable) -> Variant:
	var semente := m.rng.seed
	var estado := m.rng.state
	m.rng.seed = hash([dados(m).get("semente", 0), m.semana, sal])
	var r: Variant = fn.call()
	m.rng.seed = semente
	m.rng.state = estado
	return r


# ---------------------------------------------------------------- nascer

static func comecar(m: Mundo) -> void:
	if not dados(m).is_empty(): return
	m.mercado_vivo.rivais = {"semente": hash([m.estudio.nome, m.ano0, m.rng.seed]), "casas": [], "conta": 0, "prox": m.semana + 9, "duelos": [], "placar": [], "lider": "", "lider_ano": "", "vistos": {}}
	_a_parte(m, "nascer", func():
		var ts := TEMPERS.keys()
		_mistura(m, ts)
		var fora := ["US", "GB", "FR", "IT", "JP", "IN"] if m.ano0 < 1980 else ["US", "GB", "FR", "KR", "IN", "JP", "BR", "MX", "ES"]
		fora.erase(m.estudio.pais)
		_mistura(m, fora)
		for i in QUANTAS:
			var iso: String = m.estudio.pais if i < 4 else fora[i % fora.size()]
			var c := _fundar(m, ts[i], iso, m.ano0 - m.rng.randi_range(2, clampi(m.ano0 - 1908, 4, 46)))
			# Já existem quando a partida começa: há um filme quase pronto e outro no papel.
			_pautar(m, c, m.rng.randi_range(4, 17))
			_pautar(m, c, m.rng.randi_range(22, 46)))


static func _mistura(m: Mundo, v: Array) -> void:
	for i in range(v.size() - 1, 0, -1):
		var j := m.rng.randi() % (i + 1)
		var t: Variant = v[i]
		v[i] = v[j]
		v[j] = t


static func _fundar(m: Mundo, t: String, iso: String, ano: int) -> Dictionary:
	var d := dados(m)
	d.conta += 1
	var id := "rival_%d" % d.conta
	var T: Dictionary = TEMPERS[t]
	var nome := ""
	var usados: Array = m.mercado_vivo.get("casas", {}).values().map(func(c): return c.nome) + [m.estudio.nome]
	for k in 30:
		nome = Nomes.estudio(m.rng, iso)
		if not usados.any(func(u): return _parecem(u, nome)): break
	var marca := {}
	Sorteio.negocio(m.rng, marca)
	# O desenho da marca sai do nome. Os três dados jogados fora mantêm cada semente contando a mesma história de antes.
	for i in 3: m.rng.randi()
	var forte: float = m.rng.randf_range(0.7, 1.35)
	var base: float = m.indice() * (0.08 + Banco.custo_pais(iso)) * lerpf(110.0, 230.0, clampf(T.escala, 0.0, 1.0)) * forte
	var c := {"id": id, "nome": nome, "pais": iso, "temper": t, "estrategia": T.estrategia, "caixa": base, "divida": 0.0, "inicial": base,
		"catalogo": [], "carteira": {}, "relacoes": {}, "memoria": {}, "ultimos": [], "anterior": [], "series": [], "fundado": ano,
		"marca": Marca.de_nome(nome).merged({"pais": iso, "lema": marca.lema, "desde": ano}, true),
		"prestigio": clampf(m.rng.randfn(46.0 + T.nota * 2.0, 9.0), 14.0, 86.0), "proxima": m.semana + m.rng.randi_range(8, 24), "renda_anterior": 0.0,
		"bil": 0.0, "ingressos": 0.0, "investiu": 0.0, "reprises": 0.0, "juros": 0.0, "lancados": 0, "disputas": 0,
		"rixa": m.rng.randf_range(12.0, 34.0) + float(T.briga) * 14.0, "respeito": clampf(m.estudio.prestigio * 0.7 + m.rng.randf_range(0.0, 20.0), 5.0, 70.0), "eu": 0, "eles": 0, "falou": -99, "historia": []}
	c.chefe = _novo_chefe(m, c)
	m.mercado_vivo.get_or_add("casas", {})[id] = c
	d.casas.append(id)
	return c


## Partida antiga guardou só um símbolo entre quatro: a marca inteira nasce do nome, com as cores que a casa já tinha.
static func marca_de(c: Dictionary) -> Dictionary:
	if c.marca.has("letra"): return c.marca
	return Marca.de_nome(c.nome, c.marca).merged({"pais": c.pais, "lema": c.marca.get("lema", ""), "desde": c.get("fundado", 0)}, true)


## Duas casas com a mesma palavra forte no nome confundem quem joga.
static func _parecem(a: String, b: String) -> bool:
	var x := Banco.simples(a).split(" ")
	for p in Banco.simples(b).split(" "):
		if p.length() > 3 and p in x and p not in ["filmes", "films", "film", "casa", "studio", "studios", "estudio", "estudios", "pictures", "cinema", "cine", "producoes", "produtora", "productions", "entertainment", "company"]: return true
	return a == b


static func _novo_chefe(m: Mundo, c: Dictionary) -> Dictionary:
	var d := dados(m)
	d.conta += 1
	var p := m.novo_talento("roteiro", c.pais, "F" if m.rng.randf() < (0.18 if m.ano() < 1970 else 0.48) else "M", m.rng.randi_range(36, 64))
	p.id = "chefe_%d" % d.conta
	var familias: Array = m.mercado_vivo.get("casas", {}).values().filter(func(k): return k.has("chefe")).map(func(k): return Nomes.sobrenome(k.chefe.nome, k.pais))
	for k in 12:
		if Nomes.sobrenome(p.nome, c.pais) not in familias: break
		p.nome = Nomes.pessoa(m.rng, c.pais, p.sexo, p.nasc)
	var formal: Array = (["executiva", "blazer", "blazer"] if m.ano() >= 1960 else ["vestido", "blazer"] if m.ano() >= 1932 else ["vestido"]) if p.sexo == "F" else ["terno", "terno_cinza", "terno_risca", "colete" if m.ano() < 1970 else "blazer"]
	p.roupa = m.sortear(formal)
	p.cargo = "Comanda " + c.nome
	p.bio = "Personagem do jogo. Comanda %s." % c.nome
	return p


## Filme novo da casa: gênero do temperamento e do que já rendeu, gente livre na agenda, verba que cabe no cofre.
static func _pautar(m: Mundo, c: Dictionary, em := 0) -> Dictionary:
	var T := temper(c)
	var estreia := m.semana + (em if em > 0 else m.rng.randi_range(36, 45))
	var ano := m.ano0 + estreia / 52
	var g := ""
	var melhor := -9.0
	for x in Banco.GEN:
		var v: float = m.rng.randf() + 0.35 * m.demanda[x] + (0.75 if x in T.generos else 0.0) + 0.3 * clampf(c.memoria.get(x, {}).get("retorno", 0.6), 0.0, 1.6)
		if c.temper == "copia" and dados(m).get("moda", "") == x: v += 1.1
		if v > melhor:
			melhor = v
			g = x
	var orc: float = float(Banco.generos[g].orc) * Banco.indice(ano) * Banco.custo_pais(c.pais)
	var custo: float = clampf(orc * float(T.escala) * m.rng.randf_range(0.7, 1.35), orc * 0.05, maxf(orc * 0.08, maxf(0.0, c.caixa - c.divida * 0.5) * 0.34))
	var diretor: String = Rivais._equipe_local(m, c, "direcao", estreia, 1)[0]
	var elenco := Rivais._equipe_local(m, c, "ator", estreia, m.rng.randi_range(5, 8))
	elenco.erase(diretor)
	var elo := 0.0
	for id in elenco.slice(0, 5): elo += pow(m.fama(id) / 100.0, 2.4)
	var q := clampf(m.pessoa(diretor).talento * 0.44 + m.pessoa(elenco[0]).talento * 0.2 + m.rng.randfn(14.0, 11.5) + float(T.nota) + c.prestigio * 0.06, 10, 97)
	var r := {"genero": g, "loc": m.sortear(Banco.locacoes).id, "pais": c.pais, "papeis": Nomes.dupla(m, c.pais)}
	dados(m).conta += 1
	var o := {"id": "rf_%d" % dados(m).conta, "casa_id": c.id, "real": false, "meu": false, "est": false, "estudio": c.nome,
		"titulo": Roteiro.titulo(m, r), "ano": ano, "semana": estreia % 52, "semana_abs": estreia, "genero": g, "genero2": "",
		"elenco": elenco, "diretor": diretor, "critica": roundf(q), "ret": Rivais.retencao(g, q, ano), "n": 20, "bil": 0.0, "semanas_bil": [],
		"pais": c.pais, "lingua": Banco.paises[c.pais].lingua, "dur": int(Banco.generos[g].duracao), "elo": elo / maxi(1, mini(5, elenco.size())), "escala": custo, "custo": custo,
		"sorte": clampf(exp(m.rng.randfn(-0.62, 0.72)), 0.08, 2.6)}
	m.gerados.get_or_add(ano, []).append(o)
	m._obras[o.id] = o
	m._agenda_rivais.clear()
	c.carteira[o.id] = estreia
	c.proxima = m.semana + int(52.0 / float(T.ano) * m.rng.randf_range(0.8, 1.25) * (1.7 if c.divida > c.caixa else 1.0))
	Rivais._registrar(m, c, o, "Anunciou a estreia para " + m.data_curta(estreia))
	return o


# ---------------------------------------------------------------- ler

static func filmes(m: Mundo, c: Dictionary) -> Array:
	var v := []
	for id in c.catalogo + c.carteira.keys():
		var o := m.obra(id)
		if not o.is_empty(): v.append(o)
	v.sort_custom(func(a, b): return a.semana_abs > b.semana_abs)
	return v


## O jeito de quem comanda a sua casa pesa em quanto a rixa cresce.
static func _esquenta(m: Mundo, c: Dictionary, v: float) -> void:
	c.rixa = minf(100.0, c.rixa + v * (1.0 + Vivencia.efeito(m, "rixa")))


static func laco(c: Dictionary) -> String:
	if c.rixa >= 72.0: return "Inimizade declarada"
	if c.rixa >= 48.0: return "Rivalidade forte"
	if c.respeito >= 58.0 and c.rixa < 26.0: return "Casa amiga"
	if c.rixa >= 30.0: return "Concorrência acirrada"
	return "Convivência cordial"


static func cor_laco(c: Dictionary) -> Color:
	return Ui.RUIM if c.rixa >= 48.0 else (Ui.BOM if c.respeito >= 58.0 and c.rixa < 26.0 else Ui.MEDIO)


## Em que pé está um filme rival, pela distância até a estreia.
static func etapa(m: Mundo, o: Dictionary) -> String:
	var falta: int = o.semana_abs - m.semana
	if falta > 30: return "No papel"
	if falta > 18: return "Filmando"
	if falta > 0: return "Estreia em " + Mundo.semanas_txt(falta)
	return "Saiu de cartaz" if o.get("fechado", false) else "Em cartaz"


## Quem mais vendeu ingresso nas últimas 52 semanas, contando casas reais, rivais e a sua.
static func ranking(m: Mundo, quantos := 10) -> Array:
	var de := m.semana - 52
	var soma := {}
	for ano in [m.ano() - 1, m.ano()]:
		for o in Rivais.calendario(m, ano):
			if o.semana_abs > m.semana or o.semana_abs < de - 26 or o.estudio in ["", "Produção independente"]: continue
			var v := Rivais.acumulado(m, o, m.semana) - Rivais.acumulado(m, o, de)
			if v <= 0.0: continue
			var k: String = o.get("casa_id", o.estudio)
			var x: Dictionary = soma.get_or_add(k, {"id": o.get("casa_id", ""), "nome": o.estudio, "pais": o.pais, "v": 0.0, "n": 0, "meu": false, "obra": o, "top": 0.0})
			x.v += v
			x.n += 1
			if v > x.top:
				x.top = v
				x.obra = o
	var meu := {"id": "", "nome": m.estudio.nome, "pais": m.estudio.pais, "v": 0.0, "n": 0, "meu": true, "obra": {}, "top": 0.0}
	for f in m.lancados():
		var o := m.obra(f.id)
		var v := Rivais.acumulado(m, o, m.semana) - Rivais.acumulado(m, o, de)
		if v <= 0.0: continue
		meu.v += v
		meu.n += 1
		if v > meu.top:
			meu.top = v
			meu.obra = o
	var r := soma.values()
	r.append(meu)
	r.sort_custom(func(a, b): return a.v > b.v)
	for i in r.size(): r[i].lugar = i + 1
	var corte := r.slice(0, quantos)
	if meu not in corte: corte.append(meu)
	return corte


## Estreias que vêm aí, minhas e de todos, em ordem de data.
static func agenda(m: Mundo, semanas := 26) -> Array:
	var v := []
	for ano in [m.ano(), m.ano() + 1]:
		for o in Rivais.calendario(m, ano):
			if o.semana_abs > m.semana and o.semana_abs <= m.semana + semanas: v.append(o)
	for f in m.meus("pronto"): if int(f.data) > m.semana: v.append(m.obra(f.id))
	v.sort_custom(func(a, b): return a.semana_abs < b.semana_abs)
	return v


# ---------------------------------------------------------------- a semana

static func semana(m: Mundo) -> void:
	comecar(m)
	_a_parte(m, "semana", func(): _semana(m))


static func _semana(m: Mundo) -> void:
	var d := dados(m)
	for c in casas(m):
		if m.semana >= c.proxima and c.carteira.size() < 6:
			var o := _pautar(m, c)
			m.noticia("mercado", "%s prepara %s, %s com direção de %s." % [c.nome, o.titulo, Banco.genero(o.genero).to_lower(), m.pessoa(o.diretor).nome], o.id)
		c.rixa = lerpf(c.rixa, 14.0 + float(temper(c).briga) * 22.0, 0.006)
		_passos(m, c)
	_duelos(m)
	_contratos(m)
	_pulso(m)
	if m.semana % 13 == 7: _saude(m)
	if m.semana % 52 == 1 and m.semana > 40: _balanco(m)
	if m.semana >= int(d.prox) and m.pendencias.is_empty():
		d.prox = m.semana + (m.rng.randi_range(7, 14) if _lance(m) else 3)


## Cada filme rival vai deixando notícia pelo caminho: filmagem, primeira imagem, estreia, fecho.
static func _passos(m: Mundo, c: Dictionary) -> void:
	for id in c.carteira.keys():
		var o := m.obra(id)
		if o.is_empty(): continue
		match int(o.semana_abs) - m.semana:
			30: m.noticia("producao", "%s começa a filmar %s%s." % [c.nome, o.titulo, ", com " + m.pessoa(o.elenco[0]).nome if o.elenco else ""], o.id, o.elenco[0] if o.elenco else "")
			9: m.noticia("mercado", "%s mostra o primeiro trailer de %s." % [c.nome, o.titulo], o.id)
			7: _ataque(m, c, o)
		if o.semana_abs == m.semana - 2 and not o.get("falou", false) and o.semanas_bil.size() >= 2:
			o.falou = true
			var volta: float = o.bil * 0.43 / maxf(0.001, o.custo * 1.16)
			if volta > 0.75: _posta(m, c, "acerto", o.titulo, o.id, true)
			elif volta < 0.12: _posta(m, c, "tombo", o.titulo, o.id, false)


## Casa que compra briga puxa a própria estreia para cima da sua.
static func _ataque(m: Mundo, c: Dictionary, o: Dictionary) -> void:
	if o.has("disputa") or o.has("adiado") or m.rng.randf() > float(temper(c).briga) * (0.25 + c.rixa / 110.0): return
	for f in m.meus("pronto"):
		if f.data < m.semana + 3 or f.data > m.semana + 13 or f.data == o.semana_abs or (f.genero != o.genero and c.rixa < 50.0): continue
		if m.ano0 + int(f.data) / 52 != o.ano: continue
		o.semana_abs = int(f.data)
		o.semana = o.semana_abs % 52
		o.disputa = f.id
		c.carteira[o.id] = o.semana_abs
		c.disputas += 1
		_esquenta(m, c, 9.0)
		_marca_duelo(m, c, o, f, "data", 0.0)
		Rivais._registrar(m, c, o, "Mudou para a mesma data de " + f.titulo)
		m.noticia("mercado", "%s muda %s para %s, a mesma semana de %s." % [c.nome, o.titulo, m.data_txt(o.semana_abs), f.titulo], o.id)
		return


static func _marca_duelo(m: Mundo, c: Dictionary, o: Dictionary, f: Dictionary, tipo: String, valor: float) -> void:
	if dados(m).duelos.any(func(x): return x.o == o.id and x.f == f.id): return
	dados(m).duelos.append({"casa": c.id, "o": o.id, "f": f.id, "tipo": tipo, "valor": valor, "s": m.semana})


## Confere quem vendeu mais, seis semanas depois que os dois já estão nas salas.
static func _duelos(m: Mundo) -> void:
	var d := dados(m)
	for c in casas(m):   # disputa de data que o próprio calendário criou
		for id in c.carteira:
			var o := m.obra(id)
			if o.has("disputa") and not o.has("duelo") and m.filmes.has(o.disputa):
				o.duelo = true
				_marca_duelo(m, c, o, m.filmes[o.disputa], "data", 0.0)
	var ficam := []
	for x in d.duelos:
		var c := casa(m, x.casa)
		var o := m.obra(x.o)
		if not m.filmes.has(x.f) or o.is_empty() or m.semana - int(x.s) > 90: continue
		var f: Dictionary = m.filmes[x.f]
		if f.fase == "cancelado": continue
		if f.lancado < 0 or m.semana < maxi(int(o.semana_abs), int(f.lancado)) + 6:
			ficam.append(x)
			continue
		var ganhei: bool = f.bilheteria >= o.bil
		var r := {"s": m.semana, "casa": c.id, "nome": c.nome, "f": f.id, "o": o.id, "meu": f.bilheteria, "deles": o.bil, "ganhei": ganhei, "tipo": x.tipo, "valor": x.valor}
		d.placar.push_front(r)
		if d.placar.size() > 40: d.placar.resize(40)
		c["eu" if ganhei else "eles"] += 1
		c.respeito = clampf(c.respeito + (7.0 if ganhei else -3.0), 0.0, 100.0)
		if ganhei: _esquenta(m, c, 5.0)
		else: c.rixa = maxf(0.0, c.rixa - 2.0)
		m.estudio.prestigio = clampf(m.estudio.prestigio + (1.2 if ganhei else -0.6), 1.0, 100.0)
		if x.valor > 0.0:
			if ganhei: m.receber(x.valor)
			else: m.pagar(x.valor)
			c.caixa += -x.valor if ganhei else x.valor
		m.noticia("mercado", ("%s vence %s na disputa de público: %s contra %s." % [f.titulo, o.titulo, m.dinheiro(f.bilheteria), m.dinheiro(o.bil)]) if ganhei else ("%s passa %s na disputa de público: %s contra %s." % [o.titulo, f.titulo, m.dinheiro(o.bil), m.dinheiro(f.bilheteria)]), f.id)
		_posta(m, c, "perdi" if ganhei else "venci", o.titulo, o.id, not ganhei)
	d.duelos = ficam


## Filmar com quem costuma filmar na casa vizinha não passa despercebido.
static func _contratos(m: Mundo) -> void:
	var vistos: Dictionary = dados(m).vistos
	for f in m.meus("pre"):
		if vistos.has(f.id): continue
		vistos[f.id] = m.semana
		for c in casas(m):
			for id in Producao.gente(f):
				if c.relacoes.get(id, 0) < 2 or id == Fundador.ID: continue
				_esquenta(m, c, 7.0)
				_anota(m, c, "%s, da turma da casa, foi filmar %s com você." % [m.pessoa(id).nome, f.titulo])
				m.noticia("elenco", "%s, presença frequente em %s, filma agora com %s." % [m.pessoa(id).nome, c.nome, m.estudio.nome], f.id, id)
				break


static func _anota(m: Mundo, c: Dictionary, txt: String) -> void:
	c.historia.push_front([m.semana, txt])
	if c.historia.size() > 14: c.historia.resize(14)


## Fala pública de quem comanda a casa. É sempre personagem inventado, e fala só de filmes desta partida.
static func _posta(m: Mundo, c: Dictionary, k: String, titulo: String, obra: String, bom: bool) -> void:
	if m.semana - int(c.falou) < 5: return
	c.falou = m.semana
	var t: String = m.sortear(FALAS[k])
	var txt: String = t % titulo if t.contains("%s") else t
	var conta: String = ("@" + Banco.simples(c.chefe.nome).replace(" ", "")) if Critica.era(m.ano()).id == "rede" else "%s, de %s" % [c.chefe.nome, c.nome]
	var n := int(m.rng.randf_range(300, 5200) * (0.4 + c.prestigio / 60.0))
	m.postar(conta, txt, obra, n, n / 9, "bom" if bom else "medio")
	c.fala = {"s": m.semana, "txt": txt}


# ---------------------------------------------------------------- o pulso do mercado inteiro

## Primeiro lugar que troca de dono, filme do ano, gênero que esquenta. Vale para qualquer época, com filmes reais e inventados.
static func _pulso(m: Mundo) -> void:
	var d := dados(m)
	var p := Rivais.parada(m, m.semana, 2)
	if p:
		var o: Dictionary = p[0].obra
		if d.lider != o.id:
			var antes := m.obra(d.lider) if d.lider else {}
			var caiu: bool = not antes.is_empty() and p.size() > 1 and p[1].obra.id == antes.id
			m.noticia("estreia" if o.meu else "mercado", "%s assume o primeiro lugar nas salas com %s na semana%s." % [o.titulo, m.dinheiro(p[0].renda), " e desbanca " + antes.titulo if caiu else ""], o.id)
			d.lider = o.id
			d.lider_desde = m.semana
		elif (m.semana - int(d.get("lider_desde", m.semana))) in [4, 8, 12, 20]:
			m.noticia("mercado", "%s completa %d semanas seguidas em primeiro lugar." % [o.titulo, m.semana - int(d.lider_desde) + 1], o.id)
	if m.semana % 52 > 8 and m.semana % 2 == 0:
		var t := Rivais.maiores(m, m.ano(), m.ano(), 1)
		if t and t[0].id != d.lider_ano:
			if d.lider_ano: m.noticia("mercado", "%s passa a ser o filme mais visto de %d, com %s." % [t[0].titulo, m.ano(), m.dinheiro(t[0].bil)], t[0].id)
			d.lider_ano = t[0].id
	if m.semana % 52 == 0: d.lider_ano = ""
	if m.semana % 17 == 5:
		var gs := Banco.GEN.duplicate()
		var antes: Dictionary = d.get("gosto", {})
		gs.sort_custom(func(a, b): return m.demanda[a] - antes.get(a, m.demanda[a]) > m.demanda[b] - antes.get(b, m.demanda[b]))
		d.gosto = m.demanda.duplicate()
		d.moda = gs[0]
		if antes: m.noticia("mercado", "O público pede mais %s e menos %s. As casas refazem as contas." % [Banco.genero(gs[0]).to_lower(), Banco.genero(gs[-1]).to_lower()])


## Balanço do ano: quem vendeu mais, e em que lugar ficou a sua casa.
static func _balanco(m: Mundo) -> void:
	var r := ranking(m, 40)
	if r.is_empty() or r[0].v <= 0.0: return
	var meu: Dictionary = r.filter(func(x): return x.meu)[0]
	var a := m.ano() - 1
	dados(m).get_or_add("anos", {})[a] = {"primeiro": r[0].nome, "lugar": meu.lugar if meu.v > 0.0 else 0, "v": meu.v}
	m.noticia("mercado", "%s foi a casa que mais vendeu ingresso em %d.%s" % [r[0].nome, a, " %s ficou em %dº lugar." % [m.estudio.nome, meu.lugar] if meu.v > 0.0 and not r[0].meu else ""])
	for c in casas(m):
		if m.rng.randf() < 0.07 and m.ano() - int(c.get("chefe_desde", m.ano0 - 6)) >= 5:
			var sai: String = c.chefe.nome
			c.chefe = _novo_chefe(m, c)
			c.chefe_desde = m.ano()
			var ts := TEMPERS.keys()
			ts.erase(c.temper)
			c.temper = m.sortear(ts)
			c.estrategia = temper(c).estrategia
			c.rixa = lerpf(c.rixa, 25.0, 0.6)
			_anota(m, c, "%s assume no lugar de %s." % [c.chefe.nome, sai])
			m.noticia("mercado", "%s troca de comando: sai %s, entra %s. O rumo da casa muda." % [c.nome, sai, c.chefe.nome])


## Casa afundada em dívida fecha. O acervo vai a leilão e uma casa nova abre no lugar.
static func _saude(m: Mundo) -> void:
	for c in casas(m):
		if c.lancados < 3 or c.divida < c.inicial * 0.75 or c.caixa > c.divida * 0.35: continue
		if not m.pendencias.is_empty(): return
		var preco: float = maxf(0.4 * m.indice() * Banco.custo_pais(c.pais), c.bil * 0.05)
		m.noticia("mercado", "%s não consegue pagar as dívidas e põe o acervo à venda." % c.nome)
		_mesa(m, c, "leilao", "%s vai fechar" % c.nome, "A casa de %s não aguentou as dívidas. São %d filmes, com reprise e licença rendendo por quatro anos." % [c.chefe.nome, c.catalogo.size()], [
			{"t": "Comprar o acervo", "det": m.dinheiro(preco), "custo": preco, "k": "compra"}, {"t": "Deixar para os outros", "det": "Outra casa rival compra", "custo": 0.0, "k": "nao"}])
		return


static func _fecha(m: Mundo, c: Dictionary, comprei: bool) -> void:
	var d := dados(m)
	d.casas.erase(c.id)
	c.fechou = m.semana
	if not comprei and d.casas:
		var outra := casa(m, m.sortear(d.casas))
		outra.catalogo.append_array(c.catalogo)
		m.noticia("mercado", "%s compra o acervo de %s." % [outra.nome, c.nome])
	for id in c.carteira.keys():   # o que ainda não estreou é cancelado
		var o := m.obra(id)
		if not o.is_empty() and o.semana_abs > m.semana:
			m.gerados[o.ano].erase(o)
			m._obras.erase(id)
			c.carteira.erase(id)
	m._agenda_rivais.clear()
	var ts := TEMPERS.keys().filter(func(t): return not casas(m).any(func(x): return x.temper == t))
	var nova := _fundar(m, m.sortear(ts if ts else TEMPERS.keys()), c.pais, m.ano())
	_pautar(m, nova, m.rng.randi_range(34, 45))
	m.noticia("mercado", "%s abre as portas. %s comanda a nova casa." % [nova.nome, nova.chefe.nome])


# ---------------------------------------------------------------- lances: quando o rival vem até você

static func _mesa(m: Mundo, c: Dictionary, sub: String, titulo: String, texto: String, opcoes: Array, ctx := {}) -> void:
	for o in opcoes: o.merge({"r": ""})
	m.pendencias.append({"tipo": "rival", "sub": sub, "casa": c.id, "titulo": titulo, "texto": texto, "opcoes": opcoes, "ctx": ctx, "filme": ctx.get("f", "")})


static func _lance(m: Mundo) -> bool:
	var cs := casas(m).filter(func(c): return c.pais == m.estudio.pais or m.rng.randf() < 0.4)
	_mistura(m, cs)
	var tipos := ["assedio", "roteiro", "parceria", "aposta", "cutucada", "data"]
	_mistura(m, tipos)
	for t in tipos:
		if t == dados(m).get("ultimo", ""): continue
		for c in cs:
			if _tenta(m, t, c):
				dados(m).ultimo = t
				return true
	return false


static func _tenta(m: Mundo, t: String, c: Dictionary) -> bool:
	match t:
		"assedio":   # tenta levar um nome já apalavrado
			if c.temper not in ["tubarao", "garimpo", "heranca"] and c.rixa < 45.0: return false
			for f in m.meus("desenvolvimento"):
				for i in f.papeis.size():
					var p: Dictionary = f.papeis[i]
					if p.ator in ["", Fundador.ID] or p.get("cache", 0.0) <= 0.0 or m.olheiros.get("casa", {}).has(p.ator) or m.fama(p.ator) < 35.0: continue
					var mais: float = p.cache * 0.22
					var chance := conversa(m, p.ator)
					var q := m.pessoa(p.ator)
					_mesa(m, c, t, "%s quer %s" % [c.nome, q.nome], "%s ofereceu mais dinheiro por outro filme, na mesma época de %s. O papel ainda não foi filmado." % [c.chefe.nome, f.titulo], [
						{"t": "Cobrir a oferta", "det": "Mais %s de cachê" % m.dinheiro(mais), "custo": mais, "k": "cobre"},
						{"t": "Conversar sobre o papel", "det": "%d%% de chance de ficar" % roundi(chance * 100.0), "custo": 0.0, "k": "conversa"},
						{"t": "Deixar ir", "det": "O papel fica vago", "custo": 0.0, "k": "nao"}], {"f": f.id, "p": i, "quem": p.ator, "mais": mais})
					return true
		"roteiro":
			var rs := m.roteiros.filter(func(r): return r.genero in temper(c).generos and not r.has("da_casa") and r.preco < c.caixa * 0.2)
			rs.sort_custom(func(a, b): return a.q > b.q)
			if rs.is_empty(): return false
			var r: Dictionary = rs[0]
			var preco: float = r.preco * 1.25
			if preco > m.estudio.caixa * 0.4: return false
			_mesa(m, c, t, "%s quer \"%s\"" % [c.nome, r.titulo], "Roteiro à venda, gênero %s. %s fez uma oferta e o prazo acaba hoje. %s" % [Banco.genero(r.genero).to_lower(), c.chefe.nome, r.premissa], [
				{"t": "Cobrir e comprar", "det": m.dinheiro(preco), "custo": preco, "k": "compra"}, {"t": "Deixar ir", "det": "Vira filme de %s" % c.nome, "custo": 0.0, "k": "nao"}], {"r": r.id})
			return true
		"parceria":
			if c.rixa > 38.0 or c.respeito < 34.0: return false
			for f in m.meus("desenvolvimento"):
				if f.socio.nome != "" or c.caixa < f.orcamento * 0.8: continue
				_mesa(m, c, t, "Proposta de sociedade", "%s leu %s e quer entrar: paga 35%% de tudo e fica com 34%% do que voltar." % [c.chefe.nome, f.titulo], [
					{"t": "Aceitar a sociedade", "det": "Você paga 65%", "custo": 0.0, "k": "sim"}, {"t": "Agradecer e seguir sem sócio", "det": "Todo o risco é seu", "custo": 0.0, "k": "nao"}], {"f": f.id})
				return true
		"aposta":
			var par := _par(m, c)
			if par.is_empty(): return false
			var v := valor_aposta(m)
			_mesa(m, c, t, "Uma aposta", "%s propõe em público: quem vender mais ingresso, %s ou %s, leva %s do outro. A conta fecha seis semanas depois das estreias." % [c.chefe.nome, par[1].titulo, par[0].titulo, m.dinheiro(v)], [
				{"t": "Topar", "det": "Vale %s e prestígio" % m.dinheiro(v), "custo": 0.0, "k": "sim"}, {"t": "Recusar com elegância", "det": "Nada muda", "custo": 0.0, "k": "nao"}], {"f": par[0].id, "o": par[1].id, "v": v})
			return true
		"cutucada":
			if c.rixa < 34.0: return false
			for f in m.meus("cartaz"):
				var fala: String = String(m.sortear(FALAS.cutuca)) % f.titulo
				_mesa(m, c, t, "%s falou de você" % c.chefe.nome, "Perguntaram sobre %s numa entrevista. A resposta: \"%s\"" % [f.titulo, fala], [
					{"t": "Responder com graça", "det": "Mais assunto e mais rivalidade", "custo": 0.0, "k": "graca"}, {"t": "Elogiar o trabalho de lá", "det": "Prestígio e menos rivalidade", "custo": 0.0, "k": "elogio"},
					{"t": "Não comentar", "det": "O assunto morre", "custo": 0.0, "k": "nao"}], {"f": f.id})
				return true
		"data":
			for f in m.meus("pronto"):
				if f.data < m.semana + 4 or f.data > m.semana + 20 or f.data % 52 > 47: continue
				for id in c.carteira:
					var o := m.obra(id)
					if o.is_empty() or absi(int(o.semana_abs) - int(f.data)) > 1 or c.caixa < 4.0 * m.indice() * Banco.custo_pais(c.pais): continue
					var v: float = minf(c.caixa * 0.03, maxf(0.05 * m.indice(), Producao.custo_total(f) * 0.05))
					_mesa(m, c, t, "Duas estreias, um fim de semana", "%s e %s chegam às salas juntos. %s paga para você ceder a data e sair três semanas depois." % [f.titulo, o.titulo, c.chefe.nome], [
						{"t": "Ceder a data", "det": "Recebe %s" % m.dinheiro(v), "custo": 0.0, "k": "sim"}, {"t": "Manter a data", "det": "Vira disputa de público", "custo": 0.0, "k": "nao"}], {"f": f.id, "o": o.id, "v": v})
					return true
	return false


## Um filme meu e um da casa que cheguem às salas com até dez semanas de distância.
static func _par(m: Mundo, c: Dictionary) -> Array:
	for f in m.meus("pronto"):
		if f.data <= m.semana: continue
		for id in c.carteira:
			var o := m.obra(id)
			if not o.is_empty() and o.semana_abs > m.semana and absi(int(o.semana_abs) - int(f.data)) <= 10 and not dados(m).duelos.any(func(x): return x.f == f.id): return [f, o]
	return []


static func valor_aposta(m: Mundo) -> float:
	return maxf(0.05 * m.indice(), m.estudio.caixa * 0.04)


static func conversa(m: Mundo, id: String) -> float:
	return clampf(0.42 + float(m.vivo(id).get("rel", 0.0)) / 90.0 + (m.estudio.prestigio - 40.0) / 220.0, 0.12, 0.92)


static func decidir(m: Mundo, p: Dictionary, op: Dictionary) -> String:
	return _a_parte(m, ["decide", p.sub], func(): return _decidir(m, p, op))


static func _decidir(m: Mundo, p: Dictionary, op: Dictionary) -> String:
	var c := casa(m, p.casa)
	var x: Dictionary = p.ctx
	var f: Dictionary = m.filmes.get(x.get("f", ""), {})
	match p.sub:
		"assedio":
			var q := m.pessoa(x.quem)
			if f.is_empty() or f.papeis[x.p].ator != x.quem: return "%s já não estava nesse filme." % q.nome   # a pessoa olhou o estúdio e trocou o papel antes de responder
			var fica: bool = op.k == "cobre"
			if fica: f.papeis[x.p].cache += x.mais   # sai do caixa junto com o resto do cachê
			elif op.k == "conversa" and m.rng.randf() < conversa(m, x.quem):
				fica = true
				m.mudar_relacao(x.quem, 6.0)
			if fica:
				_esquenta(m, c, 4.0)
				_anota(m, c, "Tentou levar %s de %s. Não conseguiu." % [q.nome, f.titulo])
				return "%s fica em %s." % [q.nome, f.titulo]
			f.papeis[x.p].merge({"ator": "", "cache": 0.0, "pct": 0.0, "bonus": 0.0, "nome_cartaz": false}, true)
			c.relacoes[x.quem] = clampi(c.relacoes.get(x.quem, 0) + 2, -8, 8)
			_esquenta(m, c, 6.0)
			_anota(m, c, "Levou %s, que ia filmar %s." % [q.nome, f.titulo])
			m.noticia("elenco", "%s deixa %s e acerta com %s." % [q.nome, f.titulo, c.nome], f.id, x.quem)
			return "%s vai filmar com %s. O papel está vago." % [q.nome, c.nome]
		"roteiro":
			for r in m.roteiros:
				if r.id != x.r: continue
				if op.k == "compra" and op.custo <= m.estudio.caixa:
					r.preco = op.custo
					_esquenta(m, c, 5.0)
					_anota(m, c, "Perdeu para você o roteiro de %s." % r.titulo)
					return "\"%s\" é seu. Está em Meus filmes." % m.comprar_roteiro(r.id).titulo
				m.roteiros.erase(r)
				c.caixa -= r.preco
				var o := _pautar(m, c)
				o.titulo = r.titulo
				o.genero = r.genero
				o.critica = roundf(0.6 * o.critica + 0.4 * r.q)
				o.ret = Rivais.retencao(o.genero, o.critica, o.ano)
				_anota(m, c, "Comprou o roteiro de %s, que você também podia ter comprado." % r.titulo)
				m.noticia("mercado", "%s arremata o roteiro de %s." % [c.nome, r.titulo], o.id)
				return "%s ficou com \"%s\" e já marcou a estreia." % [c.nome, r.titulo]
			return "O roteiro já tinha saído de venda."
		"parceria":
			if op.k != "sim" or f.is_empty() or f.socio.nome != "" or f.fase != "desenvolvimento": return "%s entendeu. A porta continua aberta." % c.chefe.nome
			_associa(m, c, f)
			return "%s agora é sócia de %s." % [c.nome, f.titulo]
		"aposta":
			if op.k != "sim": return "Sem aposta. %s disse que vai cobrar outro dia." % c.chefe.nome
			_marca_duelo(m, c, m.obra(x.o), f, "aposta", x.v)
			f.hype += 4.0
			m.noticia("mercado", "%s e %s apostam em público: %s ou %s, quem leva mais gente às salas?" % [m.estudio.nome, c.nome, f.titulo, m.obra(x.o).titulo], f.id)
			return "Aposta feita. A imprensa adorou."
		"cutucada":
			match op.k:
				"graca":
					f.hype += 5.0
					_esquenta(m, c, 12.0)
					m.estudio.seguidores += int(60 + m.estudio.seguidores * 0.02)
					m.noticia("mercado", "%s responde a %s com bom humor, e o público toma partido." % [m.estudio.nome, c.nome], f.id)
					return "A resposta rodou mais que a provocação. %s ganha assunto." % f.titulo
				"elogio":
					c.rixa = maxf(0.0, c.rixa - 12.0)
					c.respeito = minf(100.0, c.respeito + 7.0)
					m.estudio.prestigio = minf(100.0, m.estudio.prestigio + 0.8)
					return "%s não esperava por essa. O clima melhorou." % c.chefe.nome
			return "Ninguém falou mais nisso."
		"data":
			if f.is_empty() or absi(int(m.obra(x.o).get("semana_abs", -99)) - int(f.data)) > 1: return "As duas estreias já não caem no mesmo fim de semana."
			if op.k == "sim":
				f.data += 3
				m._obras.erase(f.id)
				m.receber(x.v)
				c.caixa -= x.v
				c.rixa = maxf(0.0, c.rixa - 9.0)
				c.respeito = minf(100.0, c.respeito + 5.0)
				m.noticia("estreia", "%s passa %s para %s." % [m.estudio.nome, f.titulo, m.data_txt(f.data)], f.id)
				return "%s estreia em %s, com a sala só para ele." % [f.titulo, m.data_txt(f.data)]
			var o := m.obra(x.o)
			o.disputa = f.id
			o.duelo = true
			_esquenta(m, c, 8.0)
			_marca_duelo(m, c, o, f, "data", 0.0)
			return "A data é sua. %s também não vai sair de lá." % c.nome
		"leilao":
			if op.k == "compra" and op.custo <= m.estudio.caixa:
				m.pagar(op.custo)
				var n: int = c.catalogo.size()
				m.recebiveis.append({"filme": "", "valor": op.custo * 1.45 / 208.0, "semanas": 208})
				m.noticia("mercado", "%s compra o acervo de %s, com %d filmes." % [m.estudio.nome, c.nome, n])
				m.estudio.get_or_add("acervos", []).append({"nome": c.nome, "filmes": c.catalogo.duplicate(), "s": m.semana, "preco": op.custo})
				_fecha(m, c, true)
				return "O acervo é seu e rende %s por semana durante quatro anos." % m.dinheiro(op.custo * 1.45 / 208.0)
			_fecha(m, c, false)
			return "O acervo foi para outra casa."
	return ""


static func _associa(m: Mundo, c: Dictionary, f: Dictionary) -> void:
	f.socio = {"nome": c.nome, "iso": c.pais, "parte": 0.35, "fica": 0.34, "txt": "Sociedade com %s." % c.nome, "casa": c.id}
	c.rixa = maxf(0.0, c.rixa - 10.0)
	c.respeito = minf(100.0, c.respeito + 6.0)
	_anota(m, c, "Entrou como sócia em %s." % f.titulo)
	m.noticia("mercado", "%s e %s fazem %s em sociedade." % [m.estudio.nome, c.nome, f.titulo], f.id)


# ---------------------------------------------------------------- o que você pode fazer com a casa rival

## [chave, nome, o que faz, por que não dá agora]
static func acoes(m: Mundo, c: Dictionary) -> Array:
	var espera: int = maxi(0, int(c.get("agiu", -99)) + 6 - m.semana)
	var trava := "Espere %s" % Mundo.semanas_txt(espera) if espera > 0 else ""
	var jantar := custo_jantar(m)
	var vivos := m.meus().filter(func(f): return f.fase in ["pre", "filmagem", "pos", "pronto", "cartaz"])
	var livres := m.meus("desenvolvimento").filter(func(f): return f.socio.nome == "")
	return [["jantar", "Convidar para jantar", "Custa %s. Baixa a rivalidade e aumenta o respeito." % m.dinheiro(jantar), trava if trava else ("Falta dinheiro" if jantar > m.estudio.caixa else "")],
		["cutucar", "Provocar na imprensa", "Seu filme mais próximo da estreia ganha assunto. A rivalidade sobe.", trava if trava else ("Falta um filme em produção" if vivos.is_empty() else "")],
		["apostar", "Propor uma aposta", "Quem vender mais leva %s do outro." % m.dinheiro(valor_aposta(m)), trava if trava else ("Faltam duas estreias próximas, uma de cada casa" if _par(m, c).is_empty() else "")],
		["sociedade", "Propor sociedade", "Ela paga 35% do seu próximo filme e fica com 34%.", trava if trava else ("Falta um filme em desenvolvimento e sem sócio" if livres.is_empty() else ("A rivalidade está alta demais" if c.rixa > 45.0 else ""))]]


static func custo_jantar(m: Mundo) -> float:
	return 0.004 * m.indice()


static func agir(m: Mundo, c: Dictionary, k: String) -> String:
	for a in acoes(m, c): if a[0] == k and a[3] != "": return a[3]
	c.agiu = m.semana
	return _a_parte(m, ["agir", k, c.id], func(): return _agir(m, c, k))


static func _agir(m: Mundo, c: Dictionary, k: String) -> String:
	match k:
		"jantar":
			m.pagar(custo_jantar(m))
			c.rixa = maxf(0.0, c.rixa - m.rng.randf_range(8.0, 18.0))
			c.respeito = minf(100.0, c.respeito + 5.0)
			_anota(m, c, "Jantar entre as duas casas.")
			return "A conversa foi longa. %s saiu de lá com outra impressão." % c.chefe.nome
		"cutucar":
			var fs := m.meus().filter(func(f): return f.fase in ["pre", "filmagem", "pos", "pronto", "cartaz"])
			var ordem := ["cartaz", "pronto", "pos", "filmagem", "pre"]
			fs.sort_custom(func(a, b): return ordem.find(a.fase) < ordem.find(b.fase))
			fs[0].hype += 5.0
			_esquenta(m, c, 14.0)
			c.respeito = maxf(0.0, c.respeito - 3.0)
			_anota(m, c, "Você provocou a casa ao falar de %s." % fs[0].titulo)
			m.noticia("entrevista", "%s fala de %s e provoca %s." % [m.estudio.nome, fs[0].titulo, c.nome], fs[0].id)
			return "Todo mundo comentou. %s ganha assunto e %s anotou." % [fs[0].titulo, c.chefe.nome]
		"apostar":
			var par := _par(m, c)
			if m.rng.randf() > 0.45 + c.rixa / 160.0: return "%s riu e recusou." % c.chefe.nome
			_marca_duelo(m, c, par[1], par[0], "aposta", valor_aposta(m))
			par[0].hype += 4.0
			m.noticia("mercado", "%s e %s apostam em público: %s ou %s, quem leva mais gente às salas?" % [m.estudio.nome, c.nome, par[0].titulo, par[1].titulo], par[0].id)
			return "Aposta aceita: %s contra %s." % [par[0].titulo, par[1].titulo]
		"sociedade":
			var f: Dictionary = m.meus("desenvolvimento").filter(func(x): return x.socio.nome == "")[0]
			if m.rng.randf() > clampf(0.3 + (c.respeito - c.rixa) / 80.0 + (float(f.get("q", 60.0)) - 60.0) / 120.0, 0.08, 0.92): return "%s leu %s e preferiu não entrar." % [c.chefe.nome, f.titulo]
			_associa(m, c, f)
			return "%s entra com 35%% de %s." % [c.nome, f.titulo]
	return ""
