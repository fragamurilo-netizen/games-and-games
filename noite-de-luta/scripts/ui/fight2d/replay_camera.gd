class_name ReplayCamera
extends RefCounted
## As câmeras da reprise. Cada uma tem um trabalho, como na transmissão:
## `aberta` mostra o lance inteiro da beira da jaula e `alta` é a grua. As duas ficam do lado da câmera principal: o
## árbitro acompanha a luta pelo fundo, e do outro lado as costas dele tapam quem bate;
## `impacto` corre de lado, colada no ponto do contato, do lado do membro que bate;
## `rasteira` fica no chão, na beira da lona, para chute na perna e queda;
## `giro` dá a volta em torno dos dois com a imagem parada no contato;
## `autor` fica no rosto de quem bateu, por cima de quem cai: o outro some pela borda de baixo;
## `marreta` fica junto de quem caiu e olha para cima, para quem foi atrás e continua batendo;
## `batida` fecha no rosto e nas mãos de quem está preso na finalização, de onde o outro corpo não tapa.
## Quem decide a ordem das tomadas é `replay_plan.gd`.

const SHOTS := ["aberta", "alta", "impacto", "rasteira", "giro", "autor", "marreta", "batida"]
## Os que mostram os dois corpos inteiros.
const WHOLE := ["aberta", "alta"]
## Abertura da lente, altura do quadro (em alturas de cabeça do corpo, U) e inclinação de cada câmera.
const LENS := {
	"impacto": {"fov": 17.0, "tall": 3.7, "pitch": 3.0},
	"rasteira": {"fov": 25.0, "tall": 4.9, "pitch": 1.0},
	"giro": {"fov": 34.0, "tall": 5.5, "pitch": 3.0},
	"autor": {"fov": 15.0, "tall": 3.5, "pitch": 2.0},
	"marreta": {"fov": 30.0, "tall": 5.0, "pitch": -4.0},
	"batida": {"fov": 21.0, "tall": 4.0, "pitch": 16.0},
	"aberta": {"fov": 24.0, "tall": 6.6, "pitch": 4.0},
	"alta": {"fov": 26.0, "tall": 7.0, "pitch": 29.0},
}
## Volta da câmera com a imagem parada, em radianos.
const SWEEP := 2.35
const PARTS := {"frame_head": 0.66, "frame_hip": 0.74, "na_glove": 0.43, "fa_glove": 0.43, "nl_foot": 0.34, "fl_foot": 0.34}

var pos := Vector3.ZERO
var look := Vector3.ZERO
var fov := 27.0
var _shot := ""
var _yaw := 0.0
var _tilt := -1.0 ## inclinação escolhida no corte (negativa: a da tabela)
var _dist := 0.0


