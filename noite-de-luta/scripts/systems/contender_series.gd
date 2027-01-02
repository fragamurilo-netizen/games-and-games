class_name ContenderSeries
extends RefCounted
## O Contender Series como ele é: dez terças-feiras seguidas a partir da segunda terça de agosto, cinco lutas por noite em Las
## Vegas, ninguém com contrato e uma decisão só, no fim. O presidente ouve os dois casamenteiros e diz, nome por nome, quem fica.
##
## A régua são as 149 lutas das temporadas 8, 9 e 10 (docs/COMPORTAMENTO_REAL.md). Quem acaba a luta assina 98 vezes em cem, quem
## vence por decisão 61, e um perdedor de luta boa assina de vez em quando, sempre com o vencedor junto. Por noite saem quatro ou
## cinco contratos.
##
## O resultado fica na própria luta: `b.result["contrato"]` = {"id": {"ok", "why", "say", "back", "like", "n", "next"}}. `ok`: leva o
## contrato; `why`: o motivo (chave de DIZ); `say`: o que o presidente diz; `back`: pode voltar a ser chamado; `like`: o quanto ele
## gostou, de 0 a 1; `n`: o lugar do nome no anúncio; `next`: {"week", "city"} da estreia combinada com quem assina.

const NOITES := 10
const LUTAS := 5
## A última noite de verdade antes da carreira: a 96ª, em 13 de outubro de 2026.
const ULTIMA := 96
## A temporada 1 foi em 2017.
const ANO_ZERO := 2016
## Quantas lutas cada categoria teve nas 149.
const PESO := {"M84": 29.0, "M77": 21.0, "M66": 21.0, "M70": 17.0, "M93": 15.0, "M61": 13.0, "M120": 12.0, "M57": 11.0, "F52": 4.0, "F57": 3.0, "F61": 3.0}
## Com quantas semanas de antecedência as cartelas saem.
const ANTES := 7
## Um em cada sete atletas de uma temporada já tinha passado por ela.
const VOLTA := 13.0

## O que pesa no "gostei" de quem vence por decisão. Acima da metade, assina.
const BASE := 0.48
const BASE_FIM := 0.90
const BASE_DERROTA := 0.28
const CHIADO := 0.075
## Golpes certos dos dois por minuto numa luta comum da série, e quanto um ritmo bem acima ou abaixo vale.
const RITMO := Vector3(8.6, 3.6, 0.13)
## Abaixo deste "gostei" nem o quarto contrato da noite sai.
const QUARTO := 0.40


# --- Calendário ------------------------------------------------------------------------------

## A noite da temporada nesta semana, de 1 a 10, ou 0.
static func noite(wk: int) -> int:
	for k in NOITES:
		var d := GameWorld.date_of(wk - k, 1)
		if int(d.month) == 8 and int(d.day) >= 8 and int(d.day) <= 14:
			return k + 1
	return 0


## A temporada que está no ar ou a próxima: {"n": temporada, "night": noite, "of": noites no ano, "week": semana}.
static func season(w: GameWorld) -> Dictionary:
	for wk in range(w.week, w.week + 54):
		if not Promotions.dwcs_week(w, wk):
			continue
		var year := int(GameWorld.date_of(wk, 1).year)
		var night := 0
		var total := 0
		for k in range(wk - 16, wk + 17):
			if Promotions.dwcs_week(w, k) and int(GameWorld.date_of(k, 1).year) == year:
				total += 1
				night += int(k <= wk)
		return {"n": temporada(wk), "night": night, "of": total, "week": wk}
	return {}


static func temporada(wk: int) -> int:
	return int(GameWorld.date_of(wk, 1).year) - ANO_ZERO


static func nome() -> String:
	return MirrorBrands.mask("Contender Series") if MirrorWorld.active() else "Contender Series"


## Quem decide é o jogador: presidente da liga do topo, com o elenco completo.
static func manda(w: GameWorld) -> bool:
	return w.is_president() and Promotions.expanded(w) and w.user_team() != null and w.user_team().is_ufc


# --- Quem é chamado --------------------------------------------------------------------------

## O que os casamenteiros viram nele, em pontos. Metade da turma é invicta, a idade do meio é 26 e quase todo mundo vem de
## vitórias antes da decisão.
static func nota(w: GameWorld, f: Fighter) -> float:
	var wins := int(f.record.w)
	var losses := int(f.record.l)
	var age := w.age_of(f)
	var out := f.level() * 0.52
	out += 20.0 if losses == 0 and wins >= 4 else (7.0 if losses <= 1 else (2.0 if losses == 2 else -4.0 * minf(4.0, float(losses - 2))))
	out += 1.2 * clampf(float(f.streak), 0.0, 6.0)
	out += 6.0 * float(int(f.record.ko_w) + int(f.record.sub_w)) / maxf(4.0, float(wins))
	out += 3.0 if age <= 24 else (1.5 if age <= 27 else -1.3 * float(age - 28))
	out += 5.0 if Promotions._holds_cont_belt(w, f) else 0.0
	out -= 0.9 * maxf(0.0, float(wins + losses - 13))
	out -= 0.25 * maxf(0.0, float(w.week - f.last_fight_week - 30))
	if volta(w, f):
		out += VOLTA
	return out


