class_name Person
extends RefCounted
## Gera atletas: nome do país, idade, corpo, aparência e nível.

const Story = preload("res://scripts/core/athlete_story.gd")
const Physique = preload("res://scripts/core/physique.gd")
const Looks = preload("res://scripts/core/looks.gd")

const BODIES := {
	"veloz": [[1.82, 0.05, 0.86, 0.24], [1.70, 0.05, 0.74, 0.28]],
	"fundo": [[1.75, 0.05, 0.46, 0.10], [1.65, 0.05, 0.42, 0.14]],
	"forca": [[1.91, 0.05, 0.97, 0.80], [1.79, 0.05, 0.86, 0.74]],
	"nado": [[1.91, 0.05, 0.78, 0.26], [1.78, 0.05, 0.66, 0.30]],
	"ginasta": [[1.67, 0.04, 0.97, 0.16], [1.57, 0.04, 0.74, 0.24]],
	"luta": [[1.77, 0.06, 0.92, 0.32], [1.67, 0.05, 0.78, 0.34]],
	"alto": [[1.99, 0.06, 0.74, 0.28], [1.85, 0.05, 0.62, 0.32]],
	"equipe": [[1.82, 0.06, 0.74, 0.27], [1.70, 0.05, 0.62, 0.31]],
	"tecnico": [[1.78, 0.06, 0.55, 0.42], [1.67, 0.05, 0.45, 0.40]],
	"leve": [[1.76, 0.05, 0.68, 0.18], [1.65, 0.05, 0.56, 0.24]],
}
# tom de pele (claro, escuro), origem do rosto, cores de cabelo
const LOOKS := {
	"eu": [["#f0c8a8", "#d8a07a"], {"caucasian": 1.0}, ["#2a1a10", "#5a3a20", "#8a6034", "#c89a58", "#1a120c", "#6a3018"]],
	"af": [["#7a4e34", "#3c261a"], {"african": 1.0}, ["#120c08"]],
	"la": [["#d8a078", "#9a6444"], {"caucasian": 0.6, "african": 0.2, "asian": 0.2}, ["#1a100a", "#2c1a10", "#3e2616"]],
	"as": [["#f0cca4", "#d8a878"], {"asian": 1.0}, ["#0e0a0a", "#161010"]],
	"se": [["#d8a878", "#a87048"], {"asian": 0.85, "african": 0.15}, ["#0e0a0a"]],
	"sa": [["#b98458", "#7a5034"], {"caucasian": 0.7, "african": 0.15, "asian": 0.15}, ["#0e0a0a", "#1a100c"]],
	"me": [["#dca880", "#b07c54"], {"caucasian": 0.9, "african": 0.1}, ["#0e0a08", "#1e120c"]],
	"ca": [["#e8bc94", "#c89468"], {"asian": 0.6, "caucasian": 0.4}, ["#0e0a08", "#1e120c"]],
	"pa": [["#a87450", "#744a30"], {"asian": 0.4, "african": 0.4, "caucasian": 0.2}, ["#0e0a08", "#1a100c"]],
	"et": [["#7a5038", "#4a3022"], {"african": 0.75, "caucasian": 0.25}, ["#0e0a08"]],
}
const HAIR_M := ["curto1", "curto2", "curto3", "curto4", "baguncado", "topete", "degrade", "ondulado", "raspado", "maquina", "maquina", "careca", "cacheado", "topete", "curto3"]
const HAIR_F := ["rabo", "rabo_alto", "coque2", "bob_ondas", "coque", "tranca", "rabo_alto", "chanel", "chanel2", "tranca2", "rabo_alto", "ondulado", "coque", "pixie", "cacheado"]
const COILS_M := ["raspado", "degrade", "maquina", "crespo_curto", "afro", "cacheado", "nago", "careca", "crespo_alto"]
const COILS_F := ["tranca2", "coque2", "afro", "coque", "rabo_alto", "nago", "crespo_curto", "crespo_alto", "cacheado"]
# Cortes e luzes da prova. Todos os estilos ficam disponíveis no editor.
const STYLE_M := ["moicano", "cortina", "mullet", "crespo_fade", "halo", "repicado", "nago_longo"]
const STYLE_F := ["coques_duplos", "trancas_duplas", "rabos_duplos", "repicado", "surf", "nago_longo", "halo", "mullet"]
const STREET_M := ["mullet", "mullet", "nago_longo", "repicado", "surf", "cortina", "crespo_fade", "moicano"]
const STREET_F := ["trancas_duplas", "rabos_duplos", "repicado", "surf", "nago_longo", "mullet", "tranca2"]
const REDHEADS := ["#813725", "#a84a22", "#bc5126", "#c86d33", "#dc8a48", "#d49968"]
const HIGHLIGHTS := ["#bf804a", "#d7ad76", "#bb6137", "#dfcda7", "#d3cbce"]
const DYE := ["#d6809b", "#965ca0", "#457da6", "#57a598", "#9f324d"]


