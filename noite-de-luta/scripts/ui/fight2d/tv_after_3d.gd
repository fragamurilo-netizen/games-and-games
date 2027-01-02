extends "res://scripts/ui/fight2d/tv_scene_3d.gd"
## Entre a última reprise e o anúncio (4.63): os dois se cumprimentam e se abraçam no meio do octógono, com o árbitro e
## os técnicos por perto, e o locutor abre a papeleta com o microfone na boca. O palco conta o tempo em `_after`.

## O aperto de mão gravado e quando ele vira abraço.
const SHAKE := 0.10
const HUG := 1.20
const SPARE := [0.0, 0.0, 0.0, 0.10, 0.10, 0.45]
const SORRY := [0.0, 0.0, 0.0, 0.45, 0.20, 0.0]

var _last := -1
var _flip := false
var _hosting: Array[Take] = []
var _boss: Rig2D
var _table: Node3D


func begin() -> void:
	_last = -1
	var st := v.brain
	_flip = st._fgt[0].id % 2 == 1
	_hosting = []


func shot() -> String:
	if v.brain._after < FightStage2D.AFTER_RESPECT:
		return "respeito"
	return "mesa" if _hires() else "locutor"


## Noite de contrato que acabou antes do gongo: no lugar do locutor, a câmera procura quem decide.
func _hires() -> bool:
	var st := v.brain
	return st._ev != null and st._ev.kind == "dwcs" and not st.ring and st._winner >= 0 and st._method in ["KO", "TKO", "FIN"]


func cue() -> String:
	return shot()


func play() -> void:
	clock = v.brain._after
	if _table != null:
		_table.visible = shot() == "mesa"
	if shot() == "respeito":
		_play_respect()
	else:
		_play_line()


## Os dois em linha no eixo X: cada um entra pelo seu lado, aperta a mão do outro e fecha o abraço.
func _play_respect() -> void:
	var st := v.brain
	var looks := []
	var t := SHAKE + clock * 0.92
	for i in 2:
		var fig: Dictionary = v._figs[i]
		var r: Rig2D = fig.rig
		var side := -1.0 if i == 0 else 1.0
		var k := Take.new("mao_a" if i == 0 else "mao_b", 0.0, 0.0, Tape.length("mao_a"))
		# A tomada gira para a linha dos dois ficar no eixo X: a câmera pega os dois de perfil.
		var f0 := Tape.read("mao_a", 0.83)
		var f1 := Tape.read("mao_b", 0.83)
		var line := (f1[Capture.HIP] - f0[Capture.HIP]) * FLAT
		var turn := Basis(Vector3.UP, Actor.yaw_of(line))
		var leg := Gait.legs(r, r.height_k)
		var mine := (f0 if i == 0 else f1)[Capture.HIP] * FLAT
		k.where = Transform3D(turn, Vector3(side * 0.44 * 4.2, 0, 0) - turn * mine * leg)
		var one: Array[Take] = [k]
		looks.append(pose(r, fig.body, one, minf(t, 1.35)))
	var a: Look = looks[0]
	var b: Look = looks[1]
	var ra: Rig2D = v._figs[0].rig
	var rb: Rig2D = v._figs[1].rig
	# As mãos se encontram no meio: cada punho vai ao mesmo ponto, um de cada lado dele.
	var clasp := smoothstep(0.42, 0.74, t) * (1.0 - smoothstep(HUG + 0.02, HUG + 0.40, t))
	var meet := (a.p[P.WR] + b.p[P.WR]) * 0.5
	var pump := Vector3.UP * 0.06 * sin(t * 9.0) * clasp
	if clasp > 0.0:
		Actor.reach(a.p, ra, 0, a.p[P.WR].lerp(meet + pump - Vector3.RIGHT * 0.34, clasp), Vector3(0, -1, 0.4))
		Actor.reach(b.p, rb, 0, b.p[P.WR].lerp(meet + pump + Vector3.RIGHT * 0.34, clasp), Vector3(0, -1, -0.4))
	if t > HUG:
		# Um passo curto de cada um e o abraço se fecha: quem dá o passo é o passe de contato.
		var two := hug(v._figs[0], v._figs[1], Vector3.ZERO, Vector3.RIGHT, t, 0.0, pats(t - HUG - 0.4), pats(t - HUG + 1.2), smoothstep(HUG + 0.25, HUG + 0.85, t))
		looks = [two[0], two[1]]
	for i in 2:
		var look: Look = looks[i]
		if t <= HUG:
			look.palms = Vector2(0.5, 0.5)
		if st._winner >= 0:
			look.mood = PackedFloat32Array(SPARE if i == st._winner else SORRY)
		# Um fala no ouvido do outro: a boca mexe sem exagero.
		look.mood = look.mood if look.mood.size() == 6 else PackedFloat32Array(SPARE)
		look.mood[1] = maxf(look.mood[1], 0.34 * absf(sin(clock * 7.3 + i * 1.9)) * (1.0 if i == int(clock * 0.8) % 2 else 0.15))
		wear(v._figs[i], look)


