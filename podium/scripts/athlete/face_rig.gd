class_name FaceRig
extends RefCounted
## O rosto de um atleta, quadro a quadro: para onde os olhos vão, quando pisca, o que ele sente e quanto se esforça.
##
## Tudo vira canais de 0 a 1, na ordem de FineHead.CHANNELS, que deformam pele, barba, dentes e língua juntos.
## Quem usa: Athlete.feel("feliz", 1.0, 3.0), Athlete.hurt(0.8), Athlete.say("vamos lá") e o humor de fundo `mood`.

const Bn := preload("res://scripts/athlete/bones.gd")

enum { PISCAR_E, PISCAR_D, ABERTOS, APERTA, TESTA_DENTRO, TESTA_FORA, FRANZIR, NARIZ, SORRISO_E, SORRISO_D, TRISTE, BOCA, APERTADOS, ESTICA, BICO, BOCHECHA, TOTAL }

## O que cada emoção faz no rosto. Valores no auge; a intensidade vem de fora.
const FEEL := {
	"feliz": {SORRISO_E: 1.0, SORRISO_D: 1.0, BOCHECHA: 0.7, APERTA: 0.4, BOCA: 0.16, ESTICA: 0.25},
	"euforia": {SORRISO_E: 1.0, SORRISO_D: 1.0, BOCHECHA: 0.8, APERTA: 0.45, BOCA: 0.55, ESTICA: 0.22, TESTA_FORA: 0.5, TESTA_DENTRO: 0.4},
	"garra": {FRANZIR: 0.7, NARIZ: 0.6, ESTICA: 0.7, BOCA: 0.55, APERTA: 0.6, BOCHECHA: 0.35},
	"concentrado": {FRANZIR: 0.42, APERTA: 0.32, APERTADOS: 0.30},
	"esforco": {FRANZIR: 0.85, APERTA: 0.85, NARIZ: 0.6, ESTICA: 0.75, BOCA: 0.22, BOCHECHA: 0.55},
	"dor": {FRANZIR: 0.9, APERTA: 1.0, NARIZ: 0.7, ESTICA: 0.6, BOCA: 0.35, BOCHECHA: 0.6, TESTA_DENTRO: 0.35, PISCAR_E: 0.55, PISCAR_D: 0.55},
	"exausto": {TESTA_DENTRO: 0.45, BOCA: 0.45, PISCAR_E: 0.28, PISCAR_D: 0.28, TRISTE: 0.15},
	"triste": {TESTA_DENTRO: 0.8, TRISTE: 0.7, FRANZIR: 0.25, PISCAR_E: 0.2, PISCAR_D: 0.2, APERTADOS: 0.2},
	"frustrado": {FRANZIR: 0.65, TRISTE: 0.45, APERTADOS: 0.65, APERTA: 0.35, BOCHECHA: 0.2},
	"ansioso": {TESTA_DENTRO: 0.5, TESTA_FORA: 0.15, APERTADOS: 0.4, ABERTOS: 0.25},
	"surpresa": {TESTA_DENTRO: 0.8, TESTA_FORA: 0.9, ABERTOS: 0.9, BOCA: 0.5},
	"emocionado": {TESTA_DENTRO: 0.75, SORRISO_E: 0.5, SORRISO_D: 0.5, APERTA: 0.5, BOCHECHA: 0.4, APERTADOS: 0.3},
	"sereno": {SORRISO_E: 0.14, SORRISO_D: 0.14},
}
## Expressões de um instante, que passam sem o atleta perceber.
const MICRO := [{TESTA_FORA: 0.45, TESTA_DENTRO: 0.35}, {APERTADOS: 0.75}, {SORRISO_E: 0.35}, {SORRISO_D: 0.35}, {NARIZ: 0.45, APERTA: 0.3},
	{FRANZIR: 0.55}, {BICO: 0.45}, {ESTICA: 0.4}, {TRISTE: 0.4, TESTA_DENTRO: 0.3}]
## Reação do corpo (Athlete.emote) que já diz o que o rosto sente.
const OF_EMOTE := {"bracos": ["euforia", 1.0], "punho": ["garra", 1.0], "aceno": ["feliz", 0.8], "aplauso": ["feliz", 0.45], "ceu": ["emocionado", 0.9],
	"dedo": ["feliz", 0.8], "peito": ["garra", 0.8], "lamento": ["frustrado", 0.9], "joelhos": ["exausto", 0.9], "cabeca": ["surpresa", 0.7],
	"medalha": ["emocionado", 0.8], "hino": ["sereno", 0.7],
	"placar": ["ansioso", 0.7], "beijo": ["feliz", 0.9], "rosto": ["emocionado", 1.0], "boca": ["surpresa", 1.0], "cruz": ["sereno", 0.8], "escudo": ["garra", 0.7],
	"ouvido": ["feliz", 0.7], "biceps": ["garra", 0.9], "namaste": ["sereno", 1.0], "reverencia": ["sereno", 0.8], "nuca": ["frustrado", 0.8], "chora": ["emocionado", 1.0],
	"danca": ["euforia", 0.8], "legal": ["feliz", 0.7], "paz": ["feliz", 0.9], "shaka": ["feliz", 0.9], "coracao": ["feliz", 1.0], "silencio": ["garra", 0.55]}
## Vogais: boca, bico, estica.
const VOWEL := {"a": [0.62, 0.0, 0.1], "e": [0.36, 0.0, 0.4], "i": [0.16, 0.0, 0.65], "o": [0.42, 0.65, 0.0], "u": [0.16, 0.95, 0.0]}
const CLOSED := "pbm"
const ACCENTS := {"á": "a", "â": "a", "ã": "a", "à": "a", "é": "e", "ê": "e", "í": "i", "ó": "o", "ô": "o", "õ": "o", "ú": "u"}
const PAIRS := {"ch":"x", "nh":"n", "lh":"l", "ss":"s", "rr":"r", "qu":"k"}

