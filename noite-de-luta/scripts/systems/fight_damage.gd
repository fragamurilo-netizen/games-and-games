class_name FightDamage
extends RefCounted
## Um retrato por lado no instante do lance, antes do trabalho do corner.
## Índices de exposição de 0 a 100, não são porcentagens de saúde nem volume em ml.
## A ordem é também o formato compacto que vai para a carreira.
enum { HEAD, BODY, LEGS, SWELL, CUT, FLOW, PEAK, BROW, CHEEK, NOSE, LIP, TREND, SOURCE }
const SITES := [Vector2(0.62, 0.38), Vector2(0.65, -0.12), Vector2(0.89, -0.27), Vector2(0.78, -0.49)]
const NAMES := ["Supercílio", "Maçã do rosto", "Nariz", "Lábio"]


## Distribui o corte sem consumir o sorteio da luta. Golpes retos atingem mais o nariz,
## os ascendentes o lábio, os arcos a região do olho. Cortes no mesmo ponto se somam.
static func location(kind: String, contacts: int) -> int:
	if kind.begins_with("cotovelada") or kind == "martelo":
		return 1 if contacts % 4 == 0 else 0
	if kind.begins_with("jab") or kind.begins_with("direto") or kind in ["soco", "superman"]:
		return 0 if contacts % 3 == 0 else 2
	if kind.begins_with("joelhada") or kind.begins_with("uppercut"):
		return 2 if contacts % 3 == 0 else 3
	return 1 if contacts % 2 == 0 else 0


## A marca local persiste depois de o fluxo estancar. Quatro índices
## independentes são guardados num inteiro nas gravações novas. Zero
## distingue pele sem marcas de uma fita antiga, que não tem o campo.
static func pack_marks(marks: Array) -> int:
	var value := 0
	for i in 4:
		value |= index_of(float(marks[i])) << (7 * i)
	return value


static func unpack_marks(value: int) -> Vector4:
	return Vector4(value & 127, (value >> 7) & 127, (value >> 14) & 127, (value >> 21) & 127) * 0.01


## Acúmulo local com saturação suave. A área do olho, o arco da
## sobrancelha, o nariz e a boca têm consequências visuais distintas.
static func contusion(st: Dictionary, site: int, energy: float, quality: float) -> void:
	var marks: Array = st.marks
	marks[site] = bruise(float(marks[site]), site, energy, quality)


static func bruise(previous: float, site: int, energy: float, quality: float) -> float:
	# A contusão cresce mais na maçã do rosto. O nariz tende a sangrar
	# mais, mas não fica com o mesmo hematoma de um contato na órbita.
	const RESPONSE := [1.05, 1.21, 0.80, 0.92]
	var dose := maxf(0.0, energy) * lerpf(0.074, 0.224, clampf(quality, 0.0, 1.0))
	return 1.0 - (1.0 - previous) * exp(-dose * float(RESPONSE[site]))


## Os quatro focos têm reservas independentes. Preservamos a proporção
## se a soma exceder o limite da transmissão. O total é sempre a soma
## dos canais exibidos, inclusive após um segundo corte em outra região.
static func reopen(sites: Array, flows: Array, site: int, energy: float, new_cut: float) -> float:
	const SUPPLY := [1.64, 1.31, 1.72, 1.19]
	sites[site] += new_cut
	var active := float(flows[site])
	var renewed := minf(0.22, float(sites[site]) * energy * 0.21) * (1.0 - active)
	flows[site] = minf(1.0, active + new_cut * float(SUPPLY[site]) + renewed)
	var total := 0.0
	for v: float in flows:
		total += v
	if total > 1.0:
		for j in 4:
			flows[j] /= total
	return minf(1.0, total)


static func dry(sites: Array, flows: Array, elapsed: float) -> float:
	var total := 0.0
	for site in 4:
		if flows[site] > 0.0:
			flows[site] = clot(flows[site], sites[site], site, elapsed)
			total += flows[site]
	return minf(1.0, total)


## A energia já inclui os efeitos do clinch ou do chão. O ponto
## atingido modula a perda de fôlego imediata.
static func breath_loss(kind: String, energy: float, quality: float) -> float:
	var scale := 1.0
	if kind.contains("figado") or kind.contains("plexo"):
		scale = 1.26
	elif kind.contains("peito"):
		scale = 0.68
	elif kind.contains("costela"):
		scale = 0.88
	return energy * scale * lerpf(0.11, 0.45, clampf(quality, 0.0, 1.0))


## Solução exata de fluxo decrescente com coagulação. O resultado é
## o mesmo em um intervalo longo de estudo e em vários trechos curtos.
static func clot(flow: float, severity: float, site: int, elapsed: float) -> float:
	if elapsed <= 0.0 or flow <= 0.0:
		return maxf(0.0, flow)
	var rate := (0.009 if site < 2 else 0.016) / (1.0 + severity)
	var offset := 0.00045 / rate
	return maxf(0.0, (flow + offset) * exp(-rate * elapsed) - offset)


static func index_of(value: float, scale: float = 1.0) -> int:
	return clampi(roundi(value * 100.0 / scale), 0, 100)


static func snapshot(st: Dictionary) -> Array:
	# Mesma referência dos golpes no corpo e na perna, do exame do olho e do corte.
	var cuts: Array = st["sites"]
	return [index_of(st["head"], 2.5), index_of(st["body"], 1.3), index_of(st["legs"], 1.5),
		index_of(st["swell"], 1.5), index_of(st["cut"], 1.05), index_of(st["bleed"]), index_of(st["peak"]),
		index_of(cuts[0]), index_of(cuts[1]), index_of(cuts[2]), index_of(cuts[3]), st["trend"].duplicate(), st["source"]]


## O pior foco domina a leitura. Os outros também pesam, sem saturar a barra três vezes.
static func overall(v: Array) -> int:
	var worst := maxi(v[HEAD], maxi(v[BODY], v[LEGS]))
	return mini(100, worst + roundi(0.2 * (int(v[HEAD]) + int(v[BODY]) + int(v[LEGS]) - worst)))
