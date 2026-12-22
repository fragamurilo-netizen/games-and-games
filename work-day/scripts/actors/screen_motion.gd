extends RefCounted
## O corpo de quem está no computador fazendo outra coisa: rola a tela com o queixo na mão, joga
## grudado no monitor, torce de punho fechado, cochila, se esconde. Recebe do NpcExpression o jeito
## (`emo.office.tela`) e mistura por cima da digitação normal, sem trocar de pose nem de cadeira.

const B := preload("res://scripts/actors/human_builder.gd")

var kind := ""
var weight := 0.0
var lid := 0.0                 # pálpebra extra (cochilo, susto)
var grin := 0.0                # sorriso que a tela arranca
var _at := 0.0                 # tempo desde que começou


func update(a: HumanAnimator, delta: float) -> void:
	var want: String = a.emo.get("office", {}).get("tela", "") if a.pose == "digitar" else ""
	if want != kind:
		weight = move_toward(weight, 0.0, delta * 3.2)
		if weight <= 0.0:
			kind = want
			_at = 0.0
	elif kind != "":
		weight = move_toward(weight, 1.0, delta * 1.9)
	_at += delta
	lid = 0.0
	grin = 0.0
	if weight <= 0.0:
		return
	var c := a._work_clock + a._var * 40.0
	match kind:
		"dorme":
			lid = 34.0 * smoothstep(1.0, 4.0, _at) * weight
		"assiste":
			grin = 0.9 * _burst(c, 9.0, 0.34) * weight
		"rolar":
			grin = 0.5 * _burst(c, 13.0, 0.3) * weight
		"suspira":
			grin = 0.35 * weight
			lid = 7.0 * weight
		"panico", "disfarca":
			lid = -6.0 * weight
		"joga":
			lid = -2.5 * weight
		"torce":
			grin = (0.8 * _burst(c, 11.0, 0.22) - 0.4 * _burst(c + 5.0, 11.0, 0.3)) * weight


## Pulso que sobe e desce uma vez a cada `period`, ocupando a fração `share`.
static func _burst(c: float, period: float, share: float) -> float:
	var u := fposmod(c, period) / period
	return smoothstep(0.0, share * 0.3, u) * (1.0 - smoothstep(share * 0.6, share, u))


## Tronco e cabeça. Vem depois do ritmo de trabalho e o substitui aos poucos.
func pose(a: HumanAnimator, r: Array) -> void:
	var c := a._work_clock + a._var * 40.0
	var lean := 6.0
	var pitch := 4.0
	var yaw := 0.0
	var tilt := 0.0
	var chest := 0.0
	var shrug := 0.0
	var mouse := 1.0
	var tap := 0.0
	match kind:
		"rolar":
			lean = 13.0
			pitch = 9.0 + 3.0 * sin(c * 0.6)
			tilt = -9.0
			yaw = 4.0 * sin(c * 0.33)
			chest = 5.0
		"suspira":
			var sigh := _burst(c, 8.0, 0.55)
			lean = 17.0 - 5.0 * sigh
			pitch = 6.0 - 5.0 * sigh
			tilt = 8.0 * sin(c * 0.4)
			chest = 5.0 - 7.0 * sigh
			shrug = 6.0 * sigh
		"assiste":
			var laugh := _burst(c, 9.0, 0.34)
			lean = -9.0 + 7.0 * laugh
			pitch = 5.0 - 9.0 * laugh + 2.2 * laugh * sin(c * 21.0)
			chest = 2.6 * laugh * sin(c * 21.0)
			shrug = 5.0 * laugh
			tilt = 3.0 * sin(c * 0.29)
		"torce":
			var close := _burst(c, 11.0, 0.5)
			lean = 12.0 + 7.0 * close + 1.6 * sin(c * 5.0) * close
			pitch = 2.0
			shrug = 5.0 + 6.0 * close
			yaw = 5.0 * sin(c * 0.9)
			mouse = 0.0
		"joga":
			lean = 19.0 + 2.0 * sin(c * 0.7)
			pitch = -2.0 + 1.5 * sin(c * 2.3)
			tilt = 7.0 * sin(c * 1.13) * _burst(c, 6.0, 0.8)
			yaw = 4.0 * sin(c * 1.7)
			shrug = 6.0
			mouse = 0.0 if a._var > 0.4 else 1.0
			tap = 1.0
		"aposta":
			lean = 15.0
			pitch = 2.0 + 4.0 * _burst(c, 7.0, 0.4)
			yaw = 3.0 * sin(c * 1.9)
			shrug = 7.0
			tap = 1.0
		"le":
			lean = 11.0
			pitch = 6.0 + 2.0 * sin(c * 0.35)
			yaw = 6.5 * sin(c * 1.25)
			tilt = 5.0
		"digita":
			lean = 9.0
			pitch = 9.0
			mouse = 0.0
			tap = 1.0
			yaw = 3.0 * sin(c * 0.8)
			shrug = 2.0
		"disfarca":
			var peek := _burst(c, 6.5, 0.45)
			lean = 14.0
			pitch = 6.0 - 7.0 * peek
			yaw = 46.0 * peek * (1.0 if int(c / 6.5) % 2 else -1.0)
			shrug = 9.0
			chest = 5.0
		"dorme":
			var deep := smoothstep(0.6, 4.0, _at)
			var nod := pow(maxf(0.0, sin(c * 0.62)), 5.0)
			lean = 6.0 + 9.0 * deep
			pitch = 12.0 + 22.0 * deep - 17.0 * nod
			tilt = 13.0 * deep * (1.0 - 0.6 * nod)
			chest = 7.0 * deep + 1.8 * sin(c * 0.9)
			mouse = 0.0
		"panico":
			lean = -5.0 + 3.0 * sin(c * 3.0)
			pitch = 2.0
			yaw = 11.0 * sin(c * 2.2)
			shrug = 9.0
	var w := weight
	a._pause_weight *= 1.0 - w
	a._mouse = lerpf(a._mouse, mouse, w)
	a.finger_tap = lerpf(a.finger_tap, tap, w)
	a._eye_lead = a._eye_lead.lerp(Vector2(8.0 * sin(c * 2.6), -3.0) if kind == "le" else Vector2.ZERO, w)
	r[B.COLUNA] = (r[B.COLUNA] as Quaternion).slerp(HumanAnimator.qx(lean), w)
	r[B.PEITO] = (r[B.PEITO] as Quaternion).slerp(HumanAnimator.qx(chest), w)
	r[B.OMBRO_E] = (r[B.OMBRO_E] as Quaternion).slerp(HumanAnimator.qz(shrug), w)
	r[B.OMBRO_D] = (r[B.OMBRO_D] as Quaternion).slerp(HumanAnimator.qz(-shrug), w)
	var head := HumanAnimator.qy(yaw) * HumanAnimator.qz(tilt) * HumanAnimator.qx(pitch - 0.5 * lean - 0.7 * chest)
	r[B.CABECA] = (r[B.CABECA] as Quaternion).slerp(head, w)


