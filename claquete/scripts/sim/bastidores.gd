class_name Bastidores
extends RefCounted
## A vida fora do quadro: casais, trocas de favor, polêmicas e denúncias. Ligado ou desligado no começo da partida.
## Regra da casa: romance, escândalo e suborno só acontecem com personagens inventados (novatos do jogo e figuras daqui).
## Gente real nunca entra nesses acontecimentos. Assédio é sempre denúncia contra terceiros, e abafar nunca compensa.

const NIVEIS := [["Desligado", "Só cinema. Nenhuma fofoca, suborno ou escândalo."], ["Com polêmicas", "Casais, trocas de favor, brigas, vazamentos e gestão de crise."],
	["Com polêmicas e temas adultos", "Tudo isso, mais filmes para maiores de 18, censura, denúncias e efeitos opcionais de gore e nudez ilustrada."]]
## A edição da loja fica nos dois primeiros níveis: sem temas adultos, gore ou nudez.
static func niveis() -> Array: return NIVEIS.slice(0, 2) if Loja.eu != null or OS.has_feature("loja") else NIVEIS
const JUNTOS := ["boato", "namoro", "noivado", "casados", "crise"]
const FASE_TXT := {"boato": "Só boatos", "namoro": "Namorando", "noivado": "Noivos", "casados": "Casados", "crise": "Em crise", "separados": "Separados"}
const MIN_IDADE := 21
const INVENTADOS := 22         ## quantos nomes inventados o mercado mantém para a coluna social ter assunto


# ---------------------------------------------------------------- estado

static func comecar(m: Mundo, nivel: int) -> void:
	nivel = mini(nivel, niveis().size() - 1)
	m.bastidores = {"nivel": nivel, "gente": {}, "casais": [], "crises": [], "favores": [], "conduta": {}, "etica": 62.0, "clima": 64.0, "imprensa": 52.0, "vistos": {}, "prox": m.semana + 5, "coluna": [], "apura": []}
	for k in Banco.bastidores.conduta: m.bastidores.conduta[k] = 0
	if nivel == 0: return
	_povoar(m)
	# A partida já começa com gente comprometida.
	var v := colunaveis(m)
	for i in 60:
		if m.bastidores.casais.size() >= 3: break
		juntar(m, m.sortear(v), m.sortear(v), ["casados", "namoro", "boato"][m.bastidores.casais.size()], "")


static func ligado(m: Mundo) -> bool:
	return int(m.bastidores.get("nivel", 0)) > 0


static func adulto(m: Mundo) -> bool:
	return int(m.bastidores.get("nivel", 0)) > 1 and niveis().size() > 2


static func mudar_nivel(m: Mundo, nivel: int) -> void:
	if m.bastidores.is_empty(): comecar(m, nivel)
	m.bastidores.nivel = mini(nivel, niveis().size() - 1)
	if nivel > 0: _povoar(m)
	else: m.pendencias = m.pendencias.filter(func(p): return p.tipo not in ["bastidor", "censura"])


## Atores e diretores inventados, de famas variadas, para o jogo ter com quem fofocar.
static func _povoar(m: Mundo) -> void:
	var falta := INVENTADOS - colunaveis(m).size()
	var isos: Array = Banco.fatias(m.ano()).keys().filter(func(i): return m.fatia(i) > 0.006)
	for i in falta:
		var iso: String = m.estudio.pais if i % 2 == 0 or isos.is_empty() else m.sortear(isos)
		inventar(m, "direcao" if i % 6 == 5 else "ator", iso, "F" if m.rng.randf() < 0.5 else "M", m.rng.randi_range(23, 58), m.rng.randf_range(18.0, 70.0))


## Cria um nome inventado já conhecido do público e devolve o id.
static func inventar(m: Mundo, papel: String, iso: String, sexo: String, idade: int, fama: float) -> String:
	var p := m.novo_talento(papel, iso, sexo, idade, 54.0 + fama * 0.3)
	p.id = m.novo_id("n")
	p.fama = fama
	p.desc = "personagem do jogo"
	p.bio = "Personagem do jogo. %s %s, com carreira construída %s." % [{"ator": {"F": "Atriz", "M": "Ator"}, "direcao": {"F": "Diretora", "M": "Diretor"}}[papel][sexo], "inventada" if sexo == "F" else "inventado", Banco.no_pais(iso)]
	m.novatos[p.id] = p
	return p.id


## Quem pode aparecer na coluna social: só gente inventada, maior de 21 e com algum nome.
static func colunaveis(m: Mundo) -> Array:
	return m.novatos.keys().filter(func(id): return pode(m, id) and m.fama(id) >= 15.0)


static func pode(m: Mundo, id: String) -> bool:
	if not m.novatos.has(id): return false
	var p: Dictionary = m.novatos[id]
	return p.get("ficticio", false) and m.ano() - int(p.nasc) >= MIN_IDADE and not m.vivo(id).get("apos", false) and p.sexo in ["F", "M"]


## Investidores, colunistas, agentes e outras figuras inventadas que rondam o estúdio.
static func figura(m: Mundo, papel: String) -> Dictionary:
	var g: Dictionary = m.bastidores.gente
	var ja := g.keys().filter(func(id): return g[id].papel == papel and not g[id].get("fora", false))
	if ja.size() >= 2 or (ja.size() and m.rng.randf() < 0.5): return g[m.sortear(ja)]
	var d: Dictionary = Banco.bastidores.figuras[papel]
	var sexo := "F" if m.rng.randf() < 0.38 else "M"
	var p := m.novo_talento("ator", m.estudio.pais, sexo, m.rng.randi_range(36, 66), 40.0)
	p.id = m.novo_id("b")
	p.bits = 0
	p.papel = papel
	p.empresa = m.sortear(d.empresa)
	p.desc = d.nome[0 if sexo == "M" else 1]
	p.bio = "Personagem do jogo. %s, %s." % [String(p.desc).capitalize(), p.empresa]
	p.roupa = d.roupa
	p.rel = 0.0
	g[p.id] = p
	return p


# ---------------------------------------------------------------- contas

static func _local(m: Mundo) -> float:
	return m.indice() * (0.25 + 0.75 * Banco.custo_pais(m.estudio.pais))


static func custo_conduta(m: Mundo, k: String, nivel: int) -> float:
	return float(Banco.bastidores.conduta[k].custo) * nivel * _local(m)


static func folha(m: Mundo) -> float:
	var t := 0.0
	for k in m.bastidores.get("conduta", {}): t += custo_conduta(m, k, m.bastidores.conduta[k])
	return t


