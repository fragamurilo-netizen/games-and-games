class_name Postal
extends RefCounted
## Cartões-postais dos lugares do mundo, em estilo de cartaz de turismo. Folha de 3 por 2 unidades, horizonte perto de 1,3.

const FOLHA := Rect2(0, 0, 3, 2)
## Céu do alto, céu de baixo, sombra, claro, destaque
const TONS := {"dia": ["3f8fc4", "cfe8ee", "23424f", "fff4dc", "e8843c"], "tarde": ["d9683f", "ffd79a", "4a2435", "fff0cf", "f2b13c"], "noite": ["131c3f", "4a4f8a", "0c1226", "f5e6b8", "ffb84a"],
	"nevoa": ["7f9aa3", "e3e8e0", "2c4147", "f7f5ea", "cf6a3c"], "aurora": ["0d1b36", "2b5f74", "0a1424", "e8f4f4", "57e0a8"], "ouro": ["e79a3c", "fff0c0", "5a3320", "fff7e2", "c9482c"]}
const LUGARES := {"la": "tarde", "ny": "tarde", "monument": "ouro", "orleans": "noite", "havai": "tarde", "vancouver": "dia", "londres": "nevoa", "highlands": "nevoa", "irlanda": "dia", "paris": "tarde", "riviera": "dia",
	"roma": "ouro", "veneza": "tarde", "matera": "ouro", "berlim": "noite", "viena": "tarde", "almeria": "ouro", "barcelona": "dia", "lisboa": "dia", "praga": "tarde", "budapeste": "noite", "transilvania": "noite",
	"moscou": "noite", "islandia": "aurora", "fiordes": "dia", "santorini": "dia", "istambul": "tarde", "gize": "ouro", "ouarzazate": "ouro", "cabo": "dia", "savana": "tarde", "petra": "ouro", "dubai": "tarde",
	"poa": "tarde", "chennai": "dia", "hyderabad": "ouro", "lagos": "tarde", "mumbai": "ouro", "rajastao": "tarde", "himalaia": "dia", "hengdian": "tarde", "xangai": "noite", "hongkong": "noite", "toquio": "tarde", "quioto": "ouro", "seul": "noite", "bangkok": "tarde", "phiphi": "dia",
	"halong": "nevoa", "sydney": "dia", "outback": "tarde", "queenstown": "dia", "mexico": "ouro", "yucatan": "dia", "havana": "dia", "cartagena": "tarde", "machu": "nevoa", "buenosaires": "tarde", "patagonia": "dia",
	"atacama": "noite", "rio": "tarde", "saopaulo": "noite", "salvador": "dia", "amazonia": "nevoa", "sertao": "ouro", "lencois": "dia", "ouropreto": "nevoa",
	"locarno": "noite", "karlovy": "dia", "sansebastian": "dia", "mardelplata": "dia", "sitges": "tarde", "ouagadougou": "ouro", "roterda": "nevoa", "gramado": "dia", "toronto": "noite", "brasilia": "tarde", "sundance": "dia", "busan": "noite"}
## A cidade de cada festival, quando o nome não é o mesmo.
const FESTIVAIS := {"cannes": "riviera", "fespaco": "ouagadougou", "mostrasp": "saopaulo", "riofest": "rio", "tribeca": "ny"}
## Ano em que o marco do cartão ficou pronto. Antes disso o lugar aparece sem ele.
const DESDE := {"dubai": 2009, "xangai": 1995, "hongkong": 1990, "saopaulo": 2008, "toquio": 1958, "sydney": 1973, "berlim": 1969, "seul": 1975, "toronto": 1976, "busan": 2003, "rio": 1931, "ny": 1931, "buenosaires": 1936,
	"roterda": 1996, "brasilia": 1960, "lisboa": 1966, "vancouver": 1985, "paris": 1889, "barcelona": 1930, "londres": 1912, "viena": 1897, "havana": 1950, "salvador": 1930, "cannes": 1920, "locarno": 1946, "ouagadougou": 1987}
## Onde está o marco na folha, para o corte em pé das capas.
const FOCO := {"ny": 1.6, "orleans": 1.5, "havai": 1.8, "londres": 1.15, "irlanda": 2.0, "paris": 1.35, "riviera": 2.0, "roma": 1.55, "veneza": 1.75, "berlim": 1.35, "viena": 1.75, "barcelona": 1.45, "lisboa": 1.6, "praga": 1.3, "santorini": 1.95,
	"istambul": 1.7, "gize": 1.5, "savana": 1.6, "dubai": 1.7, "rajastao": 1.4, "himalaia": 1.8, "xangai": 1.75, "toquio": 1.45, "sydney": 1.2, "outback": 1.4, "rio": 1.95, "saopaulo": 1.9, "salvador": 2.0, "sertao": 2.0, "machu": 1.9, "cartagena": 1.4,
	"amazonia": 2.0, "ouropreto": 1.35, "queenstown": 1.5, "atacama": 1.75, "highlands": 1.45, "phiphi": 1.5}
const CASAS := ["e8b04a", "d9674a", "6fa7a0", "f0dcb8", "c98a9a", "8fb3cf", "e9c9a0", "b9c98a"]

var s: Svg
var c: Array
var r := RandomNumberGenerator.new()
var novo := true          ## o marco já existe


static func textura(id: String, w: int, ano := 2027) -> ImageTexture:
	var tem := existe(id, ano)
	return Fabrica.textura("postal|%s|%d|%s" % [id, w, tem], func() -> Image:
		var o := Svg.new()
		desenha(o, id, tem)
		return o.imagem(w, int(round(w * 2.0 / 3.0)), FOLHA))


static func existe(id: String, ano: int) -> bool:
	return ano >= int(DESDE.get(id, 0))


static func no(id: String, w := 240.0, ano := 2027) -> TextureRect:
	var t := TextureRect.new()
	t.texture = textura(id, int(w * 1.4), ano)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.custom_minimum_size = Vector2(w, w * 2.0 / 3.0)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func desenha(o: Svg, id: String, tem := true) -> void:
	var p := Postal.new()
	p.novo = tem
	p.s = o
	p.c = TONS[LUGARES.get(id, "dia")].map(func(x): return Color(x))
	p.r.seed = hash("postal" + id)
	p._ceu()
	p._lugar(id)


# ---------------------------------------------------------------- ferramentas

## Polígono escrito em texto: "x,y x,y x,y".
func _p(t: String, cor: Color, dx := 0.0, dy := 0.0, k := 1.0) -> void:
	var v := PackedVector2Array()
	for q in t.split(" ", false): v.append(Vector2(float(q.get_slice(",", 0)) * k + dx, float(q.get_slice(",", 1)) * k + dy))
	s.pinta(Svg.reta(v), cor)


## Perfil espelhado: pares "meia largura,altura" da base para o topo. A metade direita ganha sombra.
func _perfil(x: float, y: float, k: float, t: String, cor: Color, sombra := 0.22) -> void:
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	for q in t.split(" ", false):
		var v := Vector2(float(q.get_slice(",", 0)), float(q.get_slice(",", 1))) * k
		a.append(Vector2(x + v.x, y - v.y))
		b.append(Vector2(x - v.x, y - v.y))
	b.reverse()
	s.pinta(Svg.reta(a + b), cor)
	if sombra > 0.0:
		a.append(Vector2(x, a[-1].y))
		a.append(Vector2(x, y))
		s.pinta(Svg.reta(a), Color(c[2], sombra))


func _ret(x: float, y: float, w: float, h: float, cor: Color) -> void:
	s.pinta(Svg.ret(x, y, w, h), cor)


func _traco(t: String, cor: Color, l := 0.02) -> void:
	var v := PackedVector2Array()
	for q in t.split(" ", false): v.append(Vector2(float(q.get_slice(",", 0)), float(q.get_slice(",", 1))))
	s.traco(Svg.reta(v, false), cor, l)


func _longe(k: float) -> Color:
	return c[2].lerp(c[1], k)


func _ceu() -> void:
	s.forma(Svg.ret(-0.1, -0.1, 3.2, 2.2), s.linear(Vector2(0, 0), Vector2(0, 1.45), [[0.0, c[0]], [1.0, c[1]]]))


func _astro(x: float, y: float, t := 0.24) -> void:
	s.borrao(Vector2(x, y), t * 2.6, t * 2.6, Color(c[3], 0.5))
	s.pinta(Svg.oval(Vector2(x, y), t, t), c[3])


func _estrelas(n := 60) -> void:
	for i in n: s.pinta(Svg.oval(Vector2(r.randf() * 3, r.randf() * 1.1), 0.006 + r.randf() * 0.007, 0.006 + r.randf() * 0.007), Color(c[3], r.randf_range(0.3, 0.95)))


func _nuvens(n := 3) -> void:
	for i in n:
		var o := Vector2(r.randf() * 3, r.randf_range(0.15, 0.6))
		var t := r.randf_range(0.6, 1.1)
		var d := ""
		for k in 5: d += Svg.oval(o + Vector2((k - 2) * 0.13 * t, -0.03 * (2 - absi(k - 2)) * t), 0.12 * t, (0.045 + 0.022 * (2 - absi(k - 2))) * t)
		s.pinta(d, Color(c[3], 0.72))


func _serra(y: float, alt: float, n: int, cor: Color, neve := 0.0, agudo := true) -> void:
	var v := PackedVector2Array([Vector2(-0.2, 2.1), Vector2(-0.2, y)])
	var picos := []
	for i in n * 2 + 1:
		var x := -0.2 + 3.4 * i / (n * 2.0)
		var h := y - (alt * r.randf_range(0.55, 1.0) if i % 2 else alt * r.randf_range(0.0, 0.3))
		if i % 2: picos.append(Vector2(x, h))
		v.append(Vector2(x, h))
	v.append(Vector2(3.2, y))
	v.append(Vector2(3.2, 2.1))
	s.pinta(Svg.reta(v) if agudo else Svg.curva(v, true, 0.2), cor)
	if neve > 0.0:
		for p in picos:
			var t: float = alt * neve
			var w: float = t * 0.62
			s.pinta(Svg.reta(PackedVector2Array([p, p + Vector2(w * 0.8, t * 0.72), p + Vector2(w * 0.35, t * 0.55), p + Vector2(w * 0.05, t * 0.9), p + Vector2(-w * 0.3, t * 0.55), p + Vector2(-w * 0.75, t * 0.8)])), c[3])


func _mar(y := 1.4, cor := Color.TRANSPARENT, brilho := 1.5) -> void:
	var k: Color = cor if cor.a > 0.0 else c[0].lerp(c[2], 0.35)
	s.forma(Svg.ret(-0.1, y, 3.2, 2.1 - y), s.linear(Vector2(0, y), Vector2(0, 2), [[0.0, k.lerp(c[1], 0.4)], [1.0, k.darkened(0.2)]]))
	for i in 46:
		var q := r.randf()
		var yy := y + 0.02 + q * (1.98 - y)
		var x := brilho + r.randfn(0, 0.12 + q * 0.3) if i % 2 else r.randf() * 3
		_ret(x, yy, 0.06 + q * 0.2, 0.007 + q * 0.008, Color(c[3], 0.6 if i % 2 else 0.25))


func _chao(y: float, cor: Color, onda := 0.05) -> void:
	s.pinta(Svg.curva(PackedVector2Array([Vector2(-0.2, 2.2), Vector2(-0.2, 2.2), Vector2(-0.2, y), Vector2(0.6, y - onda), Vector2(1.5, y + onda * 0.4), Vector2(2.4, y - onda), Vector2(3.2, y), Vector2(3.2, 2.2), Vector2(3.2, 2.2)]), true), cor)


func _predios(y: float, alt: float, cor: Color, luz := 0.25, larg := 0.2) -> void:
	if not novo: alt *= 0.55
	var x := -0.05
	while x < 3.05:
		var w := larg * r.randf_range(0.6, 1.3)
		var a := alt * r.randf_range(0.3, 1.0)
		_ret(x, y - a, w + 0.005, 2.1 - y + a, cor)
		if r.randf() < 0.25: _ret(x + w * 0.5, y - a - 0.12, 0.012, 0.13, cor)
		_janelas(x + 0.025, y - a + 0.05, w - 0.04, a - 0.05, luz)
		x += w


func _janelas(x: float, y: float, w: float, h: float, dens: float, cor := Color.TRANSPARENT, pw := 0.02, ph := 0.03, passo := Vector2(0.042, 0.062)) -> void:
	var d := ""
	var yy := y
	while yy < y + h:
		var xx := x
		while xx < x + w - pw:
			if r.randf() < dens: d += Svg.ret(xx, yy, pw, ph)
			xx += passo.x
		yy += passo.y
	if d: s.pinta(d, cor if cor.a > 0.0 else Color(c[4], 0.85))


## Casinhas coloridas em degraus: de y0 (alto) a y1 (baixo).
func _casario(x0: float, x1: float, y0: float, y1: float, fileiras: int, cores: Array, telha := Color("b5523a"), curva := 0.0, t := 0.2) -> void:
	for l in fileiras:
		var y := lerpf(y0, y1, l / maxf(1.0, fileiras - 1.0))
		var x := x0 + r.randf() * 0.06 - 0.03 * l
		while x < x1:
			var w := t * r.randf_range(0.7, 1.2)
			var h := t * r.randf_range(0.8, 1.3)
			var m := (x0 + x1) * 0.5
			var yy := y + curva * absf(x + w * 0.5 - m) * absf(x + w * 0.5 - m)
			var k: Color = Color(cores[r.randi() % cores.size()]).lerp(c[1], 0.12)
			_ret(x, yy - h, w, h + 0.7, k)
			_ret(x + w * 0.72, yy - h, w * 0.28, h + 0.7, Color(c[2], 0.16))
			if telha.a > 0.0: s.pinta(Svg.reta(PackedVector2Array([Vector2(x - 0.012, yy - h), Vector2(x + w * 0.2, yy - h - t * 0.3), Vector2(x + w * 0.8, yy - h - t * 0.3), Vector2(x + w + 0.012, yy - h)])), telha.lerp(c[2], r.randf() * 0.2))
			for j in 2: _ret(x + w * (0.18 + j * 0.42), yy - h * 0.72, w * 0.17, h * 0.3, Color(c[2], 0.75) if r.randf() < 0.7 else c[4])
			x += w


func _palmeira(x: float, y: float, t: float, inc := 0.1, cor := Color.TRANSPARENT) -> void:
	var k: Color = cor if cor.a > 0.0 else c[2]
	var topo := Vector2(x + inc * t, y - t)
	s.traco(Svg.curva(PackedVector2Array([Vector2(x, y), Vector2(x + inc * t * 0.25, y - t * 0.5), topo])), k, t * 0.045)
	for a in [-2.9, -2.4, -1.75, -1.2, -0.7, -0.2, 0.15, 3.3]:
		var d := Vector2.from_angle(a) * t * 0.42
		s.pinta(Svg.curva(PackedVector2Array([topo, topo, topo + d * 0.55 - Vector2(0, t * 0.09), topo + d + Vector2(0, t * 0.1), topo + d + Vector2(0, t * 0.1), topo + d * 0.5 - Vector2(0, t * 0.015)]), true), k)


func _pinheiro(x: float, y: float, t: float, cor: Color) -> void:
	for i in 4: _perfil(x, y - t * (0.08 + i * 0.2), t, "%f,0 0,0.4" % (0.24 - i * 0.045), cor, 0.0)
	_ret(x - t * 0.02, y - t * 0.1, t * 0.04, t * 0.12, cor)


func _barco(x: float, y: float, k: float, cor: Color, vela: Color) -> void:
	_p("-0.3,0 0.32,0 0.22,0.12 -0.22,0.12", cor, x, y, k)
	_p("0,-0.62 0,-0.04 -0.24,-0.04", vela, x, y, k)
	_p("0.03,-0.5 0.03,-0.04 0.2,-0.04", vela.darkened(0.12), x, y, k)


func _arcos(x: float, y: float, w: float, h: float, n: int, cor: Color, cheio := 0.6) -> void:
	var d := ""
	var p := w / n
	for i in n:
		var a := x + p * (i + 0.5)
		var m := p * cheio * 0.5
		d += Svg.ret(a - m, y - h + m, m * 2, h - m) + Svg.oval(Vector2(a, y - h + m), m, m)
	s.pinta(d, cor)


## Morro de calcário que sai do mar.
func _rocha(x: float, y: float, w: float, h: float, cor: Color) -> void:
	s.pinta(Svg.curva(PackedVector2Array([Vector2(x - w, y + 0.02), Vector2(x - w, y + 0.02), Vector2(x - w * 0.92, y - h * 0.5), Vector2(x - w * 0.5, y - h * 0.93), Vector2(x + w * 0.1, y - h), Vector2(x + w * 0.65, y - h * 0.8), Vector2(x + w * 0.95, y - h * 0.4), Vector2(x + w, y + 0.02), Vector2(x + w, y + 0.02)]), true), cor)
	s.pinta(Svg.curva(PackedVector2Array([Vector2(x + w * 0.1, y - h), Vector2(x + w * 0.65, y - h * 0.8), Vector2(x + w * 0.95, y - h * 0.4), Vector2(x + w, y + 0.02), Vector2(x + w, y + 0.02), Vector2(x + w * 0.35, y + 0.02), Vector2(x + w * 0.35, y + 0.02), Vector2(x + w * 0.3, y - h * 0.5)]), true), Color(c[2], 0.35))


