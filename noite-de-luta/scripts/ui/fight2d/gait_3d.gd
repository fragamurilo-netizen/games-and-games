extends RefCounted
## Caminhada gravada (Carnegie Mellon, ver tools/captura) para a entrada em 3D: bacia, tronco,
## braços e pés saem da mesma passada, no comprimento de perna de cada um. O pé de apoio fica
## parado no piso porque o avanço da bacia também é o da gravação.
const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")

## Passada de cada jeito de entrar e quanto o tempo dela corre.
const STYLES := {
	"concentrado": ["confiante", 1.02], "intimidador": ["ombrudo", 0.94], "capuz": ["frio", 1.04], "respira": ["calmo_firme", 1.0],
	"oracao": ["calmo_firme", 0.96], "festa": ["solto", 1.04], "agitado": ["mola", 1.06], "esquiva": ["mola", 1.0],
	"punhos": ["gingado", 1.0], "ombros": ["gingado", 1.04], "escuta": ["frio", 1.06], "saudacao": ["solto", 0.98],
	"bandeira": ["confiante", 0.98], "equipe": ["comum_firme", 1.0],
	# A equipe não marcha junto: cada função anda com uma passada.
	"coach": ["calmo_firme", 1.0], "aide": ["comum_firme", 1.0], "security": ["confiante", 1.0],
}

## Quanto do giro e do tombo gravados da bacia sai de cada passada.
const SWAY := {"largo": 0.55, "lento": 0.55, "firme": 0.30, "confiante": 0.12, "gingado": 0.10, "ombrudo": 0.15, "solto": 0.12, "frio": 0.10, "mola": 0.10}


## Que trecho de espera cada um usa ao parar (`Cena3D.WAITS`).
const WAIT := {"coach": 1, "aide": 0, "security": 3, "intimidador": 1, "bandeira": 0}


static func ready() -> bool:
	return not Capture.clip("comum_firme").is_empty()


static func legs(r: Rig2D, u: float) -> float:
	return (r.thigh_length + r.shin_length) * u


## Velocidade (unidades do palco por segundo) de quem anda nesse jeito.
static func pace(r: Rig2D, u: float, entry: String) -> float:
	var s: Array = STYLES.get(entry, STYLES.equipe)
	var c := Capture.clip(s[0])
	return legs(r, u) * float(c.stride) * 60.0 / float(c.n) * float(s[1])


static func swing(v: Vector3, dir: float) -> Vector3:
	return Vector3(dir * v.x, v.y, dir * v.z)


