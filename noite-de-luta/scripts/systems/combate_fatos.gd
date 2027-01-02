extends Pauta
## Os fatos de uma matéria, cada um num pedaço pequeno de texto. As peças das três vozes
## (`data/world/vozes_combate.json`) pedem os pedaços pelo nome. Pedaço que não está aqui não aconteceu, e
## a frase que dependia dele não sai. As marcas (zebra, dividida, defesa...) valem "1" e não têm texto.
##
## `_f` guarda o gênero de cada pessoa da matéria, para "{v:o campeão|a campeã}".

static func _mark(d: Dictionary, key: String, on: bool) -> void:
	if on:
		d[key] = "1"


static func _put(d: Dictionary, key: String, text: String) -> void:
	if text != "":
		d[key] = text


static func pos(f: Fighter, r: int) -> String:
	return ("%dª" if f.is_female() else "%dº") % r


## Tudo o que se sabe de uma pessoa, com a letra dela no nome do pedaço (v, p, a, o, c).
static func person(w: GameWorld, f: Fighter, x: String, d: Dictionary, skip_bout: int = -1) -> void:
	(d["_f"] as Dictionary)[x] = f.is_female()
	d[x.to_upper()] = f.display_name()
	d[x] = f.short_name()
	d["cartel_" + x] = rec(f) if f.fights() > 0 else "cartel zerado"
	d["idade_" + x] = "%d anos" % w.age_of(f)
	d["lutas_" + x] = count(f.fights(), "luta", "lutas")
	var r := w.rank_of(f)
	_mark(d, "campeao_" + x, r == 0)
	if r > 0 and r <= 15:
		d["pos_" + x] = pos(f, r)
	if f.streak >= 3:
		d["serie_" + x] = count(f.streak, "vitória seguida", "vitórias seguidas")
	elif f.streak <= -2:
		d["ruim_" + x] = count(-f.streak, "derrota seguida", "derrotas seguidas")
	_mark(d, "invicto_" + x, f.fights() >= 5 and int(f.record.get("l", 0)) == 0)
	_mark(d, "novato_" + x, f.fights() == 0)
	_mark(d, "veterano_" + x, w.age_of(f) >= 36)
	_mark(d, "jovem_" + x, w.age_of(f) <= 23)
	var kos := Fase.ko_losses(f)
	if kos >= 2:
		d["kos_" + x] = count(kos, "nocaute sofrido", "nocautes sofridos", false)
	var wins := int(f.record.get("w", 0))
	if wins >= 3:
		d["vitorias_" + x] = count(wins, "vitória", "vitórias")
		var ko := int(f.record.get("ko_w", 0))
		var sub := int(f.record.get("sub_w", 0))
		if ko >= 3 and ko * 2 >= wins:
			d["nocautes_" + x] = count(ko, "nocaute", "nocautes", false)
		if sub >= 3 and sub * 2 >= wins:
			d["finalizacoes_" + x] = count(sub, "finalização", "finalizações")
		if (ko + sub) * 3 <= wins:
			d["cartoes_" + x] = count(wins - ko - sub, "vitória nos cartões", "vitórias nos cartões")
	var t := w.team(f.team_id)
	_put(d, "casa_" + x, t.name if t != null and w.role != "atleta" else "")
	_put(d, "tecnico_" + x, Vida.head_coach(w, t) if t != null else "")
	d["forte_" + x] = list(skills(f, 2, true))
	d["golpe_" + x] = String(skills(f, 1, true)[0])
	d["em_" + x] = inside(String(d["golpe_" + x]))
	d["fraco_" + x] = gap(f)
	d["tipo_" + x] = Materias.noun(f)
	_put(d, "ultima_" + x, last_fight(w, f, skip_bout))
	_put(d, "fase_" + x, Fase.why(w, f))
	if f.streak <= -2:
		_put(d, "sem_vencer_" + x, _dry(w, f))
	var idle := w.week - f.last_fight_week
	if f.last_fight_week > -900 and idle >= 30:
		d["parado_" + x] = count(maxi(2, roundi(idle / 4.35)), "mês", "meses", false)
	_mark(d, "ex_" + x, f.titles_won > 0 and r != 0)
	_mark(d, "minha_" + x, w.is_user_fighter(f))


## Há quanto tempo não vence ("há 14 meses"), se já venceu alguma vez.
static func _dry(w: GameWorld, f: Fighter) -> String:
	var src: Array = PastFights.of(w, f) + f.history
	for i in range(src.size() - 1, -1, -1):
		if String((src[i] as Dictionary).get("res", "")) == "V":
			return ago(w, int((src[i] as Dictionary).get("week", w.week)))
	return ""


