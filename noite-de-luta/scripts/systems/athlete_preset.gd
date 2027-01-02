extends RefCounted
## Um modelo guarda só regulagens do editor. Não transporta a chave do atleta,
## fotos, histórico, contratos, lesões ou a semente que o motor usa na carreira.
## `oficina` é opcional: os golpes, a guarda e a entrada que o jogador escreveu para ele.
const Edit := preload("res://scripts/systems/career_edit.gd")
const FORMAT := "CagePulse/atleta/1"
const DIRECTORY := "user://modelos_atletas"
const MAX_BYTES := 96 * 1024
const GROUPS := {
	"visual": [],
	"medidas": ["height_cm", "reach_cm", "natural_kg"],
	"estilo": ["base", "base2", "stance", "trait_a", "trait_b"],
	"atributos": Fighter.ATTRS,
	"perfil": ["first", "last", "nickname", "nation", "city", "age"],
	"oficina": [],
}


## Quem aparece em foto ou em montagem leva o rosto que se vê na tela, e não só os traços do desenho.
static func _seen(w: GameWorld, f: Fighter) -> Fighter:
	if FaceDesign.touched(f):
		return f
	var face := FaceDesign.full(FaceDesign.taken_from(f, w))
	if face.tipo == "desenho":
		return f
	var out := Workshop.double_of(f)
	FaceDesign.put_on(out, face)
	return out


static func capture(w: GameWorld, f: Fighter) -> Dictionary:
	var data := Edit.athlete_values(w, f)
	var fields := {}
	for group: Array in GROUPS.values():
		for key: String in group:
			if data.has(key):
				# Fichas de arquivo podem vir sem cidade ou com idade fora do editor.
				var value: Variant = Edit._parse(key, data[key], null)
				if value != null:
					fields[key] = value
	var visual := {}
	var shown := _seen(w, f)
	RosterLook.write(visual, shown)
	var look: Dictionary = visual.visual
	# As medidas finas também dependem da preparação da ficha de origem.
	var dna := VisualIdentity.resolve(shown.face_seed, shown.look)
	for axis: String in VisualIdentity.DETAILS:
		look["an_" + axis] = dna[axis]
	look.erase("sh_saved")
	var p := {"formato": FORMAT, "nome": f.display_name().left(84), "sexo": f.sex,
		"visual": RosterLook._controls(look), "ficha": fields}
	var card := Workshop.clean_parts(Workshop.card_of(f))
	if not card.is_empty():
		p["oficina"] = card
	return p


static func decode(text: String) -> Dictionary:
	if text.is_empty() or text.length() > MAX_BYTES or text.to_utf8_buffer().size() > MAX_BYTES:
		return {}
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var p: Dictionary = json.data
	if p.size() != (6 if p.has("oficina") else 5) or not p.has_all(["formato", "nome", "sexo", "visual", "ficha"]):
		return {}
	if not p.formato is String or not p.sexo is String or not p.nome is String:
		return {}
	if p.formato != FORMAT or p.sexo not in ["m", "f"]:
		return {}
	if p.nome.strip_edges().is_empty() or p.nome.length() > 84 or not Edit._text_ok(p.nome):
		return {}
	if not p.visual is Dictionary or not p.ficha is Dictionary or p.visual.has("sh_saved"):
		return {}
	var look := RosterLook._controls(p.visual)
	if not look.has_all(["semente", "base_visual"]):
		return {}
	# O importador de elenco corrige valores por aproximação. Aqui uma chave
	# descartada ou um valor fora da faixa invalida o arquivo inteiro.
	if JSON.stringify(JSON.parse_string(JSON.stringify(look))) != JSON.stringify(p.visual):
		return {}
	var fields := {}
	for group: Array in GROUPS.values():
		for key: String in group:
			if not p.ficha.has(key):
				continue
			var v: Variant = p.ficha[key]
			if not v is String and typeof(v) not in [TYPE_INT, TYPE_FLOAT]:
				return {}
			var parsed: Variant = Edit._parse(key, v, null)
			if parsed == null:
				return {}
			fields[key] = parsed
	if fields.size() != p.ficha.size() or not fields.has_all(Fighter.ATTRS + ["base", "base2", "stance"]):
		return {}
	if fields.base == fields.base2 or fields.has("trait_a") != fields.has("trait_b"):
		return {}
	if fields.has("trait_a") and (fields.trait_a == fields.trait_b or Persona._clashes(fields.trait_a, [fields.trait_b])):
		return {}
	if p.has("oficina"):
		# Um golpe ou uma guarda que esta versão não conhece fica de fora; o resto do modelo vale.
		p.oficina = Workshop.clean_parts(p.oficina)
		for kind: String in p.oficina.keys():
			if not kind in Workshop.CARD:
				p.oficina.erase(kind)
		if p.oficina.is_empty():
			p.erase("oficina")
	p.visual = look
	p.ficha = fields
	return p


