extends RefCounted
## Parâmetros de geração do elenco fictício adulto. São tendências de seleção e
## treino, não requisitos para competir. A ficha do editor tem prioridade.

# Centro da distribuição (M, F) e desvio (M, F), em centímetros.
const HEIGHTS := {
	"atletismo": Vector4(181, 169, 5.8, 5.8),
	"barreiras": Vector4(188, 172, 5.3, 5.3),
	"saltos_pista": Vector4(184, 172, 5.4, 5.3),
	"altura": Vector4(194, 182, 4.9, 5.2),
	"arremesso": Vector4(193, 180, 5.9, 5.7),
	"dardo": Vector4(188, 176, 5.3, 5.5),
	"meio_fundo": Vector4(181, 169, 5.4, 5.0),
	"maratona": Vector4(172, 162, 5.1, 4.8),
	"natacao": Vector4(191, 177, 5.5, 5.4),
	"aguas": Vector4(184, 171, 5.3, 5.0),
	"remo": Vector4(193, 181, 5.7, 5.4),
	"canoagem": Vector4(185, 173, 5.5, 5.3),
	"slalom": Vector4(179, 168, 5.2, 5.0),
	"ciclismo": Vector4(178, 166, 5.9, 5.1),
	"keirin": Vector4(180, 168, 5.3, 5.1),
	"triatlo": Vector4(180, 168, 5.6, 5.2),
	"arco": Vector4(179, 167, 6.4, 5.9),
	"tiro": Vector4(179, 166, 6.7, 6.0),
	"golfe": Vector4(181, 168, 5.7, 5.5),
	"peso": Vector4(173, 162, 7.4, 6.4),
	"saltos": Vector4(172, 161, 5.1, 4.8),
	"trampolim": Vector4(171, 160, 5.1, 4.8),
	"ginastica": Vector4(167, 157, 4.6, 4.2),
	"ritmica": Vector4(176, 169, 5.1, 4.7),
	"artistico": Vector4(181, 171, 5.4, 4.9),
	"boxe": Vector4(179, 168, 7.3, 6.7),
	"taekwondo": Vector4(184, 173, 6.8, 6.3),
	"esgrima": Vector4(185, 172, 6.2, 5.7),
	"judo": Vector4(178, 167, 7.5, 6.5),
	"luta": Vector4(175, 164, 7.1, 6.2),
	"tenis": Vector4(186, 174, 6.2, 5.9),
	"mesa": Vector4(176, 165, 5.8, 5.5),
	"badminton": Vector4(180, 168, 5.9, 5.4),
	"squash": Vector4(178, 167, 5.4, 5.2),
	"volei": Vector4(198, 186, 7.4, 7.0),
	"volei_praia": Vector4(194, 181, 6.4, 6.1),
	"futebol": Vector4(181, 168, 6.2, 5.9),
	"handebol": Vector4(191, 177, 6.1, 5.9),
	"hoquei": Vector4(179, 167, 5.7, 5.5),
	"polo": Vector4(192, 178, 5.7, 5.5),
	"lacrosse": Vector4(183, 169, 5.7, 5.2),
	"basquete": Vector4(200, 186, 7.7, 7.4),
	"basquete3": Vector4(195, 182, 5.9, 6.2),
	"rugby": Vector4(185, 170, 6.4, 5.5),
	"flag": Vector4(182, 169, 6.2, 5.9),
	"surfe": Vector4(177, 165, 5.4, 5.1),
	"skate": Vector4(174, 162, 5.8, 5.0),
	"bmx": Vector4(176, 165, 5.6, 5.2),
	"escalada": Vector4(175, 163, 5.3, 5.0),
	"vela": Vector4(182, 169, 6.1, 5.8),
	"beisebol": Vector4(187, 173, 5.9, 5.7),
	"softbol": Vector4(182, 171, 5.9, 5.8),
	"cricket": Vector4(183, 168, 6.4, 5.6),
	"hipismo": Vector4(178, 166, 6.0, 5.8),
	"pentatlo": Vector4(182, 170, 5.9, 5.5),
	"esqui": Vector4(178.8, 167.7, 5.1, 5.2),
	"snowboard": Vector4(179.8, 168.8, 6.3, 6.6),
}


