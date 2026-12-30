class_name Historico
extends RefCounted
## O passado de cada prova e de cada atleta. As edições anteriores dos Jogos e dos Mundiais são decididas uma vez, com quem estava
## na ativa em cada ano, a tradição real de cada país e a idade de cada um. A ficha do atleta só lê o que essas edições dizem:
## por isso dois rivais nunca são campeões do mesmo ano, e quem tem 19 anos em 2028 não aparece no pódio de 2016.
## Tudo sai da semente dos Jogos. Os nomes são inventados; as cidades e os anos das edições são os reais.

static var ANO := 2028              # o ano de hoje: 2028 nos Jogos, o da temporada no modo carreira
static var _anais := {}            # edições que já foram disputadas de verdade no modo carreira: "J2028": [{cod, k, nome, ...}]
static var _desde := 0             # primeiro ano da carreira do jogador
## [ano em que a prova foi disputada, nome da edição]
const VERAO := [[2008, "Pequim 2008"], [2012, "Londres 2012"], [2016, "Rio 2016"], [2021, "Tóquio 2020"], [2024, "Paris 2024"]]
const INVERNO := [[2010, "Vancouver 2010"], [2014, "Sóchi 2014"], [2018, "Pyeongchang 2018"], [2022, "Pequim 2022"], [2026, "Milão-Cortina 2026"]]
## Provas que entraram nos Jogos depois de 2008. 2028 é a estreia.
const ESTREIA := {
	"skate_rua": 2021, "skate_park": 2021, "surfe": 2021, "b3": 2021, "bmx_free": 2021, "esc_guia": 2021, "esc_boul": 2021, "esc_vel": 2024,
	"golfe": 2016, "rug": 2016, "slalom_x": 2024, "flag": 2028, "lax": 2028, "squash": 2028, "cricket": 2028, "futsal": 2028, "areia": 2028,
	"boxe_f": 2012, "keirin": 2012, "4x100_x": 2028,
}
## Edições em que a prova ficou de fora.
const FORA := {"beisebol": [2012, 2016, 2024], "softbol": [2012, 2016, 2024]}
## Anos de Mundial por prova ou esporte. O que não está aqui tem Mundial em todo ano sem Jogos.
const MUNDIAL := {
	"atletismo": [2013, 2015, 2017, 2019, 2022, 2023, 2025, 2027],
	"natacao": [2013, 2015, 2017, 2019, 2022, 2023, 2024, 2025, 2027], "saltos": [2013, 2015, 2017, 2019, 2022, 2023, 2024, 2025, 2027],
	"artistico": [2013, 2015, 2017, 2019, 2022, 2023, 2024, 2025, 2027], "polo": [2013, 2015, 2017, 2019, 2022, 2023, 2024, 2025, 2027],
	"aguas": [2013, 2015, 2017, 2019, 2022, 2023, 2024, 2025, 2027],
	"esqui": [2013, 2015, 2017, 2019, 2021, 2023, 2025, 2027], "snowboard": [2013, 2015, 2017, 2019, 2021, 2023, 2025, 2027],
	"fut_m": [2014, 2018, 2022, 2026], "fut_f": [2015, 2019, 2023, 2027], "volei": [2014, 2018, 2022, 2025, 2027],
	"praia": [2013, 2015, 2017, 2019, 2022, 2023, 2025, 2027], "basq_m": [2014, 2019, 2023, 2027], "basq_f": [2014, 2018, 2022, 2026],
	"hand": [2013, 2015, 2017, 2019, 2021, 2023, 2025, 2027], "hoq": [2014, 2018, 2023, 2026], "rug": [2013, 2018, 2022, 2026],
	"cricket": [2014, 2016, 2021, 2022, 2024, 2026], "futsal": [2016, 2021, 2024], "areia": [2013, 2015, 2017, 2019, 2021, 2024, 2025, 2027],
	"lax": [2014, 2018, 2023, 2027], "flag": [2014, 2016, 2018, 2021, 2024, 2026], "beisebol": [2013, 2017, 2023, 2026],
	"softbol": [2014, 2016, 2018, 2022, 2024], "hipismo": [2014, 2018, 2022, 2026],
}
const CONTINENTE := {
	"AF": ["africano", [2015, 2019, 2023, 2027]], "AM": ["pan-americano", [2015, 2019, 2023, 2027]], "AS": ["asiático", [2014, 2018, 2023, 2026]],
	"EU": ["europeu", [2014, 2016, 2018, 2022, 2024, 2026]], "OC": ["da Oceania", [2015, 2017, 2019, 2022, 2024, 2026]],
}
## Idade em que se rende mais e a idade em que se começa a competir entre adultos.
const AUGE := {"ginastica": [22, 16], "ritmica": [20, 16], "trampolim": [23, 17], "skate": [21, 14], "saltos": [23, 16], "natacao": [24, 16], "artistico": [24, 17],
	"tiro": [33, 19], "hipismo": [38, 21], "arco": [28, 18], "vela": [30, 19], "golfe": [30, 19], "maratona": [31, 22], "estrada": [30, 20], "surfe": [26, 17],
	"triatlo": [29, 19], "luta": [27, 19], "peso": [26, 18]}
