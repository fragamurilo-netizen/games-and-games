class_name RingEntry
extends RefCounted
## A chegada (4.36): depois do corredor o atleta sobe a escada, passa pelas cordas (boxe) ou pelo portão (MMA),
## saúda a casa dentro do ringue e vai para o canto dele. Só existe na vista 3D; no 2D a entrada termina na escada.
##
## Tudo aqui é desenho: nada mexe no sorteio da luta nem no da carreira. As poses saem no mesmo formato da
## caminhada gravada (`Gait.solve`): bacia, coluna, peito, pés e braços em volta de uma raiz que anda pelo mundo.

const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
const Gait := preload("res://scripts/ui/fight2d/gait_3d.gd")

## Segundos de cada trecho: chegar à escada, subir, passar, ir ao centro, saudar e ir para o canto.
## Passo de gente: do ponto da revista ao pé da escada são dois metros, do portão ao canto azul mais de três.
const APPROACH := 2.4
const CLIMB := 3.4
const PASS_ROPES := 2.6
const PASS_GATE := 1.4
const CENTRE := 2.4
const SALUTE := 2.1
const CORNER := 3.7
## Degraus da escada (a plataforma é o sexto apoio), piso e espelho em unidades do palco.
const TREADS := 5
const RUN := 1.3
const RISE := 1.08
## Até onde as duas cordas do meio abrem para ele passar.
const ROPE_LOW := 1.95
const ROPE_HIGH := 5.45
## Onde cada um saúda (x do palco) e o canto dele.
const SALUTE_X := [-7.2, -2.4]
const CORNER_X := 11.0


## Duração da chegada de um atleta.
static func total(ropes: bool) -> float:
	return APPROACH + CLIMB + (PASS_ROPES if ropes else PASS_GATE) + CENTRE + SALUTE + CORNER


## Início de cada trecho, na ordem: subida, passagem, centro, saudação, canto e fim.
static func marks(ropes: bool) -> Array:
	var t := [APPROACH]
	for d: float in [CLIMB, PASS_ROPES if ropes else PASS_GATE, CENTRE, SALUTE, CORNER]:
		t.append(float(t[-1]) + d)
	return t


## Quanto as cordas (ou o portão) estão abertos no instante `at`.
static func opening(at: float, ropes: bool) -> float:
	var m := marks(ropes)
	return smoothstep(float(m[0]) + CLIMB * 0.55, float(m[1]) + 0.15, at) * (1.0 - smoothstep(float(m[2]) + 0.1, float(m[2]) + 0.8, at))


## Medidas da casa: `edge` é a beira da plataforma, `barrier` as cordas ou a grade, `ground` o piso da arena.
static func site(apothem: float, walkway: float, ground: float) -> Dictionary:
	var edge := apothem + walkway
	return {"edge": edge, "barrier": apothem, "ground": ground, "foot": edge + 0.9 + (TREADS - 1) * RUN + 1.15}


## Apoio `k` da escada (0 = o piso, 1 a 5 os degraus, 6 a plataforma), no mundo.
static func tread(s: Dictionary, k: int) -> Vector3:
	if k <= 0:
		return Vector3(-float(s.foot), float(s.ground), 0)
	if k > TREADS:
		return Vector3(-float(s.edge) + 0.75, 0.03, 0)
	var n := TREADS - k
	return Vector3(-(float(s.edge) + 0.9 + n * RUN), -0.44 - n * RISE, 0)


