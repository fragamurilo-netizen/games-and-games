class_name CapaIdeias
extends RefCounted
## Composições de cartaz que vão além de "gente e paisagem": painéis, recortes, objetos impressos, jogos de letra e símbolos.
## Capa.monta chama fundo() antes do elenco e depois() quando o elenco já está na folha. Mesma folha de 2 por 3.

const PAINEIS := ["grade", "estilhaco", "diagonais", "colunas", "fotogramas", "polaroides", "bolhas", "gomos"]
## Folha lisa, sem cenário por trás de tudo; o cenário só entra onde a ideia pede.
const LISAS := ["dentro", "inicial", "jornal", "ficha_policial", "fosforo", "tipos", "repete", "padrao", "miudo", "cabeca", "alvo", "colagem", "cordel", "taro"]
## Onde o título mora: [altura, tamanho máximo, formato forçado]
const TITULO := {"grade": [0.855, 0.4, "bloco"], "estilhaco": [0.82, 0.5, "bloco"], "diagonais": [0.82, 0.52, "bloco"], "colunas": [0.84, 0.46, "bloco"], "fotogramas": [0.85, 0.42, "bloco"], "polaroides": [0.82, 0.5, "bloco"], "bolhas": [0.845, 0.44, "bloco"], "gomos": [0.83, 0.46, "bloco"],
	"dentro": [0.83, 0.5, "bloco"], "inicial": [0.86, 0.36, "bloco"], "fila": [0.85, 0.42, "bloco"], "diagonal": [0.85, 0.44, "bloco"], "coroa": [0.84, 0.46, "bloco"], "cerco": [0.47, 0.6, "bloco"], "colosso": [0.84, 0.46, "bloco"], "miudo": [0.24, 0.9, "bloco"],
	"reflexo": [0.17, 0.42, "bloco"], "metades": [0.83, 0.5, "bloco"], "fatias": [0.84, 0.46, "bloco"], "queda": [0.84, 0.46, "bloco"], "costas": [0.84, 0.46, "bloco"], "carrossel": [0.5, 0.62, "bloco"], "plateia": [0.3, 0.6, "bloco"],
	"jornal": [0.285, 0.42, "bloco"], "ficha_policial": [0.8, 0.44, "bloco"], "selo": [0.86, 0.4, "bloco"], "taro": [0.875, 0.3, "linha"], "fosforo": [0.79, 0.4, "bloco"], "hq": [0.2, 0.5, "bloco"], "tv": [0.83, 0.46, "bloco"], "espia": [0.85, 0.42, "bloco"], "binoculo": [0.8, 0.5, "bloco"],
	"vhs": [0.8, 0.5, "bloco"], "cordel": [0.17, 0.36, "bloco"], "tipos": [0.44, 1.75, "bloco"], "repete": [0.5, 0.42, "linha"], "padrao": [0.84, 0.42, "bloco"], "cabeca": [0.86, 0.4, "bloco"], "mascarado": [0.84, 0.46, "bloco"], "alvo": [0.85, 0.42, "bloco"], "colagem": [0.84, 0.46, "bloco"]}
const SOLIDOS := ["coracao", "estrela", "caveira", "gato", "mao", "chapeu", "xicara", "corvo", "borboleta", "lua", "sol", "violao", "maleta", "balao", "peixe", "coroa", "folha", "gota", "chama", "casa", "coruja", "fantasma", "elmo", "escudo", "cogumelo", "garrafa", "sino", "baleia", "pena", "capacete", "lampada", "abobora", "luva", "elefante", "nuvem", "cavalo", "lobo", "tigre"]
const ROMANOS := ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI", "XII", "XIII", "XIV", "XV", "XVI", "XVII", "XVIII", "XIX", "XX", "XXI"]


const COM_MOTIVO := ["padrao", "fosforo", "dentro", "cabeca", "mascarado"]
const SEM_FRASE := ["jornal", "tipos", "cordel", "hq", "cerco", "taro", "ficha_policial", "vhs", "fosforo", "selo", "alvo", "miudo", "reflexo"]
const SEM_NOMES := ["taro", "hq", "cordel"]
const COM_VEU := ["fila", "diagonal", "coroa", "metades", "fatias", "costas", "mascarado", "vhs", "colosso", "queda", "estilhaco", "diagonais", "colunas", "gomos"]


static func tem(comp: String) -> bool:
	return TITULO.has(comp)


## Onde ficam as pessoas, no formato de Capa.lugares.
static func lugares(comp: String, n: int, h: float, lado := 1.0) -> Array:
	var v := []
	match comp:
		"fila":
			for i in range(mini(n, 4) - 1, -1, -1): v.append([i, 1.0 + (0.5 - i % 2) * 0.16, 1.5 - i * 0.38, 0.34 - i * 0.045, (14 if i % 2 == 0 else -14), false])
		"diagonal":
			for i in range(mini(n, 3) - 1, -1, -1): v.append([i, 1.5 - i * 0.5, 1.42 - i * 0.42, 0.36 - i * 0.05, -12, false])
		"coroa":
			for i in range(mini(n, 6) - 1, 0, -1):
				var a := -PI * 0.5 + (i - (mini(n, 6)) * 0.5) * 0.72
				v.append([i, 1.0 + cos(a) * 0.68, 1.15 + sin(a) * 0.72, 0.17, (cos(a) * -26), false])
			v.append([0, 1.0, 1.2, 0.37, 8, false])
		"cerco":
			var q := [[0.36, 0.52, 22], [1.64, 0.52, -22], [0.36, 2.02, 22], [1.64, 2.02, -22]]
			for i in mini(n, 4): v.append([i, q[i][0], q[i][1], 0.26, q[i][2], false])
		"colosso": v.append([0, 1.0, 0.72, 0.17, 0, true])
		"miudo": v.append([0, 1.0 + 0.45 * lado, 1.6, 0.036, -10, true])
		"reflexo": v.append([0, 1.0, 1.52 - 14.2 * 0.062, 0.062, 0, true])
		"metades", "fatias": v.append([0, 1.0, 1.1, 0.72, 0, false])
		"costas": v = [[1, 1.42, 1.05, 0.4, 38, false], [0, 0.58, 1.1, 0.42, -38, false]]
		"carrossel":
			for i in mini(n, 6):
				var a := TAU * i / mini(n, 6) - PI * 0.5
				v.append([i, 1.0 + cos(a) * 0.68, 1.42 + sin(a) * 0.86, 0.17, cos(a) * -26, false])
		"jornal": v.append([0, 1.0, 1.36, 0.27, 12, false])
		"ficha_policial": v.append([0, 1.0, 1.0, 0.42, 0, false])
		"selo": v.append([0, 1.0, 1.0, 0.35, 14, false])
		"taro": v.append([0, 1.0, 0.72, 0.112, 0, true])
		"cordel": v.append([0, 1.0, 1.0, 0.108, 0, true])
		"hq": v.append([0, 1.0, 1.1, 0.115, 10, true])
		"tv": v.append([0, 1.0, 1.08, 0.36, 10, false])
		"espia": v.append([0, 1.0, 0.98, 0.52, 0, false])
		"binoculo": v = [[0, 0.56, 1.1, 0.3, 16, false], [1, 1.46, 1.12, 0.3, -16, false]]
		"vhs": v = [[1, 1.52, 0.86, 0.24, -18, false], [0, 1.02, 1.12, 0.36, 12, false]]
		"dentro": v.append([0, 1.0, 1.16, 0.33, 12, false])
		"cabeca", "mascarado": v.append([0, 1.0, 1.42 if comp == "cabeca" else 1.05, 0.5 if comp == "cabeca" else 0.6, 0, false])
		"colagem":
			for i in range(mini(n, 3) - 1, -1, -1): v.append([i, [0.86, 1.5, 0.5][i], [1.2, 0.72, 0.6][i], [0.42, 0.26, 0.2][i], [14, -20, 24][i], false])
	return v.filter(func(q): return q[0] < n)


