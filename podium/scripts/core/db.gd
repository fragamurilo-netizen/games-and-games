extends Node
## Dados do jogo (data/*.json) carregados uma vez.

var countries: Array = []
var names := {}
var sports: Array = []

func _enter_tree() -> void:

	names = read("nomes")
	countries = read("paises").get("paises", [])
	sports = read("esportes").get("esportes", [])

static func read(n: String) -> Dictionary:
	var path := "res://data/%s.json" % n
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}
