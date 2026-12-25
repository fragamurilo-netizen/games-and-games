class_name FaceRig
extends RefCounted
## O rosto de um atleta, quadro a quadro: para onde os olhos vão, quando pisca, o que ele sente e quanto se esforça.
##
## Tudo vira canais de 0 a 1 (CH), que movem os ossos do rosto; se a malha trouxer formas com os mesmos nomes
## (blend shapes), a forma fica com o canal e o osso não se mexe por ele.
## Quem usa: Athlete.feel("feliz", 1.0, 3.0), Athlete.hurt(0.8), Athlete.say("vamos lá") e o humor de fundo `mood`.

const Bn := preload("res://scripts/athlete/bones.gd")

enum { PISCAR_E, PISCAR_D, ABERTOS, APERTA, TESTA_DENTRO, TESTA_FORA, FRANZIR, NARIZ, SORRISO_E, SORRISO_D, TRISTE, BOCA, APERTADOS, ESTICA, BICO, BOCHECHA, TOTAL }
const CH := ["piscar_e", "piscar_d", "olhos_abertos", "aperta", "testa_dentro", "testa_fora", "franzir", "nariz", "sorriso_e", "sorriso_d",
	"triste", "boca", "labios_apertados", "labios_estica", "bico", "bochecha"]

## O que cada emoção faz no rosto. Valores no auge; a intensidade vem de fora.
const FEEL := {
	"feliz": {SORRISO_E: 0.8, SORRISO_D: 0.8, BOCHECHA: 0.6, APERTA: 0.35, BOCA: 0.12},
	"euforia": {SORRISO_E: 1.0, SORRISO_D: 1.0, BOCHECHA: 0.8, APERTA: 0.45, BOCA: 0.75, TESTA_FORA: 0.5, TESTA_DENTRO: 0.4},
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
	"dedo": ["feliz", 0.8], "peito": ["garra", 0.8], "lamento": ["frustrado", 0.9], "joelhos": ["exausto", 0.9], "cabeca": ["surpresa", 0.7]}
## Vogais: boca, bico, estica.
const VOWEL := {"a": [0.62, 0.0, 0.1], "e": [0.36, 0.0, 0.4], "i": [0.16, 0.0, 0.65], "o": [0.42, 0.65, 0.0], "u": [0.16, 0.95, 0.0]}
const CLOSED := "pbm"

var val := PackedFloat32Array()    # canais mostrados
var _want := PackedFloat32Array()
var mood := "sereno"               # humor de fundo
var mood_k := 1.0
var _feel := ""
var _feel_k := 0.0
var _feel_t := 0.0                 # quanto ainda dura
var _feel_w := 0.0
var asym := 0.0                    # todo rosto é um pouco torto ao sorrir
var _blink := 1.0                  # tempo até a próxima piscada
var _bt := -1.0                    # tempo dentro da piscada
var _half := false
var _micro: Dictionary = {}
var _micro_t := 4.0
var _micro_l := 0.0
var _eye := Vector2.ZERO           # olhar em graus: x para a esquerda, y para cima (em relação à cabeça)
var _fix := Vector2.ZERO           # desvio da fixação atual
var _fix_t := 0.0
var _goal_was := Vector2.ZERO
var _talk := ""                    # letras que faltam falar
var _talk_t := 0.0
var _syl := [0.0, 0.0, 0.0, 0.0]
var _rg := RandomNumberGenerator.new()
var _mesh: Array = []              # [MeshInstance3D, [índice da forma por canal]]
var _has := PackedByteArray()      # canal tem forma na malha
var _found := false
var _owed := 0.0


func _init(sem := 0) -> void:
	val.resize(TOTAL)
	_want.resize(TOTAL)
	_has.resize(TOTAL)
	_rg.seed = sem + 5
	asym = _rg.randf_range(-0.16, 0.16)
	_blink = _rg.randf_range(0.3, 3.0)
	_micro_t = _rg.randf_range(1.0, 6.0)


func feel(n: String, k := 1.0, dur := 1.5) -> void:
	if not FEEL.has(n):
		return
	_feel = n
	_feel_k = k
	_feel_t = dur


