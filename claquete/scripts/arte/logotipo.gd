class_name Logotipo
extends RefCounted
## Peças da abertura montada à mão: fundo, entrada do logotipo e efeitos, mais os modelos prontos do ateliê.
## Quem anima é a Abertura "livre"; aqui só se desenha em cima de um Control, num retângulo dado.

const FUNDOS := {"liso": "Cor lisa", "degrade": "Degradê", "holofote": "Holofote", "estrelas": "Céu estrelado", "nuvens": "Nuvens ao entardecer", "cortina": "Cortina", "cidade": "Cidade à noite", "grade": "Grade retrô", "mar": "Mar e lua", "serra": "Serra", "raios": "Raios de sol",
	"papel": "Papel antigo", "pelicula": "Película riscada", "aurora": "Aurora", "bokeh": "Luzes desfocadas"}
const ENTRADAS := {"surge": "Surge", "nasce": "Nasce do chão", "zoom": "Cresce", "chega": "Vem de longe", "giro": "Gira", "moeda": "Gira como moeda", "projecao": "Projetor acende", "letras": "Pedaço por pedaço", "varre": "Luz que escreve", "cortina": "Abre do meio",
	"persiana": "Tiras que se encontram", "pousa": "Cai e quica", "falha": "Sinal com defeito", "foco": "Entra em foco"}
const EFEITOS := {"brilho": "Brilho que passa", "faiscas": "Faíscas", "estrelas": "Cintilar", "poeira": "Poeira na luz", "feixes": "Feixes girando", "confete": "Confete", "chuva": "Chuva de ouro", "fumaca": "Fumaça", "relampago": "Relâmpago", "reflexo": "Reflexo no chão",
	"flare": "Reflexo de lente", "riscos": "Riscos de película", "neve": "Neve", "brasas": "Brasas", "anel": "Onda de luz"}