var val := PackedFloat32Array()    # canais mostrados
var _want := PackedFloat32Array()
var portrait_t := -1.0
var mood := "sereno"               # humor de fundo
var mood_k := 1.0
var _feel := ""
var _feel_k := 0.0
var _feel_t := 0.0                 # quanto ainda dura
var _feel_w := 0.0
var _reaction_age := 0.0
var _micro_duration := 0.0
var _surface_time := 0.0
var _away := 0.0
var _water := 0.0
var _spray := 0.0
var _phase := 0.0
var asym := 0.0                    # todo rosto é um pouco torto ao sorrir
var _tempo := 1.0
var _steady := 1.0
var _blink := 1.0                  # tempo até a próxima piscada
var _bt := -1.0                    # tempo dentro da piscada
var _half := false
var _micro: Dictionary = {}
var _micro_t := 4.0
var _micro_l := 0.0
var _vergence := 0.0
var _eye := Vector2.ZERO           # olhar em graus: x para a esquerda, y para cima (em relação à cabeça)
var _fix := Vector2.ZERO           # desvio da fixação atual
var _fix_t := 0.0
var _goal_was := Vector2.ZERO
var _tracking := false
var _lids_rest := Vector2.ZERO
var _last_pos := Vector3.ZERO
var _speed := Vector3.ZERO
var _accel := Vector3.ZERO
var _moving := false
var _cycle := 0.0
var _drive := 0.0
var _descent := 0.0
var _contact := 0.0
var _talk := ""                    # letras que faltam falar
var _talk_t := 0.0
var _duration := 0.0
var _accent := 0.0
var _tracking_velocity := Vector2.ZERO
var _tracked_point := Vector2.ZERO
var _following := false
var _syl := [0.0, 0.0, 0.0, 0.0]
var _rg := RandomNumberGenerator.new()
var _mesh: MeshInstance3D = null
var _out := PackedFloat32Array()
var _screen := PackedFloat32Array()


func _init(sem := 0) -> void:
	val.resize(TOTAL)
	_want.resize(TOTAL)
	_rg.seed = sem + 5
	_cycle = float(sem % 997) / 997.0
	_phase = float(sem % 743) / 743.0
	asym = _rg.randf_range(-0.16, 0.16)
	_blink = _rg.randf_range(0.3, 3.0)
	_micro_t = _rg.randf_range(1.0, 6.0)


func feel(n: String, k := 1.0, dur := 1.5) -> void:
	if not FEEL.has(n):
		return
	# Repetir a emoção a cada passo sustenta o gesto, sem repetir a partida.
	if _feel != n or _feel_t <= 0.0:
		_reaction_age = 0.0
	_feel = n
	_feel_k = clampf(k, 0.0, 1.0)
	_feel_t = dur


func reacting() -> bool:
	return _feel_t > 0.0


func blink() -> void:
	if _bt < 0.0:
		_bt = 0.0
		_half = false


func say(text: String) -> void:
	_talk = text.strip_edges().to_lower()
	_accent = 0.0
	_talk_t = 0.0


func talking() -> bool:
	return not _talk.is_empty() or _talk_t > 0.0


func _add(d: Dictionary, k: float) -> void:
	for c: int in d:
		_want[c] = maxf(_want[c], float(d[c]) * k)


## Longe da câmera, o diálogo e a reação continuam no tempo da prova.
## Poupa a deformação da malha e o cálculo dos olhos no plano aberto.
func distant(dt: float) -> void:
	if dt <= 0.0:
		return
	_away += dt
	_surface_time += dt
	_age_feeling(dt)
	if talking():
		_advance_sound(dt)
		_accent *= exp(-dt * 8.4)


func _age_feeling(dt: float) -> void:
	_feel_t -= dt
	_feel_w = move_toward(_feel_w, 1.0 if _feel_t > 0.0 else 0.0, dt * (9.0 if _feel_t > 0.0 else 1.8))
	if _feel_w > 0.0:
		_reaction_age += dt


