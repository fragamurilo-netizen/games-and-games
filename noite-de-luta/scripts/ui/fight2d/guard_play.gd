extends RefCounted
## O que os dois fazem entre um golpe e outro na luta 3D: jab que não sai, mão da frente tateando, direto
## ameaçado, troca de nível, cabeça fora da linha e ombro que puxa a guarda. O motor da luta não sabe de
## nada disto: nenhum gesto pontua, cansa ou toca no outro.
## A agenda sai só do relógio de cada atleta (`rhythm`) e de quem ele é: a mesma luta dá os mesmos gestos.
## O que aparece vai para a pose de `capture_layer.gd`, que a reprise guarda quadro a quadro.

enum { NADA, JAB, MAO, DIRETO, NIVEL, CABECA, OMBRO, REAGE }
## Um gesto por janela destas, em segundos do relógio do atleta. A janela seguinte só abre depois dele.
const WINDOW := 1.15
## Duração de cada gesto, em segundos.
const LASTS := [0.0, 0.50, 0.82, 0.46, 0.72, 0.94, 0.40, 0.46]
## Quanto quem viu a ameaça demora a responder.
const LAG := 0.17
## Peso de cada gesto por escola: jab, mão, direto, nível, cabeça, ombro. O último número é a vontade geral.
const TASTE := {
	"mma": [3.0, 2.0, 1.4, 1.6, 1.6, 1.4, 0.70],
	"boxe": [3.4, 1.2, 1.6, 0.5, 3.4, 2.0, 0.82],
	"thai": [1.4, 3.2, 1.0, 0.3, 0.5, 1.4, 0.56],
	"kick": [3.0, 1.8, 1.8, 0.4, 1.4, 2.0, 0.70],
	"dutch": [2.8, 1.4, 2.0, 0.6, 1.8, 2.0, 0.70],
	"kyokushin": [1.6, 2.4, 1.6, 0.2, 0.5, 1.6, 0.52],
	"karate": [3.2, 1.8, 2.2, 0.8, 0.8, 2.0, 0.78],
	"tkd": [2.4, 1.6, 1.4, 0.5, 1.0, 2.2, 0.72],
	"capoeira": [1.4, 1.6, 1.0, 1.8, 2.4, 1.6, 0.72],
	"wrestler": [1.6, 2.4, 1.0, 4.0, 0.9, 0.8, 0.78],
	"greco": [1.0, 3.4, 0.8, 2.2, 0.8, 0.8, 0.60],
	"judo": [1.0, 3.6, 0.8, 1.4, 0.6, 1.0, 0.56],
	"sambo": [1.8, 2.0, 1.8, 3.0, 1.0, 1.0, 0.68],
	"sumo": [0.8, 3.0, 0.6, 1.6, 0.4, 0.8, 0.46],
	"bjj": [1.6, 2.6, 1.0, 2.4, 0.7, 1.0, 0.56],
}

## Quanto cada um está livre para brincar: sobe na guarda parada, some assim que sai um golpe.
var _calm := [0.0, 0.0]
## Quanto do gesto está no corpo agora, para as provas.
var weight := [0.0, 0.0]
## O gesto em curso, a que velocidade ele corre (fases por segundo) e quanto dele já entrou.
var _now := [[NADA, 0.0, 0.0, 0.0], [NADA, 0.0, 0.0, 0.0]]
var _rate := [0.0, 0.0]
var _enter := [1.0, 1.0]
## O gesto interrompido no meio, que acaba de sair enquanto o novo entra, e quanto dele ainda sobra.
var _gone := [[NADA, 0.0, 0.0, 0.0], [NADA, 0.0, 0.0, 0.0]]
var _stay := [0.0, 0.0]


func reset(i: int) -> void:
	_calm[i] = 0.0
	weight[i] = 0.0
	_now[i] = [NADA, 0.0, 0.0, 0.0]
	_gone[i] = [NADA, 0.0, 0.0, 0.0]
	_rate[i] = 0.0
	_enter[i] = 1.0
	_stay[i] = 0.0


static func _roll(n: int, i: int, salt: int) -> float:
	return fposmod(sin(float(n) * 12.9898 + float(i) * 78.233 + float(salt) * 37.719) * 43758.5453, 1.0)


## O gosto do atleta: o da escola dele, mexido na Oficina ou não.
static func taste_of(r: Rig2D) -> Array:
	return r.capture_style.get("taste", TASTE.get(r.family(), TASTE.mma))


