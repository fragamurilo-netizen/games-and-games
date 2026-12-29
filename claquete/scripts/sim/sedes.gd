class_name Sedes
extends RefCounted
## Sede, aluguel e parcerias da produtora. A cidade e o custo de uma diária são de jogo.
## O país determina o circuito de origem. Não altera o talento de ninguém.

const REGIONAIS := "regiao-"
const CIDADES := ["la", "ny", "orleans", "vancouver", "londres", "paris", "roma", "veneza", "matera", "berlim", "viena",
	"almeria", "barcelona", "lisboa", "praga", "budapeste", "moscou", "istambul", "gize", "ouarzazate", "cabo", "dubai",
	"mumbai", "chennai", "hyderabad", "hengdian", "xangai", "hongkong", "toquio", "quioto", "seul", "busan", "bangkok",
	"sydney", "queenstown", "mexico", "havana", "cartagena", "buenosaires", "poa", "rio", "saopaulo", "salvador", "ouropreto", "lagos"]
const IDIOMAS := {"chennai": "ta", "hyderabad": "te", "lagos": "yo"}
## Média anual por US$ 1, Federal Reserve G.5A. Sem interpolação ou projeção.
## https://fred.stlouisfed.org/data/AEXBZUS e https://fred.stlouisfed.org/data/AEXKOUS
const CAMBIO := {
	"BR": ["R$", 1995, [0.9161, 1.0051, 1.0779, 1.1605, 1.8207, 1.8301, 2.3527, 2.9213, 3.0750, 2.9262,
		2.4352, 2.1738, 1.9461, 1.8326, 1.9976, 1.7600, 1.6723, 1.9535, 2.1570, 2.3512, 3.3360, 3.4839, 3.1910,
		3.6513, 3.9440, 5.1587, 5.3958, 5.1605, 4.9946, 5.3872, 5.5891]],
	"KR": ["KRW", 1981, [686.0734, 731.9442, 776.0494, 807.9294, 872.4466, 884.5968, 826.1587, 734.5231, 674.1286,
		710.6440, 736.7331, 784.6608, 805.7516, 806.9319, 772.6853, 804.9968, 953.1904, 1400.4036, 1189.8361, 1130.8975,
		1292.0149, 1250.3140, 1192.0817, 1145.2364, 1023.7492, 954.3210, 928.9717, 1098.7061, 1274.6252, 1155.7389,
		1106.9400, 1126.1621, 1094.6749, 1052.2924, 1130.9603, 1159.3422, 1129.0435, 1099.2926, 1165.8016, 1180.5554,
		1144.8911, 1291.7796, 1306.7637, 1363.4381, 1421.3963]]
}
static var _cidades := {}
static var _paises := []
static var _contagens := {}


static func cambio(iso: String, ano: int) -> float:
	if not CAMBIO.has(iso): return 0.0
	var linha: Array = CAMBIO[iso]
	var i: int = ano - linha[1]
	return float(linha[2][i]) if i >= 0 and i < linha[2].size() else 0.0


static func valor(m: Mundo, custo: float, iso: String, ano: int, local: bool) -> String:
	var taxa := cambio(iso, ano) if local else 0.0
	if taxa <= 0: return m.dinheiro(custo)
	return m.dinheiro(custo * taxa).replace("US$", CAMBIO[iso][0])


static func paises() -> Array:
	if _paises.is_empty():
		_paises = Banco.paises.keys().filter(func(i): return Banco.paises[i].has("fatia") and not Banco.paises[i].get("extinto", false))
		_paises.sort_custom(func(a, b): return Banco.simples(Banco.pais(a)) < Banco.simples(Banco.pais(b)))
	return _paises


static func cidades() -> Dictionary:
	if _cidades.is_empty():
		for id in CIDADES:
			var l := Banco.locacao(id)
			if l and l.iso in paises(): _cidades[id] = l
		for iso in paises():
			var p: Dictionary = Banco.paises[iso]
			var id: String = REGIONAIS + iso
			_cidades[id] = {"id": id, "nome": Banco.pais(iso) + " · regional", "iso": iso, "custo": 1.0, "lat": p.lat, "lon": p.lon,
				"frase": "Estimativa nacional para uma cidade fora da lista."}
	return _cidades


static func opcoes(iso: String) -> Array:
	return cidades().keys().filter(func(id): return _cidades[id].iso == iso)


static func inicial(iso: String, id := "") -> String:
	var candidatas := opcoes(iso)
	if candidatas.is_empty(): return ""
	return id if id in candidatas else candidatas[0]


static func nome(id: String) -> String:
	return cidades().get(id, {}).get("nome", "Sede regional")


static func idiomas(id: String) -> Array:
	var lingua: String = Banco.paises[cidades()[id].iso].lingua
	return [IDIOMAS[id], lingua] if IDIOMAS.has(id) and IDIOMAS[id] != lingua else [lingua]


## Pessoas já em atividade na base. Não inclui quem só chegará ao mercado mais tarde.
static func _acessiveis(iso: String, ano: int) -> int:
	if not _contagens.has(ano):
		var c := {}
		for i in Banco.G.size():
			var r: Array = Banco.G[i]
			if ano - Banco.g_nasc[i] < 18 or int(r[15]) > ano or (Banco.g_morte[i] > 0 and ano >= Banco.g_morte[i]): continue
			c[r[7]] = c.get(r[7], 0) + 1
		_contagens[ano] = c
	return _contagens[ano].get(iso, 0)