## Um passo do rosto. a: o atleta; look: ponto olhado no mundo ou null.
func step(a: Athlete, dt: float, look: Variant) -> void:
	if _away > 0.0:
		# Um close não deve repetir a piscada ou o impacto do último corte.
		if _away > 0.24:
			_moving = false
			_following = false
			_bt = -1.0
			_lids_rest = Vector2.ZERO
			_micro_l = 0.0
			_spray = 0.0
			_accent = 0.0
			val.fill(0.0)
		_away = 0.0
	# A água acompanha a prova, inclusive em câmera lenta e ao pausar.
	# Retratos e editor funcionam também sem um gravador em cena.
	if dt > 0.0:
		_surface_time += dt
	var water := clampf(float(a.body.get("cloth_water", 0.0)), 0.0, 1.0)
	# Uma onda provoca um reflexo curto, diferente do aperto contínuo
	# sob chuva. A umidade de fábrica do traje não dispara uma piscada.
	if dt > 0.0:
		_spray = maxf(_spray * exp(-dt * 8.0), smoothstep(0.22, 0.72, water - _water) if _moving else 0.0)
		_water = water
	_want.fill(0.0)
	var ex: Dictionary = a.expr
	var reac: Array = OF_EMOTE.get(a.emo, []) if a.emo_w > 0.05 and a.can_react() else []
	# fundo: o humor cede lugar ao esforço, à reação e ao que acabou de acontecer
	var strain := clampf(a.esforco, 0.0, 1.0)
	if FEEL.has(mood):
		_add(FEEL[mood], mood_k * (1.0 - 0.7 * strain) * (0.25 if not reac.is_empty() or _feel_w > 0.5 else 1.0))
	if strain > 0.05:
		_add(FEEL["concentrado"], minf(strain * 2.0, 1.0))
		# Num esforço contínuo o rosto relaxa entre as arrancadas.
		var relief := smoothstep(3.0, 6.0, Vector2(_speed.x, _speed.z).length()) * (1.0 - _drive)
		_add(FEEL["esforco"], smoothstep(0.35, 1.0, strain) * (0.9 - 0.36 * relief))
	if a.arfar > 0.25:
		_add(FEEL["exausto"], smoothstep(0.25, 0.9, a.arfar) * 0.7)
	if not reac.is_empty():
		_add(FEEL[reac[0]], float(reac[1]) * a.emo_w * minf(a.emo_k, 1.0))
	_age_feeling(dt)
	if _feel_w > 0.0 and _feel != "":
		_reaction(_feel_k * _feel_w)
	_motion(a, dt)
	_weather(a)
	# o que o jogo pede direto (expr): sorriso e testa vão de -1 a 1
	var sm := float(ex.get("sorriso", 0.0))
	if sm > 0.0:
		_add(FEEL["feliz"], sm)
	elif sm < 0.0:
		_add({TRISTE: 0.7, APERTADOS: 0.3}, -sm)
	var br := float(ex.get("testa", 0.0))
	if br > 0.0:
		_add({TESTA_DENTRO: 0.8, TESTA_FORA: 0.8}, br)
	elif br < 0.0:
		_add({FRANZIR: 0.8}, -br)
	_want[BOCA] = maxf(_want[BOCA], float(ex.get("boca", 0.0)))
	_want[ABERTOS] = maxf(_want[ABERTOS], float(ex.get("abertura", 0.0)))
	# respiração pesada: a boca abre na puxada de ar e as narinas também
	if a.arfar > 0.02:
		var ph := 0.5 + 0.5 * sin(a._pant_t * TAU)
		_want[BOCA] = maxf(_want[BOCA], a.arfar * (0.22 + 0.38 * ph))
		_want[NARIZ] = maxf(_want[NARIZ], a.arfar * 0.25 * ph)
	if portrait_t >= 0.0:
		_portrait(a)
	_microexp(dt, maxf(strain, maxf(_feel_w, a.emo_w)))
	_signature(a)
	_speech(dt, a)
	# músculos do rosto não saltam: sobem depressa e soltam devagar
	for c in TOTAL:
		if c <= PISCAR_D:
			continue
		# O olhar e a testa antecedem o sorriso. As maçãs relaxam por último.
		var r := 13.0 if _want[c] > val[c] else 6.5
		if c in [TESTA_DENTRO, TESTA_FORA, FRANZIR]:
			r *= 1.27
		elif c == BOCHECHA:
			r *= 0.68
		elif c in [SORRISO_E, SORRISO_D]:
			r *= 0.78 + (asym if c == SORRISO_E else -asym)
		if c in [BOCA, BICO, ESTICA, APERTADOS] and talking():
			r = 28.0
		val[c] = lerpf(val[c], _want[c], 1.0 - exp(-dt * r))
	_eyes(a, dt, look)
	_lids(a, dt, float(ex.get("olhos", 0.0)))
	apply(a.sk)


## A notícia chega aos olhos antes da boca. A surpresa cede ao sorriso
## ou ao desapontamento. Os reflexos do esforço e da queda seguem ativos.
func _reaction(amount: float) -> void:
	# O tempo de reação pertence à pessoa. Um lado do rosto inicia
	# a resposta com poucos centésimos de segundo de diferença.
	var attack := smoothstep(0.032, 0.219 + 0.127 * _phase, _reaction_age)
	var first := 1.0 - smoothstep(0.15, 0.43, _reaction_age)
	match _feel:
		"euforia", "feliz", "emocionado":
			_add({TESTA_DENTRO:0.34, TESTA_FORA:0.42, ABERTOS:0.43, BOCA:0.13}, amount * first)
			_add(FEEL[_feel], amount * (0.25 + 0.75 * attack))
			var pause := smoothstep(0.23,0.37,_reaction_age) * (1.0 - smoothstep(0.37,0.56,_reaction_age))
			var first_side := SORRISO_E if asym > 0.0 else SORRISO_D
			_want[first_side] = minf(1.0, _want[first_side] + amount * (1.0 - attack) * 0.17)
			_want[BOCA] *= 1.0 - 0.21 * pause
			# A testa relaxa ao reconhecer a vitória. Os olhos sorriem
			# com um pequeno atraso e o maxilar fecha ao recuperar o ar.
			var relief := smoothstep(0.21, 0.61, _reaction_age)
			var exhale := smoothstep(0.51, 1.14 + 0.41 * _phase, _reaction_age)
			_want[TESTA_FORA] *= 1.0 - 0.54 * relief * amount
			_want[TESTA_DENTRO] *= 1.0 - 0.32 * relief * amount
			_want[BOCA] *= 1.0 - (0.57 if _feel == "euforia" else 0.32) * exhale * amount
			_add({BOCHECHA:0.66, APERTA:0.30}, amount * relief)
			if _feel == "emocionado":
				_add({PISCAR_E:0.62, PISCAR_D:0.62}, amount * relief * (1.0 - exhale))
		"triste", "frustrado":
			_add(FEEL[_feel], amount * (0.55 + 0.45 * attack))
			var sigh := smoothstep(0.34, 0.66, _reaction_age) * (1.0 - smoothstep(0.84, 1.25, _reaction_age))
			_want[APERTADOS] *= 1.0 - 0.84 * sigh * amount
			_add({BOCA:0.18, BICO:0.14, PISCAR_E:0.22, PISCAR_D:0.22}, amount * sigh)
		"dor":
			# Fechamento breve no impacto, seguido da expiração. A mão
			# volta à guarda e o olhar pode reencontrar o adversário.
			_add(FEEL[_feel], amount * (0.48 + 0.52 * first))
			var hit := 1.0 - smoothstep(0.09, 0.22, _reaction_age)
			_add({PISCAR_E:1.0, PISCAR_D:1.0, APERTADOS:0.91}, amount * hit)
			_want[BOCA] *= 1.0 - 0.88 * hit
			_add({BOCA:0.43, BICO:0.31}, amount * (1.0 - first) * (1.0 - smoothstep(0.42,0.83,_reaction_age)))
		"surpresa":
			_add(FEEL[_feel], amount * (0.43 + 0.57 * first))
		"ansioso":
			# Pequena retenção de ar seguida de liberação. Os lábios só
			# voltam a se comprimir depois da expiração.
			var release := smoothstep(0.31, 0.49, _reaction_age) * (1.0 - smoothstep(0.61, 0.93, _reaction_age))
			_add(FEEL[_feel], amount * (0.72 + 0.28 * first))
			_add({BOCA:0.23, BICO:0.21, NARIZ:0.34}, release * amount)
			_want[APERTADOS] *= 1.0 - release
		"exausto":
			var inhale := 0.5 + 0.5 * cos(TAU * _cycle)
			_add(FEEL[_feel], amount * (0.65 + 0.35 * inhale))
			_add({PISCAR_E:0.42, PISCAR_D:0.42, BICO:0.36}, amount * (1.0 - inhale))
			_add({NARIZ:0.54, BOCA:0.61}, amount * inhale)
		"garra":
			# Antes do grito os lábios se comprimem. A tensão do rosto
			# recua antes de os cantos da boca voltarem ao repouso.
			var peak := attack * (1.0 - smoothstep(0.49, 1.21, _reaction_age))
			_add(FEEL[_feel], amount * (0.56 + 0.44 * peak))
			_add({APERTADOS:0.83, FRANZIR:0.72}, amount * (1.0 - attack))
			_want[BOCA] *= 0.12 + 0.88 * attack
		_:
			_add(FEEL[_feel], amount)


