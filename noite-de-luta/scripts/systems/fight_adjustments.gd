extends RefCounted
## Memória de um atleta durante um combate. Só entram ações concluídas,
## a sensação de esforço do próprio lado e as escolhas do seu córner.
## x = cabeça, y = tronco, z = pernas. Tudo usa o relógio da luta.

const PRIOR := Vector3(0.56, 0.23, 0.21)
var attempts := Vector3.ZERO
var hits := Vector3.ZERO
var counters := 0.0
var missed_shots := 0.0
var load := 0.0
var fatigue_limit := 0.0
var opening := 0.0
var rate := 1.0
var guard := Vector3.ZERO
var target := Vector3.ONE
var prepare := 0.0
var caution := 0.0
var breather := 0.0
var pressure := 0.0
var next_read := 0.0
## Preferências calculadas uma vez com a ficha desta noite. Os ajustes
## de curto prazo abaixo dependem só das respostas que o atleta viu.
var lead := 0.0
var cut := 0.0
var tie := 0.0
var probes := 0.0
var refused := 0.0
var frames := 0.0
var _last_call := ""
var _next_call := 0.0


func style(traits: Dictionary, span: float, jab: float, clinch: float, movement: float) -> void:
	var long_game := maxf(float(traits.get("blitz", 0.0)), float(traits.get("counter", 0.0)))
	var fence := float(traits.get("cage", 0.0))
	var chain := float(traits.get("chain", 0.0))
	var inside := maxf(fence, maxf(float(traits.get("throws", 0.0)), float(traits.get("plum", 0.0))))
	# Um atleta de fora mede para manter a ponta do golpe. Quem emenda
	# a queda também usa a mão da frente para provocar uma guarda alta.
	lead = clampf(0.28 + 0.41 * long_game + 0.18 * chain + 0.23 * span + (jab - 65.0) / 97.0, 0.0, 1.0)
	cut = clampf(0.12 + 0.61 * fence + 0.28 * chain + 0.32 * float(traits.get("volume", 0.0))
			+ (movement - 60.0) / 115.0 - 0.19 * long_game, 0.0, 1.0)
	tie = clampf(0.10 + 0.70 * inside + 0.15 * chain + (clinch - 62.0) / 90.0, 0.0, 1.0)


## Repetir a mesma extensão expõe o tempo da volta. Uma leitura errada
## pesa por algumas trocas e perde força ao variar o ataque.
func probe_risk() -> float:
	return 0.58 * smoothstep(1.1, 3.2, probes) + 0.42 * smoothstep(0.85, 2.1, refused)


func probe_rate(distance: int) -> float:
	if distance >= 2:
		return 0.0
	return (0.035 + 0.15 * lead + 0.06 * prepare) * (1.0 if distance == 0 else 0.62) * (1.0 - 0.82 * probe_risk())


static func line(zone: String) -> int:
	return 0 if zone == "head" else (1 if zone == "body" else 2)


func strike(zone: String, landed: bool, counter: bool) -> void:
	var idx := line(zone)
	attempts[idx] += 1.0
	if landed:
		hits[idx] += 1.0
		if counter:
			counters += 1.0


## Uma entrada negada e a emenda que vem logo depois são uma sequência.
## Se a emenda resolve, o atleta não conclui que o caminho está fechado.
func takedown(success: bool, isolated: bool) -> void:
	if success:
		missed_shots *= 0.20
	elif isolated:
		missed_shots = minf(4.0, missed_shots + 1.0)


## Custo de insistir em explosões sem recuperar a respiração. Dez jabs
## espaçados e a mesma carga despejada em duas rajadas deixam marcas
## diferentes. O custo inicial já leva em conta cardio e altitude.
func spend(cost: float, effort: float) -> float:
	var burst := smoothstep(0.24, 0.83, effort)
	load = minf(1.0, load + cost * (2.9 + 6.2 * burst))
	var extra := cost * burst * (0.052 + 0.148 * load)
	fatigue_limit = minf(0.12, fatigue_limit + extra)
	return cost + extra


## A esquiva curta permite tomar a iniciativa antes que o rival se
## recomponha. Cobrir-se ou recuar demais não cria a mesma janela.
func defend(defense: String) -> void:
	if defense in ["parry", "slip", "roll", "check"]:
		opening = minf(1.0, opening + 0.58)
	else:
		opening *= 0.30


func decay(dt: float, standing: bool) -> void:
	opening = opening * exp(-dt / 8.0) if standing else 0.0
	var keep := exp(-dt / 68.0)
	probes *= exp(-dt / 36.0)
	refused *= keep
	frames *= keep
	attempts *= keep
	hits *= keep
	counters *= keep
	missed_shots *= exp(-dt / 108.0)
	load *= exp(-dt / (34.0 if standing else 49.0))


func interval() -> void:
	# A instrução muda e o esforço agudo baixa. Parte da memória
	# permanece, mas um padrão velho perde valor no novo assalto.
	probes = 0.0
	refused *= 0.4
	frames *= 0.4
	attempts *= 0.58
	hits *= 0.58
	counters *= 0.37
	missed_shots *= 0.51
	load *= 0.19
	opening = 0.0
	guard *= 0.39
	next_read = 0.0
	_last_call = ""
	_next_call = 0.0


