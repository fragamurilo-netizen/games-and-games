extends RefCounted
## Parâmetros agregados de atletas fictícios. Amostra, contas e limites
## em docs/GERACAO_MMA.md. A criação de carreira não abre os CSVs.

## Altura média e desvio (cm), alcance médio e desvio (cm), correlação
## dentro da categoria, idade média e desvio na data da luta (anos).
## F66 tem só 19 pares. Suavizamos essa linha com as referências anteriores.
const DIVISIONS := {
	"M57":  [168.52, 4.06, 172.39, 5.70, 0.604, 29.23, 3.58],
	"M61":  [171.50, 4.08, 175.97, 5.57, 0.571, 30.49, 4.10],
	"M66":  [174.72, 4.60, 179.60, 5.54, 0.638, 30.72, 3.55],
	"M70":  [177.55, 4.64, 182.10, 5.61, 0.588, 30.69, 4.25],
	"M77":  [182.32, 4.76, 187.50, 6.62, 0.586, 32.00, 4.17],
	"M84":  [185.03, 5.12, 191.42, 6.22, 0.503, 31.22, 3.43],
	"M93":  [188.88, 4.19, 194.09, 6.27, 0.665, 31.78, 3.84],
	"M120": [190.16, 5.40, 197.07, 7.26, 0.724, 32.78, 4.06],
	"F52":  [161.49, 4.44, 162.19, 6.43, 0.644, 30.68, 4.30],
	"F57":  [166.12, 4.39, 167.45, 6.48, 0.730, 30.27, 4.09],
	"F61":  [170.10, 3.61, 171.63, 5.02, 0.495, 31.78, 4.30],
	"F66":  [171.95, 5.37, 174.58, 5.93, 0.720, 31.55, 3.53],
}


static func age_for(rng: RandomNumberGenerator, level: float, d: Dictionary) -> int:
	var row: Array = DIVISIONS[d.id]
	# O nível 73 representa o profissional do circuito principal. Acima,
	# a diferença entre lutas comuns e disputas de título é gradual.
	var pro := clampf((level - 50.0) / 23.0, 0.0, 1.0)
	var elite := clampf((level - 73.0) / 12.0, 0.0, 1.0)
	var regional := 27.2 + (float(d.wt) * 2.6 if d.sex == "m" else 0.8)
	var center := lerpf(regional, float(row[5]), pro) + 1.84 * elite
	var sd := lerpf(4.0, float(row[6]), pro)
	var years := center + sd * rng.randfn()
	# Poucas estreias tardias e poucos campeões jovens. Devolver a cauda
	# para dentro da faixa evita uma pilha de atletas exatamente aos 40.
	var minimum := 20.0 + 3.0 * pro + 1.5 * elite
	if years < minimum:
		years = minimum + 0.55 * (minimum - years)
	elif years > 41.0:
		years = 41.0 - 0.55 * (years - 41.0)
	return clampi(roundi(years), 20, 41)


static func body(f: Fighter, rng: RandomNumberGenerator, d: Dictionary) -> void:
	var row: Array = DIVISIONS[f.division]
	var rho := float(row[4])
	var tall := clampf(rng.randfn(), -2.85, 2.85)
	var extra := clampf(rng.randfn(), -2.96, 2.96)
	# A parte compartilhada pelos dois comprimentos tem peso rho. O restante
	# conserva a dispersão da envergadura e permite braços curtos em gente alta.
	var span := tall * rho + extra * sqrt(1.0 - rho * rho)
	f.height_cm = clampi(roundi(float(row[0]) + tall * float(row[1])), 145, 215)
	f.reach_cm = clampi(roundi(float(row[2]) + span * float(row[3])), f.height_cm - 15, f.height_cm + 25)
	# O peso habitual é estimado. A pesagem oficial não o mede.
	var limit := float(d.limit_kg)
	if f.division == "M120":
		f.natural_kg = snappedf(clampf(112.0 + tall * 4.1 + rng.randfn(0.0, 6.3), 94.0, 129.0), 0.1)
	else:
		var average := 0.095 if f.is_female() else (0.09 if f.division == "M93" else 0.111)
		var excess := average + 0.014 * tall + rng.randfn(0.0, 0.028)
		f.natural_kg = minf(snappedf(limit * (1.0 + clampf(excess, 0.01, 0.2)), 0.1), floorf(12.0 * limit) / 10.0)
	f.southpaw = rng.randf() < (0.24 if Styles.family(f.base) == "trocacao" else 0.18)


