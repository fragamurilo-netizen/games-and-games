class_name InboxKit
extends RefCounted
## Peças da caixa de entrada: a linha de uma mensagem, o aviso, a mensagem inteira (o cartaz do assunto com o texto e as
## respostas) e quem executa cada ação. As regras estão em Inbox.

const Circuit := preload("res://scripts/systems/circuit.gd")
## O que o toque faz, na ponta da linha.
const VERB := {"offer": "Responder", "offer_set": "Comparar", "talk": "Conversar", "renew": "Renovar", "incident": "Decidir", "decision": "Decidir",
	"swap": "Decidir", "rival": "Responder", "reality": "Escolher", "camp": "Montar", "book_div": "Marcar", "org_event": "Montar", "night": "Abrir",
	"fight_plan": "Lutar", "business": "Escolher", "tv": "Escolher", "gala": "Abrir"}
const MAIN_LABEL := {"radar": "Abrir radar", "offer": "Ver proposta", "offer_set": "Comparar caminhos", "fight_plan": "Plano de luta", "talk": "Conversar", "renew": "Renovar contrato",
	"camp": "Montar o camp", "fighter": "Abrir a ficha", "market": "Ir ao Mercado", "gym": "Ver as contas", "incident": "Decidir",
	"night": "Ir para a noite", "tv": "Ver propostas", "rival_commit": "Abrir Diário do Card", "contender": "Ver os contratos", "org_event": "Montar o card", "venue": "Sede e ingressos", "book_div": "Marcar a luta",
	"season": "Ver a temporada", "gala": "Ir para a cerimônia", "business": "Ver propostas", "decision": "Decidir", "swap": "Ver o convite", "rival": "Responder", "reality": "Escolher os técnicos"}


static func verb(m: Dictionary) -> String:
	return I18n.t(String(VERB.get(String(m["act"]), "Ver")))


static func _arg_id(m: Dictionary, key: String = "id") -> int:
	return int((m.get("arg", {}) as Dictionary).get(key, -1))


static func _offer(w: GameWorld, id: int) -> Dictionary:
	for o: Dictionary in w.offers:
		if int(o["id"]) == id:
			return o
	return {}


static func _incident(w: GameWorld, id: int) -> Dictionary:
	for i: Dictionary in w.incidents:
		if int(i["id"]) == id:
			return i
	return {}


## A próxima noite com vaga para uma disputa de cinturão (de preferência um evento numerado
## ainda sem cinturão), a pelo menos três semanas.
static func title_night(w: GameWorld) -> FightEvent:
	var best: FightEvent = null
	for ev: FightEvent in Org.upcoming_events(w):
		if ev.week - w.week < 3 or Org.event_bouts(w, ev).size() >= ev.slots:
			continue
		if best == null:
			best = ev
		if ev.ppv and not Card.has_belt(w, ev):
			return ev
	return best