## O sorteio da estética é independente da modalidade física, do rosto
## e da simulação. O capacete deixa à mostra a nuca e as pontas longas.
static func _styling(sem: int, base: String, sex: String, sport: String) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = sem + 96013
	var street := sport in ["skate", "bmx"]
	var beach := sport in ["surfe", "volei_praia"]
	var styles: Array = STYLE_F if sex == "f" else STYLE_M
	if street:
		styles = STREET_F if sex == "f" else STREET_M
	elif beach:
		styles = ["surf", "mullet", "repicado", "trancas_duplas", "rabos_duplos"] if sex == "f" else ["surf", "cortina", "mullet", "ondulado"]
	var chance := 0.78 if street else (0.51 if beach else 0.21)
	if r.randf() < chance:
		base = styles[r.randi() % styles.size()]
	var sheen := ""
	var curto: bool = base in ["curto1", "curto2", "curto3", "curto4", "baguncado", "topete", "degrade", "crespo_curto", "crespo_fade", "pixie"]
	if base not in ["careca", "maquina", "raspado"] and r.randf() < (0.57 if beach or street else 0.15):
		var palette: Array = DYE if r.randf() < (0.44 if street else 0.07) else HIGHLIGHTS
		sheen = palette[r.randi() % palette.size()]
		if curto and not street:
			sheen = ""          # luzes em cabelo curto viravam manchas
	return [base, sheen]


# barba modelada: nome e comprimento em metros (AthleteBody._fur)
const BEARDS := [["por_fazer", 0.0018], ["por_fazer", 0.0025], ["curta", 0.005], ["curta", 0.007], ["cheia", 0.011], ["cheia", 0.016],
	["cavanhaque", 0.008], ["cavanhaque", 0.012], ["bigode", 0.007], ["queixo", 0.010], ["longa", 0.028], ["costeleta", 0.006], ["sem_bigode", 0.010],
	["chevron", 0.009], ["balbo", 0.010], ["ancora", 0.007], ["caixa", 0.006], ["italiana", 0.014]]
## Também usadas no acabamento da geração, que tem sorteio independente.
const BEARD_LENGTHS := {"lapis":0.003, "ferradura":0.007, "mosca":0.009, "van_dyke":0.015,
	"maxilar":0.005, "costeleta_larga":0.012, "pontuda":0.026, "lenhador":0.022,
	"degrade_curto":0.006, "barba_circular":0.009, "verdi":0.023, "bigode_fino":0.004, "queixo_marcado":0.014}
const EYES := {
	"eu": ["#4a2c18", "#3a2414", "#5e4a2a", "#3e5670", "#34506e", "#4a6249", "#55656f", "#65532f"],
	"la": ["#3a2414", "#4a2c18", "#2e1c10", "#5e4a2a", "#47562f"], "me": ["#3a2414", "#4a2c18", "#5e4a2a", "#4c5a3e"],
}
# genes do rosto e do corpo (data/makehuman.json) e o desvio de cada grupo
const GENES_FACE := ["nariz_larg", "nariz_comp", "nariz_ponte", "nariz_ponta", "boca_larg", "labios", "labio_sup", "olhos_tam", "olhos_dist", "olhos_incl",
	"palpebra", "olhos_fundo", "queixo", "queixo_proj", "mandibula", "macas", "bochechas", "orelhas", "orelhas_abertas", "testa", "sobrancelha_osso",
	"cabeca_larg", "cabeca_comp", "rosto_comp"]
const GENES_BODY := ["ombros", "quadril", "cintura", "pescoco"]
const TRACOS := ["calmo", "explosivo", "showman", "timido", "focado", "brincalhao", "frio", "emotivo"]


# Tendências por tipo de prova. Componentes: tronco e braços, pernas,
# envergadura adicional e fração da estatura redistribuída para as pernas.
const TRAINING := {
	"veloz":   Vector4(0.45, 0.85, 0.005,  0.003),
	"fundo":   Vector4(-0.3, 0.06, 0.000,  0.006),
	"forca":   Vector4(0.85, 0.92, 0.010, -0.005),
	"nado":    Vector4(0.86, 0.18, 0.025, -0.007),
	"ginasta": Vector4(0.94, 0.48, 0.005, -0.004),
	"luta":    Vector4(0.69, 0.58, 0.012, -0.002),
	"alto":    Vector4(0.27, 0.30, 0.025,  0.007),
	"equipe":  Vector4(0.25, 0.40, 0.005,  0.001),
	"tecnico": Vector4(0.09, 0.08, 0.000,  0.000),
	"leve":    Vector4(0.19, 0.24, 0.004,  0.001),
}


