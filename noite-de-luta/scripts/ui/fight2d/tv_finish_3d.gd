extends "res://scripts/ui/fight2d/tv_scene_3d.gd"
## O fim da luta como a TV mostra (4.63). Cada plano é uma tomada só, gravada de gente de verdade, sem emenda no meio:
## quem troca de lugar é a câmera.
##
## Ao vivo: o X do árbitro em plano aberto com quem venceu saindo para comemorar, o corte para ele de frente e, quando
## alguém apagou, o atendimento, com o médico já ajoelhado. O palco conta o tempo (`live_left`, `tv_aid_on`).
## Depois da reprise (`team_on`): o abraço da equipe e a grade, ou os três juntos para a foto.
## Nos cartões (`party_on`): a festa dele, ou a que o jogador pediu, e o abraço.
## A reprise continua com a pose da luta.
const CageAid := preload("res://scripts/ui/fight2d/cage_aid.gd")

## Como cada um comemora: a tomada do plano aberto e a de frente, [tomada, de, até]. As chaves são as de
## `NightDesign.PARTIES`.
const FESTAS := {
	"asas": [["festa_asas", 0.0, 2.05], ["festa_bracos", 3.6, 9.15]],
	"freia": [["festa_salta", 0.0, 3.3], ["festa_bracos", 3.4, 9.15]],
	"corre": [["festa_corre", 0.0, 3.5], ["festa_bracos", 0.2, 9.15]],
	"pula": [["festa_pula", 0.0, 3.3], ["festa_plateia", 2.7, 8.35]],
	"salta": [["festa_salta", 0.0, 3.3], ["festa_plateia", 0.1, 8.35]],
	"mortal": [["festa_mortal", 0.1, 2.45], ["festa_bracos", 3.6, 9.15]],
	"estrela": [["festa_estrela", 0.0, 2.85], ["festa_plateia", 0.2, 8.35]],
	"lateral": [["festa_lateral", 0.0, 1.55], ["festa_bracos", 3.6, 9.15]],
	"marra": [["festa_marra", 0.0, 3.2], ["festa_marra", 2.3, 7.8]],
	"muque": [["festa_ginga", 0.1, 3.4], ["festa_muque", 1.2, 10.5]],
	"ri": [["festa_asas", 0.0, 2.05], ["festa_bracos", 0.0, 9.15]],
	"chora": [["festa_curva", 0.25, 3.3], ["festa_chora", 0.4, 14.0]],
	"torcida": [["festa_pula", 0.0, 3.3], ["festa_plateia", 0.1, 8.35]],
	"danca": [["festa_ginga", 0.1, 3.4], ["festa_danca", 0.2, 7.3]],
	"ginga": [["festa_ginga", 0.1, 4.2], ["festa_danca", 0.2, 7.3]],
}
## Estas são o próprio plano aberto: quem pediu quer ver o corpo inteiro. As outras abrem já de frente nos cartões.
const DE_CORPO_INTEIRO := ["asas", "salta", "corre", "pula", "mortal", "estrela", "lateral", "ginga", "marra"]
const POR_JEITO := {
	"guerra": ["asas", "freia", "corre", "salta"],
	"show": ["asas", "pula", "salta", "torcida", "danca", "muque", "ginga"],
	"humilde": ["chora", "ri", "corre"],
	"frio": ["marra"],
	"": ["asas", "corre", "freia", "ri", "pula", "torcida"],
}
## A comemoração que o atleta tem escolhida na ficha (`RosterLook.VICTORIES`). 1 é subir na grade: fecha a sequência.
const POR_PEDIDO := {2: "chora", 3: "corre", 4: "asas", 5: "freia", 6: "muque", 7: "torcida", 8: "mortal", 9: "pula", 10: "ri"}
## Lá em cima da grade: a tomada do tronco conforme o jeito.
const NO_ALTO := {"guerra": ["festa_bracos", 4.4], "show": ["festa_plateia", 2.6], "humilde": ["festa_bracos", 0.2], "": ["festa_plateia", 0.1]}

## Segundos depois da separação em que a festa assume o corpo de quem venceu.
const START := 0.40
## O plano aberto segura o X do árbitro inteiro; o de frente não passa disto sem virar repetição.
const WIDE := 2.9
## Depois de sair de cima de quem apagou ele parte parado e cansado: a tomada pega o ritmo aos poucos, e quem corre corre
## sem pressa. Salto e estrela ficam no tempo da gravação: no ar não dá para ir devagar.
const WARM := 1.1
const TIRED := 0.80
const AIRBORNE := ["festa_salta", "festa_pula", "festa_mortal", "festa_estrela", "festa_lateral"]
const FRONT := 5.4
## Acima deste peso, em kg, ninguém sobe na grade.
const HEAVY := 99.0

var _hero := -1
## "vivo", "equipe" ou "cartoes".
var _mode := "vivo"
var _name := ""
var _climbs := false
## Os planos da sequência: [instante, nome].
var _shots: Array = []
var _last := -1
var _from := 0.0
var _told := 0
var _side := 1.0
var _wide: Take
var _front: Take
## Onde a equipe se encontra com ele.
var _spot := Vector3.ZERO
## O árbitro no fim do sinal.
var _ref_was := PackedVector3Array()
var _kneel := Vector3.INF
## Como ele estava quando a festa começou.
var _stood := Look.new()
var _perch := {}
var _aid := {}


## `hero` venceu. `mode`: "vivo" logo depois da parada, "equipe" depois da reprise, "cartoes" depois do resultado lido.
func begin(hero: int, mode := "vivo") -> void:
	_hero = hero
	_mode = mode
	_from = v.brain._celebration_time() if mode == "vivo" else 0.0
	_last = -1
	_told = 0
	if mode != "equipe":
		_aid = {}
	_ref_was = PackedVector3Array()
	_kneel = Vector3.INF
	clock = _time()
	_stood = Look.new(Steady.points(v._figs[_hero]).duplicate(), v._figs[_hero].get("frame_face", Vector3.RIGHT))
	if _stood.p.size() == P.COUNT:
		_stood.crown = (_stood.p[P.HEAD] - _stood.p[P.NECK]).normalized()
	_stood.mood = face_of(ROAR)
	_plan()


func _time() -> float:
	match _mode:
		"vivo":
			return v.brain._celebration_time() - _from
		"equipe":
			return v.brain._team_t
	return v.brain._ann - FightStage2D.GESTURE_AT


