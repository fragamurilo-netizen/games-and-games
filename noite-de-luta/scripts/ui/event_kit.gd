class_name EventKit
extends RefCounted
const Flag := preload("res://scripts/ui/components/nation_flag.gd")
const Metrics := preload("res://scripts/ui/components/fight_metrics.gd")
## Peças das telas de montagem dos eventos: o termômetro de hype com os motivos, as etiquetas
## de uma luta (cinturão interino, rivalidade, revanche), o card em blocos (luta principal,
## co-principal, card principal, preliminares) e os cartões de sede, ingresso e contrato de TV.
## Cores só da paleta: o termômetro vai do azul (frio) ao vermelho (pegando fogo).


## Cor da faixa do termômetro em que o valor está.
static func tone_color(v: float) -> Color:
	match Hype.tone(v):
		0:
			return UIColors.BLUE
		1:
			return UIColors.MUTED
		2:
			return UIColors.MUTED.lerp(UIColors.ORANGE, 0.6)
		3:
			return UIColors.ORANGE
	return UIColors.RED


## "+10", "−4", "+2,5".
static func pts_text(p: float) -> String:
	var a := absf(p)
	var s := str(int(round(a)))
	if a < 9.95 and absf(a - round(a)) > 0.05:
		s = Fmt.dec(a, 1)
	return ("+" if p > 0.0 else "−") + s


## Lista de motivos: o texto à esquerda e os pontos que ele soma (verde) ou tira (vermelho).
static func reasons(parent: Container, rs: Array, limit: int = 0) -> void:
	var n := 0
	for r: Array in rs:
		if limit > 0 and n >= limit:
			break
		var pts := float(r[1])
		var h := UIKit.hbox(10)
		var l := UIKit.label(String(r[0]), "Small", true)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		if absf(pts) >= 0.05:
			var t := UIKit.colored(pts_text(pts), UIColors.GREEN if pts > 0.0 else UIColors.RED, "Small")
			t.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			h.add_child(t)
		parent.add_child(h)
		n += 1


## O termômetro: nome da faixa, o número, a barra de cinco faixas e os motivos. `h` é o que
## `Hype.event` ou `Hype.pair` devolvem. Com `main` (noite), os motivos da luta principal vêm
## embaixo.
## `limit` > 0 mostra só os motivos que mais pesam (para folhas e cartões pequenos).
static func thermometer(h: Dictionary, title: String = "Termômetro da noite", note: String = "", boxed: bool = true, limit: int = 0) -> Control:
	var v := float(h.get("value", 0.0))
	var col := tone_color(v)
	var card := UIKit.card("Card", UITokens.S1) if boxed else UIKit.vbox(UITokens.S1)
	var head := UIKit.hbox(12)
	var tl := UIKit.vbox(0)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.add_child(UIKit.eyebrow(title))
	tl.add_child(UIKit.colored(Hype.label(v), col, "Section"))
	head.add_child(tl)
	var num := UIKit.colored(str(int(round(v))), col, "Title")
	num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(num)
	card.add_child(head)
	var hb := HeatBar.new()
	hb.value = v
	card.add_child(hb)
	var rs: Array = h.get("reasons", [])
	if limit > 0 and rs.size() > limit:
		var order: Array = rs.duplicate()
		order.sort_custom(func(x: Array, y: Array) -> bool: return absf(float(x[1])) > absf(float(y[1])))
		var keep: Array = order.slice(0, limit)
		var rest := 0.0
		for r: Array in order.slice(limit):
			rest += float(r[1])
		reasons(card, rs.filter(func(r: Array) -> bool: return keep.has(r)))
		reasons(card, [["E mais %s" % Fmt.plural(rs.size() - limit, "motivo menor", "motivos menores"), rest]])
	else:
		reasons(card, rs)
	var main: Dictionary = h.get("main", {})
	var mrs: Array = main.get("reasons", [])
	if not mrs.is_empty():
		card.add_child(UIKit.separator())
		card.add_child(UIKit.eyebrow("Por que a luta principal vende"))
		reasons(card, mrs)
	if note != "":
		card.add_child(UIKit.label(note, "Small", true))
	return UIKit.card_panel(card) if boxed else card


