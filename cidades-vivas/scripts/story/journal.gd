extends RefCounted
## Estado serializável da campanha, sem depender da cena. As falas não registram
## uma escolha antes de ela ser confirmada. O save geral do mundo não é alterado.

const DATA := "res://data/story/mare_alta.json"
const SAVE := "user://save/mare_alta.json"
const SCHEMA := 1

var spec: Dictionary = {}
var current := ""
var flags: Dictionary = {}
var evidence: Dictionary = {}
var seen: Array = []
var completed: Array = []


static func read(path: String) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
	return d if d is Dictionary else {}


static func has_checkpoint() -> bool:
	var d := read(SAVE)
	return int(d.get("versao", 0)) == SCHEMA and d.has("etapa")


func setup() -> void:
	spec = read(DATA)
	current = str(spec.get("inicio", ""))
	seen = ["protagonista"]
	flags = {}
	evidence = {}
	completed = []


func step() -> Dictionary:
	return spec.get("etapas", {}).get(current, {})


func checkpoint(path := SAVE) -> Error:
	var dir := ProjectSettings.globalize_path(path.get_base_dir())
	var err := DirAccess.make_dir_recursive_absolute(dir)
	if err != OK:
		return err
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify({
		"versao": SCHEMA, "etapa": current, "decisoes": flags, "evidencias": evidence,
		"elenco": seen, "concluidas": completed,
	}, "", true, true))
	f.flush()
	err = f.get_error()
	f.close()
	if err != OK:
		return err
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))


func restore(path := SAVE) -> bool:
	var d := read(path)
	var s: Variant = d.get("etapa")
	var steps: Dictionary = spec.get("etapas", {})
	if int(d.get("versao", 0)) != SCHEMA or not s is String or (s != "" and not steps.has(s)):
		return false
	if not (d.get("decisoes") is Dictionary and d.get("evidencias") is Dictionary and d.get("elenco") is Array and d.get("concluidas") is Array):
		return false
	current = s
	flags = d["decisoes"]
	evidence = d["evidencias"]
	seen.assign(d["elenco"].filter(func(id: Variant) -> bool: return id is String and DB.characters.has(id)))
	completed.assign(d["concluidas"].filter(func(id: Variant) -> bool: return id is String))
	# Um capítulo novo pode declarar onde retomar um save feito quando o
	# roteiro parava neste ponto, sem recomeçar a campanha.
	if current.is_empty() and not completed.is_empty():
		var hook: String = spec.get("continuacoes", {}).get(completed.back(), "")
		if steps.has(hook):
			current = hook
	return true


func options(beat: Dictionary) -> Array:
	var allowed: Array = []
	for choice: Dictionary in beat.get("escolhas", []):
		var key: String = choice.get("exigir", "")
		if key.is_empty() or flags.get(key, false) == true:
			allowed.append(choice)
	return allowed


## Fecha a etapa somente se o chamador confirma uma opção disponível da etapa
## atual. Evita uma seleção atrasada (ou clique duplo) executar a etapa seguinte.
func confirm(expected: String, option := -1) -> bool:
	var beat := step()
	if beat.is_empty() or current != expected:
		return false
	var available := options(beat)
	if (not available.is_empty() and (option < 0 or option >= available.size())) or (available.is_empty() and option != -1):
		return false
	var chosen: Dictionary = available[option] if option >= 0 else {}
	var next: String = chosen.get("proxima", beat.get("proxima", ""))
	if next != "" and not spec["etapas"].has(next):
		return false
	flags.merge(beat.get("definir", {}), true)
	flags.merge(chosen.get("definir", {}), true)
	evidence.merge(beat.get("evidencias", {}), true)
	evidence.merge(chosen.get("evidencias", {}), true)
	for id: String in beat.get("elenco", []) + beat.get("descobrir", []):
		if DB.characters.has(id) and id not in seen:
			seen.append(id)
	var mission: String = beat["missao"]
	if spec["etapas"].get(next, {}).get("missao", "") != mission and mission not in completed:
		completed.append(mission)
	current = next
	return true