func shot() -> String:
	return _shots[_shot_index()][1] if not _shots.is_empty() else ""


func cue() -> String:
	return shot()


## O plano aberto do fim da luta é a mesma câmera que já estava no ar: o corpo sai de onde o palco o deixou.
func joins() -> bool:
	return _mode == "vivo" and shot() == "aberta"


func _shot_index() -> int:
	var n := 0
	for i in _shots.size():
		if clock >= float(_shots[i][0]):
			n = i
	return n


func _shot_from(name: String) -> float:
	for s: Array in _shots:
		if s[1] == name:
			return s[0]
	return 0.0


# --- Montagem -------------------------------------------------------------------------------

## A comemoração da noite: a escolhida na ficha, ou uma do jeito do atleta, sempre a mesma para a mesma luta.
func _pick(f: Fighter, r: Rig2D) -> String:
	var st := v.brain
	_climbs = false
	if st._asked_victory <= 0:
		# A noite do atleta pode dizer a festa dele; "grade" é subir na cerca no fim de tudo.
		var own := String(Signature.night(f).get("festa", ""))
		_climbs = own == "grade"
		if FESTAS.has(own):
			return own
	var asked := st._asked_victory if st._asked_victory > 0 else int(f.look.get("victory", 0))
	_climbs = _climbs or asked == 1
	if POR_PEDIDO.has(asked):
		return POR_PEDIDO[asked]
	var options: Array = POR_JEITO.get(String(r.manner.get("cele", "")), POR_JEITO[""])
	return options[posmod(hash([f.face_seed, f.root_name()[1], st._method, st.result_info.get("round", st._round_now), st._act_n, st._ann_belt]), options.size())]


func _plan() -> void:
	var st := v.brain
	var fig: Dictionary = v._figs[_hero]
	var r: Rig2D = fig.rig
	_shots = []
	_perch = {}
	_wide = null
	_front = null
	if _mode != "equipe":
		_name = _pick(st._fgt[_hero], r)
	var around := bodies(_hero)
	if _mode == "equipe":
		if _aid.is_empty() and CageAid.called(st._method, st._ko_kind, st._fin_how):
			# Quem pulou a festa não viu o atendimento montar: ele já está lá.
			_plan_aid()
		_spot = clearing(_spot if _spot != Vector3.ZERO else Steady.points(fig)[P.HIP] * FLAT, around, 6.0, 8.0)
		var half := FightStage2D.TEAM_S * 0.5
		if _fence_ok():
			_shots = [[0.0, "grade"], [half - 0.3, "abraco"]]
			_perch = _plan_perch(r)
		else:
			_shots = [[0.0, "abraco"], [half, "turma"]]
		return
	var total := FRONT + WIDE
	var hurt := false
	if _mode == "vivo":
		total = st.live_left()
		hurt = CageAid.called(st._method, st._ko_kind, st._fin_how)
		if hurt:
			total -= FightStage2D.LIVE_HURT
	else:
		total = st._party
	var list: Array = FESTAS[_name]
	var open := _mode == "vivo" or _name in DE_CORPO_INTEIRO
	var spot := Steady.points(fig)[P.HIP] * FLAT
	var t := 0.0
	if open:
		var span := minf(float(list[0][2]) - float(list[0][1]), WIDE)
		if _slow():
			span = minf((float(list[0][2]) - float(list[0][1])) / _pace(list[0][0]) + WARM * 0.375, WIDE + 0.9)
		_wide = _plan_wide(r, list[0], span, around)
		if _wide != null:
			_shots.append([0.0, "aberta"])
			t = span
			spot = foot(_wide, r, span)
	_spot = clearing(spot, around)
	var hug := 0.0 if _mode == "vivo" else 3.6 + (FightStage2D.FENCE_S if _fence_ok() else 0.0)
	_front = Take.new(list[1][0], t, 0.0, 0.0)
	_front.span = maxf(2.0, total - t - hug)
	_front.from = clampf(float(list[1][1]), 0.0, maxf(0.0, float(list[1][2]) - _front.span))
	_front.flip = _side < 0.0
	lay(_front, r, _spot, Actor.yaw_of(-_spot) + 0.24 * _side, true)
	_shots.append([t, "frente"])
	t += _front.span
	if _mode == "cartoes":
		_shots.append([t, "abraco"])
		if _fence_ok():
			_shots.append([t + 3.6, "grade"])
			_perch = _plan_perch(r)


## Subir na grade é de quem é leve e solto, e de quem pediu. No ringue não há grade.
func _fence_ok() -> bool:
	var st := v.brain
	if st.ring:
		return false
	return _climbs or _mode == "equipe" and st._fgt[_hero].natural_kg < HEAVY and String((v._figs[_hero].rig as Rig2D).manner.get("cele", "")) in ["guerra", "show"]