## Onde fica cada mão: [punho, orientação, junto ao rosto 0..1]. Vazio = teclado e mouse de sempre.
func hand(a: HumanAnimator, r: Array, root: Vector3, s: int) -> Array:
	var c := a._work_clock + a._var * 40.0
	var spot := ""
	match kind:
		"rolar", "le":
			spot = "queixo" if s > 0 else ""
		"suspira":
			spot = "queixo"
		"assiste":
			spot = "colo" if s > 0 else ("boca" if _burst(c, 9.0, 0.34) > 0.3 and a._var > 0.5 else "")
		"torce":
			spot = "punho"
		"aposta":
			spot = "cabelo" if s > 0 else ""
		"disfarca":
			spot = "tela" if s > 0 else ""
		"dorme":
			spot = "queixo" if s > 0 and _at < 5.0 and a._var > 0.5 else "mesa"
		"panico":
			spot = "cabelo" if fposmod(c, 9.0) < 5.0 else ("queixo" if s > 0 else "")
	if spot == "":
		return []
	var qx := HumanAnimator.qx
	var qy := HumanAnimator.qy
	var qz := HumanAnimator.qz
	var flat: Quaternion = qy.call(-s * 18.0) * qz.call(90.0 * s) * qx.call(-90.0)
	if spot == "colo":
		return [Vector3(0.12 * s, 0.72, 0.24), flat, 0.0]
	if spot == "mesa":
		return [Vector3(0.13 * s, 0.80, 0.40), qy.call(-s * 48.0) * qz.call(90.0 * s) * qx.call(-90.0), 0.0]
	if spot == "tela":
		return [Vector3(0.24 * s, 0.93, 0.47), qy.call(-s * 12.0) * qz.call(16.0 * s) * qx.call(-160.0), 0.0]
	var h: float = a.H
	if spot == "punho":
		var beat := _burst(c, 11.0, 0.5)
		var up := 0.17 * h * _burst(c, 11.0, 0.22)
		return [Vector3(0.13 * s, 0.87 + 0.012 * sin(c * 9.0 + s) * beat + up, 0.34), qy.call(-s * 25.0) * qz.call(20.0 * s) * qx.call(-150.0), 0.4]
	# Apoios no rosto seguem a cabeça de verdade, com a inclinação da coluna.
	var at := a._rest_root + root
	var turn: Quaternion = r[B.RAIZ]
	for bone: int in [B.COLUNA, B.PEITO, B.PESCOCO, B.CABECA]:
		at += turn * a.sk.get_bone_rest(bone).origin
		turn *= r[bone]
	match spot:
		"queixo":
			var both: bool = kind == "suspira"
			return [at + turn * Vector3((0.040 if both else 0.034) * s, -0.052, 0.048) * h, turn * qz.call(12.0 * s) * qx.call(168.0), 1.0]
		"boca":
			return [at + turn * Vector3(0.022 * s, -0.045, 0.085) * h, turn * qz.call(38.0 * s) * qx.call(166.0), 1.0]
	return [at + turn * Vector3(0.058 * s, 0.006, 0.050) * h, turn * qz.call(20.0 * s) * qx.call(160.0), 1.0]


## Mão fechada na torcida e no susto.
func grip() -> float:
	return weight * (0.85 if kind == "torce" else (0.35 if kind in ["rolar", "le", "suspira"] else 0.0))
