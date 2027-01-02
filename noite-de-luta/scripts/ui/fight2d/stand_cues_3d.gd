extends RefCounted
## O que a luta pede ao corpo em pé (`stand_3d.gd`) em cada quadro.
##
## A luta decide quem bate, quem se defende, com o quê e quando. Aqui isso vira o pedido que um corpo entende: o lugar onde ele
## quer estar, para quem ele olha, a guarda que levanta, a cabeça que sai da linha, a finta, o cansaço e a dor. Nada aqui
## escolhe resultado.
const Stand := preload("res://scripts/ui/fight2d/stand_3d.gd")
const Flow := preload("res://scripts/ui/fight2d/strike_flow_3d.gd")
const Punches := preload("res://scripts/ui/fight2d/punch_flow_3d.gd")
const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
const Acting := preload("res://scripts/ui/fight2d/fight_acting.gd")
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")

## Os lances em que os dois estão soltos, em pé, cada um na própria base.
const FREE := ["", "pausa", "move", "estudo", "golpe", "finta"]
## Distância entre as bacias (em cabeças) em que a guarda está armada e em que as mãos descem.
const RELAX := Vector2(4.1, 6.2)
## Segundos antes do contato em que o reflexo começa, e depois dele em que a guarda ainda segura.
const REFLEX := Vector2(0.27, 0.30)


## O jeito deste atleta: a base da escola, e por cima dela o que é só dele (`Capture.OWN`, a ficha e a Oficina).
static func manner(r: Rig2D) -> Stand.Manner:
	var w := Stand.Manner.new()
	var school := r.family()
	var base: Dictionary = Stand.SCHOOLS.get(school, Stand.SCHOOLS.mma)
	for key: String in base:
		w.set(key, base[key])
	var plain: Dictionary = Capture.STYLES.get(school, Capture.STYLES.mma)
	var mma: Dictionary = Capture.STYLES.mma
	var own := Capture._style_of(r)
	w.lean += clampf(float(own.get("lean", 0.0)) - float(plain.lean), -9.0, 9.0) * 0.75
	var side := clampf(float(own.get("blade", 0.0)) - float(plain.blade), -24.0, 24.0)
	w.blade = clampf(w.blade + side * 0.75, 4.0, 64.0)
	w.rear = clampf(w.rear + side * 0.50, 18.0, 72.0)
	w.length *= 1.0 + side * 0.006
	w.width *= 1.0 - side * 0.007
	w.lead_hand += ((own.lead as Vector3) - (mma.lead as Vector3)) * 0.88
	w.rear_hand += ((own.rear as Vector3) - (mma.rear as Vector3)) * 0.88
	var brisk := float(own.get("speed", 1.0)) / maxf(0.5, float(plain.speed))
	w.pace *= lerpf(1.0, clampf(brisk, 0.7, 1.4), 0.55)
	w.hop = clampf(w.hop * pow(clampf(brisk, 0.6, 1.5), 1.6) * float(own.get("bounce", 1.0)), 0.0, 1.0)
	w.length *= float(own.get("length", 1.0))
	w.width *= float(own.get("width", 1.0))
	w.tall = clampf(w.tall * float(own.get("height", 1.0)), 0.80, 0.962)
	# Cada um é um pouco diferente do outro da mesma escola.
	var a := sin(float(r.manner.get("phase", 0.0)) * 7.3)
	var b := sin(float(r.manner.get("phase", 0.0)) * 11.9)
	w.length *= 1.0 + 0.05 * a
	w.width *= 1.0 + 0.06 * b
	w.blade += 2.5 * b
	w.heel = maxf(2.0, w.heel + 2.5 * a)
	return w


## A mão mais alta ou mais baixa do que isto já não é guarda de ninguém.
static func _sane(at: Vector3) -> Vector3:
	return Vector3(clampf(at.x, 0.30, 2.30), clampf(at.y, -2.10, 0.05), clampf(at.z, 0.10, 0.90))