## A ação principal da mensagem (o toque na linha no Início; o botão cheio na caixa).
static func run(w: GameWorld, m: Dictionary, on_change: Callable) -> void:
	var act := String(m["act"])
	Inbox.mark_read(m)
	match act:
		"radar":
			UIManager.push("competicao", {"series":String(m.arg.series), "tab":"radar"})
		"offer":
			if _offer(w, _arg_id(m)).is_empty():
				UIManager.toast("Essa proposta não está mais na mesa.")
				on_change.call()
			else:
				UIManager.push("offer", {"id": _arg_id(m)})
		"offer_set":
			if OfferRead.of_set(w, _arg_id(m, "set")).is_empty():
				UIManager.toast("Essas propostas não estão mais na mesa.")
				on_change.call()
			else:
				UIManager.push("offer_set", {"set": _arg_id(m, "set")})
		"fight_plan":
			UIManager.push("fight_plan", {"bout": _arg_id(m, "bout")})
		"talk":
			var f := w.fighter(_arg_id(m))
			if f != null and Morale.talk_wait(w, f) == 0:
				TalkSheet.open(w, f, on_change)
			elif f != null:
				UIManager.push("fighter", {"id": f.id})
		"renew":
			var f2 := w.fighter(_arg_id(m))
			if f2 != null:
				UIManager.push("fighter", {"id": f2.id, "tab": "contrato"})
		"camp":
			Inbox.handle(m)
			UIManager.push("fighter", {"id": _arg_id(m), "tab": "treino"})
		"fighter":
			if bool(m.get("pend", false)):
				Inbox.handle(m)
			if w.fighter(_arg_id(m)) != null:
				UIManager.push("fighter", {"id": _arg_id(m)})
		"rival":
			if Rival.raid_fighter(w) != null:
				RivalSheet.open(w, on_change)
			else:
				on_change.call()
		"reality":
			if Reality.state(w) == "escolha":
				RealitySheet.open(w, on_change)
			else:
				on_change.call()
		"swap":
			if RoleSwap.open(w):
				SwapSheet.open(w, on_change)
			else:
				on_change.call()
		"market":
			UIManager.switch_area("market")
		"gym":
			UIManager.switch_area("org" if w.is_president() else "gym")
		"incident":
			var i := _incident(w, _arg_id(m))
			if i.is_empty() or bool(i.get("done", false)):
				UIManager.toast("Isso já foi resolvido.")
				on_change.call()
			else:
				WeekKit.open_incident(w, i, on_change)
		"decision":
			if Decisions.by_id(w, _arg_id(m)).is_empty():
				UIManager.toast("Isso já foi resolvido.")
				on_change.call()
			else:
				DecisionSheet.open(w, _arg_id(m), on_change)
		"night":
			UIManager.push("night", {"id": _arg_id(m)})
		"tv":
			UIManager.push("tv")
		"business":
			UIManager.push("business")
		"contender":
			if w.event(_arg_id(m)) != null:
				UIManager.push("event", {"id": _arg_id(m)})
		"rival_commit":
			var ev := w.event(_arg_id(m))
			if ev != null:
				UIManager.push("org_event" if w.is_president() and not (ev.closed or ev.done) else "event",
					{"id":ev.id,"bout":_arg_id(m,"bout"),"diary":true})
		"org_event":
			UIManager.push("org_event", {"id": _arg_id(m)})
		"venue":
			Inbox.handle(m)
			UIManager.push("venue", {"id": _arg_id(m)})
		"season":
			if bool(m.get("pend", false)):
				Inbox.handle(m)
			UIManager.push("season", {"tab": String((m.get("arg", {}) as Dictionary).get("tab", "metas"))})
		"gala":
			UIManager.push("gala", {"year": _arg_id(m, "year")})
		"history":
			UIManager.push("history", {"tab": String((m.get("arg", {}) as Dictionary).get("tab", "campeoes"))})
		"book_div":
			var ev := title_night(w)
			if ev == null:
				UIManager.toast("Nenhuma noite com vaga daqui a três semanas ou mais. Abra espaço num card.", UIColors.RED)
			else:
				UIManager.push("book", {"event": ev.id, "div": String((m.get("arg", {}) as Dictionary).get("div", ""))})


## Botão de um cartão: a ação principal do cartão é a chapa preta (InkButton); o vermelho fica
## só para o botão principal da tela, no rodapé (Avançar semana, Ir para a luta).
static func card_style(style: String) -> String:
	return "InkButton" if style == "PrimaryButton" else style


