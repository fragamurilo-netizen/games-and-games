class_name Olheiros
extends RefCounted
## Caça-talentos: olheiros viajam, assistem a peças, mostras e canais e mandam relatórios com margem de erro. Quem
## agrada faz teste de câmera, assina contrato de revelação, estuda e estreia nos filmes da casa. Entram na busca
## pessoas reais que ainda não começaram a carreira naquele ano e, quando elas acabam, talentos inventados.

const BUSCAS := {"ator": "Atores e atrizes", "direcao": "Direção", "roteiro": "Roteiro", "fotografia": "Fotografia", "musica": "Música", "montagem": "Montagem"}
const UM := {"ator": {"F": "atriz", "M": "ator", "X": "intérprete"}, "direcao": {"F": "diretora", "M": "diretor", "X": "direção"}, "roteiro": {"F": "roteirista", "M": "roteirista", "X": "roteirista"},
	"fotografia": {"F": "fotógrafa", "M": "fotógrafo", "X": "fotografia"}, "musica": {"F": "compositora", "M": "compositor", "X": "música"}, "montagem": {"F": "montadora", "M": "montador", "X": "montagem"}}
const TESTE_ABERTO := 8          ## quantas pessoas vão à fila de um teste aberto
const TETO_TREINO := 14.0
const INTERESSE_MIN := 42.0

static var _ocultos := {}        ## "ano|bit" -> {iso: [linhas da base]}
static var _industria := {}


# ---------------------------------------------------------------- estado

static func comecar(m: Mundo) -> void:
	m.olheiros = {"equipe": [], "candidatos": [], "relatorios": [], "casa": {}, "ex": []}
	var primeiro := _olheiro(m, m.estudio.pais)
	if m.estudio.porte != "independente": m.olheiros.equipe.append(primeiro)
	else: m.olheiros.candidatos.append(primeiro)
	_novos_candidatos(m)


static func maximo(m: Mundo) -> int:
	return 1 + m.nivel("elenco")


static func vagas(m: Mundo) -> int:
	return 3 + m.nivel("elenco") * 2


static func da_casa(m: Mundo, id: String) -> Dictionary:
	return m.olheiros.get("casa", {}).get(id, {})


## Quanto olheiros, contratados e aulas custam por semana.
static func folha(m: Mundo) -> float:
	var t := 0.0
	for s in m.olheiros.get("equipe", []): t += s.salario
	for id in m.olheiros.get("casa", {}):
		var c: Dictionary = m.olheiros.casa[id]
		if c.emprestado < m.semana: t += c.salario
		if c.curso != "": t += custo_aula(m)
	return t


static func _preco_local(m: Mundo, iso: String) -> float:
	return m.indice() * (0.25 + 0.75 * Banco.custo_pais(iso))


static func custo_aula(m: Mundo) -> float:
	return 0.0004 * _preco_local(m, m.estudio.pais)


static func custo_teste(m: Mundo) -> float:
	return snappedf(0.004 * _preco_local(m, m.estudio.pais), 0.0001)


static func custo_imprensa(m: Mundo) -> float:
	return snappedf(0.03 * _preco_local(m, m.estudio.pais), 0.0001)


static func custo_aberto(m: Mundo) -> float:
	return snappedf(0.014 * _preco_local(m, m.estudio.pais), 0.0001)


# ---------------------------------------------------------------- onde há gente

## Quem existe na base e ainda não começou a carreira naquele ano, por país.
static func ocultos(ano: int, bit: int) -> Dictionary:
	var ch := "%d|%d" % [ano, bit]
	if not _ocultos.has(ch):
		if _ocultos.size() > 14: _ocultos.clear()
		var d := {}
		for i in Banco.G.size():
			var id_ := ano - Banco.g_nasc[i]
			if id_ < 18 or id_ > 48 or (Banco.g_bits[i] & bit) == 0 or int(Banco.G[i][15]) <= ano or (Banco.g_morte[i] > 0 and ano >= Banco.g_morte[i]): continue
			var iso: String = Banco.G[i][7]
			if not d.has(iso): d[iso] = []
			d[iso].append(i)
		_ocultos[ch] = d
	return _ocultos[ch]


## De 0 a 1: tradição de cinema do país somada a quem está para surgir por lá.
static func riqueza(ano: int, iso: String, papel: String) -> float:
	if _industria.is_empty():
		for r in Banco.G: _industria[r[7]] = _industria.get(r[7], 0) + 1
	var novos: int = ocultos(ano, int(Banco.PAPEIS[papel])).get(iso, []).size()
	return clampf(0.1 + 0.55 * log(1.0 + _industria.get(iso, 0)) / log(9000.0) + 0.4 * log(1.0 + novos) / log(400.0), 0.05, 1.0)