func _telhado(x: float, y: float, w: float, h: float, cor: Color) -> void:
	s.pinta(Svg.curva(PackedVector2Array([Vector2(x - w * 0.62, y - h * 0.15), Vector2(x - w * 0.62, y - h * 0.15), Vector2(x - w * 0.42, y - h * 0.3), Vector2(x - w * 0.3, y - h), Vector2(x - w * 0.3, y - h), Vector2(x + w * 0.3, y - h), Vector2(x + w * 0.3, y - h), Vector2(x + w * 0.42, y - h * 0.3), Vector2(x + w * 0.62, y - h * 0.15), Vector2(x + w * 0.62, y - h * 0.15), Vector2(x + w * 0.5, y), Vector2(x + w * 0.5, y), Vector2(x - w * 0.5, y), Vector2(x - w * 0.5, y)]), true), cor)


func _cacto(x: float, y: float, t: float, cor: Color) -> void:
	var a := t * 0.13
	s.traco(Svg.reta(PackedVector2Array([Vector2(x, y), Vector2(x, y - t)]), false), cor, a, 'stroke-linecap="round"')
	s.traco(Svg.reta(PackedVector2Array([Vector2(x, y - t * 0.4), Vector2(x + t * 0.28, y - t * 0.45), Vector2(x + t * 0.28, y - t * 0.8)]), false), cor, a * 0.8, 'stroke-linecap="round" stroke-linejoin="round"')
	s.traco(Svg.reta(PackedVector2Array([Vector2(x, y - t * 0.3), Vector2(x - t * 0.25, y - t * 0.35), Vector2(x - t * 0.25, y - t * 0.62)]), false), cor, a * 0.8, 'stroke-linecap="round" stroke-linejoin="round"')


func _cupula(x: float, y: float, w: float, cor: Color, alt := 1.0) -> void:
	_perfil(x, y, w, "0.5,0 0.5,%f 0.42,%f 0.28,%f 0.1,%f 0.02,%f 0.02,%f 0,%f" % [0.12 * alt, 0.32 * alt, 0.48 * alt, 0.57 * alt, 0.6 * alt, 0.76 * alt, 0.78 * alt], cor)


func _bulbo(x: float, y: float, w: float, cor: Color, risca: Color) -> void:
	_perfil(x, y, w, "0.36,0 0.5,0.18 0.52,0.36 0.4,0.58 0.18,0.8 0.05,0.98 0.02,1.2 0,1.22", cor)
	for i in 3: s.traco(Svg.curva(PackedVector2Array([Vector2(x - w * (0.4 - i * 0.02), y - w * (0.16 + i * 0.18)), Vector2(x, y - w * (0.3 + i * 0.18)), Vector2(x + w * (0.4 - i * 0.02), y - w * (0.42 + i * 0.12))])), risca, w * 0.06)


# ---------------------------------------------------------------- lugares

