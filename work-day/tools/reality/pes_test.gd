extends Node
## Mede o que faz um corpo parecer robô, sem tela: pé apoiado que desliza (cm/s), junta que salta entre dois quadros,
## mão longe do que devia segurar, pé dentro do chão e quadril dentro do assento. Cada cena acompanha gente de verdade
## andando, parando, virando, sentando e conversando a 60 quadros por segundo.
##   godot --headless --path . -- --tool=reality/pes_test [--n=6] [--cena=andar,virar] [--detalhe=1] [--limites=0]
const Avatar = preload("res://scripts/reality/view/avatar.gd")
const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")
const B = preload("res://scripts/actors/human_builder.gd")
const DT := 1.0 / 60.0
const JUMP := 9.0                 # graus que uma junta pode ganhar de um quadro para o outro além do que já vinha girando
const NAMES := ["raiz", "coluna", "peito", "pescoco", "cabeca", "ombro_e", "braco_e", "antebraco_e", "mao_e", "ombro_d", "braco_d", "antebraco_d", "mao_d", "coxa_e", "canela_e", "pe_e", "coxa_d", "canela_d", "pe_d"]
## cena -> [deslize médio (cm/s), pior de cada 20 (cm/s), saltos por minuto]
const LIMITS := {"andar": [6.0, 20.0, 6.0], "virar": [4.0, 14.0, 4.0], "conversar": [1.2, 5.0, 3.0], "sentar": [6.0, 24.0, 6.0], "sentado": [2.0, 8.0, 3.0], "usar": [3.0, 12.0, 8.0], "deitar": [99.0, 99.0, 6.0], "nervoso": [6.0, 22.0, 8.0]}

var args := {"n": "6", "cena": "", "detalhe": "0", "limites": "1", "semente": "7"}
var people: Array = []
var m := {}                       # medidas da cena em curso
var _last := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	Wardrobe.data()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args["semente"])
	for i in int(args["n"]):
		var a := Avatar.new()
		add_child(a)
		var lk := Wardrobe.random_looks("f" if i % 2 == 0 else "m", rng.randi_range(21, 65), rng)
		a.setup(lk, int(lk["semente"]))
		people.append(a)
	while not people.all(func(a: Node3D) -> bool: return a.ready_body()):
		for a: Node3D in people:
			a.tick({}, 0.0, 0.0)
		await get_tree().process_frame
	Avatar.crowd.clear()              # aqui cada um anda sozinho
	var bad := 0
	var scenes := {"andar": _walk, "virar": _turn, "conversar": _chat, "nervoso": _moody, "sentar": _sit, "sentado": _seated, "usar": _use, "deitar": _bed}
	print("%-10s %9s %9s %9s %10s %9s %9s %9s %9s" % ["cena", "desliza", "pior 1/20", "cm/apoio", "saltos/min", "pior salto", "mão cm", "pé<chão", "assento"])
	for k: String in scenes:
		if args["cena"] != "" and not k in str(args["cena"]).split(","):
			continue
		m = {"slip": [], "run": [], "jumps": 0, "top": 0.0, "who": {}, "skid": {}, "hand": 0.0, "low": 0.0, "seat": 0.0, "t": 0.0}
		for a: Node3D in people:
			_last = {}
			(scenes[k] as Callable).call(a)
		var s: Array = m["slip"]
		s.sort()
		var mean := 0.0
		for v: float in s:
			mean += v
		mean /= maxf(1.0, s.size())
		var p95: float = s[s.size() * 19 / 20] if not s.is_empty() else 0.0
		var run := 0.0
		for v: float in m["run"]:
			run += v
		run /= maxf(1.0, (m["run"] as Array).size())
		var rate := float(m["jumps"]) / maxf(0.01, float(m["t"]) / 60.0)
		print("%-10s %9.1f %9.1f %9.1f %10.1f %9.0f° %9.1f %9.1f %9.1f" % [k, mean, p95, run, rate, m["top"], m["hand"] * 100.0, m["low"] * 100.0, m["seat"] * 100.0])
		if args["detalhe"] == "1":
			var who: Dictionary = m["who"]
			var ks := who.keys()
			ks.sort_custom(func(x: String, y: String) -> bool: return who[x] > who[y])
			for q: String in ks.slice(0, 14):
				print("      %4d x %s" % [who[q], q])
			who = m["skid"]
			ks = who.keys()
			ks.sort_custom(func(x: String, y: String) -> bool: return who[x] > who[y])
			for q: String in ks.slice(0, 9):
				print("      %6.0f cm %s" % [who[q], q])
		var lim: Array = LIMITS[k]
		if mean > lim[0] or p95 > lim[1] or rate > lim[2]:
			bad += 1
			print("  ACIMA DO LIMITE em ", k)
		await get_tree().process_frame
	print("OK" if bad == 0 else "%d cenas acima do limite" % bad)
	get_tree().quit(0 if bad == 0 or args["limites"] == "0" else 1)