## O gesto deste atleta no instante `t` do relógio dele: [qual, fase de 0 a 1, sorteio].
static func planned(i: int, taste: Array, phase: float, t: float) -> Array:
	var clock := t + phase * 1.7
	var n := floori(clock / WINDOW)
	var salt := i + roundi(phase * 100.0)
	if _roll(n, salt, 1) > float(taste[6]):
		return [NADA, 0.0, 0.0]
	var total := 0.0
	for k in 6:
		total += float(taste[k])
	var pick := _roll(n, salt, 2) * total
	var kind := JAB
	for k in 6:
		pick -= float(taste[k])
		if pick <= 0.0:
			kind = k + 1
			break
	var lasts: float = LASTS[kind]
	var start := _roll(n, salt, 3) * (WINDOW - lasts)
	var p := (clock - float(n) * WINDOW - start) / lasts
	return [kind, p, _roll(n, salt, 4)] if p > 0.0 and p < 1.0 else [NADA, 0.0, 0.0]


## O gesto deste quadro, sem salto: o que já corria quando foi chamado entra aos poucos, e o que foi cortado no meio acaba de
## sair. A agenda segue andando por baixo de uma finta ou de uma entrada, e sem isto ela aparecia pela metade quando elas acabavam.
## O aviso do rival na luta jogada não espera nada disso.
func pick(i: int, r: Rig2D, foe: Rig2D, cue: Dictionary, dt: float, hurt: float) -> Array:
	var fresh := _choose(i, r, foe, cue, dt, hurt)
	var old: Array = _now[i]
	var step := float(fresh[1]) - float(old[1])
	if int(fresh[0]) == int(old[0]) and is_equal_approx(float(fresh[2]), float(old[2])) and step > -0.02:
		if dt > 0.0001 and step > 0.0:
			_rate[i] = minf(step / dt, 4.0)
	else:
		if int(old[0]) != NADA and float(old[1]) < 0.97:
			_gone[i] = [old[0], old[1], old[2], float(old[3]) * smoothstep(0.0, 1.0, float(_enter[i]))]
			_stay[i] = 1.0
		_enter[i] = 1.0 if float(fresh[1]) < 0.10 or cue.has("player") else 0.0
	_now[i] = fresh
	_enter[i] = move_toward(float(_enter[i]), 1.0, dt / 0.26)
	_stay[i] = move_toward(float(_stay[i]), 0.0, dt / 0.22)
	_gone[i][1] = minf(1.0, float(_gone[i][1]) + float(_rate[i]) * dt * 0.5)
	return [fresh[0], fresh[1], fresh[2], float(fresh[3]) * smoothstep(0.0, 1.0, float(_enter[i]))]


## O que ainda sobra do gesto cortado.
func _leaving(i: int) -> Array:
	var g: Array = _gone[i]
	return [g[0], g[1], g[2], float(g[3]) * smoothstep(0.0, 1.0, float(_stay[i]))]


## Quanto a bacia do atleta `i` anda com o gesto em curso e com o que está saindo.
func sit(i: int, gesture: Array) -> Vector3:
	return seat(gesture) + (seat(_leaving(i)) if float(_stay[i]) > 0.0 else Vector3.ZERO)