## Lugares de busca que existem na época e servem para o que se procura.
static func fontes(ano: int, papel: String) -> Array:
	return Banco.olheiros.fontes.keys().filter(func(k):
		var f: Dictionary = Banco.olheiros.fontes[k]
		return ano >= int(f.de) and ano <= int(f.ate) and papel in f.busca)


static func custo_missao(m: Mundo, iso: String, fonte: String, semanas: int) -> float:
	var f: Dictionary = Banco.olheiros.fontes[fonte]
	var viagem := 0.0 if iso == m.estudio.pais else 0.004
	return snappedf((viagem + 0.0011 * semanas * (1.0 if iso == m.estudio.pais else 1.5)) * float(f.custo) * _preco_local(m, iso), 0.0001)


# ---------------------------------------------------------------- equipe

static func _olheiro(m: Mundo, iso := "") -> Dictionary:
	if iso == "": iso = m.sortear(["US", "GB", "FR", "IT", "BR", "KR", "JP", "IN", "MX", "ES", "DE", "AR", "NG", "CN", "SE", "PL", "EG", "TR", m.estudio.pais, m.estudio.pais, m.estudio.pais])
	var sexo := "F" if m.rng.randf() < 0.5 else "M"
	var idade := m.rng.randi_range(31, 66)
	var jeito: String = m.sortear(Banco.olheiros.jeitos.keys())
	var j: Array = Banco.olheiros.jeitos[jeito]
	var olho := int(clampf(m.rng.randfn(56.0 + (idade - 31) * 0.35, 13.0) + float(j[3]), 25, 95))
	var faro := int(clampf(m.rng.randfn(64.0 - (idade - 31) * 0.15, 13.0) + float(j[4]), 25, 95))
	var perto := Banco.paises.keys().filter(func(x): return x != iso and Banco.paises[x].get("lingua", "") == Banco.paises.get(iso, {}).get("lingua", "?"))
	var contatos := [iso]
	for k in 1 + int(m.rng.randf() < 0.5) + (2 if jeito == "viajado" else 0):
		var c: String = m.sortear(perto) if perto and m.rng.randf() < 0.4 else m.sortear(["US", "GB", "FR", "IT", "BR", "KR", "JP", "IN", "MX", "ES", "DE", "AR", "NG", "CN", "HK", "SE", "PL", "EG", "TR", "AU", "ZA", "ID", "TH", "PH", "CO"])
		if c not in contatos: contatos.append(c)
	var valor := pow((olho * 1.15 + faro * 0.85) / 200.0, 2.4)
	return {"id": m.novo_id("o"), "nome": Nomes.pessoa(m.rng, iso, sexo, m.ano() - idade), "iso": iso, "sexo": sexo, "nasc": m.ano() - idade, "olho": olho, "faro": faro, "contatos": contatos, "jeito": jeito,
		"salario": snappedf((0.0007 + valor * 0.0052) * _preco_local(m, m.estudio.pais), 0.00001), "missao": {}, "ultima": {}, "achados": 0, "desde": m.semana}


static func _novos_candidatos(m: Mundo) -> void:
	var c: Array = m.olheiros.candidatos
	while c.size() > 2: c.pop_front()
	while c.size() < 4: c.append(_olheiro(m))


static func contratar(m: Mundo, sid: String) -> bool:
	if m.olheiros.equipe.size() >= maximo(m): return false
	for s in m.olheiros.candidatos:
		if s.id != sid: continue
		m.olheiros.candidatos.erase(s)
		s.desde = m.semana
		m.olheiros.equipe.append(s)
		return true
	return false


static func dispensar(m: Mundo, sid: String) -> void:
	for s in m.olheiros.equipe.duplicate():
		if s.id == sid:
			m.pagar(s.salario * 6.0)
			m.olheiros.equipe.erase(s)
			m.olheiros.ex.append({"id": s.id, "nome": s.nome, "iso": s.iso, "sexo": s.sexo, "nasc": s.nasc, "jeito": s.jeito})


static func olheiro(m: Mundo, sid: String) -> Dictionary:
	for l in [m.olheiros.equipe, m.olheiros.ex, m.olheiros.candidatos]:
		for s in l: if s.id == sid: return s
	return {}


