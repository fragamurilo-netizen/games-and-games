class_name Series
extends RefCounted
## Séries de TV e streaming: criação, piloto, venda ao canal, temporadas, audiência por episódio e renovação.

const FORMATOS := {"semanal": ["Série semanal", 22, 1950, 0.62], "curta": ["Temporada curta", 10, 1995, 1.0], "minisserie": ["Minissérie", 6, 1970, 1.15], "novela": ["Novela brasileira", 120, 1960, 0.16],
	"dorama": ["Drama coreano", 16, 1990, 0.83], "antologia": ["Antologia", 8, 1950, 1.05], "inteira": ["Temporada inteira", 8, 2013, 1.18]}
const NOME_FASE := {"desenvolvimento": "Em criação", "piloto": "Gravando o piloto", "oferta": "Piloto pronto", "producao": "Gravando a temporada", "no_ar": "No ar", "decisao": "À espera de renovação", "encerrada": "Encerrada"}
const DESDE := 1950
const NOME_CANAL := {"American Broadcasting Company": "ABC", "broadcast syndication": "Emissoras independentes", "Fox Broadcasting Company": "Fox", "TV Globo": "Globo"}
## Jeito de contar a temporada: [nome, o que muda].
const RUMOS := {"casos": ["Um caso por episódio", "Qualquer pessoa entra no meio. Público firme, crítica morna."],
	"arco": ["Uma história só", "Cresce até o último capítulo e a crítica gosta. Quem perde um episódio desiste."],
	"risco": ["Ousar", "Cada episódio é uma aposta: obra-prima ou desastre. E a fórmula descansa."]}


## Série real no formato de obra.
static func real(m: Mundo, i: int) -> Dictionary:
	var s: Array = Banco.S[i]
	var id := "Q%d" % int(s[0])
	if m._obras.has(id): return m._obras[id]
	var el := []
	for p in s[9]: el.append(Banco.id_de(int(p)))
	var g: Array = s[7]
	var d := {"id": id, "i": i, "serie": true, "real": true, "meu": false, "titulo": s[1], "ano": int(s[3]), "fim": int(s[4]), "semana": 0, "semana_abs": m.semana_abs(int(s[3]), 0), "genero": Banco.GEN[int(g[0])] if g else "drama", "genero2": Banco.GEN[int(g[1])] if g.size() > 1 else "",
		"elenco": el, "diretor": Banco.id_de(int(s[10][0])) if s[10] else "", "critica": float(s[6]), "bil": 0.0, "est": true, "pais": String(s[8]).get_slice(",", 0), "estudio": s[13], "n": int(s[5]), "lingua": Banco.paises.get(String(s[8]).get_slice(",", 0), {}).get("lingua", "en"), "eps": int(s[11]), "temporadas": int(s[12]), "dur": 0}
	d.audiencia = 1.2 + pow(float(s[5]), 1.05) * 0.16
	m._obras[id] = d
	return d


static func obra(m: Mundo, s: Dictionary) -> Dictionary:
	var u: Dictionary = s.temporadas[-1] if s.temporadas else {}
	var o := {"id": s.id, "serie": true, "real": false, "meu": true, "titulo": s.titulo, "ano": m.ano0 + int(s.get("estreou", m.semana)) / 52, "fim": 0, "semana": 0, "semana_abs": s.get("estreou", m.semana), "genero": s.genero, "genero2": s.genero2, "elenco": s.papeis.map(func(p): return p.ator).filter(func(id): return id != ""),
		"diretor": s.criacao, "produtor": s.get("produtor", ""), "critica": u.get("critica", 0.0), "bil": 0.0, "est": false, "pais": s.get("pais", m.estudio.pais), "estudio": s.canal, "n": 20, "lingua": s.lingua, "eps": s.eps, "temporadas": s.temporada, "dur": 0, "audiencia": u.get("media", 0.0)}
	if s.get("arte_guia", ""): o.arte_guia = s.arte_guia
	return o


static func custo_episodio(m: Mundo, genero: String, formato: String, verba := 1.0) -> float:
	var i := m.indice() * (0.05 + 0.95 * Banco.custo_pais(m.estudio.pais))
	return (0.9 + float(Banco.generos[genero].orc) * 0.045) * float(FORMATOS[formato][3]) * i * (0.5 if m.ano() < 1990 else 1.0) * verba


## Muda verba, rumo ou jeito de lançar enquanto a temporada ainda não começou a ser gravada.
static func ajustar(m: Mundo, s: Dictionary, k: String, v: Variant) -> void:
	if s.fase not in ["desenvolvimento", "oferta", "decisao"]: return
	s[k] = v
	if k == "verba" and s.canal == "": s.custo_ep = custo_episodio(m, s.genero, s.formato, v)


## Cena que ilustra um episódio: sai do acervo de cenas do gênero, sempre a mesma para o mesmo episódio.
static func cena(s: Dictionary, temporada: int, k: int) -> Dictionary:
	var l: Array = Banco.roteiros.cenas.filter(func(c): return s.genero in c.generos)
	if l.is_empty(): l = Banco.roteiros.cenas
	var c: Dictionary = l[absi(hash("%s|%d|%d" % [s.id, temporada, k])) % l.size()]
	var quem := []
	var q := 1 + absi(hash("%s%d" % [s.id, k])) % 2
	for x in c.quem: quem.append(0 if x == "P" else mini(s.papeis.size() - 1, q + quem.filter(func(y): return y > 0).size()))
	# Na estreia, a pessoa que acumula funções aparece em cena mesmo
	# quando escolheu uma participação de apoio no elenco.
	var proprio := papel_proprio(s)
	if k == 0 and proprio >= 0 and proprio not in quem.slice(0, 2):
		quem = [quem[0], proprio] if quem else [proprio]
	return {"set": c.set, "tipo": c.tipo, "noite": c.noite, "ext": c.ext, "quem": quem}


## A série no formato que o desenhista de quadros entende.
static func quadro(m: Mundo, s: Dictionary, temporada: int, k: int, w: int) -> ImageTexture:
	var t: Dictionary = s.temporadas[temporada - 1] if temporada > 0 and temporada <= s.temporadas.size() else {}
	var ano: int = t.get("ano", m.ano0 + int(s.criada) / 52)
	var copia := s.merged({"papeis": t.get("papeis", s.papeis)}, true)
	var f := {"id": "%s|%d|%d" % [s.id, temporada, k], "cenas": [cena(copia, temporada, k)], "papeis": copia.papeis, "loc": s.loc, "epoca": s.epoca, "genero": s.genero, "temas": [], "formato": "pb" if ano < 1965 else "cor"}
	return Quadro.textura(m, f, 0, w, {"semente": absi(hash(s.id)) % 1000, "ano": ano})


