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
		editor.free()
	var creation = load("res://scripts/ui/screens/new_career_screen.gd").new()
	creation._name = "Corvos do Sul"
	creation._short = "CDS"
	creation._city = "Curitiba"
	creation._style = 11
	creation._icon = 24
	creation._change_role("presidente")
	creation._name = "Liga Continental do Sul"
	creation._short = "LCS"
	creation._arena = "Arena Central"
	creation._arena_kind = "typed"
	creation._style = 9
	creation._change_role("empresario")
	var gym: Team = creation._preview_team()
	_check(gym.short == "CDS" and gym.city == "Curitiba" and gym.logo_icon == 24 and gym.logo_style == 11, "Rascunho da academia")
	creation._change_role("presidente")
	var league: Team = creation._preview_team()
	_check(league.short == "LCS" and creation._arena == "Arena Central" and league.logo_style == 9, "Rascunho da organização")
	creation.free()
	print("Logos · %d desenhos rasterizados, %d falhas" % [hashes.size(),errors])
	quit(1 if errors else 0)