## Corpo inteiro em `moved` unidades de caminhada. `x` é a bacia sem o vaivém do passo, `still` vai a
## 1 quando ele para. Tudo no eixo do palco, com o piso em zero.
static func solve(r: Rig2D, u: float, entry: String, moved: float, x: float, z: float, still: float, turn: float, clock: float) -> Dictionary:
	var s: Array = STYLES.get(entry, STYLES.equipe)
	var c := Capture.clip(s[0])
	var leg := legs(r, u)
	var stride := float(c.stride) * leg
	var cycle := moved / stride + float(r.manner.phase) * 0.61
	var t := fposmod(cycle, 1.0) * float(c.n)
	var pose := Capture.read(c, t, true, 20)
	var lead := Capture.advance(c, t) * leg - stride * fposmod(cycle, 1.0)
	var sole := 0.12 * u
	var root := Vector3(x + r.dir * lead, 0, z)
	var hip := root + Vector3(0, sole + (pose[Capture.HIP].y - 0.165) * leg, r.dir * pose[Capture.HIP].z * leg * 0.8)
	var out := {}
	# Parado: peso nas duas pernas, balançando de leve com a respiração.
	var rest_hip := Vector3(x, sole + leg * 0.985, z + sin(clock * 0.9 + float(r.manner.phase)) * 0.05 * u)
	var centre := root - Vector3(r.dir * pose[Capture.HIP].x * leg, 0, 0)
	hip = hip.lerp(rest_hip, still)
	# Últimos dois apoios. A distância percorrida pela equipe determina
	# tanto a posição final quanto a fase em que o primeiro pé se solta.
	# Reconstituir essa fase também permite avançar a entrada sem histórico.
	const BRAKE := Walkout.STOP_AT - 0.66
	var landing := clampf((clock - BRAKE) / (Walkout.STOP_AT - BRAKE), 0.0, 1.0)
	var remaining := 0.0
	var right_first := false
	var feet := pose
	if landing > 0.0 and landing < 1.0 and still > 0.0:
		var speed := moved / Walkout.stride_time(clock)
		var start := speed * Walkout.stride_time(BRAKE)
		remaining = speed * Walkout.stride_time(Walkout.STOP_AT) - moved
		var phase := fposmod(start / stride + float(r.manner.phase) * 0.61, 1.0)
		var frame := phase * float(c.n)
		feet = Capture.read(c, frame, true, 20)
		right_first = feet[Capture.R_ANKLE].y > feet[Capture.L_ANKLE].y
		centre.x = x + r.dir * (start - moved + Capture.advance(c, frame) * leg - stride * phase - feet[Capture.HIP].x * leg)
		# O peso fica do lado oposto ao pé que termina o passo.
		var load := sin(TAU * landing)
		hip.z += (1.0 if right_first else -1.0) * -r.dir * load * 0.10 * u
		hip.y -= absf(load) * 0.055 * u
	for near: bool in [true, false]:
		var right := near == (r.dir > 0.0)
		var ank := feet[Capture.R_ANKLE if right else Capture.L_ANKLE]
		var foot := feet[Capture.R_FOOT if right else Capture.L_FOOT]
		var knee := feet[Capture.R_THIGH if right else Capture.L_THIGH]
		var plant := smoothstep(0.0,0.48,landing) if right == right_first else smoothstep(0.50,1.0,landing)
		if still <= 0.0 or still >= 1.0:
			plant = still
		var flank := 1.0 if near else -1.0
		var at := centre + Vector3(r.dir * ank.x * leg, sole + maxf(0.0, ank.y - 0.052) * leg, r.dir * ank.z * leg + flank * 0.10 * u)
		# O atleta trava na própria base. Quem acompanha para de frente.
		var fighter := entry != "equipe" and Walkout.STYLES.has(entry)
		var forward := near == (r.lead() == "n") if fighter else right
		var offset := (0.44 if forward else -0.37) if fighter else (0.26 if forward else -0.22)
		var stop := Vector3(x + r.dir * (remaining + u * offset), sole, z + flank * 0.52 * u)
		var point := swing(foot, r.dir)
		if landing > 0.0 and landing < 1.0 and still > 0.0 and right != right_first:
			# Ao congelar a fase da passada, o calcanhar de apoio pode estar
			# alto. Assentá-lo antes de esse pé completar o segundo passo.
			var load := smoothstep(0.0, 0.15, landing)
			at.y = lerpf(at.y, sole, load)
			point = point.lerp(Vector3(r.dir, -0.18, flank * 0.12), load)
		at = at.lerp(stop, plant)
		at.y += u * 0.16 * sin(PI * plant)
		var toe_out := 0.37 if fighter and not forward else 0.16
		point = point.lerp(Vector3(r.dir * 0.94, -0.18, flank * toe_out), plant).normalized()
		var toe := at + point * 0.55 * u
		toe.y = maxf(toe.y, 0.02 * u)
		var name := "nl" if near else "fl"
		out[name] = [swing(knee, r.dir).lerp(Vector3(r.dir * 0.10, -1, 0), plant), at, toe]
	# Tronco: o peso da gravação.
	var calm := 0.0
	var chest := Capture.frame(swing(pose[Capture.CHEST_F].lerp(Vector3.RIGHT, calm), r.dir), swing(pose[Capture.CHEST_U].lerp(Vector3.UP, calm), r.dir))
	# A bacia de quem anda gira uns 4 graus para cada lado. As passadas largas e lentas foram gravadas com o dobro:
	# no corredor isso vira rebolado.
	var tame := maxf(calm, float(SWAY.get(String(s[0]), 0.22)))
	var pelvis := Capture.frame(swing(pose[Capture.HIP_F].lerp(Vector3.RIGHT, tame), r.dir), swing(pose[Capture.HIP_U].lerp(Vector3.UP, tame), r.dir))
	var spine := swing(pose[Capture.NECK].lerp(Vector3.UP, calm), r.dir).normalized()
	var look := swing(pose[Capture.HEAD_F].lerp(Vector3.RIGHT, 0.45), r.dir)
	look = Basis(Vector3.UP, turn) * look
	out.merge({"hip": hip, "spine": spine, "chest": chest, "pelvis": pelvis, "look": look.normalized(),
		"crown": swing(pose[Capture.HEAD_U].lerp(Vector3.UP, 0.5), r.dir).normalized()})
	for near: bool in [true, false]:
		var right := near == (r.dir > 0.0)
		var up := pose[Capture.R_UP if right else Capture.L_UP]
		var fore := pose[Capture.R_FORE if right else Capture.L_FORE]
		var flank := 1.0 if right else -1.0
		# Quem tem dorsal e peito largos anda com o braço mais afastado.
		up += Vector3(0, 0, flank * (0.05 + 0.10 * clampf(r.chest_k - 0.9, 0.0, 0.5)))
		out["na" if near else "fa"] = [swing(up.normalized(), r.dir), swing(fore.normalized(), r.dir)]
	if still > 0.0:
		# Parado ele não congela no último passo: respira, troca o peso e olha em volta como quem espera de verdade.
		var wait := Cena3D.stand(r, u, clock, WAIT.get(entry, 0), Vector3(x, 0, z))
		for key: String in ["spine", "look", "crown"]:
			out[key] = Cena3D._turn(out[key], wait[key], still)
		for key: String in ["chest", "pelvis"]:
			out[key] = (out[key] as Basis).orthonormalized().slerp((wait[key] as Basis).orthonormalized(), still)
		for key: String in ["na", "fa"]:
			out[key] = [Cena3D._turn(out[key][0], wait[key][0], still), Cena3D._turn(out[key][1], wait[key][1], still)]
		var drift: Vector3 = (wait.hip as Vector3) - Vector3(x, 0, z)
		out.hip = (out.hip as Vector3) + Vector3(clampf(drift.x, -0.25 * u, 0.25 * u) * still, 0, clampf(drift.z, -0.30 * u, 0.30 * u) * still)
	return out



