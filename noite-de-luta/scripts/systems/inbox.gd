class_name Inbox
extends RefCounted
## Caixa de entrada: o que espera uma decisão do jogador e o que aconteceu com a equipe dele.
##
## Duas coisas moram aqui (`GameWorld.inbox`):
## - **pendências**: nascem do estado do mundo (`_manager`, `_president`): proposta na mesa,
##   lutador infeliz, contrato no fim, imprevisto da semana da luta, card incompleto, contrato de
##   TV. Cada uma tem uma chave; `scan` cria a mensagem quando a condição aparece, atualiza o
##   texto enquanto ela dura e fecha a mensagem quando a condição some. Nada disso usa sorteio.
## - **avisos**: as notícias que dizem respeito ao jogador (`_import_news`), já fechados.
##
## Estados (`st`): ABERTA (espera o jogador), VISTA (ele já mexeu; a condição continua, mas não
## cobra de novo) e FECHADA. A ação de cada mensagem (`act` + `arg`) é executada pela interface
## (`InboxKit`).

const Commitments := preload("res://scripts/systems/rival_commitments.gd")

const OPEN := 0
const HANDLED := 1
const CLOSED := 2
const MAX := 90
## Semanas parado a partir das quais o lutador sem luta vira pendência.
const IDLE_WEEKS := 12
## Noites da liga a até tantas semanas entram como "card incompleto".
const CARD_WEEKS := 6
## Rotina com resposta padrão: o camp começa sozinho no padrão (em casa, sem sparring, foco pelo
## jeito do lutador, ver Camp.ensure) e o lutador livre espera a próxima proposta. Entram como
## aviso, não como pendência: quem quiser mexe; quem não quiser segue, e o Adiantar não para.
const ROUTINE := ["camp", "livre", "plano", "rival_settle"]

const CATS := {
	"luta": "Lutas", "equipe": "Equipe", "contrato": "Contratos", "olheiro": "Olheiro", "financas": "Finanças",
	"noite": "Noites", "tv": "TV", "cinturao": "Cinturões", "temporada": "Temporada", "mundo": "Mundo",
	"decisao": "Decisões",
}
const NEWS_TITLES := {
	"equipe": "Sua academia", "organizacao": "Sua organização", "olheiro": "Relatório do olheiro", "marco": "Marco de carreira",
	"cinturao": "Cinturão", "rivalidade": "Rivalidade", "resultado": "Resultado", "tv": "Contrato de TV", "premio": "Prêmios do ano",
	"hall": "Hall da Fama", "aposentadoria": "Aposentadoria", "categoria": "Troca de categoria", "mercado": "Mercado",
	"meta": "Meta da temporada", "conquista": "Conquista", "retorno": "Retorno ao UFC", "queixa": "Cobrança em público",
}
## Notícias que já viram pendência (não repetir como aviso).
const NEWS_SKIP := ["O contrato de ", "está infeliz na equipe", "Três propostas estão na mesa", "A organização precisa decidir"]


# --- Leitura -------------------------------------------------------------------------------

## Todas, da mais nova para a mais velha.
static func all(w: GameWorld) -> Array:
	var out := w.inbox.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["wk"]) != int(b["wk"]):
			return int(a["wk"]) > int(b["wk"])
		if Inbox.is_open(a) != Inbox.is_open(b):
			return Inbox.is_open(a)
		return int(a["id"]) > int(b["id"]))
	return out


## As que esperam o jogador, da mais urgente para a menos.
static func pending(w: GameWorld) -> Array:
	var out := w.inbox.filter(func(m: Dictionary) -> bool: return bool(m.get("pend", false)) and int(m["st"]) == OPEN)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["pri"]) != int(b["pri"]):
			return int(a["pri"]) > int(b["pri"])
		return int(a["id"]) > int(b["id"]))
	return out


static func unread(w: GameWorld) -> int:
	var n := 0
	for m: Dictionary in w.inbox:
		if not bool(m.get("rd", false)):
			n += 1
	return n


static func by_id(w: GameWorld, id: int) -> Dictionary:
	for m: Dictionary in w.inbox:
		if int(m["id"]) == id:
			return m
	return {}


static func is_open(m: Dictionary) -> bool:
	return bool(m.get("pend", false)) and int(m["st"]) == OPEN


static func mark_read(m: Dictionary) -> void:
	m["rd"] = true


static func mark_all_read(w: GameWorld) -> void:
	for m: Dictionary in w.inbox:
		m["rd"] = true


