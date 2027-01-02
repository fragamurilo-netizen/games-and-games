extends RefCounted
## A câmera da contagem no ringue. Quem caiu e o juiz abaixado sobre ele enchem o quadro, e quem derrubou espera longe.
## Na queda do jogador a imagem balança e tomba com o corpo dele: endireitar o analógico endireita o mundo.

const FOV := 30.0
## Até aqui a queda passa no plano em que o golpe foi dado, e no fim o plano aberto volta antes de o juiz mandar seguir.
const FALL_S := 1.15
const BACK_S := 0.80
const ROLL := 0.13


static func on(stage: FightStage2D) -> bool:
	if not stage.is_counting() or stage._ended or stage.on_tape():
		return false
	var spent := float(stage._act.p) * float(stage._act.dur)
	return spent > FALL_S and float(stage._act.dur) - spent > BACK_S


static func lens(v: FightView3D, delta: float, cut: bool) -> void:
	var stage := v.brain
	var still := AppSettings.reduce_motion
	var mine: bool = stage._act.has("rise")
	var fell := 1 - clampi(int(stage._act.side), 0, 1)
	var f: Dictionary = v._figs[fell]
	var dir := float((f.rig as Rig2D).dir)
	var tall := float((f.rig as Rig2D).height_k)
	var box := AABB(f.frame_head, Vector3.ZERO).expand(f.frame_hip).expand(Vector3(f.frame_hip.x, 0.0, f.frame_hip.z))
	var judge: Dictionary = v._ref_fig
	if not judge.is_empty() and judge.root.visible and judge.has("official_head"):
		box = box.expand((judge.root as Node3D).transform * Vector3(judge.official_head))
	box = box.grow(0.85 * tall)
	# De frente para quem caiu quando é ele quem precisa levantar; por trás dele, com o outro ao fundo, na queda do rival.
	var yaw := dir * (0.58 if mine else -0.66)
	var pitch := 0.10 if mine else 0.15
	if not still:
		var t := v._t
		yaw += (0.045 * sin(t * 0.83) if mine else 0.03 * sin(t * 0.4))
		pitch += 0.016 * sin(t * 1.27) if mine else 0.0
	var forward := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var up := forward.cross(right)
	var c := box.get_center()
	var aspect := maxf(0.5, float(v._vp.size.x) / maxf(1.0, float(v._vp.size.y)))
	var tv := tan(deg_to_rad(FOV * 0.5))
	var dist := 0.0
	for i in 8:
		var edge := box.get_endpoint(i) - c
		dist = maxf(dist, edge.dot(forward) + maxf(absf(edge.dot(up)) * 1.16, absf(edge.dot(right)) / aspect * 1.10) / tv)
	dist = clampf(dist, 13.0, 34.0)
	if not still:
		dist *= lerpf(1.10, 1.0, smoothstep(0.0, 4.0, v._shot_age))
	# O mostrador do equilíbrio fica no pé da tela: o corpo sobe no quadro.
	c.y -= dist * tv * (0.20 if mine else 0.06)
	var spot := c + forward * dist
	spot.y = maxf(spot.y, 0.9)
	var k := 1.0 if cut else 1.0 - exp(-2.6 * delta)
	v._cam_pos = v._cam_pos.lerp(v._above_crowd(spot), k)
	v._cam_look = v._cam_look.lerp(c, k)
	v._cam.fov = FOV
	v._live_distance = 0.0
	var tip := float(stage._act.get("lean", 0.0)) if mine and not still else 0.0
	v._tilt = lerpf(0.0 if cut else v._tilt, clampf(tip, -1.1, 1.1) * ROLL, 1.0 if cut else 1.0 - exp(-9.0 * delta))