## missao: {iso, fonte, papel, sexo, i0, i1, foco, semanas}
static func enviar(m: Mundo, sid: String, mi: Dictionary) -> bool:
	var s := olheiro(m, sid)
	var custo := custo_missao(m, mi.iso, mi.fonte, int(mi.semanas))
	if s.is_empty() or not s.missao.is_empty() or custo > m.estudio.caixa: return false
	m.pagar(custo)
	s.missao = mi.duplicate()
	s.missao.merge({"ini": m.semana, "fim": m.semana + int(mi.semanas), "custo": custo, "achou": 0}, true)
	Campanha.evento(m, "missao")
	return true


static func chamar_de_volta(m: Mundo, sid: String) -> void:
	var s := olheiro(m, sid)
	if s: s.ultima = s.missao; s.missao = {}


# ---------------------------------------------------------------- busca

static func margem(s: Dictionary) -> float:
	return lerpf(20.0, 5.0, clampf(float(s.olho) / 100.0, 0.0, 1.0))


## Chance de achar alguém que valha um relatório em cada semana de trabalho.
static func chance(m: Mundo, s: Dictionary, mi: Dictionary) -> float:
	var f: Dictionary = Banco.olheiros.fontes[mi.fonte]
	var c: float = (0.2 + float(s.faro) / 100.0 * 0.3) * float(f.rende) * (0.7 + 0.5 * riqueza(m.ano(), mi.iso, mi.papel))
	if mi.iso in s.contatos: c *= 1.22
	if mi.fonte in Banco.olheiros.gosto.get(s.jeito, []): c *= 1.14
	if mi.get("foco", "") != "": c *= 0.85
	return clampf(c, 0.05, 0.85)


static func semana(m: Mundo) -> void:
	for s in m.olheiros.equipe:
		var mi: Dictionary = s.missao
		if mi.is_empty(): continue
		if m.semana > int(mi.ini) + 1 and m.rng.randf() < chance(m, s, mi): _achar(m, s, mi)
		if m.semana >= int(mi.fim):
			s.ultima = mi
			s.missao = {}
			m.noticia("olheiro", "%s volta %s com %s." % [s.nome, "da busca " + Banco.no_pais(mi.iso), "%d %s na mala" % [mi.achou, "nome" if mi.achou == 1 else "nomes"] if mi.achou else "a mala vazia"])
	for id in m.olheiros.casa.keys(): _semana_casa(m, id)
	for r in m.olheiros.relatorios:
		if r.estado in ["novo", "guardado"] and m.semana >= int(r.ate): _some(m, r)
	if m.semana % 13 == 0: _novos_candidatos(m)
	if m.semana % 26 == 0: _limpa(m)


## Uma pessoa que cruza o caminho da busca: real ainda desconhecida, novato do mercado ou alguém inventado na hora.
static func _cruza(m: Mundo, mi: Dictionary, reais: Array, i0: int, i1: int) -> Dictionary:
	var x := m.rng.randf()
	if reais and x < minf(0.55, 0.14 + reais.size() * 0.02): return m.pessoa(m.sortear(reais))
	var f: Dictionary = Banco.olheiros.fontes.get(mi.get("fonte", ""), {"puxa": {}})
	var sexo: String = mi.get("sexo", "")
	if sexo == "": sexo = "M" if m.rng.randf() < 0.5 else "F"
	return m.novo_talento(mi.papel, mi.iso, sexo, m.rng.randi_range(i0, i1), 57.0 + 9.0 * riqueza(m.ano(), mi.iso, mi.papel), f.puxa)


## Gente real que combina com o pedido e ninguém achou ainda.
static func _reais(m: Mundo, mi: Dictionary, i0: int, i1: int) -> Array:
	var v := []
	var a := m.ano()
	for i in ocultos(a, int(Banco.PAPEIS[mi.papel])).get(mi.iso, []):
		var id_ := a - Banco.g_nasc[i]
		if id_ < i0 or id_ > i1 or (mi.get("sexo", "") != "" and Banco.G[i][3] not in [mi.sexo, "X"]): continue
		var id := Banco.id_de(i)
		var e := m.vivo(id)
		if e.has("achado") or not e.get("filmes", []).is_empty(): continue
		v.append(id)
	return v


