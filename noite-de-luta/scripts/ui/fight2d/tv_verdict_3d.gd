extends "res://scripts/ui/fight2d/tv_scene_3d.gd"
## O anúncio do vencedor (4.63): árbitro no meio segurando os dois punhos, a equipe de cada um atrás, o locutor lendo na
## frente. A câmera procura quem espera, e no nome o braço sobe, um desaba e o outro explode. No título, o dirigente fecha o
## cinturão na cintura do campeão. Vale no MMA e no boxe; o roteiro e os segundos são de `tv_verdict.gd`.
const Script3 := preload("res://scripts/ui/fight2d/tv_verdict.gd")

## Do árbitro a cada atleta, em alturas de cabeça.
const APART := 2.52
const TENSE := [0.10, 0.02, 0.10, 0.50, 0.30, 0.0]
const CRUSHED := [0.55, 0.06, 0.05, 0.70, 0.35, 0.0]

var _t := 0.0
var _call := 1.0
var _shot := ""
var _last := ""
var _in := 0.0
var _out := 1.0
var _side := 1.0
## Quem está à esquerda da imagem.
var _left := 0


func begin() -> void:
	var st := v.brain
	_side = 1.0 if hash([st._fgt[0].id, st._fgt[1].id, "anuncio"]) % 2 == 0 else -1.0
	_left = 0 if st.rigs[0].px <= st.rigs[1].px else 1
	_last = ""


func _read() -> void:
	var script: Dictionary = v.brain._verdict
	_t = maxf(0.0, v.brain.verdict_time())
	_call = float(script.call)
	clock = _t
	var from := 0.0
	_out = float(script.done)
	var list: Array = (script.shots as Array).duplicate()
	list.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for e: Array in list:
		if _t >= float(e[0]) - 0.0001:
			_shot = e[1]
			from = float(e[0])
	for e: Array in list:
		if float(e[0]) > from + 0.0001:
			_out = float(e[0])
			break
	_in = _t - from
	_out -= from


# --- Gente ----------------------------------------------------------------------------------

func _sgn(i: int) -> float:
	return -1.0 if i == _left else 1.0


func _spot(i: int) -> Vector3:
	return Vector3(_sgn(i) * APART * (v._figs[i].rig as Rig2D).height_k, 0, 0.15)


## De 0 a 1 depois do nome.
func _up(delay := 0.0, span := 0.45) -> float:
	return smoothstep(_call + delay, _call + delay + span, _t)


func cue() -> String:
	return _shot


func play() -> void:
	_read()
	var looks: Array[Look] = [null, null]
	for i in 2:
		looks[i] = _athlete(i)
	_referee(looks)
	for i in 2:
		wear(v._figs[i], looks[i])
	_belts()


