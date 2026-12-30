class_name Premios
extends RefCounted
## Cerimônias e festivais reais. O filme do jogador concorre com os vencedores que a história registrou:
## se for melhor, leva, e a história daquele ano muda.

const ANTECEDENCIA := 4   ## semanas entre a indicação e a festa


static func cerimonia(id: String) -> Dictionary:
	for c in Banco.cerimonias:
		if c.id == id: return c
	return {}


static func festival(id: String) -> Dictionary:
	for c in Banco.festivais:
		if c.id == id: return c
	return {}


static func categorias(c: Dictionary, ano: int) -> Array:
	return c.cats.filter(func(k): return ano >= int(c.get("desde_cat", {}).get(k, 0)))


static func rodar_semana(m: Mundo) -> void:
	var a := m.ano()
	var s := m.semana % 52
	for c in Banco.cerimonias:
		if a < int(c.desde): continue
		if s == int(c.semana) - ANTECEDENCIA or (s == 0 and int(c.semana) < ANTECEDENCIA): _indicar(m, c)
		if s == int(c.semana): _premiar(m, c)
	for f in Banco.festivais:
		if a < int(f.desde): continue
		if s == int(f.semana) - 3: _selecionar(m, f)
		if s == int(f.semana): _festival(m, f)


# ---------------------------------------------------------------- vencedores reais

## {"filme": linha em F ou -1, "pessoas": [linhas em G], "nome": texto} do ano da cerimônia, pela maioria das linhas da galeria.
static func vencedor_real(chave: String, ano: int) -> Dictionary:
	if chave == "" or not Banco.galeria.has(chave): return {}
	var votos := {}
	var pes := {}
	var serie := {}
	for l in Banco.galeria[chave]:
		if int(l[0]) != ano: continue
		var fi := int(l[2])
		if fi >= 0:
			votos[fi] = votos.get(fi, 0) + 1 + (1 if int(Banco.F[fi][3]) == ano - 1 else 0)
			if int(l[1]) >= 0:
				if not pes.has(fi): pes[fi] = []
				if int(l[1]) not in pes[fi]: pes[fi].append(int(l[1]))
		elif int(l[3]) >= 0:
			serie[int(l[3])] = serie.get(int(l[3]), 0) + 1
			if int(l[1]) >= 0: pes["s%d" % int(l[3])] = [int(l[1])]
	if not serie.is_empty():
		var ms: int = serie.keys()[0]
		for k in serie: if serie[k] > serie[ms]: ms = k
		return {"filme": -1, "serie": ms, "pessoas": pes.get("s%d" % ms, [])}
	if votos.is_empty(): return {}
	var melhor: int = votos.keys()[0]
	for k in votos: if votos[k] > votos[melhor]: melhor = k
	return {"filme": melhor, "serie": -1, "pessoas": pes.get(melhor, [])}


# ---------------------------------------------------------------- indicações

## As premiações nacionais incluem as coproduções e os lançamentos locais que não
## entraram no recorte de destaque mundial. Nunca antecipa uma estreia adiada.
static func elegiveis(m: Mundo, c: Dictionary, ano: int) -> Array:
	var ate := mini(m.semana, m.semana_abs(ano + 1, 0) - 1)
	var inicio := m.semana_abs(ano, 0)
	var obras := []
	if c.so == "" or ano > Rivais.ULTIMO_REAL:
		for o in Rivais.calendario(m, ano):
			if o.semana_abs >= inicio and o.semana_abs <= ate and (not c.so or o.pais == c.so): obras.append(o)
		return obras
	# O arquivo nacional não inclui as produções das antigas casas da partida.
	for o in m.gerados.get(ano, []):
		if o.pais == c.so and o.semana_abs >= inicio and o.semana_abs <= ate: obras.append(o)
	for a in [ano - 1, ano]:
		for i in Banco.filmes_do_ano(a):
			if c.so not in String(Banco.F[i][7]).split(","): continue
			var dia := Rivais.estreia_real(m, i)
			if dia >= inicio and dia <= ate: obras.append(Rivais.real(m, i))
	return obras