# ---------------------------------------------------------------- viradas na trama

## Uma por temporada, com a série no ar: [nome, descrição, efeito no episódio seguinte, efeito que fica, nota].
const VIRADAS := {"adeus": ["Tirar alguém da trama", "O último episódio de um personagem querido. Pico enorme, e o elenco perde um nome.", 1.34, 0.96, 6.0],
	"visita": ["Participação especial", "Um nome famoso aparece por um episódio. Quanto maior a fama, maior o pico e o cachê.", 1.0, 1.0, 2.0],
	"casamento": ["Casar dois personagens", "O país inteiro para. Depois disso a tensão acaba, e o público sente.", 1.28, 0.985, 1.0],
	"musical": ["Episódio diferente de todos", "Cantado, sem falas ou num plano só. A crítica guarda para sempre, se der certo.", 1.05, 1.0, 9.0],
	"salto": ["Saltar cinco anos no tempo", "Todo mundo recomeça a adivinhar. Pode salvar uma temporada cansada.", 1.1, 1.05, -2.0]}


static func impede_virada(m: Mundo, s: Dictionary, k: String) -> String:
	if s.fase != "no_ar": return "Só com a série no ar"
	if s.formato in ["minisserie", "dorama"] or s.get("maratona", false): return "Corte já entregue ao canal"
	var t: Dictionary = s.temporadas[-1]
	if t.has("virada"): return "Uma virada por temporada"
	if t.aud.size() < 1: return "Espere a estreia"
	if k == "adeus" and s.papeis.size() < 3: return "Elenco pequeno demais"
	if k == "visita" and convidado(m, s).is_empty(): return "Ninguém disponível"
	if k == "visita" and convidado(m, s)[1] > m.estudio.caixa: return "O caixa não paga"
	return ""


## Quem toparia aparecer por um episódio: [id, cachê].
static func convidado(m: Mundo, s: Dictionary) -> Array:
	var ch := "%s|%d" % [s.id, s.temporada]
	if s.get("convite", {}).get("ch", "") != ch:
		var v := Elenco.procurar(m, {"cargo": "ator", "lingua": s.lingua, "fama_min": 30.0, "quantos": 40}).filter(func(id): return not s.papeis.any(func(p): return p.ator == id))
		s.convite = {"ch": ch, "id": v[absi(hash(ch)) % mini(14, v.size())] if v.size() else ""}
	if s.convite.id == "": return []
	return [s.convite.id, snappedf(Elenco.preco(m, s.convite.id) * 0.06, 0.0001)]


static func virar(m: Mundo, s: Dictionary, k: String) -> String:
	var nao := impede_virada(m, s, k)
	if nao: return nao
	var t: Dictionary = s.temporadas[-1]
	var v: Array = VIRADAS[k]
	var pico: float = v[2]
	var quem := ""
	if k == "visita":
		var c := convidado(m, s)
		quem = c[0]
		m.pagar(c[1])
		s.gasto += c[1]
		pico = 1.06 + pow(m.fama_em(quem, m.estudio.pais) / 100.0, 2.0) * 0.5
		m.mudar_relacao(quem, 4.0)
	elif k == "adeus":
		var i: int = s.papeis.size() - 1 - absi(hash(s.id + str(s.temporada))) % 2
		quem = s.papeis[i].ator
		t.sai = i
	t.virada = {"tipo": k, "em": t.aud.size(), "pico": pico, "fica": v[3], "nota": float(v[4]) * (1.0 if k != "musical" or m.rng.randf() < 0.6 else -1.0), "quem": quem}
	m.noticia("serie", {"adeus": "O próximo episódio de %s será o último de um dos personagens.", "visita": "%s terá uma participação especial na semana que vem.", "casamento": "Vai ter casamento em %s.", "musical": "%s prepara um episódio diferente de tudo o que já fez.", "salto": "%s vai saltar cinco anos no tempo."}[k] % s.titulo, s.id, quem)
	return "A sala de roteiro está reescrevendo tudo. Vai ao ar no próximo episódio."


static func criar(m: Mundo, o: Dictionary) -> Dictionary:
	var r := Roteiro.criar(m, {"genero": o.genero, "genero2": o.get("genero2", ""), "titulo": o.get("titulo", ""), "autor": o.get("criacao", ""), "epoca": o.get("epoca", ""), "tom": o.get("tom", 50.0), "base": 0.0})
	var fm: Array = FORMATOS[o.formato]
	var custo_ep := custo_episodio(m, o.genero, o.formato, float(o.get("verba", 1.0)))
	var s := {"id": m.novo_id("t"), "titulo": r.titulo, "genero": r.genero, "genero2": r.genero2, "tom": r.tom, "premissa": r.premissa, "sinopse": r.sinopse, "partes": r.partes, "lingua": r.lingua, "epoca": r.epoca, "loc": r.loc, "papeis": r.papeis.slice(0, 5), "criacao": r.autor, "formato": o.formato,
		"eps": int(fm[1]), "custo_ep": custo_ep, "verba": o.get("verba", 1.0), "fase": "desenvolvimento", "semana_fase": 0, "temporada": 1, "temporadas": [], "canal": "", "licenca": 0.0, "gasto": 0.0, "receita": 0.0, "premios": [], "cansaco": 0.0, "tecnica": "live", "estudio": "jogador", "franquia": "", "publico": r.publico,
		"rumo": "casos" if o.formato in ["semanal", "antologia"] else "arco", "maratona": o.formato == "inteira" or bool(o.get("maratona", false)), "criada": m.semana,
		"blocos": [1.0, 1.0, 1.0], "pais": m.estudio.pais}
	s.biblia = biblia(s)
	s.preco = m.custo_encomenda(r.autor) * 0.6
	m.pagar(s.preco)
	s.gasto += s.preco
	m.series[s.id] = s
	if m.fundador:
		assumir(m, s, o.get("produzir", false) and m.fundador.gestao == "direta", int(o.get("papel_proprio", -1)))
	return s