## O caminho de quem sai comemorando: longe de quem caiu, de lado ou vindo para a câmera que já está no ar, sem meia-volta
## à toa e sem passar na frente do X do árbitro.
func _plan_wide(r: Rig2D, clip: Array, span: float, around: PackedVector4Array) -> Take:
	var now := Steady.points(v._figs[_hero])
	var at := now[P.HIP] * FLAT
	var facing := Actor.yaw_of(P.chest_of(now).x)
	var lens_at := (v._cam_pos - v._cam_look) * FLAT
	var cam := Actor.yaw_of(lens_at)
	var fallen := Steady.points(v._figs[1 - _hero])[P.HIP] * FLAT
	if _mode == "cartoes":
		# Aqui houve um corte: ele já aparece no claro da lona, e a câmera é posta onde o caminho fica melhor.
		at = clearing(at, around, 5.4, 6.4)
		cam = Actor.yaw_of(-at)
	var best := INF
	var out: Take
	for side: bool in [false, true]:
		var k := Take.new(clip[0], 0.0, float(clip[1]), float(clip[1]) + span)
		if _slow():
			k.warm = WARM
			k.rate = _pace(clip[0])
		k.flip = side
		if k.frame(0.0).size() != Tape.COUNT:
			return null
		var path := steps(r, k)
		var moves := path[-1].length() > 2.5
		for i in 32:
			var yaw := TAU * i / 32.0
			var rot := Basis(Vector3.UP, -yaw)
			var cost := trouble(path, rot, at, around) + absf(angle_difference(yaw, facing)) * (1.1 if _slow() else 0.5)
			var end := at + rot * path[-1]
			cost += absf(Vector2(end.x, end.z).length() - 8.0) * 0.10
			if _mode == "vivo":
				# O árbitro com os braços cruzados e quem corre cabem no mesmo quadro.
				cost += maxf(0.0, absf((end - fallen).dot(Basis(Vector3.UP, -cam).z)) - 10.0) * 0.30
			# De costas para a câmera ninguém vê a festa; de frente demais ele cobre tudo.
			var seen := cos(angle_difference(yaw, cam))
			cost += maxf(0.0, -0.10 - seen) * (2.2 if moves else 3.5) + maxf(0.0, seen - 0.80) * 2.0
			if _mode == "vivo":
				for n in range(3, path.size(), 3):
					var q := at + rot * path[n]
					cost += hidden(fallen, cam, 16.0, PackedVector4Array([Vector4(q.x, 0, q.z, 1.5)])) * 0.5
					# Nem ele some atrás do árbitro.
					cost += hidden(q, cam, 16.0, PackedVector4Array([Vector4(v.brain.ref.px, 0, -v._ref_back, 1.5)])) * 0.5
			if cost < best:
				best = cost
				out = k
				_side = -1.0 if side else 1.0
				lay(k, r, at, yaw)
				k.where = k.where
				out = Take.new(k.clip, 0.0, k.from, k.from + k.span)
				out.flip = side
				out.warm = k.warm
				out.rate = k.rate
				out.where = k.where
	return out


func _slow() -> bool:
	return _mode == "vivo" and v.brain.top_stop()


func _pace(clip: String) -> float:
	return 1.0 if clip in AIRBORNE else TIRED


## O segundo do córner: o auxiliar que veio na entrada, ou um de camisa igual quando não houve entrada.
func aide(side: int) -> Rig2D:
	var st := v.brain
	if st._wk != null and side < st._wk.cast.size():
		for g: Dictionary in (st._wk.cast[side] as Dictionary).get("crew", []):
			if g.get("role", "") == "aide":
				return g.rig
	return v._tv.extra(side)


## Uma tomada emendada na outra a partir de `at` e do rumo `yaw`. Quem usa é a passarela.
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


## O painel da grade em que ele monta: longe de quem caiu, fora do portão.
func _plan_perch(r: Rig2D) -> Dictionary:
	var st := v.brain
	var sides := 24 if st._circle else st.cage_sides
	var step := TAU / sides
	var down := Steady.points(v._figs[1 - _hero])
	var best := -INF
	var a := 0.0
	for k in sides:
		var turn := k * step
		var at := Vector3(sin(turn), 0, cos(turn)) * v._bowl.apothem
		var score := at.distance_to(down[P.HIP] * FLAT) * 0.6 - at.distance_to(_spot) * 0.5
		if absf(at.z) < v._bowl.apothem * 0.35:
			score -= 30.0
		if score > best:
			best = score
			a = turn
	var out := Vector3(sin(a), 0, cos(a))
	var along := Vector3(cos(a), 0, -sin(a)) * _side
	var style := String(r.manner.get("cele", ""))
	var clip: Array = NO_ALTO.get(style, NO_ALTO[""])
	var k := Take.new(clip[0], _shot_from("grade"), float(clip[1]), Tape.length(clip[0]))
	k.flip = _side < 0.0
	var u := r.height_k
	var seat := out * v._bowl.apothem + Vector3.UP * (v.FENCE_H + 0.52 + 0.44 * u)
	lay(k, r, seat, Actor.yaw_of(along * 0.55 - out), true)
	return {"take": k, "seat": seat, "out": out, "along": along}


# --- Corpos ---------------------------------------------------------------------------------

func play() -> void:
	clock = _time()
	if _shots.is_empty():
		return
	if _mode == "vivo" and v.brain.aid.on and shot() != "socorro" and _shots[-1][1] != "socorro":
		_shots.append([clock, "socorro"])
		_plan_aid()
	match shot():
		"aberta":
			_play_take(_wide)
		"frente":
			_play_front()
		"socorro":
			_wait()
		"abraco":
			_play_hug()
		"turma":
			_play_group()
		"grade":
			_play_perch()
	_tell(clock)


func _play_take(k: Take) -> Look:
	var fig: Dictionary = v._figs[_hero]
	var list: Array[Take] = [k]
	var look := pose(fig.rig, fig.body, list, clock)
	var open := 0.62 if k.clip in ["festa_plateia", "festa_danca", "festa_chora"] else 0.22
	look.palms = Vector2(open, open)
	look.mood = _mood(fig.rig, clock)
	if _slow() and clock < 0.9 and _stood.p.size() == P.COUNT:
		look = mix(_stood, look, smoothstep(0.0, 0.9, clock))
	wear(fig, look)
	return look


## De frente, da cintura para cima. Alguns abrem com o gesto que dá nome à festa deles e depois seguem na tomada.
func _play_front() -> void:
	var fig: Dictionary = v._figs[_hero]
	var r: Rig2D = fig.rig
	var t := clock - _front.at
	if _name == "chora":
		# Um joelho na lona, a testa nas mãos; depois o dedo para o alto.
		var kneel := pray(r, fig.body, _spot, Actor.yaw_of(-_spot) + 0.10 * _side, clampf(t - 1.4, 0.0, 30.0))
		kneel.mood = face_of(MOVED, 0.10 + 0.12 * absf(sin(t * 1.9)))
		wear(fig, kneel)
		return
	var list: Array[Take] = [_front]
	var look := pose(r, fig.body, list, clock)
	var open := 0.62 if _front.clip in ["festa_plateia", "festa_danca"] else 0.22
	look.palms = Vector2(open, open)
	look.mood = _mood(r, clock)
	match _name:
		"corre":
			look = _with_rite(look, r, "aponta_ceu", t, 0.25, 2.9)
		"freia":
			look = _with_rite(look, r, "grito", t, 0.10, 2.6)
	wear(fig, look)


