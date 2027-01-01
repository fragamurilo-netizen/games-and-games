extends SceneTree
## godot --headless --path . --script res://tools/biomecanica_probe.gd -- [--par=boxe:muay_thai] [--semente=11] [--secs=100] [--div=M77] [--div2=M77] [--solto] [--lista=12] [--csv=arq.csv]
## Mede o corpo que vai para a tela contra a mecânica de um corpo de verdade, quadro a quadro, em luta do motor:
##   base       distância entre os tornozelos, em pernas (guarda de MMA: 0,55 a 0,95)
##   peso       quanto o centro de massa sai do meio dos dois apoios, na linha da base e fora dela, em pernas
##   queda      quadros em que o centro de massa está fora do apoio sem que o corpo esteja andando para lá
##   joelho     flexão do joelho mais dobrado e do mais esticado, em graus
##   tronco     inclinação para a frente e para os lados, em graus
##   cotovelo   giro do úmero além do que o ombro deixa (cotovelo que dobra para o lado errado)
##   ombro      braço atrás das costas ou cruzado além do peito
##   pescoço    cabeça virada além do que o pescoço deixa em relação ao peito
##   olhar      ângulo entre a frente do rosto e a cabeça do rival
##   mao        no clinch, distância da mão até a pele do rival (solta no ar ou enterrada nele)
##   solavanco  aceleração da bacia, do peito, das mãos e dos pés apoiados
## Cada medida sai por situação. O teto de cada uma está em `TETO` e só pode descer. `--solto` só mostra.

const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const Solid := preload("res://scripts/ui/fight2d/solid_bodies_3d.gd")
const HIP := LooseBody.HIP
const NECK := LooseBody.NECK
const HEAD := LooseBody.HEAD
const SH := LooseBody.SH
const EL := LooseBody.EL
const WR := LooseBody.WR
const HP := LooseBody.HP
const KN := LooseBody.KN
const AN := LooseBody.AN
const TO := LooseBody.TO
const DT := 1.0 / 60.0

## As 14 situações do pedido de reforma (docs/COMBATE_REALISTA_PEDIDO.md, item 13) e os nomes com que saem na medida.
const SITUACOES := {
	"1 caminhada e corrida": ["anda"], "2 mudança de direção": ["vira"], "3 clinch": ["clinch"], "4 clinch na grade": ["grade"],
	"5 socos": ["soca"], "6 chutes": ["chuta"], "7 combinações": ["combina"], "8 quedas": ["queda"], "9 transições no chão": ["chao", "disputa"],
	"10 passagem e raspagem": ["passagem"], "11 levantadas": ["levantada"], "12 nocaute e knockdown": ["nocaute"], "13 recuperação": ["abalado"],
	"14 alturas e pesos diferentes": ["desiguais"]}
## Medida -> [estatística, teto geral, {situação: teto próprio}]. `media` é a porcentagem de quadros (ou a média), `pior` o
## pior quadro e `p90` o que nove em cada dez quadros não passam. O teto é o que foi medido em 31/12/2026 com folga: só
## pode descer. A mesma luta dá números um pouco diferentes em cada máquina (cotovelo na queda: 4,2% aqui, até 1,6 ponto a
## mais na do GitHub): a folga conta com isso.
const TETO := {
	"pescoco": ["pior", 84.0, {}],
	"lombar_f": ["p90", 22.0, {"clinch": 8.0, "grade": 8.0, "queda": 13.0, "passagem": 9.0, "levantada": 6.0, "nocaute": 8.0}],
	"cintura": ["p90", 14.0, {"clinch": 4.0, "grade": 4.0, "queda": 4.0, "levantada": 4.0, "nocaute": 4.0}],
	"torcao": ["p90", 44.0, {"clinch": 10.0, "grade": 8.0, "queda": 13.0, "chao": 13.0, "disputa": 12.0, "levantada": 13.0, "nocaute": 18.0}],
	"cotovelo": ["media", 5.0, {"queda": 7.0, "passagem": 9.0, "guarda": 0.5, "anda": 0.5, "vira": 0.5}],
	"ombro": ["media", 5.0, {"guarda": 0.5, "anda": 0.5, "vira": 0.5, "clinch": 1.0, "grade": 1.0}],
	"mao_solta": ["media", 11.0, {"clinch": 5.0, "grade": 3.0}],
	"mao_enterrada": ["media", 14.0, {"clinch": 2.0, "grade": 2.0}],
	"tomba": ["media", 20.0, {"guarda": 6.0, "vira": 8.0}],
	"desliza_q": ["media", 21.0, {"guarda": 1.0, "anda": 2.0, "vira": 1.0, "recebe": 3.0, "soca": 10.0, "clinch": 8.0, "grade": 7.0, "levantada": 10.0, "nocaute": 7.0}],
	"ac_cabeca": ["p90", 14.0, {"guarda": 2.0, "anda": 3.5, "vira": 3.0, "clinch": 4.0, "grade": 4.0, "chao": 3.0, "disputa": 3.0}],
	"ac_bacia": ["p90", 10.0, {"guarda": 1.0, "anda": 2.5, "vira": 1.5, "chao": 2.0, "disputa": 2.0}],
}
## Situação com menos quadros que isto não conta para o teto.
const POUCOS := 60

