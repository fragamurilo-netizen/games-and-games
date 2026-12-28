extends Node
## Fluxo do jogo: joga a prova com o robô e mede o que faz um esporte coletivo parecer de verdade, com a faixa real ao lado.
## bash tools/run.sh fluxo_test --ev=fut_m,basq_m [--sd=1] [--max=120] [--log=/caminho.json] (posições 5 vezes por segundo)
## Faixas: ordem de grandeza de jogo de alto nível, por minuto de bola em jogo. São estimativas de quem escreveu a ferramenta, não
## uma base oficial: servem para achar o que está muito fora, não para acertar a casa decimal. Aqui a partida é curta, então finalização e gol
## acontecem mais do que na vida real de propósito; o resto deve cair na faixa.
const REAL := {
	"futebol": {"passes": [14, 22], "certo": [74, 90], "posse": [7, 20], "toque": [1.0, 3.0], "seguidos": [2.5, 6.0], "enxame": [1.2, 2.6], "comp": [28, 48], "larg": [30, 52], "anda": [30, 50], "pique": [1, 9], "tras": [30, 55]},
	"futsal": {"passes": [24, 45], "certo": [70, 90], "posse": [6, 18], "toque": [0.8, 2.4], "seguidos": [2.5, 7.0], "enxame": [1.2, 3.0], "comp": [12, 24], "larg": [9, 18], "anda": [22, 45], "pique": [2, 14], "tras": [30, 60]},
	"areia": {"passes": [12, 28], "certo": [55, 85], "posse": [4, 14], "toque": [0.8, 2.6], "seguidos": [1.5, 5.0], "enxame": [1.0, 3.0], "comp": [10, 24], "larg": [9, 22], "anda": [25, 55], "pique": [1, 14], "tras": [20, 55]},
	"handebol": {"passes": [30, 60], "certo": [85, 98], "posse": [12, 32], "toque": [0.5, 2.0], "seguidos": [6, 22], "enxame": [2.0, 5.0], "comp": [4, 14], "larg": [12, 19], "anda": [30, 60], "pique": [1, 14], "tras": [35, 70]},
	"hoquei": {"passes": [12, 26], "certo": [68, 90], "posse": [6, 18], "toque": [1.0, 3.2], "seguidos": [2.0, 6.0], "enxame": [1.2, 2.8], "comp": [28, 48], "larg": [24, 48], "anda": [22, 45], "pique": [2, 12], "tras": [25, 55]},
	"polo": {"passes": [14, 34], "certo": [80, 97], "posse": [12, 30], "toque": [0.8, 3.5], "seguidos": [3, 14], "enxame": [1.5, 5.0], "comp": [3.5, 14], "larg": [9, 18], "anda": [0, 100], "pique": [0, 100], "tras": [30, 70]},
	"lacrosse": {"passes": [12, 34], "certo": [72, 94], "posse": [10, 34], "toque": [1.0, 4.0], "seguidos": [3, 14], "enxame": [1.0, 3.2], "comp": [10, 26], "larg": [14, 32], "anda": [30, 60], "pique": [1, 12], "tras": [30, 65]},
	"basquete": {"passes": [12, 26], "certo": [88, 98], "posse": [5.5, 12], "toque": [1.0, 4.0], "seguidos": [2, 6], "enxame": [2.0, 4.6], "comp": [6, 14], "larg": [9, 14.5], "anda": [30, 58], "pique": [1, 12], "tras": [25, 60]},
	"3x3": {"passes": [10, 30], "certo": [85, 98], "posse": [5, 11], "toque": [0.8, 3.5], "seguidos": [1.2, 5], "enxame": [1.0, 3.4], "comp": [4, 10], "larg": [6, 14], "anda": [25, 55], "pique": [1, 14], "tras": [25, 65]},
}

func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	for id: String in str(a.get("ev", "fut_m")).split(","):
		await _run(id, a)
	get_tree().quit()


