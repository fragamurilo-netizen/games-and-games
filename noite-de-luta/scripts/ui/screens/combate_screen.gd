extends BaseScreen
## Combate, o jornal do mundo da luta (as regras estão em `Combate`; as peças impressas, em `Newspaper`).
##   Capa      a primeira página inteira, numa folha só
##   Notícias  tudo o que saiu, semana por semana
##   Redes     o que os atletas publicam
##   Listas    peso por peso, promessas, quem parou e os recordes
## Com `art` é a matéria aberta, com `bout` a conversa sobre uma luta e com `tab = "fotos"` o estúdio de fotos.

const Media := preload("res://scripts/ui/components/combate_media.gd")
const Sections := preload("res://scripts/ui/screens/sections_screen.gd")
const Reel := preload("res://scripts/systems/fight_reel.gd")
const Fields := preload("res://scripts/ui/components/editor_ui.gd")
const TABS := [["capa", "Capa"], ["noticias", "Notícias"], ["redes", "Redes"], ["listas", "Listas"]]
## Endereços de antes que hoje são parte de outra página: [aba, recorte].
const MOVED := {"materias": ["noticias", "materias"], "entrevistas": ["noticias", "entrevistas"], "bastidores": ["noticias", "bastidores"],
	"p4p": ["listas", "p4p"], "promessas": ["listas", "promessas"], "aposentados": ["listas", "aposentados"]}
const SCOPE := [["todas", "Tudo"], ["seguindo", "Quem eu sigo"], ["lutas", "Lutas"], ["mercado", "Mercado"], ["entrevistas", "Entrevistas"],
	["materias", "Matérias"], ["bastidores", "Bastidores"]]
const ABOUT_FIGHTS := ["coletiva", "cinturao", "resultado", "noite", "circuito", "anuncio", "baixa", "ranking", "rivalidade", "premio"]
const ABOUT_MARKET := ["mercado", "liga", "dinheiro", "contrato", "tv", "organizacao", "equipe", "aposentadoria", "adeus", "saida"]
const PLACES := [["0", "Arena"], ["1", "Academia"], ["2", "Octógono"], ["3", "Coletiva"], ["4", "Túnel"], ["5", "Estúdio"]]
## Semanas que a página de notícias mostra de cada vez.
const WEEKS := 2

var _tab := "capa"
var _scope := "todas"
var _weeks := WEEKS
var _query := ""
var _found: VBoxContainer
var _feed := "todas"
var _posts := 12
var _bout := -1
var _list := "p4p"
var _face := -1
var _place := Newspaper.ARENA
## A matéria aberta; vazia, são as páginas.
var _art: Dictionary = {}


func setup(p: Dictionary) -> void:
	super.setup(p)
	var tab := String(p.get("tab", "capa"))
	if MOVED.has(tab):
		_tab = MOVED[tab][0]
		if _tab == "listas":
			_list = MOVED[tab][1]
		else:
			_scope = MOVED[tab][1]
	else:
		_tab = tab
	_bout = int(p.get("bout", -1))
	_feed = String(p.get("mode", "todas"))
	_art = p.get("art", {})
	_face = int(p.get("fid", -1))
	_place = clampi(int(p.get("scene", 0)), Newspaper.ARENA, Newspaper.STUDIO)
	screen_title = "Fotos" if _tab == "fotos" else "Combate"
	max_content_width = 1500.0


func refresh() -> void:
	var w := world()
	if w == null:
		return
	Combate.ensure(w)
	screen_subtitle = GameWorld.week_short(int(_art.get("wk", w.week)))
	UIManager.refresh_chrome()
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S3)
	hide_footer()
	if not _art.is_empty():
		_reader(w, c, _art)
		return
	if _tab == "fotos":
		_photos(w)
		return
	if _bout < 0:
		sections(TABS, _tab, _go)
	match _tab:
		"noticias":
			_news(w, c)
		"redes":
			_social(w, c)
		"listas":
			_lists(w)
		_:
			_front(w, c)


func _go(key: String) -> void:
	_tab = key
	_bout = -1
	_again()


func _again() -> void:
	set_meta(&"scroll_y", 0)
	scroll_to_top()
	refresh()


