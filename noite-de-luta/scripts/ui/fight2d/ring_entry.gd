class_name RingEntry
extends RefCounted
## A chegada (4.36): depois do corredor o atleta sobe a escada, passa pelas cordas (boxe) ou pelo portão (MMA),
## saúda a casa dentro do ringue e vai para o canto dele. Só existe na vista 3D; no 2D a entrada termina na escada.
##
## Tudo aqui é desenho: nada mexe no sorteio da luta nem no da carreira. As poses saem no mesmo formato da
## caminhada gravada (`Gait.solve`): bacia, coluna, peito, pés e braços em volta de uma raiz que anda pelo mundo.

const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
const Gait := preload("res://scripts/ui/fight2d/gait_3d.gd")

## Segundos de cada trecho: aquecer diante da equipe, chegar à escada, subir, passar, ir ao centro, saudar e ir para o canto.
## Passo de gente: do ponto da revista ao pé da escada são dois metros, do portão ao canto azul mais de três.
const WARM := 4.2
const APPROACH := 2.6
const CLIMB := 4.0
const PASS_ROPES := 2.6
const PASS_GATE := 1.4
const CENTRE := 2.4
const SALUTE := 2.1
const CORNER := 3.7
## Degraus da escada (a plataforma é o sexto apoio): piso de 28 cm e espelho de 20 cm numa plataforma de 1,20 m, em
## unidades do palco. `TOP` é a queda da plataforma ao degrau de cima e `STEP` a distância da beira ao meio dele.
const TREADS := 5
const RUN := 1.08
const RISE := 0.77
const TOP := 0.77
const STEP := 0.74
## Até onde as duas cordas do meio abrem para ele passar.
const ROPE_LOW := 1.95
const ROPE_HIGH := 5.45
## Onde cada um saúda (x do palco) e o canto dele.
const SALUTE_X := [-7.2, -2.4]
const CORNER_X := 11.0


## Duração da chegada de um atleta.
static func total(ropes: bool) -> float:
	return WARM + APPROACH + CLIMB + (PASS_ROPES if ropes else PASS_GATE) + CENTRE + SALUTE + CORNER


## Início de cada trecho, na ordem: subida, passagem, centro, saudação, canto e fim.
static func marks(ropes: bool) -> Array:
	var t := [WARM + APPROACH]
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
	return {"edge": edge, "barrier": apothem, "ground": ground, "foot": edge + STEP + (TREADS - 1) * RUN + 1.15}


## Apoio `k` da escada (0 = o piso, 1 a 5 os degraus, 6 a plataforma), no mundo.
static func tread(s: Dictionary, k: int) -> Vector3:
	if k <= 0:
		return Vector3(-float(s.foot), float(s.ground), 0)
	if k > TREADS:
		return Vector3(-float(s.edge) + 0.75, 0.03, 0)
	var n := TREADS - k
	return Vector3(-(float(s.edge) + STEP + n * RUN), -TOP - n * RISE, 0)


