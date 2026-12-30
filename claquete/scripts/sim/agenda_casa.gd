class_name AgendaCasa
extends RefCounted
## O calendário da casa: o que já aconteceu e o que está marcado, semana a semana. Só lê a partida, nunca sorteia nem muda nada.

## tipo: [nome na legenda, ícone, tinta sobre papel]
const TIPOS := {
	"estreia": ["Estreia sua", "claquete", Color("b3261e")],
	"filme": ["Etapa de filme", "rolo", Color("a3540f")],
	"serie": ["Série", "tv", Color("6a3a94")],
	"pessoal": ["Sua agenda", "estrela", Color("a8325f")],
	"premio": ["Prêmio", "trofeu", Color("84600a")],
	"festival": ["Festival", "globo", Color("1d5f85")],
	"prazo": ["Prazo", "relogio", Color("23683a")],
	"rival": ["Estreia rival", "fogo", Color("6b5238")],
	"casa": ["Da casa", "casa", Color("7a4a1c")],
	"historia": ["Na história", "jornal", Color("4a4650")]}
const ALCANCE_RIVAL := 30      ## as casas concorrentes só anunciam as próximas semanas


## Tudo o que cai entre as duas semanas, inclusive. Cada marca: {s, t, nome, curto, det, peso, miudo, lugar, aba, filme}.
## As miúdas aparecem na ficha da semana, mas não ocupam a folha do ano.
static func marcados(m: Mundo, de: int, ate: int) -> Array:
	var v := []
	_filmes(m, v)
	_cerimonias(m, v, de, ate)
	_festivais(m, v, de, ate)
	_series(m, v)
	_pessoal(m, v)
	_prazos(m, v)
	if ate > m.semana: _rivais(m, v, ate)
	_casa(m, v, de, ate)
	v = v.filter(func(x): return x.s >= de and x.s <= ate)
	v.sort_custom(func(a, b): return a.s < b.s if a.s != b.s else (a.peso > b.peso if a.peso != b.peso else a.nome < b.nome))
	return v


static func _marca(v: Array, s: int, t: String, nome: String, curto: String, det: String, peso: float, op := {}) -> void:
	var x := {"s": s, "t": t, "nome": nome, "curto": curto, "det": det, "peso": peso, "miudo": false, "lugar": "", "aba": "", "filme": ""}
	x.merge(op, true)
	v.append(x)


# ---------------------------------------------------------------- os filmes da casa

## Quando cada etapa do filme acaba, se nada atrasar: [[etapa que começa, semana]].
static func etapas(m: Mundo, f: Dictionary) -> Array:
	var i := Producao.FASES.find(f.fase)
	if i < 0: return []
	var v := []
	var s: int = m.semana + maxi(1, int(f.prazo[f.fase]) - int(f.semana_fase))
	for k in range(i, 3):
		if k > i: s += int(f.prazo[Producao.FASES[k]])
		v.append([["filmagem", "pos", "pronto"][k], s])
	return v


static func _filmes(m: Mundo, v: Array) -> void:
	for f in m.meus():
		var op := {"filme": f.id, "lugar": "filmes"}
		for e in etapas(m, f):
			match e[0]:
				"filmagem": _marca(v, e[1], "filme", "Começam as filmagens de %s" % f.titulo, "Filmar %s" % f.titulo, "%s de set, se nada atrasar." % Mundo.semanas_txt(int(f.prazo.filmagem)), 72, op)
				"pos": _marca(v, e[1], "filme", "Último dia de filmagem de %s" % f.titulo, "Fim do set: %s" % f.titulo, "Daí em diante o filme é da montagem.", 71, op)
				"pronto": _marca(v, e[1], "filme", "%s fica pronto" % f.titulo, "Pronto: %s" % f.titulo, "Hora de marcar a estreia, ou de tentar um festival antes.", 74, op)
		if f.fase == "pronto" and int(f.data) > m.semana:
			_marca(v, int(f.data), "estreia", "Estreia de %s" % f.titulo, f.titulo, "O filme chega às salas nesta semana.", 100, {"filme": f.id, "lugar": "mercado"})
		elif int(f.lancado) >= 0:
			_marca(v, int(f.lancado), "estreia", "Estreia de %s" % f.titulo, f.titulo, "Rendeu %s até aqui." % m.dinheiro(f.bilheteria) if f.bilheteria > 0.0 else "Chegou às salas.", 100, {"filme": f.id, "lugar": "mercado"})


# ---------------------------------------------------------------- prêmios e festivais

static func _anos(m: Mundo, de: int, ate: int) -> Array:
	return range(m.ano0 + floori(de / 52.0), m.ano0 + floori(ate / 52.0) + 1)


