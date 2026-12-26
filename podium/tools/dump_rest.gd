extends Node
## Escreve as posições de repouso do corpo padrão (usadas por tools/content/gerar_clipes.py).
func _ready() -> void:
	AthleteBody.warm_up()
	var r := AthleteBody.build({"sexo": "m", "altura": 1.8})
	var a: Array = []
	for p: Vector3 in r["bones"]:
		a.append([p.x, p.y, p.z])
	var f := FileAccess.open("res://tools/content/repouso.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"ossos": a, "quadril": r["L"]["hip"]}))
	get_tree().quit()