static func _where(w: GameWorld, b: Bout, d: Dictionary) -> void:
	var ev := w.event(b.event_id)
	d["div"] = Matchmaker.division_name(b.division, true)
	if ev == null:
		return
	d["ev"] = at(ev.name)
	d["do_ev"] = String(d.ev).substr(1)
	d["evento"] = ev.name.get_slice(": ", 0)
	_put(d, "lugar", place(ev.city))
	_mark(d, "liga_nossa", w.is_president() and ev.tier == 2)
	_mark(d, "topo", ev.tier == 2)
	_mark(d, "tit", b.title)
	_mark(d, "interino", b.interim)
	_mark(d, "principal", b.main_event)


# --- A luta que passou ---------------------------------------------------------------------------

static func luta(w: GameWorld, b: Bout) -> Dictionary:
	var win := int(b.result.get("winner_id", -1))
	if win < 0:
		return empate(w, b)
	var wf := w.fighter(win)
	var lf := w.fighter(b.other(win))
	if wf == null or lf == null:
		return {}
	var d := {"_f": {}, "_ids": [wf.id, lf.id]}
	person(w, wf, "v", d, b.id)
	person(w, lf, "p", d, b.id)
	_where(w, b, d)
	_how(w, b, wf, lf, d)
	_rank(w, b, wf, lf, d)
	_numbers_of(w, b, wf, lf, d)
	_money(w, b, wf, lf, d)
	_next(w, wf, "v", d)
	_next(w, lf, "p", d)
	var side := 0 if wf.id == b.a else 1
	var edge := float(b.result.get("edge", 0.0)) * (1.0 if side == 0 else -1.0)
	if edge < -110.0:
		d["zebra"] = "%d%%" % roundi(100.0 / (1.0 + pow(10.0, -edge / 400.0)))
	var run := Fase.run_before(lf)
	if run >= 3:
		d["serie_antes_p"] = count(run, "vitória seguida", "vitórias seguidas")
	if lf.streak <= -3:
		d["terceira_p"] = ordinal(-lf.streak, true)
	if wf.streak >= 5:
		d["embalo_v"] = count(wf.streak, "vitória seguida", "vitórias seguidas")
	_mark(d, "queda_invicto_p", int(lf.record.get("l", 0)) == 1 and lf.fights() >= 6)
	_mark(d, "estreia_v", wf.fights() == 1)
	_mark(d, "estreia_p", lf.fights() == 1)
	var met := Rivalry.meetings(wf, lf.id)
	if met >= 2:
		_put(d, "retro", between(w, wf, lf, b.id))
		var h := Rivalry.h2h(wf, lf.id)
		_mark(d, "empatou_serie", int(h[0]) == int(h[1]))
	_mark(d, "rivais", Rivalry.heat(w, wf, lf) >= Rivalry.NAMED)
	_mark(d, "peso_v", (b.weigh.get("missed", []) as Array).has(wf.id))
	_mark(d, "peso_p", (b.weigh.get("missed", []) as Array).has(lf.id))
	_mark(d, "ultima_hora_v", b.short_notice == wf.id)
	_mark(d, "ultima_hora_p", b.short_notice == lf.id)
	return d


static func empate(w: GameWorld, b: Bout) -> Dictionary:
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	if fa == null or fb == null or String(b.result.get("method", "")) in ["NC", "SR", ""]:
		return {}
	var d := {"_f": {}, "_ids": [fa.id, fb.id], "empate": "1"}
	person(w, fa, "v", d, b.id)
	person(w, fb, "p", d, b.id)
	_where(w, b, d)
	_put(d, "cartoes", Materias.cards_for(b, 0))
	return d