## O traço escolhe o gesto. A anatomia da própria pessoa escolhe a
## intensidade, o lado que responde primeiro e o ritmo das pálpebras.
func _signature(a: Athlete) -> void:
	var p: Dictionary = a.spec.get("retrato", {})
	if p.has("assimetria"):
		asym = 0.23 * float(p["assimetria"])
	_tempo = 1.0 + 0.28 * float(p.get("piscar", 0.0))
	_steady = 1.0 + 0.47 * float(p.get("fixacao", 0.0))
	var strength := 1.0 + 0.25 * float(p.get("expressao", 0.0))
	var brow := strength + 0.34 * float(p.get("sobrolho", 0.0))
	var grin := strength + 0.26 * float(p.get("sorriso", 0.0))
	# Um impulso involuntário é curto. A musculatura sustenta
	# o sorriso com pausas irregulares, sem congelar a mandíbula.
	var change := 0.54 * sin(4.7 * _surface_time + _phase * TAU) + 0.46 * sin(7.8 * _surface_time + _phase)
	grin *= 0.934 + 0.056 * change
	brow *= 0.924 - 0.089 * change
	_want[SORRISO_E] = clampf(_want[SORRISO_E] * grin * (1.0 + asym), 0.0, 1.0)
	_want[SORRISO_D] = clampf(_want[SORRISO_D] * grin * (1.0 - asym), 0.0, 1.0)
	for c: int in [TESTA_DENTRO, TESTA_FORA, FRANZIR]:
		_want[c] = minf(1.0, _want[c] * brow)
	for c: int in [APERTA, NARIZ, TRISTE, BOCHECHA, APERTADOS]:
		_want[c] = minf(1.0, _want[c] * strength)
	# Um riso pode esconder ou mostrar os dentes. O maxilar acompanha a expiração
	# sem interferir na articulação das palavras, aplicada logo em seguida.
	# O sorriso e os cantos caídos são movimentos opostos da boca.
	# A emoção dominante prevalece sobre o humor de fundo.
	var smile := (_want[SORRISO_E] + _want[SORRISO_D]) * 0.5
	var cancel := minf(_want[TRISTE], smile)
	_want[TRISTE] -= cancel
	_want[SORRISO_E] = maxf(0.0, _want[SORRISO_E] - cancel)
	_want[SORRISO_D] = maxf(0.0, _want[SORRISO_D] - cancel)
	smile -= cancel
	var laugh := float(p.get("risada", 0.0))
	if smile > 0.2:
		var lift := smoothstep(0.2, 0.9, smile)
		# Só a gargalhada acompanha o pulso da expiração. O sorriso
		# contido mantém a mandíbula estável e deixa os olhos visíveis.
		var open := smoothstep(0.19, 0.54, _want[BOCA])
		var wave := open * sin(_cycle * TAU * 5.0) * (0.58 + 0.42 * cos(_cycle * TAU))
		_want[BOCA] = clampf(_want[BOCA] + lift * (0.12 * laugh + wave * 0.061), 0.0, 0.78)
		_want[APERTA] = clampf(_want[APERTA] * (1.0 - 0.22 * lift) + lift * 0.042 * wave, 0.0, 0.92)
		# A pálpebra inferior sobe com o músculo da bochecha. A
		# tensão se distribui pela boca em vez de puxar só os cantos.
		_want[BOCHECHA] = maxf(_want[BOCHECHA], smile * (0.47 + 0.07 * change))
		_want[ESTICA] = maxf(_want[ESTICA], 0.42 * lift)
		_want[APERTA] = maxf(_want[APERTA], 0.26 * lift)
		_want[BOCA] = maxf(_want[BOCA], 0.13 * lift * (0.84 + 0.24 * laugh))
	# Ao apertar os olhos, o rosto não consegue também abri-los ao máximo.
	_want[ABERTOS] *= 1.0 - _want[APERTA]
	_want[TESTA_FORA] *= 1.0 - 0.8 * _want[FRANZIR]
	_want[APERTADOS] *= 1.0 - smoothstep(0.16, 0.52, _want[BOCA])


