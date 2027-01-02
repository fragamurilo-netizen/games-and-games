extends RefCounted
## Quem está solto e em pé na luta: a base (`stand_3d.gd`) manda no corpo, e o soco, o chute e a pancada entram por cima dela e
## devolvem o corpo a ela. Quando quem manda é outro (golpe desenhado, clinch, queda, chão), a troca passa pela emenda
## (`seam_3d.gd`), para nenhum corpo pular de uma pose para outra.
const Stand := preload("res://scripts/ui/fight2d/stand_3d.gd")
const Cues := preload("res://scripts/ui/fight2d/stand_cues_3d.gd")
const Seam := preload("res://scripts/ui/fight2d/seam_3d.gd")
const Flow := preload("res://scripts/ui/fight2d/strike_flow_3d.gd")
const Punches := preload("res://scripts/ui/fight2d/punch_flow_3d.gd")
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")

## Até onde o corpo pode ficar longe do lugar em que a luta conta com ele, em U do corpo, e a pressa com que ela acerta a conta.
const LEASH := 0.42
const SETTLE := 5.0

var stand := Stand.new()
var seam := Seam.new()
var _asks: Array[Stand.Scene] = [Stand.Scene.new(), Stand.Scene.new()]
## A pose de cada um antes da pancada (que é só diferença): [pontos, pontos de antes, bacia, peito, quadro, a base mandava?].
var _was: Array = [[], []]
## Quem mandou no corpo no último quadro e os ossos de cada um.
var _by := ["", ""]
var _bones: Array = [null, null]
## A base mandou no corpo neste quadro?
var own := [false, false]


func clear() -> void:
	stand.clear()
	seam.clear()
	_was = [[], []]
	_by = ["", ""]


func tick(now: float, dt: float) -> void:
	stand.tick(now, dt)


func follow_mat(from: Vector2, to: Vector2) -> void:
	stand.follow_mat(from, to)
	seam.follow_mat(from, to)
	var spin := angle_difference(to.x, from.x)
	for i in 2:
		if (_was[i] as Array).size() != 6:
			continue
		for n in 2:
			var list: PackedVector3Array = _was[i][n]
			for k in list.size():
				list[k] = FightStage2D.on_mat(list[k], from, to)
			_was[i][n] = list
			_was[i][2 + n] = (_was[i][2 + n] as Vector3).rotated(Vector3.UP, spin)


## O atleta `i` está solto, em pé, e o que ele faz agora tem corpo próprio aqui?
static func loose(i: int, brain: FightStage2D, r: Rig2D) -> bool:
	if r.boxing or r.ko or brain._ended or AppSettings.reduce_motion or String(brain.st.get("pos", "solto")) != "solto":
		return false
	var act: Dictionary = brain._act
	var type := String(act.get("type", ""))
	if type not in Cues.FREE:
		return false
	if type == "golpe" and int(act.get("side", -1)) == i:
		return covered(brain.motion_cue())
	return true


## O golpe tem corpo inteiro gravado? Joelhada, cotovelada, giro e as técnicas de um atleta só ainda são as do desenho.
static func covered(cue: Dictionary) -> bool:
	var k := String(cue.get("k", ""))
	if String(cue.get("tecnica", "")) == "chute_brasileiro":
		return false
	return Flow.family(k) != "" or Punches.family(cue) != ""


## Os ossos do atleta, sempre os mesmos: medidos na pose da transmissão em pé e quase parados no tempo. Ela estica e encolhe o
## tronco até dez centímetros.
func bones(i: int, r: Rig2D, f: Dictionary, goal: PackedVector3Array, u: float) -> Flow.Build:
	var m := Flow.build_of(r, f.body, goal, u)
	var was: Flow.Build = _bones[i]
	if was != null and is_equal_approx(was.leg, m.leg) and absf(was.u - u) < 0.0001:
		var k := 0.01 if goal[LooseBody.HIP].y > 0.72 * m.leg else 0.0
		m.trunk = lerpf(was.trunk, m.trunk, k)
		m.stalk = lerpf(was.stalk, m.stalk, k)
		m.half = lerpf(was.half, m.half, k)
	_bones[i] = m
	return m


