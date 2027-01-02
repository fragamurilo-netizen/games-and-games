class_name SeasonKit
extends RefCounted
## Peças da temporada: o termômetro (apoio da cidade ou confiança dos sócios), uma meta, uma conquista, as
## comemorações e os avisos dos sócios. As regras estão em Season e Achievements.

const BRONZE := Color("#C08552")
const SILVER := Color("#B9C0C8")


static func tier_color(tier: int) -> Color:
	match tier:
		1:
			return BRONZE
		2:
			return SILVER
	return UIColors.GOLD


static func cap(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1)


## Semanas até a virada do ano.
static func weeks_left(w: GameWorld) -> int:
	var k := 1
	while k < 54 and int(GameWorld.date_of(w.week + k)["year"]) == w.year():
		k += 1
	return k


# --- Termômetro --------------------------------------------------------------------------

## A tendência das últimas quatro semanas: [texto, cor].
static func trend_word(w: GameWorld) -> Array:
	var tr := Season.trend(w)
	if absf(tr) < 1.0:
		return ["", UIColors.MUTED]
	return [I18n.t("%s%d em 4 semanas") % ["+" if tr > 0.0 else "−", roundi(absf(tr))], UIColors.GREEN if tr > 0.0 else UIColors.RED]


## Nome, faixa em que está, número, tendência e a barra.
static func meter(w: GameWorld, intro: bool = false) -> Control:
	var v := Season.value_of(w)
	var box := UIKit.vbox(6)
	var level := Season.level_name(w, v)
	box.add_child(UIKit.kv(Season.meter_name(w), "%d · %s" % [roundi(v), level]))
	var bar := SupportBar.new()
	var ult: Dictionary = w.support.get("ult", {})
	if not ult.is_empty():
		bar.need = float(ult["need"])
	if intro:
		Anim.grow(bar, "value", v, 0.6, 0.1)
	else:
		bar.value = v
	box.add_child(bar)
	var tr := trend_word(w)
	if String(tr[0]) != "":
		box.add_child(UIKit.colored(tr[0], tr[1], "Small"))
	return box


# --- Metas -------------------------------------------------------------------------------