## A bíblia e a equipe não mudam enquanto um contrato está em vigor.
static func biblia(s: Dictionary) -> Dictionary:
	return s.get("biblia", {"arco": s.sinopse[0] if s.sinopse else s.premissa,
		"desfecho": s.sinopse[-1] if s.sinopse else "", "gancho": "pergunta", "risco": maxi(1, s.eps / 2),
		"showrunner": s.criacao, "sala": [], "coadjuvante": -1})


static func convidar_autor(m: Mundo, s: Dictionary, id: String, chefe: bool) -> bool:
	if s.fase != "desenvolvimento" or id == "" or not Elenco.ativo(m, id): return false
	var b := biblia(s)
	if chefe:
		b.sala.erase(id)
		b.showrunner = id
		return true
	if id == b.showrunner: return false
	if b.sala.has(id): b.sala.erase(id)
	elif b.sala.size() < 3: b.sala.append(id)
	else: return false
	return true


static func abrir_espaco(m: Mundo, s: Dictionary) -> bool:
	if s.formato != "novela" or s.fase != "no_ar" or comprometido(s) <= 0.0: return false
	var t: Dictionary = s.temporadas[-1]
	if not t.has("destaque") or t.has("desvio"): return false
	var custo: float = s.custo_ep * 0.34
	if custo > m.estudio.caixa: return false
	m.pagar(custo)
	s.gasto += custo
	t.desvio = {"em": t.aud.size(), "custo": custo, "original": biblia(s).desfecho, "nome": t.destaque.nome}
	m.noticia("serie", "%s ganha uma trama própria em %s." % [t.destaque.nome, s.titulo], s.id)
	return true


## Licenças estrangeiras são por território e temporada concluída. O mesmo
## comprador não pode revender um pacote ainda licenciado naquele mercado.
static func venda(m: Mundo, s: Dictionary, iso: String) -> float:
	if s.get("empresa_anterior", false) or not Banco.fatias(m.ano()).has(iso) or iso == s.get("pais", m.estudio.pais): return 0.0
	var total := 0.0
	for t in s.temporadas:
		if not t.get("concluida", false) or t.get("exterior", {}).get(iso, -1) > m.semana: continue
		total += t.aud.size() * s.custo_ep * (0.01 + 0.15 * sqrt(m.fatia(iso))) * t.critica / 70.0
	return total


static func exportar(m: Mundo, s: Dictionary, iso: String) -> bool:
	var valor := venda(m, s, iso)
	if valor <= 0: return false
	for t in s.temporadas:
		if t.get("concluida", false) and t.get("exterior", {}).get(iso, -1) <= m.semana:
			t.get_or_add("exterior", {})[iso] = m.semana + 104
	m.receber(valor)
	s.receita += valor
	s.get_or_add("licencas", []).append({"de": m.semana, "ate": m.semana + 104, "iso": iso, "valor": valor})
	m.noticia("serie", "%s ganha exibição por dois anos %s." % [s.titulo, Banco.no_pais(iso)], s.id)
	return true


static func derivada(m: Mundo, s: Dictionary) -> Dictionary:
	if s.get("empresa_anterior", false) or s.fase != "encerrada" or not s.temporadas or s.has("derivada") or s.papeis.size() < 2: return {}
	if m.estudio.caixa < m.custo_encomenda(s.criacao) * 0.6: return {}
	var p: Dictionary = s.papeis[1]
	var nova := criar(m, {"formato": "curta" if m.ano() >= 1995 else "semanal", "genero": s.genero,
		"titulo": "%s · %s" % [s.titulo, p.nome], "criacao": s.criacao})
	nova.origem = s.id
	nova.papeis[0] = p.duplicate(true)
	nova.papeis[0].peso = 1.0
	nova.papeis[0].cache = cache_temporada(m, nova, 0, p.ator)
	nova.premissa = "Depois de %s, %s assume o centro da história." % [s.titulo, p.nome]
	s.derivada = nova.id
	m.noticia("serie", "%s dá origem a %s." % [s.titulo, nova.titulo], nova.id)
	return nova


# ---------------------------------------------------------------- carreira na televisão

## A participação na produção é independente da escolha de personagem.
## Uma pessoa pode acumular os dois créditos, com um só compromisso de agenda.
static func papel_proprio(s: Dictionary) -> int:
	for k in s.papeis.size():
		if s.papeis[k].ator == Fundador.ID: return k
	return -1


static func produz(s: Dictionary) -> bool:
	return s.get("produtor", "") == Fundador.ID


static func funcoes(s: Dictionary) -> Array:
	var v := []
	if produz(s): v.append("Produção")
	var k := papel_proprio(s)
	if k >= 0: v.append("Atuação · " + s.papeis[k].nome)
	return v


static func acumulo(s: Dictionary) -> int:
	if not produz(s): return 0
	var k := papel_proprio(s)
	return 0 if k < 0 else (2 if k == 0 else 1)


## Antes do piloto as fichas do elenco são propostas. Ao experimentar um papel,
## preservamos a proposta anterior para permitir desfazer sem pagar nem sortear.
static func assumir(m: Mundo, s: Dictionary, produzir: bool, papel: int) -> String:
	if not m.fundador: return "Crie sua carreira na sala da diretoria."
	if s.fase != "desenvolvimento": return "Os créditos foram fechados no piloto."
	if papel < -1 or papel >= s.papeis.size(): return "Papel indisponível nesta série."
	if produzir and m.fundador.gestao != "direta": return "A produção está com a nova gestão. Você pode entrar no elenco."
	if papel >= 0 and not Elenco.ativo(m, Fundador.ID): return "Você não está disponível para atuar."
	var anterior := papel_proprio(s)
	if anterior == papel and produz(s) == produzir: return ""
	if anterior != papel:
		if anterior >= 0:
			var antigo: Dictionary = s.papeis[anterior]
			var reserva: Dictionary = antigo.get("suplente", {})
			antigo.erase("suplente")
			antigo.ator = ""
			antigo.cache = 0.0
			if reserva and m.pessoa(reserva.id) and not s.papeis.any(func(x): return x.ator == reserva.id):
				antigo.ator = reserva.id
				antigo.cache = reserva.cache
		if papel >= 0:
			var p: Dictionary = s.papeis[papel]
			if p.ator != "": p.suplente = {"id": p.ator, "cache": p.cache}
			p.ator = Fundador.ID
			p.cache = 0.0
	s.produtor = Fundador.ID if produzir else ""
	var creditos := funcoes(s)
	var txt := ", ".join(creditos) if creditos else "Sem participação pessoal"
	Fundador.registrar(m, "Escolha para o piloto de %s · %s" % [s.titulo, txt], 0, 0, false)
	return ""