## Quanto cada função foge da média do time, em centímetros (elencos masculinos de seleção; o feminino usa 80% disso).
const POSTOS := {
	"futebol": {"goleiro": 8.5, "defensor": 5.0, "lateral": -2.0, "meio": -2.0, "atacante": 1.0},
	"futsal": {"goleiro": 3.5, "defensor": -1.0, "meio": -4.0},
	"areia": {"goleiro": 4.0, "defensor": 1.0, "meio": -2.0},
	"handebol": {"goleiro": 2.0, "ala": -7.0, "meio": 2.5, "pivo": 4.0},
	"basquete": {"armador": -9.0, "ala": 1.0, "pivo": 9.0},
	"3x3": {"ala": -1.0, "pivo": 5.0},
	"volei": {"armador": -4.0, "pivo": 5.0, "ala": 1.0, "libero": -11.0},
	"polo": {"goleiro": 3.0, "ala": -3.0, "defensor": 2.0, "atacante": 1.0},
}


static func posto(mod: String, funcao: String, female: bool) -> float:
	return float((POSTOS.get(mod, {}) as Dictionary).get(funcao, 0.0)) * (0.8 if female else 1.0) * 0.01


static func discipline(sport: String, event_id: String) -> String:
	match event_id:
		"110mb", "100mb_f", "400mb", "400mb_f": return "barreiras"
		"distancia", "distancia_f", "triplo", "triplo_m", "vara", "vara_f": return "saltos_pista"
		"altura", "altura_m": return "altura"
		"peso_arr", "peso_arr_f", "disco", "disco_m", "martelo", "martelo_f": return "arremesso"
		"dardo", "dardo_f": return "dardo"
		"800m", "800m_m", "1500m", "1500m_f", "3000obs", "3000obs_f": return "meio_fundo"
		"maratona", "maratona_f", "5000m", "5000m_f", "10000m", "10000m_f", "marcha", "marcha_f": return "maratona"
		"aguas", "aguas_m": return "aguas"
		"keirin", "keirin_m": return "keirin"
		"b3_m", "b3_f": return "basquete3"
	if event_id.begins_with("slalom_"):
		return "slalom"
	return sport


## Mantém os dois sorteios de altura e os converte em um só desvio padrão.
## Na borda, a distribuição afunila antes do limite do editor, sem acumular
## um grupo de atletas com exatamente 1,50 m ou 2,10 m.
static func stature(key: String, female: bool, sample: float, base: Array) -> float:
	var h: Vector4 = HEIGHTS.get(key, Vector4.ZERO)
	if h == Vector4.ZERO:
		return clampf(sample, 1.50, 2.10)
	var z := (sample - float(base[0])) / Vector2(float(base[1]), 0.05).length()
	if absf(z) > 2.0:
		z = signf(z) * (2.0 + 0.65 * tanh((absf(z) - 2.0) / 0.65))
	var mean := h.y if female else h.x
	var offset := z * (h.w if female else h.z)
	var room := 210.0 - mean if offset > 0.0 else mean - 150.0
	if absf(offset) > 0.6 * room:
		offset = signf(offset) * room * (0.6 + 0.4 * tanh((absf(offset) / room - 0.6) / 0.4))
	return (mean + offset) * 0.01


## Ajustes sobre o tipo básico. O primeiro par altera os alvos de músculo
## e massa do modelo. O segundo redistribui o treino entre tronco e pernas.
static func training(key: String) -> Vector4:
	match key:
		"altura": return Vector4(0.19, 0.035, 0.30, 0.42)
		"meio_fundo": return Vector4(0.10, 0.025, 0.10, 0.24)
		"aguas": return Vector4(-0.10, -0.04, -0.18, -0.15)
		"arremesso": return Vector4(0.0, 0.0, 0.10, 0.12)
		"dardo": return Vector4(-0.10, -0.43, 0.08, -0.18)
		"peso": return Vector4(0.025, -0.19, 0.16, 0.27)
		"rugby": return Vector4(-0.025, -0.32, -0.04, 0.15)
		"beisebol", "softbol": return Vector4(-0.17, -0.33, -0.20, -0.18)
		"keirin": return Vector4(0.045, 0.06, -0.10, 0.08)
		"ciclismo": return Vector4(0.065, 0.035, -0.08, 0.14)
		"handebol", "polo": return Vector4(0.08, 0.10, 0.04, 0.23)
		"basquete", "basquete3": return Vector4(0.025, 0.01, 0.02, 0.19)
		"volei", "volei_praia": return Vector4(0.0, -0.02, 0.0, 0.22)
		"flag", "lacrosse": return Vector4(0.09, 0.005, 0.17, 0.32)
		"ritmica": return Vector4(-0.16, -0.09, 0.0, 0.0)
		"artistico": return Vector4(-0.04, -0.02, 0.19, 0.16)
		"taekwondo": return Vector4(-0.12, -0.12, -0.27, 0.05)
		"boxe": return Vector4(-0.06, -0.10, -0.08, -0.21)
		"judo", "luta": return Vector4(0.01, 0.11, 0.03, 0.08)
		"escalada": return Vector4(0.045, -0.03, 0.08, -0.05)
		"tenis", "badminton", "squash", "esgrima": return Vector4(0.035, 0.025, 0.04, 0.26)
	return Vector4.ZERO