static func conduta(m: Mundo, k: String) -> int:
	return int(m.bastidores.get("conduta", {}).get(k, 0))


static func _soma(m: Mundo, k: String, v: float) -> void:
	if v != 0.0: m.bastidores[k] = clampf(m.bastidores[k] + v, 0.0, 100.0)


## Quanto a fama do ambiente pesa quando alguém pensa em trabalhar aqui.
static func peso_convite(m: Mundo) -> float:
	if not ligado(m): return 0.0
	return clampf((m.bastidores.clima - 60.0) * 0.12 + minf(0.0, m.bastidores.etica - 40.0) * 0.2, -14.0, 5.0)


# ---------------------------------------------------------------- semana

static func semana(m: Mundo) -> void:
	if not ligado(m): return
	var b: Dictionary = m.bastidores
	b.etica = lerpf(b.etica, 58.0 + 7.0 * conduta(m, "codigo"), 0.012)
	b.clima = lerpf(b.clima, 58.0 + 6.0 * conduta(m, "canal") + 4.0 * conduta(m, "intimidade"), 0.014)
	b.imprensa = lerpf(b.imprensa, 48.0 + 7.0 * conduta(m, "assessoria"), 0.012)
	for c in b.casais.duplicate(): _andar_casal(m, c)
	_novos_casais(m)
	_promessas(m)
	for c in b.crises: if c.aberta: _andar_crise(m, c)
	for f in b.favores: _andar_segredo(m, f)
	_apuracoes(m)
	if m.semana % 52 == 0: _povoar(m)
	if m.semana < int(b.prox) or not m.pendencias.is_empty(): return
	b.prox = m.semana + m.rng.randi_range(3, 8)
	var tipos := ["favor", "favor", "favor", "crise", "crise", "crise", "carta", "carta", "carta"]
	if adulto(m) and m.semana - int(b.vistos.get("denuncia", -999)) > 60 and m.rng.randf() < 0.12 * (1.3 - 0.2 * conduta(m, "codigo") - 0.15 * conduta(m, "intimidade")) * (1.8 - b.clima / 80.0): tipos = ["denuncia"]
	for i in 3:
		var t: String = m.sortear(tipos)
		if _acontece(t, m): return


## Filme prometido ao casal: vale o primeiro que receber o sinal verde depois da conversa com os dois no elenco.
static func _promessas(m: Mundo) -> void:
	for x in m.bastidores.get("promessas", []).duplicate():
		var c := par(m, x.x, x.y)
		if c.is_empty() or c.fase not in JUNTOS:   # separaram: ninguém cobra mais
			m.bastidores.promessas.erase(x)
			continue
		for f in m.meus():
			var g := Producao.gente(f)
			if f.get("sinal", -1) < int(x.s) or x.x not in g or x.y not in g: continue
			m.bastidores.promessas.erase(x)
			for id in [x.x, x.y]: m.mudar_relacao(id, 12.0)
			c.forca = clampf(c.forca + 8.0, 0.0, 100.0)
			nota(m, "casal", "Promessa cumprida: %s e %s estão juntos em %s." % [m.pessoa(x.x).nome, m.pessoa(x.y).nome, f.titulo], [x.x, x.y], f.id)
			break
		if x in m.bastidores.promessas and m.semana > int(x.ate):
			m.bastidores.promessas.erase(x)
			for id in [x.x, x.y]: m.mudar_relacao(id, -16.0)
			_soma(m, "imprensa", -2.0)
			nota(m, "casal", "%s e %s cansaram de esperar o filme prometido por %s." % [m.pessoa(x.x).nome, m.pessoa(x.y).nome, m.estudio.nome], [x.x, x.y])


static func _acontece(t: String, m: Mundo) -> bool:
	match t:
		"favor": return _novo_favor(m)
		"crise": return _nova_crise(m)
		"carta": return _nova_carta(m)
		"denuncia": return _nova_denuncia(m)
	return false


## Nota da coluna social. quem: ids das pessoas (sempre inventadas).
static func nota(m: Mundo, tipo: String, txt: String, quem := [], filme := "") -> void:
	m.bastidores.coluna.push_front({"s": m.semana, "tipo": tipo, "txt": txt, "quem": quem, "filme": filme})
	if m.bastidores.coluna.size() > 140: m.bastidores.coluna.resize(140)
	m.noticia("coluna", txt, filme, quem[0] if quem.size() and m.novatos.has(quem[0]) else "")


static func revista(ano: int) -> Dictionary:
	for r in Banco.bastidores.revistas: if ano <= int(r.ate): return r
	return Banco.bastidores.revistas[-1]


static func _ativos(m: Mundo, fases := ["desenvolvimento", "pre", "filmagem", "pos", "pronto", "cartaz"]) -> Array:
	# Filme com criança ou adolescente no elenco fica fora daqui: nem casal, nem favor, nem denúncia, nem crise passam por ele.
	return m.meus().filter(func(f): return f.fase in fases and not Mirins.tem(f))


static func _inventados(m: Mundo, f: Dictionary) -> Array:
	return Producao.gente(f).filter(func(id): return pode(m, id))


static func _entra(d: Dictionary, m: Mundo) -> bool:
	return m.ano() >= int(d.get("desde", 0)) and m.ano() <= int(d.get("ate", 9999))


## Preenche {x}, {y}, {xo}, {yo}, {filme}, {est}, {fig}, {empresa} e o que mais vier em d.
static func txt(m: Mundo, t: String, d: Dictionary) -> String:
	var v := {"est": m.estudio.nome}
	for k in ["x", "y"]:
		if d.get(k, "") != "":
			var p := m.pessoa(d[k])
			v[k] = p.nome
			v[k + "o"] = "a" if p.sexo == "F" else "o"
	if d.get("filme", "") != "": v.filme = m.filmes[d.filme].titulo
	if d.get("fig", "") != "":
		v.fig = m.bastidores.gente[d.fig].nome
		v.empresa = m.bastidores.gente[d.fig].empresa
	v.merge(d.get("mais", {}), true)
	return t.format(v)


# ---------------------------------------------------------------- casais

static func casal_de(m: Mundo, id: String) -> Dictionary:
	for c in m.bastidores.get("casais", []): if (c.a == id or c.b == id) and c.fase in JUNTOS: return c
	return {}