const TENIS := ["Aberto de Melbourne", "Aberto de Paris", "Aberto de Londres", "Aberto de Nova York"]
const GOLFE := ["Aberto da Primavera", "Aberto dos Estados Unidos", "Aberto da Grã-Bretanha", "Campeonato dos Profissionais"]
const VAGAS := 34                  # quantos nomes disputam cada edição no cálculo

static var _cont := {}
static var _provas := {}           # "id|sd": {vagas, edicoes}
static var _fichas := {}


## Muda o ano de hoje. O modo carreira entrega também os pódios que o jogador viu acontecer.
static func muda(ano: int, anais: Dictionary, desde: int) -> void:
	ANO = ano
	_anais = anais
	_desde = desde
	_fichas.clear()
	_provas.clear()


# ------------------------------------------------------------------ calendário

static func base(ev: Dictionary) -> String:
	return str(ev.get("id", "")).trim_suffix("_m").trim_suffix("_f")


static func _chave(ev: Dictionary, d: Dictionary) -> Variant:
	for k: String in [str(ev.get("id", "")), base(ev), str(ev.get("forte", ""))]:
		if d.has(k):
			return d[k]
	return null


static func inverno(ev: Dictionary) -> bool:
	return str(ev.get("script", "")) == "winter" or bool(ev.get("inverno", false))


## Edições dos Jogos que a prova já teve: [[ano, nome], ...].
static func jogos(ev: Dictionary) -> Array:
	var lista: Array = INVERNO if inverno(ev) else VERAO
	var desde: Variant = _chave(ev, ESTREIA)
	var fora: Variant = _chave(ev, FORA)
	if ANO > 2028:
		lista = lista + ([[2030, VidaAtleta.SEDES[2030]], [2034, VidaAtleta.SEDES[2034]]] if inverno(ev) else [[2028, VidaAtleta.SEDES[2028]], [2032, VidaAtleta.SEDES[2032]]])
	return lista.filter(func(e: Array) -> bool: return e[0] < ANO and (desde == null or e[0] >= int(desde)) and (fora == null or e[0] not in (fora as Array)))


## Anos de Mundial até 2027, do calendário real.
static func anos_de_mundial(ev: Dictionary) -> Array:
	var anos: Variant = _chave(ev, MUNDIAL)
	return anos if anos != null else [2013, 2014, 2015, 2017, 2018, 2019, 2022, 2023, 2025, 2026, 2027]


static func mundiais(ev: Dictionary) -> Array:
	var anos := anos_de_mundial(ev).duplicate()
	var f := str(ev.get("forte", ""))
	var out := []
	for a in range(2028, ANO):
		if VidaAtleta.tem_mundial(ev, a):
			anos.append(a)
	for a: int in anos:
		if a >= maxi(ANO, 2028):
			continue
		var nome := "Mundial %d" % a
		if f == "tenis":
			nome = "%s %d" % [TENIS[a % 4], a]
		elif f == "golfe":
			nome = "%s %d" % [GOLFE[a % 4], a]
		out.append([a, nome])
	return out


static func continente(cod: String) -> String:
	if _cont.is_empty():
		var d: Dictionary = DB.read("cidades").get("continentes", {})
		for k: String in d:
			for c: String in d[k]:
				_cont[c] = k
	return str(_cont.get(cod, "EU"))


# ------------------------------------------------------------------ quem disputou

## As vagas da prova: país e posição na delegação. Em cada ano a vaga tem um dono: quem compete em 2028 ou quem já parou.
static func _mundo(ev: Dictionary, sd: int) -> Dictionary:
	var chave := "%s|%d" % [ev["id"], sd]
	if _provas.has(chave):
		return _provas[chave]
	if _provas.size() > 60:
		_provas.clear()
	var r := RandomNumberGenerator.new()
	r.seed = hash("mundo|" + chave)
	var so_um: bool = ev.get("time", false) or str(ev["id"]).begins_with("4x")
	var fila := []
	for c: Dictionary in DB.countries:
		var trad := DB.tradicao(ev, c["cod"])
		for k in (1 if so_um else mini(maxi(1, Regulamento.cota(ev)), 3 if trad > 0.62 else (2 if int(c["nivel"]) >= 3 else 1))):
			fila.append([float(c["nivel"]) * 0.7 + 9.0 * trad - 2.2 * k + r.randf() * 1.5, c["cod"], k])
	fila.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var vagas := []
	for f: Array in fila.slice(0, VAGAS):
		vagas.append(_vaga(ev, sd, Roster.person(ev, f[1], sd, f[2])))
	var m := {"vagas": vagas, "edicoes": {}}
	_provas[chave] = m
	return m


