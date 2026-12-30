extends "res://tools/season_probe.gd"
## Sonda da coletiva e da entrevista (Press): joga N anos como empresário e, em toda luta da casa,
## responde a coletiva (sempre a mesma resposta ou em rodízio) e dá a entrevista depois. Mostra
## vitórias por resposta, nocautes, promessas cumpridas, confusões, multas, rivalidades e
## disputas de cinturão. Serve para ver se nenhuma resposta virou a certa.
## godot --headless --path . --script res://tools/press_probe.gd -- --years=6 [--pick=rot|respeito|provocar|prometer|nada] [--seed=2027]


func _initialize() -> void:
	var years := 6
	var pick := "rot"
	var seed_v := 2027
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--years="):
			years = int(a.substr(8))
		elif a.begins_with("--pick="):
			pick = a.substr(7)
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, seed_v)
	var keys := ["respeito", "provocar", "prometer"]
	var st := {}
	for k in keys + ["nada"]:
		st[k] = {"n": 0, "w": 0, "fin": 0, "kept": 0, "brawl": 0, "fine": 0.0}
	var talks := {}
	var titles := 0
	var lines := {}
	var quotes := {}
	var bad: Array = []
	var n := 0
	for i in years * 52:
		_manager_turn(w, false)
		var before: Array = []
		for b: Bout in Career.pending_user_bouts(w):
			var k := pick
			if pick == "rot":
				k = keys[n % 3]
			n += 1
			if k != "nada":
				if not Press.presser_open(w, b):
					print("coletiva fechada? luta %d" % b.id)
				var opts := Press.presser_options(w, b)
				if opts.size() != 3:
					print("opções erradas: %d" % opts.size())
				for o0: Dictionary in opts:
					var qt := String(o0["quote"])
					quotes[qt] = true
					if qt.contains("%") or qt.contains("{") or qt.contains("|"):
						bad.append(qt)
				var res := Press.presser_pick(w, b, k)
				if String(res["text"]) == "":
					print("sem manchete: %s" % k)
				var ol := Press.opp_line(w, b)
				lines[ol] = int(lines.get(ol, 0)) + 1
			b.set_meta(&"k", k)
			b.set_meta(&"me", Press.mine(w, b))
			if b.title:
				titles += 1
			before.append(b)
		Career.advance_week(w, true)
		for b: Bout in before:
			if b.status != "feita":
				continue
			var k2 := String(b.get_meta(&"k"))
			# Guardado antes da luta: o atleta infeliz pode sair da equipe na mesma semana.
			var me: Fighter = b.get_meta(&"me")
			var s: Dictionary = st[k2]
			s["n"] += 1
			var wid := int(b.result.get("winner_id", -1))
			if wid == me.id:
				s["w"] += 1
				if String(b.result.get("method", "")) != "DEC":
					s["fin"] += 1
			if k2 == "prometer" and wid == me.id and String(b.result.get("method", "")) in (["KO", "TKO"] if String(b.press.get("kind", "ko")) == "ko" else ["FIN"]):
				s["kept"] += 1
			if bool(b.press.get("brawl", false)):
				s["brawl"] += 1
			s["fine"] += float(b.press.get("fine", 0.0))
			var opts2 := Press.talk_options(w, b)
			if not opts2.is_empty():
				for o1: Dictionary in opts2:
					var qt2 := String(o1["quote"])
					quotes[qt2] = true
					if qt2.contains("%") or qt2.contains("{") or qt2.contains("|"):
						bad.append(qt2)
				var o: Dictionary = opts2[n % opts2.size()]
				var r2 := Press.talk_pick(w, b, o)
				talks[String(o["key"])] = int(talks.get(String(o["key"]), 0)) + 1
				if String(r2["text"]) == "":
					print("entrevista sem manchete: %s" % String(o["key"]))
	print("semente %d, %d anos, resposta %s, %d lutas da casa (%d de cinturão)" % [seed_v, years, pick, n, titles])
	for k in st:
		var s: Dictionary = st[k]
		if int(s["n"]) == 0:
			continue
		print("  %-9s lutas %3d  vitórias %3d (%2d%%)  sem decisão %3d  promessa cumprida %3d  confusões %2d  multas %s" % [k, int(s["n"]), int(s["w"]), int(100.0 * s["w"] / s["n"]), int(s["fin"]), int(s["kept"]), int(s["brawl"]), Fmt.money(float(s["fine"]))])
	print("  entrevistas: ", talks)
	var riv := 0
	for f: Fighter in w.user_fighters():
		riv += Rivalry.of(w, f, Rivalry.NAMED).size()
	print("  rivalidades com nome na equipe agora: %d" % riv)
	print("  respostas e entrevistas: %d frases diferentes; com marca sobrando: %s" % [quotes.size(), str(bad)])
	print("  falas do adversário (%d diferentes):" % lines.size())
	for l: String in lines:
		print("    %3d  %s" % [int(lines[l]), l])
	var js := JSON.stringify(w.to_dict())
	var w2 := GameWorld.from_dict(JSON.parse_string(js))
	var with_press := 0
	for b: Bout in w2.bouts.values():
		if not b.press.is_empty():
			with_press += 1
	print("save recarregado: %d lutas com coletiva guardada" % with_press)
	quit()