static func impedimento_piloto(m: Mundo, s: Dictionary) -> String:
	if s.fase != "desenvolvimento": return "O piloto já entrou em produção."
	if s.papeis.any(func(p): return p.ator != "" and not Elenco.ativo(m, p.ator)): return "Substitua quem já encerrou a carreira."
	if not funcoes(s): return ""
	if not m.fundador: return "A carreira não está disponível."
	if produz(s) and m.fundador.gestao != "direta": return "Delegue a produção antes de gravar."
	for c in Elenco.agenda(m, Fundador.ID):
		if c.filme != s.id and c.de < m.semana + 5 and c.ate >= m.semana:
			return "Sua agenda inclui %s até %s. Aguarde ou delegue o piloto." % [c.txt, m.data_curta(c.ate)]
	return ""


## A emissora pode encomendar uma temporada durante outra gravação. A conta
## a pagar entra no contrato agora, mas só vencem parcelas a partir da reserva.
static func inicio(m: Mundo, s: Dictionary) -> int:
	var de := m.semana
	if not funcoes(s): return de
	var duracao := prazo(s)
	for c in Elenco.agenda(m, Fundador.ID):
		if c.filme == s.id or c.ate < de: continue
		if c.de >= de + duracao: break
		de = c.ate + 1
	return de


static func _reservar(m: Mundo, s: Dictionary, de: int, n: int, etapa: String) -> void:
	var creditos := funcoes(s)
	if not creditos: return
	var txt := "%s de %s · %s" % [etapa, s.titulo, ", ".join(creditos)]
	m.compromisso(Fundador.ID, de, de + n - 1, txt, s.id)
	Fundador.registrar(m, "%s · %s a %s" % [txt, m.data_curta(de), m.data_curta(de + n - 1)], 0, 0, false)


static func _creditar(m: Mundo, s: Dictionary, t: Dictionary) -> void:
	if not m.fundador or not t.get("funcoes", []): return
	var chave := "%s|%d" % [s.id, t.n]
	var d := m.fundador
	if d.reconhecidos.has(chave): return
	d.reconhecidos[chave] = true
	var titulo := "%s · T%d" % [s.titulo, t.n]
	d.filmografia.push_front({"s": m.semana, "id": s.id, "titulo": titulo, "estudio": t.estudio,
		"funcoes": t.funcoes.duplicate(), "serie": true, "temporada": t.n})
	d.reputacao = clampf(d.reputacao + (float(t.critica) - 45.0) * 0.1 + t.funcoes.size(), 0, 100)
	if t.get("ator", -1) >= 0:
		var p: Dictionary = t.papeis[t.ator]
		t.ganho = Fundador.aprender(m, p.peso, t.critica)
		d.filmografia[0].merge({"ganho": t.ganho, "personagem": p.nome, "tipo": Roteiro.TIPOS_PAPEL[p.tipo], "cache": 0.0})
		var e := m.mexe(Fundador.ID)
		if s.id not in e.filmes: e.filmes.append(s.id)
	Fundador.registrar(m, "Estreia de %s em %s · %s" % [titulo, t.canal, ", ".join(t.funcoes)], 0, 0, false)


## A série vista como filme, para usar as mesmas contas de encaixe, interesse e cachê (por temporada).
static func como_filme(m: Mundo, s: Dictionary) -> Dictionary:
	var f := {"id": s.id, "titulo": s.titulo, "genero": s.genero, "genero2": s.genero2, "formato": "cor", "tecnica": "live", "lingua": s.lingua, "papeis": s.papeis, "equipe": {"direcao": {"id": "", "cache": 0.0, "pct": 0.0}}, "leitura": {"geral": (s.partes.estrutura + s.partes.personagens + s.partes.dialogos) / 3.0},
		"epoca": "atual", "locais": [], "orcamento": s.custo_ep * s.eps, "franquia": "", "parte": 1, "publico": s.publico, "fase": "desenvolvimento", "ensaio": 1, "alcance": "casa", "critica": 60.0, "premios": [], "partes": s.partes}
	return f


static func cache_temporada(m: Mundo, s: Dictionary, k: int, id: String) -> float:
	if id == Fundador.ID: return 0.0
	return Elenco.preco(m, id) * float(s.papeis[k].peso) * (0.8 if s.formato != "novela" else 1.1) * 0.8


static func escalar(m: Mundo, s: Dictionary) -> void:
	if s.fase != "desenvolvimento": return
	var f := como_filme(m, s)
	for k in s.papeis.size():
		if s.papeis[k].ator != "": continue
		for x in Elenco.sugerir(m, f, "p%d" % k, 5):
			if s.papeis.any(func(p): return p.ator == x[0]): continue
			s.papeis[k].ator = x[0]
			s.papeis[k].cache = cache_temporada(m, s, k, x[0])
			m.mexe(x[0])
			break


static func gravar_piloto(m: Mundo, s: Dictionary) -> bool:
	var c: float = s.custo_ep * 2.0
	if impedimento_piloto(m, s) or s.papeis.any(func(p): return p.ator == "") or c > m.estudio.caixa: return false
	for p in s.papeis:
		p.erase("suplente")
		if p.ator == Fundador.ID: p.cache = 0.0
	Trajetoria.gravar(m, s)
	_reservar(m, s, m.semana, 5, "Piloto")
	m.pagar(c)
	s.gasto += c
	s.fase = "piloto"
	s.semana_fase = 0
	return true


static func qualidade(m: Mundo, s: Dictionary) -> float:
	var f := como_filme(m, s)
	var e := 0.0
	var p := 0.0
	for x in s.papeis:
		e += Elenco.encaixe_papel(m, x.ator, f, x) * x.peso
		p += x.peso
	var rot: float = f.leitura.geral
	var b := biblia(s)
	var tal: float = m.pessoa(b.showrunner).talento if b.showrunner != "" else 50.0
	for id in b.sala:
		rot += (m.pessoa(id).talento - 45.0) / 11.0
	return clampf(57.0 + (rot * 0.42 + e / p * 0.34 + tal * 0.16 + 60.0 * pow(float(s.verba), 0.35) * 0.08 + m.nivel("producao") * 1.2 - s.cansaco - 66.0) * 1.7, 6, 98)


## Um único calendário atende a agenda, o caixa, a produção e a previsão.
## A temporada assinada congela os cachês. Em partidas antigas reconstruímos
## somente a parte em aberto, sem cobrar de novo as semanas já pagas.
static func prazo(s: Dictionary) -> int:
	return maxi(4, int(s.eps * (0.12 if s.formato == "novela" else 0.5))) + acumulo(s)


