class_name Franquias
extends RefCounted
## Um filme vira universo: sequências, trilogias, prelúdios, derivados, encontros, recomeços e refilmagens.
## m.franquias[nome] = {forca, partes, filmes, plano, fadiga, laços}. No filme: franquia, parte, laco, conta (ordem da história).

const TIPOS := {
	"sequencia": {"nome": "Sequência", "desc": "A história continua. Os dois principais voltam e o público já conhece todo mundo.", "custo": 1.2, "q": 24.0, "original": -6.0, "comercial": 6.0},
	"final": {"nome": "Capítulo final", "desc": "Encerra a saga. Vale mais se a trilogia foi anunciada e se o público ainda gosta dela.", "custo": 1.5, "q": 25.0, "original": -4.0, "comercial": 9.0},
	"preludio": {"nome": "Prelúdio", "desc": "Conta o que veio antes, com os personagens mais novos. Pede outro elenco.", "custo": 1.2, "q": 23.0, "original": 2.0, "comercial": 2.0},
	"derivado": {"nome": "Spin-off", "desc": "Um coadjuvante ou o vilão ganha filme próprio e pode mudar de gênero.", "custo": 1.0, "q": 24.0, "original": 9.0, "comercial": -3.0},
	"legado": {"nome": "Volta depois de anos", "desc": "O elenco antigo reaparece mais velho e passa o bastão. A saudade cresce com o tempo.", "custo": 1.6, "q": 26.0, "original": 1.0, "comercial": 8.0},
	"encontro": {"nome": "Encontro de sagas", "desc": "Duas franquias suas no mesmo filme. Caro, barulhento e difícil de escrever.", "custo": 2.4, "q": 19.0, "original": 4.0, "comercial": 14.0},
	"recomeco": {"nome": "Recomeço", "desc": "Mesma ideia, tudo novo. Limpa o cansaço da saga e divide os fãs.", "custo": 1.3, "q": 25.0, "original": -2.0, "comercial": 3.0},
	"remake": {"nome": "Refilmagem", "desc": "O mesmo enredo para outra geração, pelo menos quinze anos depois.", "custo": 1.0, "q": 27.0, "original": -14.0, "comercial": 5.0}}
const SUBTITULOS := {"acao": ["Contra o Relógio", "Fogo Cruzado", "Sem Trégua", "Zona de Impacto", "Última Bala", "Carga Máxima"], "aventura": ["O Mapa Partido", "Além do Fim do Mundo", "A Ilha Que Não Existe", "O Tesouro do Rei Morto", "Rota Perdida"],
	"comedia": ["Agora Piorou", "A Confusão Continua", "Em Família", "De Férias", "Ninguém Aprendeu Nada"], "drama": ["Os Anos Depois", "O Que Ficou", "A Volta", "Outra Estação", "Carta ao Filho"], "romance": ["Outra Vez Nós", "Antes do Inverno", "O Reencontro", "Dez Verões Depois"],
	"suspense": ["A Segunda Chave", "Ninguém Sai", "O Nome Errado", "Hora Morta", "A Testemunha"], "terror": ["A Origem", "O Despertar", "Ela Voltou", "Meia-Noite Outra Vez", "O Último Quarto"], "ficcao": ["Protocolo Zero", "Horizonte Partido", "A Segunda Terra", "Singularidade", "Eco"],
	"fantasia": ["A Coroa de Cinzas", "O Reino Adormecido", "O Último Feitiço", "A Torre de Vidro", "Filhos da Lua"], "musical": ["Bis", "O Segundo Ato", "Mais Alto", "Turnê", "A Última Canção"], "policial": ["Arquivo Morto", "Velhas Dívidas", "O Homem da Gravata", "Beco Sem Nome"], "historico": ["A Queda", "Os Filhos da Guerra", "O Tratado", "Sangue e Coroa"]}
const FINAIS := ["O Fim", "Capítulo Final", "O Último Ato", "A Despedida", "Até o Fim"]
const ANTES := ["A Origem", "O Começo", "Antes de Tudo", "O Primeiro Dia"]
const ROMANOS := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII"]


static func nome(f: Dictionary) -> String:
	return f.franquia if f.get("franquia", "") != "" else f.titulo


