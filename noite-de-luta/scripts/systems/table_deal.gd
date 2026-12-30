extends RefCounted
## O que o presidente decide à mesa durante a própria noite (`FightMoments.table`) e o que isso cobra
## quando a luta acaba: o bônus prometido, a multa, a saúde de quem seguiu machucado, a disputa
## anunciada no ar e a revanche do campeão que caiu. A luta simulada, sem ninguém à mesa, não passa
## por aqui.

const BONUS := 50000.0


## O presidente está à mesa desta luta?
static func presides(w: GameWorld, ev: FightEvent) -> bool:
	return w.is_president() and ev != null and ev.tier == 2 and not ev.closed


## Até que posição do ranking os dois precisam estar para a disputa ser anunciada durante a luta.
const SHOT_RANK := 12


## O que a mesa precisa saber da luta: o lado do campeão que defende, quem está na vez, se quem
## vencer pode ganhar a disputa, o bônus e as bolsas.
static func info(w: GameWorld, b: Bout) -> Dictionary:
	var champ := -1
	if b.title and b.title_for < 0:
		var holder := int(w.champions.get(b.division, -1))
		champ = 0 if holder == b.a else (1 if holder == b.b else -1)
	var next := w.fighter(Org.Eliminators.priority(w, b.division)) if w.support.has(Org.Eliminators.KEY) else null
	if next != null and b.has(next.id):
		next = null
	var shot := not b.title and not b.interim and b.belt == "" and b.lg == "" and Promotions.has_division(w, b.division) \
		and not Org.Eliminators.active(w, b.division)
	for fid: int in [b.a, b.b]:
		var f := w.fighter(fid)
		shot = shot and f.division == b.division and w.rank_of(f) >= 1 and w.rank_of(f) <= SHOT_RANK
	return {"champ": champ, "bonus": BONUS, "next": next.short_name() if next != null else "", "next_id": next.id if next != null else -1,
		"shot": shot, "purses": [float(b.purse_a.get("show", 0.0)), float(b.purse_b.get("show", 0.0))]}