static func par(m: Mundo, a: String, b: String) -> Dictionary:
	for c in m.bastidores.get("casais", []): if (c.a == a and c.b == b) or (c.a == b and c.b == a): return c
	return {}


## Quem está junto rende mais na tela; quem acabou de se separar trava a cena.
static func quimica(m: Mundo, a: String, b: String) -> float:
	if m.bastidores.get("casais", []).is_empty(): return 0.0
	var c := par(m, a, b)
	if c.is_empty() or c.get("fingido", false): return 0.0
	match c.fase:
		"boato", "namoro", "noivado", "casados": return 1.5 + c.forca / 32.0
		"crise": return -2.5
		"separados": return -5.0 if m.semana - int(c.mudou) < 104 else 0.0
	return 0.0


## Por quem cada personagem se interessa: definido uma vez, pela pessoa.
static func interesse(p: Dictionary) -> Array:
	var h := absi(hash(p.id + "par")) % 100
	var outro := "M" if p.sexo == "F" else "F"
	return [outro] if h < 80 else ([p.sexo] if h < 91 else ["F", "M"])


static func combinam(m: Mundo, a: String, b: String) -> bool:
	if a == b or not pode(m, a) or not pode(m, b): return false
	var p := m.pessoa(a)
	var q := m.pessoa(b)
	return q.sexo in interesse(p) and p.sexo in interesse(q) and absi(int(p.nasc) - int(q.nasc)) <= 16


static func _novos_casais(m: Mundo) -> void:
	var b: Dictionary = m.bastidores
	if b.casais.filter(func(c): return c.fase in JUNTOS).size() >= 9: return
	for f in _ativos(m, ["pre", "filmagem"]):
		var v := _inventados(m, f)
		for i in v.size():
			for j in range(i + 1, v.size()):
				if m.rng.randf() < 0.012 * (1.0 + maxf(0.0, Elenco.quimica(m, v[i], v[j])) * 0.25): juntar(m, v[i], v[j], "boato", f.id)
	if m.rng.randf() < 0.085:
		var v := colunaveis(m)
		if v.size() > 1: juntar(m, m.sortear(v), m.sortear(v), "boato" if m.rng.randf() < 0.6 else "namoro", "")


static func juntar(m: Mundo, a: String, b: String, fase: String, filme: String) -> Dictionary:
	if not combinam(m, a, b) or not casal_de(m, a).is_empty() or not casal_de(m, b).is_empty() or not par(m, a, b).is_empty(): return {}
	var c := {"id": m.novo_id("k"), "a": a, "b": b, "fase": fase, "forca": m.rng.randf_range(42.0, 70.0), "desde": m.semana, "mudou": m.semana, "filme": filme, "fingido": false, "historia": []}
	m.bastidores.casais.push_front(c)
	_fase(m, c, fase)
	return c


static func _fase(m: Mundo, c: Dictionary, fase: String, chave := "") -> void:
	c.fase = fase
	c.mudou = m.semana
	var lista: Array = Banco.bastidores.casal[chave if chave else fase]
	var f := _filme_dos_dois(m, c)
	if f.is_empty(): lista = lista.filter(func(t): return not t.contains("{filme}"))
	var t := txt(m, m.sortear(lista), {"x": c.a, "y": c.b, "filme": f.get("id", "")})
	c.historia.append([m.semana, t])
	nota(m, "casal", t, [c.a, c.b], f.get("id", ""))
	var brilho: float = {"namoro": 1.0, "casados": 1.8, "separados": 1.4, "noivado": 1.0}.get(fase, 0.4)
	m.soma_fama(c.a, brilho)
	m.soma_fama(c.b, brilho)
	if not f.is_empty(): f.hype += brilho * 2.0
	if m.ano() >= 1998: m.postar(m.sortear(Banco.publico.contas[Critica.era(m.ano()).id]), "%s e %s... %s" % [m.pessoa(c.a).nome, m.pessoa(c.b).nome, {"boato": "eu já sabia", "namoro": "que casal", "noivado": "chorei", "casados": "me convidem na próxima", "crise": "não estou bem", "separados": "o amor acabou"}[fase]], f.get("id", ""), int(pow(10.0, m.rng.randf_range(2.0, 4.0))), int(pow(10.0, m.rng.randf_range(1.0, 2.6))), "medio")


## Filme do estúdio, ainda na ativa, em que os dois estão.
static func _filme_dos_dois(m: Mundo, c: Dictionary) -> Dictionary:
	for f in _ativos(m):
		var g := Producao.gente(f)
		if c.a in g and c.b in g: return f
	return {}


static func _andar_casal(m: Mundo, c: Dictionary) -> void:
	var b: Dictionary = m.bastidores
	if not pode(m, c.a) or not pode(m, c.b):
		b.casais.erase(c)
		return
	var tempo: int = m.semana - int(c.mudou)
	if c.fingido:
		var f: Dictionary = m.filmes.get(c.filme, {})
		if f.is_empty() or f.fase in ["catalogo", "cancelado"]: _fase(m, c, "separados")
		elif m.rng.randf() < 0.012 * (1.2 - 0.2 * conduta(m, "assessoria")):
			c.fingido = false
			_fase(m, c, "separados")
			abrir_crise(m, {"id": "fingido", "alvo": "pessoa", "titulo": "O namoro era contrato", "texto": "Apareceu o contrato do romance entre {x} e {y}, com data de início, de fim e cláusula de mãos dadas.", "calor": 48, "hype": 0.8}, 95.0, {"x": c.a, "y": c.b, "filme": c.filme})
		return
	if c.fase != "separados": c.forca = clampf(c.forca + m.rng.randfn(0.12, 2.6), 0.0, 100.0)
	var r := m.rng.randf()
	match c.fase:
		"boato":
			if tempo > 2 and r < 0.13:
				if m.rng.randf() < 0.62: _fase(m, c, "namoro")
				else: b.casais.erase(c)
		"namoro":
			if c.forca < 24.0: _fase(m, c, "separados")
			elif c.forca > 62.0 and tempo > 18 and r < 0.05: _fase(m, c, "noivado")
		"noivado":
			if c.forca < 26.0: _fase(m, c, "separados")
			elif tempo > 10 and r < 0.08: _fase(m, c, "casados")
		"casados":
			if c.forca < 32.0: _fase(m, c, "crise")
		"crise":
			if tempo > 5 and r < 0.1:
				if m.rng.randf() < 0.42:
					c.forca = 58.0
					_fase(m, c, "casados", "volta")
				else: _fase(m, c, "separados")
		"separados":
			if tempo > 26 and r < 0.003 and casal_de(m, c.a).is_empty() and casal_de(m, c.b).is_empty():
				c.forca = 52.0
				_fase(m, c, "namoro", "volta")
			elif tempo > 320: b.casais.erase(c)