static func _vaga(ev: Dictionary, sd: int, p: Dictionary) -> Dictionary:
	var a: Variant = _chave(ev, AUGE)
	var auge: Array = a if a != null else [26, 18]
	var idade := int(p["spec"]["idade"])
	var r := RandomNumberGenerator.new()
	r.seed = hash("estreia|%s|%s|%d|%d" % [ev["id"], p["pais"], int(p.get("vaga", 0)), sd])
	var hoje := int(p.get("no_ano", 2028))          # o ano em que ele tem a idade da ficha
	var nasc := hoje - idade
	var desde := nasc + int(auge[1]) + r.randi_range(0, 3)
	# para quem compete em 2028, a carreira não termina antes disso
	var ate := maxi(nasc + maxi(33, int(auge[0]) + 8) + absi(hash("%s%s%d" % [p["pais"], Person.full(p), sd])) % 4, 2028)
	return {"cod": p["pais"], "k": int(p.get("vaga", 0)), "p": p, "nome": Person.full(p), "forca": float(p["forca"]), "nasc": nasc, "desde": mini(desde, hoje - 1), "ate": ate, "auge": int(auge[0])}


## Quem ocupava a vaga naquele ano e com que força: [nome, força, na ativa em 2028?].
static func _dono(ev: Dictionary, sd: int, v: Dictionary, ano: int) -> Array:
	var r := RandomNumberGenerator.new()
	if ev.get("time", false):
		# seleção: a força é do país, com ciclos bons e ruins de uns quatro anos
		var pais := DB.country(v["cod"])
		r.seed = hash("ciclo|%s|%s|%d|%d" % [ev["id"], v["cod"], sd, ano / 4])
		var time := lerpf(0.41 + float(pais["nivel"]) * 0.06, 0.92, 0.88 * DB.tradicao(ev, v["cod"])) + r.randfn(0.0, 0.05)
		r.seed = hash("forma|%s|%s|%d|%d" % [ev["id"], v["cod"], sd, ano])
		return [pais["nome"], time + r.randfn(0.0, 0.04), true]
	if ano >= int(v["desde"]) and ano <= int(v["ate"]):
		var idade: int = ano - int(v["nasc"])
		var longe := absf(float(idade - int(v["auge"])))
		r.seed = hash("forma|%s|%s|%d|%d|%d" % [ev["id"], v["cod"], v["k"], sd, ano])
		# o começo de carreira pesa mais que os últimos anos
		var f: float = float(v["forca"]) - 0.0045 * pow(longe, 1.45) * (1.35 if idade < int(v["auge"]) else 0.9)
		return [v["nome"], f + r.randfn(0.0, 0.055), true]
	# antes dele ou depois dele, a vaga foi e será de outros, por uns nove anos cada um
	var g := int(floor((ano + absi(hash("%s%d" % [v["cod"], v["k"]])) % 9) / 9.0)) if ano < int(v["desde"]) else 1000 + (ano - int(v["ate"]) - 1) / 9
	r.seed = hash("antes|%s|%s|%d|%d|%d" % [ev["id"], v["cod"], v["k"], sd, g])
	var c := DB.country(v["cod"])
	var sx := str(v["p"].get("sexo", "m"))
	var nome: Array = Person.pick_name(c, sx, r)
	var forca := lerpf(0.41 + float(c["nivel"]) * 0.06, 0.92, 0.88 * DB.tradicao(ev, v["cod"])) + r.randfn(0.0, 0.05) - 0.02 * int(v["k"])
	r.seed = hash("forma|%s|%s|%d|%d|%d" % [ev["id"], v["cod"], v["k"], sd, ano])
	return ["%s %s" % [nome[0], nome[1]], forca + r.randfn(0.0, 0.055), false, nome, g]