## O impulso vem da velocidade medida no corpo, independente de como a
## modalidade anima o atleta. Sem avançar o tempo, o replay mantém a pose.
func _motion(a: Athlete, dt: float) -> void:
	if dt <= 0.0:
		return
	var now := a._nv
	var here := a._gpos_prev
	var skip := not _moving or dt > 0.24 or (here - _last_pos - _speed * dt).length() > 0.6
	_last_pos = here
	_moving = true
	if skip:
		_accel = Vector3.ZERO
		_drive = 0.0
		_contact = 0.0
		_descent = 0.0
	else:
		var impulse := (now - _speed) / dt
		_accel = _accel.lerp(impulse.limit_length(46.0), 1.0 - exp(-dt * 22.0))
		var burst := maxf(Vector2(_accel.x, _accel.z).length(), _accel.y * 0.58)
		_drive = maxf(smoothstep(2.2, 13.0, burst), _drive * exp(-dt * 6.0))
		# Uma aterrissagem tem uma queda antes do impacto. Assim um
		# salto ou uma aceleração horizontal não fecham os olhos.
		_descent = maxf(-now.y, _descent * exp(-dt * 5.0))
		var land := smoothstep(1.2, 4.1, _descent) * smoothstep(8.0, 34.0, impulse.y)
		_contact = maxf(land, _contact * exp(-dt * 9.0))
	_speed = now
	var effort := clampf(a.esforco, 0.0, 1.0)
	_cycle = fposmod(_cycle + dt * lerpf(0.25, 0.94, effort + (1.0 - effort) * a.cansaco), 1.0)
	if a.portrait_look != null or a.mode == 4:
		return
	var k := 1.0 - 0.80 * maxf(_feel_w, a.emo_w)
	var wind := smoothstep(3.5, 12.0, Vector2(now.x, now.z).length())
	_add({FRANZIR: 0.68, NARIZ: 0.55, APERTA: 0.50, APERTADOS: 0.48}, _drive * k)
	_add({FRANZIR: 0.88, NARIZ: 0.82, APERTA: 0.95, BOCHECHA: 0.64,
		PISCAR_E: 0.41, PISCAR_D: 0.41, APERTADOS: 0.81}, _contact * k)
	# Na fase aérea, a atenção já se volta ao pouso.
	if now.y < -1.2 and _contact < 0.1:
		_add({TESTA_FORA: 0.45, ABERTOS: 0.25}, smoothstep(1.2, 4.8, -now.y) * k)
	# A expiração solta o maxilar e a inspiração abre as narinas.
	var breath := smoothstep(0.24, 0.96, effort) * k * (1.0 - _contact)
	var inhale := 0.5 + 0.5 * sin(_cycle * TAU)
	_add({NARIZ: 0.68, ESTICA: 0.36}, breath * inhale)
	_add({BOCA: 0.39, BICO: 0.23}, breath * (1.0 - inhale))
	_add({APERTA: 0.46}, wind * k)


## O atleta protege o olhar da água e do vento sem perder o alvo. Na
## respiração mais pesada os lábios se juntam no fim da expiração.
func _weather(a: Athlete) -> void:
	if a.portrait_look != null or a.mode == 4:
		return
	var running := smoothstep(2.0, 10.0, Vector2(_speed.x, _speed.z).length())
	var flow := _water * (0.63 + 0.37 * running)
	var rim := smoothstep(0.32, 0.95, a.suor)
	var damp := maxf(flow, 0.39 * rim)
	if damp > 0.01:
		# A pálpebra de um lado recebe a gota uma fração antes da outra.
		# Cada atleta tem uma fase própria, independente do sorteio.
		var cycle := fposmod(_surface_time * (0.22 + 0.044 * _phase) + _phase, 1.0)
		var wince := smoothstep(0.04, 0.075, cycle) * (1.0 - smoothstep(0.08, 0.17, cycle))
		var active := 0.72 if _tracking else 1.0
		var squeeze := wince * damp * active * (1.0 - 0.82 * _feel_w)
		_add({APERTA: 0.22, FRANZIR: 0.17, TESTA_DENTRO: 0.08}, damp * active)
		_add({NARIZ: 0.33, BOCHECHA: 0.32, APERTA: 0.57}, squeeze)
		_want[PISCAR_E] = maxf(_want[PISCAR_E], squeeze * (0.32 + asym * 0.84))
		_want[PISCAR_D] = maxf(_want[PISCAR_D], squeeze * (0.32 - asym * 0.84))
	if _spray > 0.005:
		_add({PISCAR_E: 0.94, PISCAR_D: 0.94, APERTA: 0.65, NARIZ: 0.5, APERTADOS: 0.42}, _spray)
	if a.arfar > 0.25 and not talking():
		var out := 0.5 - 0.5 * sin(a._pant_t * TAU)
		_add({BICO: 0.34, APERTADOS: 0.30}, out * a.arfar * (1.0 - _feel_w))