static func _folha(im: Image, s: Svg, w: int, h: int) -> void:
	if not s.corpo.is_empty(): im.blend_rect(s.imagem(w, h, Capa.FOLHA, false), Rect2i(0, 0, w, h), Vector2i.ZERO)


## Papel da folha lisa e a tinta que mais contrasta com ele.
static func papel(e: Dictionary, c: Array) -> Array:
	var claro: bool = e.comp in ["jornal", "selo", "fosforo", "cordel", "taro", "colagem", "ficha_policial"] or (int(e.semente) / 7) % 2 == 0
	return [c[2], c[0]] if claro else [c[0], c[2]]


# ---------------------------------------------------------------- painéis

## Cada painel: [contorno, centro do rosto, escala, pessoa, giro do rosto, inclinação do quadro]
static func _quadros(e: Dictionary) -> Array:
	var n: int = maxi(1, e.pers.size())
	var v := []
	var pol := func(l: Array) -> String: return Svg.reta(PackedVector2Array(l.map(func(q): return Vector2(q[0], q[1]))))
	var r := RandomNumberGenerator.new()
	r.seed = e.semente
	match e.comp:
		"grade":   # o mesmo rosto em nove tintas
			var um: bool = e.semente % 3 != 0 or n < 3
			for i in 9:
				var x := 0.1 + (i % 3) * 0.61
				var y := 0.24 + (i / 3) * 0.6
				v.append([Svg.ret(x, y, 0.58, 0.57), Vector2(x + 0.29, y + 0.26), 0.25, 0 if um else i % n, 10, 0.0])
		"estilhaco":
			var o := Vector2(1.0 + r.randf_range(-0.12, 0.12), 1.0 + r.randf_range(-0.1, 0.1))
			var an := []
			for i in 7: an.append(TAU * i / 7.0 + r.randf_range(-0.22, 0.22))
			for i in 7:
				var a: float = an[i]
				var b: float = an[(i + 1) % 7] + (TAU if i == 6 else 0.0)
				var m := (a + b) * 0.5
				var pts := PackedVector2Array([o + Vector2.from_angle(m) * 0.05, o + Vector2.from_angle(a + 0.03) * 2.6, o + Vector2.from_angle(m) * 3.2, o + Vector2.from_angle(b - 0.03) * 2.6])
				var c := o + Vector2.from_angle(m) * Vector2(0.62, 0.72).length() * 0.72
				v.append([Svg.reta(pts), Vector2(clampf(c.x, 0.3, 1.7), clampf(c.y, 0.35, 1.85)), 0.34 if n > 2 else 0.5, i % n, r.randf_range(-24, 24), r.randf_range(-9, 9)])
		"diagonais":
			for i in 4:
				var x := -0.55 + i * 0.72
				v.append([pol.call([[x, -0.1], [x + 0.66, -0.1], [x + 0.06, 2.25], [x - 0.6, 2.25]]), Vector2(x + 0.12 + 0.1 * (i % 2), 0.72 + 0.36 * (i % 3)) , 0.34, i % n, [16, -16, 10, -20][i], 0.0])
		"colunas":
			var k: int = clampi(n, 3, 5)
			for i in k:
				var lg := 2.0 / k
				v.append([Svg.ret(i * lg + 0.012, -0.05, lg - 0.024, 2.3), Vector2((i + 0.5) * lg, 0.95 + 0.16 * (i % 2)), 0.86 / k + 0.05, i % n, (k * 0.5 - i - 0.5) * -9, 0.0])
		"fotogramas":
			for i in 3: v.append([Svg.ret(0.36, 0.2 + i * 0.66, 1.28, 0.58, 0.04), Vector2(1.0 + 0.22 * (1 if i % 2 == 0 else -1), 0.51 + i * 0.66), 0.25, i % n, 18 if i % 2 else -18, 0.0])
		"polaroides":
			var q := [[0.52, 0.72, -9], [1.42, 0.62, 7], [0.95, 1.36, -3], [1.55, 1.52, 12]]
			for i in 4: v.append(["", Vector2(q[i][0], q[i][1]), 0.21, i % n, [14, -14, 0, -18][i], q[i][2]])
		"bolhas":
			var q := [[0.68, 0.86, 0.56], [1.5, 0.58, 0.38], [1.46, 1.42, 0.44], [0.52, 1.66, 0.3], [1.98, 1.02, 0.18], [0.12, 0.3, 0.16]]
			for i in 6: v.append([Svg.oval(Vector2(q[i][0], q[i][1]), q[i][2], q[i][2]), Vector2(q[i][0], q[i][1] + q[i][2] * 0.08), q[i][2] * 0.62, i if i < n and i < 4 else 99, [14, -18, -10, 20, 0, 0][i], 0.0])
		"gomos":
			for i in 5:
				var a := PI + PI * i / 5.0 + 0.02
				var b := PI + PI * (i + 1) / 5.0 - 0.02
				var o := Vector2(1.0, 2.2)
				var m := (a + b) * 0.5
				v.append([pol.call([[o.x, o.y], [o.x + cos(a) * 3.6, o.y + sin(a) * 3.6], [o.x + cos(b) * 3.6, o.y + sin(b) * 3.6]]), o + Vector2.from_angle(m) * Vector2(1.18, 0).length() * (1.0 if i != 2 else 1.12), 0.26, i % n, cos(m) * -26, 0.0])
	return v