## O jogador já mexeu nisto: sai das pendências, mas a condição não cria outra mensagem.
static func handle(m: Dictionary) -> void:
	m["rd"] = true
	if int(m["st"]) == OPEN:
		m["st"] = HANDLED


# --- Sincronia com o mundo -----------------------------------------------------------------

## Cria, atualiza e fecha as pendências pelo estado do mundo e importa as notícias novas.
## Devolve quantas mensagens novas entraram.
static func scan(w: GameWorld) -> int:
	if w == null or w.user_team() == null:
		return 0
	var all_conds: Array = _president(w) if w.is_president() else _manager(w)
	var conds: Array = []
	var routine: Array = []
	for c: Dictionary in all_conds:
		if String(c["key"]).get_slice(":", 0) in ROUTINE:
			routine.append(c)
		else:
			conds.append(c)
	var live := {}
	for c: Dictionary in conds:
		live[String(c["key"])] = c
	var seen := {}
	for m: Dictionary in w.inbox:
		# Aviso velho não fica cobrando leitura.
		if not bool(m.get("pend", false)) and int(m["wk"]) < w.week - 1:
			m["rd"] = true
		if not bool(m.get("pend", false)) or int(m["st"]) == CLOSED:
			continue
		var k := String(m["key"])
		if not live.has(k):
			m["st"] = CLOSED
			continue
		seen[k] = true
		var c: Dictionary = live[k]
		m["t"] = c["t"]
		m["x"] = c["x"]
		m["pri"] = c["pri"]
		m["arg"] = c["arg"]
	var added := 0
	for c: Dictionary in conds:
		if seen.has(String(c["key"])):
			continue
		_add(w, c, true)
		added += 1
	for c: Dictionary in routine:
		if seen.has(String(c["key"])) or _has_key(w, String(c["key"])):
			continue
		_add(w, c, false)
		added += 1
	added += _import_news(w)
	_trim(w)
	return added


static func _has_key(w: GameWorld, key: String) -> bool:
	for m: Dictionary in w.inbox:
		if String(m["key"]) == key:
			return true
	return false


## A pendência nova faz o Adiantar parar? Para no que tem prazo ou pesa: a luta, a decisão, o
## contrato que acabou, o lutador muito infeliz, a proposta de cinturão ou no fim do prazo (e
## o patrocínio no fim do prazo). Proposta comum, lutador parado e lembretes esperam a parada.
static func interrupts(m: Dictionary) -> bool:
	var pri := int(m.get("pri", 0))
	if String(m.get("key", "")).get_slice(":", 0) in ["offer", "patro"]:
		return pri >= 88
	return pri >= 60


static func _add(w: GameWorld, c: Dictionary, pend: bool) -> void:
	w.inbox_seq += 1
	w.inbox.append({"id": w.inbox_seq, "wk": w.week, "key": c["key"], "cat": c["cat"], "from": c["from"], "t": c["t"], "x": c["x"],
		"f": c["f"], "act": c["act"], "arg": c["arg"], "pri": c["pri"], "pend": pend, "st": OPEN if pend else CLOSED, "rd": false})


static func _c(key: String, cat: String, from: String, title: String, text: String, ids: Array, act: String, arg: Dictionary, pri: int) -> Dictionary:
	return {"key": key, "cat": cat, "from": from, "t": title, "x": text, "f": ids, "act": act, "arg": arg, "pri": pri}


static func _trim(w: GameWorld) -> void:
	var over := w.inbox.size() - MAX
	if over <= 0:
		return
	var keep: Array = []
	for m: Dictionary in w.inbox:
		if over > 0 and int(m["st"]) == CLOSED:
			over -= 1
			continue
		keep.append(m)
	w.inbox = keep


static func _org_of(ev: FightEvent) -> String:
	if ev == null:
		return "Organização"
	var n := ev.name.rstrip("0123456789 ")
	return "Matchmaker · %s" % n if n != "" else "Organização"


static func _cap(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1)


# --- Empresário ----------------------------------------------------------------------------

