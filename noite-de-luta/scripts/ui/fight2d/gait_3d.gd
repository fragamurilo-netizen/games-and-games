extends RefCounted
## Caminhada gravada (Carnegie Mellon, ver tools/captura) para a entrada em 3D: bacia, tronco,
## braços e pés saem da mesma passada, no comprimento de perna de cada um. O pé de apoio fica
## parado no piso porque o avanço da bacia também é o da gravação.
const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")

## Passada de cada jeito de entrar e quanto o tempo dela corre.
const STYLES := {
	"concentrado": ["firme", 1.02], "intimidador": ["largo", 0.90], "capuz": ["lento", 1.02], "respira": ["calmo", 1.0],
	"oracao": ["calmo", 0.96], "festa": ["comum", 1.10], "agitado": ["comum", 1.14], "esquiva": ["firme", 1.10],
	"punhos": ["largo", 0.96], "ombros": ["comum", 1.04], "escuta": ["lento", 1.06], "saudacao": ["comum", 0.98],
	"bandeira": ["largo", 0.92], "equipe": ["comum", 1.0],
}

## Quanto do giro e do tombo gravados da bacia sai de cada passada.
const SWAY := {"largo": 0.55, "lento": 0.55, "firme": 0.30}


static func ready() -> bool:
	return not Capture.clip("comum").is_empty()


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
		var stop := Vector3(x + r.dir * (remaining + u * (0.26 if right else -0.22)), sole, z + flank * 0.52 * u)
		at = at.lerp(stop, plant)
		at.y += u * 0.16 * sin(PI * plant)
		var point := swing(foot, r.dir).lerp(Vector3(r.dir * 0.94, -0.18, flank * 0.24), plant).normalized()
		var toe := at + point * 0.55 * u
		toe.y = maxf(toe.y, 0.02 * u)
		var name := "nl" if near else "fl"
		out[name] = [swing(knee, r.dir).lerp(Vector3(r.dir * 0.10, -1, 0), plant), at, toe]
	# Tronco: o peso da gravação, mais ereto quando ele para na frente da escada.
	var calm := 0.75 * still
	var chest := Capture.frame(swing(pose[Capture.CHEST_F].lerp(Vector3.RIGHT, calm), r.dir), swing(pose[Capture.CHEST_U].lerp(Vector3.UP, calm), r.dir))
	# A bacia de quem anda gira uns 4 graus para cada lado. As passadas largas e lentas foram gravadas com o dobro:
	# no corredor isso vira rebolado.
	var tame := maxf(calm, float(SWAY.get(String(s[0]), 0.22)))
	var pelvis := Capture.frame(swing(pose[Capture.HIP_F].lerp(Vector3.RIGHT, tame), r.dir), swing(pose[Capture.HIP_U].lerp(Vector3.UP, tame), r.dir))
	var spine := swing(pose[Capture.NECK].lerp(Vector3.UP, calm), r.dir).normalized()
	var look := swing(pose[Capture.HEAD_F].lerp(Vector3.RIGHT, 0.45 + 0.4 * still), r.dir)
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
		up = up.lerp(Vector3(-0.04, -1.0, flank * 0.20), still * 0.8).normalized()
		fore = fore.lerp(Vector3(0.20, -0.97, flank * 0.02), still * 0.8).normalized()
		out["na" if near else "fa"] = [swing(up, r.dir), swing(fore, r.dir)]
	var run := Walkout.Run.weight(entry, clock)
	if run > 0.0:
		_jog(out, r, u, leg, stride, Vector3(x, sole, z), cycle - (0.535 if s[0] == "comum" else 0.485), run)
	return out


## A caminhada gravada dá a fase de entrada e de saída. No trote o pé
## passa menos tempo no chão, o braço oposto avança e o tronco inclina.
static func _jog(out: Dictionary, r: Rig2D, u: float, leg: float, stride: float, origin: Vector3, cycle: float, w: float) -> void:
	var phase := cycle * TAU
	var pump := cos(phase + 0.12)
	var sway := cos(phase - 1.02)
	var pitch := 0.165 + 0.02 * sin(phase * 2.0)
	var spine := swing(Vector3(sin(pitch), cos(pitch), 0.042*sway), r.dir).normalized()
	var chest := Capture.frame(swing(Vector3(1, -pitch, -0.172*pump), r.dir), spine)
	var belt := Capture.frame(swing(Vector3(1, -0.065, 0.118*pump), r.dir), Vector3.UP)
	out.chest = (out.chest as Basis).slerp(chest, w)
	out.pelvis = (out.pelvis as Basis).slerp(belt, w)
	out.spine = (out.spine as Vector3).lerp(spine, w).normalized()
	out.hip = (out.hip as Vector3).lerp(origin + Vector3(0, leg*Walkout.Run.height(cycle, stride/leg), r.dir*u*0.104*sway), w)
	for near: bool in [true, false]:
		var flank := 1.0 if near else -1.0
		var right := near == (r.dir > 0.0)
		var p := fposmod(cycle + (0.0 if right else 0.5), 1.0)
		var path := Walkout.Run.ankle(p)
		var flex := smoothstep(0.30, 0.54, p) * (1.0 - smoothstep(0.55, 0.92, p))
		var at := origin + Vector3(r.dir * path.x * stride, path.y * leg, flank * (0.36 + 0.11 * flex) * u)
		var toe := at + Vector3(r.dir * (0.54 - 0.15*flex), -0.10 - flex*0.29, flank * 0.072) * u
		toe.y = maxf(0.02*u, toe.y)
		var knee := Vector3(r.dir*(0.26 + 0.36*sin(phase + PI*(0.5 if right else 1.5))), -1.0, flank*0.059).normalized()
		var foot: Array = out["nl" if near else "fl"]
		foot[0] = (foot[0] as Vector3).lerp(knee, w).normalized()
		foot[1] = (foot[1] as Vector3).lerp(at, w)
		foot[2] = (foot[2] as Vector3).lerp(toe, w)
		var arm: Array = out["na" if near else "fa"]
		var a := (-pump if right else pump)
		var upper := -0.105 + 0.50*a
		var fore := upper + 1.42 + 0.18*a
		var forward := Vector3(r.dir*sin(upper), -cos(upper), flank*0.20)
		var hand := Vector3(r.dir*sin(fore), -cos(fore), -flank*(0.12 + 0.10*a))
		arm[0] = (arm[0] as Vector3).lerp(forward, w).normalized()
		arm[1] = (arm[1] as Vector3).lerp(hand, w).normalized()