## Convida dois inventados para o mesmo jantar. Só funciona se houver interesse dos dois lados.
static func jantar(m: Mundo, a: String, b: String) -> String:
	m.pagar(0.0015 * _local(m))
	m.bastidores.jantar = m.semana
	if not casal_de(m, a).is_empty() or not casal_de(m, b).is_empty(): return "Um dos dois já está com alguém. O jantar acabou cedo."
	if not combinam(m, a, b): return "Conversaram sobre trabalho a noite inteira e foram embora em carros separados."
	if m.rng.randf() < 0.42 + Elenco.quimica(m, a, b) * 0.03:
		juntar(m, a, b, "boato", "")
		return "Fecharam o restaurante. A coluna social já está ligando."
	return "Riram bastante, trocaram telefone, e por enquanto é só isso."


static func _nova_carta(m: Mundo, so := "") -> bool:
	var op := []
	for d in Banco.bastidores.cartas_casal:
		if so and d.id != so: continue
		if d.fase == "":
			for f in _ativos(m, ["filmagem", "pos", "pronto"]):
				var v := _inventados(m, f)
				for i in v.size():
					for j in range(i + 1, v.size()):
						if combinam(m, v[i], v[j]) and casal_de(m, v[i]).is_empty() and casal_de(m, v[j]).is_empty() and par(m, v[i], v[j]).is_empty(): op.append([d, {"a": v[i], "b": v[j], "id": ""}, f])
			continue
		for c in m.bastidores.casais:
			if c.fase != d.fase or c.fingido or "%s|%s" % [d.id, c.id] in m.bastidores.vistos: continue
			var f := _filme_dos_dois(m, c)
			if f.is_empty() or (d.id in ["licenca", "separacao_set"] and f.fase not in ["pre", "filmagem"]): continue
			op.append([d, c, f])
	if op.is_empty(): return false
	var x: Array = m.sortear(op)
	var d: Dictionary = x[0]
	m.bastidores.vistos["%s|%s" % [d.id, x[1].id if x[1].id else x[1].a + x[1].b]] = m.semana
	var ctx := {"x": x[1].a, "y": x[1].b, "filme": x[2].id}
	_pede(m, "casal", txt(m, d.titulo, ctx), txt(m, d.texto, ctx), d.opcoes.map(func(o): return {"t": o.t, "det": o.det, "custo": 0.0, "r": txt(m, o.r, ctx), "e": o}), ctx, "coracao", {"casal": x[1].id, "arte": "k_" + d.id})
	return true


## Põe uma decisão dos bastidores na mesa, com os rostos de quem está nela.
static func _pede(m: Mundo, sub: String, titulo: String, texto: String, opcoes: Array, ctx: Dictionary, ic: String, mais := {}) -> void:
	var quem := []
	for k in ["fig", "x", "y", "parente"]: if ctx.get(k, "") != "": quem.append(ctx[k])
	var p := {"tipo": "bastidor", "sub": sub, "titulo": titulo, "texto": texto, "opcoes": opcoes, "quem": quem, "ic": ic, "ctx": ctx, "filme": ctx.get("filme", "")}
	p.merge(mais, true)
	m.pendencias.append(p)


# ---------------------------------------------------------------- trocas de favor

static func _novo_favor(m: Mundo, so := "") -> bool:   # so: um favor certo, para foto e teste
	var op := []
	for d in Banco.bastidores.favores:
		if d.id != so if so else (not _entra(d, m) or m.semana - int(m.bastidores.vistos.get(d.id, -999)) < 90): continue
		for f in _ativos(m, d.fase):
			if d.id == "carro" and f.papeis[0].ator != "": continue
			if d.get("astro", false) and _inventados(m, f).is_empty(): continue
			op.append([d, f])
	if op.is_empty(): return false
	var x: Array = m.sortear(op)
	var d: Dictionary = x[0]
	var f: Dictionary = x[1]
	m.bastidores.vistos[d.id] = m.semana
	var fig := figura(m, d.papel)
	var valor := maxf(0.0005 * m.indice(), snappedf(float(d.get("caixa", 0.0)) * f.orcamento, 0.0001))
	var custo := snappedf(float(d.get("custo", 0.0)) * f.orcamento, 0.0001)
	var ctx := {"fig": fig.id, "filme": f.id, "mais": {"valor": m.dinheiro(valor), "valor_pago": m.dinheiro(custo)}}
	var extra := {"fav": d.id, "valor": valor}
	if d.get("parente", false):
		var papel := _papel_livre(f)
		var sexo: String = papel.get("sexo", "F" if m.rng.randf() < 0.5 else "M")
		if sexo not in ["F", "M"]: sexo = "F"
		var p := m.novo_talento("ator", m.estudio.pais, sexo, clampi((int(papel.get("idade_min", 21)) + int(papel.get("idade_max", 34))) / 2, MIN_IDADE, 60), 38.0)
		p.id = m.novo_id("n")
		p.fama = 2.0
		p.bio = "Personagem do jogo. Entrou no cinema pela mão de %s." % fig.nome
		extra.parente = p
		ctx.mais.parente = "%s %s" % ["a sobrinha" if sexo == "F" else "o sobrinho", p.nome]
	if d.id in ["carro", "quadro"]:
		var c := _cliente(m, f)
		if c == "": return false
		extra.cliente = c
		ctx.x = c
		ctx.mais.cliente = m.pessoa(c).nome
	if d.get("astro", false):
		ctx.x = m.sortear(_inventados(m, f))
		ctx.mais.astro = m.pessoa(ctx.x).nome
	var ganho := txt(m, d.ganha, ctx)
	var ops := [{"t": d.aceitar, "det": ganho, "custo": custo, "faz": "aceitar", "r": ""}]
	if d.has("limpo"): ops.append({"t": d.limpo, "det": "às claras, sem segredo", "custo": 0.0, "faz": "limpo", "r": txt(m, d.limpo_txt, ctx)})
	ops.append({"t": "Recusar com educação", "det": "nada muda", "custo": 0.0, "faz": "recusar", "r": "%s sorriu, guardou os papéis e disse que entendia." % fig.nome})
	if d.get("crime", false): ops.append({"t": "Denunciar", "det": "pode haver troco", "custo": 0.0, "faz": "denunciar", "r": ""})
	extra.resumo = "%s; em troca, %s" % [ganho, txt(m, d.preco, ctx)]
	_pede(m, "favor", d.titulo, txt(m, d.carta, ctx), ops, ctx, "dinheiro", extra)
	return true


