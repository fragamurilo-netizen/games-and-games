extends SceneTree
## O Contender Series do jogo contra o de verdade: quantas noites e lutas, quem é chamado, como as lutas acabam, quem leva o
## contrato e quando estreia. A régua são as 149 lutas das temporadas 8, 9 e 10 (docs/COMPORTAMENTO_REAL.md).
##
##   godot --headless --path . --script res://tools/contender_probe.gd -- [--anos=1] [--semente=7] [--papel=presidente] [--mundo=arq] [--check]
##
## `--mundo` guarda o mundo pronto em maio e aproveita na próxima vez: a temporada sozinha leva um minuto.

const START := 18
## Medida real, e quanto o jogo pode se afastar dela numa temporada de cinquenta lutas.
const REAL := {"lutas": [50.0, 2.0], "contratos": [44.7, 7.0], "nocaute": [0.53, 0.13], "finalizacao": [0.15, 0.10], "decisao": [0.32, 0.13],
	"round1": [0.64, 0.16], "definiu_assina": [0.98, 0.06], "decisao_assina": [0.60, 0.22], "perdedor_assina": [0.125, 0.14],
	"idade": [26.5, 2.5], "invictos": [0.50, 0.20], "volta": [0.15, 0.13], "substituto": [0.10, 0.09]}