## A fila que o locutor vai anunciar já está atrás dele: árbitro no meio, um atleta de cada lado.
func _play_line() -> void:
	var t := clock - FightStage2D.AFTER_RESPECT
	# A mesma ordem da fila do anúncio, que entra no corte seguinte.
	var first := 0 if v.brain.rigs[0].px <= v.brain.rigs[1].px else 1
	for i in 2:
		var side := -1.0 if i == first else 1.0
		idle(v._figs[i], Vector3(3.1 * side, 0, -4.6), 90.0 + 12.0 * side, "fala_calma" if i == 0 else "fala_outro", t + 2.0 * i, 0.55)


func cast() -> void:
	var st := v.brain
	v._scene = "cena"
	var ref: Dictionary = v._ref_fig
	if v._cast.has(st.doctor):
		# O médico já saiu: quem caiu está de pé.
		v._cast[st.doctor].root.visible = false
	if shot() == "respeito":
		v._subjects = [v._figs[0], v._figs[1]]
		if not ref.is_empty():
			ref.root.visible = true
			idle(ref, Vector3(0.9, 0, -5.4), 84.0, "fala_calma", clock, 0.7)
		for i in mini(2, st.coaches.size()):
			var c: Rig2D = st.coaches[i]
			idle(v._guest(c, -6.0), Vector3(-5.6 if i == 0 else 5.9, 0, -5.9 + i * 0.9), 62.0 if i == 0 else 118.0, "fala_outro" if i == 0 else "fala_solta", clock + i, 0.8)
		return
	if shot() == "mesa":
		_play_table()
		return
	if not ref.is_empty():
		ref.root.visible = true
		idle(ref, Vector3(0, 0, -5.0), 90.0, "fala_calma", clock, 0.6)
	if st.announcer == null:
		v._subjects = [v._figs[0], v._figs[1]]
		return
	var host := v._guest(st.announcer, 0.0)
	v._subjects = [host]
	announce(host, Vector3(0.0, 0, 1.2), 90.0, clock - FightStage2D.AFTER_RESPECT, "fala_calma")


## O dirigente atrás da mesa, do lado de fora, com a jaula iluminada na frente dele: aplaude de pé e concorda com a cabeça.
func _play_table() -> void:
	var st := v.brain
	if _boss == null:
		_boss = st._promoter()
		_table = _make_table()
		v._vp.add_child(_table)
	var far := v._bowl.apothem + v._bowl.walkway + 0.70 * ArenaBowl.METER
	_table.position = Vector3(0, v._bowl.ground, far)
	_table.visible = true
	floor_y = v._bowl.ground
	var t := clock - FightStage2D.AFTER_RESPECT
	var boss := v._guest(_boss, 0.0)
	var look := idle(boss, Vector3(0, 0, far + 0.56 * ArenaBowl.METER), -90.0, "fala_calma", t, 0.5, 0.18, false)
	clap(look, boss.rig, t, 1.0 - smoothstep(2.0, 2.5, t))
	watch(look, Vector3(0, 5.0 - floor_y, 0), 0.8)
	look.mood = PackedFloat32Array([0.0, 0.03, 0.0, 0.0, 0.18, 0.45])
	wear(boss, look)
	floor_y = 0.0
	v._subjects = [boss]


