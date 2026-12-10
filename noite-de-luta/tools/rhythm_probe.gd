extends "res://tools/season_probe.gd"
## Ritmo do empresário ativo (as regras do season_probe): pendências novas por semana, lutas da
## casa, propostas e em quantas semanas o Adiantar pararia, com o motivo de cada parada (a mesma
## regra de DashKit.needs_player, copiada aqui porque o DashKit usa a interface).
## godot --headless --path . --script res://tools/rhythm_probe.gd -- [--weeks=104]

func _initialize() -> void:
	var weeks := 104
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weeks="):
			weeks = int(a.substr(8))
	var w := Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), Career.START_FUNDS[1], 2027)
	var seen := {}
	var by_cat := {}
	var by_key := {}
	var new_per_week: Array = []
	var stops := 0
	var fight_weeks := 0
	var user_fights := 0
	var offers_seen := 0
	var quiet_streak := 0
	var max_quiet := 0
	var quiet_runs: Array = []
	for i in weeks:
		_manager_turn(w, false)
		Inbox.scan(w)
		var open_before: Array = []
		for m: Dictionary in Inbox.pending(w):
			open_before.append(String(m.get("key", "")))
		var cash_before := w.user_team().balance
		offers_seen += w.offers.size()
		var pb := Career.pending_user_bouts(w).size()
		if pb > 0 and fight_weeks == 0:
			print("primeira luta da casa na semana %d do jogo" % (i + 1))
		if pb > 0:
			fight_weeks += 1
			user_fights += pb
		Career.advance_week(w, true)
		Inbox.scan(w)
		var nnew := 0
		for m: Dictionary in Inbox.pending(w):
			var k := String(m.get("key", ""))
			if not seen.has(k):
				seen[k] = true
				nnew += 1
				var c := String(m.get("cat", m.get("c", "?")))
				by_cat[c] = int(by_cat.get(c, 0)) + 1
				var pre := k.split(":")[0]
				by_key[pre] = int(by_key.get(pre, 0)) + 1
		new_per_week.append(nnew)
		if _needs(w, open_before, cash_before):
			stops += 1
			if quiet_streak > 0:
				quiet_runs.append(quiet_streak)
			quiet_streak = 0
		else:
			quiet_streak += 1
			max_quiet = maxi(max_quiet, quiet_streak)
	var tot := 0
	for x in new_per_week:
		tot += x
	print("semanas %d · pendências novas %d (%.2f por semana) · Adiantar pararia em %d semanas (%.0f%%)" % [weeks, tot, tot / float(weeks), stops, stops * 100.0 / weeks])
	print("semanas com luta da casa %d · lutas da casa %d · propostas vistas (soma semanal) %d" % [fight_weeks, user_fights, offers_seen])
	print("maior sequência sem nada para decidir: %d semanas · trechos tranquilos: %s" % [max_quiet, str(quiet_runs.slice(0, 30))])
	print("paradas por motivo: %s" % str(why))
	print("pendências por categoria: %s" % str(by_cat))
	print("pendências por tipo: %s" % str(by_key))
	var mine := w.user_fighters()
	print("elenco final %d · caixa %s · rep %.0f" % [mine.size(), Fmt.money(w.user_team().balance), w.user_team().reputation])
	quit()


var why := {}


func _stop(k: String) -> bool:
	why[k] = int(why.get(k, 0)) + 1
	return true


func _needs(w: GameWorld, open_before: Array, cash_before: float) -> bool:
	if not Career.pending_user_bouts(w).is_empty():
		return _stop("luta")
	for o: Dictionary in w.offers:
		if int(o.get("expires", w.week + 99)) <= w.week:
			return _stop("proposta no prazo")
	for o: Dictionary in Business.offers(w):
		if int(o.get("expires", w.week + 99)) <= w.week:
			return _stop("patrocínio no prazo")
	if not Season.event(w).is_empty() or Season.gala_pending(w):
		return _stop("temporada")
	var t := w.user_team()
	if t != null and t.balance < 0.0 and cash_before >= 0.0:
		return _stop("caixa")
	for m: Dictionary in Inbox.pending(w):
		if not open_before.has(String(m.get("key", ""))) and Inbox.interrupts(m):
			return _stop("nova: " + String(m.get("key", "")).get_slice(":", 0))
	return false