func blink() -> void:
	if _bt < 0.0:
		_bt = 0.0
		_half = false


func say(text: String) -> void:
	_talk = text.to_lower()


func talking() -> bool:
	return _talk != ""


func _add(d: Dictionary, k: float) -> void:
	for c: int in d:
		_want[c] = maxf(_want[c], float(d[c]) * k)


## Um passo do rosto. a: o atleta; look: ponto olhado no mundo ou null.
func step(a: Athlete, dt: float, look: Variant) -> void:
	_want.fill(0.0)
	var ex: Dictionary = a.expr
	var reac: Array = OF_EMOTE.get(a.emo, []) if a.emo_w > 0.05 and a.can_react() else []
	# fundo: o humor cede lugar ao esforço, à reação e ao que acabou de acontecer
	var strain := clampf(a.esforco, 0.0, 1.0)
	if FEEL.has(mood):
		_add(FEEL[mood], mood_k * (1.0 - 0.7 * strain) * (0.25 if not reac.is_empty() or _feel_w > 0.5 else 1.0))
	if strain > 0.05:
		_add(FEEL["concentrado"], minf(strain * 2.0, 1.0))
		_add(FEEL["esforco"], smoothstep(0.35, 1.0, strain) * 0.9)
	if a.arfar > 0.25:
		_add(FEEL["exausto"], smoothstep(0.25, 0.9, a.arfar) * 0.7)
	if not reac.is_empty():
		_add(FEEL[reac[0]], float(reac[1]) * a.emo_w * minf(a.emo_k, 1.0))
	_feel_t -= dt
	_feel_w = move_toward(_feel_w, 1.0 if _feel_t > 0.0 else 0.0, dt * (9.0 if _feel_t > 0.0 else 1.8))
	if _feel_w > 0.0 and _feel != "":
		_add(FEEL[_feel], _feel_k * _feel_w)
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
	# respiração pesada: a boca abre na puxada de ar e as narinas também
	if a.arfar > 0.02:
		var ph := 0.5 + 0.5 * sin(a._pant_t * TAU * lerpf(0.5, 1.0, a.arfar))
		_want[BOCA] = maxf(_want[BOCA], a.arfar * (0.22 + 0.38 * ph))
		_want[NARIZ] = maxf(_want[NARIZ], a.arfar * 0.25 * ph)
	_microexp(dt, strain)
	_speech(dt, a)
	_want[SORRISO_E] = clampf(_want[SORRISO_E] * (1.0 + asym), 0.0, 1.0)
	_want[SORRISO_D] = clampf(_want[SORRISO_D] * (1.0 - asym), 0.0, 1.0)
	# músculos do rosto não saltam: sobem depressa e soltam devagar
	for c in TOTAL:
		if c <= PISCAR_D:
			continue
		var r := 13.0 if _want[c] > val[c] else 6.5
		if _talk != "" and c in [BOCA, BICO, ESTICA, APERTADOS]:
			r = 28.0
		val[c] = lerpf(val[c], _want[c], 1.0 - exp(-dt * r))
	_eyes(a, dt, look)
	_lids(a, dt, float(ex.get("olhos", 0.0)))
	apply(a.sk)


func _microexp(dt: float, strain: float) -> void:
	_micro_t -= dt
	if _micro_t <= 0.0:
		_micro = MICRO[_rg.randi() % MICRO.size()]
		_micro_l = _rg.randf_range(0.18, 0.5)
		_micro_t = _rg.randf_range(2.5, 8.0)
	if _micro_l > 0.0:
		_micro_l -= dt
		_add(_micro, 0.75 * (1.0 - strain))