## Botões da mensagem: [{text, style, cb}], o principal por último (fica à direita).
static func buttons(w: GameWorld, m: Dictionary, on_change: Callable) -> Array:
	var out: Array = []
	var act := String(m["act"])
	if act == "none" or (bool(m.get("pend", false)) and int(m["st"]) == Inbox.CLOSED):
		return out
	if act == "offer":
		var o := _offer(w, _arg_id(m))
		if o.is_empty():
			return out
		out.append({"text": "Recusar", "style": "GhostButton", "cb": func():
			# Recusar não tem volta: pede um segundo toque (4.30).
			UIManager.confirm("Recusar a proposta?", String(m["t"]), "Recusar", func():
				Memoria.recusou(w, o)
				w.offers.erase(o)
				GameManager.save_now()
				UIManager.toast("Proposta recusada.")
				on_change.call(), true)})
		out.append({"text": "Detalhes", "style": "GhostButton", "cb": func(): run(w, m, on_change)})
		out.append({"text": "Aceitar", "style": "PrimaryButton", "cb": func():
			var f := w.fighter(int(o["fighter"]))
			var opp := w.fighter(int(o["opp"]))
			var err := Matchmaker.accept_offer(w, o)
			if err != "":
				UIManager.toast(err, UIColors.RED)
			else:
				Sfx.play("sign", -4.0)
				UIManager.toast("Luta fechada: %s vs %s." % [f.short_name(), opp.short_name()], UIColors.GREEN)
			GameManager.save_now()
			on_change.call()})
		return out
	if act == "offer_set":
		var lot := OfferRead.of_set(w, _arg_id(m, "set"))
		if lot.is_empty():
			return out
		out.append({"text": "Recusar todas", "style": "GhostButton", "cb": func():
			UIManager.confirm("Recusar todas as propostas?", String(m["t"]), "Recusar todas", func():
				Memoria.recusou(w, lot[0])
				for o: Dictionary in lot:
					w.offers.erase(o)
				GameManager.save_now()
				UIManager.toast("Propostas recusadas.")
				on_change.call(), true)})
		out.append({"text": "Comparar", "style": "PrimaryButton", "cb": func(): run(w, m, on_change)})
		return out
	if act == "renew":
		var rf := w.fighter(_arg_id(m))
		if rf == null:
			return out
		out.append({"text": "Ver contrato", "style": "GhostButton", "cb": func(): run(w, m, on_change)})
		out.append({"text": "Renovar por 5 lutas", "style": "PrimaryButton", "cb": func():
			var r := Signing.renew(w, rf, 0.2, 5)
			UIManager.toast(String(r["text"]), UIColors.GREEN if bool(r["ok"]) else UIColors.RED)
			GameManager.save_now()
			on_change.call()})
		return out
	if act == "org_event" and bool(m.get("pend", false)):
		var ev := w.event(_arg_id(m))
		if ev != null and Org.event_bouts(w, ev).size() < ev.slots:
			out.append({"text": "Completar", "style": "GhostButton", "cb": func():
				var n := Org.auto_fill(w, ev)
				GameManager.save_now()
				UIManager.toast("O matchmaker fechou %s." % Fmt.plural(n, "luta", "lutas") if n > 0 else "Ninguém disponível para completar o card.")
				on_change.call()})
	if act == "talk":
		out.append({"text": "Ficha", "style": "GhostButton", "cb": func(): UIManager.push("fighter", {"id": _arg_id(m)})})
	out.append({"text": String(MAIN_LABEL.get(act, "Abrir")), "style": "PrimaryButton" if Inbox.is_open(m) else "GhostButton", "cb": func(): run(w, m, on_change)})
	return out


## Até quando dá para responder: [texto, é agora]. Vazio quando não há prazo.
static func due(w: GameWorld, m: Dictionary) -> Array:
	var until := -1
	match String(m["act"]):
		"fight_plan", "night":
			return [I18n.t("Hoje"), true]
		"offer":
			until = int(_offer(w, _arg_id(m)).get("expires", -1))
		"offer_set":
			var lot := OfferRead.of_set(w, _arg_id(m, "set"))
			until = int(lot[0]["expires"]) if not lot.is_empty() else -1
		"decision":
			until = int(Decisions.by_id(w, _arg_id(m)).get("due", -1))
		"business":
			var brands := Business.offers(w)
			until = int(brands[0]["expires"]) if not brands.is_empty() else -1
		"tv":
			until = w.week + TVDeal.weeks_left(w)
		"rival":
			until = int(Rival.raid(w).get("until", -1))
		"reality":
			until = int(Reality.season(w).get("until", -1))
		"swap":
			until = RoleSwap.deadline(w)
		"org_event", "venue":
			var ev := w.event(_arg_id(m))
			if ev != null and ev.week > w.week:
				return [I18n.t("em %d sem.") % (ev.week - w.week), ev.week - w.week <= 1]
	if until < 0:
		return ["", false]
	return [I18n.t("Última semana"), true] if until <= w.week else [I18n.t("até %s") % GameWorld.week_short(until), false]


## A primeira frase. O resto está na tela que a linha abre.
static func gist(m: Dictionary) -> String:
	var x := I18n.t(String(m["x"]))
	if x.begins_with("“") and x.contains("”"):
		return x.get_slice("”", 0) + "”"
	var dot := x.find(". ")
	return x.substr(0, dot) if dot > 0 else x.trim_suffix(".")