static func _read(a: Dictionary) -> void:
	UIManager.push("combate", {"art": a})


static func _athlete(id: int) -> void:
	UIManager.push("fighter", {"id": id})


# --- Capa ------------------------------------------------------------------------------------

func _front(w: GameWorld, c: VBoxContainer) -> void:
	c.add_child(Newspaper.front(w, content_width(), _read, _go))
	var lead: Dictionary = (Combate.latest(w).get("a", [{}]) as Array + [{}])[0]
	var people := Newspaper.subjects(w, lead)
	c.add_child(HubKit.index([
		ProgrammeLine.make("CagePulse TV", "", UIManager.push.bind("highlights")),
		ProgrammeLine.make(I18n.t("Fotos"), people[0].short_name() if not people.is_empty() else "", _album.bind(people[0].id if not people.is_empty() else -1, Newspaper.scene_for(lead))),
		ProgrammeLine.make(I18n.t("Guardar esta capa"), "", func(): Moment.save(func() -> Control: return Moment.combate_cover(w), "combate", Moment.TALL))]))


# --- Notícias --------------------------------------------------------------------------------

func _news(w: GameWorld, c: VBoxContainer) -> void:
	var field := Fields.search("Atleta ou assunto", _query, func(q: String):
		_query = q.strip_edges()
		_weeks = WEEKS
		_fill_news(w), func(): pass)
	var line := HubKit.index([ProgrammeLine.make(I18n.t("Filtro"), _scope_name(), _filter.bind(w))])
	if UILayout.side_by_side():
		var bar := UIKit.hbox(UITokens.S4)
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(field)
		bar.add_child(line)
		c.add_child(bar)
	else:
		c.add_child(field)
		c.add_child(line)
	_found = UIKit.vbox(UITokens.S3)
	c.add_child(_found)
	_fill_news(w)


func _scope_name() -> String:
	for it: Array in SCOPE:
		if it[0] == _scope:
			return I18n.t(String(it[1]))
	return ""


func _filter(w: GameWorld) -> void:
	PickSheet.filters(I18n.t("Filtro"), [["", SCOPE, func() -> String: return _scope, func(k: String):
		_scope = k
		_weeks = WEEKS
		refresh()]], func() -> String:
			var n := 0
			for wk: Dictionary in _digest(w):
				n += (wk.arts as Array).size() + (wk.news as Array).size()
			return I18n.t("Ver %s") % Fmt.plural(n, "notícia", "notícias"))


func _fill_news(w: GameWorld) -> void:
	if not is_instance_valid(_found):
		return
	UIKit.clear(_found)
	var weeks := _digest(w)
	if weeks.is_empty():
		var why := I18n.t("Nenhuma notícia encontrada") if _query != "" else (I18n.t("Quem você segue não foi notícia ainda") if _scope == "seguindo" else I18n.t("Nada publicado ainda"))
		_found.add_child(HubKit.idle(why, "noite"))
		return
	# No largo, as semanas correm em duas colunas: cada uma entra na que estiver mais curta.
	var cols: Array[VBoxContainer] = [_found]
	var tall: Array[float] = [0.0, 0.0]
	var shown := _weeks
	if UILayout.side_by_side():
		var row := UIKit.hbox(UITokens.S3)
		_found.add_child(row)
		cols.clear()
		shown *= 2
		for i in 2:
			var col := UIKit.vbox(UITokens.S3)
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(col)
			cols.append(col)
	for wk: Dictionary in weeks.slice(0, shown):
		var at := 1 if cols.size() > 1 and tall[1] < tall[0] else 0
		cols[at].add_child(_week_page(w, wk))
		tall[at] += 90.0 + (330.0 if not (wk.arts as Array).is_empty() else 0.0) + 150.0 * maxi(0, (wk.arts as Array).size() - 1) + 62.0 * (wk.news as Array).size()
	if weeks.size() > shown:
		_found.add_child(UIKit.button(I18n.t("Semanas anteriores"), "GhostButton", func():
			_weeks += WEEKS
			var at := scroll().scroll_vertical
			_fill_news(w)
			scroll().set_deferred(&"scroll_vertical", at)))


