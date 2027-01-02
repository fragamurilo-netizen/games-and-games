class_name InboxKit
extends RefCounted
const OfferPreview := preload("res://scripts/ui/components/offer_preview.gd")

## Peças da caixa de entrada: a linha de uma mensagem, o cartão de uma pendência com os botões
## de ação, a folha com a mensagem inteira e quem executa cada ação. As regras estão em Inbox.

const Metrics := preload("res://scripts/ui/components/fight_metrics.gd")
const CAT_ICON := {"luta": "glove", "equipe": "users", "contrato": "book", "olheiro": "search", "financas": "money",
	"noite": "bell", "tv": "play", "cinturao": "belt", "temporada": "trophy", "mundo": "globe"}
const MAIN_LABEL := {"radar": "Abrir radar", "offer": "Ver proposta", "offer_set": "Comparar caminhos", "fight_plan": "Plano de luta", "talk": "Conversar", "renew": "Renovar contrato",
	"camp": "Montar o camp", "fighter": "Abrir a ficha", "market": "Ir ao Mercado", "gym": "Ver as contas", "incident": "Decidir",
	"night": "Ir para a noite", "tv": "Ver propostas", "rival_commit": "Abrir Diário do Card", "contender": "Ver os contratos", "org_event": "Montar o card", "venue": "Sede e ingressos", "book_div": "Marcar a luta",
	"season": "Ver a temporada", "gala": "Ir para a cerimônia", "business": "Ver propostas", "decision": "Decidir", "swap": "Ver o convite", "rival": "Responder", "reality": "Escolher os técnicos"}


static func cat_color(cat: String) -> Color:
	match cat:
		"cinturao", "temporada", "decisao":
			return UIColors.GOLD
		"financas":
			return UIColors.RED
		"equipe", "contrato":
			return UIColors.ORANGE
		"olheiro", "tv":
			return UIColors.BLUE
		"mundo":
			return UIColors.MUTED
	return UIColors.ACCENT


static func when_text(w: GameWorld, m: Dictionary) -> String:
	return w.weeks_from_now(int(m["wk"]))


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


static func _faces(w: GameWorld, m: Dictionary, px: int) -> Control:
	var ids: Array = m.get("f", [])
	var h := UIKit.hbox(4)
	h.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for id in ids.slice(0, 2):
		var f := w.fighter(int(id))
		if f != null:
			h.add_child(FightKit.portrait(w, f, px))
	if h.get_child_count() == 0:
		var tile := PanelContainer.new()
		tile.theme_type_variation = "IconTile"
		tile.custom_minimum_size = Vector2(px, px)
		var ic := UIKit.icon_rect(String(CAT_ICON.get(String(m["cat"]), "mail")), int(px * 0.5), cat_color(String(m["cat"])))
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tile.add_child(ic)
		h.add_child(tile)
	return h


static func _head(w: GameWorld, m: Dictionary) -> HBoxContainer:
	var h := UIKit.hbox(8)
	if not bool(m.get("rd", false)):
		var dot := UnreadDot.new()
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dot)
	var from := UIKit.colored(String(m["from"]), cat_color(String(m["cat"])), "Caps")
	# 3.35: o remetente em caixa alta, como a etiqueta de seção de um jogo.
	from.uppercase = true
	from.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	from.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(from)
	h.add_child(UIKit.label(when_text(w, m), "Caps"))
	return h