## O córner altera a orientação imediatamente. Continuam valendo os
## lances que o atleta viu e a carga que acumulou sob a orientação antiga.
func reset_plan() -> void:
	target = Vector3.ONE
	prepare = 0.0
	caution = 0.0
	breather = 0.0
	pressure = 0.0
	rate = 1.0
	next_read = 0.0


## A guarda prioriza a linha que chega com frequência acima da habitual.
## O espaço que fecha ali fica disponível em outros alvos. A contagem
## mínima impede que uma única finta ou um único chute decida a defesa.
func read_guard(incoming: Vector3, skill: float) -> void:
	var total := incoming.x + incoming.y + incoming.z
	var evidence := smoothstep(3.2, 10.0, total)
	var shift := incoming / maxf(total, 0.01) - PRIOR
	var excess := Vector3(maxf(0.0, shift.x), maxf(0.0, shift.y), maxf(0.0, shift.z))
	var commitment := excess * (0.135 * evidence * skill)
	# Cada região defendida exige deslocamento das mãos ou da base.
	var open := Vector3.ONE * (commitment.x + commitment.y + commitment.z) * 0.39
	guard = open - 1.39 * commitment


func read_attack(skill: float) -> void:
	# Três tentativas neutras por alvo suavizam amostras pequenas.
	# A referência acompanha a precisão que o próprio atleta está tendo.
	var total := attempts.x + attempts.y + attempts.z
	var accuracy := (hits.x + hits.y + hits.z + 1.68) / (total + 4.0)
	var change := (hits - attempts * accuracy) / (attempts + Vector3.ONE * 3.0)
	var confidence := smoothstep(3.0, 9.0, total) * skill
	target = Vector3.ONE + change.clampf(-0.23, 0.23) * (1.75 * confidence)


## As decisões são revistas em pausas, nunca no meio de uma sequência.
## O adversário é observado por golpes e respostas, sem ler seus atributos,
## nível de gás, plano reservado ou cartão dos juízes.
func assess(time: float, plan: Dictionary, enemy_attempts: Vector3, enemy_counters: float,
		skill: float, gas: float, urgency: float, traits: Dictionary) -> void:
	if time < next_read:
		return
	next_read = time + lerpf(16.0, 8.0, skill)
	read_guard(enemy_attempts, skill)
	if int(plan.alvo) == 0:
		read_attack(skill)
	var wrestling := maxf(float(traits.get("chain", 0.0)), float(traits.get("throws", 0.0)))
	var volume := float(traits.get("volume", 0.0))
	var counter := float(traits.get("counter", 0.0))
	var stubborn := 0.81 if int(plan.postura) == 2 else 1.0
	caution = smoothstep(0.66, 2.76, enemy_counters) * skill * stubborn
	prepare = smoothstep(0.86, 2.47, missed_shots) * skill if int(plan.jogo) > 0 else 0.0
	# Com o rival acertando contras, vale quebrar o ritmo. Na busca
	# do desfecho o lutador aceita o risco e a despesa adicional.
	var urgent := clampf(urgency, 0.0, 1.0)
	var spent := smoothstep(0.27, 0.71, load) * (1.0 - 0.27 * volume)
	breather = maxf(spent, 1.0 - smoothstep(0.18, 0.49, gas)) * skill * (1.0 - 0.88 * urgent)
	breather *= 0.75 if int(plan.ritmo) == 2 else 1.0
	var exposed := smoothstep(1.10, 4.2, hits.y) * (1.0 - caution)
	pressure = exposed * skill * smoothstep(0.3, 0.76, gas) * (1.0 - breather)
	pressure *= (0.60 + 0.39 * volume) if int(plan.postura) != 0 else 0.23
	rate = 1.0 - 0.117 * breather - (0.035 + 0.033 * counter) * caution * (1.0 - urgent)
	rate += 0.176 * pressure - 0.026 * prepare * wrestling


func shot_weight(linked: bool, clinch: bool) -> float:
	if linked or clinch:
		return 1.0 + prepare * (0.39 if linked else 0.26)
	return 1.0 - 0.47 * prepare


## Varia a duração do gesto já decidido. O relógio da simulação não
## depende da transmissão e o recorte gravado recebe o mesmo sinal.
func gesture_time(counter: bool) -> float:
	var hesitate := 0.064 * caution if not counter else 0.0
	var response := opening * (0.102 if counter else 0.044)
	return 1.0 + 0.082 * breather + hesitate - response - 0.058 * pressure


## Um aviso por mudança relevante. A transmissão não usa o sorteio da luta.
func cue(time: float) -> String:
	if time < _next_call:
		return ""
	var key := ""
	if prepare > 0.33:
		key = "%s passa a preparar a queda com os golpes depois de ter as entradas barradas."
	elif caution > 0.37:
		key = "%s quebra o ritmo para escapar dos contragolpes."
	elif breather > 0.39:
		key = "%s diminui o volume para recuperar o fôlego."
	elif guard.z < -0.035:
		key = "%s firma a base para bloquear os chutes baixos."
	elif guard.y < -0.035:
		key = "%s fecha os cotovelos para proteger o corpo."
	elif guard.x < -0.032:
		key = "%s sobe a guarda depois da insistência nos golpes na cabeça."
	elif pressure > 0.42:
		key = "%s vê os golpes no corpo entrando e aperta o ritmo."
	if key == _last_call:
		return ""
	if not key.is_empty():
		_last_call = key
		_next_call = time + 76.0
	return key