## A cena do instante. Devolve a raiz no mundo (`root`), a pose (`walk`, no formato do `Gait.solve`), o trecho
## (`part`) e o quanto ele já está dentro do ringue (`inside`).
## `who` é o canto (0 vermelho, 1 azul); `stop_x` é onde a caminhada do corredor parou.
static func solve(r: Rig2D, u: float, entry: String, ropes: bool, who: int, at: float, s: Dictionary, stop_x: float, pace: float) -> Dictionary:
	var m := marks(ropes)
	var leg := Gait.legs(r, u)
	var sole := 0.12 * u
	var floor_y := float(s.ground)
	var foot_x := -float(s.foot)
	var out := {"part": "escada", "inside": 0.0, "turn": 0.0}
	if at < float(m[0]):
		# Do ponto da revista até o pé da escada, na passada dele.
		var k := at / APPROACH
		var x := lerpf(stop_x, foot_x, smoothstep(0.0, 1.0, k))
		out.walk = _walk(r, u, entry, pace * Walkout.stride_time(Walkout.WALK_S) + x - stop_x, 1.0 - smoothstep(0.0, 0.3, k) * (1.0 - smoothstep(0.72, 1.0, k)), at)
		out.root = Transform3D(Basis.IDENTITY, Vector3(x, floor_y, 0))
		return out
	if at < float(m[1]):
		var k := (at - float(m[0])) / CLIMB
		out.walk = _climb(r, u, leg, sole, k, s)
		# Emenda com o último passo no piso: a bacia segue de onde parou e a diferença some no primeiro degrau.
		var stood := _walk(r, u, entry, pace * Walkout.stride_time(Walkout.WALK_S) + foot_x - stop_x, 1.0, float(m[0]))
		var seam: Vector3 = (stood.hip as Vector3) - (_climb(r, u, leg, sole, 0.0, s).hip as Vector3)
		out.root = Transform3D(Basis.IDENTITY, Vector3(foot_x, floor_y, 0) + seam * (1.0 - smoothstep(0.0, 0.14, k)))
		return out
	var gate_x := -float(s.barrier)
	if at < float(m[2]):
		out.part = "passagem"
		var k := (at - float(m[1])) / (float(m[2]) - float(m[1]))
		out.inside = smoothstep(0.35, 0.9, k)
		var rope := float(s.edge) - float(s.barrier) - 0.75
		var base := Vector3(-float(s.edge) + 0.75, 0.03 if ropes else 0.0, 0)
		var top: Vector3 = Vector3(foot_x, floor_y, 0) + (_climb(r, u, leg, sole, 1.0, s).hip as Vector3)
		if ropes:
			# Dois passos pelo avental até a corda, parado diante dela, e então por entre a segunda e a terceira.
			var ka := 0.34
			if k < ka:
				var kk := k / ka
				var x := lerpf(0.1, rope - 0.9, smoothstep(0.0, 1.0, kk))
				out.walk = _walk(r, u, "equipe", x, maxf(smoothstep(0.66, 1.0, kk), 1.0 - smoothstep(0.0, 0.22, kk)), at)
				var first: Vector3 = base + Vector3(0.1, 0, 0) + (_walk(r, u, "equipe", 0.1, 1.0, float(m[1])).hip as Vector3)
				out.root = Transform3D(Basis.IDENTITY, base + Vector3(x, 0, 0) + (top - first) * (1.0 - smoothstep(0.0, 0.5, kk)))
			else:
				var kd := (k - ka) / (1.0 - ka)
				out.walk = _duck(r, u, leg, sole, kd, rope)
				var stood: Vector3 = Vector3(rope - 0.9, 0, 0) + (_walk(r, u, "equipe", rope - 0.9, 1.0, at).hip as Vector3)
				var seam: Vector3 = stood - (_duck(r, u, leg, sole, 0.0, rope).hip as Vector3)
				out.root = Transform3D(Basis.IDENTITY, base + seam * (1.0 - smoothstep(0.0, 0.25, kd)))
			out.inside = smoothstep(0.5, 0.92, k)
		else:
			var x := lerpf(-float(s.edge) + 0.75, gate_x + 2.6, k)
			out.walk = _walk(r, u, "equipe", x + float(s.edge), 0.0, at)
			var first: Vector3 = base + (_walk(r, u, "equipe", 0.75, 0.0, float(m[1])).hip as Vector3)
			out.root = Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0) + (top - first) * (1.0 - smoothstep(0.0, 0.24, k)))
		return out
	out.inside = 1.0
	var in_x := gate_x + (3.1 if ropes else 2.6)
	var mark_x := float(SALUTE_X[who])
	if at < float(m[3]):
		# Anda (ou trota) até o ponto da saudação.
		out.part = "centro"
		var k := (at - float(m[2])) / CENTRE
		# O vermelho para mais perto da entrada: chega antes e já ergue o braço.
		var reach := 0.72 if who == 0 else 1.0
		var x := lerpf(in_x, mark_x, smoothstep(0.0, reach, k))
		var still := smoothstep(reach - 0.22, reach, k)
		out.walk = _walk(r, u, "equipe", x - in_x, maxf(still, 1.0 - smoothstep(0.0, 0.16, k)), at)
		_arms(out.walk, r, entry, smoothstep(reach - 0.45, reach, k), at, r.boxing)
		out.root = Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0))
		return out
	if at < float(m[4]):
		# Parado, de braço erguido para a casa: a câmera é que dá a volta nele.
		out.part = "saudacao"
		var k := (at - float(m[3])) / SALUTE
		out.walk = _walk(r, u, "equipe", mark_x - in_x, 1.0, at)
		_arms(out.walk, r, entry, 1.0 - smoothstep(0.82, 1.0, k), at, r.boxing)
		_sway(out.walk, u, at, k)
		out.root = Transform3D(Basis.IDENTITY, Vector3(mark_x, 0.0, 0))
		return out
	out.part = "canto"
	var k := clampf((at - float(m[4])) / CORNER, 0.0, 1.0)
	var end_x := -CORNER_X if who == 0 else CORNER_X
	# O azul atravessa o ringue inteiro; o vermelho só recua alguns passos.
	var span := 0.42 if who == 0 else 0.82
	var go := smoothstep(0.0, span, k)
	var x := lerpf(mark_x, end_x, go)
	# O vermelho recua de frente para o centro; o azul atravessa e vira no canto.
	var moved := (mark_x - in_x) + (x - mark_x)
	out.walk = _walk(r, u, "equipe", moved, maxf(smoothstep(span - 0.14, span + 0.04, k), 1.0 - smoothstep(0.0, 0.10, k)), at)
	var yaw := 0.0
	if who == 1:
		yaw = PI * smoothstep(0.76, 1.0, k)
		if k > 0.76 and k < 1.0:
			_shuffle(out.walk, u, sole, (k - 0.76) / 0.24)
	out.turn = yaw
	out.root = Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0.0, 0))
	return out


