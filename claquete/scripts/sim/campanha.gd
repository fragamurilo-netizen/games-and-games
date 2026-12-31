class_name Campanha
extends RefCounted
## A campanha "Sete Latas" e o primeiro filme guiado. Cada lata é uma carreira curta, numa época e num lugar, com objetivos
## que apresentam um pedaço do jogo. O texto mora em data/campanha.json; aqui ficam as regras de cada objetivo, o preparo do
## mundo e o que a pessoa ganha. O que foi conquistado vale para todas as partidas e fica em user://campanha.cfg.

static var ARQ := "user://campanha.cfg"     ## os testes trocam por outro
const VAGA := "campanha"                    ## a lata em andamento tem vaga própria: a carreira livre não é tocada
const GUIA := "guia"                        ## o primeiro filme guiado de uma carreira livre: mesma lista da lata 1, sem prêmio

static var _dados := {}
static var _cfg: ConfigFile


# ---------------------------------------------------------------- o texto

static func dados() -> Dictionary:
	if _dados.is_empty(): _dados = JSON.parse_string(FileAccess.get_file_as_string("res://data/campanha.json"))
	return _dados


static func latas() -> Array:
	return dados().latas


static func lata(id: String) -> Dictionary:
	if id == GUIA: return dados().guia
	for l in latas(): if l.id == id: return l
	return {}


static func numero(id: String) -> int:
	for i in latas().size(): if latas()[i].id == id: return i + 1
	return 0


# ---------------------------------------------------------------- o que já foi conquistado

static func _abre() -> ConfigFile:
	if _cfg == null:
		_cfg = ConfigFile.new()
		_cfg.load(ARQ)
	return _cfg


## Os testes trocam o arquivo e pedem para ler de novo.
static func esquece() -> void:
	_cfg = null


static func feita(id: String) -> Dictionary:
	return _abre().get_value("latas", id, {})


static func estrelas_de(id: String) -> int:
	return int(feita(id).get("estrelas", 0))


static func total_estrelas() -> int:
	var n := 0
	for l in latas(): n += estrelas_de(l.id)
	return n


## A primeira lata está sempre aberta; cada uma destrava a seguinte.
static func aberta_para_jogar(id: String) -> bool:
	var i := numero(id)
	return i == 1 or (i > 1 and estrelas_de(latas()[i - 2].id) > 0)


static func completa() -> bool:
	return latas().all(func(l): return estrelas_de(l.id) > 0)


## Heranças que a pessoa já ganhou e pode levar para uma carreira livre.
static func herancas() -> Array:
	var v := []
	for l in latas(): if estrelas_de(l.id) > 0 and l.get("heranca", "") != "": v.append(l.heranca)
	return v


static func guia_feito() -> bool:
	return bool(_abre().get_value("geral", "guia", false)) or estrelas_de(latas()[0].id) > 0


static func marca_guia() -> void:
	_abre().set_value("geral", "guia", true)
	_cfg.save(ARQ)


static func viu(chave: String) -> bool:
	return bool(_abre().get_value("vistos", chave, false))


static func marca_visto(chave: String) -> void:
	_abre().set_value("vistos", chave, true)
	_cfg.save(ARQ)


# ---------------------------------------------------------------- a lata aberta numa partida

## O estado da lata nesta partida; vazio numa carreira livre sem guia.
static func de(m: Mundo) -> Dictionary:
	return m.estudio.get("campanha", {}) if m else {}


## Há lata ou guia em andamento?
static func ativa(m: Mundo) -> bool:
	var c := de(m)
	return not c.is_empty() and not c.get("fechada", false)


## É uma lata da campanha (e não o guia de uma carreira livre)?
static func e_lata(m: Mundo) -> bool:
	return de(m).get("cap", GUIA) != GUIA and not de(m).is_empty()


## Liga o guia do primeiro filme numa carreira livre.
static func ligar_guia(m: Mundo) -> void:
	m.estudio.campanha = _estado(m, GUIA)


static func _estado(m: Mundo, id: String) -> Dictionary:
	return {"cap": id, "feitos": {}, "cont": {}, "inicio": m.semana, "caixa0": m.estudio.caixa, "filmes0": m.filmes.keys(), "exec0": m.diretoria.get("equipe", []).size(), "pronta": false, "fechada": false, "vistos": []}


