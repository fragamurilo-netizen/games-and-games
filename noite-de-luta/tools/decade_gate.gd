extends "res://tools/season_probe.gd"
## Portão de dez anos: joga N anos sozinha (o jogador ativo da sonda da temporada) e confere, ano a
## ano, se o mundo continua de pé: população, mercado de livres, fama, nível dos campeões, como as
## lutas terminam, o tempo da semana, o tamanho do save e o caixa. Sai com código 1 quando alguma
## régua passa do limite (ver `_check`), para reprovar a versão antes de sair.
## godot --headless --path . --script res://tools/decade_gate.gd -- [--years=10] [--role=presidente] [--seed=2027] [--csv=ARQ]

## Limites do portão. Cada um mede o último ano contra o primeiro (ou contra uma faixa fixa).
const ACTIVE_DRIFT := 0.20 # população ativa: até 20% para cima ou para baixo
const FREE_GROWTH := 1.5 # profissionais sem equipe: até 1,5 vez o ano 2
const POP_GROWTH := 1.25 # fama média dos profissionais: até 1,25 vez o ano 2
const STARS_MAX := 2.0 # estrelas (fama 80+): até o dobro do ano 2, mais 5
const CHAMP_DRIFT := 5.0 # nível médio dos campeões: até 5 pontos do ano 1
const TOP5_DRIFT := 3.0 # nível médio do top 5 das categorias: até 3 pontos do ano 1
const KO_BAND := [22.0, 40.0] # nocaute e TKO, % das lutas do ano
const SUB_BAND := [9.0, 24.0] # finalização
const DEC_BAND := [42.0, 64.0] # decisão
const WEEK_GROWTH := 1.6 # tempo médio da semana: até 1,6 vez o do ano 1
const SAVE_PER_YEAR := 900 # KB de JSON a mais por ano, em média


func _initialize() -> void:
	var years := 10
	var role := "empresario"
	var seed_v := 2027
	var csv := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--years="):
			years = int(a.substr(8))
		elif a.begins_with("--role="):
			role = a.substr(7)
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--csv="):
			csv = a.substr(6)
	var w: GameWorld
	if role == "presidente":
		w = Org.new_career("Liga Teste", "LT", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], seed_v)
	else:
		w = Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, seed_v)
	print("portão de %d anos · papel %s · semente %d" % [years, role, seed_v])
	var rows: Array = []
	var seen := {}
	for b: Bout in w.bouts.values():
		if b.status == "feita":
			seen[b.id] = true
	var ms_year := 0
	var weeks_year := 0
	var methods := {}
	for i in years * 52:
		if role == "presidente":
			_president_turn(w)
		else:
			_manager_turn(w, false)
		var t := Time.get_ticks_usec()
		Career.advance_week(w, true)
		ms_year += Time.get_ticks_usec() - t
		weeks_year += 1
		for b: Bout in w.bouts.values():
			if b.status != "feita" or seen.has(b.id):
				continue
			seen[b.id] = true
			var m := String(b.result.get("method", ""))
			var k := "ko" if m in ["KO", "TKO"] else ("sub" if m == "FIN" else ("dec" if m.begins_with("DEC") else "outro"))
			methods[k] = int(methods.get(k, 0)) + 1
		if (i + 1) % 52 == 0:
			var row := _sample(w, role, float(ms_year) / 1000.0 / maxf(1.0, weeks_year), methods)
			row["ano"] = rows.size() + 1
			rows.append(row)
			_print_row(row, rows.size() == 1, role)
			ms_year = 0
			weeks_year = 0
			methods = {}
	var fails := _check(rows, role)
	if csv != "":
		_write_csv(csv, rows)
	print("")
	if fails.is_empty():
		print("PORTÃO: passou (%d anos, %s)" % [years, role])
	else:
		print("PORTÃO: reprovou (%d anos, %s)" % [years, role])
		for f: String in fails:
			print("  - " + f)
	quit(0 if fails.is_empty() else 1)