static func _achar(m: Mundo, s: Dictionary, mi: Dictionary) -> void:
	var f: Dictionary = Banco.olheiros.fontes[mi.fonte]
	var i0 := maxi(18, maxi(int(f.idade[0]), int(mi.get("i0", 18))))
	var i1 := maxi(i0 + 2, mini(int(f.idade[1]), int(mi.get("i1", 60))))
	var reais := _reais(m, mi, i0, i1)
	var melhor := {}
	var nota := -99.0
	var visto := 0.0
	var mg := margem(s)
	for k in 2 + int(float(s.faro) / 22.0 + m.rng.randf()):
		var p := _cruza(m, mi, reais, i0, i1)
		var v := clampf(float(p.talento) + m.rng.randfn(0.0, mg * 0.45) + float(Banco.olheiros.jeitos[s.jeito][2]), 20.0, 99.0)
		var n := v
		if mi.get("foco", "") != "": n = v * 0.5 + float(p.atrib[mi.foco]) * 0.6
		if n > nota:
			nota = n
			melhor = p
			visto = v
	if melhor.is_empty() or visto < 52.0: return
	var id := _registra(m, melhor)
	var r := relatar(m, id, mi.papel, visto, mg, mi.fonte, mi.iso, s.id)
	mi.achou += 1
	s.achados += 1
	s.olho = minf(97.0, s.olho + 0.18)
	s.faro = minf(97.0, s.faro + 0.12)
	m.noticia("olheiro", "%s manda um relatório %s: %s, %d anos." % [s.nome, Banco.do_pais(mi.iso), m.pessoa(id).nome, Elenco.idade(m, id)], "", id)
	r.ate = m.semana + m.rng.randi_range(14, 30)


static func _registra(m: Mundo, p: Dictionary) -> String:
	if String(p.get("id", "")) == "":
		p.id = m.novo_id("n")
		p.de_olheiro = true
		m.novatos[p.id] = p
	m.mexe(p.id).achado = m.semana
	return p.id


## Escreve o relatório: o que chamou atenção, o que falta e o conselho de quem viu.
static func relatar(m: Mundo, id: String, papel: String, visto: float, mg: float, fonte: String, iso: String, sid: String) -> Dictionary:
	var p := m.pessoa(id)
	var ks: Array = Banco.ATRIB_ATOR if papel == "ator" else Banco.ATRIB_TEC
	var ord := ks.duplicate()
	var erra := func(k): return float(p.atrib[k]) + ((absi(hash(id + k)) % 100) / 50.0 - 1.0) * mg * 0.4
	ord.sort_custom(func(a, b): return erra.call(a) > erra.call(b))
	var O: Dictionary = Banco.olheiros
	var faixa := "alto" if visto >= 78 else ("medio" if visto >= 66 else "baixo")
	# De gente real o relatório não inventa onde a pessoa estava: só diz que passou pela seleção da casa.
	var onde: String = m.sortear(O.fontes[fonte].visto) if p.get("ficticio", false) and O.fontes.has(fonte) else "na nossa seleção"
	var r := {"id": m.novo_id("r"), "s": m.semana, "olheiro": sid, "quem": id, "papel": papel, "fonte": fonte, "iso": iso, "v": visto, "mg": mg, "onde": onde, "forte": ord[0], "fraco": ord[-1],
		"txt": [m.sortear(O.forte[ord[0]]), O.fraco[ord[-1]] if p.get("ficticio", false) else "Ponto para trabalhar: %s." % String(Banco.NOME_ATRIB[ord[-1]]).to_lower(), m.sortear(O.fecho[faixa])], "estado": "novo", "ate": m.semana + 26}
	m.mexe(id).visto = {"v": visto, "mg": mg}
	m.olheiros.relatorios.push_front(r)
	if m.olheiros.relatorios.size() > 220: m.olheiros.relatorios.resize(220)
	return r


## O prazo passou: novato assina com outra casa; de gente real o relatório só vai para o arquivo.
static func _some(m: Mundo, r: Dictionary) -> void:
	if not m.novatos.has(r.quem) or not m.vivo(r.quem).get("agenda", []).is_empty():
		r.estado = "arquivado"
		return
	r.estado = "perdido"
	var casa := "outro estúdio"
	var cal := Rivais.calendario(m, m.ano())
	for k in 8:
		if cal.is_empty(): break
		var o: Dictionary = m.sortear(cal)
		if o.estudio != "": casa = o.estudio; break
	r.rival = casa
	m.compromisso(r.quem, m.semana, m.semana + 70, "Contrato com " + casa, "rival")
	m.soma_fama(r.quem, m.rng.randf_range(2.0, 6.0))
	if float(r.v) >= 74.0: m.noticia("olheiro", "%s assina com %s. O relatório estava na sua mesa." % [m.pessoa(r.quem).nome, casa], "", r.quem)