var _data := {}
var _worst: Array = []
var _csv: FileAccess = null
var _uneven := false
var _pace: Array = [[], []]
var _turned := [0, 0]
var _rest := [0, 0]
var _strike: Array = [null, null]
var _chain := [false, false]


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	var pair := _arg("par", "boxe:muay_thai").split(":")
	var seed_v := int(_arg("semente", "11"))
	var secs := float(_arg("secs", "100"))
	# A régua é do corpo e não do resultado: as lutas da lista continuam as mesmas quando o dano do motor muda.
	FightEngine.flat_chin = "--queixo" not in OS.get_cmdline_user_args()
	Steady.on = "--sem" not in OS.get_cmdline_user_args()
	if _arg("csv", "") != "":
		_csv = FileAccess.open(_arg("csv", ""), FileAccess.WRITE)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 1
	if _arg("lutas", "") != "":
		# --lutas=boxe:muay_thai:11,judo:boxe:32:M66:M77: várias lutas na mesma medida.
		for one in _arg("lutas", "").split(","):
			var c := one.split(":")
			_uneven = c.size() > 4 and c[3] != c[4]
			await _fight(c[0], c[1], int(c[2]), secs, c[3] if c.size() > 3 else "M77", c[4] if c.size() > 4 else (c[3] if c.size() > 3 else "M77"))
	else:
		await _fight(pair[0], pair[1], seed_v, secs, _arg("div", "M77"), _arg("div2", _arg("div", "M77")))
	_report()
	var code := 0 if "--solto" in OS.get_cmdline_user_args() else _judge()
	if _csv != null:
		_csv.close()
	quit(code)


func _add(ctx: String, what: String, v: float) -> void:
	var key := ctx + "|" + what
	if not _data.has(key):
		_data[key] = []
	(_data[key] as Array).append(v)


func _bad(ctx: String, what: String, weight: float, real: float, i: int, text: String) -> void:
	_worst.append([weight, what, ctx, real, "AB"[i], text])


static func context(st: FightStage2D, view: FightView3D, i: int) -> String:
	if st.in_replay():
		return "reprise"
	var rig: Rig2D = st.rigs[i]
	var act: Dictionary = st._act
	var type := String(act.get("type", "-"))
	if rig.ko or view._loose[i] != null or type in ["kd", "fim"] or st._ended:
		return "nocaute"
	if type == "round" or st._between:
		return "intervalo"
	if view._rising[i] != null or type == "levanta":
		return "levantada"
	if type == "queda":
		return "queda"
	var pos := String(st.st.get("pos", "solto"))
	if pos == "chao":
		return "chao"
	if pos == "clinch" or type in ["clinch", "solta"]:
		return "clinch"
	if type == "golpe":
		return "bate" if int((act.get("b", {}) as Dictionary).get("side", -1)) == i else "recebe"
	return "guarda"


