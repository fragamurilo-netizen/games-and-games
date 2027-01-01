extends "res://scripts/ui/fight2d/tv_scene_3d.gd"
## O fim da luta como a TV mostra (4.63): o X do árbitro em plano aberto, o corte para quem venceu correndo, o grito de
## frente, o técnico que entra e o ergue nos braços, o segundo que chega no abraço, quem caiu com o médico e o atleta
## montado na grade com a torcida atrás. Só vale ao vivo: a reprise continua com a pose da luta.

## Como cada um comemora: [tomada, de, até]. Com "corte" a câmera troca e ele já aparece na pose nova; o número depois é
## quantos segundos ele festeja sozinho até o técnico chegar.
const FESTAS := {
	"asas": [["festa_asas", 0.0, 2.05], ["festa_bracos", 4.55, 9.1, "corte", 2.0]],
	"freia": [["festa_freia", 0.0, 2.1], ["festa_ri", 3.3, 8.7, "corte", 1.8]],
	"corre": [["festa_corre", 0.0, 3.5], ["festa_bracos", 0.25, 4.7, "corte", 2.0]],
	"pula": [["festa_pula", 0.0, 4.25], ["festa_plateia", 5.3, 8.3, "corte", 2.2]],
	"salta": [["festa_salta", 0.0, 3.3], ["festa_danca", 0.9, 5.0, "corte", 2.6]],
	"mortal": [["festa_mortal", 0.15, 2.45], ["festa_bracos", 4.8, 9.1, "corte", 2.1]],
	"estrela": [["festa_estrela", 0.0, 2.85], ["festa_plateia", 0.0, 5.2, "corte", 2.5]],
	"lateral": [["festa_lateral", 0.0, 1.55], ["festa_bracos", 4.8, 9.1, "corte", 2.1]],
	"marra": [["festa_marra", 0.0, 4.2], ["festa_bracos", 1.6, 4.7, "corte", 2.4]],
	"muque": [["festa_freia", 0.0, 1.9], ["festa_bracos", 4.55, 9.1, "corte", 2.5]],
	"ri": [["festa_asas", 0.5, 2.05], ["festa_ri", 6.95, 9.1, "corte", 1.5]],
	"chora": [["festa_curva", 0.3, 2.1], ["festa_chora", 1.4, 8.4, "corte", 2.8]],
	"torcida": [["festa_freia", 0.0, 1.9], ["festa_plateia", 0.0, 8.3, "corte", 2.6]],
	"danca": [["festa_freia", 0.0, 1.9], ["festa_danca", 0.9, 7.2, "corte", 2.6]],
	"ginga": [["festa_ginga", 0.1, 4.2], ["festa_bracos", 4.8, 9.1, "corte", 2.1]],
}
const POR_JEITO := {
	"guerra": ["asas", "freia", "corre", "salta"],
	"show": ["asas", "pula", "salta", "torcida", "danca", "muque", "ginga", "freia"],
	"humilde": ["chora", "ri", "corre"],
	"frio": ["marra"],
	"": ["asas", "corre", "freia", "ri", "pula", "torcida"],
}
## A comemoração que o atleta tem escolhida na ficha (`RosterLook.VICTORIES`). 1 é subir na grade: fecha a sequência.
const POR_PEDIDO := {2: "chora", 3: "corre", 4: "asas", 5: "freia", 6: "muque", 7: "torcida", 8: "mortal", 9: "pula", 10: "ri"}
## Lá em cima da grade: a tomada do tronco conforme o jeito.
const NO_ALTO := {"guerra": ["festa_ri", 3.4], "show": ["festa_plateia", 0.2], "humilde": ["festa_bracos", 0.3], "": ["festa_bracos", 4.7]}

## Segundos depois da separação em que a festa assume o corpo de quem venceu.
const START := 0.40
const CATCH := 0.34
## Quanto o plano aberto segura o X do árbitro antes do corte.
const WIDE := 0.85
## O técnico chega correndo e ergue o atleta nos braços.
const RUN_IN := 2.08
const LIFT_S := 0.55
const HOLD := 2.05
const HUG_S := 3.9
const AID_S := 2.5
## Acima deste peso, em kg, ninguém sai do chão nem sobe na grade.
const HEAVY := 99.0

var _hero := -1
var _takes: Array[Take] = []
var _coach: Array[Take] = []
var _second: Array[Take] = []
var _team := {}
## Os planos da sequência: [instante, nome].
var _shots: Array = []
var _last := -1
var _from := 0.0
var _told := 0
var _side := 1.0
var _perch := {}
var _chase := 0.0
var _name := ""

## Rostos da festa: [olho fechado, boca aberta, dente, testa, olho apertado, sorriso].
const ROAR := [0.25, 0.95, 0.15, 0.55, 0.45, 0.25]
const LAUGH := [0.30, 0.55, 0.0, 0.0, 0.35, 0.95]
const MOVED := [0.96, 0.10, 0.0, 0.30, 0.55, 0.45]
const COLD := [0.10, 0.0, 0.30, 0.45, 0.35, 0.0]


## Depois do resultado lido: a festa de quem ganhou nos cartões, ou a que o jogador pediu para rever.
var late := false
## Instante em que a comemoração propriamente dita começa.
var _deed := 0.0


func begin(hero: int, after := false) -> void:
	_hero = hero
	late = after
	_from = 0.0 if late else v.brain._celebration_time()
	_last = -1
	_told = 0
	_plan()


func shot() -> String:
	return _shots[_shot_index()][1] if not _shots.is_empty() else ""


func _shot_index() -> int:
	var n := 0
	for i in _shots.size():
		if clock >= float(_shots[i][0]):
			n = i
	return n


# --- Montagem -------------------------------------------------------------------------------

## A comemoração da noite: a escolhida na ficha, ou uma do jeito do atleta, sempre a mesma para a mesma luta.
func _pick(f: Fighter, r: Rig2D) -> String:
	var st := v.brain
	var asked := st._asked_victory if st._asked_victory > 0 else int(f.look.get("victory", 0))
	if POR_PEDIDO.has(asked):
		return POR_PEDIDO[asked]
	var options: Array = POR_JEITO.get(String(r.manner.get("cele", "")), POR_JEITO[""])
	return options[posmod(_night(f), options.size())]


