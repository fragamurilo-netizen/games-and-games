class_name Emblema
extends Control
## O logotipo montado na tela: símbolo, nome e lema, cada um com seu material. Cabe em qualquer retângulo sem deformar.

const PARTES := ["simbolo", "nome", "lema"]
var marca := {}
var partes := {}          ## nome da parte -> TextureRect
var medida := {}
var base := {}            ## onde cada parte descansa, para quem anima
var vivo := false         ## um reflexo atravessa o logotipo de tempos em tempos
var so := ""              ## só uma das partes
var altura := 0           ## resolução pedida; 0 calcula pelo tamanho na tela
var _t := 0.0
var _feita := 0


static func novo(d: Dictionary, vivo_ := false, so_ := "") -> Emblema:
	var e := Emblema.new()
	e.marca = Marca.completa(d)
	e.vivo = vivo_
	e.so = so_
	e.mouse_filter = MOUSE_FILTER_IGNORE
	return e


## Ficha quadrada com a cor de fundo da marca e o símbolo em cima: barra do topo, cartões e listas.
static func ficha(d: Dictionary, lado := 44.0, raio := 5) -> PanelContainer:
	var c := Marca.completa(d)
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(lado, lado)
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	p.size_flags_horizontal = SIZE_SHRINK_CENTER
	var s := Ui.caixa(Color(c.cores[0]), raio, 0, Color(Color(c.cores[1]), 0.35))
	s.set_content_margin_all(maxf(2.0, lado * 0.07))
	p.add_theme_stylebox_override("panel", s)
	p.material = Ui.brilho()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	if c.simbolo == "" and c.moldura == "": c.simbolo = "monograma"
	c.arranjo = "emblema"
	if c.material in ["neon", "vidro", "gravura", "fogo"]: c.material = "chapado"
	c.efeito = ""
	p.add_child(novo(c, false, "simbolo"))
	return p


## Placa larga com a marca inteira sobre a cor de fundo dela: casas rivais, fichas e contratos.
static func placa(d: Dictionary, tam: Vector2, raio := 5) -> PanelContainer:
	var c := Marca.completa(d)
	var p := PanelContainer.new()
	p.custom_minimum_size = tam
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	var s := Ui.caixa(Color(c.cores[0]), raio, 0, Color(Color(c.cores[1]), 0.35))
	s.set_content_margin_all(maxf(3.0, tam.y * 0.08))
	p.add_theme_stylebox_override("panel", s)
	p.material = Ui.brilho()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	if tam.x < 150: c.lema = ""
	p.add_child(novo(c))
	return p


func _ready() -> void:
	resized.connect(_arruma)
	_arruma()
	set_process(vivo)


func veste(d: Dictionary) -> void:
	marca = Marca.completa(d)
	_feita = 0
	_arruma()


func _arruma() -> void:
	if size.x < 3.0 or size.y < 3.0: return
	medida = Marca.medidas(marca)
	var area := Rect2(0, 0, medida.w, medida.h)
	if so != "": area = medida[so]
	if not area.has_area(): return
	var k := minf(size.x / area.size.x, size.y / area.size.y)
	var o := (size - area.size * k) * 0.5 - area.position * k
	var px := altura if altura else clampi(int(k * 1.5), 48, 1100)
	var refaz := absi(px - _feita) > _feita * 0.25
	for n in PARTES:
		var r: Rect2 = medida[n]
		if not r.has_area() or (so != "" and so != n):
			if partes.has(n):
				partes[n].queue_free()
				partes.erase(n)
			continue
		if not partes.has(n):
			var t := TextureRect.new()
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			t.mouse_filter = MOUSE_FILTER_IGNORE
			t.material = Lustro.material(marca)
			add_child(t)
			partes[n] = t
		var no: TextureRect = partes[n]
		if refaz:
			no.texture = Marca.parte(marca, n, clampi(int(px * r.size.y), 24, 1000))
			Lustro.veste(no.material, marca)
			(no.material as ShaderMaterial).set_shader_parameter("fundura", clampf(0.46 / r.size.y, 0.36, 1.5))
		var f := Marca.folga(r)
		no.position = o + (r.position - Vector2(f, f)) * k
		no.size = (r.size + Vector2(f, f) * 2.0) * k
		no.pivot_offset = no.size * 0.5
		base[n] = no.position
	if refaz: _feita = px


func poe(qual: String, k: String, v: Variant) -> void:
	if partes.has(qual): (partes[qual].material as ShaderMaterial).set_shader_parameter(k, v)


func todos(k: String, v: Variant) -> void:
	for n in partes: poe(n, k, v)


func _process(dt: float) -> void:
	if Ui.calmo or not is_visible_in_tree(): return
	_t += dt
	var c := fmod(_t, 5.5)
	todos("passa", c / 1.3 * 1.5 - 0.25 if c < 1.3 else -1.0)
	todos("tempo", _t)
