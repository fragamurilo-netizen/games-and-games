extends BaseScreen
const Art := preload("res://scripts/ui/components/cage_raster_backdrop.gd")
const UfcArt := preload("res://scripts/ui/brand/ufc_art.gd")
## Cinturões: o campeão de cada categoria e a linhagem (quem teve o cinturão, quando e contra
## quem). É a página que o fã abre para saber quem manda em cada divisão.


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Cinturões"


func refresh() -> void:
	var w := world()
	if w == null:
		return
	screen_subtitle = w.league_name()
	UIManager.refresh_chrome()
	var c := reset()
	var divs := Promotions.divisions(w)
	var filters := [["","Todas"]]
	for div: Dictionary in divs:
		filters.append([div.id, Matchmaker.division_short(div.id)])
	var current := String(params.get("division",""))
	sections(filters, current, func(id: String):
		params["division"] = id
		refresh())
	var links := UIKit.hbox(5)
	for item: Array in [["Histórico","history"],["Legado","legacy"],["Rivais","rivalidade"],["Mundo","competicao"]]:
		var target := String(item[1])
		var args := {"tab":"campeoes","div":current} if target == "history" else {}
		var button := UIKit.button(item[0],"GhostButton",UIManager.push.bind(target,args))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.shrink_button(button)
		links.add_child(button)
	c.add_child(links)
	if current != "":
		c.add_child(_division(w, current, true))
		return
	if UILayout.columns_for(content_width(), 2) <= 1:
		# No celular (uma coluna) as três primeiras categorias saem na hora e o resto chega nos
		# quadros seguintes: a tela abria em 70 a 85 ms montando as 13 de uma vez (3.35).
		var first := divs.size() if int(get_meta(&"scroll_y", 0)) > 200 else 3
		UIKit.fill_rows(c, divs.size(), func(i: int) -> Control: return _division(w, String(divs[i]["id"])), first, 2)
		return
	for d: Dictionary in divs:
		c.add_child(_division(w, String(d["id"])))
	columnize(c, 2, 2)


