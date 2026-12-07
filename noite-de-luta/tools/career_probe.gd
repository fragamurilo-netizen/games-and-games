extends SceneTree
## Sonda da carreira (1.22): anda N semanas com uma academia que aceita as propostas e responde
## às decisões (pela padrão ou sorteando), e mede o que as regras novas fazem no mundo:
## intervalo entre lutas, lesões e tratamentos, sequelas, protocolo de concussão, cinturões
## (o campeão só luta valendo o cinturão), antidoping, peso, comissão técnica, contratos com
## as organizações e o caminho até o UFC.
## godot --headless --path . --script res://tools/career_probe.gd -- --weeks=104 [--seed=2027] [--pick=padrao|sorteio]

var w: GameWorld
var pick := "padrao"
var stats := {}


func _bump(k: String, n: float = 1.0) -> void:
	stats[k] = float(stats.get(k, 0.0)) + n


func _initialize() -> void:
	var weeks := 104
	var seed_v := 2027
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weeks="):
			weeks = int(a.substr(8))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--pick="):
			pick = a.substr(7)
	var t0 := Time.get_ticks_msec()
	w = Career.new_career("Equipe Sonda", "SND", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 500000.0, seed_v)
	# Contrata seis atletas (amadores e profissionais de nível médio) para ver as decisões.
	var free: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired)
	free.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	var hired := 0
	for f: Fighter in free:
		if hired >= 6:
			break
		var r := Signing.offer(w, f, 0.15, 6, 20000.0)
		if bool(r["ok"]):
			hired += 1
	print("contratados: %d" % hired)
	var dec_seen := {}
	for i in weeks:
		for o: Dictionary in w.offers.duplicate():
			if w.offers.has(o):
				Matchmaker.accept_offer(w, o)
		for d: Dictionary in w.decisions.duplicate():
			var k := String(d["k"])
			_bump("decisao:" + k)
			var n := (d["o"] as Array).size()
			var c := -1 if pick == "padrao" else int(abs(hash([d["id"], "sonda"]))) % n
			Decisions.resolve(w, int(d["id"]), c)
		Career.advance_week(w, true)
	print("%d semanas em %d ms" % [weeks, Time.get_ticks_msec() - t0])
	_report()
	quit()