func _make_table() -> Node3D:
	var m := ArenaBowl.METER
	var out := Node3D.new()
	var cloth := Props._finish(Color("#050608"))
	var dark := Props._finish(Color("#08090B"))
	Props._box(out, Vector3(2.3, 0.04, 0.74) * m, dark, Vector3(0, 0.76, 0) * m)
	Props._box(out, Vector3(2.3, 0.74, 0.03) * m, cloth, Vector3(0, 0.37, -0.355) * m)
	# Dois monitores deitados, de costas para a câmera, e a garrafa d'água.
	for x: float in [-0.62, 0.66]:
		var screen := Props._box(out, Vector3(0.46, 0.27, 0.025) * m, dark, Vector3(x, 0.90, -0.12) * m)
		screen.rotation.x = -0.35
	var bottle := CylinderMesh.new()
	bottle.top_radius = 0.020 * m
	bottle.bottom_radius = 0.033 * m
	bottle.height = 0.20 * m
	Props._piece(out, bottle, Props._finish(Color("#6E8896")), Vector3(0.27, 0.88, 0.05) * m)
	return out


func _lens_table(dt: float, cut: bool) -> void:
	var boss: Dictionary = v._cast.get(_boss, {})
	if boss.is_empty() or not boss.has("spots"):
		return
	var p: PackedVector3Array = boss.spots[0]
	if cut:
		# De lado, pelo corredor entre a plataforma e a primeira fila, na mesma linha das mesas de trabalho.
		_yaw = deg_to_rad(-90.0 + (74.0 if _flip else -74.0))
	_yaw += dt * 0.03 * (1.0 if _flip else -1.0)
	v._cam.fov = 37.0
	var mid := (p[P.HIP] * FLAT) + Vector3.UP * (v._bowl.ground + 4.9)
	roams = true
	shoot(PackedVector3Array([p[P.HEAD] + Vector3.UP * 0.9, p[P.EL], p[P.EL + 1], p[P.HIP] + Vector3.UP * 0.2]), mid, eye(_yaw, 0.03), 0.4, 3.0, dt, cut, 8.0)
	roams = false


func lens(dt: float, cut: bool) -> void:
	var n: int = ["respeito", "locutor", "mesa"].find(shot())
	if n != _last:
		_last = n
		cut = true
		v._snap = false
	var narrow := aspect() < 0.8
	if n == 0:
		var pa: PackedVector3Array = v._figs[0].spots[0]
		var pb: PackedVector3Array = v._figs[1].spots[0]
		var mid := (pa[P.HIP] + pb[P.HIP]) * 0.5 * FLAT
		if cut:
			_yaw = deg_to_rad(90.0 + (17.0 if _flip else -17.0))
		_yaw += dt * 0.055 * (-1.0 if _flip else 1.0)
		v._cam.fov = 25.0
		var list := PackedVector3Array([pa[P.HEAD] + Vector3.UP * 0.8, pb[P.HEAD] + Vector3.UP * 0.8, mid + Vector3.UP * 2.7])
		for p: PackedVector3Array in [pa, pb]:
			list.append_array(PackedVector3Array([p[P.EL], p[P.EL + 1], p[P.HIP]]))
		shoot(list, mid + Vector3.UP * (5.0 if not narrow else 4.8), eye(_yaw, 0.015), 0.5, 2.4, dt, cut, 11.0)
		return
	if n == 2:
		_lens_table(dt, cut)
		return
	var who: Dictionary = v._cast.get(v.brain.announcer, {})
	if who.is_empty() or not who.has("spots"):
		return
	var p: PackedVector3Array = who.spots[0]
	var u: float = who.rig.height_k
	var mid := p[P.HIP] * FLAT
	if cut:
		_yaw = deg_to_rad(90.0 + (-13.0 if _flip else 13.0))
	_yaw += dt * 0.03 * (1.0 if _flip else -1.0)
	v._cam.fov = 24.0
	# Da cintura para cima, com a fila desfocada atrás.
	var list := PackedVector3Array([p[P.HEAD] + Vector3.UP * 0.75 * u, p[P.EL], p[P.EL + 1], mid + Vector3.UP * (2.9 if not narrow else 1.8) * u])
	shoot(list, mid + Vector3.UP * (5.15 if not narrow else 4.7) * u, eye(_yaw, -0.01), 0.35 * u, 3.0, dt, cut, 9.0)