static func _how(w: GameWorld, b: Bout, wf: Fighter, lf: Fighter, d: Dictionary) -> void:
	var m := String(b.result.get("method", "DEC"))
	var det := String(b.result.get("detail", ""))
	var rnd := int(b.result.get("round", 1))
	var tm := float(b.result.get("time", 0.0))
	d["como"] = "por nocaute no %dº round" % rnd
	d["round_n"] = str(rnd)
	d["relogio"] = "aos %s do %dº round" % [Fmt.elapsed(tm), rnd]
	if det.begins_with("desclassifica"):
		d["dq"] = "1"
		d["como"] = "por desclassificação"
		return
	var x := _inside(det).replace(", lesão", "")
	match m:
		"KO", "TKO":
			d["ko"] = "1"
			if m == "KO" and x != "":
				d["golpe"] = x
				d["um_golpe"] = ("uma " if _fem(x, HIT_FEM) else "um ") + x
			_mark(d, "chao", x == "socos no chão")
			_mark(d, "toalha", det.begins_with("desistência"))
			_mark(d, "medico", det.begins_with("interrupção médica"))
			_mark(d, "perna_ko", det == "chutes nas pernas")
			_mark(d, "corpo_ko", det == "golpe no corpo")
			_mark(d, "limpo", m == "KO" or not (d.has("toalha") or d.has("medico")))
		"FIN":
			d["fin"] = "1"
			if x != "":
				d["golpe"] = x
				d["um_golpe"] = ("uma " if _fem(x, SUB_FEM) else "um ") + x
			d["como"] = ("com %s no %dº round" % [d.um_golpe, rnd]) if d.has("um_golpe") else "por finalização no %dº round" % rnd
			_mark(d, "bateu", not det.contains("lesão") and not det.begins_with("finalização técnica"))
			_mark(d, "apagou", det.begins_with("finalização técnica"))
			_mark(d, "lesao", det.contains("lesão"))
		_:
			d["dec"] = "1"
			var split := FightWeek._split(b)
			d["como"] = "na decisão dividida" if split else "na decisão"
			_mark(d, "dividida", split)
			_mark(d, "unanime", not split)
			_put(d, "cartoes", Materias.cards_for(b, 0 if wf.id == b.a else 1))
	if not d.has("dec") and rnd == 1 and tm <= 60.0:
		d["seg"] = str(maxi(1, int(tm)))
	if not d.has("dec") and rnd == b.rounds and tm >= 240.0:
		d["fim_da_luta"] = str(maxi(1, int(300.0 - tm)))
	if b.title:
		var ra := int(b.result.get("ra", -1))
		var rb := int(b.result.get("rb", -1))
		var mine := ra if wf.id == b.a else rb
		var theirs := rb if wf.id == b.a else ra
		_mark(d, "defesa", mine == 0)
		_mark(d, "mudou", theirs == 0 and mine != 0)
		_mark(d, "vago", mine != 0 and theirs != 0)
		if mine == 0 and wf.title_defenses > 0:
			d["defesas_v"] = ordinal(wf.title_defenses, true)
		_put(d, "fila_c", _head(w, wf.division, [wf.id, lf.id]))
	var kos := Fase.ko_losses(lf)
	if d.has("ko") and kos >= 2:
		d["ko_ord_p"] = ordinal(kos, false)
		_mark(d, "kos3_p", kos >= 3)
	var nth := int(wf.record.get("sub_w" if d.has("fin") else "ko_w", 0))
	if nth >= 3 and not d.has("dec"):
		d["vez_v"] = "%s %s" % [ordinal(nth, d.has("fin")), "finalização" if d.has("fin") else "nocaute"]
	if lf.suspension >= 4:
		d["susp_p"] = count(lf.suspension, "semana", "semanas")
	_turnaround(b, 0 if wf.id == b.a else 1, d)
	_put(d, "rounds", _rounds_text(w, b, wf, lf, d))


## O primeiro da fila do cinturão, fora os citados.
static func _head(w: GameWorld, div: String, skip: Array) -> String:
	for f: Fighter in Rankings.title_queue(w, div, 5):
		if not skip.has(f.id):
			return f.short_name()
	return ""


## Estava atrás ou na frente nos cartões quando a luta acabou.
static func _turnaround(b: Bout, side: int, d: Dictionary) -> void:
	var cards: Array = b.result.get("rcards", [])
	var rnd := int(b.result.get("round", 1))
	if d.has("dec") or rnd < 2 or cards.size() != 3:
		return
	var before := 0
	for i in rnd - 1:
		var v := 0
		for judge: Array in cards:
			if i < judge.size() and judge[i] is Array and judge[i].size() >= 2:
				v += signi(int(judge[i][side]) - int(judge[i][1 - side]))
		before += signi(v)
	_mark(d, "virada", before <= -1)
	_mark(d, "na_frente", before >= 1)


## Quem levou cada round, numa frase seca. Só nas decisões.
static func _rounds_text(w: GameWorld, b: Bout, wf: Fighter, lf: Fighter, d: Dictionary) -> String:
	if not d.has("dec"):
		return ""
	var won: Array = []
	var lost: Array = []
	var rs := rounds_of(b, 0 if wf.id == b.a else 1)
	for i in rs.size():
		if int(rs[i]) > 0:
			won.append(i + 1)
		elif int(rs[i]) < 0:
			lost.append(i + 1)
	_mark(d, "ponta_a_ponta", rs.size() >= 3 and lost.is_empty() and won.size() == rs.size())
	if won.is_empty() or lost.is_empty():
		return ""
	_mark(d, "reagiu", int(lost[0]) < int(won[0]))
	return "%s ficou com %s. %s levou %s." % [wf.short_name(), _rounds_list(won), lf.short_name(), _rounds_list(lost)]


