class_name PainelLed
extends Node3D
## Tela de LED de verdade no cenário: o conteúdo é desenhado em 2D (bandeira, nome, marcas, relógio) e vira imagem na
## placa física. Só redesenha quando muda. Use os modelos prontos: campo, largada, relogio e faixa.
##   var p := PainelLed.novo(pai, Props.facing(onde, para_onde), 2.4, 1.3, PainelLed.campo)
##   p.muda({"titulo": "SALTO EM DISTÂNCIA", ...})
const FUNDO := Color("#05070b")
const PLACA := Color("#10161f")
const LETRA := Color("#f4f7f9")
const APAGADO := Color("#8d9aa8")
const AMBAR := Color("#ffc53a")
const VERDE := Color("#49e08c")
const VERMELHO := Color("#ff5a45")
const RAIAS := ["#e23a2e", "#f2f2ee", "#1f55c4", "#f5c21c", "#1f9a55", "#15161a", "#f07c1e", "#e78bb4"]

var dados := {}
var pinta := Callable()
var _vp: SubViewport
var _tela: Control
var _w := 1.0
var _h := 1.0


class Tela extends Control:
	var dono: PainelLed

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), FUNDO)
		if dono.pinta.is_valid():
			dono.pinta.call(self, size, dono.dados)


## w e h em metros; ponto = pixels por metro da imagem. O painel olha para +Z de t e a base fica em t.
static func novo(parent: Node, t: Transform3D, w: float, h: float, desenho: Callable, ponto := 300.0, forca := 1.25) -> PainelLed:
	var p := PainelLed.new()
	p.transform = t
	p.pinta = desenho
	p._w = w
	p._h = h
	parent.add_child(p)
	if DisplayServer.get_name() == "headless":
		return p
	var v := SubViewport.new()
	v.size = Vector2i(int(w * ponto), int(h * ponto))
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	v.msaa_2d = Viewport.MSAA_4X
	v.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	p.add_child(v)
	p._vp = v
	var c := Tela.new()
	c.dono = p
	c.size = Vector2(v.size)
	v.add_child(c)
	p._tela = c
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(w, h)
	q.mesh = qm
	q.position = Vector3(0, h * 0.5, 0)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/painel_led.gdshader")
	m.set_shader_parameter("tela", v.get_texture())
	m.set_shader_parameter("metros", Vector2(w, h))
	m.set_shader_parameter("forca", forca)
	q.material_override = m
	p.add_child(q)
	return p


func muda(d: Dictionary) -> void:
	if d == dados:
		return
	dados = d.duplicate(true)
	if _vp != null:
		_tela.queue_redraw()
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE


# ---------------------------------------------------------------- caixas

## Armário de alumínio de um painel: moldura fina, cantoneiras, alças, dissipador e portas de manutenção atrás.
static func caixa(b: Build, t: Transform3D, w: float, h: float, fundo := 0.13) -> void:
	var old := b.xf
	b.at(old * t)
	b.color(Color("#14171c"), 0.42).mat("metal_pintado")
	b.rbox(Vector3(0, h * 0.5, -fundo * 0.5 - 0.004), Vector3(w + 0.05, h + 0.05, fundo), 0.012)
	b.color(Color("#a7adb4"), 0.34).mat("metal_escovado")
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(s * (w * 0.5 + 0.016), h * 0.5, 0.001), Vector3(0.020, h + 0.052, 0.018))
		b.box(Vector3(0, h * 0.5 + s * (h * 0.5 + 0.016), 0.001), Vector3(w + 0.052, 0.020, 0.018))
		for e: float in [-1.0, 1.0]:
			b.rbox(Vector3(s * (w * 0.5 + 0.018), h * 0.5 + e * (h * 0.5 + 0.018), -fundo * 0.5), Vector3(0.05, 0.05, fundo + 0.022), 0.010)
	b.color(Color("#0b0d10"), 0.62).mat("metal_pintado")
	var n := maxi(1, int(roundf(w / 0.64)))
	for i in n:
		var x := -w * 0.5 + w * (i + 0.5) / n
		b.box(Vector3(x, h * 0.5, -fundo - 0.008), Vector3(w / n - 0.05, h - 0.08, 0.012))
		for k in 6:
			b.box(Vector3(x, h * (0.30 + 0.07 * k), -fundo - 0.017), Vector3(w / n * 0.52, 0.010, 0.010), Basis(Vector3.RIGHT, 0.5))
	b.color(Color("#c9ced4"), 0.32).mat("metal_escovado")
	for s: float in [-1.0, 1.0]:
		var x := s * (w * 0.5 + 0.045)
		b.tube([Vector3(x - s * 0.02, h * 0.40, -fundo * 0.5), Vector3(x + s * 0.018, h * 0.43, -fundo * 0.5), Vector3(x + s * 0.018, h * 0.57, -fundo * 0.5), Vector3(x - s * 0.02, h * 0.60, -fundo * 0.5)], 0.009, 8)
	b.at(old)