## Sem um alvo explícito o olhar antecipa a curva e compensa o balanço
## da cabeça. Quem se move de costas continua olhando à frente.
func _course(a: Athlete) -> Vector2:
	if a.can_react() and a.emo_w > 0.05:
		match a.emo:
			"ceu": return Vector2(2.0, 10.0) * a.emo_w
			"joelhos", "lamento": return Vector2(-2.0, -11.0) * a.emo_w
			"aceno", "aplauso": return Vector2(6.0 * sin(a.emo_t * 1.8), 3.5) * a.emo_w
	var flat := Vector2(_speed.x, _speed.z)
	if flat.length_squared() < 1.44 or a.mode == 4 or not a.is_inside_tree():
		return Vector2.ZERO
	var skull := a.sk.global_basis * a.sk.get_bone_global_pose(Bn.CABECA).basis
	var lead := _speed + _accel * 0.09
	lead.y = -flat.length() * (0.04 + 0.20 * smoothstep(0.9, 4.6, _descent))
	var d := skull.orthonormalized().transposed() * lead.normalized()
	var k := smoothstep(0.18, 0.84, d.z) * smoothstep(1.2, 4.8, flat.length())
	return Vector2(rad_to_deg(atan2(d.x, d.z)), rad_to_deg(asin(clampf(d.y, -1.0, 1.0)))).limit_length(19.0) * k


func _microexp(dt: float, strain: float) -> void:
	_micro_t -= dt
	if _micro_t <= 0.0:
		_micro = MICRO[_rg.randi() % MICRO.size()]
		_micro_duration = _rg.randf_range(0.24, 0.58)
		_micro_l = _micro_duration
		_micro_t = _rg.randf_range(2.5, 8.0)
	if _micro_l > 0.0:
		_micro_l -= dt
		var lift := smoothstep(0.0, 0.10, _micro_duration - _micro_l)
		var ease := smoothstep(0.0, 0.18, _micro_l)
		_add(_micro, 0.64 * lift * ease * (1.0 - strain))


## Boca que acompanha o texto, sílaba por sílaba; sem texto, quem está no movimento de conversa fala qualquer coisa.
func _speech(dt: float, a: Athlete) -> void:
	if not talking() and a.mode == 0 and a.clip == "falando" and _rg.randf() < dt * 0.7:
		var s := ""
		for i in _rg.randi_range(5, 16):
			s += "ptmbsdlrv"[_rg.randi() % 9] + "aaeeioou"[_rg.randi() % 8]
			if _rg.randf() < 0.2:
				s += " "
		_talk = s
	if not talking():
		return
	_advance_sound(dt)
	if _talk_t <= 0.0:
		return
	var phase := clampf(1.0 - _talk_t / _duration, 0.0, 1.0)
	var lead := smoothstep(0.34, 0.94, phase)
	var next := _talk.left(1)
	var seal := not next.is_empty() and next in CLOSED
	var round_next := not next.is_empty() and next in "oóôõuú"
	var close := maxf(float(_syl[3]), 0.60 * lead if seal else 0.0)
	var pout := maxf(float(_syl[1]), 0.43 * lead if round_next else 0.0)
	var release := 1.0 - 0.85 * maxf(close, pout)
	_want[SORRISO_E] *= release
	_want[SORRISO_D] *= release
	_want[BOCA] = float(_syl[0]) * (1.0 - 0.76 * close)
	_want[BICO] = pout
	_want[ESTICA] = maxf(_want[ESTICA] * release, float(_syl[2]) * (1.0 - 0.81 * pout))
	_want[APERTADOS] = close
	# Uma sílaba tônica ergue o arco. A ênfase chega à testa mesmo
	# quando o maxilar já está preparando a palavra seguinte.
	_accent *= exp(-dt * 8.4)
	_add({TESTA_DENTRO:0.19, TESTA_FORA:0.29, ABERTOS:0.13}, _accent)


## Carregar a sobra de tempo entre fonemas preserva o ritmo no
## replay lento, no modo de desempenho e em quadros irregulares.
func _advance_sound(dt: float) -> void:
	_talk_t -= dt
	while _talk_t <= 0.0 and not _talk.is_empty():
		_next_sound()
	_talk_t = maxf(0.0, _talk_t)


func _next_sound() -> void:
	var ch := _talk[0]
	var pair := _talk.left(2)
	if PAIRS.has(pair) and (pair != "qu" or _talk.substr(2, 1) in ["e", "i", "é", "ê", "í"]):
		ch = PAIRS[pair]
		_talk = _talk.substr(2)
	else:
		_talk = _talk.substr(1)
	var stressed := ACCENTS.has(ch)
	ch = ACCENTS.get(ch, ch)
	if VOWEL.has(ch):
		var v: Array = VOWEL[ch]
		_syl = [v[0] * (1.13 if stressed else 0.96), v[1], v[2], 0.0]
		_duration = _rg.randf_range(0.095, 0.13) * (1.32 if stressed else 1.0)
		if stressed:
			_accent = 1.0
	elif ch in CLOSED:
		_syl = [0.0, 0.05, 0.0, 0.92]
		_duration = 0.079
	elif ch in "tdln":
		_syl = [0.12, 0.0, 0.33, 0.14]
		_duration = 0.056
	elif ch in "fv":
		_syl = [0.07, 0.0, 0.26, 0.44]
		_duration = 0.082
	elif ch in "szçjx":
		_syl = [0.09, 0.35 if ch in "jx" else 0.0, 0.38, 0.05]
		_duration = 0.091
	elif ch in " ,.!?":
		_syl = [0.06, 0.0, 0.0, 0.1]
		_duration = 0.075 if ch == " " else 0.25
		if ch == "?":
			_accent = 0.87
	else:
		_syl = [0.16, 0.0, 0.2, 0.0]
		_duration = 0.055
	_duration *= 1.07 - 0.14 * _phase
	_talk_t += _duration