static func orcamento(s: Dictionary) -> Dictionary:
	var caches := 0.0
	for p in s.papeis:
		if p.ator != Fundador.ID: caches += float(p.get("cache", 0.0))
	var elenco := caches
	var blocos := []
	if s.has("biblia"): caches += s.custo_ep * 0.24 * s.biblia.sala.filter(func(id): return id != Fundador.ID).size()
	var total := caches
	var tam := ceili(s.eps / 3.0)
	for i in 3:
		var n := clampi(s.eps - i * tam, 0, tam)
		var v: float = s.custo_ep * n * s.get("blocos", [1, 1, 1])[i]
		blocos.append(v)
		total += v
	return {"prazo": prazo(s), "total": total, "caches": caches, "elenco": elenco, "blocos": blocos, "pagas": 0, "pago": 0.0}


static func contrato(s: Dictionary) -> Dictionary:
	if s.has("contrato"): return s.contrato
	if s.fase != "producao": return {}
	var c := orcamento(s)
	c.pagas = clampi(s.semana_fase, 0, c.prazo)
	c.pago = c.total * c.pagas / c.prazo
	return c


static func comprometido(s: Dictionary) -> float:
	var c := contrato(s)
	return maxf(0.0, c.total - c.pago) if c else 0.0


static func parcelas(s: Dictionary) -> Array:
	var c := contrato(s)
	if not c: return []
	var pagamentos := []
	var pago: float = c.pago
	for i in range(c.pagas + 1, c.prazo + 1):
		var acumulado: float = c.total if i == c.prazo else c.total * i / c.prazo
		pagamentos.append(acumulado - pago)
		pago = acumulado
	return pagamentos


static func _pagar_parcela(m: Mundo, s: Dictionary) -> void:
	var c := contrato(s)
	if c.is_empty() or c.pagas >= c.prazo: return
	s.contrato = c
	var valor: float = parcelas(s)[0]
	c.pagas += 1
	c.pago = c.total if c.pagas == c.prazo else c.pago + valor
	m.pagar(valor)
	s.gasto += valor


static func semana(m: Mundo, s: Dictionary) -> void:
	if s.fase == "producao" and m.semana <= s.get("contrato", {}).get("inicio", -1): return
	if s.fase in ["producao", "no_ar"]: _pagar_parcela(m, s)
	s.semana_fase += 1
	match s.fase:
		"piloto":
			if s.semana_fase >= 5:
				s.fase = "oferta"
				s.piloto = clampf(qualidade(m, s) + m.rng.randfn(0, 4), 5, 98)
				_ofertas(m, s)
		"producao":
			# A novela já vai ao ar enquanto os últimos blocos ainda são gravados.
			var espera := 4 + acumulo(s) if s.formato == "novela" else int(s.contrato.prazo)
			if s.semana_fase >= espera:
				s.fase = "no_ar"
				s.semana_fase = 0
				if not s.has("estreou"): s.estreou = m.semana
				var q := clampf(qualidade(m, s) + m.rng.randfn(0, 5), 5, 98)
				var rumo: String = s.get("rumo", "casos")
				s.temporadas.append({"n": s.temporada, "ano": m.ano(), "eps": s.eps, "canal": s.canal, "custo": s.contrato.total, "papeis": s.papeis.duplicate(true), "s": m.semana,
					"estudio": s.contrato.get("estudio", m.estudio.nome), "funcoes": funcoes(s), "ator": papel_proprio(s), "produtor": s.get("produtor", ""),
					"biblia": biblia(s).duplicate(true), "q": q, "rumo": rumo, "critica": clampf(q + m.rng.randfn(0, 4) + (s.partes.original - 50.0) * 0.12 + {"casos": -2.0, "arco": 2.5, "risco": 1.0}[rumo], 4, 99),
					"publico": clampf(q + 3.0 + m.rng.randfn(0, 4), 4, 99), "aud": [], "notas": [], "media": 0.0})
				_creditar(m, s, s.temporadas[-1])
				m.noticia("serie", ("%s estreia em %s." % [s.titulo, s.canal]) if s.temporada == 1 else ("%s volta com a temporada %d em %s." % [s.titulo, s.temporada, s.canal]), s.id)
		"no_ar": _episodio(m, s)


static func _ofertas(m: Mundo, s: Dictionary) -> void:
	var cs := canais(m)
	var op := []
	var custo: float = orcamento(s).total
	for k in 3:
		var c: Dictionary = cs[(absi(hash(s.id)) + k) % cs.size()]
		if op.any(func(x): return x.canal == c.nome): continue
		var lic: float = s.custo_ep * (0.8 + s.piloto / 150.0 + m.rng.randf_range(-0.08, 0.14)) * c.paga
		if c.meta == "retenção" and s.get("maratona", false): lic *= 1.08
		if c.meta == "prestígio" and s.piloto >= 75: lic *= 1.12
		op.append({"t": String(c.nome).left(22), "det": "%s · %s/ep. · %s" % [c.meta, m.dinheiro(lic), m.dinheiro(lic * s.eps - custo)], "meta": c.meta, "canal": c.nome, "lic": lic, "alc": c.alcance, "custo": 0.0})
	if s.piloto < 44.0: op.resize(1)
	op.append({"t": "Guardar o piloto na gaveta", "det": "encerra o projeto", "canal": "", "lic": 0.0, "alc": 0.0, "custo": 0.0})
	m.pendencias.append({"tipo": "serie", "serie": s.id, "acao": "vender", "titulo": s.titulo, "texto": "Piloto com nota %d. Produzir %d episódios com o elenco custa %s. Compare a meta do canal, a licença e o saldo da encomenda." % [int(s.piloto), s.eps, m.dinheiro(custo)], "opcoes": op})


