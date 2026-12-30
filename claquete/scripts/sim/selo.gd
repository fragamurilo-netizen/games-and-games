class_name Selo
extends RefCounted
## O selo da casa: uma identidade que o público reconhece antes do título. Escolhe-se um manifesto, cada filme conta
## a favor ou contra, e quem gosta vira fã: aparece na estreia pequena, compra na loja e puxa conversa.
## Também compra filmes prontos nos festivais e guarda diretores da casa.

const MANIFESTOS := {
	"autor": {"nome": "Cinema de autor", "lema": "O nome da direção vem antes do título.", "texto": "Filmes originais, de verba contida, com direção de voz própria. Terror, drama e comédia torta convivem sem pedir desculpas.",
		"generos": ["drama", "terror", "suspense", "comedia"], "fora": ["musical", "aventura"], "teto": 0.75, "original": 58, "franquia": -16, "cor": "d9b23c", "escola": "autor"},
	"medo": {"nome": "Medo inteligente", "lema": "O susto passa. A imagem fica.", "texto": "Terror e suspense de atmosfera, com atuação de drama e final que rende discussão na calçada.",
		"generos": ["terror", "suspense", "ficcao"], "fora": ["comedia", "musical", "romance"], "teto": 0.85, "original": 50, "franquia": -6, "cor": "b8432f", "escola": "medo"},
	"joias": {"nome": "Pequenas joias", "lema": "Vidas comuns, vistas de perto.", "texto": "Romances e dramas de quarto e cozinha. Pouca gente, muita atuação e orçamento de curta-metragem de luxo.",
		"generos": ["drama", "romance", "comedia"], "fora": ["acao", "terror", "fantasia"], "teto": 0.6, "original": 48, "franquia": -14, "cor": "c97b8e", "escola": "joias"},
	"mundo": {"nome": "Cinema do mundo", "lema": "Toda legenda é uma porta.", "texto": "Filmes falados em muitas línguas, comprados ou coproduzidos longe de casa.",
		"generos": ["drama", "historico", "policial", "romance"], "fora": ["acao"], "teto": 0.8, "original": 46, "franquia": -10, "cor": "3f8f86", "escola": "mundo"},
	"torto": {"nome": "Gênero torto", "lema": "Ninguém pediu. Vai virar culto.", "texto": "Ficção científica de garagem, fantasia estranha e sessão da meia-noite. Melhor dividir a plateia do que passar despercebido.",
		"generos": ["ficcao", "fantasia", "terror", "comedia"], "fora": ["historico", "romance"], "teto": 0.7, "original": 64, "franquia": -4, "cor": "7a5bd0", "escola": "torto"},
	"popular": {"nome": "Cinemão", "lema": "Pipoca grande e coração maior ainda.", "texto": "Aventura, ação e riso para a sala cheia. Franquia aqui é promessa, não defeito.",
		"generos": ["acao", "aventura", "fantasia", "comedia", "ficcao"], "fora": ["drama"], "teto": 9.0, "original": 0, "franquia": 8, "cor": "3f74d0", "escola": "popular"},
	"familia": {"nome": "Sala em família", "lema": "Do avô à neta, todo mundo na mesma fileira.", "texto": "Histórias para ver junto, com humor sem maldade e emoção honesta.",
		"generos": ["aventura", "comedia", "musical", "fantasia"], "fora": ["terror", "policial", "suspense"], "teto": 9.0, "original": 30, "franquia": 4, "cor": "e08a3a", "escola": "familia"}}

## Loja: o que se vende de um filme. taxa: compradores por mil fãs numa semana cheia.
const PRODUTOS := {
	"camiseta": {"nome": "Camiseta", "texto": "A arte do cartaz no peito.", "custo": 0.05, "preco": 32.0, "margem": 0.55, "taxa": 1.5, "icone": "camiseta"},
	"livro": {"nome": "Roteiro em livro", "texto": "Capa dura, fotos de set e anotações da direção.", "custo": 0.07, "preco": 58.0, "margem": 0.5, "taxa": 0.8, "icone": "livro", "critica": 72},
	"vinil": {"nome": "Trilha em vinil", "texto": "Disco colorido com encarte ilustrado.", "custo": 0.08, "preco": 42.0, "margem": 0.45, "taxa": 0.75, "icone": "vinil"},
	"objeto": {"nome": "Objeto de cena", "texto": "Réplica numerada de uma peça do filme.", "custo": 0.12, "preco": 120.0, "margem": 0.6, "taxa": 0.4, "icone": "objeto", "critica": 66},
	"cartaz": {"nome": "Cartaz numerado", "texto": "Serigrafia em tiragem curta.", "custo": 0.04, "preco": 65.0, "margem": 0.7, "taxa": 0.7, "icone": "cartaz"},
	"vela": {"nome": "Vela perfumada", "texto": "O cheiro da cena mais comentada. Sim, existe.", "custo": 0.05, "preco": 48.0, "margem": 0.65, "taxa": 0.55, "icone": "vela"}}