## O corpo do atleta `i` neste quadro, com a base no comando. `view` é a câmera 3D, dona das camadas de soco, chute e pancada.
func drive(view: FightView3D, i: int, r: Rig2D, f: Dictionary, goal: PackedVector3Array, line: Array, u: float) -> Dictionary:
	var brain := view.brain
	var fist := view._fist
	var blow := view._blow
	var reel := view._reel
	var foe: Dictionary = view._figs[1 - i]
	var seen: Array = f.get("spots", [])
	var fresh := seen.size() == 3 and int(seen[2]) == view._tick - 1
	var now: PackedVector3Array = seen[0] if fresh else PackedVector3Array()
	var prior: PackedVector3Array = seen[1] if fresh else PackedVector3Array()
	var ups: Array = f.get("ups", []) if fresh else []
	var air := float(line[4])
	var s := _asks[i]
	if s.who != r:
		s.who = r
		s.manner = Cues.manner(r)
	s.build = bones(i, r, f, goal, u)
	Cues.read(s, i, brain, r, f, foe, u)
	var last: Array = _was[i]
	var kept := last.size() == 6 and int(last[4]) == view._tick - 1
	if kept and stand.live(i):
		if not bool(last[5]):
			# O soco ou o chute ainda manda: a base acompanha, para estar pronta no quadro em que ele acabar.
			stand.adopt(i, s, last[0], last[1], last[2], last[3], stand.step)
	elif fresh and ups.size() == 2:
		stand.adopt(i, s, now, prior, ups[0], ups[1], stand.step)
	else:
		stand.drop(i)
	var live := stand.drive(i, s, stand.step)
	var rest := stand.rest(i, s)
	blow.figs = view._figs
	fist.solo[i] = true
	blow.solo[i] = true
	blow.homes[i] = rest.at
	# O soco sai da pose que está na tela; o chute, a checagem e a defesa saem do soco que ainda volta.
	var hand := fist.over(i, brain, r, f, rest.at, now, prior, u, [rest.pel, rest.che, air], ups, foe, view._dt)
	if fist.began(i):
		# A pose de onde ele sai já tem o chute que voltava e o balanço da pancada que levou.
		blow.drop(i)
		reel.drop(i)
	brain.stand_at(i, fist.owed(i))
	var base: PackedVector3Array = hand.points if not hand.is_empty() else live.at
	var rise: Array = [hand.spine[0], hand.spine[1], air] if not hand.is_empty() else [live.pel, live.che, air]
	var kick := blow.over(i, brain, r, f.body, base, now, u, rise, foe, view._dt)
	var out := {}
	var mine := true
	if not kick.is_empty():
		fist.drop(i)
		out = kick
		mine = blow.light(i)
	elif not hand.is_empty():
		out = hand
		mine = false
	else:
		out = {"points": live.at, "roll": 0.0, "gaze": live.gaze, "spine": [live.pel, live.che], "palms": Vector3(live.palms.x, live.palms.y, 1.0),
			"w": 1.0, "air": air}
		if live.turn != Vector3.ZERO:
			out.turn = live.turn
			out.stem = live.at[LooseBody.HEAD] - live.at[LooseBody.NECK]
	own[i] = mine
	var points: PackedVector3Array = live.at if mine else out.points
	var spine: Array = [live.pel, live.che] if mine else out.spine
	_was[i] = [points.duplicate(), last[0] if kept else points.duplicate(), spine[0], spine[1], view._tick, mine]
	reel.brace(i, exp(-view._dt * 36.0 * maxf(fist.grip(i), blow.grip(i))))
	out = reel.over(i, brain, r, f, foe, out, live.at, [live.pel, live.che, air], u, blow)
	if mine:
		stand.absorb(i, reel.shed(i), u)
		_settle(brain, i, r, s, u)
	return out


## O corpo anda nos próprios pés e a luta pensa em linha reta: quando um fica longe do outro, é ela que acerta a conta.
func _settle(brain: FightStage2D, i: int, r: Rig2D, s: Stand.Scene, u: float) -> void:
	var gap := stand.seat(i).x - s.root.x
	var over := absf(gap) - LEASH * u
	if over > 0.0:
		brain.stand_at(i, signf(gap) * over * (1.0 - exp(-stand.step * SETTLE)))


## Os pés que estão na tela passam para a passada antiga: é deles que o clinch, a queda e a caminhada do canto partem.
func hand_feet(view: FightView3D, i: int, r: Rig2D, f: Dictionary, p: PackedVector3Array, u: float) -> void:
	var j: Dictionary = f.joints
	var toes := {}
	for s in 2:
		toes["nl" if r.dir * (1.0 if s == 0 else -1.0) > 0.0 else "fl"] = p[LooseBody.TO + s]
	view._capture.stand_at(i, toes[r.rear() + "l"], toes[r.lead() + "l"], u)
	for ld: String in toes:
		var toe: Vector3 = toes[ld]
		if toe.y < 0.05 * u:
			var flat := (j[ld + "_toe"] as Vector2).x - (j[ld + "_an"] as Vector2).x
			r.tread[ld] = Vector2(toe.x - flat, toe.z - float(r.pose.get("zz", 0.0)) - (0.12 if ld == "nl" else -0.12) * u)


## A emenda. `by` é quem manda no corpo agora; `out` é o que ele quer (vazio: a pose da transmissão, `goal`).
## Quem se emenda sozinho (a base e o corpo solto da queda) entra direto.
func join(view: FightView3D, i: int, r: Rig2D, f: Dictionary, out: Dictionary, goal: PackedVector3Array, line: Array, u: float, by: String) -> Dictionary:
	var was: String = _by[i]
	_by[i] = by
	if by in ["base", "solto"]:
		seam.drop(i)
		return out
	var to: PackedVector3Array = out.points if out.has("points") else goal
	var spine: Array = out.spine if out.has("spine") else [line[2], line[3]]
	var seen: Array = f.get("spots", [])
	var fresh := seen.size() == 3 and int(seen[2]) == view._tick - 1 and (f.get("ups", []) as Array).size() == 2
	if fresh and was != by and was != "":
		seam.start(i, seen[0], seen[1], f.ups, to, spine, u, maxf(view._dt, 0.004), SPAN.get(by, 0.30))
	elif not fresh:
		seam.drop(i)
	if not seam.busy(i):
		return out
	var got := seam.over(i, to, spine, bones(i, r, f, goal, u), view._dt)
	if got.is_empty():
		return out
	var w := float(got.w)
	var done := out.duplicate()
	done.points = got.points
	done.spine = got.spine
	if not out.has("points"):
		done.roll = 0.0
		done.gaze = Vector3.ZERO
		done.palms = Vector3(0.15, 0.15, w)
		done.air = float(line[4])
		done.w = w
	return done


## Quantos segundos cada dono do corpo leva para assumir.
const SPAN := {"desenho": 0.24, "canto": 0.30, "clinch": 0.30, "chao": 0.34, "levanta": 0.34, "queda": 0.20, "fim": 0.40}