# ------------------------------------------------------------------ medida

func step(a: Node3D, st: Dictionary, tag: String) -> void:
	a.tick(st, DT, DT)
	var an: Object = a.anim
	m["t"] += DT
	var g: Transform3D = a.global_transform
	var lying: bool = an.pose in Avatar.Anim.LYING or an.pose in Avatar.Anim.WATER or an._blend < 1.0 and an._from_pose in Avatar.Anim.LYING
	var now := {"rot": an._cur_rot.duplicate(), "feet": []}
	var seated: bool = Avatar.Anim.seated(an.pose) and an._blend >= 1.0
	for s: int in [1, -1]:
		var toe: Vector3 = g * (an.fk(an._cur_rot, an._cur_root, B.Bn.DEDOS_PE_E if s == 1 else B.Bn.DEDOS_PE_D) as Transform3D).origin
		var ft: Transform3D = an.fk(an._cur_rot, an._cur_root, B.PE_E if s == 1 else B.PE_D)
		var ank: Vector3 = g * ft.origin
		var ty := toe.y - g.origin.y - _toe_rest(an)
		var hy := ank.y - g.origin.y - float(an.j["ankle"])
		# o ponto que toca o chão: calcanhar ou bola do pé, o que estiver mais baixo
		var ball := ty <= hy + 0.004
		(now["feet"] as Array).append({"ball": ball, "at": toe if ball else ank, "h": minf(ty, hy)})
		if not lying:
			m["low"] = maxf(m["low"], -minf(ty, hy))
	if seated and not lying and an.pose != "sentado_borda" and an.pose != "relaxar":
		var hip: float = float(an.j.get("hip", 0.9)) + an._cur_root.y
		m["seat"] = maxf(m["seat"], float(an.seat_h) + 0.045 * an.H - hip)
	for c: Dictionary in an.contacts:
		var hand: Transform3D = an.fk(an._cur_rot, an._cur_root, B.MAO_E if c["side"] == 1 else B.MAO_D)
		if an._blend >= 1.0 and not an._spring:
			m["hand"] = maxf(m["hand"], absf(hand.origin.distance_to(c["at"]) - sqrt(pow(0.05 * an.H, 2.0) + 0.022 * 0.022)))
	if not _last.is_empty():
		for i in 2:
			var f: Dictionary = now["feet"][i]
			var o: Dictionary = _last["feet"][i]
			if not lying and f["h"] < 0.012 and o["h"] < 0.012 and f["ball"] == o["ball"]:
				var d := Vector2(f["at"].x - o["at"].x, f["at"].z - o["at"].z).length()
				(m["slip"] as Array).append(d / DT * 100.0)
				if d > 0.002:
					var why := "%s em %s, estado %d" % [tag, an.pose, an.feet.state[i] if an.get("feet") != null else -1]
					m["skid"][why] = float(m["skid"].get(why, 0.0)) + d * 100.0
				_last["acc%d" % i] = float(_last.get("acc%d" % i, 0.0)) + d
			elif float(_last.get("acc%d" % i, 0.0)) > 0.0:
				(m["run"] as Array).append(float(_last["acc%d" % i]) * 100.0)
				_last["acc%d" % i] = 0.0
			now["acc%d" % i] = _last.get("acc%d" % i, 0.0)
		var vel := PackedFloat32Array()
		vel.resize(19)
		var hit := -1
		var most := 0.0
		for b in 19:
			vel[b] = rad_to_deg((_last["rot"][b] as Quaternion).angle_to(now["rot"][b]))
			if _last.has("vel"):
				var j: float = vel[b] - (_last["vel"] as PackedFloat32Array)[b]
				if j > most:
					most = j
					hit = b
		now["vel"] = vel
		m["top"] = maxf(m["top"], most)
		if most > JUMP:
			m["jumps"] += 1
			var key := "%s: %s em %s" % [tag, NAMES[hit], an.pose]
			m["who"][key] = int(m["who"].get(key, 0)) + 1
			if args["detalhe"] == "2" and hit > 12:
				var ft: Object = an.feet
				var q := 0 if hit < 16 else 1
				var fx := func(rot: Array, b: int) -> float: return rad_to_deg(2.0 * atan2((rot[b] as Quaternion).x, (rot[b] as Quaternion).w))
				var kb: int = 14 if q == 0 else 17
				print("  %s %s v %.0f->%.0f est %d->%d bola %s ph %.2f walk %.2f joelho %.0f->%.0f coxa %.0f->%.0f pe %.0f->%.0f push %.2f drop %.3f off %.3f esp %s bl %.2f" % [key, a.get_index(), (_last["vel"] as PackedFloat32Array)[hit], vel[hit], int(_last.get("st", [9, 9])[q]), ft.state[q], ft._ball[q], an._phase, an._walk_k, fx.call(_last["rot"], kb), fx.call(now["rot"], kb), fx.call(_last["rot"], kb - 1), fx.call(now["rot"], kb - 1), fx.call(_last["rot"], kb + 1), fx.call(now["rot"], kb + 1), ft._push[q], ft._drop, (ft._off[q] as Vector3).length(), an._spring, an._blend])
	now["st"] = an.feet.state.duplicate() if an.get("feet") != null else [0, 0]
	_last = now