## Esperando o nome: o corpo é de gente gravada parada, a cabeça e os olhos são do jeito de cada um.
func _athlete(i: int) -> Look:
	var st := v.brain
	var fig: Dictionary = v._figs[i]
	fig.root.visible = true
	var r: Rig2D = fig.rig
	var u := r.height_k
	var won := i == st._winner
	var draw := st._winner < 0
	var look := idle(fig, _spot(i), 90.0 + 9.0 * _sgn(i), Cena3D.WAITS[posmod(i * 2 + int(_side), 4)], clock + 3.1 * i, 0.55, 0.12, false)
	var c := P.chest_of(look.p)
	var kind := String(r.manner.get("cele", ""))
	var front: Vector3 = look.p[P.HEAD] + Vector3(0, 0, 12.0)
	look.palms = Vector2(0.15, 0.15)
	look.mood = face_of(TENSE, 0.03 + 0.03 * sin(clock * 2.3 + i), wink(i * 1.7))
	match kind:
		"humilde":
			# De cabeça baixa, os olhos fechados, mexendo os lábios.
			watch(look, front - Vector3.UP * 7.5, 0.85)
			look.mood = face_of(TENSE, 0.14 * absf(sin(clock * 5.1)), 0.92)
		"frio":
			watch(look, front - Vector3.UP * 0.4, 0.9)
			look.mood = face_of(COLD, 0.02, wink(i * 1.7))
		"show", "guerra":
			# Não para quieto: balança de um pé para o outro e procura a equipe com os olhos.
			var bob := 0.5 + 0.5 * sin(clock * 5.2 + i)
			squat(look, r, 0.16 * bob)
			watch(look, front + Vector3(5.0 * sin(clock * 0.9 + i), 0.5, 0), 0.7)
		_:
			var down := smoothstep(0.35, 0.6, 0.5 + 0.5 * sin(clock * 0.8 + i * 2.0))
			watch(look, front + Vector3(0, -5.5 * down, 0), 0.8)
	if _t < _call or draw and _t < _call + 0.15:
		return look
	var hit := _up(0.05, 0.35)
	if draw:
		watch(look, front - Vector3.UP * 4.0, 0.8 * hit)
		look.mood = face_of(CRUSHED, 0.10, hit * 0.6)
		lean(look.p, c.z, -0.06 * hit)
		return look
	if won:
		_wins(look, r, kind, hit)
	else:
		# O queixo cai no peito, o ar sai. Depois ele respira, levanta a cabeça e aplaude quem ganhou.
		var back := _up(2.3, 0.9)
		lean(look.p, c.z, -0.15 * hit * (1.0 - back * 0.7))
		watch(look, front - Vector3.UP * 9.5, 0.95 * hit * (1.0 - back))
		look.mood = face_of(CRUSHED, 0.12 * hit, maxf(0.9 * hit * (1.0 - back), wink(0.4)))
		if back > 0.0:
			watch(look, seen(v._figs[st._winner]).p[P.HEAD], 0.8 * back)
			if kind != "guerra":
				var clap := absf(sin(clock * 11.0))
				var meet := look.p[P.NECK] + (c.x * 1.35 - c.y * 0.75) * u
				for s in 2:
					var z := 1.0 if s == 0 else -1.0
					Actor.reach(look.p, r, s, look.p[P.WR + s].lerp(meet + c.z * z * (0.30 + 0.34 * clap) * u, back), c.z * z * 0.7 - Vector3.UP)
				look.palms = Vector2(0.9, 0.9)
	return look


## O nome é o dele. O braço de dentro é do árbitro; o de fora, o rosto e as pernas contam quem ele é.
func _wins(look: Look, r: Rig2D, kind: String, hit: float) -> void:
	var u := r.height_k
	var t := _t - _call
	var c := P.chest_of(look.p)
	var out := _outer(v.brain._winner)
	var z := 1.0 if out == 0 else -1.0
	var shoulder := look.p[P.SH + out]
	look.palms = Vector2(0.05, 0.05)
	match kind:
		"humilde":
			# A mão vai ao rosto, os olhos fecham. Ele quase não acredita.
			var face := look.p[P.HEAD] + (look.eyes * 0.72 - Vector3.UP * 0.05) * u
			Actor.reach(look.p, r, out, look.p[P.WR + out].lerp(face - look.eyes * 0.15 * u - Vector3.UP * 0.55 * u, hit), c.z * z * 0.9 - Vector3.UP * 0.5)
			look.mood = face_of(MOVED, 0.30 * hit)
			look.crown = (Vector3.UP - c.x * 0.20 * hit).normalized()
			if out == 0:
				look.palms.x = 0.9
			else:
				look.palms.y = 0.9
		"frio":
			look.mood = face_of([0.05, 0.02, 0.0, 0.15, 0.20, 0.35], 0.03, wink(0.3))
			Actor.reach(look.p, r, out, look.p[P.WR + out].lerp(shoulder + (c.x * 0.75 + c.y * 0.55 + c.z * z * 0.35) * u, smoothstep(0.5, 0.9, t) * (1.0 - smoothstep(1.6, 2.1, t))), c.z * z - Vector3.UP * 0.4)
		_:
			# Dois saltos no lugar, o punho de fora no alto e o grito para a equipe.
			var hop := 0.0
			for start: float in [0.10, 0.66]:
				hop = maxf(hop, sin(PI * clampf((t - start) / 0.40, 0.0, 1.0)) * (1.0 if start < 0.5 else 0.7))
			squat(look, r, 0.34 * maxf(sin(PI * clampf((t + 0.06) / 0.22, 0.0, 1.0)), sin(PI * clampf((t - 0.50) / 0.20, 0.0, 1.0))))
			move(look.p, Vector3.UP * 0.62 * u * hop)
			shoulder = look.p[P.SH + out]
			var pump := 0.16 * sin(t * 13.0) * (1.0 - smoothstep(1.4, 2.2, t))
			Actor.reach(look.p, r, out, look.p[P.WR + out].lerp(shoulder + (Vector3.UP * (1.85 + pump) + c.z * z * 0.55 + c.x * 0.30) * u, hit), c.z * z + c.x * 0.2)
			look.mood = face_of(ROAR if kind in ["show", "guerra"] else GLAD, (0.55 + 0.40 * absf(sin(t * 3.1))) * hit)
			look.crown = (Vector3.UP - c.x * 0.26 * hit).normalized()
			look.eyes = turn(look.eyes, (c.x + Vector3.UP * 0.55).normalized(), hit * 0.8)