static func paineis(s: Svg, e: Dictionary, c: Array, w := 400) -> Array:
	var rostos := []
	var p := papel(e, c)
	s.pinta(Svg.ret(0, 0, 2, 3), p[0] if e.comp in ["polaroides", "grade", "bolhas"] else c[0].darkened(0.35))
	if e.comp == "bolhas": s.borrao(Vector2(1, 1.1), 1.4, 1.5, Color(c[1], 0.4))
	if e.comp == "fotogramas":
		s.pinta(Svg.ret(0.2, -0.1, 1.6, 2.4), Color("101012"))
		for x in [0.235, 1.675]: for i in 17: s.pinta(Svg.ret(x, -0.02 + i * 0.14, 0.09, 0.075, 0.02), p[0] if p[0].get_luminance() > 0.4 else c[2])
	var qs := _quadros(e)
	var jogos := [[c[0], c[1], c[2]], [c[0], c[3], c[2]], [c[1].darkened(0.5), c[1], c[3].lightened(0.35)], [c[3].darkened(0.6), c[3], c[2]], [c[0], c[1].lerp(c[2], 0.35), Color.WHITE]]
	for i in qs.size():
		var q: Array = qs[i]
		var j: Array = jogos[(i + int(e.semente)) % jogos.size()]
		var d: String = q[0]
		var fundo: Color = [c[1], c[3], c[2], c[1].lerp(c[3], 0.5), c[0].lightened(0.14)][(i * 2 + int(e.semente)) % 5]
		if e.comp == "polaroides":
			s.em(q[1], 1.0, q[5])
			for k in [[0.03, 0.1], [0.015, 0.2]]: s.pinta(Svg.ret(-0.34 - k[0] + 0.02, -0.38 - k[0] + 0.03, 0.68 + k[0] * 2, 0.84 + k[0] * 2, 0.02), Color(0, 0, 0, k[1]))
			s.pinta(Svg.ret(-0.34, -0.38, 0.68, 0.84, 0.012), Color("faf6ec"))
			d = Svg.ret(-0.29, -0.33, 0.58, 0.58)
		s.pinta(d, fundo)
		var cd := s.corpo.size()
		var dd := s.defs.size()
		s.recorta(d)
		var o: Vector2 = q[1] if e.comp != "polaroides" else Vector2(0, -0.03)
		s.borrao(o, 0.6, 0.6, Color(c[2], 0.35))
		if q[3] < e.pers.size():
			var pe: Dictionary = e.pers[q[3]]
			var op: Dictionary = pe.op.duplicate()
			op.fino = q[2] * w > 56.0
			op.vira = clampf(q[4], -40, 40)
			if e.comp in ["estilhaco", "grade", "polaroides"] and i % 3 == 1: op.expr = ["surpresa", "riso", "medo", "furia"][(i + int(e.semente)) % 4]
			s.em(o + Vector2(0, 0.03), q[2] * float(e.zoom), q[5] if e.comp != "polaroides" else 0.0)
			Corpo.new(s, pe.f, op).busto()
			s.fecha()
			rostos.append(Rect2(q[1] - Vector2.ONE * q[2] * 0.8, Vector2.ONE * q[2] * 1.6))
		s.fecha()
		var fn := Capa._trato(e.trato, c) if e.trato != "duotom" and e.comp not in ["grade", "gomos"] else Capa.duo(j)
		if e.trato == "pb": fn = Capa._trato("pb", c)
		if fn.is_valid(): s.troca(fn, cd, dd)
		if e.comp == "bolhas" and q[3] >= e.pers.size(): s.pinta(d, c[3])
		if e.comp == "estilhaco": s.traco(d, Color(1, 1, 1, 0.75), 0.008)
		elif e.comp in ["diagonais", "gomos"]: s.traco(d, c[0].darkened(0.35), 0.03)
		elif e.comp == "bolhas": s.traco(d, p[1], 0.012)
		if e.comp == "polaroides": s.fecha()
	return rostos


# ---------------------------------------------------------------- antes do elenco

