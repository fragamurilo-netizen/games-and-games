extends SceneTree
## godot --headless --path . --script res://tools/defeitos_probe.gd -- [--lutas=4] [--semente=11] [--rounds=3] [--secs=0] [--pares=boxe:muay_thai,...] [--csv=arq.csv] [--solto] [--lista=40]
## Procura, em lutas inteiras do motor na vista 3D, os defeitos de movimento que o olho pega:
##   salto      um ponto do corpo anda num quadro mais do que um corpo consegue (teleporte)
##   joelho     a canela dobra para a frente da coxa (joelho ao contrário)
##   pe         o pé aponta para trás da canela (pé contrário)
##   pe_bacia   em pé, o pé apoiado aponta para trás da bacia
##   quadril    a bacia e o peito dobram ou torcem além do que a coluna deixa (quadril quebrado)
##   tranco     a bacia gira num quadro mais do que um corpo consegue
##   estica     coxa, canela, braço ou antebraço mudam de comprimento
##   lona       um ponto afunda na lona
##   curupira   o pé vira para fora da frente da canela (60°) ou, apoiado, da frente da bacia (85°), em qualquer posição
##   desliza    pé apoiado que escorrega (medido em U por segundo, só em pé)
## Cada defeito sai por situação (em pé, golpe, clinch, queda, chão, finalização, levantada, nocaute, reprise).
## `--lista=N` mostra os N piores, com a semente, o round e o relógio, para filmar com tools/luta3d_filme.gd.
## A prova reprova quando um tipo passa do teto por minuto de luta (`TETO`). `--solto` só mostra.

const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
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
const NAMES := ["bacia", "pescoço", "cabeça", "ombro0", "ombro1", "cotovelo0", "cotovelo1", "punho0", "punho1", "quadril0", "quadril1", "joelho0", "joelho1", "tornozelo0", "tornozelo1", "ponta0", "ponta1"]
## Quanto cada ponto pode andar num quadro de 1/60 s, em U (1 U = 21,5 cm). Bacia a 0,50 são 6,5 m/s; punho a 1,6 são 20 m/s.
const PASSO: Array[float] = [0.50, 0.60, 0.80, 0.75, 0.75, 1.25, 1.25, 1.70, 1.70, 0.55, 0.55, 1.25, 1.25, 1.75, 1.75, 2.00, 2.00]
## Defeitos por minuto de luta aceitos hoje, por tipo. Só pode descer.
const TETO := {"salto": 9.0, "joelho": 4.0, "pe": 4.0, "pe_bacia": 4.0, "quadril": 4.0, "tranco": 4.0, "estica": 4.0, "lona": 4.0, "curupira": 4.0}
const DEFAULT_PAIRS := ["boxe:muay_thai", "wrestling:karate", "jiu_jitsu:kickboxing", "judo:boxe"]

