extends Node
## O uniforme do rival não repete a cor da nossa camisa. Vale para camisa, segunda cor (manga, lateral) e calção, em
## todos os confrontos entre seleções. bash tools/run.sh uniformes_test
const MINIMO := 0.30          # distância em RGB; amarelo do Brasil e amarelo da Espanha ficam a 0,13


func _ready() -> void:
	var falhas := 0
	var n := 0
	var cods := DB.countries.map(func(c: Dictionary) -> String: return c["cod"])
	for nosso: String in cods:
		var camisa: Color = Person.col(nosso, 0)
		for rival: String in cods:
			if rival == nosso:
				continue
			var cores := Kits.cores({"pais": rival, "spec": {"evita": camisa.to_html(false)}}, _troca(nosso, rival))
			n += 1
			for i in 2:
				if _dist(cores[i], camisa) < MINIMO:
					falhas += 1
					if falhas <= 8:
						print("FALHOU %s x %s: cor %d %s perto de %s" % [nosso, rival, i, cores[i].to_html(false), camisa.to_html(false)])
	print("uniformes: %d confrontos · %d falhas" % [n, falhas])
	get_tree().quit(1 if falhas > 0 else 0)


func _dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func _troca(nosso: String, rival: String) -> bool:
	return _dist(Person.col(rival, 1), Person.col(nosso, 0)) > _dist(Person.col(rival, 0), Person.col(nosso, 0))