## Distribuição de volume por grupo muscular, como fração da seção de
## repouso. Ordem: extensores de quadril, quadríceps, panturrilha e
## antebraço. A chave de prova distingue treinos dentro do mesmo esporte.
static func muscle_load(key: String) -> Vector4:
	match key:
		"atletismo", "barreiras": return Vector4(0.021, 0.012, 0.026, 0.0)
		"saltos_pista", "altura": return Vector4(0.014, 0.007, 0.024, 0.0)
		"meio_fundo", "triatlo": return Vector4(0.003, -0.006, 0.013, 0.0)
		"maratona": return Vector4(-0.017, -0.019, -0.015, -0.014)
		"peso": return Vector4(0.018, 0.024, 0.008, 0.026)
		"arremesso", "dardo": return Vector4(0.013, 0.010, 0.004, 0.025)
		"keirin", "bmx": return Vector4(0.015, 0.029, 0.020, 0.008)
		"ciclismo": return Vector4(0.001, 0.025, 0.016, -0.009)
		"volei_praia": return Vector4(0.019, 0.018, 0.030, 0.002)
		"volei", "basquete", "basquete3": return Vector4(0.006, 0.011, 0.022, 0.003)
		"futebol", "hoquei", "skate": return Vector4(0.011, 0.017, 0.022, -0.009)
		"esqui": return Vector4(0.012, 0.026, 0.010, 0.004)
		"snowboard": return Vector4(0.011, 0.017, 0.008, 0.0)
		"taekwondo", "esgrima": return Vector4(0.005, 0.017, 0.016, 0.006)
		"judo", "luta", "rugby": return Vector4(0.013, 0.012, 0.008, 0.034)
		"boxe", "handebol", "beisebol", "softbol", "cricket": return Vector4(0.002, 0.001, 0.010, 0.025)
		"ginastica", "saltos", "trampolim": return Vector4(0.005, 0.012, 0.019, 0.016)
		"natacao", "aguas", "polo": return Vector4(0.0, -0.006, -0.012, 0.014)
		"remo": return Vector4(0.009, 0.018, -0.005, 0.032)
		"canoagem", "slalom", "vela", "surfe": return Vector4(0.0, 0.001, 0.004, 0.032)
		"escalada": return Vector4(-0.004, -0.004, 0.005, 0.060)
		"tenis", "mesa", "squash", "badminton": return Vector4(0.003, 0.004, 0.012, 0.032)
	return Vector4.ZERO


## Contorno dos tecidos moles, em frações do raio local da malha.
## O alcance, o comprimento dos ossos, o peso e os atributos de jogo
## continuam definidos pelos parâmetros anteriores da ficha.
## Ordem dos alvos: braço, dorso, cadeia posterior da coxa e panturrilha.
## Amostras de referência e limites em docs/medidas-atletas.md.
static func _sections(key: String) -> Vector4:
	match key:
		"natacao", "polo": return Vector4(0.041, 0.060, -0.016, -0.018)
		"remo", "canoagem", "slalom": return Vector4(0.046, 0.064, 0.003, -0.011)
		"aguas", "surfe", "artistico": return Vector4(0.018, 0.038, -0.012, -0.014)
		"ginastica", "trampolim", "escalada": return Vector4(0.054, 0.048, -0.007, -0.009)
		"saltos": return Vector4(0.017, 0.022, 0.013, 0.008)
		"vela", "arco": return Vector4(0.017, 0.039, 0.0, -0.006)
		"tiro", "golfe": return Vector4(0.006, 0.012, 0.0, 0.0)
		"hipismo": return Vector4(-0.007, 0.008, 0.012, 0.013)
		"pentatlo": return Vector4(-0.006, 0.018, 0.009, 0.004)
		"flag", "lacrosse": return Vector4(0.019, 0.013, 0.028, 0.009)
		"judo", "luta", "rugby", "peso": return Vector4(0.056, 0.039, 0.045, 0.026)
		"arremesso", "dardo": return Vector4(0.042, 0.034, 0.019, 0.006)
		"boxe": return Vector4(0.033, 0.027, -0.029, -0.013)
		"taekwondo", "esgrima": return Vector4(-0.017, -0.013, 0.032, 0.014)
		"atletismo", "barreiras": return Vector4(0.017, 0.017, 0.055, 0.012)
		"altura", "saltos_pista": return Vector4(-0.014, 0.0, 0.028, 0.017)
		"maratona": return Vector4(-0.051, -0.034, -0.046, -0.042)
		"triatlo", "meio_fundo", "ritmica": return Vector4(-0.033, -0.012, -0.026, -0.022)
		"basquete", "basquete3": return Vector4(0.009, 0.018, -0.004, -0.012)
		"volei", "volei_praia": return Vector4(-0.008, 0.012, 0.028, 0.021)
		"handebol", "beisebol", "softbol", "cricket": return Vector4(0.033, 0.018, 0.013, 0.009)
		"futebol", "hoquei": return Vector4(-0.024, -0.009, 0.040, 0.036)
		"keirin", "bmx": return Vector4(0.012, 0.015, 0.050, 0.025)
		"ciclismo": return Vector4(-0.034, -0.018, 0.032, 0.024)
		"skate": return Vector4(-0.021, -0.013, 0.018, 0.027)
		"esqui": return Vector4(0.003, 0.018, 0.048, 0.019)
		"snowboard": return Vector4(-0.022, -0.008, 0.022, 0.016)
		"tenis", "badminton", "squash", "mesa": return Vector4(0.007, 0.007, 0.013, 0.023)
	return Vector4.ZERO


