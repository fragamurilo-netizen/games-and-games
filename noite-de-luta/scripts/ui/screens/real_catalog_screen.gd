extends BaseScreen
const Catalog := preload("res://scripts/systems/real_catalog.gd")
var query := ""
var section := "athletes"
var results: VBoxContainer

func setup(p: Dictionary) -> void:
	super.setup(p)
	section = String(p.get("section", "athletes"))
	query = String(p.get("query", ""))

func refresh() -> void:
	var c := reset()
	screen_title = "Arquivo do MMA"
	screen_subtitle = "Fontes e história • recorte " + String(Catalog.doc().checked_at)
	UIManager.refresh_chrome()
	var key := String(params.get("athlete", ""))
	var team := String(params.get("team", ""))
	if key != "":
		_profile(c, key)
		return
	if team != "":
		_team(c, team)
		return
	c.add_child(UIKit.label("A carreira no jogo é uma simulação. Este arquivo separa fatos documentados de registros legados ainda não revisados.", "Small", true))
	c.add_child(UIKit.segment([["athletes", "Atletas e arquivo"], ["teams", "Academias e equipes"]], section, func(s: String):
		section = s
		refresh()))
	var search := LineEdit.new()
	search.placeholder_text = "Buscar nome, equipe ou status"
	search.text = query
	search.clear_button_enabled = true
	search.custom_minimum_size.y = 52
	search.text_changed.connect(_search)
	c.add_child(search)
	results = UIKit.vbox(8)
	c.add_child(results)
	_search(query)

func _search(q: String) -> void:
	query = q
	UIKit.clear(results)
	var count := 0
	for key: String in Catalog.doc()[section]:
		var row: Dictionary = Catalog.doc()[section][key]
		var tags := String(row.name) + " " + " ".join(row.get("aliases", []))
		var found := Catalog.matches(row, q) if section == "athletes" else (q == "" or Catalog.UFCFold(tags).contains(Catalog.UFCFold(q)))
		if not found:
			continue
		count += 1
		# Lista limitada, busca sempre percorre o catálogo inteiro e mostra cobertura real.
		if count <= 40:
			var desc := Catalog.label(row) if section == "athletes" else (_kind_label(String(row.kind)) + " • " + String(row.city))
			if not bool(row.get("verified", false)):
				desc = "Legado • revisão pendente"
			results.add_child(UIKit.menu_row("book", String(row.name), desc, _open.bind(section, key)))
	results.add_child(UIKit.label("%d registros encontrados%s" % [count, " • refine a busca para ver além dos primeiros 40" if count > 40 else ""], "Small", true))

func _open(kind: String, key: String) -> void:
	UIManager.push("real_catalog", {"athlete" if kind == "athletes" else "team": key})

func _sources(c: VBoxContainer, keys: Array) -> void:
	for key: String in keys:
		var s: Dictionary = Catalog.doc().sources.get(key, {})
		if not s.is_empty():
			c.add_child(UIKit.button("Fonte: " + String(s.publisher), "GhostButton", func(): OS.shell_open(String(s.url))))

func _profile(c: VBoxContainer, key: String) -> void:
	var a := Catalog.athlete(key)
	if a.is_empty():
		c.add_child(UIKit.label("Registro não encontrado", "H3"))
		return
	c.add_child(UIKit.label(String(a.name), "H2", true))
	c.add_child(UIKit.label(Catalog.label(a), "H3", true))
	c.add_child(UIKit.label("Recorte factual, não o status da sua carreira. Conferido: " + String(a.get("checked_at", "pendente")), "Small", true))
	for line: String in a.get("bio", []):
		c.add_child(UIKit.label(line, "Body", true))
	if not bool(a.get("verified", false)):
		c.add_child(UIKit.label("O arquivo histórico do jogo contém este atleta, mas aposentadoria, vida profissional e vínculos ainda precisam de fontes primárias. Não tratamos dados gerados como biografia real.", "Body", true))
	for e: Dictionary in a.get("events", []) + a.get("career_milestones", []):
		c.add_child(UIKit.label(String(e.date) + " • " + String(e.text), "Body", true))
	for post: Dictionary in a.get("post_career", []):
		c.add_child(UIKit.label(String(post.date) + " • " + String(post.text), "Body", true))
	if (a.get("post_career", []) as Array).is_empty() and a.get("status", "") == "aposentado_mma":
		c.add_child(UIKit.label("Atividade pós-carreira: não documentada neste recorte.", "Small", true))
	for link: Dictionary in a.get("affiliations", []):
		var desc := "%s • %s • observado %s" % [_kind_label(String(link.kind)), _status_label(String(link.status)), String(link.observed_at)]
		c.add_child(UIKit.menu_row("team", Catalog.team_name(String(link.team)), desc, _open.bind("teams", String(link.team))))
	if (a.get("affiliations", []) as Array).is_empty():
		c.add_child(UIKit.label("Equipe atual/histórica: ainda não verificada neste recorte.", "Small", true))
	_sources(c, a.get("sources", []))
	var w := world()
	if w != null:
		for f: Fighter in w.fighters.values():
			if Catalog.key_of(w, f) == key:
				c.add_child(UIKit.button("Abrir ficha na carreira", "PrimaryButton", func(): UIManager.push("fighter", {"id": f.id})))
				break

func _team(c: VBoxContainer, key: String) -> void:
	var t: Dictionary = Catalog.doc().teams.get(key, {})
	if t.is_empty():
		return
	c.add_child(UIKit.label(String(t.name), "H2", true))
	c.add_child(UIKit.label(_kind_label(String(t.kind)) + " • " + String(t.city), "H3", true))
	c.add_child(UIKit.label(String(t.bio), "Body", true))
	c.add_child(UIKit.label("Datas de entrada/saída exatas não informadas ficam desconhecidas. Camp, equipe, academia e filial são vínculos diferentes.", "Small", true))
	for athlete_key: String in Catalog.doc().athletes:
		var a: Dictionary = Catalog.athlete(athlete_key)
		for link: Dictionary in a.get("affiliations", []):
			if link.team == key:
				c.add_child(UIKit.menu_row("user", String(a.name), _kind_label(String(link.kind)) + " • " + _status_label(String(link.status)) + " • " + String(link.observed_at), _open.bind("athletes", athlete_key)))
	_sources(c, t.get("sources", []))

# Rótulos de apresentação não alteram enums, contratos ou dados salvos.
static func _kind_label(kind: String) -> String:
	return String({"academia_base": "Academia", "academia": "Academia", "equipe": "Equipe", "camp": "Camp de treino", "filial": "Filial", "nao_revisado": "Revisão pendente"}.get(kind, kind.replace("_", " ").capitalize()))

static func _status_label(status: String) -> String:
	return String({"atual_no_recorte": "Vínculo documentado", "atual_no_perfil": "Informado no perfil", "historico": "Vínculo histórico", "observado": "Vínculo observado", "tecnico_documentado": "Treinador", "fundador_documentado": "Fundador"}.get(status, status.replace("_", " ").capitalize()))