## Cobra ou paga cada decisão. Devolve [[decisão, o que deu, tom]] para a tela do resultado.
## `deals`: linhas de `FightScreen._decided` ([round, tempo, situação, escolha, tom, texto, rótulo, lado, parou]).
static func settle(w: GameWorld, b: Bout, deals: Array, desk: Dictionary) -> Array:
	var out: Array = []
	var t := w.user_team()
	var method := String(b.result.get("method", ""))
	var winner := w.fighter(int(b.result.get("winner_id", -1)))
	var early := method in ["KO", "TKO", "FIN"]
	for d: Array in deals:
		var side := int(d[7]) if d.size() > 7 else -1
		var f := w.fighter(b.a if side == 0 else b.b) if side >= 0 else null
		var text := ""
		var tone := 0
		match String(d[3]):
			"bonus":
				if early and winner != null:
					if t != null:
						t.add_money(w.week, "Bônus prometido à mesa: %s" % winner.short_name(), -BONUS)
					Fortuna.earn(w, winner, BONUS)
					Fame.add(w, winner, 3.0)
					Morale.bump(w, winner, 4.0, "Bônus prometido à mesa")
					Season.nudge(w, 0.6, "Luta morna que virou nocaute" if method != "FIN" else "Luta morna que virou finalização")
					text = I18n.t("%s levou %s.") % [winner.short_name(), Fmt.money(BONUS)]
					tone = 1
				else:
					text = I18n.t("Foi à decisão. Ninguém levou.")
			"nada":
				if early:
					text = I18n.t("A luta esquentou sozinha.")
					tone = 1
				else:
					Season.nudge(w, -0.8, "Luta morna: %s e %s" % [w.fighter(b.a).short_name(), w.fighter(b.b).short_name()])
					text = I18n.t("Vaias até o fim. Os sócios notaram.")
					tone = -1
			"premiar":
				if t != null:
					t.add_money(w.week, "Bônus no ar: %s e %s" % [w.fighter(b.a).short_name(), w.fighter(b.b).short_name()], -2.0 * BONUS)
				for each: Fighter in [w.fighter(b.a), w.fighter(b.b)]:
					Fortuna.earn(w, each, BONUS)
					Fame.add(w, each, 2.0)
					Morale.bump(w, each, 5.0, "Bônus anunciado no ar")
				Season.nudge(w, 0.8, "Bônus no ar para %s e %s" % [w.fighter(b.a).short_name(), w.fighter(b.b).short_name()])
				text = I18n.t("%s para cada um.") % Fmt.money(BONUS)
				tone = 1
			"esperar":
				text = I18n.t("O bônus da noite segue em jogo.")
			"multar":
				if f != null:
					var fine := 0.1 * float((desk.get("purses", [0.0, 0.0]) as Array)[side])
					if t != null:
						t.add_money(w.week, "Multa por faltas: %s" % f.short_name(), fine)
					Morale.bump(w, f, -7.0, "Multado por faltas" if not f.is_female() else "Multada por faltas")
					Season.nudge(w, 0.4, "%s multado por faltas" % f.short_name() if not f.is_female() else "%s multada por faltas" % f.short_name())
					text = I18n.t("%s descontados. %s não gostou.") % [Fmt.money(fine), f.short_name()]
			"arbitro":
				if f != null:
					var hit := w.fighter(b.b if side == 0 else b.a)
					Morale.bump(w, hit, -5.0, "A liga não puniu as faltas")
					text = I18n.t("%s cobrou punição da liga.") % hit.short_name()
					tone = -1
			"anunciar":
				if winner == null:
					text = I18n.t("Sem vencedor, a promessa caiu.")
				else:
					Org.Eliminators.promise(w, b)
					Fame.add(w, winner, 2.0)
					Season.nudge(w, 0.8, "Disputa anunciada no ar para %s" % winner.short_name())
					text = I18n.t("%s disputa o cinturão até %s.") % [winner.short_name(), GameWorld.week_short(b.week + Org.Eliminators.WEEKS)]
					tone = 1
			"calar":
				if winner != null:
					text = I18n.t("%s segue na fila com os outros.") % winner.short_name()
			"medico":
				if d.size() > 8 and bool(d[8]) and f != null:
					if b.main_event or b.title:
						Season.nudge(w, -0.8, "O médico parou a luta principal")
					Morale.bump(w, f, -3.0, "O médico parou a luta")
					text = I18n.t("Luta encerrada. %s fora por %s.") % [f.short_name(), _weeks(f)]
				elif f != null:
					var rival := w.fighter(b.b if side == 0 else b.a)
					Morale.bump(w, rival, -3.0, "A pausa do médico salvou o rival" if not f.is_female() else "A pausa do médico salvou a rival")
					text = I18n.t("Tudo certo. A luta seguiu e %s reclamou.") % rival.short_name()
			"seguir":
				if f != null:
					f.suspension = maxi(f.suspension, 4) + 3
					if winner == f:
						Fame.add(w, f, 2.0)
						Season.nudge(w, 0.6, "Vitória na raça de %s" % f.short_name())
						tone = 1
					else:
						Season.nudge(w, -1.0, "Ninguém protegeu %s" % f.short_name())
						Morale.bump(w, f, -4.0, "Ninguém parou a luta")
						tone = -1
					text = I18n.t("%s fora por %s.") % [f.short_name(), _weeks(f)]
			"revanche", "abrir":
				if f == null:
					continue
				var fell := winner != null and winner != f
				if not fell:
					text = I18n.t("%s manteve o cinturão.") % f.short_name()
				elif String(d[3]) == "abrir":
					Morale.bump(w, f, -7.0, "A liga negou a revanche")
					text = I18n.t("%s cobra uma revanche.") % f.short_name()
					tone = -1
				else:
					_jump_queue(w, b, f, desk)
					Org.Eliminators.rematch(w, b, f)
					Morale.bump(w, f, 5.0, "Revanche prometida")
					text = I18n.t("Revanche até %s.") % GameWorld.week_short(b.week + Org.Eliminators.WEEKS)
					tone = 1
		if text != "":
			out.append([String(d[6]), text, tone])
	return out


static func _weeks(f: Fighter) -> String:
	return Fmt.plural(f.suspension, "semana", "semanas")


## Quem esperava a vez perde o lugar: o dono da prioridade cobra mais do que o próximo do ranking.
static func _jump_queue(w: GameWorld, b: Bout, f: Fighter, desk: Dictionary) -> void:
	var owed := w.fighter(int(desk.get("next_id", -1)))
	if owed != null and owed != f:
		Season.nudge(w, -1.0, "%s perdeu a vez prometida" % owed.short_name())
		Morale.bump(w, owed, -10.0, "Perdeu a vez prometida")
		return
	for other: Fighter in Rankings.title_queue(w, b.division, 3):
		if other != f and not b.has(other.id):
			Morale.bump(w, other, -5.0, "Furaram a fila do cinturão")
			return
