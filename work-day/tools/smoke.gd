extends Node
func _ready() -> void:
	var n := HumanBuilder.instantiate({"altura": 1.7, "sexo": "f", "idade": 30, "blusa": "blusa_social", "calca": "calca_social"})
	print("ok corpo ", n.get_child_count(), " erros DB ", DB.errors)
	get_tree().quit(0)