static func _rank(w: GameWorld, b: Bout, wf: Fighter, lf: Fighter, d: Dictionary) -> void:
	var side := 0 if wf.id == b.a else 1
	var was_v := int(b.result.get("ra" if side == 0 else "rb", -1))
	var was_p := int(b.result.get("rb" if side == 0 else "ra", -1))
	var now_v := w.rank_of(wf)
	var now_p := w.rank_of(lf)
	_mark(d, "era_campeao_p", was_p == 0)
	if was_v > 0 and was_v <= 15:
		d["era_v"] = pos(wf, was_v)
	if was_p > 0 and was_p <= 15:
		d["era_p"] = pos(lf, was_p)
	if now_v > 0 and now_v <= 15:
		if was_v > now_v and was_v <= 15:
			d["salto_v"] = "do %dº para o %dº lugar" % [was_v, now_v]
		elif was_v > 15 or was_v < 0:
			d["entra_v"] = "%dº" % now_v
	if was_p > 0 and was_p <= 15:
		if now_p > 15 or now_p < 0:
			d["sai_p"] = "1"
		elif now_p > was_p:
			d["cai_p"] = "do %dº para o %dº lugar" % [was_p, now_p]
	var champ := w.fighter(int(w.champions.get(wf.division, -1)))
	if champ != null and champ.id != wf.id and champ.id != lf.id:
		d["dono"] = champ.short_name()
		(d["_f"] as Dictionary)["dono"] = champ.is_female()
		if now_v == 1:
			d["primeiro_v"] = "1"
		elif now_v > 1 and now_v <= 5:
			d["faltam_v"] = count(now_v - 1, "nome", "nomes", false)
		var cb := w.bout(champ.bout_id)
		if now_v >= 1 and now_v <= 5 and cb != null and cb.status == "marcada" and cb.title:
			var ch := w.fighter(cb.other(champ.id))
			if ch != null and ch.id != wf.id:
				d["desafiante"] = ch.short_name()


static func _numbers_of(w: GameWorld, b: Bout, wf: Fighter, lf: Fighter, d: Dictionary) -> void:
	var stats: Array = b.result.stats if b.result.get("stats") is Array else []
	if stats.size() != 2 or not stats[0] is Dictionary or not stats[1] is Dictionary:
		return
	var side := 0 if wf.id == b.a else 1
	var me: Dictionary = stats[side]
	var op: Dictionary = stats[1 - side]
	var land := int(me.get("sig_land", 0))
	var took := int(op.get("sig_land", 0))
	if land >= 10 or took >= 10:
		d["golpes_v"] = str(land)
		d["golpes_p"] = str(took)
		_mark(d, "acertou_mais_p", took > land + 8)
		_mark(d, "volume_v", land >= took + 20)
		_mark(d, "igual", absi(land - took) <= 8 and land >= 20)
	var td := int(me.get("td", 0))
	var ctrl := float(me.get("ctrl", 0.0))
	if td >= 2 and ctrl >= 90.0:
		d["quedas_v"] = count(td, "queda", "quedas")
		d["controle_v"] = minutes(ctrl)
	var octrl := float(op.get("ctrl", 0.0))
	if octrl >= 120.0:
		d["controle_p"] = minutes(octrl)
	var o_att := int(op.get("td_att", 0))
	var o_td := int(op.get("td", 0))
	if o_att >= 5 and o_td * 3 <= o_att:
		d["negadas"] = "%d de %d" % [o_att - o_td, o_att]
	if int(me.get("legs", 0)) >= 12:
		d["pernas"] = str(int(me.legs))
	if int(me.get("body", 0)) >= 14:
		d["corpo"] = str(int(me.body))
	if int(me.get("counters", 0)) >= 8:
		d["contra"] = str(int(me.counters))
	var kd := int(me.get("kd", 0))
	if kd >= 1:
		d["derrubou"] = "uma vez" if kd == 1 else ("duas vezes" if kd == 2 else "%d vezes" % kd)
	_mark(d, "caiu_v", int(op.get("kd", 0)) > 0)
	_mark(d, "encaixe_p", int(op.get("sub_lock", 0)) > 0)
	var out := _numbers(w, b, wf, lf, me, op)
	if not out.is_empty():
		d["num"] = String(out[0])