static func _cerimonias(m: Mundo, v: Array, de: int, ate: int) -> void:
	for c in Banco.cerimonias:
		for a in _anos(m, de, ate):
			if a < int(c.desde): continue
			var s := m.semana_abs(a, int(c.semana))
			var ganhos := 0
			var quem := ""
			if s <= m.semana:
				for o in m.filmes.values() + m.series.values():
					var n: int = o.get("premios", []).filter(func(p): return p.size() > 3 and p[3] == c.id and int(p[2]) == a).size()
					if n: ganhos += n; quem = o.titulo
			var det := "%s, %d categorias." % [Banco.pais(c.iso), Premios.categorias(c, a).size()]
			if ganhos: det = "A casa levou %d prêmio%s, com %s." % [ganhos, "" if ganhos == 1 else "s", quem]
			_marca(v, s, "premio", str(c.nome), ("%s: %d" % [c.nome, ganhos]) if ganhos else str(c.nome), det, 92.0 if ganhos else 40.0 + float(c.peso) * 0.2, {"lugar": "premios", "miudo": ganhos == 0 and float(c.peso) < 78.0 and c.iso != m.estudio.pais})


static func _festivais(m: Mundo, v: Array, de: int, ate: int) -> void:
	for c in Banco.festivais:
		for a in _anos(m, de, ate):
			if a < int(c.desde): continue
			var s := m.semana_abs(a, int(c.semana))
			var meu := {}
			if s >= m.semana and s - m.semana < 52:
				for f in m.meus(): if f.get("festival", "") == c.id and f.get("fest_fase", "") in ["inscrito", "selecionado"]: meu = f
			var foi := {}
			if s <= m.semana:
				for f in m.meus(): if f.get("circuito", []).any(func(x): return x.fest == c.id and int(x.s) == s): foi = f
			var det := "%s. Quem gosta de %s sai na frente." % [Banco.pais(c.iso), Banco.genero(c.bom[0]).to_lower()] if c.get("bom", []) else str(Banco.pais(c.iso)) + "."
			if meu: det = "%s está %s." % [meu.titulo, "na seleção" if meu.fest_fase == "selecionado" else "inscrito e espera a seleção"]
			elif foi: det = "%s passou por aqui." % foi.titulo
			elif s - m.semana > 3: det += " Inscrições até %s." % m.data_curta(s - 4)
			_marca(v, s, "festival", str(c.nome), "%s: %s" % [str(c.nome).trim_prefix("Festival de "), (meu if meu else foi).titulo] if meu or foi else str(c.nome).trim_prefix("Festival de "), det, 88.0 if meu or foi else 30.0 + float(c.peso) * 0.2,
				{"lugar": "viagens", "miudo": not meu and not foi and float(c.peso) < 90.0 and c.iso != m.estudio.pais})


# ---------------------------------------------------------------- séries, agenda pessoal e prazos

static func _series(m: Mundo, v: Array) -> void:
	for s in m.series.values():
		if s.get("fase", "") == "piloto": _marca(v, m.semana + maxi(1, 5 - int(s.semana_fase)), "serie", "O piloto de %s fica pronto" % s.titulo, "Piloto: %s" % s.titulo, "Os canais assistem e fazem propostas.", 73, {"lugar": "series"})
		elif s.get("fase", "") == "producao" and s.get("contrato", {}):
			var espera: int = 4 + Series.acumulo(s) if s.formato == "novela" else int(s.contrato.prazo)
			var sai: int = maxi(m.semana, int(s.contrato.get("inicio", m.semana))) + maxi(1, espera - int(s.semana_fase))
			_marca(v, sai, "serie", "%s vai ao ar" % s.titulo, "No ar: %s" % s.titulo, "Temporada %d em %s." % [int(s.temporada), s.canal], 82, {"lugar": "series"})
		if s.has("estreou"): _marca(v, int(s.estreou), "serie", "%s estreia na TV" % s.titulo, s.titulo, "O primeiro episódio foi ao ar.", 82, {"lugar": "series"})


static func _pessoal(m: Mundo, v: Array) -> void:
	if m.fundador.is_empty(): return
	for c in m.vivo(Fundador.ID).get("agenda", []):
		if m.filmes.has(str(c.filme)): continue   # as etapas do próprio filme já estão na folha
		if int(c.de) > m.semana: _marca(v, int(c.de), "pessoal", "Seu trabalho em %s começa" % c.txt, str(c.txt), "Vai até %s." % m.data_curta(int(c.ate)), 80, {"lugar": "fundador"})
		if int(c.ate) >= m.semana: _marca(v, int(c.ate), "pessoal", "Seu trabalho em %s termina" % c.txt, "Fim: %s" % c.txt, "A sua agenda volta a ficar livre.", 60, {"lugar": "fundador"})
	for x in m.fundador.get("agencia", {}).get("ativos", []):
		if x.estado == "oferta": _marca(v, int(x.prazo), "prazo", "Responder ao convite para %s" % x.titulo, "Convite: %s" % x.titulo, "Depois disso a vaga vai para outra pessoa.", 84, {"lugar": "fundador"})