static func _manager(w: GameWorld) -> Array:
	var out: Array = []
	var t := w.user_team()
	var mine := w.user_fighters()
	# O que está com o assistente não espera o jogador (ver Assistant).
	var by := {}
	for a: Array in Assistant.AREAS:
		by[String(a[0])] = Assistant.on(w, String(a[0]))
	for b: Bout in Career.pending_user_bouts(w):
		if by["lutas"]:
			continue
		var ev := w.event(b.event_id)
		var f := w.fighter(b.a) if w.is_user_fighter(w.fighter(b.a)) else w.fighter(b.b)
		var o := w.fighter(b.other(f.id))
		out.append(_c("noite:%d" % b.id, "luta", _org_of(ev), "Noite de luta: %s vs %s" % [f.short_name(), o.short_name()],
			"%s, em %s. Monte o plano de luta e vá para o corner." % [ev.name if ev != null else "Evento", ev.city if ev != null else ""],
			[f.id, o.id], "fight_plan", {"bout": b.id}, 100))
	# Contender Series: os nomes saem todos juntos, depois da última luta da noite.
	var verdict := ContenderSeries.para_ver(w)
	if verdict != null:
		var mine_in: Array = mine.filter(func(f: Fighter) -> bool: return Card.bouts(w, verdict).any(func(b: Bout) -> bool: return b.has(f.id)))
		out.append(_c("contender:%d" % verdict.id, "contrato", _org_of(verdict), "Quem leva contrato?",
			I18n.t("Acabou a última luta %s. %s esperam ouvir o nome." if mine_in.size() > 1 else "Acabou a última luta %s. %s espera ouvir o nome.") % [Pauta.at(verdict.name), Pauta.list(mine_in.map(func(f: Fighter) -> String: return f.short_name()))],
			mine_in.map(func(f: Fighter) -> int: return f.id), "contender", {"id": verdict.id}, 97))
	var with_offer := {}
	var sets_done := {}
	for o: Dictionary in w.offers:
		var f := w.fighter(int(o["fighter"]))
		var opp := w.fighter(int(o["opp"]))
		var ev := w.event(int(o["event"]))
		if f == null or opp == null or by["propostas"]:
			continue
		with_offer[f.id] = true
		# Lote de caminhos (OfferRead): uma pendência só, para comparar na mesma tela.
		var sib := OfferRead.siblings(w, o)
		if sib.size() >= 2:
			var sid := int(o["set"])
			if sets_done.has(sid):
				continue
			sets_done[sid] = true
			var sleft := int(o["expires"]) - w.week
			var names: Array = sib.map(func(x: Dictionary) -> String: return w.fighter(int(x["opp"])).short_name() if w.fighter(int(x["opp"])) != null else "?")
			var stext := "Contra %s. Compare a chance, o ranking e a bolsa de cada caminho. %s" % [", ".join(names),
				"Responda nesta semana ou elas expiram." if sleft <= 0 else "Responda em até %s." % Fmt.plural(sleft, "semana", "semanas")]
			out.append(_c("offer:s%d" % sid, "luta", _org_of(ev), "%d caminhos para %s" % [sib.size(), f.short_name()], stext,
				[f.id], "offer_set", {"set": sid}, 92 if sleft <= 0 else 80))
			continue
		var belt := bool(o.get("title", false))
		var interim := bool(o.get("interim", false))
		var left := int(o["expires"]) - w.week
		var head := "Cinturão" if belt else ("Cinturão interino" if interim else "Proposta")
		var text := "Bolsa de %s mais %s pela vitória. %s, %s. %s" % [Fmt.money(float(o["show"])), Fmt.money(float(o["win"])),
			ev.name if ev != null else "Evento", w.weeks_from_now(int(o["week"])),
			"Responda nesta semana ou ela expira." if left <= 0 else "Responda em até %s." % Fmt.plural(left, "semana", "semanas")]
		out.append(_c("offer:%d" % int(o["id"]), "luta", _org_of(ev), "%s: %s vs %s" % [head, f.short_name(), opp.short_name()], text,
			[f.id, opp.id], "offer", {"id": int(o["id"])}, 92 if left <= 0 else (88 if belt or interim else 80)))
	# Decisões com prazo (tratamento, concussão, antidoping, categoria, comissão, contrato).
	for d: Dictionary in w.decisions:
		var left := int(d["due"]) - w.week
		var fid := int(d["f"])
		if String(d["k"]) == "pedido":
			out.append(_request(w, d))
			continue
		out.append(_c("dec:%d" % int(d["id"]), "decisao", Decisions.sender(w, d), String(d["t"]),
			"%s %s" % [I18n.t(String(d["x"])), Decisions.due_text(w, d)], [fid] if fid >= 0 else [], "decision", {"id": int(d["id"])}, 94 if left <= 0 else 84))
	if mine.is_empty() and not by["contratacoes"]:
		out.append(_c("vazio", "equipe", "Academia", "Sua academia ainda não tem lutadores",
			"Amadores custam pouco e aceitam fácil. Profissionais rendem bolsas maiores, mas querem uma academia com nome.", [], "market", {}, 85))
	for f: Fighter in mine:
		if Morale.tone(f) < 0 and not by["conversas"]:
			var why := ""
			var worst := 0.0
			for it: Array in Morale.factors(w, f):
				if float(it[1]) < worst:
					worst = float(it[1])
					why = String(it[0])
			var wait := Morale.talk_wait(w, f)
			var tail := "Dá para conversar agora." if wait == 0 else "Nova conversa em %s." % Fmt.plural(wait, "semana", "semanas")
			out.append(_c("moral:%d" % f.id, "equipe", f.short_name(), "%s está %s" % [f.short_name(), Morale.label(f).to_lower()],
				"%s%s" % [(_cap(why) + ". ") if why != "" else "", tail], [f.id], "talk" if wait == 0 else "fighter", {"id": f.id}, 62 if Morale.tone(f) <= -2 else 56))
		if by["contratos"]:
			pass
		elif f.contract.has("fights") and int(f.contract["fights"]) <= 0:
			out.append(_c("contrato:%d" % f.id, "contrato", f.short_name(), "O contrato de %s acabou" % f.short_name(),
				"Sem renovação, %s pode sair a qualquer semana e outra academia leva." % ("ela" if f.is_female() else "ele"), [f.id], "renew", {"id": f.id}, 75))
		elif int(f.contract.get("fights", 9)) == 1:
			out.append(_c("contrato1:%d" % f.id, "contrato", f.short_name(), "Última luta do contrato de %s" % f.short_name(),
				"Depois da próxima luta o contrato acaba. Dá para renovar antes na ficha %s." % ("dela" if f.is_female() else "dele"), [f.id], "fighter", {"id": f.id}, 34))
		var b := Camp.bout_of(w, f)
		if b != null and Camp.in_window(w, f) and not by["camp"]:
			var opp := w.fighter(b.other(f.id))
			var c := Camp.ensure(w, f)
			out.append(_c("camp:%d" % b.id, "luta", "Comissão técnica", "Camp de %s começou" % f.short_name(),
				"Contra %s. Foco: %s. Treina %s, %s. Ficou no padrão; dá para mudar na aba Treino." % [opp.short_name(),
				String(Camp.FOCUS[String(c.get("focus", "plano"))]["name"]),
				"em casa" if String(c.get("place", "casa")) == "casa" else "fora de casa", "com sparring contratado" if Camp.has_sparring(f) else "sem sparring contratado"],
				[f.id, opp.id], "camp", {"id": f.id}, 40))
		# Plano de carreira: convite (lutador novo ou plano que terminou), como aviso.
		if not CareerPlan.active(f) and w.week - f.team_since >= 1:
			var ended := f.plan.has("res")
			var pk := "plano:%d:%d" % [f.id, int(f.plan.get("at", f.team_since)) if ended else f.team_since]
			out.append(_c(pk, "equipe", f.short_name(), "Combine o próximo plano de %s" % f.short_name() if ended else "Combine um plano de carreira com %s" % f.short_name(),
				"Uma meta para os próximos doze meses. Com o plano em dia a moral sobe; cumprir rende fama e ajuda a renovar.", [f.id], "fighter", {"id": f.id}, 22))
		if Matchmaker.shot_promised(w, f):
			var champ := w.fighter(int(w.champions.get(f.division, -1)))
			out.append(_c("shot:%d" % f.id, "cinturao", "Liga", ("%s é a próxima na fila do cinturão" if f.is_female() else "%s é o próximo na fila do cinturão") % f.short_name(),
				"A liga sinalizou a disputa contra %s. Vale esperar a proposta em vez de aceitar outra luta." % (champ.short_name() if champ != null else ("a campeã" if f.is_female() else "o campeão")),
				[f.id], "fighter", {"id": f.id}, 45))
		var idle := w.week - f.last_fight_week
		# Terminou (ou está terminando) o descanso: já pode marcar a próxima luta.
		if f.bout_id < 0 and f.last_fight_week >= 0 and idle < IDLE_WEEKS and not with_offer.has(f.id) and not by["propostas"] and Matchmaker.bookable(w, f):
			var from := Matchmaker.free_from(w, f)
			out.append(_c("livre:%d:%d" % [f.id, f.last_fight_week], "luta", "Comissão técnica", "%s já pode marcar luta" % f.short_name(),
				("Livre para lutar já. " if from <= w.week + 1 else "Livre para lutar a partir de %s. " % GameWorld.week_short(from)) + "As propostas chegam sozinhas; para escolher o adversário, desafie alguém pelo ranking.",
				[f.id], "fighter", {"id": f.id}, 52))
		if f.bout_id < 0 and f.available() and not with_offer.has(f.id) and not by["propostas"] and idle >= IDLE_WEEKS and Matchmaker.ready_to_book(w, f, 0):
			var never := f.last_fight_week < 0
			out.append(_c("parado:%d" % f.id, "luta", "Comissão técnica", "%s ainda não tem luta marcada" % f.short_name() if never else "%s está sem luta há %d semanas" % [f.short_name(), idle],
				"Quem não luta não ganha ritmo nem nome. Desafie alguém pelo ranking ou espere uma proposta." if never else "Lutador parado perde ritmo e moral. Desafie alguém pelo ranking ou espere uma proposta.", [f.id], "fighter", {"id": f.id}, 30))
	# Marcas querendo patrocinar a academia (ver Business).
	var bo := Business.offers(w)
	if not bo.is_empty() and not by["negocios"]:
		var best := 0.0
		for o: Dictionary in bo:
			best = maxf(best, float(o["wk"]))
		var left := int((bo[0] as Dictionary)["expires"]) - w.week
		out.append(_c("patro:%d" % int((bo[0] as Dictionary)["id"]), "financas", "Comercial", "Marcas querem patrocinar a academia",
			"%s. A maior paga %s por semana. %s" % [Fmt.plural(bo.size(), "proposta na mesa", "propostas na mesa"), Fmt.money(best),
			"Responda nesta semana ou elas vencem." if left <= 0 else "Responda em até %s." % Fmt.plural(left, "semana", "semanas")],
			[], "business", {}, 90 if left <= 0 else 64))
	var loan := Career.House.loan(w)
	if not loan.is_empty():
		var due := Career.House.weeks_left(w)
		var part := Career.House.part(w)
		if int(loan.late) > 0 or (due <= 4 and t.balance < part):
			out.append(_c("parcela:%d:%d" % [int(loan.n), int(loan.late)], "financas", "Banco", "Parcela de %s sem cobertura" % Fmt.money(part) if int(loan.late) == 0 else "Dívida atrasada: %s" % Fmt.money(part),
				"Vence em %s e o caixa tem %s. %s" % [GameWorld.week_short(int(loan.due)), Fmt.money(t.balance),
				"Mais um atraso e o banco executa a dívida." if int(loan.late) == 2 else "Feche lutas, corte custos ou renegocie."], [], "business", {}, 92 if int(loan.late) > 0 else 78))
	if t.balance < 0.0:
		out.append(_c("caixa", "financas", "Financeiro", "Caixa no vermelho: %s" % Fmt.money(t.balance),
			"Sem caixa, camp fora de casa e sparring param. Corte custos na Academia ou feche uma luta.", [], "gym", {}, 70))
	_commitment_notices(w,out)
	_season(w, out)
	return out