## Boca que acompanha o texto, sílaba por sílaba; sem texto, quem está no movimento de conversa fala qualquer coisa.
func _speech(dt: float, a: Athlete) -> void:
	if _talk == "" and a.mode == 0 and a.clip == "falando" and _rg.randf() < dt * 0.7:
		var s := ""
		for i in _rg.randi_range(5, 16):
			s += "ptmbsdlrv"[_rg.randi() % 9] + "aaeeioou"[_rg.randi() % 8]
			if _rg.randf() < 0.2:
				s += " "
		_talk = s
	if _talk == "":
		return
	_talk_t -= dt
	if _talk_t <= 0.0:
		var ch := _talk[0]
		_talk = _talk.substr(1)
		ch = {"á": "a", "â": "a", "ã": "a", "à": "a", "é": "e", "ê": "e", "í": "i", "ó": "o", "ô": "o", "õ": "o", "ú": "u"}.get(ch, ch)
		if VOWEL.has(ch):
			var v: Array = VOWEL[ch]
			_syl = [v[0], v[1], v[2], 0.0]
			_talk_t = _rg.randf_range(0.09, 0.14)
		elif ch in CLOSED:
			_syl = [0.0, 0.1, 0.0, 0.8]
			_talk_t = 0.07
		elif ch in " ,.!?":
			_syl = [0.06, 0.0, 0.0, 0.1]
			_talk_t = 0.09 if ch == " " else 0.3
		else:
			_syl = [0.16, 0.0, 0.2, 0.0]
			_talk_t = 0.055
	_want[BOCA] = float(_syl[0])
	_want[BICO] = maxf(_want[BICO], float(_syl[1]))
	_want[ESTICA] = maxf(_want[ESTICA], float(_syl[2]))
	_want[APERTADOS] = float(_syl[3])


## Os olhos chegam antes da cabeça, em saltos rápidos, e ficam no alvo enquanto ela gira. Sem alvo, passeiam.
func _eyes(a: Athlete, dt: float, look: Variant) -> void:
	var goal := Vector2.ZERO
	_fix_t -= dt
	if look != null and a.is_inside_tree():
		var hx := a.global_transform * a.sk.get_bone_global_pose(Bn.CABECA)
		var d := hx.basis.orthonormalized().inverse() * ((look as Vector3) - hx * Vector3(0, 0.08, 0.06))
		if d.z > -0.2 * d.length():
			goal = Vector2(rad_to_deg(atan2(d.x, maxf(d.z, 0.05))), rad_to_deg(atan2(d.y, Vector2(d.x, maxf(d.z, 0.05)).length())))
		if _fix_t <= 0.0:
			# mesmo olhando um ponto o olho faz pequenos saltos em volta dele
			_fix = Vector2(_rg.randfn(0.0, 0.8), _rg.randfn(0.0, 0.5))
			_fix_t = _rg.randf_range(0.25, 0.9)
	elif _fix_t <= 0.0:
		var calm := 0.45 if mood == "concentrado" or a.esforco > 0.4 else 1.0
		_fix = Vector2(_rg.randfn(0.0, 9.0), _rg.randfn(-1.5, 4.0)) * calm if _rg.randf() < 0.6 else Vector2(_rg.randfn(0.0, 2.0), _rg.randfn(-1.0, 1.5))
		_fix_t = _rg.randf_range(0.5, 2.6) * (1.6 if calm < 1.0 else 1.0)
	goal = (goal + _fix).clamp(Vector2(-33, -24), Vector2(33, 20))
	if (goal - _goal_was).length() > 14.0 and _rg.randf() < 0.55:
		blink()              # troca grande de olhar quase sempre vem com uma piscada
	_goal_was = goal
	# salto de uns 400 graus por segundo; perto do alvo, segue junto
	_eye = _eye.move_toward(goal, dt * (90.0 + 14.0 * (goal - _eye).length()))


func _lids(a: Athlete, dt: float, shut: float) -> void:
	_blink -= dt
	if _blink <= 0.0:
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
		_bt += dt
		# fecha em 70 ms, abre em 160 ms
		b = smoothstep(0.0, 0.07, _bt) * (1.0 - smoothstep(0.09, 0.25, _bt))
		if _half:
			b *= 0.6
		if _bt > 0.25:
			_bt = -1.0
	if a.emo == "foco" and a.emo_w > 0.5:
		shut = 1.0
	for c in [PISCAR_E, PISCAR_D]:
		var base := maxf(_want[c], shut)
		var slow := lerpf(val[c], base, 1.0 - exp(-dt * 9.0))
		# a piscada vale na hora; o resto da pálpebra é lento
		val[c] = maxf(slow, b)