## Já passou pela série, saiu sem contrato e fez por onde voltar.
static func volta(w: GameWorld, f: Fighter) -> bool:
	var was: Dictionary = f.vida.get("dwcs", {})
	if was.is_empty() or not bool(was.get("back", false)) or f.streak < 1:
		return false
	# Quem venceu e ficou de fora pode voltar na mesma temporada; quem perdeu precisa vencer fora antes.
	return String(was.get("r", "D")) == "V" or f.last_fight_week > int(was.get("w", 0))


## Atleta de verdade que esteve numa temporada de antes da carreira e não levou o contrato (`contender` em elenco_regional.json).
static func ja_passou(f: Fighter, s: int, res: String) -> void:
	f.vida["dwcs"] = {"s": s, "w": (s + ANO_ZERO - int(GameWorld.date_of(0, 1).year)) * 52 + 36, "r": res, "ok": false, "back": true, "v": 1}


## O motivo do convite, em uma linha.
static func why(w: GameWorld, f: Fighter) -> String:
	var wins := int(f.record.w)
	var losses := int(f.record.l)
	var stops := int(f.record.ko_w) + int(f.record.sub_w)
	if volta(w, f):
		return I18n.t("Saiu daqui sem contrato e venceu para voltar.") if String((f.vida.dwcs as Dictionary).get("r", "D")) == "D" else I18n.t("Venceu aqui sem levar o contrato. Merece outra noite.")
	if Promotions._holds_cont_belt(w, f):
		var home := Houses.name_of(RealOrgs.roster_code(w, f)) if Houses.active(w) else Promotions.circuit_name(Promotions.circuit_of(f))
		return Pauta.g(f, I18n.t("Camp{eão|eã} do %s.")) % home
	if losses == 0 and wins >= 5:
		return Pauta.g(f, I18n.t("Invict{o|a} em %d lutas.")) % wins
	if wins >= 5 and stops * 5 >= wins * 4:
		return I18n.t("%d das %d vitórias antes da decisão.") % [stops, wins]
	if w.age_of(f) <= 23:
		return I18n.t("%d anos e %d vitórias.") % [w.age_of(f), wins]
	if f.streak >= 3:
		return I18n.t("%d vitórias seguidas.") % f.streak
	return I18n.t("Venceu a última e está pronto para a noite.") if not f.is_female() else I18n.t("Venceu a última e está pronta para a noite.")


## A lista dos casamenteiros na categoria, do primeiro nome ao último: [[nota, lutador]].
static func lista(w: GameWorld, div: String) -> Array:
	var rows: Array = []
	for f: Fighter in w.in_division(div):
		if Promotions.dwcs_eligible(w, f):
			rows.append([nota(w, f), f])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]) if a[0] != b[0] else (a[1] as Fighter).id < (b[1] as Fighter).id)
	return rows


## Quantos nomes da categoria costumam ser chamados por temporada.
static func vagas(div: String) -> int:
	var total := 0.0
	for k: String in PESO:
		total += float(PESO[k])
	return maxi(2, roundi(2.0 * NOITES * LUTAS * float(PESO.get(div, 0.0)) / total))


## O lugar dele na lista da categoria (1 é o primeiro), ou 0 se não pode ser chamado.
static func lugar(w: GameWorld, f: Fighter) -> int:
	if f == null or not Promotions.dwcs_eligible(w, f):
		return 0
	var mine := nota(w, f)
	var n := 1
	for o: Fighter in w.in_division(f.division):
		if o.id != f.id and Promotions.dwcs_eligible(w, o) and nota(w, o) > mine:
			n += 1
	return n


## Os casamenteiros querem o atleta do jogador? Valem os nomes de uma temporada e meia, porque muita gente recusa ou está ocupada.
static func quer(w: GameWorld, f: Fighter) -> bool:
	var n := lugar(w, f)
	return n > 0 and n <= 3 + vagas(f.division) * 3 / 2


## Lugares guardados para convites que o jogador ainda não respondeu.
static func _guardados(w: GameWorld, ev: FightEvent) -> int:
	return w.offers.filter(func(o: Dictionary) -> bool: return bool(o.get("dwcs", false)) and int(o.get("event", -1)) == ev.id and not bool(o.get("substituto", false))).size()