## Devolve se filmou. `figs` são os dois corpos em cena e `ref` onde está o árbitro (ou nulo).
func aim(figs: Array, stage: FightStage2D, cut: bool, delta: float, aspect: float, ref: Variant) -> bool:
	var shot := stage.replay_shot()
	if shot not in SHOTS or figs.size() != 2 or not figs[0].has("frame_head") or not figs[1].has("frame_head"):
		_shot = ""
		return false
	cut = cut or shot != _shot
	if cut and shot in WHOLE and minf((figs[0].frame_head as Vector3).y, (figs[1].frame_head as Vector3).y) < 3.4:
		# Com alguém já no chão quem filma é a câmera da lona, que procura os rostos.
		_shot = ""
		return false
	_shot = shot
	var info := stage.replay_info()
	var side := int(info.get("side", 0))
	side = side if side in [0, 1] else 0
	var hitter: Dictionary = figs[side]
	var target: Dictionary = figs[1 - side]
	if cut:
		_tilt = -1.0
		_yaw = _open_face(hitter, target, ref) if shot == "batida" else _choose(hitter, target, String(info.get("code", "")), ref, shot)
	var lens: Dictionary = LENS[shot]
	var h := float(target.rig.height_k)
	var tall := float(lens.tall) * h
	if shot == "impacto" and String(info.get("z", "head")) == "body":
		# No corpo entram a cabeça, que mostra a dor, e a linha da cintura.
		tall *= 1.22
	var point := _point(hitter, target, info, shot)
	fov = float(lens.fov)
	var tv := tan(deg_to_rad(fov * 0.5))
	var travel := _travel(stage, info)
	var yaw := _yaw
	var pitch := deg_to_rad(float(lens.pitch)) if _tilt < 0.0 else _tilt
	match shot:
		"giro":
			yaw += SWEEP * (travel - 0.5)
			pitch += deg_to_rad(5.0) * sin(travel * PI)
			tall *= 1.0 - 0.14 * sin(travel * PI)
		"impacto":
			# O operador fecha um pouco enquanto a imagem afunda.
			yaw += 0.12 * (travel - 0.5)
			tall *= 1.06 - 0.12 * travel
		"rasteira":
			yaw += 0.18 * (travel - 0.5)
		"autor":
			yaw += 0.10 * (travel - 0.5)
			tall *= 1.08 - 0.16 * travel
		"marreta", "batida":
			yaw += 0.16 * (travel - 0.5)
		"aberta":
			yaw += 0.16 * (travel - 0.5)
		"alta":
			# A grua desce um pouco enquanto corre de lado.
			yaw += 0.30 * (travel - 0.5)
			pitch -= deg_to_rad(9.0) * travel
	var axis := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var up := axis.cross(right)
	var dist := tall / (2.0 * tv)
	if shot in WHOLE or shot != "giro" and String(info.get("type", "")) in ["queda", "segura_chute"]:
		dist = maxf(dist, _fit([hitter, target], point, axis, right, up, tv, aspect))
	elif shot == "giro":
		# Na volta cortam-se as pernas, nunca um dos dois: a distância entre eles é que abre a lente.
		dist = maxf(dist, ((hitter.frame_hip - target.frame_hip) * Vector3(1, 0, 1)).length() * 0.5 + 2.9 * h / (2.0 * tv * minf(1.0, aspect)))
	else:
		# Num quadro em pé a largura manda: cabem a cabeça de quem recebe e o ombro de quem bate.
		dist = maxf(dist, 2.6 * h / (2.0 * tv * aspect))
		if aspect < 0.9 and shot == "impacto":
			# E quem vem de longe, na joelhada e no chute, entra com o corpo: a lente abre até ele, sem passar de uma vez e meia.
			dist = minf(maxf(dist, (absf((hitter.frame_hip - point).dot(right)) + 0.9 * h) / (tv * aspect)), dist * 1.5)
	var ease := 1.0 if cut else 1.0 - exp(-(9.0 if shot == "giro" else 5.5) * delta)
	look = look.lerp(point, ease)
	_dist = dist if cut or _dist <= 0.0 else lerpf(_dist, dist, ease)
	pos = look + axis * _dist
	pos.y = maxf(pos.y, 0.55)
	return true