## O porte tem sorteio próprio. Dois colegas da mesma equipe têm o mesmo
## treino de base, mas não herdam as proporções nem a musculatura um do outro.
static func _build(sem: int, kind: String, sport: String, key: String, female: bool, genes: Dictionary) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = sem + 17071
	var training: Vector4 = TRAINING[kind]
	match sport:
		"ciclismo", "bmx": training += Vector4(-0.20, 0.36, -0.006, 0.001)
		"futebol", "hoquei", "skate": training += Vector4(-0.12, 0.32, 0.0, 0.0)
		"remo", "canoagem", "polo": training += Vector4(0.12, 0.22, 0.005, 0.0)
		"escalada", "surfe": training += Vector4(0.43, -0.08, 0.014, 0.0)
		"ritmica", "artistico": training += Vector4(-0.68, -0.34, 0.008, 0.012)
		"judo", "luta", "peso": training += Vector4(0.14, 0.14, -0.018, -0.006)
		"taekwondo", "esgrima": training += Vector4(-0.13, 0.12, 0.012, 0.008)
		"boxe", "handebol": training += Vector4(0.36, 0.0, 0.018, 0.0)
	var adjust := Physique.training(key)
	training += Vector4(adjust.z, adjust.w, 0.0, 0.0)
	if key in ["altura", "barreiras", "saltos_pista"]:
		training.w += 0.007
	elif key in ["peso", "keirin"]:
		training.w -= 0.004
	# Estrutura óssea, massa e predomínio de membros superiores ou inferiores.
	var frame := clampf(r.randfn(0.0, 1.0), -2.0, 2.0)
	var power := clampf(0.44 * frame + r.randfn(0.0, 0.90), -2.0, 2.0)
	var balance := clampf(r.randfn(0.0, 0.9), -1.8, 1.8)
	var upper := clampf(training.x + 0.35 * power + 0.30 * balance, -0.65, 1.35)
	var lower := clampf(training.y + 0.38 * power - 0.29 * balance, -0.6, 1.9)
	# Sorteio independente: dois atletas igualmente fortes podem ter
	# comprimentos de segmentos e distribuição de massa bem distintos.
	var body_rng := RandomNumberGenerator.new()
	body_rng.seed = sem + 440729
	var outline := clampf(body_rng.randfn(0.0, 0.72), -1.4, 1.4)
	var taper := clampf(body_rng.randfn(0.0, 0.70), -1.4, 1.4)
	var drive := clampf(body_rng.randfn(0.0, 0.68), -1.3, 1.3)
	var load := Physique.muscle_load(key)
	# No atletismo, os 100 m e o revezamento usam a chave geral.
	var explosive := sport in ["volei_praia", "bmx", "futebol"] or key in ["atletismo", "saltos_pista", "barreiras", "keirin"]
	var posterior := clampf(0.31 * power - 0.33 * balance + 0.49 * drive, -1.0, 1.0)
	if explosive:
		lower += 0.10 + 0.10 * posterior
	if lower > 0.9:
		lower = 0.9 + 0.55 * tanh((lower - 0.9) / 0.55)
	genes["ombros"] = clampf(1.15 * float(genes["ombros"]) + 0.31 * frame + 0.53 * upper + 0.13 * taper, -0.85, 1.0)
	genes["quadril"] = clampf(1.15 * float(genes["quadril"]) + 0.26 * frame + 0.19 * lower - 0.13 * taper, -0.70, 0.80)
	genes["cintura"] = clampf(float(genes["cintura"]) + 0.30 * frame - 0.16 * upper - 0.10 * taper, -0.70, 0.75)
	genes["m_bracos"] = clampf(0.78 * upper + r.randfn(0.0, 0.16), -0.45, 1.0)
	genes["m_peito"] = clampf(upper * (0.16 if female else 0.49), -0.24, 0.60)
	genes["gluteo"] = clampf(0.36 * lower + 0.14 * posterior + 2.4 * load.x + r.randfn(0.0, 0.20), -0.34, 0.70)
	var legs := clampf(training.w + 0.0046 * outline + r.randfn(-0.002 * frame, 0.008), -0.018, 0.018)
	var reserve := 0.056 * frame + r.randfn(0.0, 0.038) + adjust.y
	var reach := (1.0 if female else 1.015) + training.z + 0.009 * outline + r.randfn(legs * 0.42, 0.021)
	var thigh := 0.099 * lower + 0.36 * load.y + 0.009 * drive - 0.012 * outline
	return {
		"massa": 0.084 * power + adjust.x, "reserva": reserve,
		"contornos": Physique.contours(key, power, balance, taper, outline, drive),
		"envergadura": clampf(reach, 0.96, 1.085),
		"pernas": legs, "tibia": clampf(r.randf_range(-0.007, 0.007) + 0.002 * outline, -0.008, 0.008),
		"coxa": clampf(thigh, -0.06, 0.14),
		"panturrilha": clampf(0.083 * lower + load.z - 0.009 * outline + r.randf_range(-0.055, 0.055), -0.08, 0.18),
		"antebraco": clampf(0.071 * upper + load.w + body_rng.randfn(0.0, 0.017), -0.055, 0.15),
		"torax": clampf(0.052 * upper + 0.038 * frame + 0.015 * taper + (0.028 if female else 0.0) + r.randfn(0.0, 0.022), -0.06, 0.115),
		"abdome": clampf(0.049 * frame - 0.024 * upper - 0.013 * taper + r.randfn(0.0, 0.026), -0.075, 0.096),
		"extensores": clampf(0.056 * lower + load.x + 0.021 * posterior + r.randfn(0.0, 0.020), -0.04, 0.11),
		"quadriceps": clampf(0.056 * lower + load.y - 0.016 * drive + r.randfn(0.0, 0.019), -0.045, 0.105),
		"pico_braco": clampf(body_rng.randfn(0.0, 0.052), -0.11, 0.11),
		"pico_antebraco": clampf(body_rng.randfn(0.30, 0.045), 0.21, 0.41),
	}


static func country(cod: String) -> Dictionary:
	return DB.country(cod)