var _count := {}
var _frames := {}
var _events: Array = []
var _slide := {}
## Os tornozelos na lona de verdade no quadro anterior: o octógono gira embaixo da dupla.
var _planted: Array = [PackedVector3Array([Vector3.ZERO, Vector3.ZERO]), PackedVector3Array([Vector3.ZERO, Vector3.ZERO])]
var _csv: FileAccess = null
var _total := 0.0
var _diary := false
var _eye: Array = []
var _said := ""


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	var fights := int(_arg("lutas", "4"))
	var seed_v := int(_arg("semente", "11"))
	var rounds := int(_arg("rounds", "3"))
	var secs := float(_arg("secs", "0"))
	var list := int(_arg("lista", "30"))
	var loose := "--solto" in OS.get_cmdline_user_args()
	# `--sem`: a luta sem o passo que firma o corpo, para comparar.
	Steady.on = "--sem" not in OS.get_cmdline_user_args()
	var pairs := _arg("pares", ",".join(DEFAULT_PAIRS)).split(",")
	var div := _arg("div", "M77")
	_diary = "--diario" in OS.get_cmdline_user_args()
	if _arg("olho", "") != "":
		_eye = Array(_arg("olho", "").split(":"))
	if _arg("csv", "") != "":
		_csv = FileAccess.open(_arg("csv", ""), FileAccess.WRITE)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 1
	for n in fights:
		var pair := String(pairs[n % pairs.size()]).split(":")
		await _fight(pair[0], pair[1], seed_v + n * 7, rounds, secs, div)
	var minutes := maxf(_total / 60.0, 0.01)
	print("\nDEFEITOS DE MOVIMENTO · %.1f min de luta em %d luta(s)" % [minutes, fights])
	var kinds := ["salto", "joelho", "pe", "pe_bacia", "quadril", "tranco", "estica", "lona"]
	var ctxs := _frames.keys()
	ctxs.sort()
	var head := "  %-10s %8s" % ["tipo", "por min"]
	for c: String in ctxs:
		head += " %9s" % c.left(9)
	print(head)
	var fail := 0
	for k: String in kinds:
		var sum := 0
		var line := ""
		for c: String in ctxs:
			var v := int(_count.get(k + ":" + c, 0))
			sum += v
			line += " %9d" % v
		var rate := sum / minutes
		var ok := rate <= float(TETO[k])
		print("  %-10s %8.2f%s  %s" % [k, rate, line, "ok" if ok else "ACIMA DO TETO %.1f" % float(TETO[k])])
		if not ok:
			fail += 1
	var line2 := "  %-10s %8s" % ["quadros", ""]
	for c: String in ctxs:
		line2 += " %9d" % int(_frames[c])
	print(line2)
	print("  pé apoiado que escorrega, em pé: média %.2f U/s, p95 %.2f U/s, acima de 1,5 U/s em %.1f%% dos quadros (%d)" % [
		_mean(_slide.get("v", [])), _p95(_slide.get("v", [])), 100.0 * float(_slide.get("fast", 0)) / maxf(1.0, float((_slide.get("v", []) as Array).size())), (_slide.get("v", []) as Array).size()])
	print("\nPÉS · quanto a ponta vira da frente da canela e da frente da bacia")
	print("  %-20s %8s %7s %7s %7s %6s" % ["medida:situação", "quadros", ">45°", ">60°", ">85°", "pior"])
	var turns := _turns.keys()
	turns.sort()
	for k: String in turns:
		var row: Array = _turns[k]
		print("  %-20s %8d %6.1f%% %6.1f%% %6.1f%% %5.0f°" % [k, row[0], 100.0 * row[1] / row[0], 100.0 * row[2] / row[0], 100.0 * row[3] / row[0], row[4]])
	_events.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	if list > 0:
		print("\nPIORES (gravidade, tipo, situação, semente, round, relógio do round, tempo de tela, quem, detalhe)")
		for n in mini(list, _events.size()):
			var ev: Array = _events[n]
			print("  %5.2f %-9s %-10s s%d r%d %6.2f tela %7.2f  %s  %s" % [ev[0], ev[1], ev[2], ev[3], ev[4], ev[5], ev[6], ev[7], ev[8]])
	print("defeitos_probe: %s" % ("ok" if fail == 0 or loose else "%d tipo(s) acima do teto" % fail))
	if _csv != null:
		_csv.close()
	quit(1 if fail > 0 and not loose else 0)


static func _mean(list: Array) -> float:
	var s := 0.0
	for v: float in list:
		s += v
	return s / maxf(1.0, float(list.size()))


static func _p95(list: Array) -> float:
	if list.is_empty():
		return 0.0
	var copy := list.duplicate()
	copy.sort()
	return float(copy[mini(copy.size() - 1, int(copy.size() * 0.95))])