## Carrinho do placar de campo: poste, coroa de giro, base com quatro rodas, contrapeso e cabo.
static func carrinho(b: Build, t: Transform3D, alto := 0.62) -> void:
	var old := b.xf
	b.at(old * t)
	b.color(Color("#1b1f26"), 0.45).mat("metal_pintado")
	b.rbox(Vector3(0, 0.155, 0), Vector3(1.10, 0.075, 0.62), 0.016)
	b.color(Color("#a7adb4"), 0.34).mat("metal_escovado")
	b.lathe(Vector3(0, 0.19, 0), [[0.21, 0.0], [0.21, 0.035], [0.13, 0.055], [0.075, 0.075], [0.075, alto - 0.24], [0.15, alto - 0.215], [0.15, alto - 0.18]], 24)
	for s: float in [-1.0, 1.0]:
		b.beam(Vector3(s * 0.40, 0.18, 0.0), Vector3(s * 0.06, alto - 0.10, 0.0), 0.030, 0.030, Vector3.FORWARD)
	b.color(Color("#3a3f47"), 0.8).mat("concreto")
	b.rbox(Vector3(0, 0.235, -0.20), Vector3(0.62, 0.085, 0.16), 0.014)
	for sx: float in [-0.47, 0.47]:
		for sz: float in [-0.25, 0.25]:
			b.color(Color("#0d0e10"), 0.92).mat("borracha")
			b.cyl(Vector3(sx - 0.028, 0.062, sz), Vector3(sx + 0.028, 0.062, sz), 0.062, 18)
			b.color(Color("#a7adb4"), 0.4).mat("metal_escovado")
			b.cyl(Vector3(sx - 0.030, 0.062, sz), Vector3(sx + 0.030, 0.062, sz), 0.026, 12)
			b.beam(Vector3(sx, 0.062, sz), Vector3(sx, 0.13, sz), 0.075, 0.018, Vector3.RIGHT)
	b.color(Color("#0d0e10"), 0.9).mat("borracha")
	b.tube([Vector3(0.10, 0.24, -0.1), Vector3(0.34, 0.12, -0.34), Vector3(0.62, 0.012, -0.55), Vector3(1.5, 0.012, -1.1), Vector3(2.6, 0.012, -1.0)], 0.010, 6, false, 0.12)
	b.at(old)


## Placar de campo completo: carrinho e painel de duas faces. Devolve as duas telas, que mostram a mesma coisa.
static func placar_campo(parent: Node3D, t: Transform3D, w := 2.40, h := 1.28) -> Array[PainelLed]:
	var b := Build.new()
	carrinho(b, t)
	var pe := t * Transform3D(Basis.IDENTITY, Vector3(0, 0.64, 0))
	caixa(b, pe * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.075)), w, h, 0.15)
	parent.add_child(b.node())
	var out: Array[PainelLed] = [novo(parent, pe * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0765)), w, h, campo)]
	out.append(novo(parent, pe * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -0.099)), w, h, campo))
	return out


# ---------------------------------------------------------------- desenho

static func _f(n := "titulo") -> Font:
	return load("res://assets/fonts/%s.ttf" % n)