## O dinheiro da noite, só do lado da casa do jogador (o dele o jogo sabe, o dos outros não se conta).
static func _money(w: GameWorld, b: Bout, wf: Fighter, lf: Fighter, d: Dictionary) -> void:
	if w.is_president():
		return
	if w.is_user_fighter(wf):
		var p := b.purse_of(wf.id)
		var total := float(p.get("show", 0.0)) + float(p.get("win", 0.0))
		if total >= 100.0:
			d["bolsa_v"] = Fmt.money(total)
			if w.role != "atleta":
				d["cota_v"] = Fmt.money(total * float(wf.contract.get("cut", 0.2)))
	if w.is_user_fighter(lf):
		var p2 := b.purse_of(lf.id)
		if float(p2.get("win", 0.0)) >= 100.0:
			d["bonus_p"] = Fmt.money(float(p2.win))
		var left := int(lf.contract.get("fights", -1))
		if left >= 0 and left <= 2 and w.role != "atleta":
			_mark(d, "contrato_fim_p", left == 0)
			if left > 0:
				d["contrato_p"] = count(left, "luta", "lutas")


# --- A luta que vem ------------------------------------------------------------------------------

## `fa` é o lado que interessa ao jogador (ou o mais bem colocado).
static func confronto(w: GameWorld, b: Bout, fa: Fighter, fb: Fighter) -> Dictionary:
	var d := {"_f": {}, "_ids": [fa.id, fb.id]}
	person(w, fa, "a", d)
	person(w, fb, "o", d)
	_mark(d, "dois_estreiam", fa.fights() == 0 and fb.fights() == 0)
	for x: String in ["a", "o"]:
		var f := fa if x == "a" else fb
		if f.division != b.division:
			# Superluta: o cinturão e o lugar no ranking desta pessoa são de outro peso.
			if d.has("campeao_" + x):
				d["cinto_" + x] = division(f)
			d.erase("campeao_" + x)
			d.erase("pos_" + x)
	_where(w, b, d)
	d["quando"] = day(w, b.week)
	var left := b.week - w.week
	if left >= 1:
		d["prazo"] = count(left, "semana", "semanas")
	d["faltam"] = "É nesta semana" if left < 1 else ("Falta uma semana" if left == 1 else "Faltam %s" % count(left, "semana", "semanas"))
	_mark(d, "curto", left >= 1 and left <= 3)
	var p := Combate.odds(fa, fb, w)
	d["chance_a"] = "%d%%" % roundi(p * 100.0)
	d["chance_o"] = "%d%%" % (100 - roundi(p * 100.0))
	_mark(d, "favorito_a", p >= 0.57)
	_mark(d, "favorito_o", p <= 0.43)
	_mark(d, "azarao_a", p <= 0.33)
	_mark(d, "folga_a", p >= 0.70)
	_mark(d, "igual", absf(p - 0.5) < 0.07)
	d["fav"] = fa.short_name() if p >= 0.5 else fb.short_name()
	d["azar"] = fb.short_name() if p >= 0.5 else fa.short_name()
	d["arma_fav"] = d["golpe_a" if p >= 0.5 else "golpe_o"]
	d["furo_azar"] = d["fraco_o" if p >= 0.5 else "fraco_a"]
	if b.title:
		_put(d, "fila_c", _head(w, b.division, [fa.id, fb.id]))
	var met := Rivalry.meetings(fa, fb.id)
	if met > 0:
		_put(d, "retro", between(w, fa, fb))
		_mark(d, "revanche", true)
		var h := Rivalry.h2h(fa, fb.id)
		_mark(d, "perdeu_antes_a", int(h[1]) > int(h[0]))
		_mark(d, "ganhou_antes_a", int(h[0]) > int(h[1]))
	elif Rivalry.heat(w, fa, fb) >= 20.0:
		_put(d, "motivo", between(w, fa, fb))
	_mark(d, "rivais", Rivalry.heat(w, fa, fb) >= Rivalry.NAMED)
	var reach := fa.reach_cm - fb.reach_cm
	if absi(reach) >= 6:
		d["alcance_a" if reach > 0 else "alcance_o"] = "%d cm" % absi(reach)
	var age := w.age_of(fa) - w.age_of(fb)
	if absi(age) >= 8:
		d["mais_velho_a" if age > 0 else "mais_velho_o"] = count(absi(age), "ano", "anos", false)
	_mark(d, "ultima_hora_a", b.short_notice == fa.id)
	_mark(d, "ultima_hora_o", b.short_notice == fb.id)
	_mark(d, "mesma_arma", String(d.golpe_a) == String(d.golpe_o))
	_put(d, "ganha_a", _if_win(w, b, fa, fb))
	_put(d, "perde_a", _if_lose(w, b, fa))
	_put(d, "ganha_o", _if_win(w, b, fb, fa))
	var champ := w.fighter(int(w.champions.get(b.division, -1)))
	if champ != null and champ.id != fa.id and champ.id != fb.id:
		d["dono"] = champ.short_name()
	return d