func _initialize() -> void:
	var years := 1
	var seed_v := 7
	var role := "empresario"
	var path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--anos="):
			years = int(a.substr(7))
		elif a.begins_with("--semente="):
			seed_v = int(a.substr(10))
		elif a.begins_with("--papel="):
			role = a.substr(8)
		elif a.begins_with("--mundo="):
			path = a.substr(8)
	var w := _world(path, seed_v, role)
	var t0 := Time.get_ticks_msec()
	var rows: Array = []
	var signed := {}
	var last := int(GameWorld.date_of(w.week).year) + years - 1
	while true:
		var d := GameWorld.date_of(w.week, 1)
		if int(d.year) > last or (int(d.year) == last and int(d.month) >= 11):
			break
		var live: Array = []
		for ev: FightEvent in Calendar.events_in_week(w, w.week):
			if ev.kind != "dwcs":
				continue
			for bid: int in ev.bouts:
				var b := w.bout(bid)
				if b != null and b.status == "marcada":
					live.append({"b": b, "ev": ev, "w": w.week, "ano": int(d.year), "nome": ev.name, "div": b.division, "sub": b.short_notice,
						"a": _card(w, w.fighter(b.a)), "z": _card(w, w.fighter(b.b))})
		Career.advance_week(w, true)
		for it: Dictionary in live:
			var b: Bout = it.b
			it.erase("b")
			it.erase("ev")
			it.ok = b.status == "feita"
			it.win = int(b.result.get("winner_id", -1))
			it.m = String(b.result.get("method", ""))
			it.det = String(b.result.get("detail", ""))
			it.r = int(b.result.get("round", 0))
			it.falhou = (b.weigh.get("missed", []) as Array).duplicate()
			it.assina = []
			for c: Dictionary in [it.a, it.z]:
				var f := w.fighter(int(c.id))
				if Promotions.on_roster(w, f) and String(f.promo.get("how", "")) == "dwcs" and int(f.promo.get("s", -1)) >= int(it.w):
					(it.assina as Array).append(int(c.id))
					signed[int(c.id)] = int(it.w)
			it.nota = (b.result.get("contrato", {}) as Dictionary).duplicate(true)
			rows.append(it)
	print("%d lutas em %.0f s" % [rows.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	var bad := _report(w, rows, signed)
	quit(1 if bad > 0 and "--check" in OS.get_cmdline_user_args() else 0)


func _world(path: String, seed_v: int, role: String) -> GameWorld:
	if path != "" and FileAccess.file_exists(path):
		var saved := GameWorld.from_dict(JSON.parse_string(FileAccess.get_file_as_string(path)))
		# Sem isto as casas de verdade não montam card nenhum e a metade de baixo do mundo para de lutar.
		RealWorld.sync(saved)
		return saved
	RealWorld.pending = true
	var w: GameWorld
	if role == "presidente":
		w = Org.new_career("UFC", "UFC", "USA", Color.RED, Color.WHITE, Org.UFC_FUNDS[1], seed_v, "Las Vegas", "UFC APEX", true)
	else:
		w = Career.new_career("T", "T", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, seed_v)
	Rankings.rebuild(w)
	while w.week < START:
		Career.advance_week(w, true)
	if path != "":
		var out := FileAccess.open(path, FileAccess.WRITE)
		out.store_string(JSON.stringify(w.to_dict()))
		out.close()
	return w


func _card(w: GameWorld, f: Fighter) -> Dictionary:
	return {"id": f.id, "nome": f.display_name(), "idade": w.age_of(f), "v": int(f.record.w), "d": int(f.record.l), "seq": f.streak, "nivel": f.level(),
		"pais": f.nation, "cinta": Promotions._holds_cont_belt(w, f), "antes": not (f.vida.get("dwcs", {}) as Dictionary).is_empty(), "casa": RealOrgs.roster_code(w, f)}


func _report(w: GameWorld, rows: Array, signed: Dictionary) -> int:
	var nights := {}
	var divs := {}
	var n := 0
	var tally := {"ko": 0, "sub": 0, "dec": 0, "r1": 0, "fin_ok": 0, "dec_ok": 0, "lose_ok": 0, "fav": 0}
	var ages: Array = []
	var fresh := 0
	var back := 0
	var wins: Array = []
	var belts := 0
	var short := 0
	var missed := 0
	for it: Dictionary in rows:
		if not it.ok or int(it.win) < 0:
			print("  sem vencedor: %s %s x %s %s" % [it.nome, it.a.nome, it.z.nome, it.m])
			continue
		n += 1
		nights[it.nome] = nights.get(it.nome, [0, 0])
		nights[it.nome][0] += 1
		nights[it.nome][1] += (it.assina as Array).size()
		divs[it.div] = int(divs.get(it.div, 0)) + 1
		var fin: bool = it.m in ["KO", "TKO", "FIN"]
		tally["sub" if it.m == "FIN" else ("ko" if fin else "dec")] += 1
		var win_ok: bool = int(it.win) in (it.assina as Array)
		if fin:
			tally.r1 += int(it.r == 1)
			tally.fin_ok += int(win_ok)
		else:
			tally.dec_ok += int(win_ok)
			tally.lose_ok += int((it.assina as Array).size() - int(win_ok) > 0)
		short += int(int(it.sub) >= 0)
		missed += (it.falhou as Array).size()
		for c: Dictionary in [it.a, it.z]:
			ages.append(int(c.idade))
			fresh += int(int(c.d) == 0)
			back += int(bool(c.antes))
			belts += int(bool(c.cinta))
			wins.append(int(c.v))
		tally.fav += int((int(it.a.nivel) >= int(it.z.nivel)) == (int(it.win) == int(it.a.id)))
		if "--lista" in OS.get_cmdline_user_args():
			print("  %s · %s · %s %d-%d %da n%d x %s %d-%d %da n%d · %s R%d · %s%s" % [it.nome, it.div, it.a.nome, it.a.v, it.a.d, it.a.idade, it.a.nivel, it.z.nome, it.z.v, it.z.d, it.z.idade, it.z.nivel,
				it.m, it.r, "venceu A" if int(it.win) == int(it.a.id) else "venceu Z", " · assina " + str((it.assina as Array).map(func(x: int) -> String: return "A" if x == int(it.a.id) else "Z"))])
	if n == 0:
		print("nenhuma luta")
		return 1
	ages.sort()
	wins.sort()
	var years := {}
	for it: Dictionary in rows:
		years[it.ano] = true
	var fins: int = tally.ko + tally.sub
	var got := {"lutas": n / float(years.size()), "contratos": signed.size() / float(years.size()), "nocaute": tally.ko / float(n), "finalizacao": tally.sub / float(n), "decisao": tally.dec / float(n),
		"round1": tally.r1 / float(maxi(1, fins)), "definiu_assina": tally.fin_ok / float(maxi(1, fins)), "decisao_assina": tally.dec_ok / float(maxi(1, tally.dec)),
		"perdedor_assina": tally.lose_ok / float(maxi(1, tally.dec)), "idade": float(ages[ages.size() / 2]), "invictos": fresh / float(ages.size()),
		"volta": back / float(ages.size()), "substituto": short / float(n)}
	var bad := 0
	for k: String in REAL:
		var off := absf(float(got[k]) - float(REAL[k][0]))
		var out := off > float(REAL[k][1]) and not (k == "volta" and years.size() == 1)
		bad += int(out)
		print("  %-16s %7.2f   real %6.2f ± %.2f%s" % [k, got[k], REAL[k][0], REAL[k][1], "   FORA" if out else ""])
	var per := {}
	for k: String in nights:
		per[nights[k][1]] = int(per.get(nights[k][1], 0)) + 1
	print("  contratos por noite %s (real 2:1 3:1 4:15 5:9 6:4 em 30)" % str(per))
	print("  idade %d a %d · vitórias na metade %d, de %d a %d · cinturão regional %d%% · balança %d · o de nível maior vence %d%%" % [ages[0], ages[-1], wins[wins.size() / 2], wins[0], wins[-1], 100 * belts / ages.size(), missed, 100 * tally.fav / n])
	print("  pesos %s" % str(divs))
	var waits: Array = []
	var won := 0
	var easier := 0
	for id: int in signed:
		var f := w.fighter(id)
		if f == null:
			continue
		for h: Dictionary in f.history:
			if int(h.get("week", -1)) > int(signed[id]) and int(h.get("tier", 0)) == 2:
				var o := w.fighter(int(h.get("opp", -1)))
				waits.append(7 * (int(h.week) - int(signed[id])))
				won += int(h.get("res") == "V")
				easier += int(o != null and o.level() <= f.level())
				break
	waits.sort()
	if waits.size() >= 4:
		print("  estreia: %d de %d, mediana %d dias (real 172 a 190), quartos %d e %d (real 130 a 193); venceu %d%% (real 69%%), contra alguém de nível menor em %d%%" % [waits.size(), signed.size(), waits[waits.size() / 2], waits[waits.size() / 4], waits[waits.size() * 3 / 4], 100 * won / waits.size(), 100 * easier / waits.size()])
	return bad