const MODELOS := [
	["Era de ouro", ["1a0d08", "ffe3a8", "d8a83a"], {"simbolo": "estrela", "moldura": "louros", "fonte": "Limelight", "material": "ouro", "fundo": "holofote", "entrada": "nasce", "efeitos": ["feixes", "brilho"], "toque": "fanfarra"}],
	["Superprodução", ["070a16", "dfe9ff", "4a8cff"], {"simbolo": "planeta", "fonte": "Cinzel", "espaco": 0.12, "material": "cromo", "fundo": "estrelas", "entrada": "chega", "efeitos": ["flare", "brilho", "anel"], "toque": "grave"}],
	["Casa de autor", ["f3efe6", "17181b", "c43c2c"], {"simbolo": "iniciais", "moldura": "circulo", "arranjo": "lado", "fonte": "DMSerifDisplay", "espaco": 0.0, "fundo": "liso", "entrada": "foco", "toque": "piano"}],
	["Néon da madrugada", ["12081f", "ff4fc8", "35e6ff"], {"simbolo": "palmeira", "moldura": "circulo", "fonte": "Righteous", "material": "neon", "fundo": "grade", "entrada": "falha", "efeitos": ["reflexo"], "toque": "sinte"}],
	["Terror", ["0a0a0c", "d9d4c8", "a3151c"], {"simbolo": "corvo", "fonte": "Creepster", "material": "giz", "fundo": "holofote", "entrada": "falha", "efeitos": ["fumaca", "relampago"], "toque": "trovao"}],
	["Desenho animado", ["2f9be0", "fff6da", "ffb51f"], {"simbolo": "balao", "moldura": "cheio", "fonte": "Bangers", "espaco": 0.05, "material": "bloco", "fundo": "raios", "entrada": "pousa", "efeitos": ["confete"], "toque": "pizzicato"}],
	["Faroeste", ["3a1c0e", "ffdca0", "c9632a"], {"simbolo": "cavalo", "moldura": "engrenagem", "fonte": "Rye", "material": "gravura", "fundo": "serra", "entrada": "surge", "efeitos": ["poeira"], "toque": "cordas"}],
	["Cineclube", ["efe3c8", "2b1e19", "a8442c"], {"simbolo": "projetor", "arranjo": "linhas", "fonte": "CourierPrimeBold", "espaco": 0.08, "fundo": "papel", "entrada": "projecao", "efeitos": ["riscos"], "toque": "projetor"}],
	["Romance", ["3b1630", "ffd9dc", "ff8fa3"], {"simbolo": "rosa", "arranjo": "acima", "fonte": "GreatVibes", "espaco": 0.0, "caixa": false, "material": "rose", "fundo": "bokeh", "entrada": "varre", "efeitos": ["estrelas"], "toque": "cordas"}],
	["Ficção científica", ["04121a", "bff4ff", "19d3c5"], {"simbolo": "atomo", "moldura": "hexagono", "arranjo": "lado", "fonte": "Orbitron", "espaco": 0.1, "material": "holograma", "fundo": "aurora", "entrada": "persiana", "efeitos": ["brilho"], "toque": "sinte"}],
	["Grande teatro", ["4a0a12", "ffe6b8", "e3b04a"], {"simbolo": "mascara", "moldura": "arco", "fonte": "CinzelDecorative", "material": "ouro", "fundo": "cortina", "entrada": "cortina", "efeitos": ["brilho", "poeira"], "toque": "orgao"}],
	["Rua e asfalto", ["17181c", "f5f1e6", "ffcf1f"], {"simbolo": "megafone", "arranjo": "faixa", "fonte": "PermanentMarker", "espaco": 0.0, "material": "sombra", "fundo": "cidade", "entrada": "persiana", "toque": "grave"}],
	["Mar aberto", ["0a2038", "f2f7ff", "7fd0ff"], {"simbolo": "farol", "fonte": "PoiretOne", "espaco": 0.14, "material": "prata", "fundo": "mar", "entrada": "nasce", "efeitos": ["reflexo", "estrelas"], "toque": "sinos"}],
	["Documentário", ["f7f7f5", "141518", "0f7a6c"], {"simbolo": "olho", "arranjo": "canto", "fonte": "BebasNeue", "espaco": 0.03, "fundo": "liso", "entrada": "varre", "toque": "piano"}],
	["Fliperama", ["0c0c24", "ffe14a", "ff3c7e"], {"simbolo": "robo", "fonte": "PressStart2P", "espaco": 0.0, "material": "bloco", "fundo": "grade", "entrada": "letras", "efeitos": ["faiscas"], "toque": "sinte"}],
	["Fogo e aço", ["100a08", "ffd9a0", "ff6a1f"], {"simbolo": "chama", "moldura": "escudo", "fonte": "BlackOpsOne", "material": "fogo", "fundo": "holofote", "entrada": "chega", "efeitos": ["brasas", "flare"], "toque": "grave"}],
	["Festival", ["10131c", "f4e6c0", "d8b25a"], {"simbolo": "folha", "moldura": "louros", "arranjo": "acima", "fonte": "PlayfairDisplay", "espaco": 0.05, "material": "ouro", "fundo": "bokeh", "entrada": "surge", "efeitos": ["chuva"], "toque": "coro"}],
	["Inverno", ["1c3048", "f4fbff", "a8dcff"], {"simbolo": "floco", "moldura": "lente", "fonte": "Michroma", "espaco": 0.08, "material": "gelo", "fundo": "nuvens", "entrada": "foco", "efeitos": ["neve"], "toque": "sinos"}]]


## Um modelo pronto, já no formato da Marca.
static func modelo(nome: String) -> Dictionary:
	for x in MODELOS:
		if x[0] == nome:
			var d := Marca.do_logo({"cores": [x[1][0], x[1][1]], "logo": x[2].merged({"destaque": x[1][2]})})
			return d
	return {}


static func _ac(i: int, k: int) -> float:
	return float(absi(hash(i * 7919 + k * 104729)) % 10007) / 10007.0


# ---------------------------------------------------------------- fundos

static func _dg(c: Control, a: Rect2, cima: Color, baixo: Color) -> void:
	c.draw_polygon(PackedVector2Array([a.position, Vector2(a.end.x, a.position.y), a.end, Vector2(a.position.x, a.end.y)]), PackedColorArray([cima, cima, baixo, baixo]))