## O que fica no meio do quadro.
static func _point(hitter: Dictionary, target: Dictionary, info: Dictionary, shot: String) -> Vector3:
	var head: Vector3 = target.frame_head
	var hip: Vector3 = target.frame_hip
	if shot == "giro":
		var middle: Vector3 = (hitter.frame_hip + hip) * 0.5
		var low_blow := String(info.get("z", "head")) not in ["head", "body"]
		middle.y = maxf(1.6, maxf((hitter.frame_head as Vector3).y, head.y) * (0.56 if low_blow else 0.76))
		return middle
	if shot in WHOLE:
		var both: Vector3 = (hitter.frame_hip + hip) * 0.5
		both.y = maxf(1.5, (maxf((hitter.frame_head as Vector3).y, head.y) + 0.7) * 0.5)
		return both
	if shot == "marreta":
		return (hitter.frame_head as Vector3).lerp(head, 0.30)
	if shot == "batida":
		return head.lerp(hip, 0.16).lerp(((target.na_glove as Vector3) + (target.fa_glove as Vector3)) * 0.5, 0.28)
	var own: Vector3 = hitter.frame_head.lerp(hitter.frame_hip, 0.4)
	if shot == "rasteira":
		var low: Vector3 = hip.lerp(hitter.frame_hip, 0.42)
		if String(info.get("type", "")) in ["queda", "segura_chute"]:
			low.y *= 0.86
			return low
		# Chute na perna: do quadril para baixo, com a perna que recebe um pouco fora do centro.
		low = hip.lerp(hitter.frame_hip, 0.30)
		low.y *= 0.56 if String((info.get("beat", {}) as Dictionary).get("k", "")).contains("panturrilha") else 0.70
		return low
	if shot == "autor":
		# Um pouco para o lado de onde o outro estava: sobra quadro na direção do olhar.
		var ahead: Vector3 = (hip - hitter.frame_hip) * Vector3(1, 0, 1)
		return hitter.frame_head + ahead.limit_length(0.5) - Vector3(0, 0.55, 0)
	var spot := head
	if String(info.get("z", "head")) == "body":
		spot = hip.lerp(head, 0.46)
	# Um pouco para o lado de quem bate, para o membro que chega ocupar a outra metade do quadro.
	var gap := (own - spot) * Vector3(1, 0, 1)
	return spot + gap.limit_length(0.62) - Vector3(0, 0.18, 0)


## De onde se vê o rosto de quem está preso: procura em volta e em três alturas a linha que o outro corpo não tapa.
func _open_face(hitter: Dictionary, target: Dictionary, ref: Variant) -> float:
	var best := 0.0
	var top := -INF
	var head: Vector3 = target.frame_head
	var face: Vector3 = target.get("frame_face", Vector3.UP)
	for tilt: float in [0.16, 0.42, 0.74]:
		for n in 24:
			var yaw := TAU * n / 24.0
			var axis := Vector3(sin(yaw) * cos(tilt), sin(tilt), cos(yaw) * cos(tilt))
			var score := 0.9 * face.dot(axis) - 0.25 * absf(tilt - 0.42)
			for part: String in ["frame_head", "frame_hip", "na_glove", "fa_glove", "nl_foot", "fl_foot"]:
				for spot: Vector3 in [head, ((target.na_glove as Vector3) + (target.fa_glove as Vector3)) * 0.5]:
					var off: Vector3 = (hitter[part] as Vector3) - spot
					var near := off.dot(axis)
					if near > 0.15:
						var wide := 1.5 if part == "frame_hip" else 0.95
						score -= (0.9 if spot == head else 0.35) * (1.0 - smoothstep(wide * 0.5, wide, (off - axis * near).length()))
			if ref is Vector3:
				# O árbitro se abaixa ao lado deles: perto da lente, mesmo de lado, ele enche o quadro.
				var man: Vector3 = ((ref as Vector3) - head) * Vector3(1, 0, 1)
				var flat := Vector3(axis.x, 0, axis.z).normalized()
				var gone := 11.0 * cos(tilt) - man.dot(flat)
				if man.dot(flat) > -0.4 and gone > 0.0:
					score -= 2.2 * (1.0 - smoothstep(0.30, 0.52, maxf(0.0, (man - flat * man.dot(flat)).length() - 1.0) / maxf(0.5, gone)))
			if score > top:
				top = score
				best = yaw
				_tilt = tilt
	return best