func _night(f: Fighter) -> int:
	var st := v.brain
	return hash([f.face_seed, f.last, st._method, st.result_info.get("round", st._round_now), st._act_n, st._ann_belt])


## Emenda as tomadas a partir de `at` e do rumo `yaw`. No corte ele aparece virado para o meio do octógono.
func _chain(r: Rig2D, list: Array, at: Vector3, yaw: float, flip: bool, around: PackedVector4Array) -> Array[Take]:
	var out: Array[Take] = []
	var t := 0.0
	for e: Array in list:
		var k := Take.new(e[0], t, float(e[1]), float(e[2]))
		k.flip = flip
		if k.frame(t).size() != Tape.COUNT:
			return []
		var hard := e.size() > 3
		if hard:
			at = clearing(at, around)
			yaw = Actor.yaw_of(-at) + (0.30 if flip else -0.30)
			k.fade = 0.0
		lay(k, r, at, yaw, hard)
		at = foot(k, r, t + k.span)
		yaw = Actor.yaw_of(k.where.basis * k.frame(t + k.span)[Capture.CHEST_F])
		t += k.span
		out.append(k)
	return out


func _plan() -> void:
	var st := v.brain
	var fig: Dictionary = v._figs[_hero]
	var r: Rig2D = fig.rig
	var f: Fighter = st._fgt[_hero]
	var now := Steady.points(fig)
	var at := now[P.HIP] * FLAT
	var facing := Actor.yaw_of(P.chest_of(now).x)
	var name := _pick(f, r)
	_name = name
	var list: Array = FESTAS[name].duplicate(true)
	var opening := Take.new(list[0][0], 0.0, float(list[0][1]), float(list[0][2]))
	if steps(r, opening)[-1].length() < 4.0:
		# Festa no lugar: o plano aberto não espera por ela, a câmera já corta para o rosto.
		list[0][2] = minf(float(list[0][2]), float(list[0][1]) + 1.6)
	var around := bodies(_hero)
	if late:
		# O corte o encontra perto da grade, virado para o meio: quem perdeu e o árbitro ficaram atrás da câmera.
		list = [list[-1]]
	var best := INF
	var turn := facing
	var flip := false
	for side: bool in [false, true]:
		var k := Take.new(list[0][0], 0.0, float(list[0][1]), float(list[0][2]))
		k.flip = side
		var path := steps(r, k)
		for i in 32:
			var yaw := TAU * i / 32.0
			var rot := Basis(Vector3.UP, -yaw)
			var end := at + rot * path[-1]
			# Meia-volta para sair correndo custa um instante: prefere seguir para onde já olha.
			var cost := trouble(path, rot, at, around) + absf(angle_difference(yaw, facing)) * 0.35
			cost += absf(Vector2(end.x, end.z).length() - 9.0) * 0.12
			if cost < best:
				best = cost
				turn = yaw
				flip = side
	_takes = _chain(r, list, at, turn, flip, around)
	_deed = _takes[-1].at if not _takes.is_empty() else 0.0
	_side = -1.0 if flip else 1.0
	_team = {}
	_coach = []
	_second = []
	_perch = {}
	_shots = [[0.0, "aberta"]]
	if _takes.is_empty():
		return
	var face := _takes[-1].at
	if late:
		_shots.clear()
	# Na finalização ele ainda se levantou: o X já passou e o corte vem logo.
	var ran := steps(r, _takes[0])
	if not late and ran[-1].length() > 4.0:
		_shots.append([minf(WIDE if st._method != "FIN" else 0.3, face - 0.9), "corrida"])
		_chase = _angle(Actor.yaw_of(_takes[0].where.basis * way(_takes[0])), [0.5 * _side, -0.5 * _side, 0.95 * _side, -0.95 * _side, 0.0], foot(_takes[0], r, face * 0.6), 17.0, around)
	_shots.append([face, "frente"])
	_plan_team(r, around, float(list[-1][4]))
	var t := _takes[-1].at + _takes[-1].span
	if not _team.is_empty():
		t = float(_team.meet) + HUG_S
		_shots.append([float(_team.meet) - 0.42, "abraco"])
	if st.aid.on and not late:
		_shots.append([t, "socorro"])
		t += AID_S
	_shots.append([t, "turma" if st.ring or not _springy() or late and st._asked_victory != 1 else "grade"])
	_perch = _plan_perch(r, name) if _shots[-1][1] == "grade" else _plan_group(r)


## Leve e solto: sai do chão no colo do técnico e sobe na grade. Peso pesado e quem é de gelo ficam com os pés na lona.
func _springy() -> bool:
	return v.brain._fgt[_hero].natural_kg < HEAVY and String((v._figs[_hero].rig as Rig2D).manner.get("cele", "")) != "frio"


## O ângulo mais perto do primeiro da lista em que ninguém tapa a pessoa.
func _angle(base: float, offsets: Array, spot: Vector3, far: float, around: PackedVector4Array) -> float:
	var best := INF
	var out := base
	for i in offsets.size():
		var yaw: float = base + float(offsets[i])
		var at := spot + eye(yaw, 0.0) * far
		var cost := hidden(spot, yaw, far, around) * 2.0 + 0.15 * i + maxf(0.0, Vector2(at.x, at.z).length() - v._bowl.apothem) * 0.06
		if cost < best:
			best = cost
			out = yaw
	return out