## Uma linha do ano: o que o portão mede.
func _sample(w: GameWorld, role: String, week_ms: float, methods: Dictionary) -> Dictionary:
	var active := 0
	var pros := 0
	var amateurs := 0
	var free := 0
	var retired := 0
	var pops: Array = []
	var lv_sum := 0.0
	for f: Fighter in w.fighters.values():
		if f.retired:
			retired += 1
			continue
		active += 1
		if not f.is_pro():
			amateurs += 1
			continue
		pros += 1
		if f.team_id < 0:
			free += 1
		pops.append(f.popularity)
		lv_sum += f.level()
	pops.sort()
	var pop_avg := 0.0
	var stars := 0
	for p: float in pops:
		pop_avg += p
		if p >= 80.0:
			stars += 1
	pop_avg /= maxf(1.0, pops.size())
	var champ_lv := 0.0
	var champ_age := 0.0
	var champs := 0
	for div: String in w.champions:
		var c := w.fighter(int(w.champions[div]))
		if c == null:
			continue
		champ_lv += c.level()
		champ_age += c.age(w.year(), w.month())
		champs += 1
	var top5 := 0.0
	var tops := 0
	for div: String in w.rankings:
		for id: int in (w.rankings[div] as Array).slice(0, 5):
			var f := w.fighter(id)
			if f != null:
				top5 += f.level()
				tops += 1
	var n := 0
	for k: String in methods:
		n += int(methods[k])
	var t := w.user_team()
	var js := JSON.stringify(w.to_dict())
	return {
		"semana_ms": week_ms,
		"ativos": active, "pros": pros, "amadores": amateurs, "livres": free, "aposentados": retired,
		"fama_media": pop_avg, "fama_p90": float(pops[int(pops.size() * 0.9)]) if not pops.is_empty() else 0.0, "estrelas": stars,
		"nivel_pros": lv_sum / maxf(1.0, pros), "nivel_top5": top5 / maxf(1.0, tops),
		"nivel_campeoes": champ_lv / maxf(1.0, champs), "idade_campeoes": champ_age / maxf(1.0, champs),
		"lutas": n, "ko": 100.0 * int(methods.get("ko", 0)) / maxf(1.0, n), "fin": 100.0 * int(methods.get("sub", 0)) / maxf(1.0, n),
		"dec": 100.0 * int(methods.get("dec", 0)) / maxf(1.0, n),
		"save_kb": js.length() / 1024, "noticias": w.news.size(), "lutas_guardadas": w.bouts.size(),
		"caixa": t.balance if t != null else 0.0, "reputacao": t.reputation if t != null else 0.0,
		"rival_estado": ("viva" if Rival.alive(w) else ("fechou" if not w.rival.is_empty() else "-")), "rival_prestigio": Rival.pres(w),
		"rival_caixa": float(w.rival.get("cash", 0.0)), "rival_elenco": Rival.roster(w).size(),
		"rival_levou": int(w.rival.get("taken", 0)), "rival_segurou": int(w.rival.get("kept", 0)),
		"reality_temporadas": (w.reality.get("past", []) as Array).size(),
		"reality_na_liga": (w.reality.get("past", []) as Array).filter(func(p: Dictionary) -> bool: return Org.eligible(w, w.fighter(int(p["win"])))).size(),
	}


func _print_row(r: Dictionary, header: bool, role: String = "") -> void:
	if header:
		print("ano | semana | ativos  pros livres apos | fama méd p90 estrelas | nível pros top5 campeões (idade) | lutas  KO%  FIN% DEC% | save KB | caixa  rep")
	print("%3d | %4.0f ms | %5d %5d %5d %5d | %5.1f %5.1f %4d | %5.1f %5.1f %5.1f (%4.1f) | %5d %4.0f %4.0f %4.0f | %6d | %s %4.0f" % [
		int(r["ano"]), float(r["semana_ms"]), int(r["ativos"]), int(r["pros"]), int(r["livres"]), int(r["aposentados"]),
		float(r["fama_media"]), float(r["fama_p90"]), int(r["estrelas"]),
		float(r["nivel_pros"]), float(r["nivel_top5"]), float(r["nivel_campeoes"]), float(r["idade_campeoes"]),
		int(r["lutas"]), float(r["ko"]), float(r["fin"]), float(r["dec"]), int(r["save_kb"]),
		Fmt.money(float(r["caixa"])), float(r["reputacao"])] + (" | rival %s %.0f %s %d lut. levou %d segurou %d" % [String(r["rival_estado"]), float(r["rival_prestigio"]), Fmt.money(float(r["rival_caixa"])),
			int(r["rival_elenco"]), int(r["rival_levou"]), int(r["rival_segurou"])] + " | reality %d temp., %d campeões na liga" % [int(r["reality_temporadas"]), int(r["reality_na_liga"])] if role == "presidente" else ""))