static func _papel_livre(f: Dictionary) -> Dictionary:
	if f.fase != "desenvolvimento": return {}
	for i in range(f.papeis.size() - 1, 0, -1): if f.papeis[i].ator == "" and int(f.papeis[i].idade_max) >= MIN_IDADE: return f.papeis[i]
	return {}


static func _cliente(m: Mundo, f: Dictionary) -> String:
	var p: Dictionary = f.papeis[0]
	var v := colunaveis(m).filter(func(id):
		var q := m.pessoa(id)
		var a := m.ano() - int(q.nasc)
		return int(q.bits) & 1 and (q.sexo == p.sexo or p.sexo == "X") and a >= int(p.idade_min) - 6 and a <= int(p.idade_max) + 8 and id not in Producao.gente(f) and Censura.aceita(m, f, id, "p0") == "")
	return m.sortear(v) if v.size() else ""


static func _efeito(m: Mundo, f: Dictionary, e: Dictionary) -> void:
	if not f.is_empty():
		f.ajuste += Producao._faixa(m, e.get("q", 0)) * 0.62
		f.hype += float(e.get("hype", 0))
		f.aj_critica += float(e.get("critica", 0))
		f.aj_publico += float(e.get("publico", 0))
		var s := int(e.get("semanas", 0))
		if s > 0 and f.fase in Producao.FASES:
			f.prazo[f.fase] = int(f.prazo[f.fase]) + s
			for id in Producao.gente(f): m.estender(id, f.id, s)
	for k in ["etica", "clima", "imprensa"]: _soma(m, k, float(e.get(k, 0)))


static func _decidir_favor(m: Mundo, p: Dictionary, op: Dictionary) -> String:
	var d := _modelo("favores", p.fav)
	var f: Dictionary = m.filmes[p.filme]
	var fig: Dictionary = m.bastidores.gente[p.ctx.fig]
	match op.faz:
		"aceitar":
			var e: Dictionary = d.duplicate()
			_efeito(m, f, e)
			if float(d.get("caixa", 0.0)) > 0.0: m.receber(p.valor)
			if op.custo > 0.0: m.paga_filme(f, op.custo)
			fig.rel += 20.0
			var r := "Combinado. %s mandou flores, sem cartão." % fig.nome
			if p.has("parente"):
				var a: Dictionary = p.parente
				m.novatos[a.id] = a
				var cargo := ""
				if f.fase == "desenvolvimento":
					for i in range(f.papeis.size() - 1, 0, -1): if f.papeis[i].ator == "" and f.papeis[i].sexo in [a.sexo, "X"]: cargo = "p%d" % i; break
				if cargo != "" and Censura.aceita(m, f, a.id, cargo) == "":
					m.contratar(f, a.id, cargo, {"cache": 0.0, "pct": 0.0})
					r = "%s agora é %s em %s. A equipe de elenco não disse nada, e disse tudo." % [a.nome, f.papeis[cargo.substr(1).to_int()].nome, f.titulo]
				else: r = "%s ganhou uma fala em %s. O diretor filmou de longe." % [a.nome, f.titulo]
			if p.has("cliente") and f.papeis[0].ator == "" and f.fase == "desenvolvimento":
				m.contratar(f, p.cliente, "p0", {"cache": snappedf(Elenco.preco(m, p.cliente) * 1.15, 0.001), "pct": 0.0})
				r = "%s é a escolha do estúdio para %s. Quem fez teste ficou sabendo pelo jornal." % [m.pessoa(p.cliente).nome, f.titulo]
			m.bastidores.favores.push_front({"id": m.novo_id("v"), "fav": d.id, "fig": fig.id, "filme": f.id, "s": m.semana, "valor": p.valor if d.get("caixa", 0.0) else op.custo, "txt": p.resumo, "risco": float(d.risco), "estado": "segredo", "cobrou": false, "tipo": "favor"})
			f.diario.push_front([m.semana, r])
			return r
		"limpo":
			f.hype += float(d.get("limpo_hype", 0.0))
			var g: float = float(d.get("limpo_ganha", 0.0)) * f.orcamento
			if g > 0.0: m.receber(g)
			_soma(m, "etica", 3.0)
			fig.rel += 6.0
			return op.r + (" Entraram %s." % m.dinheiro(g) if g > 0.0 else "")
		"recusar":
			_soma(m, "etica", 1.5)
			fig.rel -= 8.0
			return op.r
		"denunciar":
			_soma(m, "etica", 7.0)
			_soma(m, "clima", 3.0)
			m.estudio.prestigio = minf(100.0, m.estudio.prestigio + 0.6)
			fig.fora = true
			nota(m, "favor", "%s (%s) responde a uma investigação aberta depois da denúncia de %s." % [fig.nome, fig.empresa, m.estudio.nome], [], f.id)
			if m.rng.randf() < 0.35:
				_soma(m, "imprensa", -6.0)
				f.hype -= 3.0
				return "%s perdeu o cargo, mas ainda tem amigos. Duas portas se fecharam para %s esta semana." % [fig.nome, f.titulo]
			return "%s vai ter que se explicar. A equipe inteira soube, e aplaudiu." % fig.nome
	return ""


static func _modelo(lista: String, id: String) -> Dictionary:
	for d in Banco.bastidores[lista]: if d.id == id: return d
	return {}


## Segredo guardado: pode ser cobrado, pode vazar, e com o tempo ninguém mais lembra.
static func _andar_segredo(m: Mundo, s: Dictionary) -> void:
	if s.estado != "segredo": return
	var idade: int = m.semana - int(s.s)
	if idade > 270:
		s.estado = "esquecido"
		return
	var imp: float = 1.35 - 0.2 * conduta(m, "codigo") - 0.1 * conduta(m, "juridico")
	if m.rng.randf() < s.risco / 52.0 * maxf(0.4, imp):
		vazar(m, s)
	elif s.tipo == "favor" and not s.cobrou and idade > 12 and m.pendencias.is_empty() and m.rng.randf() < 0.012: _cobra(m, s)