func _toe_rest(an: Object) -> float:
	if not an.has_meta("toe"):
		var y: float = an.j["ankle"]
		y += (an.sk.get_bone_rest(B.Bn.DEDOS_PE_E) as Transform3D).origin.y
		an.set_meta("toe", y)
	return an.get_meta("toe")


func hold(a: Node3D, st: Dictionary, secs: float, tag: String) -> void:
	for f in int(secs / DT):
		step(a, st, tag)


## Vai pelo caminho como o palco manda: o alvo é meio metro à frente do corpo, sem passar da simulação.
func go(a: Node3D, pts: Array, v: float, end: Dictionary, tag: String) -> void:
	var len := 0.0
	var at := [0.0]
	for i in range(1, pts.size()):
		len += (pts[i] as Vector3).distance_to(pts[i - 1])
		at.append(len)
	var on := func(x: float) -> Array:
		for i in range(1, pts.size()):
			if x <= at[i] or i == pts.size() - 1:
				var d: Vector3 = pts[i] - pts[i - 1]
				return [(pts[i - 1] as Vector3).lerp(pts[i], clampf((x - at[i - 1]) / maxf(at[i] - at[i - 1], 0.001), 0.0, 1.0)), atan2(d.x, d.z)]
		return [pts[-1], 0.0]
	var s := 0.0
	var sim := 0.0
	for f in int((len / v + 4.0) / DT):
		sim = minf(len, sim + v * DT)
		var best := INF
		var near := s
		for k in 13:
			var x := s + k * 0.1
			if x <= len + 0.1:
				var d: float = a.position.distance_squared_to(on.call(x)[0])
				if d < best:
					best = d
					near = minf(x, len)
		s = near
		if len - s < 0.25 and sim >= len:
			break
		var to: Array = on.call(minf(s + 0.5, maxf(sim, s)))
		step(a, {"pos": to[0], "yaw": to[1], "moving": true, "lag": sim - s, "pace": v}, tag)
	hold(a, end, 1.6, tag + "/chegou")


# ------------------------------------------------------------------ cenas

func _start(a: Node3D, st: Dictionary) -> void:
	st = st.duplicate()
	st["warp"] = true
	a.tick(st, 0.0, 0.0)
	st["warp"] = false
	for f in 20:
		a.tick(st, DT, DT)
	_last = {}


func _walk(a: Node3D) -> void:
	_start(a, {"pos": Vector3.ZERO, "yaw": 0.0, "pose": "em_pe"})
	go(a, [Vector3.ZERO, Vector3(0, 0, 4)], 1.25, {"pos": Vector3(0, 0, 4), "yaw": 0.0, "pose": "em_pe"}, "reto")
	go(a, [Vector3(0, 0, 4), Vector3(0, 0, 7), Vector3(3, 0, 7), Vector3(3, 0, 5)], 1.05, {"pos": Vector3(3, 0, 5), "yaw": -1.0, "pose": "ouvir"}, "esquina")
	go(a, [Vector3(3, 0, 5), Vector3(2.2, 0, 5.2)], 0.9, {"pos": Vector3(2.2, 0, 5.2), "yaw": 0.4, "pose": "em_pe"}, "curtinho")
	go(a, [Vector3(2.2, 0, 5.2), Vector3(2.2, 0, 0)], 1.6, {"pos": Vector3(2.2, 0, 0), "yaw": PI, "pose": "em_pe"}, "com pressa")


func _turn(a: Node3D) -> void:
	_start(a, {"pos": Vector3.ZERO, "yaw": 0.0, "pose": "em_pe"})
	for y: float in [0.6, -0.9, 1.4, -2.0, 0.2]:
		hold(a, {"pos": Vector3.ZERO, "yaw": y, "pose": "em_pe"}, 2.2, "vira")
	for y: float in [1.0, -0.3]:
		hold(a, {"pos": Vector3(0.12, 0, 0.1) * y, "yaw": y, "pose": "conversar", "talking": true}, 2.5, "vira falando")


