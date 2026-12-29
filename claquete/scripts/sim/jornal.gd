class_name Jornal
extends RefCounted
## O jornal da semana: escolhe as notícias, escreve as matérias com os fatos da partida e guarda as conversas do estúdio com a imprensa.
## Gente real só aparece com fatos da base ou da partida. Nenhuma fala é atribuída a ela.

const PESO := {"entrevista": 96, "premio": 78, "festival": 70, "censura": 66, "estreia": 64, "coluna": 58, "historia": 56, "conquista": 48, "serie": 46, "streaming": 60, "producao": 44, "elenco": 42, "estudio": 36, "mercado": 40, "olheiro": 30}
const ESPERA := 4


static func comecar(m: Mundo) -> void:
	m.jornal = {"falou": -99, "postou": -99, "conversas": 0}


static func titulo(ano: int) -> Dictionary:
	for t in Banco.jornal.titulos: if ano <= int(t.ate): return t
	return Banco.jornal.titulos[-1]


# ---------------------------------------------------------------- a edição

static func _forca(m: Mundo, n: Dictionary) -> float:
	var v := float(PESO.get(n.tipo, 30))
	if n.filme != "":
		if m.filmes.has(n.filme): v += 26.0
		elif m.series.has(n.filme): v += 20.0
		else:
			var o := m.obra(n.filme)
			if not o.is_empty() and not o.get("serie", false): v += clampf(Rivais.acumulado(m, o, n.s) / maxf(0.01, Banco.indice(o.ano)) / 14.0, 0.0, 22.0)
	if String(n.txt).contains(m.estudio.nome): v += 12.0
	return v


## Notícias publicadas numa semana, da mais importante para a menor.
static func da_semana(m: Mundo, s: int) -> Array:
	var v: Array = m.noticias.filter(func(n): return int(n.s) == s)
	var p := {}
	for i in v.size(): p[i] = _forca(m, v[i])
	var ks := p.keys()
	ks.sort_custom(func(a, b): return p[a] > p[b])
	return ks.map(func(i): return v[i])


## Semanas com edição, da mais nova para a mais antiga.
static func semanas(m: Mundo) -> Array:
	var v := []
	for n in m.noticias: if v.is_empty() or v[-1] != int(n.s): v.append(int(n.s))
	return v


static func edicao(m: Mundo, s: int) -> Dictionary:
	var ns := da_semana(m, s)
	var parada := Rivais.parada(m, s, 10)
	var ms := ns.map(func(n): return materia(m, n, s))
	if ms.is_empty() or _forca(m, ns[0]) < 60.0:
		if parada.size(): ms.push_front(_da_parada(m, parada, s))
	ms.append_array(_seccoes(m, s, parada, ms.map(func(d): return d.filme)))
	return {"s": s, "ano": m.ano0 + int(floor(s / 52.0)), "numero": 1 + s + (m.ano0 - 1919) * 52, "materias": ms, "parada": parada, "termometro": termometro(m)}


