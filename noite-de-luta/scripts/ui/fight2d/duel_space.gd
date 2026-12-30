extends RefCounted
## Interpreta o espaço da luta em pé. O motor já escolheu a iniciativa,
## o golpe, o contato e a defesa. Aqui só se distribuem os passos para
## cumprir essa decisão. As unidades são as do esqueleto, não metros.

# Distância que cada escola procura em relação à faixa escolhida pelo motor.
const PREFERENCE := {
	"karate": 0.32, "tkd": 0.38, "capoeira": 0.29, "kick": 0.16,
	"boxe": -0.07, "thai": -0.09, "dutch": -0.18, "kyokushin": -0.22,
	"wrestler": -0.31, "judo": -0.27, "bjj": -0.18, "sambo": -0.23,
	"greco": -0.32, "sumo": -0.33,
}

var preferred := Vector2.ZERO
## Diferença útil de um braço. Cada U representa cerca de 22 cm.
var reach_edge := Vector2.ZERO
var reading := Vector2.ZERO
var mobility := Vector2.ONE
var alert := Vector2.ZERO
var pressure := 0.0
# x ajusta a distância, y desloca o centro da dupla e z modula a saída lateral.
var offset := Vector3.ZERO
var goal := Vector3.ZERO
# Quanto do caminho até o alcance é coberto por quem dispara o golpe.
var entry := 0.8
var miss_gap := 0.0
var evasion := 0.0
var reaction := 0.0
## Arco livre na medição e ângulo de saída depois do golpe, em U.
var measure := false
var exit_lane := 0.0


func configure(rigs: Array, fighters: Array) -> void:
	for i in 2:
		var r: Rig2D = rigs[i]
		var f: Fighter = fighters[i]
		var other: Fighter = fighters[1 - i]
		var reach := clampf(float(f.reach_cm - other.reach_cm) / 23.0, -1.0, 1.0)
		reach_edge[i] = clampf(float(f.reach_cm - other.reach_cm) / 44.0, -0.55, 0.55)
		var reach_skill := float(r.manner.get("range", 0.0))
		var entries := float(r.manner.get("level_change", 0.0))
		preferred[i] = clampf(float(PREFERENCE.get(r.family(), 0.0)) + 0.28 * reach + 0.10 * reach_skill - 0.09 * entries, -0.56, 0.56)
		reading[i] = clampf(0.34 + 0.18 * float(r.manner.get("read", 0.0)) + 0.006 * (f.a("qi") - 50.0), 0.10, 0.90)
	reset()


## Medir com a mão da frente exige mais passo de quem tem braço curto.
## Com o rival já à distância da luva freia antes e cede à ameaça.
func measure_step(i: int, forward: float, retreat: float, gap: float, middle: float) -> float:
	var clear := smoothstep(-0.95, 1.02, gap - middle - reach_edge[i])
	var approach := (0.63 - 0.42 * reach_edge[i]) * lerpf(0.26, 1.16, clear)
	var give := (0.37 + 0.24 * reach_edge[1-i]) * lerpf(1.32, 0.62, clear)
	return (approach * forward - give * retreat) * lerpf(0.55, 1.0, mobility[i])


func reset() -> void:
	offset = Vector3.ZERO
	goal = Vector3.ZERO
	alert = Vector2.ZERO
	mobility = Vector2.ONE
	pressure = 0.0
	_clear_entry()


func _clear_entry() -> void:
	entry = 0.8
	miss_gap = 0.0
	evasion = 0.0
	reaction = 0.0
	measure = false
	exit_lane = 0.0


## Memória curta de perigo. Só se registra no instante em que o placar
## incorpora a tentativa, inclusive ao adiantar a luta em modo texto.
func observe(b: Dictionary) -> void:
	if b.get("type") != "golpe" or b.get("pos") != "solto":
		return
	var a := int(b.side)
	if a < 0 or a > 1:
		return
	var d := 1 - a
	var threat := 0.0
	if b.get("hit", false):
		threat = 0.42 + 0.46 * clampf(float(b.get("quality", 0.5)), 0.0, 1.0)
		if b.get("z") in ["leg", "legs"]:
			threat *= 0.65
	elif b.get("def") in ["block", "cover", "check"]:
		threat = 0.19
	alert[d] = lerpf(alert[d], threat, 0.47)
	alert[a] *= 0.7