## As réguas do portão. Devolve a lista do que passou do limite (vazia = passou).
func _check(rows: Array, role: String) -> Array:
	var out: Array = []
	if rows.size() < 3:
		return ["poucos anos para o portão (mínimo 3)"]
	var first: Dictionary = rows[0]
	var second: Dictionary = rows[1]
	var last: Dictionary = rows.back()
	for r: Dictionary in rows:
		var drift := absf(float(r["ativos"]) - float(first["ativos"])) / float(first["ativos"])
		if drift > ACTIVE_DRIFT:
			out.append("ano %d: %d lutadores ativos, %.0f%% longe do ano 1 (%d)" % [int(r["ano"]), int(r["ativos"]), drift * 100.0, int(first["ativos"])])
			break
	if float(last["livres"]) > float(second["livres"]) * FREE_GROWTH:
		out.append("profissionais sem equipe: %d no último ano, eram %d no ano 2 (limite %.1f vez)" % [int(last["livres"]), int(second["livres"]), FREE_GROWTH])
	if float(last["fama_media"]) > float(second["fama_media"]) * POP_GROWTH:
		out.append("fama média dos profissionais: %.1f no último ano, era %.1f no ano 2" % [float(last["fama_media"]), float(second["fama_media"])])
	if float(last["estrelas"]) > float(second["estrelas"]) * STARS_MAX + 5.0:
		out.append("estrelas (fama 80+): %d no último ano, eram %d no ano 2" % [int(last["estrelas"]), int(second["estrelas"])])
	if absf(float(last["nivel_campeoes"]) - float(first["nivel_campeoes"])) > CHAMP_DRIFT:
		out.append("nível médio dos campeões: %.1f no último ano, era %.1f no ano 1" % [float(last["nivel_campeoes"]), float(first["nivel_campeoes"])])
	if absf(float(last["nivel_top5"]) - float(first["nivel_top5"])) > TOP5_DRIFT:
		out.append("nível médio do top 5: %.1f no último ano, era %.1f no ano 1" % [float(last["nivel_top5"]), float(first["nivel_top5"])])
	for r: Dictionary in rows:
		for band: Array in [["ko", KO_BAND, "nocaute"], ["fin", SUB_BAND, "finalização"], ["dec", DEC_BAND, "decisão"]]:
			var v := float(r[band[0]])
			var lim: Array = band[1]
			if v < float(lim[0]) or v > float(lim[1]):
				out.append("ano %d: %s em %.0f%% das lutas (faixa %d a %d%%)" % [int(r["ano"]), band[2], v, int(lim[0]), int(lim[1])])
	if float(last["semana_ms"]) > float(first["semana_ms"]) * WEEK_GROWTH:
		out.append("semana média: %.0f ms no último ano, %.0f ms no ano 1" % [float(last["semana_ms"]), float(first["semana_ms"])])
	var growth := float(int(last["save_kb"]) - int(first["save_kb"])) / maxf(1.0, rows.size() - 1)
	if growth > SAVE_PER_YEAR:
		out.append("save cresce %.0f KB por ano (limite %d)" % [growth, SAVE_PER_YEAR])
	if float(last["caixa"]) < 0.0:
		out.append("caixa negativo no fim (%s)" % Fmt.money(float(last["caixa"])))
	return out


func _write_csv(path: String, rows: Array) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	var keys: Array = (rows[0] as Dictionary).keys()
	f.store_line(",".join(PackedStringArray(keys.map(func(k) -> String: return str(k)))))
	for r: Dictionary in rows:
		f.store_line(",".join(PackedStringArray(keys.map(func(k) -> String: return str(r[k])))))
