extends RefCounted
## A casa por dentro: o nome inteiro, quem manda nela, o regulamento, como as lutas acabam e quem passou por ali.

const WhoSheet := preload("res://scripts/ui/workshop/who_sheet.gd")
const LeagueFile := preload("res://scripts/ui/components/league_file.gd")
const Belts := preload("res://scripts/ui/components/league_belts.gd")
const Nights := preload("res://scripts/ui/components/league_nights.gd")
const Guide := preload("res://scripts/ui/components/competition_guide.gd")
const ScaleKit := preload("res://scripts/ui/scale_kit.gd")
## O balanço olha um ano para trás.
const YEAR := 52

static var _kept: Array = ["", {}]


static func build(s: BaseScreen, lg: LeagueFile) -> void:
	var w := lg.w
	var head := UIKit.vbox(0)
	var divs := lg.divisions()
	if UILayout.side_by_side() and not divs.is_empty():
		head.add_child(BeltStage.make(lg.look, clampf(LeagueMast.free_height() - 210.0, 150.0, 480.0)))
	head.add_child(title(lg))
	var page := s.beside(head, 0.9)
	var build_: Array = lg.real.get("estrutura", [])
	if not build_.is_empty():
		var v := UIKit.vbox(10)
		# O que faz a casa diferente, em três frases no máximo.
		for line: Variant in build_.slice(0, 3):
			v.add_child(UIKit.label(I18n.t(String(line)), "", true))
		page.add_child(v)
	var boss := ScaleKit.Desk.profile(String(lg.ident.get("league", lg.ident.get("key", ""))), lg.name())
	if not boss.is_empty():
		page.add_child(ScaleKit.promoter(boss))
	var nights := lg.next.size()
	page.add_child(DuelSheet.facts([
		[I18n.t("Transmissão"), LeagueFile.channel_of(lg.look)],
		[I18n.t("Patrocínio"), String(lg.real.get("patrocinio", "")) if lg.real.get("patrocinio") != null else ""],
		[I18n.t("Noites marcadas"), str(nights) if nights > 0 else ""]]))
	_rules(lg, page)
	_endings(lg, page)
	page.add_child(HubKit.index(_lines(lg)))


## O nome por extenso, desde quando e de onde.
static func title(lg: LeagueFile) -> Control:
	var p := lg.profile()
	var full := String(lg.real.get("completo", lg.name())) if lg.real.get("completo") != null else lg.name()
	var since := int(p.get("desde", 0))
	return PaperStrip.make(full, [I18n.t("Desde %d") % since if since > 0 else "", String(p.get("sede", ""))], [I18n.t(String(p.get("lema", ""))), "", ""], lg.look)


static func _rules(lg: LeagueFile, page: VBoxContainer) -> void:
	var r := lg.rules()
	if r.is_empty():
		return
	var v := UIKit.vbox(0)
	v.add_child(PaperTable.make(I18n.t(String(r.name)), [""], r.rows, lg.second()).facts())
	for line: Variant in r.own:
		var l := UIKit.colored(I18n.t(String(line)), FightPoster.INK, "", true)
		v.add_child(UIKit.gap(10))
		v.add_child(l)
	page.add_child(PaperSheet.of(v))


## Como as lutas daqui acabaram no último ano. Cada linha abre as lutas.
static func _endings(lg: LeagueFile, page: VBoxContainer) -> void:
	var report := Guide.form(lg.w, lg.past, YEAR, "")
	var total: int = (report.bouts as Array).size()
	if total < 3:
		return
	page.add_child(UIKit.section_header("Como as lutas acabam"))
	var v := UIKit.vbox(0)
	for it: Array in [["KO", "Nocaute"], ["FIN", "Finalização"], ["DEC", "Decisão"]]:
		var ids: Array = report.methods[it[0]]
		v.add_child(Ending.new().of(I18n.t(it[1]), ids.size(), total, lg.second(), _fights.bind(lg, I18n.t(it[1]), ids, false)))
	page.add_child(PaperSheet.of(v))