## Quem fez o favor volta para cobrar.
static func _cobra(m: Mundo, s: Dictionary) -> void:
	s.cobrou = true
	var fig: Dictionary = m.bastidores.gente[s.fig]
	var preco := snappedf(maxf(float(s.valor) * 0.6, 0.002 * m.indice()), 0.0001)
	_pede(m, "cobranca", "A conta chegou", "%s voltou. Lembrou do que fez por %s, elogiou a mobília e disse que precisa de %s até sexta." % [fig.nome, m.filmes[s.filme].titulo, m.dinheiro(preco)], [
		{"t": "Pagar e encerrar", "det": m.dinheiro(preco), "custo": preco, "faz": "pagar", "r": "%s contou as notas na sua frente." % fig.nome},
		{"t": "Mandar embora", "det": "pode vazar", "custo": 0.0, "faz": "expulsar", "r": ""},
		{"t": "Contar tudo antes dele", "det": "crise menor, consciência limpa", "custo": 0.0, "faz": "confessar", "r": ""}], {"fig": fig.id, "filme": s.filme}, "dinheiro", {"segredo": s.id})


static func vazar(m: Mundo, s: Dictionary, calor := 0.0) -> void:
	s.estado = "vazou"
	var grave: bool = s.tipo == "abafado"
	var tpl := {"id": "vazou", "alvo": "estudio", "titulo": "O que %s escondeu" % m.estudio.nome if grave else "Vazou o acordo de %s" % m.filmes[s.filme].titulo, "texto": m.sortear(Banco.bastidores.vazou), "calor": 84.0 if grave else 40.0 + float(s.risco) * 50.0, "clima": -8 if grave else -3, "prestigio": true}
	if calor > 0.0: tpl.calor = calor
	if grave: tpl.texto = "Quem denunciou contou à imprensa que {est} recebeu o relato, não apurou e deixou {o} trabalhando. Outras pessoas confirmam."
	abrir_crise(m, tpl, 97.0, {"filme": s.filme, "mais": {"o": s.txt}})


# ---------------------------------------------------------------- denúncias

static func _nova_denuncia(m: Mundo, so := "") -> bool:
	var fs := _ativos(m, ["pre", "filmagem", "pos"])
	var ds: Array = Banco.bastidores.denuncias.filter(func(d): return d.id == so if so else _entra(d, m))
	if fs.is_empty(): return false
	m.bastidores.vistos.denuncia = m.semana
	var d: Dictionary = m.sortear(ds)
	var f: Dictionary = m.sortear(fs)
	var fig := figura(m, d.fig)
	var ctx := {"fig": fig.id, "filme": f.id}
	var c := snappedf(maxf(0.002 * _local(m), 0.006 * f.orcamento), 0.0001)
	_pede(m, "denuncia", d.titulo, txt(m, d.texto, ctx), [
		{"t": "Acolher, afastar e apurar", "det": m.dinheiro(c), "custo": c, "faz": "apurar", "r": "%s está fora do set desde hoje. Quem denunciou tem advogado, sigilo e o emprego garantido." % fig.nome},
		{"t": "Levar à justiça com quem denunciou", "det": m.dinheiro(c * 1.6), "custo": c * 1.6, "faz": "justica", "r": "O estúdio pagou a defesa de quem falou e entregou tudo o que tinha à polícia."},
		{"t": "Conversar em particular com quem foi acusado", "det": "quem falou fica sem proteção", "custo": 0.0, "faz": "conversar", "r": "%s negou, pediu desculpas pelo \"mal-entendido\" e continua no set. Quem denunciou passou a almoçar em casa." % fig.nome},
		{"t": "Guardar na gaveta", "det": "vai voltar, e pior", "custo": 0.0, "faz": "abafar", "r": "O papel foi para a gaveta. Todo mundo no estúdio sabe em qual."}], ctx, "alerta", {"arte": "d_" + d.id})
	return true


static func _decidir_denuncia(m: Mundo, p: Dictionary, op: Dictionary) -> String:
	var fig: Dictionary = m.bastidores.gente[p.ctx.fig]
	var f: Dictionary = m.filmes[p.filme]
	if op.custo > 0.0: m.pagar(op.custo)
	match op.faz:
		"apurar", "justica":
			fig.fora = true
			_soma(m, "etica", 8.0)
			_soma(m, "clima", 9.0)
			m.bastidores.apura.append({"s": m.semana + (3 if op.faz == "apurar" else 8) - mini(2, conduta(m, "canal")), "fig": fig.id, "filme": f.id, "justica": op.faz == "justica"})
		"conversar", "abafar":
			var pior: bool = op.faz == "abafar"
			_soma(m, "etica", -18.0 if pior else -11.0)
			_soma(m, "clima", -16.0 if pior else -11.0)
			f.ajuste -= 1.6 if pior else 1.0
			m.bastidores.favores.push_front({"id": m.novo_id("v"), "fav": "denuncia", "fig": fig.id, "filme": f.id, "s": m.semana, "valor": 0.0, "txt": fig.nome, "risco": 2.4 if pior else 1.6, "estado": "segredo", "cobrou": true, "tipo": "abafado"})
	return op.r


static func _apuracoes(m: Mundo) -> void:
	for a in m.bastidores.apura.duplicate():
		if int(a.s) > m.semana: continue
		m.bastidores.apura.erase(a)
		var fig: Dictionary = m.bastidores.gente[a.fig]
		m.estudio.prestigio = minf(100.0, m.estudio.prestigio + 0.8)
		_soma(m, "imprensa", 4.0)
		nota(m, "denuncia", ("A justiça condena %s (%s). %s apoiou quem denunciou desde o primeiro dia." if a.justica else "%s (%s) não trabalha mais com %s depois de uma apuração independente.") % [fig.nome, fig.empresa, m.estudio.nome], [], a.filme)


# ---------------------------------------------------------------- polêmicas

static func abertas(m: Mundo) -> Array:
	return m.bastidores.get("crises", []).filter(func(c): return c.aberta)