static func _commitment_notices(w: GameWorld,out: Array) -> void:
	for row: Dictionary in Commitments.active(w).values():
		if int(row.team) != w.user_team_id:
			continue
		var ev := w.event(int(row.event))
		var who := w.fighter(int(row.fighter))
		var text := "%s · %s. " % [ev.name,GameWorld.fight_date_text(int(row.date))] if ev != null else ""
		text += "O contrato atual não foi renovado." if bool(row.get("manager",false)) else "%s reservados até o confronto." % Fmt.money(float(row.bonus))
		if ev != null and who != null:
			out.append(_c("rival_comp:%d" % int(row.bout), "contrato", "Calendário", "Compromisso de %s" % who.short_name(),
				text,
				[who.id], "rival_commit", {"id":ev.id,"bout":int(row.bout)}, 57))
	for row: Dictionary in Commitments.history(w).slice(-4):
		if int(row.team) != w.user_team_id or w.week-int(row.closed) > 2:
			continue
		var ev := w.event(int(row.event))
		var who := w.fighter(int(row.fighter))
		if ev != null and who != null:
			var label := "Compromisso cumprido" if row.state == "fulfilled" else ("Compromisso rompido" if row.state == "breached" else "Compromisso não cumprido")
			out.append(_c("rival_settle:%d" % int(row.bout), "contrato", "Calendário", "%s · %s" % [label, who.short_name()],
				String(row.cause) + " Confira a consequência no Diário do Card.", [who.id], "rival_commit", {"id":ev.id,"bout":int(row.bout)}, 80))