## Combina a tendência da prova com a estrutura e a distribuição de carga
## que a pessoa já recebeu. Não consome o sorteio de atributos ou do rosto.
static func contours(key: String, power: float, balance: float, taper: float, outline: float, drive: float) -> Dictionary:
	var sections := _sections(key)
	var upper := 0.018 * power + 0.023 * balance
	var lower := 0.014 * power - 0.021 * balance
	return {
		"braco": clampf(sections.x + upper - 0.017 * outline, -0.083, 0.093),
		"deltoide": clampf(0.57 * sections.x + 0.51 * sections.y + 0.019 * taper + 0.59 * upper, -0.062, 0.089),
		"dorso": clampf(sections.y + 0.019 * taper + 0.38 * upper, -0.051, 0.080),
		"posterior_coxa": clampf(sections.z + lower + 0.032 * drive, -0.077, 0.088),
		"soleo": clampf(sections.w + 0.016 * drive + 0.57 * lower - 0.010 * outline, -0.071, 0.072),
		"pico_panturrilha": clampf(0.32 + 0.047 * outline - 0.028 * drive, 0.235, 0.425),
	}


## Corpos de partida do editor. Valem para os dois sexos: o molde de cada sexo já traz as proporções. Só mudam o corpo;
## altura, rosto e roupa ficam. Ordem: músculo, gordura, definição, balanço; depois os genes e o porte.
const CORPOS := {
	"remador": ["Tronco de remador", 0.86, 0.21, 0.33, 0.10, {"ombros":0.54, "pescoco":0.15, "m_bracos":0.42, "m_peito":0.24}, {"torax":0.074, "antebraco":0.11, "coxa":0.05}, {"dorso":0.073, "braco":0.059, "deltoide":0.063}],
	"escalada": ["Leve de escalada", 0.56, 0.10, 0.49, -0.42, {"cintura":-0.43, "quadril":-0.23, "m_bracos":0.23}, {"abdome":-0.03, "torax":0.018, "antebraco":0.137, "coxa":-0.043}, {"deltoide":0.035, "dorso":0.052, "soleo":-0.026}],
	"pista": ["Ciclista de pista", 0.87, 0.17, 0.33, -0.08, {"ombros":-0.12, "cintura":-0.25, "gluteo":0.42, "m_bracos":-0.18}, {"coxa":0.12, "quadriceps":0.102, "panturrilha":0.11}, {"posterior_coxa":0.068, "soleo":0.056, "pico_panturrilha":0.29}],
	"marcha": ["Marcha atlética", 0.45, 0.16, 0.16, -0.25, {"cintura":-0.18, "m_peito":-0.21, "m_bracos":-0.32, "quadril":0.11}, {"torax":-0.027, "coxa":0.011, "extensores":0.027, "panturrilha":0.079}, {"braco":-0.031, "soleo":0.065, "pico_panturrilha":0.4}],
	"arremesso": ["Arremessador", 0.98, 0.64, -0.28, 0.41, {"ombros":0.76, "cintura":0.52, "quadril":0.19, "m_peito":0.48, "m_bracos":0.79, "pescoco":-0.34}, {"torax":0.085, "abdome":0.058, "antebraco":0.108, "coxa":0.084}, {"deltoide":0.073, "dorso":0.066, "braco":0.072}],
	"esqui": ["Esqui alpino", 0.84, 0.32, 0.19, 0.14, {"quadril":0.36, "gluteo":0.54, "m_peito":0.20, "cintura":0.06}, {"coxa":0.116, "quadriceps":0.092, "extensores":0.098, "torax":0.023}, {"posterior_coxa":0.080, "pico_panturrilha":0.27}],
	"saltador": ["Salto vertical", 0.63, 0.11, 0.37, -0.36, {"ombros":-0.16, "cintura":-0.24, "gluteo":0.21, "pescoco":0.4}, {"torax":-0.03, "quadriceps":0.046, "panturrilha":0.047}, {"deltoide":-0.03, "posterior_coxa":0.04, "pico_panturrilha":0.247}],
	"combate": ["Tronco de luta", 0.92, 0.26, 0.28, 0.12, {"ombros":0.45, "cintura":0.19, "pescoco":-0.45, "m_bracos":0.57, "m_peito":0.42}, {"torax":0.074, "abdome":0.039, "antebraco":0.089, "coxa":0.039}, {"braco":0.062, "dorso":0.072, "deltoide":0.079}],
	"equilibrado": ["Equilibrado", 0.66, 0.22, 0.10, 0.0, {}, {}],
	"seco": ["Leve e definido", 0.62, 0.09, 0.45, -0.4, {"cintura": -0.30, "m_bracos": 0.05, "ombros": 0.05}, {}],
	"fundo": ["Fundista", 0.40, 0.08, 0.30, -0.5, {"ombros": -0.30, "cintura": -0.25, "quadril": -0.30, "gluteo": -0.08, "m_bracos": -0.25}, {"coxa": -0.03, "panturrilha": -0.01}],
	"velocidade": ["Explosivo", 0.90, 0.12, 0.25, -0.2, {"ombros": 0.30, "cintura": -0.35, "gluteo": 0.46, "m_bracos": 0.35, "m_peito": 0.20}, {"coxa": 0.05, "quadriceps": 0.045, "extensores": 0.065, "panturrilha": 0.03}],
	"nadador": ["Ombros largos", 0.76, 0.16, 0.25, -0.1, {"ombros": 0.72, "cintura": -0.35, "quadril": -0.25, "m_bracos": 0.25, "m_peito": 0.25}, {"torax": 0.045, "coxa": -0.01}],
	"pernas": ["Pernas e glúteos fortes", 0.82, 0.22, 0.35, 0.15, {"cintura": -0.35, "quadril": 0.25, "gluteo": 0.62}, {"coxa": 0.085, "quadriceps": 0.07, "extensores": 0.08, "panturrilha": 0.03}],
	"compacto": ["Compacto e forte", 0.95, 0.13, 0.50, -0.3, {"ombros": 0.45, "cintura": -0.20, "gluteo": 0.25, "m_bracos": 0.65, "m_peito": 0.45, "pescoco": -0.25}, {"torax": 0.03, "coxa": 0.03, "antebraco": 0.05}],
	"longo": ["Alto e longilíneo", 0.58, 0.16, 0.25, 0.0, {"ombros": 0.10, "cintura": -0.20, "quadril": -0.15, "pescoco": 0.25}, {"coxa": -0.01}],
	"potente": ["Forte e pesado", 0.94, 0.52, -0.20, 0.35, {"ombros": 0.45, "cintura": 0.35, "gluteo": 0.30, "m_bracos": 0.55, "m_peito": 0.35}, {"torax": 0.06, "abdome": 0.05, "coxa": 0.07, "antebraco": 0.05}],
	"robusto": ["Robusto", 0.78, 0.80, -0.55, 0.75, {"ombros": 0.25, "cintura": 0.60, "quadril": 0.40, "gluteo": 0.35, "m_bracos": 0.30}, {"torax": 0.07, "abdome": 0.09, "coxa": 0.09}],
}