## Uma lista de lutas numa folha: a noite embaixo dos nomes. As gravadas abrem no CagePulse TV.
static func _fights(lg: LeagueFile, words: String, ids: Array, recorded: bool) -> void:
	var w := lg.w
	UIManager.open_sheet(func() -> Control:
		var v := UIKit.vbox(0)
		v.add_child(UIKit.label(words, "Title"))
		var rows := UIKit.vbox(0)
		UIKit.fill_rows(rows, mini(ids.size(), 40), func(i: int) -> Control:
			var b := w.bout(int(ids[i]))
			var ev := w.event(b.event_id)
			return CardBill.Row.new().setup(w, b, func(_b: Bout):
				UIManager.close_modal()
				if recorded:
					UIManager.push("replay", {"bout": b.id})
				else:
					UIManager.push("event", {"id": ev.id, "bout": b.id}), true, lg.second()).about("%s · %s" % [RealOrgs.title_of(w, ev, false).get_slice(" · ", 0), GameWorld.week_short(ev.week)]), 8)
		v.add_child(PaperSheet.of(rows, 0))
		return v)


static func _lines(lg: LeagueFile) -> Array:
	var w := lg.w
	var out: Array = []
	var clips: Array = Guide.form(w, lg.past, 0, "").clips
	if not clips.is_empty():
		out.append(ProgrammeLine.make(I18n.t("Lutas gravadas"), str(clips.size()), _fights.bind(lg, I18n.t("Lutas gravadas"), clips, true)))
	var moves := Houses.movements(w, lg.code).filter(func(m: Dictionary) -> bool: return String(m.k) != "re") if lg.code != "" else []
	if not moves.is_empty():
		out.append(ProgrammeLine.make(I18n.t("Chegadas e saídas"), String(moves[0].n), _moves.bind(lg, moves)))
	out.append(ProgrammeLine.make(I18n.t("Quem mais venceu aqui"), "", _winners.bind(lg)))
	if not lg.top:
		out.append(ProgrammeLine.make(I18n.t("Daqui para o %s") % Promotions.top_short(), "", _graduates.bind(lg)))
	if lg.top:
		var ufc := w.plays_ufc() or (Promotions.licensed() and Promotions.ready(w))
		if ufc:
			out.append(ProgrammeLine.make(I18n.t("Elenco inteiro"), "", UIManager.push.bind("ufc_roster", {"career": true})))
		out.append(ProgrammeLine.make(I18n.t("Rankings"), "", UIManager.switch_area.bind("rankings")))
	elif OrgMarks.league(lg.ident) != "" and not MirrorWorld.is_mirror(w):
		out.append(ProgrammeLine.make(I18n.t("Perfis reais"), "", UIManager.push.bind("perfis_mma", {"league": OrgMarks.league(lg.ident).to_upper()})))
	if String(lg.real.get("id", "")) != "":
		var edit := ProgrammeLine.make(I18n.t("Editar a liga"), "", WhoSheet.edit_league.bind(String(lg.real.id)))
		edit.name = "EditarLiga"
		out.append(edit)
	return out


## Quem entrou e quem saiu, do mais novo para trás.
static func _moves(lg: LeagueFile, moves: Array) -> void:
	_sheet(I18n.t("Chegadas e saídas"), moves.slice(0, 30).map(func(m: Dictionary) -> Control:
		var who := lg.w.fighter(int(m.id))
		var r := PaperRow.of(lg.w, who, _meet.bind(who)) if who != null else PaperRow.plain(String(m.n))
		r.under = Houses.move_text(m)
		r.loud = String(m.k) == "out"
		r.side = Matchmaker.division_short(String(m.div))
		r.low = GameWorld.week_short(int(m.w))
		return r))


static func _meet(f: Fighter) -> void:
	UIManager.close_modal()
	UIManager.push("fighter", {"id": f.id})


static func _sheet(words: String, rows: Array) -> void:
	UIManager.open_sheet(func() -> Control:
		var v := UIKit.vbox(UITokens.S1)
		v.add_child(UIKit.label(words, "Title"))
		if rows.is_empty():
			v.add_child(UIKit.label("Ninguém ainda.", "", true))
			return v
		var list := UIKit.vbox(0)
		for r: Control in rows:
			list.add_child(r)
		v.add_child(PaperSheet.of(list))
		return v)


# --- Quem passou por aqui ----------------------------------------------------------------

static func _winners(lg: LeagueFile) -> void:
	var file := careers(lg)
	_sheet(I18n.t("Quem mais venceu aqui"), (file.wins as Array).slice(0, 15).map(func(it: Array) -> Control:
		var f: Fighter = it[0]
		var r := PaperRow.of(lg.w, f, _meet.bind(f))
		r.side = Fmt.plural(int(it[1]), "vitória", "vitórias")
		r.under = Matchmaker.division_short(f.division)
		r.mine = lg.w.is_user_fighter(f)
		r.low = f.record_text()
		return r))