static func fundo(im: Image, e: Dictionary, c: Array, w: int, h: int) -> void:
	var s := Svg.new()
	var p := papel(e, c)
	var r := RandomNumberGenerator.new()
	r.seed = e.semente
	if e.comp in LISAS and e.comp not in ["dentro", "inicial"]: s.pinta(Svg.ret(0, 0, 2, 3), p[0])
	match e.comp:
		"alvo":
			var cs := [p[1], p[0], c[3], p[0]]
			for i in 11: s.pinta(Svg.oval(Vector2(1.0, 1.15), 1.5 - i * 0.135, 1.5 - i * 0.135), cs[i % 4])
		"miudo":
			s.forma(Svg.ret(0, 2.05, 2, 0.95), s.linear(Vector2(0, 2.05), Vector2(0, 3), [[0.0, p[0].lerp(c[1], 0.4)], [1.0, p[0].lerp(c[1], 0.15)]]))
			s.pinta(Svg.oval(Vector2(1.0 - 0.3 * e.lado, 1.25), 0.36, 0.36), c[3])
			var x: float = 1.0 + 0.45 * float(e.lado)
			s.forma(Svg.reta(PackedVector2Array([Vector2(x - 0.03, 2.1), Vector2(x + 0.03, 2.1), Vector2(x + 0.75 * float(e.lado) + 0.05, 2.5), Vector2(x + 0.75 * float(e.lado) - 0.1, 2.5)])), s.linear(Vector2(x, 2.1), Vector2(x, 2.5), [[0.0, Color(c[0], 0.6)], [1.0, Color(c[0], 0.0)]]))
		"queda":
			for i in 26:
				var x := r.randf() * 2
				var y := r.randf() * 3
				s.traco(Svg.reta(PackedVector2Array([Vector2(x, y), Vector2(x, y + r.randf_range(0.2, 0.9))]), false), Color(c[2], r.randf_range(0.08, 0.35)), r.randf_range(0.004, 0.012))
		"ficha_policial":
			for i in 9:
				var y := 0.42 + i * 0.2
				s.traco(Svg.reta(PackedVector2Array([Vector2(0, y), Vector2(2, y)]), false), Color(p[1], 0.35 if i % 2 else 0.7), 0.008 if i % 2 else 0.013)
				if i % 2 == 0: for x in [0.12, 1.88]: s.pinta(Letras.caminho("%d" % (200 - i * 5), "LeagueGothic", 0.12, Vector2(x, y - 0.02), 0.5), Color(p[1], 0.8))
		"jornal":
			s.pinta(Svg.ret(0, 0, 2, 3), Color("ece4d0").lerp(c[2], 0.2))
			var ti := Color("211d1a")
			Capa._cabe(s, ["A GAZETA DA TARDE", "O DIÁRIO DA CIDADE", "A FOLHA DA NOITE", "CORREIO DO CINEMA"][int(e.semente) % 4], "UnifrakturCookBold" if e.semente % 2 else "PlayfairDisplay:wght=800", 0.23, Vector2(1, 0.44), 1.76, ti)
			for y in [0.24, 0.49, 0.56]: s.traco(Svg.reta(PackedVector2Array([Vector2(0.1, y), Vector2(1.9, y)]), false), ti, 0.007)
			s.pinta(Letras.caminho("EDIÇÃO EXTRA", "LibreFranklin:wght=700", 0.045, Vector2(0.12, 0.54), 0.0, 0.06), ti)
			s.pinta(Letras.caminho("ANO XII", "LibreFranklin:wght=700", 0.045, Vector2(1.88, 0.54), 1.0, 0.06), ti)
			s.pinta(Svg.ret(0.45, 1.05, 1.1, 0.95), c[1].lerp(c[2], 0.35))
			for col in [[0.1, 0.3, 1.08, 1.98], [1.6, 0.3, 1.08, 1.98], [0.1, 0.56, 2.12, 2.6], [0.72, 0.56, 2.12, 2.6], [1.34, 0.56, 2.12, 2.6]]:
				var y: float = col[2]
				while y < col[3]:
					s.pinta(Svg.ret(col[0], y, col[1] * (1.0 if r.randf() < 0.86 else r.randf_range(0.4, 0.8)), 0.014), Color(ti, 0.55))
					y += 0.031
		"cordel":
			var ti := p[1] as Color
			for i in 26: s.pinta(Svg.oval(Vector2(r.randf_range(0.2, 1.8), r.randf_range(0.75, 1.6)), 0.012, 0.012), ti)
			s.em(Vector2(1.0 - 0.55 * e.lado, 0.98), 0.42)
			Motivos.desenha(s, "sol" if e.semente % 2 else "lua", c[3], p[0], ti)
			s.fecha()
			var cena := int(e.semente) / 11 % 4
			if cena:
				for x in [0.32, 1.68]:
					s.em(Vector2(x, 2.06 if cena != 3 else 2.12), 0.62, 0.0, x > 1.0)
					Motivos.desenha(s, ["", "casa", "palmeira", "barco"][cena], ti if cena != 1 else c[3], p[0], ti)
					s.fecha()
			for x in [0.3, 1.7] if cena == 0 else []:   # mandacaru
				var y0 := 2.42
				s.traco(Svg.reta(PackedVector2Array([Vector2(x, y0), Vector2(x, y0 - 0.85)]), false), ti, 0.1)
				for l in [-1.0, 1.0]: s.traco(Svg.curva(PackedVector2Array([Vector2(x, y0 - 0.35 - 0.1 * l), Vector2(x + l * 0.17, y0 - 0.38 - 0.1 * l), Vector2(x + l * 0.18, y0 - 0.68 - 0.08 * l)])), ti, 0.075)
			s.pinta(Svg.curva(PackedVector2Array([Vector2(-0.1, 2.36), Vector2(0.5, 2.3), Vector2(1.0, 2.37), Vector2(1.5, 2.3), Vector2(2.1, 2.36), Vector2(2.1, 3.1), Vector2(-0.1, 3.1)]), true), ti)
		"taro":
			s.pinta(Svg.ret(0, 0, 2, 3), c[2])
			s.forma(_arco(0.17, 0.3, 1.66, 2.0), s.linear(Vector2(0, 0.3), Vector2(0, 2.4), [[0.0, c[1]], [1.0, c[3].lerp(c[2], 0.45)]]))
			for i in 16: s.pinta(Svg.reta(PackedVector2Array([Vector2(1.0, 0.95), Vector2(1.0, 0.95) + Vector2.from_angle(TAU * i / 16.0 - 0.06) * 0.78, Vector2(1.0, 0.95) + Vector2.from_angle(TAU * i / 16.0 + 0.06) * 0.78])), Color(c[2], 0.5))
			s.pinta(Svg.oval(Vector2(1.0, 0.95), 0.42, 0.42), Color(c[2], 0.75))
			s.pinta(Svg.curva(PackedVector2Array([Vector2(0.17, 2.2), Vector2(0.6, 2.1), Vector2(1.2, 2.18), Vector2(1.83, 2.08), Vector2(1.83, 2.3), Vector2(0.17, 2.3)]), true), c[0].lerp(c[1], 0.4))
		"fosforo":
			s.pinta(Svg.ret(0.14, 0.14, 1.72, 2.72), c[3])
			for i in 24: s.pinta(Svg.reta(PackedVector2Array([Vector2(1, 1.12), Vector2(1, 1.12) + Vector2.from_angle(TAU * i / 24.0) * 2.4, Vector2(1, 1.12) + Vector2.from_angle(TAU * (i + 0.5) / 24.0) * 2.4])), c[3].lerp(c[2], 0.32))
			s.pinta(Svg.ret(-0.1, -0.1, 2.2, 3.2) + Svg.ret(0.14, 0.14, 1.72, 2.72), p[0], 'fill-rule="evenodd"')
			s.pinta(Svg.oval(Vector2(1, 1.12), 0.66, 0.66), p[0])
			s.traco(Svg.oval(Vector2(1, 1.12), 0.6, 0.6), c[0], 0.014)
			s.em(Vector2(1, 1.12), 0.92)
			Motivos.desenha(s, e.motivo if e.motivo != "" else "estrela", c[0], c[3], p[0])
			s.fecha()
			s.pinta(Svg.ret(0.14, 2.0, 1.72, 0.7), c[0])
		"padrao":
			var m: String = e.motivo if e.motivo != "" else "olho"
			var unico := Vector2i(r.randi_range(1, 3), r.randi_range(2, 4))
			for y in 6: for x in 5:
				var igual := Vector2i(x, y) != unico
				s.em(Vector2(0.2 + x * 0.4, 0.42 + y * 0.36), 0.27 if igual else 0.34, 0.0 if igual else 14.0)
				Motivos.desenha(s, m, p[1].lerp(p[0], 0.25) if igual else c[3], p[0] if igual else c[2], p[0].lerp(p[1], 0.4) if igual else p[1])
				s.fecha()
		"tipos": _tipos(s, e, c, p, r)
		"colagem":
			var f := [[Vector2(0.75, 1.15), 0.62, c[3]], [Vector2(1.5, 0.75), 0.4, c[1]], [Vector2(1.35, 1.75), 0.34, c[0]]]
			for q in f: s.pinta(Svg.oval(q[0], q[1], q[1]), q[2])
			for i in 5: s.pinta(Svg.reta(PackedVector2Array([Vector2(r.randf() * 2, r.randf() * 2.2), Vector2(r.randf() * 2, r.randf() * 2.2), Vector2(r.randf() * 2, r.randf() * 2.2)])), Color([c[1], c[3], c[0]][i % 3], 0.75 if i % 2 else 0.35))
			for i in 18: s.traco(Svg.reta(PackedVector2Array([Vector2(0.08, 2.0 + i * 0.024), Vector2(0.6, 1.96 + i * 0.024)]), false), c[0], 0.006)
		"cabeca": s.borrao(Vector2(1, 1.2), 1.3, 1.4, Color(c[1], 0.35))
		"plateia":
			s.pinta(Svg.ret(0, 0, 2, 3), c[0].darkened(0.45))
			s.borrao(Vector2(1, 1.0), 1.2, 1.1, Color(c[2].lerp(c[3], 0.3), 0.4))
		"carrossel": s.borrao(Vector2(1, 1.4), 1.0, 1.1, Color(c[0].darkened(0.4), 0.55))
	_folha(im, s, w, h)