## Linha curta para listas: "Hype 74 · Quente" na cor da faixa.
static func hype_tag(v: float, long: bool = false) -> Label:
	var t := "Hype %d · %s" % [int(round(v)), Hype.label(v)] if long else "Hype %d" % int(round(v))
	return UIKit.colored(t, tone_color(v), "Caps")


## Etiqueta que mais importa numa luta: [texto, cor] ("" quando não há).
static func bout_tag(w: GameWorld, b: Bout) -> Array:
	if b.interim:
		return ["Cinturão interino", UIColors.GOLD]
	if b.title:
		var it := int(w.interim.get(b.division, -1))
		if it >= 0 and b.has(it) and b.has(int(w.champions.get(b.division, -1))):
			return ["Unificação", UIColors.GOLD]
		return ["Cinturão" if b.title_for < 0 else "Cinturão vago", UIColors.GOLD]
	var heat := Rivalry.heat(w, w.fighter(b.a), w.fighter(b.b))
	if heat >= 20.0:
		return [Rivalry.label(heat), UIColors.ORANGE]
	return ["", Color(0, 0, 0, 0)]


## "Revanche", "Trilogia"... só antes de a luta acontecer.
static func rematch_text(w: GameWorld, b: Bout) -> String:
	if b.status != "marcada":
		return ""
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	return Rivalry.rematch_kind(fa, fb) if fa != null and fb != null else ""


## Os cinturões de ligas e circuitos não alteram o indicador `title`
## reservado à organização principal da carreira.
static func stakes(b: Bout) -> String:
	if b.lg == "vfl:f":
		return "Final"
	if b.interim:
		return "Cinturão interino"
	if b.title or b.lg == "zen:t" or b.belt != "":
		return "Cinturão"
	return ""


