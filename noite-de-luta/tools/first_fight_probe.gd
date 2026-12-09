extends SceneTree
## Sonda do começo de carreira: em quantas semanas a primeira luta de quem acabou de assinar
## aparece, é marcada e acontece. Contrata três atletas na semana 0 (e um quarto na semana 6),
## aceita toda proposta e anda as semanas. Várias sementes; imprime a média e o pior caso.
## godot --headless --path . --script res://tools/first_fight_probe.gd -- [--seeds=8] [--weeks=20]


func _initialize() -> void:
	var seeds := 8
	var weeks := 20
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			seeds = int(a.substr(8))
		elif a.begins_with("--weeks="):
			weeks = int(a.substr(8))
	var offer_w: Array = []
	var booked_w: Array = []
	var fight_w: Array = []
	var never := 0
	var total_f := 0
	var n_signed := 0
	for s in seeds:
		var w := Career.new_career("Equipe Sonda", "SND", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 300000.0, 7100 + s * 13)
		var signed := {} # id -> [semana em que assinou, 1ª proposta, semana da luta marcada, semana em que lutou]
		_hire(w, signed, 3)
		for i in weeks:
			if w.week == 6:
				_hire(w, signed, 1)
			for o: Dictionary in w.offers.duplicate():
				var fid := int(o["fighter"])
				if signed.has(fid) and int(signed[fid][1]) < 0:
					signed[fid][1] = w.week
				if w.offers.has(o) and Matchmaker.accept_offer(w, o) == "" and signed.has(fid) and int(signed[fid][2]) < 0:
					signed[fid][2] = int(o["week"])
			for d: Dictionary in w.decisions.duplicate():
				Decisions.resolve(w, int(d["id"]), -1)
			Career.advance_week(w, true)
			for fid: int in signed:
				var f := w.fighter(fid)
				if f != null and int(signed[fid][3]) < 0 and not f.history.is_empty() and int(f.history.back()["week"]) >= int(signed[fid][0]):
					signed[fid][3] = int(f.history.back()["week"])
		n_signed += signed.size()
		for fid: int in signed:
			var e: Array = signed[fid]
			var f := w.fighter(fid)
			var n_f := 0
			if f != null:
				for h: Dictionary in f.history:
					if int(h["week"]) >= int(e[0]):
						n_f += 1
			total_f += n_f
			print("semente %d  %-24s pro=%s  assinou %d  1ª proposta %d  marcada p/ %d  lutou %d  lutas no período %d" % [s, f.short_name() if f else "?", str(f.is_pro()) if f else "?", e[0], e[1], e[2], e[3], n_f])
			if int(e[1]) >= 0:
				offer_w.append(int(e[1]) - int(e[0]))
			if int(e[2]) >= 0:
				booked_w.append(int(e[2]) - int(e[0]))
			if int(e[3]) >= 0:
				fight_w.append(int(e[3]) - int(e[0]))
			else:
				never += 1
	print("semanas até a 1ª proposta: média %.1f, pior %d" % [_avg(offer_w), _max(offer_w)])
	print("semanas até a luta marcada: média %.1f, pior %d" % [_avg(booked_w), _max(booked_w)])
	print("semanas até lutar: média %.1f, pior %d; sem lutar em %d semanas: %d" % [_avg(fight_w), _max(fight_w), weeks, never])
	print("lutas por atleta contratado no período: %.1f" % (float(total_f) / maxf(1.0, n_signed)))
	quit()


func _hire(w: GameWorld, signed: Dictionary, n: int) -> void:
	var free: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.bout_id < 0 and f.injury.is_empty())
	free.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	var hired := 0
	for f: Fighter in free:
		if hired >= n:
			break
		if Signing.block_reason(w, f) != "":
			continue
		var r := Signing.offer(w, f, 0.15, 6, 5000.0)
		if bool(r["ok"]):
			hired += 1
			signed[f.id] = [w.week, -1, -1, -1]
			# Proposta que já chega na assinatura conta como da semana da assinatura.
			for o: Dictionary in w.offers:
				if int(o["fighter"]) == f.id:
					signed[f.id][1] = w.week


func _avg(a: Array) -> float:
	if a.is_empty():
		return -1.0
	var t := 0.0
	for x in a:
		t += float(x)
	return t / a.size()


func _max(a: Array) -> int:
	var m := -1
	for x in a:
		m = maxi(m, int(x))
	return m