## A cena do instante. Devolve a raiz no mundo (`root`), a pose (`walk`, no formato do `Gait.solve`), o trecho
## (`part`) e o quanto ele já está dentro do ringue (`inside`).
## `who` é o canto (0 vermelho, 1 azul); `stop_x` é onde a caminhada do corredor parou.
static func solve(r: Rig2D, u: float, entry: String, ropes: bool, who: int, at: float, s: Dictionary, stop_x: float, pace: float) -> Dictionary:
	var m := marks(ropes)
	var leg := Gait.legs(r, u)
	var sole := 0.12 * u
	var floor_y := float(s.ground)
	var foot_x := -float(s.foot)
	var gone := pace * Walkout.stride_time(Walkout.WALK_S)
	var out := {"part": "aquece", "inside": 0.0, "turn": 0.0}
	var me := str(r.get_instance_id())
	if at < WARM:
		# Diante da equipe, já sem a camisa: solta o corpo do jeito dele.
		out.root = Transform3D(Basis.IDENTITY, Vector3(stop_x, floor_y, 0))
		out.walk = _warm(r, u, entry, gone, at)
		return out
	if at < float(m[0]):
		# Do ponto da revista até o pé da escada, na passada dele.
		out.part = "escada"
		var k := (at - WARM) / APPROACH
		var x := lerpf(stop_x, foot_x, _ease(k, 0.16))
		out.walk = _walk(r, u, entry, gone + x - stop_x, _still(k, 0.12, 0.84), at)
		out.root = Transform3D(Basis.IDENTITY, Vector3(x, floor_y, 0))
		if k < 0.16:
			var was := Transform3D(Basis.IDENTITY, Vector3(stop_x, floor_y, 0))
			out.walk = Cena3D.step(Cena3D.rebase(_warm(r, u, entry, gone, WARM), was, out.root), out.walk, k / 0.16, u, me + "vai")
		return out
	if at < float(m[1]):
		out.part = "escada"
		var k := (at - float(m[0])) / CLIMB
		out.root = Transform3D(Basis.IDENTITY, Vector3(foot_x, floor_y, 0))
		out.walk = _climb(r, u, k, s)
		if k < 0.10:
			out.walk = Cena3D.step(_walk(r, u, entry, gone + foot_x - stop_x, 1.0, at), out.walk, k / 0.10, u, me + "sobe")
		return out
	var gate_x := -float(s.barrier)
	if at < float(m[2]):
		out.part = "passagem"
		var k := (at - float(m[1])) / (float(m[2]) - float(m[1]))
		out.inside = smoothstep(0.35, 0.9, k)
		var rope := float(s.edge) - float(s.barrier) - 0.75
		var base := Vector3(-float(s.edge) + 0.75, 0.03 if ropes else 0.0, 0)
		var stairs := Transform3D(Basis.IDENTITY, Vector3(foot_x, floor_y, 0))
		if ropes:
			# Dois passos pelo avental até a corda, parado diante dela, e então por entre a segunda e a terceira.
			var ka := 0.34
			if k < ka:
				var kk := k / ka
				var x := lerpf(0.1, rope - 0.9, smoothstep(0.0, 1.0, kk))
				out.walk = _walk(r, u, entry, x, maxf(smoothstep(0.66, 1.0, kk), 1.0 - smoothstep(0.0, 0.22, kk)), at)
				out.root = Transform3D(Basis.IDENTITY, base + Vector3(x, 0, 0))
				out.walk = Cena3D.step(Cena3D.rebase(_climb(r, u, 1.0, s), stairs, out.root), out.walk, kk / 0.45, u, me + "avental")
			else:
				var kd := (k - ka) / (1.0 - ka)
				out.walk = _duck(r, u, leg, sole, kd, rope)
				out.root = Transform3D(Basis.IDENTITY, base)
				if kd < 0.14:
					var was := Transform3D(Basis.IDENTITY, base + Vector3(rope - 0.9, 0, 0))
					out.walk = Cena3D.step(Cena3D.rebase(_walk(r, u, entry, rope - 0.9, 1.0, at), was, out.root), out.walk, kd / 0.14, u, me + "corda")
			out.inside = smoothstep(0.5, 0.92, k)
		else:
			var x := lerpf(-float(s.edge) + 0.75, gate_x + 2.6, k)
			out.walk = _walk(r, u, entry, x + float(s.edge), 0.0, at)
			out.root = Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0))
			if k < 0.34:
				out.walk = Cena3D.step(Cena3D.rebase(_climb(r, u, 1.0, s), stairs, out.root), out.walk, k / 0.34, u, me + "portao")
		return out
	out.inside = 1.0
	var in_x := gate_x + (3.1 if ropes else 2.6)
	var mark_x := float(SALUTE_X[who])
	# Do portão para dentro a passada continua de onde vinha.
	var from := in_x if ropes else -float(s.edge)
	if at < float(m[3]):
		# Anda até o ponto da saudação.
		out.part = "centro"
		var k := (at - float(m[2])) / CENTRE
		# O vermelho para mais perto da entrada: chega antes e já ergue o braço.
		var reach := 0.72 if who == 0 else 1.0
		var x := lerpf(in_x, mark_x, _glide(minf(k / reach, 1.0)) if not ropes else smoothstep(0.0, reach, k))
		var still := smoothstep(reach - 0.22, reach, k)
		out.walk = _walk(r, u, entry, x - from, maxf(still, (1.0 - smoothstep(0.0, 0.16, k)) if ropes else 0.0), at)
		_arms(out.walk, r, entry, smoothstep(reach - 0.45, reach, k), at, r.boxing)
		out.root = Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0))
		if ropes and k < 0.2:
			var was := Transform3D(Basis.IDENTITY, Vector3(-float(s.edge) + 0.75, 0.03, 0))
			var rope := float(s.edge) - float(s.barrier) - 0.75
			out.walk = Cena3D.step(Cena3D.rebase(_duck(r, u, leg, sole, 1.0, rope), was, out.root), out.walk, k / 0.2, u, me + "dentro")
		return out
	if at < float(m[4]):
		# Parado, de braço erguido para a casa: a câmera é que dá a volta nele.
		out.part = "saudacao"
		var k := (at - float(m[3])) / SALUTE
		out.walk = _walk(r, u, entry, mark_x - from, 1.0, at)
		_arms(out.walk, r, entry, 1.0 - smoothstep(0.82, 1.0, k), at, r.boxing)
		out.root = Transform3D(Basis.IDENTITY, Vector3(mark_x, 0.0, 0))
		return out
	out.part = "canto"
	var k := clampf((at - float(m[4])) / CORNER, 0.0, 1.0)
	var end_x := -CORNER_X if who == 0 else CORNER_X
	# O azul atravessa o ringue inteiro; o vermelho só recua alguns passos.
	var span := 0.42 if who == 0 else 0.80
	var x := lerpf(mark_x, end_x, smoothstep(0.0, span, k))
	out.walk = _walk(r, u, entry, x - from, maxf(smoothstep(span - 0.10, span, k), 1.0 - smoothstep(0.0, 0.08, k)), at)
	out.root = Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0))
	# No canto ele não para: vira para o centro andando e segue aquecendo, com a sombra dele.
	var there := (at - float(m[4])) - span * CORNER
	if there > 0.0:
		var yaw := PI if who == 1 else 0.0
		var home := Transform3D(Basis(Vector3.UP, yaw), Vector3(end_x, 0.0, 0))
		var busy := Cena3D.warm(r, u, entry, there, true)
		var w := clampf(there / (0.72 if who == 1 else 0.5), 0.0, 1.0)
		if w < 1.0 and who == 1:
			# A meia-volta gira a raiz junto, para o corpo não passar por dentro dele mesmo.
			var spin := Transform3D(Basis(Vector3.UP, yaw * smoothstep(0.0, 1.0, w)), Vector3(end_x, 0.0, 0))
			out.walk = Cena3D.step(out.walk, busy, w, u, me + "gira")
			out.root = spin
		else:
			out.walk = Cena3D.step(Cena3D.rebase(out.walk, out.root, home), busy, w, u, me + "canto")
			out.root = home
		out.turn = yaw * w
	return out


