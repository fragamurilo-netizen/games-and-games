class_name Figurino
extends RefCounted
## Veste os personagens: a aparência de cada papel no cartaz e no set, sempre a mesma para o mesmo papel.
## Personagem é gente inventada. Só ator inventado empresta o próprio rosto; ator real entra com aparência sorteada pelo papel.

const Identidade := preload("res://scripts/arte/identidade.gd")
const REGIAO := {"US": "america_norte", "CA": "america_norte", "AU": "norte_europa", "NZ": "norte_europa", "JP": "leste_asia", "KR": "leste_asia", "CN": "leste_asia", "HK": "leste_asia", "TW": "leste_asia", "KP": "leste_asia", "MN": "leste_asia",
	"MO": "leste_asia", "TH": "sudeste_asia", "VN": "sudeste_asia", "PH": "sudeste_asia", "MY": "sudeste_asia", "SG": "sudeste_asia", "ID": "sudeste_asia", "KH": "sudeste_asia", "LA": "sudeste_asia", "MM": "sudeste_asia", "BN": "sudeste_asia",
	"IN": "sul_asia", "PK": "sul_asia", "BD": "sul_asia", "LK": "sul_asia", "NP": "sul_asia", "BT": "sul_asia", "AF": "sul_asia", "EG": "oriente_medio", "MA": "oriente_medio", "SA": "oriente_medio", "AE": "oriente_medio", "IR": "oriente_medio",
	"IL": "oriente_medio", "TR": "oriente_medio", "IQ": "oriente_medio", "SY": "oriente_medio", "LB": "oriente_medio", "JO": "oriente_medio", "DZ": "oriente_medio", "TN": "oriente_medio", "LY": "oriente_medio", "PS": "oriente_medio", "YE": "oriente_medio",
	"KW": "oriente_medio", "QA": "oriente_medio", "AM": "oriente_medio", "AZ": "oriente_medio", "GE": "oriente_medio", "IT": "sul_europa", "ES": "sul_europa", "PT": "sul_europa", "GR": "sul_europa", "FR": "sul_europa", "RO": "sul_europa", "BG": "sul_europa",
	"RS": "sul_europa", "HR": "sul_europa", "MT": "sul_europa", "CY": "sul_europa", "AL": "sul_europa", "BA": "sul_europa", "MK": "sul_europa"}
const AFRICA := ["NG", "KE", "ZA", "GH", "SN", "ET", "TZ", "UG", "CM", "CI", "ML", "AO", "MZ", "ZW", "RW", "CD", "CG", "BF", "NE", "TD", "SD", "SS", "SO", "GA", "BJ", "TG", "ZM", "MW", "NA", "BW", "LR", "SL", "GN", "GM", "GW", "CV", "JM", "HT", "TT", "BB"]
const LATINA := ["BR", "MX", "AR", "CL", "CO", "PE", "VE", "UY", "CU", "DO", "EC", "BO", "PY", "GT", "HN", "SV", "NI", "CR", "PA", "PR"]
const ANO_EPOCA := {"antiguidade": 1900, "medieval": 1900, "colonial": 1900, "sec19": 1900, "guerra1": 1916, "entreguerras": 1932, "guerra2": 1943, "anos50": 1955, "anos70": 1974, "anos80": 1985}   ## penteados que existiam
const EPOCA := {
	"antiguidade": [["toga", "tunica", "armadura", "tunica"], ["toga", "manto"]], "medieval": [["tunica", "armadura", "manto", "rei"], ["epoca_f", "manto"]], "colonial": [["epoca_m", "tunica", "epoca_m"], ["epoca_f"]],
	"sec19": [["colete", "epoca_m", "terno_risca", "sobretudo"], ["epoca_f"]], "guerra1": [["soldado", "oficial", "sobretudo", "colete"], ["epoca_f", "medico"]], "entreguerras": [["terno_risca", "detetive", "smoking", "colete"], ["melindrosa", "gala_preto", "gala_ouro"]],
	"guerra2": [["soldado", "oficial", "sobretudo", "terno_cinza"], ["vestido", "medico", "vestido_flor"]], "anos50": [["terno_cinza", "camisa", "couro", "polo"], ["vestido", "vestido_flor", "gala_azul"]], "anos70": [["couro", "xadrez", "blazer", "camisa"], ["vestido_flor", "blazer", "camisa"]],
	"anos80": [["couro", "moletom", "blazer", "camiseta"], ["blazer", "couro", "camiseta", "gala_azul"]], "futuro": [["tatico", "couro", "espacial", "sobretudo"], ["tatico", "heroina", "couro"]], "espaco": [["espacial", "tatico", "heroi"], ["espacial", "heroina", "tatico"]],
	"fabula": [["manto", "tunica", "armadura", "rei"], ["manto", "epoca_f", "gala_prata"]]}
