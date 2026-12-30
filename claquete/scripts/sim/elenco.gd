class_name Elenco
extends RefCounted
## Gente: idade, fama, agenda, encaixe no trabalho, química, interesse, cachê e negociação.
## "cargo" é "direcao", "fotografia", "musica", "montagem" ou "p0", "p1"... para cada papel do filme.

const TENTATIVAS := 4
const PESO_CARGO := {"direcao": 0.62, "fotografia": 0.12, "musica": 0.13, "montagem": 0.09, "roteiro": 0.12}
const NOME_CARGO := {"direcao": "Direção", "fotografia": "Fotografia", "musica": "Música", "montagem": "Montagem", "roteiro": "Roteiro"}
## Quanto do talento já aparece em cada idade.
const CURVA := {
	"fisico": [[6, 0.5], [18, 0.93], [28, 1.0], [40, 0.95], [55, 0.8], [70, 0.6], [88, 0.42]], "voz": [[6, 0.62], [18, 0.9], [30, 1.0], [60, 0.96], [85, 0.85]],
	"carisma": [[6, 0.94], [18, 0.9], [27, 1.0], [55, 1.0], [85, 0.94]], "resto": [[6, 0.52], [12, 0.66], [18, 0.76], [25, 0.87], [33, 0.95], [42, 1.0], [72, 1.0], [90, 0.95]]}


# ---------------------------------------------------------------- estado

static func idade(m: Mundo, id: String) -> int:
	var a := Trajetoria.morte(m, id)
	return (a if a > 0 else m.ano()) - int(m.pessoa(id).nasc)


static func atrib(m: Mundo, id: String, k: String) -> float:
	var p := m.pessoa(id)
	var c: Array = CURVA.get(k, CURVA.resto)
	return float(p.atrib[k]) * Banco.entre(c, m.ano() - int(p.nasc)) + float(m.vivo(id).get("treino", {}).get(k, 0.0))


static func genero(m: Mundo, id: String, f: Dictionary) -> float:
	var p := m.pessoa(id)
	var g: float = p.generos[f.genero]
	if f.genero2 != "":
		g = g * 0.7 + float(p.generos[f.genero2]) * 0.3
	return g


## O que se sabe do talento de alguém: nome famoso é livro aberto, desconhecido é aposta que o olheiro reduz.
static func talento_visto(m: Mundo, id: String) -> Dictionary:
	var p := m.pessoa(id)
	var erro := clampf((62.0 - m.fama(id)) / 62.0, 0.0, 1.0) * (17.0 - 2.9 * m.nivel("elenco"))
	if id == Fundador.ID: return {"v": p.talento, "margem": 0}
	erro *= (1.0 - 0.075 * Fundador.nivel(m, "descoberta")) * (1.0 + Vivencia.efeito(m, "erro"))
	var visto: Dictionary = m.vivo(id).get("visto", {})
	if visto and visto.mg < erro * 1.6: return {"v": clampf(visto.v, 20, 99), "margem": int(ceil(minf(visto.mg, erro * 1.6)))}
	var torto := ((absi(hash(id + "olho")) % 1000) / 500.0 - 1.0) * erro
	return {"v": clampf(p.talento + torto, 20, 99), "margem": int(ceil(erro))}


static var _forca := {}

## Atributo como aparece na ficha: em quem ninguém conhece direito, a leitura também treme.
static func atrib_visto(m: Mundo, id: String, k: String) -> float:
	var mg: float = talento_visto(m, id).margem
	return clampf(atrib(m, id, k) + ((absi(hash(id + k)) % 100) / 50.0 - 1.0) * mg * 0.6, 1, 99)


## Talento médio dos melhores atores e diretores que trabalham numa língua, de cinco em cinco anos.
static func forca_do_cinema(lingua: String, ano: int) -> float:
	var ch := "%s%d" % [lingua, ano / 5]
	if _forca.has(ch): return _forca[ch]
	var a := ano / 5 * 5
	var famas := Banco.famas(a)
	var at := []
	var di := []
	for i in Banco.G.size():
		var id_ := a - Banco.g_nasc[i]
		if id_ < 20 or id_ > 75 or famas[i] < 25.0 or (Banco.g_morte[i] > 0 and a >= Banco.g_morte[i]): continue
		var r: Array = Banco.G[i]
		if Banco.paises.get(r[7], {}).get("lingua", "") != lingua and not (String(r[12]) + ",").contains(lingua + ","): continue
		if Banco.g_bits[i] & 1: at.append(Banco.g_tal[i])
		if Banco.g_bits[i] & 2: di.append(Banco.g_tal[i])
	var s := 0.0
	for par in [[at, 80, 0.6], [di, 20, 0.4]]:
		var l: Array = par[0]
		l.sort()
		l.reverse()
		l = l.slice(0, par[1])
		var t := 0.0
		for x in l: t += x
		s += par[2] * (t + 42.0 * (int(par[1]) - l.size())) / par[1]
	_forca[ch] = s
	return s