## O que saiu, da semana mais nova para a mais antiga: {wk, arts: [matéria], news: [{people, strong, rest, story}]}.
func _digest(w: GameWorld) -> Array:
	var words := Sections.search_key(_query).split(" ", false)
	var weeks := {}
	var page := func(wk: int) -> Dictionary:
		if not weeks.has(wk):
			weeks[wk] = {"wk": wk, "arts": [], "news": []}
		return weeks[wk]
	if _scope != "bastidores":
		for a: Dictionary in Combate.articles(w):
			if _fits(w, a.get("f", []), String(a.k), a.has("bout"), true) and _has_words(w, a, words):
				page.call(int(a.get("wk", w.week))).arts.append(a)
	if _scope not in ["bastidores", "materias", "entrevistas"]:
		for i in range(w.news.size() - 1, -1, -1):
			var item: Dictionary = w.news[i]
			var ids: Array = item.get("fighters", [])
			if not _fits(w, ids, String(item.get("kind", "")), false, false):
				continue
			var split := DashKit.headline_split(String(item.text))
			var story := {"brief": true, "k": String(item.get("kind", "")), "wk": int(item.week), "f": ids, "t": split[0] if split[0] != "" else split[1], "l": split[1] if split[0] != "" else "", "p": []}
			if _has_words(w, story, words):
				page.call(int(item.week)).news.append({"people": ids, "strong": split[0], "rest": split[1], "story": story if not ids.is_empty() and w.fighter(int(ids[0])) != null else {}})
	if _scope in ["todas", "bastidores", "seguindo"]:
		for ed: Dictionary in Combate.editions(w):
			for g: Dictionary in ed.get("g", []):
				var ids: Array = g.get("f", [])
				if _fits(w, ids, "", false, false) and _has_words(w, {"t": String(g.t), "f": ids}, words):
					page.call(int(ed.wk)).news.append({"people": ids, "strong": "", "rest": I18n.t(String(g.t)), "story": {}, "who": int(ids[0]) if not ids.is_empty() else -1})
	var keys := weeks.keys()
	keys.sort()
	keys.reverse()
	return keys.map(func(k: int) -> Dictionary: return weeks[k])


func _fits(w: GameWorld, ids: Array, kind: String, fight: bool, written: bool) -> bool:
	match _scope:
		"seguindo":
			return ids.any(func(id: Variant) -> bool:
				var f := w.fighter(int(id))
				return f != null and (w.is_followed(f) or w.is_user_fighter(f)))
		"lutas":
			return fight or kind in ABOUT_FIGHTS
		"mercado":
			return kind in ABOUT_MARKET
		"entrevistas":
			return kind == "entrevista"
		"materias":
			return written
	return true


static func _has_words(w: GameWorld, a: Dictionary, words: PackedStringArray) -> bool:
	if words.is_empty():
		return true
	var text := "%s %s %s" % [a.t, a.get("l", ""), " ".join(a.get("p", []))]
	for f in Newspaper.subjects(w, a):
		text += " " + f.display_name()
	for q: Dictionary in a.get("qa", []):
		text += " " + String(q.q) + " " + String(q.a)
	var key := Sections.search_key(text)
	for word in words:
		if not word in key:
			return false
	return true


## Uma página por semana: a matéria maior com a foto, as outras com o rosto e o plantão em notas.
func _week_page(w: GameWorld, wk: Dictionary) -> Control:
	var v := UIKit.vbox(14)
	v.add_child(Newspaper.heading(GameWorld.week_short(int(wk.wk))))
	var list: Array = wk.arts
	if not list.is_empty():
		v.add_child(Newspaper.lead(w, list[0], 230, _read.bind(list[0]), 72))
	for i in range(1, list.size()):
		v.add_child(Newspaper.rule())
		v.add_child(Newspaper.aside(w, list[i], _read.bind(list[i])))
	if (wk.news as Array).is_empty():
		return Newspaper.sheet(v, 24)
	if not list.is_empty():
		v.add_child(Newspaper.rule(3.0))
	var wire := UIKit.vbox(0)
	v.add_child(wire)
	for it: Dictionary in wk.news:
		var go := Callable()
		if not (it.story as Dictionary).is_empty():
			go = _read.bind(it.story)
		elif int(it.get("who", -1)) >= 0:
			go = _athlete.bind(int(it.who))
		wire.add_child(Newspaper.brief(w, it.people, it.strong, it.rest, go))
	return Newspaper.sheet(v, 24)