## O braço de fora (0 direito, 1 esquerdo): quem está à esquerda da imagem tem o árbitro à esquerda do próprio corpo.
func _outer(i: int) -> int:
	return 0 if _sgn(i) < 0.0 else 1


## As duas mãos dele nos dois punhos; no nome, uma sobe e a outra solta.
func _referee(looks: Array[Look]) -> void:
	var fig := v._ref_fig
	if fig.is_empty():
		return
	v._pose_fighter(fig, -v._ref_back)
	fig.root.visible = true
	var st := v.brain
	var r: Rig2D = fig.rig
	var u := r.height_k
	# No cinturão ele sai da frente: o lugar é do campeão e do dirigente.
	if _shot == "cinta":
		wear(fig, stand(fig, Vector3(-_sgn(st._winner) * 3.9, 0, -2.6), _spot(st._winner), "fala_calma", 1.0))
		return
	var look := idle(fig, Vector3(0, 0, -0.30), 90.0, "fala_calma", clock, 0.6, 0.1, false)
	settle_head(look.p, Vector3.RIGHT, 0.0)
	for i in 2:
		var mine := 0 if _sgn(i) < 0.0 else 1
		var arm := 1 - _outer(i)
		var him := looks[i]
		var hr: Rig2D = v._figs[i].rig
		var hu := hr.height_k
		var c := P.chest_of(him.p)
		var z := 1.0 if arm == 0 else -1.0
		var won := i == st._winner
		var lift := _up(0.0, 0.42) if won else (_up(0.05, 0.4) if st._winner < 0 else 0.0)
		var free := 0.0 if won or st._winner < 0 else _up(0.0, 0.5)
		# Embaixo, o punho do atleta fica à frente da coxa, na mão do árbitro; no alto, os dois braços esticam juntos.
		var low := him.p[P.SH + arm] + (c.z * z * 0.56 - Vector3.UP * 1.66 + c.x * 0.40) * hu
		var toward := Vector3(-_sgn(i), 0, 0)
		var high := him.p[P.SH + arm] + (Vector3.UP * 1.88 + toward * 0.52 + c.x * 0.15) * hu
		var held := low.lerp(high, lift)
		if free > 0.0:
			held = held.lerp(him.p[P.SH + arm] + (c.z * z * 0.22 - Vector3.UP * 1.9 + c.x * 0.12) * hu, free)
		Actor.reach(him.p, hr, arm, held, (c.z * z * 0.10 - c.x).lerp(toward * 0.9 + Vector3.BACK * 0.2, lift))
		# A mão dele fecha logo acima da luva.
		var wrist: Vector3 = him.p[P.WR + arm]
		var sleeve := (him.p[P.EL + arm] - wrist).normalized()
		var shoulder := look.p[P.SH + mine]
		var grip := wrist + sleeve * 0.34 * hu
		var goal := grip + (shoulder - grip).normalized() * 0.52 * u
		if free > 0.0:
			var mc := P.chest_of(look.p)
			var mz := 1.0 if mine == 0 else -1.0
			goal = goal.lerp(shoulder + (mc.z * mz * 0.26 - Vector3.UP * 1.85 + mc.x * 0.10) * u, free)
		Actor.reach(look.p, r, mine, goal, Vector3(-signf(shoulder.x) * 0.10, -0.45, -1.0).lerp(Vector3(signf(shoulder.x), 0.1, -0.2), lift))
	look.palms = Vector2(0.10, 0.10)
	var gaze := Vector3(0, look.p[P.HEAD].y, 12.0)
	if st._winner >= 0:
		gaze = gaze.lerp(looks[st._winner].p[P.HEAD], 0.8 * _up(0.0, 0.5))
	watch(look, gaze, 0.8)
	look.mood = face_of([0.0, 0.0, 0.0, 0.12, 0.05, 0.05], 0.03, wink(0.7))
	wear(fig, look)