const VENDE := ["cannes", "berlim", "veneza", "toronto", "sundance", "roterda", "locarno", "sansebastian", "sitges", "gramado", "tribeca", "busan"]
## Quem disputa os filmes prontos nos corredores dos festivais.
const DISPUTA := ["Neon", "Searchlight", "Focus Features", "MUBI", "Sony Pictures Classics", "Magnolia", "IFC Films"]
const MAX_CASA := 4


# ---------------------------------------------------------------- fundar

static func tem(m: Mundo) -> bool:
	return m.estudio.has("selo")


static func manifesto(m: Mundo) -> Dictionary:
	return MANIFESTOS.get(m.estudio.get("selo", {}).get("id", ""), {})


static func fundar(m: Mundo, id: String) -> void:
	if not MANIFESTOS.has(id): return
	if tem(m):
		var s: Dictionary = m.estudio.selo
		if s.id == id: return
		# mudar de cara custa parte de quem gostava da antiga
		s.id = id
		s.fas *= 0.6
		s.amor = maxf(10.0, s.amor * 0.55)
		s.mudou = m.semana
		m.noticia("estudio", "%s muda de rumo e passa a defender: %s" % [m.estudio.nome, MANIFESTOS[id].lema])
	else:
		m.estudio.selo = {"id": id, "fas": 1.5 + m.estudio.prestigio * 0.12, "amor": 34.0, "desde": m.semana, "mudou": -999, "casa": [], "loja": [], "vendeu": 0.0, "mercado": {}, "comprados": [], "hist": []}
		m.noticia("estudio", "%s ganha um selo. %s" % [m.estudio.nome, MANIFESTOS[id].lema])
	m.estudio.selo.autor = id in ["autor", "medo", "joias", "mundo", "torto"]


static func pode_mudar(m: Mundo) -> bool:
	return not tem(m) or m.semana - int(m.estudio.selo.mudou) >= 104


# ---------------------------------------------------------------- a cara da casa

## Quanto este roteiro ou filme tem a cara do selo, de 0 a 100, com os motivos.
static func cara(m: Mundo, f: Dictionary) -> Dictionary:
	var M := manifesto(m)
	if M.is_empty(): return {"v": 50.0, "motivos": []}
	var v := 50.0
	var mot := []
	if f.genero == M.generos[0] or f.genero == M.generos[1]:
		v += 18.0
		mot.append("+ %s é o coração do selo" % Banco.genero(f.genero))
	elif f.genero in M.generos:
		v += 11.0
		mot.append("+ %s cabe no selo" % Banco.genero(f.genero))
	elif f.genero in M.fora:
		v -= 20.0
		mot.append("- Ninguém espera %s desta casa" % Banco.genero(f.genero).to_lower())
	else: v -= 5.0
	if f.get("genero2", "") in M.generos: v += 4.0
	var orig: float = f.partes.original if f.has("partes") else 50.0
	if float(M.original) > 0.0:
		var d := clampf((orig - float(M.original)) * 0.42, -13.0, 13.0)
		v += d
		if d > 5.0: mot.append("+ Ideia que ainda não se viu")
		elif d < -5.0: mot.append("- História conhecida demais")
	if String(f.get("franquia", "")) != "" and int(f.get("parte", 1)) > 1:
		v += float(M.franquia)
		mot.append(("+ " if M.franquia > 0 else "- ") + ("A turma volta" if M.franquia > 0 else "Continuação não é a cara da casa"))
	if f.has("orcamento"):
		var rel: float = f.orcamento / maxf(0.001, Producao.orc_ideal(m, f))
		if rel > float(M.teto) + 0.1:
			v -= minf(12.0, (rel - float(M.teto)) * 20.0)
			mot.append("- Verba grande demais para o jeito da casa")
		elif float(M.teto) < 1.0:
			v += 4.0
			mot.append("+ Verba contida")
		elif rel > 0.85:
			v += 6.0
			mot.append("+ Produção à altura")
	if m.estudio.selo.id == "mundo":
		if f.lingua != Banco.paises[m.estudio.pais].lingua:
			v += 12.0
			mot.append("+ Falado em %s" % Banco.lingua(f.lingua))
		else: v -= 8.0
	if f.has("equipe") and f.equipe.direcao.id != "":
		if na_casa(m, f.equipe.direcao.id):
			v += 9.0
			mot.append("+ %s é da casa" % m.pessoa(f.equipe.direcao.id).nome)
		elif m.estudio.selo.autor and float(m.pessoa(f.equipe.direcao.id).talento) >= 80.0:
			v += 6.0
			mot.append("+ Direção de voz própria")
	return {"v": clampf(v, 2.0, 98.0), "motivos": mot}