## Encaixe como o departamento de elenco enxerga: em gente pouco conhecida a leitura erra.
static func encaixe_visto(m: Mundo, id: String, f: Dictionary, cargo: String) -> float:
	return clampf(encaixe(m, id, f, cargo) + (talento_visto(m, id).v - float(m.pessoa(id).talento)) * 0.7, 1, 99)


static func ativo(m: Mundo, id: String) -> bool:
	var p := m.pessoa(id)
	var a := m.ano()
	if m.vivo(id).get("apos", false) or a - int(p.nasc) < (Mirins.MIN if p.get("mirim", false) else 18):
		return false
	return int(p.morte) == 0 or a < int(p.morte)


## Compromissos: o que assinou com o estúdio e as filmagens reais daquele ano. [{de, ate, txt, real}]
static func agenda(m: Mundo, id: String) -> Array:
	var v := []
	for c in m.vivo(id).get("agenda", []):
		if int(c.ate) >= m.semana: v.append({"de": c.de, "ate": c.ate, "txt": c.txt, "real": "", "filme": c.filme})
	var i := Banco.linha(id)
	if i >= 0:
		for a in [m.ano(), m.ano() + 1]:
			for o in Banco.filmes_da(i):
				if int(Banco.F[o[0]][3]) != a or (int(o[1]) & 59) == 0: continue
				var q := "Q%d" % int(Banco.F[o[0]][0])
				if m.alterados.get(q, {}).get("perdeu", []).has(id): continue
				var est := Rivais.estreia_real(m, int(o[0]))
				if est - 26 >= m.semana: v.append({"de": est - 38, "ate": est - 26, "txt": Banco.F[o[0]][1], "real": q, "filme": q})
	for g in Rivais.agenda(m, id):
		var est2: int = g.semana_abs
		if est2 - 26 >= m.semana: v.append({"de": est2 - 38, "ate": est2 - 26, "txt": g.titulo, "real": g.id, "filme": g.id})
	v.sort_custom(func(a, b): return a.de < b.de)
	return v


## Conflito que impede assinar para o período. Filmagem real distante ainda pode ser trocada pelo filme do jogador.
static func conflito(m: Mundo, id: String, de: int, ate: int) -> Dictionary:
	for c in agenda(m, id):
		if c.de <= ate and c.ate >= de:
			if c.real != "" and (not String(c.real).begins_with("Q") or m.estudio.get("historia_alternativa", true)) and (int(c.de) > m.semana + 8 or not Olheiros.da_casa(m, id).is_empty()): continue
			return c
	return {}


# ---------------------------------------------------------------- encaixe

static func fala(m: Mundo, id: String, f: Dictionary) -> bool:
	return f.formato == "mudo" or f.lingua in m.pessoa(id).linguas or m.vivo(id).get("fala", []).has(f.lingua)


static func encaixe(m: Mundo, id: String, f: Dictionary, cargo: String) -> float:
	if cargo.begins_with("p"):
		return encaixe_papel(m, id, f, f.papeis[cargo.substr(1).to_int()])
	var g := genero(m, id, f)
	match cargo:
		"direcao":
			return clampf(atrib(m, id, "visao") * 0.35 + g * 0.35 + atrib(m, id, "elenco") * 0.12 + atrib(m, id, "ritmo") * 0.09 + atrib(m, id, "tecnica") * 0.09, 1, 99)
		"fotografia":
			return clampf(atrib(m, id, "visao") * 0.45 + atrib(m, id, "tecnica") * 0.3 + g * 0.25, 1, 99)
		"musica":
			return clampf(atrib(m, id, "visao") * 0.6 + g * 0.4, 1, 99)
		"montagem":
			return clampf(atrib(m, id, "ritmo") * 0.5 + atrib(m, id, "visao") * 0.2 + g * 0.3, 1, 99)
	return clampf(atrib(m, id, "visao") * 0.6 + g * 0.4, 1, 99)


static func encaixe_papel(m: Mundo, id: String, f: Dictionary, papel: Dictionary) -> float:
	var v := 0.0
	var peso := 0.0
	for a in papel.pede:
		v += atrib(m, id, a) * float(papel.pede[a])
		peso += float(papel.pede[a])
	v = v / maxf(0.01, peso) * 0.5 + genero(m, id, f) * 0.24 + atrib(m, id, "atuacao") * 0.26
	if f.tecnica == "live":
		var i := idade(m, id)
		v -= minf(32.0, maxi(0, maxi(int(papel.idade_min) - i, i - int(papel.idade_max))) * 1.5)
	if not fala(m, id, f):
		v -= 11.0
	return clampf(v, 1.0, 99.0)


static func serve(m: Mundo, id: String, cargo: String, papel := {}) -> bool:
	var p := m.pessoa(id)
	if cargo.begins_with("p"):
		if papel and Mirins.papel(papel) != Mirins.menor(m, id): return false
		return (int(p.bits) & 1) == 1 and (p.sexo == papel.sexo or p.sexo == "X")
	return int(p.bits) & int(Banco.PAPEIS[cargo])