## O que muda para quem ganhar, pela regra do ranking do jogo (vencer quem está acima toma o lugar dele).
static func _if_win(w: GameWorld, b: Bout, f: Fighter, o: Fighter) -> String:
	var r := Rankings.rank_at(w, f, b.division)
	var ro := Rankings.rank_at(w, o, b.division)
	if b.title:
		if r == 0:
			return "chega à %s defesa do cinturão" % ordinal(f.title_defenses + 1, true)
		return "fica com o cinturão"
	if ro > 0 and ro <= 15:
		if r < 0 or r > 15:
			return "entra no top 15"
		if ro <= 2 and r > ro:
			return "vira o próximo nome da disputa" if not f.is_female() else "vira a próxima da disputa"
		if r > ro:
			return "toma o %dº lugar de %s" % [ro, o.short_name()]
		if r <= 5:
			return "fica a um passo da disputa"
	if f.streak <= -2:
		return "encerra uma série de %s" % count(-f.streak, "derrota", "derrotas")
	if f.streak >= 3:
		return "chega a %s seguidas" % count(f.streak + 1, "vitória", "vitórias")
	return ""


static func _if_lose(w: GameWorld, b: Bout, f: Fighter) -> String:
	var r := Rankings.rank_at(w, f, b.division)
	if b.title and r == 0:
		return "sai sem o cinturão"
	if f.streak <= -1:
		return "chega a %s seguidas" % count(-f.streak + 1, "derrota", "derrotas")
	if int(f.record.get("l", 0)) == 0 and f.fights() >= 5:
		return g(f, "perde a condição de invict{o|a}")
	if r > 0 and r <= 5:
		return "volta para o meio da fila"
	if r > 10 and r <= 15:
		return "pode sair do ranking"
	if f.streak >= 4:
		return "joga fora %s seguidas" % count(f.streak, "vitória", "vitórias")
	return ""


# --- Pessoas -------------------------------------------------------------------------------------

## A luta marcada ou o próximo nome acima, para fechar com o que vem.
static func _next(w: GameWorld, f: Fighter, x: String, d: Dictionary) -> void:
	var nb := w.bout(f.bout_id)
	if nb != null and nb.status == "marcada":
		var o := w.fighter(nb.other(f.id))
		if o != null:
			d["prox_" + x] = o.short_name()
			d["prox_data_" + x] = day(w, nb.week)
			_mark(d, "prox_tit_" + x, nb.title)
	else:
		_mark(d, "livre_" + x, true)


static func atleta(w: GameWorld, f: Fighter) -> Dictionary:
	var d := {"_f": {}, "_ids": [f.id]}
	person(w, f, "a", d)
	d["div"] = division(f)
	_next(w, f, "a", d)
	return d


static func fase(w: GameWorld, f: Fighter) -> Dictionary:
	var d := atleta(w, f)
	var k := Fase.kind(f)
	if k == "" or not d.has("fase_a"):
		return {}
	d[k] = "1"
	d["causa"] = d["fase_a"]
	d["fala"] = g(f, fresh(w, [f.id, "fala"], TURN[k]))
	var arc := Fase.arc(f)
	_mark(d, "de_novo", arc.size() >= 3)
	return d


static func sensacao(w: GameWorld, f: Fighter) -> Dictionary:
	var d := atleta(w, f)
	d["nova"] = "1"
	var fin := Fase.finishes(f)
	if fin >= 3:
		d["fins"] = "todas" if fin >= 5 else String(NUM_F[fin])
	d["fala"] = line(w, f, RISING, "sensacao")
	for o: Fighter in w.fighters.values():
		var s: Dictionary = o.vida.get("sens", {})
		if o != f and String(s.get("st", "")) == "caiu" and w.week - int(s.get("e", -999)) < 60:
			d["anterior"] = o.short_name()
			break
	return d


static func sensacao_fim(w: GameWorld, f: Fighter, o: Fighter) -> Dictionary:
	var d := atleta(w, f)
	(d["_ids"] as Array).append(o.id)
	person(w, o, "o", d)
	var ok := String((f.vida.sens as Dictionary).st) == "ok"
	d["confirmou" if ok else "caiu"] = "1"
	d["desde"] = ago(w, int((f.vida.sens as Dictionary).s))
	d["fala"] = line(w, f, RISING if ok else FALLING, "sensfim")
	return d


static func queixa(w: GameWorld, f: Fighter, q: Dictionary) -> Dictionary:
	var d := atleta(w, f)
	d["q_" + String(q.k)] = "1"
	d["fala"] = String(q.q)
	var o := w.fighter(int(q.get("o", -1)))
	if o != null:
		(d["_ids"] as Array).append(o.id)
		person(w, o, "o", d)
		_next(w, o, "o", d)
		if String(q.k) in ["disputa", "revanche", "juiz"]:
			d["resposta_o"] = g(o, I18n.t(String(Materias.COMPLAINT_REPLY.get(Persona.voice(o), Materias.COMPLAINT_REPLY["reserva"]))))
	if String(q.st) == "aberta":
		d["prazo_resposta"] = count(maxi(1, int(q.get("due", w.week + 3)) - w.week), "semana", "semanas")
	else:
		d[String(q.st)] = "1"
		d["faz"] = ago(w, int(q.wk))
		_mark(d, "greve", String(q.get("x", "")) == "greve")
	return d