## Põe o corpo de partida na ficha, sem tocar em altura, rosto, cabelo ou roupa.
static func corpo_modelo(spec: Dictionary, id: String) -> void:
	var c: Array = CORPOS[id]
	spec["musculo"] = c[1]
	spec["gordura"] = c[2]
	spec["definicao"] = c[3]
	spec["balanco"] = c[4]
	for g: String in ["ombros", "cintura", "quadril", "gluteo", "m_bracos", "m_peito", "pescoco"]:
		spec["genes"][g] = float((c[5] as Dictionary).get(g, 0.0))
	for g: String in ["torax", "abdome", "coxa", "quadriceps", "extensores", "panturrilha", "antebraco"]:
		spec["porte"][g] = float((c[6] as Dictionary).get(g, 0.0))
	# O contorno do modelo substitui a escolha anterior por inteiro.
	var sections := {"braco":0.0, "deltoide":0.0, "dorso":0.0, "posterior_coxa":0.0, "soleo":0.0, "pico_panturrilha":0.32}
	if c.size() > 7:
		sections.merge(c[7], true)
	spec["porte"]["contornos"] = sections
	# O corpo escolhido no editor também muda a distribuição do relevo.
	var pattern := str({"remador":"remo", "pista":"keirin", "marcha":"meio_fundo", "saltador":"altura",
		"combate":"luta", "fundo":"maratona", "velocidade":"atletismo"}.get(id, id))
	spec.porte.relevo = _regions(spec, pattern)
	spec["corpo_modelo"] = id