# --- A matéria -------------------------------------------------------------------------------

func _reader(w: GameWorld, c: VBoxContainer, a: Dictionary) -> void:
	var wide := UILayout.side_by_side()
	var page := c
	var side := c
	var room := content_width()
	if wide:
		var row := UIKit.hbox(SPLIT)
		page = UIKit.vbox(UITokens.S3)
		side = UIKit.vbox(UITokens.S3)
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.size_flags_stretch_ratio = 1.9
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(page)
		row.add_child(side)
		c.add_child(row)
		room = (room - SPLIT) * 1.9 / 2.9
	page.add_child(_article(w, a, room))
	var people := Newspaper.subjects(w, a)
	var b := w.bout(int(a.get("bout", -1)))
	var film: Control = null
	if b != null and Reel.playable(w, b):
		film = Media.feature(w, b.id, -1, a.get("cue", []))
	elif not a.has("bout") and not people.is_empty() and not a.get("brief", false):
		film = Media.feature(w, -1, people[0].id)
	if film != null:
		side.add_child(film)
	var lines := _about_bout(w, b, film != null)
	if b != null and not Social.timeline(w, "todas", b.id).is_empty():
		lines.append(ProgrammeLine.make(I18n.t("Reações nas redes"), "", UIManager.push.bind("combate", {"tab": "redes", "bout": b.id})))
	if not people.is_empty():
		lines.append(ProgrammeLine.make(I18n.t("Fotos"), people[0].short_name(), _album.bind(people[0].id, Newspaper.scene_for(a))))
	if not lines.is_empty():
		side.add_child(HubKit.index(lines))
	if not people.is_empty():
		var rows := UIKit.vbox(0)
		for f in people:
			rows.add_child(FightKit.fighter_row(w, f, _athlete.bind(f.id)))
		side.add_child(rows)
	var more := _related(w, a)
	if not more.is_empty():
		side.add_child(UIKit.section_header("Leia também"))
		for story: Dictionary in more:
			side.add_child(NewsClip.of_story(w, story, _read.bind(story)))


func _article(w: GameWorld, a: Dictionary, room: float) -> Control:
	var wide := room >= 760.0
	var v := UIKit.vbox(14)
	v.add_child(Newspaper.Folio.make(GameWorld.week_short(int(a.get("wk", w.week)))))
	v.add_child(Newspaper.Banner.make(String(a.t), 104, 0.55))
	if String(a.get("l", "")) != "":
		v.add_child(Newspaper.copy(String(a.l), 26, true))
	var people := Newspaper.subjects(w, a)
	if not people.is_empty():
		v.add_child(Newspaper.shot(w, a, roundi(room * (0.42 if wide else 0.60))))
	var who := Newspaper.byline(w, a)
	if who != "":
		v.add_child(Newspaper.copy(who, 19, true, Newspaper.SOFT))
	var blocks: Array = []
	for para: String in a.get("p", []):
		blocks.append(Newspaper.copy(para, 26 if Newspaper.is_quote(para) else 23, Newspaper.is_quote(para)))
	for item: Dictionary in a.get("qa", []):
		var both := UIKit.vbox(5)
		both.add_child(Newspaper.copy(String(item.q), 23, true))
		both.add_child(Newspaper.copy(String(item.a), 23))
		both.set_meta(&"weight", 100.0 + String(item.q).length() * 1.1 + String(item.a).length())
		blocks.append(both)
	if not blocks.is_empty():
		v.add_child(Newspaper.flow(blocks, 2 if wide else 1))
	if a.has("poll") and people.size() > 1:
		v.add_child(Newspaper.heading(I18n.t("Quem vence?")))
		v.add_child(Newspaper.Poll.make(people[0].short_name(), people[1].short_name(), int(a.poll)))
	return Newspaper.sheet(v, 34 if wide else 24)


