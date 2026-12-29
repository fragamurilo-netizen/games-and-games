extends Node
## Cada onda visível precisa da sua própria linha na textura: confere ao longo de dez minutos de mar.
func _ready() -> void:
	var m := Mar.new(); add_child(m); m.montar(Dados.pico("pipeline"), {})
	var ruim := 0; var antes := ""
	for i in 2400:
		m.avancar(0.25)
		var u := {}
		for k in mini(m.ondas.size(), Mar.MAXO): u[m.ondas[k].linha] = true
		if u.size() < mini(m.ondas.size(), Mar.MAXO):
			ruim += 1
			if ruim < 3: print("t ", m.t, " linhas ", m.ondas.map(func(o): return [o.id, o.linha]), " livres ", m._livre, " antes ", antes)
		antes = str(m.ondas.map(func(o): return [o.id, o.linha])) + str(m._livre)
	print("resultado linhas repetidas em ", ruim, " de 2400 passos")
	get_tree().quit()
