class_name Mobilia
extends RefCounted
## Tudo o que enche um set visto em isométrico: móveis, mato, carros de cena e o equipamento de filmagem de cada época.
## Medidas em metros de verdade; quem monta a cena decide a ampliação.

const PLANTA := {"sofa": [2.1, 0.9, 0.9], "poltrona": [0.95, 0.9, 1.0], "mesinha": [1.1, 0.6, 0.45], "mesa": [1.6, 0.85, 1.1], "mesa_redonda": [1.0, 1.0, 1.0], "cadeira": [0.46, 0.46, 0.95], "cama": [1.7, 2.1, 1.1], "estante": [1.5, 0.36, 2.1], "balcao": [3.2, 0.6, 1.6], "banqueta": [0.4, 0.4, 0.75],
	"abajur": [0.4, 0.4, 1.6], "planta": [0.5, 0.5, 1.5], "fogao": [0.75, 0.62, 1.2], "geladeira": [0.75, 0.7, 1.8], "pia": [1.5, 0.6, 1.0], "maca": [0.9, 2.0, 1.8], "bancada": [2.4, 0.7, 1.5], "console": [2.2, 0.8, 1.4], "altar": [1.9, 0.8, 1.9], "banco_igreja": [2.4, 0.55, 0.95], "tribuna": [2.8, 1.0, 1.7],
	"caixote": [0.95, 0.95, 0.95], "caixotes": [1.9, 1.0, 1.9], "barril": [0.64, 0.64, 0.95], "barraca": [2.2, 1.3, 2.4], "arara": [1.6, 0.4, 1.7], "penteadeira": [1.3, 0.5, 1.9], "malas": [0.9, 0.5, 0.9], "coluna": [0.9, 0.9, 3.3], "coluna_partida": [0.9, 0.9, 1.7], "arquivo": [0.55, 0.6, 1.4], "espera": [2.4, 0.6, 0.9],
	"arvore": [1.4, 1.4, 5.4], "palmeira": [0.6, 0.6, 7.2], "pedra": [1.3, 1.0, 0.9], "moita": [1.2, 1.0, 0.9], "poste": [0.3, 0.3, 4.8], "carro": [4.3, 1.8, 1.6], "guarda_sol": [1.8, 1.8, 2.3], "banco": [1.7, 0.5, 1.0], "varal": [3.2, 0.2, 2.0], "caixa_agua": [1.3, 1.3, 2.4], "antena": [0.4, 0.4, 2.8], "tocha": [0.3, 0.3, 2.0],
	"camera": [0.9, 1.3, 1.9], "grua": [1.6, 5.2, 4.4], "refletor": [1.0, 1.0, 3.2], "rebatedor": [1.4, 0.4, 2.1], "cadeira_direcao": [0.62, 0.6, 1.1], "monitores": [1.3, 0.5, 1.7], "mesa_som": [0.9, 0.6, 1.2], "gramofone": [0.6, 0.6, 1.4], "piano": [1.5, 0.65, 1.25], "estojos": [1.5, 0.7, 1.0], "ventilador": [0.9, 0.6, 1.7], "escada": [0.7, 1.0, 2.2], "caminhao": [8.4, 2.5, 3.2], "trailer": [6.2, 2.3, 2.8]}

const MAD := Color("7a5233")
const ACO := Color("8b949c")
const BREU := Color("1d2025")


## De que é feito cada móvel, para a luz calculada.
const FEITO := {"sofa": "feltro", "poltrona": "feltro", "cama": "feltro", "mesinha": "madeira", "mesa": "madeira", "cadeira": "madeira", "estante": "madeira", "balcao": "madeira", "banco_igreja": "madeira", "tribuna": "madeira", "barril": "madeira", "piano": "ceramica", "penteadeira": "madeira",
	"fogao": "ceramica", "geladeira": "ceramica", "pia": "ceramica", "bancada": "ceramica", "console": "metal", "arquivo": "metal", "coluna": "reboco", "coluna_partida": "pedra", "altar": "reboco", "pedra": "terra", "moita": "folha", "planta": "folha", "rebatedor": "metal", "refletor": "metal", "camera": "metal", "grua": "metal", "malas": "feltro", "arara": "feltro", "varal": "feltro", "barraca": "feltro", "espera": "feltro"}


