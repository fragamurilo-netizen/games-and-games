extends BaseScreen
const ReadKit := preload("res://scripts/ui/components/athlete_read_kit.gd")
const Board := preload("res://scripts/ui/components/corner_board.gd")
## Semana de luta: pesagem, ficha dos dois, leitura do técnico e o plano para o primeiro round.

const TargetStudy := preload("res://scripts/ui/components/target_study.gd")
const Corner := preload("res://scripts/systems/athlete_corner.gd")

static var plans: Dictionary = {} # luta e adversário dentro da carreira aberta

var _plan: Dictionary = {}
var _plan_key := ""
var _side := 0
var _open := false
## [id da tendência, ícone, texto] da leitura do adversário (repintados quando o plano muda).
var _tells_rows: Array = []
var _plan_kv: Control


const ScaleKit = preload("res://scripts/ui/scale_kit.gd")


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Noite de luta"
	show_nav = false


func refresh() -> void:
	var w := world()
	var b := w.bout(int(params["bout"]))
	var c := reset()
	if b == null or b.status != "marcada":
		c.add_child(UIKit.state_block("empty", "Esta luta já aconteceu"))
		return
	_side = 0 if w.is_user_fighter(w.fighter(b.a)) else 1
	var me := w.fighter(b.a if _side == 0 else b.b)
	var opp := w.fighter(b.b if _side == 0 else b.a)
	if _plan.is_empty():
		_plan_key = "%d/%d/%d/%d" % [w.get_instance_id(), b.id, me.id, opp.id]
		_plan = plans.get(_plan_key, Corner.opening(w, me, opp, b)).duplicate()
	var ev := w.event(b.event_id)
	screen_subtitle = "%s · %s" % [RealOrgs.title_of(w, ev), ev.city]
	UIManager.refresh_chrome()
	# Capa da noite, como a página de um evento: faixa preta, o nome da noite grande, a cidade, a
	# categoria e os dois frente a frente.
	c.add_child(UIKit.ink_card(func(top: VBoxContainer):
		var head := UIKit.hbox(8)
		var k := UIKit.kicker("Hoje · %s" % ev.city)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(k)
		if b.title or b.interim:
			head.add_child(UIKit.pill("Cinturão" if b.title else "Interino", UIColors.GOLD))
		top.add_child(head)
		var en := UIKit.label(RealOrgs.title_of(w, ev), "Big")
		en.uppercase = true
		top.add_child(UIKit.fit_font(en, 32))
		top.add_child(UIKit.label("%s · %d rounds" % [Matchmaker.division_name(b.division), b.rounds], "Small"))
		top.add_child(UIKit.gap(4))
		top.add_child(FightKit.faceoff(w, w.fighter(b.a), w.fighter(b.b), 220, true, false, ArenaArt.fight(b) == ArenaArt.Scene.TITLE))
		# Momento para mostrar: o cartaz vira imagem (Moment).
		var share := UIKit.button("Salvar o cartaz", "GhostButton", func(): Moment.save(func() -> Control: return Moment.fight_poster(w, b), "cartaz-" + ev.name), "save")
		share.size_flags_horizontal = Control.SIZE_SHRINK_END
		top.add_child(share), UITokens.S1))
	# A noite da luta cabe numa tela: os dois frente a frente, o que o técnico viu e o botão de
	# lutar. O plano inteiro, a pesagem e os números ficam a um toque para quem quiser.
	var quick := UIKit.card("Card", UITokens.S2)
	quick.add_child(UIKit.kicker("Plano de jogo"))
	var qr := UIKit.hbox(UITokens.S2)
	var qi := UIKit.icon_rect("whistle", 24, UIColors.ACCENT)
	qi.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	qr.add_child(qi)
	qr.add_child(UIKit.label(PlanEditor.coach_read(me, opp), "", true))
	quick.add_child(qr)
	var footage := FightStudy.tape(w, opp, me.id)
	if footage.n > 0:
		quick.add_child(UIKit.label(I18n.t("Histórico de %s") % opp.short_name(), "Caps", true))
		quick.add_child(UIKit.label(FightStudy.summary(footage), "Small", true))
	var targets := FightStudy.targets(w, opp)
	if not targets.is_empty():
		quick.add_child(UIKit.button(I18n.t("Estudar alvos e ajustar o plano"), "GhostButton", func():
			TargetStudy.open(opp, targets, _plan, func():
				plans[_plan_key] = _plan.duplicate()
				refresh()), "tactics"))
	_tells_rows = []
	var tl := FightTells.of(opp)
	if not tl.is_empty():
		# A leitura do adversário: o que a fita e o olheiro mostram. Verde é o que o plano já explora.
		quick.add_child(UIKit.label("Leitura de %s" % opp.short_name(), "Caps"))
		var see := mini(FightTells.known(w), tl.size())
		for i in see:
			var id := String(tl[i])
			var row := UIKit.hbox(8)
			var ic := UIKit.icon_rect("check", 18)
			ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			row.add_child(ic)
			var lab := UIKit.label("%s. %s" % [FightTells.name_of(id), FightTells.hint_of(id)], "Small", true)
			lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(lab)
			quick.add_child(row)
			_tells_rows.append([id, ic, lab])
		if see < tl.size():
			quick.add_child(UIKit.label(("Mais uma tendência que um olheiro melhor veria." if tl.size() - see == 1 else "Mais %d tendências que um olheiro melhor veria." % (tl.size() - see)), "Meta", true))
		_paint_tells()
	_plan_kv = UIKit.kv("Plano", FightPlan.summary(_plan))
	quick.add_child(_plan_kv)
	var board := UIKit.button(I18n.t("Roteiro do córner"),"InkButton",func():
		Board.new().open([w.fighter(b.a),w.fighter(b.b)], b.rounds,func(_i: int, draft: Dictionary):
			plans[_plan_key] = _plan.duplicate()
			UIManager.replace("fight", {"bout":b.id,"book":draft,"plan":_plan.duplicate(),
				"return_to_card":bool(params.get("return_to_card",false))}),_side),"tactics")
	board.name = "Comandar"
	quick.add_child(board)
	var more := UIKit.button("Fechar" if _open else "Mudar o plano e ver a pesagem", "GhostButton" if _open else "InkButton", func():
		_open = not _open
		refresh())
	quick.add_child(more)
	quick.add_child(ScaleKit.entry(w,b,refresh))
	if SemanaKit.tem(w, b):
		quick.add_child(SemanaKit.entry(w, b, refresh))
	c.add_child(UIKit.card_panel(quick))
	c.add_child(ReadKit.duel(w, me, opp, b))
	_foot(w, b)
	if not _open:
		return
	var pc := UIKit.card("Card", UITokens.S2)
	var ph := UIKit.hbox(8)
	var pt := UIKit.label("Plano para o 1º round", "Section")
	pt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ph.add_child(pt)
	var reset_btn := UIKit.button("Plano do técnico", "TextButton", func():
		_plan = FightTells.coach_plan(w, me, opp, b)
		plans[_plan_key] = _plan.duplicate()
		refresh())
	reset_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ph.add_child(reset_btn)
	pc.add_child(ph)
	pc.add_child(PlanEditor.build(_plan, func():
		plans[_plan_key] = _plan.duplicate()
		_paint_tells(), false))
	c.add_child(UIKit.card_panel(pc))
	# Como chegam: a pesagem e o camp de cada um, num cartão só.
	var wi := Career.weigh_in(w, b)
	var wc := UIKit.card("Card", UITokens.S1)
	wc.add_child(UIKit.label("Como chegam", "Section"))
	var weigh_rules := Promotions.rules_for_bout(w, b)
	var limit := WeightPlan.scale_limit(b, weigh_rules)
	var strict := bool(wi.get("strict", WeightPlan.strict_limit(b, weigh_rules)))
	wc.add_child(UIKit.label("Pesagem · limite de %s" % (Fmt.kg(limit) + ", sem tolerância" if strict else Fmt.kg(limit)), "Caps"))
	for i in 2:
		var f := w.fighter(b.a if i == 0 else b.b)
		var missed: bool = (wi["missed"] as Array).has(f.id)
		var cut := float((wi["cut"] as Array)[i])
		var txt := "%s · %s" % [Fmt.kg(float((wi["kg"] as Array)[i])), ("peso combinado, sem multa" if wi.missed.size() == 2 else "perde 20% da bolsa de entrada") if missed else "no peso"]
		wc.add_child(UIKit.kv(f.short_name(), txt, UIColors.RED if missed else (UIColors.ORANGE if cut > 0.11 else UIColors.TEXT)))
		if wi.get("night_kg", []).size() == 2:
			wc.add_child(UIKit.label(I18n.t("Na luta, cerca de %s") % Fmt.kg(float(wi.night_kg[i])), "Meta", true))
		if wi.get("journey", []).size() == 2:
			var route := FightJourney.summary(wi.journey[i])
			if route != "":
				wc.add_child(UIKit.label(route, "Meta", true))
	var my_cut := float((wi["cut"] as Array)[_side])
	if my_cut > 0.11:
		wc.add_child(UIKit.label("Corte de %d%% do peso: %s chega com menos fôlego e queixo. Um nutricionista ajuda." % [int(round(my_cut * 100.0)), me.short_name()], "Small", true))
	if me.condition < 90.0:
		wc.add_child(UIKit.label("%s está com %d%% da condição física." % [me.short_name(), int(me.condition)], "Small", true))
	var camps: Array = wi.get("camp", [])
	if camps.size() >= 2:
		wc.add_child(UIKit.separator())
		wc.add_child(UIKit.label("Camp", "Caps"))
		for i in 2:
			var f := w.fighter(b.a if i == 0 else b.b)
			var o := w.fighter(b.b if i == 0 else b.a)
			var cd: Dictionary = camps[i]
			var pts := float(cd.get("pts", 0.0))
			wc.add_child(UIKit.kv(f.short_name(), "%s (%d%%)" % [Camp.label(pts), int(round(pts))], UIColors.GREEN if pts >= 65.0 else (UIColors.ORANGE if pts < 45.0 else UIColors.TEXT)))
			var focus := String(cd.get("focus", "plano"))
			var lines := Camp.gain_lines(Camp.mods_for(pts, focus, f, o, b, bool(cd.get("spar", false))))
			var what := String(Camp.FOCUS[focus]["name"]).to_lower() if Camp.FOCUS.has(focus) else focus
			wc.add_child(UIKit.label("Foco: %s. %s" % [what, (", ".join(lines) + ".") if i == _side and not lines.is_empty() else ""], "Small", true))
		var mm := Morale.fight_mods(me)
		if not mm.is_empty():
			wc.add_child(UIKit.label("%s entra %s: %s." % [me.short_name(), Morale.label(me).to_lower(), ", ".join(Camp.gain_lines(mm))], "Small", true))
	c.add_child(UIKit.card_panel(wc))
	var tape := UIKit.card("Card", UITokens.S1)
	tape.add_child(UIKit.label("Ficha", "Section"))
	tape.add_child(FightKit.tape(w, w.fighter(b.a), w.fighter(b.b)))
	c.add_child(UIKit.card_panel(tape))
	c.add_child(UIKit.section_header("Atributos de %s" % opp.short_name()))
	c.add_child(FightKit.attr_card(opp, me))