## Canais da época: os que mais exibiram séries reais naquele período, de casa e de fora.
static func canais(m: Mundo) -> Array:
	var c := {}
	for a in range(m.ano() - 6, m.ano() + 1):
		for i in Banco.series_do_ano(a):
			var s: Array = Banco.S[i]
			if s[13] == "" or String(s[13]).begins_with("Q"): continue
			var casa: bool = String(s[8]).contains(m.estudio.pais)
			if not casa and String(s[8]) != "US": continue
			c[s[13]] = c.get(s[13], 0.0) + (40.0 if casa else 0.8)
	# País com pouca série registrada na base ganha emissoras inventadas para haver disputa.
	var ns := c.keys()
	if ns.filter(func(x): return c[x] >= 40.0).size() < 3: for x in ["Rede Nacional", "Canal Um"]: c[x] = 39.0
	ns = c.keys()
	ns.sort_custom(func(x, y): return c[x] > c[y])
	if ns.size() < 3: ns.append("Teleamérica")
	var v := []
	for k in mini(12, ns.size()): v.append({"nome": NOME_CANAL.get(ns[k], ns[k]), "alcance": 1.0 - k * 0.05, "paga": 1.12 - k * 0.025, "meta": ["audiência", "prestígio", "retenção"][k % 3]})
	return v


static func decidir(m: Mundo, p: Dictionary, op: Dictionary) -> String:
	var s: Dictionary = m.series[p.serie]
	match p.acao:
		"vender":
			if s.fase != "oferta": return "A oferta do piloto já foi decidida."
			if op.canal == "":
				s.fase = "encerrada"
				return "O piloto foi para a gaveta."
			s.canal = op.canal
			s.licenca = op.lic
			s.alcance = op.alc
			s.meta_canal = op.get("meta", "audiência")
			_gravar(m, s)
			return "%s fechou %d episódios de %s." % [op.canal, s.eps, s.titulo]
		"renovar":
			if s.fase != "decisao": return "A renovação já foi decidida."
			if op.sim:
				s.temporada += 1
				s.licenca *= op.fator
				s.eps = op.get("eps", s.eps)
				s.canal = op.get("canal", s.canal)
				s.alcance = op.get("alc", s.alcance)
				s.meta_canal = op.get("meta", s.get("meta_canal", "audiência"))
				s.final_encomendado = op.get("final", false)
				for x in s.papeis: x.cache *= op.get("reajuste", 1.12)
				s.cansaco += 1.6 + s.temporada * 0.5
				_gravar(m, s)
				m.noticia("serie", "%s é renovada para a temporada %d." % [s.titulo, s.temporada], s.id)
				return "Temporada %d confirmada." % s.temporada
			s.fase = "encerrada"
			m.noticia("serie", "%s chega ao fim depois de %d temporada%s." % [s.titulo, s.temporada, "" if s.temporada == 1 else "s"], s.id)
			_fechar(m, s)
			return "A série terminou."
	return ""


static func _gravar(m: Mundo, s: Dictionary) -> void:
	s.fase = "producao"
	s.semana_fase = 0
	s.contrato = orcamento(s)
	var de := inicio(m, s)
	s.contrato.inicio = de
	s.contrato.estudio = m.estudio.nome
	_reservar(m, s, de, s.contrato.prazo, "Temporada %d" % s.temporada)
	if de > m.semana: m.noticia("serie", "A gravação de %s começa em %s para respeitar sua agenda." % [s.titulo, m.data_curta(de)], s.id, Fundador.ID)
	for p in s.papeis:
		if p.ator != Fundador.ID: m.compromisso(p.ator, de, de + int(s.contrato.prazo) - 1, s.titulo, s.id)


## Público de TV do mundo por época, em milhões de pessoas por episódio de um sucesso médio.
static func alcance_base(ano: float) -> float:
	return Banco.entre([[1950, 3.0], [1960, 12.0], [1975, 17.0], [1990, 16.0], [2005, 12.0], [2015, 9.0], [2027, 8.0]], ano)


## Quantos episódios vão ao ar por semana, inclusive na entrega de uma temporada inteira.
static func por_semana(s: Dictionary) -> int:
	if s.formato == "novela": return 6
	if s.formato == "dorama": return 2
	return int(s.eps) if s.get("maratona", false) else 1


## Nome fixo de cada episódio, sem repetir dentro da temporada.
static func nome_ep(s: Dictionary, temporada: int, k: int) -> String:
	if k == 0 and temporada == 1: return "Piloto"
	var l: Array = Banco.roteiros.episodios
	var passo: int = [7, 11, 13, 17, 19, 23][absi(hash(s.id + str(temporada))) % 6]
	return l[(absi(hash("%s|%d" % [s.id, temporada])) + k * passo) % l.size()]


## As semanas de uma novela antiga valiam seis capítulos cada. O histórico
## fica identificado e é expandido só ao retomar, sem repetir pagamento.
static func _migrar_novela(s: Dictionary, t: Dictionary) -> void:
	if s.formato != "novela" or t.has("eps"): return
	t.eps = s.eps
	t.estimados = t.aud.size() * 6
	for campo in ["aud", "notas"]:
		var antiga: Array = t.get(campo, [])
		t[campo] = []
		for x in antiga:
			for k in 6: t[campo].append(x)
	if t.has("virada"): t.virada.em *= 6


