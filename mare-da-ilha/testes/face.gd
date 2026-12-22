extends Node
## Tabela: inclinação máxima da face e velocidade da água por fase (para calibrar a entrada na onda).
func _ready() -> void:
	Perfis.carregar()
	for cam: float in [0.5, 1.5, 2.5]:
		for p: float in [-1.0, -0.8, -0.6, -0.5, -0.4, -0.3, -0.2, -0.1, 0.0]:
			var mx := 0.0; var cm := 0; var u := 0.0; var h := 0.0
			for c in range(80, 215):
				var a := Perfis.ponto(cam, p, c - 1.0); var b := Perfis.ponto(cam, p, c + 1.0)
				var s := atan2(a.y - b.y, b.x - a.x)
				if s > mx: mx = s; cm = c; u = Perfis.ponto(cam, p, c).z; h = Perfis.ponto(cam, p, c).y
			var top := Perfis.ponto(cam, p, 88.0)
			print("cam %.1f p %.1f incl %.0f graus col %d u %.2f y %.2f | col88 x %.2f y %.2f u %.2f" % [cam, p, rad_to_deg(mx), cm, u, h, top.x, top.y, top.z])
	get_tree().quit()