## `alone`: só esta categoria na tela, com o cinturão em 3D na vitrine.
func _division(w: GameWorld, div: String, alone := false) -> Control:
	# 3.36: cada categoria abre com o nome em letra de seção e o limite de peso; o campeão vem numa
	# faixa preta com o rosto e o cinturão no ombro (a mesma dos Rankings); embaixo, num cartão só,
	# o interino, os cinturões continentais e a linhagem em linhas curtas com o ano na frente.
	var page := UIKit.vbox(UITokens.S2)
	var box: BoxContainer = page
	# 3.44: o mesmo título de seção do resto do jogo (a barrinha vermelha à esquerda saiu).
	var head := UIKit.section_header(Matchmaker.division_title(div), "Histórico ›", UIManager.push.bind("history",{"tab":"campeoes","div":div}))
	var kg := UIKit.label(Fmt.kg(float(DataDB.division(div).get("limit_kg", 0.0))), "Caps")
	kg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(kg)
	head.move_child(kg,1)
	box.add_child(head)
	var champ := w.fighter(int(w.champions.get(div, -1)))
	var runs := History.reigns(w, div)
	var it := Titles.interim_of(w, div)
	# Tela larga com uma categoria só: o cinturão de um lado, o campeão e a linhagem do outro.
	var side := box
	if alone and _wide():
		var pair := UIKit.hbox(UITokens.S3)
		box.add_child(pair)
		box = pair
		side = UIKit.vbox(UITokens.S2)
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if champ == null:
		box.add_child(_vacant(w, div, alone))
	elif alone:
		box.add_child(_stage(BeltStage.make(OrgLook.top(w), _case_height(), {"info": {"name": champ.last if champ.last != "" else champ.first,
			"nation": champ.nation, "division": Matchmaker.division_name(div), "wins": champ.title_defenses}})))
	if side != box:
		(box.get_child(0) as Control).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		box.add_child(side)
	if champ != null:
		var note := ""
		var b := w.bout(champ.bout_id)
		if b != null and b.status == "marcada" and b.title:
			var ev := w.event(b.event_id)
			var unify := it != null and b.has(it.id)
			note = "%s %s · %s, %s" % ["Unifica contra" if unify else "Defende contra", w.fighter(b.other(champ.id)).short_name(), ev.name if ev != null else "", w.weeks_from_now(b.week)]
		else:
			var out := Titles.champion_out(w, div)
			if out != "":
				note = out.substr(0, 1).to_upper() + out.substr(1)
		var cid := champ.id
		var count := 0
		var since := ""
		for reign: Dictionary in runs:
			if int(reign.id) != cid or reign.interim:
				continue
			count += 1
			if int(reign.end) == History.END_NOW:
				since = "  /  " + History.reign_duration(w, reign) + "  ·  " + GameWorld.week_short(int(reign.start))
		var label := "Campeã" if champ.is_female() else "Campeão"
		if count > 1:
			label += "  ·  %dº reinado" % count
		side.add_child(ChampionBand.make(w, champ, label + since, func(): UIManager.push("fighter", {"id": cid}), note))
	var card := UIKit.card("Card", UITokens.S1)
	var used := false
	if champ != null and it != null:
		var iid := it.id
		card.add_child(FightKit.fighter_row(w, it, func(): UIManager.push("fighter", {"id": iid}), "%s · espera a unificação" % it.record_text(), UIColors.GOLD, "Interino"))
		used = true
	elif champ != null:
		var ib := Titles.booked(w, div)
		if ib != null and ib.interim:
			var iev := w.event(ib.event_id)
			card.add_child(UIKit.colored("Cinturão interino em jogo: %s vs %s na %s, %s." % [w.fighter(ib.a).short_name(), w.fighter(ib.b).short_name(), iev.name if iev != null else "", w.weeks_from_now(ib.week)], UIColors.GOLD, "Small", true))
			used = true
	var hist: Array = w.title_history.get(div, [])
	var shown := 0
	var skip := champ != null
	for i in range(hist.size() - 1, -1, -1):
		var h: Dictionary = hist[i]
		if skip and not String(h.get("how","")).begins_with("interino,"):
			skip = false
			if int(h.get("id",-1)) == champ.id:
				continue
		if shown == 0:
			card.add_child(UIKit.section_header("Linhagem","Ver todos",UIManager.push.bind("history",{"tab":"campeoes","div":div})))
		card.add_child(_lineage_row(w, h, runs[i]))
		shown += 1
		used = true
		if shown >= 3:
			break
	# Fora do UFC: os cinturões dos circuitos continentais (o campeão de lá entra na fila do UFC).
	if Promotions.ready(w):
		var cont: Array = []
		var houses := Houses.active(w)
		for code: String in (["one", "pfl"] + Houses.codes() if houses else []):
			# As grandes e as seis casas continentais; as outras ficam na página de cada uma.
			if Houses.level_of(code) == 1 or RealOrgs.CONFED_BELT.has(code):
				var hc := Houses.champion(w, code, div)
				if hc != null:
					cont.append([Houses.name_of(code), hc])
		for confed: String in ({} if houses else DataDB.mma()["continental"] as Dictionary):
			var cc := Promotions.cont_champ(w, confed, div)
			if cc != null:
				cont.append([Promotions.circuit_name(confed), cc])
		if not cont.is_empty():
			card.add_child(UIKit.label("Campeões das outras organizações" if houses else "Cinturões continentais", "Caps"))
			for c2: Array in cont:
				var cf: Fighter = c2[1]
				var cfid := cf.id
				var kv := UIKit.kv(String(c2[0]), "%s · %s" % [cf.short_name(), cf.record_text()], UIColors.GOLD if w.is_user_fighter(cf) else UIColors.TEXT)
				kv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var row := UIKit.hbox(8)
				var eb := FightKit.portrait(w,cf,58)
				eb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				row.add_child(eb)
				row.add_child(kv)
				card.add_child(UIKit.tap_row(row, func(): UIManager.push("fighter", {"id": cfid})))
			used = true
	if used:
		side.add_child(UIKit.card_panel(card))
	if side.get_child_count() == 0:
		side.queue_free()
	return page


