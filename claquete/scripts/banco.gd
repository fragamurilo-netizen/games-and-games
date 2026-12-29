extends Node
## Banco: carrega o conteúdo de data/ uma vez. Nada aqui muda durante a partida; o estado vivo fica no Mundo.
## A base mundial vem em linhas compactas (tools/pipeline/montar_mundo.py). O número Q da Wikidata é a chave que
## vai para o salvo; a posição da linha (i) só vale dentro de uma sessão.

const PAPEIS := {"ator": 1, "direcao": 2, "roteiro": 4, "musica": 8, "fotografia": 16, "montagem": 32}
const NOME_PAPEL := {"ator": "atuação", "direcao": "direção", "roteiro": "roteiro", "musica": "música", "fotografia": "fotografia", "montagem": "montagem"}
const ATRIB_ATOR := ["atuacao", "carisma", "versatilidade", "humor", "fisico", "voz"]
const ATRIB_TEC := ["visao", "elenco", "ritmo", "tecnica", "publico"]
const NOME_ATRIB := {"atuacao": "Atuação", "carisma": "Carisma", "versatilidade": "Versatilidade", "humor": "Humor", "fisico": "Físico", "voz": "Voz",
	"visao": "Visão", "elenco": "Direção de elenco", "ritmo": "Ritmo", "tecnica": "Técnica", "publico": "Apelo popular"}
const GEN := ["acao", "aventura", "comedia", "drama", "romance", "suspense", "terror", "ficcao", "fantasia", "musical", "policial", "historico"]
const ALTURA := {"M": 175, "F": 163, "X": 169}
## Altura média diferente da mundial, por país (cm a mais ou a menos). Só entra quando a altura real não é conhecida.
const ALTURA_PAIS := {"NL": 7, "DK": 6, "NO": 5, "SE": 5, "DE": 5, "IS": 5, "FI": 4, "CZ": 5, "HR": 5, "RS": 5, "US": 3, "GB": 3, "AU": 3, "CA": 3, "BR": 0, "IN": -5, "ID": -7, "PH": -8, "VN": -6, "JP": -2, "MX": -3, "PE": -6, "BD": -6, "KR": 1, "CN": 0}

# base mundial
var G := []               ## gente: uma linha por pessoa
var F := []               ## filmes
var S := []               ## séries
var fontes_titulos := {}
var notas := {}           ## número do Q -> [% do Rotten Tomatoes, Metascore, público], só o que a Wikidata tem
var tomate := {}          ## frases do consenso e das resenhas curtas
var artes := {}
var galeria := {}
var nomes := {}
var linha_de := {}        ## número Q -> linha em G
var filme_de := {}        ## número Q -> linha em F
var serie_de := {}
var g_bits := PackedByteArray()
var g_nasc := PackedInt32Array()
var g_morte := PackedInt32Array()
var g_tal := PackedByteArray()
var por_ano := {}         ## ano -> linhas de F
var por_ano_serie := {}

# conteúdo do jogo
var generos := {}
var mercado := {}
var eventos := []
var roteiros := {}
var publico := {}
var mapa := {}            ## contorno dos países, em décimos de grau
var bandeiras := {}
var penteados := {}       ## moldes de cabelo medido para quem não tem o seu: sexo -> penteado -> [[id, giro, inclinação]]
var cabelos := {}         ## contorno e mechas do cabelo medidos na foto livre, pelo mesmo id
var nomes_gente := {}     ## prenomes e sobrenomes por país, para o gerador (tools/pipeline/nomes.py)
var titulos := {}         ## peças do gerador de títulos
var olheiros := {}        ## lugares de busca, jeitos, cursos e frases dos relatórios
var bastidores := {}     ## favores, polêmicas, casais, tons e censores
var rostos := {}          ## traços de gente real para o boneco ilustrado: id sem o Q -> ajustes da ficha física
var capas := {}           ## paletas, fontes, estilos e pesos dos cartazes
var plataformas := {}     ## serviços de streaming, assinantes e gostos
var trailers := {}        ## promessas, músicas, frases e gritos dos trailers
var movimentos := {}      ## escolas e ondas da história do cinema, com época, países e nomes
var jornal := {}          ## títulos, anúncios, tons de entrevista e publicações
var paises := {}
var linguas := {}
var locacoes := []
var festivais := []
var categorias := {}
var cerimonias := []
var fotos := {}           ## número Q -> [pacote, posição, tamanho, autor, licença, endereço]

