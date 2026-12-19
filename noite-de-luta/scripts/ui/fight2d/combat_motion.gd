extends RefCounted
## Segunda passagem da pose, sobre cópias das juntas para desenho 2D e malha 3D.
## A fase vem da jogada e não do relógio do renderizador. Pausa, câmera
## lenta e reprise podem pedir o mesmo instante sem acumular deslocamento.
## Todas as distâncias estão em unidades da altura da cabeça do atleta.

var twist := 0.0
var pelvis_turn := 0.0
var slip := 0.0
var shift := 0.0
var turn_head := 0.0
var upright := 0.0
var strike_side := ""
var part := ""
var zone := ""
var lead := false
var hook := false
var rising := false
var hammer := false
var straight_kick := false
var landed := false
var blocked := false
var windup := 0.0
var drive := 0.0
var contact := 0.0
var recoil := 0.0
var return_arc := 0.0
var load := 0.0
var kick := 0.0
var cover := 0.0
var block := 0.0
var shoot := 0.0
var sprawl := 0.0
var u := 1.0


static func _pulse(t: float, start: float, peak: float, end: float) -> float:
	return smoothstep(start, peak, t) * (1.0 - smoothstep(peak, end, t))


## Desloca o centro de massa antes do membro distal. O pé de apoio não
## recebe a translação da pelve. A flexão do joelho absorve a diferença.
func sample(r: Rig2D, j: Dictionary, i: int, cue: Dictionary) -> void:
	u = j.U
	if cue.is_empty() or r.ko:
		return
	var kind := String(cue.type)
	var p := clampf(float(cue.p), 0.0, 1.0)
	var active := int(cue.side) == i
	var depth := (float(j.gy) - float(j.hip.y)) / u
	var on_feet := smoothstep(1.25, 2.85, depth) * (1.0 - smoothstep(0.05, 0.45, float(r.pose.get("fall_mix", 0.0))))
	upright = on_feet if cue.pos == "solto" and kind in ["", "golpe", "move", "estudo", "finta", "pausa"] else 0.0
	var hip := Vector2.ZERO
	var chest := Vector2.ZERO
	var chin := Vector2.ZERO
	var turn := 1.0 if r.rear() == "n" else -1.0
	var k := String(cue.k)
	if kind == "golpe" and cue.code != "" and cue.pos != "chao":
		var code := String(cue.code)
		var at := float(cue.at)
		var dt := p - at
		var impact := _pulse(dt, -0.17, 0.0, 0.15)
		var quality := clampf(float(cue.quality), 0.0, 1.0)
		var power := lerpf(0.72, 1.0, quality) * on_feet
		if k.begins_with("jab"):
			power *= 0.68
		var defense := String(cue.defense)
		zone = String(cue.zone)
		landed = bool(cue.hit)
		blocked = not landed and defense in ["block", "guard", "parry", "check", "shell"]
		if active:
			lead = code.begins_with("L")
			strike_side = r.lead() if lead else r.rear()
			part = code.right(1)
			hook = k.begins_with("gancho") or k.begins_with("cruzado")
			rising = k.begins_with("uppercut") or k == "jab_ascendente"
			hammer = k.begins_with("overhand")
			straight_kick = k.begins_with("chute_frontal") or k.begins_with("chute_lateral") or k == "chute_obliquo"
			var leg := part in ["l", "k"]
			var side := 1.0 if strike_side == "n" else -1.0
			var bridge := 0.62 if cue.pos == "clinch" else 1.0
			windup = _pulse(p, 0.0, at * 0.43, at * 0.86) * on_feet
			load = _pulse(p, at * 0.16, at * 0.83, at + 0.33) * power * bridge
			drive = _pulse(p, at * 0.39, at, at + (0.32 if leg else 0.23)) * on_feet
			contact = impact * on_feet
			recoil = _pulse(dt, 0.01, 0.17, 0.42) * power
			return_arc = _pulse(dt, 0.01, 0.14, 0.37) * on_feet
			kick = drive if leg else 0.0
			var direction := -1.0 if lead else 1.0
			# A rotação sai primeiro da bacia, depois chega à clavícula.
			# Cotovelo e gancho fecham um arco maior que o jab.
			var angle := 0.23 if hook or part == "e" else 0.132
			twist = direction * angle * (drive * power - windup * 0.53 - recoil * 0.26)
			pelvis_turn = direction * (0.155 if leg else 0.088) * (load - drive * 0.4)
			hip.x = 0.135 * load - 0.074 * windup - 0.045 * recoil
			hip.y = 0.091 * windup + 0.052 * load
			chest = hip + Vector2(0.102 * drive - 0.05 * recoil, 0.035 * drive)
			if leg:
				# Contrapeso do tronco e carga sobre o lado da perna plantada.
				chest.x -= 0.18 * kick
				shift = -side * 0.16 * load * u
				slip = side * 0.092 * kick * u
			else:
				# O jab em avanço pode ultrapassar a passada. Desenrolar
				# o apoio da frente antes de afundar a patela na lona.
				var front := r.lead() + "l"
				var behind := (float(j.hip.x) - float(j[front + "_an"].x)) * r.dir / u
				var step := smoothstep(-0.56, 0.37, behind) * _pulse(p, 0.0, at * 0.77, at + 0.32)
				step *= smoothstep(0.91, 1.91, depth) if cue.pos == "solto" else 0.0
				var advance := minf(1.65, 1.04 + behind) * step
				var offset := Vector2(advance * r.dir, -0.127 * sin(step * PI)) * u
				j[front + "_an"] += offset
				j[front + "_toe"] += offset
				var lift := clampf(3.03 - depth, 0.0, 0.84) * step
				# Frear o avanço curto antes de o peito ultrapassar o
				# cotovelo. A passada sustenta o peso sem pousar o joelho.
				var brake := (0.73 if part == "e" else 0.23) * step
				hip.x -= brake
				chest.x -= brake * 1.11
				hip.y -= lift
				chest.y -= lift
				chin = Vector2(-0.065, 0.062) * drive
				slip = -side * 0.102 * drive * u
				if rising:
					hip.y += 0.11 * windup
					chest.y += 0.16 * windup - 0.098 * drive
				if hammer:
					chest.y += 0.113 * drive
			cover = _pulse(p, 0.0, at * 0.85, minf(1.0, at + 0.42)) * on_feet
		else:
			var evade := _pulse(dt, -minf(0.32, at), -0.02, 0.31) * on_feet
			if landed:
				# O queixo cede antes dos ombros. A pelve freia a volta.
				var shock := _pulse(dt, 0.0, 0.083, 0.31) * power
				var brace := _pulse(dt, 0.014, 0.153, 0.38) * power
				var head_hit := zone == "head"
				chin = Vector2(-0.147, -0.043) * shock if head_hit else Vector2.ZERO
				chest = Vector2(-0.093, 0.035 if head_hit else 0.133) * brace
				hip = Vector2(-0.048, 0.074) * brace
				turn_head = turn * (0.165 if head_hit else 0.043) * shock
				slip = -turn * shock * 0.113 * u
				cover = 0.58 * brace
			elif blocked:
				block = evade
				cover = evade
				chest = Vector2(-0.07, 0.061) * evade
			elif defense in ["slip", "roll", "duck", "back", "pull"]:
				var lateral := float(r.pose.get("orbit", 0.0))
				var flank := signf(lateral) if absf(lateral) > 0.12 else turn
				var low := defense in ["duck", "roll"]
				slip = flank * (0.17 if low else 0.31) * u * evade
				hip.y = (0.136 if low else 0.057) * evade
				chest.y = (0.191 if low else 0.081) * evade
				chest.x = -0.146 * evade if defense in ["back", "pull"] else 0.0
				cover = 0.49 * evade
	elif kind == "queda" and cue.td in ["double", "single"]:
		# A entrada baixa termina antes que a coreografia de chão assuma.
		var level := _pulse(p, 0.0, 0.19, 0.48) * smoothstep(0.66, 1.61, depth)
		var lock := _pulse(p, 0.08, 0.32, 0.58) * smoothstep(0.72, 1.67, depth)
		if active:
			shoot = lock
			hip = Vector2(-0.08 * level + 0.13 * lock, 0.21 * level)
			chest = Vector2(0.15 * lock, 0.272 * level)
			# A cabeça fica ao lado da cintura até a passagem para o
			# solo, inclusive quando o joelho da frente toca a lona.
			slip = turn * u * _pulse(p, 0.11, 0.35, 0.64) * 0.85
			pelvis_turn = 0.135 * level
		else:
			sprawl = lock * (0.75 if bool(cue.ok) else 1.0)
			hip = Vector2(-0.208, 0.104) * sprawl
			chest = Vector2(0.072, 0.203) * sprawl
			slip = -turn * 0.097 * u * sprawl
	if hip.is_zero_approx() and chest.is_zero_approx() and chin.is_zero_approx():
		return
	var scale := Vector2(r.dir, 1.0) * u
	j.hip += hip * scale
	j.waist += hip.lerp(chest, 0.44) * scale
	j.neck += chest * scale
	j.head += (chest + chin) * scale
	j.sh += chest * scale
	for arm in ["na","fa"]:
		var anchored := drive if arm.left(1) == strike_side and part in ["a", "e"] else shoot
		j[arm + "_sh"] += chest * scale
		j[arm + "_el"] += chest * scale * (1.0 - 0.57 * anchored)
		j[arm + "_wr"] += chest * scale * (1.0 - anchored)