## Uma linha da linhagem: o ano grande em cinza na frente, o nome e como ganhou o cinturão.
func _lineage_row(w: GameWorld, h: Dictionary, reign: Dictionary) -> Control:
	var row := UIKit.hbox(12)
	var who := w.fighter(int(h.get("id",-1)))
	if who != null:
		row.add_child(FightKit.portrait(w,who,74))
	else:
		row.add_child(BeltArt.make(OrgLook.top(w),74.0))
	var d := GameWorld.date_of(int(h.get("week", 0)))
	var year_text := str(int(d.get("year", 0))) if h.has("week") else ""
	var yr := UIKit.label(year_text, "H3")
	yr.add_theme_color_override(&"font_color", UIColors.MUTED)
	yr.custom_minimum_size = Vector2(52, 0)
	row.add_child(yr)
	var v := UIKit.vbox(-2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var n := UIKit.label(who.display_name() if who != null else String(h.get("name", "")), "H3")
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.add_theme_font_size_override(&"font_size", 20)
	v.add_child(n)
	var duration := History.reign_duration(w, reign)
	if duration != "":
		v.add_child(UIKit.colored(duration + "  ·  " + Fmt.plural(int(reign.def), "defesa", "defesas"), UIColors.RED, "Small", true))
	var how := String(h.get("how", ""))
	if how != "":
		var hl := UIKit.label(how.substr(0, 1).to_upper() + how.substr(1), "Small")
		hl.add_theme_color_override(&"font_color", UIColors.MUTED)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hl.add_theme_font_size_override(&"font_size", 17)
		v.add_child(hl)
	if h.has("fim_w") and h.has("fim"):
		var end := "%s · %s" % [GameWorld.week_short(int(h.fim_w)), I18n.t(h.fim)]
		v.add_child(UIKit.colored(end, UIColors.MUTED, "Small", true))
	row.add_child(v)
	var hid := int(h.get("id", -1))
	return UIKit.tap_row(row, func(): if w.fighter(hid) != null: UIManager.push("fighter", {"id": hid}))


func _wide() -> bool:
	return content_width() >= 900.0


func _case_height() -> float:
	return clampf(content_width() * (.33 if _wide() else .56), 210.0, 440.0)


## Cinturão vago: o cinturão no palco escuro, apagado, com o aviso em dourado.
func _vacant(w: GameWorld, div: String, alone := false) -> Control:
	var v := UIKit.vbox(6)
	if alone:
		v.add_child(BeltStage.make(OrgLook.top(w), _case_height(), {"vacant": true, "info": {"division": Matchmaker.division_name(div)}}))
	else:
		var belt := BeltArt.make(OrgLook.top(w), 300.0, true)
		belt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(belt)
	var l := UIKit.label("Cinturão vago", "Section")
	l.uppercase = true
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override(&"font_color", ChampBelt.GOLD)
	v.add_child(l)
	var why := UIKit.colored(Org.vacancy_text(w, div), Color.WHITE, "Small", true)
	why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(why)
	var ib := Titles.booked(w, div)
	var sub := "A liga procura dois desafiantes para a disputa."
	if ib != null:
		var ev := w.event(ib.event_id)
		sub = "%s vs %s · %s, %s" % [w.fighter(ib.a).short_name(), w.fighter(ib.b).short_name(), ev.name if ev != null else "", w.weeks_from_now(ib.week)]
	var s2 := UIKit.label(sub, "Small", true)
	s2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s2.add_theme_color_override(&"font_color", Color(1, 1, 1, 0.7))
	v.add_child(s2)
	return _stage(v)


## 3.36: o cinturão num palco escuro, com o holofote e a grade da jaula atrás (ver tools/fundos.py),
## como a vitrine de campeões do site do UFC.
func _stage(art: Control) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIColors.INK if UIColors.light else Color("#000000")
	sb.corner_radius_top_right = 0
	sb.corner_detail = 1
	sb.anti_aliasing = true
	p.add_theme_stylebox_override(&"panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var raster := Art.layer(ChampionBand.GOLD_ART, Color(1, 1, 1, 0.45))
	if raster != null:
		p.add_child(raster)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if art is BeltStage:
		p.add_child(art)
		return p
	# A margem é do conteúdo: o fundo vai até a borda do palco.
	var pad := UIKit.margin(art, 0, 14, 0, 12)
	p.add_child(pad)
	return p