## Aquecendo: da parada no corredor para o trecho gravado, com os pés andando de um para o outro.
static func _warm(r: Rig2D, u: float, entry: String, gone: float, at: float) -> Dictionary:
	var busy := Cena3D.warm(r, u, entry, at, false)
	return Cena3D.step(_walk(r, u, entry, gone, 1.0, at), busy, at / 0.6, u, str(r.get_instance_id()) + "solta")


## Arranca, anda em passo constante e freia: `edge` é a fração do trecho gasta em cada ponta.
static func _ease(k: float, edge: float) -> float:
	var v := 1.0 / (1.0 - edge)
	if k < edge:
		return v * k * k * 0.5 / edge
	if k > 1.0 - edge:
		return 1.0 - v * (1.0 - k) * (1.0 - k) * 0.5 / edge
	return v * (k - edge * 0.5)


## Já vem andando e só freia no fim.
static func _glide(k: float) -> float:
	var d := maxf(0.0, k - 0.5)
	return (minf(k, 0.5) + d - d * d) / 0.75 if k < 1.0 else 1.0


static func _still(k: float, start: float, stop: float) -> float:
	return maxf(1.0 - smoothstep(0.0, start, k), smoothstep(stop, 1.0, k))


## A passada gravada em `moved` unidades, parando quando `still` vai a 1. O `Gait.solve` só sabe frear no fim do
## corredor; aqui a parada é a mistura da passada com a pose de repouso.
static func _walk(r: Rig2D, u: float, entry: String, moved: float, still: float, clock: float) -> Dictionary:
	var go := Gait.solve(r, u, entry, moved, 0.0, 0.0, 0.0, 0.0, 0.0)
	if still <= 0.0:
		return go
	var rest := Gait.solve(r, u, entry, moved, 0.0, 0.0, 1.0, 0.0, 100.0 + clock)
	return Cena3D.step(go, rest, still, u, str(r.get_instance_id()) + "para")


## A subida gravada nos degraus da casa. `k` vai de 0 a 1; a raiz fica no pé da escada.
static func _climb(r: Rig2D, u: float, k: float, s: Dictionary) -> Dictionary:
	var base := tread(s, 0)
	var spots: Array[Vector3] = []
	for i in TREADS + 2:
		spots.append(tread(s, i) - base)
	return Cena3D.climb(r, u, k, spots)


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