func _lugar(id: String) -> void:
	var pedra: Color = c[3].lerp(c[4], 0.25)
	var verde := Color("4f7a4a").lerp(c[1], 0.12)
	var mata := Color("2f5a41").lerp(c[2], 0.2)
	match id:
		"la":
			_astro(2.2, 0.95, 0.3)
			_serra(1.35, 0.55, 3, _longe(0.42), 0.0, false)
			for i in 9: _ret(0.62 + i * 0.105, 0.98 - 0.02 * sin(i * 1.4), 0.06, 0.12, c[3])
			_predios(1.55, 0.35, _longe(0.22), 0.35)
			_chao(1.72, c[2])
			for i in 6: _palmeira(0.2 + i * 0.52, 1.95, 0.95 + 0.25 * (i % 3), 0.08 * (1 if i % 2 else -1))
		"ny":
			_astro(0.7, 0.8, 0.26)
			_predios(1.45, 0.75, _longe(0.55), 0.1, 0.16)
			if novo:
				_perfil(1.75, 1.6, 1.0, "0.26,0 0.26,0.5 0.19,0.5 0.19,0.85 0.13,0.85 0.13,1.05 0.07,1.05 0.07,1.14 0.02,1.2 0.012,1.45 0,1.46", _longe(0.18))
				_janelas(1.6, 0.8, 0.3, 0.7, 0.6)
			_predios(1.62, 0.6, _longe(0.12), 0.35, 0.19)
			_mar(1.72, c[2].lerp(c[0], 0.3), 0.7)
			for x in [0.35, 2.75]: _perfil(x, 1.85, 1.0, "0.13,0 0.11,0.75 0.13,0.75 0.13,0.82 0,0.82", Color("8a5a48"))
			for x in [0.35, 2.75]: _arcos(x - 0.09, 1.62, 0.18, 0.42, 2, c[1])
			_ret(-0.1, 1.62, 3.2, 0.05, c[2])
			s.traco(Svg.curva(PackedVector2Array([Vector2(-0.4, 1.5), Vector2(0.35, 1.05), Vector2(1.0, 1.45), Vector2(1.55, 1.58), Vector2(2.1, 1.45), Vector2(2.75, 1.05), Vector2(3.3, 1.4)])), c[2], 0.022)
			for i in 22: _ret(0.45 + i * 0.1, 1.05 + 0.53 * (1.0 - pow(absf(i * 0.1 - 1.1) / 1.2, 2.0)), 0.006, 0.6 - 0.53 * (1.0 - pow(absf(i * 0.1 - 1.1) / 1.2, 2.0)), c[2])
		"monument":
			_nuvens(3)
			_chao(1.32, _longe(0.5), 0.01)
			for q in [[0.55, 0.9, 1.0], [1.65, 0.7, 0.8], [2.5, 1.0, 0.95]]:
				_perfil(q[0], 1.42, q[1], "0.62,0 0.36,0.3 0.3,0.32 0.28,0.86 0.22,0.9 0.2,0.96 0,0.97", Color("b5492e"), 0.3)
				for i in 5: _ret(q[0] - 0.22 * q[1] + i * 0.1 * q[1], 1.42 - 0.84 * q[1], 0.012, 0.5 * q[1], Color("8a3322"))
			_chao(1.45, Color("d9773f"), 0.03)
			_p("1.35,2 1.47,1.45 1.5,1.45 1.95,2", c[2])
			_p("1.6,2 1.485,1.47 1.49,1.47 1.66,2", c[3])
			for i in 14: s.pinta(Svg.oval(Vector2(r.randf() * 3, r.randf_range(1.55, 1.95)), 0.05, 0.022), Color(verde, 0.9))
		"orleans":
			_estrelas()
			_astro(2.5, 0.4, 0.14)
			for i in 3:
				var x := 0.05 + i * 0.98
				var k := Color(["c2603f", "d8a553", "5f8a86"][i])
				_ret(x, 0.5 + 0.1 * (i % 2), 0.96, 1.4, k)
				for a in 2:
					var y := 1.08 + a * 0.52
					_arcos(x + 0.04, y, 0.88, 0.34, 4, c[4] if (i + a) % 2 else c[2], 0.42)
					_ret(x - 0.03, y, 1.02, 0.035, c[2])
					_ret(x - 0.03, y - 0.17, 1.02, 0.02, c[2])
					for q in 17: _ret(x + q * 0.058, y - 0.16, 0.009, 0.16, c[2])
					for q in 4: s.traco(Svg.curva(PackedVector2Array([Vector2(x + q * 0.25, y - 0.42), Vector2(x + 0.12 + q * 0.25, y - 0.5), Vector2(x + 0.25 + q * 0.25, y - 0.42)])), c[2], 0.02)
					for q in 5: _ret(x + q * 0.245, y - 0.5, 0.018, 0.5, c[2])
			_ret(-0.1, 1.72, 3.2, 0.4, c[2])
			for x in [0.5, 1.5, 2.5]: s.borrao(Vector2(x, 1.74), 0.4, 0.07, Color(c[4], 0.55))
		"havai":
			_astro(0.8, 0.95, 0.32)
			_perfil(2.05, 1.42, 1.5, "0.85,0 0.5,0.24 0.24,0.5 0.12,0.6 0.05,0.57 0,0.57", _longe(0.35), 0.3)
			_mar(1.4, Color("3f8f98"), 0.8)
			for i in 3: s.traco(Svg.curva(PackedVector2Array([Vector2(-0.1, 1.72 + i * 0.05), Vector2(0.8, 1.66 + i * 0.06), Vector2(1.7, 1.74 + i * 0.05), Vector2(3.1, 1.66 + i * 0.07)])), Color(c[3], 0.8 - i * 0.2), 0.025)
			_chao(1.88, Color("f0cf92"))
			_palmeira(0.25, 2.0, 1.45, 0.22)
			_palmeira(0.5, 2.0, 1.1, 0.42)
			_palmeira(2.8, 2.0, 1.25, -0.25)
		"vancouver":
			_nuvens(2)
			_serra(1.25, 0.75, 4, _longe(0.5), 0.35)
			_serra(1.35, 0.4, 5, mata.lerp(c[1], 0.25))
			_predios(1.5, 0.62, Color("6fb0b8"), 0.6, 0.15)
			_mar(1.55)
			for i in 9: _pinheiro(0.05 + i * 0.36 + r.randf() * 0.1, 2.02, r.randf_range(0.4, 0.75), mata.darkened(0.25))
		"londres":
			_nuvens(4)
			_predios(1.45, 0.4, _longe(0.62), 0.0)
			_ret(1.25, 1.02, 1.9, 0.6, _longe(0.3))
			for i in 9: _perfil(1.32 + i * 0.22, 1.04, 0.3, "0.12,0 0.12,0.22 0,0.62", _longe(0.3), 0.0)
			_arcos(1.27, 1.5, 1.85, 0.34, 14, c[4], 0.45)
			_perfil(0.85, 1.62, 1.0, "0.17,0 0.17,0.98 0.2,1.0 0.2,1.3 0.16,1.32 0.13,1.42 0.09,1.44 0.02,1.56 0,1.6", Color("c79a5a").lerp(c[2], 0.15), 0.3)
			s.pinta(Svg.oval(Vector2(0.85, 0.47), 0.125, 0.125), c[3])
			_traco("0.85,0.4 0.85,0.47 0.91,0.5", c[2], 0.018)
			for i in 3: _ret(0.72 + i * 0.1, 0.72, 0.03, 0.78, Color(c[2], 0.4))
			_ret(-0.1, 1.55, 3.2, 0.5, c[2])
			_ret(1.45, 1.45, 0.72, 0.36, Color("c8302a"))
			for l in 2: for i in 5: _ret(1.5 + i * 0.135, 1.49 + l * 0.15, 0.1, 0.08, c[3])
			for x in [1.6, 2.02]: s.pinta(Svg.oval(Vector2(x, 1.82), 0.055, 0.055), Color.BLACK)
		"highlands", "transilvania":
			var frio := id == "highlands"
			if frio: _nuvens(4)
			else:
				_estrelas()
				_astro(2.2, 0.5, 0.3)
			_serra(1.35, 0.7, 4, _longe(0.55), 0.0, not frio)
			_serra(1.45, 0.45, 3, (verde if frio else mata).lerp(c[1], 0.3), 0.0, not frio)
			if frio: _mar(1.5, Color("5f8790"), 1.2)
			var x := 1.3
			var y := 1.5 if frio else 1.05
			if not frio: _p("0.4,2 0.85,1.25 1.05,1.0 1.75,1.0 2.0,1.4 2.4,2", c[2])
			else: s.pinta(Svg.curva(PackedVector2Array([Vector2(0.6, 1.62), Vector2(0.9, 1.5), Vector2(1.4, 1.46), Vector2(1.9, 1.52), Vector2(2.15, 1.62)]), true), verde.darkened(0.25))
			var m: Color = c[2].lerp(c[3], 0.35 if frio else 0.12)
			for q in [[-0.22, 0.13, 0.5], [0.0, 0.2, 0.62], [0.24, 0.15, 0.42], [0.42, 0.1, 0.55]]:
				_ret(x + q[0] - q[1] * 0.5, y - q[2], q[1], q[2] + 0.04, m)
				if frio: for i in 3: _ret(x + q[0] - q[1] * 0.5 + i * q[1] * 0.4, y - q[2] - 0.05, q[1] * 0.2, 0.06, m)
				else: _perfil(x + q[0], y - q[2], q[1], "0.62,0 0,1.9", Color("6b2f3a"))
				_ret(x + q[0] - 0.018, y - q[2] + 0.12, 0.036, 0.07, c[4])
			_ret(x - 0.3, y - 0.26, 0.8, 0.3, m)
			if frio: _arcos(1.85, 1.62, 0.9, 0.13, 4, Color(c[2], 0.0), 0.7)
			if frio: _ret(1.85, 1.5, 1.2, 0.035, m)
			if frio: _arcos(1.85, 1.64, 1.2, 0.12, 6, m, 0.25)
			_chao(1.86, (verde if frio else mata).darkened(0.35))
			for i in 8: _pinheiro(r.randf() * 3, 2.05, r.randf_range(0.25, 0.6), c[2])
		"irlanda":
			_nuvens(3)
			_mar(1.3, Color("2f7f96"), 0.8)
			for i in 4:
				var x := 3.1 - i * 0.55
				var y := 0.78 + i * 0.17
				s.pinta(Svg.curva(PackedVector2Array([Vector2(3.2, 2.1), Vector2(3.2, 2.1), Vector2(3.2, y - 0.03), Vector2(x, y), Vector2(x - 0.55, y + 0.05), Vector2(x - 0.6, y + 0.09), Vector2(x - 0.52, y + 0.5), Vector2(x - 0.6, 1.72 + i * 0.09), Vector2(x - 0.6, 2.1), Vector2(x - 0.6, 2.1)]), true), Color("7a6a55").lerp(c[1], 0.35 - i * 0.1))
				for j in 4: _ret(x - 0.54, y + 0.2 + j * 0.16, 0.9, 0.012, Color(c[2], 0.25))
				s.pinta(Svg.curva(PackedVector2Array([Vector2(3.2, y + 0.06), Vector2(3.2, y - 0.03), Vector2(x, y), Vector2(x - 0.55, y + 0.05), Vector2(x - 0.6, y + 0.1), Vector2(x, y + 0.08)]), true), Color("6fae4e").lerp(c[1], 0.3 - i * 0.09))
			_perfil(2.75, 0.76, 0.32, "0.24,0 0.2,0.62 0.26,0.62 0.26,0.74 0.18,0.74 0.18,0.92 0,1.05", c[3])
		"paris":
			_astro(2.2, 0.85, 0.28)
			_casario(-0.05, 3.05, 1.5, 1.5, 1, ["f0dcb8", "e9c9a0"], Color("5b6a78"), 0.0, 0.26)
			if novo:
				var f: Color = c[2].lerp(Color("6b4a35"), 0.4)
				_perfil(1.35, 1.72, 1.0, "0.46,0 0.3,0.38 0.19,0.72 0.1,1.1 0.055,1.42 0.05,1.46 0.02,1.48 0.01,1.62 0,1.63", f, 0.15)
				s.pinta(Svg.oval(Vector2(1.35, 1.74), 0.26, 0.32), c[1].lerp(Color("e9c9a0"), 0.5))
				_p("1.35,1.28 1.44,0.98 1.26,0.98", c[1])
				_ret(1.03, 1.3, 0.64, 0.05, f)
				_ret(1.14, 0.97, 0.42, 0.04, f)
				for i in 7: _traco("%f,%f %f,%f" % [1.35 - 0.17 + i * 0.015, 0.95 - i * 0.1, 1.35 + 0.15 - i * 0.015, 0.87 - i * 0.1], Color(c[1], 0.6), 0.012)
			_chao(1.78, verde.darkened(0.25), 0.0)
			for i in 12: s.pinta(Svg.oval(Vector2(0.05 + i * 0.27 + (0.0 if i < 5 else 0.12), 1.75), 0.14, 0.12), mata)
			_ret(-0.1, 1.86, 3.2, 0.3, c[2])
		"riviera":
			_nuvens(2)
			_serra(1.3, 0.55, 3, _longe(0.5), 0.0, false)
			_casario(1.3, 3.1, 0.98, 1.42, 4, CASAS, Color("c4573a"), 0.0, 0.2)
			_mar(1.48, Color("1f8fb0"), 0.7)
			for i in 4: _barco(0.3 + i * 0.62, 1.6 + (i % 2) * 0.16, 0.42, c[3], c[3])
			s.pinta(Svg.curva(PackedVector2Array([Vector2(3.1, 1.5), Vector2(2.4, 1.62), Vector2(2.1, 1.85), Vector2(2.3, 2.1), Vector2(3.1, 2.1)]), true), Color("f0dcae"))
			for i in 5: s.pinta(Svg.oval(Vector2(2.45 + (i % 3) * 0.22, 1.75 + (i / 3) * 0.14), 0.09, 0.04), Color(CASAS[i]))
			_palmeira(2.85, 2.05, 0.85, -0.15)
		"roma":
			_astro(0.6, 0.65, 0.22)
			for i in 5: _perfil(0.15 + i * 0.22 + (1.9 if i > 2 else 0.0), 1.52, 0.8, "0.02,0 0.02,0.45 0.17,0.5 0.12,0.62 0,0.66", mata.lerp(c[1], 0.3), 0.0)
			var y := 1.62
			for i in 3: _ret(0.7, y - 0.36 - i * 0.29, 1.75 - maxf(0, i - 1) * 0.62, 0.38, pedra.darkened(0.07 * i))
			_p("1.83,0.68 2.45,0.97 1.83,0.97", pedra.darkened(0.12))
			_ret(0.7, 0.55, 0.85, 0.15, pedra.darkened(0.18))
			_arcos(0.72, y, 1.71, 0.27, 11, c[2], 0.58)
			_arcos(0.72, y - 0.31, 1.71, 0.22, 11, c[2], 0.58)
			_arcos(0.72, y - 0.6, 1.1, 0.2, 7, c[2], 0.58)
			for i in 6: _ret(0.8 + i * 0.13, 0.6, 0.035, 0.05, c[2])
			for i in 4: _ret(0.68, y - 0.02 - i * 0.295, 1.79 - maxf(0, i - 2) * 0.6, 0.025, pedra.lightened(0.3))
			_ret(2.0, 0.75, 0.45, 0.9, Color(c[2], 0.16))
			_chao(1.66, Color("d9b57a"), 0.0)
			_p("1.0,2 1.4,1.66 1.6,1.66 2.0,2", c[3])
		"veneza":
			_astro(0.75, 1.0, 0.3)
			_casario(1.75, 3.1, 1.42, 1.42, 1, ["d9674a", "e8b04a", "e9c9a0"], Color("a8472f"), 0.0, 0.3)
			_perfil(2.2, 1.45, 1.0, "0.1,0 0.1,0.8 0.12,0.82 0.12,0.96 0.1,0.98 0,1.22", Color("b5523a"))
			_arcos(2.12, 0.6, 0.16, 0.1, 3, c[3])
			for q in [[1.05, 0.34], [1.4, 0.26]]:
				_ret(q[0] - q[1] * 0.45, 1.2, q[1] * 0.9, 0.3, pedra)
				_cupula(q[0], 1.22, q[1], _longe(0.5), 1.2)
			_mar(1.42, Color("2f7a86"), 0.75)
			for i in 6: _ret(0.2 + i * 0.13 + (1.9 if i > 2 else 0.0), 1.38, 0.022, 0.4, Color("7a3a2a") if i % 2 else c[3])
			s.pinta(Svg.curva(PackedVector2Array([Vector2(0.55, 1.56), Vector2(0.55, 1.56), Vector2(0.68, 1.72), Vector2(1.3, 1.78), Vector2(1.95, 1.72), Vector2(2.16, 1.5), Vector2(2.16, 1.5), Vector2(2.08, 1.8), Vector2(1.4, 1.9), Vector2(0.7, 1.82)]), true), Color("14100f"))
			_p("0.5,1.56 0.6,1.5 0.62,1.62 0.56,1.66", c[4])
			_ret(1.2, 1.66, 0.4, 0.09, Color("b5302a"))
			_perfil(1.88, 1.74, 0.55, "0.09,0 0.11,0.45 0.12,0.66 0.05,0.72 0.07,0.86 0.12,0.88 0,0.94", c[2], 0.0)
			_traco("1.95,1.2 2.3,1.92", Color("6b4a35"), 0.018)
		"matera":
			_astro(2.4, 0.5, 0.2)
			_perfil(1.6, 0.82, 0.8, "0.07,0 0.07,0.5 0.09,0.5 0.09,0.56 0,0.78", pedra)
			_casario(0.55, 2.7, 0.92, 0.92, 1, ["ead3a2", "dcbf8a"], Color.TRANSPARENT, 0.12, 0.17)
			_casario(0.1, 3.1, 1.08, 1.8, 6, ["ead3a2", "dcbf8a", "f2e2ba", "cfae78"], Color.TRANSPARENT, 0.09, 0.2)
			for i in 12: _arcos(r.randf() * 2.8, r.randf_range(1.35, 1.9), 0.09, 0.12, 1, c[2], 0.9)
		"berlim":
			_estrelas(30)
			if novo:
				_perfil(2.45, 1.6, 1.0, "0.05,0 0.025,0.85 0.09,0.9 0.12,0.98 0.09,1.07 0.03,1.1 0.012,1.4 0,1.42", _longe(0.6))
			_predios(1.55, 0.3, _longe(0.3), 0.4)
			_ret(0.55, 0.86, 1.55, 0.2, pedra)
			_ret(0.5, 1.04, 1.65, 0.05, pedra.lightened(0.3))
			_ret(0.95, 0.74, 0.75, 0.14, pedra.darkened(0.1))
			for i in 6: _perfil(0.68 + i * 0.258, 1.72, 1.0, "0.075,0 0.055,0.04 0.045,0.6 0.07,0.64 0,0.64", pedra)
			for i in 5: _ret(0.75 + i * 0.258, 1.12, 0.11, 0.6, Color(c[4], 0.35))
			_p("1.02,0.74 1.1,0.58 1.2,0.62 1.28,0.56 1.38,0.6 1.44,0.46 1.5,0.48 1.5,0.6 1.62,0.74", Color("4f8a7a"))
			_ret(-0.1, 1.72, 3.2, 0.4, c[2])
			for i in 5: s.borrao(Vector2(0.7 + i * 0.27, 1.78), 0.12, 0.05, Color(c[4], 0.5))
		"viena":
			_astro(0.55, 0.7, 0.22)
			_casario(-0.05, 3.05, 1.6, 1.6, 1, ["f0dcb8", "e8b04a", "f7f0dc"], Color("6a8a7a"), 0.0, 0.28)
			var o := Vector2(1.75, 0.92)
			var f: Color = c[2]
			for i in 12:
				s.traco(Svg.reta(PackedVector2Array([o, o + Vector2.from_angle(TAU * i / 12.0) * 0.66]), false), f, 0.012)
			for q in [0.66, 0.6, 0.2]: s.traco(Svg.oval(o, q, q), f, 0.022)
			for i in 12:
				var p := o + Vector2.from_angle(TAU * i / 12.0) * 0.7
				_ret(p.x - 0.07, p.y - 0.035, 0.14, 0.09, Color("c8302a"))
				_ret(p.x - 0.05, p.y - 0.02, 0.1, 0.035, c[3])
			_p("1.75,0.88 1.32,1.8 1.4,1.8 1.75,1.0 2.1,1.8 2.18,1.8", f)
			_chao(1.76, mata.darkened(0.15), 0.0)
			for i in 10: s.pinta(Svg.oval(Vector2(0.1 + i * 0.32, 1.78), 0.17, 0.12), mata)
		"almeria":
			_astro(2.3, 0.55, 0.26)
			_serra(1.4, 0.5, 4, Color("c77a4a").lerp(c[1], 0.35))
			_chao(1.52, Color("e2ab66"), 0.0)
			for q in [[0.0, 0.62, 0.62, "9a5a38"], [0.6, 0.5, 0.85, "c08a55"], [2.0, 0.55, 0.78, "7d4a35"], [2.5, 0.65, 0.6, "b5764a"]]:
				var k := Color(q[3])
				_ret(q[0], 1.66 - q[2], q[1], q[2], k)
				_ret(q[0] - 0.02, 1.66 - q[2] - 0.05, q[1] + 0.04, 0.07, k.darkened(0.3))
				for i in 8: _ret(q[0], 1.7 - q[2] + i * 0.1, q[1], 0.008, Color(c[2], 0.25))
				for i in 2: _ret(q[0] + 0.09 + i * q[1] * 0.5, 1.76 - q[2], 0.12, 0.17, c[2])
				_p("%f,1.32 %f,1.32 %f,1.4 %f,1.4" % [q[0], q[0] + q[1], q[0] + q[1] + 0.06, q[0] - 0.06], k.darkened(0.4))
				_ret(q[0] + q[1] * 0.4, 1.44, q[1] * 0.22, 0.22, c[2])
				for i in 3: _ret(q[0] + i * q[1] * 0.48, 1.38, 0.02, 0.28, k.darkened(0.5))
			_p("1.1,2.1 1.42,1.52 1.7,1.52 2.0,2.1", Color("f2cf92"))
			_cacto(1.28, 1.72, 0.32, mata)
			s.traco(Svg.oval(Vector2(1.72, 1.82), 0.07, 0.06) + Svg.oval(Vector2(1.7, 1.83), 0.04, 0.05), Color("7d4a35"), 0.012)
		"barcelona":
			_nuvens(2)
			_casario(-0.05, 3.05, 1.55, 1.75, 2, ["f0dcb8", "e8b04a", "e9c9a0", "d9674a"], Color("b5523a"), 0.0, 0.24)
			if novo:
				for q in [[1.05, 1.0], [1.27, 1.18], [1.63, 1.18], [1.85, 1.0]]:
					_perfil(q[0], 1.5, q[1], "0.105,0 0.1,0.4 0.085,0.75 0.055,1.0 0.03,1.1 0.045,1.13 0.03,1.18 0,1.2", Color("d6b07a"), 0.28)
					for i in 9: _ret(q[0] - 0.05, 1.32 - i * 0.095 * q[1], 0.028, 0.05, Color(c[2], 0.6)); _ret(q[0] + 0.022, 1.32 - i * 0.095 * q[1], 0.028, 0.05, Color(c[2], 0.6))
				_perfil(1.45, 1.5, 1.0, "0.3,0 0.26,0.25 0.12,0.55 0,0.72", Color("c79a62"))
				_arcos(1.28, 1.5, 0.34, 0.26, 3, c[2], 0.6)
				s.pinta(Svg.oval(Vector2(1.45, 1.08), 0.05, 0.05), Color("5fa7c0"))
		"lisboa":
			_nuvens(2)
			_mar(1.0, Color("3f8fc4"), 2.4)
			if novo:
				_p("-0.1,0.96 1.6,0.96 1.6,0.985 -0.1,0.985", Color("b5302a"))
				for x in [0.3, 1.1]: _ret(x, 0.6, 0.04, 0.42, Color("b5302a"))
				s.traco(Svg.curva(PackedVector2Array([Vector2(-0.2, 0.75), Vector2(0.32, 0.6), Vector2(0.72, 0.93), Vector2(1.12, 0.6), Vector2(1.7, 0.95)])), Color("b5302a"), 0.014)
			_casario(1.5, 3.1, 0.85, 1.4, 4, ["f7f0dc", "f0dcb8", "e8b04a", "c98a9a"], Color("c4573a"), 0.0, 0.2)
			_casario(-0.05, 0.75, 1.3, 1.6, 2, ["f7f0dc", "8fb3cf", "e8b04a"], Color("c4573a"), 0.0, 0.26)
			_p("0.5,2.1 1.3,1.32 1.7,1.32 2.7,2.1", Color("a39a8c"))
			for x in [1.3, 1.62]: _traco("%f,2.05 %f,1.34" % [x - 0.08 + (x - 1.46) * 1.4, 1.5 + (x - 1.46) * 0.3], c[2], 0.016)
			_ret(1.14, 1.2, 0.66, 0.54, Color("f2b81f"))
			_ret(1.14, 1.2, 0.66, 0.09, c[3])
			_ret(1.1, 1.15, 0.74, 0.06, Color("a87a12"))
			for i in 3: _ret(1.19 + i * 0.2, 1.31, 0.16, 0.18, c[2])
			s.pinta(Svg.oval(Vector2(1.47, 1.62), 0.045, 0.045), c[3])
			_ret(1.2, 1.74, 0.54, 0.05, c[2])
			_traco("1.47,1.15 1.6,0.95", c[2], 0.012)
			_traco("0.7,1.0 3.1,0.86", c[2], 0.008)
		"praga":
			_astro(2.35, 0.75, 0.24)
			_casario(-0.05, 3.05, 1.12, 1.4, 3, ["f0dcb8", "e8b04a", "e9c9a0", "c98a9a"], Color("b5523a"), 0.0, 0.2)
			for x in [1.95, 2.15]: _perfil(x, 0.98, 0.7, "0.09,0 0.09,0.5 0.1,0.52 0,0.98", _longe(0.25))
			_mar(1.48, Color("4f6f7a"), 2.2)
			_ret(-0.1, 1.42, 3.2, 0.16, Color("8a6f58"))
			_arcos(-0.05, 1.78, 3.1, 0.3, 6, Color("8a6f58"), 0.24)
			for i in 6: _ret(0.4 + i * 0.52, 1.55, 0.12, 0.3, Color("8a6f58"))
			for i in 9: _perfil(0.15 + i * 0.34, 1.43, 0.2, "0.14,0 0.14,0.3 0.08,0.35 0.1,0.75 0.05,0.85 0.05,1.0 0,1.05", c[2], 0.0)
			_perfil(0.75, 1.5, 1.0, "0.16,0 0.16,0.62 0.19,0.64 0.17,0.68 0.02,1.05 0,1.12", Color("5a4638"))
			for x in [0.61, 0.89]: _perfil(x, 0.88, 0.4, "0.06,0 0,0.45", Color("3c2f28"), 0.0)
			_arcos(0.64, 1.45, 0.22, 0.3, 1, c[4], 0.8)
		"budapeste":
			_estrelas(40)
			var y := 1.42
			_ret(0.25, 1.05, 2.5, 0.4, pedra)
			_arcos(0.27, y, 2.46, 0.28, 26, c[4], 0.5)
			for i in 14: _perfil(0.3 + i * 0.185, 1.06, 0.3, "0.08,0 0.07,0.2 0,0.62", pedra, 0.0)
			for x in [0.35, 2.65]: _perfil(x, 1.44, 0.8, "0.14,0 0.14,0.62 0,0.95", pedra)
			_perfil(1.5, 1.44, 1.0, "0.3,0 0.3,0.52 0.24,0.54 0.24,0.62 0.2,0.8 0.1,0.92 0.03,0.96 0.02,1.16 0,1.17", Color("a8553a"))
			for x in [1.15, 1.85]: _perfil(x, 1.44, 0.8, "0.09,0 0.09,0.8 0,1.15", pedra)
			_mar(1.46, Color("1d2a55"), 1.5)
			for i in 22: _ret(0.3 + i * 0.112, 1.5 + r.randf() * 0.05, 0.02, r.randf_range(0.15, 0.4), Color(c[4], 0.4))
		"moscou":
			_estrelas(50)
			_ret(-0.1, 1.42, 3.2, 0.2, Color("8a2f2a"))
			for i in 26: _ret(-0.05 + i * 0.12, 1.37, 0.07, 0.07, Color("8a2f2a"))
			for q in [[1.0, 0.75, 0.24, "3f8a6a", "e8c04a"], [1.95, 0.72, 0.24, "3a6fb0", "f7f0dc"], [1.22, 0.95, 0.27, "c8302a", "f7f0dc"], [1.74, 0.98, 0.27, "e08a2a", "3f8a6a"]]:
				_ret(q[0] - q[2] * 0.36, 1.62 - q[1], q[2] * 0.72, q[1], Color("b5523a"))
				_arcos(q[0] - q[2] * 0.34, 1.62 - q[1] + 0.22, q[2] * 0.68, 0.17, 2, c[3], 0.6)
				_bulbo(q[0], 1.62 - q[1], q[2], Color(q[3]), Color(q[4]))
			_perfil(1.48, 1.62, 1.0, "0.17,0 0.17,0.7 0.12,0.74 0.045,1.1 0.045,1.14 0,1.14", Color("c2603f"))
			_bulbo(1.48, 0.5, 0.13, Color("e8c04a"), Color("fff0c0"))
			_ret(-0.1, 1.6, 3.2, 0.5, c[3].lerp(c[0], 0.25))
			for i in 60: s.pinta(Svg.oval(Vector2(r.randf() * 3, r.randf() * 2), 0.011, 0.011), Color(1, 1, 1, 0.8))
		"islandia", "fiordes":
			if id == "islandia":
				_estrelas()
				for i in 3: s.pinta(Svg.curva(PackedVector2Array([Vector2(-0.2, 0.55 + i * 0.12), Vector2(0.7, 0.2 + i * 0.1), Vector2(1.6, 0.5 + i * 0.08), Vector2(3.2, 0.12 + i * 0.1), Vector2(3.2, 0.3 + i * 0.14), Vector2(1.6, 0.85 + i * 0.06), Vector2(0.7, 0.55 + i * 0.1), Vector2(-0.2, 0.9)]), true), Color(c[4].lerp(Color("8a6ff0"), i * 0.35), 0.28))
				_p("-0.1,0.95 0.9,0.92 1.15,0.98 1.2,1.6 -0.1,1.7", _longe(0.2))
				_p("3.1,0.9 2.1,0.95 1.85,1.0 1.8,1.6 3.1,1.7", _longe(0.14))
				_p("1.12,0.98 1.88,1.0 1.84,1.62 1.16,1.62", c[3])
				for i in 12: _ret(1.18 + i * 0.056, 1.02 + r.randf() * 0.1, 0.012, r.randf_range(0.3, 0.55), Color(c[1], 0.7))
				_p("-0.1,0.95 0.9,0.92 1.14,0.98 0.9,1.0 -0.1,1.02", c[3])
				_p("3.1,0.9 2.1,0.95 1.86,1.0 2.1,1.02 3.1,0.98", c[3])
				_mar(1.6, Color("2b5f74"), 1.5)
				s.borrao(Vector2(1.5, 1.62), 0.5, 0.12, Color(1, 1, 1, 0.8))
				for q in [[0.35, 1.9, 0.3], [2.6, 1.86, 0.36]]: s.pinta(Svg.oval(Vector2(q[0], q[1]), q[2], q[2] * 0.4), c[2])
			else:
				_nuvens(2)
				_serra(1.35, 0.7, 3, _longe(0.6), 0.4)
				_mar(1.42, Color("1f6f86"), 1.5)
				_p("-0.1,0.15 0.35,0.3 0.6,0.7 0.8,0.85 1.12,1.5 -0.1,1.62", _longe(0.25))
				_p("3.1,0.05 2.75,0.2 2.5,0.62 2.2,0.8 1.95,1.48 3.1,1.6", _longe(0.18))
				_p("-0.1,0.15 0.35,0.3 0.44,0.45 0.25,0.42 0.1,0.55 -0.1,0.4", c[3])
				_p("3.1,0.05 2.75,0.2 2.66,0.36 2.85,0.34 2.95,0.46 3.1,0.36", c[3])
				for x in [0.5, 2.62]: _ret(x, 0.75, 0.025, 0.75, Color(c[3], 0.85))
				_ret(1.2, 1.6, 0.6, 0.09, c[3])
				_p("1.12,1.68 1.9,1.68 1.78,1.8 1.24,1.8", Color("b5302a"))
				_ret(1.42, 1.5, 0.1, 0.11, Color("b5302a"))
				for i in 6: _ret(1.25 + i * 0.09, 1.625, 0.045, 0.03, c[2])
				for i in 6: _perfil(0.12 + i * 0.13, 1.78 + 0.04 * (i % 2), 0.13, "0.4,0 0.4,0.5 0,0.9", Color(["b5302a", "e8b04a", "f7f0dc"][i % 3]))
		"santorini":
			_mar(1.0, Color("2478b0"), 0.5)
			_serra(1.02, 0.18, 2, _longe(0.5), 0.0, false)
			_ret(-0.1, 1.02, 3.2, 0.03, Color(c[3], 0.3))
			for l in 5:
				var x := 0.75 - l * 0.12
				while x < 3.1:
					var w := r.randf_range(0.2, 0.36)
					var y := 1.02 + l * 0.2 + r.randf_range(-0.05, 0.05) - 0.1 * (x - 1.5)
					_ret(x, y, w, 1.2, Color.WHITE.lerp(c[1], 0.12 * (r.randi() % 3)))
					_ret(x + w * 0.78, y, w * 0.22, 1.2, Color(c[0], 0.25))
					if r.randf() < 0.6: _arcos(x + w * 0.25, y + 0.17, 0.1, 0.13, 1, Color("2f6fb0"), 0.9)
					x += w
			for q in [[1.5, 1.02, 0.34], [2.35, 0.86, 0.42]]:
				_ret(q[0] - q[2] * 0.5, q[1], q[2], 0.3, Color.WHITE)
				_cupula(q[0], q[1] + 0.02, q[2], Color("2a6fc0"))
			_perfil(1.92, 1.0, 0.5, "0.16,0 0.16,0.45 0.05,0.6 0.05,0.7 0,0.7", Color.WHITE)
			_arcos(1.86, 1.0, 0.12, 0.16, 1, Color("2f8fc4"), 0.8)
			for i in 9: s.pinta(Svg.oval(Vector2(0.15 + r.randf() * 0.5, 1.7 + r.randf() * 0.3), 0.06, 0.05), Color("d9468a"))
		"istambul":
			_astro(0.6, 0.85, 0.26)
			_casario(-0.05, 3.05, 1.5, 1.5, 1, ["c98a5a", "a86a4a", "d9a56a"], Color("8a4a35"), 0.0, 0.2)
			var k: Color = _longe(0.22).lerp(Color("8a7f9a"), 0.35)
			_ret(0.95, 1.08, 1.5, 0.45, k)
			for q in [[1.7, 1.12, 0.78], [1.18, 1.2, 0.4], [2.22, 1.2, 0.4], [1.42, 1.02, 0.3], [1.98, 1.02, 0.3]]: _cupula(q[0], q[1], q[2], k.lightened(0.06))
			for x in [0.7, 0.98, 2.42, 2.7]:
				_perfil(x, 1.52, 1.0, "0.035,0 0.03,0.55 0.05,0.57 0.028,0.6 0.026,0.85 0.045,0.87 0.024,0.9 0.022,1.0 0,1.22", k)
			_arcos(1.0, 1.5, 1.4, 0.25, 9, c[4], 0.5)
			_mar(1.55, Color("3a6a86"), 0.7)
			_p("1.0,1.68 2.0,1.68 1.88,1.8 1.12,1.8", c[3])
			_ret(1.2, 1.6, 0.55, 0.09, c[3])
			_ret(1.42, 1.48, 0.08, 0.14, Color("b5302a"))
			for i in 7: _traco("%f,%f %f,%f %f,%f" % [0.3 + i * 0.37, 0.4 + (i % 3) * 0.12, 0.35 + i * 0.37, 0.43 + (i % 3) * 0.12, 0.4 + i * 0.37, 0.4 + (i % 3) * 0.12], c[2], 0.012)
		"gize":
			_astro(2.45, 0.6, 0.26)
			_chao(1.42, Color("e9b866"), 0.02)
			for q in [[0.75, 0.72], [1.55, 1.0], [2.35, 0.5]]:
				_p("0,-1 -0.82,0 0,0", Color("e0a850"), q[0], 1.48, q[1])
				_p("0,-1 0.82,0 0,0", Color("a86a35"), q[0], 1.48, q[1])
				for i in 9: _ret(q[0] - 0.82 * q[1] * (0.95 - i * 0.1), 1.48 - q[1] * (0.05 + i * 0.1), 0.82 * q[1] * (0.95 - i * 0.1), 0.007, Color(c[2], 0.25))
			_chao(1.62, Color("f2cc82"), 0.05)
			for i in 3: _camelo(0.55 + i * 0.6, 1.88, 0.5)
		"ouarzazate":
			_serra(1.2, 0.5, 4, _longe(0.55), 0.35)
			_chao(1.5, Color("d98a4a"), 0.02)
			for q in [[0.5, 0.4, 0.5], [0.85, 0.3, 0.8], [1.12, 0.5, 0.6], [1.6, 0.28, 0.95], [1.85, 0.5, 0.55], [2.32, 0.32, 0.7]]:
				var k := Color("c4693a").lerp(Color("e0955a"), r.randf())
				_p("0,0 %f,0 %f,%f 0.03,%f" % [q[1], q[1] - 0.03, -q[2], -q[2]], k, q[0], 1.62)
				for i in 4: _ret(q[0] + 0.04 + i * (q[1] - 0.08) / 3.6, 1.62 - q[2] - 0.05, 0.035, 0.06, k)
				for i in 3: _ret(q[0] + 0.06 + i * (q[1] - 0.1) / 3.0, 1.72 - q[2], 0.025, 0.08, c[2])
				_ret(q[0] + q[1] * 0.75, 1.62 - q[2], q[1] * 0.18, q[2], Color(c[2], 0.2))
			for i in 7: _palmeira(0.2 + i * 0.42, 1.85, r.randf_range(0.35, 0.6), 0.08, mata)
		"cabo":
			_nuvens(2)
			_p("-0.1,1.3 0.3,1.15 0.6,0.72 0.72,0.6 2.25,0.58 2.4,0.7 2.7,1.1 3.1,1.25 3.1,1.6 -0.1,1.6", Color("6a7a82"))
			for i in 9: _p("0,0 0.05,0 0.12,0.45 -0.04,0.5", Color(c[2], 0.25), 0.72 + i * 0.18, 0.62)
			s.pinta(Svg.curva(PackedVector2Array([Vector2(0.65, 0.62), Vector2(1.0, 0.5), Vector2(1.6, 0.54), Vector2(2.2, 0.48), Vector2(2.35, 0.62), Vector2(1.8, 0.68), Vector2(1.1, 0.66)]), true), Color(1, 1, 1, 0.9))
			_casario(0.2, 2.9, 1.5, 1.56, 2, ["f7f0dc", "8fb3cf", "e9c9a0"], Color.TRANSPARENT, 0.0, 0.13)
			_mar(1.6, Color("1f86a8"), 0.6)
			_chao(1.88, Color("f2dfb0"))
			for i in 5: _pinguim(1.5 + i * 0.22, 1.92 + 0.03 * (i % 2), 0.24)
		"savana":
			_astro(1.5, 1.05, 0.5)
			_chao(1.42, Color("c9762f"), 0.01)
			for q in [[0.55, 1.5, 0.95], [2.55, 1.46, 0.6]]:
				_traco("%f,%f %f,%f" % [q[0], q[1], q[0] + 0.03 * q[2], q[1] - 0.7 * q[2]], c[2], 0.05 * q[2])
				for a in [-0.35, -0.15, 0.2, 0.4]: _traco("%f,%f %f,%f" % [q[0] + 0.02, q[1] - 0.42 * q[2], q[0] + a * q[2], q[1] - 0.82 * q[2]], c[2], 0.025 * q[2])
				for i in 7: s.pinta(Svg.oval(Vector2(q[0] + (i - 3) * 0.17 * q[2], q[1] - (0.88 + 0.05 * (2 - absi(i - 3) % 3)) * q[2]), 0.17 * q[2], 0.06 * q[2]), c[2])
			_girafa(1.75, 1.72, 0.9)
			_girafa(2.12, 1.66, 0.65)
			_chao(1.7, c[2], 0.03)
			for i in 40: _traco("%f,2.02 %f,%f" % [i * 0.077, i * 0.077 + 0.02, 1.72 - r.randf() * 0.12], c[2], 0.01)
		"petra":
			_ret(-0.1, -0.1, 3.2, 2.2, Color("b8553a"))
			for i in 9: s.traco(Svg.curva(PackedVector2Array([Vector2(-0.1, 0.1 + i * 0.23), Vector2(0.8, 0.02 + i * 0.25), Vector2(2.0, 0.14 + i * 0.23), Vector2(3.1, 0.03 + i * 0.24)])), Color("8a3a2c") if i % 2 else Color("d9794a"), 0.05)
			_ret(0.82, 0.12, 1.36, 1.75, Color("e59a68"))
			var k := Color("f2b98a")
			_p("0.85,0.95 1.5,0.72 2.15,0.95", k)
			_ret(0.85, 0.95, 1.3, 0.08, k)
			for i in 6: _perfil(0.95 + i * 0.22, 1.8, 1.0, "0.06,0 0.045,0.03 0.04,0.7 0.06,0.76 0,0.77", k, 0.3)
			_arcos(1.36, 1.8, 0.28, 0.55, 1, c[2], 0.95)
			_cupula(1.5, 0.45, 0.32, k)
			_ret(1.36, 0.42, 0.28, 0.32, k)
			for x in [0.98, 2.02]: _p("%f,0.36 %f,0.5 %f,0.5" % [x + (0.2 if x < 1.5 else -0.2), x - 0.13, x + 0.13], k)
			for x in [0.92, 1.06, 1.94, 2.08]: _ret(x - 0.025, 0.5, 0.05, 0.26, k)
			_chao(1.84, Color("e9b57a"), 0.01)
			_p("-0.1,-0.1 0.45,-0.1 0.62,0.7 0.4,1.3 0.55,2.1 -0.1,2.1", c[2])
			_p("3.1,-0.1 2.6,-0.1 2.4,0.6 2.62,1.2 2.45,2.1 3.1,2.1", c[2])
			_camelo(1.95, 1.94, 0.42)
		"dubai":
			_astro(0.6, 0.85, 0.28)
			_predios(1.55, 0.5, _longe(0.45), 0.3, 0.15)
			if novo:
				_perfil(1.6, 1.62, 1.0, "0.2,0 0.18,0.35 0.13,0.36 0.12,0.7 0.085,0.72 0.075,1.0 0.045,1.02 0.035,1.25 0.015,1.27 0.01,1.55 0,1.56", Color("7fa3b5"), 0.3)
				_p("0,0 0.36,0 0.3,-0.25 0.16,-0.6 0,-0.78", c[3], 2.35, 1.6)
				for i in 5: _ret(2.35, 1.5 - i * 0.12, 0.3 - i * 0.05, 0.012, Color(c[2], 0.4))
			_chao(1.66, Color("e9a860"), 0.08)
			_chao(1.84, Color("c97a3f"), -0.06)
			_camelo(0.6, 1.88, 0.45)
		"poa":
			_astro(1.8, 1.1, 0.34)
			_serra(1.46, 0.32, 4, _longe(0.5), 0.0, false)
			_predios(1.47, 0.32, _longe(0.38), 0.3, 0.12)
			_p("0.0,1.1 0.35,0.89 0.78,0.89 0.95,1.1 0.95,1.5 0,1.5", Color("ac4b34"))
			_perfil(0.69, 1.35, 1.0, "0.09,0 0.044,1.0 0.056,1.02 0.056,1.07 0,1.07", Color("c96c42"))
			_arcos(0.02, 1.44, 0.9, 0.29, 6, c[2])
			_mar(1.46, Color("875365"), 1.8)
			_barco(2.21, 1.71, 0.83, c[2], c[3])
			_barco(1.45, 1.62, 0.38, c[2], c[3])
			_p("-0.05,1.64 1.2,1.93 1.3,2.05 -0.05,2.05", c[2])
		"chennai":
			_astro(0.77, 0.7, 0.3)
			_nuvens(4)
			_mar(1.3, Color("28628b"), 0.77)
			_p("-0.05,1.96 1.41,1.48 3.1,1.24 3.1,2.04 -0.05,2.04", Color("ffdb96"))
			_casario(1.7, 3.4, 1.03, 1.4, 2, [Color("e4a849"), Color("cd613f"), pedra])
			for i in 7:
				var h := 1.36 - 0.135 * i
				var w := 0.36 - i * 0.034
				_ret(1.83 - w, h - 0.135, w * 2, 0.135, Color("c25035"))
				_ret(1.79 - w, h - 0.15, w * 2 + 0.08, 0.045, c[3])
				_arcos(1.83 - w, h, w * 2, 0.104, 7 - i, Color("46354c"))
			_cupula(1.83, 0.4, 0.24, c[4])
			_p("1.1,1.63 1.38,1.35 3.1,1.35 3.1,2.04 1.1,2.04", Color("ffdb96"))
			_palmeira(2.56, 1.68, 1.13, -0.24)
			_palmeira(2.76, 1.75, 0.9)
			_barco(0.61, 1.62, 0.55, c[2], c[4])
		"hyderabad":
			_astro(0.66, 0.57, 0.28)
			_serra(1.45, 0.38, 3, _longe(0.55), 0.0, false)
			_casario(-0.4, 3.4, 1.17, 1.82, 4, [Color("aa5936"), Color("cc7b50"), pedra])
			_ret(0.85, 0.93, 1.3, 0.87, pedra)
			_arcos(0.85, 1.22, 1.3, 0.19, 12, c[2])
			_arcos(1.13, 1.84, 0.74, 0.58, 1, c[2], 0.82)
			_ret(1.197, 1.56, 0.606, 0.28, c[2])
			for x in [0.87, 2.13, 1.05, 1.95]:
				_perfil(x, 1.82, 1.0, "0.1,0 0.08,1.3 0,1.3", pedra)
				for i in 3: _ret(x - 0.105, 0.52 + 0.17 * i, 0.21, 0.045, c[4])
				_bulbo(x, 0.52, 0.19, c[3], c[4])
			_chao(1.77, Color("914939"), 0.01)
		"lagos":
			_astro(2.02, 0.8, 0.34)
			_nuvens(3)
			_predios(1.34, 0.66, _longe(0.52), 0.15, 0.17)
			_predios(1.36, 0.31, _longe(0.25), 0.29, 0.14)
			_mar(1.36, Color("3c5b72"), 2.02)
			_ret(-0.05, 1.33, 3.1, 0.047, c[2])
			for i in 10: _ret(i * 0.31, 1.37, 0.04, 0.16, c[2])
			_barco(1.34, 1.73, 0.89, c[2], Color("e87345"))
			_barco(2.32, 1.62, 0.54, c[2], c[3])
			_palmeira(0.12, 1.92, 1.45, 0.2, c[2])
			_palmeira(0.32, 1.88, 1.05, 0.54, c[2])
			_p("-0.1,1.76 0.43,1.83 1.16,2.05 -0.1,2.05", c[2])
		"mumbai":
			_astro(2.4, 0.6, 0.24)
			_mar(1.55, Color("6f8f86"), 2.3)
			var k := Color("d6a25a")
			_ret(0.7, 0.75, 1.6, 0.9, k)
			_ret(0.64, 0.72, 1.72, 0.06, k.lightened(0.2))
			_ret(1.15, 0.6, 0.7, 0.14, k)
			_arcos(1.2, 1.65, 0.6, 0.72, 1, c[1], 0.85)
			_arcos(0.76, 1.65, 0.34, 0.42, 1, c[2], 0.8)
			_arcos(1.9, 1.65, 0.34, 0.42, 1, c[2], 0.8)
			for x in [0.76, 1.18, 1.82, 2.24]:
				_ret(x - 0.055, 0.5 if x > 1 and x < 2 else 0.6, 0.11, 0.24, k.lightened(0.1))
				_cupula(x, 0.52 if x > 1 and x < 2 else 0.62, 0.17, k.lightened(0.2))
			for x in [1.12, 1.88]: _ret(x - 0.02, 0.76, 0.04, 0.9, Color(c[2], 0.3))
			_ret(-0.1, 1.64, 3.2, 0.08, k.darkened(0.3))
			for i in 3: _barco(0.35 + i * 1.1, 1.82, 0.42, Color("7a3a2a"), Color("f2b13c"))
		"rajastao":
			_astro(1.5, 0.7, 0.34)
			_chao(1.5, Color("d98a5a"), 0.02)
			var k := Color("d9764f")
			for l in 4:
				var w := 2.3 - l * 0.45
				var y := 1.68 - l * 0.24
				_ret(1.5 - w * 0.5, y - 0.26, w, 0.27, k.lightened(0.05 * l))
				_arcos(1.5 - w * 0.5 + 0.02, y - 0.03, w - 0.04, 0.17, int(w * 7), c[3], 0.6)
				_ret(1.5 - w * 0.5 - 0.02, y - 0.27, w + 0.04, 0.022, c[3])
				for q in [-0.5, 0.5]: _cupula(1.5 + w * q * 0.94, y - 0.26, 0.17, k.lightened(0.12))
			for q in [-0.2, 0.0, 0.2]: _cupula(1.5 + q, 0.7, 0.18, c[3])
			_chao(1.76, Color("f0c98a"), 0.0)
			_elefante(0.55, 1.92, 0.5)
		"himalaia":
			_serra(1.3, 1.05, 3, Color("7f95b0"), 0.45)
			_p("1.0,1.5 1.75,0.22 1.95,0.5 2.05,0.45 2.75,1.5", Color("5f7898"))
			_p("1.75,0.22 1.95,0.5 2.05,0.45 2.3,0.82 2.12,0.76 2.0,0.95 1.85,0.7 1.68,0.92 1.55,0.72 1.45,0.75", c[3])
			_serra(1.6, 0.35, 5, Color("4a5f6f"))
			_chao(1.78, Color("8a9a6a"), 0.05)
			_perfil(2.5, 1.86, 0.55, "0.45,0 0.45,0.15 0.38,0.15 0.36,0.4 0.2,0.52 0.12,0.54 0.12,0.66 0.03,1.0 0,1.0", c[3])
			for q in [[0.0, 0.75, 2.5, 1.32], [0.2, 1.95, 2.5, 1.35]]:
				var a := Vector2(q[0], q[1])
				var b := Vector2(q[2], q[3])
				var l := Svg.quad(a, (a + b) * 0.5 + Vector2(0, 0.25), b, 18)
				s.traco(Svg.curva(l), c[2], 0.008)
				for i in range(1, 18): _p("0,0 0.1,0.01 0.09,0.12 0.01,0.1", Color(["3a6fc0", "f7f0dc", "c8302a", "3f9a5a", "f2c12f"][i % 5]), l[i].x - 0.05, l[i].y)
		"hengdian":
			_astro(0.6, 0.6, 0.24)
			_serra(1.3, 0.4, 3, _longe(0.55), 0.0, false)
			_ret(0.2, 1.42, 2.6, 0.12, c[3])
			_ret(0.35, 1.34, 2.3, 0.1, c[3].darkened(0.06))
			_ret(0.55, 0.98, 1.9, 0.38, Color("a8302a"))
			for i in 10: _ret(0.58 + i * 0.205, 0.98, 0.035, 0.38, Color("7a1f1f"))
			for i in 9: _ret(0.65 + i * 0.205, 1.08, 0.1, 0.26, Color(c[4], 0.8))
			_telhado(1.5, 1.0, 2.0, 0.24, Color("e0a02a"))
			_ret(0.85, 0.66, 1.3, 0.14, Color("a8302a"))
			_telhado(1.5, 0.7, 1.5, 0.3, Color("e8b03a"))
			for i in 24: _ret(1.02 + i * 0.041, 0.42, 0.008, 0.18, Color("a8701a", 0.6))
			_p("1.2,2.1 1.38,1.42 1.62,1.42 1.8,2.1", c[3])
			_chao(1.6, Color(c[4], 0.0))
			for l in [-1.0, 1.0]: for i in 3:
				var x: float = 1.5 + l * (0.45 + i * 0.3)
				_ret(x - 0.01, 1.5 + i * 0.05, 0.02, 0.42, c[2])
				s.pinta(Svg.oval(Vector2(x, 1.58 + i * 0.05), 0.065, 0.075), Color("d8302a"))
		"xangai", "hongkong":
			_estrelas(30)
			if id == "hongkong": _serra(1.3, 0.55, 3, _longe(0.3), 0.0, false)
			else: _astro(0.55, 0.45, 0.16)
			_predios(1.5, 0.85, _longe(0.42), 0.4, 0.14)
			if not novo: pass
			elif id == "xangai":
				var k := Color("c86a9a")
				_perfil(1.35, 1.6, 1.0, "0.03,0 0.03,1.05 0.012,1.1 0.008,1.42 0,1.42", k)
				_p("1.12,1.6 1.3,1.18 1.33,1.2 1.18,1.6", k)
				_p("1.58,1.6 1.4,1.18 1.37,1.2 1.52,1.6", k)
				for q in [[1.17, 0.17], [0.66, 0.11], [0.47, 0.04]]:
					s.pinta(Svg.oval(Vector2(1.35, q[0]), q[1], q[1]), Color("e0508a"))
					s.pinta(Svg.oval(Vector2(1.35 - q[1] * 0.3, q[0] - q[1] * 0.3), q[1] * 0.35, q[1] * 0.3), Color(1, 1, 1, 0.4))
				_perfil(2.2, 1.6, 1.0, "0.13,0 0.13,0.9 0.1,1.12 0.06,1.12 0,1.12", _longe(0.25))
				_p("2.12,0.5 2.28,0.5 2.25,0.6 2.15,0.6", c[1])
				_janelas(2.09, 0.7, 0.22, 0.85, 0.7)
				_perfil(2.55, 1.6, 1.0, "0.13,0 0.1,1.25 0.05,1.32 0,1.32", _longe(0.35))
				_janelas(2.46, 0.4, 0.18, 1.1, 0.5)
			else:
				_perfil(1.9, 1.6, 1.0, "0.11,0 0.11,0.6 0.09,0.62 0.09,1.0 0.05,1.16 0,1.16", _longe(0.2))
				_perfil(1.2, 1.6, 1.0, "0.13,0 0.13,0.95 0,1.12", _longe(0.2))
				for q in [[1.07, 0.66], [1.07, 0.92], [1.07, 1.18]]: _traco("%f,%f 1.33,%f 1.07,%f" % [q[0], q[1], q[1] + 0.13, q[1] + 0.26], c[4], 0.014)
				_janelas(1.82, 0.65, 0.16, 0.85, 0.7)
			_mar(1.58, Color("1c2a5a"), 1.4)
			for i in 26: _ret(r.randf() * 3, 1.6 + r.randf() * 0.06, 0.02, r.randf_range(0.1, 0.3), Color([c[4], Color("e0508a"), Color("57c0e0")][i % 3], 0.45))
			_junco(0.7 if id == "hongkong" else 2.3, 1.82, 0.62)
		"toquio":
			_astro(2.35, 0.75, 0.3)
			_perfil(0.85, 1.4, 1.0, "1.0,0 0.5,0.38 0.16,0.72 0.1,0.74 0,0.72", _longe(0.6), 0.12)
			_p("0.69,0.68 0.75,0.66 0.95,0.66 1.01,0.68 1.17,0.84 1.05,0.82 0.96,0.92 0.86,0.8 0.76,0.93 0.66,0.82 0.53,0.84", c[3])
			_predios(1.6, 0.45, _longe(0.4), 0.2, 0.17)
			if novo:
				var k := Color("e04a2a")
				_perfil(1.75, 1.72, 1.0, "0.36,0 0.2,0.45 0.1,0.85 0.05,1.15 0.02,1.2 0.012,1.5 0,1.5", k, 0.2)
				s.pinta(Svg.oval(Vector2(1.75, 1.74), 0.18, 0.26), _longe(0.4))
				_ret(1.57, 1.02, 0.36, 0.09, c[3])
				_ret(1.68, 0.6, 0.14, 0.05, c[3])
				for i in 5: _ret(1.75 - 0.2 + i * 0.022, 1.26 - i * 0.13 + (0.0 if i < 1 else -0.1), 0.4 - i * 0.044, 0.018, c[3])
			_predios(1.86, 0.32, c[2], 0.35, 0.2)
			for i in 26: s.pinta(Svg.oval(Vector2(r.randf_range(-0.05, 0.75), r.randf_range(-0.05, 0.38)), 0.05, 0.04), Color("f7a8c0", 0.95))
		"quioto":
			_astro(2.3, 0.6, 0.28)
			_serra(1.35, 0.4, 3, _longe(0.55), 0.0, false)
			for i in 5:
				var w := 0.62 - i * 0.075
				var y := 1.52 - i * 0.22
				_ret(0.85 - w * 0.36, y - 0.13, w * 0.72, 0.15, Color("8a3a2a"))
				for q in 4: _ret(0.85 - w * 0.3 + q * w * 0.17, y - 0.1, w * 0.08, 0.1, c[3])
				_telhado(0.85, y - 0.11, w, 0.12, c[2])
			_ret(0.84, 0.22, 0.02, 0.3, c[2])
			for i in 11: s.pinta(Svg.oval(Vector2(r.randf_range(-0.05, 3.05), r.randf_range(1.45, 1.6)), 0.22, 0.14), [Color("d9502f"), Color("e8902f"), Color("b5302a")][i % 3])
			_chao(1.68, Color("5a6a45"), 0.0)
			_p("1.5,2.1 1.95,1.66 2.15,1.66 2.7,2.1", c[3].darkened(0.1))
			for i in 3:
				var k := 0.45 + i * 0.3
				var x := 2.05 + i * 0.03
				var y := 1.68 + i * 0.13
				var v := Color("e0452a").darkened(0.05 * (2 - i))
				for l in [-0.36, 0.36]: _ret(x + l * k - 0.035 * k, y - 0.95 * k, 0.07 * k, 0.97 * k, v)
				_p("-0.6,-1.12 -0.5,-1.0 0.5,-1.0 0.6,-1.12 0.3,-1.08 -0.3,-1.08", c[2], x, y, k)
				_ret(x - 0.5 * k, y - 1.02 * k, k, 0.06 * k, v)
				_ret(x - 0.42 * k, y - 0.8 * k, 0.84 * k, 0.06 * k, v)
		"seul":
			_estrelas(40)
			_serra(1.35, 0.7, 3, _longe(0.35), 0.0, false)
			if novo:
				_perfil(2.15, 0.86, 1.0, "0.02,0 0.02,0.3 0.08,0.33 0.08,0.42 0.03,0.45 0.012,0.72 0,0.72", c[3])
			_predios(1.5, 0.42, _longe(0.22), 0.45, 0.15)
			_ret(0.4, 1.32, 1.9, 0.36, Color("9a8f82"))
			for i in 9: _ret(0.4, 1.36 + i * 0.04, 1.9, 0.006, Color(c[2], 0.35))
			_arcos(0.62, 1.68, 1.46, 0.26, 3, c[2], 0.42)
			for l in 2:
				var y := 1.33 - l * 0.32
				var w := 1.65 - l * 0.35
				_ret(1.35 - w * 0.45, y - 0.18, w * 0.9, 0.18, Color("3f7a6a"))
				for i in 7: _ret(1.35 - w * 0.45 + i * w * 0.146, y - 0.18, 0.03, 0.18, Color("b5402f"))
				_telhado(1.35, y - 0.15, w * 1.1, 0.2, c[2].lightened(0.08))
			_ret(-0.1, 1.68, 3.2, 0.4, c[2])
			for i in 8: _traco("%f,1.95 %f,1.86" % [i * 0.45, i * 0.45 + 0.3], Color([c[4], Color("e0508a")][i % 2], 0.9), 0.02)
		"bangkok":
			_astro(2.4, 0.8, 0.26)
			_casario(-0.05, 3.05, 1.5, 1.5, 1, ["c98a5a", "e9c9a0"], Color("c4573a"), 0.0, 0.2)
			var k := Color("f0cf8a")
			for q in [[0.75, 0.55], [2.05, 0.55], [1.4, 1.0]]:
				_perfil(q[0], 1.58, q[1], "0.5,0 0.5,0.1 0.42,0.1 0.42,0.24 0.33,0.24 0.33,0.4 0.24,0.4 0.22,0.62 0.14,0.66 0.13,0.95 0.09,1.15 0.03,1.24 0.015,1.42 0,1.43", k, 0.3)
				for i in 7: _ret(q[0] - (0.4 - i * 0.045) * q[1], 1.58 - (0.16 + i * 0.13) * q[1], (0.8 - i * 0.09) * q[1], 0.015, Color("c86a3a", 0.8))
			_mar(1.58, Color("8a5f4a"), 2.3)
			for q in [[0.6, 1.76], [2.2, 1.84]]:
				s.pinta(Svg.curva(PackedVector2Array([Vector2(q[0] - 0.42, q[1] - 0.1), Vector2(q[0] - 0.42, q[1] - 0.1), Vector2(q[0] - 0.2, q[1]), Vector2(q[0] + 0.3, q[1] - 0.02), Vector2(q[0] + 0.5, q[1] - 0.16), Vector2(q[0] + 0.5, q[1] - 0.16), Vector2(q[0] + 0.32, q[1] + 0.06), Vector2(q[0] - 0.25, q[1] + 0.07)]), true), c[2])
				_p("%f,%f %f,%f %f,%f %f,%f" % [q[0] - 0.22, q[1] - 0.16, q[0] + 0.2, q[1] - 0.16, q[0] + 0.24, q[1] - 0.12, q[0] - 0.26, q[1] - 0.12], Color("d8502a"))
		"phiphi", "halong":
			var claro := id == "phiphi"
			_nuvens(3)
			for i in 6: _rocha(0.2 + i * 0.55, 1.36, r.randf_range(0.18, 0.3), r.randf_range(0.3, 0.55), _longe(0.6))
			_mar(1.34, Color("22b0b0") if claro else Color("4f8a80"), 1.5)
			_rocha(0.35, 1.48, 0.5, 1.0, Color("5f8a5a") if claro else _longe(0.28))
			_rocha(2.5, 1.5, 0.42, 1.15, Color("4f7f52") if claro else _longe(0.22))
			_rocha(1.98, 1.44, 0.2, 0.55, Color("6f966a") if claro else _longe(0.34))
			if claro:
				_chao(1.88, Color("fbe9c0"), 0.05)
				s.pinta(Svg.curva(PackedVector2Array([Vector2(1.0, 1.7), Vector2(1.0, 1.7), Vector2(1.2, 1.82), Vector2(1.75, 1.8), Vector2(2.05, 1.55), Vector2(2.05, 1.55), Vector2(1.9, 1.86), Vector2(1.25, 1.92)]), true), Color("8a5230"))
				for i in 3: _ret(2.02 - i * 0.01, 1.58 + i * 0.03, 0.09, 0.02, Color(["e0508a", "f2c12f", "3f9ae0"][i]))
				_palmeira(0.15, 2.05, 1.0, 0.3)
			else: _junco(1.35, 1.72, 0.95)
		"sydney":
			_nuvens(2)
			s.traco(Svg.curva(PackedVector2Array([Vector2(1.7, 1.42), Vector2(1.95, 1.05), Vector2(2.45, 0.88), Vector2(2.95, 1.0), Vector2(3.2, 1.2)])), _longe(0.2), 0.05)
			s.traco(Svg.curva(PackedVector2Array([Vector2(1.72, 1.3), Vector2(1.98, 1.12), Vector2(2.45, 0.98), Vector2(2.95, 1.08), Vector2(3.2, 1.22)])), _longe(0.2), 0.03)
			_ret(1.6, 1.28, 1.6, 0.04, _longe(0.2))
			for i in 13: _ret(1.78 + i * 0.11, 1.0 + 0.25 * pow(absf(i - 6) / 6.0, 2.0), 0.012, 0.3 - 0.25 * pow(absf(i - 6) / 6.0, 2.0), _longe(0.2))
			_ret(1.62, 1.12, 0.12, 0.42, Color("b59a78"))
			_mar(1.46, Color("1f78b0"), 0.6)
			if novo:
				_ret(0.35, 1.44, 1.5, 0.13, Color("a8795a"))
				for q in [[0.5, 0.42, 0.45], [0.78, 0.62, 0.62], [1.08, 0.78, 0.72], [1.5, 0.45, 0.45]]:
					var x: float = q[0]
					var h: float = q[1]
					var w: float = q[2]
					s.pinta(Svg.curva(PackedVector2Array([Vector2(x, 1.45), Vector2(x, 1.45), Vector2(x + w * 0.02, 1.45 - h * 0.6), Vector2(x + w * 0.42, 1.45 - h), Vector2(x + w * 0.42, 1.45 - h), Vector2(x + w * 0.5, 1.45 - h * 0.5), Vector2(x + w * 0.42, 1.45), Vector2(x + w * 0.42, 1.45)]), true), Color.WHITE)
					s.pinta(Svg.curva(PackedVector2Array([Vector2(x + w * 0.42, 1.45 - h), Vector2(x + w * 0.42, 1.45 - h), Vector2(x + w * 0.5, 1.45 - h * 0.5), Vector2(x + w * 0.42, 1.45), Vector2(x + w * 0.42, 1.45), Vector2(x + w * 0.6, 1.45), Vector2(x + w * 0.6, 1.45), Vector2(x + w * 0.6, 1.45 - h * 0.5)]), true), c[1].darkened(0.12))
			for i in 3: _barco(0.5 + i * 0.85, 1.78 + 0.05 * (i % 2), 0.35, c[3], [c[3], c[4], c[3]][i])
		"outback":
			_astro(2.5, 0.85, 0.24)
			_chao(1.42, Color("c4562a"), 0.0)
			s.pinta(Svg.curva(PackedVector2Array([Vector2(0.25, 1.45), Vector2(0.25, 1.45), Vector2(0.42, 1.05), Vector2(0.7, 0.88), Vector2(1.4, 0.82), Vector2(2.1, 0.86), Vector2(2.4, 1.05), Vector2(2.62, 1.45), Vector2(2.62, 1.45)]), true), Color("b0401f"))
			for i in 13: s.traco(Svg.curva(PackedVector2Array([Vector2(0.6 + i * 0.15, 0.95), Vector2(0.58 + i * 0.155, 1.2), Vector2(0.55 + i * 0.16, 1.45)])), Color(c[2], 0.3), 0.022)
			for i in 26: s.pinta(Svg.oval(Vector2(r.randf() * 3, r.randf_range(1.5, 1.98)), 0.07, 0.03), Color("a89a4a", 0.95))
			_canguru(0.85, 1.86, 0.52)
			_canguru(1.35, 1.8, 0.38)
		"queenstown":
			_nuvens(2)
			_serra(1.3, 0.85, 4, Color("6f86a0"), 0.4)
			_serra(1.42, 0.3, 4, verde.lerp(c[1], 0.2), 0.0, false)
			_mar(1.45, Color("1f7fa8"), 1.3)
			_p("0.9,1.66 2.0,1.66 1.9,1.78 1.02,1.78", c[2])
			_ret(1.08, 1.56, 0.74, 0.11, c[3])
			for i in 6: _ret(1.13 + i * 0.115, 1.585, 0.06, 0.05, c[2])
			_ret(1.42, 1.34, 0.1, 0.23, Color("c8302a"))
			for i in 5: s.pinta(Svg.oval(Vector2(1.5 + i * 0.13, 1.28 - i * 0.06), 0.06 + i * 0.022, 0.045 + i * 0.015), Color(0.4, 0.42, 0.46, 0.5 - i * 0.08))
			for i in 7: _pinheiro(0.1 + i * 0.1 + (2.2 if i > 3 else 0.0), 2.05, r.randf_range(0.5, 0.9), mata)
			for i in 10: s.pinta(Svg.oval(Vector2(0.75 + i * 0.16, 1.97), 0.025, 0.07), Color(["8a5fc0", "c86aa8"][i % 2]))
		"mexico":
			_astro(0.55, 0.6, 0.22)
			_perfil(2.45, 1.4, 1.0, "0.8,0 0.35,0.4 0.1,0.62 0,0.6", _longe(0.6), 0.12)
			_p("2.35,0.78 2.55,0.78 2.7,0.92 2.58,0.9 2.48,1.0 2.38,0.89 2.2,0.93", c[3])
			_ret(0.75, 1.02, 1.6, 0.6, pedra.darkened(0.08))
			_perfil(1.55, 1.62, 1.0, "0.26,0 0.26,0.78 0.18,0.82 0,0.96", pedra)
			for x in [0.92, 2.18]:
				_ret(x - 0.17, 0.72, 0.34, 0.9, pedra.lightened(0.05))
				_ret(x - 0.13, 0.46, 0.26, 0.28, pedra)
				_arcos(x - 0.11, 0.7, 0.22, 0.18, 2, c[2], 0.6)
				_cupula(x, 0.48, 0.26, pedra.darkened(0.15), 0.9)
			for x in [0.92, 1.55, 2.18]: _arcos(x - 0.12, 1.62, 0.24, 0.36, 1, c[2], 0.85)
			s.pinta(Svg.oval(Vector2(1.55, 0.98), 0.07, 0.07), c[4])
			for i in 5: _ret(0.75 + i * 0.4, 1.2, 0.02, 0.42, Color(c[2], 0.2))
			_chao(1.64, Color("d9b88a"), 0.0)
			for l in 2: for i in 15: _p("0,0 0.17,0 0.15,0.1 0.085,0.13 0.02,0.1", Color(["e0508a", "3fa7a0", "f2b13c", "8a5fc0", "d8502a"][i % 5]), i * 0.21 - 0.05, 0.05 + l * 0.17 + 0.05 * sin(i * 0.7))
		"yucatan":
			_nuvens(3)
			for i in 14: s.pinta(Svg.oval(Vector2(i * 0.24, 1.45), 0.22, 0.17), mata.lerp(c[1], 0.15 + 0.1 * (i % 2)))
			_chao(1.55, Color("7fa850"), 0.0)
			var k := Color("d9c9a0")
			for i in 9: _ret(1.5 - (1.0 - i * 0.085), 1.62 - (i + 1) * 0.105, 2.0 - i * 0.17, 0.11, k.darkened(0.03 * (i % 2)))
			for i in 9: _ret(1.5 - (1.0 - i * 0.085), 1.62 - (i + 1) * 0.105, 2.0 - i * 0.17, 0.018, k.lightened(0.25))
			_p("1.3,1.62 1.36,0.68 1.64,0.68 1.7,1.62", k.lightened(0.12))
			for i in 24: _ret(1.32, 0.7 + i * 0.038, 0.36, 0.008, Color(c[2], 0.35))
			_ret(1.26, 0.44, 0.48, 0.24, k)
			_arcos(1.42, 0.68, 0.16, 0.17, 1, c[2], 0.9)
			_ret(1.22, 0.41, 0.56, 0.04, k.lightened(0.2))
			for i in 4: _palmeira(0.15 + i * 0.12 + (2.2 if i > 1 else 0.0), 2.05, 0.9 + 0.2 * (i % 2), 0.2 * (1 if i < 2 else -1), mata.darkened(0.2))
		"havana":
			_nuvens(2)
			for i in 5:
				var x := -0.05 + i * 0.64
				var k := Color(["8fd0c0", "f2c96a", "f0a0a0", "a8c8e8", "e8b07a"][i])
				var h := 1.0 + 0.12 * ((i * 2) % 3)
				_ret(x, 1.6 - h, 0.63, h, k)
				_ret(x, 1.6 - h, 0.63, 0.06, c[3])
				_arcos(x + 0.03, 1.6, 0.57, 0.36, 2, c[2], 0.66)
				for l in 2:
					_arcos(x + 0.06, 1.14 - l * 0.33, 0.5, 0.2, 2, Color("3f7f78") if l else c[3], 0.5)
					_ret(x + 0.04, 1.15 - l * 0.33, 0.55, 0.02, c[2])
				_ret(x + 0.61, 1.6 - h, 0.02, h, Color(c[2], 0.35))
			_ret(-0.1, 1.6, 3.2, 0.5, Color("8a8f92"))
			if novo:
				_carro(1.45, 1.86, 0.95, Color("e0486a"))
			_palmeira(2.8, 1.75, 1.3, 0.06)
		"cartagena":
			_astro(2.4, 0.9, 0.28)
			_casario(0.1, 2.9, 1.3, 1.36, 2, CASAS, Color("c4573a"), 0.0, 0.22)
			_ret(1.0, 0.72, 0.5, 0.65, Color("e8b04a"))
			_perfil(1.25, 0.74, 1.0, "0.13,0 0.13,0.2 0.1,0.22 0.1,0.3 0.05,0.42 0,0.5", Color("d8602f"))
			_ret(1.12, 0.6, 0.26, 0.02, c[3])
			_cupula(1.85, 1.0, 0.45, Color("c4573a"))
			_ret(-0.1, 1.42, 3.2, 0.26, Color("b59a78"))
			for i in 14: _ret(i * 0.24 - 0.05, 1.36, 0.14, 0.08, Color("b59a78"))
			for i in 4: _ret(-0.1, 1.48 + i * 0.05, 3.2, 0.006, Color(c[2], 0.3))
			_p("-0.05,1.3 0.45,1.36 0.42,1.7 -0.05,1.7", Color("a88a68"))
			_perfil(0.3, 1.36, 0.3, "0.3,0 0.3,0.4 0.2,0.62 0,0.75", Color("a88a68"))
			_mar(1.68, Color("2f8a9a"), 2.4)
			_palmeira(2.75, 1.85, 1.05, -0.12)
		"machu":
			_serra(1.2, 0.8, 3, _longe(0.62), 0.0, false)
			s.pinta(Svg.curva(PackedVector2Array([Vector2(1.2, 1.5), Vector2(1.2, 1.5), Vector2(1.55, 0.95), Vector2(1.8, 0.35), Vector2(1.95, 0.24), Vector2(2.1, 0.36), Vector2(2.3, 0.9), Vector2(2.7, 1.5), Vector2(2.7, 1.5)]), true), Color("4f7a56").lerp(c[1], 0.15))
			for i in 4: s.borrao(Vector2(r.randf() * 3, 1.1 + r.randf() * 0.2), 0.6, 0.07, Color(c[3], 0.75))
			_chao(1.42, Color("6f9a52"), 0.08)
			for l in 6:
				var y := 1.5 + l * 0.09
				s.traco(Svg.curva(PackedVector2Array([Vector2(-0.1, y + 0.05), Vector2(0.7, y - 0.02), Vector2(1.6, y + 0.05), Vector2(3.1, y - 0.03)])), Color("b5a68a"), 0.032)
			for i in 11:
				var x := 0.35 + (i % 6) * 0.42 + 0.1 * (i / 6)
				var y := 1.5 + (i / 6) * 0.22 + 0.03 * (i % 3)
				_ret(x, y - 0.12, 0.26, 0.13, Color("c9bb9c"))
				_p("0,0 0.26,0 0.24,-0.02 0.2,-0.14 0.02,-0.02", Color("c9bb9c"), x, y - 0.11)
				_ret(x + 0.1, y - 0.08, 0.05, 0.09, c[2])
			_lhama(2.62, 1.96, 0.5)
		"buenosaires":
			_astro(2.35, 0.8, 0.26)
			_casario(-0.05, 1.1, 1.62, 1.62, 1, ["f0dcb8", "e9c9a0"], Color("5b6a78"), 0.0, 0.42)
			_casario(1.95, 3.1, 1.62, 1.62, 1, ["f0dcb8", "e9c9a0", "c98a9a"], Color("5b6a78"), 0.0, 0.46)
			if novo:
				_perfil(1.52, 1.68, 1.0, "0.11,0 0.075,1.28 0,1.45", c[3], 0.28)
				_ret(1.505, 0.42, 0.03, 0.07, c[2])
			_ret(-0.1, 1.68, 3.2, 0.5, c[2])
			for i in 7: _p("0,0 0.09,0 %f,0.16 %f,0.16" % [0.12 + (i - 3) * 0.05, -0.02 + (i - 3) * 0.05], c[3], 0.15 + i * 0.42, 1.82)
			for i in 9:
				var x := 0.05 + i * 0.36
				if absf(x - 1.5) < 0.2: continue
				_ret(x, 1.45, 0.02, 0.24, c[2])
				for q in 3: s.pinta(Svg.oval(Vector2(x - 0.07 + q * 0.08, 1.42 - 0.04 * (q % 2)), 0.09, 0.075), Color("a878d0"))
		"patagonia":
			_nuvens(2)
			_serra(1.35, 0.4, 5, _longe(0.55), 0.4)
			_p("0.7,1.42 1.0,1.0 1.12,1.05 1.28,0.55 1.36,0.62 1.5,0.18 1.62,0.4 1.7,0.36 1.82,0.75 1.95,0.68 2.1,1.02 2.4,1.42", Color("8a7a86"))
			_p("1.5,0.18 1.62,0.4 1.7,0.36 1.82,0.75 1.95,0.68 2.1,1.02 2.4,1.42 1.75,1.42 1.66,0.9", Color(c[2], 0.28))
			_p("1.0,1.0 1.12,1.05 1.2,0.82 1.26,1.0 1.42,0.95 1.5,1.12 1.7,1.0 1.86,1.12 2.1,1.02 2.4,1.42 0.7,1.42", c[3])
			_mar(1.42, Color("2f9ab0"), 1.5)
			_chao(1.74, Color("d9b45a"), 0.05)
			for i in 34: _traco("%f,2.0 %f,%f" % [i * 0.09, i * 0.09 + 0.03, 1.82 - r.randf() * 0.08], Color("a87a2a"), 0.012)
			_lhama(0.6, 1.92, 0.5)
			_lhama(1.0, 1.88, 0.38)
		"atacama":
			_estrelas(170)
			s.borrao(Vector2(1.6, 0.4), 1.5, 0.16, Color(c[3], 0.25), -24.0)
			_serra(1.35, 0.3, 3, _longe(0.3))
			_perfil(1.75, 1.38, 1.0, "0.9,0 0.45,0.32 0.14,0.6 0.05,0.58 0,0.58", _longe(0.18))
			_p("1.61,0.78 1.7,0.8 1.8,0.8 1.89,0.78 2.0,0.88 1.88,0.88 1.8,0.96 1.72,0.87 1.6,0.94 1.52,0.87", c[3])
			_chao(1.44, Color("8a5a6a"), 0.01)
			for i in 26: s.traco(Svg.curva(PackedVector2Array([Vector2(r.randf() * 3, r.randf_range(1.5, 1.95)), Vector2(r.randf() * 3, r.randf_range(1.5, 1.95))])), Color(c[3], 0.12), 0.012)
			_cacto(0.5, 1.9, 0.75, c[2])
			_cacto(2.6, 1.84, 0.5, c[2])
			_lhama(1.35, 1.86, 0.42)
		"rio":
			_astro(0.62, 0.95, 0.3)
			_serra(1.3, 0.4, 3, _longe(0.6), 0.0, false)
			s.pinta(Svg.curva(PackedVector2Array([Vector2(1.55, 1.5), Vector2(1.55, 1.5), Vector2(1.95, 0.95), Vector2(2.25, 0.62), Vector2(2.42, 0.55), Vector2(2.6, 0.62), Vector2(2.85, 1.0), Vector2(3.2, 1.3), Vector2(3.2, 1.6), Vector2(3.2, 1.6)]), true), _longe(0.35))
			if novo:
				_perfil(2.42, 0.58, 0.36, "0.07,0 0.07,0.12 0.09,0.14 0.05,0.62 0.42,0.64 0.42,0.71 0.05,0.74 0.045,0.86 0,0.88", c[3], 0.15)
			s.pinta(Svg.curva(PackedVector2Array([Vector2(0.55, 1.5), Vector2(0.55, 1.5), Vector2(0.72, 1.1), Vector2(0.92, 0.8), Vector2(1.08, 0.76), Vector2(1.24, 0.88), Vector2(1.36, 1.2), Vector2(1.42, 1.5), Vector2(1.42, 1.5)]), true), _longe(0.18))
			s.pinta(Svg.curva(PackedVector2Array([Vector2(1.3, 1.5), Vector2(1.3, 1.5), Vector2(1.5, 1.24), Vector2(1.8, 1.22), Vector2(2.0, 1.5), Vector2(2.0, 1.5)]), true), _longe(0.12))
			_traco("1.08,0.76 1.62,1.22", c[2], 0.008)
			_ret(1.3, 0.96, 0.07, 0.04, c[2])
			_mar(1.45, Color("2a7f9a"), 0.7)
			for i in 26: _ret(1.7 + i * 0.05, 1.38 + r.randf() * 0.1, 0.03, 0.1, c[3])
			_chao(1.84, Color("f0d8a0"), 0.03)
			for i in 10: s.traco(Svg.curva(PackedVector2Array([Vector2(-0.1 + i * 0.32, 2.02), Vector2(0.0 + i * 0.32, 1.94), Vector2(0.1 + i * 0.32, 2.0), Vector2(0.24 + i * 0.32, 1.94)])), c[2], 0.03)
			_palmeira(0.2, 2.02, 1.15, 0.2)
			_palmeira(2.85, 2.02, 1.0, -0.2)
		"saopaulo":
			_estrelas(20)
			_predios(1.4, 0.85, _longe(0.5), 0.3, 0.13)
			_perfil(0.75, 1.6, 1.0, "0.24,0 0.24,0.65 0.18,0.66 0.18,0.85 0.11,0.86 0.11,1.02 0.05,1.05 0.02,1.1 0.01,1.35 0,1.35", _longe(0.25))
			_janelas(0.6, 0.62, 0.3, 0.85, 0.65)
			_predios(1.62, 0.55, _longe(0.18), 0.45, 0.17)
			if novo:
				_p("2.0,1.75 2.16,1.0 2.12,0.35 2.18,0.35 2.24,0.98 2.4,1.75 2.33,1.75 2.2,1.08 2.07,1.75", c[3])
				_ret(1.1, 1.56, 2.1, 0.045, c[3])
				for i in 9:
					_traco("2.14,%f %f,1.57" % [0.42 + i * 0.045, 1.15 + i * 0.1], Color(c[4], 0.8), 0.008)
					_traco("2.16,%f %f,1.57" % [0.42 + i * 0.045, 3.15 - i * 0.1], Color(c[4], 0.8), 0.008)
			_ret(-0.1, 1.72, 3.2, 0.4, c[2])
			for i in 16: _ret(r.randf() * 3, 1.78 + (i % 4) * 0.06, r.randf_range(0.1, 0.35), 0.014, Color("ff5a4a", 0.9) if i % 2 else Color(c[3], 0.9))
		"salvador":
			_nuvens(2)
			_casario(-0.05, 1.7, 1.0, 1.55, 4, ["f2b13c", "e0607a", "5fb0c8", "8ac07a", "f7f0dc", "c87ad0"], Color("c4573a"), 0.0, 0.24)
			_ret(1.7, 0.92, 1.4, 0.1, Color("6f9a52"))
			_p("1.7,1.0 3.1,1.0 3.1,1.7 1.7,1.7", Color("8a6f58"))
			for i in 9: s.pinta(Svg.oval(Vector2(1.75 + i * 0.17, 1.1 + 0.05 * (i % 3)), 0.12, 0.09), mata.lerp(verde, 0.4))
			_ret(2.05, 0.55, 0.2, 1.15, c[3])
			_ret(2.5, 0.75, 0.2, 0.95, c[3])
			_ret(2.0, 0.62, 1.1, 0.12, c[3])
			for i in 12: _ret(2.13, 0.8 + i * 0.075, 0.05, 0.04, Color(c[2], 0.6))
			for i in 9: _ret(2.3 + i * 0.09, 0.66, 0.05, 0.05, Color(c[2], 0.6))
			_ret(1.98, 0.5, 0.34, 0.07, c[3])
			_mar(1.68, Color("1f8fb0"), 2.3)
			for i in 3: _barco(0.45 + i * 0.8, 1.84, 0.42, Color("c8302a"), [Color("f2b13c"), c[3], Color("5fb0c8")][i])
		"amazonia":
			_astro(2.2, 0.55, 0.24)
			for l in 4:
				for i in 20: s.pinta(Svg.oval(Vector2(i * 0.17 + r.randf() * 0.1, 1.08 + l * 0.1 + r.randf() * 0.04), 0.14, 0.1), mata.lerp(c[1], 0.62 - l * 0.17))
				s.borrao(Vector2(1.5, 1.12 + l * 0.1), 1.6, 0.04, Color(c[3], 0.4))
			s.pinta(Svg.curva(PackedVector2Array([Vector2(2.0, 1.26), Vector2(1.2, 1.36), Vector2(1.5, 1.5), Vector2(2.3, 1.62), Vector2(1.6, 1.8), Vector2(0.6, 2.1), Vector2(0.6, 2.1), Vector2(3.0, 2.1), Vector2(3.0, 2.1), Vector2(3.05, 1.7), Vector2(2.6, 1.5), Vector2(1.7, 1.4), Vector2(2.2, 1.28)]), true), c[1].lerp(c[4], 0.25))
			s.pinta(Svg.curva(PackedVector2Array([Vector2(1.75, 1.8), Vector2(1.75, 1.8), Vector2(1.95, 1.88), Vector2(2.35, 1.87), Vector2(2.55, 1.77), Vector2(2.55, 1.77), Vector2(2.4, 1.93), Vector2(1.95, 1.94)]), true), c[2])
			_perfil(2.2, 1.88, 0.28, "0.1,0 0.12,0.4 0.05,0.55 0.07,0.75 0,0.82", c[2], 0.0)
			for q in [[0.35, 1.5], [2.95, 1.3]]:
				_ret(q[0] - 0.035, 2.0 - q[1], 0.07, q[1], c[2])
				for i in 9: s.pinta(Svg.oval(Vector2(q[0] + r.randfn(0, 0.24), 2.02 - q[1] + r.randfn(0, 0.08)), 0.22, 0.1), mata.darkened(0.25 + 0.1 * (i % 2)))
			_p("0,0 0.14,-0.1 0.3,-0.02 0.2,0.0 0.3,0.12 0.12,0.05 -0.1,0.1", Color("d8302a"), 1.05, 0.62)
			_p("0,0 0.14,-0.1 0.3,-0.02 0.2,0.0 0.3,0.12 0.12,0.05 -0.1,0.1", Color("2f7fd0"), 1.45, 0.45, 0.8)
		"sertao":
			_astro(2.2, 0.6, 0.32)
			_serra(1.38, 0.3, 2, _longe(0.6), 0.0, false)
			_chao(1.44, Color("d98a4a"), 0.03)
			for q in [[0.55, 1.62, 0.42, 0.26], [1.05, 1.68, 0.3, 0.18], [0.75, 1.42, 0.24, 0.22]]: s.pinta(Svg.oval(Vector2(q[0], q[1] - q[3] * 0.6), q[2], q[3]), Color("b5866a")); s.pinta(Svg.oval(Vector2(q[0] + q[2] * 0.3, q[1] - q[3] * 0.4), q[2] * 0.6, q[3] * 0.7), Color(c[2], 0.2))
			_ret(1.85, 1.18, 0.42, 0.4, c[3])
			_p("1.82,1.19 2.06,0.95 2.3,1.19", c[3])
			_ret(2.05, 0.82, 0.02, 0.15, c[2])
			_ret(2.01, 0.86, 0.1, 0.02, c[2])
			_arcos(1.98, 1.58, 0.16, 0.22, 1, Color("2f6fb0"), 0.9)
			for x in [1.9, 2.16]: _ret(x, 1.28, 0.06, 0.1, Color("2f6fb0"))
			_chao(1.74, Color("b5602f"), 0.04)
			_cacto(2.65, 1.95, 0.85, mata)
			_cacto(0.3, 1.98, 0.6, mata)
			for i in 9: _ret(0.1 + i * 0.35, 1.78, 0.02, 0.16, Color("5a3a28"))
			_ret(-0.1, 1.82, 3.2, 0.012, Color("5a3a28"))
		"lencois":
			_nuvens(3)
			_chao(1.12, Color("f2ead8"), 0.05)
			for i in 5:
				var y := 1.22 + i * 0.17
				var x := 0.3 + (i * 1.13 - floorf(i * 1.13 / 2.4) * 2.4)
				var t := 0.4 + i * 0.12
				s.pinta(Svg.curva(PackedVector2Array([Vector2(x - t, y), Vector2(x - t * 0.3, y - 0.05 * t), Vector2(x + t * 0.6, y - 0.03 * t), Vector2(x + t, y + 0.03), Vector2(x + t * 0.5, y + 0.14 * t), Vector2(x - t * 0.4, y + 0.12 * t)]), true), Color("22a8b8"))
				s.pinta(Svg.curva(PackedVector2Array([Vector2(x - t * 0.7, y + 0.01), Vector2(x, y - 0.01 * t), Vector2(x + t * 0.6, y + 0.02), Vector2(x, y + 0.05 * t)]), true), Color("5fd6d0"))
				s.pinta(Svg.curva(PackedVector2Array([Vector2(-0.2, y + 0.12), Vector2(-0.2, y + 0.12), Vector2(x - t * 0.5, y + 0.13 * t), Vector2(x + t * 0.5, y + 0.15 * t), Vector2(3.2, y + 0.06), Vector2(3.2, y + 0.06), Vector2(3.2, y + 0.16), Vector2(1.5, y + 0.26), Vector2(-0.2, y + 0.2)]), true), Color("fffaf0").darkened(0.04 * (i % 2)))
			for i in 2: _perfil(2.2 + i * 0.13, 1.42, 0.13, "0.12,0 0.14,0.4 0.05,0.6 0.09,0.8 0,0.95", [Color("d8502a"), c[2]][i], 0.0)
		"ouropreto":
			_serra(1.2, 0.6, 3, _longe(0.62), 0.0, false)
			s.borrao(Vector2(1.5, 1.05), 1.6, 0.1, Color(c[3], 0.7))
			_perfil(2.28, 0.86, 0.34, "0.3,0 0.18,0.4 0.28,0.5 0.2,0.62 0,0.66", _longe(0.62), 0.0)
			_chao(1.3, verde, 0.08)
			_casario(-0.05, 3.05, 1.42, 1.9, 4, ["f7f2e4", "f7f2e4", "fbf6ea"], Color("a8553a"), 0.02, 0.22)
			var x := 1.35
			_ret(x - 0.3, 0.82, 0.6, 0.72, Color("fbf6ea"))
			for l in [-1.0, 1.0]:
				_ret(x + l * 0.38 - 0.1, 0.66, 0.2, 0.88, Color("fbf6ea"))
				_ret(x + l * 0.38 - 0.11, 0.64, 0.22, 0.035, Color("b5764a"))
				_cupula(x + l * 0.38, 0.65, 0.2, Color("b5764a"), 0.9)
				_arcos(x + l * 0.38 - 0.05, 0.86, 0.1, 0.14, 1, c[2], 0.9)
				_ret(x + l * 0.28 - 0.012, 0.66, 0.024, 0.88, Color("b5764a"))
			s.pinta(Svg.curva(PackedVector2Array([Vector2(x - 0.29, 0.84), Vector2(x - 0.22, 0.72), Vector2(x - 0.1, 0.72), Vector2(x, 0.6), Vector2(x + 0.1, 0.72), Vector2(x + 0.22, 0.72), Vector2(x + 0.29, 0.84)]), true), Color("fbf6ea"))
			_ret(x - 0.01, 0.48, 0.02, 0.14, c[2])
			_ret(x - 0.04, 0.52, 0.08, 0.018, c[2])
			s.pinta(Svg.oval(Vector2(x, 0.93), 0.06, 0.06), Color("b5764a"))
			for l in [-0.17, 0.17]: _ret(x + l - 0.04, 1.05, 0.08, 0.15, c[2])
			_arcos(x - 0.09, 1.54, 0.18, 0.3, 1, Color("2f6f5a"), 0.9)
		"locarno":
			_estrelas(40)
			_serra(1.3, 0.75, 3, _longe(0.45), 0.25)
			_casario(-0.05, 3.05, 1.35, 1.5, 2, ["e8b04a", "e9c9a0", "d9674a"], Color("8a4a35"), 0.0, 0.24)
			_ret(0.95, 0.72, 1.3, 0.72, c[2])
			_ret(0.99, 0.76, 1.22, 0.62, c[3])
			_p("0,0 0.5,-0.3 0.8,-0.16 1.22,-0.42 1.22,0", Color("6f86a0"), 0.99, 1.38)
			s.pinta(Svg.oval(Vector2(1.32, 0.95), 0.09, 0.09), c[4])
			for x in [1.0, 2.17]: _ret(x, 1.42, 0.04, 0.3, c[2])
			_ret(-0.1, 1.6, 3.2, 0.5, c[2])
			for l in 5: for i in 26: s.pinta(Svg.oval(Vector2(i * 0.125 - 0.02 + 0.06 * (l % 2), 1.62 + l * 0.085), 0.035, 0.04), Color("e8c02a") if (i * 7 + l * 3) % 5 else Color("2a2620"))
		"karlovy":
			_nuvens(2)
			_serra(1.3, 0.5, 4, mata.lerp(c[1], 0.3), 0.0, false)
			_casario(-0.05, 3.05, 1.25, 1.42, 2, ["f2d5a0", "f0b8a8", "c8dcb8", "f7f0dc", "a8c8e0"], Color("6a7a80"), 0.0, 0.34)
			_ret(0.5, 1.22, 2.0, 0.1, c[3])
			for i in 11: _ret(0.58 + i * 0.2, 1.06, 0.03, 0.16, c[3])
			for i in 12: _perfil(0.56 + i * 0.172, 1.68, 1.0, "0.035,0 0.027,0.03 0.025,0.34 0.035,0.36 0,0.36", c[3])
			_ret(0.45, 1.66, 2.1, 0.06, c[3].darkened(0.1))
			_mar(1.72, Color("4f8a8a"), 1.5)
			for i in 3: s.borrao(Vector2(1.1 + i * 0.4, 1.5), 0.08, 0.2, Color(1, 1, 1, 0.55))
		"sansebastian":
			_nuvens(2)
			_mar(1.0, Color("1f86b0"), 1.4)
			s.pinta(Svg.curva(PackedVector2Array([Vector2(-0.2, 1.15), Vector2(-0.2, 1.15), Vector2(0.1, 0.7), Vector2(0.4, 0.62), Vector2(0.75, 0.95), Vector2(0.95, 1.12), Vector2(0.95, 1.12)]), true), mata)
			s.pinta(Svg.oval(Vector2(1.6, 1.07), 0.3, 0.11), mata.lerp(c[1], 0.2))
			s.pinta(Svg.curva(PackedVector2Array([Vector2(2.2, 1.15), Vector2(2.2, 1.15), Vector2(2.55, 0.72), Vector2(2.85, 0.68), Vector2(3.2, 0.8), Vector2(3.2, 1.3), Vector2(3.2, 1.3)]), true), mata.lerp(c[1], 0.1))
			_ret(2.72, 0.5, 0.06, 0.2, c[3])
			s.pinta(Svg.curva(PackedVector2Array([Vector2(-0.2, 1.2), Vector2(0.2, 1.42), Vector2(1.5, 1.62), Vector2(2.8, 1.42), Vector2(3.2, 1.2), Vector2(3.2, 2.1), Vector2(-0.2, 2.1)]), true), Color("f3dfa8"))
			for i in 16: s.pinta(Svg.oval(Vector2(0.2 + i * 0.175, 1.7 - 0.09 * absf(i - 7.5) / 7.5 + 0.05 * (i % 2)), 0.055, 0.025), Color(CASAS[i % 8]))
			_ret(-0.1, 1.84, 3.2, 0.3, c[3])
			for i in 16: s.traco(Svg.oval(Vector2(0.05 + i * 0.2, 1.86), 0.07, 0.07), c[2].lerp(c[1], 0.3), 0.014)
			_ret(-0.1, 1.77, 3.2, 0.02, c[2].lerp(c[1], 0.3))
		"mardelplata":
			_nuvens(3)
			_predios(1.35, 0.75, Color("b8a890").lerp(c[1], 0.35), 0.3, 0.17)
			_ret(1.0, 0.98, 1.5, 0.42, Color("b5523a"))
			for i in 9: _ret(1.05 + i * 0.165, 1.08, 0.08, 0.26, c[3])
			for x in [1.0, 1.7, 2.38]: _p("-0.05,0 0.09,-0.18 0.23,0", Color("5b6a78"), x - 0.03, 0.99, 1.0)
			_chao(1.42, Color("f0d8a0"), 0.0)
			_mar(1.62, Color("2f86a0"), 0.6)
			for i in 14: _p("0,0 0.12,0 0.09,-0.13 0.03,-0.13", Color([c[4], c[3], Color("3f86c0")][i % 3]), 0.05 + i * 0.21, 1.58)
			for q in [[0.55, 1.96, 0.5], [2.35, 1.93, 0.42]]: s.pinta(Svg.curva(PackedVector2Array([Vector2(q[0] - q[2] * 0.9, q[1]), Vector2(q[0] - q[2] * 0.3, q[1] - q[2] * 0.36), Vector2(q[0] + q[2] * 0.15, q[1] - q[2] * 0.72), Vector2(q[0] + q[2] * 0.34, q[1] - q[2] * 0.95), Vector2(q[0] + q[2] * 0.58, q[1] - q[2] * 0.86), Vector2(q[0] + q[2] * 0.42, q[1] - q[2] * 0.68), Vector2(q[0] + q[2] * 0.4, q[1] - q[2] * 0.2), Vector2(q[0] + q[2] * 0.55, q[1])]), true), Color("4a342a"))
		"sitges":
			_astro(0.7, 0.9, 0.3)
			_mar(1.15, Color("3f7f9a"), 0.7)
			_p("1.1,2.1 1.35,1.35 1.7,1.18 3.1,1.15 3.1,2.1", Color("b59a78"))
			for i in 7: _ret(1.4 + i * 0.25, 1.35 + (i % 2) * 0.2, 0.18, 0.012, Color(c[2], 0.35))
			_ret(1.75, 0.85, 0.85, 0.36, Color("d99a6a"))
			_p("1.72,0.86 2.17,0.66 2.63,0.86", Color("a8553a"))
			_perfil(1.8, 1.2, 1.0, "0.14,0 0.14,0.78 0.16,0.8 0.12,0.84 0.12,0.96 0,1.06", Color("e5ad7c"))
			_arcos(1.72, 0.6, 0.16, 0.16, 1, c[2], 0.7)
			s.pinta(Svg.oval(Vector2(2.3, 0.98), 0.06, 0.06), c[2])
			_casario(2.6, 3.1, 1.16, 1.16, 1, ["f7f0dc", "e9c9a0"], Color("a8553a"), 0.0, 0.24)
			_palmeira(1.55, 1.3, 0.55, -0.1)
			_chao(1.86, Color("f0cf92"), 0.03)
			_p("0,0 0.06,-0.3 0.02,-0.42 0.1,-0.55 0.24,-0.56 0.32,-0.44 0.29,-0.3 0.36,0", c[2], 0.35, 1.98, 0.9)
			for q in [0.43, 0.53]: s.pinta(Svg.oval(Vector2(q, 1.56), 0.022, 0.018), c[4])
		"ouagadougou":
			_astro(2.35, 0.7, 0.32)
			_serra(1.42, 0.12, 3, _longe(0.6), 0.0, false)
			_chao(1.46, Color("cf7a3a"), 0.01)
			for q in [[0.3, 0.5], [0.72, 0.4], [2.45, 0.5]]:
				_perfil(q[0], 1.62, q[1], "0.42,0 0.42,0.55 0.3,0.62 0,0.66", Color("b5663a"))
				_perfil(q[0], 1.62 - q[1] * 0.52, q[1], "0.56,0 0,0.62", Color("d9a84a"))
				_arcos(q[0] - 0.05, 1.62, 0.1, 0.17, 1, c[2], 0.9)
			for i in 3: _perfil(1.5, 1.68 - i * 0.24, 1.0 - i * 0.16, "0.2,0 0.2,0.03 0.13,0.07 0.13,0.2 0.2,0.24 0,0.24", [Color("d8302a"), c[3], Color("2f8a4a")][i])
			_perfil(1.5, 0.97, 0.7, "0.03,0 0.03,0.1 0.2,0.16 0.2,0.32 0,0.32", c[4])
			_p("1.36,0.78 1.64,0.78 1.64,0.7 1.36,0.7", c[2])
			_traco("1.06,1.74 1.94,1.74", c[2], 0.05)
			for q in [[2.05, 1.72, 0.7]]:
				_traco("%f,%f %f,%f" % [q[0], q[1], q[0] + 0.02, q[1] - 0.6 * q[2]], c[2], 0.09)
				for a in [-0.4, -0.2, 0.0, 0.22, 0.4]: _traco("%f,%f %f,%f" % [q[0] + 0.01, q[1] - 0.4, q[0] + a * 0.7, q[1] - 0.72], c[2], 0.03)
				for a in [-0.4, -0.2, 0.0, 0.22, 0.4]: s.pinta(Svg.oval(Vector2(q[0] + a * 0.72, q[1] - 0.75), 0.1, 0.045), mata)
			_chao(1.78, Color("a8552a"), 0.0)
		"roterda":
			_nuvens(3)
			_predios(1.42, 0.8, _longe(0.55), 0.15, 0.2)
			_p("2.1,1.45 2.1,0.5 2.32,0.5 2.32,0.7 2.55,0.7 2.55,1.45", _longe(0.3))
			_janelas(2.12, 0.55, 0.4, 0.85, 0.5)
			if novo:
				_p("1.1,1.62 1.2,1.0 0.98,0.4 1.05,0.36 1.3,1.0 1.22,1.62", c[3])
				_ret(-0.1, 1.42, 3.2, 0.05, c[2])
				for i in 9: _traco("%f,%f %f,1.43" % [1.04 + i * 0.022, 0.42 + i * 0.05, 1.35 + i * 0.17], c[3], 0.009)
				_traco("1.02,0.42 -0.1,1.4", c[3], 0.02)
			_mar(1.55, Color("4a7a8a"), 1.6)
			_p("0.4,1.7 1.5,1.7 1.4,1.84 0.52,1.84", Color("b5302a"))
			for i in 8: _ret(0.55 + i * 0.105, 1.6 - 0.09 * (i % 2), 0.1, 0.1 + 0.09 * (i % 2), Color([c[4], Color("3f7fb0"), c[3]][i % 3]))
		"gramado":
			_serra(1.25, 0.5, 4, mata.lerp(c[1], 0.45), 0.0, false)
			for i in 9: _pinheiro(0.1 + i * 0.36, 1.45, r.randf_range(0.5, 0.85), mata.lerp(c[1], 0.15))
			for q in [[0.15, 0.7, "e8d3a8"], [1.05, 0.95, "f2e4c4"], [2.15, 0.75, "e0c090"]]:
				var w: float = q[1]
				var x: float = q[0]
				_ret(x, 1.68 - w * 0.5, w, w * 0.5, Color(q[2]))
				_p("-0.12,0 0.5,-0.62 1.12,0", Color("7a4630"), x, 1.7 - w * 0.5, w)
				_p("0.02,0 0.5,-0.48 0.98,0", Color(q[2]), x, 1.7 - w * 0.5, w)
				for i in 3: _ret(x + w * (0.08 + i * 0.42), 1.7 - w * 0.5, w * 0.03, w * 0.5, Color("7a4630"))
				_traco("%f,%f %f,%f" % [x, 1.7 - w * 0.5, x + w, 1.7 - w * 0.5], Color("7a4630"), 0.025)
				for i in 2:
					_ret(x + w * (0.16 + i * 0.42), 1.76 - w * 0.42, w * 0.24, w * 0.16, c[4])
					for z in 5: s.pinta(Svg.oval(Vector2(x + w * (0.17 + i * 0.42 + z * 0.055), 1.77 - w * 0.25), 0.025, 0.022), Color("d8405a"))
				_ret(x + w * 0.42, 1.7 - w * 0.72, w * 0.16, w * 0.13, c[4])
			_chao(1.72, verde, 0.0)
			for i in 30: s.pinta(Svg.oval(Vector2(r.randf() * 3, r.randf_range(1.8, 1.98)), 0.075, 0.06), [Color("6f86e0"), Color("8a9af0"), Color("a88ae8")][i % 3])
		"toronto":
			_estrelas(30)
			_predios(1.52, 0.75, _longe(0.4), 0.45, 0.15)
			if novo:
				_perfil(1.15, 1.6, 1.0, "0.06,0 0.03,0.9 0.12,0.96 0.13,1.02 0.09,1.07 0.025,1.09 0.025,1.22 0.04,1.24 0.012,1.27 0.008,1.52 0,1.52", c[3].darkened(0.12))
				_ret(1.04, 0.6, 0.22, 0.02, Color("e0508a"))
				_perfil(1.7, 1.6, 1.0, "0.36,0 0.36,0.14 0.28,0.24 0.12,0.3 0,0.31", c[3].darkened(0.2))
			_mar(1.58, Color("1c2f5a"), 1.2)
			for i in 26: _ret(r.randf() * 3, 1.6 + r.randf() * 0.05, 0.02, r.randf_range(0.1, 0.28), Color([c[4], Color("e0508a"), Color("57c0e0")][i % 3], 0.4))
			s.pinta(Svg.oval(Vector2(0.35, 2.0), 0.5, 0.12) + Svg.oval(Vector2(2.75, 2.02), 0.5, 0.13), c[2])
			for i in 5: _pinheiro(0.1 + i * 0.14 + (2.1 if i > 2 else 0.0), 1.98, r.randf_range(0.3, 0.5), c[2])
		"brasilia":
			_astro(0.6, 0.95, 0.34)
			_chao(1.42, Color("b5803f"), 0.0)
			if novo:
				_ret(0.9, 1.3, 1.75, 0.08, Color.WHITE)
				_ret(0.95, 1.38, 1.65, 0.08, Color(c[2], 0.7))
				for x in [1.66, 1.8]: _ret(x, 0.42, 0.095, 0.9, Color.WHITE)
				for x in [1.735, 1.875]: _ret(x, 0.42, 0.02, 0.9, Color(c[2], 0.35))
				_ret(1.7, 0.82, 0.16, 0.05, Color.WHITE)
				_perfil(1.2, 1.31, 1.0, "0.2,0 0.16,0.08 0.08,0.12 0,0.13", Color.WHITE)
				_perfil(2.3, 1.31, 1.0, "0.13,0 0.24,0.13 0.24,0.15 0,0.15", Color.WHITE)
			_mar(1.46, Color("a86a5a"), 1.75)
			_chao(1.68, Color("7f9a50"), 0.0)
			if novo:
				for a in 9:
					var u := -1.0 + a * 0.25
					s.traco(Svg.curva(PackedVector2Array([Vector2(0.55 + u * 0.36, 1.95), Vector2(0.55 + u * 0.13, 1.6), Vector2(0.55 + u * 0.2, 1.36)])), Color.WHITE, 0.035)
				s.pinta(Svg.oval(Vector2(0.55, 1.93), 0.34, 0.03), c[2])
		"sundance":
			_serra(1.25, 1.0, 3, Color("7f9ac0"), 0.5)
			_serra(1.45, 0.4, 5, Color("dfe8f0"), 0.0, false)
			for i in 12: _pinheiro(0.05 + i * 0.27, 1.5 + 0.05 * (i % 3), r.randf_range(0.3, 0.6), Color("3f6a5a"))
			_chao(1.6, Color("f4f8fb"), 0.05)
			for q in [[0.45, 0.6, "8a4a30"], [1.25, 0.75, "a8583a"], [2.2, 0.62, "6f4030"]]:
				_ret(q[0], 1.72 - q[1] * 0.42, q[1], q[1] * 0.42, Color(q[2]))
				for i in 5: _ret(q[0], 1.74 - q[1] * 0.42 + i * q[1] * 0.085, q[1], 0.008, Color(c[2], 0.4))
				_p("-0.1,0 0.5,-0.42 1.1,0", Color.WHITE, q[0], 1.73 - q[1] * 0.42, q[1])
				_p("0.08,0 0.5,-0.29 0.92,0", Color(q[2]).darkened(0.15), q[0], 1.73 - q[1] * 0.42, q[1])
				for i in 2: _ret(q[0] + q[1] * (0.14 + i * 0.5), 1.78 - q[1] * 0.4, q[1] * 0.2, q[1] * 0.17, c[4])
			_chao(1.78, Color.WHITE, 0.03)
			for i in 70: s.pinta(Svg.oval(Vector2(r.randf() * 3, r.randf() * 2), 0.012, 0.012), Color(1, 1, 1, 0.9))
		"busan":
			_estrelas(40)
			_serra(1.3, 0.35, 3, _longe(0.35), 0.0, false)
			_predios(1.45, 0.95, _longe(0.25), 0.5, 0.13)
			_mar(1.45, Color("1c2f66"), 1.5)
			if novo:
				_ret(-0.1, 1.4, 3.2, 0.04, c[3])
				for x in [0.85, 2.15]:
					_ret(x - 0.05, 0.75, 0.03, 0.85, c[3])
					_ret(x + 0.05, 0.75, 0.03, 0.85, c[3])
					for i in 3: _ret(x - 0.05, 0.8 + i * 0.18, 0.12, 0.02, c[3])
				s.traco(Svg.curva(PackedVector2Array([Vector2(-0.3, 1.3), Vector2(0.86, 0.77), Vector2(1.5, 1.34), Vector2(2.16, 0.77), Vector2(3.3, 1.3)])), Color("e0508a"), 0.022)
				for i in 24: _ret(1.0 + i * 0.045, 0.8 + 0.5 * (1.0 - pow(absf(i * 0.045 - 0.5) / 0.6, 2.0)), 0.006, 0.6 - 0.5 * (1.0 - pow(absf(i * 0.045 - 0.5) / 0.6, 2.0)), Color([Color("e0508a"), c[4], Color("57c0e0")][i % 3], 0.8))
			for i in 34: _ret(r.randf() * 3, 1.48 + r.randf() * 0.1, 0.02, r.randf_range(0.1, 0.35), Color([c[4], Color("e0508a"), Color("57c0e0")][i % 3], 0.4))
			for q in [[0.45, 0.35], [2.6, 0.3]]:
				for i in 12: s.traco(Svg.reta(PackedVector2Array([Vector2(q[0], q[1]) + Vector2.from_angle(TAU * i / 12.0) * 0.07, Vector2(q[0], q[1]) + Vector2.from_angle(TAU * i / 12.0) * 0.22]), false), [Color("e0508a"), c[4]][i % 2], 0.014)
		_: _predios(1.6, 0.5, _longe(0.3))