## Um gesto da ficha por cima da tomada, entrando e saindo no ritmo de gente.
func _with_rite(base: Look, r: Rig2D, kind: String, t: float, from: float, to: float) -> Look:
	var w := smoothstep(from, from + 0.45, t) * (1.0 - smoothstep(to - 0.65, to, t))
	if w <= 0.0:
		return base
	var own := Look.new(base.p.duplicate(), base.eyes, base.crown, base.palms)
	own.mood = base.mood
	rite(own, r, kind, t - from)
	return mix(base, own, w)


## O grito de quem acabou de vencer vem em ondas, com o fôlego no meio, e vai cansando. O frio não abre a boca.
func _mood(r: Rig2D, t: float) -> PackedFloat32Array:
	var style := String(r.manner.get("cele", ""))
	if style == "frio":
		return PackedFloat32Array(COLD)
	var wave := smoothstep(-0.20, 0.55, sin(t * 2.05 + 0.6)) * lerpf(1.0, 0.45, smoothstep(2.0, 8.0, t))
	var out := PackedFloat32Array(LAUGH if style == "humilde" or _name == "ri" else ROAR)
	out[0] = 0.06
	out[1] *= lerpf(0.22, 1.0, wave)
	out[5] = maxf(out[5], 0.55 * (1.0 - wave))
	return out


## Fora do quadro, enquanto a câmera está no atendimento: de pé, tomando fôlego.
func _wait() -> void:
	var fig: Dictionary = v._figs[_hero]
	var look := idle(fig, _spot, rad_to_deg(Actor.yaw_of(-_spot)), "fala_solta", clock, 0.7, 0.4, false)
	look.mood = PackedFloat32Array(GLAD)
	wear(fig, look)


## O técnico e ele abraçados, o segundo ao lado com a mão nas costas. No fim os dois se afastam e se olham.
func _play_hug() -> void:
	var st := v.brain
	var t := clock - _shot_from("abraco")
	var fig: Dictionary = v._figs[_hero]
	var u: float = fig.rig.height_k
	if _hero >= st.coaches.size():
		_wait()
		return
	var mate := v._guest(st.coaches[_hero], -2.0)
	var ahead := _facing()
	var right := ahead.cross(Vector3.UP)
	var long := (FightStage2D.TEAM_S * 0.5) if _mode == "equipe" else 3.6
	var part := smoothstep(long - 2.3, long - 1.2, t)
	var two := hug(fig, mate, _spot, ahead, t, part, 0.0, pats(t + 0.4))
	two[0].mood = face_of(MOVED, 0.08) if part < 0.5 else joy(0.4)
	two[1].mood = joy(1.7)
	if part < 0.5:
		two[1].mood[0] = 0.9
	wear(fig, two[0])
	wear(mate, two[1])
	(mate.rig as Rig2D).talk = two[1].mood[1]
	var second := aide(_hero)
	if second == null:
		return
	# O segundo fica do lado de lá dos dois, de frente para a câmera.
	var other := v._guest(second, -3.0)
	var at := _spot - right * 3.1 * u + ahead * 0.35 * u
	var on := two[0].p
	var k := idle(other, at, rad_to_deg(Actor.yaw_of((_spot - at) * FLAT)), "fala_solta", t + 2.0, 0.6, 0.15, false)
	# Aplaude por uns segundos, baixa as mãos, e aplaude de novo.
	var beat := fposmod(t + 0.4, 4.6)
	clap(k, second, t, smoothstep(0.0, 0.5, beat) * (1.0 - smoothstep(2.6, 3.2, beat)))
	watch(k, on[P.HEAD], 0.8)
	k.mood = joy(0.9)
	wear(other, k)


## Para onde ele olha no abraço: a câmera pega o rosto dele por cima do ombro do técnico.
func _facing() -> Vector3:
	return eye(Actor.yaw_of(-_spot) - 0.86, 0.0)


## Os três lado a lado para a foto: os braços dele nos ombros dos dois, depois o dedo para o alto.
func _play_group() -> void:
	var st := v.brain
	var fig: Dictionary = v._figs[_hero]
	var r: Rig2D = fig.rig
	var u := r.height_k
	var t := clock - _shot_from("turma")
	var ahead := (-_spot).normalized()
	var right := ahead.cross(Vector3.UP)
	var yaw := rad_to_deg(Actor.yaw_of(ahead))
	var look := idle(fig, _spot, yaw, "fala_calma", t, 0.6, 0.0, false)
	# O braço direito já está no alto: descer dali para o ombro do técnico passaria por dentro da cabeça dele.
	var pump := 0.10 * sin(t * 3.1) * smoothstep(0.3, 0.8, t)
	var mates := [st.coaches[_hero] if _hero < st.coaches.size() else null, aide(_hero)]
	for s in 2:
		var m: Rig2D = mates[s]
		if m == null:
			continue
		var z := 1.0 if s == 0 else -1.0
		var g := v._guest(m, -3.0)
		var k := idle(g, _spot + right * z * 1.64 * u - ahead * 0.14 * u, yaw - z * 9.0, "fala_outro" if s == 0 else "fala_solta", t + 1.7 * s, 0.6, 0.1, false)
		# O braço de dentro dá a volta nas costas dele; o de fora fecha o punho na altura do peito.
		var inner := 1 - s
		rest(k, m, inner, look.p, r, "tronco", 0.50 + 0.12 * s, Vector3(-1.0, 0.0, -0.25 * z), -ahead - Vector3.UP * 0.7)
		var fist := smoothstep(0.5 + 0.5 * s, 1.2 + 0.5 * s, t) * (1.0 - smoothstep(2.8, 3.5, t))
		var c := P.chest_of(k.p)
		var high := k.p[P.SH + s] + (c.x * 0.95 + c.y * (0.20 + 0.05 * sin(t * 2.6)) + c.z * z * 0.35) * m.height_k
		Actor.reach(k.p, m, s, k.p[P.WR + s].lerp(high, fist * 0.9), c.z * z * 0.7 - Vector3.UP)
		k.palms = Vector2(0.05, 0.6) if s == 0 else Vector2(0.6, 0.05)
		k.eyes = turn(k.eyes, (ahead - right * z * 0.15).normalized(), 0.7)
		k.mood = joy(0.6 + 1.3 * s)
		wear(g, k)
		if s == 1:
			# O esquerdo passa por trás do pescoço do segundo, e a mão cai no ombro de fora.
			rest(look, r, 1, k.p, m, "ombro_e", 0.12, Vector3(0.45, 0.85, -0.35), -ahead + Vector3.UP * 0.75)
	Actor.reach(look.p, r, 0, look.p[P.SH] + (Vector3.UP * (2.34 + pump) + right * 0.10 + ahead * 0.45) * u, right + ahead * 0.3)
	look.palms = Vector2(0.05, 0.7)
	look.eyes = turn(look.eyes, (ahead + Vector3.UP * 0.10).normalized(), 0.8)
	look.mood = PackedFloat32Array(COLD) if String(r.manner.get("cele", "")) == "frio" else joy(0.2)
	wear(fig, look)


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
	move(p, seat + loose * 0.20 - p[P.HIP])
	lean(p, across, 0.06)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		p[P.HP + s] = p[P.HIP] + across * (fig.body as Human3D).hw * z
		var knee := along * 0.72 + across * z * 0.95 - Vector3.UP * 1.30
		var ankle := p[P.HP + s] + (along * (0.42 - 0.10 * z) + across * z * 0.12 - Vector3.UP * 2.95) * u
		Actor.step(p, r, s, ankle, knee)
		p[P.TO + s] = p[P.AN + s] + (along * 0.82 - across * z * 0.34 - Vector3.UP * 0.34).normalized() * 0.55 * u
	look.palms = Vector2(0.3, 0.3) if k.clip != "festa_plateia" else Vector2(0.6, 0.6)
	look.mood = _mood(r, clock - k.at)
	wear(fig, look)