static func col(cod: String, i := 0) -> Color:
	return Color.html(country(cod)["cores"][i])


## Variações de anatomia e acabamento têm sequência própria. Uma mudança de
## penteado não altera os dados do atleta, os adversários nem a próxima prova.
static func _portrait(seed_id: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = seed_id + 31757
	var p := {}
	# Contornos independentes, com mais gente no meio da faixa que nos extremos.
	for feature: String in ["face", "queixo", "zigoma", "arco", "boca", "ponte", "narina", "sulco", "pigmento", "risca", "volume", "onda", "costeleta", "bigode", "perfil"]:
		p[feature] = snappedf(clampf(r.randfn(0.0, 0.57), -1.0, 1.0), 0.001)
	p["fase"] = r.randf_range(0.0, TAU)
	p["implantacao"] = r.randf_range(-0.0045, 0.005)
	p["degrade"] = r.randf_range(0.0, 1.0)
	for feature: String in ["tempora", "masseter", "ponta", "columela", "cupido", "cantos", "covinha", "iris", "limbo",
			"sorriso", "assimetria", "expressao", "sobrolho", "piscar", "fixacao", "risada",
			"eixo_nariz", "eixo_maxilar", "desnivel_maca", "lateral_face", "reflexo_fios",
			"curva_nasal", "arco_labial", "angulo_queixo", "sulco_orbital", "oleosidade",
			"arco_frontal", "largura_maxilar", "projecao_malar", "raiz_nasal", "projecao_labios",
			"subtom", "poros", "rubor", "transpiracao"]:
		p[feature] = snappedf(clampf(r.randfn(0.0, 0.52), -1.0, 1.0), 0.001)
	# em repouso a boca de quase todo mundo é reta ou sobe um pouco nos cantos; caída, lê como cara fechada
	p["cantos"] = snappedf(clampf(float(p["cantos"]) * 0.6 + 0.42, -0.2, 1.0), 0.001)
	p["boca"] = snappedf(clampf(float(p["boca"]), -0.35, 1.0), 0.001)
	return p


## O sorteio dá traços independentes; gente de verdade tem traços que combinam. Puxa cada um para a faixa em que o rosto
## continua marcante sem virar caricatura: boca que acompanha a largura da maçã, nariz que não domina, queixo do porte da
## mandíbula. Quem quiser um traço extremo ainda o encontra no editor.
const FAIXA := {   # gene: [desvio, mínimo, máximo] nos homens; nas mulheres, os quatro que mudam vêm em FAIXA_F
	"olhos_tam": [0.16, -0.30, 0.75], "olhos_dist": [0.0, -0.38, 0.42], "olhos_incl": [0.08, -0.35, 0.70], "olhos_fundo": [0.0, -0.45, 0.45],
	"palpebra": [0.10, -0.40, 0.70], "boca_larg": [0.14, -0.22, 0.72], "labios": [0.10, -0.40, 0.80], "labio_sup": [0.06, -0.45, 0.72],
	"nariz_larg": [-0.10, -0.80, 0.46], "nariz_comp": [-0.06, -0.60, 0.42], "nariz_ponte": [0.0, -0.55, 0.60], "nariz_ponta": [-0.14, -0.80, 0.34],
	"queixo": [0.0, -0.55, 0.55], "queixo_proj": [0.10, -0.35, 0.60], "mandibula": [0.0, -0.60, 0.58], "macas": [0.12, -0.45, 0.72],
	"bochechas": [-0.16, -0.85, 0.24], "orelhas": [-0.10, -0.70, 0.35], "orelhas_abertas": [-0.18, -0.85, 0.30], "testa": [-0.05, -0.55, 0.40],
	"sobrancelha_osso": [0.0, -0.60, 0.55], "cabeca_larg": [-0.08, -0.60, 0.36], "cabeca_comp": [0.0, -0.50, 0.50], "rosto_comp": [0.05, -0.45, 0.50]}
const FAIXA_F := {"mandibula": [-0.24, -0.85, 0.16], "queixo": [-0.16, -0.75, 0.26], "sobrancelha_osso": [-0.20, -0.75, 0.20],
	"olhos_tam": [0.24, -0.20, 0.85], "labios": [0.20, -0.25, 0.90]}


static func _harmonia(genes: Dictionary, fem: bool) -> void:
	for gn: String in FAIXA:
		var f: Array = FAIXA_F[gn] if fem and FAIXA_F.has(gn) else FAIXA[gn]
		var v := float(genes[gn]) * 0.90 + float(f[0])
		# encosta no limite aos poucos, para muita gente não ficar com o mesmo valor
		var meio := (float(f[1]) + float(f[2])) * 0.5
		var raio := (float(f[2]) - float(f[1])) * 0.5
		var d := (v - meio) / raio
		genes[gn] = snappedf(meio + raio * tanh(d * 1.15) / tanh(1.6) * 0.94, 0.01)


## A lista feminina de sobrenomes existe apenas quando o idioma a exige.
## Os dois índices também servem ao editor, que sorteia sem mudar a prova.
static func pick_name(c: Dictionary, sex: String, rng: RandomNumberGenerator) -> Array:
	var pool: Dictionary = DB.names[c["nomes"]]
	var first: Array = pool[sex]
	var last: Array = pool.get("sf", pool["s"]) if sex == "f" else pool["s"]
	var a := rng.randi() % first.size()
	var b := rng.randi() % last.size()
	if first[a] == last[b]:
		b = (b + 1) % last.size()
	return [first[a], last[b]]


## As bases de modelagem são pesos contínuos. A delegação não determina o
## corte, os olhos nem um molde fixo de rosto. Cada pessoa tem uma mistura
## própria. O tom da pele e as proporções podem variar independentemente.
static func _palette(base: String, rng: RandomNumberGenerator) -> Dictionary:
	var keys := LOOKS.keys()
	var other: String = keys[rng.randi() % keys.size()]
	var amount := rng.randf_range(0.08, 0.45)
	if rng.randf() < 0.13:
		amount = rng.randf_range(0.65, 1.0)
	var shape := {}
	for k: String in ["african", "asian", "caucasian"]:
		var weight := lerpf(LOOKS[base][1].get(k, 0.0), LOOKS[other][1].get(k, 0.0), amount)
		if weight > 0.0:
			shape[k] = weight
	var tones: Array = LOOKS[other][0]
	var tone := Color.html(tones[0]).lerp(Color.html(tones[1]), rng.randf())
	return {"shape":shape, "tone":tone, "weight":amount * rng.randf_range(0.23, 1.0)}


## Força esperada de um país numa prova, pelo nível geral e pela tradição.
static func nivel_medio(cod: String, event_id: String, forte: String) -> float:
	return lerpf(0.41 + float(country(cod)["nivel"]) * 0.06, 0.92, 0.88 * DB.tradicao({"id": event_id, "forte": forte}, cod))


## Um atleta novo. tipo é a chave de BODIES; forte, a chave do esporte nos "fortes" do país.
static func create(cod: String, sexo: String, tipo: String, rng: RandomNumberGenerator, forte := "", event_id := "", posto := 0.0) -> Dictionary:
	var c := country(cod)
	var total := 0.0
	for k: String in c["gente"]:
		total += float(c["gente"][k])
	var r := rng.randf() * total
	var g := "eu"
	for k: String in c["gente"]:
		r -= float(c["gente"][k])
		if r <= 0.0:
			g = k
			break
	var names := pick_name(c, sexo, rng)
	var lk: Array = LOOKS[g]
	var bt: Array = BODIES[tipo][0 if sexo == "m" else 1]
	var tone := Color.html(lk[0][0]).lerp(Color.html(lk[0][1]), rng.randf())
	# Mantém a sequência das edições salvas. Estes sorteios antigos de
	# corte e barba nunca chegam ao modelo. O visual tem gerador próprio.
	rng.randi()
	if sexo == "m":
		if g in ["af", "et"]:
			rng.randi()
		else:
			rng.randf()
		if rng.randf() < 0.45 and not (g in ["as", "se"]):
			rng.randf()
	elif g in ["af", "et"]:
		rng.randi()
	# a base vem da estrutura do país; a tradição na prova aproxima do nível de medalha até quem tem delegação pequena
	var forca := nivel_medio(cod, event_id, forte) + rng.randfn(0.0, 0.055)
	var hc: Array = lk[2]
	var num := rng.randi_range(2, 99)
	var sem := rng.randi()
	var idade := rng.randi_range(19, 33)
	var altura := rng.randfn(float(bt[0]), float(bt[1]))
	var musculo := clampf(rng.randfn(float(bt[2]), 0.05), 0.1, 1.0)
	var gordura := clampf(rng.randfn(float(bt[3]), 0.05), 0.05, 1.0)
	var cor := Color.html(str(hc[rng.randi() % hc.size()]))
	# a aparência tem sorteio próprio: mexer nela não muda a força nem o resultado das provas
	var ra := RandomNumberGenerator.new()
	ra.seed = sem
	var genes := {}
	for gn: String in GENES_FACE:
		genes[gn] = snappedf(clampf(ra.randfn(0.0, 0.52 if sexo == "m" else 0.48), -1.0, 1.0), 0.01)
	_harmonia(genes, sexo == "f")
	for gn: String in GENES_BODY:
		genes[gn] = snappedf(clampf(ra.randfn(0.0, 0.28), -0.7, 0.7), 0.01)
	var key := Physique.discipline(forte, event_id)
	altura = clampf(Physique.stature(key, sexo == "f", altura + ra.randfn(0.0, 0.05), bt) + posto, 1.50, 2.18)
	idade = clampi(idade + int(round(ra.randfn(0.0, 2.6))), 18, 39)
	var style_rng := RandomNumberGenerator.new()
	style_rng.seed = sem + 81071
	var mix := _palette(g, style_rng)
	tone = tone.lerp(mix["tone"], mix["weight"])
	var curls := style_rng.randf() < 0.23 + 0.47 * float(mix["shape"].get("african", 0.0))
	var hl: Array = (COILS_M if curls else HAIR_M) if sexo == "m" else (COILS_F if curls else HAIR_F)
	var style := _styling(sem, hl[ra.randi() % hl.size()], sexo, forte)
	var estilo := ""
	var comp := 0.0
	var dens := 0.0
	if sexo == "m" and ra.randf() < (0.22 if g in ["as", "se"] else (0.62 if g in ["me", "sa"] else 0.5)):
		var bd: Array = BEARDS[ra.randi() % BEARDS.size()]
		estilo = bd[0]
		comp = float(bd[1]) * ra.randf_range(0.85, 1.2)
		dens = ra.randf_range(0.7, 1.0)
	# O estilo é livre, mesmo em grupos em que a barba era mais rara.
	if sexo == "m" and estilo == "" and style_rng.randf() < 0.16:
		var extra: Array = BEARDS[style_rng.randi() % BEARDS.size()]
		estilo = extra[0]
		comp = extra[1]
		dens = style_rng.randf_range(0.6, 0.94)
	var barba := dens
	cor = cor.lightened(ra.randf_range(0.0, 0.10)).darkened(ra.randf_range(0.0, 0.25))
	var cor_barba := cor
	if style_rng.randf() < 0.15:
		# Descolorir o cabelo não descolore também barba e sobrancelhas.
		cor = Color.html(LOOKS["eu"][2][style_rng.randi() % LOOKS["eu"][2].size()])
	if g == "eu" and ra.randf() < 0.05:
		cor = Color.html("#a84a22")        # ruivo
	elif ra.randf() < 0.035:
		cor = Color.html("#d8c08a")        # descolorido
	# Cabelo claro natural em pele escura é raro: puxa para o castanho-escuro. O descolorido de propósito continua.
	if cor.to_html(false) != "d8c08a":
		var escura := 1.0 - smoothstep(0.38, 0.62, tone.get_luminance())
		cor = cor.lerp(Color.html("#1c120c"), escura * smoothstep(0.10, 0.30, cor.get_luminance()) * 0.88)
	var grisalho := clampf((float(idade) - 31.0) / 16.0, 0.0, 0.4) * ra.randf()
	cor = cor.lerp(Color(0.62, 0.62, 0.62), grisalho)
	cor_barba = cor_barba.lerp(Color(0.62, 0.62, 0.62), grisalho * 1.3)
	var ey: Array = EYES.get(g, ["#3a2414", "#2e1c10", "#4a2c18"])
	# Olho claro acompanha a pele clara. Em pele escura existe, mas é raro.
	if style_rng.randf() < 0.18 * smoothstep(0.34, 0.60, tone.get_luminance()):
		ey = EYES["eu"]
	# o que é só do rosto novo tem outro sorteio, para não mudar o resto da pessoa
	var rn := RandomNumberGenerator.new()
	rn.seed = sem + 977
	var mao := "E" if ra.randf() < 0.11 else "D"
	# A preferência das pernas também pode ser cruzada. O sorteio não altera rostos nem atributos.
	var pe := "E" if hash("perna|%s" % sem) % 100 < (65 if mao == "E" else 16) else "D"
	var build := _build(sem, tipo, forte, key, sexo == "f", genes)
	musculo = clampf(musculo + float(build["massa"]), 0.24, 1.0)
	gordura = clampf(gordura + float(build["reserva"]), 0.06, 0.90)
	var person := {
		"nome": names[0], "sobrenome": names[1], "pais": cod, "sexo": sexo, "forca": clampf(forca, 0.3, 1.0), "eu": false,
		"num": num, "semente": sem, "mao": mao, "pe": pe, "traco": TRACOS[ra.randi() % TRACOS.size()], "tipo": tipo, "modalidade": forte, "prova_id": event_id,
		"spec": {
			"sexo": sexo, "idade": idade, "altura": snappedf(altura, 0.01 if Physique.WEIGHT_CLASSES.has(event_id) else 0.001),
			"musculo": musculo, "gordura": gordura, "porte": build,
			"etnia": mix["shape"], "pele": "#" + tone.to_html(false), "cabelo": style[0], "luzes": style[1], "cabelo_cor": "#" + cor.to_html(false), "barba": barba,
			"barba_tipo": estilo, "barba_comp": comp, "barba_cor": "#" + cor_barba.to_html(false), "olhos": ey[ra.randi() % ey.size()], "genes": genes,
			"retrato": _portrait(sem),
			"sobrancelha": snappedf(ra.randf_range(0.0, 1.0), 0.01),
			# marcas do rosto: sardas (pele clara), barba por fazer, duas pintas e lábios mais ou menos corados
			"sardas": snappedf(ra.randf_range(0.35, 1.0), 0.01) if ra.randf() < (0.22 if tone.get_luminance() > 0.5 else 0.03) else 0.0,
			"barba_rala": snappedf(ra.randf_range(0.25, 0.75), 0.01) if sexo == "m" and barba <= 0.0 and ra.randf() < 0.55 else 0.0,
			"pintas": [snappedf(ra.randf_range(-0.055, 0.055), 0.001), snappedf(ra.randf_range(-0.075, 0.03), 0.001), snappedf(ra.randf_range(-0.05, 0.05), 0.001), snappedf(ra.randf_range(-0.07, 0.045), 0.001), 1.0 if ra.randf() < 0.45 else 0.0],
			"cicatriz": snappedf(rn.randf_range(0.02, 1.0), 0.001) if rn.randf() < 0.09 else 0.0,
			"palpebra": snappedf(clampf(rn.randfn(0.18, 0.05), 0.06, 0.32), 0.01),
			"labio": snappedf(ra.randf_range(0.0, 1.0), 0.01),
		},
	}
	Looks.apply(person.spec, g, c, sem, forte)
	_finish_look(person.spec, sem)
	Physique.weigh_in(person.spec,event_id,sem)
	Physique.calibrate(person.spec,key,event_id)
	return person


## Alternativas da mesma família de corte, disponíveis igualmente para todos os países.
const CUT_VARIANTS := {
	"curto2":"ivy", "afro":"afro_lateral", "crespo_alto":"topo_plano", "curto3":"frances", "topete":"quiff",
	"cacheado":"cachos_laterais", "chanel":"chanel_a", "ondulado":"shag", "longo":"camadas", "coque":"coque_leque"
}
const SALON := {
	"degrade":"taper_baixo", "curto1":"taper_baixo", "curto2":"risca_curva", "topete":"risca_curva",
	"curto3":"franja_partida", "cortina":"franja_partida", "crespo_curto":"afro_taper",
	"crespo_fade":"afro_taper", "afro":"afro_taper", "cacheado":"cachos_moicano", "burst":"cachos_moicano",
	"chanel":"bob_curto", "chanel2":"bob_curto", "bob_ondas":"bob_curto", "longo":"ondas_longas",
	"surf":"ondas_longas", "coque":"coque_no", "coque2":"coque_no",
	"rabo":"rabo_longo", "rabo_alto":"rabo_gomos", "tranca":"tranca_longa", "tranca2":"trancas_boxe",
	"trancas_duplas":"trancas_boxe", "nago_longo":"trancas_boxe"
}


## Acabamentos que qualquer pessoa pode ter. A base vem de Looks.
static func _finish_look(spec: Dictionary, sem: int) -> void:
	var style := RandomNumberGenerator.new()
	style.seed = sem + 331099
	var feminine: bool = spec["sexo"] == "f"
	spec["esmalte"] = style.randi_range(1, 8) if style.randf() < (0.43 if feminine else 0.032) else 0
	spec["piercing"] = style.randi_range(1, 3) if style.randf() < (0.28 if feminine else 0.075) else 0
	var cut := str(spec["cabelo"])
	if CUT_VARIANTS.has(cut) and style.randf() < 0.29:
		spec["cabelo"] = CUT_VARIANTS[cut]
	if not spec["barba_tipo"] in ["", "por_fazer"] and style.randf() < 0.22:
		var variants := BEARD_LENGTHS.keys()
		var beard := str(variants[style.randi_range(0, variants.size()-1)])
		spec["barba_tipo"] = beard
		spec["barba_comp"] = float(BEARD_LENGTHS[beard]) * style.randf_range(0.87, 1.13)
	# O acabamento alternativo respeita a curvatura e as cores já sorteadas.
	if spec.cabelo == cut and SALON.has(cut) and style.randf() < 0.28:
		spec.cabelo = SALON[cut]


# o traço de cada atleta: rótulo (m, f), o que faz antes da prova e como comemora (Athlete.fidget e celebrate)
const TRACO_TXT := {
	"calmo": ["Calmo", "Calma", "Espera a chamada com as mãos na cintura, sem pressa.", "Braços para cima e um aceno para a arquibancada."],
	"explosivo": ["Explosivo", "Explosiva", "Saltita e bate no peito para acordar o corpo.", "Comemora com um soco no ar. Na derrota, leva as mãos à cabeça."],
	"showman": ["De palco", "De palco", "Acena, pede barulho e aplaude a torcida.", "Ergue os braços e leva a mão ao peito."],
	"timido": ["Tímido", "Tímida", "Fica na sua, soltando os braços.", "Um soco no ar discreto e um aceno rápido."],
	"focado": ["Focado", "Focada", "Fecha os olhos e respira fundo.", "Braços para cima, depois aplaude os adversários."],
	"brincalhao": ["Brincalhão", "Brincalhona", "Acena para a câmera e saltita.", "Comemora rindo, com dedo para o céu e aplausos."],
	"frio": ["Frio", "Fria", "Mãos na cintura e olhar fixo à frente.", "Um soco no ar e pronto."],
	"emotivo": ["Emotivo", "Emotiva", "Aponta para o céu antes de competir.", "Leva as mãos à cabeça, sem acreditar, e desaba de emoção."],
}
## Falas de chegada, vitória e revanche. O traço vem do perfil, sem
## consumir os sorteios da prova nem mudar a habilidade do atleta.
const VOICE := {
	"calmo": ["Solto os ombros. O resto eu já treinei.", "Agora eu posso olhar o placar.", "Vou respirar um pouco e tentar de novo."],
	"explosivo": ["Preciso me mexer ou eu explodo!", "Eu ainda tenho gás pra mais uma!", "Quando é a próxima?"],
	"showman": ["Quero ouvir a última fileira!", "Essa foi pra quem veio torcer!", "A torcida merece uma revanche."],
	"timido": ["Minha família tá ali na frente.", "Minha mãe vai querer ouvir cada detalhe.", "Na próxima eu olho menos pro placar."],
	"focado": ["Já repeti cada movimento de olhos fechados.", "Deu certo. Vou anotar o que fiz.", "Já sei o que vou mudar."],
	"brincalhao": ["Prometi uma piscada pra câmera.", "Agora a foto vai ficar boa!", "Vale melhor de três?"],
	"frio": ["Já estudei a concorrência.", "Era o resultado que eu vim buscar.", "Quero ver o replay."],
	"emotivo": ["Penso em quem me trouxe até aqui.", "Meu primeiro técnico precisa ver isso!", "Dói perder. Me dá um minuto."],
}


static func quote(p: Dictionary, moment: int, ev: Dictionary = {}) -> String:
	var lines: Array = VOICE.get(str(p.get("traco", "")), VOICE["calmo"])
	if moment == 0:
		return str(Story.story(p, ev, lines)["fala"])
	return Story.reply(p, moment, lines)


const MESES := ["janeiro", "fevereiro", "março", "abril", "maio", "junho", "julho", "agosto", "setembro", "outubro", "novembro", "dezembro"]
static var _cities: Dictionary = {}


## Perfil de um atleta, tirado sempre dos mesmos sorteios (a semente dele): idade, nascimento, cidade, medidas,
## mão boa, jeito, ritual, comemoração, experiência e uma curiosidade. Linhas prontas para a tela em "linhas".
## Com passado, a ficha traz também a carreira nesta prova (Historico): títulos, marcas, clube e a linha do tempo.
static func profile(p: Dictionary, ev: Dictionary = {}, passado := true) -> Dictionary:
	if _cities.is_empty():
		_cities = DB.read("cidades").get("cidades", {"": []})
	var sp: Dictionary = p.get("spec", {})
	var rg := RandomNumberGenerator.new()
	rg.seed = Story.identity(p) + 4242
	var fem := str(p.get("sexo", "m")) == "f"
	var idade := int(sp.get("idade", 25))
	var mes := rg.randi_range(0, 11)
	var dia := rg.randi_range(1, 28)
	var ano := int(p.get("no_ano", 2028)) - idade - (1 if mes > 6 else 0)        # os Jogos são em julho de 2028; na carreira vale o ano da temporada
	var h := float(sp.get("altura", 1.75))
	var peso := Physique.weight_kg(sp, fem)
	var cs: Array = _cities.get(str(p.get("pais", "")), [])
	var cidade := str(cs[rg.randi() % cs.size()]) if not cs.is_empty() else str(country(str(p.get("pais", "BRA")))["nome"])
	var tr: Array = TRACO_TXT.get(str(p.get("traco", "calmo")), TRACO_TXT["calmo"])
	var carreira: Dictionary = Historico.de(p, ev) if passado else {}
	var jogos: int = (carreira.get("jogos", []) as Array).size() + 1
	var forca := float(p.get("forca", 0.6))
	var estrelas := clampi(int(round(1.0 + (forca - 0.42) / 0.5 * 4.0)), 1, 5)
	var lines: Array = VOICE.get(str(p.get("traco", "")), VOICE["calmo"])
	var story := Story.story(p, ev, lines)
	var mao := ("Canhot" if str(p.get("mao", "D")) == "E" else "Destr") + ("a" if fem else "o")
	var out := {
		"nome": full(p), "pais": str(country(str(p.get("pais", "BRA")))["nome"]), "idade": idade, "nascimento": "%d de %s de %d" % [dia, MESES[mes], ano],
		"cidade": cidade, "altura": h, "peso": peso, "mao": mao, "jeito": str(tr[1 if fem else 0]), "ritual": str(tr[2]), "comemora": str(tr[3]),
		"jogos": jogos, "estrelas": estrelas, "carreira": carreira,
	}
	out.merge(story)
	out["linhas"] = [
		["Idade", "%d anos · %s" % [idade, out["nascimento"]]],
		["De", "%s, %s" % [cidade, out["pais"]]],
		["Medidas", ("%.2f m · %d kg · %s" % [h, peso, mao.to_lower()]).replace(".", ",")],
		["Jogos", "Estreia nos Jogos" if jogos == 1 else "%dª participação nos Jogos" % jogos],
		["Carreira", str(carreira.get("texto", ""))],
		["Jeito", out["jeito"]],
		["Antes da prova", out["ritual"]],
		["Comemoração", out["comemora"]],
		["Curiosidade", story["curiosidade"]],
		["História", story["bio"]],
		["Motivação", story["motivacao"]],
		["Técnica", story["tecnica"]],
	]
	return out


## Preferência tática persistente. Um mesmo atleta pode arriscar na
## piscina e poupar na pista. O temperamento só inclina essa decisão.
## Não usa força, aparência nem o gerador aleatório da competição.
static func preference(p: Dictionary, ev: Dictionary) -> float:
	var key := Story.discipline(p, ev)
	var draw := hash("plano/%d/%s" % [Story.identity(p), key]) % 10
	match str(p.get("traco","")):
		"explosivo", "showman": draw += 1
		"calmo", "frio": draw -= 1
	return -1.0 if draw < 3 else (1.0 if draw >= 7 else 0.0)


static func full(p: Dictionary) -> String:
	return "%s %s" % [p["nome"], p["sobrenome"]]


## Nome curto de placar: "Souza" (ou "J. Souza" se longo couber).
static func short(p: Dictionary) -> String:
	return "%s. %s" % [str(p["nome"]).left(1), p["sobrenome"]]