## Escreve cabendo em larg (diminui se precisar). lado: 0 esquerda, 1 meio, 2 direita. y = linha de base.
static func texto(c: Control, s: String, p: Vector2, tam: float, cor := LETRA, larg := 1.0e6, lado := 0, fonte := "titulo") -> float:
	if s == "":
		return 0.0
	var f := _f(fonte)
	var z := int(tam)
	var l := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x
	if l > larg:
		z = maxi(6, int(z * larg / l))
		l = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, z).x
	c.draw_string(f, p - Vector2([0.0, l * 0.5, l][lado], 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, cor)
	return l


static func bandeira(c: Control, cod: String, r: Rect2) -> void:
	if cod == "":
		return
	var tx := Stage.flag_tex(cod)
	if tx == null:
		return
	c.draw_texture_rect(tx, r, false)
	c.draw_rect(r, Color(1, 1, 1, 0.22), false, maxf(1.0, r.size.y * 0.02))


## Placar de campo. dados: titulo, fase, cod, nome, num, tent (qual das tentativas), marcas [texto], boas [bool],
## marca (a de agora), boa, pos, melhor, vento; altura (texto) e bolas ["", "o", "x"] no alto e na vara; abertura.
static func campo(c: Control, z: Vector2, d: Dictionary) -> void:
	var u := z.y / 100.0
	c.draw_rect(Rect2(0, 0, z.x, 15.0 * u), Brand.GOLD)
	texto(c, str(d.get("titulo", "")), Vector2(4 * u, 11.2 * u), 10.5 * u, Brand.INK, z.x - 62 * u, 0, "titulo")
	texto(c, str(d.get("fase", "")), Vector2(z.x - 4 * u, 11.0 * u), 8.5 * u, Brand.INK, 54 * u, 2, "texto_forte")
	if str(d.get("nome", "")) == "":
		var chamada := str(d.get("abertura", "JOGOS MUNDIAIS 2028"))
		var tx := Brand.tex("marca", 34.0 * u)
		if tx != null:
			var lw := 34.0 * u * tx.get_width() / float(tx.get_height())
			c.draw_texture_rect(tx, Rect2(z.x * 0.5 - lw * 0.5, 29 * u, lw, 34.0 * u), false)
		texto(c, chamada, Vector2(z.x * 0.5, 85 * u), 11.5 * u, LETRA, z.x * 0.9, 1, "titulo")
		return
	bandeira(c, str(d.get("cod", "")), Rect2(4 * u, 20.5 * u, 27 * u, 18 * u))
	texto(c, str(d["nome"]), Vector2(35.5 * u, 36.0 * u), 19 * u, LETRA, z.x - 66 * u, 0, "titulo")
	texto(c, str(d.get("num", "")), Vector2(z.x - 4 * u, 35.0 * u), 13 * u, APAGADO, 26 * u, 2, "numero")
	c.draw_rect(Rect2(4 * u, 43 * u, z.x - 8 * u, 0.8 * u), Color(1, 1, 1, 0.16))
	# a marca de agora
	var cor: Color = AMBAR if bool(d.get("boa", true)) else VERMELHO
	if bool(d.get("recorde", false)):
		cor = VERDE
	texto(c, str(d.get("marca", "")), Vector2(4 * u, 74 * u), 34 * u, cor, z.x * 0.56, 0, "numero")
	texto(c, str(d.get("vento", "")), Vector2(z.x - 4 * u, 72 * u), 9.5 * u, APAGADO, z.x * 0.36, 2, "texto_forte")
	var pos := int(d.get("pos", 0))
	if pos > 0:
		texto(c, "%dº LUGAR" % pos, Vector2(z.x - 4 * u, 58.5 * u), 12.5 * u, AMBAR if pos <= 3 else LETRA, z.x * 0.38, 2, "titulo")
	# as tentativas, uma casa para cada
	var ma: Array = d.get("marcas", [])
	var boas: Array = d.get("boas", [])
	var n := maxi(int(d.get("total", 6)), 1)
	var vao := 2.2 * u
	var lc := (z.x - 8 * u - vao * (n - 1)) / n
	for i in n:
		var r := Rect2(4 * u + i * (lc + vao), 80 * u, lc, 15.5 * u)
		var agora := i == int(d.get("tent", -1))
		c.draw_rect(r, Color("#263140") if agora else PLACA)
		if agora:
			c.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1.6 * u), Vector2(lc, 1.6 * u)), AMBAR)
		if i < ma.size() and str(ma[i]) != "":
			var ok := i < boas.size() and bool(boas[i])
			texto(c, str(ma[i]), r.position + Vector2(lc * 0.5, 11.2 * u), 10.5 * u, LETRA if ok else VERMELHO, lc - 2 * u, 1, "numero")
		else:
			texto(c, str(i + 1), r.position + Vector2(lc * 0.5, 10.6 * u), 8.5 * u, Color(1, 1, 1, 0.20), lc, 1, "numero")