# ---------------------------------------------------------------- bichos e veículos

func _camelo(x: float, y: float, k: float) -> void:
	_p("-0.5,-0.42 -0.42,-0.56 -0.3,-0.58 -0.2,-0.78 -0.08,-0.6 0.04,-0.8 0.16,-0.58 0.3,-0.5 0.4,-0.62 0.44,-0.88 0.54,-0.92 0.66,-0.86 0.64,-0.8 0.53,-0.78 0.48,-0.5 0.34,-0.34 0.3,0 0.25,0 0.23,-0.32 0.16,-0.3 0.14,0 0.09,0 0.08,-0.3 -0.24,-0.3 -0.26,0 -0.31,0 -0.32,-0.3 -0.38,-0.28 -0.4,0 -0.45,0 -0.46,-0.3", c[2], x, y, k)


func _girafa(x: float, y: float, k: float) -> void:
	_p("-0.32,-0.62 0.05,-0.72 0.2,-0.95 0.34,-1.36 0.36,-1.46 0.42,-1.46 0.56,-1.36 0.55,-1.31 0.42,-1.32 0.3,-0.85 0.2,-0.58 0.17,0 0.12,0 0.1,-0.45 0.03,-0.45 0.01,0 -0.04,0 -0.04,-0.44 -0.2,-0.42 -0.2,0 -0.25,0 -0.26,-0.4 -0.3,-0.4 -0.33,0 -0.37,0 -0.37,-0.45", c[2], x, y, k)