static func de(m: Mundo, f: Dictionary) -> Dictionary:
	return m.franquias.get(nome(f), {})


static func garante(m: Mundo, f: Dictionary) -> Dictionary:
	var n := nome(f)
	if not m.franquias.has(n):
		m.franquias[n] = {"forca": vontade(f), "partes": 1, "filmes": [f.id]}
		f.merge({"laco": "original", "conta": 0.0}, true)
	var fr: Dictionary = m.franquias[n]
	fr.merge({"plano": 0, "fadiga": 0.0, "era": 1, "nome": n})
	return fr


## Quanto o público pediria outro filme.
static func vontade(f: Dictionary) -> float:
	return (float(f.publico_nota) + clampf(f.bilheteria / maxf(0.01, f.gasto) * 20.0, 0, 100)) / 2.0


static func filmes(m: Mundo, fr: Dictionary) -> Array:
	return fr.get("filmes", []).filter(func(id): return m.filmes.has(id)).map(func(id): return m.filmes[id])


## Na ordem em que a história acontece, não na de estreia.
static func cronologia(m: Mundo, fr: Dictionary) -> Array:
	var v := filmes(m, fr)
	v.sort_custom(func(a, b): return float(a.get("conta", a.parte)) < float(b.get("conta", b.parte)))
	return v


static func anos_desde(m: Mundo, f: Dictionary) -> int:
	return (m.semana - int(f.lancado)) / 52 if int(f.get("lancado", -1)) >= 0 else 0


static func custo(m: Mundo, tipo: String) -> float:
	return float(TIPOS[tipo].custo) * m.indice()


## "" quando pode; senão, o motivo em uma linha.
static func trava(m: Mundo, f: Dictionary, tipo: String) -> String:
	if f.get("empresa_anterior", false): return "Os direitos ficaram com a produtora antiga."
	if f.get("fase", "") != "catalogo": return "O filme ainda está em carreira."
	if f.papeis.size() < 2: return "Faltam personagens para continuar."
	var fr := de(m, f)
	var feitos := filmes(m, fr)
	match tipo:
		"sequencia": if f.sequencia: return "Este filme já tem continuação. Siga a partir dela."
		"final":
			if f.sequencia: return "Este filme já tem continuação. Siga a partir dela."
			if feitos.filter(func(x): return x.get("laco", "") in ["original", "sequencia", "legado", ""]).size() < 2: return "Precisa de pelo menos dois capítulos antes."
		"preludio": if feitos.any(func(x): return x.get("laco", "") == "preludio" and x.lancado < 0): return "Já existe um prelúdio em produção."
		"legado": if anos_desde(m, f) < 12: return "Faltam %d anos para dar saudade." % (12 - anos_desde(m, f))
		"remake": if anos_desde(m, f) < 15: return "Faltam %d anos para uma geração nova." % (15 - anos_desde(m, f))
		"recomeco": if feitos.size() < 2: return "Só faz sentido numa saga com dois filmes ou mais."
		"encontro": if parceiras(m, f).is_empty(): return "Precisa de outra franquia sua com filme lançado."
	if custo(m, tipo) > m.estudio.caixa: return "Faltam %s em caixa." % m.dinheiro(custo(m, tipo) - m.estudio.caixa)
	return ""


## Outras histórias da casa que podem encontrar esta.
static func parceiras(m: Mundo, f: Dictionary) -> Array:
	var v := []
	for k in m.franquias:
		if k == nome(f): continue
		var fs := filmes(m, m.franquias[k]).filter(func(x): return x.lancado >= 0 and not x.get("empresa_anterior", false))
		if fs.size(): v.append(fs[-1])
	return v


## Quem pode ganhar filme próprio: [índice do papel, simpatia]. O vilão costuma render mais do que se espera.
static func queridos(f: Dictionary) -> Array:
	var v := []
	for i in range(1, f.papeis.size()):
		var p: Dictionary = f.papeis[i]
		var n := 34.0 + float(f.publico_nota) * 0.34 + float(absi(hash([f.id, p.nome])) % 26)
		if p.tipo in ["antagonista", "rival"]: n += 8.0
		v.append([i, clampf(n, 5, 99)])
	v.sort_custom(func(a, b): return a[1] > b[1])
	return v