## A pessoa que ocupa a vaga num ano qualquer, com a idade e a força daquele ano. É o que põe o tempo para andar no modo carreira.
static func quem(ev: Dictionary, sd: int, cod: String, k: int, ano: int) -> Dictionary:
	var p := Roster.person(ev, cod, sd, k)
	var v := _vaga(ev, sd, p)
	var o := _dono(ev, sd, v, ano)
	if not ev.get("time", false) and not o[2]:
		var g := int(o[4])
		p = Roster.person(ev, cod, sd + 5000 + g, k)
		p["mundo"] = sd
		p["nome"] = o[3][0]
		p["sobrenome"] = o[3][1]
		# a idade corre dentro dos nove anos dele
		var volta := posmod(ano + absi(hash("%s%d" % [cod, k])) % 9, 9) if g < 1000 else (ano - int(v["ate"]) - 1) % 9
		p["spec"]["idade"] = maxi(18, int(v["auge"]) - 4) + volta
	else:
		p["spec"]["idade"] = clampi(ano - int(v["nasc"]), 16, 45)
	p["no_ano"] = ano
	var antes := float(p["forca"])
	p["forca"] = clampf(float(o[1]), 0.28, 1.05)
	for a: String in p.get("atr", {}):
		p["atr"][a] = clampf(float(p["atr"][a]) + float(p["forca"]) - antes, 0.12, 1.12)
	if p.has("forca_base"):
		p["forca_base"] = clampf(float(p["forca_base"]) + float(p["forca"]) - antes, 0.25, 1.05)
	return p


## Classificação de uma edição: [{cod, k, nome, valor, ativo}], do campeão para baixo.
static func edicao(ev: Dictionary, sd: int, torneio: String, ano: int) -> Array:
	var chave := "%s%d" % [torneio, ano]
	if _anais.has(chave):
		return _anais[chave]
	var m := _mundo(ev, sd)
	if m["edicoes"].has(chave):
		return m["edicoes"][chave]
	var out := []
	var ja := {}
	for v: Dictionary in m["vagas"]:
		var d := _dono(ev, sd, v, ano)
		var r := RandomNumberGenerator.new()
		r.seed = hash("dia|%s|%s|%s|%d|%d" % [chave, ev["id"], v["cod"], v["k"], sd])
		out.append({"cod": v["cod"], "k": v["k"], "nome": d[0], "valor": float(d[1]) + r.randfn(0.0, 0.035), "ativo": d[2]})
		# dois homônimos do mesmo país: o segundo fica fora da disputa por medalha
		var quem := "%s|%s" % [v["cod"], d[0]]
		if ja.has(quem):
			out[-1]["valor"] -= 1.0
		ja[quem] = true
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["valor"] > b["valor"])
	m["edicoes"][chave] = out
	return out


## Campeões e pódios da prova, da edição mais nova para a mais antiga: [{nome, ano, podio: [...3]}].
static func podios(ev: Dictionary, sd: int, torneio := "J") -> Array:
	var out := []
	for e: Array in (jogos(ev) if torneio == "J" else mundiais(ev)):
		out.push_front({"nome": e[1], "ano": e[0], "podio": edicao(ev, sd, torneio, e[0]).slice(0, 3)})
	return out


# ------------------------------------------------------------------ a ficha

## Tudo o que se sabe da carreira de p nesta prova. A mesma pessoa, na mesma semente, recebe sempre a mesma ficha.
static func de(p: Dictionary, prova: Dictionary = {}) -> Dictionary:
	if p.get("vida", false) and VidaAtleta.atual != null:
		return VidaAtleta.atual.ficha()
	var ev := prova if prova.has("id") else Roster.event(str(p.get("prova_id", "")))
	if ev.is_empty():
		return {}
	var sd := int(p.get("mundo", 1))
	var chave := "%s|%s|%d|%d|%s|%d" % [ev["id"], p.get("pais", ""), int(p.get("vaga", 0)), sd, Person.full(p), int(p.get("spec", {}).get("idade", 25))]
	if _fichas.has(chave):
		return _fichas[chave]
	if _fichas.size() > 400:
		_fichas.clear()
	var v := _vaga(ev, sd, p)
	var f := {"jogos": [], "mundiais": [], "ouro": 0, "prata": 0, "bronze": 0, "m_ouro": 0, "m_prata": 0, "m_bronze": 0, "desde": int(v["desde"]), "time": bool(ev.get("time", false)), "prova": ev["prova"]}
	var r := RandomNumberGenerator.new()
	r.seed = hash("vida|" + chave)
	for tipo: String in ["J", "M"]:
		for e: Array in (jogos(ev) if tipo == "J" else mundiais(ev)):
			if e[0] < int(v["desde"]) or e[0] >= ANO:
				continue
			var pos := _lugar(ev, sd, v, tipo, e[0])
			# quem está longe da elite nem sempre consegue a vaga
			if pos > 20 and hash("vaga|%s|%s|%d" % [chave, tipo, e[0]]) % 100 < (62 if tipo == "J" else 45):
				continue
			f["jogos" if tipo == "J" else "mundiais"].append({"ano": e[0], "nome": e[1], "pos": pos})
			if pos <= 3:
				f[("" if tipo == "J" else "m_") + ["ouro", "prata", "bronze"][pos - 1]] += 1
	_continental(ev, sd, v, f)
	_marcas(ev, p, v, f, r)
	_vida(ev, p, v, f, r)
	f["texto"] = _texto(ev, p, f)
	f["linha"] = _linha(ev, p, f)
	_fichas[chave] = f
	return f