# --- Quem caiu ------------------------------------------------------------------------------

## Monta o atendimento no corte: quem caiu no lugar em que ficou, a câmera do lado do meio do octógono, e o médico, o
## técnico dele e o árbitro do outro lado.
func _plan_aid() -> void:
	var st := v.brain
	var h := Steady.points(v._figs[1 - _hero])
	var axis := (h[P.HIP] - h[P.NECK]) * FLAT
	if axis.length() < 1.2:
		axis = ((h[P.AN] + h[P.AN + 1]) * 0.5 - h[P.NECK]) * FLAT
	axis = axis.normalized() if axis.length() > 0.2 else Vector3.RIGHT
	# Sentado largado na grade ou segurando a perna: fica como está, e o médico vem ao lado.
	var sat := st._method == "KO" and st._ko_kind in [6, 7]
	var mid := h[P.NECK].lerp(h[P.HIP], 0.45) * FLAT
	var rim := v._bowl.apothem - 1.0
	if not sat:
		# Ninguém atende colado na tela: o corte encontra o grupo com lona em volta.
		mid = mid.limit_length(rim - 4.6)
	var n := axis.cross(Vector3.UP)
	if sat:
		axis = P.chest_of(h).x * FLAT
		axis = axis.normalized() if axis.length() > 0.2 else (-mid).normalized()
		n = axis
	elif n.dot(-mid) < 0.0 or mid.length() < 2.0 and n.z < 0.0:
		n = -n
	_aid = {"at": clock, "mid": mid, "axis": axis, "near": n, "sat": sat, "sore": float(st._method == "KO" and st._ko_kind == 5)}


## O atendimento de verdade: o médico debruçado com a lanterna, uma mão firmando a cabeça, o técnico com a mão no braço
## dele, o árbitro de pé atrás. Quem caiu respira, abre os olhos e responde.
func _play_aid(t: float) -> void:
	var st := v.brain
	var hurt: Dictionary = v._figs[1 - _hero]
	var r: Rig2D = hurt.rig
	var u := r.height_k
	var axis: Vector3 = _aid.axis
	var near: Vector3 = _aid.near
	var far := -near
	var mid: Vector3 = _aid.mid
	var h := Steady.points(hurt)
	var wake := smoothstep(1.5, 2.9, t)
	if not _aid.sat:
		var own := Vector3.UP.cross(-axis)
		var look := supine(r, hurt.body, mid, axis, t, wake, 0 if own.dot(near) > 0.0 else 1, _aid.sore)
		look.mood = PackedFloat32Array([lerpf(0.97, 0.10, smoothstep(0.9, 1.8, t)), 0.10 + 0.10 * absf(sin(t * 2.1)), 0.0, 0.25, 0.25, 0.0])
		if float(_aid.sore) > 0.0:
			look.mood = PackedFloat32Array([0.95, 0.20 + 0.15 * sin(t * 2.4), 0.45, 0.85, 0.5, 0.0])
		elif wind(t, 2.3) or wind(t, 3.4):
			look.mood[0] = 1.0
		look.eyes = turn(look.eyes, (Vector3.UP + far * 0.55).normalized(), wake)
		wear(hurt, look)
		h = look.p
	var head := h[P.HEAD]
	var side_on := near.cross(Vector3.UP)
	# Médico: do lado de lá da cabeça, de frente para a câmera.
	var doc := v._guest(st.doctor, -0.30)
	var dr: Rig2D = st.doctor
	var du := dr.height_k
	var at := head * FLAT + far * 2.30 * du
	if _aid.sat:
		at = head * FLAT + near.cross(Vector3.UP) * 2.15 * du + near * 0.55 * du
	var to := ((head - at) * FLAT).normalized()
	var care := on_knees(dr, doc.body, at, Actor.yaw_of(to), t, 0.74 if not _aid.sat else 0.30, 1.34)
	var sweep := 0.17 * sin(t * 2.3)
	var right := to.cross(Vector3.UP)
	var front := Vector3.UP if not _aid.sat else (P.chest_of(h).x + Vector3.UP * 0.1).normalized()
	# A mão esquerda firma a testa, a direita traz a lanterna.
	Actor.reach(care.p, dr, 1, head - right * 0.30 * u + front * 0.34 * u - to * 0.22 * u, -right + Vector3.UP * 0.2)
	Actor.reach(care.p, dr, 0, head + right * (0.10 + sweep) * u + front * 1.02 * u - to * 0.42 * u, right + Vector3.UP * 0.35)
	bow_head(care, dr, head)
	watch(care, head)
	care.palms = Vector2(0.15, 0.75)
	care.mood = face_of(WORK, 0.06 + 0.22 * absf(sin(t * 4.7)) * float(sin(t * 0.9 + 0.4) > 0.0), wink(0.7))
	dr.talk = care.mood[1]
	wear(doc, care)
	v._tv.contact.late(_light.bind(care, dr, head + front * 0.45 * u))
	# O técnico de quem caiu, ajoelhado na altura do peito.
	if 1 - _hero < st.coaches.size():
		var cr: Rig2D = st.coaches[1 - _hero]
		var coach := v._guest(cr, -2.0)
		var cu := cr.height_k
		var chest := h[P.NECK].lerp(h[P.HIP], 0.55)
		var by := chest * FLAT + far * 2.75 * cu + axis * 0.55 * cu
		if _aid.sat:
			by = head * FLAT - near.cross(Vector3.UP) * 2.3 * cu + near * 0.25 * cu
		var face := ((chest - by) * FLAT).normalized()
		var worry := on_knees(cr, coach.body, by, Actor.yaw_of(face), t + 1.3, 0.50 if not _aid.sat else 0.18, 1.42)
		# A mão do lado da cabeça dele firma o ombro; a outra fica na própria coxa. A escolha é uma só para a cena toda.
		if not _aid.has("hand"):
			_aid["hand"] = 0 if (worry.p[P.SH] - head).length() < (worry.p[P.SH + 1] - head).length() else 1
			_aid["spot"] = 0 if h[P.SH].distance_to(by) < h[P.SH + 1].distance_to(by) else 1
		var near_hand: int = _aid.hand
		Actor.reach(worry.p, cr, near_hand, h[P.SH + int(_aid.spot)] + (Vector3.UP * 0.34 + far * 0.10) * u, side_on * (1.0 if near_hand == 0 else -1.0) + Vector3.UP * 0.4)
		worry.touch[near_hand] = Vector3.UP
		bow_head(worry, cr, head, 0.35)
		watch(worry, head)
		worry.palms = Vector2(0.7, 0.7)
		worry.mood = face_of(URGE, 0.08 + 0.30 * absf(sin(t * 3.9 + 1.0)) * float(sin(t * 0.8 + 2.4) > 0.1), wink(1.9))
		cr.talk = worry.mood[1]
		wear(coach, worry)
	if v._ref_fig.is_empty():
		return
	# O árbitro, de pé do lado dos pés, olhando.
	v._ref_fig.root.visible = true
	var ref: Rig2D = st.ref
	var stand_at := mid + axis * 2.5 * u + far * 2.5 * u
	if _aid.sat:
		stand_at = mid + near.cross(Vector3.UP) * 3.6 * u + near * 2.0 * u
	stand_at = stand_at.limit_length(v._bowl.apothem - 1.1)
	var look := idle(v._ref_fig, stand_at, rad_to_deg(Actor.yaw_of((mid - stand_at) * FLAT)), "fala_calma", t, 0.6, 0.0, false)
	lean(look.p, P.chest_of(look.p).z, -0.16)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		# Mãos na cintura, de quem espera o médico falar.
		var c := P.chest_of(look.p)
		Actor.reach(look.p, ref, s, look.p[P.HIP] + (c.z * z * 0.66 + c.y * 0.28 + c.x * 0.18) * ref.height_k, c.z * z - c.x * 0.45)
	watch(look, head)
	look.mood = face_of(FOCUS, 0.04, wink(2.6))
	wear(v._ref_fig, look)