## Monta a partida de uma lata: lugar, época, casa, regras e o que já vem andando.
static func comecar(id: String, semente := 0) -> Mundo:
	var l := lata(id)
	if l.is_empty(): return null
	var dado := Sorteio.novo_dado(int(l.get("semente", 7)) + numero(id) * 101)
	var s := Sorteio.estudio(dado, {"ano": int(l.ano), "cidade": l.cidade, "bastidor": 0})
	var opt: Dictionary = s.opt
	opt.civil = l.quem
	opt.artistico = l.quem
	if l.has("pronomes"): opt.pronomes = l.pronomes
	opt.capital = "proprio"
	opt.sala = l.porte == "sala"
	opt.selo = l.get("selo", "")
	opt.lema = l.get("lema", opt.lema)
	opt.editorial = l.get("editorial", opt.editorial)
	opt.ambicao = l.titulo
	opt.historia = l.get("historia", opt.historia)
	opt.historia_alternativa = true
	opt.rivais = bool(l.get("rivais", false))
	var regras := Regras.sessao("normal")
	regras.merge(l.get("regras", {}), true)
	regras.guia = false
	regras.sessao = "livre"
	opt.regras = regras
	var m := Mundo.novo(l.casa, "independente" if opt.sala else l.porte, int(l.ano), s.onde.iso, semente if semente else int(l.get("semente", 7)), 0, opt)
	for p in l.get("preparo", []): _prepara(m, p)
	m.estudio.campanha = _estado(m, id)
	m.noticias.clear()
	m.noticia("estudio", "%s, %d. %s." % [Sedes.nome(l.cidade), m.ano(), l.titulo])
	return m


## Um passo do preparo: a lata pode começar com um filme já em andamento.
static func _prepara(m: Mundo, p: Dictionary) -> void:
	match String(p.o):
		"filme":
			var rs := Assistente.historias(m)
			if rs.is_empty(): rs = m.roteiros.duplicate()
			if p.get("por", "") == "comercial": rs.sort_custom(func(a, b): return a.leitura.comercial + a.leitura.geral * 0.5 > b.leitura.comercial + b.leitura.geral * 0.5)
			for g in p.get("generos", []):
				var do_genero := rs.filter(func(r): return r.genero == g)
				if do_genero:
					rs = do_genero
					break
			if rs.is_empty(): return
			var f := m.comprar_roteiro(rs[0].id)
			if f.is_empty(): return
			if p.get("ate", "") == "": return
			Assistente._verba(m, f)
			m.escalar_tudo(f)
			if Producao.falta(f): m.escalar_tudo(f)
			if p.ate == "equipe": return
			if not m.sinal_verde(f): return
			var limite := 80
			while f.fase != p.ate and f.fase in ["pre", "filmagem", "pos"] and limite > 0:
				limite -= 1
				while not m.pendencias.is_empty(): m.decidir(Assistente.escolha(m, m.pendencias[0]) if m.pendencias[0].tipo in ["producao", "janela", "campanha"] else 0)
				if not m.avancar(): break
			while not m.pendencias.is_empty(): m.decidir(0)
		"semanas":
			for i in int(p.n):
				while not m.pendencias.is_empty(): m.decidir(0)
				if not m.avancar(): break
		"caixa":
			m.estudio.caixa = maxf(m.estudio.caixa, float(p.v) * m.indice() * (0.04 + 0.96 * Banco.custo_pais(m.estudio.pais)))
		"olheiro":
			if m.olheiros.equipe.is_empty() and not m.olheiros.candidatos.is_empty():
				var s: Dictionary = m.olheiros.candidatos.pop_front()
				s.desde = m.semana
				m.olheiros.equipe.append(s)


# ---------------------------------------------------------------- objetivos

## A tela conta o que a simulação não vê: um lugar visitado, um botão usado.
static func evento(m: Mundo, k: String, n := 1) -> void:
	if m == null or not ativa(m): return
	var c: Dictionary = m.estudio.campanha
	c.cont[k] = int(c.cont.get(k, 0)) + n


static func contou(m: Mundo, k: String) -> int:
	return int(de(m).get("cont", {}).get(k, 0))


## Os filmes que contam para a lata: os que nasceram nela e os que ela já trouxe em andamento.
static func _filmes(m: Mundo) -> Array:
	return m.meus().filter(func(f): return f.fase != "cancelado")