## Quem não está entre os nomes calculados entra na conta pelo próprio valor, atrás de quem foi melhor naquele ano.
static func _lugar(ev: Dictionary, sd: int, v: Dictionary, torneio: String, ano: int) -> int:
	var l := edicao(ev, sd, torneio, ano)
	var pior := 1.0
	for i in l.size():
		if l[i]["cod"] == v["cod"] and (l[i]["nome"] == v["nome"] or ev.get("time", false)):
			return i + 1
		pior = minf(pior, float(l[i]["valor"]))
	var meu: float = _dono(ev, sd, v, ano)[1]
	return VAGAS + 1 + int(maxf(0.0, pior - meu) * 60.0) + absi(hash("%s%d%s" % [v["cod"], ano, torneio])) % 9


static func _continental(ev: Dictionary, sd: int, v: Dictionary, f: Dictionary) -> void:
	var g := continente(v["cod"])
	f["continental"] = CONTINENTE[g][0]
	f["continentais"] = []
	for ano: int in CONTINENTE[g][1]:
		if ano < int(v["desde"]) or ano >= ANO:
			continue
		var l := edicao(ev, sd, "C", ano).filter(func(e: Dictionary) -> bool: return continente(e["cod"]) == g)
		var pos := 0
		for i in l.size():
			if l[i]["cod"] == v["cod"] and (l[i]["nome"] == v["nome"] or ev.get("time", false)):
				pos = i + 1
		if pos == 0:
			var meu: float = _dono(ev, sd, v, ano)[1]
			pos = 1 + l.filter(func(e: Dictionary) -> bool: return float(e["valor"]) > meu).size() + absi(hash("%s%d" % [v["cod"], ano])) % 4
		if pos <= 3:
			f["continentais"].append({"ano": ano, "pos": pos})


static func _marcas(ev: Dictionary, p: Dictionary, v: Dictionary, f: Dictionary, r: RandomNumberGenerator) -> void:
	f["marca"] = ""
	var fx: Variant = ev.get("p", {}).get("faixa", null)
	var un := str(ev.get("un", ""))
	if un in ["s", "m", "pontos", "kg", "pratos"] and (ev.has("rm") or fx is Array and float(fx[0]) != float(fx[1])):
		var q := Percurso.new()
		q.ev = ev
		var g := q._regua([])
		var t := RandomNumberGenerator.new()
		t.seed = hash("ano|%s|%s" % [Person.full(p), ev["id"]])
		# a melhor marca da vida nunca é pior que a do ano mostrada nas fases
		var ano := lerpf(float(g["a"]), float(g["b"]), float(p["forca"])) + t.randfn(0.0, float(g["s"]) * 0.35)
		var melhor := ano + (float(g["b"]) - float(g["a"])) * r.randf_range(0.0, 0.07)
		var auge := clampi(int(v["nasc"]) + int(v["auge"]) + r.randi_range(-1, 2), int(v["desde"]), ANO - 1)
		if auge >= ANO - 1:
			melhor = ano
		if ev.has("rm"):
			var rm := float(ev["rm"])
			melhor = maxf(melhor, rm * 1.0005) if bool(ev.get("menor", false)) or float(g["a"]) > float(g["b"]) else minf(melhor, rm * 0.9995)
			melhor = Recordes.past_limit(ev,p.pais,melhor)
		f["marca"] = (Sport.num(melhor * 25.0, 0) + " em 25" if un == "pratos" else q.texto(melhor, "")) + {"m": " m", "kg": " kg", "pontos": " pontos"}.get(un, "")
		f["marca_ano"] = auge
		if un == "kg":
			f["marca"] = "%d kg" % int(round(melhor))
		# Conserva a sequência antiga, sem atribuir recordes por sorteio.
		if int(p.get("vaga", 0)) == 0:
			r.randf()
		var record := Recordes.nacional(ev,p.pais,true)
		f["nacional"] = not record.is_empty() and not record.get("estimado",false) and int(record.get("ano",0)) == auge and is_equal_approx(float(record.v),melhor)
	# posição no ranking do mundo no fim de 2027
	f["ranking"] = _lugar(ev, _sd(p), v, "R", ANO - 1)
	var anos := ANO - int(v["desde"])
	f["nacionais"] = 0 if f["time"] else clampi(int(round(anos * ([0.62, 0.25, 0.12][mini(2, int(p.get("vaga", 0)))] as float) * r.randf_range(0.6, 1.1))), 0, 11)


