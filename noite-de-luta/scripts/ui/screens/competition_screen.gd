extends BaseScreen
## Página de uma competição (1.62.0): a vitrine que as ligas têm no site delas. Sem parâmetro, é o
## diretório "Organizações do mundo" (o topo, o Contender, os circuitos continentais e as
## promoções de cada país, cada um com a marca). Com `series` (o nome sem número, ex.:
## "Amazônia Fight", "Imperium FC", "UFC"), mostra a faixa da casa com a marca e a textura, a ficha
## (desde, sede, lema, regras, pesagem, canal), o cinturão desenhado e quem o tem, quem manda na
## casa, quem saiu dali para a organização de topo, as próximas noites e as últimas.


const ScaleKit = preload("res://scripts/ui/scale_kit.gd")


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Organizações"


func refresh() -> void:
	var w := world()
	if w == null:
		return
	var series := String(params.get("series", ""))
	if series == "":
		_directory(w)
	else:
		_page(w, series)


# --- Diretório ----------------------------------------------------------------------------

func _directory(w: GameWorld) -> void:
	screen_title = "Organizações do mundo"
	screen_subtitle = "Da liga de bairro ao topo"
	UIManager.refresh_chrome()
	var c := reset()
	var tops: Array = [Promotions.top_short(), "Contender Series"]
	c.add_child(UIKit.menu_row("globe", "Circuito mundial", "Agenda e resultados por organização", UIManager.push.bind("circuito", {"tab": "agenda"})))
	var rows: Array = []
	for s: String in tops:
		rows.append(_org_row(w, s, Promotions.ident_of_name(w, s + " 1")))
	c.add_child(UIKit.section_header("No topo"))
	c.add_child(UIKit.menu_group(rows))
	if RealWorld.is_real(w):
		var leagues: Array = []
		for league: String in Leagues.KINDS:
			var idn := Promotions._league_ident(league)
			if OrgMarks.league(idn) != "":
				leagues.append(_org_row(w, Leagues.short_of(league), idn, String(Leagues.spec(w, league).sede)))
		if not leagues.is_empty():
			c.add_child(UIKit.section_header("Ligas mundiais"))
			c.add_child(UIKit.menu_group(leagues))
	c.add_child(UIKit.section_header("Circuitos continentais"))
	var crow: Array = []
	var cont: Dictionary = DataDB.mma()["continental"]
	for confed: String in cont:
		crow.append(_org_row(w, String(cont[confed]), Promotions.circuit_ident(confed)))
	c.add_child(UIKit.menu_group(crow))
	# Promoções de cada país, agrupadas pelo continente da nação.
	var by_conf := {}
	for nat: String in DataDB.mma().get("national_promos", {}):
		if nat.begins_with("_"):
			continue
		var confed := Promotions.circuit_of_nation(nat)
		if not by_conf.has(confed):
			by_conf[confed] = []
		for pr: Array in (DataDB.mma()["national_promos"] as Dictionary)[nat]:
			(by_conf[confed] as Array).append([String(pr[0]), nat])
	for confed: String in cont:
		if not by_conf.has(confed):
			continue
		c.add_child(UIKit.section_header(I18n.t("Promoções · %s") % I18n.t(String({"UEFA": "Europa", "CONMEBOL": "América do Sul", "CONCACAF": "América do Norte e Central",
			"CAF": "África", "AFC": "Ásia", "OFC": "Oceania"}.get(confed, confed)))))
		var prow: Array = []
		for it: Array in by_conf[confed]:
			prow.append(_org_row(w, String(it[0]), Promotions.ident_of_name(w, String(it[0]) + " 1"), DataDB.nation_name(String(it[1]))))
		c.add_child(UIKit.menu_group(prow))