const WEIGHT_CLASSES := {
	"peso_m":94, "peso_f":69, "peso65_m":65, "peso110_m":135, "peso53_f":53, "peso86_f":108, "boxe_m":80, "boxe_f":60, "tkd_m":68,
	"tkd":57, "judo_m":90, "judo_f":57, "luta":86, "luta_f":62,
}


## Ajusta apenas o elenco gerado. Atletas editados mantêm suas medidas.
## Divide a diferença entre estatura e volume, preservando fibras e proporções
## individuais. A massa da ficha continua sendo calculada a partir do corpo.
static func weigh_in(spec: Dictionary, event_id: String, seed_id: int) -> void:
	# O limite vem da prova (p.kg); "mais" marca a categoria sem teto. A tabela atende as que não têm o número.
	var limit: Dictionary = Roster.event(event_id).get("p", {})
	if not limit.has("kg") and not WEIGHT_CLASSES.has(event_id):
		return
	var female: bool = spec.sexo == "f"
	var cap := float(limit.get("kg", WEIGHT_CLASSES.get(event_id, 0)))
	var fitness_draw := float(posmod(seed_id,997)) / 997.0
	var target := cap * (1.0 - 0.052 * fitness_draw * fitness_draw)
	if limit.get("mais", false):
		target = cap * (1.05 + 0.20 * fitness_draw)
		cap *= 1.4
	var h := float(spec.altura)
	var index := _mass_index(spec,female)
	var adjust_h := lerpf(h,sqrt(target/index),0.28)
	var diff := target / (adjust_h*adjust_h) - index
	spec.gordura = clampf(float(spec.gordura) + 0.045*diff,0.07,0.82)
	spec.musculo = clampf(float(spec.musculo) + 0.043*diff,0.38,1.0)
	index = _mass_index(spec,female)
	var cm := roundf(100.0 * sqrt(target / index))
	var top := floorf(100.0 * sqrt((cap+0.49) / index))
	spec.altura = clampf(cm,150.0,minf(top,210.0)) * 0.01
	# nas categorias mais leves quem já está na menor estatura chega ao peso pela massa: menos volume e tronco mais estreito
	var porte: Dictionary = spec.get("porte", {})
	for k in 24:
		if weight_kg(spec,female) <= cap:
			break
		spec.musculo = maxf(float(spec.musculo) - 0.02, 0.22)
		spec.gordura = maxf(float(spec.gordura) - 0.01, 0.04)
		for parte: String in ["torax", "abdome", "coxa", "extensores"]:
			if porte.get(parte) is float and float(porte[parte]) > 0.0:
				porte[parte] = float(porte[parte]) * 0.88


## Estimativa para a ficha, recalculada também depois de editar o atleta.
static func weight_kg(spec: Dictionary, female: bool) -> int:
	var h := float(spec.get("altura", 1.75))
	return roundi(_mass_index(spec,female) * h * h)


## O parâmetro de gordura é um alvo de volume do modelo, não uma porcentagem.
static func _mass_index(spec: Dictionary, female: bool) -> float:
	var build: Dictionary = spec.get("porte", {})
	var genes: Dictionary = spec.get("genes", {})
	var lean := 8.0 * (float(spec.get("musculo", 0.60)) - 0.50)
	var bulk := 10.8 * (float(spec.get("gordura", 0.25)) - 0.25)
	var frame := 3.8 * float(build.get("torax", 0.0)) + 3.4 * float(build.get("abdome", 0.0))
	frame += 0.52 * float(genes.get("quadril", 0.0)) + 0.55 * float(genes.get("cintura", 0.0))
	var legs := 5.4 * float(build.get("coxa", 0.0)) + 3.5 * float(build.get("extensores", 0.0))
	legs += 2.7 * float(build.get("quadriceps", 0.0)) + 0.38 * float(genes.get("gluteo", 0.0))
	var index := (19.2 if female else 20.8) + lean + bulk + frame + legs
	return clampf(index,18.5,36.0)