## Cinemática inversa no plano definido pela articulação e pelo polo.
## O comprimento mínimo preserva o volume entre bíceps e antebraço.
## Nunca esticar um osso para alcançar o adversário.
static func solve(origin: Vector3, bend: Vector3, tip: Vector3, pole: Vector3, a: float, b: float, minimum: float, weight: float) -> Array:
	if weight < 0.001:
		return [bend, tip]
	var ray := tip - origin
	if ray.length_squared() < 0.00001:
		return [bend, tip]
	var dir := ray.normalized()
	var distance := clampf(ray.length(), maxf(absf(a - b) + 0.002, (a + b) * minimum), (a + b) * 0.998)
	var axial := (distance * distance + a * a - b * b) / (2.0 * distance)
	var height := sqrt(maxf(0.0, a * a - axial * axial))
	var normal := pole.slide(dir)
	if normal.length_squared() < 0.0001:
		normal = (bend - origin).slide(dir)
	if normal.length_squared() < 0.0001:
		normal = dir.cross(Vector3.UP if absf(dir.y) < 0.91 else Vector3.RIGHT)
	var hinge := origin + dir * axial + normal.normalized() * height
	return [bend.lerp(hinge, weight), tip.lerp(origin + dir * distance, weight)]


func arm(r: Rig2D, pair: Dictionary, side: String, shoulder: Vector3, elbow: Vector3, wrist: Vector3, head: Vector3) -> Array:
	var hit_arm := side == strike_side and part in ["a", "e"]
	var forward := Vector3.RIGHT * r.dir
	var lateral := Vector3.BACK if side == "n" else Vector3.FORWARD
	var a := r.upper_arm * r.reach_k * u
	var b := r.forearm * r.reach_k * u
	var pole := (elbow - shoulder.lerp(wrist, 0.5)) / u
	var amount := maxf(upright, maxf(shoot, sprawl))
	var guard := 0.0
	if hit_arm:
		# O ombro cobre a mandíbula e projeta a luva. A mão descreve
		# um arco de fora para dentro, de baixo para cima no uppercut.
		var sweep := 0.62 if hook or part == "e" else (0.26 if hammer else 0.08)
		shoulder += (forward * 0.114 + Vector3.UP * 0.094) * u * drive
		wrist += lateral * (sweep * (windup + 0.53 * return_arc) + drive * (1.0 - contact) * sweep) * u
		wrist -= forward * u * (0.085 * windup + 0.166 * recoil)
		if rising:
			wrist.y -= 0.26 * u * (windup + 0.48 * return_arc)
		if hammer:
			wrist.y += 0.175 * u * windup
		var arc := lateral * (1.0 if hook or part == "e" else 0.49) + Vector3.DOWN * (0.22 if hook else 0.86)
		if hammer:
			arc.y = 0.33
		pole = pole.lerp(arc, drive * 0.86)
		if landed or blocked:
			var target: Vector3 = pair.head if zone == "head" else pair.chest
			var reach := (target - shoulder).normalized()
			var radius := (0.41 if zone == "head" else 0.515) * float(pair.foe_u)
			if blocked:
				radius += 0.36 * u
			if part == "e":
				var elbow_goal := shoulder + reach * a
				var fold := head + (forward * 0.51 - lateral * 0.28 + Vector3.DOWN * 0.2) * u
				var guard_wrist := elbow_goal + elbow_goal.direction_to(fold) * b
				wrist = wrist.lerp(guard_wrist, contact)
				pole = pole.lerp((elbow_goal - shoulder) / u, contact)
			else:
				var normal := -reach
				if hook:
					normal = (normal + lateral * 0.72).normalized()
				elif rising:
					normal = (normal + Vector3.DOWN * 0.63).normalized()
				var padding := (0.53 if r.boxing else 0.369) * r.hand_size * u
				var surface := target + normal * (radius + padding)
				# Corrigir o último trecho, sem trazer um golpe curto
				# de outra posição da lona nem converter erro em acerto.
				wrist += (surface - wrist).limit_length(0.64 * u) * contact
		guard = recoil * 0.42 + 0.14 * upright * (1.0 - cover)
		amount = maxf(amount, drive)
	elif shoot > 0.0:
		var lock: Vector3 = pair.hips + lateral * 0.52 * u + forward * 0.28 * u
		lock.y -= 0.38 * u
		wrist += (lock - wrist).limit_length(0.64 * u) * shoot
		pole = pole.lerp(lateral * 0.74 - Vector3.UP * 0.49, shoot)
	elif sprawl > 0.0:
		var frame: Vector3 = pair.chest + lateral * u * 0.63
		wrist += (frame - wrist).limit_length(0.92 * u) * sprawl
	else:
		guard = cover * (0.82 if block > 0.0 else 0.54)
		guard += 0.14 * upright * (1.0 - guard)
	if guard > 0.0:
		var front := side == r.lead()
		var shelf := head + (lateral * 0.525 + forward * (0.648 if front else 0.375) + Vector3.DOWN * 0.26) * u
		if block > 0.0:
			shelf.y += (0.172 if zone == "head" else -0.374) * block * u
		wrist += (shelf - wrist).limit_length(0.83 * u) * guard
		pole = pole.lerp(Vector3.DOWN + lateral * 0.19, guard * 0.7)
	pole += lateral * 0.096 * amount
	var chain := solve(shoulder, elbow, wrist, pole, a, b, 0.258, amount)
	return [shoulder, chain[0], chain[1]]