## Preenche `s` com o que a luta quer de `i` neste quadro. `foe` é a figura do outro.
static func read(s: Stand.Scene, i: int, brain: FightStage2D, r: Rig2D, f: Dictionary, foe: Dictionary, u: float) -> void:
	var cue := brain.motion_cue()
	var other: Rig2D = foe.rig
	s.u = u
	s.root = Vector3(r.px, 0.0, float(f.depth) + float(r.pose.get("zz", 0.0)) + float(r.pose.get("orbit", 0.0)))
	var spots: Array = foe.get("spots", [])
	if spots.size() == 3:
		s.foe = Stand.flat((spots[0] as PackedVector3Array)[LooseBody.HIP])
		s.eyes = (spots[0] as PackedVector3Array)[LooseBody.HEAD]
	else:
		s.foe = Vector3(other.px, 0.0, float(foe.get("depth", 0.0)) + float(other.pose.get("zz", 0.0)) + float(other.pose.get("orbit", 0.0)))
		s.eyes = s.foe + Vector3.UP * 6.4 * u
	s.lead = 0 if (r.lead() == "n") == (r.dir > 0.0) else 1
	s.salt = float(int(r.face.get("texture_seed", 7)) % 97) * 0.37 + i * 5.0
	s.tired = clampf(r.winded, 0.0, 1.0)
	s.dazed = smoothstep(0.12, 0.62, float(brain.rock[i]))
	var sore := clampf(maxf(r.sting * 0.9, smoothstep(0.25, 0.95, r.leg_dmg) * 0.75), 0.0, 1.0)
	s.sore = Vector2(sore, 0.0) if s.lead == 0 else Vector2(0.0, sore)
	s.far = smoothstep(RELAX.x, RELAX.y, s.root.distance_to(s.foe) / u)
	s.cover = 0.0
	s.ribs = 0.0
	s.brace = 0.0
	s.slip = Vector3.ZERO
	s.probe = 0.0
	s.quick = 0.0
	s.tilt = 0.0
	s.twist = 0.0
	s.dip = 0.0
	s.ahead = 0.0
	s.chin = 0.0
	s.check = 0.0
	s.crown = Vector3.ZERO
	s.hold[0] = Vector4.ZERO
	s.hold[1] = Vector4.ZERO
	if cue.is_empty():
		return
	var type := String(cue.get("type", ""))
	if int(cue.get("player", -1)) == i:
		_played(s, cue, brain)
	elif int(cue.get("player", -1)) == 1 - i:
		# O golpe ou a queda que o rival arma aparece no corpo dele, e não no de quem joga.
		_load(s, cue.get("tell", Vector3.ZERO))
	if type == "golpe":
		if int(cue.side) == 1 - i:
			_answer(s, i, cue, brain, r, other)
		elif int(cue.side) == i:
			_strike(s, cue, brain)
	elif type == "finta":
		_feint(s, i, cue, brain)
	if cue.has("check_side") and int(cue.check_side) == i:
		s.check = clampf(float(cue.check_lift), 0.0, 1.0)
	if cue.has("acts"):
		_act(s, Acting.pose(cue.acts[i]))
	if cue.has("dart") and int(cue.dart[0]) == i:
		# Entra ou sai da distância num tiro: o corpo baixa e a cabeça vai junto.
		var go := sin(PI * clampf(float(cue.dart[1]), 0.0, 1.0))
		s.dip += 0.06 * go * (1.0 if bool(cue.dart[3]) else 0.35)
		s.slip.x += (float(cue.dart[4]) - 0.5) * 0.7 * go
	if cue.has("survey"):
		# Mede a distância com a mão da frente.
		s.probe = maxf(s.probe, clampf(float(cue.survey) * (1.0 if i == 0 else -1.0), 0.0, 1.0) * 0.62)


## O que a pessoa no controle segura: guarda alta, guarda baixa, esquiva, pêndulo e base contra a queda.
static func _played(s: Stand.Scene, cue: Dictionary, brain: FightStage2D) -> void:
	var room := float(cue.get("room", 1.0))
	var high: Vector2 = cue.get("protect", Vector2.ZERO)
	s.cover = maxf(s.cover, high.x)
	s.ribs = maxf(s.ribs, float(cue.get("low_guard", 0.0)))
	s.brace = maxf(s.brace, float(cue.get("sprawl", 0.0)))
	s.quick = maxf(s.quick, maxf(high.x, maxf(high.y, s.ribs)))
	var lean: Vector2 = brain._direct.get("lean", Vector2.ZERO)
	var arc := clampf(float(cue.get("weave", 0.0)), 0.0, 1.0)
	if arc > 0.0:
		# O pêndulo: desce, passa por baixo e sobe do outro lado.
		var down := smoothstep(0.0, 0.35, arc) * (1.0 - smoothstep(0.735, 1.0, arc))
		s.dip += 0.13 * down * room
		s.tilt += 0.34 * down * room
		s.slip.x += lerpf(-0.75, 0.75, smoothstep(0.20, 0.76, arc)) * down * room
		s.cover = maxf(s.cover, 0.8 * down)
		s.quick = 1.0
	elif high.y > 0.0:
		if lean.length() > 0.05:
			s.slip += Vector3(lean.y, -lean.x * 0.8, 0.25) * high.y * room
		else:
			s.slip += Vector3(0.55 * (signf(float(cue.get("slip_side", 0.0))) if float(cue.get("slip_side", 0.0)) != 0.0 else 1.0), 0.55, 0.35) * high.y * room


