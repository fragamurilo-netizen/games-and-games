class_name Cena3D
extends RefCounted
## Cenas de corpo inteiro gravadas com gente de verdade (Carnegie Mellon, ver tools/captura/cenas.py): aquecimento,
## boxe de sombra, espera e a subida da escada. A pose sai no mesmo formato da caminhada (`Gait.solve`), então serve
## para quem entra, para a equipe e para os dois na apresentação. Só desenho: nada aqui sorteia.

const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
const Gait := preload("res://scripts/ui/fight2d/gait_3d.gd")

## Aquecimento de cada jeito de entrar: na frente da escada e depois lá dentro, no canto dele.
const WARM := {
	"agitado": ["aquece_corre", "sombra_a"], "festa": ["aquece_corre", "sombra_b"], "esquiva": ["sombra_a", "sombra_b"],
	"punhos": ["sombra_b", "sombra_a"], "ombros": ["aquece_giro", "sombra_b"], "intimidador": ["aquece_ombros", "sombra_c"],
	"concentrado": ["aquece_ombros", "sombra_a"], "capuz": ["aquece_giro", "sombra_b"], "respira": ["aquece_ombros", "sombra_c"],
	"oracao": ["aquece_ombros", "sombra_a"], "escuta": ["aquece_giro", "sombra_c"], "saudacao": ["aquece_corre", "sombra_b"],
	"bandeira": ["aquece_giro", "sombra_a"], "equipe": ["aquece_ombros", "sombra_b"],
}
## Quem espera: cada um com o seu trecho.
const WAITS := ["espera_c", "espera_b", "espera_d", "espera_a"]
## Quanto da subida gravada cabe na escada da casa: dela sai a hora em que cada pé pousa.
const STAIRS := "escada"


static func ready() -> bool:
	return not Capture.clip(STAIRS).is_empty()


## Duração do trecho, em segundos.
static func length(name: String) -> float:
	var c := Capture.clip(name)
	return float(c.n) / float(c.get("fps", 60)) if not c.is_empty() else 1.0


## O trecho `name` aos `t` segundos (dá a volta), com o meio dos pés em `at` e o corpo virado para `r.dir`.
static func pose(r: Rig2D, u: float, name: String, t: float, at := Vector3.ZERO, floor_y := 0.0) -> Dictionary:
	var c := Capture.clip(name)
	var leg := Gait.legs(r, u)
	var f := Capture.read(c, t * float(c.fps), true, 20)
	var sole := 0.12 * u
	var base := Vector3(at.x, floor_y, at.z)
	var hip := base + Gait.swing(Vector3(f[Capture.HIP].x, 0, f[Capture.HIP].z) * leg, r.dir) + Vector3(0, sole + (f[Capture.HIP].y - 0.185) * leg, 0)
	var out := _body(f, r)
	out.hip = hip
	for near: bool in [true, false]:
		var right := near == (r.dir > 0.0)
		var ank := f[Capture.R_ANKLE if right else Capture.L_ANKLE]
		var spot := base + Gait.swing(Vector3(ank.x, 0, ank.z) * leg, r.dir) + Vector3(0, sole + maxf(0.0, ank.y - 0.075) * leg, 0)
		out["nl" if near else "fl"] = _leg(f, right, r, spot, u, floor_y)
	return out


## Tronco, cabeça e braços da gravação, sem lugar.
static func _body(f: PackedVector3Array, r: Rig2D) -> Dictionary:
	var out := {"spine": Gait.swing(f[Capture.NECK], r.dir).normalized(),
		"chest": Capture.frame(Gait.swing(f[Capture.CHEST_F], r.dir), Gait.swing(f[Capture.CHEST_U], r.dir)),
		"pelvis": Capture.frame(Gait.swing(f[Capture.HIP_F], r.dir), Gait.swing(f[Capture.HIP_U], r.dir)),
		"look": Gait.swing(f[Capture.HEAD_F], r.dir).normalized(),
		"crown": Gait.swing(f[Capture.HEAD_U].lerp(Vector3.UP, 0.3), r.dir).normalized()}
	for near: bool in [true, false]:
		var right := near == (r.dir > 0.0)
		var flank := 1.0 if right else -1.0
		var up := f[Capture.R_UP if right else Capture.L_UP]
		# Quem tem dorsal e peito largos carrega o braço mais afastado.
		up += Vector3(0, 0, flank * (0.05 + 0.10 * clampf(r.chest_k - 0.9, 0.0, 0.5)))
		out["na" if near else "fa"] = [Gait.swing(up.normalized(), r.dir), Gait.swing(f[Capture.R_FORE if right else Capture.L_FORE], r.dir).normalized()]
	return out