## Cada objetivo é uma pergunta à partida. Devolve [cumprido, progresso em texto].
static func _vale(m: Mundo, o: Dictionary) -> Array:
	var c := de(m)
	var alvo := float(o.get("alvo", 1))
	var fs := _filmes(m)
	var ls := m.lancados()
	match String(o.tipo):
		"evento":
			var n := contou(m, o.chave)
			return [n >= int(alvo), "%d de %d" % [mini(n, int(alvo)), int(alvo)] if alvo > 1 else ""]
		"compra":
			var n: int = fs.filter(func(f): return f.id not in c.filmes0).size()
			return [n >= int(alvo), ""]
		"equipe": return [fs.any(func(f): return f.fase != "desenvolvimento" or Producao.falta(f).is_empty()), ""]
		"sinal": return [fs.any(func(f): return f.fase != "desenvolvimento"), ""]
		"pronto": return [fs.any(func(f): return f.fase in ["pronto", "cartaz", "catalogo"]), ""]
		"data": return [fs.any(func(f): return f.data >= 0 or f.lancado >= 0), ""]
		"estreia": return [ls.size() >= int(alvo), "%d de %d" % [mini(ls.size(), int(alvo)), int(alvo)] if alvo > 1 else ""]
		"critica":
			var melhor := 0.0
			for f in ls: melhor = maxf(melhor, f.critica)
			return [melhor >= alvo, "a melhor até agora: %d" % int(melhor) if ls else ""]
		"publico":
			var melhor := 0.0
			for f in ls: melhor = maxf(melhor, f.publico_nota)
			return [melhor >= alvo, "a melhor até agora: %d" % int(melhor) if ls else ""]
		"renda":
			var melhor := 0.0
			for f in ls: melhor = maxf(melhor, f.bilheteria / maxf(0.0001, Producao.custo_total(f)))
			return [melhor >= alvo, ("até agora: %.1f vez o custo" % melhor).replace(".", ",") if ls else ""]
		"decisoes":
			var n := contou(m, "decisao:producao")
			return [n >= int(alvo), "%d de %d" % [mini(n, int(alvo)), int(alvo)]]
		"janela": return [contou(m, "decisao:janela") >= 1, ""]
		"teste": return [fs.any(func(f): return not f.testado.is_empty()), ""]
		"corte": return [fs.any(func(f): return f.corte.get("seu", false)), ""]
		"capa":
			var melhor := 0.0
			for f in fs: melhor = maxf(melhor, f.capa_nota)
			return [melhor >= alvo, "a melhor capa: %d" % int(melhor) if melhor > 0.0 else ""]
		"trailer": return [fs.any(func(f): return not Trailer.publicado(f).is_empty()), ""]
		"olheiro": return [contou(m, "missao") >= 1 or m.olheiros.equipe.any(func(s): return not s.missao.is_empty()), ""]
		"relatorio":
			var n: int = m.olheiros.relatorios.size()
			return [n >= int(alvo), ""]
		"teste_camera": return [m.vivos.values().any(func(e): return e.get("testado", false)), ""]
		"revelacao":
			var n: int = m.olheiros.casa.size()
			return [n >= int(alvo), "%d de %d" % [mini(n, int(alvo)), int(alvo)] if alvo > 1 else ""]
		"cria_no_filme": return [fs.any(func(f): return f.fase != "desenvolvimento" and Producao.gente(f).any(func(id): return m.olheiros.casa.has(id))), ""]
		"cria_estreou": return [ls.any(func(f): return Producao.gente(f).any(func(id): return m.olheiros.casa.has(id) or id in c.cont.get("crias", []))), ""]
		"festival": return [fs.any(func(f): return f.festival != "" and f.get("fest_fase", "") != "retirado"), ""]
		"selecao": return [fs.any(func(f): return f.get("fest_fase", "") in ["selecionado", "exibido", "sessao"] or f.get("fest_selecionado", false)), ""]
		"premio":
			var n := 0
			for f in fs: n += f.premios.size()
			return [n >= int(alvo), ""]
		"serie": return [m.series.size() >= 1, ""]
		"piloto": return [m.series.values().any(func(s): return s.fase != "desenvolvimento"), ""]
		"serie_vendida": return [m.series.values().any(func(s): return s.fase in ["producao", "no_ar", "decisao"] or not s.temporadas.is_empty()), ""]
		"no_ar": return [m.series.values().any(func(s): return s.fase in ["no_ar", "decisao"] or not s.temporadas.is_empty()), ""]
		"renovada": return [m.series.values().any(func(s): return int(s.get("temporada", 1)) > 1), ""]
		"selo": return [Selo.tem(m), ""]
		"executivo":
			var n: int = m.diretoria.equipe.size() - int(c.get("exec0", 0))
			return [n >= int(alvo), "%d de %d" % [mini(n, int(alvo)), int(alvo)] if alvo > 1 else ""]
		"sequencia": return [fs.any(func(f): return int(f.get("parte", 1)) >= 2 or f.get("sequencia", false)), ""]
		"prestigio": return [m.estudio.prestigio >= alvo, "agora: %d" % int(m.estudio.prestigio)]
		"caixa": return [m.estudio.caixa >= float(c.get("caixa0", 0.0)) * alvo, ""]
		"lucro": return [fs.any(func(f): return f.lancado >= 0 and m.lucro(f) > 0.0), ""]
		"tempo": return [m.semana > int(c.inicio), ""]
	return [false, ""]


## Os objetivos da lata desta partida, com o que já foi cumprido. Na ordem em que a pessoa deve olhar.
static func objetivos(m: Mundo) -> Array:
	var c := de(m)
	if c.is_empty(): return []
	var v := []
	for o in lata(c.cap).objetivos:
		var r := _vale(m, o)
		var feito: bool = c.feitos.has(o.id) or r[0]
		v.append(o.merged({"feito": feito, "quanto": "" if feito else r[1]}, true))
	return v


