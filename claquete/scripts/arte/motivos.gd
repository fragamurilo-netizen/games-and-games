class_name Motivos
extends RefCounted
## Objetos-símbolo de cartaz, desenhados em volta da origem com raio perto de 0,5. a é a cor principal, b o detalhe, e a sombra.

const NOMES := {"lua": "Lua", "sol": "Sol", "coracao": "Coração", "coracao_partido": "Coração partido", "rosa": "Rosa", "chave": "Chave", "olho": "Olho", "mascara": "Máscaras do teatro", "coroa": "Coroa", "relogio": "Relógio", "vela": "Vela",
	"telefone": "Telefone", "maleta": "Maleta", "carro": "Carro", "trem": "Trem", "aviao": "Avião", "barco": "Barco", "foguete": "Foguete", "disco": "Disco voador", "guarda_chuva": "Guarda-chuva", "violao": "Violão",
	"microfone": "Microfone", "borboleta": "Borboleta", "corvo": "Corvo", "gato": "Gato", "caveira": "Caveira", "mao": "Mão", "xicara": "Xícara", "anel": "Anel", "carta": "Carta", "bola": "Bola", "bicicleta": "Bicicleta", "farol": "Farol",
	"planeta": "Planeta", "raio": "Raio", "peixe": "Peixe", "labirinto": "Labirinto", "balao": "Balão", "digital": "Impressão digital", "engrenagem": "Engrenagem", "estrela": "Estrela", "claquete": "Claquete", "escada": "Escada", "porta": "Porta entreaberta", "taca": "Taça", "chapeu": "Chapéu"}


## Todos os símbolos, os daqui e os de MotivosMais.
static var TODOS := NOMES.merged(MotivosMais.NOMES)