static func _sd(p: Dictionary) -> int:
	return int(p.get("mundo", 1))


const LESAO := ["no tornozelo", "no joelho", "no ombro", "nas costas", "na coxa", "no punho", "no pé"]
const COMECO := {
	"atletismo": ["numa pista de terra", "nos jogos escolares", "correndo com o pai aos domingos", "num projeto do bairro"],
	"natacao": ["para tratar uma asma", "numa piscina pública", "acompanhando a irmã nos treinos", "num curso de férias"],
	"futebol": ["na rua de casa", "num campinho de terra", "na escolinha do bairro", "jogando com meninos e meninas mais velhos"],
	"skate": ["numa praça do centro", "com um skate emprestado", "numa pista construída pelos vizinhos"],
	"surfe": ["numa prancha emprestada", "com os primos, na praia perto de casa", "ajudando o tio na escola de surfe"],
	"judo": ["num projeto social", "por causa de um primo faixa-preta", "na academia do bairro"],
	"tenis": ["pegando bola para os sócios de um clube", "num paredão da praça", "com a raquete velha da mãe"],
	"ginastica": ["num ginásio municipal", "porque não parava quieto em casa", "num teste feito na escola"],
}
const LUGAR := {"atletismo": "Clube de Atletismo", "natacao": "Clube Aquático", "saltos": "Clube Aquático", "remo": "Clube de Regatas", "canoagem": "Clube de Regatas", "vela": "Iate Clube",
	"tenis": "Tênis Clube", "ginastica": "Centro de Ginástica", "ritmica": "Centro de Ginástica", "trampolim": "Centro de Ginástica", "judo": "Academia", "luta": "Academia", "boxe": "Academia de Boxe",
	"taekwondo": "Academia", "esgrima": "Sala de Armas", "skate": "Pista Municipal", "surfe": "Escola de Surfe", "futebol": "Esporte Clube", "volei": "Esporte Clube", "basquete": "Basquete Clube",
	"handebol": "Handebol Clube", "rugby": "Rugby Clube", "hipismo": "Centro Hípico", "golfe": "Clube de Golfe", "ciclismo": "Clube de Ciclismo", "escalada": "Centro de Escalada", "tiro": "Clube de Tiro",
	"arco": "Clube de Arqueiros", "peso": "Clube de Levantamento", "esqui": "Clube de Neve", "snowboard": "Clube de Neve"}


static func _vida(ev: Dictionary, p: Dictionary, v: Dictionary, f: Dictionary, r: RandomNumberGenerator) -> void:
	var esporte := str(ev.get("forte", ""))
	var pr := Person.profile(p, ev, false)
	f["cidade"] = pr["cidade"]
	f["inicio"] = clampi(int(v["desde"]) - int(v["nasc"]) - r.randi_range(6, 11), 5, 15)
	f["clube"] = "%s de %s" % [LUGAR.get(esporte, "Esporte Clube"), pr["cidade"]]
	var ts := "f" if r.randf() < 0.38 else "m"
	var tn: Array = Person.pick_name(DB.country(p["pais"]), ts, r)
	f["tecnico"] = "%s %s" % [tn[0], tn[1]]
	f["tecnico_f"] = ts == "f"
	var como: Array = COMECO.get(esporte, ["nos jogos escolares", "num projeto do bairro", "acompanhando a família", "num teste feito na escola"])
	f["como"] = como[r.randi() % como.size()]
	if str(p.get("sexo", "m")) == "f":
		f["como"] = str(f["como"]).replace("quieto", "quieta")
	# um tropeço de verdade: lesão que tirou meses, num ano sem medalha
	f["lesao"] = {}
	var ocupado := {}
	for e: Dictionary in f["jogos"] + f["mundiais"]:
		ocupado[e["ano"]] = true
	if r.randf() < 0.42 and int(v["desde"]) < ANO - 4:
		for i in 6:
			var ano := r.randi_range(int(v["desde"]) + 1, ANO - 2)
			if not ocupado.has(ano):
				f["lesao"] = {"ano": ano, "onde": LESAO[r.randi() % LESAO.size()], "meses": r.randi_range(4, 11)}
				break
	if r.randf() < 0.45:
		f["junior"] = {"ano": maxi(int(v["nasc"]) + 16, int(v["desde"]) - r.randi_range(1, 2)), "pos": 1 + r.randi() % 3}