## Par em cena: já trabalharam juntos conta, e há afinidade própria de cada dupla. De -5 a +10.
static func quimica(m: Mundo, a: String, b: String) -> float:
	if a == "" or b == "" or a == b: return 0.0
	var par := a + b if a < b else b + a
	var v := (absi(par.hash()) % 1000) / 1000.0 * 9.0 - 4.0
	return clampf(v + minf(4.0, juntos(m, a, b).size() * 1.3) + Bastidores.quimica(m, a, b), -7.0, 11.0)


## Filmes em que os dois estiveram, reais até aquele ano e os do jogador.
static func juntos(m: Mundo, a: String, b: String) -> Array:
	var v := []
	var ia := Banco.linha(a)
	var ib := Banco.linha(b)
	if ia >= 0 and ib >= 0:
		var de_b := {}
		for o in Banco.filmes_da(ib): de_b[o[0]] = true
		for o in Banco.filmes_da(ia):
			if de_b.has(o[0]) and int(Banco.F[o[0]][3]) < m.ano(): v.append(Banco.F[o[0]][1])
	for id in m.vivo(a).get("filmes", []):
		if m.vivo(b).get("filmes", []).has(id):
			var obra := m.obra(id)
			if obra and obra.semana_abs <= m.semana: v.append(obra.titulo)
	return v


# ---------------------------------------------------------------- dinheiro e vontade

## Preço de mercado por um protagonista, na moeda da época: a curva mundial ou a da estrela em casa, a maior.
static func preco(m: Mundo, id: String) -> float:
	var fama := m.fama(id)
	var mundo := 20.0 * exp((fama - 95.0) / 10.7)
	var iso: String = m.pessoa(id).pais
	var casa := 3.4 * exp((m.fama_em(id, iso) - 96.0) / 12.0) * sqrt(m.fatia(iso) / 0.26) * float(Banco.paises.get(iso, {}).get("custo", 0.4))
	var adicional := 1.0
	if m.vivo(id).has("trajeto"):
		adicional += clampf((Trajetoria.popularidade(m, id) - fama) * 0.007 + float(m.vivo(id).get("oficio", 0)) * 0.003, -0.18, 0.28)
	return adicional * maxf(0.012, maxf(mundo, casa)) * (0.72 + pow(float(m.pessoa(id).talento) / 100.0, 3.0) * 0.55) * m.indice()


static func peso_cargo(f: Dictionary, cargo: String) -> float:
	if cargo.begins_with("p"):
		return float(f.papeis[cargo.substr(1).to_int()].peso) * (0.45 if f.tecnica != "live" else 1.0)
	return PESO_CARGO[cargo]


## Três preferências tiradas da carreira real, sempre em tom neutro.
static func gostos(m: Mundo, id: String) -> Array:
	var p := m.pessoa(id)
	var v := []
	if p.premios.size() >= 3 or p.talento >= 88: v.append("papel")
	if m.fama(id) >= 72 and p.generos.acao + p.generos.aventura + p.generos.ficcao > 215: v.append("producao")
	if p.premios.size() < 3 and p.talento < 80: v.append("dinheiro")
	if absi(hash(id + "g")) % 3 == 0: v.append("parceria")
	if v.is_empty(): v.append("papel" if absi(hash(id)) % 2 else "producao")
	return v


const PISO := 40.0   ## interesse mínimo para sentar à mesa
const TXT_GOSTO := {"papel": "Procura papéis desafiadores", "producao": "Gosta de grandes produções", "dinheiro": "Quer um bom contrato", "parceria": "Prefere trabalhar com quem já conhece"}