## Em que situação a dupla está: é ela que diz onde procurar o defeito.
func _context(st: FightStage2D, view: FightView3D, i: int) -> String:
	if st.in_replay():
		return "reprise"
	var rig: Rig2D = st.rigs[i]
	var type := String(st._act.get("type", "-"))
	if rig.ko or view._loose[i] != null or type in ["kd", "fim"] or st._ended:
		return "nocaute"
	if view._rising[i] != null or type == "levanta":
		return "levantada"
	if type == "fin":
		return "finaliz"
	if type == "queda":
		return "queda"
	var pos := String(st.st.get("pos", "solto"))
	if pos == "chao":
		return "chao"
	if pos == "clinch" or type in ["clinch", "solta"]:
		return "clinch"
	if type == "golpe":
		return "golpe"
	if type == "round" or st._between:
		return "intervalo"
	return "em_pe"


func _note(kind: String, ctx: String, weight: float, seed_v: int, e: FightEngine, clock: float, real: float, i: int, detail: String) -> void:
	var key := kind + ":" + ctx
	_count[key] = int(_count.get(key, 0)) + 1
	_events.append([weight, kind, ctx, seed_v, e.round_no, clock, real, "ABCD"[i], detail])
	if _csv != null:
		_csv.store_line("%s,%s,%.3f,%d,%d,%.2f,%.2f,%d,%s" % [kind, ctx, weight, seed_v, e.round_no, clock, real, i, detail])


## x: a canela dobra para trás da coxa (1) ou para a frente (-1). y: o pé aponta para a frente da canela (1) ou para trás (-1).
## w: graus de flexão. A mesma conta de tools/ground_legs_probe.gd.
static func knee(p: PackedVector3Array, s: int, pel: Basis) -> Vector4:
	var thigh := p[HP + s].direction_to(p[KN + s])
	var shin := p[KN + s].direction_to(p[AN + s])
	var hinge := pel.z.slide(thigh).normalized()
	var front := hinge.cross(thigh)
	var flex := rad_to_deg(thigh.angle_to(shin))
	var back := shin.slide(thigh)
	var bend := 1.0 if flex < 14.0 or absf(thigh.dot(pel.z)) > 0.85 else -back.normalized().dot(front)
	var face := (-back.normalized() if flex >= 14.0 else front)
	face = (Quaternion(thigh, shin) * face).slide(shin).normalized()
	# Pé em ponta (de joelhos, sentado no calcanhar) não tem lado: só conta o pé que vira em volta da canela.
	var flat := p[AN + s].direction_to(p[TO + s]).slide(shin)
	return Vector4(bend, flat.normalized().dot(face) if flat.length() > 0.45 else 1.0, 0.0, flex)