func _org_row(w: GameWorld, series: String, ident: Dictionary, sub: String = "") -> Control:
	var lk := OrgLook.of(ident)
	var p := Promotions.profile_of(w, ident)
	var line := sub
	if not p.is_empty():
		line = ("%s · " % sub if sub != "" else "") + I18n.t("Desde %d · %s") % [int(p.get("desde", 1993)), String(p.get("sede", ""))]
	var badge := OrgBadge.make(ident, 30.0)
	var r := UIKit.menu_row("", String(ident.get("name", series)), line, func(): UIManager.push("competicao", {"series": series}), badge)
	var _unused := lk
	return r


# --- Página da competição ---------------------------------------------------------------------

func _page(w: GameWorld, series: String) -> void:
	var ident := Promotions.ident_of_name(w, series + " 1")
	if ident.is_empty():
		reset().add_child(UIKit.state_block("empty", "Organização não encontrada"))
		return
	var lk := OrgLook.of(ident)
	var league := OrgMarks.league(ident)
	screen_title = String(ident.get("name", series))
	var p := Promotions.profile_of(w, ident)
	if league != "":
		p = Leagues.spec(w, ident.league)
	screen_subtitle = String(p.get("sede", ""))
	UIManager.refresh_chrome()
	var c := reset()
	c.add_child(OrgHero.make(lk, p))
	# Eventos da casa (pelo nome da identidade de cada noite).
	var mine: Array = []
	var names := {}
	for ev: FightEvent in w.events.values():
		var idn := Promotions.identity(w, ev)
		if String(idn.get("name", "")) == String(ident.get("name", "")) and String(idn.get("key", "")) == String(ident.get("key", "")):
			mine.append(ev)
			names[ev.name.rstrip("0123456789 ").strip_edges()] = true
	# Ficha.
	var fc := UIKit.card("Card", UITokens.S1)
	fc.add_child(UIKit.label("Ficha", "Section"))
	var rules_ev: FightEvent = mine[0] if not mine.is_empty() else null
	if rules_ev != null:
		var r := Promotions.rules(w, rules_ev)
		var stage := "Octógono" if bool(r.get("cage", true)) else "Ringue com cordas"
		fc.add_child(UIKit.kv("Palco", "Gaiola circular ou ringue" if league == "one" else stage))
		fc.add_child(UIKit.kv("Regras", I18n.t(String(r.get("name", "")))))
		fc.add_child(UIKit.kv("Pesagem", I18n.t(String(Promotions.WEIGH_TEXT.get(String(r.get("weigh", "vespera")), "")))))
		fc.add_child(UIKit.kv("Pontuação", "Por round" if String(r.get("judging", "round")) == "round" else "Pela luta inteira"))
	if String(lk.get("channel", "")) != "":
		fc.add_child(UIKit.kv("Transmissão", String(lk["channel"])))
	fc.add_child(UIKit.kv("Noites no calendário", str(mine.filter(func(e: FightEvent) -> bool: return not e.done).size())))
	fc.add_child(UIKit.separator())
	fc.add_child(ScaleKit.promoter(ScaleKit.Desk.profile(String(ident.get("league",ident.get("key",""))),String(ident.get("name","")))))
	c.add_child(UIKit.card_panel(fc))
	# Cinturão e campeões.
	var bc := UIKit.card("Card", UITokens.S1)
	bc.add_child(UIKit.label("Cinturão", "Section"))
	var belt := BeltArt.make(lk, 220.0)
	belt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bc.add_child(belt)
	var key := String(ident.get("key", ""))
	var champs: Array = []
	for d: Dictionary in DataDB.divisions():
		var div := String(d["id"])
		var f: Fighter = null
		if key in ["ufc", "lgc", "org"]:
			f = w.fighter(int(w.champions.get(div, -1)))
		elif league != "" and w.leagues.has(ident.league):
			f = Leagues.champion(w, ident.league, div)
		elif OrgEmblems.has(key) and key != "dwcs":
			f = Promotions.cont_champ(w, key, div)
		if f != null:
			champs.append([div, f])
	if champs.is_empty():
		if key != "reg":
			bc.add_child(UIKit.label("Sem campeões agora.", "Muted", true))
	for it: Array in champs:
		var cf: Fighter = it[1]
		var cid := cf.id
		bc.add_child(FightKit.fighter_row(w, cf, func(): UIManager.push("fighter", {"id": cid}), "%s · %s" % [Matchmaker.division_name(String(it[0])), cf.record_text()], UIColors.GOLD, "Campeão"))
	if key != "dwcs":
		c.add_child(UIKit.card_panel(bc))
	# Quem manda na casa e quem saiu dali para o topo (pelo histórico dos lutadores).
	var wins := {}
	var grads: Array = []
	# A nação da promoção (as lutas de antes do jogo só entram para quem é dali: são caras de montar).
	var home := ""
	for nat: String in DataDB.mma().get("national_promos", {}):
		if nat.begins_with("_"):
			continue
		for pr: Array in (DataDB.mma()["national_promos"] as Dictionary)[nat]:
			if String(pr[0]) == series:
				home = nat
	for f: Fighter in w.fighters.values():
		var n := 0
		var fought := false
		var hist: Array = f.history
		if (home != "" and f.nation == home) or (OrgEmblems.has(key) and key not in ["lgc", "dwcs"] and Promotions.circuit_of(f) == key):
			hist = f.history + PastFights.of(w, f)
		for h: Dictionary in hist:
			var s := String(h.get("event", "")).rstrip("0123456789 ").strip_edges()
			if names.has(s) or s == series:
				fought = true
				if String(h.get("res", "")) in ["W", "V"]:
					n += 1
		if n > 0:
			wins[f.id] = n
		if fought and (key == "reg" or (OrgEmblems.has(key) and key != "lgc")):
			if Promotions.on_roster(w, f) and not f.retired:
				grads.append(f)
	if not wins.is_empty():
		var ids := wins.keys()
		ids.sort_custom(func(x: int, y: int) -> bool: return int(wins[x]) > int(wins[y]) or (int(wins[x]) == int(wins[y]) and w.fighter(x).popularity > w.fighter(y).popularity))
		var mc := UIKit.card("Card", UITokens.S1)
		mc.add_child(UIKit.label("Quem manda na casa", "Section"))
		for fid: int in ids.slice(0, 5):
			var f := w.fighter(fid)
			mc.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), "%s · %s" % [f.record_text(), Matchmaker.division_name(f.division)], Color(0, 0, 0, 0),
				Fmt.plural(int(wins[fid]), "vitória", "vitórias")))
		c.add_child(UIKit.card_panel(mc))
	if not grads.is_empty():
		grads.sort_custom(func(x: Fighter, y: Fighter) -> bool: return x.popularity > y.popularity)
		var gc := UIKit.card("Card", UITokens.S1)
		gc.add_child(UIKit.label(I18n.t("Daqui para o %s") % Promotions.top_short(), "Section"))
		gc.add_child(UIKit.label(Fmt.plural(grads.size(), "atleta que passou por aqui está no elenco de cima", "atletas que passaram por aqui estão no elenco de cima"), "Muted", true))
		for f: Fighter in grads.slice(0, 4):
			var fid := f.id
			gc.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), "%s · %s" % [w.rank_text(f), f.record_text()]))
		c.add_child(UIKit.card_panel(gc))
	# Próximas e últimas noites.
	var next := mine.filter(func(e: FightEvent) -> bool: return not e.done and e.week >= w.week)
	next.sort_custom(func(x: FightEvent, y: FightEvent) -> bool: return x.week < y.week)
	var past := mine.filter(func(e: FightEvent) -> bool: return e.done)
	past.sort_custom(func(x: FightEvent, y: FightEvent) -> bool: return x.week > y.week)
	for blk: Array in [["Próximas noites", next.slice(0, 3)], ["Últimas noites", past.slice(0, 3)]]:
		if (blk[1] as Array).is_empty():
			continue
		c.add_child(UIKit.section_header(String(blk[0])))
		var rows: Array = []
		for ev: FightEvent in blk[1]:
			var eid := ev.id
			var sub := "%s · %s" % [GameWorld.fight_date_text(ev.week), ev.city]
			var me := _main_line(w, ev)
			if me != "":
				sub = me + " · " + sub
			rows.append(UIKit.menu_row("clock", ev.name, sub, func(): UIManager.push("event", {"id": eid})))
		c.add_child(UIKit.menu_group(rows))
	columnize(c, 1, 2)