## A situação fina: de pé separa quem anda, quem muda de rumo e quem está abalado; o golpe, em soco, chute e combinação;
## o clinch, na grade ou fora dela; o chão, em passagem ou raspagem, disputa e controle.
func _refine(st: FightStage2D, view: FightView3D, i: int, ctx: String, p: PackedVector3Array) -> String:
	var u := float(view._figs[i].joints.U)
	var track: Array = _pace[i]
	track.append(p[HIP] * Vector3(1, 0, 1))
	if track.size() > 24:
		track.pop_front()
	_rest[i] = int(_rest[i]) + 1
	var type := String(st._act.get("type", ""))
	var tag := ctx
	match ctx:
		"guarda", "recebe":
			if float(st.rock[i]) > 0.22:
				tag = "abalado"
			elif ctx == "guarda" and track.size() == 24:
				var before: Vector3 = track[11] - track[0]
				var after: Vector3 = track[23] - track[12]
				var speed := after.length() / (11.0 * DT) * 0.215 / u
				if before.length() > 0.10 * u and after.length() > 0.10 * u and before.angle_to(after) > 1.05:
					_turned[i] = 18
				_turned[i] = maxi(0, int(_turned[i]) - 1)
				tag = "vira" if int(_turned[i]) > 0 else ("anda" if speed > 0.45 else "guarda")
		"bate":
			var k := String((st._act.get("b", {}) as Dictionary).get("k", ""))
			if not is_same(_strike[i], st._act):
				_chain[i] = _strike[i] != null and int(_rest[i]) < 45
				_strike[i] = st._act
			_rest[i] = 0
			tag = "chuta" if FightView3D._foot_strike(k) else ("combina" if bool(_chain[i]) else "soca")
		"clinch":
			tag = "grade" if bool(st.st.get("cage", false)) or view._tie._cage > 0.5 else "clinch"
		"chao":
			tag = "passagem" if type in ["passa", "raspa", "repoe"] else ("disputa" if type in ["disputa", "fin", "aperta", "escapa"] else "chao")
	if _uneven:
		_add("desiguais", "quadros", 1.0)
	return tag


## Massa de cada parte do corpo (de Leva, 1996), em fração do peso, com o ponto em que ela pesa.
static func mass_center(p: PackedVector3Array) -> Vector3:
	var c := (p[HIP] * 0.55 + p[NECK] * 0.45) * 0.435 + p[HEAD] * 0.069
	for s in 2:
		c += p[SH + s].lerp(p[EL + s], 0.577) * 0.027
		c += p[EL + s].lerp(p[WR + s], 0.457) * 0.016 + p[WR + s] * 0.006
		c += p[HP + s].lerp(p[KN + s], 0.410) * 0.142
		c += p[KN + s].lerp(p[AN + s], 0.446) * 0.043
		c += p[AN + s].lerp(p[TO + s], 0.40) * 0.014
	return c


## Giro do úmero em volta dele mesmo, em graus, medido da dobra neutra (antebraço para a frente com o braço solto).
## Positivo: para dentro. Também devolve a direção do braço no peito: frente, cima, para fora.
static func humeral(chest: Basis, sh: Vector3, el: Vector3, wr: Vector3, s: int) -> Vector4:
	var side := 1.0 if s == 0 else -1.0
	var inv := chest.transposed()
	var a := (inv * (el - sh)).normalized()
	var f := (inv * (wr - el)).normalized()
	var out := Vector3(a.x, a.y, a.z * side)
	var flex := rad_to_deg(a.angle_to(f))
	if flex < 20.0:
		return Vector4(out.x, out.y, out.z, 0.0)
	var axis := Vector3.DOWN.cross(a)
	var neutral := Vector3.RIGHT
	if axis.length() > 0.001:
		neutral = Vector3.RIGHT.rotated(axis.normalized(), Vector3.DOWN.angle_to(a))
	var turn := rad_to_deg(neutral.slide(a).normalized().signed_angle_to(f.slide(a).normalized(), a))
	return Vector4(out.x, out.y, out.z, turn * side)