func _fight(ba: String, bb: String, seed_v: int, rounds: int, secs: float, div: String) -> void:
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var fa := FighterGenerator.make(w, div, 74.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, div, 74.0, 0, false, "USA")
	fa.base = ba
	fb.base = bb
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	e.setup(fa, fb, rounds, false, r, {"narrate": true})
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.size = Vector2(480, 320)
	st.intro = false
	var view := FightView3D.new()
	view.setup(st)
	view.size = Vector2(480, 320)
	root.add_child(view)
	st.set_process(false)
	view.set_process(false)
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var real := 0.0
	var bi := 0
	var was: Array = [PackedVector3Array(), PackedVector3Array()]
	var was_pel: Array = [Basis(), Basis()]
	var was_ctx := ["", ""]
	var was_take: Array = [[], []]
	var cut := [0, 0]
	var began := Time.get_ticks_msec()
	while not e.is_over() and (secs <= 0.0 or real < secs):
		e.begin_round()
		var clock := 0.0
		var tail := 0.0
		while secs <= 0.0 or real < secs:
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
			_total += DT
			if _diary:
				var now := "%s between=%s ended=%s fila=%d pos=%s" % [String(st._act.get("type", "-")), st._between, st._ended, st._queue.size(), String(st.st.get("pos", ""))]
				if now != _said:
					_said = now
					print("  %7.2f r%d %6.2f %s" % [real, e.round_no, clock, now])
			for i in 2:
				var fig: Dictionary = view._figs[i]
				# A pose que foi para a tela, já firmada (`steady_3d.gd`) e com os corpos afastados, em coordenadas da arena.
				var p: PackedVector3Array = PackedVector3Array() if bool(fig.walking) else Steady.points(fig)
				if p.size() < 17 or not (fig.root as Node3D).visible:
					was[i] = PackedVector3Array()
					continue
				var rig: Rig2D = st.rigs[i]
				var at: Transform3D = (fig.root as Node3D).transform
				var body: Human3D = fig.body
				var pel := at.basis * Basis(body.skel.get_bone_pose_rotation(Body3D.B_PELVIS))
				var chest := at.basis * Basis(body.skel.get_bone_pose_rotation(Body3D.B_CHEST))
				var u := float(fig.joints.U)
				var ctx := _context(st, view, i)
				_frames[ctx] = int(_frames.get(ctx, 0)) + 1
				# A reprise e o intervalo trocam a cena de um quadro para o outro: é corte de imagem, não teleporte.
				var scene_cut: bool = (ctx == "reprise") != (was_ctx[i] == "reprise") or ctx == "intervalo" or was_ctx[i] == "intervalo" or was_ctx[i] == ""
				# Dentro da reprise, a troca de tomada (e a vinheta por cima dela) também é corte.
				var take := [int(st.replay.get("take", -1)), float(st.replay.get("hold", 0.0)) > 0.0] if st.in_replay() else []
				# E o corte de câmera da transmissão: o que muda embaixo dele não se vê andar.
				if take != was_take[i] or float(view._shot_age) <= DT * 1.5:
					scene_cut = true
				was_take[i] = take
				if scene_cut:
					cut[i] = 3
				var old: PackedVector3Array = was[i]
				if old.size() == 17 and int(cut[i]) <= 0:
					var worst := 0.0
					var which := -1
					for n in 17:
						var over := p[n].distance_to(old[n]) / u / PASSO[n]
						if over > worst:
							worst = over
							which = n
					if worst > 1.0:
						_note("salto", ctx, worst, seed_v, e, clock, real, i, "%s andou %.0f cm num quadro (%s)" % [NAMES[which], p[which].distance_to(old[which]) * 21.5, _lance(st)])
					var turn := rad_to_deg(pel.get_rotation_quaternion().angle_to((was_pel[i] as Basis).get_rotation_quaternion()))
					if turn > 22.0:
						_note("tranco", ctx, turn / 22.0, seed_v, e, clock, real, i, "bacia girou %.0f° num quadro (%s)" % [turn, _lance(st)])
				cut[i] = int(cut[i]) - 1
				if _eye.size() == 3 and i == int(_eye[2]) and real >= float(_eye[0]) and real <= float(_eye[1]) and old.size() == 17:
					# `--olho=de:ate:quem`: quanto cada ponto andou neste quadro, em cm, antes e depois do passo que firma.
					var seen: PackedVector3Array = (fig.steady as Dictionary).get("raw", p) if fig.has("steady") else p
					var line := "  olho %.3f %s corte=%d plano=%s/%.2f reprise=%s" % [real, _lance(st), int(cut[i]), String(view._shot), float(view._shot_age),
						("%d t=%.3f espera=%s" % [int(st.replay.get("take", -1)), float(st.replay.get("t", 0.0)), st.replay.has("hold")]) if st.in_replay() else "-"]
					for n in 17:
						line += " %s %.0f" % [NAMES[n].left(3) + str(n), p[n].distance_to(old[n]) * 21.5]
					print(line)
					var gaps := ""
					for n in 17:
						gaps += " %.0f" % (p[n].distance_to(seen[n]) * 21.5)
					print("       firmado contra o lance (cm):" + gaps)
				# Deitado ou solto no nocaute, o corpo dobra de outro jeito: joelho e pé valem; quadril só em pé.
				var upright := p[HIP].y > 2.2 * u and (p[NECK] - p[HIP]).normalized().y > 0.55
				for s in 2:
					var got := knee(p, s, pel)
					if got.x < -0.35 and got.w > 22.0:
						_note("joelho", ctx, -got.x * got.w / 30.0, seed_v, e, clock, real, i, "perna %d dobra %.0f° para a frente (%s)" % [s, got.w, _lance(st)])
					# Pé deitado na lona (de joelhos, sentado): quem manda na direção dele é o chão.
					if got.y < -0.26 and not (p[TO + s].y < 0.05 * u and p[AN + s].y < 0.45 * u):
						_note("pe", ctx, -got.y, seed_v, e, clock, real, i, "pé %d para trás da canela, %.2f (%s)" % [s, got.y, _lance(st)])
					_foot_way(body, at.basis, p, pel, s, ctx, u, seed_v, e, clock, real, i, st)
					var foot := (p[TO + s] - p[AN + s]) * Vector3(1, 0, 1)
					var low := p[AN + s].y < 0.45 * u and p[TO + s].y < 0.30 * u
					if upright and low and foot.length() > 0.2 * u:
						var ahead := (pel.x * Vector3(1, 0, 1)).normalized()
						if foot.normalized().dot(ahead) < -0.42:
							_note("pe_bacia", ctx, -foot.normalized().dot(ahead), seed_v, e, clock, real, i, "pé %d apoiado aponta para trás da bacia (%s)" % [s, _lance(st)])
						if ctx in ["em_pe", "golpe"] and old.size() == 17 and int(cut[i]) < 0 and old[AN + s].y < 0.45 * u:
							var v := ((view.on_canvas(p[AN + s]) - (_planted[i] as PackedVector3Array)[s]) * Vector3(1, 0, 1)).length() / u / DT
							# Só o pé que não sai do chão conta: quem dá o passo arrasta de propósito.
							if absf(p[AN + s].y - old[AN + s].y) < 0.004 * u and p[AN + s].y < 0.30 * u:
								if not _slide.has("v"):
									_slide["v"] = []
									_slide["fast"] = 0
								(_slide.v as Array).append(v)
								if v > 1.5:
									_slide.fast = int(_slide.fast) + 1
					for bone: Array in [[HP + s, KN + s, rig.thigh_length], [KN + s, AN + s, rig.shin_length], [SH + s, EL + s, rig.upper_arm * rig.reach_k], [EL + s, WR + s, rig.forearm * rig.reach_k]]:
						var have := p[int(bone[0])].distance_to(p[int(bone[1])]) / u
						var off := have / maxf(0.01, float(bone[2])) - 1.0
						if absf(off) > 0.12:
							_note("estica", ctx, absf(off) * 5.0, seed_v, e, clock, real, i, "%s-%s com %+.0f%% do comprimento (%s)" % [NAMES[int(bone[0])], NAMES[int(bone[1])], off * 100.0, _lance(st)])
				if upright:
					var bend := rad_to_deg(pel.y.angle_to(chest.y))
					var twist := rad_to_deg(absf(pel.x.slide(pel.y).normalized().signed_angle_to(chest.x.slide(pel.y).normalized(), pel.y)))
					var lean := rad_to_deg(pel.y.angle_to((p[NECK] - p[HIP]).normalized()))
					if bend > 62.0 or twist > 78.0 or lean > 58.0:
						_note("quadril", ctx, maxf(maxf(bend / 62.0, twist / 78.0), lean / 58.0), seed_v, e, clock, real, i, "dobra %.0f° torção %.0f° bacia contra a coluna %.0f° (%s)" % [bend, twist, lean, _lance(st)])
				var deep := 0.0
				var where := -1
				for n in 17:
					if p[n].y < deep:
						deep = p[n].y
						where = n
				if deep < -0.10 * u:
					_note("lona", ctx, -deep / u * 5.0, seed_v, e, clock, real, i, "%s %.0f cm dentro da lona (%s)" % [NAMES[where], -deep * 21.5, _lance(st)])
				was[i] = p
				was_pel[i] = pel
				was_ctx[i] = ctx
			if not e.round_live and bi >= e.beats.size() and (clock >= FightEngine.ROUND_S or e.finished):
				tail += DT
				if st.idle() or tail > 40.0:
					break
		if not e.finished and e.round_no < e.rounds:
			e.between_rounds()
			# A avaliação médica do intervalo vem com o relógio do round que acabou: entra já, como na tela da luta.
			while bi < e.beats.size():
				st.add_beat(e.beats[bi])
				bi += 1
			if not e.finished:
				for i in 2:
					e.apply_corner(i)
	print("s%d %s x %s: %d round(s), %.0f s de tela, %s, %.0f s de máquina" % [seed_v, ba, bb, e.round_no, real, String(e.result.get("method", "?")) if e.finished else "decisão", (Time.get_ticks_msec() - began) / 1000.0])
	view.queue_free()
	st.queue_free()
	await process_frame