## Decisão que chega com as indicações: quanto gastar para ser lembrado por quem vota.
static func convite_campanha(m: Mundo, c: Dictionary, minhas: int) -> Dictionary:
	var i: float = m.indice() * c.peso / 100.0
	if c.so != "": i *= maxf(0.06, Banco.custo_pais(c.so))
	return {"tipo": "campanha", "cerimonia": c.id, "titulo": "Indicações ao " + c.nome, "texto": "%s recebeu %d indicaç%s. A festa é em %d semanas. Vale fazer campanha?" % [m.estudio.nome, minhas, "ão" if minhas == 1 else "ões", ANTECEDENCIA], "opcoes": [
		{"t": "Campanha completa", "det": m.dinheiro(7.0 * i), "custo": 7.0 * i, "forca": 5.5, "r": "Sessões, anúncios e jantares por quatro semanas."},
		{"t": "Campanha discreta", "det": m.dinheiro(1.6 * i), "custo": 1.6 * i, "forca": 2.4, "r": "Algumas sessões para quem vota."},
		{"t": "Deixar o filme falar", "det": "sem custo", "custo": 0.0, "forca": 0.0, "r": "Sem campanha neste ano."}]}


static func _indicar(m: Mundo, c: Dictionary) -> void:
	var a := m.ano()
	if m.temporada.get(c.id, {}).get("ano", 0) == a: return
	var cats := {}
	var fim := m.semana_abs(a, 0)
	var obras := elegiveis(m, c, a - 1)
	for f in m.filmes.values():
		if f.lancado >= fim - 52 and f.lancado < fim and not f.semanas_bil.is_empty() and (c.so == "" or m.estudio.pais == c.so):
			obras.append(m.obra(f.id))
	for s in m.series.values():
		if c.id == "emmy" and int(s.get("temporada_em", -99)) >= m.semana - 56: obras.append(m.obra(s.id))
	var minhas := 0
	for k in categorias(c, a):
		var l := _lista(m, c, k, obras, a)
		if l.is_empty(): continue
		cats[k] = l
		for x in l: if x.meu: minhas += 1
	if cats.is_empty(): return
	m.temporada[c.id] = {"ano": a, "cats": cats, "campanha": 0.0}
	for k in cats:
		for x in cats[k]:
			if x.meu and m.filmes.has(x.obra): m.filmes[x.obra].indicacoes.append([c.nome, k, a])
	if minhas:
		m.estudio.prestigio = minf(100.0, m.estudio.prestigio + minhas * 0.3 * c.peso / 100.0 * (1.05 - m.estudio.prestigio / 100.0))
		m.noticia("premio", "%s tem %d indicaç%s ao %s." % [m.estudio.nome, minhas, "ão" if minhas == 1 else "ões", c.nome])
		m.pendencias.append(convite_campanha(m, c, minhas))
	elif int(c.peso) >= 75 and cats.has("filme"):
		m.noticia("premio", "Saem as indicações ao %s. %s está entre os favoritos." % [c.nome, cats.filme[0].titulo])


## Os cinco indicados de uma categoria. Em palpite não há sorte nem o vencedor da vida real.
static func _lista(m: Mundo, c: Dictionary, k: String, obras: Array, ano: int, palpite := false) -> Array:
	var v := []
	var serie := k.begins_with("serie")
	for o in obras:
		if o.get("serie", false) != serie: continue
		var x := _candidatura(m, c, k, o, palpite)
		if x: v.append(x)
	# Uma campanha só pesa se houver disputa. A escala local torna as notas
	# comparáveis em circuitos pequenos e reduz a dispersão em categorias sem concorrência.
	if c.get("calibrar", false) and v.size() > 1:
		var soma := 0.0
		for x in v: soma += float(x.nota)
		var media := soma / v.size()
		var variancia := 0.0
		for x in v: variancia += pow(float(x.nota) - media, 2)
		var esc := clampf(8.0 / maxf(1.0, sqrt(variancia / v.size())), 0.65, 1.45)
		for x in v:
			x.bruta = x.nota
			x.amostra = v.size()
			x.nota = clampf(68.0 + (float(x.nota) - media) * esc, 0.0, 99.0)
	if palpite:
		v.sort_custom(func(a, b): return a.nota > b.nota)
		return v.slice(0, 5)
	var topo := 0.0
	for x in v: if not x.meu: topo = maxf(topo, x.nota)
	var w := vencedor_real(c.galeria.get(k, ""), ano)
	if not w.is_empty():
		var ob := {}
		if int(w.filme) >= 0: ob = Rivais.real(m, w.filme)
		elif int(w.get("serie", -1)) >= 0: ob = Series.real(m, w.serie)
		if ob:
			var pes := ""
			for p in w.pessoas:
				var q := Banco.id_de(p)
				if not m.alterados.get(ob.id, {}).get("perdeu", []).has(q): pes = q
			if pes != "" or k in ["filme", "internacional", "filme_comedia", "serie_drama", "serie_comedia"] or w.pessoas.is_empty():
				v = v.filter(func(x): return x.obra != ob.id)
				var n := clampf(maxf(topo + 1.5, 84.0 + Rivais.nota(ob) * 0.07), 84.0, 96.0) + float(m.alterados.get(ob.id, {}).get("critica", 0.0))
				v.append({"obra": ob.id, "pessoa": pes, "titulo": ob.titulo, "nota": n, "meu": false, "real": true})
	v.sort_custom(func(a, b): return a.nota > b.nota)
	return v.slice(0, 5)


