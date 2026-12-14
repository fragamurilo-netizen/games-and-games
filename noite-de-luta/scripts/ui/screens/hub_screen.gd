extends BaseScreen
const Secretary := preload("res://scripts/ui/assistant_link.gd")
## Início da academia, numa dobra: em cima a próxima ação (a noite de luta, a próxima luta ou a
## decisão mais urgente), depois o que espera decisão em cartões com os botões (resolver sem sair
## daqui), três números da casa e a entrada do Mundo (temporada, agenda, Combate, notícias e o
## resto, em hub_world_screen.gd). O botão fecha a semana.

func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Início"


func on_show() -> void:
	super.on_show()
	var w := world()
	if w != null:
		(func(): SeasonKit.board_event(w, refresh)).call_deferred()


func refresh() -> void:
	var w := world()
	if w == null:
		return
	TutorialKit.sync(w)
	Inbox.scan(w)
	screen_subtitle = "Semana de " + GameWorld.week_short(w.week)
	UIManager.refresh_chrome()
	var c := reset()
	var t := w.user_team()
	var mine := w.user_fighters()
	var weekly := Career.weekly_net(w)
	# Primeiro o que a semana pede: a luta de hoje (ou a próxima), o passo do guia e o que espera
	# decisão, com os botões no cartão. A casa em três números; o resto no Mundo.
	var pending := Career.pending_user_bouts(w)
	for b: Bout in pending:
		c.add_child(_fight_night(w, b))
	var hero := 0
	if pending.is_empty():
		var nxt := _next_fight(w, mine)
		if nxt != null:
			c.add_child(nxt)
			hero = 1
	var guide := TutorialKit.hub_card(w, refresh)
	if guide != null:
		c.add_child(guide)
	var busy := pending.size() + hero + (1 if guide != null else 0)
	c.add_child(InboxKit.decide_block(w, refresh, 1 if busy >= 1 else 2, ["noite"] if not pending.is_empty() else []))
	c.add_child(Secretary.make(w))
	var best := DashKit.best_rank(w, mine)
	c.add_child(DashKit.numbers(w, [
		[Fmt.money(t.balance), "Caixa", UIColors.RED if t.balance < 0.0 else Color(0, 0, 0, 0)],
		[("+" if weekly > 0.0 else "") + Fmt.money(weekly), "Fixo por semana", UIColors.RED if weekly < 0.0 else Color(0, 0, 0, 0)],
		[best, "Melhor ranking", UIColors.GOLD if best == "Campeão" else Color(0, 0, 0, 0)]], func(): UIManager.push("hub_world")))
	c.add_child(DashKit.world_row(w, func(): UIManager.push("hub_world")))
	columnize(c, 0, 2, pending.size() + hero)
	SeasonKit.celebrate(w)
	DashKit.scenario_end(w)
	var foot := footer()
	if pending.is_empty():
		# Semana sem luta: fechar uma, ou adiantar até aparecer algo para decidir. (Com o guia dos
		# primeiros passos na tela fica só o botão de uma semana.)
		var adv := UIKit.button("Avançar semana", "PrimaryButton", func(): DashKit.close_week(self, false), "fast")
		if guide != null:
			foot.add_child(adv)
		else:
			var arow := UIKit.hbox(UITokens.S2)
			var skip := UIKit.button("Adiantar", "GhostButton", func(): DashKit.close_week(self, true), "skip")
			skip.custom_minimum_size.y = 76
			skip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			skip.size_flags_stretch_ratio = 0.6
			arow.add_child(skip)
			adv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			arow.add_child(adv)
			foot.add_child(arow)
	elif Assistant.on(w, "lutas"):
		# Córner com o assistente: a semana fecha e ele leva a luta; dá para ir assistir mesmo assim.
		var b1: Bout = pending[0]
		var row1 := UIKit.hbox(UITokens.S2)
		var watch := UIKit.button("Ir para a luta", "GhostButton", func(): UIManager.push("fight_plan", {"bout": b1.id}))
		watch.custom_minimum_size.y = 76
		watch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		watch.size_flags_stretch_ratio = 0.8
		row1.add_child(watch)
		var adv1 := UIKit.button("Avançar semana", "PrimaryButton", func(): DashKit.close_week(self, false), "fast")
		adv1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row1.add_child(adv1)
		foot.add_child(row1)
	else:
		# Luta da casa nesta semana: assistir (com o plano) ou resolver na hora. Sem botão travado.
		var b0: Bout = pending[0]
		var row := UIKit.hbox(UITokens.S2)
		var sim := UIKit.button("Simular", "GhostButton", func(): _simulate(b0))
		sim.custom_minimum_size.y = 76
		sim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sim.size_flags_stretch_ratio = 0.6
		row.add_child(sim)
		var go := UIKit.button("Ir para a luta", "PrimaryButton", func(): UIManager.push("fight_plan", {"bout": b0.id}))
		go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(go)
		foot.add_child(row)
	# A equipe e os campeões ficam prontos em segundo plano: abrir Equipe e Rankings não espera.
	Portraits.prewarm(w, mine)
	var champs: Array = []
	for div: String in w.champions:
		champs.append(w.fighter(int(w.champions[div])))
	Portraits.prewarm(w, champs)