static func _leg(f: PackedVector3Array, right: bool, r: Rig2D, spot: Vector3, u: float, floor_y: float) -> Array:
	var tip := spot + Gait.swing(f[Capture.R_FOOT if right else Capture.L_FOOT], r.dir).normalized() * 0.55 * u
	tip.y = maxf(tip.y, floor_y + 0.02 * u)
	return [Gait.swing(f[Capture.R_THIGH if right else Capture.L_THIGH], r.dir).normalized(), spot, tip]


## Parado, como gente que espera: cada pessoa num trecho e num momento só dela.
static func stand(r: Rig2D, u: float, clock: float, pick := 0, at := Vector3.ZERO) -> Dictionary:
	var own := float(r.manner.get("phase", 0.0))
	return pose(r, u, String(WAITS[posmod(pick, WAITS.size())]), clock + own * 3.7, at)


## O aquecimento dele: `inside` escolhe o de dentro do octógono.
static func warm(r: Rig2D, u: float, entry: String, clock: float, inside: bool, at := Vector3.ZERO) -> Dictionary:
	var pair: Array = WARM.get(entry, WARM.equipe)
	return pose(r, u, String(pair[1 if inside else 0]), clock, at)


## Em que degrau (fracionado) está o pé `right` da subida gravada, e quanto ele passa por cima da linha dos degraus.
static func _tread(f: PackedVector3Array, right: bool) -> Vector3:
	var a := f[Capture.R_ANKLE if right else Capture.L_ANKLE]
	return Vector3(a.x * 2.0, a.y, a.z)


## Sobe a escada: `k` de 0 a 1, `spots` os apoios da casa (0 o piso, o último a plataforma) em volta da raiz.
static func climb(r: Rig2D, u: float, k: float, spots: Array[Vector3]) -> Dictionary:
	var c := Capture.clip(STAIRS)
	var leg := Gait.legs(r, u)
	var sole := 0.12 * u
	var f := Capture.read(c, clampf(k, 0.0, 1.0) * float(int(c.n) - 1), false, 20)
	var out := _body(f, r)
	# A gravação sobe devagar e olhando o degrau: aqui ele olha para o octógono.
	out.look = ((out.look as Vector3) + Vector3(r.dir * 0.5, 0.42, 0)).normalized()
	out.crown = (out.crown as Vector3).lerp(Vector3.UP, 0.4).normalized()
	# Quem gravou subia com cuidado, curvado sobre o degrau. Aqui ele sobe de peito aberto.
	out.spine = (out.spine as Vector3).lerp(Vector3.UP, 0.55).normalized()
	out.chest = Capture.frame((out.chest as Basis).x, (out.chest as Basis).y.lerp(Vector3.UP, 0.55))
	var feet := {}
	var last := spots.size() - 1
	for right: bool in [true, false]:
		var s := _tread(f, right)
		var n := clampi(int(floorf(s.x)), 0, last - 1)
		var go := clampf(s.x - n, 0.0, 1.0)
		var on := spots[n].lerp(spots[n + 1], go)
		# No ar o pé já passou da quina antes de chegar à altura do degrau: a folga cobre a diferença.
		on.y += maxf(0.0, s.y) * leg
		feet[right] = on + Vector3(0, sole, s.z * leg)
	var middle: Vector3 = (feet[true] + feet[false]) * 0.5
	out.hip = middle + Vector3(f[Capture.HIP].x * leg, (f[Capture.HIP].y - 0.113) * leg, f[Capture.HIP].z * leg)
	for near: bool in [true, false]:
		var right := near == (r.dir > 0.0)
		out["nl" if near else "fl"] = _leg(f, right, r, feet[right], u, -INF)
	return out


## A pose desenhada pelo palco no mesmo formato, para emendar com a gravação.
static func from_rig(r: Rig2D, z: float) -> Dictionary:
	var j: Dictionary = r.joints(0.0, 0.0, 1.0)
	var u := float(j.U)
	var at := func(key: String, side: float) -> Vector3: return Vector3((j[key] as Vector2).x, -(j[key] as Vector2).y, z + side * u)
	var hip: Vector3 = at.call("hip", 0.0)
	var neck: Vector3 = at.call("neck", 0.0)
	var spine := (neck - hip).normalized()
	var ahead := Vector3(r.dir, 0, 0)
	var head: Vector3 = at.call("head", 0.0)
	var out := {"hip": hip, "spine": spine, "chest": Capture.frame(ahead, spine), "pelvis": Capture.frame(ahead, Vector3.UP),
		"look": ahead, "crown": (head - neck + Vector3.UP).normalized()}
	for key: String in ["n", "f"]:
		var flank := 1.0 if key == "n" else -1.0
		var kn: Vector3 = at.call(key + "l_kn", flank * 0.45)
		out[key + "l"] = [(kn - hip - Vector3(0, 0, flank * 0.35 * u)).normalized(), at.call(key + "l_an", flank * 0.5), at.call(key + "l_toe", flank * 0.62)]
		var sh: Vector3 = at.call(key + "a_sh", flank * 0.8)
		var el: Vector3 = at.call(key + "a_el", flank * 1.0)
		var wr: Vector3 = at.call(key + "a_wr", flank * 0.8)
		out[key + "a"] = [(el - sh).normalized(), (wr - el).normalized()]
	return out