static func _candidatura(m: Mundo, c: Dictionary, k: String, o: Dictionary, palpite := false) -> Dictionary:
	var meu: bool = o.meu
	var f: Dictionary = m.filmes.get(o.id, {}) if not o.get("serie", false) else {}
	var n := Rivais.nota(o)
	# Quem vota gosta mais do que é de casa ou do que fala a língua; a crítica alta fura a barreira.
	if c.so == "" and o.get("lingua", "en") != "en" and c.iso in ["US", "GB"] and k != "internacional": n -= 6.0 if m.ano() >= 2000 else 12.0
	var pes := ""
	match k:
		"filme", "serie_drama", "serie_comedia": pass
		"internacional":
			if o.get("lingua", "en") == "en": return {}
		"filme_comedia":
			if o.genero not in ["comedia", "musical", "romance"]: return {}
		"direcao":
			pes = o.diretor
			if pes == "": return {}
			n = n * 0.7 + (f.comp.direcao if meu and f else float(m.pessoa(pes).talento)) * 0.3
		"ator", "atriz", "ator_coad", "atriz_coad", "serie_ator", "serie_atriz":
			var sexo := "M" if k in ["ator", "ator_coad", "serie_ator"] else "F"
			var coad: bool = k.ends_with("coad")
			var melhor := 0.0
			for i in o.elenco.size():
				var id: String = o.elenco[i]
				if (i < 2) == coad or m.pessoa(id).sexo != sexo: continue
				var x := n * 0.5 + (Elenco.encaixe_papel(m, id, f, f.papeis[i]) * 0.55 if meu and f and i < f.papeis.size() else float(m.pessoa(id).talento) * 0.5)
				if x > melhor:
					melhor = x
					pes = id
			if pes == "": return {}
			n = melhor
		"roteiro", "roteiro_adap", "serie_roteiro":
			if meu and f:
				if (f.origem == "original") == (k == "roteiro_adap"): return {}
				n = n * 0.45 + f.comp.roteiro * 0.4 + f.partes.original * 0.15
				pes = f.autor
		_:
			var parte: String = {"fotografia": "fotografia", "trilha": "musica", "montagem": "montagem", "arte": "arte", "figurino": "arte", "efeitos": "efeitos"}[k]
			if meu and f:
				n = n * 0.4 + f.comp[parte] * 0.62
				if parte in ["fotografia", "musica", "montagem"]: pes = f.equipe[parte].id
			elif k == "efeitos": n = n * 0.55 + (30.0 if o.genero in ["ficcao", "fantasia", "aventura", "acao"] else 6.0)
	return {"obra": o.id, "pessoa": pes, "titulo": o.titulo, "nota": n if palpite else n + m.rng.randfn(0.0, 1.6), "meu": meu, "real": false}


# ---------------------------------------------------------------- a noite

