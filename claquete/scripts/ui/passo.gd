class_name Passo
extends Control
## O dedo da Lia: um aro que pulsa em volta do que cumpre o passo da missão. No lote aponta o carretel ou o lugar do menu;
## dentro do lugar, a aba e o botão; quando o passo é esperar, aponta o comando do tempo.

var jogo
var _alvos: Array[Rect2] = []
var _t := 0.0
var _busca := 0.0


static func novo(j) -> Passo:
	var p := Passo.new()
	p.jogo = j
	p.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	p.mouse_filter = MOUSE_FILTER_IGNORE
	return p


func _process(dt: float) -> void:
	_t += dt
	_busca -= dt
	if _busca <= 0.0:
		_busca = 0.2
		var antes := _alvos
		_alvos = alvos()
		if antes != _alvos: queue_redraw()
	if _alvos and not Ui.calmo: queue_redraw()


## Retângulos da tela, em coordenadas da janela, que o passo de agora pede para olhar.
func alvos() -> Array[Rect2]:
	var v: Array[Rect2] = []
	var m: Mundo = jogo.m
	if m == null or not Campanha.ativa(m) or not is_instance_valid(jogo.hud) or jogo.camada.visible or jogo.lia.visible: return v
	var o := Campanha.proximo(m)
	if o.is_empty(): return v
	var lugar: String = o.get("lugar", "")
	var bs: Array = o.get("botao", [])
	if "@tempo" in bs:
		if jogo.veloc == 0 and jogo.local == "": v.append(jogo.hud.alvo_tempo())
		return v
	if lugar != "" and jogo.local != lugar:
		var r: Rect2 = jogo.hud.alvo(lugar)
		if r.size.x > 0.0: v.append(r)
		return v
	if jogo.local == "" or not is_instance_valid(jogo._caixa_tela): return v
	# dentro do lugar: primeiro o botão que cumpre o passo; sem ele à vista, a aba onde ele mora
	for b in jogo._caixa_tela.find_children("*", "BaseButton", true, false):
		if not b.is_visible_in_tree() or b.disabled or not ("text" in b): continue
		var t: String = b.text
		if bs.any(func(p): return t.begins_with(p)): v.append(b.get_global_rect())
		if v.size() >= 2: break
	if v.is_empty() and o.get("aba", "") != "":
		for b in jogo._caixa_tela.find_children("*", "BaseButton", true, false):
			if b.is_visible_in_tree() and b.has_meta("valor") and str(b.get_meta("valor")) == o.aba and not b.has_theme_font_override("font"): v.append(b.get_global_rect())
	return v


func _draw() -> void:
	var pulso := 0.5 + 0.5 * sin(_t * 4.2) if not Ui.calmo else 0.6
	for r in _alvos:
		var q := Rect2(r.position - global_position, r.size).grow(4.0 + 4.0 * pulso)
		for k in 3: draw_style_box(_aro(Color(Ui.AMARELO, 0.10 - k * 0.028)), q.grow(4.0 + k * 5.0))
		draw_style_box(_aro(Color(Ui.AMARELO, 0.55 + 0.4 * pulso), 3), q)
		# a seta: desce apontando; no menu do lado, vem da direita para não cobrir o nome de cima
		if q.position.x < 140.0 and not Ui.cel:
			var c := Vector2(q.end.x + 10.0 + 6.0 * pulso, q.get_center().y)
			draw_colored_polygon(PackedVector2Array([c + Vector2(12, -9), c + Vector2(12, 9), c]), Ui.AMARELO)
		else:
			var c := Vector2(q.get_center().x, q.position.y - 10.0 - 6.0 * pulso)
			if c.y > 30.0: draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -12), c + Vector2(9, -12), c]), Ui.AMARELO)


static func _aro(cor: Color, borda := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.set_corner_radius_all(9)
	if borda:
		s.bg_color = Color.TRANSPARENT
		s.border_color = cor
		s.set_border_width_all(borda)
	else: s.bg_color = cor
	return s