## Quem aparece em alguma obra, teste, casal ou coluna e por isso não pode sumir da partida.
static func guardados(m: Mundo) -> Dictionary:
	var guarda := {}
	for a in m.gerados:
		for g in m.gerados[a]:
			for x in g.elenco: guarda[x] = true
			guarda[g.diretor] = true
	for a in m.tv: for g in m.tv[a]: for x in g.get("elenco", []): guarda[x] = true
	for f in m.filmes.values():
		for x in Producao.gente(f): guarda[x] = true
		for c in f.get("testes", {}): for x in f.testes[c].ids: if m.semana - int(f.testes[c].s) < 60: guarda[x] = true
	for s in m.series.values(): for x in s.get("elenco", []): guarda[x if x is String else x.get("ator", "")] = true
	for n in m.bastidores.get("coluna", []): for x in n.quem: guarda[x] = true
	for c in m.bastidores.get("casais", []):
		guarda[c.a] = true
		guarda[c.b] = true
	return guarda


## Esquece quem foi visto há muito tempo e não trabalhou com ninguém.
static func _limpa(m: Mundo) -> void:
	var guarda := guardados(m)
	for id in m.novatos.keys():
		var p: Dictionary = m.novatos[id]
		if not p.get("de_olheiro", false) or guarda.has(id) or m.olheiros.casa.has(id) or m.favoritos.has(id): continue
		var e := m.vivo(id)
		if e.has("conversas") or e.has("trajeto") or p.morte != 0: continue
		if m.semana - int(e.get("achado", 0)) < 104 or not e.get("filmes", []).is_empty() or not e.get("agenda", []).filter(func(c): return c.ate > m.semana).is_empty(): continue
		m.novatos.erase(id)
		m.vivos.erase(id)
		m.olheiros.relatorios = m.olheiros.relatorios.filter(func(r): return r.quem != id)


# ---------------------------------------------------------------- testes

## Teste de câmera: a dúvida cai para um terço e a leitura encosta no valor de verdade.
static func testar(m: Mundo, id: String) -> bool:
	if not Elenco.ativo(m, id): return false
	var custo := custo_teste(m)
	if m.vivo(id).get("testado", false) or custo > m.estudio.caixa: return false
	m.pagar(custo)
	var t := Elenco.talento_visto(m, id)
	var mg := maxf(2.0, float(t.margem) * 0.34)
	var e := m.mexe(id)
	e.testado = true
	e.visto = {"v": clampf(lerpf(float(t.v), float(m.pessoa(id).talento), 0.82), 20, 99), "mg": mg}
	return true


## Fila de desconhecidos para um papel do filme, no país e na língua da produção.
static func teste_aberto(m: Mundo, f: Dictionary, cargo: String) -> Array:
	var custo := custo_aberto(m)
	var antes: Dictionary = f.get("testes", {}).get(cargo, {})
	if custo > m.estudio.caixa or (antes and m.semana - int(antes.s) < 6) or not cargo.begins_with("p"): return antes.get("ids", [])
	m.paga_filme(f, custo)
	var p: Dictionary = f.papeis[cargo.substr(1).to_int()]
	if Mirins.papel(p):   # jovens chegam pela agência, com a família
		if not f.has("testes"): f.testes = {}
		f.testes[cargo] = {"s": m.semana, "ids": Mirins.audicao(m, f, p, TESTE_ABERTO)}
		return f.testes[cargo].ids
	var iso: String = m.estudio.pais
	if Banco.paises.get(iso, {}).get("lingua", "") != f.lingua:
		var falam := Banco.paises.keys().filter(func(x): return Banco.paises[x].get("lingua", "") == f.lingua)
		falam.sort_custom(func(a, b): return m.fatia(a) > m.fatia(b))
		if falam: iso = falam[0]
	var mi := {"iso": iso, "papel": "ator", "sexo": p.sexo if p.sexo in ["M", "F"] else "", "fonte": ""}
	var i0 := maxi(18, int(p.idade_min))
	var i1 := maxi(i0 + 2, int(p.idade_max))
	var reais := _reais(m, mi, i0, i1)
	var ids := []
	for k in TESTE_ABERTO * 3:
		if ids.size() >= TESTE_ABERTO: break
		var id := _registra(m, _cruza(m, mi, reais, i0, i1))
		if id in ids: continue
		var mg := 9.0 - m.nivel("elenco")
		m.mexe(id).visto = {"v": clampf(float(m.pessoa(id).talento) + m.rng.randfn(0.0, mg * 0.45), 20, 99), "mg": mg}
		ids.append(id)
	if not f.has("testes"): f.testes = {}
	f.testes[cargo] = {"s": m.semana, "ids": ids}
	return ids