## O gesto que manda neste quadro. A finta que o motor conta (`finta`) sempre aparece; fora dela vale a
## agenda, e quem viu a ameaça do outro responde um instante depois.
func _choose(i: int, r: Rig2D, foe: Rig2D, cue: Dictionary, dt: float, hurt: float) -> Array:
	var kind := String(cue.get("type", ""))
	# `quiet`: ele está no meio de um soco de `punch_flow_3d.gd`, e a guarda só espera a mão voltar.
	var open: bool = kind in ["", "move", "pausa", "estudo"] and String(cue.get("pos", "")) == "solto" and not cue.has("quiet")
	_calm[i] = move_toward(float(_calm[i]), 1.0 if open else 0.0, dt * (1.5 if open else 9.0))
	if kind == "finta":
		var p := clampf(float(cue.p), 0.0, 1.0)
		if int(cue.get("side", -1)) == i:
			if cue.get("measure",false):
				# A mira é resolvida sobre o comprimento real deste
				# braço depois de ler a captura, sem somar outro jab.
				return [NADA,0.0,0.0,0.0]
			var shown := NIVEL if String(cue.get("zone", "head")) == "body" or r.family() in ["wrestler", "sambo", "greco"] else JAB
			return [shown, p, 0.5, 1.0]
		return [REAGE, clampf((p - 0.22) / 0.78, 0.0, 1.0), 0.5, 1.0 if bool(cue.get("ok", false)) else 0.35]
	# O atleta controlado nunca finge um ataque por conta própria.
	# O rival também não deve reagir a uma finta que não aconteceu.
	if boxing_or_done(r) or not cue.has("rhythm") or foe == null or int(cue.get("player", -1)) == i or cue.has("quiet"):
		return [NADA, 0.0, 0.0, 0.0]
	if cue.has("player"):
		var tell: Vector3 = cue.tell
		if tell.z > 0.0:
			return [NIVEL, tell.z * 0.38, 0.50, 0.85]
		if tell.y > 0.0:
			return [OMBRO, tell.y * 0.38, 0.50, 0.72]
		if tell.x > 0.0:
			return [MAO, tell.x * 0.25, 0.50, 0.72]
		return [NADA, 0.0, 0.0, 0.0]
	if cue.has("dart") and hurt < 0.2:
		# Entrou na distância com uma ameaça: a mão ou o nível sai junto com o passo, e o outro responde.
		var dart: Array = cue.dart
		var step := float(dart[1])
		if int(dart[0]) == i:
			if bool(dart[2]):
				return [REAGE, clampf(step / 0.62, 0.0, 1.0), 0.5, 0.5]
			var shown := NIVEL if bool(dart[3]) else (DIRETO if float(dart[4]) > 0.78 else (MAO if float(dart[4]) < 0.22 else JAB))
			return [shown, clampf(step / 0.66, 0.0, 1.0), float(dart[4]), 1.0]
		if not bool(dart[2]):
			return [REAGE, clampf((step - 0.14) / 0.70, 0.0, 1.0), 0.5, 0.95]
	var time: Vector2 = cue.rhythm
	var free := smoothstep(0.25, 0.9, float(_calm[i])) * (1.0 - hurt) * (1.0 - 0.45 * clampf(r.winded, 0.0, 1.0))
	var mine := planned(i, taste_of(r), float(r.manner.phase), time[i])
	if int(mine[0]) != NADA:
		return [mine[0], mine[1], mine[2], free]
	var o := 1 - i
	var seen := planned(o, taste_of(foe), float(foe.manner.phase), time[o] - LAG)
	if int(seen[0]) in [JAB, DIRETO, NIVEL] and float(seen[2]) < 0.72:
		return [REAGE, seen[1], seen[2], free * 0.85]
	return [NADA, 0.0, 0.0, 0.0]


static func boxing_or_done(r: Rig2D) -> bool:
	return r.boxing or r.ko or not r.plant


## Quanto a bacia desce e vai para a frente com o gesto, em pernas (frente, cima, lado).
static func seat(gesture: Array) -> Vector3:
	var p := clampf(float(gesture[1]), 0.0, 1.0)
	var w := smoothstep(0.0, 0.28, p) * (1.0 - smoothstep(0.37, 0.95, p)) * float(gesture[3])
	match int(gesture[0]):
		JAB, DIRETO:
			return Vector3(0.045, -0.018, 0.0) * w
		NIVEL:
			return Vector3(0.050, -0.105, 0.0) * w
		CABECA:
			return Vector3(0.0, -0.030, 0.020 * _swing(gesture)) * absf(_swing(gesture)) * float(gesture[3])
		REAGE:
			return Vector3(-0.040, -0.014, 0.0) * w
	return Vector3.ZERO


## Ida para um lado e volta pelo outro: a cabeça sai da linha duas vezes.
static func _swing(gesture: Array) -> float:
	var side := 1.0 if float(gesture[2]) < 0.5 else -1.0
	var p := clampf(float(gesture[1]), 0.0, 1.0)
	return sin(TAU * p) * side * smoothstep(0.0,0.18,p) * (1.0-smoothstep(0.82,1.0,p))


## Soma o gesto à guarda gravada, por cima do que ainda está saindo. `C` é a camada de captura, dona dos ossos e das gravações.
func apply(i: int, pose: PackedVector3Array, gesture: Array, C: GDScript) -> PackedVector3Array:
	if float(_stay[i]) > 0.0:
		pose = _add(i, pose, _leaving(i), C)
	return _add(i, pose, gesture, C)