const HOJE := {
	"acao": [["couro", "tatico", "regata", "camiseta"], ["couro", "tatico", "regata", "heroina"]], "aventura": [["colete", "camisa", "couro", "xadrez"], ["colete", "camisa", "regata"]], "comedia": [["polo", "xadrez", "camiseta", "terno_cinza"], ["vestido_flor", "camiseta", "blazer"]],
	"drama": [["camisa", "sobretudo", "moletom", "terno"], ["camisa", "sobretudo", "vestido", "blazer"]], "romance": [["camisa", "blazer", "polo", "terno_cinza"], ["vestido", "vestido_flor", "gala"]], "suspense": [["terno", "sobretudo", "couro", "camisa"], ["blazer", "sobretudo", "gala_preto"]],
	"terror": [["moletom", "xadrez", "camisa"], ["camiseta", "vestido", "moletom"]], "ficcao": [["espacial", "tatico", "heroi", "couro"], ["espacial", "tatico", "heroina"]], "fantasia": [["manto", "armadura", "tunica"], ["manto", "epoca_f", "gala_prata"]],
	"musical": [["smoking", "smoking_branco", "terno_risca", "colete"], ["gala_ouro", "gala", "melindrosa", "gala_azul"]], "policial": [["detetive", "terno", "policial", "couro"], ["executiva", "policial", "couro", "gala_preto"]], "historico": [["epoca_m", "oficial", "sobretudo"], ["epoca_f", "vestido"]]}
const EXPR := {"acao": ["determinado", "serio", "furia"], "aventura": ["determinado", "sorriso", "charme"], "comedia": ["riso", "surpresa", "charme", "sorriso"], "drama": ["serio", "tristeza", "neutro"], "romance": ["charme", "sorriso", "neutro"], "suspense": ["serio", "determinado", "medo"],
	"terror": ["medo", "grito", "serio"], "ficcao": ["determinado", "serio", "surpresa"], "fantasia": ["determinado", "sorriso", "serio"], "musical": ["riso", "sorriso", "charme"], "policial": ["serio", "determinado", "charme"], "historico": ["serio", "determinado", "tristeza"]}
const POSE := {"acao": ["heroi", "cruzados", "sentinela"], "aventura": ["uma_mao", "heroi", "aponta"], "comedia": ["mostra", "cruzados", "aceno", "cintura"], "drama": ["parado", "queixo", "relaxado"], "romance": ["relaxado", "parado", "uma_mao"], "suspense": ["relaxado", "cruzados", "sentinela"],
	"terror": ["parado", "sentinela"], "ficcao": ["heroi", "cruzados", "parado"], "fantasia": ["heroi", "sentinela", "uma_mao"], "musical": ["danca", "vitoria", "cintura", "aceno"], "policial": ["cruzados", "relaxado", "sentinela"], "historico": ["parado", "sentinela", "uma_mao"]}


static func regiao(iso: String) -> String:
	if iso in AFRICA: return "africa"
	if iso in LATINA: return "america_latina"
	return REGIAO.get(iso, "norte_europa")


