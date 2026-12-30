class_name Letras
extends RefCounted
## Texto vira contorno vetorial: títulos de cartaz, letreiros em perspectiva, logotipos. Não usa a tela.

const BASE := 100
static var _fontes := {}
static var _glifos := {}
static var _trava := Mutex.new()


## Nome do arquivo em assets/fontes, com ajustes opcionais de fonte variável: "LeagueGothic:wdth=75" ou "LibreFranklin:wght=800".
static func fonte(nome: String) -> Font:
	_trava.lock()
	var f: Font = _fontes.get(nome)
	if f == null:
		var p := nome.split(":")
		f = load("res://assets/fontes/%s.ttf" % p[0])
		if f == null:
			f = load("res://assets/fontes/LeagueGothic.ttf")
		if p.size() > 1:
			var v := FontVariation.new()
			v.base_font = f
			var ts := TextServerManager.get_primary_interface()
			var d := {}
			for q in p[1].split(","):
				d[ts.name_to_tag(q.get_slice("=", 0))] = q.get_slice("=", 1).to_float()
			v.variation_opentype = d
			f = v
		_fontes[nome] = f
	_trava.unlock()
	return f


static func _glifo(rid: RID, idx: int) -> Array:
	var k := "%d|%d" % [rid.get_id(), idx]
	if _glifos.has(k):
		return _glifos[k]
	var c: Dictionary = TextServerManager.get_primary_interface().font_get_glyph_contours(rid, BASE, idx)
	var pts: PackedVector3Array = c.get("points", PackedVector3Array())
	var fins: PackedInt32Array = c.get("contours", PackedInt32Array())
	_glifos[k] = [pts, fins]
	return _glifos[k]


## Devolve {partes: [[contornos, x], ...], w, sobe, desce}, em unidades de altura de letra igual a tam.
static func forma(texto: String, nome: String, tam: float, espaco := 0.0) -> Dictionary:
	texto = Fala.arte(texto)
	var ts := TextServerManager.get_primary_interface()
	var f := fonte(nome)
	_trava.lock()
	var st := ts.create_shaped_text()
	ts.shaped_text_add_string(st, texto, f.get_rids(), BASE)
	var k := tam / BASE
	var x := 0.0
	var linhas := []
	for g in ts.shaped_text_get_glyphs(st):
		for r in maxi(int(g.repeat), 1):
			if g.font_rid.is_valid():
				linhas.append([_glifo(g.font_rid, g.index), Vector2(x + g.offset.x, g.offset.y)])
			x += g.advance + espaco * BASE
	var asc := ts.shaped_text_get_ascent(st)
	ts.free_rid(st)
	_trava.unlock()
	return {"g": linhas, "k": k, "w": maxf(0.0, (x - espaco * BASE) * k), "sobe": asc * k}


## Caminho SVG do texto com a base em pos. ancora: 0 esquerda, 0.5 centro, 1 direita. curva(Vector2) -> Vector2 deforma.
static func caminho(texto: String, nome: String, tam: float, pos := Vector2.ZERO, ancora := 0.0, espaco := 0.0, curva := Callable()) -> String:
	var fo := forma(texto, nome, tam, espaco)
	var o := pos - Vector2(fo.w * ancora, 0)
	var s := PackedStringArray()
	for q in fo.g:
		var pts: PackedVector3Array = q[0][0]
		var ini := 0
		for fim in q[0][1]:
			_contorno(s, pts, ini, fim, o, q[1], fo.k, curva)
			ini = fim + 1
	return "".join(s)


static func _contorno(s: PackedStringArray, pts: PackedVector3Array, a: int, b: int, o: Vector2, d: Vector2, k: float, curva: Callable) -> void:
	var n := b - a + 1
	if n < 2:
		return
	var p := PackedVector2Array(); var t := PackedInt32Array()
	for i in n:
		var v := pts[a + i]
		var q := o + (Vector2(v.x, v.y) + d) * k
		p.append(curva.call(q) if curva.is_valid() else q)
		t.append(int(v.z))
	var ini := 0
	while ini < n and t[ini] != 1:
		ini += 1
	var p0 := p[ini] if ini < n else (p[0] + p[n - 1]) * 0.5
	if ini == n:
		ini = -1
	s.append("M" + Svg.pt(p0))
	var i := 1
	while i <= n:
		var j := (ini + i) % n
		if t[j] == 1:
			s.append("L" + Svg.pt(p[j])); i += 1
		elif t[j] == 2:
			var c2 := p[(j + 1) % n]; var f := p[(j + 2) % n] if i + 2 <= n else p0
			s.append("C%s %s %s" % [Svg.pt(p[j]), Svg.pt(c2), Svg.pt(f)]); i += 3
		else:
			if i == n:
				s.append("Q%s %s" % [Svg.pt(p[j]), Svg.pt(p0)]); i += 1
			else:
				var g := (j + 1) % n
				if t[g] == 1:
					s.append("Q%s %s" % [Svg.pt(p[j]), Svg.pt(p[g])]); i += 2
				else:
					s.append("Q%s %s" % [Svg.pt(p[j]), Svg.pt((p[j] + p[g]) * 0.5)]); i += 1
	s.append("Z")


static func largura(texto: String, nome: String, tam: float, espaco := 0.0) -> float:
	return forma(texto, nome, tam, espaco).w


## Quebra o texto em até n linhas equilibradas.
static func quebra(texto: String, n: int) -> PackedStringArray:
	texto = Fala.arte(texto)
	var ps := texto.split(" ", false)
	if n <= 1 or ps.size() < 2:
		return PackedStringArray([texto])
	var alvo := float(texto.length()) / mini(n, ps.size())
	var l := PackedStringArray([""])
	for i in ps.size():
		var at := l[-1]
		var resta := ps.size() - i
		if at != "" and l.size() < n and (at.length() + ps[i].length() * 0.5 > alvo or resta <= n - l.size()):
			l.append(ps[i])
		else:
			l[-1] = (at + " " + ps[i]).strip_edges()
	return l


static var _caixas := {}


## Retângulo da tinta de verdade (não da linha), para tam 1. Base do texto em y = 0.
static func tinta(texto: String, nome: String, espaco := 0.0) -> Rect2:
	texto = Fala.arte(texto)
	var k := "%s|%s|%.3f" % [texto, nome, espaco]
	_trava.lock()
	var pronto = _caixas.get(k)
	_trava.unlock()
	if pronto != null:
		return pronto
	var fo := forma(texto, nome, 1.0, espaco)
	var a := Vector2(INF, INF)
	var b := Vector2(-INF, -INF)
	for q in fo.g:
		for v in q[0][0]:
			var p: Vector2 = (Vector2(v.x, v.y) + q[1]) * float(fo.k)
			a = a.min(p)
			b = b.max(p)
	var r := Rect2(a, b - a) if a.x < INF else Rect2(0, -0.7, maxf(fo.w, 0.1), 0.7)
	_trava.lock()
	if _caixas.size() > 4000: _caixas.clear()
	_caixas[k] = r
	_trava.unlock()
	return r