func _elefante(x: float, y: float, k: float) -> void:
	s.pinta(Svg.curva(PackedVector2Array([Vector2(x - 0.6 * k, y - 0.4 * k), Vector2(x - 0.45 * k, y - 0.8 * k), Vector2(x, y - 0.88 * k), Vector2(x + 0.3 * k, y - 0.92 * k), Vector2(x + 0.55 * k, y - 0.7 * k), Vector2(x + 0.58 * k, y - 0.3 * k), Vector2(x + 0.7 * k, y - 0.04 * k), Vector2(x + 0.58 * k, y - 0.02 * k), Vector2(x + 0.46 * k, y - 0.3 * k), Vector2(x + 0.35 * k, y - 0.42 * k)]), true), c[2])
	for q in [-0.52, -0.3, 0.05, 0.24]: _ret(x + q * k, y - 0.5 * k, 0.15 * k, 0.5 * k, c[2])
	_p("-0.3,-0.86 0.12,-0.92 0.14,-0.6 -0.3,-0.56", Color("d8302a"), x, y, k)
	_ret(x - 0.3 * k, y - 0.6 * k, 0.44 * k, 0.04 * k, c[4])


func _lhama(x: float, y: float, k: float) -> void:
	_p("-0.42,-0.62 -0.46,-0.7 -0.34,-0.72 0.1,-0.7 0.2,-0.8 0.22,-1.1 0.26,-1.22 0.3,-1.12 0.44,-1.06 0.43,-1.0 0.34,-0.98 0.34,-0.6 0.22,-0.4 0.21,0 0.15,0 0.14,-0.38 0.08,-0.38 0.06,0 0,0 0,-0.36 -0.22,-0.36 -0.23,0 -0.29,0 -0.3,-0.36 -0.34,-0.36 -0.36,0 -0.42,0 -0.42,-0.4", Color("f3e6cc").lerp(c[2], 0.12), x, y, k)
	_ret(x - 0.28 * k, y - 0.73 * k, 0.32 * k, 0.24 * k, Color("d8502a"))