## O que a pessoa pensa da proposta: interesse de 0 a 100, cachê pedido e os motivos, em frases curtas.
static func avaliar(m: Mundo, id: String, f: Dictionary, cargo: String) -> Dictionary:
	var p := m.pessoa(id)
	var v := m.vivo(id)
	var ator := cargo.begins_with("p")
	var peso := peso_cargo(f, cargo)
	var fama := m.fama(id)
	var gosto := gostos(m, id)
	var motivos := []
	# Quem está no alto escolhe: quanto maior o nome e o talento, melhor precisam ser o roteiro e o estúdio.
	var estatura := fama * 0.5 + float(p.talento) * 0.5
	var i := 62.0 - maxf(0.0, estatura - 56.0) * 0.85
	var rot: float = (float(f.leitura.geral) - 58.0) * (0.85 if "papel" in gosto else 0.6)
	i += rot
	if rot > 7: motivos.append("+ Gostou muito do roteiro")
	elif rot < -6: motivos.append("- Achou o roteiro fraco")
	var g := (genero(m, id, f) - 62.0) * 0.32
	i += g
	if g > 5: motivos.append("+ É o tipo de filme que costuma fazer")
	elif g < -4: motivos.append("- Quase não faz " + Banco.genero(f.genero).to_lower())
	var pres: float = (m.estudio.prestigio - 38.0) * 0.42
	i += pres
	if estatura > 66.0 and m.estudio.prestigio < estatura - 24.0: motivos.append("- O estúdio ainda é pequeno para o nome")
	elif pres > 6: motivos.append("+ O estúdio tem prestígio")
	if ator and m.trajetos.get("prazos", {}).has(id):
		var principal: bool = m.trajetos.prazos[id].tipo == "principal"
		var serve_papel: bool = not principal or cargo == "p0"
		i += 8.0 if serve_papel else -12.0
		motivos.append("+ É o papel que você prometeu" if serve_papel else "- Você prometeu o primeiro papel")
	i += v.rel * 0.35 + m.nivel("elenco") * 2.0
	if m.fundador:
		if m.fundador.origem == "agente" or m.fundador.contato == "Agentes":
			i += 6.0
			motivos.append("+ Apresentação pela rede de agentes")
		if p.pais == m.fundador.residencia and p.pais != m.estudio.pais:
			i += 3.0
			motivos.append("+ Contato na cidade de residência")
		elif p.pais != m.estudio.pais and Sedes.presente(m, p.pais):
			i += 4.0
			motivos.append("+ Representação local da produtora")
		if id in m.fundador.amizades:
			i += 4.0
			motivos.append("+ Parceria de confiança")
		elif id in m.fundador.rivais:
			i -= 4.0
			motivos.append("- Rivalidade profissional")
		var jeito := Vivencia.efeito(m, "famoso") * clampf((fama - 55.0) / 25.0, 0.0, 1.0) + Vivencia.efeito(m, "novato") * clampf((38.0 - fama) / 20.0, 0.0, 1.0)
		if jeito >= 1.0: motivos.append("+ Gosta do seu jeito de trabalhar")
		elif jeito <= -1.0: motivos.append("- Não se vê trabalhando com você")
		i += jeito
	if v.rel > 15: motivos.append("+ Boa relação com você")
	elif v.rel < -10: motivos.append("- A última conversa não terminou bem")
	if p.pais == m.estudio.pais:
		i += 6.0
		motivos.append("+ Trabalha em casa")
	elif not fala(m, id, f):
		i -= 8.0
		motivos.append("- Não fala %s" % Banco.lingua(f.lingua))
	var orc_rel: float = f.orcamento / maxf(0.001, Producao.orc_ideal(m, f))
	if "producao" in gosto:
		i += clampf((orc_rel - 0.7) * 16.0, -10.0, 9.0)
		if orc_rel > 1.05: motivos.append("+ Gostou do tamanho da produção")
		elif orc_rel < 0.4: motivos.append("- Achou a produção modesta")
	if ator:
		if fama > 74 and peso < 0.45 and f.tecnica == "live":
			i -= 16.0
			motivos.append("- O papel é pequeno")
		var d: String = f.equipe.direcao.id
		if d != "" and d != id:
			var b := (m.fama(d) + float(m.pessoa(d).talento)) * 0.5 - 66.0
			i += b * 0.35
			if b > 10: motivos.append("+ Quer trabalhar com " + m.pessoa(d).nome)
			if not juntos(m, id, d).is_empty():
				i += 9.0 if "parceria" in gosto else 5.0
				motivos.append("+ Já fez filme com %s" % m.pessoa(d).nome)
	var casa := Olheiros.da_casa(m, id)
	if casa:
		i += 26.0
		motivos.append("+ É da casa: cachê travado em contrato")
	if f.franquia != "" and int(f.parte) > 1:
		if cargo.begins_with("p") and f.papeis[cargo.substr(1).to_int()].get("anterior", "") == id:
			i += 14.0
			motivos.append("+ O papel já é dessa pessoa")
		else: i -= 3.0
	if f.publico == "18" and fama > 80: i -= 3.0
	var selo := Selo.convite(m, id, f, cargo)
	i += selo[0]
	if selo[1]: motivos.append(selo[1])
	var ar := Bastidores.peso_convite(m)
	i += ar
	if ar < -4.0: motivos.append("- O clima do estúdio anda ruim")
	if ator:
		for x in f.papeis:
			var par := Bastidores.par(m, id, x.ator) if x.ator != "" else {}
			if par.is_empty(): continue
			if par.fase in ["namoro", "noivado", "casados"]:
				i += 10.0
				motivos.append("+ Quer filmar com " + m.pessoa(x.ator).nome)
			elif par.fase == "separados":
				i -= 16.0
				motivos.append("- Não quer dividir o set com " + m.pessoa(x.ator).nome)
	var idade_nao := Mirins.impede(m, id, f, cargo)
	if idade_nao:
		i = -100.0
		motivos.append("- " + idade_nao)
	if f.has("adulto"):
		var nao := Censura.aceita(m, f, id, cargo)
		if nao:
			i = -100.0
			motivos.append("- " + nao)
	if not ativo(m, id):
		i = 0
		motivos.append("- Fora de atividade")
	i = clampf(i, 0.0, 100.0)
	var pedido := preco(m, id) * peso * clampf(1.75 - i / 88.0, 0.72, 1.5) * (1.0 - 0.025 * (m.nivel("elenco") - 1))
	if "dinheiro" in gosto: pedido *= 1.06
	if m.fundador:
		pedido *= (1.0 - 0.012 * Fundador.nivel(m, "negociacao")) * (1.0 + Vivencia.efeito(m, "cache"))
		if not fala(m, id, f) and f.lingua not in m.fundador.linguas:
			pedido *= 1.04
			motivos.append("- Intérprete necessário na negociação (+4%)")
	if casa: pedido = minf(pedido, float(casa.cache) * peso)
	var piso := 0.008 * m.indice()
	return {"interesse": i, "pedido": maxf(piso, snappedf(pedido, 0.001)), "motivos": motivos, "aceita": i >= PISO, "gosto": gosto}


