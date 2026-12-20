extends RefCounted
## O mesmo toque serve para o cartel da carreira, o livro de recordes e o editor.
const Archive := preload("res://scripts/systems/fight_archive.gd")
const Directory := preload("res://scripts/systems/ufc_directory.gd")


static func lookup_world() -> GameWorld:
	return GameManager.world if GameManager.world != null else WorldEditorBase.world()


static func show(row: Dictionary) -> void:
	var w := lookup_world()
	var f := Archive.fighter(w, row.key)
	if f != null and GameManager.world != null:
		UIManager.push("fighter", {"id": f.id})
		return
	if f != null:
		var index := preload("res://scripts/systems/world_editor_index.gd")
		var ref := index.row_for(w,f)
		if ref != "":
			UIManager.push("world_editor", {"person":ref})
			return
	UIManager.push("real_catalog", {"archive":row})


static func named(name: String, context: String) -> void:
	var w := lookup_world()
	show(Archive.by_name(name, context, w != null and not RealWorld.is_real(w), w))


static func from_history(w: GameWorld, f: Fighter, h: Dictionary) -> void:
	show(Archive.from_history(w, f, h))


static func from_row(owner_key: String, owner: String, b: Array) -> void:
	show(Archive.opponent(owner_key, owner, b, lookup_world()))


static func from_scout(uid: String, owner: String, result: Array) -> void:
	var id := Archive.key_for_stats(uid) if uid != "" else String(Archive.by_name(owner, result[0], false, GameManager.world).key)
	from_row(id, owner, Archive.scout_bout(result))


static func fight_row(key: String, owner: String, b: Array) -> Control:
	var h := UIKit.hbox(10)
	h.custom_minimum_size.y = 68
	h.add_child(AthleteKit.result_square(b[1]))
	var body := UIKit.vbox(1)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name := RealBouts.opponent_name(String(b[2]))
	var title := UIKit.label(name, "Section")
	UIKit.fit_font(title, 18)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_child(title)
	var event := UIKit.label(b[7], "Small")
	event.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_child(event)
	var detail := String(b[4]) if b[4] != "" else String(b[3])
	if int(b[5]) > 0:
		detail += " · R%d %s" % [int(b[5]), b[6]]
	body.add_child(UIKit.label(Directory.stamp(b[0]) + " · " + detail, "Meta", true))
	h.add_child(body)
	var link := UIKit.tap_row(h, from_row.bind(key, owner, b))
	link.find_child("Tap", true, false).accessibility_name = "%s · %s · %s" % [name, b[7], detail]
	return link


## Entradas antigas de menu e links de equipe chegam por chaves diferentes.
## O histórico e o identificador da carreira apontam para a mesma ficha.
static func catalog_fighter(w: GameWorld, key: String) -> Fighter:
	if not RealWorld.is_real(w):
		return null
	var catalog := preload("res://scripts/systems/real_catalog.gd")
	var entry := catalog.athlete(key)
	for history: String in entry.get("match_ids", {}).get("history", []):
		var f := History.fighter_of(w, history)
		if f != null and catalog.key_of(w, f) == key:
			return f
	for stats: String in entry.get("match_ids", {}).get("ufcstats", []):
		var f := Archive.fighter(w, Archive.key_for_stats(stats))
		if f != null and catalog.key_of(w, f) == key:
			return f
	return null


static func published_fighter(w: GameWorld, row: Dictionary) -> Fighter:
	if not RealWorld.is_real(w):
		return null
	var facts: Dictionary = row.get("facts", {})
	var entry: Dictionary = row.get("entry", {})
	var uid := String(facts.get("ufcstats", entry.get("ufcstats", "")))
	if uid != "":
		return Archive.fighter(w, Archive.key_for_stats(uid))
	var league := String(facts.get("liga", "UFC")).to_lower()
	var key := ("ufc:" if league == "ufc" else league + ":fonte:") + String(row.get("key", ""))
	var index := preload("res://scripts/systems/world_editor_index.gd")
	var candidate: Dictionary = index.all().get(key, {})
	if candidate.is_empty():
		return null
	var f := index.career_fighter(w, candidate)
	if f == null:
		return null
	var birth := int(String(facts.get("nascimento", "")).left(4))
	if birth > 0 and birth != f.birth_year:
		return null
	if league != "ufc" and f.vida.get("liga_real", "") != league and RealOrgs.roster_code(w, f) != league:
		return null
	return f


## Substituir só depois que a tela de origem entrou na pilha. Um Voltar
## imediato cancela o redirecionamento, sem abrir fichas por cima do menu.
static func redirect(page: BaseScreen, f: Fighter) -> bool:
	if f == null:
		return false
	var id := f.id
	page.get_tree().process_frame.connect(func():
		if not is_instance_valid(page) or UIManager.current() != page:
			return
		var w := lookup_world()
		if w == null or w.fighter(id) != f:
			return
		if GameManager.world == w:
			UIManager.replace("fighter", {"id":id})
		else:
			var index := preload("res://scripts/systems/world_editor_index.gd")
			var code := index.row_for(w,f)
			UIManager.replace("world_editor", {"person":code} if code != "" else {"query":f.display_name()}), CONNECT_ONE_SHOT)
	return true


static func milestones(parent: Control, info: Dictionary) -> void:
	if not info.get("verified", false):
		return
	var rows: Array = info.get("events", []) + info.get("career_milestones", []) + info.get("post_career", [])
	if rows.is_empty():
		return
	rows.sort_custom(func(a: Dictionary, b: Dictionary): return String(a.date) > String(b.date))
	parent.add_child(UIKit.section_header(I18n.t("Marcos da carreira")))
	var seen := {}
	for item: Dictionary in rows:
		var text := String(item.get("text", ""))
		if text == "" or seen.has(text) or editorial_note(text):
			continue
		seen[text] = true
		parent.add_child(UIKit.label(Directory.stamp(String(item.date)) + " · " + text, "Body", true))

## Datas, eventos e passagens permanecem na trajetória. As notas editoriais
## sobre como uma referência foi conferida ficam somente no insumo.
static func editorial_note(text: String) -> bool:
	var lower := text.to_lower()
	for term: String in ["fonte", "documentad", "ufcstats", "sherdog", "tapology", "no recorte", "perfil oficial", "não confirma", "não comprova", "não informado"]:
		if lower.contains(term):
			return true
	return false