## O primeiro objetivo principal que falta; vazio quando a lata está pronta.
static func proximo(m: Mundo) -> Dictionary:
	for o in objetivos(m): if not o.feito and not o.get("bonus", false): return o
	return {}


## Confere a partida e devolve os objetivos cumpridos agora. Uma vez cumprido, fica cumprido.
static func conferir(m: Mundo) -> Array:
	if not ativa(m): return []
	var c: Dictionary = m.estudio.campanha
	var novos := []
	var em_ordem: bool = lata(c.cap).get("em_ordem", false)
	for o in lata(c.cap).objetivos:
		if c.feitos.has(o.id): continue
		if _vale(m, o)[0]:
			c.feitos[o.id] = m.semana
			novos.append(o)
		elif em_ordem and not o.get("bonus", false): break     # no guia, um passo de cada vez
	for id in m.olheiros.get("casa", {}):
		if id not in c.cont.get_or_add("crias", []): c.cont.crias.append(id)
	if not c.pronta and pronta(m): c.pronta = true
	return novos


## Todos os objetivos principais cumpridos.
static func pronta(m: Mundo) -> bool:
	var c := de(m)
	if c.is_empty(): return false
	return lata(c.cap).objetivos.all(func(o): return o.get("bonus", false) or c.feitos.has(o.id))


static func estrelas(m: Mundo) -> int:
	var c := de(m)
	if not pronta(m): return 0
	var n := 1
	for o in lata(c.cap).objetivos: if o.get("bonus", false) and c.feitos.has(o.id): n += 1
	return mini(3, n)


static func semanas_usadas(m: Mundo) -> int:
	return m.semana - int(de(m).get("inicio", 0))


## Semanas que faltam para a lata emperrar; -1 quando não tem prazo.
static func prazo(m: Mundo) -> int:
	var c := de(m)
	var p := int(lata(c.get("cap", "")).get("prazo", 0))
	return maxi(0, p - semanas_usadas(m)) if p > 0 else -1


## A lata emperrou: o prazo acabou ou a casa fechou sem os objetivos principais.
static func perdeu(m: Mundo) -> bool:
	return e_lata(m) and ativa(m) and not pronta(m) and (m.fim != "" or prazo(m) == 0)


## O filme que representa a lata: o mais bem recebido dos lançados, ou o que estiver mais adiantado.
static func filme_da_lata(m: Mundo) -> Dictionary:
	var ls := m.lancados()
	if ls:
		ls.sort_custom(func(a, b): return a.critica + a.publico_nota > b.critica + b.publico_nota)
		return ls[0]
	var fs := _filmes(m)
	fs.sort_custom(func(a, b): return Producao.FASES.find(a.fase) > Producao.FASES.find(b.fase))
	return fs[0] if fs else {}


## Fecha a lata: grava as estrelas, o cartaz e a herança. Devolve o que a pessoa ganhou.
static func fechar(m: Mundo) -> Dictionary:
	var c: Dictionary = m.estudio.campanha
	var l := lata(c.cap)
	var n := estrelas(m)
	c.fechada = true
	if c.cap == GUIA:
		marca_guia()
		return {"estrelas": n, "guia": true}
	var antes := feita(c.cap)
	var f := filme_da_lata(m)
	var ficha := {"estrelas": maxi(n, int(antes.get("estrelas", 0))), "semanas": semanas_usadas(m), "quando": int(Time.get_unix_time_from_system()),
		"titulo": f.get("titulo", ""), "capa": Cartaz.de(m, f).duplicate(true) if f else {}, "critica": int(f.get("critica", 0)), "renda": m.dinheiro(f.get("bilheteria", 0.0)) if f else "", "ano": m.ano(), "casa": m.estudio.nome}
	if int(antes.get("estrelas", 0)) > n and antes.get("titulo", "") != "":      # a melhor sessão fica na parede
		for k in ["titulo", "capa", "critica", "renda", "semanas"]: ficha[k] = antes[k]
	_abre().set_value("latas", c.cap, ficha)
	_cfg.save(ARQ)
	return {"estrelas": n, "melhor": ficha.estrelas, "primeira": antes.is_empty(), "heranca": l.get("heranca", "") if antes.is_empty() else "", "filme": f, "fim": completa() and antes.is_empty() and numero(c.cap) == latas().size()}


## Apaga o que foi conquistado. Só o menu chama, depois de confirmar.
static func recomecar() -> void:
	_cfg = ConfigFile.new()
	_cfg.save(ARQ)
	if Mundo.existe(VAGA): Mundo.apagar(VAGA)