## O preenchimento e o prazo vêm do evento atual. A notícia salva continua
## disponível no histórico e para leitores de tela.
static func event_summary(w: GameWorld, m: Dictionary, go: Callable) -> Control:
	if not Inbox.is_open(m) or not go.is_valid():
		return null
	var kind := String(m.get("key", "")).get_slice(":", 0)
	if kind not in ["card", "sede"]:
		return null
	var ev := w.event(_arg_id(m))
	if ev == null or ev.done or ev.week <= w.week:
		return null
	var row := UIKit.hbox(14)
	row.add_child(Metrics.date(ev.week))
	var details := UIKit.vbox(5)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	var head := UIKit.hbox(8)
	if not bool(m.get("rd", false)):
		var dot := UnreadDot.new()
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(dot)
	var event_title := RealOrgs.title_of(w, ev).trim_suffix(" · " + ev.city)
	var title := UIKit.label(event_title, "Section", true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var left := ev.week - w.week
	if kind == "card":
		var n := Org.event_bouts(w, ev).size()
		head.add_child(UIKit.label(I18n.t("%d/%d lutas") % [n, ev.slots], "Value"))
		details.add_child(head)
		details.add_child(Metrics.slots(n, ev.slots))
		var status := I18n.t("Matchmaker") if w.delegate_cards else I18n.t("Manual")
		if not Org.has_main(w, ev):
			status = I18n.t("Sem principal")
		details.add_child(UIKit.colored(I18n.t("%s  ·  %d sem.  ·  %s") % [ev.city, left, status], UIColors.MUTED, "Small", true))
	else:
		head.add_child(UIKit.icon_rect("pitch", 25, UIColors.ACCENT))
		details.add_child(head)
		var lock := left - Venue.LOCK_WEEKS
		details.add_child(UIKit.label(I18n.t("Sede fixa em %d sem.") % lock if lock > 0 else I18n.t("Sede definida"), "H3"))
		details.add_child(UIKit.label("%s  ·  %s" % [ev.city, Venue.type_name(ev)], "Small", true))
	row.add_child(details)
	row.add_child(UIKit.icon_rect("forward", 20, UIColors.MUTED))
	var panel := UIKit.tap_row(row, go)
	var tap := panel.find_child("Tap", true, false) as Button
	tap.accessibility_name = String(m.t)
	tap.accessibility_description = String(m.x)
	tap.tooltip_text = String(m.x)
	return panel


static func row(w: GameWorld, m: Dictionary, on_change: Callable, cb: Callable = Callable(), lines: int = 2) -> PanelContainer:
	var go := cb if cb.is_valid() else (func(): run(w, m, on_change))
	var summary := event_summary(w, m, go)
	if summary != null:
		return summary
	var h := UIKit.hbox(UITokens.S2)
	h.add_child(_faces(w, m, 48 if lines <= 1 else 56))
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_head(w, m))
	var pend := bool(m.get("pend", false))
	if pend:
		var t := UIKit.label(String(m["t"]), "H3")
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(t)
	var x := UIKit.label(String(m["x"]), "Small" if pend else "", true)
	x.max_lines_visible = lines if pend else lines + 2
	x.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(x)
	h.add_child(v)
	if Inbox.is_open(m) or String(m["act"]) != "none":
		var ic := UIKit.icon_rect("forward", 20, UIColors.DIM)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ic)
	return UIKit.tap_row(h, go if String(m["act"]) != "none" or cb.is_valid() else Callable())


## Pendência com ações diretas. O toque no corpo abre a ação principal.
static func card(w: GameWorld, m: Dictionary, on_change: Callable) -> PanelContainer:
	# 3.44: toda pendência no cartão liso (o filete vermelho em cada uma deixava a caixa vermelha demais;
	# o ponto vermelho do remetente já diz que está aberta).
	var c := UIKit.card("Card", 6)
	var go: Callable = (func(): run(w, m, on_change)) if String(m["act"]) != "none" and int(m["st"]) != Inbox.CLOSED else Callable()
	var summary := event_summary(w, m, go)
	if summary != null:
		c.add_child(summary)
	else:
		c.add_child(_head(w, m))
		var h := UIKit.hbox(UITokens.S2)
		h.add_child(_faces(w, m, 52))
		var v := UIKit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(UIKit.label(String(m["t"]), "H3", true))
		var x := UIKit.label(String(m["x"]), "Small", true)
		x.max_lines_visible = 3
		x.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(x)
		h.add_child(v)
		c.add_child(UIKit.tap_row(h, go, "RowPanel") if go.is_valid() else h)
	var bar := UIKit.hbox(UITokens.S1)
	bar.alignment = BoxContainer.ALIGNMENT_END
	if int(m["st"]) == Inbox.CLOSED:
		var done := UIKit.colored("Resolvido", UIColors.GREEN, "Caps")
		done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(done)
	else:
		if m.act == "offer":
			OfferPreview.append_to(c, w, _offer(w, _arg_id(m)), true)
		for b: Dictionary in buttons(w, m, on_change):
			var cb: Callable = b["cb"]
			var main := String(b["style"]) == "PrimaryButton"
			var btn := UIKit.button(String(b["text"]), "InkButton" if main else "GhostButton", cb)
			btn.custom_minimum_size = Vector2(150 if main else 0, UITokens.H_BUTTON_SM)
			btn.size_flags_horizontal = Control.SIZE_SHRINK_END
			bar.add_child(btn)
	if bar.get_child_count() > 0:
		c.add_child(bar)
	return UIKit.card_panel(c)