## Uma leitura por lance, sem amostrar o tempo ou a câmera. O ângulo
## positivo pertence ao lado 0, tal como em FightEngine._footwork.
func plan(b: Dictionary, rigs: Array, fuel: Array, hurt: Array) -> void:
	_clear_entry()
	if b.get("pos") != "solto" or not b.has("mover"):
		goal = Vector3.ZERO
		pressure = 0.0
		return
	for i in 2:
		var r: Rig2D = rigs[i]
		var gas := clampf(float(fuel[i]), 0.0, 1.0)
		var damage := 0.29 * r.leg_dmg + 0.22 * r.sting + 0.27 * float(hurt[i])
		mobility[i] = clampf((0.50 + 0.50 * gas - damage) / r.inertia, 0.24, 1.08)
	var m := clampi(int(b.mover), 0, 1)
	var d := 1 - m
	var direction := 1.0 if m == 0 else -1.0
	var wall := bool(b.get("cage", false))
	var space := float(b.get("space", 0.0))
	# A iniciativa pode inverter sem que os atletas troquem de lado.
	# Quem responde com as costas no alambrado continua junto à grade.
	if wall:
		space = signf(space) if absf(space) > 0.7 else direction
	var border := smoothstep(0.48, 0.86, direction * space)
	var cutting: bool = b.get("move") == "cortar"
	var pursuing: bool = b.get("move") == "recuar"
	var edge := clampf(direction * float(b.get("angle", 0.0)), -1.0, 1.0)
	var drive := (0.81 if cutting else (0.9 if pursuing else 0.24))
	drive += float(rigs[m].manner.press) * 0.10 + 0.17 * edge
	drive -= alert[m] * (0.20 + 0.31 * reading[m])
	pressure = direction * clampf(drive * mobility[m], 0.0, 1.0)
	# O atleta com a iniciativa dita a distância, até o adversário
	# ganhar o ângulo externo. Quem sentiu a última mão protege a saída.
	var share := clampf(0.60 + 0.20 * absf(pressure) + 0.19 * edge, 0.34, 0.86)
	var range_bias := lerpf(preferred[d], preferred[m], share)
	var retreat := (alert[d] + float(hurt[d])) * mobility[d] * (1.0 - border)
	range_bias += 0.29 * retreat + 0.15 * alert[m] - 0.32 * absf(pressure)
	var near := int(b.get("dist", 1)) == 2
	goal.x = clampf(range_bias, -0.53, 0.55) * (0.51 if near else 1.0)
	goal.y = (pressure * 0.86 + direction * 0.16 * retreat) * (1.0 - border)
	# Na grade o recuo vira pivô. Quando a saída está fechada, o atleta
	# acompanha o rival com passos curtos sem atravessar a grade.
	goal.z = clampf(0.28 * border * mobility[d] - 0.22 * edge + 0.24 * (mobility[d] - 1.0) - (0.19 * absf(pressure) if cutting else 0.0), -0.34, 0.38)
	# O adversário mais curto tenta ganhar a lateral da mão da frente.
	# Em bases opostas há mais espaço para disputar o pé de fora.
	var open_guard: bool = rigs[m].southpaw != rigs[d].southpaw
	goal.z += maxf(0.0, reach_edge[m]) * (0.31 if open_guard else 0.19) * mobility[d] * (1.0 - border)
	if b.get("type") not in ["golpe", "finta"]:
		return
	var a := clampi(int(b.get("side", 0)), 0, 1)
	var opponent := 1 - a
	var intercept := bool(b.get("ctr", false)) or b.has("intercept")
	# Quem intercepta deixa que a entrada do adversário cubra parte do
	# trajeto. Um alvo preso à grade nunca é puxado para o golpe.
	var trapped := smoothstep(0.48, 0.86, space if a == 0 else -space)
	entry = clampf(0.8 - 0.095 * reach_edge[a] + 0.12 * pressure * (1.0 if a == 0 else -1.0) + 0.07 * (mobility[a] - mobility[opponent]), 0.63, 0.93)
	if intercept:
		entry = clampf(0.51 + 0.18 * (1.0 - mobility[opponent]), 0.48, 0.69)
	entry = lerpf(entry, 1.0, trapped)
	measure = b.get("type")=="finta" and b.get("measure",false)
	# O lado da saída é o da disputa de espaço. A mão que pressiona
	# faz um corte mais curto. Quem circula abre a linha e repõe a
	# base fora do alcance, especialmente em guarda oposta.
	var bearing := float(b.get("lane",0.0))
	var outside := float(b.get("angle",0.0))*(1.0 if a==0 else -1.0)
	var wing := signf(bearing) if absf(bearing)>0.04 else signf(outside)
	var turn := 0.24 if cutting else (0.48 if pursuing else 0.63)
	turn *= clampf(1.0+0.32*outside+0.23*preferred[a],0.56,1.25)
	if open_guard:
		turn *= 1.13
	exit_lane = wing*turn*mobility[a]*(1.0-0.42*trapped)
	if b.get("type") == "finta":
		entry = 1.0 if b.get("ok", false) else lerpf(0.76, 1.0, trapped)
		miss_gap = 0.23 * mobility[opponent] * (1.0 - trapped) if b.get("ok", false) else 0.0
		return
	if b.get("hit", false):
		return
	var defense := String(b.get("def", ""))
	var freedom := mobility[opponent]
	# A esquiva só afasta quem realmente saiu da linha. Uma defesa na
	# luva ou na canela continua oferecendo um alvo de contato à IK.
	if defense in ["back", "legback"]:
		entry = 1.0
		miss_gap = (0.45 if defense == "back" else 0.25) * freedom * (1.0 - trapped)
		if b.get("step_back",false):
			# A faixa longa já desloca os dois. Quem deu o passo
			# para sair da linha conserva esse ganho na recomposição.
			miss_gap += 0.36*freedom*(1.0-trapped)
			exit_lane *= 0.69
	if defense not in ["slip", "roll", "duck", "lean", "esquiva", "back"]:
		return
	var lane := float(b.get("lane", 0.0))
	var side := signf(lane) if absf(lane) > 0.08 else (1.0 if rigs[opponent].southpaw else -1.0)
	var arc := 0.41 if defense in ["slip", "esquiva"] else (0.31 if defense == "roll" else 0.16)
	evasion = side * (1.0 if opponent == 0 else -1.0) * arc * (0.52 + 0.48 * freedom)
	reaction = clampf(0.28 - 0.16 * reading[opponent] + 0.24 * (1.0 - freedom), 0.09, 0.45)


func tick(dt: float, upright: bool) -> void:
	# Solução exponencial independente da taxa de quadros.
	offset = offset.lerp(goal if upright else Vector3.ZERO, 1.0 - exp(-5.8 * dt))


func lateral(phase: float, contact: float) -> float:
	if evasion == 0.0:
		return 0.0
	var start := reaction * contact
	var enter := smoothstep(start, contact, phase)
	var recover := smoothstep(contact + 0.04, minf(1.0, contact + 0.39 + 0.2 * reaction), phase)
	return evasion * enter * (1.0 - recover)