static func _prazos(m: Mundo, v: Array) -> void:
	for x in Assistente.promessas(m): _marca(v, int(x.ate), "prazo", str(x.titulo), "Promessa vence", str(x.txt), 83, {"lugar": "elenco"})
	for s in m.olheiros.equipe:
		if s.missao: _marca(v, int(s.missao.fim), "prazo", "%s volta de viagem" % s.nome, "%s volta" % s.nome, "Busca %s." % Banco.no_pais(s.missao.iso), 50, {"lugar": "olheiros"})
	for x in m.diretoria.get("vagas", []):
		if int(x.ate) >= m.semana: _marca(v, int(x.ate), "prazo", "Escolher quem fica com a vaga de %s" % str(Diretoria.CARGOS[x.cargo][0]).to_lower(), "Vaga na diretoria", "Três finalistas esperam a sua resposta.", 78, {"lugar": "diretoria"})
	if Selo.tem(m):
		for x in m.estudio.selo.casa: _marca(v, int(x.ate), "prazo", "Acaba o contrato de %s com a casa" % m.pessoa(x.id).nome, "Contrato: %s" % m.pessoa(x.id).nome, "Dá para assinar de novo em Meu selo.", 62, {"lugar": "selo"})


# ---------------------------------------------------------------- o mundo lá fora

## De cada semana cheia entra só a maior aposta das outras casas, e a ficha conta quantas mais há.
static func _rivais(m: Mundo, v: Array, ate: int) -> void:
	var meus := m.meus("pronto").map(func(f): return int(f.data))
	var por := {}
	for o in Concorrentes.agenda(m, clampi(ate - m.semana, 0, ALCANCE_RIVAL)): if not o.meu: por.get_or_add(int(o.semana_abs), []).append(o)
	for s in por:
		var l: Array = por[s]
		l.sort_custom(func(a, b): return float(a.custo) > float(b.custo))
		var o: Dictionary = l[0]
		var perto := meus.any(func(d): return absi(d - s) <= 1)
		_marca(v, s, "rival", str(o.titulo), str(o.titulo), "%s, %s%s." % [o.estudio if o.estudio else "Outra casa", Banco.genero(o.genero).to_lower(), "" if l.size() == 1 else (" e mais uma estreia" if l.size() == 2 else " e mais %d estreias" % (l.size() - 1))], 66.0 if perto else 24.0,
			{"lugar": "rivais", "aba": "agenda", "miudo": not perto and float(o.custo) < 90.0 * Banco.indice(m.ano())})


static func _casa(m: Mundo, v: Array, de: int, ate: int) -> void:
	for a in _anos(m, de, ate):
		var n: int = a - int(m.estudio.get("fundado", m.ano0))
		if n == 1 or (n > 0 and n % 5 == 0): _marca(v, m.semana_abs(a, 0), "casa", "%s faz %d ano%s" % [m.estudio.nome, n, "" if n == 1 else "s"], "%d ano%s de casa" % [n, "" if n == 1 else "s"], "Aberta em %d." % (a - n), 56, {"lugar": "escritorio"})
		elif n == 0: _marca(v, m.semana_abs(a, 0), "casa", "%s abre as portas" % m.estudio.nome, "Abre as portas", "Tudo começou aqui.", 90, {"lugar": "escritorio"})
		var h := m.semana_abs(a, absi(hash("marco%d" % a)) % 44 + 3)
		if h <= m.semana and Banco.publico.marcos.has(str(a)): _marca(v, h, "historia", Banco.publico.marcos[str(a)], "", "Notícia real daquele ano.", 20, {"lugar": "acervo", "miudo": true})


# ---------------------------------------------------------------- viagens rápidas

## Para onde faz sentido correr agora: [{nome, s, t}], em ordem de data e sem duas paradas na mesma semana.
static func destinos(m: Mundo) -> Array:
	var v := []
	var add := func(nome: String, s: int, t: String) -> bool:
		if s <= m.semana or v.any(func(x): return x.s == s): return false
		v.append({"nome": nome, "s": s, "t": t})
		return true
	var marcas := marcados(m, m.semana + 1, m.semana + 104).filter(func(k): return not k.miudo)
	for t in [["estreia", 2], ["filme", 1], ["serie", 1], ["pessoal", 1], ["prazo", 1], ["festival", 1], ["premio", 1]]:
		var l := marcas.filter(func(k): return k.t == t[0])
		if t[0] == "festival": l.sort_custom(func(a, b): return a.peso > b.peso if (a.peso >= 80.0) != (b.peso >= 80.0) else a.s < b.s)   # o meu primeiro; sem ele, o próximo grande
		var n: int = t[1]
		for x in l:
			if n == 0: break
			var juntas: int = l.filter(func(k): return k.s == x.s).size() if t[0] == "estreia" else 1
			if add.call(x.nome if juntas == 1 else "%s e mais %d" % [x.nome, juntas - 1], x.s, x.t): n -= 1
	add.call("Virada do trimestre", m.semana + 13 - m.semana % 13, "casa")
	add.call("Começo de %d" % (m.ano() + 1), m.semana + 52 - m.semana % 52, "casa")
	# Casa nova tem poucas datas marcadas: os saltos redondos completam a lista.
	for x in [["Daqui a um mês", 4], ["Daqui a meio ano", 26], ["Daqui a um ano", 52], ["Daqui a dois anos", 104]]:
		if v.size() < 7: add.call(x[0], m.semana + int(x[1]), "casa")
	v.sort_custom(func(a, b): return a.s < b.s)
	return v