## O técnico entra correndo de frente para quem venceu; o segundo vem logo atrás, pelo lado de lá da câmera.
func _plan_team(r: Rig2D, around: PackedVector4Array, alone: float) -> void:
	var st := v.brain
	if _hero >= st.coaches.size():
		return
	var last: Take = _takes[-1]
	var c: Rig2D = st.coaches[_hero]
	var u := r.height_k
	var meet := last.at + alone
	var spot := foot(last, r, meet)
	var face := Actor.yaw_of(last.where.basis * last.frame(meet)[Capture.CHEST_F])
	# A câmera do abraço fica do lado em que não há ninguém na frente; o segundo entra pelo outro.
	var open := [0.0, 0.0]
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var eye_at := spot + eye(face + sd * 1.08, 0.0) * 11.0
		open[i] += hidden(spot, face + sd * 1.08, 11.0, around) + maxf(0.0, Vector2(eye_at.x, eye_at.z).length() - v._bowl.apothem) * 0.5 + (0.3 if sd != _side else 0.0)
	var cam := 1.0 if open[0] <= open[1] else -1.0
	var front := Actor.yaw_of(last.where.basis * mean_chest(last))
	# O técnico vem de lado, pelo canto do quadro: de frente ele cobriria o rosto de quem comemora.
	var k := Take.new("chega_correndo", meet - RUN_IN, 0.0, RUN_IN)
	var path := steps(c, k)
	var best := INF
	var run := face + PI
	for i in 11:
		var yaw := face + PI + deg_to_rad(-60.0 + 12.0 * i)
		var rot := Basis(Vector3.UP, -yaw)
		var start := spot - rot * path[-1]
		var cost := trouble(path, rot, start, around) + absf(float(i) - (1.0 if cam > 0.0 else 9.0)) * 0.2
		for n in 11:
			cost += maxf(0.0, 2.6 - _off_axis(start + rot * path[n], spot, front)) * 3.0
		if cost < best:
			best = cost
			run = yaw
	var ahead := Vector3(cos(face), 0, sin(face))
	var rot := Basis(Vector3.UP, -run)
	lay(k, c, spot + ahead * 1.35 * u - rot * path[-1], run)
	_coach = [k]
	# No colo do técnico, os dois braços no alto.
	var lifted := Take.new("festa_ri", meet + 0.05, 3.45, 3.45 + HOLD + 1.0)
	lifted.fade = 0.4
	_takes.append(lay(lifted, r, spot, face, true))
	_team = {"meet": meet, "spot": spot, "face": face, "rig": c, "cam": cam}
	var mate := aide(_hero)
	if mate == null:
		return
	var across := ahead.cross(Vector3.UP)
	# `yaw` cresce para +Z: o lado da câmera é `cam`, e o segundo fica atrás dos dois.
	var far_side := eye(face - cam * PI * 0.5, 0.0)
	_team["behind"] = far_side
	var goal := spot + ahead * 0.72 * u + far_side * 1.62 * u
	var j := Take.new("chega_trote", meet + 0.95 - 2.1, 0.0, 2.1)
	var come := steps(mate, j)
	best = INF
	run = Actor.yaw_of(-far_side)
	for i in 9:
		var yaw := Actor.yaw_of(-far_side) + deg_to_rad(-64.0 + 16.0 * i)
		var turned := Basis(Vector3.UP, -yaw)
		var start := goal - turned * come[-1]
		var cost := trouble(come, turned, start, around) + absf(i - 4) * 0.2
		for n in 11:
			cost += maxf(0.0, 2.6 - _off_axis(start + turned * come[n], spot, front)) * 3.0
		if cost < best:
			best = cost
			run = yaw
	var go := Basis(Vector3.UP, -run)
	lay(j, mate, goal - go * come[-1], run)
	var rest := Take.new("fala_solta", j.at + j.span, 1.0, 9.0)
	rest.fade = 0.45
	lay(rest, mate, goal, Actor.yaw_of(-far_side), true)
	_second = [j, rest]
	_team["second"] = mate
	_team["across"] = across


## Distância de um ponto até a linha entre a câmera de frente e quem comemora.
static func _off_axis(at: Vector3, spot: Vector3, front: float) -> float:
	var ahead := eye(front, 0.0)
	return Geometry3D.get_closest_point_to_segment(at, spot + ahead * 2.0, spot + ahead * 16.0).distance_to(at)


## O segundo do córner: o auxiliar que veio na entrada, ou um de camisa igual quando não houve entrada.
func aide(side: int) -> Rig2D:
	var st := v.brain
	if st._wk != null and side < st._wk.cast.size():
		for g: Dictionary in (st._wk.cast[side] as Dictionary).get("crew", []):
			if g.get("role", "") == "aide":
				return g.rig
	return v._tv.extra(side)


## O painel da grade em que ele monta: longe de quem caiu, fora do portão.
func _plan_perch(r: Rig2D, name: String) -> Dictionary:
	var st := v.brain
	var sides := 24 if st._circle else st.cage_sides
	var step := TAU / sides
	var down := Steady.points(v._figs[1 - _hero])
	var here := foot(_takes[-1], r, _takes[-1].at + 2.0)
	var best := -INF
	var a := 0.0
	for k in sides:
		var turn := k * step
		var at := Vector3(sin(turn), 0, cos(turn)) * v._bowl.apothem
		var score := at.distance_to(down[P.HIP] * FLAT) * 0.6 - at.distance_to(here) * 0.5
		if absf(at.z) < v._bowl.apothem * 0.35:
			score -= 30.0
		if score > best:
			best = score
			a = turn
	var out := Vector3(sin(a), 0, cos(a))
	var along := Vector3(cos(a), 0, -sin(a)) * _side
	var style := String(r.manner.get("cele", ""))
	var clip: Array = NO_ALTO.get(style, NO_ALTO[""])
	if FESTAS[name][-1][0] == clip[0]:
		clip = NO_ALTO[""] if clip[0] != "festa_bracos" else NO_ALTO.show
	var k := Take.new(clip[0], float(_shots[-1][0]), float(clip[1]), Tape.length(clip[0]))
	k.flip = _side < 0.0
	var u := r.height_k
	var seat := out * v._bowl.apothem + Vector3.UP * (v.FENCE_H + 0.52 + 0.44 * u)
	lay(k, r, seat, Actor.yaw_of(along * 0.55 - out), true)
	return {"kind": "grade", "take": k, "seat": seat, "out": out, "along": along}