# --- Cinturão -------------------------------------------------------------------------------

## O dirigente vem por trás com o cinturão aberto, encosta a placa na barriga, leva as pontas pela cintura, fecha nas costas e
## sai para o lado aplaudindo. As mãos dele andam pelo couro do começo ao fim.
func _belts() -> void:
	var st := v.brain
	if not st._ann_belt or st._winner < 0:
		return
	var champ: Dictionary = v._figs[st._winner]
	var prop: BeltProp = v.belt_of(champ)
	if prop == null or st.promoter == null:
		return
	var boss := v._guest(st.promoter, -1.0)
	var r: Rig2D = boss.rig
	var u := r.height_k
	var body: Human3D = champ.body
	var fig_back: Transform3D = champ.root.transform.affine_inverse()
	if _shot != "cinta":
		# Espera atrás dos três com o cinturão estendido nas mãos.
		var look := idle(boss, Vector3(-_sgn(st._winner) * 0.9, 0, -3.4), 90.0, "fala_calma", clock, 0.5, 0.2, false)
		var c := P.chest_of(look.p)
		for s in 2:
			var z := 1.0 if s == 0 else -1.0
			Actor.reach(look.p, r, s, look.p[P.NECK] + (c.x * 1.05 - c.y * 1.20 + c.z * z * 0.78) * u, c.z * z * 0.8 - Vector3.UP)
		look.palms = Vector2(0.15, 0.15)
		watch(look, Vector3(0, 6.2, 6.0), 0.8)
		look.mood = face_of([0.0, 0.0, 0.0, 0.05, 0.10, 0.30], 0.03, wink(1.1))
		wear(boss, look)
		prop.put(prop.hands(fig_back * BeltProp.palm(boss.body, 0), fig_back * BeltProp.palm(boss.body, 1), Vector3.UP, fig_back.basis * c.x))
		return
	var look := _crowned(champ)
	wear(champ, look)
	var c := P.chest_of(look.p)
	var close := smoothstep(0.25, 1.75, _in)
	var hip: Vector3 = look.p[P.HIP]
	var flank := _sgn(st._winner)
	# A placa já chega na barriga; as pontas dão a volta na cintura e fecham nas costas, sempre nas mãos de quem está atrás.
	var line := prop.waist(body) if close >= 1.0 else prop.wrap(body, close)
	var place: Transform3D = champ.root.transform
	# Atrás dele, com a cabeça de lado para ver o fecho. Fechado, dá um passo para o lado de fora e aplaude.
	var off := smoothstep(2.05, 3.0, _in)
	var behind := (hip - c.x * 1.50 * u) * FLAT + c.z * 0.34 * flank * u
	var aside := (hip - c.x * 1.05 * u) * FLAT + Vector3(flank * 2.15 * u, 0, 0)
	var facing := Actor.yaw_of(c.x.lerp((hip - aside) * FLAT, 0.35 * off))
	var boss_look := idle(boss, behind.lerp(aside, off), rad_to_deg(facing), "fala_calma", clock, 0.5, 0.2, false)
	var bc := P.chest_of(boss_look.p)
	var work := 1.0 - smoothstep(1.85, 2.45, _in)
	lean(boss_look.p, bc.z, -0.26 * work)
	lean(boss_look.p, bc.x, 0.10 * flank * work)
	if line != null:
		# As mãos correm pelo couro: seguram perto da placa na frente e chegam às pontas quando ele fecha.
		var n := (Belt3D.N / 2) * lerpf(0.56, 0.90, close)
		for s in 2:
			var z := 1.0 if s == 0 else -1.0
			var spots: Array[Vector3] = []
			for dir: float in [1.0, -1.0]:
				var at := clampf(Belt3D.N / 2 + n * dir, 0.0, Belt3D.N - 1.0)
				var k := mini(int(at), Belt3D.N - 2)
				spots.append(place * (line.path[k] as Vector3).lerp(line.path[k + 1], at - k))
			var hold := spots[0] if (spots[0] - spots[1]).dot(bc.z * z) > 0.0 else spots[1]
			var shoulder := boss_look.p[P.SH + s]
			# O braço passa por fora da cintura, e não por dentro dela: a mão fica do lado de fora do couro.
			var out := ((hold - hip) * FLAT).normalized()
			hold += out * 0.12 * u + (shoulder - hold).normalized() * 0.20 * u
			Actor.reach(boss_look.p, r, s, boss_look.p[P.WR + s].lerp(hold, work), bc.z * z * 0.95 - Vector3.UP * 0.35)
	clap(boss_look, r, clock, smoothstep(2.6, 3.0, _in))
	if work > 0.5:
		boss_look.palms = Vector2(0.15, 0.15)
	watch(boss_look, hip.lerp(look.p[P.HEAD], 1.0 - work), 0.9)
	boss_look.mood = face_of([0.05, 0.1, 0.0, 0.05, 0.15, 0.55], 0.06, wink(1.1))
	wear(boss, boss_look)
	prop.put(line)