## Clarão redondo em leque, com a borda transparente. Um polígono só, sem degraus.
static func _clarao(c: Control, a: Rect2, o: Vector2, raio: float, cor: Color, achata := 1.0) -> void:
	var n := 40
	for i in n:
		var p := PackedVector2Array([o, o + Vector2.from_angle(TAU * i / n) * raio * Vector2(1, achata), o + Vector2.from_angle(TAU * (i + 1) / n) * raio * Vector2(1, achata)])
		for j in 3: p[j] = p[j].clamp(a.position, a.end)
		if absf((p[1] - p[0]).cross(p[2] - p[0])) < 0.5: continue
		c.draw_polygon(p, PackedColorArray([cor, Color(cor, 0), Color(cor, 0)]))


static func fundo(c: Control, qual: String, k: Array, a: Rect2, t: float) -> void:
	var f: Color = k[0]
	var W := a.size.x
	var H := a.size.y
	var P := a.position
	c.draw_rect(a, f)
	match qual:
		"degrade": _dg(c, a, f.lightened(0.1), f.darkened(0.45))
		"holofote":
			_dg(c, a, f.darkened(0.3), f.darkened(0.6))
			_clarao(c, a, a.get_center() - Vector2(0, H * 0.06), H * 0.95, Color(f.lerp(k[2], 0.45).lightened(0.12), 0.85 * smoothstep(0.0, 0.8, t)))
		"estrelas":
			_dg(c, a, f.darkened(0.5), f.lightened(0.06))
			_clarao(c, a, P + Vector2(W * 0.72, H * 0.3), H * 0.8, Color(k[2], 0.16))
			for i in 110:
				var p := P + Vector2(fposmod(_ac(i, 1) + t * 0.004 * (1 + i % 3), 1.0) * W, _ac(i, 2) * H)
				c.draw_circle(p, H * (0.0012 + 0.0035 * pow(_ac(i, 3), 4.0)), Color(1, 1, 1, 0.35 + 0.6 * absf(sin(t * (1.0 + _ac(i, 4) * 2.0) + i))))
		"nuvens":
			_dg(c, a, f, f.lerp(k[2], 0.75).lightened(0.15))
			for i in 16:
				var x := fposmod(_ac(i, 1) + t * 0.012 * (1.0 + _ac(i, 2)), 1.2) - 0.1
				var y := 0.45 + 0.5 * _ac(i, 3)
				_clarao(c, a, P + Vector2(x * W, y * H), H * (0.16 + 0.2 * _ac(i, 4)), Color(k[2].lerp(Color.WHITE, 0.55 + 0.3 * (1.0 - y)), 0.34), 0.42)
		"cortina":
			var n := 22
			for i in n:
				var x := P.x + W * i / n
				var w := W / n
				var e := 0.5 + 0.5 * sin(t * 0.8 + i * 0.7)
				var c1 := f.lightened(0.16 + 0.05 * e)
				var c2 := f.darkened(0.62)
				c.draw_polygon(PackedVector2Array([Vector2(x, P.y), Vector2(x + w * 0.45, P.y), Vector2(x + w * 0.45, a.end.y), Vector2(x, a.end.y)]), PackedColorArray([c2, c1, c1.darkened(0.45), c2]))
				c.draw_polygon(PackedVector2Array([Vector2(x + w * 0.45, P.y), Vector2(x + w, P.y), Vector2(x + w, a.end.y), Vector2(x + w * 0.45, a.end.y)]), PackedColorArray([c1, c2, c2, c1.darkened(0.45)]))
			_clarao(c, a, a.get_center(), H * 0.85, Color(k[2], 0.22))
			_dg(c, Rect2(P, Vector2(W, H * 0.14)), Color(0, 0, 0, 0.55), Color(0, 0, 0, 0))
		"cidade":
			_dg(c, a, f.darkened(0.45), f.lerp(k[2], 0.3))
			_clarao(c, a, P + Vector2(W * 0.5, H * 0.95), H * 0.9, Color(k[2], 0.28), 0.5)
			for camada_ in 2:
				var x := 0.0
				var i := camada_ * 50
				while x < 1.0:
					var w := 0.035 + 0.045 * _ac(i, 1)
					var h := (0.14 + 0.24 * _ac(i, 2)) * (1.25 if camada_ == 0 else 0.8)
					var r := Rect2(P.x + x * W, a.end.y - h * H, minf(w * W, W * (1.0 - x)), h * H)
					var pr := f.darkened(0.35 if camada_ == 0 else 0.7)
					c.draw_rect(r, pr)
					var jw := maxf(2.0, W * 0.006)
					for jy in int(r.size.y / (jw * 2.4)):
						for jx in int(r.size.x / (jw * 1.9)):
							if _ac(i * 40 + jy * 9 + jx, 3 + int(t * 0.4 + jx * 0.3) % 2) < 0.4: c.draw_rect(Rect2(r.position + Vector2(jw * (0.5 + jx * 1.9), jw * (1.0 + jy * 2.4)), Vector2(jw, jw * 1.2)), Color(k[2].lightened(0.3), 0.55 if camada_ else 0.3))
					x += w
					i += 1
		"grade":
			var hz := P.y + H * 0.62
			_dg(c, Rect2(P, Vector2(W, H * 0.62)), f.darkened(0.4), f.lerp(k[1], 0.35))
			var o := Vector2(P.x + W * 0.5, hz - H * 0.1)
			var r := H * 0.3
			var n := clampi(int(r * 1.2), 40, 220)
			for i in n:
				var y := -r + 2 * r * i / n
				if o.y + y > hz or (y > 0.0 and fposmod(y / r * 7.0, 1.0) < 0.3): continue
				var x := sqrt(maxf(0.0, r * r - y * y))
				c.draw_rect(Rect2(o.x - x, o.y + y, x * 2, 2 * r / n + 0.2), Color(k[2].lerp(k[1], float(i) / n), 0.62))
			c.draw_rect(Rect2(P.x, hz, W, H * 0.38), f.darkened(0.55))
			for i in 19: c.draw_line(Vector2(P.x + W * 0.5 + (i - 9) * W * 0.022, hz), Vector2(clampf(P.x + W * 0.5 + (i - 9) * W * 0.19, P.x, a.end.x), a.end.y if absf((i - 9) * 0.19) <= 0.5 else hz + H * 0.38 * (0.5 - absf(i - 9) * 0.022) / (absf(i - 9) * 0.168)), Color(k[1], 0.55), maxf(1.0, H * 0.003), true)
			for i in 9:
				var y := pow((i + fposmod(t * 0.7, 1.0)) / 9.0, 2.2)
				c.draw_line(Vector2(P.x, hz + H * 0.38 * y), Vector2(a.end.x, hz + H * 0.38 * y), Color(k[1], 0.2 + 0.5 * y), maxf(1.0, H * 0.003), true)
		"mar":
			var hz := P.y + H * 0.66
			_dg(c, Rect2(P, Vector2(W, H * 0.66)), f.darkened(0.45), f.lerp(k[2], 0.4))
			var lua := P + Vector2(W * 0.5, H * 0.3)
			_clarao(c, a, lua, H * 0.7, Color(k[1], 0.3))
			c.draw_circle(lua, H * 0.24, Color(k[1].lerp(k[2], 0.25), 0.26), true, -1, true)
			_dg(c, Rect2(P.x, hz, W, H * 0.34), f.lerp(k[2], 0.28), f.darkened(0.6))
			for i in 60:
				var y := pow(_ac(i, 1), 1.6)
				var x := (_ac(i, 2) - 0.5) * (0.24 + y * 0.5) + 0.012 * sin(t * 1.4 + i)
				var w := W * (0.012 + 0.05 * y) * (0.5 + _ac(i, 3))
				c.draw_line(Vector2(P.x + W * (0.5 + x) - w, hz + H * 0.33 * y + 2), Vector2(P.x + W * (0.5 + x) + w, hz + H * 0.33 * y + 2), Color(k[1], 0.12 + 0.3 * absf(sin(t * 1.5 + i * 2.1))), maxf(1.0, H * 0.004 * (0.5 + y)))
		"serra":
			_dg(c, a, f.lerp(k[2], 0.25), f.lerp(k[2], 0.8).lightened(0.12))
			_clarao(c, a, P + Vector2(W * 0.5, H * 0.62), H * 0.7, Color(k[1], 0.55))
			for m in 3:
				var p := PackedVector2Array([Vector2(P.x, a.end.y)])
				for i in 13: p.append(Vector2(P.x + W * i / 12.0, P.y + H * (0.6 + 0.13 * m - (0.15 - 0.02 * m) * _ac(i, m + 1))))
				p.append(a.end)
				c.draw_colored_polygon(p, f.lerp(k[2], 0.42 - 0.2 * m).darkened(0.12 + 0.2 * m))
		"raios":
			var o := a.get_center()
			var n := 18
			for i in n:
				var a0 := TAU * i / n + t * 0.08
				var p := PackedVector2Array([o, _borda(a, o, a0), _borda(a, o, a0 + PI / n)])
				if absf((p[1] - p[0]).cross(p[2] - p[0])) > 1.0: c.draw_colored_polygon(p, Color(k[1] if f.get_luminance() < 0.5 else k[2], 0.16))
			_clarao(c, a, o, H * 0.6, Color(f.lightened(0.4), 0.5))
		"papel":
			for i in 90:
				var p := P + Vector2(_ac(i, 1) * W, _ac(i, 2) * H)
				c.draw_line(p, p + Vector2.from_angle(_ac(i, 3) * TAU) * H * 0.03, Color(k[1], 0.05), 1.0)
			for i in 5: _clarao(c, a, P + Vector2(_ac(i, 5) * W, _ac(i, 6) * H), H * (0.2 + 0.2 * _ac(i, 7)), Color(k[2], 0.07))
			var m := H * 0.05
			c.draw_rect(Rect2(P + Vector2(m, m), a.size - Vector2(m, m) * 2), Color(k[1], 0.45), false, maxf(1.0, H * 0.004))
			c.draw_rect(Rect2(P + Vector2(m, m) * 1.25, a.size - Vector2(m, m) * 2.5), Color(k[1], 0.25), false, 1.0)
		"pelicula":
			_clarao(c, a, a.get_center(), H, Color(f.lightened(0.3), 0.6))
			for i in 4: c.draw_line(Vector2(P.x + W * _ac(i + int(t * 7.0) * 4, 1), P.y), Vector2(P.x + W * _ac(i + int(t * 7.0) * 4, 1), a.end.y), Color(k[1], 0.12), 1.0)
			var fh := H * 0.085
			for y in [P.y, a.end.y - fh]:
				c.draw_rect(Rect2(P.x, y, W, fh), Color(0.03, 0.03, 0.04))
				var n := 22
				for i in n: c.draw_rect(Rect2(P.x + W * i / n + W * 0.012, y + fh * 0.25, W / n * 0.48, fh * 0.5), Color(k[1], 0.75))
		"aurora":
			_dg(c, a, f.darkened(0.4), f)
			for i in 4:
				var cor: Color = k[2] if i % 2 == 0 else k[1]
				var ant := Vector2.ZERO
				for x in 25:
					var y := H * (0.3 + 0.1 * i + 0.12 * sin(x * 0.35 + i * 1.7 + t * 0.6) + 0.05 * sin(x * 0.9 - t))
					var p := P + Vector2(W * x / 24.0, y)
					if x: c.draw_polygon(PackedVector2Array([Vector2(ant.x, maxf(P.y, ant.y - H * 0.3)), Vector2(p.x, maxf(P.y, p.y - H * 0.3)), p, ant]), PackedColorArray([Color(cor, 0), Color(cor, 0), Color(cor, 0.2), Color(cor, 0.2)]))
					ant = p
		"bokeh":
			_dg(c, a, f.darkened(0.35), f.lightened(0.05))
			for i in 26:
				var p := P + Vector2(_ac(i, 1) * W, fposmod(_ac(i, 2) - t * 0.012 * (1 + i % 3), 1.0) * H)
				var r := H * (0.025 + 0.085 * _ac(i, 3))
				p = p.clamp(P + Vector2(r, r), a.end - Vector2(r, r))
				var cor := Color(k[2 if i % 3 else 1], 0.08 + 0.14 * absf(sin(t * 0.7 + i)))
				c.draw_circle(p, r, cor, true, -1, true)
				c.draw_arc(p, r, 0, TAU, 28, Color(cor, cor.a * 1.3), 1.0, true)