## Os dois papéis: a cerimônia à espera, as metas do ano, o termômetro baixo e o ultimato.
static func _season(w: GameWorld, out: Array) -> void:
	var pres := w.is_president()
	var who := "Conselho de sócios" if pres else "Associação comercial"
	if Season.gala_pending(w):
		var y := int(w.gala["year"])
		out.append(_c("gala:%d" % y, "temporada", "Liga", "Noite de gala de %d" % y,
			"Os prêmios do ano, o balanço da sua temporada e as metas de %d." % (y + 1), [], "gala", {"year": y}, 96))
	# Troca de papel: o convite para presidir o UFC, depois da cerimônia.
	if not pres and RoleSwap.open(w) and not Season.gala_pending(w):
		out.append(_c("troca:%d" % int(w.swap.get("y", 0)), "temporada", "Donos do %s" % RoleSwap.org_short(), "Convite para presidir o %s" % RoleSwap.org_short(),
			"Você leva a história da carreira e segue os lutadores que formou; a academia fica com a equipe técnica. Responda até %s." % GameWorld.week_text(RoleSwap.deadline(w)),
			[], "swap", {}, 90))
	if w.goals.is_empty() or w.support.is_empty():
		return
	var gy := int(w.goals.get("year", 0))
	var names: Array = Season.items(w).map(func(g: Dictionary) -> String: return String(g["t"]))
	out.append(_c("metas:%d" % gy, "temporada", who, "Metas de %d" % gy,
		"%s. Cada uma rende dinheiro, %s e %s." % [" · ".join(names), "prestígio" if pres else "reputação", "a confiança dos sócios" if pres else "o apoio da cidade"],
		[], "season", {"tab": "metas"}, 36))
	var v := Season.value_of(w)
	var ult: Dictionary = w.support.get("ult", {})
	var worst := ""
	var low := 0.0
	for e: Array in Season.reasons(w, 6):
		if float(e[1]) < low:
			low = float(e[1])
			worst = String(e[2])
	if pres and not ult.is_empty():
		var left := maxi(0, int(ult["until"]) - w.week)
		out.append(_c("ult:%d" % int(ult["until"]), "temporada", who, "Ultimato dos sócios: %s" % Fmt.plural(left, "semana", "semanas"),
			"A confiança está em %d e precisa chegar a %d. Sem isso, os sócios %s." % [int(round(v)), int(float(ult["need"])),
			"encerram o seu mandato" if int(w.support.get("strikes", 0)) >= 1 else "intervêm na organização"], [], "season", {"tab": "apoio"}, 86))
	elif v < Season.COLD:
		out.append(_c("apoio:baixo", "temporada", who, "Os sócios estão inquietos" if pres else "A cidade está desconfiada da academia",
			"%s em %d.%s" % ["Confiança" if pres else "Apoio", int(round(v)), (" O que mais pesou: %s." % worst.to_lower()) if worst != "" else ""],
			[], "season", {"tab": "apoio"}, 46))