## No corredor a câmera olha a frente do corpo. Elevar as mãos no plano
## dos ombros deixa a dobra do cotovelo e o comprimento dos ossos na IK.
## O arco à frente evita que o punho atravesse a camisa ao subir.
static func _arm(p: Dictionary, key: String, w: float, upper: Vector3, fore: Vector3) -> void:
	if w <= 0.0:
		return
	var outward := 1.0 if key == "na" else -1.0
	var arm: Array = p[key]
	upper.z *= outward
	fore.z *= outward
	arm[0] = _sweep(arm[0], upper.normalized(), w, outward)
	arm[1] = _sweep(arm[1], fore.normalized(), w, outward)


## Arco esférico passando à frente do corpo. A mão junto à orelha pode
## estar quase oposta à passada livre, quando uma mistura linear dá um salto.
static func _sweep(free: Vector3, target: Vector3, w: float, side: float) -> Vector3:
	if w >= 1.0:
		return target
	var via := (free + target + Vector3(1.05, 0.0, side * 0.36)).normalized()
	return free.slerp(via, w).slerp(via.slerp(target, w), w).normalized()


## A mão que não ataca protege o rosto. Na reta o punho sai depois
## do ombro e ambos voltam antes de o outro braço abrir.
static func _guard(p: Dictionary, key: String, w: float, jab: float, front: bool) -> void:
	var up := Vector3(0.65 if front else 0.50, -0.81, 0.06)
	var fore := Vector3(0.28 if front else 0.23, 1.0, -0.27)
	_arm(p, key, w, up.lerp(Vector3(1.0, -0.10, -0.13), jab), fore.lerp(Vector3(1.0, 0.17, -0.18), jab))


