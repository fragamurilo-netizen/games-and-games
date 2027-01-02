extends SceneTree
## Mede na luta 3D como cada lutador real se posta e anda, e confere com o perfil de movimento dele (`Movimento`).
## Cada um luta alguns segundos contra o mesmo atleta gerado, e só conta o tempo em pé sem golpe dele no ar.
## godot --headless --path . --script res://tools/movimento_palco_probe.gd -- [--nomes=a,b,c] [--segundos=14] [--parte=1/3] [--arq=saida.json] [--check]
## Com NDL_SEM_MOVIMENTO=1 mede como era antes. `--check` cobra que o palco mostre o perfil: quem tem a mão mais baixa na
## ficha tem a mão mais baixa na tela, e assim por diante (correlação de postos entre a régua e a medida).

const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const HIP := LooseBody.HIP
const NECK := LooseBody.NECK
const HEAD := LooseBody.HEAD
const SH := LooseBody.SH
const WR := LooseBody.WR
const TO := LooseBody.TO
const DT := 1.0 / 60.0
const NOMES := ["alex-pereira", "ilia-topuria", "sean-strickland", "islam-makhachev", "tom-aspinall", "alexander-volkanovski", "petr-yan",
	"merab-dvalishvili", "ciryl-gane", "jiri-prochazka", "justin-gaethje", "charles-oliveira", "max-holloway", "israel-adesanya", "khamzat-chimaev",
	"sean-omalley", "stephen-thompson", "dricus-du-plessis", "robert-whittaker", "leon-edwards", "kamaru-usman", "carlos-prates", "paulo-costa", "derrick-lewis"]
## Cada medida e o campo do perfil que ela mostra.
const PARES := {"mao_f": "mao_f", "mao_t": "mao_t", "longe": "longe_f", "perfil": "perfil", "tronco": "tronco", "altura": "altura", "quica": "quica", "fintas": "finta"}
## Correlação mínima com o perfil em cada medida (`--check`), com a lista inteira.
const PISO := {"mao_f": 0.75, "mao_t": 0.60, "longe": 0.45, "perfil": 0.60, "tronco": 0.60, "altura": 0.40, "quica": 0.35, "fintas": 0.45}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var names: Array = NOMES.duplicate()
	var seconds := 14.0
	var part := Vector2i(1, 1)
	var file := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nomes="):
			names = Array(a.substr(8).split(","))
		elif a.begins_with("--segundos="):
			seconds = float(a.substr(11))
		elif a.begins_with("--parte="):
			part = Vector2i(int(a.substr(8).get_slice("/", 0)), int(a.substr(8).get_slice("/", 1)))
		elif a.begins_with("--arq="):
			file = a.substr(6)
	AppSettings.sound = false
	AppSettings.music = false
	RealWorld.pending = true
	var w := WorldGenerator.generate(2027)
	var cast := {}
	for f: Fighter in w.fighters.values():
		if RealWorld.is_real_fighter(f) and not f.retired:
			cast[OwnStyle.key(f)] = f
	var got := {}
	for n in names.size():
		if n % part.y != part.x - 1:
			continue
		if not cast.has(names[n]):
			print("fora do elenco: ", names[n])
			continue
		got[names[n]] = await _measure(w, cast[names[n]], seconds)
	var fields := ["mao_f", "mao_t", "longe", "perfil", "tronco", "comp", "larg", "altura", "quica", "cabeca", "passos", "dist", "fintas"]
	print("%-24s" % "atleta" + "  ".join(PackedStringArray(fields.map(func(k: String) -> String: return k.lpad(7)))))
	for key: String in got:
		print("%-24s" % key + "  ".join(PackedStringArray(fields.map(func(k: String) -> String: return ("%.2f" % got[key][k]).lpad(7)))))
	if file != "":
		FileAccess.open(file, FileAccess.WRITE).store_string(JSON.stringify(got))
	var bad := 0
	if got.size() >= 8:
		for k: String in PARES:
			var x: Array = []
			var y: Array = []
			for key: String in got:
				x.append(float(got[key]["_" + String(PARES[k])]))
				y.append(float(got[key][k]))
			var c := _rank_corr(x, y)
			print("correlação %-7s %.2f" % [k, c])
			if "--check" in OS.get_cmdline_user_args() and c < float(PISO[k]):
				printerr("FALHA: o palco não mostra ", k, " do perfil (", c, ")")
				bad += 1
	quit(1 if bad > 0 else 0)