## Seções fixas do jornal, para a edição nunca sair magra: crítica, próximas estreias, perfil, nos estúdios e há dez anos.
static func _seccoes(m: Mundo, s: int, parada: Array, ja: Array) -> Array:
	var ano := m.ano0 + int(floor(s / 52.0))
	var r := []
	var h := absi(hash(["seccao", s, m.estudio.nome]))
	var novos: Array = parada.filter(func(x): return x.obra.id not in ja and not x.obra.meu)
	if novos.size():
		var o: Dictionary = novos[0].obra
		var cr: Dictionary = Banco.publico.criticos[h % Banco.publico.criticos.size()]
		var n := int(round(Rivais.nota(o)))
		var d := _vazia("critica", "Crítica", "%s: %s" % [o.titulo, "vá correndo" if n >= 80 else ("vale o ingresso" if n >= 64 else ("divide a plateia" if n >= 48 else "melhor escolher outro"))], o.id)
		d.linha = "Cotação %d de 100, por %s, de %s." % [n, cr.nome, cr.veiculo]
		_do_filme(m, d, o, s)
		r.append(d)
	var vem: Array = Rivais.proximos(m, s + 1, 8).filter(func(o): return o.semana_abs > s and o.semana_abs <= s + 26)
	for f in m.meus(): if int(f.data) > s and int(f.lancado) < 0: vem.push_front(m.obra(f.id).merged({"semana_abs": f.data}, true))
	if vem.size():
		var d := _vazia("agenda", "Próximas estreias", "%s chega em %s" % [vem[0].titulo, m.data_txt(vem[0].semana_abs)], vem[0].id)
		d.arte = ["cartaz", vem[0].id]
		if vem.size() > 1: d.linha = "Também na agenda: %s." % _lista(vem.slice(1, 5).map(func(o): return "%s (%s)" % [o.titulo, m.data_curta(o.semana_abs)]))
		r.append(d)
	if parada.size() > 1:
		var o: Dictionary = parada[1 + h % (parada.size() - 1)].obra
		var q: String = o.elenco[0] if o.elenco.size() else o.diretor
		var c := Elenco.carreira(m, q).filter(func(x): return int(x.ano) <= ano) if q != "" and not m.pessoa(q).is_empty() else []
		if c.size() >= 2:
			var p := m.pessoa(q)
			var d := _vazia("perfil", "Quem é", "%s em %d títulos" % [p.nome, c.size()], "")
			d.quem = q
			d.linha = "Está em cartaz com %s." % o.titulo
			var ord := c.duplicate()
			ord.sort_custom(func(a, b): return int(a.ano) < int(b.ano))
			d.corpo = ["O registro mais antigo no arquivo desta redação é %s, de %d." % [ord[0].titulo, ord[0].ano], "Entre os mais lembrados estão %s." % _lista(c.slice(0, 3).map(func(x): return x.titulo))]
			d.arte = ["cartaz", o.id]
			r.append(d)
	var sets: Array = m.meus().filter(func(f): return f.fase in ["pre", "filmagem", "pos", "pronto"] and f.id not in ja)
	if sets.size():
		var f: Dictionary = sets[h % sets.size()]
		var d := _vazia("producao", "Nos estúdios", {"pre": "%s monta equipe", "filmagem": "%s está no set", "pos": "%s entra na montagem", "pronto": "%s está pronto"}[f.fase] % f.titulo, f.id)
		d.meu = true
		_do_meu(m, d, f, s)
		r.append(d)
	var dez := Rivais.maiores(m, ano - 10, ano - 10, 3, false, s) if ano >= 1925 else []
	if dez.size():
		var d := _vazia("memoria", "Há dez anos", "Em %d, a fila era para %s" % [ano - 10, dez[0].titulo], dez[0].id)
		d.arte = ["cartaz", dez[0].id]
		if dez.size() > 1: d.linha = "Naquele ano também lotaram salas %s." % _lista(dez.slice(1).map(func(o): return o.titulo))
		r.append(d)
	return r


static func _vazia(tipo: String, chapeu: String, tit: String, filme: String) -> Dictionary:
	return {"tipo": tipo, "chapeu": chapeu, "titulo": tit, "linha": "", "corpo": [], "arte": [], "filme": filme, "quem": "", "meu": false}


static func _escolhe(lista: Array, semente: int) -> String:
	return lista[absi(semente) % lista.size()] if lista.size() else ""


static func _nome(m: Mundo, id: String) -> String:
	return m.pessoa(id).get("nome", "") if id != "" else ""


static func _lista(v: Array) -> String:
	if v.size() < 2: return "".join(v)
	return ", ".join(v.slice(0, -1)) + " e " + String(v[-1])


