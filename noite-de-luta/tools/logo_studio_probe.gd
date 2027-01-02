extends SceneTree
## Verifica silhuetas, cores, rascunho e persistência sem montar uma carreira.

var errors := 0
var hashes := {}


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, detail: String) -> void:
	if not ok:
		errors += 1
		push_error(detail)


func _rasterize(label: String, svg: String) -> void:
	var image := Image.new()
	if image.load_svg_from_string(svg, 0.5) != OK:
		_check(false, "SVG inválido em " + label)
		return
	_check(image.get_used_rect().get_area() > 500, "Vazio em " + label)
	var value := hash(image.get_data())
	_check(not hashes.has(value), "Logo repetido em %s e %s" % [label, hashes.get(value, "")])
	hashes[value] = label


## O logo montado: ideias, troca de peça, desfazer, gravação e a volta ao clássico.
func _ideas(editor: Node, team: Team, kind: String) -> void:
	var before := team.to_dict()
	_check(not before.has("logo_art"), "Save sem logo montado fica como era em " + kind)
	var list := LogoDesign.suggest(LogoArt.who(team), 24, 3)
	_check(list == LogoDesign.suggest(LogoArt.who(team), 24, 3), "A mesma semente repete as ideias")
	_check(list.size() == 24 and list.all(func(d: Dictionary) -> bool: return d.has("montagem") and LogoDesign.clean(d) == d), "Ideias limpas em " + kind)
	editor._wear(list[0])
	editor._wear(list[1])
	_check(team.logo_art == list[1], "Vestir a ideia em " + kind)
	editor._restore()
	_check(team.logo_art == list[0], "Desfazer a ideia em " + kind)
	var copy := Team.from_dict(JSON.parse_string(JSON.stringify(team.to_dict())))
	_check(LogoDesign.clean(copy.logo_art) == team.logo_art, "Persistência da ideia em " + kind)
	for detail in 3:
		_check(LogoArt.of_team(copy, 96, detail) != null, "Desenho do logo montado em " + kind)
	editor._wear({})
	_check(team.to_dict() == before, "Voltar ao clássico em " + kind)
	_check(LogoDesign.clean(LogoDesign.from_classic(team)).has("montagem"), "Clássico levado à Oficina em " + kind)


## Toda opção da ficha desenha, e cada modelo pronto é diferente dos outros.
func _sheets() -> void:
	var who := {"nome": "Corvos do Sul", "sigla": "CDS", "cidade": "Curitiba", "c1": Color("#13354B"), "c2": Color("#E7B448")}
	for p: Array in LogoDesign.presets():
		_rasterize("modelo " + String(p[0]), LogoArt.svg(p[2], who))
		_check(LogoDesign.clean(p[2]) == p[2] or LogoDesign.full(LogoDesign.clean(p[2])) == LogoDesign.full(p[2]), "Modelo com valor fora da ficha: " + String(p[0]))
		for k: String in p[2]:
			_check(DesignSpec.same(LogoDesign.full(p[2])[k], p[2][k]) or p[2][k] is Array, "Modelo %s: %s não existe" % [p[0], k])
	for f: Dictionary in LogoDesign.fields():
		if f.tipo != "lista" or f.k in ["figura_fundo", "segunda", "letra2", "cores", "estilo"]:
			continue
		for op: Array in f.ops:
			var image := Image.new()
			_check(image.load_svg_from_string(LogoArt.svg({f.k: op[0], "segunda": "cidade"}, who), 0.25) == OK and image.get_used_rect().get_area() > 300, "%s = %s não desenha" % [f.k, op[0]])
	var wild := LogoDesign.clean({"montagem": "x", "moldura": 7, "tam_simbolo": 99.0, "nome": "a\nb", "camadas": [{"tipo": "texto", "txt": "1987", "x": 400}, {"tipo": "nada"}, 3]})
	_check(wild.montagem == "faixa" and not wild.has("moldura") and is_equal_approx(wild.tam_simbolo, 1.9) and not wild.has("nome") and wild.camadas.size() == 1, "Ficha de fora é limpa")


func _run() -> void:
	var a := Color("#13354B")
	var b := Color("#E7B448")
	for icon: String in GymLogo.ICONS:
		_rasterize(icon, GymLogo.svg(icon, "avulso", a, b))
	for kind: String in ["academia", "organizacao"]:
		var team := Team.new()
		team.kind = kind
		team.name = "Corvos do Sul"
		team.short = "CDS"
		team.color1 = a
		team.color2 = b
		var styles := GymLogo.styles_for(team)
		for i in styles.size():
			team.logo_style = i
			var frame := GymLogo.style_of(team)
			_check(frame == styles[i], "Índice de moldura incorreto em " + frame)
			if GymLogo.is_league(frame):
				_rasterize(frame, OrgEmblems.mark_svg("CDSL", GymLogo.league_frame(frame), a, b))
			else:
				_rasterize(frame, GymLogo.svg(GymLogo.icon_of(team),frame,a,b))
		var editor = load("res://scripts/ui/components/logo_studio.gd").new()
		root.add_child(editor)
		editor.configure(team)
		_check(editor.tab == "idea" and team.logo_art.is_empty(), "Abrir não muda o logo em " + kind)
		editor.tab = "symbol" if kind == "academia" else "frame"
		if kind == "academia":
			editor._select(GymLogo.ICONS.size() - 1)
			_check(GymLogo.icon_of(team) == GymLogo.ICONS.back(), "Seleção do símbolo")
		editor._roll()
		editor._restore()
		_check(team.logo_style == styles.size()-1 and team.color1 == a and team.color2 == b, "Desfazer em " + kind)
		editor._paint(Color.RED)
		_check(team.color1 == Color.RED and team.color2 == b, "Pintura independente")
		var copy := Team.from_dict(JSON.parse_string(JSON.stringify(team.to_dict())))
		_check(copy.logo_icon == team.logo_icon and GymLogo.style_of(copy) == styles.back(), "Persistência em " + kind)
		_ideas(editor, team, kind)
		editor.free()
	_sheets()
	var creation = load("res://scripts/ui/screens/new_career_screen.gd").new()
	creation._name = "Corvos do Sul"
	creation._short = "CDS"
	creation._city = "Curitiba"
	creation._style = 11
	creation._icon = 24
	creation._art = {"montagem": "selo", "simbolo": "corvo"}
	creation._change_role("presidente")
	creation._name = "Liga Continental do Sul"
	creation._short = "LCS"
	creation._arena = "Arena Central"
	creation._arena_kind = "typed"
	creation._style = 9
	creation._art = {"montagem": "sigla"}
	creation._change_role("empresario")
	var gym: Team = creation._preview_team()
	_check(gym.short == "CDS" and gym.city == "Curitiba" and gym.logo_icon == 24 and gym.logo_style == 11 and gym.logo_art.simbolo == "corvo", "Rascunho da academia")
	creation._change_role("presidente")
	var league: Team = creation._preview_team()
	_check(league.short == "LCS" and creation._arena == "Arena Central" and league.logo_style == 9 and league.logo_art.montagem == "sigla", "Rascunho da organização")
	creation.free()
	print("Logos · %d desenhos rasterizados, %d falhas" % [hashes.size(),errors])
	quit(1 if errors else 0)