## Os três abraçados de frente para a câmera.
func _plan_group(r: Rig2D) -> Dictionary:
	var here := foot(_takes[-1], r, _takes[-1].at + 2.0)
	var spot := here * minf(1.0, 8.5 / maxf(0.1, here.length()))
	var down := Steady.points(v._figs[1 - _hero])[P.HIP] * FLAT
	var away := spot - down
	if away.length() < 6.0:
		spot = (down + away.normalized() * 6.0).limit_length(v._bowl.apothem - 4.0)
	var k := Take.new("fala_calma", float(_shots[-1][0]), 0.0, 9.5)
	lay(k, r, spot, Actor.yaw_of(-spot), true)
	return {"kind": "turma", "take": k, "spot": spot, "yaw": Actor.yaw_of(-spot)}


# --- Corpos ---------------------------------------------------------------------------------

func play() -> void:
	clock = v.brain._ann - FightStage2D.GESTURE_AT if late else v.brain._celebration_time() - _from
	if _takes.is_empty():
		return
	match shot():
		"grade":
			_play_perch()
		"turma":
			_play_group()
		_:
			_play_run()
	_tell(clock)


func _play_run() -> void:
	var fig: Dictionary = v._figs[_hero]
	var r: Rig2D = fig.rig
	var t := clock
	var raw := Steady.points(fig)
	var look := pose(r, fig.body, _takes, t)
	if t < CATCH and not late and raw.size() == P.COUNT:
		var head := P.chest_of(raw)
		look = mix(Look.new(raw, head.x, head.y), look, smoothstep(0.0, CATCH, t))
	var open := 0.62 if _takes[index(_takes, t)].clip in ["festa_plateia", "festa_danca", "festa_chora"] else 0.22
	look.palms = Vector2(open, open)
	look.mood = _mood(r, t)
	if _name == "muque" and t > _deed:
		flex(look, r, smoothstep(0.12, 0.55, t - _deed) * (1.0 - smoothstep(float(_team.get("meet", 99.0)) - 0.45, float(_team.get("meet", 99.0)) - 0.05, t)), t)
	if not _team.is_empty() and t > float(_team.meet) - RUN_IN:
		_play_team(look, r, fig.body, t)
	wear(fig, look)


## O grito de quem acabou de vencer: vem em ondas, com o fôlego no meio. O frio não abre a boca.
func _mood(r: Rig2D, t: float) -> PackedFloat32Array:
	var style := String(r.manner.get("cele", ""))
	if style == "frio":
		return PackedFloat32Array(COLD)
	var wave := smoothstep(-0.25, 0.55, sin(t * 2.35 + 0.6))
	var out := PackedFloat32Array(LAUGH if style == "humilde" else ROAR)
	if _name == "chora" and t > _deed:
		out = PackedFloat32Array(MOVED)
	out[1] *= lerpf(0.30, 1.0, wave)
	out[0] += 0.5 * wave * float(style != "humilde")
	return out