## A piscada rápida de quem volta a si.
static func wind(t: float, at: float) -> bool:
	return absf(t - at) < 0.09


## A lanterna na mão direita, apontada para o olho.
func _light(care: Look, dr: Rig2D, eye_at: Vector3) -> void:
	var g := grip(care, dr, 0)
	var u := dr.height_k
	var axis := (eye_at - g[0]).normalized()
	var flat := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	thing("lanterna", penlight).transform = Transform3D(Basis(flat, axis, flat.cross(axis)).scaled(Vector3.ONE * u), g[0] + axis * 0.14 * u)


## Logo depois da parada: os braços de quem caiu descansam na lona e o árbitro, depois do X, se ajoelha ao lado dele.
func _stopped() -> void:
	var st := v.brain
	var hurt: Dictionary = v._figs[1 - _hero]
	var h := Steady.points(hurt)
	if h.size() != P.COUNT:
		return
	if st._method == "FIN" or st.mat_stop():
		v._tv.release.beaten()
		h = Steady.points(hurt)
	var u: float = hurt.rig.height_k
	if st._method == "KO" and st._ko_kind in [0, 1, 2] and st._end_t > st._stop_time() + 0.2:
		var body := seen(hurt)
		limp(body.p, hurt.rig, smoothstep(0.0, 0.5, clock))
		wear(hurt, body)
		h = body.p
	if v._ref_fig.is_empty() or not v._ref_fig.root.visible or st._method == "TKO" and st._ko_kind == 4:
		return
	var ref: Rig2D = st.ref
	var was := Steady.points(v._ref_fig)
	if was.size() != P.COUNT:
		return
	if st._cross_t < st.CROSS_END - 0.12 or _ref_was.size() != P.COUNT:
		_ref_was = was
		return
	# Daqui em diante ele sai da última pose do sinal: a do palco vira de lado de um quadro para o outro.
	was = _ref_was
	var own := smoothstep(st.CROSS_END - 0.1, st.CROSS_END + 1.0, st._cross_t)
	var here := was[P.HIP] * FLAT
	var middle := h[P.NECK].lerp(h[P.HIP], 0.4) * FLAT
	var toward := (middle - here).normalized()
	var look: Look
	if st._method == "FIN":
		look = idle(v._ref_fig, here, rad_to_deg(Actor.yaw_of(toward)), "fala_calma", clock, 0.7, 0.1, false)
		watch(look, h[P.HEAD])
	else:
		if not _kneel.is_finite():
			_kneel = _plan_kneel(here, h, u)
		toward = (middle - _kneel).normalized()
		look = on_knees(ref, v._ref_fig.body, _kneel, Actor.yaw_of(toward), clock, 0.60, 1.42)
		var by := 0 if h[P.SH].distance_to(look.p[P.SH]) < h[P.SH + 1].distance_to(look.p[P.SH]) else 1
		Actor.reach(look.p, ref, 0, h[P.SH + by] + Vector3.UP * 0.34 * u, Vector3.UP * 0.3 + toward.cross(Vector3.UP))
		bow_head(look, ref, h[P.HEAD], 0.35)
		watch(look, h[P.HEAD])
	var c := P.chest_of(was)
	wear(v._ref_fig, mix(Look.new(was, c.x, c.y), look, own))