## Peças que o figurinista pode tingir, para cada papel ter a sua cor.
const TINGE := ["camiseta", "polo", "camisa", "moletom", "blazer", "colete", "regata", "gala", "vestido", "epoca_f", "epoca_m", "quimono", "hanbok", "sari", "sherwani", "tunica", "sobretudo", "executiva"]
const TECIDOS := ["8e2f35", "c26a3d", "c99a3e", "5f7a4a", "2f6b66", "35618c", "4a4a82", "7a4a78", "b98a8f", "d8cdb8", "6e5a48", "47525c"]


static func roupa(genero: String, epoca: String, fem: bool, iso: String, rng: RandomNumberGenerator, tema := "") -> String:
	var j := 1 if fem else 0
	if tema == "esporte" and rng.randf() < 0.6: return "esporte"
	if epoca in ["medieval", "colonial", "sec19", "antiguidade"]:
		match iso:
			"JP": return "quimono"
			"KR": return "hanbok" if fem else "hanbok_m"
			"IN": return "sari" if fem else "sherwani"
			"CN", "TW", "HK": return "quimono" if fem else "manto"
			"US", "MX": if epoca == "sec19" and genero in ["acao", "aventura", "drama", "policial"]: return "epoca_f" if fem else "cowboy"
			"BR": if epoca == "sec19" and genero in ["acao", "aventura"] and not fem: return "cangaceiro"
	elif iso == "IN" and genero in ["romance", "musical", "drama"] and rng.randf() < 0.6: return "sari" if fem else "sherwani"
	var l: Array = EPOCA.get(epoca, HOJE.get(genero, HOJE.drama))[j]
	var veste: String = l[rng.randi() % l.size()]
	if veste in ["heroi", "heroina", "espacial"] and genero not in ["acao", "ficcao", "fantasia", "aventura", "comedia"]: return "sobretudo" if not fem else "blazer"   # uniforme de herói não combina com drama
	return veste


## Ficha e modo de desenhar um papel. papel: {nome, sexo, idade_min, idade_max, tipo}. d: {genero, epoca, iso, tema}.
static func personagem(papel: Dictionary, d: Dictionary, semente: int, ficha := {}) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([semente, papel.get("nome", "")])
	var fem: bool = papel.get("sexo", "M") == "F"
	var g: String = d.get("genero", "drama")
	var idade := (float(papel.get("idade_min", 28)) + float(papel.get("idade_max", 40))) * 0.5
	if ficha.is_empty():
		ficha = Fisico.sortear(rng, {"fem": 1.0 if fem else 0.0, "regiao": regiao(d.get("iso", "US")), "ano": ANO_EPOCA.get(d.get("epoca", "atual"), int(d.get("ano", 2027)))})
	var vilao: bool = papel.get("tipo", "") == "antagonista"
	var veste := roupa(g, d.get("epoca", "atual"), fem, d.get("iso", "US"), rng, d.get("tema", ""))
	var cores := {}
	if veste in TINGE:
		cores.c1 = TECIDOS[rng.randi() % TECIDOS.size()] if not vilao else ["1d1c22", "3a1620", "2a2f2c"][rng.randi() % 3]
	var op := {"idade": snappedf(clampf(idade, 18, 90), 1.0), "roupa": veste, "cores": cores, "expr": "serio" if vilao else EXPR[g][rng.randi() % EXPR[g].size()], "pose": POSE[g][rng.randi() % POSE[g].size()]}
	if Mirins.papel(papel):   # criança e adolescente: roupa, rosto e pose de criança e adolescente
		op.merge({"idade": clampf(roundf(idade), Mirins.MIN, 17), "roupa": Moda.jovem(veste, fem, semente), "expr": Mirins.EXPR[rng.randi() % Mirins.EXPR.size()], "pose": Mirins.POSES[rng.randi() % Mirins.POSES.size()]}, true)
	return {"f": ficha, "op": op}