# --- Presidente ----------------------------------------------------------------------------

## O pedido de um atleta (Pedidos): a fala dele, a situação e o prazo. Só para o Adiantar na última
## semana; antes disso espera na caixa.
static func _request(w: GameWorld, d: Dictionary) -> Dictionary:
	var last := int(d["due"]) <= w.week
	var ids := [int(d["f"])]
	var a: Dictionary = d.get("a", {})
	if int(a.get("o", -1)) >= 0:
		ids.append(int(a["o"]))
	return _c("dec:%d" % int(d["id"]), "decisao", Decisions.sender(w, d), String(d["t"]),
		"“%s” %s %s" % [String(a.get("q", "")), I18n.t(String(d["x"])), Decisions.due_text(w, d)], ids, "decision", {"id": int(d["id"])}, 88 if last else 58)


static func _president(w: GameWorld) -> Array:
	var out: Array = []
	for d: Dictionary in w.decisions:
		if String(d["k"]) == "pedido":
			out.append(_request(w, d))
	var t := w.user_team()
	var night := Org.night_this_week(w)
	var urgent := FightWeek.pending(w)
	for i: Dictionary in urgent:
		var ev := w.event(int(i["event"]))
		var hurt := String(i["kind"]) == "lesao"
		out.append(_c("inc:%d" % int(i["id"]), "noite", "Departamento médico" if hurt else "Comissão atlética", FightWeek.incident_title(w, i),
			"%s. %s" % [ev.name if ev != null else "Noite", FightWeek.incident_text(w, i)], [int(i["fighter"]), int(i["opp"])], "incident", {"id": int(i["id"])}, 98))
	if night != null:
		var lst := Org.event_bouts(w, night)
		var done := lst.filter(func(b: Bout) -> bool: return b.status == "feita").size()
		out.append(_c("noite:%d" % night.id, "noite", "Operações", "Noite de luta: %s" % night.name,
			"%s, em %s. %d de %d lutas feitas." % [GameWorld.fight_date_text(night.week, false, night.weekday()), night.city, done, lst.size()], [], "night", {"id": night.id},
			94 if not urgent.is_empty() else 100))
	# Contender Series: o presidente carimba os contratos da noite. Sem resposta até a semana virar, vale a lista do matchmaker.
	var series := ContenderSeries.pendente(w)
	if series != null:
		out.append(_c("contender:%d" % series.id, "contrato", "Matchmaker", I18n.t("%s: quem fica?") % series.name,
			"Cinco lutas, e ninguém ali tem contrato. Carimbe os seus nomes até o fim da semana ou vale a lista que eu deixei pronta.", [], "contender", {"id": series.id}, 97))
	if TVDeal.pending(w):
		var left := TVDeal.weeks_left(w)
		out.append(_c("tv:%d" % int(w.tv.get("until", 0)), "tv", String(TVDeal.partner_of(w).get("name", "TV")),
			"Contrato de TV: %s na mesa" % Fmt.plural(w.tv_offers.size(), "proposta", "propostas"),
			"O contrato atual termina em %s. Sem decisão, ele renova por seis meses pagando menos." % Fmt.plural(left, "semana", "semanas"), [], "tv", {}, 90 if left <= 2 else 72))
	# Liga rival: a oferta a uma estrela, com prazo (sem resposta, ela vai).
	var rf := Rival.raid_fighter(w)
	if rf != null:
		var rr := Rival.raid(w)
		out.append(_c("rival:%d:%d" % [rf.id, int(rr["w0"])], "contrato", Rival.name(w), "A %s quer levar %s" % [Rival.short(w), rf.short_name()],
			"Ofereceu %s de luvas. Responda até %s; sem resposta, %s vai." % [Fmt.money(float(rr["bonus"])), GameWorld.week_text(int(rr["until"])), "ela" if rf.is_female() else "ele"],
			[rf.id], "rival", {}, 92))
	_commitment_notices(w,out)
	# Reality: a escolha dos técnicos da temporada (sem resposta, vai a primeira dupla).
	if Reality.state(w) == "escolha":
		var rs := Reality.season(w)
		out.append(_c("reality:%d" % int(rs["n"]), "tv", Reality.SHOW, "%s %d: escolha os técnicos" % [Reality.SHOW, int(rs["n"])],
			"Dois técnicos rivais, dezesseis prospectos e uma final ao vivo. Escolha a dupla até %s." % GameWorld.week_text(int(rs["until"])),
			[], "reality", {}, 84))
	for ev: FightEvent in Org.upcoming_events(w):
		if ev == night or ev.done:
			continue
		var left := ev.week - w.week
		if left > CARD_WEEKS or left <= 0:
			continue
		var n := Org.event_bouts(w, ev).size()
		if n < ev.slots:
			var how := "O matchmaker completa sozinho quando a noite chegar perto." if w.delegate_cards else "Complete o card ou peça para o matchmaker fechar o que falta."
			out.append(_c("card:%d" % ev.id, "noite", "Matchmaker", "%s tem %d de %d lutas" % [ev.name, n, ev.slots],
				"Faltam %s. %s%s" % [Fmt.plural(left, "semana", "semanas"), "Ainda sem luta principal. " if n == 0 else "", how], [], "org_event", {"id": ev.id},
				64 if left <= 2 else (50 if n == 0 else 44)))
		if left == Venue.LOCK_WEEKS + 1 or left == Venue.LOCK_WEEKS + 2:
			out.append(_c("sede:%d" % ev.id, "noite", "Bilheteria", "Ingressos da %s vão à venda em %s" % [ev.name, Fmt.plural(left - Venue.LOCK_WEEKS, "semana", "semanas")],
				"Depois disso a sede e a arena não mudam mais. Hoje: %s, %s." % [ev.city, Venue.type_name(ev).to_lower()], [], "venue", {"id": ev.id}, 42))
	for d: Dictionary in Promotions.divisions(w):
		var div := String(d["id"])
		var champ := w.fighter(int(w.champions.get(div, -1)))
		var name := Matchmaker.division_name(div, true)
		if champ == null:
			if Org.title_booked(w, div) == null and Titles.booked(w, div) == null:
				out.append(_c("vago:%s" % div, "cinturao", "Matchmaker", "Cinturão vago nos %s" % name,
					"Marque dois dos dez primeiros valendo o título.", [], "book_div", {"div": div}, 55))
			continue
		var it := Titles.interim_of(w, div)
		var out_why := Titles.champion_out(w, div)
		if out_why != "" and it == null and Titles.booked(w, div) == null:
			out.append(_c("interino:%s:%d" % [div, champ.id], "cinturao", "Matchmaker", "%s: campeão fora de combate" % _cap(name),
				"%s. Dá para marcar o cinturão interino entre dois dos oito primeiros." % _cap(out_why), [champ.id], "book_div", {"div": div}, 50))
		elif it != null and out_why == "" and Org.title_booked(w, div) == null:
			out.append(_c("unifica:%s:%d" % [div, it.id], "cinturao", "Matchmaker", "Hora da unificação nos %s" % name,
				"%s voltou e %s é o interino. A próxima disputa de cinturão da categoria é entre os dois." % [champ.short_name(), it.short_name()], [champ.id, it.id], "book_div", {"div": div}, 52))
	if t.balance < 0.0:
		out.append(_c("caixa", "financas", "Financeiro", "Caixa no vermelho: %s" % Fmt.money(t.balance),
			"As noites continuam, mas o prestígio cai. Veja as contas na Organização.", [], "gym", {}, 70))
	_season(w, out)
	return out