func _chat(a: Node3D) -> void:
	_start(a, {"pos": Vector3.ZERO, "yaw": 0.0, "pose": "ouvir"})
	var look := Vector3(0.3, 1.6, 1.4)
	for q: Array in [["ouvir", false, 9.0, "neutro"], ["conversar", true, 7.0, "felicidade"], ["ouvir", false, 4.0, "neutro"], ["rir", false, 3.0, "felicidade"], ["conversar", true, 8.0, "neutro"], ["discutir", true, 6.0, "raiva"],
			["ouvir", false, 3.0, "raiva"], ["chorar", false, 4.0, "tristeza"], ["em_pe", false, 22.0, "neutro"], ["apontar", false, 3.0, "neutro"], ["em_pe", false, 2.0, "neutro"]]:
		hold(a, {"pos": Vector3.ZERO, "yaw": 0.0, "pose": q[0], "talking": q[1], "emotion": q[3], "emo_w": 0.7, "look_at": look, "mouth": 0.4 if q[1] else -1.0}, q[2], q[0])


## A conversa de verdade: a fala troca de dono a toda hora e a pose muda antes de a anterior terminar de entrar.
func _moody(a: Node3D) -> void:
	_start(a, {"pos": Vector3.ZERO, "yaw": 0.0, "pose": "ouvir"})
	var poses := ["conversar", "ouvir", "discutir", "em_pe", "rir", "ouvir", "conversar", "discutir", "ouvir"]
	for i in 40:
		var p: String = poses[i % poses.size()]
		hold(a, {"pos": Vector3(0.05 * (i % 3), 0, 0), "yaw": 0.25 * sin(i * 1.7), "pose": p, "talking": p in ["conversar", "discutir"], "look_at": Vector3(sin(i * 2.0), 1.6, 1.5)}, 0.35 + 0.3 * (i % 4), p)


func _sit(a: Node3D) -> void:
	var seat := Vector3(0, 0, 2)
	_start(a, {"pos": Vector3(0.6, 0, 5), "yaw": PI, "pose": "em_pe"})
	for p: String in ["sentado", "comer", "relaxar"]:
		go(a, [a.position * Vector3(1, 0, 1), seat + Vector3(0, 0, 0.7)], 1.1, {"pos": seat, "yaw": 0.0, "pose": p, "seat": 0.46}, "senta " + p)
		hold(a, {"pos": seat, "yaw": 0.0, "pose": p, "seat": 0.46}, 3.0, p)
		hold(a, {"pos": seat, "yaw": 0.0, "pose": "sentado_falando", "seat": 0.46, "talking": true}, 3.0, p + " e fala")
		go(a, [seat, seat + Vector3(1.0, 0, 2.4)], 1.1, {"pos": seat + Vector3(1.0, 0, 2.4), "yaw": 1.0, "pose": "em_pe"}, "levanta")


func _seated(a: Node3D) -> void:
	_start(a, {"pos": Vector3.ZERO, "yaw": 0.0, "pose": "sentado", "seat": 0.46})
	for p: String in ["sentado", "sentado_falando", "sentado", "sentado_triste", "jogar_cartas", "comer"]:
		hold(a, {"pos": Vector3.ZERO, "yaw": 0.0, "pose": p, "seat": 0.46, "talking": p == "sentado_falando", "look_at": Vector3(1, 1.2, 1)}, 45.0 if p == "sentado" else 14.0, p)


func _use(a: Node3D) -> void:
	_start(a, {"pos": Vector3.ZERO, "yaw": 0.0, "pose": "em_pe"})
	for p: String in ["cozinhar", "beber", "petiscar", "prateleira", "cafe", "lavar_louca", "escovar", "espelho", "limpar", "treinar", "cabide", "em_pe"]:
		hold(a, {"pos": Vector3.ZERO, "yaw": 0.0, "pose": p}, 12.0, p)


func _bed(a: Node3D) -> void:
	var bed := Vector3(0, 0, 0)
	_start(a, {"pos": Vector3(2.0, 0, 1.0), "yaw": -1.5, "pose": "em_pe"})
	var gate := Vector3(1.15, 0, 0)
	go(a, [Vector3(2, 0, 1), gate], 1.0, {"pos": bed, "yaw": 0.0, "pose": "dormir", "seat": 0.5, "gate": gate, "out": PI * 0.5}, "deita")
	hold(a, {"pos": bed, "yaw": 0.0, "pose": "dormir", "seat": 0.5, "gate": gate, "out": PI * 0.5}, 90.0, "dorme")
	hold(a, {"pos": gate, "yaw": PI * 0.5, "pose": "em_pe"}, 4.0, "levanta da cama")