## Onde o árbitro se ajoelha ao lado de quem está na lona: perto de onde ele já está, com os joelhos e as canelas fora do
## corpo do outro, que ainda vai encolher as pernas.
func _plan_kneel(here: Vector3, h: PackedVector3Array, u: float) -> Vector3:
	var later := v._tv.release.later() if v._tv.release.resting() else h
	var middle := h[P.NECK].lerp(h[P.HIP], 0.4) * FLAT
	var best := INF
	var out := here
	for n in 32:
		for ring in 5:
			var at := middle + Vector3.RIGHT.rotated(Vector3.UP, TAU * n / 32.0) * (2.2 + 0.3 * ring) * u
			var ahead := (middle - at).normalized()
			var cost := at.distance_to(here) / u + 0.3 * ring
			for spot: Array in [[at + ahead * 1.45 * u, 0.34], [at + ahead * 0.70 * u, 0.40], [at - ahead * 0.35 * u, 0.34]]:
				cost += 9.0 * maxf(0.0, float(spot[1]) - minf(v._tv.release._gap(spot[0], h), v._tv.release._gap(spot[0], later)) / u)
			if cost < best:
				best = cost
				out = at
	return out


## A casa reage ao que se vê: a corrida, o rosto de frente, a equipe, a grade.
func _tell(t: float) -> void:
	var st := v.brain
	var n := _shot_index()
	if _told <= n and t >= float(_shots[n][0]) + 0.35:
		_told = n + 1
		if shot() == "socorro":
			# Com alguém sendo atendido a casa baixa o tom.
			st._crowd_react("aplauso", -12.0)
			return
		st._hype = 1.0
		st._crowd_react("grito", -6.0 if shot() in ["aberta", "grade"] else -8.0)


# --- Câmera ---------------------------------------------------------------------------------

func cast() -> void:
	put_away()
	if _shots.is_empty():
		return
	var now := shot()
	if now == "socorro":
		_play_aid(clock - float(_aid.at))
	elif _mode == "equipe" and not _aid.is_empty():
		# A equipe de quem perdeu continua lá, no fundo.
		_play_aid(4.0 + clock)
	elif _mode == "vivo":
		_stopped()
	v._scene = "cena"
	var st := v.brain
	var hero: Dictionary = v._figs[_hero]
	match now:
		"aberta":
			v._subjects = [v._figs[0], v._figs[1], v._ref_fig]
		"socorro":
			v._subjects = [v._figs[1 - _hero]]
			_include([st.doctor, st.coaches[1 - _hero] if 1 - _hero < st.coaches.size() else null])
		"abraco", "turma":
			v._subjects = [hero]
			_include([st.coaches[_hero] if _hero < st.coaches.size() else null, aide(_hero)])
		_:
			v._subjects = [hero]


## Quem também está em cena e não some da frente da lente. `_guest` refaria a pose do palco: aqui só se consulta.
func _include(people: Array) -> void:
	for who: Variant in people:
		if who != null and v._cast.has(who):
			v._subjects.append(v._cast[who])


func lens(dt: float, cut: bool) -> void:
	if _shots.is_empty():
		return
	var n := _shot_index()
	if n != _last:
		_last = n
		# O primeiro plano da parada é a câmera que já estava no ar.
		cut = not joins()
		v._snap = false
	var fig: Dictionary = v._figs[_hero]
	var p: PackedVector3Array = fig.spots[0] if fig.has("spots") else Steady.points(fig)
	var u: float = fig.rig.height_k
	var mid := p[P.HIP] * FLAT
	var narrow := aspect() < 0.8
	var since := clock - float(_shots[n][0])
	lamp({"aberta": 0.0, "socorro": 0.7}.get(String(_shots[n][1]), 1.0))
	match String(_shots[n][1]):
		"aberta":
			if _mode == "vivo":
				_lens_stop(p, u, dt, narrow)
			else:
				_lens_run(p, u, dt, cut, narrow)
		"frente":
			_lens_front(p, u, dt, cut, narrow)
		"abraco":
			_lens_hug(p, u, dt, cut, narrow)
		"socorro":
			_lens_aid(since, dt, cut, narrow)
		"grade":
			_lens_perch(p, u, dt, cut, narrow)
		_:
			v._cam.fov = 30.0
			if cut:
				_yaw = Actor.yaw_of(-_spot) + 0.10 * _side
			_yaw -= dt * 0.018 * _side
			var right := (-_spot).normalized().cross(Vector3.UP)
			var list := PackedVector3Array([p[P.HEAD] + Vector3.UP * 1.1 * u, _spot + Vector3.UP * 2.5 * u])
			for z: float in [-1.0, 1.0]:
				list.append(_spot + right * z * (1.5 if narrow else 2.7) * u + Vector3.UP * 5.5 * u)
			shoot(list, _spot + Vector3.UP * 5.1 * u, eye(_yaw, -0.01), 0.25 * u, 4.0, dt, cut, 8.0, 1.4)


## O plano da luta abre devagar: cabem quem caiu, o X do árbitro e quem sai comemorando. Não há corte.
func _lens_stop(p: PackedVector3Array, u: float, dt: float, narrow: bool) -> void:
	if clock <= dt * 1.5:
		_yaw = Actor.yaw_of(v._cam_pos - v._cam_look)
	var h := Steady.points(v._figs[1 - _hero])
	var list := PackedVector3Array([h[P.HEAD], h[P.HIP], h[P.AN], h[P.AN + 1]])
	var low := (h[P.HIP] + h[P.NECK]) * 0.5 * FLAT
	var wide := low
	if not v._ref_fig.is_empty():
		var f := Steady.points(v._ref_fig)
		if f.size() == P.COUNT:
			list.append_array(PackedVector3Array([f[P.HEAD] + Vector3.UP * 2.2 * u, f[P.AN], f[P.AN + 1]]))
			wide = wide.lerp(f[P.HIP] * FLAT, 0.4)
	var run := p[P.HIP] * FLAT
	# O quadro abre para caber quem corre, já contando com onde ele vai estar. Em pé, no telefone, fica com o árbitro.
	if not narrow:
		var next := foot(_wide, v._figs[_hero].rig, minf(clock + 0.5, _wide.at + _wide.span)) if _wide != null else run
		list.append_array(PackedVector3Array([p[P.HEAD] + Vector3.UP * 1.2 * u, p[P.AN], p[P.AN + 1], next, next + Vector3.UP * 7.4 * u]))
		wide = wide.lerp(run.lerp(next, 0.6), 0.5)
	v._cam.fov = lerpf(v._cam.fov, 38.0, 1.0 - exp(-3.0 * dt))
	shoot(list, wide + Vector3.UP * 3.5 * u, eye(_yaw, 0.10), 0.9 * u, 5.0, dt, false, 17.0, 0.5)