## O técnico corre, abraça pelo quadril, levanta, põe no chão e os dois ficam no abraço. O segundo chega e bate nas costas.
func _play_team(hero: Look, r: Rig2D, body: Human3D, t: float) -> void:
	var c: Rig2D = _team.rig
	var guest := v._guest(c, -2.0)
	var u := c.height_k
	var q := pose(c, guest.body, _coach, minf(t, float(_team.meet)))
	var since := t - float(_team.meet)
	var light := _springy()
	var ahead := Vector3(cos(_team.face), 0, sin(_team.face))
	var grip := smoothstep(-0.22, 0.16, since)
	var up := smoothstep(0.20, 0.20 + LIFT_S, since) * (1.0 - smoothstep(HOLD, HOLD + 0.42, since)) if light else 0.0
	var close := smoothstep(HOLD + 0.10, HOLD + 0.62, since) if light else smoothstep(0.02, 0.46, since)
	var side := ahead.cross(Vector3.UP)
	var cam: float = _team.cam
	var over := 1 if cam > 0.0 else 0
	if grip > 0.0:
		var p := hero.p
		# Quem é erguido: o quadril sobe até o peito do técnico e as pernas dobram para trás.
		var bounce := 0.10 * sin(maxf(0.0, since - 0.8) * 8.2) * smoothstep(0.8, 1.2, since)
		var lift := (1.72 + bounce) * up * u
		if close > 0.0:
			# No chão, ele fecha o abraço: fica de frente e a cabeça passa ao lado da do técnico, do lado da câmera.
			var base := upright(r, body, p[P.HIP] * FLAT + Vector3.UP * p[P.HIP].y, Basis(ahead, Vector3.UP, side))
			lean(base, side, -0.10)
			hero.p = Actor.blend(p, base, close)
			p = hero.p
			hero.eyes = turn(hero.eyes, (ahead + side * 0.30 * cam - Vector3.UP * 0.14).normalized(), close * 0.9)
			hero.crown = turn(hero.crown, Vector3.UP, close)
			if close > 0.5:
				hero.mood = PackedFloat32Array(MOVED)
		if up > 0.0:
			move(p, Vector3.UP * lift)
			for s in 2:
				var z := p[P.HP + s] - p[P.HIP]
				var hang := p[P.HIP] + z * 1.15 - Vector3.UP * (2.55 + 0.25 * s) * r.height_k - ahead * (1.15 + 0.35 * s) * r.height_k
				Actor.step(p, r, s, p[P.AN + s].lerp(hang, smoothstep(0.05, 0.75, up)), ahead + Vector3.UP * 0.2)
				p[P.TO + s] = p[P.AN + s] + (Vector3.DOWN * 0.72 - ahead * 0.5).lerp(p[P.TO + s] - p[P.AN + s], 1.0 - up).normalized() * 0.55 * r.height_k
		# Quem ergue: agacha para pegar impulso, peito colado na barriga do outro, braços por trás das coxas.
		var hip := p[P.HIP]
		var dip := sin(PI * smoothstep(-0.10, 0.62, since)) + 0.7 * sin(PI * smoothstep(HOLD, HOLD + 0.5, since)) if light else 0.0
		var apart := lerpf(0.98 + 0.10 * up, 1.30, close)
		var stand := Vector3(hip.x, 0, hip.z) + ahead * apart * u + Vector3.UP * (Gait.legs(c, u) * (0.97 - 0.20 * dip) + 0.12 * u)
		var chest := Basis(-ahead, Vector3.UP, -side)
		var tip := Basis(chest.z, -(0.20 * (1.0 - up) - 0.12 * up) * grip * (1.0 - close) - 0.10 * close)
		var held := upright(c, guest.body, stand, tip * chest)
		var low := held.duplicate()
		for s in 2:
			var z := 1.0 if s == 0 else -1.0
			var goal := hip - ahead * 0.46 * r.height_k - Vector3.UP * lerpf(-0.30, 0.42, up) * u - chest.z * z * 0.10 * u
			Actor.reach(low, c, s, goal, chest.z * z - Vector3.UP * 0.7)
		if close > 0.0:
			var pat := maxf(0.0, sin(since * 11.0)) * smoothstep(HOLD + 0.7, HOLD + 1.0, since)
			embrace(held, c, p, r, 1.0, over, pat)
			low = Actor.blend(low, held, close)
			embrace(p, r, low, c, close, over)
		# No alto, a cabeça do técnico encosta na barriga; no abraço, passa ao lado da do atleta.
		var nape := low[P.NECK]
		low[P.HEAD] = nape + (Vector3.UP * 0.80 + ahead * 0.18 * (1.0 - close) + chest.z * lerpf(0.34, 0.30, close) * cam).normalized() * 0.85 * u
		if close > 0.0:
			p[P.HEAD] = p[P.HEAD].lerp(p[P.NECK] + (Vector3.UP * 0.85 + side * 0.34 * cam).normalized() * p[P.HEAD].distance_to(p[P.NECK]), close)
		var rest := Look.new(low, (chest.z * cam + ahead * 0.35).normalized().slerp((-ahead - side * 0.30 * cam - Vector3.UP * 0.1).normalized(), close), (low[P.HEAD] - nape).normalized(), Vector2(0.55, 0.55))
		q = mix(q, rest, grip)
	c.talk = 0.9 * absf(sin(t * 7.0))
	q.palms = Vector2(0.55, 0.55)
	q.mood = PackedFloat32Array(LAUGH if close < 0.5 else MOVED)
	q.mood[1] *= 0.5 + 0.5 * absf(sin(t * 5.3))
	wear(guest, q)
	if _second.is_empty() or t < _second[0].at:
		return
	var mate: Rig2D = _team.second
	var other := v._guest(mate, -3.0)
	var z := pose(mate, other.body, _second, t)
	var touch := smoothstep(_second[1].at - 0.25, _second[1].at + 0.25, t)
	if touch > 0.0:
		var clap := absf(sin(t * 8.6))
		for s in 2:
			var on: PackedVector3Array = hero.p if (z.p[P.SH + s] - z.p[P.NECK]).dot(hero.p[P.NECK] - q.p[P.NECK]) > 0.0 else q.p
			var back := z.p[P.NECK] - on[P.NECK]
			var mark := on[P.NECK].lerp(on[P.HIP], 0.28) + back.slide(Vector3.UP).normalized() * (0.72 + 0.28 * clap * float(s)) * u
			Actor.reach(z.p, mate, s, z.p[P.WR + s].lerp(mark, touch), Vector3.DOWN * 0.8 + (z.p[P.SH + s] - z.p[P.NECK]))
	z.palms = Vector2(0.8, 0.8)
	z.mood = PackedFloat32Array(LAUGH)
	z.mood[1] *= absf(sin(t * 4.7 + 1.0))
	wear(other, z)


## Montado no alto da grade, uma perna de cada lado, os pés presos na tela. O tronco é o de quem comemora de pé.
func _play_perch() -> void:
	var fig: Dictionary = v._figs[_hero]
	var r: Rig2D = fig.rig
	var u := r.height_k
	var k: Take = _perch.take
	var list: Array[Take] = [k]
	var look := pose(r, fig.body, list, clock)
	var p := look.p
	var seat: Vector3 = _perch.seat
	var along: Vector3 = _perch.along
	var across := along.cross(Vector3.UP)
	var loose := (p[P.HIP] - seat) * FLAT
	move(p, seat + loose * 0.25 - p[P.HIP])
	lean(p, across, 0.06)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		p[P.HP + s] = p[P.HIP] + across * (fig.body as Human3D).hw * z
		var knee := along * 0.72 + across * z * 0.95 - Vector3.UP * 1.30
		var ankle := p[P.HP + s] + (along * (0.42 - 0.10 * z) + across * z * 0.12 - Vector3.UP * 2.95) * u
		Actor.step(p, r, s, ankle, knee)
		p[P.TO + s] = p[P.AN + s] + (along * 0.82 - across * z * 0.34 - Vector3.UP * 0.34).normalized() * 0.55 * u
	look.palms = Vector2(0.3, 0.3) if k.clip != "festa_plateia" else Vector2(0.6, 0.6)
	look.mood = _mood(r, clock)
	wear(fig, look)