## Ponto em que um raio saindo de o encontra a borda do quadro.
static func _borda(a: Rect2, o: Vector2, ang: float) -> Vector2:
	var v := Vector2.from_angle(ang)
	var kx := INF if absf(v.x) < 0.0001 else ((a.end.x if v.x > 0 else a.position.x) - o.x) / v.x
	var ky := INF if absf(v.y) < 0.0001 else ((a.end.y if v.y > 0 else a.position.y) - o.y) / v.y
	return o + v * minf(kx, ky)


# ---------------------------------------------------------------- efeitos

static func feixes(c: Control, k: Array, a: Rect2, t: float) -> void:
	var u := smoothstep(0.0, 1.0, t)
	for i in 4:
		var o := Vector2(a.position.x + a.size.x * [0.08, 0.36, 0.64, 0.92][i], a.end.y)
		var g := -PI / 2 + 0.5 * sin(t * 0.6 + i * 1.9)
		var alvo := _borda(a, o - Vector2(0, 1), g)
		var alvo2 := _borda(a, o - Vector2(0, 1), g + 0.16)
		if absf((alvo - o).cross(alvo2 - o)) < 1.0: continue
		c.draw_polygon(PackedVector2Array([o, alvo, alvo2]), PackedColorArray([Color(k[1], 0.34 * u), Color(k[1], 0.02), Color(k[1], 0.02)]))