## Sugestões de título, sempre as mesmas para o mesmo filme.
static func titulos(m: Mundo, f: Dictionary, tipo: String, op := {}) -> Array:
	var raiz := nome(f)
	var curto := raiz.get_slice(":", 0)
	var n := int(de(m, f).get("partes", 1)) + 1
	var subs: Array = SUBTITULOS.get(f.genero, SUBTITULOS.drama)
	var h := absi(hash([f.id, tipo, op.get("papel", 0)]))
	var sub: String = subs[h % subs.size()]
	var sub2: String = subs[(h / 7 + 1) % subs.size()]
	var v := []
	match tipo:
		"sequencia": v = ["%s %d" % [curto, n], "%s: %s" % [curto, sub], "%s, Parte %s" % [curto, ROMANOS[mini(n, 12)]], "A Volta de %s" % Nomes.chama(f.papeis[0]), "%s: %s" % [curto, sub2]]
		"final": v = ["%s: %s" % [curto, FINAIS[h % FINAIS.size()]], "%s %d" % [curto, n], "%s, o Último Capítulo" % curto, "%s: %s" % [curto, sub]]
		"preludio": v = ["%s: %s" % [curto, ANTES[h % ANTES.size()]], "Antes de %s" % curto, "%s: %s" % [curto, ANTES[(h + 1) % ANTES.size()]], "%s Zero" % curto]
		"derivado":
			var p: String = Nomes.chama(f.papeis[clampi(int(op.get("papel", 1)), 0, f.papeis.size() - 1)])
			v = [p, "%s: Uma História de %s" % [p, curto], "%s, %s" % [p, sub], "O Mundo de %s" % p]
		"legado": v = ["%s: %s" % [curto, ["Legado", "Herança", "A Volta", "Outra Geração"][h % 4]], "%s: Vinte Anos Depois" % curto if anos_desde(m, f) in range(18, 24) else "%s Outra Vez" % curto, "%s %d" % [curto, n]]
		"encontro":
			var o: Dictionary = m.filmes.get(op.get("com", ""), {})
			var outro: String = nome(o).get_slice(":", 0) if o else "o Mundo"
			v = ["%s contra %s" % [curto, outro], "%s e %s" % [curto, outro], "%s: Mundos em Choque" % curto]
		"recomeco": v = ["%s" % curto, "O Novo %s" % curto, "%s: %s" % [curto, sub], "%s Renasce" % curto]
		"remake": v = ["%s" % curto, "%s, %d" % [curto, m.ano()], "O Novo %s" % curto]
	var limpo := []
	v = v.map(func(t): return Fala.t(t))
	for t in v: if t.length() <= 40 and t not in limpo: limpo.append(t)
	return limpo if limpo else [curto + " " + str(n)]