## O golpe que ele arma, antes de sair: ombro, quadril ou nível. Quem vai entrar nas pernas desce a base inteira, leva o peito à
## frente e baixa as mãos para a altura das coxas do outro: é o aviso de que a queda vem.
static func _load(s: Stand.Scene, tell: Vector3) -> void:
	if tell == Vector3.ZERO:
		return
	s.dip += 0.035 * tell.x + 0.03 * tell.y + 0.17 * tell.z
	s.tilt += 0.05 * tell.x + 0.46 * tell.z
	s.twist += 0.16 * tell.x - 0.20 * tell.y
	s.ahead += 0.03 * tell.x + 0.05 * tell.y + 0.11 * tell.z
	if tell.z > 0.0:
		s.quick = maxf(s.quick, 0.7 * tell.z)
		for n in 2:
			s.hold[n] = Vector4(1.20 if n == s.lead else 0.98, -0.98 if n == s.lead else -1.12, 0.26, 0.85 * tell.z)


## Ele mesmo bate. O soco e o chute têm corpo próprio; aqui fica o que o corpo faz antes de eles assumirem.
static func _strike(s: Stand.Scene, cue: Dictionary, brain: FightStage2D) -> void:
	var due := Punches._due(brain, cue) if float(cue.p) < float(cue.at) else 0.0
	s.far *= 0.25
	s.ahead += 0.05 * smoothstep(-0.50, -0.20, -due)


## Segundos até o contato (negativos depois dele), e quanto o reflexo vale agora.
static func _window(brain: FightStage2D, cue: Dictionary) -> Vector2:
	var p := float(cue.p)
	var at := float(cue.at)
	if p < at:
		var due := Punches._due(brain, cue)
		return Vector2(due, smoothstep(-REFLEX.x, -0.035, -due))
	var gone := (p - at) * float(cue.seconds) / maxf(Flow._pace(brain), 0.1)
	return Vector2(-gone, 1.0 - smoothstep(0.05, 0.05 + REFLEX.y, gone))


## O golpe do outro vem vindo: guarda, esquiva ou passo para trás, do jeito que a luta escolheu.
static func _answer(s: Stand.Scene, i: int, cue: Dictionary, brain: FightStage2D, r: Rig2D, other: Rig2D) -> void:
	var seen := _window(brain, cue)
	var w := seen.y
	s.far *= 1.0 - 0.8 * w
	if w <= 0.001:
		return
	var zone := String(cue.zone)
	var hit := bool(cue.get("hit", false))
	# Quem luta se fecha um pouco para qualquer golpe que vê sair.
	var flinch := 0.22 * w * (1.0 - 0.5 * s.dazed)
	if zone == "head":
		s.cover = maxf(s.cover, flinch)
		s.chin = maxf(s.chin, 0.10 * w)
	elif zone == "body":
		s.ribs = maxf(s.ribs, flinch)
	s.quick = maxf(s.quick, w * (0.45 if hit else 1.0))
	if hit or Flow._unknown(brain):
		return
	var k := String(cue.k)
	var code := String(cue.code)
	var kick := code.ends_with("l") or k.begins_with("chute") or k.begins_with("pisao") or k.begins_with("joelhada")
	# O lado de onde o golpe vem, visto por quem defende: 1 a direita dele, -1 a esquerda.
	var limb := other.lead() if code.begins_with("L") else other.rear()
	var from := -1.0 if ((limb == "n") == (other.dir > 0.0)) else 1.0
	var round_shot := k.begins_with("gancho") or k.begins_with("cruzado") or k.begins_with("overhand") or k.contains("backfist") or kick and not FightStage2D._straight_kick(k)
	match String(cue.defense):
		"slip":
			# Para fora do braço que vem reto; no golpe curvo, por baixo dele.
			if round_shot:
				_under(s, w, -from)
			else:
				s.slip += Vector3(0.88 * from, -0.05, 0.42) * w
				s.twist += -0.20 * from * w
				s.cover = maxf(s.cover, 0.35 * w)
		"roll":
			_under(s, w, from if seen.x > 0.0 else -from)
		"duck":
			s.dip += 0.15 * w
			s.tilt += 0.46 * w
			s.cover = maxf(s.cover, 0.55 * w)
		"esquiva":
			s.dip += 0.19 * w
			s.tilt += 0.52 * w
			s.slip.x += -0.95 * from * w
			s.hold[1 - s.lead] = Vector4(0.60, -0.15, 0.35, 0.8 * w)
		"lean", "back":
			s.slip.y += 0.95 * w
			s.ahead -= 0.10 * w
			s.chin = maxf(s.chin, 0.22 * w)
			# A mão da frente fica no caminho.
			s.hold[s.lead] = Vector4(1.55, -0.30, 0.28, 0.7 * w)
		"parry":
			# A mão do lado do golpe desvia, a outra fica no queixo.
			var n := 0 if from > 0.0 else 1
			s.hold[n] = Vector4(1.16, -0.22, 0.34, w)
			s.cover = maxf(s.cover, 0.25 * w)
		"check":
			s.ahead -= 0.03 * w
		"legback":
			s.ahead -= 0.16 * w
			s.slip.y += 0.18 * w
		"block", "cover", "shell", "guard":
			if zone == "body":
				var n := 0 if (FightStage2D.cover_arm(k, code, other, r) == "n") == (r.dir > 0.0) else 1
				s.hold[n] = Vector4(0.42, -0.95, 0.42, w)
				s.tilt += 0.10 * w
				s.twist += (0.14 if n == 0 else -0.14) * w
				s.ribs = maxf(s.ribs, 0.4 * w)
			else:
				# A luva do lado do golpe cola na têmpora; no golpe reto, as duas fecham na frente.
				s.cover = maxf(s.cover, (0.55 if round_shot else 1.0) * w)
				if round_shot:
					var n := 0 if from > 0.0 else 1
					s.hold[n] = Vector4(0.30, 0.02, 0.46, w)
				s.tilt += 0.07 * w
				s.dip += 0.02 * w
	if i == brain.direct_side():
		# A pessoa já escolheu a própria defesa: o que a luta acrescenta vale metade.
		s.quick = 1.0