var _obras := []          ## linha em G -> [[linha em F, bits da função]...]
var _obras_s := []
var _cache := {}
var _fama_ano := {}       ## ano -> PackedFloat32Array
var _casa := {}           ## "BR|1990" -> {linha: fama em casa}
var _busca := PackedStringArray()
var _fatias := {}
var _pronto := false


func _ready() -> void:
	carregar()


func carregar() -> void:
	if _pronto:
		return
	_pronto = true
	var partes := ["gente", "filmes", "series", "galeria", "nomes"]
	var lido := []             # lista do tamanho certo: dicionário não aguenta duas threads escrevendo ao mesmo tempo
	lido.resize(partes.size())
	var grupo := WorkerThreadPool.add_group_task(func(i): lido[i] = _json("res://data/mundo/%s.json" % partes[i]), partes.size(), -1, true)
	generos = _json("res://data/generos.json")
	mercado = _json("res://data/mercado.json")
	eventos = _json("res://data/eventos.json")
	roteiros = _json("res://data/roteiros.json")
	capas = _json("res://data/capas.json")
	olheiros = _json("res://data/olheiros.json")
	bastidores = _json("res://data/bastidores.json")
	jornal = _json("res://data/jornal.json")
	movimentos = _json("res://data/movimentos.json")
	trailers = _json("res://data/trailers.json")
	plataformas = _json("res://data/plataformas.json")
	mapa = _json("res://data/mapa.json")
	bandeiras = _json("res://data/bandeiras.json")
	rostos = _json("res://data/mundo/rostos.json")
	cabelos = _json("res://data/mundo/cabelos.json")
	penteados = _json("res://data/mundo/penteados.json")
	nomes_gente = _json("res://data/mundo/nomes_gente.json")
	titulos = _json("res://data/titulos.json")
	publico = _json("res://data/publico.json")
	tomate = _json("res://data/tomate.json")
	var p: Dictionary = _json("res://data/paises.json")
	paises = p.paises
	linguas = p.linguas
	var l: Dictionary = _json("res://data/lugares.json")
	locacoes = l.locacoes
	festivais = l.festivais
	var pr: Dictionary = _json("res://data/premios.json")
	categorias = pr.categorias
	cerimonias = pr.cerimonias
	WorkerThreadPool.wait_for_group_task_completion(grupo)
	G = lido[0]; F = lido[1]; S = lido[2]; galeria = lido[3]; nomes = lido[4]
	if FileAccess.file_exists("res://data/mundo/cartazes.json"):
		artes = _json("res://data/mundo/cartazes.json")
	if FileAccess.file_exists("res://data/mundo/fontes_titulos.json"):
		fontes_titulos = _json("res://data/mundo/fontes_titulos.json")
	if FileAccess.file_exists("res://data/mundo/notas.json"):
		notas = _json("res://data/mundo/notas.json")
	if FileAccess.file_exists("res://data/mundo/fotos.json"):
		fotos = _json("res://data/mundo/fotos.json")
	_indexar()


func _indexar() -> void:
	var n := G.size()
	g_bits.resize(n); g_nasc.resize(n); g_morte.resize(n); g_tal.resize(n)
	_obras.resize(n); _obras_s.resize(n)
	for i in n:
		var r: Array = G[i]
		g_bits[i] = r[2]; g_nasc[i] = r[4]; g_morte[i] = r[6]; g_tal[i] = r[13]
		linha_de[int(r[0])] = i
	for i in F.size():
		var f: Array = F[i]
		filme_de[int(f[0])] = i
		var a := int(f[3])
		if not por_ano.has(a): por_ano[a] = []
		por_ano[a].append(i)
		for k in [[8, 1], [9, 2], [10, 4], [11, 8], [12, 16], [13, 32]]:
			for q in f[k[0]]:
				_soma_obra(_obras, int(q), i, k[1])
	for i in S.size():
		var s: Array = S[i]
		serie_de[int(s[0])] = i
		if not por_ano_serie.has(int(s[3])): por_ano_serie[int(s[3])] = []
		por_ano_serie[int(s[3])].append(i)
		for q in s[9]: _soma_obra(_obras_s, int(q), i, 1)
		for q in s[10]: _soma_obra(_obras_s, int(q), i, 2)


func _soma_obra(onde: Array, p: int, obra: int, bit: int) -> void:
	if onde[p] == null:
		onde[p] = [[obra, bit]]
		return
	var u: Array = onde[p]
	if u[-1][0] == obra: u[-1][1] = u[-1][1] | bit
	else: u.append([obra, bit])


