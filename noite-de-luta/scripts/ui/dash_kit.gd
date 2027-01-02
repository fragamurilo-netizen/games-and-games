class_name DashKit
extends RefCounted
const UfcArt := preload("res://scripts/ui/brand/ufc_art.gd")
## Peças do painel inicial dos dois papéis: o cartão da casa (identidade, caixa com tendência e
## números), a agenda das próximas semanas e as faixas que rolam para o lado (equipe, campeões).


## "12 dez" (sem o dia da semana).
static func short_date(week: int) -> String:
	return GameWorld.fight_date_text(week, false).trim_prefix("sáb, ")


## Semanas até a virada do ano (a cerimônia dos prêmios), ou -1 se está longe.
static func awards_week(w: GameWorld) -> int:
	for k in range(1, 9):
		if int(GameWorld.date_of(w.week + k)["year"]) > w.year():
			return w.week + k
	return -1


## Manchete e resumo à moda do ufc.com.br: o que vem antes dos dois-pontos vira o título em caixa
## alta ("ROCÍO GARCÍA ASSINA COM O UFC") e o resto, o resumo; frase curta vira só título. Frase
## longa sem dois-pontos fica como texto. Devolve [título, resumo].
static func headline_split(text: String) -> Array:
	# A frase é traduzida inteira antes do corte: metade dela não casa com molde nenhum.
	var s := I18n.t(text.strip_edges())
	var k := s.find(": ")
	if k >= 12 and k <= 78:
		return [s.substr(0, k), s.substr(k + 2).strip_edges()]
	if s.length() <= 72 and not s.contains("\n"):
		return [s.trim_suffix("."), ""]
	# Sem dois-pontos, a primeira frase é a manchete: antes o texto comprido saía inteiro na letra
	# do resumo e a lista de notícias ficava com dois tamanhos sem motivo.
	var from := 0
	while true:
		var stop := s.find(". ", from)
		if stop < 0:
			break
		var word := s.substr(0, stop).get_slice(" ", s.substr(0, stop).get_slice_count(" ") - 1)
		if stop >= 18 and stop <= 116 and word.length() > 3:
			return [s.substr(0, stop), s.substr(stop + 2).strip_edges()]
		from = stop + 2
	return [s.trim_suffix("."), ""] if s.length() <= 116 and not s.contains("\n") else ["", s]


static func _news_row(w: GameWorld, n: Dictionary, hats: Dictionary, site: bool = false, read: Callable = Callable()) -> PanelContainer:
	var h := UIKit.hbox(UITokens.S2)
	var ids: Array = n.get("fighters", [])
	if not ids.is_empty() and w.fighter(int(ids[0])) != null:
		var p := FightKit.portrait(w, w.fighter(int(ids[0])), 56)
		p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		h.add_child(p)
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var kind := String(n.get("kind", ""))
	var cap := UIKit.label("%s · %s" % [I18n.t(String(hats.get(kind, "Notícia"))), I18n.t(w.weeks_from_now(int(n["week"])))], "Caps")
	if kind in ["cinturao", "marco", "premio", "hall", "meta", "conquista"]:
		cap.add_theme_color_override(&"font_color", UIColors.GOLD)
	elif kind in ["equipe", "organizacao", "tv", "apoio"]:
		cap.add_theme_color_override(&"font_color", UIColors.ACCENT)
	elif kind == "rivalidade":
		cap.add_theme_color_override(&"font_color", UIColors.ORANGE)
	v.add_child(cap)
	if site:
		# 3.26: no site Combate a notícia vem como no ufc.com.br, manchete condensada em caixa
		# alta e o resumo embaixo, em cinza.
		var parts := headline_split(String(n["text"]))
		if String(parts[0]) != "":
			var hl := UIKit.label(String(parts[0]), "H3", true)
			hl.uppercase = true
			hl.add_theme_font_override(&"font", BrandLogo.font(820, 72))
			hl.add_theme_font_size_override(&"font_size", 26 if bool(n.get("important", false)) else 23)
			v.add_child(hl)
		if String(parts[1]) != "":
			v.add_child(UIKit.label(String(parts[1]), "Small" if String(parts[0]) != "" else "", true))
	else:
		v.add_child(UIKit.label(String(n["text"]), "H3" if bool(n.get("important", false)) else "", true))
	h.add_child(v)
	if read.is_valid():
		return UIKit.tap_row(h, read)
	var cb := Callable()
	if not ids.is_empty():
		var fid := int(ids[0])
		cb = func(): UIManager.push("fighter", {"id": fid})
	elif kind in ["meta", "apoio", "conquista"]:
		var tab := String({"meta": "metas", "apoio": "apoio", "conquista": "conquistas"}[kind])
		cb = func(): UIManager.push("season", {"tab": tab})
	return UIKit.tap_row(h, cb)


