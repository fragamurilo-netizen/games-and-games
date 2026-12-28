extends Node
## Confere a física do nado: o mesmo corpo em todas as distâncias, parciais do medley e o tempo de cada prova.
func _ready() -> void:
	for st: String in ["livre", "costas", "peito", "borboleta"]:
		for n: int in ([1, 2, 4, 8, 16, 30] if st == "livre" else [1, 2, 4]):
			var a: Array = []
			for i in n:
				a.append(st)
			var f := NadoFis.new(a)
			var tt := f._simula([NadoFis.corpo_ref(1.0)], true)
			print("%s %d: %.2f  potência média %.2f  15 m %.2f" % [st, n * 50, tt, f.a_ref, _quando(f, 15.0)])
	for nn: Array in [["borboleta", "costas", "peito", "livre"], ["borboleta", "borboleta", "costas", "costas", "peito", "peito", "livre", "livre"]]:
		var f := NadoFis.new(nn)
		var tt := f._simula([NadoFis.corpo_ref(1.0)], true)
		var sp := ""
		for k in nn.size():
			sp += "%.1f " % (_quando(f, (k + 1) * 50.0) - (_quando(f, k * 50.0) if k > 0 else 0.0))
		print("medley %d: %.2f  %s" % [nn.size() * 50, tt, sp])
	get_tree().quit()

func _quando(f: NadoFis, d: float) -> float:
	for i in f.curva.size():
		if f.curva[i] >= d - 0.001:
			return 0.71 + i * 0.25
	return f.curva_t