## Valida a cópia como uma edição comum, inclusive depois da pesagem.
## Se um campo falha, nem a aparência nem o restante do rascunho mudam.
static func prepare(w: GameWorld, edit: Dictionary, actor: Fighter, p: Dictionary, groups: Array) -> Dictionary:
	var copy := edit.duplicate(true)
	for group: String in groups:
		for key: String in GROUPS[group]:
			if p.ficha.has(key) and copy.draft.has(key):
				copy.draft[key] = p.ficha[key]
	var check := Edit.preview(w, copy)
	if check.error != "":
		return {"error": check.error}
	var result := {"error": "", "draft": copy.draft}
	if "oficina" in groups and p.has("oficina"):
		result.oficina = (p.oficina as Dictionary).duplicate(true)
	if "visual" in groups:
		if p.sexo != actor.sex:
			return {"error": I18n.t("O visual usa outro tipo de corpo. Desmarque a aparência para usar os outros ajustes.")}
		var f := Fighter.from_dict(actor.to_dict().duplicate(true))
		var before := actor.look0.duplicate(true)
		if before.is_empty():
			before = actor.look.duplicate(true)
			before.o = 1
			before.measurements = [actor.height_cm, actor.reach_cm, actor.natural_kg]
		RosterLook.apply({"visual": p.visual}, f)
		if actor.look.has("sh_saved"):
			f.look.sh_saved = actor.look.sh_saved.duplicate(true)
		if RealPhotos.eligible(actor, w):
			before.portrait_keys = p.visual.keys()
		f.height_cm = int(copy.draft.height_cm)
		f.natural_kg = float(copy.draft.natural_kg)
		VisualIdentity.sync(f)
		result.visual = {"look": f.look, "look0": before}
	return result


static func load_file(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var bytes := file.get_buffer(MAX_BYTES + 1)
	return {} if bytes.size() > MAX_BYTES else decode(bytes.get_string_from_utf8())


static func write(path: String, p: Dictionary) -> bool:
	var text := JSON.stringify(p)
	if decode(text).is_empty():
		return false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var ok := file.store_string(text)
	file.flush()
	return ok and file.get_error() == OK


## Um arquivo por modelo. O nome exibido nunca é usado como caminho.
static func save_local(p: Dictionary) -> bool:
	if DirAccess.make_dir_recursive_absolute(DIRECTORY) != OK:
		return false
	var id := int(Time.get_unix_time_from_system() * 1000.0)
	while FileAccess.file_exists(DIRECTORY.path_join(str(id) + ".json")):
		id += 1
	return write(DIRECTORY.path_join(str(id) + ".json"), p)


static func files() -> Array:
	if not DirAccess.dir_exists_absolute(DIRECTORY):
		return []
	var list := Array(DirAccess.get_files_at(DIRECTORY)).filter(func(name: String):
		return name.get_extension() == "json" and name.get_basename().is_valid_int())
	list.reverse()
	return list