static func _caption(text: String, font: Font, px: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := UIKit.colored(text, color)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", px)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = align
	return UIKit.fit_font(l, 16)


static func _section(look: Dictionary, label: String, hint: String) -> Control:
	var row := UIKit.hbox(UITokens.S2)
	var sb := StyleBoxFlat.new()
	sb.bg_color = look.panel
	row.add_child(_caption(label.to_upper(), OrgLook.title_font(look), UITokens.F_BODY, look.accent))
	if hint != "":
		row.add_child(UIKit.colored(hint, Color.WHITE, "Caps"))
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override(&"panel", sb)
	bar.add_child(UIKit.margin(row, 12, 6, 12, 6))
	return bar


## Os pares são os do evento registrado, mesmo se já começou outra
## temporada. O avanço administrativo em empates só é exibido com o ID
## exato da luta, sem reclassificar um empate como vitória no cartel.
static func tournament(w: GameWorld, ev: FightEvent, cb: Callable) -> Control:
	var box := UIKit.vbox(UITokens.S2)
	var look := OrgLook.of_event(w, ev)
	var path := preload("res://scripts/systems/tournament_path.gd")
	var by_div := {}
	for b: Bout in Card.bouts(w, ev):
		if not path.valid(b):
			continue
		if not by_div.has(b.division):
			by_div[b.division] = []
		by_div[b.division].push_back(b)
	for div: String in by_div:
		var group: Array = by_div[div]
		var stage := String((group[0] as Bout).lg).get_slice(":", 1)
		var name := Matchmaker.division_short(div)
		box.add_child(_section(look, name, String(Leagues.STAGE_NAMES.get(stage, ""))))
		var readings := {}
		for b: Bout in group:
			readings[b.id] = path.read(w,b)
		# O card é ordenado por apelo; na chave vale a ordem oficial quando registrada.
		group.sort_custom(func(a: Bout, b: Bout) -> bool:
			var left := int(readings[a.id].slot)
			var right := int(readings[b.id].slot)
			return a.id < b.id if left == right else (left >= 0 and (right < 0 or left < right)))
		for b: Bout in group:
			var recorded: Dictionary = readings[b.id]
			var block := UIKit.hbox(12)
			var code := _caption("%02d" % (int(recorded.slot) + 1) if int(recorded.slot) >= 0 else "·", RosterKit.name_font(w), UITokens.F_SECTION, UIColors.MUTED)
			code.custom_minimum_size.x = 32
			code.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			block.add_child(code)
			var stack := UIKit.vbox(0)
			stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var a := w.fighter(b.a)
			var z := w.fighter(b.b)
			if a == null or z == null:
				block.free()
				stack.free()
				continue
			for f: Fighter in [a,z]:
				var corner := UIKit.hbox(12)
				corner.add_child(Flag.make(f.nation, 26))
				var through := b.status == "feita" and f.id == int(recorded.qualified)
				corner.add_child(_caption(f.display_name().to_upper(), RosterKit.name_font(w), UITokens.F_BODY, UIColors.GREEN if through else UIColors.TEXT))
				if through:
					var label := "Avança"
					if stage == "f":
						label = "Título" if recorded.state == "title" or float(recorded.award) > 0.0 else "A confirmar"
					corner.add_child(UIKit.colored(label, UIColors.GREEN, "Caps"))
				elif b.status == "marcada":
					corner.add_child(UIKit.label(f.record_text(), "Meta"))
				stack.add_child(corner)
			block.add_child(stack)
			if b.status == "feita":
				var result := I18n.t("Resultado anulado") if b.result.get("overturned",false) else (I18n.t("Sem resultado") if recorded.decision == "void" else RosterKit._middle_text(w,b,a,z))
				block.add_child(UIKit.fit_font(UIKit.label(result, "Meta", true), UITokens.F_SMALL))
			var row := UIKit.tap_row(UIKit.margin(block, 12, 6, 12, 6), cb.bind(b))
			var target := row.find_child("Tap", true,false) as Button
			target.accessibility_name = "%s vs %s" % [a.display_name(), z.display_name()]
			box.add_child(row)
	return box


## Cartões de torneio em duas linhas com bandeiras e cartel. As outras
## ligas apresentam os dois cantos lado a lado, com o resultado no centro.
static func _fight(w: GameWorld, ev: FightEvent, b: Bout, look: Dictionary, cb: Callable, with_hype: bool) -> Control:
	var end := b.status == "feita"
	var winner := int(b.result.get("winner_id", -1))
	var bracket := ev.kind == "vfl"
	var east := ev.kind == "zen"
	var card := UIKit.vbox(UITokens.S1)
	var top := UIKit.hbox(UITokens.S1)
	var title := stakes(b)
	var line := Matchmaker.division_short(b.division)
	if title != "":
		line = title + " · " + line
	elif b.lg.begins_with("vfl:"):
		line += " · " + String(Leagues.STAGE_NAMES.get(b.lg.get_slice(":", 1), ""))
	elif rematch_text(w, b) != "":
		line += " · " + rematch_text(w, b)
	line += " · %d rounds" % b.rounds
	var shade := UIColors.readable_on(look.stripe, [UIColors.SURFACE])
	top.add_child(_caption(line.to_upper(), RosterKit.name_font(w), UITokens.F_META, shade, HORIZONTAL_ALIGNMENT_CENTER if east else HORIZONTAL_ALIGNMENT_LEFT))
	if with_hype and b.status == "marcada":
		top.add_child(hype_tag(Hype.bout_value(w, b)))
	card.add_child(top)
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	var price := Combate.odds(fa, fb, w) if not end else 0.5
	var pair: BoxContainer = UIKit.vbox(0) if bracket else UIKit.hbox(UITokens.S1)
	for i in 2:
		var f := fa if i == 0 else fb
		var right := i == 1 and not bracket
		var won := end and f.id == winner
		var tone := UIColors.GREEN if won else UIColors.TEXT
		var align := HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
		var face := FightKit.cutout(w, f, 70 if bracket else (112 if east else 90), right, 1.22)
		if not UIColors.light:
			BrandBackdrop.portrait_panel(face)
		var label := _caption((f.display_name() if bracket else f.short_name()).to_upper(), RosterKit.name_font(w), UITokens.F_SECTION, tone, align)
		var corner := UIKit.hbox(UITokens.S1)
		corner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var summary := ""
		if won:
			summary = "Vitória" if not bracket else RosterKit._middle_text(w, b, fa, fb)
		elif not end:
			summary = RosterKit.american_odds(price if i == 0 else 1.0 - price)
		if bracket:
			corner.add_child(face)
			corner.add_child(Flag.make(f.nation, 27))
			corner.add_child(label)
			if summary != "":
				var quote := UIKit.colored(summary, tone, "Meta")
				quote.tooltip_text = "Cotação" if not end else "Resultado"
				corner.add_child(quote)
				corner.add_child(UIKit.label("·", "Meta"))
			corner.add_child(UIKit.label(f.record_text(), "Meta"))
		else:
			var names := UIKit.vbox(0)
			names.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var flags := UIKit.hbox(6)
			flags.alignment = BoxContainer.ALIGNMENT_END if right else BoxContainer.ALIGNMENT_BEGIN
			flags.add_child(Flag.make(f.nation, 24))
			flags.add_child(UIKit.label(f.record_text(), "Meta"))
			names.add_child(flags)
			if f.last != "" and f.first != "":
				var given := _caption(f.first.to_upper(), RosterKit.name_font(w), UITokens.F_META, UIColors.MUTED, align)
				names.add_child(label if f.family_first else given)
				names.add_child(given if f.family_first else label)
			else:
				names.add_child(label)
			if east and not end:
				var form := String(Leagues.zen_form(w, f).form)
				if form != "":
					names.add_child(_caption(form, RosterKit.name_font(w), UITokens.F_CAPTION, UIColors.MUTED, align))
			if summary != "":
				names.add_child(_caption(summary.to_upper(), RosterKit.name_font(w), UITokens.F_META, tone, align))
			corner.add_child(names if right else face)
			corner.add_child(face if right else names)
		pair.add_child(corner)
		if i == 0:
			if bracket:
				pair.add_child(UIKit.separator())
			else:
				var mark := UIKit.colored("VS", shade, "Caps")
				pair.add_child(mark)
	card.add_child(pair)
	if end and (not bracket or winner < 0):
		var result := UIKit.label(RosterKit._middle_text(w, b, fa, fb), "Meta")
		result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(result)
	var row := UIKit.tap_row(UIKit.margin(card, 12, 6, 12, 6), cb.bind(b) if cb.is_valid() else Callable())
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIColors.SURFACE
	if bracket:
		sb.border_color = look.stripe
		sb.border_width_left = 5
	row.add_theme_stylebox_override(&"panel", sb)
	return row


## O card em blocos, da luta principal para as preliminares. `cb` recebe a luta tocada.
static func card_blocks(w: GameWorld, ev: FightEvent, cb: Callable, with_hype: bool = true) -> VBoxContainer:
	var box := UIKit.vbox(UITokens.S2)
	var look := OrgLook.of_event(w, ev)
	var by := {}
	for b: Bout in Card.bouts(w, ev):
		var s := Card.slot(w, ev, b)
		if not by.has(s):
			by[s] = []
		by[s].push_front(b)
	for s: String in Card.SLOT_ORDER:
		var group: Array = by.get(s, [])
		if group.is_empty():
			continue
		var note := Fmt.plural(group.size(), "luta", "lutas") if group.size() > 1 else ""
		if not ev.done and s in ["principal", "prelim"]:
			note = "%dh · %s" % [Broadcast.block_hour(ev, "prelim" if s == "prelim" else "main", w), Broadcast.time_zone(w, ev)]
		box.add_child(_section(look, Card.slot_name(s), note))
		for b: Bout in group:
			box.add_child(_fight(w, ev, b, look, cb, with_hype))
	return box


## Cartão "Sede e ingressos" da noite: cidade, arena, preço e a procura contra a lotação.
static func venue_card(w: GameWorld, ev: FightEvent, pr: Dictionary, cb: Callable) -> PanelContainer:
	var card := UIKit.card("Card", UITokens.S1)
	var locked := Venue.locked(w, ev)
	card.add_child(UIKit.section_header("Sede e ingressos", "Mudar" if not (ev.done or ev.closed) else "", cb))
	card.add_child(UIKit.kv("Sede", "%s, %s" % [ev.city, DataDB.nation_name(ev.nation)]))
	card.add_child(UIKit.kv(Venue.type_name(ev), "%s lugares" % Fmt.thousands(int(pr.get("capacity", Venue.capacity(ev))))))
	card.add_child(UIKit.kv("Ingresso %s" % String(Venue.PRICE_NAMES[clampi(ev.ticket, 0, 4)]).to_lower(), Fmt.money(float(pr.get("ticket", 0.0)))))
	var cap := int(pr.get("capacity", 1))
	var want := int(pr.get("demand", 0))
	var crowd := int(pr.get("crowd", 0))
	card.add_child(UIKit.kv("Procura", "%s pessoas" % Fmt.thousands(want), UIColors.GREEN if want >= cap else (UIColors.ORANGE if want >= cap * 0.75 else UIColors.RED)))
	var note := Venue.fill_text(ev, crowd)
	if want > cap * 1.5:
		note = "Casa cheia com folga: %s ficam de fora. Cabe um lugar maior ou um ingresso mais caro." % Fmt.thousands(want - cap)
	card.add_child(UIKit.label(note, "Small", true))
	if locked and not (ev.done or ev.closed):
		card.add_child(UIKit.colored("Ingressos à venda: sede e arena não mudam mais. O preço ainda pode mudar.", UIColors.MUTED, "Small", true))
	return UIKit.card_panel(card)


## Cartão do contrato de TV em vigor (e o aviso de propostas na mesa).
static func tv_card(w: GameWorld, cb: Callable) -> PanelContainer:
	TVDeal.ensure(w)
	var p := TVDeal.partner_of(w)
	var card := UIKit.card("CardHighlight" if TVDeal.pending(w) else "Card", UITokens.S1)
	var studio := UIKit.ink_card(func(v: VBoxContainer):
		v.add_child(UIKit.section_header("Contrato de TV", "Propostas" if TVDeal.pending(w) else "Ver", cb)))
	ArenaArt.mount(studio, ArenaArt.Scene.TV, 0.86)
	ArenaArt.shade(studio, 0.87, 0.40)
	card.add_child(studio)
	var head := UIKit.hbox(8)
	var nm := UIKit.label(String(p["name"]), "H3")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(nm)
	head.add_child(UIKit.label(String(p["kind"]), "Caps"))
	card.add_child(head)
	var values := UIKit.hbox(6)
	var left := TVDeal.weeks_left(w)
	values.add_child(Metrics.number(Fmt.money(float(w.tv.get("fee", 0.0))), I18n.t("Fight Night")))
	values.add_child(Metrics.number(Fmt.money(float(w.tv.get("fee_ppv", 0.0))), I18n.t("Numerado")))
	values.add_child(Metrics.number(I18n.t("%d sem.") % left, I18n.t("Restam"), UIColors.ORANGE if left <= TVDeal.NOTICE else UIColors.TEXT))
	card.add_child(values)
	card.add_child(Metrics.line("play", I18n.t("PPV da organização") if float(p["ppv_k"]) > 0.0 else I18n.t("PPV no contrato")))
	if w.tv.has("next"):
		var nx: Dictionary = w.tv["next"]
		card.add_child(UIKit.colored("Depois entra a %s, já assinada." % String(TVDeal.partner(String(nx["partner"]))["name"]), UIColors.GREEN, "Small", true))
	elif TVDeal.pending(w):
		card.add_child(UIKit.colored("%s na mesa. Sem decisão até o fim, o contrato renova por seis meses pagando menos." % Fmt.plural(w.tv_offers.size(), "proposta", "propostas"), UIColors.ORANGE, "Small", true))
	return UIKit.card_panel(card)


## Tabela pequena de comparação: a primeira coluna à esquerda, as outras alinhadas à direita.
## A linha escolhida fica em destaque; `colors` (opcional) pinta a última coluna de cada linha.
static func mini_table(headers: Array, rows: Array, selected: int = -1, colors: Array = []) -> GridContainer:
	var g := GridContainer.new()
	g.columns = headers.size()
	g.add_theme_constant_override(&"h_separation", 14)
	g.add_theme_constant_override(&"v_separation", 6)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in headers.size():
		var hl := UIKit.label(String(headers[i]), "Caps")
		hl.add_theme_color_override(&"font_color", UIColors.DIM)
		if i == 0:
			hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		g.add_child(hl)
	for r in rows.size():
		var row: Array = rows[r]
		for i in row.size():
			var l := UIKit.label(String(row[i]), "Small")
			l.add_theme_font_override(&"font", DataTable.tabular_font())
			var col := UIColors.TEXT if r == selected or selected < 0 else UIColors.MUTED
			if i == row.size() - 1 and r < colors.size() and (colors[r] as Color).a > 0.0:
				col = colors[r]
			l.add_theme_color_override(&"font_color", col)
			if i == 0:
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				if r == selected:
					l.text = "› " + l.text
			else:
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			g.add_child(l)
	return g


## Tabela que escolhe: cada linha é um toque. `widths` = largura das colunas depois da primeira.
## `cb` recebe o índice da linha; `locked` desliga os toques.
static func pick_table(headers: Array, rows: Array, widths: Array, selected: int, cb: Callable, colors: Array = [], locked: bool = false) -> VBoxContainer:
	var box := UIKit.vbox(2)
	var head := UIKit.hbox(10)
	for i in headers.size():
		var hl := UIKit.label(String(headers[i]), "Caps")
		hl.add_theme_color_override(&"font_color", UIColors.DIM)
		if i == 0:
			hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			hl.custom_minimum_size.x = float(widths[i - 1])
			hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		head.add_child(hl)
	box.add_child(UIKit.margin(head, 12, 0, 12, 0))
	for r in rows.size():
		var row: Array = rows[r]
		var h := UIKit.hbox(10)
		for i in row.size():
			var l := UIKit.label(String(row[i]), "H3" if i == 0 else "Small")
			if i > 0:
				l.add_theme_font_override(&"font", DataTable.tabular_font())
			var col := UIColors.TEXT if r == selected else UIColors.MUTED
			if i == row.size() - 1 and r < colors.size() and (colors[r] as Color).a > 0.0:
				col = colors[r]
			l.add_theme_color_override(&"font_color", col)
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			if i == 0:
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			else:
				l.custom_minimum_size.x = float(widths[i - 1])
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			h.add_child(l)
		var idx := r
		var tap := UIKit.tap_row(h, (func(): cb.call(idx)) if not locked else Callable(), "RowPanel", true)
		tap.custom_minimum_size.y = 58
		UIKit.set_row_selected(tap, r == selected)
		if locked and r != selected:
			tap.modulate.a = 0.6
		box.add_child(tap)
	return box


## Desliga os botões de um seletor (quando a escolha está travada).
static func lock_segment(seg: Control) -> void:
	for b in seg.find_children("*", "Button", true, false):
		(b as Button).disabled = true


## Mesma leitura para o empresário e o presidente. Quando já existe
## pesagem, mostrar o que entrou no motor, mesmo após trocar o treino.
static func add_journeys(v: Container, w: GameWorld, b: Bout) -> void:
	var saved: Array = b.weigh.get("journey", [])
	for i in 2:
		var athlete := w.fighter(b.a if i == 0 else b.b)
		var route := FightJourney.summary(saved[i] if saved.size() == 2 else FightJourney.forecast(w, athlete, b))
		if route != "":
			v.add_child(UIKit.label(athlete.short_name() + " · " + route, "Small", true))