# ---------------------------------------------------------------- contrato de revelação

## O que a pessoa pede para assinar por alguns anos. O cachê fica travado para todos os filmes do período.
static func pedido(m: Mundo, id: String, anos: int) -> Dictionary:
	var p := m.pessoa(id)
	var fama := m.fama(id)
	var i: float = 60.0 + (m.estudio.prestigio - 38.0) * 0.5 + m.vivo(id).rel * 0.4 - maxf(0.0, fama - 18.0) * 0.95 - maxi(0, anos - 4) * 3.5 + m.nivel("elenco") * 1.5
	var mot := []
	if fama < 18.0: mot.append("+ Quer a primeira chance")
	elif fama > 45.0: mot.append("- Já tem nome e outras propostas")
	if m.estudio.prestigio >= 55.0: mot.append("+ O estúdio abre portas")
	elif m.estudio.prestigio < 25.0: mot.append("- O estúdio ainda é pequeno")
	if m.vivo(id).rel > 12.0: mot.append("+ Boa relação com você")
	elif m.vivo(id).rel < -8.0: mot.append("- A última conversa não terminou bem")
	if p.pais == m.estudio.pais:
		i += 6.0
		mot.append("+ Trabalha perto de casa")
	elif Banco.paises.get(m.estudio.pais, {}).get("lingua", "") not in p.linguas:
		i -= 5.0
		mot.append("- Teria de mudar de país e de língua")
	if anos >= 5: mot.append("- Contrato longo prende")
	elif anos <= 2: mot.append("+ Contrato curto")
	var visto: float = Elenco.talento_visto(m, id).v
	var base := _preco_local(m, m.estudio.pais)
	return {"interesse": clampf(i, 0.0, 100.0), "motivos": mot, "salario": snappedf(base * (0.0006 + 0.0019 * pow(visto / 85.0, 3.0) + fama * fama * 0.0000042), 0.00001),
		"cache": snappedf(maxf(0.012 * m.indice(), Elenco.preco(m, id) * (1.35 + anos * 0.12)), 0.001), "luvas": snappedf(base * 0.006 * anos * pow(visto / 80.0, 2.0) * (1.0 + fama / 40.0), 0.0001)}


## of: {anos, salario}. Resposta: "assinado", "recusado" ou "cheio".
static func assinar(m: Mundo, id: String, of: Dictionary) -> Dictionary:
	if not Elenco.ativo(m, id): return {"r": "recusado", "txt": "Fora de atividade."}
	if Mirins.menor(m, id): return {"r": "recusado", "txt": "Antes dos 18 anos, a família assina filme por filme."}
	if m.olheiros.casa.has(id): return {"r": "recusado", "txt": "Já é da casa."}
	if m.olheiros.casa.size() >= vagas(m): return {"r": "cheio", "txt": "A casa está cheia. Amplie o setor de elenco ou libere alguém."}
	if m.semana < int(m.vivo(id).get("sem_conversa", -1)): return {"r": "recusado", "txt": "Pediu um tempo antes de conversar de novo."}
	var q := pedido(m, id, int(of.anos))
	if q.luvas > m.estudio.caixa: return {"r": "recusado", "txt": "Não há caixa para as luvas."}
	var vontade: float = q.interesse + clampf((of.salario / maxf(0.00001, q.salario) - 1.0) * 34.0, -40.0, 24.0)
	if not Elenco.conflito(m, id, m.semana, m.semana + 4).is_empty() and Elenco.conflito(m, id, m.semana, m.semana + 4).filme == "rival": return {"r": "recusado", "txt": "Tem contrato com outra casa."}
	if vontade < INTERESSE_MIN:
		m.mudar_relacao(id, -3.0)
		m.mexe(id).sem_conversa = m.semana + 4
		return {"r": "recusado", "txt": "%s agradece, mas não assina nestes termos." % m.pessoa(id).nome}
	m.pagar(q.luvas)
	m.olheiros.casa[id] = {"desde": m.semana, "ate": m.semana + int(of.anos) * 52, "anos": int(of.anos), "salario": of.salario, "cache": q.cache, "curso": "", "desde_curso": m.semana, "lingua": "", "imprensa": -99, "emprestado": -1, "fama0": m.fama(id), "aulas": 0}
	var e := m.mexe(id)
	if not e.has("achado"): e.achado = m.semana
	if not e.has("entrou_com"): e.entrou_com = m.fama(id)
	m.mudar_relacao(id, 10.0)
	for r in m.olheiros.relatorios: if r.quem == id: r.estado = "assinado"
	m.noticia("elenco", "%s assina com %s por %d %s." % [m.pessoa(id).nome, m.estudio.nome, of.anos, "ano" if int(of.anos) == 1 else "anos"], "", id)
	return {"r": "assinado", "txt": "%s é da casa por %d %s." % [m.pessoa(id).nome, of.anos, "ano" if int(of.anos) == 1 else "anos"]}