## Dois momentos do retrato. O rosto responde antes dos braços e relaxa
## enquanto o gesto termina. Cada lado do sorriso tem seu próprio canal.
func _portrait(a: Athlete) -> void:
	var t := portrait_t
	var first := smoothstep(0.0, 0.35, t) * (1.0 - smoothstep(0.85, 1.4, t))
	var second := smoothstep(0.95, 1.55, t) * (1.0 - smoothstep(2.1, 2.65, t))
	match str(a.info.get("traco", "")):
		"calmo":
			_add({SORRISO_E: 0.43, SORRISO_D: 0.32, BOCHECHA: 0.35}, second)
		"explosivo":
			_add({FRANZIR: 0.70, APERTADOS: 0.85}, first)
			_add({BOCA: 0.55, NARIZ: 0.57, BOCHECHA: 0.37}, second)
		"showman":
			_add({TESTA_FORA: 0.8, ABERTOS: 0.44}, first)
			_add(FEEL["feliz"], second)
		"timido":
			_add({PISCAR_E: 0.28, PISCAR_D: 0.28}, first)
			_add({SORRISO_E: 0.47, SORRISO_D: 0.21, BOCHECHA: 0.45}, second)
		"focado":
			_add({BICO: 0.54, BOCA: 0.22, NARIZ: 0.3}, first)
			_add(FEEL["concentrado"], second)
		"brincalhao":
			_add({SORRISO_E: 0.94, SORRISO_D: 0.54, TESTA_FORA: 0.6}, first)
			_want[PISCAR_E] = smoothstep(0.57, 0.69, t) * (1.0 - smoothstep(0.81, 0.93, t))
			_add(FEEL["feliz"], second)
		"frio":
			_add({FRANZIR: 0.47, APERTA: 0.33, APERTADOS: 0.5}, maxf(first, second))
		"emotivo":
			_add({TESTA_DENTRO: 0.65, BOCA: 0.28}, first)
			_add(FEEL["emocionado"], second)


## Os olhos chegam antes da cabeça e ficam no alvo enquanto ela gira.
func _eyes(a: Athlete, dt: float, look: Variant) -> void:
	var goal := Vector2.ZERO
	var convergence := 0.0
	_fix_t -= dt / _steady
	var track := look != null and a.is_inside_tree()
	if track != _tracking:
		_fix_t = 0.0
		_tracking = track
	if track:
		var hx := a.sk.global_transform * a.sk.get_bone_global_pose(Bn.CABECA)
		var left: Vector3 = a.gp[Bn.OLHO_E]
		var right: Vector3 = a.gp[Bn.OLHO_D]
		var center := (left + right) * 0.5 - (a.gp[Bn.CABECA] as Vector3)
		var d := hx.basis.orthonormalized().inverse() * ((look as Vector3) - hx * center)
		# Para enxergar a bola de perto, cada olho aponta um pouco para dentro.
		if d.z > 0.0:
			var half_gap := (hx.basis * (left - right)).length() * 0.5
			convergence = minf(3.5, rad_to_deg(atan2(half_gap, d.length()))) * smoothstep(0.0, 0.4, d.z / d.length())
		if d.z > -0.2 * d.length():
			goal = Vector2(rad_to_deg(atan2(d.x, maxf(d.z, 0.05))), rad_to_deg(atan2(d.y, Vector2(d.x, maxf(d.z, 0.05)).length())))
		# Acompanhe um alvo móvel compensando a latência do olhar.
		# A diferença angular inclui a rotação da cabeça. Em cortes,
		# troca de alvo ou entrevista nunca extrapole a última direção.
		var next := d.z > 0.0 and a.portrait_look == null and dt > 0.0 and dt < 0.11
		var delta := goal - _tracked_point
		if next and _following and delta.length_squared() < 100.0:
			var vel := delta / dt
			_tracking_velocity = _tracking_velocity.lerp(vel.limit_length(170.0), 1.0 - exp(-dt * 31.0))
		else:
			_tracking_velocity = Vector2.ZERO
		_tracked_point = goal
		_following = next
		goal += (_tracking_velocity * 0.033).limit_length(3.8)
		if _fix_t <= 0.0:
			# mesmo olhando um ponto o olho faz pequenos saltos em volta dele
			_fix = Vector2(_rg.randfn(0.0, 0.8), _rg.randfn(0.0, 0.5))
			_fix_t = _rg.randf_range(0.25, 0.9)
	elif _fix_t <= 0.0:
		var calm := 0.45 if mood == "concentrado" or a.esforco > 0.4 else 1.0
		_fix = Vector2(_rg.randfn(0.0, 9.0), _rg.randfn(-1.5, 4.0)) * calm if _rg.randf() < 0.6 else Vector2(_rg.randfn(0.0, 2.0), _rg.randfn(-1.0, 1.5))
		_fix_t = _rg.randf_range(0.5, 2.6) * (1.6 if calm < 1.0 else 1.0)
	if not track:
		_following = false
		goal = _course(a)
		if _feel_w > 0.0 and a.esforco < 0.35 and a.emo_w < 0.2:
			# Um breve desvio, sem perder a bola nem o olhar para a entrevista.
			var glance := smoothstep(0.12, 0.32, _reaction_age) * (1.0 - smoothstep(0.69, 1.18, _reaction_age))
			if _feel in ["triste", "frustrado", "exausto"]:
				goal.y -= 8.5 * glance * _feel_w
			elif _feel in ["emocionado", "euforia"]:
				goal.y += 4.2 * glance * _feel_w
	var steady := maxf(_drive, clampf(a.esforco, 0.0, 1.0))
	goal = (goal + _fix.limit_length(13.0) * ((1.0 - 0.80 * steady) / maxf(_steady, 0.8))).clamp(Vector2(-33, -24), Vector2(33, 20))
	if not track and steady < 0.45 and (goal - _goal_was).length() > 14.0 and _rg.randf() < 0.55:
		blink()              # troca grande de olhar quase sempre vem com uma piscada
	_goal_was = goal
	# salto de uns 400 graus por segundo; perto do alvo, segue junto
	_vergence = lerpf(_vergence, convergence, 1.0 - exp(-dt * 16.0))
	_eye = _eye.move_toward(goal, dt * (90.0 + 14.0 * (goal - _eye).length()))