## Uma meta: o que fazer, onde está, a barra e o prêmio. Cumprida, o número sai em verde.
static func goal_row(w: GameWorld, g: Dictionary, detailed: bool = false, intro: bool = false) -> Control:
	var p := Season.progress(w, g)
	var ok := bool(p["ok"])
	var v := UIKit.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UIKit.hbox(UITokens.S2)
	var t := UIKit.label(String(g["t"]), "H3", true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	var now := String(p["text"])
	# "2 de 4" é contagem: o molde solto leria esse "de" como origem ("2 from 4").
	var count := now.split(" de ")
	if count.size() == 2 and not now.contains(":"):
		now = I18n.t("%s de %s") % [count[0], count[1]]
	# Andamento curto ("2 de 4") vira o número grande; o comprido (dinheiro) desce uma linha.
	var big := now.length() <= 10
	var st := UIKit.label(now, "Stat" if big else "Small")
	st.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED if count.size() == 2 else Node.AUTO_TRANSLATE_MODE_INHERIT
	st.add_theme_font_size_override(&"font_size", 30 if big else 20)
	if ok:
		st.add_theme_color_override(&"font_color", UIColors.ink(UIColors.GREEN))
	if big:
		top.add_child(st)
	v.add_child(top)
	if not big:
		v.add_child(st)
	var bar := UIKit.meter(0.0 if intro else float(p["frac"]) * 100.0, 8)
	if intro:
		Anim.grow(bar, "value", float(p["frac"]) * 100.0, 0.6, 0.15)
	v.add_child(bar)
	if detailed:
		var prize := Season.reward_text(w, g).replace(", ", " · ")
		if bool(p["final"]):
			prize = I18n.t("Cumprida %s") % I18n.t(w.weeks_from_now(int(g["done"])))
		elif bool(p["hold"]):
			prize = I18n.t("Fecha no fim do ano") + " · " + prize
		v.add_child(UIKit.label(prize, "Small", true))
	return v


# --- Conquistas --------------------------------------------------------------------------

## Uma conquista: o nome, o que pede e, na ponta, quanto falta ou quando saiu.
static func feat_row(w: GameWorld, d: Array, intro: bool = false) -> Control:
	var p := Achievements.progress(w, d)
	var done := bool(p["done"])
	var hidden := bool(d[8]) and not done
	var tier := int(d[3])
	var v := UIKit.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UIKit.hbox(UITokens.S2)
	var t := UIKit.label("Conquista escondida" if hidden else String(d[4]), "H3")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if not done:
		t.add_theme_color_override(&"font_color", UIColors.MUTED)
	top.add_child(t)
	var tl := UIKit.label(String(Achievements.TIER_NAMES[tier]), "Caps")
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tl.add_theme_color_override(&"font_color", UIColors.ink(tier_color(tier)) if done else UIColors.DIM)
	top.add_child(tl)
	v.add_child(top)
	v.add_child(UIKit.label("Aparece quando você chegar lá." if hidden else String(d[5]), "Small", true))
	if done:
		var wk := int(p["week"])
		v.add_child(UIKit.label(GameWorld.week_text(wk) if wk > 0 else "No começo da carreira", "Caps"))
	elif not hidden and float(d[7]) > 1.0:
		var row := UIKit.hbox(UITokens.S2)
		var bar := UIKit.meter(0.0 if intro else float(p["frac"]) * 100.0, 6)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if intro:
			Anim.grow(bar, "value", float(p["frac"]) * 100.0, 0.5, 0.1)
		row.add_child(bar)
		row.add_child(UIKit.label(I18n.t("%s de %s") % [Achievements.value_text(d, float(p["val"])), Achievements.value_text(d, float(p["n"]))], "Caps"))
		v.add_child(row)
	return v


## Título de gestor em papel: o nome, os pontos e o que falta para o próximo.
static func rank_paper(w: GameWorld) -> Control:
	var rk := Achievements.rank(w)
	var pts := Achievements.points(w)
	var next := I18n.t("O título mais alto")
	if int(rk["next"]) > 0:
		next = I18n.t("Faltam %d para %s") % [int(rk["next"]) - pts, String(rk["next_name"])]
	return PaperStrip.make(String(rk["name"]), [I18n.t("Título de gestor"), Fmt.plural(pts, "ponto", "pontos")], [I18n.t("%d de %d conquistas") % [Achievements.count(w), Achievements.list(w).size()], "", next])


# --- Comemorações e avisos ---------------------------------------------------------------

## Mostra o que saiu desde a última vez (meta cumprida, conquista): até três avisos, um som só.
static func celebrate(w: GameWorld) -> void:
	if w == null or w.pops.is_empty() or UIManager.main == null or Season.gala_pending(w):
		return
	var pops := w.pops.duplicate()
	w.pops.clear()
	var shown := 0
	for p: Dictionary in pops:
		if shown >= 3:
			break
		if String(p["k"]) == "goal":
			UIManager.award_toast("Meta cumprida", String(p["x"]), "check", shown == 0)
		else:
			UIManager.award_toast("Conquista · %s" % String(p["x"]), String(p["t"]), "medal", shown == 0)
		shown += 1
	if pops.size() > shown:
		UIManager.toast("E mais %s na tela da temporada." % Fmt.plural(pops.size() - shown, "novidade", "novidades"))


## Comemora daqui a pouco (depois do som do resultado da luta ou do fechamento da noite).
static func celebrate_later(delay: float = 1.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	tree.create_timer(delay).timeout.connect(func(): celebrate(GameManager.world))


## Depois de avançar a semana: aviso dos sócios (intervenção ou fim de mandato), a cerimônia do
## ano que acabou e as comemorações. Devolve verdadeiro se abriu alguma coisa por cima.
static func after_week(w: GameWorld, on_change: Callable) -> bool:
	if board_event(w, on_change):
		return true
	if Season.gala_pending(w) and UIManager.main != null:
		UIManager.push("gala", {"year": int(w.gala["year"])})
		return true
	celebrate(w)
	return false


## Intervenção dos sócios (aviso) ou fim de mandato (decisão). Devolve verdadeiro se mostrou.
static func board_event(w: GameWorld, on_change: Callable) -> bool:
	if w == null or UIManager.main == null or UIManager.has_modal():
		return false
	var e := Season.event(w)
	if e.is_empty():
		return false
	var t := w.user_team()
	if String(e["k"]) == "interv":
		Season.clear_event(w)
		GameManager.save_now()
		Sfx.play("notify_bad", -6.0)
		UIManager.dialog("Intervenção dos sócios", "O ultimato venceu sem a confiança voltar a %d. Os sócios retiraram %s do caixa em dividendos e o prestígio da %s caiu 6 pontos.\n\nA confiança recomeça em 42. Mais um ultimato perdido encerra o seu mandato." % [int(Season.ULT_NEED), Fmt.money(float(e.get("fee", 0.0))), t.name],
			[{"text": "Entendi", "style": "PrimaryButton", "cb": on_change}])
		return true
	if not Season.fired(w):
		Season.clear_event(w)
		return false
	Sfx.play("lose", -6.0)
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label("Fim do mandato", "H2", true))
	var body := UIKit.label("Os sócios votaram pela sua saída da presidência da %s: dois ultimatos perdidos." % t.name, "", true)
	body.add_theme_color_override(&"font_color", UIColors.MUTED)
	v.add_child(body)
	var stats := UIKit.hbox(0)
	stats.add_child(UIKit.stat_tile(str(int(Season.life(w, "nights"))), "Noites"))
	stats.add_child(UIKit.stat_tile(str(int(Season.life(w, "title_bouts"))), "Cinturões em jogo"))
	stats.add_child(UIKit.stat_tile(str(int(Season.life(w, "goals_met"))), "Metas cumpridas"))
	v.add_child(stats)
	var floor_cash: float = Org.START_FUNDS[0]
	var deal := "o caixa volta a %s" % Fmt.money(floor_cash) if t.balance < floor_cash else "um quarto do caixa sai com os antigos sócios"
	v.add_child(UIKit.label("Outro grupo de investidores quer comprar a parte deles e manter você no comando: %s e o prestígio da liga cai 8 pontos." % deal, "Small", true))
	var go := UIKit.button("Começar novo mandato", "PrimaryButton", func():
		UIManager.close_modal()
		Season.new_term(w)
		Achievements.check(w)
		GameManager.save_now()
		on_change.call())
	v.add_child(go)
	v.add_child(UIKit.button("Sair para o menu", "GhostButton", func():
		UIManager.close_modal()
		GameManager.close_career()
		UIManager.goto("menu")))
	UIManager.show_modal(v, false, false)
	return true