## Escreve o roteiro e abre a produção. op: {papel, genero, com, titulo, duas}.
static func criar(m: Mundo, f: Dictionary, tipo: String, op := {}) -> Dictionary:
	if not TIPOS.has(tipo) or trava(m, f, tipo) != "": return {}
	var T: Dictionary = TIPOS[tipo]
	var preco := custo(m, tipo)
	m.pagar(preco)
	var fr := garante(m, f)
	var raiz := nome(f)
	fr.partes += 1
	var titulo: String = str(op.get("titulo", "")).strip_edges()
	if titulo == "": titulo = titulos(m, f, tipo, op)[0]
	var estrela := clampi(int(op.get("papel", 1)), 1, f.papeis.size() - 1) if tipo == "derivado" else 0
	var cansa := float(fr.fadiga) * 0.08
	var r := Roteiro.criar(m, {"genero": op.get("genero", f.genero) if tipo in ["derivado", "recomeco", "encontro"] else f.genero, "genero2": f.genero2 if tipo != "derivado" else (f.genero if op.get("genero", f.genero) != f.genero else f.genero2), "temas": f.temas.duplicate(), "epoca": f.epoca,
		"loc": f.loc, "publico": f.publico, "tom": f.tom, "lingua": f.lingua, "autor": f.autor if tipo not in ["recomeco", "remake"] else "", "origem": f.origem,
		"base": f.q * 0.55 + float(T.q) + m.nivel("roteiro") * 1.5 + m.rng.randfn(0, 7) - cansa, "titulo": titulo, "franquia": raiz, "parte": fr.partes, "sexo": f.papeis[estrela].sexo})
	r.preco = preco
	r.partes.original = clampf(r.partes.original + float(T.original), 5, 99)
	r.partes.comercial = clampf(r.partes.comercial + float(T.comercial), 8, 98)
	m.titulos[titulo] = true
	_personagens(m, f, r, tipo, estrela, op)
	Mirins.regular(m, r)
	r.q = Roteiro.geral(r)
	r.leitura = Roteiro.ler(m, r)
	var novo := Producao.criar(m, r)
	novo.reescrita_ate = m.semana + (6 if tipo != "encontro" else 10)
	novo.laco = tipo
	novo.origem_de = f.id
	novo.conta = float(f.get("conta", 0.0)) + {"preludio": -1.0, "derivado": 0.4, "recomeco": 100.0, "remake": 100.0, "legado": 3.0}.get(tipo, 1.0)
	if tipo in ["sequencia", "final", "legado"]: f.sequencia = true
	if tipo in ["recomeco", "remake"]:
		fr.era += 1
		fr.fadiga = 0.0
		fr.forca = lerpf(fr.forca, 54.0, 0.55)
	if tipo == "encontro" and m.filmes.has(op.get("com", "")):
		var o: Dictionary = m.filmes[op.com]
		novo.franquia2 = nome(o)
		garante(m, o).filmes.append(novo.id)
	fr.filmes.append(novo.id)
	m.filmes[novo.id] = novo
	m.noticia("estudio", "%s encomenda %s: %s." % [m.estudio.nome, {"sequencia": "uma sequência", "final": "o capítulo final da saga", "preludio": "um prelúdio", "derivado": "um filme derivado", "legado": "a volta de uma história antiga", "encontro": "um encontro de franquias", "recomeco": "um recomeço para a saga", "remake": "uma refilmagem"}[tipo], titulo], novo.id)
	return novo


## Quem volta, quem muda de tamanho e quem é novo na história.
static func _personagens(m: Mundo, f: Dictionary, r: Dictionary, tipo: String, estrela: int, op: Dictionary) -> void:
	var passa := maxi(1, anos_desde(m, f)) if tipo in ["sequencia", "final", "legado"] else 0
	var pares := []   # [índice no novo, papel antigo, quanto muda a idade, o ator pode voltar?]
	match tipo:
		"sequencia", "final": for i in mini(5 if tipo == "final" else 3, mini(f.papeis.size(), r.papeis.size())): pares.append([i, f.papeis[i], passa, true])
		"legado": for i in mini(2, r.papeis.size() - 1): pares.append([i + 1, f.papeis[i], passa, true])   # a gente nova ocupa o primeiro papel
		"preludio": for i in 2: pares.append([i, f.papeis[i], -12, false])
		"derivado": pares = [[0, f.papeis[estrela], 1, true], [r.papeis.size() - 1, f.papeis[0], 1, true]]
		"recomeco", "remake": for i in mini(f.papeis.size(), r.papeis.size()): if tipo == "remake" or i < 2: pares.append([i, f.papeis[i], 0, false])
		"encontro":
			pares.append([0, f.papeis[0], 1, true])
			if m.filmes.has(op.get("com", "")): pares.append([1, m.filmes[op.com].papeis[0], 1, true])
	if tipo in ["derivado", "encontro", "legado"]: Conjunto.solta(r)
	var usados := {}
	for q in pares: usados[Nomes.chama(q[1])] = true
	for i in r.papeis.size():   # ninguém novo repete o nome de quem volta
		if pares.any(func(q): return q[0] == i): continue
		for k in 12:
			if not usados.has(Nomes.chama(r.papeis[i])): break
			var p: Dictionary = r.papeis[i]
			var antes := Nomes.chama(p)
			p.nome = Nomes.personagem(m.rng, p.iso, p.sexo, r.epoca, int(p.idade_min) + 7, m.ano())
			p.chama = Nomes.apelido(p.nome, p.iso)
			_renomeia(r, antes, p.chama)
	for q in pares:
		var i: int = q[0]
		var a: Dictionary = q[1].duplicate(true)
		var novo: Dictionary = r.papeis[i]
		var velho := Nomes.chama(novo)
		var menor: bool = int(a.idade_max) < 18
		a.anterior = a.ator if q[3] else ""
		if tipo in ["derivado", "encontro", "legado"]: a.erase("laco")
		for k in ["retrato_papel", "ator_papel", "idade_papel", "figurino_manual"]: a.erase(k)
		var mn := int(a.idade_min) + int(q[2])
		var mx := int(a.idade_max) + int(q[2]) + (3 if q[2] > 0 else 0)
		if not menor or mn >= 18: mn = maxi(18, mn)
		a.merge({"ator": "", "cache": 0.0, "pct": 0.0, "nome_cartaz": false, "bonus": 0.0, "idade_min": mn, "idade_max": maxi(mn + 6, mx) if mn >= 18 else maxi(mn + 2, mx), "tipo": novo.tipo, "peso": novo.peso}, true)
		r.papeis[i] = a
		_renomeia(r, velho, Nomes.chama(a))