## Quanto vale um pacote na cabeça de quem ouve. of: {cache, pct, nome (nome acima do título), bonus (por prêmio)}
static func valor_oferta(m: Mundo, id: String, f: Dictionary, of: Dictionary, pedido: float) -> float:
	var espera: float = float(Banco.generos[f.genero].alcance) * m.indice() * 0.4 * clampf(pow(f.orcamento / maxf(0.001, Producao.orc_ideal(m, f)), 0.4), 0.3, 1.3) * m.alcance_idioma(f)
	var v: float = of.cache + of.get("pct", 0.0) / 100.0 * espera * 0.7
	if of.get("nome", false): v += pedido * (0.09 if m.fama(id) > 60 else 0.05)
	v += of.get("bonus", 0.0) * (0.22 if "papel" in gostos(m, id) else 0.12)
	return v


## Resposta: "aceito", "contra" (com novo pedido) ou "encerrado".
static func propor(m: Mundo, id: String, f: Dictionary, cargo: String, of: Dictionary) -> Dictionary:
	if not ativo(m, id): return {"r": "encerrado", "txt": "Fora de atividade."}
	if Mirins.impede(m, id, f, cargo): return {"r": "encerrado", "txt": Mirins.impede(m, id, f, cargo) + "."}
	var ch := "%s|%s" % [id, f.id]
	var n: Dictionary = m.negociacoes.get(ch, {"rodada": 0, "fechada": false, "ofertas": []})
	if n.fechada:
		return {"r": "encerrado", "txt": "A conversa sobre este filme acabou."}
	var av := avaliar(m, id, f, cargo)
	var pedido: float = n.get("pedido", av.pedido)
	var razao := valor_oferta(m, id, f, of, pedido) / pedido
	# Dinheiro acima do pedido ainda convence quem estava quase dizendo sim.
	if av.interesse + clampf((razao - 1.0) * 16.0, 0.0, 14.0) < PISO:
		return {"r": "encerrado", "txt": "Não há interesse neste projeto por enquanto."}
	n.rodada += 1
	n.ofertas.append({"oferta": of.cache, "pedido": pedido, "s": m.semana, "cargo": cargo})
	m.negociacoes[ch] = n
	if razao >= 0.985 or (razao > 0.8 and m.rng.randf() < (razao - 0.8) * 2.2 * (0.5 + av.interesse / 100.0)):
		m.mudar_relacao(id, 2.0 + clampf((razao - 1.0) * 10.0, 0.0, 4.0))
		n.fechada = true
		return {"r": "aceito", "txt": "Negócio fechado."}
	if razao < 0.45:
		m.mudar_relacao(id, -4.0)
		n.rodada += 1
	if n.rodada >= TENTATIVAS:
		n.fechada = true
		return {"r": "encerrado", "txt": "O agente encerrou a conversa sobre este filme."}
	n.pedido = snappedf(maxf(pedido * (0.95 if razao > 0.7 else 1.0), 0.004 * m.indice()), 0.001)
	return {"r": "contra", "pedido": n.pedido, "txt": "O agente agradece e pede %s. Restam %d rodadas." % [m.dinheiro(n.pedido), TENTATIVAS - n.rodada]}


# ---------------------------------------------------------------- busca de gente

## Uma busca por papel costumava reler todas as pessoas do arquivo.
## O índice conserva a ordem original e só inclui os critérios imutáveis.
## Contratos, descoberta, fama, aposentadoria e vínculos continuam ao vivo.
static var _ano_indice := -1
static var _fontes := {}
static var _por_idioma := {}


static func _elegiveis(ano: int, funcao: int, idioma: String) -> PackedInt32Array:
	if _ano_indice != ano:
		_ano_indice = ano
		_fontes.clear()
		_por_idioma.clear()
	if not _fontes.has(funcao):
		var ids := PackedInt32Array()
		for i in Banco.G.size():
			if funcao and not (Banco.g_bits[i] & funcao): continue
			if ano - Banco.g_nasc[i] < 18: continue
			if Banco.g_morte[i] > 0 and ano >= Banco.g_morte[i]: continue
			ids.append(i)
		_fontes[funcao] = ids
	if idioma == "": return _fontes[funcao]
	var chave := "%d|%s" % [funcao, idioma]
	if not _por_idioma.has(chave):
		if _por_idioma.size() >= 24: _por_idioma.clear()
		var ids := PackedInt32Array()
		for i in _fontes[funcao]:
			var r: Array = Banco.G[i]
			if Banco.paises.get(r[7], {}).get("lingua", "") == idioma or (String(r[12]) + ",").contains(idioma + ","): ids.append(i)
		_por_idioma[chave] = ids
	return _por_idioma[chave]