## Traje de gala para tapete vermelho e premiação.
static func gala(ficha: Dictionary, rng: RandomNumberGenerator) -> String:
	var l: Array = ["gala", "gala_preto", "gala_ouro", "gala_azul", "gala_prata"] if float(ficha.fem) > 0.5 else ["smoking", "smoking", "smoking_branco", "terno"]
	return l[rng.randi() % l.size()]


## Ficha física de qualquer pessoa: gente real com traços conhecidos ou talento inventado. Quem não tem ficha na curadoria sai por Aparencia, com `aprox` na ficha.
## Na época da foto medida usa o cabelo dela; em outras épocas, o penteado escrito na curadoria.
static func ficha(p: Dictionary, ano := 2027) -> Dictionary:
	if p.is_empty(): return {}
	if p.get("ficticio", false): return ficticia(p, ano)
	var t: Dictionary = Banco.rostos.get(String(p.id).substr(1), {})
	if t.is_empty():
		var a := Aparencia.ficha(p, ano)
		_molde(a, ano)
		return a
	var f := Fisico.nova(1.0 if p.sexo == "F" else 0.0)
	f.merge({"altura": float(p.altura), "peso": float(p.peso), "semente": hash(p.id) & 0x7fffffff, "palpebra": 0.3}, true)
	if p.sexo == "F": f.merge({"batom": 0.35, "sombra": 0.25}, true)
	f.merge(t, true)
	_enfatizar(f, t)
	Identidade.detalhes(f, true)
	var q := String(p.id).substr(1)
	var fim := int(p.morte) if int(p.morte) > 0 else 2100
	if Banco.cabelos.has(q) and ano >= mini(2004, fim - 25) and ano <= fim:
		f.linhas = Banco.cabelos[q][0]
		f.mechas = Banco.cabelos[q][1]
	else: _molde(f, ano)
	return f


## Cabelo de verdade para quem não tem o seu medido: o mesmo penteado, com o desenho dos fios de um molde. A semente escolhe o molde e o lado.
static func _molde(f: Dictionary, ano: int) -> void:
	if ano < 1965 or f.has("linhas"): return
	var l: Array = Banco.penteados["F" if float(f.fem) > 0.5 else "M"].get(f.cabelo, [])
	if l.is_empty(): return
	var h := absi(hash(["molde", f.semente]))
	var d: Array = l[h % l.size()]
	var lado := 1.0 if (h / 64) % 2 == 0 else -1.0
	f.linhas = Banco.cabelos[d[0]][0]
	f.mechas = Banco.cabelos[d[0]][1]
	f.vira = (float(d[1]) if absf(float(d[1])) > 2.0 else 3.0) * lado
	f.ergue = d[2]
	f.espelha = lado < 0.0


## Ilustração estática. Acentua as diferenças observadas em relação ao desenho-base.
## Não mexe nas medidas da base, na cor ou na idade, nem cria medidas para um campo ausente.
const PERFIL_MEDIO := [0.318, 0.562, 0.623, 0.647, 0.644, 0.633, 0.612, 0.585, 0.538, 0.461, 0.333, 0.217]
const MANDIBULA_F := [0.985, 0.97, 0.955, 0.94, 0.95, 0.97]
const ACENTOS := {"olho_tam": 0.26, "olho_abre": 0.27, "olho_giro": 0.24, "olho_dist": 0.23, "sob_arco": 0.28,
	"sob_giro": 0.21, "sob_alt": 0.26, "sob_esp": 0.20, "nariz_comp": 0.27, "nariz_larg": 0.25, "nariz_ponta": 0.23,
	"boca_alt": 0.20, "boca_larg": 0.25, "labio_sup": 0.21, "labio_inf": 0.21, "mandibula": 0.24, "queixo_larg": 0.3, "queixo_alt": 0.26, "cab_larg": 0.23}