static func _premiar(m: Mundo, c: Dictionary) -> void:
	var t: Dictionary = m.temporada.get(c.id, {})
	if t.get("ano", 0) != m.ano(): return
	var quadro := {"cerimonia": c.id, "nome": c.nome, "ano": m.ano(), "cats": []}
	var meus := 0
	for k in t.cats:
		var l: Array = t.cats[k].duplicate(true)
		for x in l:
			var escala := clampf(float(x.get("amostra", 20)) / 20.0, 0.25, 1.0)
			var campanha := minf(5.5, float(t.campanha)) * escala if x.meu else 0.0
			# O mesmo júri avalia todos os indicados de um prêmio nacional.
			var juri := m.rng.randfn(0.0, 2.4) if c.get("calibrar", false) else (m.rng.randfn(0.0, 1.2) if x.meu else 0.0)
			x.fim = x.nota + campanha + juri
		l.sort_custom(func(a, b): return a.fim > b.fim)
		var g: Dictionary = l[0]
		var mudou: bool = g.meu and l.any(func(x): return x.real)
		quadro.cats.append({"cat": k, "indicados": l, "vence": g.obra, "pessoa": g.pessoa, "meu": g.meu, "mudou": mudou, "no_lugar": l.filter(func(x): return x.real)[0].titulo if mudou else ""})
		if g.meu:
			meus += 1
			_ganha(m, g, c, k)
	_guarda(m, quadro)
	m.temporada.erase(c.id)
	if meus > 0:
		m.noticia("premio", "%s leva %d prêmio%s no %s." % [m.estudio.nome, meus, "" if meus == 1 else "s", c.nome])
	elif int(c.peso) >= 75:
		for q in quadro.cats:
			if q.cat in ["filme", "serie_drama"]: m.noticia("premio", "%s é o grande vencedor do %s." % [q.indicados[0].titulo, c.nome])
	if t.cats.values().any(func(l): return l.any(func(x): return x.meu)):
		m.pendencias.append({"tipo": "festa", "titulo": c.nome, "texto": "", "cerimonia": c.id, "ano": m.ano(), "opcoes": [{"t": "Continuar", "det": "", "custo": 0.0, "r": ""}]})


static func _ganha(m: Mundo, g: Dictionary, c: Dictionary, k: String) -> void:
	var peso: float = c.peso / 100.0 * (1.6 if k in ["filme", "serie_drama"] else (1.0 if k in ["direcao", "ator", "atriz", "internacional"] else 0.55))
	m.estudio.prestigio = clampf(m.estudio.prestigio + 2.4 * peso * (1.05 - m.estudio.prestigio / 100.0), 1, 100)
	if g.pessoa != "":
		m.soma_fama(g.pessoa, 5.0 * peso)
		m.mudar_relacao(g.pessoa, 6.0)
		m.mexe(g.pessoa).premios.push_front(["%s: %s" % [c.nome, Banco.categorias[k]], m.ano(), g.titulo])
	if m.filmes.has(g.obra):
		var f: Dictionary = m.filmes[g.obra]
		f.premios.append([c.nome, k, m.ano(), c.id, g.pessoa])
		for x in Producao.cargos(f):
			if Producao.quem(f, x) == g.pessoa and Producao.contrato(f, x).get("bonus", 0.0) > 0.0:
				m.paga_filme(f, Producao.contrato(f, x).bonus)
		if f.fase == "cartaz": f.abertura_forca *= 1.0 + 0.35 * peso
		if k == "filme": Critica.comentar(m, f, "premio", 3)
	elif m.series.has(g.obra): m.series[g.obra].premios.append([c.nome, k, m.ano(), c.id, g.pessoa])


## O quadro completo fica pelos últimos anos; quem venceu fica para sempre nos anais.
static func _guarda(m: Mundo, q: Dictionary) -> void:
	m.premiacoes.push_front(q)
	if m.premiacoes.size() > 260: m.premiacoes.resize(260)
	var cs := {}
	for x in q.cats:
		Trajetoria.premio(m, q, x)
		var g: Dictionary = x.indicados.filter(func(i): return i.obra == x.vence)[0]
		cs[x.cat if not q.get("festival", false) else "filme"] = [g.obra, g.titulo, g.pessoa, x.meu, x.no_lugar]
	if not m.anais.has(q.cerimonia): m.anais[q.cerimonia] = {}
	m.anais[q.cerimonia][q.ano] = cs


## O próximo filme do estúdio que ainda não estreou, o mais adiantado.
static func proximo_filme(m: Mundo) -> Dictionary:
	for fase in ["pronto", "pos", "filmagem", "pre", "desenvolvimento"]: for f in m.meus(fase): return f
	return {}