func _add(i: int, pose: PackedVector3Array, gesture: Array, C: GDScript) -> PackedVector3Array:
	var kind := int(gesture[0])
	var amount := float(gesture[3])
	weight[i] = 0.0
	if kind == NADA or amount <= 0.01 or pose.size() < C.UPPER:
		return pose
	var p := clampf(float(gesture[1]), 0.0, 1.0)
	# Sai depressa e volta mais devagar, como quem quer que o outro veja.
	var w := smoothstep(0.0, 0.34, p) * (1.0 - smoothstep(0.42, 1.0, p)) * amount
	weight[i] = w
	match kind:
		JAB, DIRETO:
			var front := kind == JAB
			var c: Dictionary = C.clip("jab" if front else "direto", int(float(gesture[2]) * 97.0))
			if c.is_empty():
				return pose
			# A gravação do soco anda até pouco antes do alvo e recolhe dali.
			var blow: PackedVector3Array = C.read(c, float(c.hit) - lerpf(15.0, 3.5, smoothstep(0.0, 0.40, p)), false)
			var arm := w * (0.88 if front else 0.70)
			var up: int = C.L_UP if front else C.R_UP
			var fore: int = C.L_FORE if front else C.R_FORE
			pose[up] = C._toward(pose[up], blow[up], arm)
			pose[fore] = C._toward(pose[fore], blow[fore], arm)
			for n: int in [C.CHEST_F, C.CHEST_U, C.NECK]:
				pose[n] = C._toward(pose[n], blow[n], w * 0.42)
		MAO:
			# A mão da frente vai duas vezes medir a luva do outro.
			var c: Dictionary = C.clip("jab", int(float(gesture[2]) * 97.0))
			if c.is_empty():
				return pose
			var blow: PackedVector3Array = C.read(c, float(c.hit) - 2.0, false)
			# O ombro inicia a segunda tentativa enquanto a mão ainda
			# recua. O cotovelo mantém alguma flexão entre os dois toques.
			var first := smoothstep(0.0,0.215,p)*(1.0-smoothstep(0.265,0.575,p))
			var next := smoothstep(0.385,0.635,p)*(1.0-smoothstep(0.675,1.0,p))
			var tap := (first+next*lerpf(0.63,0.93,float(gesture[2])))*amount
			var shoulder := smoothstep(0.0,0.17,p)*(1.0-smoothstep(0.61,0.97,p))*amount
			_bend(pose, C, -0.028*shoulder, 0.047*shoulder, 0.32)
			pose[C.R_FORE] = C._toward(pose[C.R_FORE],Vector3(0.35,0.92,-0.17).normalized(),0.18*shoulder)
			weight[i] = tap
			pose[C.L_UP] = C._toward(pose[C.L_UP], blow[C.L_UP], tap * 0.68)
			pose[C.L_FORE] = C._toward(pose[C.L_FORE], (blow[C.L_FORE] + Vector3(0.0, 0.25, 0.10)).normalized(), tap * 0.74)
		NIVEL:
			# Joelho, quadril e mãos descem juntos para as pernas do outro; o rosto continua nele.
			_bend(pose, C, 0.0, deg_to_rad(21.0) * w, 0.45)
			for n: int in [C.R_FORE, C.L_FORE]:
				pose[n] = C._toward(pose[n], Vector3(0.90, -0.30, -0.10 if n == C.R_FORE else 0.10).normalized(), w * 0.62)
			for n: int in [C.R_UP, C.L_UP]:
				pose[n] = C._toward(pose[n], Vector3(0.55, -0.82, 0.0).normalized(), w * 0.45)
		CABECA:
			var side := _swing(gesture) * amount
			weight[i] = absf(side)
			_bend(pose, C, deg_to_rad(15.0) * side, deg_to_rad(6.0) * absf(side), 0.8)
		OMBRO:
			# O ombro da frente dispara e o braço fica.
			var spin := Basis(Vector3.UP, deg_to_rad(-13.0) * w)
			for n: int in [C.CHEST_F, C.HEAD_F]:
				pose[n] = (spin * pose[n]).normalized() if n == C.CHEST_F else pose[n]
			_bend(pose, C, 0.0, deg_to_rad(5.0) * w, 0.6)
		REAGE:
			# Comprou a ameaça: o tronco recua e as luvas sobem para o rosto.
			_bend(pose, C, 0.0, deg_to_rad(-7.0) * w, 0.5)
			for n: int in [C.R_FORE, C.L_FORE]:
				pose[n] = C._toward(pose[n], Vector3(0.34, 0.92, -0.16 if n == C.R_FORE else 0.16).normalized(), w * 0.45)
	return pose


## Inclina o tronco em torno do quadril: `roll` para o lado, `bow` para a frente. A cabeça acompanha só em parte.
static func _bend(pose: PackedVector3Array, C: GDScript, roll: float, bow: float, head: float) -> void:
	var trunk := Basis(Vector3(1, 0, 0), roll) * Basis(Vector3(0, 0, -1), bow)
	for n: int in [C.CHEST_F, C.CHEST_U, C.NECK]:
		pose[n] = (trunk * pose[n]).normalized()
	var nod := Basis(Vector3(1, 0, 0), roll * head) * Basis(Vector3(0, 0, -1), bow * (head - 0.4))
	for n: int in [C.HEAD_F, C.HEAD_U]:
		pose[n] = (nod * pose[n]).normalized()