## Multiplicadores relativos de jogo, sem alterar a técnica nem os sorteios
## do atleta. A mesma massa que estabiliza o contato custa nas mudanças
## de direção. Compensa os seis canais e limita cada um a ±4%.
static func fitness(spec: Dictionary) -> Dictionary:
	var h := float(spec.get("altura", 1.77))
	var frame: Dictionary = spec.get("porte", {})
	var size := (h - 1.77) / 0.21
	var arm := (float(frame.get("envergadura", 1.01)) - 1.01) / 0.06
	var leg := float(frame.get("pernas", 0.0)) / 0.018
	var lean := (float(spec.get("musculo", 0.68)) - 0.68) / 0.30
	var bulk := (float(spec.get("gordura", 0.30)) - 0.30) / 0.42
	var drive := (float(frame.get("quadriceps", 0.0)) + float(frame.get("extensores", 0.0))) / 0.15
	var core := (float(frame.get("abdome", 0.0)) + float(frame.get("torax", 0.0))) / 0.16
	var inertia := 0.38 * size + 0.23 * lean + 0.34 * bulk + 0.14 * core
	var factors := {
		"acceleration": 0.51 * drive + 0.45 * lean - 0.63 * inertia,
		"power": 0.54 * lean + 0.39 * drive + 0.24 * core + 0.15 * size,
		"agility": -0.61 * inertia - 0.32 * size - 0.24 * leg,
		"reach": 0.84 * size + 0.44 * arm,
		"endurance": -0.72 * inertia - 0.20 * drive + 0.13 * leg,
		"balance": 0.55 * core + 0.38 * inertia - 0.42 * size - 0.25 * leg,
	}
	var mean := 0.0
	for x: float in factors.values():
		mean += x / factors.size()
	var peak := 1.0
	for x: float in factors.values():
		peak = maxf(peak, absf(x - mean))
	for key: String in factors:
		factors[key] = 1.0 + 0.04 * (float(factors[key]) - mean) / peak
	factors.make_read_only()
	return factors


const Silhouette := preload("res://scripts/core/silhouette.gd")
const BuildSample := preload("res://scripts/core/anthropometry.gd")

# Direção artística do relevo em repouso, de 0 a 100. São pesos de forma,
# não medições de composição corporal. Perímetros e massa têm calibração própria.
const REGIONS := ["ombro","peito","costas","coxa","panturrilha","abdome"]


static func _loads(key: String) -> Array:
	match key:
		"atletismo", "barreiras": return [66,56,50,87,80,79]
		"altura", "saltos_pista": return [46,37,39,66,78,68]
		"meio_fundo": return [31,29,31,48,65,52]
		"maratona", "triatlo": return [21,18,28,32,55,43]
		"arremesso": return [93,86,88,85,53,45]
		"dardo": return [82,71,74,63,62,80]
		"natacao", "polo": return [87,72,91,42,31,73]
		"aguas", "artistico": return [65,49,72,40,35,68]
		"remo": return [78,58,91,75,46,77]
		"canoagem", "slalom": return [88,74,94,38,30,84]
		"ciclismo": return [23,18,27,76,74,47]
		"keirin", "bmx": return [53,39,46,97,80,64]
		"mtb": return [47,36,52,79,67,58]
		"arco", "tiro": return [53,32,59,28,23,32]
		"golfe", "hipismo": return [37,32,44,48,39,50]
		"peso": return [92,80,93,93,64,62]
		"ginastica": return [90,82,88,55,57,93]
		"trampolim", "saltos": return [61,56,68,57,64,87]
		"ritmica": return [36,24,49,42,66,73]
		"boxe": return [84,74,77,49,64,88]
		"taekwondo", "esgrima": return [46,39,51,76,72,73]
		"judo", "luta": return [86,75,91,74,56,79]
		"tenis", "badminton", "squash": return [64,49,60,67,72,67]
		"mesa": return [44,32,45,48,55,47]
		"volei", "volei_praia": return [69,55,61,73,79,75]
		"futebol", "hoquei": return [44,39,46,74,75,62]
		"futsal", "areia": return [46,38,49,80,82,68]
		"handebol", "lacrosse": return [78,71,73,68,63,72]
		"basquete", "basquete3": return [66,61,58,61,69,56]
		"rugby": return [89,85,84,85,73,61]
		"flag": return [67,60,58,72,74,68]
		"surfe", "vela": return [74,63,78,53,52,79]
		"skate": return [39,31,49,66,70,62]
		"escalada": return [79,51,84,39,53,83]
		"beisebol", "softbol", "cricket": return [70,57,63,61,43,59]
		"pentatlo": return [57,50,56,58,66,60]
		"esqui": return [50,42,58,90,62,76]
		"snowboard": return [42,39,53,76,61,79]
	return [46,44,47,51,50,47]