## O que o estúdio diz ao receber o prêmio. Uma vez por noite.
static func discurso(m: Mundo, q: Dictionary, tipo: String) -> String:
	if q.get("discurso", "") != "": return ""
	q.discurso = tipo
	var c := {}
	for x in Banco.cerimonias + Banco.festivais: if x.id == q.cerimonia: c = x
	var peso: float = float(c.get("peso", 50)) / 100.0
	match tipo:
		"equipe":
			var vistos := {}
			for x in q.cats:
				if not x.meu: continue
				if m.filmes.has(x.vence):
					var f: Dictionary = m.filmes[x.vence]
					for k in Producao.cargos(f): vistos[Producao.quem(f, k)] = true
				elif m.series.has(x.vence): for p in m.series[x.vence].papeis: vistos[p.ator] = true
			vistos.erase("")
			for id in vistos: m.mudar_relacao(id, 3.0 + 3.0 * peso)
			return "Você leu os nomes um por um, até a orquestra desistir de interromper. %d pessoas da equipe não vão esquecer." % vistos.size()
		"publico":
			var n := int(m.estudio.seguidores * 0.03 * peso) + int(900 * peso)
			m.estudio.seguidores += n
			return "Você agradeceu a quem compra o ingresso. O trecho correu o mundo e trouxe %s admiradores." % Mundo.gente_txt(n)
		"cinema":
			m.estudio.prestigio = minf(100.0, m.estudio.prestigio + 0.9 * peso)
			return "Um minuto sobre por que vale a pena fazer filmes. Os críticos anotaram, e o prestígio do estúdio subiu."
		"proximo":
			var f := proximo_filme(m)
			if f.is_empty(): return ""
			f.hype = minf(100.0, f.hype + 7.0 * peso)
			return "Você mostrou a estatueta e disse só um título: %s. No dia seguinte, todo mundo queria saber mais." % f.titulo
	return ""


# ---------------------------------------------------------------- consultas

## Todos os troféus do estúdio, do mais novo ao mais antigo.
static func estante(m: Mundo) -> Array:
	var v := []
	for o in m.filmes.values() + m.series.values():
		for p in o.get("premios", []): v.append({"id": p[3] if p.size() > 3 else _id_de(p[0]), "nome": p[0], "cat": p[1], "ano": p[2], "obra": o.id, "titulo": o.titulo, "pessoa": p[4] if p.size() > 4 else ""})
	v.sort_custom(func(a, b): return a.ano > b.ano)
	return v


static func _id_de(nome: String) -> String:
	for c in Banco.cerimonias + Banco.festivais: if nome.begins_with(c.nome): return c.id
	return ""


## Quem sairia na frente se a votação fosse hoje, só com o que já estreou neste ano.
static func palpites(m: Mundo, c: Dictionary) -> Dictionary:
	var a := m.ano()
	var obras := elegiveis(m, c, a)
	for f in m.filmes.values():
		if f.lancado >= m.semana_abs(a, 0) and not f.semanas_bil.is_empty() and (c.so == "" or m.estudio.pais == c.so): obras.append(m.obra(f.id))
	for s in m.series.values():
		if c.id == "emmy" and int(s.get("temporada_em", -99)) >= m.semana - 56: obras.append(m.obra(s.id))
	var v := {}
	for k in categorias(c, a):
		var l := _lista(m, c, k, obras, a, true)
		if l: v[k] = l
	return v


## Chance de cada indicado, de 0 a 1, contando a campanha.
static func chances(l: Array, campanha := 0.0, incerteza := 2.4) -> Array:
	var p := l.map(func(x): return exp((x.nota + (campanha * clampf(float(x.get("amostra", 20)) / 20.0, 0.25, 1.0) if x.meu else 0.0) - l[0].nota) / incerteza))
	var t := 0.0
	for x in p: t += x
	return p.map(func(x): return x / t)


## Quem venceu em cada ano, até hoje: a história real antes da partida e os anais depois. [[ano, obra, título, [pessoas], é meu, no lugar de]]
static func historia(m: Mundo, c: Dictionary, k: String) -> Array:
	var v := []
	var meus: Dictionary = m.anais.get(c.id, {})
	var chave: String = c.galeria if c.galeria is String else c.galeria.get(k, "")
	for a in range(m.ano(), int(c.desde) - 1, -1):
		if meus.has(a):
			if meus[a].has(k):
				var q: Array = meus[a][k]
				v.append([a, q[0], q[1], [q[2]] if q[2] != "" else [], q[3], q[4]])
			continue
		if a > m.ano0 or (a == m.ano0 and m.semana % 52 < int(c.semana)): continue
		var w := vencedor_real(chave, a)
		if w.is_empty(): continue
		var ob: Dictionary = Rivais.real(m, w.filme) if int(w.filme) >= 0 else (Series.real(m, w.serie) if int(w.serie) >= 0 else {})
		if ob: v.append([a, ob.id, ob.titulo, w.pessoas.map(func(i): return Banco.id_de(i)), false, ""])
	return v