## As cartelas das próximas semanas. Quem é do jogador entra por convite (`Promotions.dwcs_offer`).
static func book(w: GameWorld) -> void:
	var nights := Calendar.open_events(w, 1, w.week + 2, w.week + ANTES).filter(func(ev: FightEvent) -> bool: return ev.kind == "dwcs")
	if nights.is_empty():
		return
	var pool := {}
	for f: Fighter in w.fighters.values():
		if f.retired or w.is_user_fighter(f) or not f.injury.is_empty() or not Promotions.dwcs_eligible(w, f):
			continue
		if not pool.has(f.division):
			pool[f.division] = []
		(pool[f.division] as Array).append([nota(w, f), f])
	for ev: FightEvent in nights:
		_cartela(w, ev, pool)


static func _cartela(w: GameWorld, ev: FightEvent, pool: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, ev.id, "cartela"])
	var used := {}
	for bid: int in ev.bouts:
		var b := w.bout(bid)
		if b != null:
			used[b.division] = true
	var divs: Array = pool.keys()
	divs.sort()
	var room := ev.slots - _guardados(w, ev)
	for turn in 2:
		# Uma luta por categoria. Só repete o peso quando falta gente nos outros.
		var open := divs.filter(func(d: String) -> bool: return turn == 1 or not used.has(d))
		while ev.bouts.size() < room and not open.is_empty():
			var ws: Array = open.map(func(d: String) -> float: return float(PESO.get(d, 6.0)) * (1.0 + 0.4 * minf(2.0, Promotions.openings(w, d))))
			var div: String = open[maxi(0, RngUtil.weighted_index(r, ws))]
			open.erase(div)
			var pair := _dupla(w, ev, pool[div])
			if pair.is_empty():
				continue
			_olheiros(w, ev, pair)
			Matchmaker.make_bout(w, ev, pair[0], pair[1], false, ev.bouts.is_empty())
			used[div] = true


## Metade das vagas de verdade é de invictos, e quase nenhum deles passou por uma liga conhecida. Quando a noite está curta de
## invictos, os olheiros trazem um nome novo para o lugar de quem já perdeu.
static func _olheiros(w: GameWorld, ev: FightEvent, pair: Array) -> void:
	var clean := 0
	var have: Array = pair.duplicate()
	for bid: int in ev.bouts:
		var b := w.bout(bid)
		if b != null:
			have.append_array([w.fighter(b.a), w.fighter(b.b)])
	for f: Fighter in have:
		clean += int(f != null and int(f.record.l) == 0)
	var want := 0.5 * have.size() + 1.6 * (_sorte(w, [ev.id, ev.bouts.size(), "olheiros"]) - 0.5)
	if clean >= want - 0.5:
		return
	# Sai quem perdeu mais; quem voltou para tentar de novo fica.
	var out := -1
	for i in 2:
		var f: Fighter = pair[i]
		if int(f.record.l) > 0 and not volta(w, f) and (out < 0 or int(f.record.l) > int((pair[out] as Fighter).record.l)):
			out = i
	if out >= 0:
		var stay: Fighter = pair[1 - out]
		pair[out] = Development.achado(w, stay.division, stay.level() + w.rng.randfn(0.0, 2.2))


## Dois nomes que os casamenteiros querem ver, um contra o outro: perto em nível, para ninguém ser comida de ninguém.
static func _dupla(w: GameWorld, ev: FightEvent, rows: Array) -> Array:
	var free: Array = []
	for row: Array in rows:
		var f: Fighter = row[1]
		# Cada nome fica pronto numa noite da temporada: a primeira terça não leva todos os invictos do ano.
		if _sorte(w, [temporada(ev.week), f.id, "quando"]) < 0.25 + 0.085 * float(noite(ev.week)) and Matchmaker.can_fight_on(w, f, ev.week):
			free.append([float(row[0]) + 7.0 * _sorte(w, [ev.id, f.id, "nome"]), f])
	if free.size() < 2:
		return []
	free.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]) if a[0] != b[0] else (a[1] as Fighter).id < (b[1] as Fighter).id)
	var fa: Fighter = free[0][1]
	var best: Fighter = null
	var best_d := INF
	for n in range(1, mini(free.size(), 40)):
		var fb: Fighter = free[n][1]
		var d := float(free[0][0]) - float(free[n][0]) + 1.1 * maxf(0.0, absf(fa.level() - fb.level()) - 2.0)
		if d < best_d and Matchmaker.can_face(w, fa, fb):
			best_d = d
			best = fb
	return [fa, best] if best != null else []


## O convite para o atleta do jogador: uma noite com vaga e o rival mais perto dele. A proposta guarda o lugar até a resposta.
static func convite(w: GameWorld, f: Fighter) -> Dictionary:
	if not quer(w, f):
		return {}
	for ev: FightEvent in Calendar.open_events(w, 1, maxi(w.week + 3, Matchmaker.free_from(w, f)), w.week + Calendar.AHEAD):
		if ev.kind != "dwcs" or ev.bouts.size() + _guardados(w, ev) >= ev.slots:
			continue
		var best: Fighter = null
		var best_d := INF
		for row: Array in lista(w, f.division):
			var o: Fighter = row[1]
			if o.id == f.id or w.is_user_fighter(o) or not o.injury.is_empty() or not Matchmaker.can_fight_on(w, o, ev.week) or not Matchmaker.can_face(w, f, o):
				continue
			var d := absf(o.level() - f.level()) - 0.15 * float(row[0])
			if d < best_d:
				best_d = d
				best = o
		if best != null:
			return _proposta(w, f, best, ev, w.week + 2)
	return {}


