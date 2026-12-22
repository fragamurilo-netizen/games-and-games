extends Node
## Dados que o gerador de corpos lê (roupas, anatomia, paletas).
var clothes := {}
var anatomy := {}
var looks := {}


func _enter_tree() -> void:
	clothes = _l("clothes")
	anatomy = _l("anatomy")


func _l(n: String) -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % n))
	return d if d is Dictionary else {}