## A passada gravada em `moved` unidades, parando quando `still` vai a 1. O `Gait.solve` só sabe frear no fim do
## corredor; aqui a parada é a mistura da passada com a pose de repouso.
static func _walk(r: Rig2D, u: float, entry: String, moved: float, still: float, clock: float) -> Dictionary:
	var go := Gait.solve(r, u, entry, moved, 0.0, 0.0, 0.0, 0.0, 0.0)
	if still <= 0.0:
		return go
	var rest := Gait.solve(r, u, entry, moved, 0.0, 0.0, 1.0, 0.0, 100.0 + clock)
	return rest if still >= 1.0 else _mix(go, rest, still)


static func _mix(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	var out := {"hip": (a.hip as Vector3).lerp(b.hip, w), "spine": (a.spine as Vector3).lerp(b.spine, w).normalized(),
		"chest": (a.chest as Basis).orthonormalized().slerp((b.chest as Basis).orthonormalized(), w),
		"pelvis": (a.pelvis as Basis).orthonormalized().slerp((b.pelvis as Basis).orthonormalized(), w),
		"look": (a.look as Vector3).lerp(b.look, w).normalized(), "crown": (a.crown as Vector3).lerp(b.crown, w).normalized()}
	for key: String in ["nl", "fl"]:
		var p: Array = a[key]
		var q: Array = b[key]
		out[key] = [(p[0] as Vector3).lerp(q[0], w).normalized(), (p[1] as Vector3).lerp(q[1], w), (p[2] as Vector3).lerp(q[2], w)]
	for key: String in ["na", "fa"]:
		var p: Array = a[key]
		var q: Array = b[key]
		out[key] = [(p[0] as Vector3).lerp(q[0], w).normalized(), (p[1] as Vector3).lerp(q[1], w).normalized()]
	return out


## Sobe os cinco degraus, um pé de cada vez. `k` vai de 0 a 1; a raiz fica no pé da escada.
static func _climb(r: Rig2D, u: float, leg: float, sole: float, k: float, s: Dictionary) -> Dictionary:
	var base := tread(s, 0)
	var spots: Array[Vector3] = []
	for i in TREADS + 2:
		spots.append(tread(s, i) - base)
	# Sete apoios: os cinco degraus, a plataforma e o pé de trás que chega junto.
	var steps := float(TREADS + 2)
	var p := clampf(k, 0.0, 1.0) * steps
	var n := mini(int(p), TREADS + 1)
	var f := p - float(n)
	# Pé que apoia agora (pisou no apoio n) e pé que voa do apoio n-1 para o n+1.
	var lands := func(i: int) -> Vector3:
		return spots[clampi(i, 0, TREADS + 1)] if i <= TREADS + 1 else spots[TREADS + 1] + Vector3(0.15 * u, 0, 0)
	var support: Vector3 = lands.call(n)
	var from: Vector3 = lands.call(n - 1)
	var to: Vector3 = lands.call(n + 1)
	if n >= TREADS + 1:
		to = support + Vector3(0.1 * u, 0, 0)
	# O pé de trás empurra, sai do degrau de calcanhar erguido, sobe mais que avança e pousa dois apoios adiante.
	var lift := sin(PI * smoothstep(0.10, 0.94, f)) * 0.42 * u
	var swing := Vector3(lerpf(from.x, to.x, smoothstep(0.20, 0.95, f)), lerpf(from.y, to.y, smoothstep(0.08, 0.80, f)) + lift, 0)
	var prev: Vector3 = lands.call(n - 1) if n > 0 else support
	# O corpo avança sem parar em cada degrau: antes a bacia freava a cada apoio e a subida saía aos trancos.
	var along := lerpf(f, smoothstep(0.0, 1.0, f), 0.35)
	# O pé direito (perto) pisa nos apoios ímpares e o peso passa para o lado de quem apoia.
	var near_support := n % 2 == 1
	var part := smoothstep(0.0, 0.10, k) * (1.0 - smoothstep(0.90, 1.0, k))
	var weight := (1.0 if near_support else -1.0) * lerpf(-1.0, 1.0, smoothstep(0.0, 0.55, f)) * part
	var hip := Vector3(lerpf(prev.x, support.x, along) + 0.22 * u, lerpf(prev.y, support.y, smoothstep(0.0, 0.92, f)) + sole + leg * (0.955 - 0.02 * sin(PI * f)), weight * 0.13 * u)
	var lean := 0.17 * smoothstep(0.0, 0.10, k) * (1.0 - smoothstep(0.86, 1.0, k))
	var out := _frame(hip, lean, -0.09 * weight, -0.06 + 0.10 * part)
	for near: bool in [true, false]:
		var flank := 1.0 if near else -1.0
		var mine := near == near_support
		var at := (support if mine else swing) + Vector3(0, sole, flank * 0.40 * u)
		# Calcanhar solto na saída, ponta erguida no meio do voo e o pé inteiro no degrau ao pousar.
		var pitch := -0.16 if mine else -0.16 - 0.75 * sin(PI * smoothstep(0.0, 0.42, f)) + 0.22 * sin(PI * smoothstep(0.45, 1.0, f))
		var tip := Vector3(0.95, pitch, flank * 0.14).normalized()
		out["nl" if near else "fl"] = [Vector3(0.66, -0.74, flank * 0.07).normalized(), at, at + tip * 0.55 * u]
		# O braço vai à frente com a perna do outro lado, sem parar no meio do degrau; com luva, o cotovelo fecha.
		var reach := (-1.0 if mine else 1.0) * cos(PI * f) * 0.36 * part
		var bend := 0.62 if r.boxing else 0.40
		out["na" if near else "fa"] = [Vector3(reach, -1.0, flank * 0.20).normalized(), Vector3(reach * 1.1 + bend, -0.92, -flank * 0.03).normalized()]
	return out


## Passa entre a segunda e a terceira corda. `k` vai de 0 a 1; a raiz fica na beira da plataforma e as cordas
## estão `gap` à frente dela.
static func _duck(r: Rig2D, u: float, leg: float, sole: float, k: float, rope: float) -> Dictionary:
	# Abaixa, passa a perna de dentro, passa o tronco, traz a outra perna e sobe.
	var low := smoothstep(0.0, 0.30, k) * (1.0 - smoothstep(0.70, 0.98, k))
	var across := smoothstep(0.14, 0.80, k)
	var hip := Vector3(rope - 0.9 + (2.9 + 0.9) * across, sole + leg * lerpf(0.985, 0.76, low), 0)
	var out := _frame(hip, 0.98 * low, 0.0, lerpf(-0.05, 0.30, low))
	# Perna de dentro (a de perto) passa primeiro por cima da corda de baixo.
	var lead := smoothstep(0.10, 0.44, k)
	var trail := smoothstep(0.50, 0.86, k)
	var hop := func(p: float) -> float:
		return sin(PI * p) * (ROPE_LOW + 0.75)
	var start := Vector3(rope - 0.9, sole, 0)
	var near_at := Vector3(lerpf(start.x + 0.15, rope + 1.9, lead), sole + float(hop.call(lead)), 0.42 * u)
	var far_at := Vector3(lerpf(start.x - 0.15, rope + 1.5, trail), sole + float(hop.call(trail)), -0.42 * u)
	for near: bool in [true, false]:
		var flank := 1.0 if near else -1.0
		var p := lead if near else trail
		var at := near_at if near else far_at
		var tip := Vector3(0.95, -0.12 - 0.5 * sin(PI * p), flank * 0.2).normalized()
		out["nl" if near else "fl"] = [Vector3(0.70, -0.70, flank * 0.16).normalized(), at, at + tip * 0.55 * u]
		# As mãos vão à frente do peito enquanto ele passa.
		var tuck := low
		out["na" if near else "fa"] = [Vector3(0.10 + 0.40 * tuck, -1.0 + 0.55 * tuck, flank * (0.20 + 0.25 * tuck)).normalized(),
			Vector3(0.30 + 0.55 * tuck, -0.92 + 1.25 * tuck, -flank * 0.25 * tuck).normalized()]
	return out


## Bacia, coluna, peito e cabeça de quem está inclinado `lean` radianos para a frente.
static func _frame(hip: Vector3, lean: float, turn: float, nod: float) -> Dictionary:
	var spine := Vector3(sin(lean), cos(lean), 0)
	var fwd := Basis(Vector3.UP, turn) * Vector3(cos(lean), -sin(lean), 0)
	var look := Basis(Vector3.UP, turn) * Vector3(cos(nod), -sin(nod), 0)
	return {"hip": hip, "spine": spine, "chest": Capture.frame(fwd, spine), "pelvis": Capture.frame(Vector3(cos(lean * 0.45), -sin(lean * 0.45), 0), Vector3.UP),
		"look": look.normalized(), "crown": Vector3(sin(lean * 0.6), cos(lean * 0.6), 0)}


## Os braços da saudação por cima dos da passada: `w` de 0 a 1. Cada entrada tem a sua.
static func _arms(walk: Dictionary, r: Rig2D, entry: String, w: float, clock: float, gloves: bool) -> void:
	if w <= 0.0:
		return
	var pump := sin(clock * 5.4)
	var kind := "dois"
	if entry in ["concentrado", "capuz", "respira", "oracao", "escuta"]:
		kind = "um"
	elif entry in ["intimidador", "ombros"]:
		kind = "aberto"
	elif entry in ["bandeira", "saudacao", "equipe"]:
		kind = "um" if gloves else "aceno"
	for near: bool in [true, false]:
		var flank := 1.0 if near else -1.0
		var arm: Array = walk["na" if near else "fa"]
		var up: Vector3 = arm[0]
		var fore: Vector3 = arm[1]
		var lifted := true
		match kind:
			"dois":
				# Os dois punhos acima da cabeça, bombeando.
				up = Vector3(0.10, 0.86 + 0.06 * pump, flank * 0.48)
				fore = Vector3(0.05, 1.0, -flank * 0.10)
			"um":
				# Só o braço da frente da câmera sobe, firme; o outro fica solto.
				lifted = near
				up = Vector3(0.16, 0.90, flank * 0.36)
				fore = Vector3(0.06, 1.0, -flank * 0.06)
			"aberto":
				# Braços abertos, peito para a casa.
				up = Vector3(-0.08, 0.10, flank * 1.0)
				fore = Vector3(0.10, 0.34 + 0.10 * pump, flank * 0.92)
			"aceno":
				lifted = near
				up = Vector3(0.24, 0.70, flank * 0.60)
				fore = Vector3(0.10 + 0.22 * pump, 0.96, flank * 0.10)
		if lifted:
			arm[0] = (arm[0] as Vector3).lerp(up.normalized(), w).normalized()
			arm[1] = (arm[1] as Vector3).lerp(fore.normalized(), w).normalized()
	# O queixo sobe com os braços.
	walk.look = ((walk.look as Vector3) + Vector3(0, 0.22 * w, 0)).normalized()
	walk.spine = ((walk.spine as Vector3) + Vector3(-0.05 * w, 0, 0)).normalized()


## Parado na saudação ele não vira estátua: o peso troca de perna devagar.
static func _sway(walk: Dictionary, u: float, clock: float, k: float) -> void:
	var s := sin(clock * 2.1)
	walk.hip = (walk.hip as Vector3) + Vector3(0, -absf(s) * 0.03 * u, s * 0.10 * u)
	walk.look = (Basis(Vector3.UP, 0.42 * sin(clock * 1.3 + 0.6)) * (walk.look as Vector3)).normalized()


## Meia-volta no canto: dois passos curtos no lugar enquanto a raiz gira.
static func _shuffle(walk: Dictionary, u: float, sole: float, k: float) -> void:
	for near: bool in [true, false]:
		var p := clampf(k * 2.0 - (0.0 if near else 1.0), 0.0, 1.0)
		var step: Array = walk["nl" if near else "fl"]
		var at := step[1] as Vector3
		var up := sin(PI * p) * 0.30 * u
		step[1] = at + Vector3(0, up, 0)
		step[2] = (step[2] as Vector3) + Vector3(0, up * 0.6, 0)
	walk.hip = (walk.hip as Vector3) - Vector3(0, sin(PI * k) * 0.04 * u, 0)