## Os três lado a lado, os braços do atleta nos ombros dos dois, os de fora no alto.
func _play_group() -> void:
	var fig: Dictionary = v._figs[_hero]
	var r: Rig2D = fig.rig
	var u := r.height_k
	var list: Array[Take] = [_perch.take]
	var look := pose(r, fig.body, list, clock)
	var ahead := Vector3(cos(_perch.yaw), 0, sin(_perch.yaw))
	var right := ahead.cross(Vector3.UP)
	var t := clock - float(_shots[-1][0])
	var hop := absf(sin(t * 4.6)) * 0.10 * u
	var mates := [v.brain.coaches[_hero] if _hero < v.brain.coaches.size() else null, aide(_hero)]
	for s in 2:
		var m: Rig2D = mates[s]
		if m == null:
			continue
		var z := 1.0 if s == 0 else -1.0
		var g := v._guest(m, -3.0)
		var take := Take.new("fala_solta" if s == 0 else "fala_outro", 0.0, 0.0, 9.5)
		take.flip = s == 1
		lay(take, m, _perch.spot + right * z * 1.52 * u - ahead * 0.12 * u, float(_perch.yaw) - z * 0.16, true)
		var who: Array[Take] = [take]
		var b := pose(m, g.body, who, t + 1.3 * s)
		# O braço de dentro dá a volta nas costas dele; o de fora comemora.
		var inner := 1 - s
		Actor.reach(b.p, m, inner, look.p[P.NECK] - Vector3.UP * 0.95 * u - ahead * 0.72 * u + right * z * 0.25 * u, -ahead - Vector3.UP)
		var pump := 0.5 + 0.5 * sin(t * 7.4 + s * 1.7)
		Actor.reach(b.p, m, s, b.p[P.SH + s] + (Vector3.UP * (1.25 + 0.75 * pump) + right * z * 0.55 + ahead * 0.55) * m.height_k, right * z + ahead * 0.3)
		b.palms = Vector2(0.1, 0.5) if s == 0 else Vector2(0.5, 0.1)
		b.eyes = turn(b.eyes, (ahead - right * z * 0.25).normalized(), 0.5)
		b.mood = PackedFloat32Array(LAUGH)
		b.mood[1] *= absf(sin(t * 6.0 + s))
		move(b.p, Vector3.UP * hop * 0.6)
		for e in 2:
			Actor.step(b.p, m, e, b.p[P.AN + e] - Vector3.UP * hop * 0.6, ahead)
		wear(g, b)
		Actor.reach(look.p, r, s, b.p[P.NECK] + (right * z * 0.50 - Vector3.UP * 0.34 + ahead * 0.34) * m.height_k, Vector3.DOWN * 0.6 - ahead)
	look.palms = Vector2(0.7, 0.7)
	look.mood = PackedFloat32Array(LAUGH if String(r.manner.get("cele", "")) != "frio" else COLD)
	wear(fig, look)


## O médico ajoelhado na cabeça de quem caiu e o árbitro dois passos atrás, de pé. Depois dos convidados do palco.
func medics() -> void:
	var st := v.brain
	var hurt: Dictionary = v._figs[1 - _hero]
	var h := Steady.points(hurt)
	if h.size() != P.COUNT:
		return
	var u: float = hurt.rig.height_k
	var t := st._end_t
	if st.aid.on and st.aid.wake > 0.0 and st.aid.rise <= 0.0:
		h = _awake(hurt, h, smoothstep(0.0, 1.0, st.aid.wake), t)
	if st.aid.on and st.aid.kneel > 0.0 and v._cast.has(st.doctor):
		var doc: Rig2D = st.doctor
		var fig: Dictionary = v._cast[doc]
		var raw := Steady.points(fig)
		var axis := (h[P.HIP] - h[P.NECK]).slide(Vector3.UP).normalized()
		var head := h[P.HEAD]
		var at := Vector3(head.x, 0, head.z) - axis * lerpf(1.42, 1.25, st.aid.rise) * u + axis.cross(Vector3.UP) * 0.34 * u
		# Dobrado sobre a costela ou sentado: o médico fica ao lado, com a mão nas costas dele.
		var curled := h[P.NECK].y > 1.25 * u or h[P.HIP].y > 1.25 * u
		if curled:
			axis = -axis.cross(Vector3.UP) * (1.0 if float(v.brain.ref.px) > 0.0 else 1.0)
			at = h[P.NECK].lerp(h[P.HIP], 0.3) * FLAT - axis * 1.72 * u
		var look := knelt(doc, fig.body, at, Actor.yaw_of(axis), t, 0.16 if curled else lerpf(0.50, 0.12, st.aid.rise))
		var nod := 0.05 * sin(t * 2.3)
		for s in 2:
			if curled:
				if s == 0:
					Actor.reach(look.p, doc, s, h[P.NECK].lerp(h[P.HIP], 0.35) - axis * 0.45 * u + Vector3.UP * 0.5 * u, Vector3.UP * 0.4 + axis.cross(Vector3.UP))
				continue
			var z := 1.0 if s == 0 else -1.0
			var hold := head + axis.cross(Vector3.UP) * z * 0.52 * u + Vector3.UP * (0.10 + nod) * u - axis * 0.10 * u
			if st.aid.rise > 0.3 and s == 0:
				hold = h[P.NECK] - axis * 0.55 * u - Vector3.UP * 0.55 * u
			Actor.reach(look.p, doc, s, hold, axis.cross(Vector3.UP) * z * 0.9 + Vector3.UP * 0.25)
		watch(look, head + Vector3.UP * 0.2 * u)
		look.palms = Vector2(0.75, 0.75)
		if raw.size() == P.COUNT:
			var c := P.chest_of(raw)
			look = mix(Look.new(raw, c.x, c.y, Vector2(0.5, 0.5)), look, smoothstep(0.0, 1.0, st.aid.kneel))
		doc.talk = 0.6 * absf(sin(t * 5.0)) * smoothstep(0.7, 1.0, st.aid.kneel)
		wear(fig, look)
	if v._ref_fig.is_empty() or not v._ref_fig.root.visible or st._cross_t < st.CROSS_END - 0.2:
		return
	var own := smoothstep(st.CROSS_END - 0.2, st.CROSS_END + 0.5, st._cross_t)
	var ref: Rig2D = st.ref
	var body: Human3D = v._ref_fig.body
	var was := Steady.points(v._ref_fig)
	if was.size() != P.COUNT:
		return
	var here := Vector3(was[P.HIP].x, 0, was[P.HIP].z)
	var middle := h[P.NECK].lerp(h[P.HIP], 0.4) * FLAT
	var toward := (middle - here).normalized()
	var look: Look
	if st._method == "TKO" and st._ko_kind == 4:
		return
	if st.aid.on or st._method == "FIN":
		var k := Take.new("fala_calma", 0.0, 0.0, Tape.length("fala_calma"))
		k.rate = 0.8
		lay(k, ref, here, Actor.yaw_of(toward), true)
		var list: Array[Take] = [k]
		look = pose(ref, body, list, fmod(t, 9.0))
		watch(look, h[P.HEAD])
	else:
		look = knelt(ref, body, middle - toward * 1.85 * u, Actor.yaw_of(toward), t, 0.16)
		Actor.reach(look.p, ref, 0, h[P.SH].lerp(h[P.NECK], 0.5) + Vector3.UP * 0.35 * u, Vector3.UP * 0.3 + toward.cross(Vector3.UP))
		watch(look, h[P.HEAD])
	var c := P.chest_of(was)
	wear(v._ref_fig, mix(Look.new(was, c.x, c.y), look, own))


