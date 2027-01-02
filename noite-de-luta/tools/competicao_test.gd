extends SceneTree
## O editor de competições (`LeagueSheet`): a ficha de fábrica descrita e vestida de volta, marca, cinturão, regras, rounds,
## cidades, nome da noite e do mundo, no mundo fictício (pacote do jogador) e no Mundo real (ficha local), com a carreira
## andando por cima. Use um XDG_DATA_HOME vazio.
## godot --headless --path . --script res://tools/competicao_test.gd -- [--so=ficha|espelho|real]

const RULES := {"palco": "hexagono", "rounds": 2, "rounds_principal": 4, "rounds_titulo": 4, "cotovelos": false, "joelho_chao": true, "chute_chao": true,
	"julgamento": "luta", "pesagem": "mesmo_dia", "video": true, "ponto_peso": true, "cartao": true, "empate": "nunca"}
var checks := 0
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("FALHA " + what)


func _run() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		only = a.trim_prefix("--so=") if a.begins_with("--so=") else only
	if only in ["", "ficha"]:
		_sheets()
	if only in ["", "espelho"]:
		_world(true)
	if only in ["", "real"]:
		_world(false)
	print("competicao: %d conferências, %d falhas" % [checks, errors])
	quit(mini(errors, 1))


func _sheets() -> void:
	var fields := LeagueSheet.fields()
	_check(fields.size() > 35, "campos da ficha (%d)" % fields.size())
	for p: Array in LeagueSheet.presets():
		_check(DesignSpec.clean(fields, p[2]).size() == (p[2] as Dictionary).size(), "estilo %s só tem campo válido" % p[1])
		_check(BeltForge.has(p[2].modelo), "cinturão do estilo %s existe" % p[1])
		_check(_read(p[2].painel, OrgLook.ink_on(Color(String(p[2].painel)))) > 4.0, "texto legível no painel de %s" % p[1])
	var ids := LeagueSheet.houses(true)
	_check(ids.size() > 40 and LeagueSheet.houses(false).size() > 40, "casas dos dois mundos (%d)" % ids.size())
	for fict: bool in [true, false]:
		for it: Array in LeagueSheet.houses(fict):
			var e := LeagueSheet.factory(it[0], fict)
			var whole := LeagueSheet.described(e)
			_check(whole.size() == fields.size(), "%s descrita inteira" % it[1])
			# Gravar sem mexer em nada não deixa rastro; e a ficha vestida com ela mesma continua igual no que importa.
			_check(LeagueSheet.put_on(it[0], whole, fict) == "" and LeagueSheet.of(it[0], fict).is_empty(), "%s sem mudança não grava: %s" % [it[1], LeagueSheet.of(it[0], fict)])
			var same := LeagueSheet.dress(e, whole)
			_check(same.get("regras", {}).get("palco", "octogono") == whole.palco and (same.get("cidades", []) as Array).size() == (e.get("cidades", []) as Array).size(), "%s veste a própria ficha" % it[1])
	var ident := LeagueSheet.rehearse({"nome": "Arena X", "sigla": "AX", "painel": "#102040"})
	_check(OrgLook.of(ident).panel == Color("#102040") and OrgLook.mark(OrgLook.of(ident), 128) != null, "ensaio de uma liga nova")


func _read(a: Variant, b: Color) -> float:
	var x := Color(String(a)).srgb_to_linear().get_luminance() + 0.05
	var y := b.srgb_to_linear().get_luminance() + 0.05
	return maxf(x / y, y / x)