## O campeão abre os braços para o cinturão entrar, olha a placa, bate nela e grita para a casa inteira.
func _crowned(champ: Dictionary) -> Look:
	var st := v.brain
	var r: Rig2D = champ.rig
	var u := r.height_k
	var at := Vector3(_sgn(st._winner) * 0.35, 0, 0.3)
	var look := idle(champ, at, 90.0, Cena3D.WAITS[1], clock, 0.6, 0.12, false)
	settle_head(look.p, Vector3.RIGHT, at.x)
	var c := P.chest_of(look.p)
	var kind := String(r.manner.get("cele", ""))
	var loose := 1.0 - smoothstep(1.75, 2.25, _in)
	var tap := smoothstep(1.95, 2.45, _in) * (1.0 - smoothstep(3.3, 3.8, _in))
	var high := smoothstep(3.4, 4.1, _in)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		# Braços abertos e dobrados, as mãos na altura do ombro: a cintura fica livre para quem fecha o cinturão.
		var wide := look.p[P.SH + s] + (c.z * z * 1.10 + Vector3.UP * (0.25 + 0.04 * sin(clock * 2.2)) + c.x * 0.95) * u
		var plate := look.p[P.HIP] + (Vector3.UP * (0.45 + 0.05 * sin(clock * 9.0 + s)) + c.x * 1.05 + c.z * z * 0.46) * u
		var up := look.p[P.SH + s] + (Vector3.UP * (1.80 + 0.08 * sin(clock * 6.0 + s * 2.0)) + c.z * z * 0.72 + c.x * 0.25) * u
		var goal := look.p[P.WR + s].lerp(wide, loose).lerp(plate, tap)
		if kind != "humilde" or s == 0:
			goal = goal.lerp(up, high)
		Actor.reach(look.p, r, s, goal, c.z * z * 0.9 - Vector3.UP * lerpf(0.4, 0.75, loose))
	look.palms = Vector2(0.55, 0.55).lerp(Vector2(0.05, 0.05), high)
	var down := smoothstep(0.4, 1.0, _in) * (1.0 - 0.7 * smoothstep(1.3, 1.7, _in) + 0.7 * smoothstep(2.0, 2.4, _in)) * (1.0 - smoothstep(3.0, 3.5, _in))
	watch(look, look.p[P.HEAD] + Vector3(0, -7.0 * down + 2.5 * high, 7.0), 0.9)
	var base: Array = MOVED if kind == "humilde" else (GLAD if kind == "frio" else ROAR)
	look.mood = face_of(GLAD, 0.20, wink(0.5)) if high < 0.5 else face_of(base, 0.55 + 0.35 * absf(sin(_in * 2.9)) if kind != "humilde" else 0.25)
	look.crown = (Vector3.UP - c.x * 0.22 * high).normalized()
	return look


# --- Convidados -----------------------------------------------------------------------------