## Quem volta a si deitado: uma mão no peito, a outra na testa, e o rosto procurando a voz do médico.
func _awake(fig: Dictionary, h: PackedVector3Array, w: float, t: float) -> PackedVector3Array:
	var r: Rig2D = fig.rig
	var u := r.height_k
	var c := P.chest_of(h)
	# Só quando está de costas: de lado ou de bruços os braços ficam onde caíram.
	if c.x.y < 0.35:
		return h
	var p := h.duplicate()
	var far := 0 if c.z.y > 0.0 else 1
	var breath := 0.05 * sin(t * 2.6)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var goal: Vector3
		if s == far:
			goal = p[P.HIP].lerp(p[P.NECK], 0.42) + c.x * (0.66 + breath) * u + c.z * z * 0.10 * u
		else:
			goal = p[P.HEAD] + c.x * 0.60 * u + c.y * (0.16 + 0.08 * sin(t * 1.3)) * u + c.z * z * 0.12 * u
		Actor.reach(p, r, s, p[P.WR + s].lerp(goal, w), c.z * z + c.x * 0.35)
	var look := Look.new(p, turn(c.x, (c.x + c.z * 0.30 * sin(t * 0.9) - c.y * 0.25).normalized(), w), c.y, Vector2(0.6, 0.6))
	look.mood = PackedFloat32Array([0.35 + 0.3 * absf(sin(t * 1.1)), 0.30, 0.0, 0.45, 0.4, 0.0])
	wear(fig, look)
	return p


## Um joelho na lona e o tronco debruçado para a frente: gente gravada consolando quem está sentado.
func knelt(r: Rig2D, body: Human3D, at: Vector3, yaw: float, t: float, bow: float) -> Look:
	var k := Take.new("banco_ajoelhado", 0.0, 2.05, 3.35)
	lay(k, r, at, yaw, true)
	# A ida e a volta do mesmo trecho: ninguém fica parado como estátua.
	var beat := absf(fposmod(t * 0.33, 2.0) - 1.0) * k.span
	var list: Array[Take] = [k]
	var look := pose(r, body, list, beat)
	var ahead := Vector3(cos(yaw), 0, sin(yaw))
	lean(look.p, ahead.cross(Vector3.UP), -bow)
	return look


## A casa reage ao que se vê: o salto, a chegada do técnico, o atleta no alto, a grade.
func _tell(t: float) -> void:
	var st := v.brain
	var peaks := [1.35, 99.0, 99.0]
	if not _team.is_empty():
		peaks[1] = float(_team.meet) + 0.55
	peaks[2] = float(_shots[-1][0]) + 0.35
	for i in 3:
		if _told <= i and t >= float(peaks[i]):
			_told = i + 1
			st._hype = 1.0
			st._crowd_react("grito", [-6.0, -4.5, -5.0][i])


# --- Câmera ---------------------------------------------------------------------------------

func cast() -> void:
	if not late:
		medics()
	v._scene = "cena"
	v._subjects = [v._figs[1 - _hero] if shot() in ["socorro", "aberta"] else v._figs[_hero]]


func lens(dt: float, cut: bool) -> void:
	var n := _shot_index()
	if n != _last:
		_last = n
		cut = true
		v._snap = false
	var fig: Dictionary = v._figs[_hero]
	var p: PackedVector3Array = fig.spots[0] if fig.has("spots") else Steady.points(fig)
	var u: float = fig.rig.height_k
	var mid := p[P.HIP] * FLAT
	var narrow := aspect() < 0.8
	match String(_shots[n][1]):
		"aberta":
			_lens_stop(dt)
		"corrida":
			# A câmera vai na frente dele, mais baixa que os olhos, e ele vem para cima da lente.
			if cut:
				_yaw = _chase
			v._cam.fov = 30.0
			var list := p.duplicate()
			list.append(p[P.HEAD] + Vector3.UP * 0.9 * u)
			shoot(list, mid + Vector3.UP * 4.15 * u, eye(_yaw, -0.015), 0.5 * u, 16.0, dt, cut)
		"frente":
			if cut:
				_yaw = Actor.yaw_of(_takes[-1].where.basis * mean_chest(_takes[-1]))
			# De frente, da cintura para cima.
			v._cam.fov = 26.0
			_yaw += dt * 0.05 * -_side
			var list := PackedVector3Array([p[P.HEAD] + Vector3.UP * 0.8 * u, p[P.WR], p[P.WR + 1], p[P.EL], p[P.EL + 1], mid + Vector3.UP * 2.6 * u])
			if narrow:
				list = PackedVector3Array([p[P.HEAD] + Vector3.UP * 0.9 * u, p[P.EL], p[P.EL + 1], mid + Vector3.UP * 1.6 * u])
			shoot(list, mid + Vector3.UP * 5.35 * u, eye(_yaw, 0.01), 0.45 * u, 4.6, dt, cut)
		"abraco":
			_lens_hug(p, u, dt, cut, narrow)
		"socorro":
			_lens_aid(dt, cut, narrow)
		"grade":
			_lens_perch(p, u, dt, cut, narrow)
		_:
			v._cam.fov = 27.0
			if cut:
				_yaw = float(_perch.yaw) + 0.16 * _side
			_yaw -= dt * 0.04 * _side
			var right := Vector3(cos(_perch.yaw), 0, sin(_perch.yaw)).cross(Vector3.UP)
			var list := PackedVector3Array([p[P.HEAD] + Vector3.UP * 1.1 * u, mid + Vector3.UP * 2.4 * u])
			for z: float in [-1.0, 1.0]:
				list.append(mid + right * z * (1.5 if narrow else 2.9) * u + Vector3.UP * 5.5 * u)
			shoot(list, mid + Vector3.UP * 5.2 * u, eye(_yaw, 0.0), 0.3 * u, 5.0, dt, cut)