## Faixa com os nomes atrás dos blocos. dados: raias [{cod, nome, raia}], ordenadas da esquerda para a direita de quem lê.
static func largada(c: Control, z: Vector2, d: Dictionary) -> void:
	var rs: Array = d.get("raias", [])
	if rs.is_empty():
		return
	var lc := z.x / rs.size()
	var u := z.y / 100.0
	for i in rs.size():
		var r: Dictionary = rs[i]
		var x := i * lc
		var cor := Color(str(RAIAS[(int(r["raia"]) - 1) % 8]))
		c.draw_rect(Rect2(x, 0, lc, z.y), PLACA if i % 2 == 0 else Color("#0a0e14"))
		if str(r.get("nome", "")) == "":
			continue
		var eu := bool(r.get("eu", false))
		c.draw_rect(Rect2(x, 0, 38 * u, z.y), cor)
		texto(c, str(r["raia"]), Vector2(x + 19 * u, 73 * u), 66 * u, Brand.INK if cor.get_luminance() > 0.45 else LETRA, 34 * u, 1, "numero")
		bandeira(c, str(r["cod"]), Rect2(x + 45 * u, 12 * u, 45 * u, 30 * u))
		texto(c, str(r["cod"]), Vector2(x + 97 * u, 38 * u), 30 * u, APAGADO, lc - 104 * u, 0, "titulo")
		texto(c, str(r["nome"]), Vector2(x + 45 * u, 86 * u), 38 * u, AMBAR if eu else LETRA, lc - 52 * u, 0, "titulo")
		if str(r.get("txt", "")) != "":
			texto(c, str(r["txt"]), Vector2(x + lc - 6 * u, 38 * u), 28 * u, VERDE, lc * 0.42, 2, "numero")


## Relógio da chegada. dados: t (texto), parado (bool), titulo, sub.
static func relogio(c: Control, z: Vector2, d: Dictionary) -> void:
	var u := z.y / 100.0
	texto(c, str(d.get("titulo", "")), Vector2(5 * u, 15 * u), 13 * u, APAGADO, z.x * 0.6, 0, "texto_forte")
	texto(c, str(d.get("sub", "")), Vector2(z.x - 5 * u, 15 * u), 13 * u, LETRA, z.x * 0.34, 2, "texto_forte")
	var cor := VERDE if bool(d.get("parado", false)) else AMBAR
	texto(c, str(d.get("t", "0,00")), Vector2(z.x * 0.5, 92 * u), 98 * u, cor, z.x * 0.96, 1, "numero")


## Faixa contínua das placas de beira. dados: fundo, letra, partes [texto ou {cod, txt}].
static func faixa(c: Control, z: Vector2, d: Dictionary) -> void:
	var fundo: Color = d.get("fundo", Brand.INK)
	var letra: Color = d.get("letra", LETRA)
	c.draw_rect(Rect2(Vector2.ZERO, z), fundo)
	var ps: Array = d.get("partes", [])
	if ps.is_empty():
		return
	var u := z.y / 100.0
	var f := _f("cartaz")
	var tam := 50.0 * u
	var larg := PackedFloat32Array()
	var soma := 0.0
	for p: Variant in ps:
		var txt := str(p["txt"]) if p is Dictionary else str(p)
		var l := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tam)).x
		if p is Dictionary and str(p.get("cod", "")) != "":
			l += 88 * u
		larg.append(l)
		soma += l
	var k := minf(1.0, z.x * 0.96 / maxf(soma, 1.0))
	var vao := (z.x - soma * k) / ps.size()
	var x := vao * 0.5
	for i in ps.size():
		var p: Variant = ps[i]
		var x0 := x
		var txt := str(p["txt"]) if p is Dictionary else str(p)
		if p is Dictionary and str(p.get("cod", "")) != "":
			bandeira(c, str(p["cod"]), Rect2(x0, 25 * u, 75 * u * k, 50 * u))
			x0 += 88 * u * k
		c.draw_string(f, Vector2(x0, z.y * 0.5 + tam * k * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tam * k), letra)
		x += larg[i] * k + vao
