extends RefCounted
## Resposta entre trocas. Tudo é relativo à frente do próprio atleta.
## O motor decide quem ganha o espaço. Aqui se escolhe como chegar lá.
const Duel := preload("res://scripts/ui/fight2d/duel_space.gd")

# x = aproximação observada, y/z/w = proteção do rosto, costela e perna.
# Vetores por valor para que o replay não compartilhe a memória da luta.
var guard: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
var cadence := Vector2.ONE
var advance := Vector2.ZERO
var lane := 0.0
var trapped := Vector2.ZERO
var _notice := Vector2.ZERO
var _danger: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _turn := Vector2.ZERO
# O acerto gera proteção imediata. A repetição de alvo cria uma
# preferência mais duradoura, independente do último impacto.
var _last := Vector2i(-1, -1)
var _since := Vector2.ZERO
var _pattern: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]


func reset() -> void:
	_notice = Vector2.ZERO
	_turn = Vector2.ZERO
	_danger.fill(Vector3.ZERO)
	_last = Vector2i(-1, -1)
	_since = Vector2.ZERO
	_pattern.fill(Vector3.ZERO)
	guard.fill(Vector4.ZERO)
	trapped = Vector2.ZERO
	advance = Vector2.ZERO
	cadence = Vector2.ONE
	lane = 0.0


## Só é chamado pelo registro do contato. Um desvio limpo abre um ângulo
## para a saída, sem disparar a mesma proteção de um golpe absorvido.
func observe(b: Dictionary) -> void:
	if b.get("type") != "golpe" or b.get("pos") != "solto":
		return
	var side := int(b.get("side", -1))
	if side not in [0, 1]:
		return
	var other := 1 - side
	var defense := String(b.get("def", ""))
	var power := 0.0
	if b.get("hit", false):
		var quality := clampf(float(b.get("quality", 0.55)), 0.0, 1.0)
		var recoil := clampf(float(b.get("recoil", 0.28)), 0.0, 1.0)
		power = 0.46 + 0.32 * quality + 0.22 * recoil
		if b.get("impact_kind") == "glance":
			power *= 0.54
	elif defense in ["cover", "block", "check", "parry", "guard", "shell"]:
		power = 0.24
	elif defense in ["slip", "roll", "duck", "esquiva"]:
		_turn[other] = 1.0
	if power == 0.0:
		return
	var zone := String(b.get("z", "head"))
	var index := 2 if zone in ["leg","legs"] else (1 if zone == "body" else 0)
	var pattern := _pattern[other]
	if _last[other] == index:
		var rhythm := 1.0 - smoothstep(0.60, 2.15, _since[other])
		pattern[index] += (1.0 - pattern[index]) * (0.42 + 0.48 * power) * rhythm
	else:
		# Ao mudar de andar, uma guarda muito comprometida se desfaz.
		pattern *= 0.41
	_pattern[other] = pattern
	_last[other] = index
	_since[other] = 0.0
	var risk := _danger[other]
	# As duas mãos ainda podem proteger linhas diferentes após um 1-2.
	risk[index] += (1.0 - risk[index]) * power
	_danger[other] = risk


## Expectativa antes de o alvo ficar claro. Só entram os contatos já vistos
## e a condição de quem defende. Os três eixos são cabeça, corpo e perna.
## W indica quão cedo o atleta consegue ler a saída do outro.
func anticipate(i: int, r: Rig2D, plan: Duel, fatigue: float) -> Vector4:
	var vision := clampf(0.58*r.swelling + 0.54*r.residual, 0.0, 1.0)
	var alert := clampf(0.23 + 0.85*plan.reading[i] - 0.32*fatigue - 0.36*vision, 0.0, 1.0)
	var bias := _pattern[i] * (0.42 + 0.58*alert)
	var habit := _danger[i] * 0.55 + (Vector3.ONE - _danger[i]*0.55) * bias
	# Elevar a guarda deixa a costela mais exposta. Uma única mudança
	# de peso não pode proteger todas as alturas de uma vez.
	habit /= maxf(1.0, habit.x + habit.y + habit.z)
	return Vector4(habit.x, habit.y, habit.z, alert)