# --- Virada da semana ---------------------------------------------------------------------

## As pendências abertas agora (para comparar depois de avançar a semana).
static func open_keys(w: GameWorld) -> Array:
	var out: Array = []
	for m: Dictionary in Inbox.pending(w):
		out.append(String(m.get("key", "")))
	return out


## No máximo de semanas que o Adiantar fecha de uma vez.
const SKIP_MAX := 12
## A virada da semana está em andamento (segura o segundo toque no botão).
static var closing := false


## Fecha a semana a partir do Início (dos dois papéis). Com `many`, segue fechando até aparecer
## algo que peça o jogador: uma luta da casa ou uma noite da liga, uma novidade com prazo ou peso
## na caixa de entrada (Inbox.interrupts; no presidente, qualquer novidade), a gala, os sócios ou
## o caixa no vermelho. A conta roda fora da tela (o aviso anima). No empresário, duas semanas ou
## mais terminam no resumo do período (PeriodSheet).
static func close_week(screen: BaseScreen, many: bool = false) -> void:
	if closing or GameManager.world == null:
		return
	if FullCareer.locked(GameManager.world):
		UIManager.push("full_career")
		return
	closing = true
	var w := GameManager.world
	var t := w.user_team()
	if not w.is_president() and t.balance < 0.0 and w.user_fighters().is_empty():
		UIManager.toast("Caixa negativo e ninguém para lutar. Corte custos na Academia.", UIColors.RED)
	var cash := t.balance
	var keys := open_keys(w)
	var snap := PeriodSheet.take(w) if many and not w.is_president() else {}
	if many:
		await UIManager.busy("Adiantando…", "Para na próxima luta ou no que tiver prazo. Toque para parar." if not w.is_president() else "Para na próxima novidade. Toque para parar.")
	else:
		var trip := WeekTrip.make(w, UIManager.wait_expect("viagem"))
		if trip != null:
			await UIManager.busy_scene(trip, "viagem")
		else:
			await UIManager.busy("Fechando a semana…")
	GameManager.batch = many
	var n := 0
	while true:
		await GameManager.advance_week_async()
		n += 1
		if not many or n >= SKIP_MAX or UIManager.busy_tapped or FullCareer.locked(GameManager.world) or needs_player(GameManager.world, keys, cash):
			break
		UIManager.busy_text("Semana de %s" % GameWorld.week_short(GameManager.world.week))
	GameManager.batch = false
	UIManager.busy_done()
	closing = false
	w = GameManager.world
	if w == null:
		return
	week_turn(w, cash, keys, n)
	WeekTrip.warm(w)
	free_year_notice(w)
	if not is_instance_valid(screen) or UIManager.current() != screen:
		return
	if screen.screen_name != "hub":
		# A semana virou de outra área (a tecla da barra): o que mudou está no Início.
		UIManager.switch_area("hub")
		screen = UIManager.current()
	else:
		screen.intro_pending = true
		screen.refresh()
		screen.play_intro()
	screen.scroll_to_top()
	SeasonKit.after_week(w, screen.refresh)
	if many and not snap.is_empty():
		PeriodSheet.open(w, snap, n)


## Edição da loja sem a compra: avisa nas últimas semanas do ano grátis.
static func free_year_notice(w: GameWorld) -> void:
	var text := FullCareer.warning(w)
	if text != "":
		UIManager.toast(I18n.t(text), UIColors.GOLD)