## filtro: cargo, papel, filme, texto, sexo, pais, lingua, genero, idade_min, idade_max, fama_min, fama_max, ordem, livre, quantos
static func procurar(m: Mundo, o: Dictionary) -> Array:
	var ano := m.ano()
	var famas := Banco.famas(ano)
	var cargo: String = o.get("cargo", "")
	var bit := 0 if cargo == "" else (1 if cargo.begins_with("p") or cargo == "ator" else int(Banco.PAPEIS[cargo]))
	var texto: String = Banco.simples(String(o.get("texto", "")).strip_edges())
	var nomes := Banco.busca() if texto != "" else PackedStringArray()
	var papel: Dictionary = o.get("papel", {})
	var sexo: String = papel.get("sexo", o.get("sexo", ""))
	var i0: int = o.get("idade_min", 18)
	var i1: int = o.get("idade_max", 120)
	var jovem: bool = Mirins.papel(papel) or o.get("mirins", false)   # jovens só aparecem quando o papel é de jovem
	if jovem:
		i0 = clampi(i0, Mirins.MIN, 17) if i0 < 18 else Mirins.MIN
		i1 = mini(17, i1)
	else: i0 = maxi(18, i0)
	var f0: float = o.get("fama_min", 0.0)
	var f1: float = o.get("fama_max", 100.0)
	var pais: String = o.get("pais", "")
	var lin: String = o.get("lingua", "")
	var gen: int = Banco.GEN.find(o.get("genero", ""))
	var ordem: String = o.get("ordem", "fama")
	var filme: Dictionary = o.get("filme", {})
	var cand := []   # [nota, id]
	var so_inventados: bool = o.get("ficcao", false) or filme.has("adulto") and Censura.sensual(filme) and (cargo.begins_with("p") or cargo == "direcao")
	var gf := Banco.GEN.find(filme.get("genero", "")) if filme else -1
	var disponiveis := PackedInt32Array() if so_inventados or jovem else _elegiveis(ano, bit, lin)
	for i in disponiveis:
		var id_ := ano - Banco.g_nasc[i]
		if id_ < i0 or id_ > i1: continue
		var r: Array = Banco.G[i]
		if sexo != "" and r[3] != sexo and r[3] != "X": continue
		if pais != "" and r[7] != pais: continue
		if texto != "" and not nomes[i].contains(texto): continue
		var fm := famas[i]
		var viva: Dictionary = m.vivos.get("Q%d" % int(r[0]), {})
		# Quem ainda não começou a carreira só aparece se um olheiro achou ou se alguém procura pelo nome.
		if int(r[15]) > ano and texto == "" and not viva.has("achado") and viva.get("filmes", []).is_empty(): continue
		if viva:
			if viva.get("apos", false): continue
			fm = clampf(fm + viva.df, 1, 100)
		if fm < f0 or fm > f1: continue
		if gen >= 0 and String(r[14]).substr(12 + gen * 2, 2).to_int() < 62: continue
		var n := fm
		match ordem:
			"encaixe":
				n = (String(r[14]).substr(12 + gf * 2, 2).to_int() if gf >= 0 else 60) * 0.5 + r[13] * 0.5 + fm * 0.12
				if papel:
					n -= maxi(0, maxi(int(papel.idade_min) - id_, id_ - int(papel.idade_max))) * 1.7
					if filme.lingua != Banco.paises.get(r[7], {}).get("lingua", "") and not (String(r[12]) + ",").contains(filme.lingua + ","): n -= 14.0
			"nome": n = 0.0
			"idade": n = -id_
			"promessa": n = Banco.g_tal[i] + ((absi(hash("Q%dolho" % int(r[0]))) % 1000) / 500.0 - 1.0) * clampf((62.0 - fm) / 62.0, 0.0, 1.0) * (17.0 - 2.9 * m.nivel("elenco")) - fm * 0.55
			"casa": n = fm
			"barato": n = -fm
		cand.append([n, i])
	for id in m.novatos:
		# O fundador escolhe os próprios papéis em Minha carreira, sem autoescalação.
		if id == Fundador.ID: continue
		var p: Dictionary = m.novatos[id]
		if (bit and (int(p.bits) & bit) == 0) or (sexo != "" and p.sexo != sexo) or (pais != "" and p.pais != pais) or (texto != "" and not Banco.simples(p.nome).contains(texto)): continue
		var a := ano - int(p.nasc)
		var fm2 := m.fama(id)
		if not ativo(m, id): continue
		if fm2 < 15.0 and not jovem and not o.get("ficcao", false) and texto == "" and not m.vivo(id).has("achado"): continue
		if a < i0 or a > i1 or fm2 < f0 or fm2 > f1 or m.vivo(id).get("apos", false) or (lin != "" and lin not in p.linguas) or (gen >= 0 and int(p.generos[Banco.GEN[gen]]) < 62): continue
		cand.append([p.talento * 0.7 + 20.0 if ordem == "encaixe" else (p.talento - fm2 * 0.55 if ordem == "promessa" else (fm2 if ordem != "barato" else -fm2)), id])
	if ordem == "nome":
		cand.sort_custom(func(a, b): return _nome(m, a[1]) < _nome(m, b[1]))
	else:
		cand.sort_custom(func(a, b): return a[0] > b[0])
	var quantos: int = o.get("quantos", 60)
	var livre: bool = o.get("livre", false)
	var fora := []
	var usados := {}
	if filme:
		for k in filme.equipe: usados[filme.equipe[k].id] = true
		for p in filme.papeis: usados[p.ator] = true
	for c in cand:
		var id: String = c[1] if c[1] is String else Banco.id_de(c[1])
		if usados.has(id): continue
		if livre and filme and not conflito(m, id, m.semana, m.semana + Producao.semanas_ate_filmar(m, filme)).is_empty(): continue
		fora.append(id)
		if fora.size() >= quantos * (3 if ordem == "encaixe" and papel else 1): break
	if ordem == "encaixe" and filme and cargo != "ator" and cargo != "":
		var nota := {}
		for id in fora: nota[id] = encaixe_visto(m, id, filme, cargo)
		fora.sort_custom(func(a, b): return nota[a] > nota[b])
	return fora.slice(0, quantos)