static func _proposta(w: GameWorld, f: Fighter, o: Fighter, ev: FightEvent, until: int) -> Dictionary:
	var p := Matchmaker.purse(w, f, 1, false)
	return {"id": w.new_id(), "fighter": f.id, "opp": o.id, "event": ev.id, "week": ev.week, "rounds": 3, "show": float(p["show"]), "win": float(p["win"]), "expires": until,
		"kind": "proposta", "dwcs": true}


static func _sorte(w: GameWorld, salt: Array) -> float:
	return float(absi(hash([w.seed, salt])) % 1000) / 1000.0


## Alguém saiu: entra quem topa com poucos dias de aviso, às vezes na semana da luta. Devolve true se a luta foi salva.
static func replace(w: GameWorld, b: Bout, out_id: int) -> bool:
	var ev := w.event(b.event_id)
	var stay := w.fighter(b.other(out_id))
	if ev == null or ev.done or not b.has(out_id) or stay == null or stay.retired:
		return false
	var left := ev.week - w.week
	if left < 0 or left > 8:
		return false
	var best: Fighter = null
	var best_d := INF
	for f: Fighter in w.in_division(b.division):
		if f.id in [stay.id, out_id] or not f.injury.is_empty() or not Promotions.dwcs_eligible(w, f) or (w.is_user_fighter(f) and (left < 1 or w.is_user_fighter(stay))):
			continue
		if not Matchmaker.can_fight_on(w, f, ev.week) or not Matchmaker.can_face(w, stay, f):
			continue
		# Quem aceita em cima da hora costuma ser um degrau abaixo, e quem está perto chega primeiro.
		var d := absf(f.level() - (stay.level() - 2.0)) - 0.08 * nota(w, f) + (2.5 if left < 2 and f.nation != ev.nation else 0.0) + 2.0 * _sorte(w, [b.id, f.id, "chama"])
		if d < best_d:
			best_d = d
			best = f
	if best == null or best_d > 14.0:
		return false
	if w.is_user_fighter(best):
		# O telefone toca: a chance é dele, com os dias que faltam. A luta volta ao card se ele topar.
		var call := _proposta(w, best, stay, ev, w.week + 1)
		call["substituto"] = true
		w.offers.append(call)
		return false
	b.status = "marcada"
	if b.a == out_id:
		b.a = best.id
	else:
		b.b = best.id
	best.bout_id = b.id
	SemanaLuta.troca(b, best.id)
	b.purse_a = Matchmaker.purse(w, w.fighter(b.a), 1, false)
	b.purse_b = Matchmaker.purse(w, w.fighter(b.b), 1, false)
	if w.is_user_fighter(stay):
		w.add_news("contrato", I18n.t("%s entra em cima da hora e enfrenta %s %s.") % [best.display_name(), stay.display_name(), Pauta.at(ev.name)], [best.id, stay.id], true)
	return true


# --- O fim da noite --------------------------------------------------------------------------

## A última noite em que um atleta do jogador lutou e cujos contratos ele ainda não viu sair, ou null.
static func para_ver(w: GameWorld) -> FightEvent:
	for f: Fighter in w.user_fighters():
		var mark: Dictionary = f.vida.get("dwcs", {})
		if mark.is_empty() or w.week - int(mark.w) > 1:
			continue
		for ev: FightEvent in Calendar.events_in_week(w, int(mark.w)):
			if ev.kind == "dwcs" and fechada(w, ev) and int(ev.report.get("cs_v", 0)) == 0 and Card.bouts(w, ev).any(func(b: Bout) -> bool: return b.has(f.id)):
				return ev
	return null


static func fechada(w: GameWorld, ev: FightEvent) -> bool:
	for bid: int in ev.bouts:
		var b := w.bout(bid)
		if b != null and b.result.has("contrato"):
			return true
	return false