static func seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(0.0001, ab.length_squared()), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Distância da palma à pele do rival, em U, com as mesmas cápsulas que separam os dois corpos (`solid_bodies_3d.gd`).
static func skin(p: PackedVector3Array, s: int, q: PackedVector3Array, u: float, uq: float, girth: Array[Vector2]) -> float:
	var tip := p[WR + s] + p[EL + s].direction_to(p[WR + s]) * 0.26 * u
	var line := q[HIP].direction_to(q[NECK])
	var foe := Solid._full(q, uq, q[SH].direction_to(q[SH + 1]).cross(line) * -1.0, [line, line])
	var least := INF
	for n in Solid.PARTS:
		var c := Solid.CAPS[n]
		var near := Geometry3D.get_closest_points_between_segments(p[WR + s], tip, foe[c.x], foe[c.y])
		least = minf(least, near[0].distance_to(near[1]) - lerpf(girth[n].x, girth[n].y, Solid._along(near[1], foe[c.x], foe[c.y])) * uq - 0.19 * u)
	return least / u


func _fight(ba: String, bb: String, seed_v: int, secs: float, da: String, db: String) -> void:
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var fa := FighterGenerator.make(w, da, 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, db, 74.0, 0, false, "USA")
	fa.base = ba
	fb.base = bb
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	e.setup(fa, fb, 3, false, r, {"narrate": true})
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(480, 320)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = Vector2(480, 320)
	root.add_child(view)
	# Desde a primeira pose, apenas o relógio da prova avança os corpos.
	st.set_process(false)
	view.set_process(false)
	await process_frame
	var real := 0.0
	var bi := 0
	var hist: Array = [[], []]
	var was := ["", ""]
	while not e.is_over() and real < secs:
		e.begin_round()
		var clock := 0.0
		var tail := 0.0
		while real < secs:
			if not st.holding():
				clock += DT
			while e.round_live and e.t <= clock:
				e.step_round()
			while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
				st.add_beat(e.beats[bi])
				bi += 1
			st._process(DT)
			view._process(DT)
			real += DT
			var ps: Array = [Steady.points(view._figs[0]), Steady.points(view._figs[1])]
			for i in 2:
				var fig: Dictionary = view._figs[i]
				var p: PackedVector3Array = ps[i]
				var q: PackedVector3Array = ps[1 - i]
				var ctx := context(st, view, i)
				if p.size() < 17 or q.size() < 17 or bool(fig.walking) or ctx in ["intervalo", "reprise"] or float(view._shot_age) <= DT * 1.5:
					hist[i] = []
					was[i] = ctx
					continue
				_measure(st, view, i, ctx, _refine(st, view, i, ctx, p), p, q, hist[i], real)
				# Os dois últimos pontos são as pontas dos pés na lona de verdade: o octógono gira embaixo da dupla.
				var kept := p.duplicate()
				for s in 2:
					kept.append(view.on_canvas(p[TO + s]))
				(hist[i] as Array).append(kept)
				if (hist[i] as Array).size() > 3:
					(hist[i] as Array).pop_front()
				was[i] = ctx
			if not e.round_live and bi >= e.beats.size() and (clock >= FightEngine.ROUND_S or e.finished):
				tail += DT
				if st.idle() or tail > 40.0:
					break
		if not e.finished and e.round_no < e.rounds:
			e.between_rounds()
			while bi < e.beats.size():
				st.add_beat(e.beats[bi])
				bi += 1
			if not e.finished:
				for i in 2:
					e.apply_corner(i)
	view.queue_free()
	st.queue_free()
	await process_frame