static func _nova_crise(m: Mundo, so := "") -> bool:
	if abertas(m).size() >= 3 and not so: return false
	var op := []
	for d in Banco.bastidores.crises:
		if d.id != so if so else (not _entra(d, m) or m.semana - int(m.bastidores.vistos.get(d.id, -999)) < 130): continue
		if d.alvo == "estudio":
			op.append([d, {}])
			continue
		for f in _ativos(m, [d.fase] if d.has("fase") else ["filmagem", "pos", "pronto", "cartaz"]):
			if d.has("generos") and f.genero not in d.generos: continue
			if d.get("autor", false) and f.autor != "" and not pode(m, f.autor): continue   # nada que acuse um roteirista real
			var v := _inventados(m, f) if d.alvo == "pessoa" else []
			if d.alvo == "pessoa" and v.size() < (2 if d.get("par", false) else 1): continue
			for i in (3 if d.id == "boicote" and f.has("adulto") else 1): op.append([d, f])
	if op.is_empty(): return false
	var x: Array = m.sortear(op)
	var d: Dictionary = x[0]
	m.bastidores.vistos[d.id] = m.semana
	var ctx := {"filme": x[1].get("id", "")}
	if d.alvo == "pessoa":
		var v := _inventados(m, x[1])
		ctx.x = m.sortear(v)
		if d.get("par", false):
			v.erase(ctx.x)
			ctx.y = m.sortear(v)
	abrir_crise(m, d, m.rng.randf_range(d.culpa[0], d.culpa[1]), ctx)
	return true


static func abrir_crise(m: Mundo, d: Dictionary, culpa: float, ctx: Dictionary) -> Dictionary:
	var c := {"id": m.novo_id("c"), "tpl": d.id, "titulo": txt(m, d.titulo, ctx), "texto": txt(m, d.texto, ctx), "calor": clampf(float(d.calor) * m.rng.randf_range(0.85, 1.2) * (1.12 - m.bastidores.imprensa / 420.0), 12.0, 96.0),
		"culpa": culpa, "sabe": culpa > 95.0, "hype": float(d.get("hype", 0.0)), "ctx": ctx, "filme": ctx.get("filme", ""), "s": m.semana, "aberta": true, "usadas": [], "ult": -9, "log": [], "curva": [], "volta": 0, "apura": -1, "processo": -1, "estourou": false, "fim": ""}
	_soma(m, "clima", float(d.get("clima", 0)))
	if d.get("prestigio", false): m.estudio.prestigio = maxf(1.0, m.estudio.prestigio - 0.8)
	m.bastidores.crises.push_front(c)
	if m.bastidores.crises.size() > 60: m.bastidores.crises.resize(60)
	nota(m, "crise", c.texto, _quem(ctx), c.filme)
	var ops := []
	for a in ["silencio", "apurar", "negar", "admitir", "corrigir"]:
		var x: Dictionary = Banco.bastidores.acoes[a]
		ops.append({"t": x.nome, "det": m.dinheiro(custo_acao(m, c, a)) if x.has("custo") else "sem custo", "custo": custo_acao(m, c, a), "faz": a, "r": ""})
	_pede(m, "crise", c.titulo, c.texto, ops, ctx, "alerta", {"crise": c.id, "arte": "c_" + d.id})
	return c


static func _quem(ctx: Dictionary) -> Array:
	var v := []
	for k in ["x", "y"]: if ctx.get(k, "") != "": v.append(ctx[k])
	return v


static func custo_acao(m: Mundo, c: Dictionary, a: String) -> float:
	var base: float = m.filmes[c.filme].orcamento if c.filme != "" else 0.0
	return snappedf(float(Banco.bastidores.acoes[a].get("custo", 0.0)) * maxf(base, 2.0 * _local(m)) * (1.0 - 0.15 * conduta(m, "juridico") if a == "processo" else 1.0), 0.0001)


## Por que a ação não pode ser usada agora; vazio quando pode.
static func impede(m: Mundo, c: Dictionary, a: String) -> String:
	if not c.aberta: return "O assunto já morreu."
	if int(c.ult) == m.semana: return "Uma resposta por semana. Espere a repercussão."
	if a != "silencio" and a in c.usadas: return "Isso já foi feito."
	if a == "surfar" and c.filme == "": return "Só com um filme para divulgar."
	if a == "entrevista" and c.ctx.get("x", "") == "" and c.filme == "": return "Ninguém para mandar à entrevista."
	return ""


static func agir(m: Mundo, c: Dictionary, a: String) -> String:
	var nao := impede(m, c, a)
	if nao: return nao
	c.usadas.append(a)
	c.ult = m.semana
	var custo := custo_acao(m, c, a)
	if custo > 0.0: m.pagar(custo)
	var f: Dictionary = m.filmes.get(c.filme, {})
	var r := ""
	match a:
		"silencio":
			c.calor *= 0.76
			if c.culpa > 55.0 and m.rng.randf() < 0.35: c.volta = m.semana + m.rng.randi_range(4, 11)
			r = "Ninguém atendeu o telefone. Os jornais foram procurar outro assunto."
		"apurar":
			c.apura = m.semana + 2
			r = "Alguém de confiança começou a fazer perguntas. Resposta em duas semanas."
		"negar":
			if c.culpa < 35.0:
				c.calor *= 0.42
				_soma(m, "imprensa", 2.0)
				r = "O desmentido veio com documentos. A história murchou."
			elif m.rng.randf() < c.culpa / 125.0:
				c.calor = minf(100.0, c.calor + 26.0)
				c.sabe = true
				_soma(m, "etica", -5.0)
				_soma(m, "imprensa", -6.0)
				r = "Horas depois do desmentido apareceu a prova. Agora são duas histórias: o caso e a mentira."
			else:
				c.calor *= 0.66
				if c.culpa > 60.0: c.volta = m.semana + m.rng.randi_range(5, 14)
				r = "Colou. Por enquanto."
		"admitir":
			if c.culpa >= 50.0:
				c.calor *= 0.4
				_soma(m, "imprensa", 5.0)
				_soma(m, "etica", 3.0)
				m.estudio.prestigio = maxf(1.0, m.estudio.prestigio - 0.4)
				r = "Sem desculpa pela metade e sem culpar o estagiário. A imprensa estranhou, e respeitou."
			else:
				c.calor *= 0.85
				m.estudio.prestigio = maxf(1.0, m.estudio.prestigio - 1.2)
				r = "O estúdio pediu desculpas por algo que não fez. Todo mundo achou esquisito."
		"entrevista":
			var quem: String = c.ctx.get("x", "")
			var labia: float = (Elenco.atrib(m, quem, "carisma") if quem != "" else 50.0 + m.estudio.prestigio * 0.2) + 7.0 * conduta(m, "assessoria") + (m.bastidores.imprensa - 50.0) * 0.3 - c.culpa * 0.22
			var nome: String = m.pessoa(quem).nome if quem != "" else "O estúdio"
			if m.rng.randf() * 100.0 < labia:
				c.calor *= 0.38
				if f: f.hype += 5.0
				if quem != "": m.soma_fama(quem, 1.2)
				r = "%s respondeu tudo olhando para a câmera. No fim, o apresentador pediu autógrafo." % nome
			else:
				c.calor = minf(100.0, c.calor + 17.0)
				r = "%s se enrolou na segunda pergunta. O trecho está passando em todo canto." % nome
		"processo":
			c.processo = m.semana + maxi(3, 10 - 2 * conduta(m, "juridico"))
			c.calor *= 0.9
			r = "Os advogados entraram com a ação. Sentença em %s." % Mundo.semanas_txt(c.processo - m.semana)
		"corrigir":
			c.calor *= 0.5
			c.culpa = maxf(0.0, c.culpa - 45.0)
			c.volta = 0
			_soma(m, "clima", 7.0)
			_soma(m, "etica", 5.0)
			r = "O estúdio pagou, mudou a regra e mostrou o que mudou. Custou caro e valeu."
		"surfar":
			f.hype += c.calor * 0.17
			c.calor = minf(100.0, c.calor * 1.08 + 3.0)
			m.estudio.prestigio = maxf(1.0, m.estudio.prestigio - 0.9)
			_soma(m, "clima", -3.0)
			_soma(m, "imprensa", -2.0)
			r = "O novo cartaz de %s traz a manchete como frase de divulgação." % f.titulo
	c.log.append([m.semana, a, r])
	return r