func _related(w: GameWorld, a: Dictionary) -> Array:
	var near: Array = []
	var far: Array = []
	for story: Dictionary in Combate.articles(w):
		if story.t == a.t:
			continue
		(near if (story.get("f", []) as Array).any(func(id: Variant) -> bool: return (a.get("f", []) as Array).has(id)) else far).append(story)
		if near.size() == 3:
			break
	return (near + far).slice(0, 3)


## As linhas que levam à luta de que se fala.
func _about_bout(w: GameWorld, b: Bout, filmed := false) -> Array:
	if b == null:
		return []
	var out: Array = []
	if Reel.playable(w, b) and not filmed:
		out.append(ProgrammeLine.make(I18n.t("Ver a luta"), "", UIManager.push.bind("replay", {"bout": b.id})))
	var ev := w.event(b.event_id)
	if ev != null:
		out.append(ProgrammeLine.make(I18n.t("O card inteiro"), ev.name, UIManager.push.bind("event", {"id": ev.id})))
	return out


# --- Redes -----------------------------------------------------------------------------------

func _social(w: GameWorld, c: VBoxContainer) -> void:
	var rows := Social.timeline(w, _feed, _bout)
	var loud: Dictionary = {}
	if _bout < 0 and _feed != "seguindo":
		for p: Dictionary in Social.timeline(w, "alta"):
			if w.fighter(int(p.f)) != null and String(p.t).length() < 190:
				loud = p
				break
	var page := c
	if _bout >= 0:
		page = _talk(w)
	elif not loud.is_empty():
		page = beside(Newspaper.quote(w, loud, _athlete.bind(int(loud.f))), 0.85)
	if _bout < 0:
		var opts := OptionList.new()
		opts.add(OptionRow.pick(I18n.t("Mostrar"), [["todas", I18n.t("Recentes")], ["alta", I18n.t("Em alta")], ["seguindo", I18n.t("Quem eu sigo")]], _feed, func(k: String):
			_feed = k
			_posts = 12
			refresh()))
		_press_office(w, opts)
		page.add_child(opts)
	rows = rows.filter(func(p: Dictionary) -> bool: return p != loud)
	if rows.is_empty():
		if _bout < 0 and loud.is_empty():
			page.add_child(HubKit.idle(I18n.t("Siga atletas na ficha deles para ver aqui o que publicam") if _feed == "seguindo" else I18n.t("Ninguém publicou nada ainda"), "carreira"))
		return
	var list := UIKit.vbox(UITokens.S3)
	page.add_child(list)
	var wk := -1
	for i in mini(_posts, rows.size()):
		var p: Dictionary = rows[i]
		if _feed != "alta" and int(p.wk) != wk:
			wk = int(p.wk)
			list.add_child(UIKit.section_header(GameWorld.week_short(wk)))
		list.add_child(_post(w, p))
	if rows.size() > _posts:
		page.add_child(UIKit.button(I18n.t("Mais publicações"), "GhostButton", func():
			_posts += 12
			var at := scroll().scroll_vertical
			refresh()
			scroll().set_deferred(&"scroll_vertical", at)))


## A conversa sobre uma luta: o cartaz dela, o que leva à luta e a matéria que saiu.
func _talk(w: GameWorld) -> VBoxContainer:
	var b := w.bout(_bout)
	if b == null or w.fighter(b.a) == null or w.fighter(b.b) == null:
		return content()
	var ev := w.event(b.event_id)
	var poster := FightPoster.of_bout(w, b, ev)
	var page := beside(HubKit.sized(poster, true), 1.0)
	var lines := _about_bout(w, b)
	for a: Dictionary in Combate.articles(w):
		if int(a.get("bout", -1)) == b.id:
			lines.append(ProgrammeLine.say(String(a.t), "", _read.bind(a)))
			break
	page.add_child(HubKit.index(lines))
	return page