static func efeito(c: Control, e: String, k: Array, a: Rect2, t: float, r: Rect2, rs: Rect2) -> void:
	var H := a.size.y
	var W := a.size.x
	var P := a.position
	var dentro := func(p: Vector2) -> bool: return a.has_point(p)
	match e:
		"faiscas":
			for i in 46:
				var ini := 0.5 + _ac(i, 1) * 1.6
				var x := t - ini
				if x < 0.0 or x > 1.0: continue
				var o := Vector2(lerpf(r.position.x, r.end.x, _ac(i, 2)), r.end.y)
				var p := o + Vector2((_ac(i, 3) - 0.5) * W * 0.35 * x, -H * (0.4 + 0.5 * _ac(i, 4)) * x + H * 0.75 * x * x)
				if dentro.call(p): c.draw_line(p, (p - Vector2((_ac(i, 3) - 0.5) * W * 0.02, -H * 0.02 * (1.0 - 2.5 * x))).clamp(P, a.end), Color(k[2].lightened(0.4), 1.0 - x), maxf(1.0, H * 0.006), true)
		"estrelas":
			for i in 9:
				var x := sin(t * 2.4 + i * 1.7)
				if x < 0.3 or t < 1.2: continue
				var p := Vector2(lerpf(r.position.x, r.end.x, _ac(i, 1)), lerpf(rs.position.y, r.end.y, _ac(i, 2)))
				var z := H * 0.05 * (x - 0.3)
				for v in [Vector2(z, 0), Vector2(0, z), Vector2(z, z) * 0.4, Vector2(z, -z) * 0.4]: c.draw_line(p - v, p + v, Color(1, 1, 1, 0.9 * (x - 0.3)), maxf(1.0, H * 0.004), true)
		"poeira", "neve", "brasas", "chuva":
			for i in {"poeira": 60, "neve": 110, "brasas": 60, "chuva": 90}[e]:
				var v: float = {"poeira": 0.015, "neve": 0.16, "brasas": -0.22, "chuva": 0.4}[e] * (0.5 + _ac(i, 4))
				var p := P + Vector2(fposmod(_ac(i, 1) + 0.02 * sin(t * 1.3 + i), 1.0) * W, fposmod(_ac(i, 2) + t * v, 1.0) * H)
				var z := H * (0.002 + 0.005 * _ac(i, 3))
				var some := smoothstep(0.0, 0.8, t)
				match e:
					"neve": c.draw_circle(p, z * 1.2, Color(1, 1, 1, 0.75 * some))
					"poeira": c.draw_circle(p, z * 0.8, Color(k[1], 0.35 * absf(sin(t + i)) * some))
					"brasas": c.draw_circle(p, z, Color(k[2].lerp(Color("ffe08a"), _ac(i, 5)), (p.y - P.y) / H * 0.9 * some))
					"chuva": c.draw_rect(Rect2(p, Vector2(z * 1.6, z * 1.6 * absf(sin(t * 5.0 + i)) + 0.6)).intersection(a), Color(Color("ffd76a").lerp(Color("fff6d0"), _ac(i, 5)), 0.85 * some))
		"confete":
			if t < 1.0: return
			for i in 80:
				var x := t - 1.0
				var p := Vector2(P.x + _ac(i, 1) * W + sin(x * 3.0 + i) * H * 0.02, P.y + H * (-0.2 * _ac(i, 2) + x * (0.25 + 0.4 * _ac(i, 3))))
				if not dentro.call(p): continue
				c.draw_rect(Rect2(p, Vector2(H * 0.014, H * 0.009 * (0.3 + absf(cos(x * 6.0 + i))))).intersection(a), Color.from_hsv(_ac(i, 5), 0.7, 1.0))
		"fumaca":
			for i in 14: _clarao(c, a, P + Vector2(fposmod(_ac(i, 1) + t * 0.03 * (0.5 + _ac(i, 2)), 1.3) * W - W * 0.15, H * (0.86 + 0.1 * sin(t * 0.5 + i))), H * (0.24 + 0.16 * _ac(i, 3)), Color(k[1], 0.1 * smoothstep(0.0, 1.0, t)), 0.6)
		"relampago":
			var x := fposmod(t, 9.0)
			var f := maxf(exp(-pow((x - 0.42) * 14.0, 2.0)), 0.7 * exp(-pow((x - 0.62) * 18.0, 2.0)))
			if f > 0.02:
				c.draw_rect(a, Color(0.85, 0.9, 1.0, 0.6 * f))
				var p := Vector2(P.x + W * 0.78, P.y)
				for i in 8:
					var q := p + Vector2((_ac(i, 1) - 0.55) * W * 0.08, H * 0.09)
					c.draw_line(p, q, Color(1, 1, 1, f), H * 0.008, true)
					p = q
		"flare":
			var u := clampf((t - 0.9) / 1.6, 0.0, 1.0)
			var f := sin(u * PI)
			if f > 0.01:
				var p := Vector2(lerpf(r.position.x, r.end.x, u), r.position.y + r.size.y * 0.35)
				_clarao(c, a, p, H * 0.24 * f, Color(k[2].lightened(0.6), 0.5 * f))
				_clarao(c, a, p, W * 0.5 * f, Color(k[2].lightened(0.4), 0.55 * f), 0.025)
				for i in 4: c.draw_circle((a.get_center() * 2.0 - p).lerp(p, i * 0.28).clamp(P + Vector2.ONE * H * 0.06, a.end - Vector2.ONE * H * 0.06), H * (0.02 + 0.012 * i), Color(k[1 + i % 2], 0.13 * f), true, -1, true)
		"riscos":
			var q := int(t * 12.0)
			for i in 3: if _ac(q + i, 1) < 0.6: c.draw_line(Vector2(P.x + W * _ac(q * 3 + i, 2), P.y), Vector2(P.x + W * _ac(q * 3 + i, 2), a.end.y), Color(k[1], 0.22), 1.0)
			for i in 6: c.draw_circle(P + Vector2(W * _ac(q * 5 + i, 3), H * _ac(q * 5 + i, 4)), H * 0.004 * (1.0 + 2.0 * _ac(q + i, 5)), Color(k[1], 0.35))
		"anel":
			var u := clampf((t - 1.1) / 1.1, 0.0, 1.0)
			if u > 0.0 and u < 1.0:
				var o := rs.get_center()
				var raio := minf(H * 0.08 + H * 0.9 * u, H * 0.98)
				for i in 48:
					var p := o + Vector2.from_angle(TAU * i / 48.0) * raio
					var p2 := o + Vector2.from_angle(TAU * (i + 1) / 48.0) * raio
					if dentro.call(p) and dentro.call(p2): c.draw_line(p, p2, Color(k[2].lightened(0.3), 0.8 * (1.0 - u)), H * 0.014 * (1.0 - u) + 1.0, true)