# ---------------------------------------------------------------- pessoas

func linha(id: String) -> int:
	return linha_de.get(int(id.substr(1)), -1) if id.begins_with("Q") else -1


func id_de(i: int) -> String:
	return "Q%d" % int(G[i][0])


## Ficha montada na hora e guardada: só paga por quem aparece na tela ou no cálculo.
func pessoa(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var i := linha(id)
	if i < 0:
		return {}
	var r: Array = G[i]
	var ator: bool = int(r[2]) & 1
	var at := {}
	var s: String = r[14]
	var lidos := []
	for k in 18: lidos.append(s.substr(k * 2, 2).to_int())
	var tal := int(r[13])
	if ator:
		for k in 6: at[ATRIB_ATOR[k]] = lidos[k]
		# Quem atua e também dirige, escreve ou compõe: o lado técnico sai do talento e do que já fez.
		at.merge({"visao": tal - 3, "elenco": int(tal * 0.55 + lidos[0] * 0.4), "ritmo": tal - 6, "tecnica": tal - 9, "publico": lidos[1]})
	else:
		for k in 5: at[ATRIB_TEC[k]] = lidos[k]
		at.merge({"atuacao": 30, "carisma": 40, "versatilidade": 40, "humor": 40, "fisico": 40, "voz": 30})
	var gen := {}
	for k in 12: gen[GEN[k]] = lidos[6 + k]
	var fortes := GEN.duplicate()
	fortes.sort_custom(func(a, b): return gen[a] > gen[b])
	var sx: String = r[3]
	var alt := absi(int(r[10]))   # negativo: medida aproximada, escrita à mão
	var kg := absi(int(r[11]))
	var sorte := absi(hash(id))
	var alt_est := int(r[10]) <= 0
	if alt == 0:
		alt = ALTURA[sx] + int(ALTURA_PAIS.get(r[7], 0)) + sorte % 13 - 6
	var kg_est := int(r[11]) <= 0
	if kg == 0:
		var imc: float = (24.2 if sx == "M" else 21.8) + (sorte / 13 % 50) / 10.0 - 2.0
		kg = int(round(imc * pow(alt / 100.0, 2.0)))
	var ling := []
	for x in String(r[12]).split(",", false):
		if linguas.has(x): ling.append(x)
	var nativa: String = paises.get(r[7], {}).get("lingua", "")
	if nativa != "" and nativa not in ling: ling.push_front(nativa)
	if ling.is_empty(): ling.append("en")
	var d := {"id": id, "i": i, "nome": r[1], "bits": int(r[2]), "sexo": sx, "nasc": int(r[4]), "dia": int(r[5]), "morte": int(r[6]), "pais": r[7], "local": r[8], "iso_nasc": r[9],
		"altura": alt, "altura_est": alt_est, "peso": kg, "peso_est": kg_est, "linguas": ling, "talento": tal, "atrib": at, "generos": gen, "fortes": fortes.slice(0, 3),
		"premios": r[17], "oficios": r[18], "desc": r[19], "ficticio": false}
	_cache[id] = d
	return d


## Fama mundial real naquele ano (0 a 100), interpolada entre marcos de cinco anos. Depois de 2030, segue a idade.
func fama_real(i: int, ano: float) -> float:
	var r: Array = G[i]
	var s: String = r[16]
	var passos := s.length() / 2
	if passos == 0:
		return 8.0
	var x := (ano - float(r[15])) / 5.0
	if x < 0.0:
		return clampf(7.0 + float(s.substr(0, 2).to_int()) * 0.25 * maxf(0.0, 1.0 + x), 5.0, 30.0)
	var k := int(x)
	if k >= passos - 1:
		var fim := float(s.substr((passos - 1) * 2, 2).to_int())
		var sobra := ano - (float(r[15]) + (passos - 1) * 5.0)
		var idade := ano - float(r[4])
		return maxf(6.0, fim - sobra * (0.2 if idade < 40 else (0.45 if idade < 60 else 0.9)))
	return lerpf(float(s.substr(k * 2, 2).to_int()), float(s.substr(k * 2 + 2, 2).to_int()), x - k)


func famas(ano: int) -> PackedFloat32Array:
	if not _fama_ano.has(ano):
		if _fama_ano.size() > 6: _fama_ano.clear()
		var v := PackedFloat32Array()
		v.resize(G.size())
		for i in G.size():
			var m := g_morte[i]
			v[i] = 0.0 if ano - g_nasc[i] < 17 or (m > 0 and ano > m + 1) else fama_real(i, ano + 0.5)
		_fama_ano[ano] = v
	return _fama_ano[ano]


## Quem é estrela no próprio país mesmo sem fama mundial: a posição entre os conterrâneos vale fama em casa.
func fama_em_casa(i: int, ano: int) -> float:
	var iso: String = G[i][7]
	var passo := ano - ano % 5
	var ch := iso + str(passo)
	if not _casa.has(ch):
		if _casa.size() > 260: _casa.clear()
		var v := famas(passo)
		var lista := []
		for k in G.size():
			if v[k] > 5.0 and G[k][7] == iso: lista.append(k)
		lista.sort_custom(func(a, b): return v[a] > v[b])
		# País com pouca gente na base cai mais rápido: o décimo nome da Islândia não é o décimo do Brasil.
		var queda := clampf(26.0 / sqrt(float(maxi(6, lista.size()))), 0.55, 6.0)
		var d := {}
		for k in lista.size():
			d[lista[k]] = clampf(97.0 - queda * pow(k, 0.62) * 1.2, 0.0, 97.0)
		_casa[ch] = d
	return maxf(_casa[ch].get(i, 0.0), famas(ano)[i])


## Obras da pessoa: [linha do filme, bits da função], em ordem de ano.
func filmes_da(i: int) -> Array:
	var v: Array = _obras[i] if _obras[i] != null else []
	v.sort_custom(func(a, b): return F[a[0]][3] < F[b[0]][3])
	return v


func series_da(i: int) -> Array:
	var v: Array = _obras_s[i] if _obras_s[i] != null else []
	v.sort_custom(func(a, b): return S[a[0]][3] < S[b[0]][3])
	return v


func filmes_do_ano(ano: int) -> Array:
	return por_ano.get(ano, [])


func series_do_ano(ano: int) -> Array:
	return por_ano_serie.get(ano, [])


static func simples(t: String) -> String:
	t = t.to_lower()
	for par in [["áàâãäåā", "a"], ["éèêëēě", "e"], ["íìîïī", "i"], ["óòôõöøō", "o"], ["úùûüū", "u"], ["ç", "c"], ["ñ", "n"], ["ł", "l"], ["şš", "s"], ["ğ", "g"], ["ž", "z"], ["ý", "y"]]:
		for c in par[0]: t = t.replace(c, par[1])
	return t


## Nomes sem acento, feitos na primeira busca.
func busca() -> PackedStringArray:
	if _busca.is_empty():
		_busca.resize(G.size())
		for i in G.size(): _busca[i] = simples(G[i][1])
	return _busca


var _reais := {}
## Já existe alguém de verdade na base com exatamente este nome?
func tem_nome(nome: String) -> bool:
	if _reais.is_empty():
		for r in G: _reais[r[1]] = true
	return _reais.has(nome)


var _titulos := {}
## Linha do filme (ou -1-linha da série) de mesmo título, preferindo o mais conhecido; null quando ninguém usou.
func obra_de_titulo(t: String) -> Variant:
	if _titulos.is_empty():
		for i in S.size():
			var k: String = S[i][1].to_lower()
			if not _titulos.has(k): _titulos[k] = -1 - i
		for i in F.size():
			var k: String = F[i][1].to_lower()
			if not _titulos.has(k) or int(_titulos[k]) < 0 or int(F[int(_titulos[k])][4]) < int(F[i][4]): _titulos[k] = i
	return _titulos.get(t.strip_edges().to_lower())


# ---------------------------------------------------------------- tabelas

func genero(g: String) -> String:
	return generos[g].nome


## Quanto custa fazer um filme do mesmo porte naquele país (Estados Unidos = 1). Salários e aluguéis caem mais depressa que a renda.
func custo_pais(iso: String) -> float:
	return pow(float(paises.get(iso, {}).get("custo", 0.4)), 1.9)


func pais(iso: String) -> String:
	return paises.get(iso, {}).get("nome", "Outro país")


const _O := ["BR", "CA", "GB", "JP", "CL", "PE", "UY", "EC", "MX", "PY", "IR", "IQ", "EG", "LK", "VN", "KE", "PK", "KH", "TD", "SS", "SD", "TG", "ZW", "BJ", "CG", "GA", "SR", "AZ", "KZ", "UZ", "KG", "TJ", "TM", "AF", "NE", "SN", "ML", "BT", "NP", "LB", "KW", "QA", "BH", "YE", "TL", "MW", "PA", "HT", "XK", "BI", "LS", "VA", "EH", "CK", "ME", "LA", "CD", "KW"]
const _OS := ["US", "NL", "AE", "CM"]
const _AS := ["PH", "BS", "MV", "MH", "SB", "FK", "FO", "KY", "VI", "VG", "BM", "SC", "KM"]
const _SEM := ["CU", "AO", "MG", "UG", "RW", "BD", "HK", "TW", "SG", "IL", "PT", "MA", "MZ", "CV", "MT", "MC", "HN", "SV", "GH", "ZZ", "AD", "BW", "BY", "CY", "DM", "FJ", "GD", "WS", "ST", "GP", "MO", "GU", "AG", "TO", "PW", "BF", "TT", "BB", "DJ"]

## "no Brasil", "na Coreia do Sul", "nos Estados Unidos", "em Portugal".
func no_pais(iso: String) -> String:
	var n := pais(iso)
	if iso in _O: return "no " + n
	if iso in _OS: return "nos " + n
	if iso in _AS: return "nas " + n
	if iso in _SEM or not (n.get_slice(" ", 0).ends_with("a") or n.get_slice(" ", 0) in ["Guiné", "Papua-Nova", "RD", "Trinidad"]): return "em " + n
	return "na " + n


func do_pais(iso: String) -> String:
	var t := no_pais(iso)
	return "de" + t.substr(2) if t.begins_with("em ") else "d" + t.substr(1)


func ao_pais(iso: String) -> String:
	var t := no_pais(iso)
	return "para" + t.substr(2) if t.begins_with("em ") else "para " + t.substr(1)


func lingua(cod: String) -> String:
	return linguas.get(cod, cod)


func adjetivo(iso: String) -> String:
	return paises.get(iso, {}).get("adj", pais(iso))


func locacao(id: String) -> Dictionary:
	for l in locacoes:
		if l.id == id: return l
	return {}


## Valor numa tabela [[ano, valor], ...] com reta entre os pontos.
static func entre(tab: Array, x: float) -> float:
	if x <= float(tab[0][0]): return float(tab[0][1])
	for k in range(1, tab.size()):
		if x <= float(tab[k][0]):
			return lerpf(float(tab[k - 1][1]), float(tab[k][1]), (x - float(tab[k - 1][0])) / (float(tab[k][0]) - float(tab[k - 1][0])))
	return float(tab[-1][1])


## Quanto valia o dinheiro do cinema naquele ano (2027 = 1).
func indice(ano: float) -> float:
	return entre(mercado.indice, ano)


## Renda corrigida pelo preço do ingresso, em unidades do índice. Nos clássicos, a renda registrada soma décadas de
## reestreias: corrigir tudo pelo ano da estreia faria um filme de 1939 passar de 16 bilhões. O que excede é descontado.
func corrige(bil: float, ano: int) -> float:
	var v := bil / indice(ano)
	var teto := 800.0 / indice(2024)
	return teto + (v - teto) * 0.22 if ano < 1972 and v > teto else v


## Fatia do país no mercado mundial, já normalizada. 0 para quem não tem circuito.
func fatias(ano: int) -> Dictionary:
	if _fatias.get("ano", 0) == ano: return _fatias.d
	var an: Array = mercado.anos_fatia
	var d := {}
	var total := 0.0
	for iso in paises:
		if not paises[iso].has("fatia"): continue
		var t := []
		for k in 4: t.append([an[k], paises[iso].fatia[k]])
		d[iso] = entre(t, ano)
		total += d[iso]
	for iso in d: d[iso] /= total
	_fatias = {"ano": ano, "d": d}
	return d


func _json(caminho: String) -> Variant:
	var v = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	assert(v != null, "JSON inválido: " + caminho)
	return v


# ---------------------------------------------------------------- fotos livres

func foto_de(id: String) -> Array:
	return fotos.get(id.substr(1), []) if id.begins_with("Q") else []


## Abre a foto recortada de dentro do pacote. Pode rodar em qualquer thread.
func foto(q: Array) -> Image:
	var a := FileAccess.open("res://data/fotos/%s.bin" % q[0], FileAccess.READ)
	var im := Image.new()
	if a:
		a.seek(int(q[1]))
		if im.load_webp_from_buffer(a.get_buffer(int(q[2]))) == OK: return im
	return Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