## A assessoria da equipe: a crise que espera decisão e a publicação da semana.
func _press_office(w: GameWorld, opts: OptionList) -> void:
	if w.is_president():
		return
	for d: Dictionary in w.decisions:
		if d.k == "crise" and w.is_user_fighter(w.fighter(int(d.f))):
			opts.add(OptionRow.go(String(d.t), DecisionSheet.open.bind(w, int(d.id), refresh), "", Decisions.due_text(w, d)))
	var roster := w.user_fighters().filter(func(f: Fighter) -> bool: return f.is_pro())
	if roster.is_empty():
		return
	var ready := roster.filter(func(f: Fighter) -> bool: return Social.can_publish(w, f))
	if not ready.is_empty():
		opts.add(OptionRow.go(I18n.t("Publicar pela equipe"), _speaker.bind(w, ready), "", (ready[0] as Fighter).short_name() if ready.size() == 1 else Fmt.plural(ready.size(), "atleta", "atletas")))
		return
	var next := 999
	for f: Fighter in roster:
		if Decisions.find(w, "crise", f.id).is_empty():
			next = mini(next, int(f.social.get("campaign", -999)) + Social.CAMPAIGN_GAP - w.week)
	if int(w.site.get("team_post", -1)) == w.week:
		next = maxi(1, next if next < 999 else 1)
	if next > 0 and next < 999:
		var row := OptionRow.go(I18n.t("Publicar pela equipe"), func(): pass, "", GameWorld.week_short(w.week + next))
		row.disabled = true
		opts.add(row)


func _speaker(w: GameWorld, ready: Array) -> void:
	if ready.size() == 1:
		_compose(w, ready[0])
		return
	UIManager.open_sheet(func() -> Control:
		var v := UIKit.vbox(UITokens.S2)
		v.add_child(UIKit.label(I18n.t("Quem vai falar?"), "Title"))
		for f: Fighter in ready:
			v.add_child(FightKit.fighter_row(w, f, func():
				UIManager.close_modal()
				_compose(w, f), I18n.t("%s seguidores") % Social.followers_text(f)))
		return v)


func _compose(w: GameWorld, f: Fighter) -> void:
	var options := Social.pitches(w, f)
	if options.is_empty():
		refresh()
		return
	UIManager.open_sheet(func() -> Control:
		var v := UIKit.vbox(UITokens.S2)
		v.add_child(UIKit.label(I18n.t("O que %s publica?") % f.short_name(), "Title", true))
		v.add_child(UIKit.label(Persona.mic_advice(f), "Body", true))
		var list := UIKit.vbox(0)
		for o: Dictionary in options:
			list.add_child(AnswerRow.make(I18n.t(String(o.title)), String(o.quote), _publish.bind(w, f, o), [[String(o.tag), int(o.fit) >= 0]]))
		v.add_child(list)
		v.add_child(UIKit.button(I18n.t("Cancelar"), "GhostButton", UIManager.close_modal))
		return v)


func _publish(w: GameWorld, f: Fighter, o: Dictionary) -> void:
	var post := Social.publish(w, f, String(o.k), int(o.get("target", -1)))
	UIManager.close_modal()
	if not post.is_empty():
		GameManager.save_now()
		_feed = "todas"
		UIManager.toast(I18n.t("Publicação no ar."))
	_again()


## Uma publicação: quem falou, o que disse, quem respondeu e o alcance.
func _post(w: GameWorld, p: Dictionary) -> Control:
	var f := w.fighter(int(p.f))
	var v := UIKit.vbox(4)
	if f == null:
		return v
	v.add_child(FightKit.fighter_row(w, f, _athlete.bind(f.id), "%s · %s" % [Social.handle(f), I18n.t("%s seguidores") % Social.followers_text(f)], Color(0, 0, 0, 0), " "))
	var words := UIKit.label(String(p.t), "Body", true)
	words.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(UIKit.margin(words, 4, 4, 4, 0))
	var other := w.fighter(int(p.get("o", -1)))
	if other != null and p.has("reply"):
		var back := UIKit.hbox(10)
		back.add_child(FightKit.cutout(w, other, 56, true, 1.1))
		var said := UIKit.vbox(0)
		said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		said.add_child(UIKit.label(I18n.t("%s respondeu") % other.short_name(), "H3"))
		said.add_child(UIKit.label(String(p.reply), "Body", true))
		back.add_child(said)
		v.add_child(UIKit.margin(back, 34, 8, 4, 0))
	var foot := UIKit.hbox(UITokens.S3)
	var count := Fmt.plural(int(p.get("lk", 0)), I18n.t("curtida"), I18n.t("curtidas"))
	if int(p.get("gain", 0)) > 0:
		count += ", " + I18n.t("+%s seguidores") % Fmt.thousands(int(p.gain))
	var reach := UIKit.label(count, "Small")
	reach.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reach.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(reach)
	if _bout < 0 and w.bout(int(p.get("b", -1))) != null:
		foot.add_child(UIKit.button(I18n.t("A conversa"), "TextButton", UIManager.push.bind("combate", {"tab": "redes", "bout": int(p.b)})))
	var follows := w.is_followed(f)
	foot.add_child(UIKit.button(I18n.t("Seguindo") if follows else I18n.t("Seguir"), "TextButton", func():
		w.toggle_follow(f)
		GameManager.save_now()
		var at := scroll().scroll_vertical
		refresh()
		scroll().set_deferred(&"scroll_vertical", at)))
	v.add_child(UIKit.margin(foot, 4, 0, 4, 0))
	return v