static func _nome(m: Mundo, x: Variant) -> String:
	return m.pessoa(x).nome if x is String else Banco.G[x][1]


## Sugestões do departamento de elenco para o papel, cabendo no bolso: [id, encaixe, pedido, interesse].
static func sugerir(m: Mundo, f: Dictionary, cargo: String, quantos := 6) -> Array:
	var papel: Dictionary = f.papeis[cargo.substr(1).to_int()] if cargo.begins_with("p") else {}
	var teto: float = f.orcamento * (0.32 * peso_cargo(f, cargo) + 0.02)
	var o := {"cargo": cargo, "papel": papel, "filme": f, "ordem": "encaixe", "quantos": 70, "livre": true}
	if papel:
		o.idade_min = maxi(Mirins.MIN if Mirins.papel(papel) else 18, int(papel.idade_min) - 3)
		o.idade_max = int(papel.idade_max) + 4
	var v := []
	for lingua in [f.lingua, ""]:
		o.lingua = lingua
		for id in procurar(m, o):
			var av := avaliar(m, id, f, cargo)
			if not av.aceita: continue
			var e := encaixe_visto(m, id, f, cargo)
			v.append([id, e, av.pedido, av.interesse, e + m.fama(id) * 0.12 + (Conjunto.combina(m, f, papel, id) if papel else 0.0) - maxf(0.0, av.pedido / teto - 1.0) * 26.0])
		if v.size() >= quantos: break
	# quem fez o personagem no filme anterior abre a lista
	var antes: String = papel.get("anterior", "")
	if antes != "" and ativo(m, antes):
		v = v.filter(func(x): return x[0] != antes)
		var av := avaliar(m, antes, f, cargo)
		if av.aceita: v.append([antes, encaixe_visto(m, antes, f, cargo), av.pedido, av.interesse, 999.0])
	v.sort_custom(func(a, b): return a[4] > b[4])
	return v.slice(0, quantos)


# ---------------------------------------------------------------- carreira

## Resumo de carreira até a data da partida, juntando o real e o que aconteceu no jogo.
static func carreira(m: Mundo, id: String) -> Array:
	var v := []
	var i := Banco.linha(id)
	if i >= 0:
		for o in Banco.filmes_da(i):
			var f: Array = Banco.F[o[0]]
			var q := "Q%d" % int(f[0])
			if int(f[3]) > m.ano() or m.alterados.get(q, {}).get("perdeu", []).has(id): continue
			var obra := Rivais.real(m, o[0])
			if obra.semana_abs > m.semana: continue
			v.append({"id": q, "titulo": f[1], "ano": int(f[3]), "bits": int(o[1]), "nota": int(obra.critica), "bil": obra.bil, "est": obra.est, "real": true})
	# Inclui papéis menores e filmes em cartaz. A fama só é atualizada no
	# balanço do rival, mas a obra já entrou em circulação na estreia.
	var extras := {}
	for anterior in m.pessoa(id).get("passado", []): extras[anterior] = true
	var producoes := {}
	var atuacoes := {}
	if id == Fundador.ID:
		# Uma série pode ter papéis diferentes por temporada. A ficha geral reúne os créditos por título.
		for obra in m.fundador.get("filmografia", []):
			extras[obra.id] = true
			if "Produção" in obra.funcoes: producoes[obra.id] = true
			if obra.funcoes.any(func(x): return x.begins_with("Atuação")): atuacoes[obra.id] = true
	for serie in m.series.values():
		for temp in serie.temporadas:
			if temp.get("papeis", []).any(func(p): return p.ator == id):
				extras[serie.id] = true
				atuacoes[serie.id] = true
				break
	for lista in m.tv.values():
		for ob in lista:
			if ob.semana_abs <= m.semana and (ob.diretor == id or id in ob.elenco): extras[ob.id] = true
	for fid in m.vivo(id).get("filmes", []): extras[fid] = true
	for safra in m.gerados.values():
		for o in safra:
			if o.semana_abs <= m.semana and (o.diretor == id or id in o.elenco): extras[o.id] = true
	for f in m.lancados():
		if id == f.autor or id == f.get("produtor", "") or id in Producao.gente(f): extras[f.id] = true
	for fid in extras:
		var f: Dictionary = m.obra(fid)
		if not f or f.semana_abs > m.semana: continue
		var bits := (1 if f.elenco.has(id) or atuacoes.has(fid) else 0) | (2 if f.diretor == id else 0)
		if m.filmes.has(fid):
			var meu: Dictionary = m.filmes[fid]
			if meu.get("produtor", "") == id: producoes[fid] = true
			if meu.autor == id: bits |= 4
			for cargo in ["musica", "fotografia", "montagem"]:
				if meu.equipe[cargo].id == id: bits |= int(Banco.PAPEIS[cargo])
		v.append({"id": fid, "serie": f.get("serie", false), "titulo": f.titulo, "ano": f.ano, "bits": bits, "producao": producoes.has(fid), "nota": int(f.critica), "bil": f.bil, "est": f.est, "real": f.real})
	v.sort_custom(func(a, b): return a.ano > b.ano)
	return v