## Fecha a noite uma vez: corre as lutas que faltam, decide todo mundo junto e anota em cada luta. Com a luta do jogador ainda
## por fazer não há o que decidir, a não ser na virada da semana (`late`).
static func close(w: GameWorld, ev: FightEvent, late := false) -> void:
	if ev == null or ev.kind != "dwcs" or fechada(w, ev) or not Promotions.ready(w):
		return
	for bid: int in ev.bouts.duplicate():
		var b := w.bout(bid)
		if b == null or b.status != "marcada":
			continue
		if w.is_user_fighter(w.fighter(b.a)) or w.is_user_fighter(w.fighter(b.b)):
			if not late:
				return
			continue
		Career.weigh_in(w, b)
		Career.simulate(w, b)
	var rows := _le(w, ev)
	if rows.is_empty():
		return
	_escolhe(w, rows)
	var turn := 0
	var said := {}
	for row: Dictionary in _anuncio(rows):
		var b: Bout = row.b
		var f: Fighter = row.f
		if not b.result.has("contrato"):
			b.result["contrato"] = {}
		var entry := {"ok": bool(row.ok), "why": String(row.why), "say": _fala(w, b, f, row, said), "back": bool(row.back), "like": snappedf(float(row.like), 0.01), "n": turn}
		if manda(w):
			entry["pend"] = true
			entry["sug"] = bool(row.ok)
		b.result.contrato[str(f.id)] = entry
		turn += 1
	if not manda(w):
		_cumpre(w, ev)


## O que o presidente anotou de cada um: {"b", "f", "won", "fin", "like", "why", "ok", "back"}.
static func _le(w: GameWorld, ev: FightEvent) -> Array:
	var rows: Array = []
	for b: Bout in Card.bouts(w, ev):
		if b.status != "feita" or bool(b.result.get("overturned", false)) or int(b.result.get("winner_id", -1)) < 0:
			continue
		for id: int in [int(b.result.winner_id), b.other(int(b.result.winner_id))]:
			var f := w.fighter(id)
			if f == null or f.retired:
				continue
			rows.append(_gosta(w, b, f))
	return rows


static func _gosta(w: GameWorld, b: Bout, f: Fighter) -> Dictionary:
	var side := 0 if f.id == b.a else 1
	var o := w.fighter(b.other(f.id))
	var won := int(b.result.get("winner_id", -1)) == f.id
	var method := String(b.result.get("method", "DEC"))
	var fin := method in ["KO", "TKO", "FIN"]
	var rnd := int(b.result.get("round", b.rounds))
	var mins := maxf(0.5, (rnd - 1) * 5.0 + float(b.result.get("time", 300.0)) / 60.0)
	var stats: Array = b.result.get("stats", [{}, {}])
	var me: Dictionary = stats[side] if stats.size() == 2 else {}
	var op: Dictionary = stats[1 - side] if stats.size() == 2 else {}
	var land := float(me.get("sig_land", 0)) / mins
	var both := land + float(op.get("sig_land", 0)) / mins
	var ctrl := float(me.get("ctrl", 0.0)) / (mins * 60.0)
	var falls := float(me.get("kd", 0))
	var locks := float(me.get("sub_lock", 0))
	var age := w.age_of(f)
	# Vantagem de nível de antes da luta: negativa para quem entrou como azarão.
	var edge := float(b.result.get("edge", 0.0)) * (1.0 if side == 0 else -1.0)
	var split := String(b.result.get("detail", "")).contains("dividida") or String(b.result.get("detail", "")).contains("major")
	var fouls := 0
	for row: Array in b.result.get("fouls", []):
		fouls += int(row[4]) if int(row[2]) == side else 0
	var missed: bool = f.id in (b.weigh.get("missed", []) as Array)
	var pace := clampf((both - RITMO.x) / RITMO.y, -1.2, 1.4) * RITMO.z
	var hurt := minf(0.22, 0.10 * falls + 0.035 * locks + 0.012 * float(me.get("hurt", 0)))
	var hold := 0.30 * smoothstep(0.34, 0.68, ctrl) * (1.0 - smoothstep(3.2, 5.6, land)) * (1.0 - minf(1.0, falls + 0.4 * locks))
	var young := 0.07 if age <= 23 else (0.03 if age <= 25 else (-0.04 if age >= 32 else 0.0))
	var upset := clampf(-edge / 900.0, 0.0, 0.12)
	var parts := {}
	var like := 0.0
	if won and fin:
		like = BASE_FIM + (0.04 if rnd == 1 else 0.0) + 0.5 * upset + 0.5 * young
		parts = {"nocaute": 1.0 if method != "FIN" else 0.0, "finalizacao": 1.0 if method == "FIN" else 0.0, "relampago": 1.2 if rnd == 1 and mins <= 1.5 else 0.0}
	elif won:
		like = BASE + pace + hurt - hold + young + upset + (0.03 if int(f.record.l) == 0 else 0.0) - (0.04 if split else 0.0)
		like += 0.04 if Promotions.openings(w, f.division) > 0 else 0.0
		parts = {"violencia": hurt, "ritmo": pace, "zebra": upset, "jovem": young, "dominio": 0.05 if not split and ctrl + land * 0.06 > 0.5 else 0.01}
	else:
		like = BASE_DERROTA + maxf(0.0, pace) * 1.5 + hurt * 0.9 + maxf(0.0, young) + (0.14 if split else 0.0) + 0.6 * upset
		like -= 0.5 if fin else 0.0
		parts = {"guerra": 1.0}
	like -= (0.42 if missed else 0.0) + 0.38 * mini(1, fouls)
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, b.id, f.id, "contrato"])
	like = clampf(like + r.randfn(0.0, CHIADO), 0.0, 1.0)
	var against := {"balanca": 0.42 if missed else 0.0, "falta": 0.38 * mini(1, fouls), "controle": hold, "morna": maxf(0.0, -pace), "parelha": 0.05 if split else 0.0, "quase": 0.02}
	return {"b": b, "f": f, "o": o, "won": won, "fin": won and fin, "like": like, "parts": parts, "against": against, "roll": r.randf(), "ok": false, "back": false, "why": ""}