# --- Listas ----------------------------------------------------------------------------------

func _lists(w: GameWorld) -> void:
	var books := Combate.lists(w).filter(func(l: Dictionary) -> bool: return not (l.rows as Array).is_empty())
	var names: Array = [["p4p", I18n.t("Peso por peso")], ["p4pf", I18n.t("Peso por peso (F)")], ["promessas", I18n.t("Promessas")], ["aposentados", I18n.t("Quem parou")]]
	for i in books.size():
		names.append([str(i), I18n.t(String(books[i].t))])
	var rows := _ranked(w, books)
	var first: Fighter = null
	for r: Dictionary in rows:
		if r.f != null:
			first = r.f
			break
	var page := beside(_star(w, first) if UILayout.side_by_side() and first != null else null, 0.62)
	var opts := OptionList.new()
	opts.add(OptionRow.pick(I18n.t("Lista"), names, _list, func(k: String):
		_list = k
		refresh()))
	page.add_child(opts)
	if rows.is_empty():
		page.add_child(HubKit.idle(I18n.t("Ninguém entrou nesta lista ainda"), "noite"))
		return
	var list := UIKit.vbox(0)
	for i in rows.size():
		var r: Dictionary = rows[i]
		var f: Fighter = r.f
		var row := PaperRow.of(w, f, _athlete.bind(f.id)) if f != null else PaperRow.nobody(String(r.name))
		row.lead = str(i + 1)
		row.under = String(r.under)
		row.side = String(r.side)
		row.low = String(r.get("low", ""))
		row.mine = f != null and w.is_user_fighter(f)
		if look != null and f != null:
			look.follow(row, str(f.id), _star.bind(w, f))
		list.add_child(row)
	page.add_child(PaperSheet.of(list, 14, Newspaper.PAPER))


func _star(w: GameWorld, f: Fighter) -> Control:
	var p := AthletePoster.of_athlete(w, f)
	p.custom_minimum_size.y = clampf(UILayout.viewport.y - 230.0, 300.0, 820.0)
	return p.open(_athlete.bind(f.id), f.display_name())


func _ranked(w: GameWorld, books: Array) -> Array:
	var out: Array = []
	match _list:
		"p4p", "p4pf":
			var fem := _list == "p4pf"
			var lst := Combate.p4p(w, fem)
			for i in lst.size():
				var f: Fighter = lst[i]
				var mv := Combate.p4p_move(w, fem, f, i)
				out.append({"f": f, "under": Matchmaker.division_name(f.division), "side": f.record_text(), "low": I18n.t("Novo") if mv == 99 else ("▲ %d" % mv if mv > 0 else ("▼ %d" % -mv if mv < 0 else ""))})
		"promessas":
			for f: Fighter in Combate.prospects(w):
				var pro := f.is_pro() and f.fights() > 0
				out.append({"f": f, "under": "%s · %s" % [Matchmaker.division_short(f.division), Fmt.plural(w.age_of(f), "ano", "anos")],
					"side": f.record_text() if pro else "%d-%d" % [int(f.amateur.get("w", 0)), int(f.amateur.get("l", 0))], "low": "" if pro else I18n.t("Amador")})
		"aposentados":
			for f: Fighter in Combate.retirees(w).slice(0, 30):
				out.append({"f": f, "under": I18n.t("Hall da Fama") if Legacy.in_hall(w, f.id) else Matchmaker.division_name(f.division), "side": f.record_text(), "low": GameWorld.week_short(f.retired_week)})
		_:
			var k := int(_list)
			if k < books.size():
				for r: Array in books[k].rows:
					var f: Fighter = r[0]
					out.append({"f": f, "name": String(r[1]), "under": Matchmaker.division_name(f.division) if f != null else (DataDB.nation_name(String(r[3])) if String(r[3]) != "" else ""), "side": String(r[2])})
	return out