func _paint_tells() -> void:
	for r: Array in _tells_rows:
		if not is_instance_valid(r[1]):
			continue
		var ok := FightTells.answered(String(r[0]), _plan)
		(r[1] as TextureRect).modulate = UIColors.GREEN if ok else Color(UIColors.MUTED, 0.35)
		(r[2] as Label).add_theme_color_override(&"font_color", UIColors.GREEN if ok else UIColors.TEXT)
	if is_instance_valid(_plan_kv):
		var v := _plan_kv.get_child(_plan_kv.get_child_count() - 1)
		if v is Label:
			(v as Label).text = FightPlan.summary(_plan)


func _foot(w: GameWorld, b: Bout) -> void:
	var foot := footer()
	UIKit.clear(foot)
	var row := UIKit.hbox(UITokens.S2)
	var sim := UIKit.button("Simular", "GhostButton", func():
		plans[_plan_key] = _plan.duplicate()
		var e := Career.engine_for(w, b, true)
		e.set_plan(_side, _plan)
		var res := e.run_all()
		Career.resolve(w, b, res, e)
		FightScreen.keep_log(b, e)
		GameManager.save_now()
		UIManager.replace("fight", {"bout": b.id, "fresh": true, "return_to_card":bool(params.get("return_to_card",false))}))
	sim.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sim.size_flags_stretch_ratio = 0.6
	row.add_child(sim)
	if not AppSettings.no_rigs:
		var play := UIKit.button(I18n.t("Lutar"), "InkButton", func():
			plans[_plan_key] = _plan.duplicate()
			UIManager.replace("fight", {"bout": b.id, "control": _side, "plan": _plan.duplicate(), "return_to_card": bool(params.get("return_to_card", false))}))
		play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		play.size_flags_stretch_ratio = 0.53
		row.add_child(play)
		if w.role == "atleta":
			# Quem vive a carreira entra para lutar; assistir do córner é a outra porta.
			play.theme_type_variation = "PrimaryButton"
			play.size_flags_stretch_ratio = 1.0
	var go := UIKit.button("Entrar no octógono" if w.role != "atleta" else "Assistir", "PrimaryButton" if w.role != "atleta" or AppSettings.no_rigs else "InkButton", func():
		plans[_plan_key] = _plan.duplicate()
		UIManager.replace("fight", {"bout": b.id, "plan": _plan.duplicate(), "return_to_card":bool(params.get("return_to_card",false))}))
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(go)
	if w.role == "atleta" and not AppSettings.no_rigs:
		go.size_flags_stretch_ratio = 0.6
		row.move_child(go, 1)
	foot.add_child(row)