# ---------------------------------------------------------------- festivais

static func _selecionar(m: Mundo, c: Dictionary) -> void:
	for f in m.filmes.values():
		if f.festival != c.id or f.get("fest_fase", "") != "inscrito": continue
		var n: float = f.critica + m.estudio.prestigio * 0.12 + (6.0 if f.genero in c.bom else -5.0) + Vivencia.efeito(m, "festival") + m.rng.randfn(0, 4)
		if f.fase == "pos":
			n += maxf(0.0, float(Bilheteria.leitura(m, f).critica) - float(f.critica))
		var passa: bool = n > 52.0 + c.peso * 0.22
		f.fest_fase = "selecionado" if passa else "recusado"
		if passa:
			f.hype += c.peso * 0.08
			m.noticia("festival", "%s está na competição do %s." % [f.titulo, c.nome], f.id)
		else:
			f.reserva_festival = 0
			f.festival = ""
			m.noticia("festival", "%s ficou fora da seleção do %s." % [f.titulo, c.nome], f.id)


static func _festival(m: Mundo, c: Dictionary) -> void:
	var a := m.ano()
	var concorre := []
	for o in Rivais.calendario(m, a):
		if o.critica >= 72 and o.genero in c.bom or o.critica >= 86: concorre.append({"obra": o.id, "titulo": o.titulo, "nota": o.critica * 0.9 + m.rng.randfn(0, 5), "meu": false, "real": false, "pessoa": o.diretor})
	concorre.sort_custom(func(x, y): return x.nota > y.nota)
	concorre = concorre.slice(0, 7)
	var w := vencedor_real(c.galeria, a)
	if not w.is_empty() and int(w.filme) >= 0:
		var ob := Rivais.real(m, w.filme)
		concorre = concorre.filter(func(x): return x.obra != ob.id)
		concorre.append({"obra": ob.id, "titulo": ob.titulo, "nota": 88.0 + float(m.alterados.get(ob.id, {}).get("critica", 0.0)), "meu": false, "real": true, "pessoa": ob.diretor})
	var meu := {}
	for f in m.filmes.values():
		if f.festival == c.id and f.get("fest_fase", "") == "selecionado":
			f.fest_fase = "exibido"
			f.reserva_festival = 0
			Viagens.sessao(m, f, c)
			meu = f
			concorre.append({"obra": f.id, "titulo": f.titulo, "nota": f.critica + (4.0 if f.genero in c.bom else 0.0) + m.rng.randfn(1.0, 4.0), "meu": true, "real": false, "pessoa": f.equipe.direcao.id})
	if concorre.is_empty(): return
	concorre.sort_custom(func(x, y): return x.nota > y.nota)
	var g: Dictionary = concorre[0]
	var mudou: bool = g.meu and concorre.any(func(x): return x.real)
	_guarda(m, {"cerimonia": c.id, "nome": c.nome, "ano": a, "festival": true, "cats": [{"cat": c.premio, "indicados": concorre, "vence": g.obra, "pessoa": g.pessoa, "meu": g.meu, "mudou": mudou, "no_lugar": concorre.filter(func(x): return x.real)[0].titulo if mudou else ""}]})
	if g.meu:
		_ganha(m, g, {"id": c.id, "nome": "%s, %s" % [c.nome, c.premio], "peso": c.peso}, "filme")
		meu.hype += c.peso * 0.22
		meu.aj_critica += 1.0
		m.noticia("festival", "%s ganha o %s no %s!" % [meu.titulo, c.premio, c.nome], meu.id)
	elif not meu.is_empty():
		meu.hype += c.peso * 0.05
		m.noticia("festival", "%s foi exibido no %s. O %s ficou com %s." % [meu.titulo, c.nome, c.premio, g.titulo], meu.id)
	elif int(c.peso) >= 84:
		m.noticia("festival", "%s vence o %s." % [g.titulo, c.nome])
	if not meu.is_empty():
		m.pendencias.append({"tipo": "festa", "titulo": c.nome, "texto": "", "cerimonia": c.id, "ano": m.ano(), "opcoes": [{"t": "Continuar", "det": "", "custo": 0.0, "r": ""}]})