## "Silva × Petrov" (ou "Silva venceu Petrov") da luta principal.
func _main_line(w: GameWorld, ev: FightEvent) -> String:
	for b: Bout in Card.bouts(w, ev):
		if not b.main_event:
			continue
		var fa := w.fighter(b.a)
		var fb := w.fighter(b.b)
		if fa == null or fb == null:
			return ""
		var wid := int(b.result.get("winner_id", -1))
		if b.status == "feita" or not b.result.is_empty():
			if wid == fa.id:
				return I18n.t("%s venceu %s") % [fa.short_name(), fb.short_name()]
			if wid == fb.id:
				return I18n.t("%s venceu %s") % [fb.short_name(), fa.short_name()]
		return "%s × %s" % [fa.short_name(), fb.short_name()]
	return ""


## Faixa de abertura da página: a textura e as cores da casa, a marca grande, o nome na letra da
## casa, o lema e "desde · sede".
class OrgHero:
	extends Control
	var look: Dictionary
	var prof: Dictionary
	var _tex: Texture2D

	static func make(lk: Dictionary, p: Dictionary) -> OrgHero:
		var h := OrgHero.new()
		h.look = lk
		h.prof = p
		h.custom_minimum_size = Vector2(0, 170)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h._tex = OrgLook.mark(lk, 256)
		return h

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var c1: Color = look.get("c1", Color.RED)
		var panel: Color = look.get("panel", Color(0.05, 0.05, 0.06))
		var acc: Color = look.get("accent", UIColors.GOLD)
		draw_colored_polygon(OrgLook.plate_points(Rect2(0, 0, w, h), String(look.get("cut", "reta")), false, 28.0), panel)
		OrgLook.draw_pattern(self, Rect2(16, 0, w - 32, h), String(look.get("pattern", "riscos")), Color(1, 1, 1, 0.05), 1.3)
		# A cor da casa subindo de baixo.
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), PackedInt32Array([0, 1, 2, 0, 2, 3]),
			PackedVector2Array([Vector2(0, h * 0.4), Vector2(w, h * 0.4), Vector2(w, h), Vector2(0, h)]),
			PackedColorArray([Color(c1, 0.0), Color(c1, 0.0), Color(c1.darkened(0.25), 0.5), Color(c1.darkened(0.25), 0.5)]))
		draw_rect(Rect2(0, 0, w, 3), look.get("stripe", c1))
		var x := 18.0
		if _tex != null:
			var mh := h * 0.62
			var mw := minf(mh * OrgMarks.aspect(_tex), w * 0.4)
			mh = mw / OrgMarks.aspect(_tex)
			draw_texture_rect(_tex, Rect2(Vector2(x, (h - mh) * 0.5), Vector2(mw, mh)), false)
			x += mw + 16.0
		var font := OrgLook.title_font(look)
		var nm := String(look.get("name", "")).to_upper()
		var maxw := w - x - 14.0
		var fs := 30
		while fs > 12 and font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > maxw:
			fs -= 1
		draw_string(font, Vector2(x, h * 0.42), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		var small := BrandLogo.font(640.0, 94.0)
		var motto := String(prof.get("lema", ""))
		if motto == "":
			motto = String(look.get("motto", ""))
		if motto != "":
			draw_string(small, Vector2(x, h * 0.42 + 24), I18n.t(motto), HORIZONTAL_ALIGNMENT_LEFT, maxw, 14, acc)
		if not prof.is_empty():
			var l := I18n.t("Desde %d · %s") % [int(prof.get("desde", 1993)), String(prof.get("sede", ""))]
			draw_string(small, Vector2(x, h * 0.42 + 46), l, HORIZONTAL_ALIGNMENT_LEFT, maxw, 13, Color(1, 1, 1, 0.75))