# ------------------------------------------------------------------ por extenso

const METAL := ["ouro", "prata", "bronze"]


## "1 ouro e 2 bronzes", ou vazio.
static func soma(o: int, p: int, b: int) -> String:
	var t: Array[String] = []
	for q: Array in [[o, "ouro", "ouros"], [p, "prata", "pratas"], [b, "bronze", "bronzes"]]:
		if int(q[0]) > 0:
			t.append("%d %s" % [q[0], q[1] if int(q[0]) == 1 else q[2]])
	return lista(t)


static func lista(t: Array[String]) -> String:
	if t.size() < 2:
		return "" if t.is_empty() else t[0]
	return ", ".join(t.slice(0, -1)) + " e " + t[-1]


## "em Paris 2024", "no Rio 2016".
static func em(nome: String) -> String:
	return ("no " if nome.begins_with("Rio") else "em ") + nome


static func colocacao(pos: int) -> String:
	if pos <= 3:
		return ["ouro", "prata", "bronze"][pos - 1]
	if pos <= 8:
		return "%dº lugar" % pos
	return "semifinal" if pos <= 16 else ("segunda rodada" if pos <= 24 else "primeira rodada")


## A frase curta da transmissão: "Ouro em Paris 2024", "Vice mundial em 2027", "Recorde nacional: 9,91".
static func manchete(p: Dictionary, ev: Dictionary) -> String:
	var f := de(p, ev)
	if f.is_empty():
		return ""
	var melhor := {}
	for tipo: String in ["jogos", "mundiais"]:
		for e: Dictionary in f[tipo]:
			if int(e["pos"]) <= 3 and (melhor.is_empty() or int(e["pos"]) + (0 if tipo == "jogos" else 2) < int(melhor["nota"])):
				melhor = {"nota": int(e["pos"]) + (0 if tipo == "jogos" else 2), "txt": "%s %s" % [str(METAL[int(e["pos"]) - 1]).capitalize(), em(e["nome"])] if tipo == "jogos" else "%s no %s" % [str(METAL[int(e["pos"]) - 1]).capitalize(), e["nome"]]}
	if not melhor.is_empty():
		return melhor["txt"]
	if f.get("nacional", false) and str(f["marca"]) != "":
		return "Recorde nacional: %s" % f["marca"]
	if not (f["continentais"] as Array).is_empty():
		var c: Dictionary = f["continentais"][-1]
		return "%s no %s de %d" % [str(METAL[int(c["pos"]) - 1]).capitalize(), _camp(f), c["ano"]]
	if str(f["marca"]) != "":
		return "Melhor marca: %s" % f["marca"]
	return "Estreia nos Jogos" if (f["jogos"] as Array).is_empty() else "%dª participação nos Jogos" % ((f["jogos"] as Array).size() + 1)


static func _camp(f: Dictionary) -> String:
	return "Campeonato %s" % f["continental"] if str(f["continental"]) != "pan-americano" else "Pan-Americano"


static func _texto(ev: Dictionary, p: Dictionary, f: Dictionary) -> String:
	var fem := str(p.get("sexo", "m")) == "f"
	var o := "a" if fem else "o"
	var t := "Começou aos %d anos, %s, em %s. " % [f["inicio"], f["como"], f["cidade"]]
	t += "Treina com %s no %s. " % [f["tecnico"], f["clube"]] if not str(f["clube"]).begins_with("Acad") and not str(f["clube"]).begins_with("Pista") and not str(f["clube"]).begins_with("Sala") and not str(f["clube"]).begins_with("Escola") else "Treina com %s na %s. " % [f["tecnico"], f["clube"]]
	var jm := soma(f["ouro"], f["prata"], f["bronze"])
	var mm := soma(f["m_ouro"], f["m_prata"], f["m_bronze"])
	var onde := "Pela seleção, " if f["time"] else ""
	if jm != "" and mm != "":
		t += _cap("%ssoma %s em Jogos e %s em Mundiais. " % [onde, jm, mm])
	elif jm != "":
		var qual: Array[String] = []
		for e: Dictionary in f["jogos"]:
			if int(e["pos"]) <= 3:
				qual.append("%s %s" % [METAL[int(e["pos"]) - 1], em(e["nome"])])
		t += _cap("%sfoi %s. " % [onde, lista(qual)])
	elif mm != "":
		t += _cap("%stem %s em Mundiais e busca a primeira medalha em Jogos. " % [onde, mm])
	elif not (f["jogos"] as Array).is_empty():
		var m: Dictionary = (f["jogos"] as Array).reduce(func(a: Dictionary, b: Dictionary) -> Dictionary: return a if int(a["pos"]) <= int(b["pos"]) else b)
		t += "Nos Jogos, o melhor resultado é %s, %s. " % [("o " if int(m["pos"]) <= 8 else "a ") + colocacao(m["pos"]), em(m["nome"])]
	else:
		t += "Disputa os Jogos pela primeira vez. "
	if not (f["continentais"] as Array).is_empty():
		var c := (f["continentais"] as Array).filter(func(e: Dictionary) -> bool: return e["pos"] == 1).size()
		if c > 0:
			t += "%s %s. " % ["Campe" + ("ã" if fem else "ão"), ("%s em %d" % [f["continental"], f["continentais"].filter(func(e: Dictionary) -> bool: return e["pos"] == 1)[-1]["ano"]]) if c == 1 else "%s %d vezes" % [f["continental"], c]]
	if str(f["marca"]) != "":
		t += "Sua melhor marca é %s, de %d%s. " % [f["marca"], f["marca_ano"], ", recorde nacional" if f.get("nacional", false) else ""]
	if not (f["lesao"] as Dictionary).is_empty():
		t += "Em %d, ficou %d meses parad%s por uma lesão %s." % [f["lesao"]["ano"], f["lesao"]["meses"], o, f["lesao"]["onde"]]
	return t.strip_edges()