static func desenha(s: Svg, nome: String, a: Color, b: Color, e: Color) -> void:
	if MotivosMais.NOMES.has(nome):
		MotivosMais.desenha(s, nome, a, b, e)
		return
	var v := func(x: float, y: float) -> Vector2: return Vector2(x, y)
	match nome:
		"lua": s.pinta(Svg.curva(PackedVector2Array([v.call(0.15, -0.5), v.call(-0.3, -0.35), v.call(-0.45, 0.02), v.call(-0.28, 0.38), v.call(0.18, 0.5), v.call(0.18, 0.5), v.call(-0.06, 0.24), v.call(-0.12, 0.0), v.call(-0.04, -0.28), v.call(0.15, -0.5)]), true), a)
		"sol":
			for i in 12: s.pinta(Svg.reta(PackedVector2Array([Vector2.from_angle(TAU * i / 12.0 - 0.1) * 0.34, Vector2.from_angle(TAU * i / 12.0) * 0.55, Vector2.from_angle(TAU * i / 12.0 + 0.1) * 0.34])), a)
			s.pinta(Svg.oval(Vector2.ZERO, 0.29, 0.29), a)
		"coracao", "coracao_partido":
			s.pinta(Svg.curva(PackedVector2Array([v.call(0, 0.48), v.call(0, 0.48), v.call(-0.4, 0.1), v.call(-0.5, -0.18), v.call(-0.27, -0.42), v.call(0, -0.2), v.call(0, -0.2), v.call(0.27, -0.42), v.call(0.5, -0.18), v.call(0.4, 0.1), v.call(0, 0.48)]), true), a)
			if nome == "coracao_partido": s.traco(Svg.reta(PackedVector2Array([v.call(0, -0.24), v.call(-0.09, -0.06), v.call(0.09, 0.06), v.call(-0.05, 0.22), v.call(0.0, 0.48)]), false), e, 0.05)
			else: s.traco(Svg.curva(PackedVector2Array([v.call(-0.38, -0.12), v.call(-0.32, -0.27), v.call(-0.2, -0.31)])), Color(b, 0.8), 0.04)
		"rosa":
			s.traco(Svg.curva(PackedVector2Array([v.call(0, -0.05), v.call(0.03, 0.25), v.call(-0.05, 0.6)])), Color("3d6b45"), 0.035)
			for l in [-1.0, 1.0]: s.pinta(Svg.curva(PackedVector2Array([v.call(0, 0.3), v.call(l * 0.12, 0.18), v.call(l * 0.27, 0.17), v.call(l * 0.14, 0.31)]), true), Color("3d6b45"))
			for k in [[0.27, 0.0, 0.35], [0.24, 1.2, 0.2], [0.18, 2.2, 0.0], [0.11, 0.4, -0.2]]:
				for i in 5: s.pinta(Svg.curva(PackedVector2Array([v.call(0, -0.2), v.call(0, -0.2) + Vector2.from_angle(k[1] + TAU * i / 5.0 - 0.6) * k[0], v.call(0, -0.2) + Vector2.from_angle(k[1] + TAU * i / 5.0) * k[0] * 1.15, v.call(0, -0.2) + Vector2.from_angle(k[1] + TAU * i / 5.0 + 0.6) * k[0]]), true), a.darkened(k[2]) if k[2] > 0 else a.lightened(-k[2]))
		"chave":
			s.traco(Svg.oval(v.call(0, -0.32), 0.15, 0.15), a, 0.075)
			s.traco(Svg.reta(PackedVector2Array([v.call(0, -0.17), v.call(0, 0.5)]), false) + Svg.reta(PackedVector2Array([v.call(0, 0.46), v.call(0.17, 0.46)]), false) + Svg.reta(PackedVector2Array([v.call(0, 0.32), v.call(0.13, 0.32)]), false), a, 0.07)
		"olho":
			s.pinta(Svg.curva(PackedVector2Array([v.call(-0.55, 0), v.call(-0.55, 0), v.call(-0.25, -0.24), v.call(0.25, -0.24), v.call(0.55, 0), v.call(0.55, 0), v.call(0.25, 0.22), v.call(-0.25, 0.22)]), true), Color("f4f0e6"))
			s.pinta(Svg.oval(Vector2.ZERO, 0.21, 0.21), a)
			s.pinta(Svg.oval(Vector2.ZERO, 0.1, 0.1), e)
			s.pinta(Svg.oval(v.call(-0.06, -0.07), 0.04, 0.04), Color.WHITE)
			s.traco(Svg.curva(PackedVector2Array([v.call(-0.58, -0.02), v.call(-0.25, -0.27), v.call(0.25, -0.27), v.call(0.58, -0.02)])), e, 0.05)
		"mascara":
			for l in [[-0.2, 0.05, -10.0, a, true], [0.2, -0.05, 10.0, b, false]]:
				s.em(v.call(l[0], l[1]), 0.85, l[2])
				s.pinta(Svg.curva(PackedVector2Array([v.call(-0.32, -0.36), v.call(0, -0.3), v.call(0.32, -0.36), v.call(0.3, 0.1), v.call(0, 0.45), v.call(-0.3, 0.1)]), true), l[3])
				for k in [-0.13, 0.13]: s.pinta(Svg.oval(v.call(k, -0.08), 0.06, 0.035), e)
				var q: float = 0.1 if l[4] else -0.08
				s.traco(Svg.curva(PackedVector2Array([v.call(-0.14, 0.16), v.call(0, 0.16 + q), v.call(0.14, 0.16)])), e, 0.045)
				s.fecha()
		"coroa":
			s.pinta(Svg.reta(PackedVector2Array([v.call(-0.45, 0.28), v.call(-0.5, -0.22), v.call(-0.24, 0.02), v.call(0, -0.38), v.call(0.24, 0.02), v.call(0.5, -0.22), v.call(0.45, 0.28)])), a)
			s.pinta(Svg.ret(-0.45, 0.2, 0.9, 0.12), a.darkened(0.25))
			for q in [v.call(-0.5, -0.24), v.call(0, -0.42), v.call(0.5, -0.24), v.call(0, 0.26), v.call(-0.25, 0.26), v.call(0.25, 0.26)]: s.pinta(Svg.oval(q, 0.045, 0.045), b)
		"relogio":
			s.pinta(Svg.oval(Vector2.ZERO, 0.48, 0.48), a)
			s.pinta(Svg.oval(Vector2.ZERO, 0.41, 0.41), Color("f3ecdb"))
			for i in 12: s.traco(Svg.reta(PackedVector2Array([Vector2.from_angle(TAU * i / 12.0) * 0.37, Vector2.from_angle(TAU * i / 12.0) * (0.29 if i % 3 == 0 else 0.33)]), false), e, 0.025)
			s.traco(Svg.reta(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(-1.75) * 0.31]), false), e, 0.03)
			s.traco(Svg.reta(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(-2.35) * 0.21]), false), e, 0.045)
			s.pinta(Svg.oval(Vector2.ZERO, 0.035, 0.035), b)
		"vela":
			s.borrao(v.call(0, -0.32), 0.5, 0.5, Color("ffcf6a", 0.7))
			s.pinta(Svg.ret(-0.12, -0.1, 0.24, 0.6, 0.03), a)
			s.pinta(Svg.curva(PackedVector2Array([v.call(0, -0.58), v.call(0, -0.58), v.call(0.09, -0.32), v.call(0, -0.18), v.call(-0.09, -0.32)]), true), Color("ffd777"))
			s.pinta(Svg.curva(PackedVector2Array([v.call(0, -0.42), v.call(0.04, -0.28), v.call(0, -0.2), v.call(-0.04, -0.28)]), true), Color("fff6d8"))
		"telefone":
			s.pinta(Svg.curva(PackedVector2Array([v.call(-0.4, 0.4), v.call(-0.3, 0.05), v.call(-0.14, -0.08), v.call(0.14, -0.08), v.call(0.3, 0.05), v.call(0.4, 0.4)]), true), a)
			s.traco(Svg.curva(PackedVector2Array([v.call(-0.42, -0.1), v.call(-0.25, -0.3), v.call(0.25, -0.3), v.call(0.42, -0.1)])), a, 0.13)
			s.pinta(Svg.oval(v.call(0, 0.18), 0.17, 0.15), b)
			for i in 9: s.pinta(Svg.oval(v.call(0, 0.18) + Vector2.from_angle(TAU * i / 10.0 + 0.6) * 0.115, 0.022, 0.022), e)
		"maleta":
			s.traco(Svg.curva(PackedVector2Array([v.call(-0.14, -0.2), v.call(-0.12, -0.34), v.call(0.12, -0.34), v.call(0.14, -0.2)])), a.darkened(0.3), 0.05)
			s.pinta(Svg.ret(-0.48, -0.22, 0.96, 0.6, 0.06), a)
			s.pinta(Svg.ret(-0.48, 0.0, 0.96, 0.04), a.darkened(0.35))
			for x in [-0.24, 0.18]: s.pinta(Svg.ret(x, -0.03, 0.07, 0.1), b)
		"carro":
			s.pinta(Svg.curva(PackedVector2Array([v.call(-0.56, 0.18), v.call(-0.52, 0.02), v.call(-0.3, -0.03), v.call(-0.16, -0.2), v.call(0.18, -0.2), v.call(0.34, -0.02), v.call(0.54, 0.04), v.call(0.56, 0.18), v.call(0.4, 0.2), v.call(-0.4, 0.2)]), true), a)
			s.pinta(Svg.reta(PackedVector2Array([v.call(-0.22, -0.03), v.call(-0.12, -0.15), v.call(0.02, -0.15), v.call(0.02, -0.03)])) + Svg.reta(PackedVector2Array([v.call(0.06, -0.03), v.call(0.06, -0.15), v.call(0.16, -0.15), v.call(0.26, -0.03)])), b)
			for x in [-0.31, 0.32]:
				s.pinta(Svg.oval(v.call(x, 0.2), 0.115, 0.115), e)
				s.pinta(Svg.oval(v.call(x, 0.2), 0.05, 0.05), b)
		"trem":
			s.pinta(Svg.ret(-0.3, -0.42, 0.6, 0.74, 0.12), a)
			s.pinta(Svg.ret(-0.22, -0.3, 0.2, 0.22, 0.03) + Svg.ret(0.02, -0.3, 0.2, 0.22, 0.03), b)
			s.pinta(Svg.oval(v.call(-0.16, 0.12), 0.05, 0.05) + Svg.oval(v.call(0.16, 0.12), 0.05, 0.05), Color("ffe9a0"))
			s.traco(Svg.reta(PackedVector2Array([v.call(-0.2, 0.32), v.call(-0.42, 0.56)]), false) + Svg.reta(PackedVector2Array([v.call(0.2, 0.32), v.call(0.42, 0.56)]), false) + Svg.reta(PackedVector2Array([v.call(-0.3, 0.44), v.call(0.3, 0.44)]), false), e, 0.045)
		"aviao":
			s.em(Vector2.ZERO, 1.0, -25.0)
			s.pinta(Svg.curva(PackedVector2Array([v.call(-0.58, 0), v.call(-0.4, -0.07), v.call(0.35, -0.07), v.call(0.56, 0), v.call(0.35, 0.07), v.call(-0.4, 0.05)]), true), a)
			s.pinta(Svg.reta(PackedVector2Array([v.call(0.14, -0.04), v.call(-0.14, -0.5), v.call(-0.26, -0.5), v.call(-0.1, -0.04)])) + Svg.reta(PackedVector2Array([v.call(0.14, 0.04), v.call(-0.14, 0.5), v.call(-0.26, 0.5), v.call(-0.1, 0.04)])) + Svg.reta(PackedVector2Array([v.call(-0.38, -0.03), v.call(-0.52, -0.2), v.call(-0.6, -0.2), v.call(-0.54, 0.0), v.call(-0.6, 0.2), v.call(-0.52, 0.2), v.call(-0.38, 0.03)])), a.darkened(0.12))
			s.fecha()
		"barco":
			s.pinta(Svg.reta(PackedVector2Array([v.call(-0.02, -0.55), v.call(-0.02, 0.18), v.call(-0.42, 0.18)])), a)
			s.pinta(Svg.reta(PackedVector2Array([v.call(0.04, -0.42), v.call(0.04, 0.18), v.call(0.36, 0.18)])), b)
			s.pinta(Svg.curva(PackedVector2Array([v.call(-0.5, 0.24), v.call(-0.5, 0.24), v.call(0.5, 0.24), v.call(0.5, 0.24), v.call(0.32, 0.46), v.call(-0.32, 0.46)]), true), e)
		"foguete":
			s.pinta(Svg.curva(PackedVector2Array([v.call(0, -0.6), v.call(0, -0.6), v.call(0.18, -0.25), v.call(0.17, 0.25), v.call(0.12, 0.34), v.call(-0.12, 0.34), v.call(-0.17, 0.25), v.call(-0.18, -0.25)]), true), a)
			for l in [-1.0, 1.0]: s.pinta(Svg.reta(PackedVector2Array([v.call(l * 0.16, 0.05), v.call(l * 0.34, 0.4), v.call(l * 0.13, 0.32)])), b)
			s.pinta(Svg.oval(v.call(0, -0.16), 0.08, 0.08), e)
			s.pinta(Svg.curva(PackedVector2Array([v.call(-0.09, 0.36), v.call(0, 0.62), v.call(0, 0.62), v.call(0.09, 0.36)]), true), Color("ff9a3c"))
		"disco":
			s.forma(Svg.reta(PackedVector2Array([v.call(-0.2, 0.05), v.call(0.2, 0.05), v.call(0.42, 0.9), v.call(-0.42, 0.9)])), s.linear(v.call(0, 0), v.call(0, 0.9), [[0.0, Color(b, 0.75)], [1.0, Color(b, 0.0)]]))
			s.pinta(Svg.oval(v.call(0, -0.14), 0.24, 0.2), Color(b, 0.9))
			s.pinta(Svg.oval(v.call(0, 0.0), 0.56, 0.14), a)
			for i in 5: s.pinta(Svg.oval(v.call(-0.36 + i * 0.18, 0.03), 0.03, 0.03), Color("fff2b0"))
		"guarda_chuva":
			s.pinta(Svg.curva(PackedVector2Array([v.call(-0.52, 0.05), v.call(-0.52, 0.05), v.call(-0.4, -0.28), v.call(0, -0.46), v.call(0.4, -0.28), v.call(0.52, 0.05), v.call(0.52, 0.05), v.call(0.35, -0.03), v.call(0.17, 0.05), v.call(0.17, 0.05), v.call(0, -0.04), v.call(-0.17, 0.05), v.call(-0.17, 0.05), v.call(-0.35, -0.03)]), true), a)
			s.traco(Svg.curva(PackedVector2Array([v.call(0, -0.52), v.call(0, 0.1), v.call(0, 0.42), v.call(0.07, 0.5), v.call(0.14, 0.42)])), e, 0.035)
		"violao":
			s.em(Vector2.ZERO, 1.0, 28.0)
			s.pinta(Svg.ret(-0.045, -0.62, 0.09, 0.6), e)
			s.pinta(Svg.ret(-0.075, -0.74, 0.15, 0.16, 0.02), e)
			s.pinta(Svg.curva(PackedVector2Array([v.call(0, -0.12), v.call(0.18, -0.08), v.call(0.2, 0.08), v.call(0.16, 0.18), v.call(0.28, 0.36), v.call(0.2, 0.56), v.call(0, 0.6), v.call(-0.2, 0.56), v.call(-0.28, 0.36), v.call(-0.16, 0.18), v.call(-0.2, 0.08), v.call(-0.18, -0.08)]), true), a)
			s.pinta(Svg.oval(v.call(0, 0.16), 0.08, 0.08), e)
			s.pinta(Svg.ret(-0.1, 0.4, 0.2, 0.04), e)
			s.fecha()
		"microfone":
			s.pinta(Svg.ret(-0.15, -0.5, 0.3, 0.52, 0.15), a)
			for i in 4: s.traco(Svg.reta(PackedVector2Array([v.call(-0.13, -0.36 + i * 0.09), v.call(0.13, -0.36 + i * 0.09)]), false), e, 0.018)
			s.traco(Svg.curva(PackedVector2Array([v.call(-0.24, -0.14), v.call(-0.2, 0.12), v.call(0, 0.2), v.call(0.2, 0.12), v.call(0.24, -0.14)])) + Svg.reta(PackedVector2Array([v.call(0, 0.2), v.call(0, 0.46)]), false) + Svg.reta(PackedVector2Array([v.call(-0.17, 0.47), v.call(0.17, 0.47)]), false), b, 0.05)
		"borboleta":
			for l in [-1.0, 1.0]:
				s.pinta(Svg.curva(PackedVector2Array([v.call(0, -0.05), v.call(l * 0.22, -0.42), v.call(l * 0.54, -0.4), v.call(l * 0.46, -0.05), v.call(l * 0.12, 0.04)]), true), a)
				s.pinta(Svg.curva(PackedVector2Array([v.call(0, 0.02), v.call(l * 0.36, 0.06), v.call(l * 0.38, 0.36), v.call(l * 0.14, 0.42)]), true), a.darkened(0.18))
				s.pinta(Svg.oval(v.call(l * 0.34, -0.24), 0.07, 0.07), b)
			s.pinta(Svg.oval(v.call(0, 0.04), 0.035, 0.24), e)
		"corvo":
			s.pinta(Svg.curva(PackedVector2Array([v.call(-0.5, -0.24), v.call(-0.3, -0.36), v.call(-0.14, -0.3), v.call(0.08, -0.1), v.call(0.36, 0.14), v.call(0.62, 0.42), v.call(0.3, 0.34), v.call(0.04, 0.32), v.call(-0.18, 0.14), v.call(-0.24, -0.12)]), true), a)
			s.pinta(Svg.oval(v.call(-0.26, -0.24), 0.028, 0.028), b)
			s.traco(Svg.reta(PackedVector2Array([v.call(0.02, 0.3), v.call(-0.02, 0.52)]), false) + Svg.reta(PackedVector2Array([v.call(0.12, 0.32), v.call(0.1, 0.52)]), false), a, 0.025)
		"gato":
			s.pinta(Svg.curva(PackedVector2Array([v.call(-0.1, 0.5), v.call(-0.24, 0.2), v.call(-0.16, -0.08), v.call(0.02, -0.12), v.call(0.2, 0.1), v.call(0.26, 0.5)]), true) + Svg.oval(v.call(-0.08, -0.24), 0.2, 0.17) + Svg.reta(PackedVector2Array([v.call(-0.27, -0.26), v.call(-0.25, -0.52), v.call(-0.1, -0.38)])) + Svg.reta(PackedVector2Array([v.call(0.11, -0.26), v.call(0.1, -0.52), v.call(-0.05, -0.38)])), a)
			s.traco(Svg.curva(PackedVector2Array([v.call(0.22, 0.44), v.call(0.46, 0.4), v.call(0.42, 0.12), v.call(0.5, 0.0)])), a, 0.06)
			for x in [-0.15, 0.0]: s.pinta(Svg.oval(v.call(x, -0.25), 0.035, 0.045), b)
		"caveira":
			s.pinta(Svg.curva(PackedVector2Array([v.call(0, -0.5), v.call(0.34, -0.38), v.call(0.42, -0.05), v.call(0.28, 0.16), v.call(0.24, 0.42), v.call(-0.24, 0.42), v.call(-0.28, 0.16), v.call(-0.42, -0.05), v.call(-0.34, -0.38)]), true), a)
			for x in [-0.16, 0.16]: s.pinta(Svg.oval(v.call(x, -0.04), 0.11, 0.12), e)
			s.pinta(Svg.reta(PackedVector2Array([v.call(0, 0.08), v.call(0.05, 0.2), v.call(-0.05, 0.2)])), e)
			for i in 4: s.traco(Svg.reta(PackedVector2Array([v.call(-0.12 + i * 0.08, 0.28), v.call(-0.12 + i * 0.08, 0.42)]), false), e, 0.02)
		"mao":
			s.pinta(Svg.curva(PackedVector2Array([v.call(-0.2, 0.62), v.call(-0.24, 0.2), v.call(-0.22, 0.0), v.call(0.2, 0.0), v.call(0.24, 0.2), v.call(0.2, 0.62)]), true), a)
			for q in [[-0.17, -0.36, 0.0], [-0.05, -0.5, 0.0], [0.07, -0.46, 0.0], [0.18, -0.32, 0.0]]: s.traco(Svg.reta(PackedVector2Array([v.call(q[0], 0.08), v.call(q[0] * 1.35, q[1])]), false), a, 0.1)
			s.traco(Svg.curva(PackedVector2Array([v.call(-0.18, 0.24), v.call(-0.36, 0.08), v.call(-0.44, -0.08)])), a, 0.1)
		"xicara":
			s.pinta(Svg.curva(PackedVector2Array([v.call(-0.34, -0.12), v.call(-0.34, -0.12), v.call(-0.28, 0.24), v.call(-0.14, 0.36), v.call(0.14, 0.36), v.call(0.28, 0.24), v.call(0.34, -0.12), v.call(0.34, -0.12)]), true), a)
			s.traco(Svg.curva(PackedVector2Array([v.call(0.32, -0.04), v.call(0.5, 0.0), v.call(0.44, 0.18), v.call(0.26, 0.2)])), a, 0.05)
			s.pinta(Svg.oval(v.call(0, 0.42), 0.48, 0.06), a.darkened(0.2))
			for x in [-0.12, 0.04, 0.2]: s.traco(Svg.curva(PackedVector2Array([v.call(x, -0.2), v.call(x - 0.05, -0.32), v.call(x + 0.04, -0.42), v.call(x - 0.02, -0.54)])), Color(b, 0.7), 0.025)
		"anel":
			s.traco(Svg.oval(v.call(0, 0.14), 0.3, 0.32), a, 0.075)
			s.pinta(Svg.reta(PackedVector2Array([v.call(-0.2, -0.38), v.call(-0.12, -0.5), v.call(0.12, -0.5), v.call(0.2, -0.38), v.call(0, -0.16)])), b)
			s.traco(Svg.reta(PackedVector2Array([v.call(-0.2, -0.38), v.call(0.2, -0.38)]), false), Color.WHITE, 0.015)
		"carta":
			s.em(Vector2.ZERO, 1.0, -8.0)
			s.pinta(Svg.ret(-0.5, -0.33, 1.0, 0.66, 0.02), a)
			s.traco(Svg.reta(PackedVector2Array([v.call(-0.49, -0.32), v.call(0, 0.08), v.call(0.49, -0.32)]), false), a.darkened(0.35), 0.022)
			s.pinta(Svg.oval(v.call(0, 0.05), 0.1, 0.1), b)
			s.fecha()
		"bola":
			s.pinta(Svg.oval(Vector2.ZERO, 0.46, 0.46), Color("f4f2ec"))
			s.pinta(Svg.reta(PackedVector2Array(range(5).map(func(i): return Vector2.from_angle(-PI / 2 + TAU * i / 5.0) * 0.16))), e)
			for i in 5:
				var q := Vector2.from_angle(-PI / 2 + TAU * i / 5.0)
				s.traco(Svg.reta(PackedVector2Array([q * 0.16, q * 0.34]), false), e, 0.022)
				s.pinta(Svg.reta(PackedVector2Array([q * 0.33, q.rotated(0.32) * 0.45, q.rotated(-0.32) * 0.45])), e)
		"bicicleta":
			for x in [-0.32, 0.32]: s.traco(Svg.oval(v.call(x, 0.16), 0.22, 0.22), a, 0.035)
			s.traco(Svg.reta(PackedVector2Array([v.call(-0.32, 0.16), v.call(-0.12, -0.16), v.call(0.2, -0.16), v.call(0.0, 0.16), v.call(-0.12, -0.16)]), false) + Svg.reta(PackedVector2Array([v.call(-0.32, 0.16), v.call(0.0, 0.16)]), false) + Svg.reta(PackedVector2Array([v.call(0.32, 0.16), v.call(0.17, -0.3), v.call(0.3, -0.34)]), false) + Svg.reta(PackedVector2Array([v.call(-0.12, -0.16), v.call(-0.15, -0.28)]), false) + Svg.reta(PackedVector2Array([v.call(-0.24, -0.28), v.call(-0.07, -0.28)]), false), b, 0.035)
		"farol":
			s.forma(Svg.reta(PackedVector2Array([v.call(0, -0.42), v.call(1.4, -0.75), v.call(1.4, -0.1)])), s.linear(v.call(0, 0), v.call(1.4, 0), [[0.0, Color(b, 0.8)], [1.0, Color(b, 0.0)]]))
			s.pinta(Svg.reta(PackedVector2Array([v.call(-0.1, -0.32), v.call(0.1, -0.32), v.call(0.18, 0.55), v.call(-0.18, 0.55)])), Color("f1ece0"))
			for y in [-0.18, 0.12, 0.42]: s.pinta(Svg.reta(PackedVector2Array([v.call(-0.115 - (y + 0.18) * 0.09, y), v.call(0.115 + (y + 0.18) * 0.09, y), v.call(0.13 + (y + 0.18) * 0.09, y + 0.14), v.call(-0.13 - (y + 0.18) * 0.09, y + 0.14)])), a)
			s.pinta(Svg.ret(-0.09, -0.48, 0.18, 0.17), Color("ffe9a0"))
			s.pinta(Svg.reta(PackedVector2Array([v.call(-0.13, -0.48), v.call(0, -0.64), v.call(0.13, -0.48)])), a)
		"planeta":
			s.forma(Svg.oval(Vector2.ZERO, 0.36, 0.36), s.radial(v.call(-0.14, -0.14), 0.6, [[0.0, a.lightened(0.3)], [1.0, a.darkened(0.4)]]))
			s.traco(Svg.oval(Vector2.ZERO, 0.62, 0.14), b, 0.03, 'transform="rotate(-18)"')
		"raio": s.pinta(Svg.reta(PackedVector2Array([v.call(0.1, -0.6), v.call(-0.28, 0.06), v.call(-0.03, 0.06), v.call(-0.12, 0.6), v.call(0.3, -0.12), v.call(0.04, -0.12), v.call(0.24, -0.6)])), a)
		"peixe":
			s.pinta(Svg.curva(PackedVector2Array([v.call(0, -0.62), v.call(0.2, -0.3), v.call(0.22, 0.1), v.call(0.08, 0.42), v.call(-0.08, 0.42), v.call(-0.22, 0.1), v.call(-0.2, -0.3)]), true), a)
			s.pinta(Svg.reta(PackedVector2Array([v.call(-0.2, -0.05), v.call(-0.44, 0.18), v.call(-0.2, 0.14)])) + Svg.reta(PackedVector2Array([v.call(0.2, -0.05), v.call(0.44, 0.18), v.call(0.2, 0.14)])) + Svg.reta(PackedVector2Array([v.call(0, 0.36), v.call(-0.2, 0.64), v.call(0, 0.56), v.call(0.2, 0.64)])), a.darkened(0.15))
			s.pinta(Svg.curva(PackedVector2Array([v.call(-0.13, -0.34), v.call(0, -0.46), v.call(0.13, -0.34), v.call(0, -0.28)]), true), e)
			for i in 5: s.pinta(Svg.reta(PackedVector2Array([v.call(-0.1 + i * 0.045, -0.4), v.call(-0.08 + i * 0.045, -0.33), v.call(-0.06 + i * 0.045, -0.4)])), Color.WHITE)
		"labirinto":
			for i in 5:
				var q := 0.5 - i * 0.09
				s.traco("M%sA%s %s 0 1 1 %s" % [Svg.pt(Vector2.from_angle(i * 1.3 + 0.2) * q), Svg.f(q), Svg.f(q), Svg.pt(Vector2.from_angle(i * 1.3 - 0.25) * q)], a, 0.035)
				if i < 4: s.traco(Svg.reta(PackedVector2Array([Vector2.from_angle(i * 2.1 + 1.6) * q, Vector2.from_angle(i * 2.1 + 1.6) * (q - 0.09)]), false), a, 0.035)
			s.pinta(Svg.oval(Vector2.ZERO, 0.05, 0.05), b)
		"balao":
			s.pinta(Svg.curva(PackedVector2Array([v.call(0, -0.58), v.call(0.38, -0.34), v.call(0.36, 0.0), v.call(0.1, 0.3), v.call(-0.1, 0.3), v.call(-0.36, 0.0), v.call(-0.38, -0.34)]), true), a)
			s.pinta(Svg.curva(PackedVector2Array([v.call(0, -0.58), v.call(0.15, -0.3), v.call(0.14, 0.02), v.call(0.05, 0.3), v.call(-0.05, 0.3), v.call(-0.14, 0.02), v.call(-0.15, -0.3)]), true), b)
			s.traco(Svg.reta(PackedVector2Array([v.call(-0.09, 0.3), v.call(-0.07, 0.44)]), false) + Svg.reta(PackedVector2Array([v.call(0.09, 0.3), v.call(0.07, 0.44)]), false), e, 0.012)
			s.pinta(Svg.ret(-0.09, 0.44, 0.18, 0.13, 0.02), e)
		"digital":
			for i in 8: s.traco("M%sA%s %s 0 0 1 %s" % [Svg.pt(v.call(-0.06 * i - 0.02, 0.36 - i * 0.02)), Svg.f(0.06 * i + 0.03), Svg.f(0.075 * i + 0.05), Svg.pt(v.call(0.06 * i + 0.02, 0.42 - i * 0.05))], a, 0.026)
		"engrenagem":
			for i in 10:
				var q := Vector2.from_angle(TAU * i / 10.0)
				var n := Vector2(q.y, -q.x)
				s.pinta(Svg.reta(PackedVector2Array([q * 0.32 - n * 0.09, q * 0.52 - n * 0.06, q * 0.52 + n * 0.06, q * 0.32 + n * 0.09])), a)
			s.traco(Svg.oval(Vector2.ZERO, 0.28, 0.28), a, 0.16)
			s.pinta(Svg.oval(Vector2.ZERO, 0.08, 0.08), b)
		"claquete":
			s.pinta(Svg.ret(-0.48, -0.12, 0.96, 0.58, 0.03), a)
			for l in [[0.0, -0.12], [-12.0, -0.17]]:
				s.em(v.call(-0.48, l[1]), 1.0, l[0])
				s.pinta(Svg.ret(0, -0.14, 0.96, 0.13), e)
				for i in 4: s.pinta(Svg.reta(PackedVector2Array([v.call(0.08 + i * 0.24, -0.14), v.call(0.2 + i * 0.24, -0.14), v.call(0.12 + i * 0.24, -0.01), v.call(0.0 + i * 0.24, -0.01)])), Color.WHITE)
				s.fecha()
		"escada":
			for i in 7: s.pinta(Svg.ret(-0.5 + i * 0.13, 0.4 - i * 0.15, 1.0 - i * 0.13, 0.15), a.darkened(0.5 - i * 0.07))
		"porta":
			s.forma(Svg.reta(PackedVector2Array([v.call(-0.24, 0.55), v.call(0.24, 0.55), v.call(0.7, 1.1), v.call(-0.5, 1.1)])), s.linear(v.call(0, 0.55), v.call(0, 1.1), [[0.0, Color(b, 0.7)], [1.0, Color(b, 0.0)]]))
			s.pinta(Svg.ret(-0.24, -0.5, 0.48, 1.05), b)
			s.pinta(Svg.reta(PackedVector2Array([v.call(-0.24, -0.5), v.call(0.06, -0.42), v.call(0.06, 0.66), v.call(-0.24, 0.55)])), a)
			s.pinta(Svg.oval(v.call(0.0, 0.1), 0.025, 0.025), b)
		"taca":
			s.pinta(Svg.curva(PackedVector2Array([v.call(-0.26, -0.5), v.call(-0.26, -0.5), v.call(-0.22, -0.1), v.call(0, 0.08), v.call(0.22, -0.1), v.call(0.26, -0.5), v.call(0.26, -0.5)]), true), Color(b, 0.55))
			s.pinta(Svg.curva(PackedVector2Array([v.call(-0.24, -0.28), v.call(-0.24, -0.28), v.call(-0.2, -0.1), v.call(0, 0.05), v.call(0.2, -0.1), v.call(0.24, -0.28), v.call(0.24, -0.28)]), true), a)
			s.traco(Svg.reta(PackedVector2Array([v.call(0, 0.08), v.call(0, 0.46)]), false) + Svg.reta(PackedVector2Array([v.call(-0.18, 0.48), v.call(0.18, 0.48)]), false), Color(b, 0.85), 0.03)
		"chapeu":
			s.pinta(Svg.curva(PackedVector2Array([v.call(-0.28, 0.12), v.call(-0.26, -0.22), v.call(-0.12, -0.34), v.call(0, -0.26), v.call(0.12, -0.34), v.call(0.26, -0.22), v.call(0.28, 0.12)]), true), a)
			s.pinta(Svg.ret(-0.28, -0.02, 0.56, 0.12), b)
			s.pinta(Svg.oval(v.call(0, 0.14), 0.58, 0.1), a.darkened(0.12))
		_: s.pinta(Svg.reta(PackedVector2Array(range(10).map(func(i): return Vector2.from_angle(-PI / 2 + TAU * i / 10.0) * (0.55 if i % 2 == 0 else 0.23)))), a)