## O plano da luta abre devagar e fica com o X do árbitro e com quem caiu. Não há corte: a câmera já estava ali.
func _lens_stop(dt: float) -> void:
	if clock <= dt * 1.5:
		var from := v._cam_pos - v._cam_look
		_yaw = Actor.yaw_of(from)
	var h := Steady.points(v._figs[1 - _hero])
	var u: float = v._figs[1 - _hero].rig.height_k
	var list := PackedVector3Array([h[P.HEAD], h[P.HIP], h[P.AN], h[P.AN + 1]])
	var middle := (h[P.HIP] + h[P.NECK]) * 0.5 * FLAT
	if not v._ref_fig.is_empty():
		var f := Steady.points(v._ref_fig)
		if f.size() == P.COUNT:
			list.append_array(PackedVector3Array([f[P.HEAD] + Vector3.UP * 2.4 * u, f[P.AN], f[P.AN + 1]]))
			middle = middle.lerp(f[P.HIP] * FLAT, 0.5)
	v._cam.fov = lerpf(v._cam.fov, 27.0, 1.0 - exp(-3.0 * dt))
	shoot(list, middle + Vector3.UP * 3.9 * u, eye(_yaw, 0.10), 0.9 * u, 3.4, dt, false, 20.0, 0.4)


## De lado para os dois: o rosto do atleta e as costas do técnico. Quando ele sobe, a câmera abre, baixa e dá a volta.
func _lens_hug(p: PackedVector3Array, u: float, dt: float, cut: bool, narrow: bool) -> void:
	var since := clock - float(_team.meet)
	var up := smoothstep(-0.1, 0.9, since) * (1.0 - smoothstep(HOLD, HOLD + 0.7, since))
	_yaw = float(_team.face) + float(_team.cam) * lerpf(1.25, 0.56, smoothstep(-0.4, HOLD + 1.3, since))
	v._cam.fov = 28.0
	var ahead := Vector3(cos(_team.face), 0, sin(_team.face))
	var mid := p[P.HIP] * FLAT + ahead * 0.62 * u
	var look := mid + Vector3.UP * lerpf(5.1, 6.25, up) * u
	var list := PackedVector3Array([p[P.HEAD] + Vector3.UP * 0.85 * u, mid + Vector3.UP * lerpf(2.5, 2.0, up) * u,
		mid + ahead * (1.1 if narrow else 1.9) * u + Vector3.UP * 5.0 * u, mid - ahead * (1.1 if narrow else 1.9) * u + Vector3.UP * 5.0 * u])
	if not narrow:
		list.append(p[P.WR].lerp(look, 0.25))
		list.append(p[P.WR + 1].lerp(look, 0.25))
	shoot(list, look, eye(_yaw, lerpf(0.02, -0.07, up)), 0.3 * u, 5.0, dt, cut)


## Rente à lona, do lado dos pés de quem caiu: o rosto dele, o médico debruçado e o árbitro atrás.
func _lens_aid(dt: float, cut: bool, narrow: bool) -> void:
	var h := Steady.points(v._figs[1 - _hero])
	var u: float = v._figs[1 - _hero].rig.height_k
	var axis := (h[P.HIP] - h[P.NECK]).slide(Vector3.UP).normalized()
	var ref_at := Vector3(v.brain.ref.px, 0, -v._ref_back)
	if cut:
		# Do lado oposto ao do árbitro, entrando pelos pés, sem ninguém da festa na frente da lente.
		var n := axis.cross(Vector3.UP)
		var middle := h[P.NECK] * FLAT
		if n.dot(ref_at - middle) > 0.0:
			n = -n
		var others := PackedVector4Array([Vector4(ref_at.x, 0, ref_at.z, 1.6)])
		if not _team.is_empty():
			others.append(Vector4(_team.spot.x, 0, _team.spot.z, 3.4))
		if v._cast.has(v.brain.doctor) and (v._cast[v.brain.doctor] as Dictionary).has("frame_hip"):
			var doc: Vector3 = v._cast[v.brain.doctor].frame_hip
			others.append(Vector4(doc.x, 0, doc.z, 1.3))
		_yaw = _angle(Actor.yaw_of(n), [0.55 * signf(n.cross(axis).y) * -1.0, 0.0, 0.9 * signf(n.cross(axis).y) * -1.0, PI, PI + 0.5, PI - 0.5], middle, 15.0, others)
	_yaw += dt * 0.03
	v._cam.fov = 30.0
	var head := h[P.HEAD]
	var look := head.lerp(h[P.HIP], 0.22) * FLAT + Vector3.UP * 1.55 * u
	var list := PackedVector3Array([head, h[P.HIP], look + Vector3.UP * 2.6 * u])
	if v._cast.has(v.brain.doctor):
		var doc: Dictionary = v._cast[v.brain.doctor]
		if doc.has("frame_head"):
			list.append(doc.frame_head + Vector3.UP * 0.5 * u)
	if not narrow:
		list.append(h[P.KN])
	shoot(list, look, eye(_yaw, 0.15), 0.35 * u, 3.0, dt, cut, 7.0)


## De dentro do octógono, baixo, com a arquibancada e as luzes atrás dele.
func _lens_perch(p: PackedVector3Array, u: float, dt: float, cut: bool, narrow: bool) -> void:
	var out: Vector3 = _perch.out
	var along: Vector3 = _perch.along
	if cut:
		_yaw = Actor.yaw_of(-out + along * 0.42)
	_yaw += dt * 0.06 * _side
	v._cam.fov = 30.0
	var seat: Vector3 = _perch.seat
	var look := seat + Vector3.UP * (1.1 if not narrow else 0.6) * u
	var list := PackedVector3Array([p[P.HEAD] + Vector3.UP * 1.1 * u, p[P.KN], p[P.KN + 1]])
	if not narrow:
		list.append_array(PackedVector3Array([p[P.WR], p[P.WR + 1]]))
	shoot(list, look, eye(_yaw, -0.22), 0.35 * u, 4.0, dt, cut, 9.0)