static func _arco(x: float, y: float, lg: float, al: float) -> String:
	var a := PackedVector2Array([Vector2(x, y + al)])
	for i in 25: a.append(Vector2(x + lg * 0.5 - cos(PI * i / 24.0) * lg * 0.5, y + 0.42 - sin(PI * i / 24.0) * 0.42))
	a.append(Vector2(x + lg, y + al))
	return Svg.reta(a)


## Cartaz só de letra, de oficina: cada palavra com um tipo diferente, na largura da folha, com fios e estrelas.
static func _tipos(s: Svg, e: Dictionary, c: Array, p: Array, r: RandomNumberGenerator) -> void:
	var ls: Array = []
	for x in e.titulo.to_upper().split(" ", false):
		if ls.size() and (String(ls[-1]).to_lower() in Capa.CURTAS or (x.to_lower() in Capa.CURTAS and x == e.titulo.to_upper().split(" ", false)[-1])): ls[-1] += " " + x
		else: ls.append(x)
	while ls.size() > 5:
		var a: String = ls.pop_back()
		ls[-1] += " " + a
	var fs := ["Anton", "AbrilFatface", "LeagueGothic", "Ultra", "Rye", "BebasNeue", "Limelight", "PlayfairDisplay:wght=800"]
	var k := r.randi()
	var alts := []
	var tot := 0.0
	var cx := []
	for i in ls.size():
		var f: String = fs[(k + i * 3) % fs.size()]
		var q := Letras.tinta(ls[i], f)
		var esc := minf(1.72 / q.size.x, 0.62 / q.size.y)
		cx.append([f, q, esc])
		alts.append(q.size.y * esc)
		tot += alts[-1] + 0.11
	var sobra := 2.05 - tot   # título curto deixa lugar para um símbolo embaixo
	var com: bool = e.motivo != "" and sobra > 0.75
	var folga := minf(1.0, 2.0 / tot)
	var y := 0.36 if com else 0.34 + (2.0 - tot * folga) * 0.5
	if com:
		var lado := minf(sobra - 0.1, 1.25)
		s.em(Vector2(1.0, 0.36 + tot + sobra * 0.5), lado)
		Motivos.desenha(s, e.motivo, c[3], p[0] if p[0].get_luminance() > 0.35 else c[2], p[1])
		s.fecha()
		for l in [-1.0, 1.0]: for i in 5: s.pinta(Svg.ret(1.0 + l * (lado * 0.5 + 0.16) - (0.0 if l > 0 else 0.5), 0.36 + tot + sobra * 0.5 - 0.1 + i * 0.05, 0.5, 0.012), p[1])
	for i in ls.size():
		var q: Rect2 = cx[i][1]
		var esc: float = cx[i][2] * folga
		s.pinta(Letras.caminho(ls[i], cx[i][0], esc, Vector2(1.0 - q.get_center().x * esc, y - q.position.y * esc), 0.0), c[3] if i % 2 == int(e.semente) % 2 else p[1])
		y += alts[i] * folga + 0.055 * folga
		if i < ls.size() - 1:
			s.pinta(Svg.ret(0.14, y - 0.008, 0.72, 0.014) + Svg.ret(1.14, y - 0.008, 0.72, 0.014), p[1])
			s.pinta(Svg.reta(PackedVector2Array(range(10).map(func(j): return Vector2(1.0, y) + Vector2.from_angle(-PI / 2 + TAU * j / 10.0) * (0.045 if j % 2 == 0 else 0.019)))), c[3])
		y += 0.055 * folga


# ---------------------------------------------------------------- por cima do elenco

## Cobre a folha com uma cor, menos onde está o desenho, que vira janela.
static func _so_dentro(im: Image, mascara: Image, liso: Color) -> void:
	mascara.convert(Image.FORMAT_RGBA8)
	var w := im.get_width()
	var h := im.get_height()
	var a := im.get_data()
	var b := mascara.get_data()
	for i in range(3, a.size(), 4): a[i] = b[i]
	im.fill(liso)
	im.blend_rect(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, a), Rect2i(0, 0, w, h), Vector2i.ZERO)