static func _cap(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)


## Ano a ano: [[ano, texto, metal (0 nenhum, 1 ouro, 2 prata, 3 bronze), peso (2 Jogos, 1 Mundial, 0 resto)], ...].
static func _linha(ev: Dictionary, p: Dictionary, f: Dictionary) -> Array:
	var nasc := int(p.get("no_ano", 2028)) - int(p.get("spec", {}).get("idade", 25))
	var out := [[nasc + int(f["inicio"]), "Começa a treinar em %s" % f["cidade"], 0, 0]]
	if f.has("junior"):
		var j: Dictionary = f["junior"]
		out.append([j["ano"], "%s no Mundial júnior" % _cap(METAL[int(j["pos"]) - 1]), j["pos"], 0])
	out.append([f["desde"], "Primeira convocação para a seleção adulta", 0, 0])
	for e: Dictionary in f["continentais"]:
		out.append([e["ano"], "%s no %s" % [_cap(METAL[int(e["pos"]) - 1]), _camp(f)], e["pos"], 0])
	for e: Dictionary in f["mundiais"]:
		if int(e["pos"]) <= 16:
			out.append([e["ano"], "%s no %s" % [_cap(colocacao(e["pos"])), str(e["nome"]).trim_suffix(" %d" % e["ano"])], e["pos"] if int(e["pos"]) <= 3 else 0, 1])
	for e: Dictionary in f["jogos"]:
		out.append([e["ano"], "%s nos Jogos %s" % [_cap(colocacao(e["pos"])), em(e["nome"]).replace("em ", "de ").replace("no ", "do ")], e["pos"] if int(e["pos"]) <= 3 else 0, 2])
	if str(f["marca"]) != "":
		out.append([f["marca_ano"], "Melhor marca da vida: %s%s" % [f["marca"], " (recorde nacional)" if f.get("nacional", false) else ""], 0, 0])
	if not (f["lesao"] as Dictionary).is_empty():
		out.append([f["lesao"]["ano"], "Lesão %s: %d meses fora" % [f["lesao"]["onde"], f["lesao"]["meses"]], 0, 0])
	if ANO == 2028:
		out.append([ANO, "%s nos Jogos Mundiais" % ("Estreia" if (f["jogos"] as Array).is_empty() else "%dª participação" % ((f["jogos"] as Array).size() + 1)), 0, 2])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or a[0] == b[0] and int(a[3]) < int(b[3]))
	return out


## As n linhas mais importantes, na ordem do tempo: Jogos e medalhas ficam, o miúdo sai primeiro.
static func resumo(linha: Array, n: int) -> Array:
	if linha.size() <= n:
		return linha
	var ordem := []
	for i in linha.size():
		var l: Array = linha[i]
		var peso := float(l[3]) * 2.0 + (5.0 - float(l[2]) if int(l[2]) > 0 else 0.0) + i * 0.02
		if i == 0 or i == linha.size() - 1:
			peso += 3.0
		ordem.append([peso, i])
	ordem.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var fica := ordem.slice(0, n).map(func(a: Array) -> int: return a[1])
	fica.sort()
	return fica.map(func(i: int) -> Array: return linha[i])