func _measure(w: GameWorld, fa: Fighter, seconds: float) -> Dictionary:
	var keep := w.rng.state
	w.rng.seed = 41
	var fb := FighterGenerator.make(w, fa.division, 72.0, 0, fa.is_female(), "USA")
	w.rng.state = keep
	fb.base = "mma"
	fb.base2 = ""
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = 7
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
	await process_frame
	st.set_process(false)
	view.set_process(false)
	var sum := {}
	for k in ["mao_f", "mao_t", "longe", "perfil", "tronco", "comp", "larg", "altura", "quica", "cabeca", "passos", "dist", "fintas"]:
		sum[k] = 0.0
	var clock := 0.0
	var real := 0.0
	var bi := 0
	var n := 0
	var guard := 0
	var last_hip := INF
	var last_head := Vector3.INF
	var air := [false, false]
	var doing := 0
	var tall := []
	e.begin_round()
	while guard < seconds * 60.0 and real < seconds * 6.0 and e.round_live:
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
		var fig: Dictionary = view._figs[0]
		var rig: Rig2D = fig.rig
		var p: PackedVector3Array = PackedVector3Array() if bool(fig.walking) else Steady.points(fig)
		var q: PackedVector3Array = PackedVector3Array() if bool(view._figs[1].walking) else Steady.points(view._figs[1])
		var kind := String(st._act.get("type", ""))
		var free: bool = String(st.st.get("pos", "")) == "solto" and not st.in_replay() and not (kind != "" and kind != "move" and kind != "estudo" and kind != "pausa" and kind != "finta")
		if p.size() < 17 or q.size() < 17 or not free or real < 1.5:
			last_hip = INF
			last_head = Vector3.INF
			continue
		guard += 1
		var u := float(fig.joints.U)
		var front := ((q[HIP] - p[HIP]) * Vector3(1, 0, 1)).normalized()
		var side := front.cross(Vector3.UP)
		# 0 é a perna "n", 1 a "f", nos pares de pontos; a da frente é a de quem está mais perto do outro.
		var lead := 0 if p[TO].dot(front) > p[TO + 1].dot(front) else 1
		var rear := 1 - lead
		sum.mao_f += (p[WR + lead].y - p[HEAD].y) / u
		sum.mao_t += (p[WR + rear].y - p[HEAD].y) / u
		sum.longe += (p[WR + lead] - p[HEAD]).dot(front) / u
		var line := (p[SH + lead] - p[SH + rear]) * Vector3(1, 0, 1)
		sum.perfil += rad_to_deg(atan2(line.dot(front), absf(line.dot(side))))
		var trunk := p[NECK] - p[HIP]
		sum.tronco += rad_to_deg(atan2(trunk.dot(front), trunk.y))
		var feet := p[TO + lead] - p[TO + rear]
		sum.comp += absf(feet.dot(front)) / u
		sum.larg += absf(feet.dot(side)) / u
		tall.append(p[HIP].y / u / (rig.thigh_length + rig.shin_length))
		sum.dist += (q[HIP] - p[HIP]).length() / u
		if last_hip < INF:
			sum.quica += absf(p[HIP].y - last_hip) / u * 60.0
			sum.cabeca += absf((p[HEAD] - last_head).dot(side)) / u * 60.0
		last_hip = p[HIP].y
		last_head = p[HEAD]
		for s in 2:
			var up: bool = p[TO + s].y / u > 0.11
			if up and not bool(air[s]):
				sum.passos += 1.0
			air[s] = up
		var gesture: Array = view._capture._gesture[0]
		var now := int(gesture[0]) if not gesture.is_empty() else 0
		if now != doing and now in [1, 2, 3, 4, 5, 6]:
			sum.fintas += 1.0
		doing = now
		n += 1
	for k: String in sum:
		sum[k] = float(sum[k]) / maxf(1.0, n)
	# A altura da base é a do meio das medidas: a troca de nível e o passo largo abaixam o corpo, e não são a base.
	tall.sort()
	sum.altura = float(tall[tall.size() / 2]) if not tall.is_empty() else 0.0
	sum.passos = float(sum.passos) * 60.0
	sum.fintas = float(sum.fintas) * 3600.0
	sum["quadros"] = n
	var m := Movimento.de(fa)
	for k: String in PARES.values():
		sum["_" + k] = float(m.get(k, 0.0))
	view.queue_free()
	await process_frame
	return sum


static func _ranks(v: Array) -> Array:
	var order := range(v.size())
	order.sort_custom(func(a: int, b: int) -> bool: return float(v[a]) < float(v[b]))
	var out := []
	out.resize(v.size())
	var i := 0
	while i < order.size():
		var j := i
		while j + 1 < order.size() and is_equal_approx(float(v[order[j + 1]]), float(v[order[i]])):
			j += 1
		for k in range(i, j + 1):
			out[order[k]] = (i + j) * 0.5
		i = j + 1
	return out


static func _rank_corr(x: Array, y: Array) -> float:
	var a := _ranks(x)
	var b := _ranks(y)
	var n := float(a.size())
	var ma := 0.0
	var mb := 0.0
	for i in a.size():
		ma += float(a[i]) / n
		mb += float(b[i]) / n
	var ab := 0.0
	var aa := 0.0
	var bb := 0.0
	for i in a.size():
		ab += (float(a[i]) - ma) * (float(b[i]) - mb)
		aa += pow(float(a[i]) - ma, 2.0)
		bb += pow(float(b[i]) - mb, 2.0)
	return ab / maxf(0.0001, sqrt(aa * bb))