## {chapeu, titulo, linha, corpo, arte: [tipo, valor], filme, quem, meu}
static func materia(m: Mundo, n: Dictionary, s: int) -> Dictionary:
	var h := hash([n.txt, n.s])
	var frases := _frases(n.txt)
	var d := {"tipo": n.tipo, "chapeu": Banco.jornal.chapeus.get(n.tipo, "Cinema"), "titulo": frases[0].trim_suffix("."), "linha": " ".join(frases.slice(1)), "corpo": [_escolhe(Banco.jornal.abre.get(n.tipo, [""]), h)], "arte": [], "filme": n.filme, "quem": n.quem, "meu": m.filmes.has(n.filme) or m.series.has(n.filme) or String(n.txt).contains(m.estudio.nome)}
	if n.has("fechamento"):
		d.corpo = n.fechamento.duplicate()
		if m.filmes.has(n.filme) and (s == m.semana or n.tipo in ["estreia", "premio", "streaming"]): d.arte = ["cartaz", n.filme]
	elif m.filmes.has(n.filme): _do_meu(m, d, m.filmes[n.filme], s)
	elif m.series.has(n.filme): _da_serie(m, d, m.series[n.filme])
	elif n.filme != "": _do_filme(m, d, m.obra(n.filme), s)
	elif n.quem != "": _de_alguem(m, d, n.quem)
	elif n.tipo in ["premio", "festival"]: _do_premio(m, d, n, s)
	elif n.tipo == "historia": d.corpo.append("O fato entra para a memória do cinema de %d. Este jornal acompanhará o que vier depois." % (m.ano0 + int(n.s) / 52))
	elif n.tipo == "estudio": d.corpo.append("%s fechou a semana com %s de bilheteria acumulada no ano e %d %s em andamento." % [m.estudio.nome, m.dinheiro(m.resumo_ano(m.ano0 + int(n.s) / 52).bilheteria), m.meus().filter(func(f): return f.fase not in ["catalogo", "cancelado"]).size(), "projetos"])
	if d.arte.is_empty() and n.tipo == "festival":
		for c in Banco.festivais: if String(n.txt).contains(c.nome): d.arte = ["postal", Postal.FESTIVAIS.get(c.id, c.id)]
	d.corpo = d.corpo.filter(func(t): return t != "")
	return d


## Quebra em frases sem partir abreviações nem valores.
static func _frases(t: String) -> Array:
	var v := []
	var ini := 0
	for i in range(1, t.length() - 2):
		if t[i] in ".!?" and t[i + 1] == " " and t[i + 2] == t[i + 2].to_upper() and t[i - 1] != t[i - 1].to_upper():
			v.append(t.substr(ini, i + 1 - ini))
			ini = i + 2
	v.append(t.substr(ini))
	return v


static func _do_meu(m: Mundo, d: Dictionary, f: Dictionary, s: int) -> void:
	d.arte = ["cartaz", f.id]
	if not f.cenas.is_empty() and f.fase not in ["desenvolvimento", "pre"]: d.arte = ["cena", f.id, _melhor_cena(f)]
	var dir := _nome(m, f.equipe.direcao.id)
	var el := []
	for p in f.papeis.slice(0, 3): if p.ator != "": el.append(_nome(m, p.ator))
	var gen := Banco.genero(f.genero).to_lower()
	if not f.sinopse.is_empty(): d.corpo.append(f.sinopse if f.sinopse is String else " ".join(f.sinopse.slice(0, 2)))
	d.corpo.append("%s é um filme de %s de %s%s%s." % [f.titulo, gen, m.estudio.nome, ", com direção de " + dir if dir else "", " e " + _lista(el) + " no elenco" if el else ""])
	if not f.locais.is_empty(): d.corpo.append("A produção tem cenas rodadas em %s." % _lista(f.locais.map(func(l): return Banco.locacao(l).nome)))
	if int(f.lancado) >= 0 and s >= int(f.lancado):
		var k := s - int(f.lancado)
		var tot := 0.0
		for j in mini(k + 1, f.semanas_bil.size()): tot += f.semanas_bil[j]
		if tot > 0.0: d.corpo.append("Em %s de cartaz, a renda chega a %s%s." % [Mundo.semanas_txt(k + 1), m.dinheiro(tot), " em %d países" % f.por_pais.size() if f.por_pais.size() > 1 else ""])
		if f.resenhas.size():
			var r: Dictionary = f.resenhas[absi(hash([f.id, s])) % f.resenhas.size()]
			var cr: Dictionary = Banco.publico.criticos[int(r.c)]
			d.corpo.append("A média da crítica está em %d. Em %s, %s deu nota %d: \"%s\"" % [int(f.critica), cr.veiculo, cr.nome, int(r.nota), r.txt])
	elif int(f.data) >= 0: d.corpo.append("A estreia está marcada para %s." % m.data_txt(int(f.data)))
	elif f.fase == "filmagem": d.corpo.append("As câmeras seguem ligadas. O estúdio ainda não fala em data.")
	elif f.fase == "pos": d.corpo.append("O filme está na sala de montagem.")