func _canguru(x: float, y: float, k: float) -> void:
	_p("-0.75,-0.06 -0.4,-0.12 -0.25,-0.42 -0.05,-0.72 0.12,-0.92 0.14,-1.1 0.18,-0.98 0.24,-1.1 0.25,-0.95 0.4,-0.86 0.38,-0.8 0.24,-0.78 0.18,-0.6 0.3,-0.46 0.26,-0.42 0.12,-0.5 0.1,-0.3 0.02,-0.1 0.3,-0.06 0.3,0 -0.12,0 -0.14,-0.14 -0.3,-0.04 -0.72,0", c[2], x, y, k)


func _pinguim(x: float, y: float, k: float) -> void:
	_perfil(x, y, k, "0.18,0 0.22,0.3 0.17,0.65 0.12,0.78 0.12,0.92 0,1.0", Color("1d2530"), 0.0)
	_perfil(x, y - 0.04 * k, k, "0.1,0 0.14,0.3 0.09,0.58 0,0.64", Color.WHITE, 0.0)
	_p("0.1,-0.88 0.22,-0.84 0.1,-0.8", Color("f2952f"), x, y, k)


func _junco(x: float, y: float, k: float) -> void:
	_p("-0.5,-0.12 -0.4,0.04 0.36,0.04 0.55,-0.18 0.4,-0.08 -0.38,-0.08", Color("5a3322"), x, y, k)
	for q in [[-0.24, 0.62, 0.26], [0.14, 0.85, 0.34]]:
		_p("0,0 0.02,%f %f,%f %f,-0.02" % [-q[1], q[2], -q[1] * 0.75, q[2] * 1.05], Color("c8402a"), x + q[0] * k, y - 0.08 * k, k)
		for i in 4: _traco("%f,%f %f,%f" % [x + q[0] * k, y - (0.18 + i * q[1] * 0.2) * k, x + (q[0] + q[2]) * k, y - (0.15 + i * q[1] * 0.17) * k], Color(c[2], 0.6), 0.01)