static func _episodio(m: Mundo, s: Dictionary) -> void:
	var t: Dictionary = s.temporadas[-1]
	_migrar_novela(s, t)
	var por := por_semana(s)
	var total := int(s.eps)
	var rumo: String = t.get("rumo", "casos")
	var notas: Array = t.get_or_add("notas", [])
	var astro := 0.0
	for p in s.papeis: astro = maxf(astro, m.fama_em(p.ator, s.get("pais", m.estudio.pais)) / 100.0)
	var mercado := alcance_base(m.ano_f()) * (0.3 + 2.6 * sqrt(m.fatia(s.get("pais", m.estudio.pais))))
	var base: float = mercado * s.get("alcance", 1.0) * (0.35 + pow(t.publico / 100.0, 1.7) * 1.7) * (0.75 + astro * 0.5) * {"casos": 1.04, "arco": 0.97, "risco": 0.99}[rumo]
	var pago := 0
	var b := biblia(s)
	var ritmo := 0.20 if s.formato == "novela" else 1.0
	for _i in por:
		var k: int = t.aud.size()
		if k >= total: break
		var pos := k / maxf(1.0, total - 1.0)
		var onda := (3.0 if k == 0 else 0.0) + (10.0 * pow(pos, 3.0) - 3.0 if rumo == "arco" else 0.0)
		var bloco := mini(2, k / ceili(total / 3.0))
		onda += 12.0 * (s.get("blocos", [1, 1, 1])[bloco] - 1.0)
		if k + 1 == b.risco: onda += m.rng.randfn(1.0, 13.0)
		if t.has("desvio") and pos >= 0.85: onda -= 11.0
		if b.gancho == "choque" and pos > 0.65: onda -= 5.0
		if b.gancho == "fechado" and pos > 0.75: onda += 4.0
		var nota := clampf(t.q + onda + m.rng.randfn(0.0, {"casos": 2.4, "arco": 3.0, "risco": 8.5}[rumo]), 4, 99)
		var vir: Dictionary = t.get("virada", {})
		if vir and int(vir.em) == k: nota = clampf(nota + vir.nota, 4, 99)
		if k == 0:
			t.aud.append(base * (1.05 if s.temporada > 1 else 0.85) * m.rng.randf_range(0.94, 1.06) * (1.27 if s.get("maratona", false) else 1.0))
		else:
			var boca: float = (t.publico * 0.6 + float(notas[-1]) * 0.4 - 62.0) / 900.0 * (2.0 if k < 8 else 1.0) * {"casos": 0.85, "arco": 1.35, "risco": 1.1}[rumo]
			if b.gancho == "choque": boca += 0.017 if pos < 0.65 else -0.025
			if t.has("desvio"): boca += 0.032 if pos < 0.7 else -0.047
			if s.formato == "antologia": boca += (base / maxf(0.05, t.aud[-1]) - 1.0) * 0.55
			var variacao := (boca + m.rng.randfn(0, 0.031)) * ritmo - (0.05 if s.get("maratona", false) else 0.0)
			t.aud.append(clampf(t.aud[-1] * (1.0 + variacao), 0.05, 3.1 * mercado))
			if vir and int(vir.em) == k: t.aud[-1] *= vir.pico
			elif vir and int(vir.em) + por == k: t.aud[-1] *= vir.fica / vir.pico
		notas.append(int(round(nota)))
		var concluiu := clampf(0.58 + nota * 0.004 - (0.06 if s.get("maratona", false) else 0.0), 0.42, 0.99)
		t.get_or_add("conclusao", []).append(concluiu)
		t.get_or_add("abandono", []).append(t.aud[-1] * (1.0 - concluiu))
		t.retencao = float(t.aud[-1]) / maxf(0.001, t.aud[0])
		pago += 1
		if k == 0 or k == 4 or (nota >= 92 or nota <= 25) and _i == 0:
			var bom := nota > 62
			var fr: Array = Banco.publico.serie["bom" if bom else "ruim"]
			m.postar(m.sortear(Banco.publico.contas[Critica.era(m.ano()).id]), String(m.sortear(fr)).format({"f": s.titulo}), s.id, int(t.aud[-1] * 300), int(t.aud[-1] * 40), "bom" if bom else "ruim")
	m.receber(s.licenca * pago)
	s.receita += s.licenca * pago
	t.receita = t.get("receita", 0.0) + s.licenca * pago
	t.media = t.aud.reduce(func(x, y): return x + y, 0.0) / t.aud.size()
	if s.formato == "novela" and not t.has("destaque") and t.aud.size() >= 6 and s.papeis.size() > 2:
		var p: Dictionary = s.papeis[2]
		if notas.max() > 56 or t.retencao > 1.0:
			t.destaque = {"nome": p.nome, "ator": p.ator, "em": t.aud.size()}
			m.noticia("serie", "A plateia de %s pede mais cenas de %s." % [s.titulo, p.nome], s.id)
	if t.aud.size() >= total:
		t.concluida = true
		var media: float = notas.reduce(func(x, y): return x + y, 0.0) / notas.size()
		t.publico = lerpf(t.publico, media, 0.65)
		t.critica = lerpf(t.critica, media, 0.4)
		s.temporada_em = m.semana
		if rumo == "risco": s.cansaco = maxf(0.0, s.cansaco - 3.0)
		_fim_de_temporada(m, s, t, mercado)


static func _fim_de_temporada(m: Mundo, s: Dictionary, t: Dictionary, base: float) -> void:
	for p in t.get("papeis", s.papeis):
		Trajetoria.publicado(m, p.ator, "tv/%s/%d" % [s.id, t.n], s.id, "%s · T%d" % [s.titulo, t.n], t.critica, t.publico, log(maxf(0.1, t.media / 6.0)), maxf(0.35, p.peso))
		m.soma_fama(p.ator, clampf((t.publico - 56.0) * 0.06 + log(maxf(0.1, t.media / 6.0)) * 1.2, -1.5, 5.0) * maxf(0.3, p.peso))
		if p.ator != Fundador.ID: m.mudar_relacao(p.ator, 3.0)
		var e := m.mexe(p.ator)
		if s.id not in e.filmes: e.filmes.append(s.id)
	if t.has("sai") and s.papeis.size() > 2: s.papeis.remove_at(int(t.sai))
	m.estudio.prestigio = clampf(m.estudio.prestigio + (t.critica - 58.0) * 0.045 * (1.1 - m.estudio.prestigio / 110.0), 1, 100)
	if s.formato in ["minisserie", "dorama"] or s.get("final_encomendado", false):
		s.fase = "encerrada"
		m.noticia("serie", "%s termina com média de %s de espectadores." % [s.titulo, Mundo.gente_txt(t.media)], s.id)
		_fechar(m, s)
		return
	s.fase = "decisao"
	var objetivo: String = s.get("meta_canal", "audiência")
	var quer: bool = t.media > base * 0.60
	if objetivo == "prestígio": quer = t.critica >= 65
	if objetivo == "retenção": quer = t.retencao >= 0.84
	var op := []
	var cache := clampf(1.04 + t.media / maxf(0.1, base) * 0.07, 1.05, 1.24)
	if quer:
		op.append(_proposta(m, s, "Renovar", s.eps, 1.12 if t.media > base else 1.04, cache))
		if s.eps >= 6: op.append(_proposta(m, s, "Encurtar", ceili(s.eps * 0.6), 1.16, cache * 0.86))
	else:
		t.cancelada = true
		m.noticia("serie", "%s cancela %s. Outros canais ainda podem levar a série." % [s.canal, s.titulo], s.id)
	for c in canais(m):
		if c.nome != s.canal and (quer or t.critica >= 45 or t.retencao >= 0.64):
			var oferta := _proposta(m, s, "Trocar de canal", s.eps, 0.92 if quer else 0.78, cache)
			oferta.canal = c.nome
			oferta.alc = c.alcance
			oferta.meta = c.meta
			oferta.det = "%s · %s" % [String(c.nome).left(18), m.dinheiro(oferta.saldo)]
			op.append(oferta)
			break
	if quer or t.retencao > 0.43:
		op.append(_proposta(m, s, "Final encomendado", 2, 1.15, 0.42, true))
	op.append({"t": "Encerrar a série", "det": "Preservar o fim e vender reprises", "sim": false, "fator": 1.0, "custo": 0.0})
	m.pendencias.append({"tipo": "serie", "serie": s.id, "acao": "renovar", "titulo": s.titulo,
		"texto": "%s %s pela meta de %s. Elenco pede reajuste de %d%% na temporada cheia. Os valores mostram o saldo previsto após produção e cachês." % [s.canal, "quer renovar" if quer else "cancelou", objetivo, roundi((cache - 1) * 100)], "opcoes": op})