## Há algo novo que pede o jogador? (É o que faz o Adiantar parar.)
static func needs_player(w: GameWorld, open_before: Array, cash_before: float) -> bool:
	if w == null:
		return true
	if w.is_president():
		if Org.night_this_week(w) != null:
			return true
	else:
		# Luta da casa e proposta no fim do prazo param o Adiantar, a não ser que estejam com o
		# assistente (ver Assistant).
		if not Career.pending_user_bouts(w).is_empty() and not Assistant.on(w, "lutas"):
			return true
		# Proposta de luta na última semana de validade: para aqui, para ela não vencer sozinha.
		for o: Dictionary in w.offers:
			if int(o.get("expires", w.week + 99)) <= w.week and not Assistant.on(w, "propostas"):
				return true
		# Patrocínio no fim do prazo: idem.
		if not Assistant.on(w, "negocios"):
			for o: Dictionary in Business.offers(w):
				if int(o.get("expires", w.week + 99)) <= w.week:
					return true
	if not Season.event(w).is_empty() or Season.gala_pending(w):
		return true
	var t := w.user_team()
	if t != null and t.balance < 0.0 and cash_before >= 0.0:
		return true
	# Pendência nova só para o Adiantar se tiver prazo ou pesar (Inbox.interrupts); a proposta
	# comum e os lembretes esperam a próxima parada.
	Inbox.scan(w)
	for m: Dictionary in Inbox.pending(w):
		if not open_before.has(String(m.get("key", ""))) and (w.is_president() or Inbox.interrupts(m)):
			return true
	return false


## A semana virou: o som, a faixa com a data nova e o que mudou (caixa e novidades na caixa de
## entrada). `cash_before` e `open_before` são de antes de avançar.
static func week_turn(w: GameWorld, cash_before: float, open_before: Array, weeks: int = 1) -> void:
	Sfx.play("week", -6.0)
	var t := w.user_team()
	var lines: Array = []
	if weeks > 1:
		lines.append(["%d semanas" % weeks, UIColors.TEXT])
	var d := (t.balance - cash_before) if t != null else 0.0
	if absf(d) >= 1.0:
		lines.append(["%s%s no caixa" % ["+" if d >= 0.0 else "−", Fmt.money(absf(d))], UIColors.GREEN if d >= 0.0 else UIColors.RED])
	# O que o assistente fez nessas semanas: as lutas que ele levou no córner e quantas decisões.
	var did := Assistant.since(w, w.week - weeks + 1)
	var calls := 0
	for e: Dictionary in did:
		if bool(e.get("r", false)):
			lines.append([String(e["t"]), UIColors.GREEN if int(e["k"]) > 0 else (UIColors.RED if int(e["k"]) < 0 else UIColors.TEXT)])
		elif String(e.get("a", "")) != "":
			calls += 1
	if calls > 0:
		lines.append([Fmt.plural(calls, "decisão do assistente", "decisões do assistente"), UIColors.TEXT])
	var fresh := 0
	for m: Dictionary in Inbox.pending(w):
		if not open_before.has(String(m.get("key", ""))):
			fresh += 1
	if fresh > 0:
		lines.append([Fmt.plural(fresh, "novidade", "novidades"), UIColors.GOLD])
		later(0.5, "mail", -9.0)
	UIManager.banner("Semana de " + GameWorld.week_short(w.week), lines)


## Um som daqui a pouco (para não empilhar tudo no mesmo instante).
static func later(delay: float, sound: String, db: float = 0.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	tree.create_timer(delay).timeout.connect(func(): Sfx.play(sound, db))


## O cenário acabou nesta semana (cumprido ou não): avisa uma vez, com a medalha se veio.
static func scenario_end(w: GameWorld) -> void:
	var st := Scenarios.state(w)
	if st == "" or bool(w.scenario.get("seen", false)):
		return
	w.scenario["seen"] = true
	GameManager.save_now()
	var d := Scenarios.info(Scenarios.id_of(w))
	var weeks := int(w.scenario.get("at", w.week)) - int(w.scenario.get("start", 0))
	if st == "ok":
		Sfx.play("win", -4.0)
		UIManager.info("Medalha: %s" % String(d.get("name", "")), "%s Cumprido em %s. A carreira continua daqui." % [Scenarios.goal(Scenarios.id_of(w)), Fmt.plural(weeks, "semana", "semanas")])
	else:
		UIManager.info("Cenário encerrado", "A meta não saiu desta vez. %s. A carreira continua daqui, e dá para tentar de novo numa carreira nova." % Scenarios.progress(w))