func cast() -> void:
	v._scene = "cena"
	var st := v.brain
	var solo := _solo()
	v._subjects = [v._figs[0], v._figs[1]] if solo < 0 else [v._figs[solo]]
	if solo < 0 and not v._ref_fig.is_empty():
		v._subjects.append(v._ref_fig)
	if v._cast.has(st.doctor):
		v._cast[st.doctor].root.visible = false
	for i in 2:
		_team(i)
	if st.announcer != null:
		var host := v._guest(st.announcer, 0.0)
		if _shot == "ficha":
			v._subjects = [host]
		# De lado para os três, meio passo à frente: o microfone numa mão, a papeleta na outra.
		if _shot in ["fila", "ficha", "erguido", "empate"]:
			var at := Vector3(-_side * 5.1, 0, 2.3)
			var heat := _up(0.0, 0.3) * (1.0 - smoothstep(_call + 2.2, _call + 2.9, _t))
			announce(host, at, 90.0 + _side * 24.0, clock, "fala_calma", heat, st.ring_voice.jaw(st._rt))
		else:
			host.root.visible = false
	var head := Vector3.UP * 4.0
	if solo >= 0:
		head = head_of(v._figs[solo]) - Vector3.UP * 2.0
	if _shot == "cinta":
		v.cues.belt(clampf(_in / maxf(0.5, _out), 0.0, 1.0), head_of(v._figs[st._winner]) - Vector3.UP * 2.6)
	elif _shot == "erguido":
		v.cues.celebrate(clampf(_in / maxf(0.5, _out), 0.0, 1.0), _spot(st._winner) + Vector3.UP * 5.0, 1.0)
	elif _t < _call:
		v.cues.focus(clampf(_t / maxf(0.5, _call), 0.0, 1.0), head if solo >= 0 else Vector3(0, 4.0, 0))


## Quem está sozinho no quadro, ou -1.
func _solo() -> int:
	match _shot:
		"tenso_0":
			return 0
		"tenso_1":
			return 1
		"derrota":
			return 1 - v.brain._winner
		"cinta":
			return v.brain._winner
	return -1


## O técnico e o auxiliar atrás do atleta: mãos na cabeça, abraço, ou o silêncio do outro lado.
func _team(i: int) -> void:
	var st := v.brain
	var won := i == st._winner
	if _shot == "cinta" and not won:
		return
	for n in 2:
		var rig: Rig2D = st.coaches[i] if n == 0 and i < st.coaches.size() else v._tv.extra(i)
		if rig == null:
			continue
		var fig: Dictionary = v._guest(rig, -2.0)
		var r: Rig2D = fig.rig
		var u := r.height_k
		var at := Vector3(_sgn(i) * (3.2 + 2.2 * n), 0, -3.5 - 0.5 * n)
		if _shot == "cinta":
			at = Vector3(_sgn(i) * 0.35 + (2.9 if n == 0 else -2.9), 0, -3.4)
		var look := stand(fig, at, Vector3(0, 0, 9.0), "fala_calma" if n == 0 else "fala_outro", i * 1.9 + n, 0.25)
		var c := P.chest_of(look.p)
		var go := _up(0.08 + 0.1 * n, 0.3) if won else 0.0
		if won and go > 0.0:
			var t := _t - _call
			var hop := maxf(0.0, sin(t * 7.0 + n * 1.3)) * (1.0 - smoothstep(1.8, 3.0, t)) * go
			move(look.p, Vector3.UP * 0.32 * u * hop)
			for s in 2:
				var z := 1.0 if s == 0 else -1.0
				Actor.reach(look.p, r, s, look.p[P.WR + s].lerp(look.p[P.SH + s] + (Vector3.UP * 1.75 + c.z * z * 0.5 + c.x * 0.3) * u, go), c.z * z + c.x * 0.2)
			look.mood = face_of(ROAR, 0.5 + 0.4 * absf(sin(t * 4.0 + n)))
		elif not won and st._winner >= 0 and _t > _call:
			watch(look, look.p[P.HEAD] + Vector3(0, -7.0, 6.0), 0.9 * _up(0.1, 0.5))
			look.mood = face_of(CRUSHED, 0.05, wink(n * 1.3))
			if n == 0:
				# As mãos na cintura: a conta que ele fazia era outra.
				for s in 2:
					var z := 1.0 if s == 0 else -1.0
					Actor.reach(look.p, r, s, look.p[P.WR + s].lerp(look.p[P.HIP] + (c.z * z * 0.78 + Vector3.UP * 0.35) * u, _up(0.2, 0.5)), c.z * z * 1.2 - c.x * 0.4)
		else:
			# Braços cruzados na frente do corpo, sem piscar.
			for s in 2:
				var z := 1.0 if s == 0 else -1.0
				Actor.reach(look.p, r, s, look.p[P.NECK] + (c.x * (0.72 + 0.10 * s) - c.y * (1.10 + 0.12 * s) - c.z * z * 0.25) * u, c.z * z * 0.9 - Vector3.UP * 0.7)
			look.mood = face_of(FOCUS, 0.03, wink(i * 1.1 + n))
		wear(fig, look)