const MESES := ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"]


## Biografia escrita só com fatos da base e da partida.
static func biografia(m: Mundo, id: String) -> String:
	var p := m.pessoa(id)
	if p.get("ficticio", false):
		return String(p.bio) if id == Fundador.ID or not (int(p.bits) & 1) else Trajetoria.historia(m, id)
	var fem: bool = p.sexo == "F"
	var t := []
	var onde := ""
	if p.local != "": onde = " em %s" % p.local
	if p.iso_nasc != "" and Banco.pais(p.iso_nasc) != p.local: onde += ", " + Banco.pais(p.iso_nasc) if onde else " " + Banco.no_pais(p.iso_nasc)
	var quando := "em %d" % p.nasc
	if int(p.dia) > 0: quando = "em %d de %s de %d" % [int(p.dia) % 100, MESES[int(p.dia) / 100 - 1], p.nasc]
	t.append("%s nasceu%s, %s." % [p.nome, onde, quando])
	var c := carreira(m, id)
	c.reverse()
	if not c.is_empty():
		var pr: Dictionary = c[0]
		t.append("O primeiro título na base é %s, de %d. Até aqui são %d %s." % [pr.titulo, pr.ano, c.size(), "filme" if c.size() == 1 else "filmes"])
		var maior := c.duplicate()
		maior.sort_custom(func(a, b): return Banco.corrige(a.bil, a.ano) > Banco.corrige(b.bil, b.ano))
		if not maior[0].est and maior[0].bil > 0.5:
			t.append("O maior público veio com %s (%d), que somou %s." % [maior[0].titulo, maior[0].ano, m.dinheiro(maior[0].bil)])
		var notas := c.filter(func(x): return x.nota > 0)
		notas.sort_custom(func(a, b): return a.nota > b.nota)
		if not notas.is_empty() and notas[0].nota >= 70:
			t.append("%s é o trabalho mais elogiado, com nota %d da crítica." % [notas[0].titulo, notas[0].nota])
	var i := int(p.get("i", -1))
	if i >= 0:
		var par := parceiros(m, id)
		if not par.is_empty() and par[0][1] >= 3:
			t.append("Quem mais dividiu projetos com %s foi %s, em %d filmes." % ["ela" if fem else ("ele" if p.sexo == "M" else p.nome), Banco.G[par[0][0]][1], par[0][1]])
	var pr2 := premios_ate(m, id)
	if not pr2.is_empty():
		t.append("Entre os prêmios: %s." % ", ".join(pr2.slice(0, 3).map(func(x): return x[0] + (" (%d)" % x[1] if x[1] > 0 else ""))))
	var of := []
	for o in p.oficios: of.append(Banco.nomes.oficios[int(o)])
	if not of.is_empty(): t.append("Também trabalha como %s." % ", ".join(of.slice(0, 3)))
	if int(p.morte) > 0 and m.ano() >= int(p.morte): t.append("Morreu em %d." % p.morte)
	return " ".join(t)


static func premios_ate(m: Mundo, id: String) -> Array:
	var v: Array = m.pessoa(id).get("louros", []).duplicate(true)
	for x in m.pessoa(id).premios:
		var a := int(x[1])
		if a > m.ano() or (a == 0 and m.ano() < 2020): continue
		v.append([Banco.nomes.premios[int(x[0])], a, Banco.F[int(x[2])][1] if int(x[2]) >= 0 else ""])
	for x in m.vivo(id).get("premios", []):
		v.push_front([x[0], x[1], x[2]])
	return v


## Quem mais trabalhou junto até a data: [linha, quantos].
static func parceiros(m: Mundo, id: String) -> Array:
	var i := Banco.linha(id)
	if i < 0: return []
	var c := {}
	for o in Banco.filmes_da(i):
		var f: Array = Banco.F[o[0]]
		if int(f[3]) > m.ano(): continue
		for k in [8, 9]:
			for q in f[k]:
				if int(q) != i: c[int(q)] = c.get(int(q), 0) + 1
	var v := []
	for q in c: v.append([q, c[q]])
	v.sort_custom(func(a, b): return a[1] > b[1])
	return v.slice(0, 12)