func _run(id: String, a: Dictionary) -> void:
	seed(int(a.get("sd", 1)))
	var ev := Roster.event(id)
	Sport.draw_anim = false
	Cast.stub = true
	var hud := Hud.new()
	var s: TeamSport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", int(a.get("sd", 1))), hud, int(a.get("sd", 1)) + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	var fim := [false]
	s.finished.connect(func(_r: Array) -> void: fim[0] = true)
	var dt := 1.0 / 60.0
	var tt := 0.0
	var vivo := 0.0
	var parado := 0.0
	var dono: Mover = null
	var dono_t := 0.0
	var toques: Array[float] = []
	var field_stats := s.kind == "futebol"
	var passes := 0
	var certos := 0
	var atras := 0
	var posse_s := -1
	var posse_t := 0.0
	var posse_p := 0
	var posses: Array[float] = []
	var seq: Array[int] = []
	var saltos := 0
	var trombadas := 0
	var colados := {}
	var fim_posse := {"finalizou": 0, "perdeu": 0, "parou": 0}
	var chutou := false
	var onde := {}                    # fase e causa de cada posse perdida
	var fase := {"contra": 0.0, "arma": 0.0, "ataca": 0.0}
	var fase_ant := "arma"
	var passou := false
	var frente := 0.0                 # tempo de posse já no campo de ataque
	var pior := 0.0
	var enx := 0.0
	var comp := 0.0
	var larg := 0.0
	var larg_at := 0.0
	var comp_at := 0.0
	var nat := 0
	var nq := 0
	var vel := PackedInt32Array([0, 0, 0, 0, 0])
	var ant := {}
	var tm_ant := 0.0
	var chutes := 0
	var shot_ant := false
	var placar := [0, 0]
	var ultimo_solto: Mover = null
	var solto_p := Vector3.ZERO
	var reinicios := {}
	var st_ant := ""
	var log: Array = []
	var k := 0
	var anda := 2.0
	var cfg_sprint := float(s.C["sprint"])
	while tt < float(a.get("max", 200)) and not fim[0]:
		Ctl.poll()
		s.step(dt)
		tt += dt
		if s.phase != "play" or s.interval_active():
			ant.clear()
			continue
		# mede só o primeiro confronto: o placar e o relógio zeram na final
		if s.tm < tm_ant - 5.0:
			break
		tm_ant = s.tm
		placar = s.pts.duplicate()
		# O futebol já registra o lançamento e a recepção. Inclui passes
		# para fora e evita que um desarme ou uma bola escapada virem passe.
		if field_stats:
			var sent := _total(s, "passes")
			var received := _total(s, "completos")
			if sent > passes:
				passou = true
				solto_p = dono.p if dono != null else s.bp
			if received > certos:
				posse_p += received - certos
				if s.own != null and (s.bp.z - solto_p.z) * s.dz(s.own.data.s) < 0.5:
					atras += 1
			passes = sent
			certos = received
		if not s.shot.is_empty() and not shot_ant:
			chutes += 1
			chutou = true
		shot_ant = not s.shot.is_empty()
		k += 1
		for m: Mover in s.all:
			if ant.has(m) and not m.data.has("fora"):
				var pulo: float = Vector2(m.p.x - ant[m].x, m.p.z - ant[m].z).length()
				if pulo > 0.35 and not (s.st == "parada" and str(s.kick.get("tipo", "")) == "saida" and s.st_t < 0.1):
					saltos += 1
					if a.has("salto") and saltos < 14:
						print("   salto t=%.2f st=%s/%.2f tipo=%s jogador %d.%d %.1f m, de %s para %s" % [tt, s.st, s.st_t, str(s.kick.get("tipo", "-")), m.data["s"], m.data["i"], pulo, ant[m], m.p])
					pior = maxf(pior, pulo)
			ant[m] = m.p
		if s.st == "jogo":
			for i in s.all.size():
				for j in range(i + 1, s.all.size()):
					var o1: Mover = s.all[i]
					var o2: Mover = s.all[j]
					var par := i * 100 + j
					var v12 := (o2.p - o1.p).slide(Vector3.UP)
					if v12.length() < 0.62:
						# trombada: os corpos se encostam com pressa. Contada uma vez por encontro
						if not colados.has(par) and o1 != s.own and o2 != s.own and (o1.v - o2.v).dot(v12.normalized()) > 1.6:
							trombadas += 1
						colados[par] = true
					elif v12.length() > 0.9:
						colados.erase(par)
		if s.st != st_ant:
			if a.has("saidas") and s.st == "parada" and s.kick.has("tipo") and str(s.kick["tipo"]) == "lateral":
				print("   lateral t=%.1f fase %s  quem levava %s em (%.1f, %.1f) v %.1f  bola (%.1f, %.1f)  passe? %s  último solto %s" % [tt, fase_ant, "-" if dono == null else "%d.%d" % [dono.data["s"], dono.data["i"]], 0.0 if dono == null else dono.p.x, 0.0 if dono == null else dono.p.z, 0.0 if dono == null else dono.v.length(), s.kick["pos"].x, s.kick["pos"].z, passou, "-" if ultimo_solto == null else str(ultimo_solto.data["i"])])
			if s.st == "parada" and not s.kick.is_empty():
				var tp := str(s.kick.get("tipo", "?"))
				reinicios[tp] = int(reinicios.get(tp, 0)) + 1
			st_ant = s.st
		if s.st != "jogo":
			parado += dt
			dono = null
			ultimo_solto = null
			passou = false
			if posse_s >= 0:
				posses.append(posse_t)
				seq.append(posse_p)
				fim_posse["finalizou" if chutou else "parou"] += 1
				if chutou:
					onde[["eu", "rival"][posse_s] + " finalizou"] = int(onde.get(["eu", "rival"][posse_s] + " finalizou", 0)) + 1
				if not chutou:
					var kp := "%s %s->%s" % [["eu", "rival"][posse_s], fase_ant, str(s.kick.get("tipo", s.st)) + ("" if int(s.kick.get("s", -1)) != posse_s else " a favor")]
					onde[kp] = int(onde.get(kp, 0)) + 1
			chutou = false
			posse_s = -1
			posse_t = 0.0
			posse_p = 0
		else:
			vivo += dt
			if s.own != null:
				if s.own != dono:
					if not field_stats and dono == null and ultimo_solto != null and ultimo_solto != s.own:
						passes += 1
						if ultimo_solto.data["s"] == s.own.data["s"]:
							certos += 1
							posse_p += 1
							if (s.bp.z - solto_p.z) * s.dz(s.own.data["s"]) < 0.5:
								atras += 1
					dono = s.own
					dono_t = 0.0
				dono_t += dt
				fase[s.tat.modo] = float(fase[s.tat.modo]) + dt
				if int(s.own.data["s"]) != posse_s:
					if posse_s >= 0:
						posses.append(posse_t)
						seq.append(posse_p)
						fim_posse["finalizou" if chutou else "perdeu"] += 1
						if chutou:
							onde[["eu", "rival"][posse_s] + " finalizou"] = int(onde.get(["eu", "rival"][posse_s] + " finalizou", 0)) + 1
						else:
							var kk: String = ["eu ", "rival "][posse_s] + fase_ant + (" passe" if passou else " roubo")
							onde[kk] = int(onde.get(kk, 0)) + 1
					chutou = false
					posse_s = int(s.own.data["s"])
					posse_t = 0.0
					posse_p = 0
				fase_ant = s.tat.modo
				passou = false
			elif dono != null:
				if not field_stats:
					passou = s.rcv != null
				toques.append(dono_t)
				ultimo_solto = dono if s.shot.is_empty() else null
				solto_p = dono.p
				dono = null
			posse_t += dt
			if s.own != null and s.prog(int(s.own.data["s"]), s.own.p) > 0.5:
				frente += dt
			if k % 6 == 0:
				var n5 := 0
				for m: Mover in s.all:
					if not m.data.get("gk", false) and m.dist(s.bp) < 5.0:
						n5 += 1
				enx += n5
				for q in 2:
					var x0 := 1e9
					var x1 := -1e9
					var z0 := 1e9
					var z1 := -1e9
					for m: Mover in s.M[q]:
						if m.data.get("gk", false) or m.data.has("fora"):
							continue
						x0 = minf(x0, m.p.x)
						x1 = maxf(x1, m.p.x)
						z0 = minf(z0, m.p.z)
						z1 = maxf(z1, m.p.z)
						var v := Vector2(m.v.x, m.v.z).length()
						vel[0 if v < 0.4 else (1 if v < anda else (2 if v < cfg_sprint * 0.53 else (3 if v < cfg_sprint * 0.82 else 4)))] += 1
					comp += (z1 - z0) * 0.5
					larg += (x1 - x0) * 0.5
					if s.tat.modo == "ataca" and s.tat.lado == q and s.own != null:
						larg_at += x1 - x0
						comp_at += z1 - z0
						nat += 1
				nq += 1
		if a.has("log") and k % 12 == 0:
			var ps := []
			for m: Mover in s.all:
				ps.append([snappedf(m.p.x, 0.1), snappedf(m.p.z, 0.1), int(m.data["s"]), 1 if m == s.own else 0])
			log.append({"t": snappedf(tt, 0.01), "st": s.st, "b": [snappedf(s.bp.x, 0.1), snappedf(s.bp.y, 0.1), snappedf(s.bp.z, 0.1)], "p": ps})
	var nome := s.pitch if s.pitch in ["futsal", "areia"] else str(s.kind)
	var R: Dictionary = REAL.get(nome, REAL["futebol"])
	var mv := maxf(vivo / 60.0, 0.01)
	var tv := maxf(float(vel[0] + vel[1] + vel[2] + vel[3] + vel[4]), 1.0)
	print("== %s (%s)  placar %d a %d  %.0f s, bola em jogo %.0f%%, finalizações %d" % [id, nome, placar[0], placar[1], tt, 100.0 * vivo / maxf(vivo + parado, 0.1), chutes])
	print("   passes completos %d de %d" % [certos, passes])
	_linha("passes por minuto", passes / mv, R["passes"])
	_linha("passe certo %", 100.0 * certos / maxf(passes, 1), R["certo"])
	_linha("passe de lado ou para trás %", 100.0 * atras / maxf(certos, 1), R["tras"])
	_linha("segundos com a bola", _media(toques), R["toque"])
	_linha("posse (s)", _media(posses), R["posse"])
	_linha("passes por posse", _media(seq), R["seguidos"])
	_linha("gente a 5 m da bola", enx / maxf(nq, 1), R["enxame"])
	print("      trombadas sem bola/min      %8.1f" % (trombadas / maxf(vivo / 60.0, 0.1)))
	print("      bola que escapou do pé      %8d" % (int((s.stats.get("escapadas", [0, 0]) as Array)[0]) + int((s.stats.get("escapadas", [0, 0]) as Array)[1])))
	_linha("comprimento do time (m)", comp / maxf(nq, 1), R["comp"])
	_linha("largura do time (m)", larg / maxf(nq, 1), R["larg"])
	_linha("parado ou andando %", 100.0 * (vel[0] + vel[1]) / tv, R["anda"])
	_linha("em velocidade máxima %", 100.0 * vel[4] / tv, R["pique"])
	print("   velocidades: parado %.0f%%, andando %.0f%%, trote %.0f%%, corrida %.0f%%, pique %.0f%%   teleportes %d (pior %.1f m)   reinícios %s" % [100.0 * vel[0] / tv, 100.0 * vel[1] / tv, 100.0 * vel[2] / tv, 100.0 * vel[3] / tv, 100.0 * vel[4] / tv, saltos, pior, str(reinicios)])
	print("   ataque armado: largura %.1f m, profundidade %.1f m, %.0f%% do tempo" % [larg_at / maxf(nat, 1), comp_at / maxf(nat, 1), 100.0 * nat / maxf(nq, 1)])
	var tf := maxf(float(fase["contra"]) + float(fase["arma"]) + float(fase["ataca"]), 0.1)
	print("   tempo em cada fase: contra %.0f%%, arma %.0f%%, ataca %.0f%%   perdas: %s" % [100.0 * fase["contra"] / tf, 100.0 * fase["arma"] / tf, 100.0 * fase["ataca"] / tf, str(onde)])
	print("   posses: %s   posse no campo de ataque %.0f%%" % [str(fim_posse), 100.0 * frente / maxf(vivo, 0.1)])
	if a.has("log"):
		var f := FileAccess.open(str(a["log"]) + "_" + id + ".json", FileAccess.WRITE)
		f.store_string(JSON.stringify({"HL": s.HL, "HW": s.HW, "q": log}))
	Ctl.bot_on = false
	hud.queue_free()
	s.queue_free()
	Sfx.stop_loops()
	await get_tree().process_frame


func _total(s: TeamSport, key: String) -> int:
	if not s.stats.has(key):
		return 0
	return int(s.stats[key][0]) + int(s.stats[key][1])


func _media(v: Array) -> float:
	var x := 0.0
	for q in v:
		x += float(q)
	return x / maxf(v.size(), 1)


func _linha(nome: String, v: float, r: Array) -> void:
	var ok := v >= float(r[0]) and v <= float(r[1])
	print("   %s %-30s %6.1f   real %s a %s" % ["  " if ok else "!!", nome, v, str(r[0]), str(r[1])])