## Resolve a luta na hora, com o plano do técnico, e mostra o resultado.
func _simulate(b: Bout) -> void:
	var w := world()
	if b == null or b.status != "marcada":
		refresh()
		return
	var side := 0 if w.is_user_fighter(w.fighter(b.a)) else 1
	var me := w.fighter(b.a if side == 0 else b.b)
	var opp := w.fighter(b.b if side == 0 else b.a)
	var e := Career.engine_for(w, b, true)
	e.set_plan(side, FightPlan.suggest(me, opp))
	var res := e.run_all()
	Career.resolve(w, b, res, e)
	FightScreen.keep_log(b, e)
	GameManager.save_now()
	UIManager.push("fight", {"bout": b.id, "fresh": true})


func _fight_night(w: GameWorld, b: Bout) -> Control:
	return UIKit.ink_card(func(card: VBoxContainer): _fight_night_body(w, b, card), UITokens.S1)


func _fight_night_body(w: GameWorld, b: Bout, card: VBoxContainer) -> void:
	var ev := w.event(b.event_id)
	var head := UIKit.hbox(8)
	var k := UIKit.kicker("Noite de luta")
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(k)
	if b.title or b.interim:
		head.add_child(UIKit.pill("Cinturão" if b.title else "Interino", UIColors.GOLD))
	head.add_child(UIKit.pill("Hoje", UIColors.RED))
	card.add_child(head)
	var t := UIKit.label(ev.name, "Title")
	t.uppercase = true
	card.add_child(UIKit.fit_font(t, 28))
	card.add_child(UIKit.label("%s · %s · %s" % [GameWorld.fight_date_text(b.week), ev.city, Matchmaker.division_short(b.division)], "Small"))
	card.add_child(UIKit.gap(4))
	card.add_child(FightKit.faceoff(w, w.fighter(b.a), w.fighter(b.b), 210))
	# A coletiva da semana da luta: o adversário fala, o seu lutador responde (Press).
	var press := PressKit.presser_block(w, b, refresh)
	if press != null:
		card.add_child(UIKit.gap(4))
		card.add_child(press)


## Sem luta nesta semana: a próxima da equipe, com a contagem e o camp.
func _next_fight(w: GameWorld, mine: Array) -> Control:
	var best: Bout = null
	var who: Fighter = null
	for f: Fighter in mine:
		var b := Camp.bout_of(w, f)
		if b != null and b.week > w.week and (best == null or b.week < best.week):
			best = b
			who = f
	if best == null:
		return null
	var ev := w.event(best.event_id)
	var left := best.week - w.week
	var p := UIKit.ink_card(func(card: VBoxContainer): _next_fight_body(w, best, who, ev, left, card), UITokens.S1)
	var fid := who.id
	var tap := Button.new()
	tap.theme_type_variation = "RowOverlay"
	tap.pressed.connect(func():
		Sfx.click()
		UIManager.push("fighter", {"id": fid, "tab": "treino"}))
	UIKit.attach_row_overlay(p, tap)
	return p


func _next_fight_body(w: GameWorld, best: Bout, who: Fighter, ev: FightEvent, left: int, card: VBoxContainer) -> void:
	var head := UIKit.hbox(8)
	var el := UIKit.kicker("Próxima luta")
	el.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(el)
	if best.title or best.interim:
		head.add_child(UIKit.pill("Cinturão" if best.title else "Interino", UIColors.GOLD))
	head.add_child(UIKit.pill("Faltam %s" % Fmt.plural(left, "semana", "semanas"), UIColors.BLUE))
	card.add_child(head)
	if ev != null:
		var en := UIKit.label(ev.name, "Section")
		en.uppercase = true
		card.add_child(UIKit.fit_font(en, 22))
	var info := UIKit.label("%s · %s" % [GameWorld.fight_date_text(best.week, false), ev.city if ev != null else ""], "Small")
	info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.add_child(info)
	card.add_child(UIKit.gap(2))
	card.add_child(FightKit.faceoff(w, w.fighter(best.a), w.fighter(best.b), 130))
	if Camp.in_window(w, who) or float(who.camp.get("pts", 0.0)) > 0.0:
		var pts := float(Camp.ensure(w, who).get("pts", 0.0))
		var row := UIKit.hbox(UITokens.S2)
		row.add_child(UIKit.label("Camp", "Caps"))
		var bar := UIKit.bar(0.0, 100.0, UIColors.ACCENT, 8)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Anim.grow(bar, "value", pts, 0.4, 0.05)
		row.add_child(bar)
		row.add_child(UIKit.label("%d%% · %s" % [int(round(pts)), Camp.label(pts).to_lower()], "Caps"))
		card.add_child(row)
	elif Camp.starts_in(w, who) > 0:
		var cl := UIKit.label("O camp de %s começa em %s." % [who.short_name(), Fmt.plural(Camp.starts_in(w, who), "semana", "semanas")], "Small")
		cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card.add_child(cl)