## Quatro fatores técnicos partilhados. Em cada linha a soma dos quadrados
## dos pesos fica abaixo de 1. A parte restante é específica da habilidade.
## Colunas: trocação, leitura e distância, queda e controle, luta de solo.
const TRAINING := {
	"maos":             Vector4(0.71, 0.18, 0.00, 0.00),
	"chutes":           Vector4(0.53, 0.25, 0.00, 0.00),
	"movimentacao":     Vector4(0.25, 0.71, 0.00, 0.00),
	"defesa":           Vector4(0.28, 0.76, 0.00, 0.00),
	"qi":               Vector4(0.00, 0.44, 0.00, 0.18),
	"clinch":           Vector4(0.23, 0.00, 0.51, 0.00),
	"queda":            Vector4(0.00, 0.00, 0.90, 0.18),
	"por_cima":         Vector4(0.00, 0.00, 0.82, 0.46),
	"def_queda":        Vector4(0.00, 0.21, 0.58, 0.06),
	"por_baixo":        Vector4(0.00, 0.00, 0.00, 0.82),
	"finalizacao":      Vector4(0.00, 0.00, 0.28, 0.81),
	"def_finalizacao":  Vector4(0.00, 0.00, 0.21, 0.69),
	"forca":            Vector4(0.00, 0.00, 0.33, 0.00),
	"cardio":           Vector4(0.24, 0.11, 0.20, 0.00),
}


static func training(rng: RandomNumberGenerator, at: Dictionary) -> void:
	var shared := Vector4(rng.randfn(), rng.randfn(), rng.randfn(), rng.randfn())
	for k: String in TRAINING:
		var weights: Vector4 = TRAINING[k]
		var individual := rng.randfn() * sqrt(1.0 - weights.length_squared())
		at[k] += 5.5 * (weights.dot(shared) + individual)


## Uma especialidade costuma vir da escola e a segunda é livre. O mesmo
## vale para as lacunas. Nunca sorteia duas vezes o mesmo atributo.
static func edge_index(rng: RandomNumberGenerator, keys: Array, bias: Dictionary, turn: int) -> int:
	if turn % 2 == 1:
		return rng.randi_range(0, keys.size() - 1)
	var weights := []
	for k: String in keys:
		var emphasis := float(bias.get(k, 0.0)) * (1.0 if turn == 0 else -1.0)
		weights.append(1.0 + maxf(0.0, emphasis) * 0.53)
	return RngUtil.weighted_index(rng, weights)


## Medidas visuais na escala do editor. O porte depende da massa em relação
## à estatura e da força em relação ao próprio nível. Um campeão pode ser
## longilíneo e um amador pode ter musculatura volumosa.
static func physique(f: Fighter, rng: RandomNumberGenerator, d: Dictionary, age: int) -> void:
	var row: Array = DIVISIONS[f.division]
	var height := (f.height_cm - float(row[0])) / float(row[1])
	var mass := (f.natural_kg / float(d.limit_kg) - 1.10) / 0.035
	if f.division == "M120":
		mass = (f.natural_kg - 112.0) / 7.5
	var frame := clampf(0.75 * mass - 0.96 * height, -2.3, 2.3)
	var level := float(f.level())
	var strength := clampf((f.a("forca") - level) / 11.0, -2.0, 2.0)
	var holds := clampf((f.avg(["clinch", "queda", "por_cima"]) - level) / 11.0, -1.0, 1.5)
	var training_years := clampf((level - 52.0) / 34.0, 0.0, 1.0)
	var muscle := 0.48 + 0.15 * training_years + 0.10 * strength + 0.063 * frame + rng.randfn(0.0, 0.129)
	var bulk := 0.143 + 0.036 * frame + 0.08 * smoothstep(77.0, 119.0, f.natural_kg)
	bulk += 0.0033 * maxf(0.0, age - 31.0) + rng.randfn(0.0, 0.061)
	if f.division == "M120":
		bulk += 0.14 * smoothstep(-0.9, 1.7, frame)
	var neck := 0.33 + 0.17 * holds + 0.14 * strength + 0.09 * frame + rng.randfn(0.0, 0.162)
	f.look["ms"] = snappedf(clampf(muscle, 0.10, 1.0), 0.01)
	f.look["bf"] = snappedf(clampf(bulk, 0.04, 0.60), 0.01)
	f.look["tr"] = snappedf(clampf(neck, 0.0, 1.0), 0.01)
	if rng.randf() < 0.36:
		f.look["tt"] = 1 + int(rng.randf() < 0.45) + int(rng.randf() < 0.25)