## Do lado do membro que bate, sem o árbitro no meio e com o rosto de quem recebe virado para a lente.
func _choose(hitter: Dictionary, target: Dictionary, code: String, ref: Variant, shot: String) -> float:
	var along: Vector3 = ((target.frame_hip as Vector3) - (hitter.frame_hip as Vector3)) * Vector3(1, 0, 1)
	along = along.normalized() if along.length() > 0.3 else Vector3(float(hitter.rig.dir), 0, 0)
	var across := Vector3(-along.z, 0.0, along.x)
	var near: Vector3 = hitter.nl_foot
	var far: Vector3 = hitter.fl_foot
	var lead_near := near.dot(along) > far.dot(along)
	var uses_near := lead_near == code.begins_with("L")
	var mine := (near if uses_near else far) - (far if uses_near else near)
	var best := 0.0
	var top := -INF
	var middle: Vector3 = (hitter.frame_hip + target.frame_hip) * 0.5
	if shot == "autor":
		# De frente para quem bateu, no ombro de quem recebeu, do lado em que o árbitro não está.
		var way := 1.0
		if ref is Vector3:
			way = -signf(((ref as Vector3) - middle).dot(across)) if absf(((ref as Vector3) - middle).dot(across)) > 0.4 else 1.0
		var front := (along * cos(0.52) + across * way * sin(0.52)).normalized()
		return atan2(front.x, front.z)
	if shot == "marreta":
		# Do lado da cabeça de quem está no chão, o bastante de lado para ver o braço descer.
		var fallen: Vector3 = ((target.frame_head as Vector3) - (hitter.frame_hip as Vector3)) * Vector3(1, 0, 1)
		fallen = fallen.normalized() if fallen.length() > 0.3 else along
		var beside := Vector3(-fallen.z, 0.0, fallen.x)
		var open := 1.0
		if ref is Vector3:
			open = -signf(((ref as Vector3) - middle).dot(beside)) if absf(((ref as Vector3) - middle).dot(beside)) > 0.3 else 1.0
		var low := (fallen * cos(0.66) + beside * open * sin(0.66)).normalized()
		return atan2(low.x, low.z)
	for way: float in [1.0, -1.0]:
		for tilt: float in [0.38, 0.16, 0.62]:
			# `tilt` leva a câmera para trás de quem bate: é de lá que se vê o rosto de quem recebe.
			var axis := (across * way * cos(tilt) - along * sin(tilt)).normalized()
			var score := -absf(tilt - (0.38 if shot == "impacto" else 0.16))
			if shot in WHOLE:
				score += 0.9 * signf(axis.z)
			elif not code.is_empty():
				score += 0.55 * signf(mine.dot(across * way))
			if ref is Vector3:
				var off: Vector3 = (ref as Vector3 - middle) * Vector3(1, 0, 1)
				if shot in WHOLE:
					# O quadro aberto dura mais e ele anda no meio do lance: vale a linha em que ele já está de lado ou atrás.
					if off.dot(axis) > -0.3:
						score -= 3.0 * (1.0 - smoothstep(4.0, 9.0, (off - axis * off.dot(axis)).length()))
				elif off.dot(axis) > 0.0:
					score -= 3.0 * (1.0 - smoothstep(1.2, 3.4, (off - axis * off.dot(axis)).length()))
				else:
					# Atrás da dupla ele não tapa, mas rouba o olho do contato.
					score -= 0.4 * (1.0 - smoothstep(0.8, 2.6, (off - axis * off.dot(axis)).length()))
			if score > top:
				top = score
				best = atan2(axis.x, axis.z)
	return best


## Quanto da tomada já passou. Na volta em torno da imagem parada só conta o tempo da pausa.
static func _travel(stage: FightStage2D, info: Dictionary) -> float:
	if AppSettings.reduce_motion:
		return 0.5
	var take: Array = stage.replay.win[stage.replay_take()]
	var still := float(info.get("freeze", 0.0))
	var gone := float(stage.replay.t) / maxf(0.01, float(take[1]) - float(take[0]))
	if still <= 0.0:
		return smoothstep(0.0, 1.0, gone)
	var t := clampf(float(stage.replay.get("froze", 0.0)) / still, 0.0, 1.0)
	return smoothstep(0.0, 1.0, t)


static func _fit(figs: Array, at: Vector3, axis: Vector3, right: Vector3, up: Vector3, tv: float, aspect: float) -> float:
	var dist := 0.0
	for f: Dictionary in figs:
		for part: String in PARTS:
			var p: Vector3 = f[part] - at
			var radius := float(PARTS[part]) * float(f.rig.height_k)
			dist = maxf(dist, p.dot(axis) + maxf((absf(p.dot(up)) + radius) / 0.92, (absf(p.dot(right)) + radius) / (aspect * 0.92)) / tv)
	return dist