func _find(sk: Skeleton3D) -> void:
	_found = true
	for n in sk.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not (mi.mesh is ArrayMesh) or mi.get_blend_shape_count() == 0:
			continue
		var idx := PackedInt32Array()
		var any := false
		for c in TOTAL:
			var k := mi.find_blend_shape_by_name(CH[c])
			idx.append(k)
			if k >= 0:
				any = true
				_has[c] = 1
		if any:
			_mesh.append([mi, idx])


## Leva os canais à malha e aos ossos.
func apply(sk: Skeleton3D) -> void:
	if not _found:
		_find(sk)
	for e: Array in _mesh:
		var mi: MeshInstance3D = e[0]
		var idx: PackedInt32Array = e[1]
		for c in TOTAL:
			if idx[c] >= 0:
				mi.set_blend_shape_value(idx[c], val[c])
	var v := val
	if not _mesh.is_empty():
		v = val.duplicate()
		for c in TOTAL:
			if _has[c]:
				v[c] = 0.0
	var u := sk.get_bone_rest(Bn.CABECA).origin.length() / 0.11
	# mandíbula
	var op := v[BOCA] * (1.0 - 0.6 * v[APERTADOS])
	sk.set_bone_pose_position(Bn.MANDIBULA, sk.get_bone_rest(Bn.MANDIBULA).origin + Vector3(0, -0.016 * op, -0.003 * op) * u)
	for s: int in [1, -1]:
		var sm := v[SORRISO_E if s == 1 else SORRISO_D] + (0.10 if _has[SORRISO_E] == 0 else 0.0)
		var bc := Bn.BOCA_E if s == 1 else Bn.BOCA_D
		var x := 0.0062 * sm + 0.0052 * v[ESTICA] - 0.0070 * v[BICO]
		var y := 0.0078 * sm - 0.0064 * v[TRISTE] - 0.003 * op - 0.0012 * v[ESTICA] + 0.0012 * v[NARIZ]
		sk.set_bone_pose_position(bc, sk.get_bone_rest(bc).origin + Vector3(s * x, y, -0.0016 * sm + 0.0028 * v[BICO] - 0.001 * v[APERTADOS]) * u)
		var bb := Bn.SOBRANCELHA_E if s == 1 else Bn.SOBRANCELHA_D
		var inn := v[TESTA_DENTRO]
		var out := v[TESTA_FORA]
		var fr := v[FRANZIR]
		sk.set_bone_pose_position(bb, sk.get_bone_rest(bb).origin + Vector3(-s * 0.0034 * fr, 0.0070 * (inn + out) * 0.5 - 0.0052 * fr + 0.0004, 0.0) * u)
		# a ponta de dentro sobe na tristeza e desce na raiva
		sk.set_bone_pose_rotation(bb, Quaternion(Vector3(0, 0, 1), deg_to_rad(s * (-9.0 * (inn - out) + 8.0 * fr))))
		var bl := Bn.PALPEBRA_E if s == 1 else Bn.PALPEBRA_D
		var ly := val[PISCAR_E if s == 1 else PISCAR_D] if _has[PISCAR_E] == 0 else 0.0
		# a pálpebra acompanha o olhar para baixo e para cima
		var lid := 26.0 * ly - 2.5 * (1.0 - ly) + (1.0 - ly) * (6.0 * v[APERTA] - 4.5 * v[ABERTOS] - 0.28 * _eye.y)
		sk.set_bone_pose_rotation(bl, Quaternion(Vector3.RIGHT, deg_to_rad(clampf(lid, -8.0, 27.0))))
		var be := Bn.OLHO_E if s == 1 else Bn.OLHO_D
		sk.set_bone_pose_rotation(be, Quaternion(Vector3.UP, deg_to_rad(_eye.x)) * Quaternion(Vector3.RIGHT, deg_to_rad(-_eye.y)))