## Peso do selo na hora de escolher roteiros.
static func gosto(m: Mundo, r: Dictionary) -> float:
	return (float(cara(m, r).v) - 50.0) * 0.4 if tem(m) else 0.0


static func cara_txt(v: float) -> String:
	return "É a cara da casa" if v >= 78.0 else ("Combina com o selo" if v >= 60.0 else ("Passa sem chamar atenção" if v >= 44.0 else "Os fãs vão estranhar"))


# ---------------------------------------------------------------- fãs

## Fãs em milhares; amor de 0 a 100.
static func fas_txt(m: Mundo) -> String:
	return numero(m.estudio.selo.fas)


static func numero(mil: float) -> String:
	if mil >= 1000.0: return ("%.1f mi" % (mil / 1000.0)).replace(".", ",")
	return "%d mil" % int(mil) if mil >= 1.0 else str(int(mil * 1000.0))


## O que os fãs acrescentam ao conhecimento do público. Rende mais na estreia pequena.
static func empurrao(m: Mundo, f: Dictionary) -> float:
	if not tem(m) or f.is_empty(): return 0.0
	var s: Dictionary = m.estudio.selo
	var c := (float(f.get("cara", cara(m, f).v)) - 44.0) / 54.0
	var base: float = clampf(log(1.0 + s.fas / 12.0) / 6.0, 0.0, 0.85) * s.amor / 100.0
	return clampf(base * c * (0.11 if f.get("estreia", "amplo") in ["limitado", "turne"] else 0.045), -0.02, 0.09)


## Conversa que dura: filme com a cara da casa segura mais o público nas semanas seguintes.
static func pernas(m: Mundo, f: Dictionary) -> float:
	if not tem(m): return 0.0
	return clampf(empurrao(m, f) * 0.45, 0.0, 0.03)


## Fim de carreira nas salas: cada filme soma ou tira fãs.
static func encerrou(m: Mundo, f: Dictionary, peso := 1.0) -> void:
	if not tem(m): return
	var s: Dictionary = m.estudio.selo
	var c: float = cara(m, f).v
	f.cara = c
	s.hist = s.hist.filter(func(x): return x.filme != f.id)
	var nota: float = f.critica * 0.62 + f.publico_nota * 0.38
	var alcance := clampf(log(1.0 + f.bilheteria / maxf(0.01, m.indice()) * 2.0), 0.4, 5.0)
	var bom := (nota - 58.0) / 40.0
	var antes: float = s.fas
	if c >= 44.0 and bom > 0.0:
		s.fas += (3.0 + s.fas * 0.05) * bom * (c / 70.0) * alcance * peso
		s.amor = minf(100.0, s.amor + bom * (c - 38.0) * 0.17 * peso)
	else:
		var perda := (0.05 if c < 44.0 else 0.0) + maxf(0.0, -bom) * 0.09
		s.fas *= 1.0 - perda * peso
		s.amor = maxf(2.0, s.amor - (maxf(0.0, 44.0 - c) * 0.3 + maxf(0.0, -bom) * 14.0) * peso)
	s.fas = clampf(s.fas, 0.2, 9000.0)
	s.hist.push_front({"filme": f.id, "s": m.semana, "cara": c, "nota": nota, "fas": s.fas - antes})
	s.hist = s.hist.slice(0, 40)
	var d: String = f.equipe.direcao.id
	for x in s.casa:
		if x.id == d:
			x.filmes += 1
			m.mudar_relacao(d, 5.0 if bom > 0 else 1.0)
	if c >= 70.0 and f.critica >= 80.0:
		m.noticia("estudio", "\"%s\" vira cartão de visita do selo %s." % [f.titulo, m.estudio.nome], f.id)