# --- Câmera ---------------------------------------------------------------------------------

func lens(dt: float, cut: bool) -> void:
	if _shot != _last:
		_last = _shot
		cut = true
	var narrow := aspect() < 0.8
	match _shot:
		"ficha":
			_lens_host(dt, cut, narrow)
		"tenso_0", "tenso_1":
			_lens_face(_solo(), dt, cut, narrow, 0.34, 1.05)
		"derrota":
			_lens_face(_solo(), dt, cut, narrow, -0.42, 1.55)
		"tres":
			_lens_three(dt, cut, narrow)
		"cinta":
			_lens_belt(dt, cut, narrow)
		"erguido":
			_lens_raise(dt, cut, narrow)
		_:
			_lens_line(dt, cut, narrow)


## Os três de frente, da coxa para cima, com a câmera chegando devagar.
func _lens_line(dt: float, cut: bool, narrow: bool) -> void:
	var list := PackedVector3Array()
	var tall := 0.0
	for i in 2:
		var p := seen(v._figs[i]).p
		var u: float = v._figs[i].rig.height_k
		tall = maxf(tall, p[P.HEAD].y + 0.8 * u)
		list.append_array(PackedVector3Array([p[P.EL + _outer(i)] + Vector3(_sgn(i) * 0.15, 0, 0), p[P.HEAD] + Vector3.UP * 0.8 * u]))
	var push := smoothstep(0.0, maxf(2.0, _out), _in)
	var low := lerpf(1.9, 2.9, push) if not narrow else 1.2
	list.append(Vector3(0, low, 0))
	if _shot == "empate":
		list.append(Vector3(0, tall + 1.6, 0))
	var aim := Vector3(0, (tall + low) * 0.5, 0)
	var from := eye(PI * 0.5 + (0.13 - 0.05 * push) * _side, -0.015)
	frame_in(list, aim, from, lerpf(0.9, 0.25, push), 25.0, 15.0)
	shoot(list, aim, from, lerpf(0.9, 0.25, push), 4.0, dt, cut, 9.0)


func _lens_host(dt: float, cut: bool, narrow: bool) -> void:
	var fig: Dictionary = v._cast.get(v.brain.announcer, {})
	if fig.is_empty() or not fig.has("spots"):
		_lens_line(dt, cut, narrow)
		return
	var p := seen(fig).p
	var u: float = fig.rig.height_k
	var mid := p[P.HIP] * FLAT
	_yaw = PI * 0.5 + (0.40 - 0.03 * _in) * _side
	var list := PackedVector3Array([p[P.HEAD] + Vector3.UP * 0.75 * u, p[P.EL], p[P.EL + 1], mid + Vector3.UP * (2.9 if not narrow else 1.9) * u])
	frame_in(list, mid + Vector3.UP * 5.1 * u, eye(_yaw, -0.01), 0.35 * u, 23.0, 13.5)
	shoot(list, mid + Vector3.UP * 5.1 * u, eye(_yaw, -0.01), 0.35 * u, 4.0, dt, cut, 8.0)


## O rosto de quem espera, com a equipe desfocada atrás.
func _lens_face(i: int, dt: float, cut: bool, narrow: bool, lean_to: float, half: float) -> void:
	var p := seen(v._figs[i]).p
	var u: float = v._figs[i].rig.height_k
	var head := p[P.HEAD]
	# De fora para dentro: o árbitro não entra na frente.
	_yaw = PI * 0.5 - _sgn(i) * (lean_to - 0.05 * _in)
	var across := eye(_yaw, 0.0).cross(Vector3.UP)
	var wide := half if not narrow else half * 0.62
	var aim := head - Vector3.UP * 0.20 * u
	var list := PackedVector3Array([head + Vector3.UP * 0.75 * u, head - Vector3.UP * 1.15 * u, aim + across * wide * u, aim - across * wide * u])
	v._cam.fov = 17.0
	shoot(list, aim, eye(_yaw, -0.02), 0.1 * u, 5.5, dt, cut, 7.0, 0.8)