func _world(fict: bool) -> void:
	AppSettings.world_real = not fict
	RealWorld.pending = true
	MirrorWorld.pending = fict
	var w := Career.new_career("Teste", "TST", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, 2027)
	# A carreira aberta: os nomes já saem com a máscara do mundo dela.
	RealWorld.activate(true, fict)
	var tag := "espelho" if fict else "real"
	for id: String in ["ufc", "one", "ksw", "rizin"]:
		var was := LeagueSheet.now(id, fict)
		var title := "Casa %s Nova" % id.capitalize()
		var mine := LeagueSheet.taken(id, fict).merged(RULES, true).merged({"nome": title, "sigla": "Z" + id.left(2).to_upper(), "painel": "#123456", "destaque": "#FFAA00", "listra": "#00CC88",
			"lema": "Só os melhores", "canal": "Canal Nove", "corte": "ponta", "textura": "colmeia", "tv": "asas", "couro": "#223311", "metal": "#C0C0C0", "modelo": "sol",
			"evento": "Noite {n3} em {cidade}", "cidades": [{"cidade": "Cidade Um", "pais": "BRA", "vezes": 3}, {"cidade": "Cidade Dois", "pais": "JPN", "vezes": 1}], "filtro": _filter(), "escudo": _crest()}, true)
		_check(LeagueSheet.put_on(id, mine, fict, w) == "", "%s %s grava" % [tag, id])
		var e := LeagueSheet.now(id, fict)
		_check(e.lema == "Só os melhores" and e.canal == "Canal Nove" and e.cinturao_modelo == "sol" and e.get("filtro") == _filter(), "%s %s vestida" % [tag, id])
		_check(RealOrgs.logo(e) != null and RealOrgs.logo(e).get_width() == 64, "%s %s com o escudo do jogador" % [tag, id])
		_check(was.get("canal") != e.canal, "%s %s a ficha de fábrica não mudou junto" % [tag, id])
		var again := LeagueSheet.taken(id, fict)
		for k: String in mine:
			_check(DesignSpec.same(again[k], mine[k]) or str(again[k]).to_lower() == str(mine[k]).to_lower() or k == "cidades", "%s %s guarda %s: %s" % [tag, id, k, again[k]])
		_check((again.cidades as Array).size() == 2, "%s %s guarda as cidades" % [tag, id])
		var said := I18n.in_world(_name(id, fict))
		_check(title in said or fict and said == mine.sigla, "%s %s nome na tela: %s (%s, %s)" % [tag, id, I18n.in_world(_name(id, fict)), MirrorWorld.ready(), ModPacks.league(id)])
	for id: String in ["ufc", "ksw"]:
		_logo(w, id, fict, "%s %s" % [tag, id])
	if fict:
		_share()
	_look(w, fict, tag)
	_nights(w, fict, tag)
	for id: String in ["ufc", "one", "ksw", "rizin"]:
		_check(LeagueSheet.put_on(id, {}, fict, w) == "" and LeagueSheet.of(id, fict).is_empty(), "%s %s volta ao original" % [tag, id])
		_check(LeagueSheet.now(id, fict).canal != "Canal Nove" and not "Casa" in I18n.in_world(_name(id, fict)), "%s %s sem rastro" % [tag, id])


func _name(id: String, fict: bool) -> String:
	if fict:
		return String(MirrorBrands.BRANDS[id][1])
	for name: String in RealOrgs.doc().orgs:
		if RealOrgs.doc().orgs[name].id == id:
			return name
	return ""


## O logo montado vale no lugar da imagem, em cor e em branco, e sai sem deixar rastro.
func _logo(w: GameWorld, id: String, fict: bool, who: String) -> void:
	var mine := LeagueSheet.taken(id, fict)
	var art := LogoDesign.clean({"simbolo": "lobo", "moldura": "octogono", "montagem": "faixa"})
	_check(LeagueSheet.put_on(id, mine.merged({"logo": art}, true), fict, w) == "", who + " grava o logo montado")
	var e := LeagueSheet.now(id, fict)
	_check(e.get("logo_art", {}) == art and LeagueSheet.taken(id, fict).get("logo") == art, who + " guarda o desenho")
	var tex := RealOrgs.logo(e)
	_check(tex != null and tex.get_width() > 64, who + " mostra o logo montado")
	var white := LeagueSheet.crest(e, true).get_image()
	var c := white.get_pixel(white.get_width() / 2, white.get_height() / 2)
	_check(is_equal_approx(c.r, 1.0) and is_equal_approx(c.g, 1.0) and is_equal_approx(c.b, 1.0), who + " tem a versão branca")
	_check(LeagueSheet.put_on(id, mine, fict, w) == "" and not LeagueSheet.now(id, fict).has("logo_art"), who + " tira o logo montado")


func _crest() -> String:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color("#FFAA00"))
	return WorkshopImages.put(img.save_png_to_buffer())


func _events(w: GameWorld, id: String) -> Array:
	return w.events.values().filter(func(ev: FightEvent) -> bool:
		return not ev.done and ev.week >= w.week and String(RealOrgs.of(Promotions.identity(w, ev)).get("id", "")) == id)