# ---------------------------------------------------------------- diretores da casa

static func na_casa(m: Mundo, id: String) -> bool:
	return tem(m) and m.estudio.selo.casa.any(func(x): return x.id == id and x.ate > m.semana)


static func custo_casa(m: Mundo, id: String) -> float:
	return snappedf(Elenco.preco(m, id) * 0.3 + 0.12 * m.indice(), 0.001)


## Por que não dá para assinar; vazio quando dá.
static func trava_casa(m: Mundo, id: String) -> String:
	if not tem(m): return "O estúdio ainda não tem selo"
	if na_casa(m, id): return "Já é da casa"
	if m.estudio.selo.casa.filter(func(x): return x.ate > m.semana).size() >= MAX_CASA: return "A casa já tem %d diretores" % MAX_CASA
	if not Elenco.ativo(m, id): return "Fora de atividade"
	if vontade(m, id) < 50.0: return "Prefere continuar livre por enquanto"
	if custo_casa(m, id) > m.estudio.caixa: return "O caixa não cobre o adiantamento"
	return ""


## Interesse de um diretor em virar da casa, de 0 a 100.
static func vontade(m: Mundo, id: String) -> float:
	var M := manifesto(m)
	if M.is_empty(): return 0.0
	var p := m.pessoa(id)
	var afinidade := 0.0
	for g in M.generos: afinidade = maxf(afinidade, float(p.generos[g]))
	return clampf(46.0 + (afinidade - 66.0) * 0.5 + (m.estudio.selo.amor - 34.0) * 0.4 + (m.estudio.prestigio - 30.0) * 0.32 + m.vivo(id).rel * 0.4 - maxf(0.0, m.fama(id) - 34.0) * 0.72, 0.0, 100.0)


static func candidatos(m: Mundo, n := 8) -> Array:
	var M := manifesto(m)
	if M.is_empty(): return []
	var v := []
	for g in M.generos.slice(0, 3):
		for id in Elenco.procurar(m, {"cargo": "direcao", "genero": g, "ordem": "promessa", "fama_max": 78.0, "idade_max": 70, "quantos": 40}):
			if id not in v and not na_casa(m, id) and id != Fundador.ID: v.append(id)
	var nota := {}
	for id in v: nota[id] = float(m.pessoa(id).talento) + minf(20.0, vontade(m, id) - 50.0) * 0.9
	v.sort_custom(func(a, b): return nota[a] > nota[b])
	return v.slice(0, n)


static func assinar(m: Mundo, id: String) -> bool:
	if trava_casa(m, id) != "": return false
	m.pagar(custo_casa(m, id))
	var s: Dictionary = m.estudio.selo
	s.casa = s.casa.filter(func(x): return x.ate > m.semana)
	s.casa.append({"id": id, "de": m.semana, "ate": m.semana + 208, "filmes": 0, "ideia": m.semana + 6 + m.rng.randi() % 10})
	m.mudar_relacao(id, 14.0)
	m.noticia("estudio", "%s assina com %s: quatro anos de primeira leitura e corte final." % [m.pessoa(id).nome, m.estudio.nome], "", id)
	return true


## Quem é da casa traz uma história de tempos em tempos, com a cara do selo.
static func _ideia(m: Mundo, x: Dictionary) -> void:
	var M := manifesto(m)
	var p := m.pessoa(x.id)
	var g: String = M.generos[0]
	for k in M.generos: if float(p.generos[k]) + m.rng.randf() * 10.0 > float(p.generos[g]) + 4.0: g = k
	var r := Roteiro.criar(m, {"genero": g, "autor": x.id, "base": 26.0 + p.talento * 0.5 + m.rng.randfn(4, 6)})
	r.partes.original = clampf(r.partes.original + 12.0, 5, 99)
	r.q = Roteiro.geral(r)
	r.leitura = Roteiro.ler(m, r)
	r.preco = snappedf(float(r.preco) * 0.35, 0.001)
	r.da_casa = x.id
	m.roteiros.push_front(r)
	x.ideia = m.semana + 34 + m.rng.randi() % 20
	m.noticia("roteiro", "%s traz para a casa o roteiro de \"%s\"." % [p.nome, r.titulo], "", x.id)