static func _renomeia(r: Dictionary, velho: String, novo: String) -> void:
	if velho == novo or velho == "": return
	for k in r.sinopse.size(): r.sinopse[k] = r.sinopse[k].replace(velho, novo)
	for c in r.cenas: c.texto = c.texto.replace(velho, novo)
	r.premissa = r.premissa.replace(velho, novo)


## Prometer uma trilogia: anima os fãs agora e cobra depois.
static func anunciar(m: Mundo, f: Dictionary, quantos := 3) -> bool:
	var fr := garante(m, f)
	if int(fr.plano) > 0 or f.get("empresa_anterior", false): return false
	fr.plano = quantos
	fr.anunciada = m.semana
	fr.forca = minf(100.0, fr.forca + 6.0)
	m.noticia("estudio", "%s promete uma %s a partir de %s." % [m.estudio.nome, "trilogia" if quantos == 3 else "saga em %d filmes" % quantos, nome(f)], f.id)
	return true


static func principais(m: Mundo, fr: Dictionary) -> int:
	return filmes(m, fr).filter(func(x): return x.lancado >= 0 and x.get("laco", "sequencia") in ["original", "sequencia", "final", "legado"]).size()


# ---------------------------------------------------------------- efeito nas salas

## Multiplicador de público e as razões, para mostrar na previsão.
static func apelo(m: Mundo, f: Dictionary) -> Dictionary:
	var fr: Dictionary = m.franquias.get(f.get("franquia", ""), {})
	if fr.is_empty() or (int(f.parte) <= 1 and not f.has("laco")) or f.get("laco", "") == "original": return {"x": 1.0, "por": []}
	var tipo: String = f.get("laco", "sequencia")
	var por := []
	var x := 1.0 + clampf((float(fr.forca) - 45.0) / 90.0, -0.15, 0.6)
	por.append(["Força da saga", x])
	var t: float = {"derivado": 0.86, "preludio": 0.94, "recomeco": 0.95, "remake": 0.9, "encontro": 1.24, "final": 1.05}.get(tipo, 1.0)
	if t != 1.0:
		x *= t
		por.append([TIPOS[tipo].nome, t])
	var cansa := 1.0 - clampf(float(fr.get("fadiga", 0.0)), 0.0, 100.0) * 0.0032
	if cansa < 0.99:
		x *= cansa
		por.append(["Cansaço do público", cansa])
	if tipo == "legado" and m.filmes.has(f.get("origem_de", "")):
		var s := 1.0 + clampf((anos_desde(m, m.filmes[f.origem_de]) - 10) * 0.011, 0.0, 0.3) * clampf(fr.forca / 70.0, 0.4, 1.2)
		x *= s
		por.append(["Saudade", s])
	if tipo == "final" and int(fr.get("plano", 0)) > 0:
		x *= 1.12
		por.append(["Promessa cumprida", 1.12])
	if tipo in ["sequencia", "final", "legado"]:
		var trocas: int = f.papeis.slice(0, 3).filter(func(p): return p.get("anterior", "") != "" and p.ator != "" and p.ator != p.anterior).size()
		if trocas:
			var q := pow(0.93, trocas)
			x *= q
			por.append(["Rosto trocado", q])
	return {"x": x, "por": por}