## op: {cor, ano}.
static func desenha(i: Iso, n: String, op := {}) -> void:
	if i.geo and i.mat == "": i.mat = FEITO.get(n, "liso")
	var c: Color = Color(op.get("cor", "7c3a35"))
	var ano: int = op.get("ano", 2027)
	var q: Array = PLANTA[n]
	if n not in ["poste", "arvore", "palmeira", "carro", "caminhao", "trailer", "refletor", "varal", "banco"]: i.sombra(0, 0, q[0], q[1], minf(q[2], 1.2), 0.2)
	match n:
		"sofa", "poltrona":
			i.caixa(0, 0, 0.12, q[0], 0.26, 0.76, c); i.caixa(0.0, 0.26, 0.1, q[0], 0.62, 0.34, c.lightened(0.05))
			i.caixa(0, 0.1, 0.1, 0.18, 0.8, 0.52, c.darkened(0.06)); i.caixa(q[0] - 0.18, 0.1, 0.1, 0.18, 0.8, 0.52, c.darkened(0.06))
			var k := 1 if n == "poltrona" else 2
			for j in k: i.caixa(0.2 + j * (q[0] - 0.4) / k, 0.28, 0.42, (q[0] - 0.44) / k, 0.56, 0.12, c.lightened(0.13))
		"mesinha":
			i.caixa(0.08, 0.06, 0, 0.94, 0.48, 0.3, MAD.darkened(0.3)); i.caixa(0, 0, 0.32, 1.1, 0.6, 0.07, MAD.lightened(0.1))
			i.caixa(0.3, 0.16, 0.39, 0.28, 0.2, 0.05, Color("b5493b")); i.cilindro(0.82, 0.3, 0.39, 0.06, 0.1, Color("e9e4d8"))
		"mesa":
			_pes(i, 1.6, 0.85, 0.7, MAD.darkened(0.25)); i.caixa(0, 0, 0.7, 1.6, 0.85, 0.07, MAD.lightened(0.08))
			i.caixa(0.15, 0.2, 0.77, 0.34, 0.26, 0.04, Color("f1ede2")); i.caixa(0.6, 0.12, 0.77, 0.22, 0.3, 0.08, Color("37506b"))
			if ano < 1992: i.caixa(1.08, 0.12, 0.77, 0.3, 0.24, 0.12, Color("23262b")); i.cilindro(1.23, 0.18, 0.89, 0.05, 0.12, Color("23262b"))
			else: i.caixa(1.0, 0.1, 0.77, 0.5, 0.06, 0.36, Color("23262b"), Color("3a4048"))
		"mesa_redonda":
			i.cilindro(0.5, 0.5, 0, 0.24, 0.05, BREU); i.cilindro(0.5, 0.5, 0.05, 0.05, 0.65, BREU); i.cilindro(0.5, 0.5, 0.7, 0.48, 0.05, Color("efe9dc"))
			i.cilindro(0.38, 0.6, 0.75, 0.05, 0.1, Color("dfe5e8")); i.cilindro(0.62, 0.4, 0.75, 0.035, 0.2, Color("8c2230"))
		"cadeira":
			_pes(i, 0.46, 0.46, 0.44, MAD.darkened(0.3)); i.caixa(0, 0, 0.44, 0.46, 0.46, 0.05, MAD); i.caixa(0, 0, 0.49, 0.46, 0.05, 0.44, MAD.lightened(0.05))
		"cama":
			i.caixa(0, 0, 0, 1.7, 0.1, 1.1, MAD); i.caixa(0, 0.1, 0.1, 1.7, 1.95, 0.24, MAD.darkened(0.15)); i.caixa(0.04, 0.12, 0.34, 1.62, 1.9, 0.2, Color("efe9dd"))
			i.caixa(0.02, 0.75, 0.36, 1.66, 1.28, 0.22, c)
			for x in [0.16, 0.92]: i.caixa(x, 0.18, 0.54, 0.62, 0.38, 0.12, Color("faf6ec"))
		"estante":
			i.caixa(0, 0, 0, 1.5, 0.36, 2.1, MAD.darkened(0.12)); i.na_y(0, 0.36, 2.1)
			for l in 4:
				i.r2(0.07, 0.08 + l * 0.5, 1.36, 0.42, MAD.darkened(0.6))
				var x := 0.1
				while x < 1.32:
					var w := i.rng.randf_range(0.05, 0.1); var a := i.rng.randf_range(0.24, 0.38)
					i.r2(x, 0.5 + l * 0.5 - a, w, a, Color(["8c3b34", "37506b", "4f6b46", "c9a24a", "d8d0bf", "5b3f5e"][i.rng.randi() % 6])); x += w + 0.012
					if i.rng.randf() < 0.1: x += 0.2
			i.s.fecha()
		"balcao":
			i.caixa(0, 0.06, 0, 3.2, 0.5, 1.0, c); i.caixa(-0.04, 0, 1.0, 3.28, 0.64, 0.07, MAD.lightened(0.15))
			i.na_y(0, 0.56, 1.0)
			for k in 4: i.r2(0.1 + k * 0.78, 0.14, 0.64, 0.7, c.darkened(0.16), 0.03)
			i.s.fecha()
			for x in [0.4, 0.62, 2.3]: i.cilindro(x, 0.24, 1.07, 0.05, 0.3, [Color("37603f"), Color("8c3b34"), Color("c9a24a")][int(x * 10) % 3])
			for x in [1.2, 1.4]: i.cilindro(x, 0.36, 1.07, 0.045, 0.12, Color("dfe9ee"))
		"banqueta": i.cilindro(0.2, 0.2, 0, 0.17, 0.03, BREU); i.cilindro(0.2, 0.2, 0.03, 0.03, 0.62, ACO); i.cilindro(0.2, 0.2, 0.65, 0.18, 0.09, c)
		"abajur":
			i.cilindro(0.2, 0.2, 0, 0.15, 0.04, BREU); i.cilindro(0.2, 0.2, 0.04, 0.018, 1.2, Color("b08a3c")); i.cilindro(0.2, 0.2, 1.2, 0.2, 0.32, Color("ffe6ae"), Color("fff6dc"))
		"planta":
			i.cilindro(0.25, 0.25, 0, 0.18, 0.34, Color("b5694a"))
			for k in 11:
				var a := k * 2.4; var o := i.p(0.25, 0.25, 0.34); var f := o + Vector2(cos(a) * 0.5, -0.55 - 0.45 * fposmod(k * 0.37, 1.0)) * i.e
				i.s.pinta(Svg.fita(Svg.quad(o, o.lerp(f, 0.5) + Vector2(0, -0.22 * i.e), f), PackedFloat32Array([0.03 * i.e, 0.15 * i.e, 0.12 * i.e, 1.0])), Color("4c7d48").lightened(0.14 * (k % 3) - 0.08))
		"fogao":
			i.caixa(0, 0, 0, 0.75, 0.62, 0.88, Color("e6e3da")); i.caixa(0, 0, 0.88, 0.75, 0.07, 0.26, Color("d3cfc4"))
			i.na_y(0, 0.62, 0.88); i.r2(0.1, 0.3, 0.55, 0.36, BREU, 0.03); i.r2(0.1, 0.1, 0.55, 0.07, ACO); i.s.fecha()
			i.cilindro(0.24, 0.3, 0.88, 0.13, 0.17, ACO); i.cilindro(0.54, 0.34, 0.88, 0.11, 0.05, BREU)
		"geladeira":
			i.caixa(0, 0, 0.04, 0.75, 0.7, 1.74, Color("e9e7df") if ano >= 1950 else Color("cfc7b2")); i.na_y(0, 0.7, 1.78); i.r2(0.0, 0.52, 0.75, 0.02, Color(0, 0, 0, 0.3)); i.r2(0.08, 0.3, 0.05, 0.18, ACO); i.r2(0.08, 0.6, 0.05, 0.3, ACO); i.s.fecha()
		"pia":
			i.caixa(0, 0, 0, 1.5, 0.6, 0.86, c); i.caixa(-0.02, 0, 0.86, 1.54, 0.63, 0.05, Color("dfe2df")); i.topo(0.4, 0.14, 1.0, 0.5, 0.915, ACO.darkened(0.2))
			i.na_y(0, 0.6, 0.86); i.r2(0.06, 0.08, 0.66, 0.7, c.lightened(0.09), 0.02); i.r2(0.78, 0.08, 0.66, 0.7, c.lightened(0.09), 0.02); i.s.fecha()
		"maca":
			i.caixa(0.05, 0.1, 0.12, 0.8, 1.8, 0.1, ACO); i.caixa(0, 0, 0.5, 0.9, 2.0, 0.2, Color("eef1f1")); i.caixa(0.02, 0.8, 0.52, 0.86, 1.18, 0.21, Color("9cc4c9")); i.caixa(0.14, 0.1, 0.7, 0.62, 0.38, 0.1, Color("ffffff"))
			i.cilindro(0.95, 0.1, 0, 0.02, 1.75, ACO); i.caixa(0.88, 0.06, 1.45, 0.14, 0.06, 0.26, Color("d9ecec"))
		"bancada":
			i.caixa(0, 0, 0, 2.4, 0.7, 0.9, Color("d8dcdb")); i.caixa(-0.02, 0, 0.9, 2.44, 0.72, 0.05, Color("3a4148"))
			var vs := ["5fc1a4", "d9803b", "8f6bd1", "e6cf4d", "5b9bd6"]
			for k in 7:
				var x := 0.2 + k * 0.32; var y := 0.2 + 0.28 * (k % 2)
				if k % 3 == 2: i.cilindro(x, y, 0.95, 0.045, 0.3, Color("cfe3e8")); i.cilindro(x, y, 0.95, 0.046, 0.14, Color(vs[k % 5]))
				else: i.cone(x, y, 0.95, 0.11, 0.26, Color(vs[k % 5]).lightened(0.12))
		"console":
			i.caixa(0, 0, 0, 2.2, 0.8, 0.8, Color("4d5966")); i.caixa(0, 0, 0.8, 2.2, 0.26, 0.6, Color("3c4753"))
			i.na_y(0, 0.26, 1.4); for k in 3: i.r2(0.1 + k * 0.7, 0.08, 0.58, 0.42, Color(["4fd3ff", "ff9e4a", "78f0b0"][k]), 0.03)
			i.s.fecha(); i.no_chao(0, 0.3, 0.805)
			for k in 26: i.r2(0.1 + (k % 13) * 0.156, 0.08 + (k / 13) * 0.18, 0.09, 0.09, Color(["ff5a4a", "ffd34a", "7be07b", "e8eef2"][i.rng.randi() % 4]))
			i.s.fecha()
		"altar":
			i.caixa(0, 0, 0, 1.9, 0.8, 0.95, Color("e4ded0")); i.caixa(-0.05, -0.02, 0.95, 2.0, 0.84, 0.06, Color("f7f3e8")); i.na_y(0, 0.8, 0.95); i.r2(0.6, 0.0, 0.7, 0.75, Color("8c2230")); i.r2(0.92, 0.15, 0.06, 0.42, Color("e2b64c")); i.r2(0.8, 0.27, 0.3, 0.06, Color("e2b64c")); i.s.fecha()
			for x in [0.2, 0.42, 1.5, 1.72]: i.cilindro(x, 0.3, 1.01, 0.03, 0.42, Color("fbf6e6")); i.bola(x, 0.3, 1.5, 0.045, Color("ffc14a"))
		"banco_igreja": i.caixa(0, 0.05, 0.4, 2.4, 0.46, 0.06, MAD); i.caixa(0, 0, 0, 2.4, 0.07, 0.95, MAD.lightened(0.05)); i.caixa(0, 0, 0, 0.07, 0.52, 0.8, MAD.darkened(0.1)); i.caixa(2.33, 0, 0, 0.07, 0.52, 0.8, MAD.darkened(0.1))
		"tribuna":
			i.caixa(-0.1, 0, 0, 3.0, 1.15, 0.22, MAD.darkened(0.3)); i.caixa(0, 0.45, 0.22, 2.8, 0.45, 1.1, MAD); i.caixa(-0.05, 0.4, 1.32, 2.9, 0.55, 0.07, MAD.lightened(0.18)); i.caixa(1.1, 0.0, 0.22, 0.6, 0.12, 1.6, Color("5a1f28"))
			i.na_y(0, 0.9, 1.32); for k in 4: i.r2(0.12 + k * 0.67, 0.15, 0.54, 0.75, MAD.lightened(0.1), 0.02)
			i.s.fecha(); i.caixa(1.6, 0.6, 1.39, 0.24, 0.1, 0.07, BREU)
		"caixote": i.caixote(0, 0, 0.95, c)
		"caixotes": i.caixote(0, 0, 0.95); i.caixote(0.98, 0.05, 0.85, Color("936a3d")); i.caixa(0.35, 0.05, 0.95, 0.85, 0.85, 0.85, Color("b58850"))
		"barril": i.cilindro(0.32, 0.32, 0, 0.3, 0.92, MAD); i.cilindro(0.32, 0.32, 0.2, 0.315, 0.05, BREU, MAD); i.cilindro(0.32, 0.32, 0.66, 0.315, 0.05, BREU, MAD)
		"barraca":
			for x in [0.05, 2.1]: i.cilindro(x, 0.1, 0, 0.03, 2.2, MAD); i.cilindro(x, 1.2, 0, 0.03, 1.9, MAD)
			i.caixa(0, 0.2, 0, 2.2, 0.9, 0.8, MAD.lightened(0.05))
			for k in 40: i.bola(0.14 + (k % 10) * 0.212, 0.34 + (k / 10) * 0.2, 0.86, 0.085, Color(["d9452f", "e9a52e", "6f9a3a", "8c2f5c"][(k % 10) / 3]))
			for k in 8: i.poli([[k * 0.275, 0.0, 2.35], [(k + 1) * 0.275, 0.0, 2.35], [(k + 1) * 0.275, 1.4, 1.85], [k * 0.275, 1.4, 1.85]], c if k % 2 == 0 else Color("f3ecdc"))
		"arara":
			for x in [0.04, 1.56]: i.cilindro(x, 0.2, 0, 0.025, 1.6, ACO)
			for k in 10: i.caixa(0.14 + k * 0.135, 0.06, 0.55, 0.07, 0.3, 0.95, Color(["8c2230", "28508c", "d8c49a", "35684f", "2c2f36", "c59b45", "b9c2cb"][k % 7]))
			i.caixa(0.02, 0.18, 1.58, 1.56, 0.04, 0.04, ACO)
		"penteadeira":
			i.caixa(0, 0, 0, 1.3, 0.5, 0.75, MAD.lightened(0.2)); i.caixa(0.08, 0, 0.75, 1.14, 0.06, 1.05, Color("efe7d6")); i.na_y(0.08, 0.06, 1.8); i.r2(0.12, 0.12, 0.9, 0.85, Color("a9c4cf"))
			for k in 5: i.s.pinta(Svg.oval(Vector2(0.06, 0.12 + k * 0.2) * i.e, 0.045 * i.e, 0.045 * i.e), Color("fff3c0")); i.s.pinta(Svg.oval(Vector2(1.08, 0.12 + k * 0.2) * i.e, 0.045 * i.e, 0.045 * i.e), Color("fff3c0"))
			i.s.fecha(); i.cilindro(0.3, 0.3, 0.75, 0.05, 0.12, Color("d96a86")); i.cilindro(0.9, 0.34, 0.75, 0.06, 0.08, Color("e9e4d8"))
		"malas": i.caixa(0, 0, 0, 0.9, 0.5, 0.36, Color("6b4527")); i.caixa(0.1, 0.05, 0.36, 0.7, 0.4, 0.26, Color("37506b")); i.caixa(0.2, 0.1, 0.62, 0.46, 0.3, 0.2, Color("a3302a"))
		"coluna": i.caixa(0, 0, 0, 0.9, 0.9, 0.24, Color("d8cfba")); i.cilindro(0.45, 0.45, 0.24, 0.3, 2.7, Color("e2dac6")); i.caixa(0.03, 0.03, 2.94, 0.84, 0.84, 0.3, Color("d8cfba"))
		"coluna_partida": i.caixa(0, 0, 0, 0.9, 0.9, 0.24, Color("cbbf9f")); i.cilindro(0.45, 0.45, 0.24, 0.3, 1.4, Color("d6cbb0"), Color("b3a684")); i.bola(1.15, 0.85, 0.16, 0.2, Color("bcae8c"))
		"arquivo":
			i.caixa(0, 0, 0, 0.55, 0.6, 1.4, Color("6d7a72")); i.na_y(0, 0.6, 1.4); for k in 4: i.r2(0.04, 0.05 + k * 0.335, 0.47, 0.3, Color("7f8d84")); i.r2(0.2, 0.15 + k * 0.335, 0.15, 0.04, BREU)
			i.s.fecha()
		"espera": for k in 4: i.caixa(k * 0.6, 0.1, 0.38, 0.55, 0.46, 0.07, c); i.caixa(k * 0.6, 0.04, 0.45, 0.55, 0.06, 0.44, c.darkened(0.06))
		"arvore": i.arvore(0.7, 0.7, 1.0, Color(op.get("cor", "4f7d4a")))
		"palmeira": i.palmeira(0.3, 0.3)
		"pedra": i.bola(0.5, 0.5, 0.25, 0.46, Color("8d8779")); i.bola(1.0, 0.65, 0.14, 0.3, Color("79746a"))
		"moita": for q2 in [[0.35, 0.4, 0.3, 0.36], [0.8, 0.45, 0.34, 0.4], [0.6, 0.75, 0.24, 0.32]]: i.bola(q2[0], q2[1], q2[2], q2[3], Color("5b8449"))
		"poste": i.poste(0.15, 0.15)
		"carro": i.carro(0, 0, c)
		"guarda_sol":
			i.caixa(0.0, 0.2, 0.14, 0.55, 1.4, 0.06, Color("f3ecdc")); i.cilindro(0.9, 0.9, 0, 0.025, 2.0, MAD)
			for k in 8:
				var a := TAU * k / 8.0; var b := TAU * (k + 1) / 8.0
				i.poli([[0.9, 0.9, 2.3], [0.9 + cos(a) * 1.05, 0.9 + sin(a) * 1.05, 1.85], [0.9 + cos(b) * 1.05, 0.9 + sin(b) * 1.05, 1.85]], (c if k % 2 == 0 else Color("f3ecdc")).darkened(0.12 * maxf(0.0, cos(a))))
		"banco": i.banco(0, 0)
		"varal":
			for x in [0.05, 3.15]: i.cilindro(x, 0.1, 0, 0.035, 1.9, MAD)
			for k in 4: i.caixa(0.3 + k * 0.7, 0.09, 0.85 + 0.1 * (k % 2), 0.55, 0.02, 0.95 - 0.1 * (k % 2), Color(["f3efe4", "7ea3b8", "e6c7a0", "c4574a"][k]))
		"caixa_agua": for a in [[0.15, 0.15], [1.1, 0.15], [0.15, 1.1], [1.1, 1.1]]: i.cilindro(a[0], a[1], 0, 0.04, 1.0, BREU)
		"antena":
			i.cilindro(0.2, 0.2, 0, 0.025, 2.7, ACO); for k in 5: i.s.traco(Svg.reta([i.p(-0.35 + k * 0.05, 0.2, 2.65 - k * 0.2), i.p(0.75 - k * 0.05, 0.2, 2.65 - k * 0.2)], false), ACO, 1.6)
		"tocha": i.cilindro(0.15, 0.15, 0, 0.04, 1.5, MAD.darkened(0.3)); i.cone(0.15, 0.15, 1.45, 0.13, 0.5, Color("ff9a2e")); i.cone(0.15, 0.15, 1.45, 0.07, 0.3, Color("ffe58a"))
		"caminhao": i.carro(0, 0, c, true, "caminhao")
		"trailer": i.trailer(0, 0)
		_: _equipamento(i, n, c, ano)
	if n == "caixa_agua": i.cilindro(0.62, 0.62, 1.0, 0.6, 1.1, Color("6b88a0")); i.cone(0.62, 0.62, 2.1, 0.64, 0.3, Color("5a7488"))