# ---------------------------------------------------------------- comprar filme pronto

## Festivais que têm mercado de compra, na ordem em que chegam.
static func agenda(m: Mundo) -> Array:
	var v := []
	for c in Banco.festivais:
		if c.id in VENDE and m.ano() >= int(c.desde): v.append({"id": c.id, "nome": c.nome, "iso": c.iso, "peso": c.peso, "em": posmod(int(c.semana) - m.semana % 52, 52)})
	v.sort_custom(func(a, b): return a.em < b.em)
	return v


## Abre o mercado do festival da semana: de quatro a seis filmes prontos procurando quem lance.
static func _abre(m: Mundo, c: Dictionary) -> void:
	var filmes := []
	for i in 4 + int(c.peso >= 80) + m.rng.randi() % 2:
		var M := manifesto(m)
		var g: String = m.sortear(c.bom) if m.rng.randf() < 0.45 else (m.sortear(M.generos) if m.rng.randf() < 0.75 else m.sortear(Banco.GEN))
		var pais: String = c.iso if m.rng.randf() < 0.3 else m.sortear(["US", "FR", "GB", "KR", "BR", "JP", "IT", "ES", "MX", "DK", "AR", "IN", "SE", "DE", "PL", "CA"])
		var r := Roteiro.criar(m, {"genero": g, "pais": pais, "lingua": Banco.paises[pais].lingua, "base": m.rng.randfn(56, 11), "autor": ""})
		var dirs := Elenco.procurar(m, {"cargo": "direcao", "genero": g, "pais": pais, "ordem": "promessa", "fama_max": 62.0, "quantos": 14})
		if dirs.is_empty(): dirs = Elenco.procurar(m, {"cargo": "direcao", "genero": g, "ordem": "promessa", "fama_max": 56.0, "quantos": 20})
		if dirs.is_empty(): continue
		var d: String = m.sortear(dirs)
		var critica := clampf(m.rng.randfn(63.0 + c.peso * 0.06, 13.0) + (float(m.pessoa(d).talento) - 70.0) * 0.3, 24, 97)
		var publico := clampf(critica * 0.5 + m.rng.randfn(31.0, 9.0), 20, 95)
		var custo: float = float(Banco.generos[g].orc) * m.rng.randf_range(0.05, 0.22) * m.indice() * (0.3 + 0.7 * Banco.custo_pais(pais))
		var ruido := 9.5 - m.nivel("elenco")
		filmes.append({"roteiro": r, "titulo": r.titulo, "genero": g, "pais": pais, "direcao": d, "critica": critica, "publico": publico, "custo": custo,
			"burburinho": clampf(critica + m.rng.randfn(0, maxf(2.0, ruido)), 10, 99), "sala": clampf(publico + m.rng.randfn(0, maxf(2.0, ruido)), 10, 99),
			"pede": snappedf(custo * (0.5 + pow(critica / 72.0, 3.0) * 0.75) + 0.05 * m.indice(), 0.001), "rival": m.sortear(DISPUTA) if m.ano() >= 1992 else "Outra distribuidora", "estado": "aberto"})
	m.estudio.selo.mercado = {"festival": c.id, "nome": c.nome, "ate": m.semana + 2, "s": m.semana, "filmes": filmes}
	m.noticia("festival", "O mercado do %s abre com %d filmes sem distribuidora." % [c.nome, filmes.size()])


static func mercado(m: Mundo) -> Dictionary:
	var k: Dictionary = m.estudio.get("selo", {}).get("mercado", {})
	return k if k and int(k.ate) >= m.semana else {}


## Chance de levar o filme pagando `vezes` o pedido.
static func chance(m: Mundo, x: Dictionary, vezes: float) -> float:
	var disputa: float = clampf((x.burburinho - 48.0) / 50.0, 0.05, 0.95)
	return clampf(0.84 - disputa * 0.75 + (vezes - 1.0) * 1.1 + (m.estudio.selo.amor - 34.0) * 0.003 + (m.estudio.prestigio - 38.0) * 0.003 + (0.08 if x.genero in manifesto(m).generos else -0.05), 0.04, 0.94)