func _lids(a: Athlete, dt: float, shut: float) -> void:
	_blink -= dt * _tempo * (1.0 + 0.37 * _water + 0.15 * a.suor)
	# Adia a piscada durante uma arrancada ou uma bola que se aproxima.
	var active := _drive > 0.48 or (_tracking and _vergence > 1.5 and a.portrait_look == null)
	if _blink <= 0.0 and (not active or _blink < -0.75):
		blink()
		_half = _rg.randf() < 0.15
		# concentrado pisca pouco; nervoso ou cansado pisca mais
		var gap := 3.4
		if a.esforco > 0.4 or mood == "concentrado":
			gap = 6.0
		elif mood == "ansioso" or a.arfar > 0.5:
			gap = 1.9
		_blink = gap * _rg.randf_range(0.45, 1.6) if _rg.randf() > 0.1 else 0.28
	var b := 0.0
	if _bt >= 0.0:
		_bt += dt * sqrt(_tempo)
		# em média fecha em 70 ms, abre em 160 ms
		b = smoothstep(0.0, 0.07, _bt) * (1.0 - smoothstep(0.09, 0.25, _bt))
		if _half:
			b *= 0.6
		if _bt > 0.25:
			_bt = -1.0
	if a.emo == "foco" and a.emo_w > 0.5:
		shut = 1.0
	for c in [PISCAR_E, PISCAR_D]:
		var base := maxf(_want[c], shut)
		# O piscar completo continua simétrico. Em repouso, os dois
		# lados cedem de modo sutil e independente ao sorriso ou à fadiga.
		var raise := _want[SORRISO_E if c == PISCAR_E else SORRISO_D]
		var squint := _want[BOCHECHA] * raise * 0.093 + 0.092 * a.cansaco
		base = maxf(base, squint * (1.0 - _want[ABERTOS]))
		var reflex := _feel == "dor" and _reaction_age < 0.22 and _feel_w > 0.0
		var rate := 38.0 if _spray > 0.23 or reflex else 9.0
		if c == PISCAR_E and portrait_t >= 0.0 and a.info.get("traco", "") == "brincalhao":
			# A piscadela curta precisa encostar as pálpebras antes de reabrir.
			rate = 36.0 if base > val[c] else 15.0
		# A piscada não entra na memória da expressão. Ao reabrir,
		# a pálpebra volta à pose em vez de ficar meio fechada.
		_lids_rest[c] = lerpf(_lids_rest[c], base, 1.0 - exp(-dt * rate))
		val[c] = maxf(_lids_rest[c], b)


## Leva os canais ao rosto (FineHead) e o olhar aos ossos dos olhos.
func apply(sk: Skeleton3D) -> void:
	if _mesh == null:
		_mesh = sk.get_node_or_null("Mesh") as MeshInstance3D
	if _mesh != null:
		_out = val.duplicate()
		# a pálpebra acompanha o olhar para baixo e para cima
		var down := clampf(-_eye.y * 0.014, -0.12, 0.34)
		for c in [PISCAR_E, PISCAR_D]:
			_out[c] = clampf(val[c] + maxf(down, 0.0) * (1.0 - val[c]), 0.0, 1.0)
		var close := maxf(val[PISCAR_E], val[PISCAR_D])
		_out[ABERTOS] = clampf(maxf(val[ABERTOS], -down * 2.0) * (1.0 - close), 0.0, 1.0)
		_out[APERTA] *= 1.0 - 0.74 * minf(val[PISCAR_E], val[PISCAR_D])
		_out[BOCA] = val[BOCA] * (1.0 - 0.6 * val[APERTADOS])
		FineHead.express_v(_mesh, _out)
		_mesh.set_instance_shader_parameter("surface_time", _surface_time)
	for s: int in [1, -1]:
		sk.set_bone_pose_rotation(Bn.OLHO_E if s == 1 else Bn.OLHO_D, Quaternion(Vector3.UP, deg_to_rad(_eye.x - s * _vergence)) * Quaternion(Vector3.RIGHT, deg_to_rad(-_eye.y)))
	if _mesh != null:
		_socket(sk)


## Eixo de cada globo no referencial da cabeça. O menisco e a sombra
## das pálpebras permanecem no rosto quando o atleta acompanha a bola.
func _socket(sk: Skeleton3D) -> void:
	var left := sk.get_bone_pose_rotation(Bn.OLHO_E) * Vector3.BACK
	var right := sk.get_bone_pose_rotation(Bn.OLHO_D) * Vector3.BACK
	_mesh.set_instance_shader_parameter("eye_axis", Vector4(left.x, left.y, right.x, right.y))


## Guarda os canais enviados à malha, já com as correções da pálpebra
## e do maxilar. Um byte por canal. A rotação dos olhos vai nos ossos.
func capture(dst: PackedByteArray, offset: int) -> void:
	if _out.size() == TOTAL:
		for i in TOTAL:
			dst[offset + i] = clampi(roundi(_out[i] * 255.0), 0, 255)


## O replay anima só a malha. Ao voltar à prova, os músculos, o olhar,
## a próxima piscada e as sílabas que faltam continuam no tempo original.
func display_frame(a: PackedByteArray, b: PackedByteArray, offset: int, u: float, rewind := 0.0) -> void:
	if not is_instance_valid(_mesh) or _out.size() != TOTAL:
		return
	_mesh.set_instance_shader_parameter("surface_time", maxf(_surface_time - rewind, 0.0))
	var skull := _mesh.get_parent() as Skeleton3D
	if skull != null:
		_socket(skull)
	if offset + TOTAL > a.size():
		FineHead.express_v(_mesh, _out)
		return
	if _screen.is_empty():
		_screen.resize(TOTAL)
	for i in TOTAL:
		_screen[i] = lerpf(a[offset + i], b[offset + i], u) / 255.0
	FineHead.express_v(_mesh, _screen)