func tick(dt: float, st: Dictionary, rigs: Array, plan: Duel, velocity: Array, strain: Array,
		wall_side: float, free: bool) -> void:
	var a: Rig2D = rigs[0]
	var b: Rig2D = rigs[1]
	var delta := Vector2(b.px - a.px, float(b.pose.get("orbit",0.0)) - float(a.pose.get("orbit",0.0)))
	var distance := delta.length() / maxf(0.65, 0.5 * (a.height_k + b.height_k))
	var near := 1.0 - smoothstep(4.2, 6.8, distance)
	var space := wall_side if st.cage else float(st.get("space",0.0))
	var route := 0.0
	for i in 2:
		var r: Rig2D = rigs[i]
		var side := 1.0 if i == 0 else -1.0
		var tired := float(strain[i])
		var recovery := 1.0 / (1.2 + 0.64 * tired)
		_danger[i] *= exp(-dt * recovery)
		_turn[i] *= exp(-dt * 1.65)
		# O quadril do rival é a referência, não a mão que ainda pode fintar.
		# Duas etapas amortecidas separam a leitura da resposta do corpo.
		var closing := -side * float(velocity[1-i])
		var pressure := maxf(0.0, -side * plan.pressure)
		var push := maxf(0.0, side * plan.pressure)
		var approach := smoothstep(0.19, 2.35, closing) * (0.49 + 0.51 * near)
		var target := clampf(approach + pressure * (0.29 + 0.32 * near), 0.0, 1.0)
		var delay := 0.19 - 0.095 * plan.reading[i] + 0.115 * tired + 0.038 * r.winded
		var feedback := 1.0 - exp(-dt * 2.0 / delay)
		_notice[i] = lerpf(_notice[i], target if free else 0.0, feedback)
		_since[i] += dt
		# A medição cessa durante cada golpe, mas a leitura da série
		# continua até a troca acabar ou até a luta ir para o clinch.
		_pattern[i] *= exp(-dt * 0.62)
		if _since[i] >= 2.15:
			_last[i] = -1
		var hit := _danger[i]
		var adapt := (0.28 + 0.59 * plan.reading[i]) * (0.61 + 0.39 * near) * (1.0 - 0.44 * tired)
		hit += (Vector3.ONE - hit) * _pattern[i] * adapt
		var aim := Vector4(_notice[i],hit.x,hit.y,hit.z) if free else Vector4.ZERO
		guard[i] = guard[i].lerp(aim, feedback)
		var alarm := guard[i]
		var cover := maxf(alarm.y, alarm.z)
		# Ante a parede, recuar em linha reta deixa de ser opção. A troca
		# de iniciativa não troca automaticamente quem está preso.
		var wall := smoothstep(0.48, 0.90, -side * space)
		trapped[i] = wall
		var mobility := plan.mobility[i] * (1.0 - 0.53 * alarm.w)
		var outside := clampf(0.49 + plan.preferred[i], 0.09, 0.94)
		var edge := clampf(side * float(st.get("angle",0.0)), -1.0, 1.0)
		var give := alarm.x * (0.15 + 0.55 * outside) + cover * 0.53 + alarm.w * 0.26
		var pursuit := push * (1.0 - cover) * (1.0 - near) * (0.65 - 0.28 * outside)
		var step := (pursuit - give * (1.0 - wall)) * mobility
		advance[i] = lerpf(advance[i], step if free else 0.0, 1.0 - exp(-7.6 * dt))
		# Quem esquiva primeiro planta o pé de fora, depois fecha a base.
		# Se o rival fecha a saída, a passada fica mais curta.
		var escape := wall * (0.36 * alarm.x + 0.62 * cover) + 0.39 * _turn[i]
		route = maxf(route, escape * mobility * (0.71 + 0.39 * edge) * r.style_motion.gait.w)
		var pace := 1.0 + 0.16 * push * (1.0 - near) + 0.18 * escape - 0.29 * alarm.w - 0.21 * cover
		cadence[i] = lerpf(cadence[i], clampf(pace,0.65,1.22) if free else 1.0, 1.0 - exp(-5.1 * dt))
	lane = lerpf(lane, minf(route, 0.65) if free else 0.0, 1.0 - exp(-6.4 * dt))