## O público cansa de ver a mesma marca em pouco tempo e descansa sozinho com os meses.
static func semana(m: Mundo) -> void:
	for k in m.franquias:
		var fr: Dictionary = m.franquias[k]
		if fr.get("fadiga", 0.0) > 0.0: fr.fadiga = maxf(0.0, fr.fadiga - 0.42)
		if int(fr.get("plano", 0)) > 0 and not fr.get("quebrada", false) and m.semana - int(fr.get("anunciada", 0)) > 52 * 9 and principais(m, fr) < int(fr.plano):
			fr.quebrada = true
			fr.forca = maxf(5.0, fr.forca - 14.0)
			m.estudio.prestigio = maxf(1.0, m.estudio.prestigio - 1.5)
			m.noticia("estudio", "Nove anos depois, a saga prometida de %s continua incompleta." % k)


static func encerrou(m: Mundo, f: Dictionary, exito: float) -> void:
	for k in [f.get("franquia", ""), f.get("franquia2", "")]:
		if k == "" or not m.franquias.has(k): continue
		var fr: Dictionary = m.franquias[k]
		var peso: float = {"derivado": 0.3, "preludio": 0.45, "encontro": 0.4}.get(f.get("laco", ""), 0.6)
		fr.forca = lerpf(fr.forca, clampf(f.publico_nota + exito * 5.0, 5, 100), peso)
		var antes := filmes(m, fr).filter(func(x): return x.id != f.id and x.lancado >= 0 and f.lancado - x.lancado < 156).size()
		fr.fadiga = clampf(fr.get("fadiga", 0.0) + 7.0 + antes * 9.0 + maxf(0.0, 62.0 - f.publico_nota) * 0.7, 0, 100)
		if int(fr.get("plano", 0)) > 0 and principais(m, fr) == int(fr.plano) and not fr.get("fechada", false):
			fr.fechada = true
			m.estudio.prestigio = minf(100.0, m.estudio.prestigio + 2.0)
			m.noticia("estudio", "%s completa a saga de %s em %d filmes." % [m.estudio.nome, k, int(fr.plano)], f.id)


static func forca_txt(v: float) -> String:
	return "O público pede mais" if v >= 72 else ("Tem fã esperando" if v >= 55 else ("Interesse morno" if v >= 38 else "Pouca gente pediu mais"))


# ---------------------------------------------------------------- capas de coleção

## A capa nova conversa com as anteriores: mesma letra e acabamento, cor que muda a cada capítulo.
static func capa(m: Mundo, f: Dictionary, d: Dictionary) -> Dictionary:
	var fr: Dictionary = m.franquias.get(f.get("franquia", ""), {})
	if fr.is_empty() or f.get("laco", "original") in ["original", "recomeco", "remake"]: return {}
	var antes := filmes(m, fr).filter(func(x): return x.id != f.id and (x.lancado >= 0 or x.parte < f.parte))
	if antes.is_empty(): return {}
	var base: Dictionary = Cartaz.de(m, antes[0]) if antes[0].get("franquia", "") != "" and antes[0].id != f.id else antes[0].capa
	if base.is_empty(): base = Cartaz.de(m, antes[0])
	return Cartaz.da_colecao(d, base, hash([f.id, "saga"]), int(f.parte), f.get("laco", ""))


## Título de continuação de um filme de outra casa.
static func titulo_rival(raiz: String, parte: int, genero: String, chave: Variant) -> String:
	var h := absi(hash([raiz, parte, chave]))
	var curto := raiz.get_slice(":", 0)
	var subs: Array = SUBTITULOS.get(genero, SUBTITULOS.drama)
	var t: String = ["%s %d" % [curto, parte], "%s: %s" % [curto, subs[h / 5 % subs.size()]], "%s, Parte %s" % [curto, ROMANOS[clampi(parte, 1, 12)]], "%s %d" % [curto, parte]][h % 4]
	return t if t.length() <= 40 else "%s %d" % [curto, parte]