## Nos cartões a festa dele ganha um plano só para ela: de corpo inteiro, na frente do caminho.
func _lens_run(p: PackedVector3Array, u: float, dt: float, cut: bool, narrow: bool) -> void:
	var mid := p[P.HIP] * FLAT
	if cut:
		_yaw = Actor.yaw_of(-foot(_wide, v._figs[_hero].rig, _wide.at)) + 0.25 * _side
	v._cam.fov = 34.0
	# A lente anda na frente de quem corre: senão o rosto encosta na borda.
	var r: Rig2D = v._figs[_hero].rig
	var lead := foot(_wide, r, minf(clock + 0.24, _wide.at + _wide.span)) - foot(_wide, r, clock)
	var list := p.duplicate()
	list.append(p[P.HEAD] + Vector3.UP * 0.9 * u)
	list.append(p[P.HEAD] + Vector3.UP * 0.9 * u + lead)
	shoot(list, mid + lead * 0.85 + Vector3.UP * (4.0 if not narrow else 4.3) * u, eye(_yaw, 0.0), 0.5 * u, 6.0, dt, cut, 11.0)


## Câmera na mão, dentro da jaula, a dois metros dele: da cintura para cima, com a casa acesa atrás.
func _lens_front(p: PackedVector3Array, u: float, dt: float, cut: bool, narrow: bool) -> void:
	var mid := p[P.HIP] * FLAT
	if cut:
		_yaw = Actor.yaw_of(_front.where.basis * mean_chest(_front)) if _name != "chora" else Actor.yaw_of(-_spot)
	v._cam.fov = 36.0
	_yaw += dt * 0.035 * -_side
	var low := 2.7 if _name != "chora" else 0.6
	var list := PackedVector3Array([p[P.HEAD] + Vector3.UP * 0.75 * u, mid + Vector3.UP * low * u, p[P.EL], p[P.EL + 1]])
	if not narrow:
		for s in 2:
			list.append(p[P.WR + s].lerp(p[P.EL + s], 0.35))
	else:
		v._cam.fov = 44.0
	var high := clampf(p[P.HEAD].y / u - 0.85, 2.6, 5.9)
	shoot(list, mid + Vector3.UP * high * u, eye(_yaw, 0.0), 0.35 * u, 3.4, dt, cut, 8.4, 1.8)


## Por cima do ombro do técnico: o rosto dele, as costas do outro e o segundo atrás.
func _lens_hug(p: PackedVector3Array, u: float, dt: float, cut: bool, narrow: bool) -> void:
	if cut:
		_yaw = Actor.yaw_of(-_spot) - 0.06
	_yaw += dt * 0.03
	v._cam.fov = 34.0 if not narrow else 42.0
	var right := (-_spot).normalized().cross(Vector3.UP)
	var wide := 1.05 if narrow else 2.0
	var list := PackedVector3Array([p[P.HEAD] + Vector3.UP * 0.75 * u, _spot + Vector3.UP * 3.3 * u,
		_spot + right * wide * u + Vector3.UP * 5.2 * u, _spot - right * wide * u + Vector3.UP * 5.2 * u])
	shoot(list, _spot + Vector3.UP * 5.45 * u, eye(_yaw, 0.0), 0.2 * u, 3.0, dt, cut, 7.6, 1.8)


## Perto da lona, do lado livre: o rosto de quem caiu, o médico debruçado e o técnico.
func _lens_aid(since: float, dt: float, cut: bool, narrow: bool) -> void:
	var h: PackedVector3Array = Steady.points(v._figs[1 - _hero])
	var u: float = v._figs[1 - _hero].rig.height_k
	var near: Vector3 = _aid.near
	var axis: Vector3 = _aid.axis
	if cut:
		_yaw = Actor.yaw_of((near + axis * (0.42 if not _aid.sat else 0.0)).normalized()) + (0.30 if _aid.sat else 0.0)
	_yaw += dt * 0.022
	v._cam.fov = 33.0 if not narrow else 44.0
	var head := h[P.HEAD]
	var chest := h[P.NECK].lerp(h[P.HIP], 0.4)
	var look := head.lerp(chest, 0.55) * FLAT + Vector3.UP * (1.95 if not _aid.sat else 2.4) * u - near * 0.8 * u
	var list := PackedVector3Array([head - axis * 0.5 * u - Vector3.UP * 0.3 * u, chest, look + Vector3.UP * 2.1 * u])
	for who: Rig2D in [v.brain.doctor, v.brain.coaches[1 - _hero] if 1 - _hero < v.brain.coaches.size() else null]:
		if who != null and v._cast.has(who) and (v._cast[who] as Dictionary).has("frame_head") and not narrow:
			list.append((v._cast[who].frame_head as Vector3) + Vector3.UP * 0.35 * u)
	shoot(list, look, eye(_yaw, 0.17 - 0.02 * since), 0.25 * u, 2.6, dt, cut, 8.0, 1.2)


## De dentro do octógono, baixo, com a arquibancada e as luzes atrás dele.
func _lens_perch(p: PackedVector3Array, u: float, dt: float, cut: bool, narrow: bool) -> void:
	var out: Vector3 = _perch.out
	var along: Vector3 = _perch.along
	if cut:
		_yaw = Actor.yaw_of(-out + along * 0.42)
	_yaw += dt * 0.035 * _side
	v._cam.fov = 30.0
	var seat: Vector3 = _perch.seat
	var look := seat + Vector3.UP * (1.1 if not narrow else 0.6) * u
	var list := PackedVector3Array([p[P.HEAD] + Vector3.UP * 1.1 * u, p[P.KN], p[P.KN + 1]])
	if not narrow:
		list.append_array(PackedVector3Array([p[P.WR], p[P.WR + 1]]))
	shoot(list, look, eye(_yaw, -0.22), 0.35 * u, 4.0, dt, cut, 9.0, 1.2)
