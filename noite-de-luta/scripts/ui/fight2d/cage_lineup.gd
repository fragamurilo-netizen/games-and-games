extends RefCounted
## A foto do anúncio: árbitro no meio, um atleta de cada lado, os três de frente para a câmera e as duas mãos
## do árbitro nos punhos de dentro. Na hora do nome ele ergue um braço só. Vale na vista 3D, que corta para
## este plano; de lado, no 2D, a pose antiga continua.
## Tudo aqui é conta do momento do anúncio (`_ann`): nada guarda estado e a luta não é tocada.

const UP_FROM := 2.53
const UP_TO := 3.06
const OUT_FROM := 4.30
const OUT_TO := 5.05
## Quanto cada atleta fecha para o árbitro, em graus a partir do perfil. 90 seria de frente cravado.
const TURN := 76.0
## Do árbitro a cada atleta. Mais perto que isto os ombros se cobrem.
const GAP := 2.70


## 0 fora do anúncio, 1 com a fila montada.
static func weight(st: FightStage2D) -> float:
	if not st.lined or st._ann < 0.0 or st._winner < 0 or not st.replay.is_empty():
		return 0.0
	return 1.0 - smoothstep(OUT_FROM, OUT_TO, st._ann)


## Quem venceu continua de frente depois de solto: a saudação dele é para a câmera, e só vira de lado
## quando o repórter chega. Quem vai subir na grade sai correndo de lado mesmo.
static func facing(st: FightStage2D, r: Rig2D) -> float:
	var k := weight(st)
	if k <= 0.0 and not (st.lined and st._winner >= 0 and st.replay.is_empty() and st._ann > 0.0):
		return 0.0
	if r == st.rigs[st._winner] and st._signature != 1:
		return 1.0 - smoothstep(6.45, 7.05, st._ann)
	return k


static func spin(st: FightStage2D, r: Rig2D, at: Vector3) -> Transform3D:
	var k := facing(st, r)
	var turn := Basis(Vector3.UP, -r.dir * deg_to_rad(90.0 if r == st.ref else TURN) * k)
	return Transform3D(turn, at - turn * at)


## Onde vai o punho deste braço, no espaço do próprio boneco (antes do giro): [alvo, para onde aponta o
## cotovelo, peso, mão aberta]. Vazio para quem não está na fila.
static func arm(st: FightStage2D, f: Dictionary, root: Transform3D, s0: Vector3, near: bool, hip: Vector3, unit: float, long: float) -> Array:
	var k := weight(st)
	var r: Rig2D = f.rig
	if k <= 0.0 or not (r == st.ref or r in st.rigs):
		return []
	var back := root.affine_inverse()
	var world := root * s0
	var middle := root * Vector3(hip.x, s0.y, hip.z)
	var side := signf(world.x - middle.x)
	if side == 0.0:
		side = 1.0 if near else -1.0
	var lift := smoothstep(UP_FROM, UP_TO, st._ann)
	var breath := 0.012 * sin(st._time * 2.1 + r.height_k * 9.0) * unit
	if r == st.ref:
		var held := _held(st, side)
		if held == null:
			return []
		var wins: bool = held == st.rigs[st._winner]
		var clasp := _wrist(st, held, middle, side, lift if wins else 0.0, unit)
		var free := 0.0 if wins else smoothstep(2.44, 2.95, st._ann)
		var rest := world + Vector3(side * 0.20 * unit, -long * 0.94, 0.16 * unit)
		# A mão fecha um pouco acima da luva do outro: o punho dele termina antes.
		var grip := clasp + (world - clasp).normalized() * 0.23 * unit
		return [back * grip.lerp(rest, free), back.basis * Vector3(side * 0.55, -0.4, -0.5), k, lerpf(0.42, 0.7, free)]
	var toward := signf(st.ref.px - middle.x)
	var mine: bool = st.rigs[st._winner] == r
	if side == toward:
		var ref_at := Vector3(st.ref.px, world.y, -1.25)
		var spot := _wrist(st, r, ref_at, -toward, lift if mine else 0.0, unit)
		var free := 0.0 if mine else smoothstep(2.44, 2.95, st._ann)
		var rest := world + Vector3(toward * 0.22 * unit, -long * 0.95, 0.10 * unit)
		return [back * (spot.lerp(rest, free) + Vector3.UP * breath * free), back.basis * Vector3(toward * 0.6, -0.5, -0.4), k, 0.32]
	# O braço de fora: parado ao lado da coxa; em quem venceu e é de festa, sobe junto com o outro.
	var low := world + Vector3(side * 0.30 * unit, -long * 0.95, 0.12 * unit + breath)
	var loud: bool = mine and not String(r.manner.get("cele", "")) in ["frio", "humilde"]
	var high := world + Vector3(side * 0.62 * unit, long * 0.72, 0.18 * unit)
	return [back * low.lerp(high, smoothstep(UP_FROM + 0.12, UP_TO + 0.22, st._ann) if loud else 0.0), back.basis * Vector3(side * 0.8, -0.2, -0.4), k, 0.1 if loud and lift > 0.4 else 0.30]


static func _held(st: FightStage2D, side: float) -> Rig2D:
	for r: Rig2D in st.rigs:
		if signf(r.px - st.ref.px) == side:
			return r
	return null


## O encontro das duas mãos, no meio do caminho entre os dois ombros: embaixo, na altura do quadril, e no
## alto, acima das cabeças, quando o braço é erguido.
static func _wrist(st: FightStage2D, r: Rig2D, ref_at: Vector3, side: float, lift: float, unit: float) -> Vector3:
	var x := lerpf(st.ref.px, r.px, 0.60)
	var low := Vector3(x, ref_at.y - 1.72 * unit, -0.38)
	var out := Vector3(x + side * 0.30 * unit, ref_at.y - 0.05 * unit, 0.10)
	var high := Vector3(lerpf(st.ref.px, r.px, 0.50), ref_at.y + 1.92 * unit, -0.45)
	var a := low.lerp(out, lift)
	return a.lerp(out.lerp(high, lift), lift)
