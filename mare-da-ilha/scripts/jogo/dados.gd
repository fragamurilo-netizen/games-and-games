extends Node
## Conteúdo do jogo (data/*.json).

var picos: Array = []
var surfistas: Array = []


func _ready() -> void:
	for f in DirAccess.get_files_at("res://data/picos"):
		if f.ends_with(".json"):
			picos.append(ler("res://data/picos/" + f))
	picos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("ordem", 99)) < int(b.get("ordem", 99)))
	var s := ler("res://data/surfistas.json")
	surfistas = s.get("surfistas", [])


static func ler(c: String) -> Dictionary:
	if not FileAccess.file_exists(c):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(c))
	if not d is Dictionary:
		push_error("json " + c)
		return {}
	return d


func pico(id: String) -> Dictionary:
	for p: Dictionary in picos:
		if p["id"] == id:
			return p
	return {}


func surfista(id: String) -> Dictionary:
	for p: Dictionary in surfistas:
		if p["id"] == id:
			return p
	return surfistas[0] if not surfistas.is_empty() else {}