static func _melhor_cena(f: Dictionary) -> int:
	var k := 0
	for i in f.cenas.size():
		if f.cenas[i].get("antologica", false): return i
		if f.cenas[i].quem.size() > f.cenas[k].quem.size(): k = i
	return k


static func _da_serie(m: Mundo, d: Dictionary, s: Dictionary) -> void:
	d.arte = ["cartaz", s.id]
	if s.fase not in ["desenvolvimento"] and s.temporadas.size(): d.arte = ["episodio", s.id]
	d.corpo.append("%s é uma produção de %s%s." % [s.titulo, m.estudio.nome, ", exibida em " + s.canal if s.canal != "" else ""])
	if s.temporadas.size():
		var t: Dictionary = s.temporadas[-1]
		if t.aud.size(): d.corpo.append("O último capítulo exibido foi visto por %s, e a temporada tem %d até aqui." % [Mundo.gente_txt(t.aud[-1]), t.aud.size()])


static func _do_filme(m: Mundo, d: Dictionary, o: Dictionary, s: int) -> void:
	if o.is_empty(): return
	d.arte = ["cartaz", o.id]
	var el := []
	for p in o.elenco.slice(0, 4): el.append(_nome(m, p))
	el = el.filter(func(x): return x != "")
	d.corpo.append("%s é uma produção %s, na linha %s%s." % [o.titulo, Banco.do_pais(o.pais), Banco.genero(o.genero).to_lower(), ", dirigida por " + _nome(m, o.diretor) if o.diretor != "" and _nome(m, o.diretor) != "" else ""])
	if el: d.corpo.append("No elenco, %s." % _lista(el))
	for i in 1:
		var v := Rivais.parada(m, s, 30)
		for k in v.size():
			if v[k].obra.id == o.id: d.corpo.append(("Abriu em %dº lugar, com %s na semana." if v[k].semanas <= 1 else "Está em %dº lugar, com %s na semana.") % [k + 1, m.dinheiro(v[k].renda)])
	var outros := Elenco.carreira(m, o.diretor).filter(func(x): return x.id != o.id and x.ano <= o.ano) if o.diretor != "" and o.has("i") else []
	if outros.size() >= 2: d.corpo.append("Da mesma direção, o público já viu %s." % _lista(outros.slice(0, 2).map(func(x): return x.titulo)))


static func _de_alguem(m: Mundo, d: Dictionary, id: String) -> void:
	var p := m.pessoa(id)
	if p.is_empty(): return
	if p.get("ficticio", false): d.arte = ["retrato", id]
	var c := Elenco.carreira(m, id).filter(func(x): return int(x.ano) <= m.ano())
	var t := "%s, %d anos" % [p.nome, Elenco.idade(m, id)]
	if c.size(): d.corpo.append("%s, tem %d %s no currículo, entre eles %s." % [t, c.size(), "título" if c.size() == 1 else "títulos", c[0].titulo])
	else: d.corpo.append("%s, ainda não tem filme em cartaz." % t)
	if c.size() and d.arte.is_empty(): d.arte = ["cartaz", c[0].id]