static func rivalidade(w: GameWorld, fa: Fighter, fb: Fighter, e: Dictionary) -> Dictionary:
	var d := atleta(w, fa)
	(d["_ids"] as Array).append(fb.id)
	person(w, fb, "o", d)
	_next(w, fb, "o", d)
	var why := String(e.get("why", ""))
	if FEUD.has(why):
		d["motivo"] = I18n.t(String(FEUD[why]))
	if Rivalry.meetings(fa, fb.id) > 0:
		d["retro"] = between(w, fa, fb)
	var nb := w.bout(fa.bout_id)
	if nb != null and nb.status == "marcada" and nb.has(fb.id):
		d["marcada"] = day(w, nb.week)
	elif fa.division != fb.division:
		d["outro_peso"] = division(fb)
	elif fa.bout_id < 0 and fb.bout_id < 0:
		d["livres"] = "1"
	d["fala"] = _spat(w, fa, fb)
	d["fala_o"] = _spat(w, fb, fa)
	return d


const SPAT := {
	"provoca": ["%s sabe que eu sou o pesadelo {dele|dela}.", "Marca a luta que eu resolvo em um round."],
	"bolsa": ["Paguem o que eu valho e a luta com %s sai.", "Com %s vende. É só fazer a conta."],
	"grupo": ["Respeito %s, mas quero a vitória.", "Rivalidade é para a imprensa. Lá dentro é esporte."],
	"torcida": ["Isso vai encher qualquer arena.", "O público já escolheu essa luta. Falta a data."],
	"tecnica": ["Já vi tudo o que %s faz. Não mudou nada em um ano.", "Falar não muda a distância. Na distância eu ganho."],
	"desafio": ["Luto com %s em qualquer lugar.", "Pode ser amanhã."],
	"reserva": ["Não penso em %s.", "Falar é fácil."],
}


static func _spat(w: GameWorld, f: Fighter, o: Fighter) -> String:
	var t := g(o, fresh(w, [f.id, "farpa"], SPAT.get(Persona.voice(f), SPAT["reserva"])))
	return t % o.short_name() if t.contains("%s") else t


## A fila do cinturão: `a` é quem mais fez por merecer, `o` o segundo argumento, `c` quem tem o cinturão.
static func fila(w: GameWorld, champ: Fighter, best: Fighter, second: Fighter) -> Dictionary:
	var d := {"_f": {}, "_ids": [champ.id, best.id]}
	person(w, champ, "c", d)
	person(w, best, "a", d)
	d["div"] = division(champ)
	_next(w, champ, "c", d)
	_next(w, best, "a", d)
	if second != null:
		person(w, second, "o", d)
	var claim := Rankings.claim_line(Rankings.claim(w, best))
	if claim != "":
		d["feito_a"] = claim.substr(0, 1).to_lower() + claim.substr(1)
	if champ.title_defenses > 0:
		d["defesas_c"] = count(champ.title_defenses, "defesa", "defesas")
	if Rivalry.meetings(champ, best.id) > 0:
		d["retro"] = between(w, champ, best)
	return d


static func adeus(w: GameWorld, f: Fighter) -> Dictionary:
	var d := atleta(w, f)
	var all: Array = PastFights.of(w, f) + f.history
	var first := int((all[0] as Dictionary).get("week", w.week)) if not all.is_empty() else w.week
	var years := roundi((w.week - first) / 52.0)
	if years >= 2:
		d["anos"] = count(years, "ano", "anos", false)
	if f.titles_won > 0:
		d["titulos"] = count(f.titles_won, "vez", "vezes")
	var top := Combate._best_win(w, f)
	_put(d, "maior", String(top.get("opp_name", "")))
	var h: Dictionary = all.back() if not all.is_empty() else {}
	_mark(d, "saiu_ganhando", String(h.get("res", "")) == "V")
	_put(d, "ultimo", String(h.get("opp_name", "")))
	_mark(d, "hall", Legacy.legacy_score(f) >= Legacy.HOF_MIN)
	d["fala"] = line(w, f, GOODBYE, "adeus")
	return d