## Bloco "Para resolver" do Início: as pendências mais urgentes, cada uma a um toque da ação.
## Devolve null quando não há nenhuma.
static func todo_block(w: GameWorld, on_change: Callable, limit: int = 4) -> Control:
	var pend := Inbox.pending(w)
	var v := UIKit.vbox(UITokens.S1)
	var link := I18n.t("Ver todas") if pend.size() > limit else I18n.t("Caixa de entrada")
	v.add_child(UIKit.section_header("Para resolver" + (" (%d)" % pend.size() if not pend.is_empty() else ""), link, func(): UIManager.push("inbox")))
	if pend.is_empty():
		var ok := UIKit.hbox(UITokens.S2)
		ok.add_child(UIKit.icon_rect("check", 24, UIColors.GREEN))
		var l := UIKit.label("Nada esperando decisão.", "Small", true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ok.add_child(l)
		v.add_child(ok)
		return v
	var rows: Array = []
	for m: Dictionary in pend.slice(0, limit):
		rows.append(row(w, m, on_change, Callable(), 1))
	v.add_child(UIKit.menu_group(rows))
	return v


## "Para resolver" no Início de uma dobra: as `limit` pendências mais urgentes em cartões curtos
## com os botões da decisão (a principal à direita, já marcada), para resolver sem sair do Início.
## `skip`: prefixos de chave que o Início já mostra em cima (a noite de luta, "noite:").
static func decide_block(w: GameWorld, on_change: Callable, limit: int = 3, skip: Array = []) -> Control:
	var pend := Inbox.pending(w).filter(func(m: Dictionary) -> bool: return not skip.has(String(m.get("key", "")).get_slice(":", 0)))
	var v := UIKit.vbox(UITokens.S1)
	v.add_child(UIKit.section_header("Para resolver" + (" (%d)" % pend.size() if not pend.is_empty() else ""), "Caixa de entrada", func(): UIManager.push("inbox")))
	if pend.is_empty():
		var ok := UIKit.hbox(UITokens.S2)
		ok.add_child(UIKit.icon_rect("check", 24, UIColors.GREEN))
		var l := UIKit.label("Nada esperando decisão.", "Small", true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ok.add_child(l)
		v.add_child(ok)
		return v
	for m: Dictionary in pend.slice(0, limit):
		v.add_child(decide_card(w, m, on_change))
	if pend.size() > limit:
		v.add_child(UIKit.button("Mais %s na caixa de entrada" % Fmt.plural(pend.size() - limit, "pendência", "pendências"), "TextButton", func(): UIManager.push("inbox")))
	return v


## Cartão curto de uma pendência: quem manda, o título, uma linha do texto e os botões. O toque no
## texto abre a ação principal (ou a mensagem inteira, se não houver ação).
static func decide_card(w: GameWorld, m: Dictionary, on_change: Callable) -> PanelContainer:
	var c := UIKit.card("Card", 4)
	var h := UIKit.hbox(UITokens.S2)
	h.add_child(_faces(w, m, 44))
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_head(w, m))
	var t := UIKit.label(String(m["t"]), "H3")
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(t)
	var x := UIKit.label(String(m["x"]), "Small")
	x.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(x)
	h.add_child(v)
	var btns := buttons(w, m, on_change)
	var go: Callable = (func(): run(w, m, on_change)) if String(m["act"]) != "none" else Callable()
	c.add_child(UIKit.tap_row(h, go, "RowPanel") if go.is_valid() else h)
	if not btns.is_empty():
		if m.act == "offer":
			OfferPreview.append_to(c, w, _offer(w, _arg_id(m)), true)
		var bar := UIKit.hbox(UITokens.S1)
		for b: Dictionary in btns:
			var cb: Callable = b["cb"]
			var btn := UIKit.button(String(b["text"]), card_style(String(b["style"])), cb)
			btn.custom_minimum_size.y = UITokens.H_BUTTON_SM
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.size_flags_stretch_ratio = 1.4 if String(b["style"]) == "PrimaryButton" else 1.0
			btn.clip_text = true
			bar.add_child(btn)
		c.add_child(bar)
	return UIKit.card_panel(c)


## Pontinho de mensagem não lida.
class UnreadDot extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(12, 12)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_circle(size * 0.5, 5.0, UIColors.ACCENT)