## Direção da caminhada no corredor (+X). A base, a escolha das mãos e o
## instante do gesto vêm do próprio atleta. Sem integração no tempo, para
## o corte da câmera e o avanço da apresentação conservarem a mesma pose.
static func perform(p: Dictionary, r: Rig2D, entry: String, t: float, u: float, sty: Dictionary) -> void:
	if AppSettings.reduce_motion:
		return
	var lead := r.lead() + "a"
	var rear := r.rear() + "a"
	var hand := 1.0 if lead == "na" else -1.0
	var beat := clampf(float(sty.get("beat", 0.5)), 0.38, 0.70)
	var listen := Walkout._gesture(t, 4.88, 5.36, 5.78, 6.34)
	var nod := Walkout._gesture(t, 5.48, 5.71, 5.78, 6.09)
	var settle := smoothstep(8.50, 9.42, t)
	var close := smoothstep(8.42, 9.26, t)
	var yaw := 0.20 * listen + 0.15 * hand * settle
	var drop := 0.065 * settle
	var weave := 0.0
	var pitch := 0.05 * listen + 0.055 * settle
	var breath := 0.12 * (0.5 + 0.5 * sin(t * 3.1 + float(r.manner.phase)))
	var guard := 0.0
	var jab := 0.0
	var cross := 0.0
	match entry:
		"agitado":
			# Sombra em duas passagens. Ele ouve o técnico entre as séries.
			var at := t - (5.33 if t > 5.0 else 0.0)
			guard = Walkout._gesture(at, 0.32, 1.06, 2.42, 3.17)
			jab = Walkout._gesture(at, 1.22, 1.43, 1.49, 1.74)
			cross = Walkout._gesture(at, 1.67, 1.92, 1.98, 2.28)
			yaw += hand * (0.13 * guard + 0.18 * jab - 0.44 * cross)
			pitch += 0.07 * guard + 0.10 * cross
			breath += 0.48 * (jab + cross)
		"esquiva":
			guard = Walkout._gesture(t, 0.42, 1.04, 3.75, 4.56)
			weave = guard * sin((t - 1.16) * PI / (1.52 * beat))
			yaw += 0.24 * weave
			drop += 0.23 * weave * weave
			pitch += 0.09 * guard + 0.12 * weave * weave
		"punhos":
			var ready := Walkout._gesture(t, 0.5, 1.13, 3.86, 4.55)
			var tap := Walkout._gesture(fposmod(t - 1.10, 2.0 * beat) / beat, 0.10, 0.51, 0.56, 1.05)
			for key: String in ["na", "fa"]:
				_arm(p, key, ready, Vector3(0.71, -0.87, 0.09), Vector3(0.30, 0.88, -0.26 - 0.42 * tap))
			close = maxf(close, ready)
			pitch += 0.08 * ready * tap
		"escuta", "capuz":
			var listen_up := entry == "escuta"
			var palm := Walkout._gesture(t, 0.62, 1.27, 2.78, 3.24) if listen_up else Walkout._gesture(t, 2.55, 3.13, 3.86, 4.68)
			_arm(p, "na", palm, Vector3(0.60, -0.37, 0.66), Vector3(-0.53, 0.97, -0.77))
			yaw -= 0.17 * palm
			if listen_up:
				_arm(p, "fa", Walkout._gesture(t, 2.71, 3.32, 3.91, 4.64), Vector3(0.24, 0.86, 0.55), Vector3(0.19, 0.91, 0.06))
		"festa", "saudacao":
			var wave := Walkout._gesture(t, 0.60, 1.40, 2.31, 3.19)
			_arm(p, "na", wave, Vector3(0.24, 0.70, 0.60), Vector3(0.10, 1.0, 0.28 * sin(t * PI / beat)))
			if entry == "festa":
				_arm(p, "fa", Walkout._gesture(t, 1.68, 2.37, 3.82, 4.64), Vector3(0.10, 0.72, 0.64), Vector3(0.10, 1.0, -0.12))
			else:
				_arm(p, "fa", Walkout._gesture(t, 2.63, 3.15, 3.82, 4.34), Vector3(0.42, -0.95, 0.05), Vector3(0.30, 0.66, -0.80))
			yaw -= 0.21 * wave
		"ombros":
			var roll := Walkout._gesture(t, 0.52, 1.04, 3.56, 4.45) * sin(PI * t / beat)
			yaw += 0.22 * roll
			weave = 0.32 * roll
		"respira", "concentrado", "intimidador":
			var inhale := Walkout._gesture(t, 0.76, 2.20, 2.73, 4.12)
			pitch -= (0.095 if entry == "respira" else 0.056) * inhale
			breath += 0.46 * Walkout._gesture(t, 2.62, 3.32, 3.68, 4.42)
			for key: String in ["na", "fa"]:
				_arm(p, key, inhale, Vector3(-0.12, -0.94, 0.42 if entry == "intimidador" else 0.21), Vector3(0.30, -0.94, 0.09))
	if entry not in ["bandeira", "oracao"]:
		_guard(p, lead, maxf(guard, settle), jab, true)
		_guard(p, rear, maxf(guard, smoothstep(8.73, 9.56, t)), cross, false)
		if sty.get("ritual", "") == "aponta_ceu":
			_arm(p, "na", smoothstep(9.02, 9.75, t), Vector3(0.09, 0.96, 0.32), Vector3(0.04, 1.0, -0.13))
		p.fist = maxf(guard, close)
	# O quadril absorve o peso sem mover os alvos dos pés. A cabeça
	# acompanha a mudança de linha e confirma a orientação do técnico.
	var lean := Basis(Vector3.RIGHT, 0.135 * weave) * Basis(Vector3.FORWARD, pitch)
	p.hip.y -= u * drop
	p.spine = lean * p.spine
	p.chest = Basis(Vector3.UP, yaw) * lean * p.chest
	p.pelvis = Basis(Vector3.UP, yaw * 0.33) * p.pelvis
	p.crown = Basis(Vector3.FORWARD, nod * 0.095) * p.crown
	p.look = (p.look as Vector3).slerp(Vector3.RIGHT, settle * 0.90).normalized()
	p.exhale = breath