static func _andar_crise(m: Mundo, c: Dictionary) -> void:
	c.calor = clampf(c.calor * (0.945 - 0.018 * conduta(m, "assessoria")) + m.rng.randf_range(-1.5, 1.2 + c.culpa * 0.035), 0.0, 100.0)
	c.curva.append(snappedf(c.calor, 0.1))
	var f: Dictionary = m.filmes.get(c.filme, {})
	if f and f.fase in ["filmagem", "pos", "pronto", "cartaz"]: f.hype += c.hype * c.calor / 70.0
	if c.calor > 55.0:
		m.estudio.prestigio = maxf(1.0, m.estudio.prestigio - 0.07)
		_soma(m, "imprensa", -0.35)
		_soma(m, "clima", -0.3)
	if int(c.volta) == m.semana:
		c.calor = minf(100.0, c.calor + 32.0)
		c.log.append([m.semana, "volta", "O assunto voltou, agora com testemunhas."])
		nota(m, "crise", "Volta à tona: %s" % c.titulo, _quem(c.ctx), c.filme)
	if int(c.apura) == m.semana:
		c.sabe = true
		c.log.append([m.semana, "apurar", "A apuração terminou. %s" % veredito(c)])
	if int(c.processo) == m.semana:
		if m.rng.randf() < 1.02 - c.culpa / 100.0 + 0.07 * conduta(m, "juridico"):
			var v := snappedf(custo_acao(m, c, "processo") * 2.4, 0.0001)
			m.receber(v)
			c.calor *= 0.15
			_soma(m, "imprensa", 3.0)
			c.log.append([m.semana, "processo", "O estúdio ganhou a causa e %s de indenização." % m.dinheiro(v)])
		else:
			c.calor = minf(100.0, c.calor + 20.0)
			m.pagar(custo_acao(m, c, "processo") * 1.5)
			c.sabe = true
			c.log.append([m.semana, "processo", "O estúdio perdeu. A sentença foi lida ao vivo."])
	if c.calor >= 88.0 and not c.estourou:
		c.estourou = true
		m.estudio.prestigio = maxf(1.0, m.estudio.prestigio - 2.2)
		if f: f.aj_publico -= 1.5
		c.log.append([m.semana, "estouro", "Virou assunto nacional. Um patrocinador rompeu o contrato."])
		m.pagar(0.02 * (f.orcamento if f else _local(m)))
	if c.calor < 8.0 and int(c.volta) <= m.semana and int(c.processo) <= m.semana:
		c.aberta = false
		c.fim = "Esfriou em %s." % Mundo.semanas_txt(maxi(1, m.semana - int(c.s)))
		if not c.estourou and "admitir" in c.usadas or "corrigir" in c.usadas: m.estudio.prestigio = minf(100.0, m.estudio.prestigio + 0.5)


static func veredito(c: Dictionary) -> String:
	if c.culpa < 30.0: return "A história é falsa. Dá para desmentir."
	if c.culpa < 60.0: return "Tem um fundo de verdade, mal contado."
	return "É verdade. Negar seria um erro."


# ---------------------------------------------------------------- respostas

static func decidir(m: Mundo, p: Dictionary, op: Dictionary) -> String:
	match p.sub:
		"favor": return _decidir_favor(m, p, op)
		"denuncia": return _decidir_denuncia(m, p, op)
		"crise":
			for c in m.bastidores.crises: if c.id == p.crise: return agir(m, c, op.faz)
		"cobranca":
			var s := {}
			for x in m.bastidores.favores: if x.id == p.segredo: s = x
			match op.faz:
				"pagar":
					m.pagar(op.custo)
					s.risco *= 0.6
					return op.r
				"expulsar":
					if m.rng.randf() < 0.55:
						vazar(m, s)
						return "Saiu sem bater a porta. O telefone da redação tocou meia hora depois."
					return "Saiu sem bater a porta. Por enquanto, silêncio."
				"confessar":
					vazar(m, s, 34.0)
					_soma(m, "etica", 9.0)
					_soma(m, "imprensa", 4.0)
					return "O estúdio contou primeiro, com data, valor e nome. Doeu menos do que parecia."
		"casal":
			var e: Dictionary = op.e
			var f: Dictionary = m.filmes.get(p.filme, {})
			_efeito(m, f, e)
			for k in ["x", "y"]: m.mudar_relacao(p.ctx[k], float(e.get("rel", 0)))
			var c := par(m, p.ctx.x, p.ctx.y)
			if e.get("promessa", false): m.bastidores.get_or_add("promessas", []).append({"x": p.ctx.x, "y": p.ctx.y, "s": m.semana + 1, "ate": m.semana + 104})
			if e.get("fingido", false):
				c = juntar(m, p.ctx.x, p.ctx.y, "namoro", p.filme)
				if c: c.fingido = true
			if c:
				c.forca = clampf(c.forca + float(e.get("forca", 0)), 0.0, 100.0)
				if c.fase == "boato" and m.rng.randf() < float(e.get("assume", 0.0)): _fase(m, c, "namoro")
			if f: f.diario.push_front([m.semana, op.r])
			return op.r
	return ""