## Os três rostos em profundidade, de lado, com a câmera apertando: a última nota decide.
func _lens_three(dt: float, cut: bool, narrow: bool) -> void:
	var near := 0 if _sgn(0) * _side > 0.0 else 1
	var list := PackedVector3Array()
	var aim := Vector3.ZERO
	var heads: Array[Vector3] = [seen(v._figs[near]).p[P.HEAD], seen(v._figs[1 - near]).p[P.HEAD]]
	if not v._ref_fig.is_empty():
		heads.append(seen(v._ref_fig).p[P.HEAD])
	var push := smoothstep(0.0, maxf(2.0, _out), _in)
	for at: Vector3 in heads:
		aim += at / heads.size()
		list.append(at + Vector3.UP * lerpf(1.35, 0.95, push))
		list.append(at - Vector3.UP * lerpf(2.0, 1.25, push))
	# Do lado de quem está perto: 0 é a linha dos três, 90 a câmera principal.
	_yaw = PI * 0.5 - _sgn(near) * deg_to_rad((44.0 if not narrow else 58.0) + 3.0 * push)
	var across := eye(_yaw, 0.0).cross(Vector3.UP)
	for at: Vector3 in heads:
		list.append(at + across * 0.75)
		list.append(at - across * 0.75)
	v._cam.fov = 15.0
	shoot(list, aim, eye(_yaw, -0.01), 0.1, 5.0, dt, cut, 9.0, 0.7)


## O braço no alto: o vencedor e o árbitro, de baixo, com a casa acesa atrás.
func _lens_raise(dt: float, cut: bool, narrow: bool) -> void:
	var i := v.brain._winner
	var p := seen(v._figs[i]).p
	var u: float = v._figs[i].rig.height_k
	var head := p[P.HEAD]
	var mid := Vector3(_spot(i).x, 0, 0)
	_yaw = PI * 0.5 - _sgn(i) * (0.20 + 0.05 * _in)
	var list := PackedVector3Array([mid + Vector3.UP * 9.9 * u, mid + Vector3.UP * (3.1 if not narrow else 2.4) * u, head, p[P.EL + _outer(i)]])
	if not narrow:
		list.append(Vector3(0, 6.4 * u, 0))
	var aim := mid * 0.85 + Vector3.UP * 6.4 * u
	frame_in(list, aim, eye(_yaw, -0.10), 0.35 * u, 26.0, 13.5)
	shoot(list, aim, eye(_yaw, -0.10), 0.35 * u, 5.0, dt, cut, 8.5)


## O campeão da cintura para cima enquanto o cinturão fecha, com quem entrega atrás dele.
func _lens_belt(dt: float, cut: bool, narrow: bool) -> void:
	var i := v.brain._winner
	var p := seen(v._figs[i]).p
	var u: float = v._figs[i].rig.height_k
	# Do cinturão inteiro ao alto da cabeça, sempre: a cara dele é metade do momento. Chega devagar e abre para os braços.
	var open := smoothstep(3.2, 4.0, _in)
	_yaw = PI * 0.5 - (0.26 - 0.035 * _in) * _sgn(i)
	var push := smoothstep(0.0, 3.0, _in)
	var low := p[P.HIP].y - lerpf(1.25, 0.75, push) * u
	var top := p[P.HEAD].y + lerpf(lerpf(0.95, 0.75, push), 1.9, open) * u
	var aim := Vector3(p[P.HIP].x + _sgn(i) * 0.35 * u, (low + top) * 0.5, p[P.HIP].z)
	var half := (top - low) * 0.5
	var wide := minf(half * (1.2 if not narrow else 0.62), 2.6 * u)
	v._cam.fov = 24.0
	var list := PackedVector3Array([aim + Vector3.UP * half, aim - Vector3.UP * half, aim + Vector3(wide, 0, 0), aim - Vector3(wide, 0, 0)])
	shoot(list, aim, eye(_yaw, -0.04), 0.1 * u, 6.0, dt, cut, 7.0, 0.8)