static func liberar(m: Mundo, id: String) -> void:
	var c := da_casa(m, id)
	if c.is_empty(): return
	m.pagar(minf(float(c.ate - m.semana), 26.0) * c.salario * 0.5)
	m.mudar_relacao(id, -10.0)
	m.olheiros.casa.erase(id)


static func cursos(m: Mundo, id: String) -> Array:
	var ator := int(m.pessoa(id).bits) & 1
	return Banco.olheiros.cursos.keys().filter(func(k):
		var c: Array = Banco.olheiros.cursos[k]
		return m.ano() >= int(c[2]) and (k == "idioma" or (c[1][0] in Banco.ATRIB_ATOR) == bool(ator)))


static func matricular(m: Mundo, id: String, curso: String, lingua := "") -> void:
	var c := da_casa(m, id)
	if c: c.merge({"curso": curso, "lingua": lingua, "desde_curso": m.semana, "aulas": 0}, true)


## Apresentação à imprensa: o público aprende o nome antes do primeiro filme. Uma por ano.
static func apresentar(m: Mundo, id: String) -> bool:
	var c := da_casa(m, id)
	var custo := custo_imprensa(m)
	if c.is_empty() or m.semana - int(c.imprensa) < 52 or custo > m.estudio.caixa: return false
	m.pagar(custo)
	c.imprensa = m.semana
	m.soma_fama(id, 1.6 + Elenco.atrib(m, id, "carisma") * 0.022 if int(m.pessoa(id).bits) & 1 else 1.8)
	m.noticia("elenco", "%s apresenta %s à imprensa." % [m.estudio.nome, m.pessoa(id).nome], "", id)
	return true


static func _semana_casa(m: Mundo, id: String) -> void:
	var c: Dictionary = m.olheiros.casa[id]
	if m.semana >= int(c.ate) or not Elenco.ativo(m, id):
		m.olheiros.casa.erase(id)
		m.noticia("elenco", "Termina o contrato de %s com %s." % [m.pessoa(id).nome, m.estudio.nome], "", id)
		return
	if c.curso != "" and c.emprestado < m.semana: _aula(m, id, c)
	if m.pendencias.any(func(x): return x.tipo == "talento"): return
	var p := m.pessoa(id)
	if int(c.ate) - m.semana == 8:
		var q := pedido(m, id, 3)
		var ops := []
		if q.interesse >= INTERESSE_MIN - 6.0: ops.append({"t": "Renovar por três anos", "det": "%s por semana, cachê de %s" % [m.dinheiro(q.salario * 1.1), m.dinheiro(q.cache)], "custo": q.luvas, "acao": "renovar", "salario": q.salario * 1.1, "cache": q.cache})
		ops.append({"t": "Deixar o contrato acabar", "det": "sai da casa em oito semanas", "custo": 0.0, "acao": "nada"})
		m.pendencias.append({"tipo": "talento", "quem": id, "titulo": "Contrato no fim", "texto": "O contrato de %s com a casa acaba em oito semanas.%s" % [p.nome, "" if ops.size() > 1 else " Desta vez, quer seguir sem estúdio fixo."], "opcoes": ops})
	elif m.semana % 26 == int(c.desde) % 26 and Elenco.preco(m, id) > c.cache * 2.6 and m.semana - int(c.get("revisto", -99)) > 52:
		c.revisto = m.semana
		var novo: float = snappedf(Elenco.preco(m, id) * 0.62, 0.001)
		m.pendencias.append({"tipo": "talento", "quem": id, "titulo": "O agente quer conversar", "texto": "%s cresceu desde a assinatura. O cachê travado é %s e o mercado já paga %s." % [p.nome, m.dinheiro(c.cache), m.dinheiro(Elenco.preco(m, id))],
			"opcoes": [{"t": "Rever o contrato", "det": "cachê de %s" % m.dinheiro(novo), "custo": 0.0, "acao": "rever", "cache": novo}, {"t": "Manter o que foi assinado", "det": "a relação sofre", "custo": 0.0, "acao": "manter"}]})
	elif m.rng.randf() < 0.0045 and m.semana - int(c.desde) > 20 and int(p.bits) & 3 and Elenco.conflito(m, id, m.semana, m.semana + 18).is_empty():
		var cal := Rivais.calendario(m, m.ano()).filter(func(o): return o.estudio != "")
		if cal.is_empty(): return
		var v := snappedf(maxf(c.salario * 30.0, Elenco.preco(m, id) * m.rng.randf_range(0.7, 1.2)), 0.001)
		m.pendencias.append({"tipo": "talento", "quem": id, "titulo": "Pedido de empréstimo", "texto": "%s quer %s emprestado por 18 semanas. A casa recebe, e o nome aparece num filme de fora." % [m.sortear(cal).estudio, p.nome] if p.sexo != "F" else "%s quer %s emprestada por 18 semanas. A casa recebe, e o nome aparece num filme de fora." % [m.sortear(cal).estudio, p.nome],
			"opcoes": [{"t": "Emprestar", "det": m.dinheiro(v), "custo": 0.0, "acao": "emprestar", "v": v}, {"t": "Recusar", "det": "fica livre para os seus filmes", "custo": 0.0, "acao": "nada"}]})