## Todo mundo junto, como na mesa: quem ele quis, o quarto nome de uma noite morna e o perdedor que ninguém deixa ir embora.
static func _escolhe(w: GameWorld, rows: Array) -> void:
	var inside := 0
	for row: Dictionary in rows:
		if bool(row.won) and float(row.like) >= 0.5:
			row.ok = true
			row.why = _maior(row.parts)
			inside += 1
	if inside < 4:
		var near: Dictionary = {}
		for row: Dictionary in rows:
			if bool(row.won) and not bool(row.ok) and float(row.like) >= QUARTO and (near.is_empty() or float(row.like) > float(near.like)):
				near = row
		if not near.is_empty():
			near.ok = true
			near.why = "noite"
			near.like = 0.5
	for row: Dictionary in rows:
		if bool(row.won) or float(row.like) < 0.5:
			continue
		for other: Dictionary in rows:
			if other.b == row.b and bool(other.won) and bool(other.ok):
				row.ok = true
				row.why = "guerra"
	for row: Dictionary in rows:
		if bool(row.ok):
			continue
		if bool(row.won):
			row.why = _maior(row.against)
			row.back = float(row.roll) < 0.75
		else:
			row.why = "perdeu"
			var f: Fighter = row.f
			row.back = float(row.roll) < (0.55 if w.age_of(f) <= 25 else 0.35) + 0.3 * float(row.like)


static func _maior(parts: Dictionary) -> String:
	var best := ""
	for k: String in parts:
		if best == "" or float(parts[k]) > float(parts[best]):
			best = k
	return best


## A ordem dos nomes: as lutas como foram, o vencedor de cada uma, e por último o perdedor que ganha o contrato. Quem perdeu e não
## fica não é chamado: entra depois de todos.
static func _anuncio(rows: Array) -> Array:
	var wins := rows.filter(func(r: Dictionary) -> bool: return bool(r.won))
	var lost := rows.filter(func(r: Dictionary) -> bool: return not bool(r.won) and bool(r.ok))
	var rest := rows.filter(func(r: Dictionary) -> bool: return not bool(r.won) and not bool(r.ok))
	return wins + lost + rest


## Os nomes que o presidente diz, do primeiro ao último.
static func order(w: GameWorld, ev: FightEvent) -> Array:
	var out: Array = []
	for bid: int in ev.bouts:
		var b := w.bout(bid)
		if b == null:
			continue
		var notes: Dictionary = b.result.get("contrato", {})
		for id: String in notes:
			if bool(notes[id].ok) or int(id) == int(b.result.get("winner_id", -1)):
				out.append([int(notes[id].n), int(id)])
	out.sort()
	return out.map(func(x: Array) -> int: return int(x[1]))


static func nota_de(b: Bout, fid: int) -> Dictionary:
	return (b.result.get("contrato", {}) as Dictionary).get(str(fid), {}) if b != null else {}


# --- Depois do sim e do não ------------------------------------------------------------------

static func _cumpre(w: GameWorld, ev: FightEvent) -> void:
	var inside: Array = []
	for bid: int in ev.bouts:
		var b := w.bout(bid)
		if b == null or not b.result.has("contrato"):
			continue
		for id: String in b.result.contrato:
			var note: Dictionary = b.result.contrato[id]
			var f := w.fighter(int(id))
			if f == null:
				continue
			note.erase("pend")
			_lembra(w, ev, b, f, note)
			if not bool(note.ok):
				continue
			if w.is_user_fighter(f):
				note["next"] = estreia(w, f)
				# No modo atleta a cena da noite faz o convite e chama `sign` ou `refuse`.
				if w.role != "atleta":
					Promotions._offer(w, f, "dwcs")
				continue
			note["next"] = ContenderSeries.sign(w, f)
			inside.append([f, b])
	_noticia(w, ev, inside)


## O que fica na memória de cada um, para o convite seguinte e para a história dele.
static func _lembra(w: GameWorld, _ev: FightEvent, b: Bout, f: Fighter, note: Dictionary) -> void:
	f.vida["dwcs"] = {"s": temporada(w.week), "w": w.week, "r": "V" if int(b.result.get("winner_id", -1)) == f.id else "D", "ok": bool(note.ok), "why": String(note.why),
		"back": bool(note.back), "o": b.other(f.id), "v": int((f.vida.get("dwcs", {}) as Dictionary).get("v", 0)) + 1}