static func depois(im: Image, e: Dictionary, c: Array, t: Dictionary, w: int, h: int) -> void:
	var tudo := Rect2i(0, 0, w, h)
	var s := Svg.new()
	var p := papel(e, c)
	var k := w * 0.5
	var r := RandomNumberGenerator.new()
	r.seed = e.semente + 5
	var fora := Svg.ret(-0.1, -0.1, 2.2, 3.2)
	match e.comp:
		"dentro":
			var m := Svg.new()
			m.em(Vector2(1.0, 1.16), 2.0)
			Motivos.desenha(m, e.motivo if e.motivo in SOLIDOS else SOLIDOS[int(e.semente) % 5], Color.WHITE, Color.WHITE, Color.WHITE)
			m.fecha()
			_so_dentro(im, m.imagem(w, h, Capa.FOLHA, false), p[0])
		"inicial":
			var l: String = e.titulo.strip_edges().left(1).to_upper()
			for x in e.titulo.split(" ", false): if x.to_lower() not in Capa.CURTAS:
				l = x.left(1).to_upper()
				break
			var f := "Anton" if e.semente % 3 == 0 else ("AbrilFatface" if e.semente % 3 == 1 else "Ultra")
			var q := Letras.tinta(l, f)
			var esc := minf(1.7 / q.size.x, 1.95 / q.size.y)
			var d := Letras.caminho(l, f, esc, Vector2(1.0, 1.25) - q.get_center() * esc)
			s.pinta(fora + d, p[0], 'fill-rule="evenodd"')
			s.traco(d, c[3], 0.014)
		"metades", "fatias":
			var lg: Array = lugares(e.comp, 9, e.h)
			var q: Array = lg[0]
			for i in range(1, 2 if e.comp == "metades" else 3):
				if i >= e.pers.size(): break
				var outro := Svg.new()
				Fundos.desenha(outro, "liso", [c[0], c[3] if i == 1 else c[1], c[2], c[1]], e.semente + i, e.h)
				var b := outro.imagem(w, h, Capa.FOLHA, false)
				b.convert(Image.FORMAT_RGBA8)
				var g := Capa._pessoa(e.pers[i], [i, q[1] + e.dx, q[2] + e.dy, q[3] * e.zoom, 0, false], w, h, Capa._trato(e.trato, c))
				if e.get("luz", "nenhuma") != "nenhuma" and e.trato not in Capa.CHAPADOS: Luz.banha(g, e.luz, c, Vector2(q[1], q[2]) * k, q[3] * k, -e.lado, e.trato == "pb")
				b.blend_rect(g, tudo, Vector2i.ZERO)
				if e.comp == "metades": im.blit_rect(b, Rect2i(w / 2, 0, w - w / 2, h), Vector2i(w / 2, 0))
				else:
					var y0 := int((q[2] - 0.13) * k) if i == 1 else int((q[2] + 0.2) * k)
					var y1 := int((q[2] + 0.2) * k) if i == 1 else h
					im.blit_rect(b, Rect2i(0, y0, w, y1 - y0), Vector2i(0, y0))
			if e.comp == "metades": s.pinta(Svg.ret(0.992, 0, 0.016, 3), c[2])
			else: for y in [q[2] - 0.13, q[2] + 0.2]: s.pinta(Svg.ret(0, y - 0.008, 2, 0.016), c[2])
		"reflexo":
			var y := int(1.52 * k)
			var b := im.get_region(Rect2i(0, maxi(0, y - (h - y)), w, mini(h - y, y)))
			b.flip_y()
			b.adjust_bcs(0.72, 1.0, 0.8)
			im.blit_rect(b, Rect2i(0, 0, w, b.get_height()), Vector2i(0, y))
			for i in 34:
				var yy := 1.55 + pow(i / 34.0, 1.5) * 1.4
				var x := r.randf_range(-0.2, 1.7)
				s.pinta(Svg.oval(Vector2(x + 0.3, yy), r.randf_range(0.1, 0.55), 0.004 + 0.008 * i / 34.0), Color([c[2], c[0], c[1]][i % 3], 0.4))
			s.pinta(Svg.ret(0, 1.515, 2, 0.01), Color(c[2], 0.6))
		"queda":
			if e.pers.size():
				var g := Svg.new()
				var op: Dictionary = e.pers[0].op.duplicate()
				op.pose = "queda" if Corpo.POSES.has("queda") else "danca"
				op.expr = "medo"
				g.em(Vector2(1.0 + 0.32 * e.lado, 1.72), 0.105, 152.0 * e.lado)
				Corpo.new(g, e.pers[0].f, op).desenha()
				g.fecha()
				var fn := Capa._trato(e.trato, c)
				if fn.is_valid(): g.troca(fn)
				_folha(im, g, w, h)
		"colosso":
			var lt := {"comp": "epico"}
			var d: Dictionary = e.duplicate()
			d.merge(lt, true)
			d.pers = e.pers.slice(1, 3) if e.pers.size() > 1 else e.pers.slice(0, 1)
			Capa._chao(im, d, c, w, h, e.get("luz", "nenhuma"))
		"cerco", "carrossel":
			pass
		"plateia":
			s.pinta(Svg.ret(0.16, 0.28, 1.68, 1.12, 0.02), Color(c[2], 0.15))
			var tela := Svg.new()
			Fundos.desenha(tela, e.fundo, c, e.semente, 1.25)
			var b := tela.imagem(int(1.6 * k), int(1.04 * k), Rect2(0, 0.32, 2.0, 1.3), false)
			b.convert(Image.FORMAT_RGBA8)
			im.blit_rect(b, Rect2i(Vector2i.ZERO, b.get_size()), Vector2i(int(0.2 * k), int(0.32 * k)))
			s.forma(Svg.reta(PackedVector2Array([Vector2(0.2, 1.36), Vector2(1.8, 1.36), Vector2(2.4, 3.0), Vector2(-0.4, 3.0)])), s.linear(Vector2(0, 1.36), Vector2(0, 2.6), [[0.0, Color(c[2], 0.3)], [1.0, Color(c[2], 0.0)]]))
			for fila in 4:
				var y := 1.75 + fila * 0.27
				var e2 := 0.075 + fila * 0.028
				var n := 9 - fila
				for i in n:
					var x := 1.0 + (i - (n - 1) * 0.5) * (2.15 / n) + r.randf_range(-0.02, 0.02)
					var cor: Color = c[0].darkened(0.55 - fila * 0.05)
					s.traco(Svg.curva(PackedVector2Array([Vector2(x - e2 * 0.9, y), Vector2(x - e2 * 0.5, y - e2 * 1.05), Vector2(x + e2 * 0.5, y - e2 * 1.05), Vector2(x + e2 * 0.9, y)])), Color(c[2], 0.35), 0.012)
					s.pinta(Svg.oval(Vector2(x, y), e2 * 0.82, e2 * (1.0 if r.randf() < 0.7 else 1.15)) + Svg.curva(PackedVector2Array([Vector2(x - e2 * 2.0, y + 0.42), Vector2(x - e2 * 1.75, y + e2 * 1.5), Vector2(x, y + e2 * 0.8), Vector2(x + e2 * 1.75, y + e2 * 1.5), Vector2(x + e2 * 2.0, y + 0.42)]), true), cor)
		"jornal":
			s.pinta(fora + Svg.ret(0.45, 1.05, 1.1, 0.95), Color(0, 0, 0, 0), 'fill-rule="evenodd"')
			var orig := im.get_region(Rect2i(int(0.45 * k), int(1.05 * k), int(1.1 * k), int(0.95 * k)))
			var volta := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
			var f := Svg.new()
			var limpo: Dictionary = e.duplicate()
			fundo(volta, limpo, c, w, h)
			Impressao.aplica(orig, "gravura", [Color("211d1a"), Color("6b6256"), Color("ece4d0"), Color("211d1a")], e.semente)
			volta.blit_rect(orig, Rect2i(Vector2i.ZERO, orig.get_size()), Vector2i(int(0.45 * k), int(1.05 * k)))
			im.blit_rect(volta, tudo, Vector2i.ZERO)
			f.traco(Svg.ret(0.45, 1.05, 1.1, 0.95), Color("211d1a"), 0.01)
			_folha(im, f, w, h)
		"ficha_policial":
			s.pinta(Svg.ret(0.36, 1.82, 1.28, 0.36, 0.02), Color("14151a"))
			s.traco(Svg.ret(0.39, 1.85, 1.22, 0.3, 0.015), Color("f2efe6"), 0.008)
			Capa._cabe(s, "N.º %04d" % (int(e.semente) % 9000 + 417), "SpecialElite", 0.17, Vector2(1.0, 2.05), 1.1, Color("f2efe6"))
			s.forma(Svg.ret(0, 2.18, 2, 0.82), Svg.hexa(p[0]))
		"selo":
			var q := Rect2(0.35, 0.36, 1.3, 1.6)
			var furos := fora + Svg.ret(q.position.x, q.position.y, q.size.x, q.size.y)
			s.pinta(furos, p[0].lerp(c[1], 0.35), 'fill-rule="evenodd"')
			s.pinta(Svg.ret(q.position.x - 0.1, q.position.y - 0.1, q.size.x + 0.2, q.size.y + 0.2) + Svg.ret(q.position.x, q.position.y, q.size.x, q.size.y), Color("faf5e8"), 'fill-rule="evenodd"')
			for i in 16: for y in [q.position.y - 0.1, q.end.y + 0.1]: s.pinta(Svg.oval(Vector2(q.position.x - 0.1 + i * 0.1, y), 0.03, 0.03), p[0].lerp(c[1], 0.35))
			for i in 19: for x in [q.position.x - 0.1, q.end.x + 0.1]: s.pinta(Svg.oval(Vector2(x, q.position.y - 0.05 + i * 0.1), 0.03, 0.03), p[0].lerp(c[1], 0.35))
			s.pinta(Letras.caminho("%d,00" % [1 + int(e.semente) % 9], "AbrilFatface", 0.2, Vector2(0.43, 0.57)), Color("faf5e8"))
			for i in 5: s.traco(Svg.curva(PackedVector2Array([Vector2(1.1, 1.66 + i * 0.05), Vector2(1.4, 1.62 + i * 0.05), Vector2(1.7, 1.68 + i * 0.05), Vector2(2.0, 1.63 + i * 0.05)])), Color(c[0], 0.6), 0.012)
			for a in [0.3, 0.24]: s.traco(Svg.oval(Vector2(1.12, 1.76), a, a), Color(c[0], 0.6), 0.012)
			s.pinta(Letras.caminho("CORREIO", "LibreFranklin:wght=700", 0.075, Vector2(1.12, 1.78), 0.5, 0.05), Color(c[0], 0.6))
		"taro":
			s.pinta(fora + _arco(0.17, 0.3, 1.66, 2.0), c[2], 'fill-rule="evenodd"')
			for g in [[0.0, 0.018], [0.045, 0.007]]:
				s.traco(_arco(0.17 - g[0], 0.3 - g[0], 1.66 + g[0] * 2, 2.0 + g[0] * 2), c[0], g[1])
				s.traco(Svg.ret(0.06 + g[0] * 0.6, 0.06 + g[0] * 0.6, 1.88 - g[0] * 1.2, 2.88 - g[0] * 1.2, 0.05), c[0], g[1])
			for x in [0.27, 1.73]:
				s.em(Vector2(x, 0.34), 0.2)
				Motivos.desenha(s, "estrela", c[3], c[2], c[0])
				s.fecha()
			s.pinta(Letras.caminho(ROMANOS[int(e.semente) % 21], "Cinzel:wght=700", 0.15, Vector2(1.0, 0.225), 0.5), c[0])
		"cordel":
			s.pinta(Svg.ret(0, 0, 2, 0.74), p[0])
			for g in [[0.05, 0.022], [0.09, 0.008]]: s.traco(Svg.ret(g[0], g[0], 2.0 - g[0] * 2, 3.0 - g[0] * 2), p[1], g[1])
			s.traco(Svg.reta(PackedVector2Array([Vector2(0.09, 0.76), Vector2(1.91, 0.76)]), false), p[1], 0.014)
		"hq":
			s.pinta(Svg.ret(0.08, 0.08, 0.34, 0.44), Color("fbf7ea"))
			s.traco(Svg.ret(0.08, 0.08, 0.34, 0.44), Color("15151a"), 0.012)
			s.pinta(Letras.caminho("N.º", "LibreFranklin:wght=800", 0.075, Vector2(0.25, 0.17), 0.5), Color("15151a"))
			s.pinta(Letras.caminho(str(1 + int(e.semente) % 60), "Anton", 0.2, Vector2(0.25, 0.37), 0.5), c[3])
			s.pinta(Letras.caminho("10 CENTAVOS", "LibreFranklin:wght=800", 0.042, Vector2(0.25, 0.465), 0.5), Color("15151a"))
			var o := Vector2(1.0 + 0.6 * e.lado, 1.02)
			var v := PackedVector2Array()
			for i in 24: v.append(o + Vector2.from_angle(TAU * i / 24.0) * (0.36 if i % 2 == 0 else 0.25) * Vector2(1.0, 0.82).length() * 0.78)
			s.pinta(Svg.reta(v), Color("ffe23d"))
			s.traco(Svg.reta(v), Color("15151a"), 0.014)
			Capa._cabe(s, ["ZUM!", "TCHAN!", "CRAC!", "UAU!", "VRUM!", "PÁ!"][int(e.semente) % 6], "Bangers", 0.21, o + Vector2(0, 0.07), 0.42, Color("d92626"))
			s.traco(Svg.ret(0.03, 0.03, 1.94, 2.94), Color("15151a"), 0.03)
		"tv":
			var vi := Svg.ret(0.28, 0.5, 1.24, 1.12, 0.16)
			s.pinta(fora + vi, p[0], 'fill-rule="evenodd"')
			for l in [-1.0, 1.0]: s.traco(Svg.reta(PackedVector2Array([Vector2(1.0, 0.36), Vector2(1.0 + l * 0.42, 0.06 if l > 0 else 0.13)]), false), c[0], 0.022)
			for x in [0.42, 1.58]: s.traco(Svg.reta(PackedVector2Array([Vector2(x, 1.78), Vector2(x + signf(x - 1) * 0.1, 2.02)]), false), c[0].lerp(c[1], 0.3), 0.055)
			s.forma(Svg.ret(0.14, 0.34, 1.72, 1.46, 0.12) + vi, s.linear(Vector2(0, 0.34), Vector2(0, 1.8), [[0.0, c[3].lightened(0.1)], [1.0, c[3].darkened(0.35)]]), 1.0, 'fill-rule="evenodd"')
			s.traco(vi, c[0].darkened(0.3), 0.035)
			for y in [0.66, 0.9]: s.pinta(Svg.oval(Vector2(1.69, y), 0.075, 0.075), c[2])
			for y in [0.66, 0.9]: s.traco(Svg.reta(PackedVector2Array([Vector2(1.69, y), Vector2(1.73, y - 0.045)]), false), c[0], 0.014)
			for i in 6: s.pinta(Svg.ret(1.61, 1.16 + i * 0.06, 0.16, 0.022, 0.01), c[0])
			s.forma(Svg.reta(PackedVector2Array([Vector2(0.36, 0.56), Vector2(0.86, 0.56), Vector2(0.5, 1.1), Vector2(0.34, 1.1)])), s.linear(Vector2(0.3, 0.5), Vector2(0.8, 1.1), [[0.0, Color(1, 1, 1, 0.3)], [1.0, Color(1, 1, 1, 0.0)]]))
		"espia":
			var a := PackedVector2Array()
			for i in 33:
				var g := lerpf(PI * 0.68, PI * 2.32, i / 32.0)
				a.append(Vector2(1.0, 0.98) + Vector2(cos(g), sin(g)) * 0.6)
			a.append(Vector2(1.44, 2.12))
			a.append(Vector2(0.56, 2.12))
			var d := Svg.reta(a)
			s.forma(fora + d, s.radial(Vector2(1.0, 1.1), 1.8, [[0.0, c[0].darkened(0.1)], [1.0, c[0].darkened(0.6)]]), 1.0, 'fill-rule="evenodd"')
			for g in [[0.12, 0.12], [0.07, 0.22], [0.025, 0.9]]: s.traco(d, Color(c[3].lerp(c[2], 0.3), g[1]), g[0])
		"binoculo":
			var d := Svg.oval(Vector2(0.56, 1.05), 0.52, 0.52)
			var d2 := Svg.oval(Vector2(1.46, 1.05), 0.52, 0.52)
			s.pinta(fora + d + d2, c[0].darkened(0.5), 'fill-rule="evenodd"')
			for q in [d, d2]: for g in [[0.09, 0.2], [0.03, 0.8]]: s.traco(q, Color(c[2], g[1]), g[0])
			for x in [0.56, 1.46]: s.traco(Svg.reta(PackedVector2Array([Vector2(x - 0.1, 1.42), Vector2(x + 0.1, 1.42)]), false) + Svg.reta(PackedVector2Array([Vector2(x, 1.4), Vector2(x, 1.52)]), false), Color(c[2], 0.6), 0.008)
		"vhs":
			s.pinta(Svg.ret(-0.05, -0.05, 0.29, 3.1), c[3])
			s.pinta(Svg.ret(0.24, -0.05, 0.018, 3.1), Color(0, 0, 0, 0.4))
			for i in 4: s.pinta(Svg.ret(-0.05, 0.12 + i * 0.05, 0.29, 0.025), [c[2], c[1], c[0], c[2]][i])
			var tx: String = e.titulo.to_upper()
			var tam := minf(0.17, 2.0 / maxf(Letras.largura(tx, "BebasNeue", 1.0), 0.1))
			s.pinta(Letras.caminho(tx, "BebasNeue", tam, Vector2.ZERO, 0.5), c[0] if c[3].get_luminance() > 0.35 else c[2], 'transform="translate(%s) rotate(-90)"' % Svg.pt(Vector2(0.12 + tam * 0.34, 1.55)))
			s.pinta(Letras.caminho("VHS", "Michroma", 0.075, Vector2(0.115, 2.88), 0.5), c[0] if c[3].get_luminance() > 0.35 else c[2])
			s.em(Vector2(1.7, 0.42), 1.0, 12.0)
			s.pinta(Svg.oval(Vector2.ZERO, 0.21, 0.21), Color("ffe03a"))
			s.pinta(Letras.caminho("LANÇAMENTO", "Anton", 0.068, Vector2(0, -0.02), 0.5), Color("c4161c"))
			s.pinta(Letras.caminho("DEVOLVA REBOBINADA", "LibreFranklin:wght=800", 0.027, Vector2(0, 0.05), 0.5), Color("1a1a1a"))
			s.fecha()
			for i in 5: s.traco(Svg.reta(PackedVector2Array([Vector2(r.randf_range(0.3, 2.0), 0.0), Vector2(r.randf_range(0.3, 2.0), 3.0)]), false), Color(1, 1, 1, 0.05), 0.05)
		"cabeca":
			s.em(Vector2(1.0 + e.dx, 0.72 + e.dy), 1.0)
			Motivos.desenha(s, e.motivo if e.motivo != "" else "borboleta", c[3], p[0] if p[0].get_luminance() > 0.4 else c[2], p[1])
			s.fecha()
		"mascarado":
			for x in ([1.0] if e.motivo in ["olho", "raio", "lua", "corvo", "borboleta", "peixe"] else [0.74, 1.26]):
				s.em(Vector2(x + e.dx, 1.04 + e.dy), 0.62 if x != 1.0 else 1.3)
				Motivos.desenha(s, e.motivo if e.motivo != "" else "estrela", c[3], c[2], c[0])
				s.fecha()
		"repete":
			var f: String = e.fonte
			var cx := Letras.tinta(e.titulo.to_upper(), f)
			var esc := minf(1.86 / cx.size.x, 0.3 / cx.size.y)
			var y := -0.1
			while y < 3.1:
				var a := Rect2(0, y, 2, cx.size.y * esc)
				if not a.grow(0.02).intersects(Rect2(0, t.caixa.position.y, 2, t.caixa.size.y)): s.traco(Letras.caminho(e.titulo.to_upper(), f, esc, Vector2(1.0 - cx.get_center().x * esc, y - cx.position.y * esc)), Color(p[1], 0.55), 0.007)
				y += cx.size.y * esc + 0.07
		"alvo":
			if e.pers.size():
				var g := Capa._pessoa(e.pers[0], [0, 1.0, 1.15 - 6.0 * 0.075, 0.075, 0, true], w, h, func(_x: Color) -> Color: return c[0].darkened(0.45))
				im.blend_rect(g, tudo, Vector2i.ZERO)
	_folha(im, s, w, h)