## Pé de curupira: quanto a ponta do pé vira em volta da canela que está na malha (frente da canela, onde fica a rótula), e
## quanto o pé de apoio aponta para fora da frente da bacia. Vale também deitado, onde `pe` não olha.
func _foot_way(body: Human3D, to_world: Basis, p: PackedVector3Array, pel: Basis, s: int, ctx: String, u: float, seed_v: int, e: FightEngine, clock: float, real: float, i: int, st: FightStage2D) -> void:
	var shin := p[KN + s].direction_to(p[AN + s])
	var way := p[AN + s].direction_to(p[TO + s])
	var flat := way.slide(shin)
	var front := (to_world * (body._world[Body3D.side_bone(s, Body3D.P_SHIN)] as Transform3D).basis.x).slide(shin)
	if flat.length() > 0.45 and front.length() > 0.01:
		var off := rad_to_deg(front.angle_to(flat))
		_keep_foot("canela:" + ctx, off)
		if off > 60.0:
			_note("curupira", ctx, off / 60.0, seed_v, e, clock, real, i, "pé %d vira %.0f° em volta da canela, tornozelo a %.2f (%s)" % [s, off, p[AN + s].y / u, _lance(st)])
	var level := way * Vector3(1, 0, 1)
	var ahead := pel.x * Vector3(1, 0, 1)
	if p[HIP].y > 2.2 * u and p[AN + s].y < 0.45 * u and level.length() > 0.5 and ahead.length() > 0.5:
		var off := rad_to_deg(ahead.angle_to(level))
		_keep_foot("bacia:" + ctx, off)
		if off > 85.0:
			_note("curupira", ctx, off / 85.0, seed_v, e, clock, real, i, "pé %d de apoio a %.0f° da frente da bacia (%s)" % [s, off, _lance(st)])


var _turns := {}


func _keep_foot(key: String, off: float) -> void:
	if not _turns.has(key):
		_turns[key] = [0, 0, 0, 0, 0.0]
	var row: Array = _turns[key]
	row[0] += 1
	row[1] += int(off > 45.0)
	row[2] += int(off > 60.0)
	row[3] += int(off > 85.0)
	row[4] = maxf(row[4], off)


func _lance(st: FightStage2D) -> String:
	var act: Dictionary = st._act
	var beat: Dictionary = act.get("b", {})
	var text := "%s" % String(act.get("type", "-"))
	for k: String in ["k", "td", "sub", "exit", "g"]:
		if String(beat.get(k, "")) != "":
			text += "/" + String(beat[k])
	return "%s p%.2f pos=%s:%s" % [text, float(act.get("p", 0.0)), String(st.st.get("pos", "")), String(st.st.get("g", ""))]