## Assina. Devolve {"week", "city"} da estreia combinada, ou vazio quando ela ainda não tem data.
static func sign(w: GameWorld, f: Fighter) -> Dictionary:
	if f == null or Promotions.on_roster(w, f):
		return {}
	Promotions.sign_up(w, f, "dwcs", Promotions.CONTRACT, w.is_user_fighter(f) or w.is_followed(f))
	if not Promotions.on_roster(w, f) or w.is_president():
		return {}
	var at := estreia(w, f)
	if not at.is_empty():
		f.promo["deb"] = int(at.week)
	return at


static func refuse(w: GameWorld, f: Fighter) -> void:
	if f != null and not Promotions.on_roster(w, f):
		f.promo["decl"] = w.week


## A noite da estreia. Metade dos que assinaram nas temporadas 8 e 9 estreou entre 19 e 31 semanas depois, com a metade em 26. Quem
## saiu machucado espera mais, e a organização prefere a noite no país dele.
static func estreia(w: GameWorld, f: Fighter) -> Dictionary:
	if not Calendar.ufc_calendar(w):
		return {}
	var wait := 16 + absi(hash([w.seed, f.id, w.week, "estreia"])) % 21
	if w.role == "atleta" and w.is_user_fighter(f):
		wait = 9 + wait % 6 # O jogador espera um camp, não meio ano: a estreia rápida também acontece.
	var at := maxi(w.week + wait, Matchmaker.free_from(w, f))
	var best := {}
	var best_d := INF
	for wk in range(maxi(w.week + 3, at - 4), at + 6):
		var night := Calendar.noite(w, wk)
		if night.is_empty():
			continue
		var d := absf(float(wk - at)) - (5.0 if String(night.nation) == f.nation and f.nation != "USA" else 0.0)
		if d < best_d:
			best_d = d
			best = {"week": wk, "city": String(night.city)}
	return best


static func _noticia(w: GameWorld, ev: FightEvent, inside: Array) -> void:
	if inside.is_empty():
		return
	var names := Pauta.list(inside.map(func(x: Array) -> String: return (x[0] as Fighter).display_name()))
	var text: String
	if inside.size() == 1:
		text = I18n.t("%s é o único contrato da noite %s.") % [names, Pauta.at(ev.name)]
	else:
		text = I18n.t("%s assinam com o %s depois da noite de %s.") % [names, Promotions.top_name(), ev.name]
	for x: Array in inside:
		var b: Bout = x[1]
		var f: Fighter = x[0]
		if int(b.result.get("winner_id", -1)) != f.id:
			text += " " + I18n.t("%s perdeu e levou o contrato mesmo assim: a luta foi boa demais.") % f.short_name()
			break
	w.add_news("contrato", text, inside.map(func(x: Array) -> int: return (x[0] as Fighter).id))


# --- O presidente é o jogador ----------------------------------------------------------------

## A noite que espera a decisão do presidente, ou null.
static func pendente(w: GameWorld) -> FightEvent:
	if not manda(w):
		return null
	for ev: FightEvent in w.events.values():
		if ev.kind != "dwcs" or not ev.done or w.week - ev.week > 2:
			continue
		for bid: int in ev.bouts:
			for note: Dictionary in ((w.bout(bid).result if w.bout(bid) != null else {}).get("contrato", {}) as Dictionary).values():
				if bool(note.get("pend", false)):
					return ev
	return null


## O jogador dá ou tira o contrato de um nome. Nada vale até `fecha`.
static func marca(b: Bout, fid: int, ok: bool) -> void:
	var note := nota_de(b, fid)
	if bool(note.get("pend", false)):
		note["ok"] = ok


static func fecha(w: GameWorld, ev: FightEvent) -> void:
	if ev != null and manda(w):
		_cumpre(w, ev)


## O presidente deixou a semana andar: vale o que o assistente sugeriu e o que ele já tinha marcado.
static func resolve_default(w: GameWorld) -> void:
	for n in 3:
		var ev := pendente(w)
		if ev == null:
			return
		fecha(w, ev)


# --- O que ele diz ---------------------------------------------------------------------------