## Faz a oferta. Devolve o filme comprado, ou vazio se outra casa levou.
static func ofertar(m: Mundo, x: Dictionary, vezes: float) -> Dictionary:
	var v := snappedf(x.pede * vezes, 0.001)
	if x.estado != "aberto" or v > m.estudio.caixa: return {}
	if m.rng.randf() > chance(m, x, vezes):
		x.estado = "perdido"
		m.noticia("mercado", "%s leva \"%s\" depois de uma madrugada de ofertas." % [x.rival, x.titulo])
		return {}
	m.pagar(v)
	x.estado = "comprado"
	var f := _montar(m, x, v)
	m.estudio.selo.comprados.push_front(f.id)
	m.noticia("mercado", "%s compra \"%s\", de %s, no %s." % [m.estudio.nome, f.titulo, m.pessoa(x.direcao).nome, m.estudio.selo.mercado.nome], f.id, x.direcao)
	return f


## O filme comprado chega pronto: alguém já filmou. A casa cuida de capa, trailer, festival e estreia.
static func _montar(m: Mundo, x: Dictionary, preco: float) -> Dictionary:
	x.roteiro.preco = 0.0
	var conta := [m.estudio.caixa, m.estudio.gastou]   # quem filmou pagou a filmagem
	var f := Producao.criar(m, x.roteiro)
	m.titulos[f.titulo] = true
	f.orcamento = x.custo
	f.equipe.direcao.id = x.direcao
	var usados := {x.direcao: true}
	for c in Producao.cargos(f):
		if c == "direcao": continue
		var pap: Dictionary = f.papeis[c.substr(1).to_int()] if c.begins_with("p") else {}
		var o := {"cargo": c, "papel": pap, "filme": f, "lingua": f.lingua, "ordem": "fama", "fama_max": 60.0 if c != "p0" else 70.0, "quantos": 26}
		if pap:
			o.idade_min = int(pap.idade_min) - 2
			o.idade_max = int(pap.idade_max) + 3
		var l := Elenco.procurar(m, o)
		if l.is_empty():
			o.erase("lingua")
			o.erase("fama_max")
			l = Elenco.procurar(m, o)
		if l.is_empty() and pap:   # papel de jovem sem ninguém livre: a agência acha alguém novo
			l = Mirins.audicao(m, f, pap, 1) if Mirins.papel(pap) else Elenco.procurar(m, {"cargo": "ator", "papel": pap, "quantos": 20})
		var livres := l.filter(func(id): return not usados.has(id))
		if livres.is_empty(): livres = l
		if livres.is_empty(): continue
		var id: String = m.sortear(livres)
		usados[id] = true
		if pap: pap.ator = id
		else: f.equipe[c].id = id
	f.prazo = Producao.prazos(m, f)
	Constituicao.preparar(m, f)
	f.fase = "pre"
	f.sinal = m.semana
	for i in 400:
		if f.fase == "pronto": break
		Producao.avancar(m, f)
	# A nota que se viu no festival é a nota que o filme tem.
	for i in 3:
		var falta: float = x.critica - f.critica
		if absf(falta) < 1.5: break
		f.ajuste += falta * 0.62
		Producao.finalizar(m, f)
	f.orcamento = preco
	f.gasto = preco
	f.comprado = {"festival": m.estudio.selo.mercado.get("nome", ""), "preco": preco, "s": m.semana, "pais": x.pais}
	m.filmes[f.id] = f
	m.capa_da_casa(f)
	m.estudio.caixa = conta[0]
	m.estudio.gastou = conta[1]
	return f


# ---------------------------------------------------------------- loja

static func pode_vender(m: Mundo, f: Dictionary, k: String) -> String:
	if f.fase not in ["cartaz", "catalogo"]: return "Só depois da estreia"
	if m.estudio.selo.loja.any(func(x): return x.filme == f.id and x.produto == k): return "Já está na loja"
	if PRODUTOS[k].has("critica") and f.critica < float(PRODUTOS[k].critica): return "Pede crítica %d" % PRODUTOS[k].critica
	if float(PRODUTOS[k].custo) * m.indice() > m.estudio.caixa: return "Sem caixa para a tiragem"
	return ""


