extends RefCounted
## O córner observa o que passou, o que foi defendido e o que provocou
## resposta limpa. A memória pertence ao combate, nunca ao cadastro.
## Os índices agrupam variações que exibem a mesma entrada ao adversário.
enum { JAB, CROSS, ARC, LOW, INSIDE, BODY_KICK, HIGH_KICK, FRONT, SHORT, COUNT }
const DefenseRead := preload("res://scripts/systems/defense_read.gd")
var habits := DefenseRead.new()
var tries := PackedFloat32Array()
var hits := PackedFloat32Array()
var punished := PackedFloat32Array()
var bias := PackedFloat32Array()
var opposite := false
var strain := 0.0
var last := -1
var high := 0.0
var low := 0.0
var reversed := false
var withdrew := false
var chained := false
var prepared := 0
var improvised := 0
var kick_entries := 0
var previous_td := ""
var stuffed := {}
var _time := 0.0
# Por família de entrada, qual alvo o rival procurou em seguida.
var previous := -1
var follows := {}


func prediction() -> Vector2:
	var evidence: Vector3 = follows.get(previous, Vector3.ZERO)
	var total := evidence.x + evidence.y + evidence.z
	if total < 1.5:
		return Vector2.ZERO
	var target := evidence.max_axis_index()
	var certainty := smoothstep(0.47, 0.92, evidence[target] / total)
	return Vector2(target, certainty * smoothstep(1.2, 3.0, total))


func follow(line: int) -> void:
	var evidence: Vector3 = follows.get(previous, Vector3.ZERO)
	evidence *= 0.78
	evidence[line] += 1.0
	follows[previous] = evidence


func _init() -> void:
	for series: PackedFloat32Array in [tries, hits, punished, bias]:
		series.resize(COUNT)
	bias.fill(1.0)


static func family(kind: String, data: Dictionary) -> int:
	if kind.begins_with("jab"):
		return JAB
	if kind.begins_with("direto"):
		return CROSS
	if data.skill == "chutes":
		if data.zone == "legs":
			if kind in ["chute_interno", "chute_baixo_dentro", "chute_panturrilha_interno"]:
				return INSIDE
			return LOW
		if kind.begins_with("chute_frontal") or kind.begins_with("chute_lateral"):
			return FRONT
		return BODY_KICK if data.zone == "body" else HIGH_KICK
	return SHORT if data.skill == "clinch" else ARC


## Só a intenção da troca é descartada. O próximo jab não pode herdar
## uma brecha criada vários segundos antes ou antes de um clinch.
func start() -> void:
	last = -1
	high = 0.0
	low = 0.0
	reversed = false
	withdrew = false
	chained = false


func observe(weapon: int, zone: String, landed: bool, defense: String, counter: bool) -> void:
	tries[weapon] += 1.0
	if landed:
		hits[weapon] += 1.0
	if counter:
		return
	# Uma mão que força a guarda alta pode esconder a queda mesmo
	# sem pontuar. Um golpe no vazio não tem esse efeito.
	var contact := 1.0 if landed else (0.85 if defense in ["block", "cover", "parry", "check"] else 0.0)
	withdrew = defense in ["back", "lean", "legback"]
	var was_kick := last >= LOW and last <= FRONT
	chained = was_kick and weapon <= ARC and low > 0.30 and contact > 0.0
	last = weapon
	high *= 0.52
	low *= 0.60
	if zone == "head":
		high = maxf(high, contact)
	else:
		low = maxf(low, contact)
	reversed = defense in ["slip", "roll"]


func punish() -> void:
	if last >= 0:
		punished[last] += 1.0


func rest() -> void:
	start()
	_time = 0.0
	previous_td = ""
	previous = -1
	for family_id: int in follows:
		follows[family_id] *= 0.68
	for i in COUNT:
		tries[i] *= 0.59
		hits[i] *= 0.59
		punished[i] *= 0.51
	for k: String in stuffed:
		stuffed[k] *= 0.55


## As ações recentes pesam mais. O primeiro erro isolado ainda não é um
## padrão. Nenhuma preferência fornece bônus de acerto ou de dano.
func review(time: float, skill: float, open: bool, fatigue: float, danger: float, urgency: float) -> void:
	var retain := exp(-maxf(0.0, time - _time) / 91.0)
	_time = time
	opposite = open
	var need := 1.0 - 0.74 * clampf(urgency, 0.0, 1.0)
	strain = clampf(fatigue * 0.76 + danger * 0.40, 0.0, 1.0) * need
	for i in COUNT:
		tries[i] *= retain
		hits[i] *= retain
		punished[i] *= retain
		var confidence := smoothstep(1.0, 4.5, tries[i]) * skill
		var effective := (hits[i] - 0.42 * tries[i] - 1.5 * punished[i] * need) / (3.0 + tries[i])
		bias[i] = clampf(1.0 + 1.50 * effective * confidence, 0.39, 1.39)
	# Bases opostas abrem o corredor do direto e do chute de trás.
	# Na mesma base é mais fácil cortar por fora a perna da frente.
	bias[CROSS] *= 1.30 if open else 1.0
	bias[BODY_KICK] *= 1.31 if open else 1.0
	bias[INSIDE] *= 1.42 if open else 0.91
	bias[LOW] *= 0.84 if open else 1.09
	bias[JAB] *= (0.86 if open else 1.09) * (1.0 + 0.56 * strain)
	bias[ARC] *= 1.0 - 0.30 * strain
	bias[HIGH_KICK] *= 1.0 - 0.54 * strain


## Serve às combinações da academia e às improvisadas. Sem confundir
## chance de tocar a guarda com vantagem de chegar nas pernas.
func entry(distance: int, gas: float, balance: float) -> float:
	if withdrew or reversed or last < 0 or (last >= LOW and last <= FRONT):
		return 0.0
	var screen := high + (0.22 if chained else 0.0)
	if distance == 0:
		screen *= 0.72
	return minf(1.0, screen) * smoothstep(0.12, 0.47, gas) * clampf(balance, 0.0, 1.0)


func feedback(tech: String, success: bool) -> void:
	previous_td = tech
	var value := float(stuffed.get(tech, 0.0))
	stuffed[tech] = maxf(-1.0, value - 1.3) if success else minf(3.0, value + 1.0)


func takedown_weight(tech: String, clinch: bool, cage: bool, skill: float) -> float:
	var value := float(stuffed.get(tech, 0.0))
	var w := 1.0 / (1.0 + 0.37 * skill * value)
	if clinch:
		if tech in ["corpo", "trip"]:
			w *= 1.43 if cage else 1.0
		elif tech in ["suplex", "levantamento"]:
			w *= 1.0 - 0.64 * strain
		if previous_td in ["duas_pernas", "baiana"] and tech in ["single", "trip"]:
			w *= 1.0 + 0.37 * skill
	elif tech in ["single", "single_baixa", "ankle_pick"]:
		w *= 1.43 if opposite else 0.96
	elif tech in ["duas_pernas", "baiana"]:
		w *= 0.91 if opposite else 1.22
	return w