static func _proposta(m: Mundo, s: Dictionary, nome: String, n: int, fator: float, ajuste: float, fim := false) -> Dictionary:
	var sim := s.duplicate()
	sim.eps = n
	var orc := orcamento(sim)
	var saldo: float = n * s.licenca * fator - orc.total - orc.elenco * (ajuste - 1.0)
	return {"t": nome, "det": "%d ep. · %s" % [n, m.dinheiro(saldo)], "custo": 0.0, "sim": true, "eps": n,
		"fator": fator, "reajuste": ajuste, "final": fim, "saldo": saldo}


## Reprises e licenças valem mais quando há muitos episódios.
static func _fechar(m: Mundo, s: Dictionary) -> void:
	if s.temporadas.is_empty() or s.has("reprises"): return
	var n := 0
	for t in s.temporadas: n += t.get("eps", s.eps)
	var v: float = s.custo_ep * n * clampf(0.08 + n / 500.0, 0.08, 0.35) * (s.temporadas[-1].publico / 65.0)
	s.reprises = v
	if v > 0.0: m.recebiveis.append({"filme": s.id, "valor": v / 104.0, "semanas": 104})


# ---------------------------------------------------------------- o que passa na TV

static var _reais := {}   ## ano -> linhas das séries reais no ar


## Séries reais e inventadas no ar no ano, no formato de obra.
static func no_ar(m: Mundo, ano: int) -> Array:
	if not _reais.has(ano):
		var v := PackedInt32Array()
		for i in Banco.S.size():
			var s: Array = Banco.S[i]
			var de := int(s[3])
			var ate := int(s[4]) if int(s[4]) > 0 else de + clampi(int(s[12]) - 1, 0, 12)
			if de <= ano and ate >= ano: v.append(i)
		_reais[ano] = v
	var l := []
	for i in _reais[ano]: l.append(real(m, i))
	for a in m.tv: for o in m.tv[a]: if o.ano <= ano and o.fim >= ano: l.append(o)
	return l


## Audiência de uma série na semana, em milhões, com a oscilação normal de quem está no ar.
static func audiencia(m: Mundo, o: Dictionary, semana_: int) -> float:
	var forca: float = o.get("audiencia", 2.0) / 9.0 * alcance_base(m.ano_f())
	return forca * (1.0 + 0.16 * sin(semana_ * 0.55 + absi(hash(o.id)) % 60)) * (1.0 + 0.1 * sin(semana_ * 1.7 + absi(hash(o.id)) % 17))


## Ranking da semana: [[obra, audiência em milhões, é minha]].
static func parada(m: Mundo, quantos := 20, iso := "") -> Array:
	var v := []
	for o in no_ar(m, m.ano()):
		if iso != "" and o.pais != iso: continue
		v.append([o, audiencia(m, o, m.semana), false])
	for s in m.series.values():
		if (s.fase == "no_ar" or s.get("temporada_em", -1) == m.semana) and s.temporadas[-1].aud and (iso == "" or iso == m.estudio.pais): v.append([obra(m, s), s.temporadas[-1].aud[-1], true])
	v.sort_custom(func(a, b): return a[1] > b[1])
	return v.slice(0, quantos)


## De 2027 em diante a TV também precisa de séries novas: o jogo inventa a safra do ano com quem está na ativa.
static func gerar_ano(m: Mundo, ano: int) -> void:
	if ano <= Rivais.ULTIMO_REAL or m.tv.has(ano): return
	var astros := Elenco.procurar(m, {"cargo": "ator", "fama_min": 18.0, "quantos": 700})
	var cria := Elenco.procurar(m, {"cargo": "roteiro", "fama_min": 8.0, "quantos": 260})
	var cs := canais(m)
	var atores := Rivais.por_pais(m, astros)
	var autores := Rivais.por_pais(m, cria)
	var v := []
	for k in 46:
		var iso: String = m.sortear(["US", "US", "US", "GB", "KR", "KR", "BR", "JP", "ES", "FR", "IN", "TR", "MX", "DE", "IT"]) if k > 5 else m.estudio.pais
		var dali: Array = atores.get(iso, [])
		if dali.size() < 3: continue
		var el := []
		for j in m.rng.randi_range(3, 5):
			var a: String = dali[int(pow(m.rng.randf(), 1.4) * dali.size())]
			if a not in el: el.append(a)
		var g: String = m.sortear(["drama", "drama", "comedia", "comedia", "policial", "suspense", "romance", "fantasia", "ficcao", "historico", "terror", "acao"])
		var autor: Array = autores.get(iso, [])
		var r := {"genero": g, "loc": m.sortear(Banco.locacoes).id, "pais": iso, "papeis": Nomes.dupla(m, iso)}
		var q := clampf(m.rng.randfn(64.0, 14.0), 22, 97)
		v.append({"id": m.novo_id("v"), "serie": true, "real": false, "meu": false, "titulo": Nomes.serie(m.rng, r, ano), "ano": ano, "fim": ano + (0 if q < 48 else m.rng.randi_range(0, 5)), "semana": 0, "semana_abs": m.semana_abs(ano, 0), "genero": g, "genero2": "", "elenco": el, "diretor": m.sortear(autor) if autor else "",
			"critica": float(int(q)), "bil": 0.0, "est": false, "pais": iso, "estudio": m.sortear(cs).nome if iso in ["US", m.estudio.pais] else "Netflix", "n": 20, "lingua": Banco.paises[iso].lingua, "eps": [8, 10, 10, 13, 22][m.rng.randi() % 5], "temporadas": 1, "dur": 0,
			"audiencia": (1.5 + pow(q / 100.0, 2.0) * 10.0) * exp(m.rng.randfn(0.0, 0.5)) * (1.0 if iso == "US" else 0.35 + 2.0 * m.fatia(iso))})
	m.tv[ano] = v
	for o in v: m._obras[o.id] = o