static func lancar_produto(m: Mundo, f: Dictionary, k: String) -> bool:
	if pode_vender(m, f, k) != "": return false
	var custo: float = float(PRODUTOS[k].custo) * m.indice()
	m.pagar(custo)
	m.estudio.selo.loja.push_front({"filme": f.id, "produto": k, "s": m.semana, "custo": custo, "vendeu": 0, "renda": 0.0, "semanas": []})
	return true


## Quantas peças saem numa semana.
static func procura(m: Mundo, x: Dictionary) -> float:
	var s: Dictionary = m.estudio.selo
	var f: Dictionary = m.filmes.get(x.filme, {})
	if f.is_empty(): return 0.0
	var P: Dictionary = PRODUTOS[x.produto]
	var idade: int = m.semana - int(x.s)
	var calor: float = exp(-idade / 9.0) + 0.045 + (0.5 if m.semana % 52 >= 47 and m.semana % 52 <= 50 else 0.0) * exp(-idade / 60.0)
	var gosto_ := clampf((f.publico_nota * 0.5 + f.critica * 0.5 - 40.0) / 38.0, 0.08, 1.6) * clampf(0.4 + float(f.get("cara", 55.0)) / 90.0, 0.4, 1.5)
	return s.fas * float(P.taxa) * calor * gosto_ * (0.35 + s.amor / 80.0)


static func semana(m: Mundo) -> void:
	if not tem(m): return
	var s: Dictionary = m.estudio.selo
	for c in Banco.festivais:
		if c.id in VENDE and int(c.semana) == m.semana % 52 and m.ano() >= int(c.desde): _abre(m, c)
	for x in s.casa:
		if x.ate > m.semana and int(x.ideia) <= m.semana: _ideia(m, x)
	var renda := 0.0
	for x in s.loja:
		var n := int(procura(m, x))
		if n <= 0: continue
		var P: Dictionary = PRODUTOS[x.produto]
		var v: float = n * float(P.preco) * float(P.margem) * m.indice() / 1000000.0
		x.vendeu += n
		x.renda += v
		x.semanas.append(n)
		x.semanas = x.semanas.slice(-26)
		renda += v
	if renda > 0.0:
		m.receber(renda)
		s.vendeu += renda
	# sem filme novo, o assunto esfria
	var ultimo: int = s.hist[0].s if s.hist else int(s.desde)
	if m.semana - ultimo > 40:
		s.amor = maxf(8.0, s.amor - 0.12)
		s.fas *= 0.9985


# ---------------------------------------------------------------- na vida do estúdio

## Diretor da casa, ou diretor que se vê no selo, ouve o convite com outros olhos.
static func convite(m: Mundo, id: String, f: Dictionary, cargo: String) -> Array:
	if not tem(m) or f.get("id", "") == "": return [0.0, ""]
	if cargo == "direcao" and na_casa(m, id): return [22.0, "+ É da casa, com corte final garantido"]
	var a: float = m.estudio.selo.amor
	if a >= 55.0 and cara(m, f).v >= 60.0: return [minf(9.0, (a - 45.0) * 0.18), "+ Quer um filme deste selo na carreira"]
	return [0.0, ""]


## Seguidores reagem conforme a cara do filme. Frases curtas para as redes.
static func fala_dos_fas(m: Mundo) -> Array:
	var s: Dictionary = m.estudio.selo
	var n := m.estudio.nome as String
	var v := []
	var ditos := {}
	for h in s.hist.slice(0, 8):
		var f: Dictionary = m.filmes.get(h.filme, {})
		if f.is_empty() or ditos.has(f.id) or v.size() >= 4: continue
		ditos[f.id] = true
		var k := absi(hash([f.id, "fa"]))
		if h.cara >= 60 and h.nota >= 68: v.append([["Vi o logo da %s e já comprei ingresso. \"%s\" valeu cada minuto." % [n, f.titulo], "Se é %s, eu nem pergunto a sinopse." % n, "Saí de \"%s\" direto para a loja atrás da camiseta." % f.titulo][k % 3], 1])
		elif h.cara < 44: v.append(["\"%s\"? Desde quando a %s faz isso?" % [f.titulo, n], -1])
		elif h.nota < 55: v.append(["Amo a %s, mas \"%s\" não deu." % [n, f.titulo], -1])
		else: v.append(["\"%s\" é bom. Falta aquele estranhamento que só a %s tem." % [f.titulo, n], 0])
	return v