static func _enfatizar(f: Dictionary, t: Dictionary) -> void:
	for k in ACENTOS:
		if not t.has(k): continue
		var v := float(t[k])
		f[k] = v + v * maxf(0.0, 1.0 - absf(v) / 1.5) * ACENTOS[k]
	if t.get("contorno", []).size() != PERFIL_MEDIO.size(): return
	f.contorno = t.contorno.duplicate()
	for i in PERFIL_MEDIO.size():
		var d := float(t.contorno[i]) - float(PERFIL_MEDIO[i])
		# As três curvas do maxilar recebem mais contraste que a testa.
		f.contorno[i] += clampf(d * (0.48 if i >= 7 else 0.26), -0.037, 0.037)
		# Na foto, cabelo solto e sombra engrossam a mandíbula de quem usa cabelo comprido: ela não passa do que um rosto feminino tem.
		if float(f.fem) > 0.5 and i >= 6: f.contorno[i] = minf(f.contorno[i], float(PERFIL_MEDIO[i]) * MANDIBULA_F[i - 6])


## Idade em que a pessoa aparece desenhada. Quem já morreu fica na idade em que era conhecido.
static func idade(p: Dictionary, ano: int) -> int:
	var morte := int(p.morte)
	if morte > 0 and ano >= morte: return clampi(morte - int(p.nasc), 18, 95 if p.get("ficticio", false) else 48)
	return clampi(ano - int(p.nasc), Mirins.MIN if p.get("mirim", false) or p.has("cresceu") else 18, 95)


## Cara de quem posa: cada pessoa tem a sua. Quem existe de verdade sai sempre simpático ou tranquilo, nunca fechado.
static func semblante(p: Dictionary) -> String:
	var l := ["sorriso", "neutro", "charme", "serio"] if p.get("ficticio", false) else ["sorriso", "neutro", "charme", "sorriso"]
	return l[absi(hash(p.id)) / 7 % 4]


## Roupa de quem posa para o retrato: sempre a mesma para a mesma pessoa, no gosto da época.
static func traje(p: Dictionary, ano: int) -> String:
	if p.has("roupa") and Corpo.ROUPAS.has(p.roupa.get_slice("~", 0)): return p.roupa
	var ano_foto := mini(ano, int(p.morte)) if int(p.get("morte", 0)) > 0 else ano
	if ano_foto >= 1992: return Moda.escolher(p, ano_foto)
	var l: Array
	if p.sexo == "F":
		l = ["melindrosa", "vestido", "gala_prata", "vestido_flor"] if ano < 1932 else (["vestido", "vestido_flor", "gala", "gala_prata", "blazer", "gala_azul"] if ano < 1967 else ["blazer", "vestido", "camisa", "gala_preto", "couro", "vestido_flor", "gala_azul", "blazer", "gala_ouro", "camiseta"])
	else:
		l = ["terno", "terno_risca", "smoking", "colete", "terno_cinza"] if ano < 1967 else ["camisa", "terno", "blazer", "couro", "polo", "terno_cinza", "camiseta", "smoking", "blazer", "camisa"]
	return l[absi(int(p.get("visual", hash(p.id)))) % l.size()]


## Aparência de alguém inventado pelo jogo, sempre a mesma para a mesma pessoa.
static func ficticia(p: Dictionary, ano := 2027) -> Dictionary:
	if p.has("ficha_propria"):
		var propria: Dictionary=p.ficha_propria.duplicate(true)
		Constituicao.base(propria,p)
		return propria
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p.get("visual", hash(p.id)))
	var f := Fisico.sortear(rng, {"fem": 1.0 if p.sexo == "F" else 0.0, "regiao": regiao(p.pais), "altura": float(p.altura), "peso": float(p.peso)})
	Identidade.formar(f)
	Constituicao.base(f,p)
	# O penteado é o da década em que a pessoa aparece: em 1950 ninguém posa com corte de 2020.
	var e: Dictionary = Cabelo.ESTILOS.get(f.cabelo, {"e": [0, 3000]})
	if ano < int(e.e[0]) or ano > int(e.e[1]):
		rng.seed = hash([p.id, ano / 10])
		f.cabelo = Cabelo.sortear(rng, float(f.fem), int(f.textura), ano)
	_molde(f, ano)
	return f