static func _do_premio(m: Mundo, d: Dictionary, n: Dictionary, s: int) -> void:
	for q in m.premiacoes:
		if not String(n.txt).contains(q.nome) or q.ano != m.ano0 + s / 52: continue
		d.arte = ["trofeu", q.cerimonia]
		var l := []
		for c in q.cats.slice(0, 7):
			for x in c.indicados:
				if x.obra == c.vence: l.append("%s: %s" % [Banco.categorias.get(c.cat, c.cat), x.titulo])
		if l: d.corpo.append("Os vencedores. " + ". ".join(l) + ".")
		var meus: Array = q.cats.filter(func(c): return c.meu)
		if meus: d.corpo.append("%s sai com %d %s." % [m.estudio.nome, meus.size(), "estatueta" if meus.size() == 1 else "estatuetas"])
		return
	for c in Banco.cerimonias: if String(n.txt).contains(c.nome): d.arte = ["trofeu", c.id]


static func _da_parada(m: Mundo, v: Array, s: int) -> Dictionary:
	var a: Dictionary = v[0]
	var o: Dictionary = a.obra
	var h := hash([s, o.id])
	var t: String = _escolhe(["%s abre em primeiro lugar", "%s estreia e toma o topo", "Público escolhe %s na estreia"], h) if a.semanas == 1 else _escolhe(["%s segue na frente", "Ninguém tira %s do primeiro lugar", "%s lidera mais uma semana"], h)
	var d := {"tipo": "mercado", "chapeu": "Bilheteria", "titulo": t % o.titulo, "linha": "Renda de %s em sete dias." % m.dinheiro(a.renda), "corpo": [], "arte": [], "filme": o.id, "quem": "", "meu": o.meu}
	if m.filmes.has(o.id): _do_meu(m, d, m.filmes[o.id], s)
	else: _do_filme(m, d, o, s)
	if v.size() > 1: d.corpo.append("Em segundo aparece %s, com %s." % [v[1].obra.titulo, m.dinheiro(v[1].renda)])
	return d


## Gêneros em alta e em baixa, do gosto do público de agora: [[gênero, valor]].
static func termometro(m: Mundo) -> Array:
	var v := []
	for g in m.demanda: v.append([g, m.demanda[g]])
	v.sort_custom(func(a, b): return a[1] > b[1])
	return v


static func anuncios(ano: int, semente: int, n: int) -> Array:
	var v: Array = Banco.jornal.anuncios.filter(func(a): return ano >= int(a.de) and ano <= int(a.ate))
	var r := []
	for i in mini(n, v.size()): r.append(v[absi(semente + i) % v.size()])
	return r


# ---------------------------------------------------------------- falar com a imprensa e com o público

static func falaveis(m: Mundo) -> Array:
	return m.meus().filter(func(f): return f.fase in ["pre", "filmagem", "pos", "pronto", "cartaz"])


static func espera(m: Mundo, k: String) -> int:
	return maxi(0, int(m.jornal[k]) + (ESPERA if k == "falou" else 1) - m.semana)


## Entrevista do estúdio sobre um filme. Devolve o que aconteceu.
static func falar(m: Mundo, f: Dictionary, tom: String) -> String:
	if espera(m, "falou") > 0: return ""
	m.jornal.falou = m.semana
	m.jornal.conversas += 1
	var t: Dictionary = Banco.jornal.tons[tom]
	var imp: float = m.bastidores.get("imprensa", 50.0)
	var ganho: float = float(t.hype) * (0.6 + imp / 125.0)
	var r := "A conversa sai na próxima página: %s ganha assunto." % f.titulo
	var manchete: String = {"exaltar": "%s promete em %s o melhor filme de sua história", "misterio": "%s fala de %s sem contar quase nada", "sincero": "%s abre as contas e as dúvidas de %s", "provocar": "%s apresenta %s e cutuca a concorrência"}[tom] % [m.estudio.nome, f.titulo]
	if tom == "exaltar" and f.fase in ["pos", "pronto", "cartaz"] and Bilheteria.leitura(m, f).critica < 58.0 and m.rng.randf() < 0.6:
		ganho *= 0.2
		imp -= 4.0
		manchete = "%s elogia %s, mas quem viu os copiões torce o nariz" % [m.estudio.nome, f.titulo]
		r = "A redação checou com quem já viu o filme. O elogio saiu ao lado da dúvida."
	elif tom == "provocar" and m.rng.randf() < 0.35:
		ganho *= 0.45
		r = "A provocação rendeu, mas a resposta dos rivais dividiu a página."
	f.hype += ganho
	if m.bastidores.has("imprensa"): m.bastidores.imprensa = clampf(imp + float(t.imprensa), 0.0, 100.0)
	m.noticia("entrevista", manchete + ".", f.id)
	return r