static func _pes(i: Iso, w: float, d: float, h: float, c: Color) -> void:
	for a in [[0.02, 0.02], [w - 0.08, 0.02], [0.02, d - 0.08], [w - 0.08, d - 0.08]]: i.caixa(a[0], a[1], 0, 0.06, 0.06, h, c)


## Do cinema mudo ao digital. A câmera olha para o fundo do set (para -y).
static func _equipamento(i: Iso, n: String, c: Color, ano: int) -> void:
	match n:
		"camera":
			if ano < 1929:      # caixa de madeira com manivela, sobre tripé
				_tripe(i, 0.45, 0.65, 1.15, MAD); i.caixa(0.28, 0.42, 1.15, 0.34, 0.5, 0.46, MAD.lightened(0.12)); i.caixa(0.36, 0.3, 1.3, 0.17, 0.13, 0.16, Color("c9a24a"))
				i.caixa(0.3, 0.5, 1.61, 0.3, 0.36, 0.22, BREU); i.s.traco(Svg.reta([i.p(0.62, 0.7, 1.36), i.p(0.8, 0.7, 1.24), i.p(0.8, 0.7, 1.1)], false), Color("c9a24a"), 0.035 * i.e)
			else:
				i.caixa(0.05, 0.15, 0.1, 0.8, 1.0, 0.14, Color("41474e")); for a in [[0.12, 1.2], [0.78, 1.2], [0.9, 0.3]]: i.cilindro(a[0], a[1], 0, 0.1, 0.13, BREU)
				i.cilindro(0.45, 0.65, 0.24, 0.12, 0.85, Color("59626b"))
				if ano < 1965:  # som direto: câmera dentro de uma caixa enorme que abafa o motor
					i.caixa(0.1, 0.2, 1.05, 0.7, 0.95, 0.62, Color("5a636c")); i.caixa(0.2, 0.05, 1.18, 0.4, 0.16, 0.36, BREU); i.cilindro(0.45, 0.42, 1.67, 0.24, 0.13, Color("3d444b")); i.cilindro(0.45, 0.86, 1.67, 0.24, 0.13, Color("3d444b"))
				elif ano < 2006:
					i.caixa(0.27, 0.35, 1.08, 0.34, 0.7, 0.32, BREU.lightened(0.08)); i.caixa(0.24, 0.05, 1.12, 0.4, 0.3, 0.26, BREU); i.caixa(0.33, 0.62, 1.4, 0.2, 0.62, 0.42, Color("2e343b")); i.caixa(0.62, 0.8, 1.2, 0.2, 0.1, 0.1, ACO)
				else:
					i.caixa(0.27, 0.4, 1.08, 0.34, 0.45, 0.3, BREU.lightened(0.1)); i.caixa(0.22, 0.0, 1.08, 0.44, 0.2, 0.3, BREU); i.cilindro(0.44, 0.3, 1.18, 0.1, 0.12, BREU); i.caixa(0.3, 0.85, 1.1, 0.28, 0.25, 0.26, Color("3b4a6b"))
					i.caixa(0.58, 0.5, 1.42, 0.05, 0.36, 0.24, Color("4fb0d6"))
		"grua":
			i.caixa(0.1, 3.4, 0.1, 1.4, 1.6, 0.4, Color("4b535b")); for a in [[0.1, 5.0], [1.5, 5.0], [1.6, 3.6]]: i.cilindro(a[0], a[1], 0, 0.2, 0.22, BREU)
			i.cilindro(0.8, 4.1, 0.5, 0.14, 1.3, Color("7b858e")); i.caixa(0.6, 4.7, 1.2, 0.4, 0.5, 0.5, BREU)
			i.s.traco(Svg.reta([i.p(0.8, 5.1, 1.5), i.p(0.8, 0.5, 3.6)], false), Color("c9402f"), 0.17 * i.e); i.s.traco(Svg.reta([i.p(0.8, 5.1, 1.55), i.p(0.8, 0.5, 3.65)], false), Color("e0604a"), 0.07 * i.e)
			i.caixa(0.5, 0.1, 3.3, 0.6, 0.6, 0.12, Color("4b535b")); i.caixa(0.62, 0.0, 3.42, 0.34, 0.6, 0.4, BREU.lightened(0.1))
		"refletor":
			_tripe(i, 0.5, 0.5, 2.3, Color("3a4047")); i.cilindro(0.5, 0.5, 0.8, 0.025, 1.6, Color("3a4047"))
			i.bola(0.5, 0.5, 2.6, 0.36, Color("3d444c") if ano < 2010 else Color("23262b")); i.s.pinta(Svg.oval(i.p(0.5, 0.5, 2.56) + Vector2(0, 0.05 * i.e), 0.26 * i.e, 0.25 * i.e), Color("fff4cf")); i.s.pinta(Svg.oval(i.p(0.5, 0.5, 2.56), 0.15 * i.e, 0.15 * i.e), Color.WHITE)
		"rebatedor": _tripe(i, 0.7, 0.2, 0.9, Color("3a4047")); i.poli([[0, 0.3, 0.6], [1.4, 0.3, 0.6], [1.4, 0.05, 2.1], [0, 0.05, 2.1]], Color("f4f6f6"))
		"cadeira_direcao":
			for x in [0.04, 0.56]:
				i.s.traco(Svg.reta([i.p(x, 0.04, 0.02), i.p(x, 0.54, 0.5)], false), MAD, 0.05 * i.e); i.s.traco(Svg.reta([i.p(x, 0.54, 0.02), i.p(x, 0.04, 0.5)], false), MAD, 0.05 * i.e)
			i.caixa(0.02, 0.04, 0.5, 0.58, 0.5, 0.04, BREU); i.cilindro(0.04, 0.06, 0.5, 0.02, 0.55, MAD); i.cilindro(0.58, 0.06, 0.5, 0.02, 0.55, MAD); i.caixa(0.03, 0.04, 0.8, 0.56, 0.03, 0.24, BREU)
		"monitores":
			i.caixa(0, 0, 0.5, 1.3, 0.5, 0.05, ACO); _pes(i, 1.3, 0.5, 0.5, BREU)
			for x in [0.04, 0.68]:
				i.caixa(x, 0.16, 0.6, 0.58, 0.12, 0.44, BREU); i.na_y(x, 0.28, 1.04); i.r2(0.04, 0.04, 0.5, 0.34, Color("5fa8c7")); i.r2(0.1, 0.2, 0.38, 0.18, Color("c99565")); i.s.fecha()
		"mesa_som": i.caixa(0, 0, 0, 0.9, 0.6, 0.85, Color("3b4148")); i.caixa(0.1, 0.08, 0.85, 0.7, 0.44, 0.16, Color("6a737b")); i.cilindro(0.3, 0.3, 1.01, 0.15, 0.03, Color("b98a55")); i.cilindro(0.62, 0.3, 1.01, 0.15, 0.03, Color("b98a55"))
		"gramofone":
			i.caixa(0.05, 0.05, 0, 0.5, 0.5, 0.8, MAD); i.cilindro(0.3, 0.3, 0.8, 0.2, 0.03, BREU)
			var o := i.p(0.3, 0.12, 0.9); i.s.pinta(Svg.reta([o, o + Vector2(0.42, -0.62) * i.e, o + Vector2(0.08, -0.78) * i.e]), Color("b98d35")); i.s.pinta(Svg.oval(o + Vector2(0.26, -0.71) * i.e, 0.21 * i.e, 0.15 * i.e), Color("e6c065"))
		"piano": i.caixa(0, 0, 0, 1.5, 0.36, 1.22, Color("2b1b14")); i.caixa(0, 0.36, 0.62, 1.5, 0.27, 0.1, Color("2b1b14"), Color("f3efe4")); i.caixa(0.04, 0.36, 0, 0.08, 0.22, 0.62, Color("2b1b14")); i.caixa(1.38, 0.36, 0, 0.08, 0.22, 0.62, Color("2b1b14"))
		"estojos":
			for q in [[0.0, 0.0, 0.0, 0.85, 0.65, 0.5], [0.1, 0.05, 0.5, 0.65, 0.5, 0.36], [0.92, 0.1, 0.0, 0.55, 0.5, 0.62]]: i.caixa(q[0], q[1], q[2], q[3], q[4], q[5], BREU.lightened(0.1), ACO.darkened(0.35)); i.na_y(q[0], q[1] + q[4], q[2] + q[5]); i.r2(0, 0, q[3], 0.04, ACO); i.r2(0, q[5] - 0.04, q[3], 0.04, ACO); i.r2(q[3] * 0.4, q[5] * 0.4, 0.12, 0.08, ACO); i.s.fecha()
		"ventilador": _tripe(i, 0.45, 0.3, 0.8, BREU); i.s.pinta(Svg.oval(i.p(0.45, 0.3, 1.2), 0.42 * i.e, 0.48 * i.e), Color("59626b")); i.s.pinta(Svg.oval(i.p(0.45, 0.3, 1.2), 0.35 * i.e, 0.41 * i.e), Color("a9b3ba")); i.s.pinta(Svg.oval(i.p(0.45, 0.3, 1.2), 0.08 * i.e, 0.09 * i.e), BREU)
		"escada":
			for y in [0.0, 1.0]: for x in [0.05, 0.65]: i.s.traco(Svg.reta([i.p(x, y), i.p(x, 0.5, 2.1)], false), Color("c9a24a"), 0.05 * i.e)
			for k in 6: i.s.traco(Svg.reta([i.p(0.05, 1.0 - k * 0.083, k * 0.35), i.p(0.65, 1.0 - k * 0.083, k * 0.35)], false), Color("e0bd6a"), 0.05 * i.e)


static func _tripe(i: Iso, x: float, y: float, h: float, c: Color) -> void:
	for a in [0.5, 2.6, 4.7]: i.s.traco(Svg.reta([i.p(x, y, h), i.p(x + cos(a) * 0.42, y + sin(a) * 0.42)], false), c, 0.05 * i.e)