func leg(r: Rig2D, pair: Dictionary, side: String, hip: Vector3, knee: Vector3, ankle: Vector3, toe: Vector3) -> Array:
	var active := side == strike_side and part in ["l", "k"]
	var forward := Vector3.RIGHT * r.dir
	var lateral := Vector3.BACK if side == "n" else Vector3.FORWARD
	var pole := (knee - hip.lerp(ankle, 0.5)) / u
	var amount := maxf(upright, maxf(shoot, sprawl))
	if active:
		var open := 0.19 if straight_kick or part == "k" else 0.84
		var chamber := windup + 0.7 * return_arc + drive * (1.0 - contact)
		pole += (lateral * 0.1 + forward * 0.19) * (1.0 - drive)
		var sweep := lateral * u * chamber * open
		ankle += sweep
		toe += sweep
		pole = pole.lerp(Vector3.UP + lateral * open + forward * 0.235, 0.78 * drive)
		if (landed or blocked) and part == "l":
			var target: Vector3 = pair.head if zone == "head" else pair.chest
			if zone in ["legs", "leg"]:
				target = pair.thigh
			var pad := 0.43 if straight_kick else 0.24
			var tangent := lateral * (0.06 if straight_kick else 0.37)
			var focus := target + (tangent - forward * (pad + (0.3 if blocked else 0.0))) * u
			var dz := (focus - ankle).limit_length(0.63 * u) * contact
			ankle += dz
			toe += dz
		amount = maxf(amount, kick)
	else:
		# Girar o calcanhar em torno da bola do pé plantado. O pé que
		# atravessa a base continua seguindo a passada original.
		var support := 1.0 - clampf(float(r._free_w[side + "l"]), 0.0, 1.0)
		var pivot := (kick * 0.61 + load * 0.22) * support
		if pivot > 0.001:
			var pivot_angle := pivot * r.dir * lateral.z
			ankle = toe + (ankle - toe).rotated(Vector3.UP, pivot_angle)
			ankle.y += (0.104 * kick + 0.071 * load) * u * support
		if kick > 0.0:
			# Na saída de um chute manter o antepé na lona e o calcanhar móvel.
			var push := kick * (1.0 - smoothstep(0.08, 0.53, toe.y / u))
			var axis := (toe - ankle).normalized()
			axis.y = maxf(-0.56, axis.y)
			axis.x += 0.29 * r.dir
			ankle = ankle.lerp(toe - axis.normalized() * u * 0.55, push)
		pole += lateral * (0.1 + 0.15 * kick) + forward * 0.19
	var chain := solve(hip, knee, ankle, pole, r.thigh_length * u, r.shin_length * u, 0.22, amount)
	knee = chain[0]
	# Uma perna de apoio já está travada pelo rig no piso.
	if active:
		toe += Vector3(chain[1]) - ankle
		ankle = chain[1]
		if part == "l":
			# O peito do pé prolonga a canela no circular. No frontal
			# recolhem-se os dedos até que a sola se volte para a frente.
			var shin := (ankle - knee).normalized()
			var instep := Vector3.UP if straight_kick else (shin + lateral * 0.11).normalized()
			var axis := (toe - ankle).normalized().lerp(instep, drive * 0.89)
			toe = ankle + axis.normalized() * 0.55 * u
	return [knee, ankle, toe]