static func _graduates(lg: LeagueFile) -> void:
	_sheet(I18n.t("Daqui para o %s") % Promotions.top_short(), (careers(lg).grads as Array).slice(0, 20).map(func(f: Fighter) -> Control:
		var r := PaperRow.of(lg.w, f, _meet.bind(f))
		r.side = lg.w.rank_text(f)
		r.under = Matchmaker.division_short(f.division)
		r.mine = lg.w.is_user_fighter(f)
		r.low = f.record_text()
		return r))


## Lê a carreira de todo mundo, então só roda quando alguém pede. As lutas de antes do jogo entram só para quem é do
## país ou do circuito da casa: são caras de montar.
static func careers(lg: LeagueFile) -> Dictionary:
	var w := lg.w
	var id := "%d|%d|%s" % [w.get_instance_id(), w.week, lg.route]
	if String(_kept[0]) == id:
		return _kept[1]
	var key := String(lg.ident.get("key", ""))
	var around := OrgEmblems.has(key) and key not in ["lgc", "dwcs"]
	var home := ""
	var national: Dictionary = DataDB.mma().get("national_promos", {})
	for nat: String in national:
		if not nat.begins_with("_") and (national[nat] as Array).any(func(pr: Array) -> bool: return String(pr[0]) == lg.route or String(pr[0]) == lg.name()):
			home = nat
	var wins := {}
	var grads: Array = []
	for f: Fighter in w.fighters.values():
		var hist: Array = f.history
		if (home != "" and f.nation == home) or (around and Promotions.circuit_of(f) == key):
			hist = f.history + PastFights.of(w, f)
		var won := 0
		var fought := false
		for h: Dictionary in hist:
			var series := String(h.get("event", "")).rstrip("0123456789 ").strip_edges()
			if lg.names.has(series) or series == lg.route or series == lg.name():
				fought = true
				won += int(String(h.get("res", "")) in ["W", "V"])
		if won > 0:
			wins[f.id] = won
		if fought and not f.retired and Promotions.on_roster(w, f):
			grads.append(f)
	var ids := wins.keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return wins[a] > wins[b] or (wins[a] == wins[b] and w.fighter(a).popularity > w.fighter(b).popularity))
	grads.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity)
	_kept = [id, {"wins": ids.map(func(fid: int) -> Array: return [w.fighter(fid), wins[fid]]), "grads": grads}]
	return _kept[1]


## Uma forma de acabar: o nome, a barra impressa e a parte do total.
class Ending extends TapedButton:
	var words := ""
	var _n := 0
	var _share := 0.0
	var _tint := FightPoster.INK

	func of(name_: String, n: int, total: int, tint: Color, go: Callable) -> Ending:
		words = name_
		_n = n
		_share = float(n) / maxi(1, total)
		_tint = tint
		custom_minimum_size.y = 50 if AppSettings.only_3d() else 62
		accessibility_name = "%s, %d%%, %s" % [name_, roundi(_share * 100.0), Fmt.plural(n, "luta", "lutas")]
		disabled = n == 0
		if disabled:
			focus_mode = Control.FOCUS_NONE
		pressed.connect(func():
			Sfx.click()
			go.call())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		return self

	func _draw() -> void:
		var w := size.x
		if w < 80.0:
			return
		var on := _stuck() > 0.0
		if on or (is_hovered() and not disabled):
			TapeBox.paint(get_canvas_item(), Rect2(Vector2(-6, 2), size - Vector2(-12, 4)), UIColors.L_RED if on else Color("#CBC2AE"), 5.0, 0.0, 0.0, on, Vector2.ZERO, _grow if on else 1.0)
		else:
			draw_rect(Rect2(0, size.y - 1.0, w, 1.0), Color(FightPoster.INK, 0.22))
		var ink := Color.WHITE if on else FightPoster.INK
		var left := clampf(w * 0.30, 130.0, 220.0)
		PosterLabel.print_line(self, Rect2(2, 0, left - 12.0, size.y), words.to_upper(), 27, ink, 96.0)
		var end := 74.0
		var room := w - left - end - 10.0
		var high := 18.0
		draw_rect(Rect2(left, (size.y - high) * 0.5, room, high), Color(ink, 0.14))
		draw_rect(Rect2(left, (size.y - high) * 0.5, roundf(room * _share), high), ink if on else _tint)
		PosterLabel.print_line(self, Rect2(w - end, 0, end - 2.0, size.y), "%d%%" % roundi(_share * 100.0), 30, ink, 100.0, HORIZONTAL_ALIGNMENT_RIGHT)