static func _aula(m: Mundo, id: String, c: Dictionary) -> void:
	c.aulas += 1
	if c.curso == "idioma":
		if c.aulas >= 44:
			var e := m.mexe(id)
			if not e.has("fala"): e.fala = []
			if c.lingua not in e.fala: e.fala.append(c.lingua)
			m.noticia("elenco", "%s já trabalha em %s." % [m.pessoa(id).nome, Banco.lingua(c.lingua)], "", id)
			c.curso = ""
		return
	var idade := Elenco.idade(m, id)
	var ritmo := 0.17 if idade < 28 else (0.13 if idade < 40 else 0.08)
	var e2 := m.mexe(id)
	if not e2.has("treino"): e2.treino = {}
	for k in Banco.olheiros.cursos[c.curso][1]:
		var t: float = e2.treino.get(k, 0.0)
		e2.treino[k] = t + ritmo * maxf(0.0, 1.0 - t / TETO_TREINO)


static func decidir(m: Mundo, p: Dictionary, op: Dictionary) -> String:
	var id: String = p.quem
	var c := da_casa(m, id)
	var nome: String = m.pessoa(id).nome
	if c.is_empty(): return ""
	match op.acao:
		"renovar":
			m.pagar(op.custo)
			c.merge({"ate": int(c.ate) + 156, "anos": 3, "salario": op.salario, "cache": op.cache}, true)
			m.mudar_relacao(id, 6.0)
			return "%s fica por mais três anos." % nome
		"rever":
			c.cache = op.cache
			m.mudar_relacao(id, 8.0)
			return "Contrato revisto. %s sai satisfeit%s." % [nome, "a" if m.pessoa(id).sexo == "F" else "o"] if m.pessoa(id).sexo != "X" else "Contrato revisto."
		"manter":
			m.mudar_relacao(id, -14.0)
			return "O contrato fica como está."
		"emprestar":
			m.receber(op.v)
			c.emprestado = m.semana + 18
			m.compromisso(id, m.semana, m.semana + 18, "Emprestado a outro estúdio" if m.pessoa(id).sexo != "F" else "Emprestada a outro estúdio", "emprestimo")
			m.soma_fama(id, m.rng.randf_range(0.6, 3.4))
			return "%s volta em 18 semanas." % nome
	return ""


# ---------------------------------------------------------------- consultas para as telas

## Como a pessoa está hoje, com a idade e as aulas que tem, na mesma escala do talento.
static func hoje(m: Mundo, id: String) -> float:
	var p := m.pessoa(id)
	var ator := int(p.bits) & 1
	var ks: Array = ["atuacao", "carisma", "versatilidade", "voz"] if ator else ["visao", "ritmo", "tecnica"]
	var agora := 0.0
	var pleno := 0.0
	for k in ks:
		agora += Elenco.atrib(m, id, k)
		pleno += float(p.atrib[k])
	return clampf(Elenco.talento_visto(m, id).v * agora / maxf(1.0, pleno), 1, 99)


static func relatorio_de(m: Mundo, id: String) -> Dictionary:
	for r in m.olheiros.relatorios: if r.quem == id: return r
	return {}


## Descobertas da casa que já passaram de fama 50.
static func revelacoes(m: Mundo) -> Array:
	var v := m.vivos.keys().filter(func(id): return m.vivos[id].get("entrou_com", 99.0) < 26.0 and m.vivos[id].has("achado"))
	v.sort_custom(func(a, b): return m.fama(a) > m.fama(b))
	return v