func _measure(st: FightStage2D, view: FightView3D, i: int, ctx: String, tag: String, p: PackedVector3Array, q: PackedVector3Array, hist: Array, real: float) -> void:
	var fig: Dictionary = view._figs[i]
	var rig: Rig2D = st.rigs[i]
	var body: Human3D = fig.body
	var u := float(fig.joints.U)
	var at: Transform3D = (fig.root as Node3D).transform
	var chest := (at.basis * (body._world[Body3D.B_CHEST] as Transform3D).basis).orthonormalized()
	var pel := (at.basis * (body._world[Body3D.B_PELVIS] as Transform3D).basis).orthonormalized()
	var legs := (rig.thigh_length + rig.shin_length) * u
	var act := String(st._act.get("type", "-")) + "/" + String((st._act.get("b", {}) as Dictionary).get("k", ""))
	var up := p[HIP].y > 2.2 * u and (p[NECK] - p[HIP]).normalized().y > 0.5
	if up and ctx in ["guarda", "bate", "recebe", "clinch"]:
		var a0 := p[AN] * Vector3(1, 0, 1)
		var a1 := p[AN + 1] * Vector3(1, 0, 1)
		var base := a0.distance_to(a1) / legs
		_add(tag, "base", base)
		_add(tag, "quadril", p[HP].lerp(p[HP + 1], 0.5).y / legs)
		var com := mass_center(p)
		var ground := com * Vector3(1, 0, 1)
		# Apoio: do calcanhar à ponta de cada pé que está na lona.
		var down := [p[AN].y < 0.62 * u and p[TO].y < 0.14 * u, p[AN + 1].y < 0.62 * u and p[TO + 1].y < 0.14 * u]
		if down[0] and down[1]:
			var m0 := p[AN].lerp(p[TO], 0.5) * Vector3(1, 0, 1)
			var m1 := p[AN + 1].lerp(p[TO + 1], 0.5) * Vector3(1, 0, 1)
			var line := (m1 - m0)
			var len := maxf(0.05 * u, line.length())
			var k := (ground - m0).dot(line / len) / len
			_add(tag, "peso", absf(k - 0.5) * 2.0)
			var off := (ground - (m0 + line * clampf(k, 0.0, 1.0))).length() / legs
			_add(tag, "fora", off)
			var tipping := maxf(0.0, maxf(-k, k - 1.0)) * len / legs
			_add(tag, "tomba", 100.0 if tipping > 0.06 or off > 0.22 else 0.0)
			if ctx == "guarda" and (tipping > 0.12 or off > 0.30):
				_bad(tag, "tomba", maxf(tipping, off), real, i, "peso %.2f da base %.2f, fora %.2f (%s)" % [k, base, off, act])
		else:
			_add(tag, "um_pe", 1.0)
		var flex := [0.0, 0.0]
		for s in 2:
			flex[s] = rad_to_deg((p[KN + s] - p[HP + s]).angle_to(p[AN + s] - p[KN + s]))
		_add(tag, "joelho_max", maxf(flex[0], flex[1]))
		_add(tag, "joelho_min", minf(flex[0], flex[1]))
		if ctx == "guarda" and maxf(flex[0], flex[1]) > 95.0:
			_bad(tag, "joelho", maxf(flex[0], flex[1]) / 95.0, real, i, "joelhos %.0f e %.0f graus (%s)" % [flex[0], flex[1], act])
		var spine := (p[NECK] - p[HIP]).normalized()
		var fwd := (q[HIP] - p[HIP]) * Vector3(1, 0, 1)
		fwd = fwd.normalized() if fwd.length() > 0.1 else pel.x
		_add(tag, "tronco", rad_to_deg(atan2(spine.dot(fwd), spine.y)))
		_add(tag, "tombo_lado", absf(rad_to_deg(atan2(spine.dot(fwd.cross(Vector3.UP)), spine.y))))
		var heels := 0.0
		for s in 2:
			if p[TO + s].y < 0.10 * u and p[AN + s].y > 0.75 * u:
				heels += 1.0
		_add(tag, "ponta_do_pe", 100.0 * heels / 2.0)
	# Olhar
	var face: Vector3 = (at.basis * (body._world[Body3D.B_HEAD] as Transform3D).basis).orthonormalized().x
	var to_foe := p[HEAD].direction_to(q[HEAD])
	if ctx in ["guarda", "bate", "recebe"]:
		_add(tag, "olhar", rad_to_deg(face.angle_to(to_foe)))
	var neck_turn := rad_to_deg(absf(chest.x.slide(chest.y).normalized().signed_angle_to(face.slide(chest.y).normalized(), chest.y)))
	_add(tag, "pescoco", neck_turn)
	if neck_turn > 88.0:
		_bad(tag, "pescoço", neck_turn / 88.0, real, i, "cabeça a %.0f graus do peito (%s)" % [neck_turn, act])
	# Coluna: a bacia em relação à linha do tronco. Positivo é lombar arqueada (bunda empinada).
	var trunk := (p[NECK] - p[HIP]).normalized()
	var arch := rad_to_deg(atan2(trunk.dot(-pel.x), trunk.dot(pel.y)))
	var bow := rad_to_deg(absf(atan2(trunk.dot(pel.z), trunk.dot(pel.y))))
	var twist := rad_to_deg(absf(pel.x.slide(trunk).normalized().signed_angle_to(chest.x.slide(trunk).normalized(), trunk)))
	_add(tag, "lombar", arch)
	_add(tag, "lombar_f", -arch)
	_add(tag, "cintura", bow)
	_add(tag, "torcao", twist)
	if arch > 32.0 or bow > 32.0 or twist > 62.0:
		_bad(tag, "coluna", maxf(arch / 32.0, maxf(bow / 32.0, twist / 62.0)), real, i, "arco %.0f, lado %.0f, torção %.0f (%s p%.2f)" % [arch, bow, twist, act, float(st._act.get("p", 0.0))])
	# Braços
	for s in 2:
		var h := humeral(chest, p[SH + s], p[EL + s], p[WR + s], s)
		var over := maxf(0.0, maxf(h.w - 100.0, -h.w - 100.0))
		_add(tag, "cotovelo", 100.0 if over > 0.0 else 0.0)
		if over > 0.0:
			_bad(tag, "cotovelo", 1.0 + over / 50.0, real, i, "braço %d: úmero girado %.0f graus, dobra %.0f, braço em %.2f %.2f %.2f (%s p%.2f)" % [s, h.w, rad_to_deg((p[EL + s] - p[SH + s]).angle_to(p[WR + s] - p[EL + s])), h.x, h.y, h.z, act, float(st._act.get("p", 0.0))])
		var odd := h.x < -0.86 or (h.x < -0.45 and h.y > 0.25) or h.z < -0.80
		_add(tag, "ombro", 100.0 if odd else 0.0)
		if odd:
			_bad(tag, "ombro", 1.0 + absf(h.x), real, i, "braço %d para trás/cruzado: %.2f %.2f %.2f (%s p%.2f)" % [s, h.x, h.y, h.z, act, float(st._act.get("p", 0.0))])
		if ctx in ["clinch", "chao"]:
			var hand := p[WR + s] + p[EL + s].direction_to(p[WR + s]) * 0.34 * u
			var d := skin(p, s, q, u, float((st.rigs[1 - i] as Rig2D).joints(0.0, 0.0, 1.0).U), view._floor._solid.girth[1 - i]) * 21.5
			_add(tag, "mao", d)
			_add(tag, "mao_solta", 100.0 if d > 12.0 and hand.y > 0.5 * u else 0.0)
			_add(tag, "mao_enterrada", 100.0 if d < -6.0 else 0.0)
	# Solavanco
	if hist.size() >= 2:
		var b: PackedVector3Array = hist[hist.size() - 1]
		var a: PackedVector3Array = hist[hist.size() - 2]
		for n: Array in [["ac_bacia", HIP], ["ac_peito", NECK], ["ac_cabeca", HEAD]]:
			var acc := (p[int(n[1])] - 2.0 * b[int(n[1])] + a[int(n[1])]).length() / (DT * DT) * 0.215 / 9.81
			_add(tag, String(n[0]), acc)
			if String(n[0]) != "ac_cabeca" and acc > 14.0:
				_bad(tag, "solavanco", acc / 14.0, real, i, "%s %.0f g (%s p%.2f)" % [n[0], acc, act, float(st._act.get("p", 0.0))])
		for s in 2:
			if p[TO + s].y < 0.06 * u and b[TO + s].y < 0.06 * u and up:
				var v := ((view.on_canvas(p[TO + s]) - b[b.size() - 2 + s]) * Vector3(1, 0, 1)).length() * 0.215 / DT
				_add(tag, "desliza", v)
				_add(tag, "desliza_q", 100.0 if v > 0.25 else 0.0)
	if _csv != null:
		var line := "%.3f,%d,%s" % [real, i, ctx]
		for n in 17:
			line += ",%.3f,%.3f,%.3f" % [p[n].x, p[n].y, p[n].z]
		_csv.store_line(line)