## {ele|ela} concorda com quem é chamado; %d é a idade.
const DIZ := {
	"nocaute": ["Foi para isso que eu vim. {Ele|Ela} está dentro.", "Quem apaga alguém assim não volta para casa sem contrato.", "Nem precisei conversar com ninguém. Contrato."],
	"relampago": ["Fui buscar uma água e perdi a luta. Contrato.", "Menos de dois minutos. O que mais eu posso pedir?"],
	"finalizacao": ["Foi buscar o fim e achou. Bem-vind{o|a}.", "Acabou a luta, ganhou o emprego.", "Quero ver esse chão num sábado. Está dentro."],
	"violencia": ["Não acabou a luta, mas não foi por falta de tentar. Está dentro.", "Derrubou, foi atrás e derrubou de novo. Assina."],
	"ritmo": ["Quinze minutos sem tirar o pé. Isso ninguém ensina. Está dentro.", "Olha a quantidade de golpe. Quero {ele|ela} aqui."],
	"zebra": ["Ninguém me avisou que {ele|ela} ia ganhar. Agora eu sei o nome.", "Entrou para perder e sai com contrato."],
	"jovem": ["%d anos. Imagina daqui a três. Está dentro.", "%d anos e luta assim. Quero que cresça aqui."],
	"dominio": ["Mandou na luta do começo ao fim. Está pront{o|a}.", "Não deu chance nenhuma. Contrato."],
	"noite": ["Fiquei na dúvida até agora. Vai, assina.", "Os meus casamenteiros insistiram, e eu confio neles."],
	"guerra": ["Perdeu a luta e ganhou o emprego. Quero os dois.", "Depois disso eu não deixo {ele|ela} lutar em outro lugar.", "Não me façam escolher. Os dois."],
	"morna": ["Ganhou, mas não me tirou da cadeira. Hoje não.", "A luta pedia mais, e {ele|ela} tinha mais para dar. Hoje não."],
	"controle": ["Segurou a luta inteira e não machucou ninguém. Aqui eu preciso de mais.", "Esse grappling eu respeito. Mas tem que procurar o fim."],
	"parelha": ["Eu vi a luta do outro lado. Ganha mais uma e volta.", "Luta boa, e para mim não teve vencedor. Hoje não."],
	"balanca": ["Contrato também se ganha na balança. Hoje não.", "Não bateu o peso. Comigo isso custa a vaga."],
	"falta": ["Com ponto descontado fica difícil. Volta limp{o|a}.", "Ganhou, mas as faltas pesaram. Hoje não."],
	"quase": ["Está perto. Mais uma vitória lá fora e a gente conversa.", "Gostei, mas ainda é cedo. Quero ver {ele|ela} de novo."],
	"perdeu": ["Tem coisa boa ali. Quero ver {ele|ela} de novo.", "Não foi hoje. A porta fica aberta."],
}


## O que pesou, em duas ou três palavras: a anotação do assistente para o presidente.
const PESOU := {"nocaute": "Nocaute", "relampago": "Nocaute relâmpago", "finalizacao": "Finalização", "violencia": "Foi para acabar", "ritmo": "Ritmo alto", "zebra": "Zebra",
	"jovem": "Muito jovem", "dominio": "Dominou", "noite": "No limite", "guerra": "Lutão, mesmo perdendo", "morna": "Luta morna", "controle": "Só controle", "parelha": "Juízes divididos",
	"balanca": "Falhou na balança", "falta": "Ponto descontado", "quase": "Ficou no quase", "perdeu": "Perdeu"}


static func pesou(note: Dictionary) -> String:
	# A etiqueta é do que aconteceu na luta: não muda quando o presidente decide o contrário.
	return I18n.t(String(PESOU.get(String(note.get("why", "")), "")))


## Como o atleta recebe a resposta quando quem decide é o jogador.
const REAGE := {"sim": ["Caiu de joelhos ali mesmo.", "Abraçou o técnico e não soltou mais.", "Pediu o telefone e ligou para casa.", "Olhou para cima e agradeceu baixinho.", "Ainda não acreditou. Perguntou duas vezes."],
	"nao": ["Agradeceu a chance e prometeu voltar.", "Saiu em silêncio, com a equipe ao lado.", "Apertou a sua mão e perguntou o que faltou.", "Disse que volta no ano que vem."]}


static func reage(w: GameWorld, b: Bout, fid: int) -> String:
	var lines: Array = REAGE["sim" if bool(nota_de(b, fid).get("ok", false)) else "nao"]
	return I18n.t(String(lines[absi(hash([w.seed, b.id, fid, "reage"])) % lines.size()]))


static func _fala(w: GameWorld, b: Bout, f: Fighter, row: Dictionary, said: Dictionary) -> String:
	if String(row.why) == "perdeu" and not bool(row.back):
		return ""
	var lines: Array = DIZ.get(String(row.why), [])
	if lines.is_empty():
		return ""
	# Na mesma noite ele não repete a frase enquanto houver outra para o mesmo motivo.
	var at := absi(hash([w.seed, b.id, f.id, "fala"])) % lines.size()
	for n in lines.size():
		if not said.has(lines[at]):
			break
		at = (at + 1) % lines.size()
	said[lines[at]] = true
	var line := Pauta.g(f, I18n.t(String(lines[at])))
	return line % w.age_of(f) if line.contains("%d") else line