static func aluguel(id: String, ano: float) -> float:
	var l: Dictionary = cidades()[id]
	return Banco.indice(ano) * (0.08 + 0.92 * Banco.custo_pais(l.iso)) * 0.0035 * l.custo


static func rodagem(m: Mundo) -> float:
	var custo := Banco.custo_pais(m.estudio.pais)
	if not m.estudio.get("cidade", ""): return custo
	return custo * float(cidades().get(m.estudio.cidade, {}).get("custo", 1.0))


static func ficha(id: String, ano: int) -> Dictionary:
	var l: Dictionary = cidades()[id]
	var iso: String = l.iso
	var p: Dictionary = Banco.paises[iso]
	var fomento: Dictionary = p.get("fomento", {})
	var alcance: float = Banco.fatias(ano).get(iso, 0.0)
	var prof := _acessiveis(iso, ano)
	var fontes := ["Capital próprio", "crédito", "coprodução"]
	if fomento and ano >= int(fomento.desde): fontes.append("fomento de até %d%%" % roundi(fomento.parte * 115))
	var circuitos := []
	for r in Banco.mercado.estreias.values():
		if ano >= int(r.desde) and ano <= int(r.ate): circuitos.append(r.nome)
	var janelas := []
	for r in Banco.mercado.janelas:
		if ano >= int(r.desde) and ano <= int(r.ate): janelas.append(r.nome)
	var indice := Banco.indice(ano)
	var escala := clampi(roundi(8 * log(1 + prof) + 7 * log(1 + alcance * 500)), 1, 99)
	return {"iso": iso, "nome": l.nome, "cidade": id, "aluguel": aluguel(id, ano), "profissionais": prof, "infra": escala,
		"folha": indice * (0.25 + 0.75 * Banco.custo_pais(iso)) * 0.0025 * sqrt(l.custo),
		"diaria": indice * 0.04 * Banco.custo_pais(iso) * l.custo, "linguas": idiomas(id), "fatia": alcance,
		"fontes": ", ".join(fontes), "circuitos": ", ".join(circuitos), "janelas": ", ".join(janelas)}


static func presente(m: Mundo, iso: String) -> bool:
	if iso == m.estudio.pais or iso in m.estudio.get("parceiros", []): return true
	for id in m.estudio.get("filiais", []):
		if cidades()[id].iso == iso: return true
	return false


static func coprodutores(m: Mundo) -> Array:
	var isos: Array = m.estudio.get("parceiros", []).duplicate()
	for id in m.estudio.get("filiais", []):
		var iso: String = cidades()[id].iso
		if iso not in isos: isos.append(iso)
	var ofertas := []
	if m.fundador.get("contato", "") == "Exibidores":
		ofertas.append({"nome": "Circuito independente", "iso": m.estudio.pais, "parte": 0.20, "fica": 0.21,
			"txt": "Seus contatos nas salas oferecem 20% do orçamento por 21% da receita."})
	for iso in isos:
		if iso != m.estudio.pais:
			ofertas.append({"nome": "Parceria · " + Banco.pais(iso), "iso": iso, "parte": 0.20, "fica": 0.21,
				"txt": "A rede local banca 20% em troca de 21% da receita e ajuda a distribuir."})
	return ofertas


static func custo_rede(m: Mundo, id: String, tipo: String) -> float:
	if not cidades().has(id): return INF
	var semanas: float = {"sede": 9.0, "filial": 5.0, "parceria": 3.0, "fechar": 1.0}.get(tipo, INF)
	return aluguel(id, m.ano_f()) * semanas


static func instalar(m: Mundo, id: String, tipo: String) -> String:
	if not m.fundador or not cidades().has(id): return "Escolha uma cidade."
	if m.fundador.votos <= 50: return "O conselho bloqueou a expansão. Recupere a maioria dos votos."
	var e := m.estudio
	var alvo: Dictionary = cidades()[id]
	var custo := custo_rede(m, id, tipo)
	if custo > float(e.caixa) - m.comprometido(): return "O caixa livre não cobre a operação."
	var texto := ""
	match tipo:
		"sede":
			if id == e.cidade: return "A sede já está aqui."
			if m.filmes.values().any(func(f): return f.fase in Producao.FASES + ["pronto", "cartaz"]):
				return "Conclua os filmes em produção e em circulação antes de trocar a sede."
			if e.pais != alvo.iso and e.pais not in e.parceiros: e.parceiros.append(e.pais)
			e.filiais.erase(id)
			e.parceiros.erase(alvo.iso)
			e.pais = alvo.iso
			e.marca.pais = alvo.iso
			e.cidade = id
			e.alugado = true
			m.fundador.cidade = id
			texto = "Nova sede em " + alvo.nome
		"filial":
			if id == e.cidade or id in e.filiais: return "Já existe uma unidade nessa cidade."
			e.filiais.append(id)
			texto = "Filial aberta em " + alvo.nome
		"parceria":
			if presente(m, alvo.iso): return "Já existe representação no país."
			e.parceiros.append(alvo.iso)
			texto = "Parceria de distribuição " + Banco.no_pais(alvo.iso)
		"fechar":
			if id not in e.filiais: return "Essa filial já fechou."
			e.filiais.erase(id)
			texto = "Encerramento da filial em " + alvo.nome
		_: return "Operação inválida."
	if tipo in ["sede", "filial"]: Dados.expansao(m, texto, custo)
	m.pagar(custo)
	Fundador.registrar(m, texto, 0.0, -custo)
	return ""