static func line(w: GameWorld, m: Dictionary, on_change: Callable) -> MessageLine:
	var until := due(w, m)
	return MessageLine.make(w, I18n.t(String(m["t"])), gist(m), m.get("f", []), run.bind(w, m, on_change)).ask(verb(m), until[0], until[1])


## Proposta de luta em papel de ingresso, com a resposta embaixo. Null quando ela já saiu da mesa.
static func ticket(w: GameWorld, m: Dictionary, on_change: Callable) -> Control:
	var offer := _offer(w, _arg_id(m))
	var paper := FightTicket.of_offer(w, offer) if not offer.is_empty() else null
	if paper == null:
		return null
	paper.open(run.bind(w, m, on_change))
	var v := UIKit.vbox(6)
	v.add_child(paper)
	v.add_child(answers(w, m, on_change, true))
	return v


## As respostas em fitas. `short` deixa de fora o botão que só abre os detalhes.
static func answers(w: GameWorld, m: Dictionary, on_change: Callable, short := false) -> Control:
	var list := []
	for spec: Dictionary in buttons(w, m, on_change):
		if not short or spec.text != "Detalhes":
			list.append([spec.text, card_style(spec.style), spec.cb])
	return HubKit.tapes(list)


## O que já aconteceu: a frase inteira e o rosto de quem é notícia. Novo sai em branco, lido em cinza.
static func notice(w: GameWorld, m: Dictionary, on_change: Callable) -> Control:
	var h := UIKit.hbox(UITokens.S2)
	# Assunto que já foi resolvido conta pelo título; notícia, pela frase.
	var words := UIKit.label(I18n.t(String(m["t" if bool(m.get("pend", false)) else "x"])), "", true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_color_override(&"font_color", UIColors.MUTED if bool(m.get("rd", false)) else UIColors.TEXT)
	h.add_child(words)
	var px := 62 if AppSettings.only_3d() else 76
	var ids: Array = m.get("f", [])
	var f := w.fighter(int(ids[0])) if not ids.is_empty() else null
	if f != null:
		var face := FightKit.cutout(w, f, px, false, 1.1)
		face.size_flags_vertical = Control.SIZE_SHRINK_END
		h.add_child(face)
	var row := UIKit.tap_row(h, run.bind(w, m, on_change) if String(m["act"]) != "none" else Callable())
	row.custom_minimum_size.y = px
	return row


## A mensagem inteira: o cartaz do assunto, o texto e as respostas. Sem cartaz, ela vem num bilhete.
static func letter(w: GameWorld, m: Dictionary, on_change: Callable, tall: float) -> Control:
	var v := UIKit.vbox(UITokens.S3)
	var title := I18n.t(String(m["t"]))
	var words := I18n.t(String(m["x"]))
	var art := _art(w, m)
	if art != null:
		art.custom_minimum_size.y = tall
		v.add_child(art)
		if Inbox.is_open(m):
			v.add_child(UIKit.label(title, "Title", true))
		v.add_child(UIKit.label(words, "", true))
	else:
		v.add_child(NewsClip.letter(title, words, I18n.t(String(m["from"]))))
	if int(m["st"]) != Inbox.CLOSED and String(m["act"]) != "none":
		v.add_child(answers(w, m, on_change))
	return v


static func _art(w: GameWorld, m: Dictionary) -> Control:
	match String(m["act"]):
		"offer":
			var o := _offer(w, _arg_id(m))
			if not o.is_empty():
				return FightPoster.of_offer(w, o)
		"fight_plan":
			var b := w.bout(_arg_id(m, "bout"))
			if b != null:
				return FightPoster.of_bout(w, b, w.event(b.event_id))
		"night", "org_event", "venue", "rival_commit":
			var ev := w.event(_arg_id(m))
			if ev != null:
				return FightPoster.of_bout(w, Circuit.spotlight(w, ev), ev)
	var ids: Array = m.get("f", [])
	var f := w.fighter(int(ids[0])) if not ids.is_empty() else null
	return AthletePoster.of_athlete(w, f) if f != null else null