# --- Emendas ---------------------------------------------------------------------------------

## A mesma pose vista de outra raiz.
static func rebase(walk: Dictionary, from: Transform3D, to: Transform3D) -> Dictionary:
	var t := to.affine_inverse() * from
	var b := t.basis
	var out := {"hip": t * (walk.hip as Vector3), "spine": b * (walk.spine as Vector3), "look": b * (walk.look as Vector3),
		"crown": b * (walk.crown as Vector3), "chest": b * (walk.chest as Basis), "pelvis": b * (walk.pelvis as Basis)}
	for key: String in ["nl", "fl"]:
		var p: Array = walk[key]
		out[key] = [b * (p[0] as Vector3), t * (p[1] as Vector3), t * (p[2] as Vector3)]
	for key: String in ["na", "fa"]:
		var p: Array = walk[key]
		out[key] = [b * (p[0] as Vector3), b * (p[1] as Vector3)]
	return out


## Que pé saiu primeiro em cada passada em andamento (`step`).
static var _leads := {}


## Passa da pose `a` para a `b` com os pés andando: um sai do chão e pousa, depois o outro. O tronco e os braços vão
## junto. Dois pés que já estão no lugar ficam onde estão.
## `mark` identifica a pessoa e a passada: as duas poses se mexem, e sem ele a escolha do pé que sai na frente trocava no
## meio do caminho, com um pé pulando para o lugar do outro.
static func step(a: Dictionary, b: Dictionary, w: float, u: float, mark := "") -> Dictionary:
	if w <= 0.0 or w >= 1.0:
		if mark != "":
			_leads.erase(mark)
		return a if w <= 0.0 else b
	var soft := smoothstep(0.0, 1.0, w)
	var out := {"hip": (a.hip as Vector3).lerp(b.hip, soft), "spine": (a.spine as Vector3).lerp(b.spine, soft).normalized(),
		"chest": (a.chest as Basis).orthonormalized().slerp((b.chest as Basis).orthonormalized(), soft),
		"pelvis": (a.pelvis as Basis).orthonormalized().slerp((b.pelvis as Basis).orthonormalized(), soft),
		"look": _turn(a.look, b.look, soft), "crown": (a.crown as Vector3).lerp(b.crown, soft).normalized()}
	# Sai primeiro o pé que tem mais caminho.
	var far := (a.nl[1] as Vector3).distance_to(b.nl[1]) >= (a.fl[1] as Vector3).distance_to(b.fl[1])
	if mark != "":
		if _leads.has(mark):
			far = _leads[mark]
		_leads[mark] = far
	for key: String in ["nl", "fl"]:
		var first := (key == "nl") == far
		var g := smoothstep(0.0, 0.55, w) if first else smoothstep(0.45, 1.0, w)
		var p: Array = a[key]
		var q: Array = b[key]
		var gap := Vector2((q[1] as Vector3).x - (p[1] as Vector3).x, (q[1] as Vector3).z - (p[1] as Vector3).z).length() / u
		var lift := Vector3(0, sin(PI * g) * u * minf(0.42, 0.55 * gap), 0)
		out[key] = [_turn(p[0], q[0], g), (p[1] as Vector3).lerp(q[1], g) + lift, (p[2] as Vector3).lerp(q[2], g) + lift * 0.7]
	for key: String in ["na", "fa"]:
		var p: Array = a[key]
		var q: Array = b[key]
		out[key] = [_turn(p[0], q[0], soft), _turn(p[1], q[1], soft)]
	return out


## De uma direção para outra pelo arco, sem encolher no meio quando elas são opostas.
static func _turn(a: Vector3, b: Vector3, w: float) -> Vector3:
	var x := a.normalized()
	var y := b.normalized()
	if x.dot(y) < -0.98:
		y = (y + Vector3(0.0, 0.25, 0.1)).normalized()
	return x.slerp(y, w).normalized()