## A vista lateral mantém o contato já resolvido no plano da lona.
## Só a guarda e a preparação/recuperação podem afastar o punho.
func planar(r: Rig2D, lens: Vector3, i: int, cue: Dictionary) -> Dictionary:
	var j := r.joints(lens.x, lens.y, lens.z)
	var original := j.duplicate()
	sample(r, j, i, cue)
	if upright + shoot + sprawl <= 0.0:
		return j
	# Dissolver também a segunda passagem do IK nas pontas da ação.
	# Assim uma sequência começa e termina na guarda já desenhada.
	var envelope := smoothstep(0.0, 0.18, maxf(cover, maxf(shoot, sprawl)))
	if envelope <= 0.0:
		return j
	for side: String in ["n", "f"]:
		var ld := side + "l"
		if not (side == strike_side and part in ["l", "k"]):
			var ankle: Vector2 = j[ld + "_an"]
			r._support_leg(j, ld, ankle, u)
			j[ld + "_an"] = ankle
		elif part == "l":
			var ankle: Vector2 = j[ld + "_an"]
			var shin := (ankle - Vector2(j[ld + "_kn"])).normalized()
			var instep := Vector2.UP if straight_kick else shin
			var axis := (Vector2(j[ld + "_toe"]) - ankle).normalized().lerp(instep, drive * 0.89)
			j[ld + "_toe"] = ankle + axis.normalized() * 0.55 * u
		var sd := side + "a"
		var shoulder: Vector2 = j[sd + "_sh"]
		var wrist: Vector2 = j[sd + "_wr"]
		var striking := side == strike_side and part in ["a", "e"]
		if striking and part == "e":
			var elbow: Vector2 = j[sd + "_el"]
			elbow = shoulder + shoulder.direction_to(elbow) * r.upper_arm * r.reach_k * u
			j[sd + "_el"] = elbow
			j[sd + "_wr"] = elbow + elbow.direction_to(wrist) * r.forearm * r.reach_k * u
			continue
		if striking:
			shoulder += Vector2(0.087 * r.dir, -0.097) * drive * u
			wrist.x -= r.dir * (0.11 * windup + 0.17 * recoil) * u
			var arc := 0.25 if rising else (-0.19 if hammer else 0.04)
			wrist.y += arc * (windup + 0.53 * return_arc) * u
		elif cover > 0.0:
			var front := side == r.lead()
			var shelf: Vector2 = j.head + Vector2((0.78 if front else 0.44) * r.dir, 0.26) * u
			if block > 0.0:
				shelf.y += (-0.16 if zone == "head" else 0.36) * block * u
			wrist += (shelf - wrist).limit_length(0.56 * u) * cover * 0.65
		# A dobradiça do braço aponta para baixo no direto e para
		# trás em guarda alta. Usa o mesmo limite da malha espacial.
		var ray := wrist - shoulder
		var pole := Vector3(-ray.y, ray.x, 0.0) * r.dir
		var origin := Vector3(shoulder.x, shoulder.y, 0.0)
		var end := Vector3(wrist.x, wrist.y, 0.0)
		var chain := solve(origin, origin, end, pole, r.upper_arm * r.reach_k * u, r.forearm * r.reach_k * u, 0.258, 1.0)
		j[sd + "_sh"] = shoulder
		j[sd + "_el"] = Vector2(chain[0].x, chain[0].y)
		j[sd + "_wr"] = Vector2(chain[1].x, chain[1].y)
	if envelope < 1.0:
		for part_name: String in ["na_el","na_wr","na_sh","fa_el","fa_wr","fa_sh","nl_kn","fl_kn","nl_toe","fl_toe"]:
			j[part_name] = Vector2(original[part_name]).lerp(j[part_name], envelope)
	return j