static func _regions(spec: Dictionary, key: String) -> Dictionary:
	var base := _loads(key)
	var build: Dictionary = spec.porte
	var contour: Dictionary = build.contornos
	var fat := float(spec.gordura)
	var tone := float(spec.musculo)
	# A projeção do peitoral se concentra junto à clavícula no molde
	# feminino. A diferença de medidas entre pessoas vem da própria malha.
	var top := 0.78 if spec.sexo == "f" else 1.0
	var response := clampf(0.75 + 0.33 * tone - 0.29 * fat, 0.59, 1.06)
	var adjustments := [contour.get("deltoide",0.0), build.get("torax",0.0), contour.get("dorso",0.0),
		0.5 * (float(build.get("quadriceps",0.0)) + float(contour.get("posterior_coxa",0.0))),
		contour.get("soleo",0.0), -float(build.get("abdome",0.0))]
	var out := {}
	for i in REGIONS.size():
		var strength := response * (0.01 * float(base[i]) + float(adjustments[i]))
		if i == 1:
			strength *= top
		out[REGIONS[i]] = clampf(strength, 0.0, 1.0)
	return out


static func _role_relief(spec: Dictionary, role: String) -> void:
	if not spec.get("porte",{}).has("relevo"):
		return
	var delta: Array
	match role:
		"goleiro": delta = [23, 17, 18, 0, -7, 7]
		"defensor": delta = [13, 12, 10, 7, -2, 2]
		"pivo": delta = [16, 17, 13, 12, -4, 3]
		"atacante": delta = [3, 4, 1, 13, 5, 6]
		"lateral", "ala": delta = [-5, -4, -5, 2, 10, 6]
		"meio", "armador": delta = [-4, -6, -3, -5, 2, 3]
		"libero": delta = [-8, -6, -5, 8, 6, 10]
		_: return
	var profile: Dictionary = spec.porte.relevo
	for i in REGIONS.size():
		var part: String = REGIONS[i]
		profile[part] = clampf(float(profile[part]) + 0.01 * float(delta[i]), 0.0, 1.0)


## Uma estatura sozinha não informa a largura de braço, perna ou tronco.
## Usa o volume relativo de quem já foi sorteado nos dois lados da mediana.
## Não estima composição corporal a partir de IMC ou de nacionalidade.
static func calibrate(spec: Dictionary, key: String, event_id: String) -> void:
	spec.porte.silhueta = Silhouette.of(key, str(spec.sexo) == "f")
	if event_id.begins_with("mtb_"):
		key = "mtb"
	if event_id.begins_with("areia_") or event_id.begins_with("futsal_"):
		spec.porte.relevo = _regions(spec, event_id.get_slice("_",0))
		return
	spec.porte.relevo = _regions(spec, key)
	var female := str(spec.sexo) == "f"
	var sample: Array = BuildSample.SAMPLE.get(key + ("_f" if female else "_m"), [])
	if sample.is_empty():
		return
	var delta := _mass_index(spec, female) - float(sample[4])
	var width := float(sample[5]) - float(sample[4]) if delta >= 0.0 else float(sample[4]) - float(sample[3])
	var volume := tanh(delta / maxf(1.5, width))
	# Ajuste contínuo na superfície. A massa, os pivôs e o alcance foram
	# decididos antes, inclusive nas categorias que exigem pesagem.
	_adjust(spec.porte.contornos, Vector4(0.022, 0.012, 0.019, 0.013) * volume, 0.014 * volume)


## Contorno extra do braço, dorso, posterior de coxa e sóleo. Só para
## a criação dos colegas. A mudança tática de posição não troca o corpo.
static func role_contours(spec: Dictionary, sport: String, role: String) -> void:
	if spec.has("corpo_modelo"):
		return
	_role_relief(spec, role)
	if sport not in ["futebol", "futsal", "areia"]:
		return
	var profile := Vector4.ZERO
	match role:
		"goleiro": profile = Vector4(0.032, 0.027, 0.012, 0.004)
		"defensor": profile = Vector4(0.016, 0.018, 0.008, 0.003)
		"atacante": profile = Vector4(0.005, 0.003, 0.016, 0.006)
		"lateral": profile = Vector4(-0.010, -0.011, 0.003, 0.008)
		"meio": profile = Vector4(-0.008, -0.009, -0.007, -0.004)
		_: return
	_adjust(spec.porte.contornos, profile, 0.46 * (profile.x + profile.y))


static func _adjust(c: Dictionary, delta: Vector4, shoulder: float) -> void:
	c.braco = clampf(c.braco + delta.x, -0.083, 0.093)
	c.deltoide = clampf(c.deltoide + shoulder, -0.062, 0.089)
	c.dorso = clampf(c.dorso + delta.y, -0.051, 0.080)
	c.posterior_coxa = clampf(c.posterior_coxa + delta.z, -0.077, 0.088)
	c.soleo = clampf(c.soleo + delta.w, -0.071, 0.072)