# --- Fotos -----------------------------------------------------------------------------------

static func _album(fid: int, place: int) -> void:
	UIManager.push("combate", {"tab": "fotos", "fid": fid, "scene": place})


## Quem foi notícia e os melhores do mundo, sem repetir.
func _lineup(w: GameWorld) -> Array:
	var all := {}
	for a: Dictionary in Combate.latest(w).get("a", []):
		for f in Newspaper.subjects(w, a):
			all[f.id] = f
	for f: Fighter in Combate.p4p(w, false, 5) + Combate.p4p(w, true, 5):
		all[f.id] = f
	return all.values().slice(0, 12)


## Foto impressa com quem o jogador quiser e onde quiser. O que se guarda é a folha que aparece.
func _photos(w: GameWorld) -> void:
	var people := _lineup(w)
	var f := w.fighter(_face)
	if f == null and not people.is_empty():
		f = people[0]
	if f == null:
		content().add_child(HubKit.idle(I18n.t("Ninguém foi notícia ainda"), "noite"))
		return
	if not people.has(f):
		people.push_front(f)
	_face = f.id
	var high := HubKit.free_height() - 230.0 if UILayout.side_by_side() else content_width() * 0.86
	var page := beside(Newspaper.picture(w, f, _place, roundi(high)), 1.15)
	var opts := OptionList.new()
	opts.add(OptionRow.pick(I18n.t("Atleta"), people.map(func(x: Fighter) -> Array: return [x.id, x.short_name()]), f.id, func(id: int):
		_face = id
		refresh()))
	opts.add(OptionRow.pick(I18n.t("Lugar"), PLACES.map(func(x: Array) -> Array: return [int(x[0]), I18n.t(String(x[1]))]), _place, func(k: int):
		_place = k
		refresh()))
	page.add_child(opts)
	page.add_child(HubKit.index([
		ProgrammeLine.make(I18n.t("Procurar outro atleta"), "", _find.bind(w)),
		ProgrammeLine.make(I18n.t("Ficha"), f.short_name(), _athlete.bind(f.id))]))
	DuelSheet.answers(footer(), [[I18n.t("Guardar a foto"), "PrimaryButton", func():
		Moment.save(func() -> Control: return Newspaper.picture(w, f, _place, 470), "combate-%s-%d" % [f.short_name(), _place])]])


func _find(w: GameWorld) -> void:
	UIManager.open_sheet(func() -> Control:
		var v := UIKit.vbox(UITokens.S2)
		var list := UIKit.vbox(0)
		var fill := func(q: String):
			UIKit.clear(list)
			var words := Sections.search_key(q).split(" ", false)
			if words.is_empty():
				return
			var hits: Array = w.fighters.values().filter(func(f: Fighter) -> bool:
				var key := Sections.search_key(f.display_name() + " " + f.nickname)
				return Array(words).all(func(s: String) -> bool: return s in key))
			hits.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity)
			for f: Fighter in hits.slice(0, 8):
				list.add_child(FightKit.fighter_row(w, f, func():
					UIManager.close_modal()
					_face = f.id
					refresh()))
			if hits.is_empty():
				list.add_child(UIKit.label(I18n.t("Nenhum atleta encontrado"), "Muted"))
		v.add_child(Fields.search("Nome ou apelido", "", fill, func(): pass))
		v.add_child(list)
		return v)