## Quem saiu de uma luta (`Combate.withdrawn` guarda o caso na semana em que acontece).
static func baixa(w: GameWorld, it: Dictionary) -> Dictionary:
	var f := w.fighter(int(it.f))
	var o := w.fighter(int(it.o))
	if f == null or o == null:
		return {}
	var d := atleta(w, f)
	(d["_ids"] as Array).append(o.id)
	person(w, o, "o", d)
	_put(d, "evento", String(it.ev))
	_put(d, "ev", at(String(it.ev)) if String(it.ev) != "" else "")
	# O motivo vem como frase ("Fulano de Tal se machucou no treino"). Aqui vai com o nome curto.
	var why := String(it.why).trim_suffix(".")
	d["motivo"] = why.replace(f.display_name(), f.short_name()) if why.begins_with(f.display_name()) else "%s está fora: %s" % [f.short_name(), why]
	_mark(d, "machucou", why.contains("machucou") or why.contains("tratamento") or why.contains("lesão"))
	var left := int(it.wk0) - w.week
	d["prazo"] = "nesta semana" if left <= 0 else ("a uma semana da luta" if left == 1 else "a %s da luta" % count(left, "semana", "semanas"))
	var s := w.fighter(int(it.get("s", -1)))
	if s != null:
		person(w, s, "s", d)
	else:
		_mark(d, "sem_luta", true)
	_mark(d, "perdeu_tit", bool(it.get("t", false)))
	return d


## Quem deixou a academia (ou a liga do presidente).
static func saida(w: GameWorld, f: Fighter, st: Dictionary) -> Dictionary:
	var d := atleta(w, f)
	var why := String(st.get("why", ""))
	if why != "":
		d[why] = "1"
	var n := int(st.get("v", 0)) + int(st.get("d", 0)) + int(st.get("x", 0))
	if n > 0:
		d["passagem"] = count(n, "luta", "lutas")
		d["campanha"] = "%s e %s" % [count(int(st.get("v", 0)), "vitória", "vitórias"), count(int(st.get("d", 0)), "derrota", "derrotas")]
	_put(d, "antiga", String(st.get("n", "")))
	if f.team_id >= 0 and not w.is_president():
		var t := w.team(f.team_id)
		_put(d, "nova", t.name if t != null else "")
	var cause := String(st.get("cause", ""))
	if cause.begins_with("dispensa") or cause.begins_with("contrato não renovado"):
		d["cortado"] = "1"
		_put(d, "porque", cause.get_slice(" · ", 1) if cause.contains(" · ") else "")
	_put(d, "destino", String(st.get("to", "")))
	return d


## A noite do presidente, pelo relatório fechado.
static func noite(w: GameWorld, ev: FightEvent, main: Bout) -> Dictionary:
	if ev.report.is_empty() or not ev.report.has("crowd"):
		return {}
	var d := luta(w, main)
	if d.is_empty():
		return {}
	var crowd := int(ev.report.get("crowd", 0))
	var cap_n := maxi(1, int(ev.report.get("capacity", 1)))
	d["publico"] = Fmt.thousands(crowd)
	d["lotacao"] = "%d%%" % roundi(100.0 * crowd / cap_n)
	_mark(d, "cheia", crowd * 100 >= cap_n * 92)
	_mark(d, "vazia", crowd * 100 < cap_n * 60)
	var profit := float(ev.report.get("profit", 0.0))
	d["lucro" if profit >= 0.0 else "prejuizo"] = Fmt.money(absf(profit))
	var fins := int(ev.report.get("finishes", 0))
	d["fins_noite"] = "nenhuma acabou antes do gongo" if fins == 0 else ("uma acabou antes do gongo" if fins == 1 else "%s acabaram antes do gongo" % count(fins, "luta", "lutas").get_slice(" ", 0))
	d["lutas_noite"] = str(ev.bouts.size())
	if ev.ppv and int(ev.report.get("ppv_buys", 0)) > 0:
		d["compras"] = Fmt.thousands(int(ev.report.ppv_buys))
	return d


## O caso fora da grade (Vida), com a frase que já conta o que houve.
static func vida(w: GameWorld, f: Fighter, k: String, text: String) -> Dictionary:
	var d := atleta(w, f)
	d["v_" + k] = "1"
	# O texto da ficha às vezes já termina com a frase do atleta. A frase entra uma vez só.
	d["texto"] = text.get_slice(": \"", 0) + "." if text.contains(": \"") else text
	var box: Dictionary = f.vida.get("box", {})
	_mark(d, "box_v", k == "boxe_res" and String(box.get("res", "")) == "V")
	_mark(d, "box_d", k == "boxe_res" and String(box.get("res", "")) != "V")
	if k == "greve":
		d["fala"] = Pedidos.quote(f, "bolsa")
	elif k == "volta":
		d["fala"] = line(w, f, FALLING, "volta")
	return d