const TAGS := ["guarda", "anda", "vira", "abalado", "soca", "chuta", "combina", "recebe", "clinch", "grade", "queda", "chao", "disputa", "passagem", "levantada", "nocaute"]


static func _stat(v: Array, how: String) -> float:
	if how == "media":
		var sum := 0.0
		for x: float in v:
			sum += x
		return sum / maxi(1, v.size())
	var o := v.duplicate()
	o.sort()
	return o[mini(o.size() - 1, int(o.size() * 0.9))] if how == "p90" else o[-1]


## Compara com os tetos e confere se as situações do pedido apareceram.
func _judge() -> int:
	var bad := 0
	for what: String in TETO:
		var rule: Array = TETO[what]
		for tag: String in TAGS:
			var v: Array = _data.get(tag + "|" + what, [])
			if v.size() < POUCOS:
				continue
			var got := _stat(v, rule[0])
			var most := float((rule[2] as Dictionary).get(tag, rule[1]))
			if got > most:
				bad += 1
				print("FALHA %s em %s: %s %.2f, teto %.2f" % [what, tag, rule[0], got, most])
	print("SITUAÇÕES")
	for name: String in SITUACOES:
		var n := 0
		for tag: String in SITUACOES[name]:
			n += maxi((_data.get(tag + "|pescoco", []) as Array).size(), (_data.get(tag + "|quadros", []) as Array).size())
		print("  %-32s %5d quadros%s" % [name, n, "" if n >= POUCOS or _arg("lutas", "") == "" else "   FALTOU"])
		if n < POUCOS and _arg("lutas", "") != "":
			bad += 1
	print("Biomecânica | falhas %d" % bad)
	return 1 if bad > 0 else 0