func _report() -> void:
	# Intervalo entre lutas (semanas) de quem lutou pelo menos duas vezes no jogo.
	var gaps: Array = []
	var champ_nontitle := 0
	var champ_fights := 0
	for f: Fighter in w.fighters.values():
		var weeks_f: Array = []
		for h: Dictionary in f.history:
			weeks_f.append(int(h["week"]))
		for j in range(1, weeks_f.size()):
			gaps.append(int(weeks_f[j]) - int(weeks_f[j - 1]))
	gaps.sort()
	if not gaps.is_empty():
		print("intervalo entre lutas: mediana %d sem., p10 %d, p90 %d (%d intervalos)" % [gaps[gaps.size() / 2], gaps[gaps.size() / 10], gaps[gaps.size() * 9 / 10], gaps.size()])
	# Lesões, tratamentos e sequelas.
	var inj := {}
	var treat := {}
	var seqs := 0
	var kos := 0
	for f: Fighter in w.fighters.values():
		for e: Array in f.inj_log:
			inj[String(e[1])] = int(inj.get(String(e[1]), 0)) + 1
			if e.size() > 3:
				treat[String(e[3])] = int(treat.get(String(e[3]), 0)) + 1
		seqs += f.sequelae.size()
		kos += f.ko_log.size()
	print("lesões: ", inj)
	print("tratamentos: ", treat)
	print("sequelas: %d · nocautes sofridos na janela: %d" % [seqs, kos])
	# Cinturão: lutas do campeão que não valiam o cinturão (não deveria haver).
	for b: Bout in w.bouts.values():
		if b.status != "feita":
			continue
		for fid: int in [b.a, b.b]:
			var f := w.fighter(fid)
			if f == null:
				continue
			# Era campeão na semana da luta? (histórico de cinturões)
			var champ_then := _champ_at(b.division, b.week)
			if champ_then == fid:
				champ_fights += 1
				if not b.title:
					champ_nontitle += 1
	print("lutas de campeão: %d, sem valer cinturão: %d" % [champ_fights, champ_nontitle])
	var title_fights := 0
	for b: Bout in w.bouts.values():
		if b.status == "feita" and (b.title or b.interim):
			title_fights += 1
	print("disputas de cinturão feitas (no save): %d" % title_fights)
	for k: String in stats:
		print("  %s: %d" % [k, int(stats[k])])
	# Antidoping e reputação.
	var dope := {}
	var nc := 0
	var susp := 0
	for f: Fighter in w.fighters.values():
		if int(f.dope.get("cases", 0)) > 0:
			var k := String(f.dope.get("sub", "?"))
			dope[k] = int(dope.get(k, 0)) + 1
			if int(f.dope.get("left", 0)) > 0:
				susp += 1
	for b: Bout in w.bouts.values():
		if bool(b.result.get("overturned", false)):
			nc += 1
	print("antidoping: ", dope, " · suspensos agora: %d · vitórias anuladas: %d" % [susp, nc])
	var imgs := {}
	for f: Fighter in w.fighters.values():
		if f.retired or f.respect < 0.0:
			continue
		var lb := Repute.image_label(f)
		imgs[lb] = int(imgs.get(lb, 0)) + 1
	print("imagem: ", imgs)
	var arch := 0
	for f: Fighter in w.fighters.values():
		arch += f.rivals_past.size()
	print("rivalidades vivas: %d · arquivadas (nas fichas): %d" % [w.rivalries.size(), arch])
	for a: Dictionary in w.awards:
		print("prêmios %d: %d" % [int(a["year"]), (a["items"] as Array).size()])
		for it: Dictionary in a["items"]:
			print("   %s: %s · %s" % [String(it["title"]), String(it.get("name", "")), String(it.get("text", ""))])
	var t := w.user_team()
	print("clima da comissão: %.0f (%s) · staff: %s" % [t.climate, Crew.climate_label(t.climate), ", ".join(t.staff.map(func(x: Dictionary) -> String: return "%s/%s" % [String(x["role"]), Crew.pers_of(x)]))])
	# Organizações: elenco do UFC, contratos, Contender Series, cinturões continentais.
	var hows := {}
	var ex := 0
	var roster_n := 0
	for f: Fighter in w.fighters.values():
		if Promotions.on_roster(w, f):
			roster_n += 1
			var hw := String(f.promo.get("how", "?"))
			hows[hw] = int(hows.get(hw, 0)) + 1
		elif f.promo.has("ex"):
			ex += 1
	print("elenco do %s: %d · como chegaram: %s · dispensados/saíram: %d" % [Promotions.top_name(), roster_n, hows, ex])
	var dw := 0
	var dwb := 0
	var sn := 0
	var cb := 0
	var mismatch := 0
	for ev: FightEvent in w.events.values():
		if ev.kind == "dwcs":
			dw += 1
			dwb += ev.bouts.size()
	for b: Bout in w.bouts.values():
		if b.short_notice >= 0:
			sn += 1
		if b.belt != "":
			cb += 1
		var ev2 := w.event(b.event_id)
		if ev2 != null and ev2.tier == 2 and b.status == "feita":
			for fid: int in [b.a, b.b]:
				var ff := w.fighter(fid)
				if ff != null and not Promotions.on_roster(w, ff) and not ff.retired and b.short_notice != fid:
					mismatch += 1
	print("Contender Series: %d noites, %d lutas · substitutos: %d · disputas de cinturão continental: %d · cinturões continentais com dono: %d · lutas do UFC com gente de fora do elenco (feitas): %d" % [dw, dwb, sn, cb, w.cont_belts.size(), mismatch])
	var evn: Array = []
	for ev3: FightEvent in w.events.values():
		if ev3.tier == 2 and ev3.week >= w.week:
			evn.append(ev3.name)
	print("próximas noites do topo: ", evn.slice(0, 4))
	var bad := 0
	var bad_user := 0
	for b2: Bout in w.bouts.values():
		var ev4 := w.event(b2.event_id)
		if b2.status != "marcada" or ev4 == null or ev4.tier != 2:
			continue
		for fid2: int in [b2.a, b2.b]:
			var f4 := w.fighter(fid2)
			if f4 != null and not Promotions.on_roster(w, f4) and b2.short_notice != fid2:
				bad += 1
				if w.is_user_fighter(f4):
					bad_user += 1
	print("lutas marcadas no topo com gente de fora do elenco: %d (do jogador: %d)" % [bad, bad_user])
	print("decisões abertas: %d" % w.decisions.size())
	for f: Fighter in w.user_fighters():
		print("  * %s %s nível %d %s · livre a partir da semana %d (agora %d)" % [f.display_name(), f.record_text(), f.level(), w.rank_text(f), Matchmaker.free_from(w, f), w.week])


## Campeão da categoria numa semana, pela história dos cinturões.
func _champ_at(div: String, week: int) -> int:
	var hist: Array = w.title_history.get(div, [])
	var cur := -1
	for e: Dictionary in hist:
		if int(e.get("week", 0)) < week:
			cur = int(e.get("id", -1))
	return cur