## Passa por baixo do golpe: dobra os joelhos, leva a cabeça para o lado `way` e sobe do outro lado.
static func _under(s: Stand.Scene, w: float, way: float) -> void:
	s.dip += 0.145 * w
	s.tilt += 0.36 * w
	s.slip.x += 0.70 * way * w
	s.cover = maxf(s.cover, 0.75 * w)


## A finta: o começo de um golpe que não vem, e o outro que acredita.
static func _feint(s: Stand.Scene, i: int, cue: Dictionary, brain: FightStage2D) -> void:
	var p := clampf(float(cue.p), 0.0, 1.0)
	var mine := int(cue.side) == i
	var out := smoothstep(0.0, 0.26, p) * (1.0 - smoothstep(0.40, 0.72, p))
	s.quick = maxf(s.quick, 0.8 * out)
	if not mine:
		var seen := smoothstep(0.20, 0.42, p) * (1.0 - smoothstep(0.55, 1.0, p)) * (1.0 if bool(cue.get("ok", false)) else 0.35)
		s.cover = maxf(s.cover, 0.45 * seen)
		s.slip.y += 0.32 * seen
		s.ahead -= 0.07 * seen
		s.quick = maxf(s.quick, seen)
		return
	if bool(cue.get("measure", false)):
		s.probe = maxf(s.probe, 0.85 * out)
		s.ahead += 0.06 * out
		s.twist += 0.06 * out
		return
	match int(brain._hash01(brain._act_n, 211) * 4.0):
		0:
			# O nível desce como quem vai nas pernas.
			s.dip += 0.11 * out
			s.tilt += 0.20 * out
			s.hold[s.lead] = Vector4(1.30, -1.15, 0.28, 0.8 * out)
		1:
			# O quadril de trás começa um chute.
			s.twist += (-0.30 if s.lead == 1 else 0.30) * out * -1.0
			s.ahead += 0.08 * out
			s.probe = maxf(s.probe, 0.35 * out)
		_:
			s.probe = maxf(s.probe, 1.0 * out)
			s.ahead += 0.07 * out
			s.dip += 0.02 * out


## Os gestos de gente (`fight_acting.gd`): as mãos em volta da cabeça, o corpo que encolhe ou provoca.
static func _act(s: Stand.Scene, o: Acting.Pose) -> void:
	s.tilt += o.tilt
	s.chin += o.chin
	s.dip += maxf(0.0, o.shift.y) * 0.24
	s.ahead += clampf(o.shift.x * 0.18, -0.10, 0.10)
	s.crown += Vector3(o.shake, o.roll, o.nod)
	s.cover = maxf(s.cover, o.shell * 0.6)
	s.check = maxf(s.check, clampf(o.lift, 0.0, 0.5) * 0.55)
	for n in 2:
		var at := o.front if n == s.lead else o.rear
		if at.w > s.hold[n].w:
			s.hold[n] = Vector4(at.x, -at.y, at.z, clampf(at.w, 0.0, 1.0))