func _report() -> void:
	var ctxs := TAGS
	var whats := ["base", "quadril", "peso", "fora", "tomba", "joelho_max", "joelho_min", "tronco", "tombo_lado", "ponta_do_pe", "olhar", "pescoco", "lombar", "lombar_f", "cintura", "torcao", "cotovelo", "ombro", "mao", "mao_solta", "mao_enterrada", "ac_bacia", "ac_peito", "ac_cabeca", "desliza", "desliza_q"]
	print("BIOMECÂNICA (p10 / mediana / p90 / pior; medidas em %% de quadros: média)")
	for what: String in whats:
		var line := "  %-13s" % what
		for c: String in ctxs:
			var v: Array = _data.get(c + "|" + what, [])
			if v.is_empty():
				continue
			if what in ["tomba", "cotovelo", "ombro", "mao_solta", "mao_enterrada", "ponta_do_pe", "desliza_q"]:
				var sum := 0.0
				for x: float in v:
					sum += x
				line += "  %s %.1f%%" % [c, sum / v.size()]
			else:
				var o := v.duplicate()
				o.sort()
				var n := o.size()
				line += "  %s %.2f/%.2f/%.2f/%.2f" % [c, o[int(n * 0.1)], o[n >> 1], o[mini(n - 1, int(n * 0.9))], o[n - 1]]
		print(line)
	_worst.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	var most := int(_arg("lista", "12"))
	var shown := {}
	print("PIORES")
	for ev: Array in _worst:
		# Um por segundo e por tipo.
		var key := "%s%s%d" % [ev[1], ev[4], int(ev[3])]
		if shown.has(key):
			continue
		shown[key] = true
		print("  %5.2f %-9s %-9s %7.2f %s  %s" % [ev[0], ev[1], ev[2], ev[3], ev[4], ev[5]])
		if shown.size() >= most:
			break