func _look(w: GameWorld, fict: bool, tag: String) -> void:
	for id: String in ["ufc", "one", "ksw", "rizin"]:
		var list := _events(w, id)
		_check(not list.is_empty(), "%s %s tem noite marcada" % [tag, id])
		if list.is_empty():
			continue
		var ev: FightEvent = list[0]
		var look := OrgLook.of(Promotions.identity(w, ev))
		_check(look.accent.is_equal_approx(Color("#FFAA00")) and look.panel.is_equal_approx(Color("#123456")) and look.cut == "ponta" and look.pattern == "colmeia", "%s %s cores e corte" % [tag, id])
		_check(look.channel == "Canal Nove" and look.motto == "Só os melhores" and look.tv == "asas", "%s %s canal, lema e placar" % [tag, id])
		_check(BeltDesigns.of(look).id == "sol" and BeltDesigns.of(look).strap.is_equal_approx(Color("#223311")), "%s %s cinturão" % [tag, id])
		_check(OrgLook.mark(look, 128) != null and OrgLook.mark(look, 128).get_width() == 64, "%s %s escudo na casa" % [tag, id])
		_check(ImageFilter.look(look.real) == ImageFilter.look({"filtro": _filter()}), "%s %s filtro próprio" % [tag, id])
		var r := Promotions.rules(w, ev)
		_check(r.stage == "hexagono" and r.cage and not r.circle and not r.elbows and r.ground_knees and r.soccer and r.judging == "luta", "%s %s palco e golpes: %s" % [tag, id, r])
		_check(r.weigh == "mesmo_dia" and r.var and r.miss_point and r.card and r.forced, "%s %s pesagem, vídeo e pontos" % [tag, id])
		_check(Promotions.rules_lines(r).size() > 6, "%s %s regras em frases" % [tag, id])
		var title := RealOrgs.title_of(w, ev, false)
		_check(title.begins_with("Noite ") or ev.name.rstrip("0123456789") == ev.name, "%s %s nome da noite: %s (%s)" % [tag, id, title, ev.name])


func _nights(w: GameWorld, _fict: bool, tag: String) -> void:
	for b: Bout in w.bouts.values():
		if b.status == "marcada" and w.event(b.event_id) != null and String(RealOrgs.of(Promotions.identity(w, w.event(b.event_id))).get("id", "")) in ["ufc", "ksw", "one"]:
			_check(b.rounds == (4 if b.title or b.interim or b.bmf or b.belt != "" or b.lg == "zen:t" or b.main_event else 2), "%s luta marcada com os rounds da casa (%d)" % [tag, b.rounds])
	var before := {}
	for id: int in w.events:
		before[id] = true
	for i in 5:
		Career.advance_week(w, true)
	var seen := 0
	var fresh := 0
	for b: Bout in w.bouts.values():
		var ev := w.event(b.event_id)
		if b.status != "feita" or ev == null or not String(RealOrgs.of(Promotions.identity(w, ev)).get("id", "")) in ["ufc", "ksw", "one"] or not before.has(ev.id):
			continue
		if ev.week < w.week - 5:
			continue
		seen += 1
		_check(b.rounds in [2, 4] and int(b.result.get("round", 1)) <= b.rounds, "%s luta feita em %d rounds, acabou no %s" % [tag, b.rounds, b.result.get("round")])
		_check(int(b.result.get("winner", -1)) >= 0 or b.result.get("method", "") in ["SR", "DQ"], "%s sem empate com decisão obrigatória: %s" % [tag, b.result.get("method")])
	_check(seen > 4, "%s lutas feitas com a regra nova (%d)" % [tag, seen])
	for ev: FightEvent in w.events.values():
		if not before.has(ev.id) and String(RealOrgs.of(Promotions.identity(w, ev)).get("id", "")) in ["ksw", "rizin"]:
			fresh += 1
			_check(ev.city in ["Cidade Um", "Cidade Dois"], "%s noite nova em %s" % [tag, ev.city])
	print("%s: %d lutas feitas, %d noites novas" % [tag, seen, fresh])


func _filter() -> String:
	return String(Workshop.options("filtro")[1][0])


## Um filtro feito pelo jogador vai dentro do pacote com a liga que o usa.
func _share() -> void:
	var mine := Workshop.put("filtro", "Meu teste", Workshop.find("filtro", _filter()).dados)
	_check(LeagueSheet.put_on("pfl", LeagueSheet.taken("pfl", true).merged({"filtro": mine}, true), true) == "", "liga com o filtro do jogador")
	var id := String(LeagueSheet.now("pfl", true).filtro)
	_check(id.begins_with("pacote:") and not Workshop.find("filtro", id).is_empty(), "o filtro foi junto no pacote: %s" % id)
	var row: Dictionary = ModBuilder.mine()[0].criacoes
	_check(row.has("filtro"), "pacote com a criação dentro")
	LeagueSheet.put_on("pfl", {}, true)