## Publicação do estúdio: cartaz de rua, carta aberta ou post, conforme a época.
static func publicar(m: Mundo, f: Dictionary, k: String) -> String:
	if espera(m, "postou") > 0: return ""
	m.jornal.postou = m.semana
	var t: Dictionary = Banco.jornal.posts[k]
	var txt: String = String(m.sortear(t.txt)).format({"f": f.titulo})
	var base: float = 30.0 + m.estudio.seguidores * 0.02 * (0.4 + f.hype / 50.0)
	var mal: bool = m.rng.randf() < float(t.get("risco", 0.0))
	var alc: float = base * m.rng.randf_range(0.6, 1.8)
	f.hype += float(t.hype) * (0.5 if mal else 1.0)
	m.estudio.seguidores += int(alc * float(t.seg) * (0.1 if mal else 0.35))
	m.postar(("@" + Banco.simples(m.estudio.nome).replace(" ", "")) if Critica.era(m.ano()).id == "rede" else m.estudio.nome, txt, f.id, int(alc), int(alc * (0.9 if mal else 0.14)), "medio" if mal else "bom")
	return "A piada pegou mal. Muita resposta, pouco carinho." if mal else "Publicado. %s ganha assunto." % f.titulo


## A notícia de uma produção própria guarda o que era público no fechamento da edição.
## A pasta de recortes continua com o filme quando o jornal semanal já saiu da banca.
const REDACAO := [["Bia Andrade", "Caderno de produção"], ["Raul Paes", "De olho nas salas"], ["Luz Oliveira", "Cineclubes e festivais"]]


static func registrar(m: Mundo, f: Dictionary, n: Dictionary) -> void:
	var linha := absi(hash(f.id)) % REDACAO.size()
	var assinatura: Array = REDACAO[linha]
	var arquivo: Array = f.get("recortes", [])
	var corpo := []
	if arquivo:
		var anterior: Dictionary = arquivo[-1]
		corpo.append("Em %s, acompanhamos um capítulo anterior. %s" % [m.data_curta(anterior.s), anterior.txt])
	if f.get("data", -1) > m.semana: corpo.append("A data anunciada é %s." % m.data_txt(f.data))
	if f.get("lancado", -1) >= 0 and f.lancado <= m.semana:
		if linha == 1 or f.bilheteria > 0.0:
			corpo.append("Até o fechamento, a arrecadação bruta é de %s." % m.dinheiro(f.bilheteria))
		if f.critica > 0: corpo.append("O filme tem média %d na crítica." % roundi(f.critica))
	elif linha == 0:
		corpo.append("A equipe está na etapa de %s." % String(Producao.NOME_FASE.get(f.fase, f.fase)).to_lower())
	if linha == 2 and f.get("festival", "") != "":
		corpo.append("O circuito inclui o %s." % Premios.festival(f.festival).get("nome", "festival"))
	corpo.append("%s · %s" % assinatura)
	n.fechamento = corpo
	n.assinatura = assinatura[0]
	arquivo.append({"s": m.semana, "tipo": n.tipo, "txt": n.txt, "assinatura": n.assinatura})
	f.recortes = arquivo