# --- Avisos (notícias que dizem respeito ao jogador) ---------------------------------------

static func _import_news(w: GameWorld) -> int:
	var since := w.inbox_news_week
	w.inbox_news_week = w.week
	var have := {}
	for m: Dictionary in w.inbox:
		have[String(m["key"])] = true
	var pres := w.is_president()
	var added := 0
	for n: Dictionary in w.news:
		if int(n["week"]) < since:
			continue
		var kind := String(n.get("kind", ""))
		var text := String(n["text"])
		var ids: Array = n.get("fighters", [])
		var cat := ""
		var from := "Imprensa"
		var mine := false
		for id in ids:
			var f := w.fighter(int(id))
			if f != null and w.is_user_fighter(f):
				mine = true
		if kind == "market_watch":
			cat = "olheiro"
			from = "Mercado"
		elif kind == "olheiro":
			cat = "olheiro"
			from = Scouting.scout_name(w)
		elif kind == "premio" or kind == "hall":
			cat = "mundo"
		elif kind in ["meta", "apoio", "conquista"]:
			cat = "temporada"
			from = "Carreira" if kind == "conquista" else ("Conselho de sócios" if pres else "Associação comercial")
		elif pres:
			if kind == "retorno":
				cat = "luta"
				from = "Matchmaker"
			elif kind == "organizacao":
				cat = "noite"
				from = "Operações"
			elif kind == "tv":
				cat = "tv"
				from = String(TVDeal.partner_of(w).get("name", "TV"))
			elif bool(n.get("important", false)) and kind in ["cinturao", "rivalidade", "aposentadoria", "queixa"]:
				cat = "cinturao" if kind == "cinturao" else "mundo"
		else:
			if kind == "equipe":
				cat = "equipe"
				from = "Academia"
			elif mine and kind == "queixa":
				cat = "equipe"
			elif mine and kind in ["marco", "cinturao", "rivalidade", "resultado", "categoria", "aposentadoria"]:
				cat = "cinturao" if kind == "cinturao" else "luta"
		if cat == "":
			continue
		var skip := false
		for s: String in NEWS_SKIP:
			if text.contains(s):
				skip = true
		var key := "n:%d:%d" % [int(n["week"]), text.hash()]
		if skip or have.has(key):
			continue
		have[key] = true
		var act := "fighter" if not ids.is_empty() else ("tv" if kind == "tv" else "none")
		var arg: Dictionary = {"id": int(ids[0])} if not ids.is_empty() else {}
		var title := "Atleta em observação" if kind == "market_watch" else String(NEWS_TITLES.get(kind, "Notícia"))
		if kind in ["meta", "apoio", "conquista"]:
			act = "season"
			arg = {"tab": {"meta": "metas", "apoio": "apoio", "conquista": "conquistas"}[kind]}
			if kind == "apoio":
				title = Season.meter_name(w)
		var c := _c(key, cat, from, title, text, ids, act, arg, 10)
		_add(w, c, false)
		(w.inbox.back() as Dictionary)["wk"] = int(n["week"])
		added += 1
	return added