func _carro(x: float, y: float, k: float, cor: Color) -> void:
	s.pinta(Svg.curva(PackedVector2Array([Vector2(x - 0.68 * k, y - 0.02 * k), Vector2(x - 0.7 * k, y - 0.16 * k), Vector2(x - 0.62 * k, y - 0.24 * k), Vector2(x - 0.28 * k, y - 0.26 * k), Vector2(x - 0.12 * k, y - 0.44 * k), Vector2(x + 0.22 * k, y - 0.45 * k), Vector2(x + 0.36 * k, y - 0.27 * k), Vector2(x + 0.66 * k, y - 0.28 * k), Vector2(x + 0.72 * k, y - 0.32 * k), Vector2(x + 0.7 * k, y - 0.02 * k)]), true, 0.1), cor)
	_p("-0.2,-0.27 -0.09,-0.4 0.05,-0.41 0.05,-0.27", c[1], x, y, k)
	_p("0.09,-0.27 0.09,-0.41 0.2,-0.4 0.29,-0.27", c[1], x, y, k)
	_ret(x - 0.68 * k, y - 0.13 * k, 1.36 * k, 0.03 * k, c[3])
	for q in [-0.42, 0.42]:
		s.pinta(Svg.oval(Vector2(x + q * k, y - 0.02 * k), 0.12 * k, 0.12 * k), Color("1a1c20"))
		s.pinta(Svg.oval(Vector2(x + q * k, y - 0.02 * k), 0.06 * k, 0.06 * k), c[3])
	s.pinta(Svg.oval(Vector2(x - 0.65 * k, y - 0.18 * k), 0.035 * k, 0.045 * k), c[3])
