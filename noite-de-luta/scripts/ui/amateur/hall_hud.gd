extends "res://scripts/ui/gym3d/place_hud.gd"
## O que aparece por cima do ginásio no dia do campeonato: além do nome e dos tempos livres, o estado do corpo, o recado
## do técnico e a seta vermelha para onde a organização está chamando.
const YELLOW := Color("#FFE57A")
const PEN := Color("#1F3C8A")
const GREEN := Color("#3CCB7F")

var must := "" ## ponto que a organização espera agora
var bars: Array = [] ## [[nome, valor de 0 a 1, valor de antes], ...]
var show_bars := true
var goal := ""
var who := "" ## quem assina o recado
var stars := 0
var caption := "" ## o que aconteceu, no pé da tela, enquanto a cena corre
var caption_t := 0.0
var digits := "" ## o número da balança
var verdict := 0 ## 0 rolando, 1 bateu, -1 passou
var _glow := 0.0


## O corpo mudou: a barra anda da marca antiga para a nova.
func body_now(rows: Array) -> void:
	if not bars.is_empty() and not rows.is_empty():
		for i in rows.size():
			rows[i][2] = lerpf(float(bars[i][2]), float(bars[i][1]), 1.0 - _glow) if _glow > 0.0 else float(bars[i][1])
			if absf(float(rows[i][1]) - float(rows[i][2])) > 0.004:
				_glow = 1.0
	bars = rows


func step(delta: float) -> void:
	_glow = maxf(0.0, _glow - delta * 0.55)
	caption_t = maxf(0.0, caption_t - delta)
	super.step(delta)


func _draw() -> void:
	super._draw()
	if view == null:
		return
	var s := k()
	# No celular em pé a cartela de chegada ocupa o alto: o resto espera ela sair.
	var clear := _card <= 0.0 or size.x > size.y
	if show_bars and not bars.is_empty() and clear:
		_body_card(s)
	if digits != "":
		_scale_plate(s)
	if caption_t > 0.0 and caption != "":
		_caption(s)
	if quiet:
		return
	if goal != "" and clear:
		_note(s)
	_lead(s)


## A placa da ação desvia do corpo e do recado.
func _anchor() -> Vector2:
	var p := super._anchor()
	var s := k()
	var half := (_mid.get_string_size(verb, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(21 * s)).x + 64 * s) * 0.5
	if show_bars and p.y < 262 * s:
		p.x = maxf(p.x, 226 * s + half)
	if goal != "" and p.y < 262 * s:
		p.x = minf(p.x, size.x - 290 * s - half)
	return p


func tell(text: String, seconds := 3.4) -> void:
	caption = text
	caption_t = seconds


func _caption(s: float) -> void:
	var a := minf(1.0, caption_t * 3.0)
	var px := roundi(23 * s)
	var wide := minf(size.x - 40 * s, 720 * s)
	var tall := _text.get_multiline_string_size(caption, HORIZONTAL_ALIGNMENT_CENTER, wide - 36 * s, px).y
	var box := Rect2((size.x - wide) * 0.5, size.y * (0.86 if size.y > size.x else 0.88) - tall, wide, tall + 24 * s)
	draw_rect(box, Color(INK, INK.a * a))
	draw_rect(Rect2(box.position, Vector2(5 * s, box.size.y)), Color(RED, a))
	draw_multiline_string(_text, box.position + Vector2(18 * s, 12 * s + _text.get_ascent(px)), caption, HORIZONTAL_ALIGNMENT_CENTER, wide - 36 * s, px, -1, Color(1, 1, 1, a))


func _scale_plate(s: float) -> void:
	var wide := 236.0 * s
	var at := Vector2((size.x - wide) * 0.5, (180.0 if size.y > size.x else 40.0) * s)
	draw_rect(Rect2(at, Vector2(wide, 80 * s)), INK)
	draw_string(_bold, at + Vector2(0, 61 * s), digits, HORIZONTAL_ALIGNMENT_CENTER, wide, roundi(64 * s), Color.WHITE if verdict == 0 else (GREEN if verdict > 0 else Color("#FF5A4A")))


func _body_card(s: float) -> void:
	var x := 16.0 * s
	var y := 92.0 * s
	var wide := 196.0 * s
	var row := 23.0 * s
	draw_rect(Rect2(x, y, wide, row * bars.size() + 14 * s), Color(INK, 0.78))
	var t := smoothstep(0.0, 1.0, 1.0 - _glow)
	for i in bars.size():
		var b: Array = bars[i]
		var now := lerpf(float(b[2]), float(b[1]), t)
		var line := y + 9 * s + row * i
		draw_string(_text, Vector2(x + 10 * s, line + 14 * s), String(b[0]), HORIZONTAL_ALIGNMENT_LEFT, 72 * s, roundi(15 * s), Color(1, 1, 1, 0.9))
		var bar := Rect2(x + 84 * s, line + 4 * s, wide - 96 * s, 9 * s)
		draw_rect(bar, Color(1, 1, 1, 0.16))
		var tone := Color.WHITE if now >= 0.55 else (Color("#F2B632") if now >= 0.32 else Color("#E5483F"))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(now, 0.0, 1.0), bar.size.y)), tone)
		if _glow > 0.0 and absf(float(b[1]) - float(b[2])) > 0.004:
			var from := bar.size.x * minf(float(b[2]), now)
			var to := bar.size.x * maxf(float(b[2]), now)
			draw_rect(Rect2(bar.position + Vector2(from, 0), Vector2(to - from, bar.size.y)), GREEN if float(b[1]) > float(b[2]) else Color("#E5483F"))


## O recado do técnico, no papel amarelo, com uma estrela para cada meta já cumprida no campeonato.
func _note(s: float) -> void:
	var tall := size.y > size.x
	var px := roundi(18 * s)
	var f := Fonts.cut(700.0, 90.0)
	var wide := minf(size.x * (0.44 if tall else 0.26), 250 * s)
	var h := f.get_multiline_string_size(goal, HORIZONTAL_ALIGNMENT_LEFT, wide - 24 * s, px).y
	var box := Rect2(size.x - 22 * s - wide, 92 * s, wide, h + (54 if who != "" else 30) * s)
	draw_rect(Rect2(box.position + Vector2(3, 4) * s, box.size), Color(0, 0, 0, 0.35))
	draw_rect(box, YELLOW)
	var y := box.position.y + 9 * s
	if who != "":
		draw_string(Fonts.cut(850.0, 90.0), Vector2(box.position.x + 12 * s, y + 15 * s), who, HORIZONTAL_ALIGNMENT_LEFT, wide - 24 * s, roundi(15 * s), Color("#121110"))
		y += 22 * s
	draw_multiline_string(f, Vector2(box.position.x + 12 * s, y + f.get_ascent(px)), goal, HORIZONTAL_ALIGNMENT_LEFT, wide - 24 * s, px, -1, PEN)
	for i in mini(stars, 4):
		_star(Vector2(box.end.x - (18 + 22 * i) * s, box.end.y), 11 * s)


func _star(c: Vector2, r: float) -> void:
	var out := PackedVector2Array()
	for i in 10:
		out.append(c + Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(out, RED)


## A seta do que vem agora: em cima do lugar quando ele está à vista; na beira da tela quando ficou para trás.
func _lead(s: float) -> void:
	if must == "" or String(near.get("id", "")) == must:
		return
	var spot := {}
	for one: Dictionary in view.place.spots:
		if String(one.id) == must:
			spot = one
	if spot.is_empty():
		return
	var beat := 0.5 + 0.5 * sin(_pulse * PI * 2.0)
	var p: Vector2 = view.on_screen(Vector3(spot.mark.x, 2.25, spot.mark.y) * ArenaBowl.METER)
	var edge := 34.0 * s
	var seen := p != Vector2.INF and p.x > edge and p.x < size.x - edge
	if seen:
		# Não passa por cima do corpo nem do recado.
		var roof := 250.0 if p.x < 300.0 * s and show_bars or p.x > size.x - 340.0 * s else 150.0
		p.y = clampf(p.y, roof * s, size.y * 0.62)
		var drop := (4.0 + 7.0 * beat) * s
		var tip := p + Vector2(0, drop)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-13, -20) * s, tip + Vector2(13, -20) * s]), RED)
		var name := String(spot.name)
		if name != "":
			var fs := roundi(20 * s)
			var w := _mid.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 22 * s
			var tag := Rect2(tip.x - w * 0.5, tip.y - 52 * s, w, 32 * s)
			tag.position.x = clampf(tag.position.x, 16 * s, size.x - 16 * s - w)
			draw_rect(tag, RED)
			draw_string(_mid, tag.position + Vector2(11 * s, 22.5 * s), name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		return
	# Fora do quadro: a seta encosta no lado mais curto para virar.
	var cam: Camera3D = view.cam
	var to := Vector3(spot.mark.x, 0, spot.mark.y) * ArenaBowl.METER - cam.global_position
	var right := to.dot(cam.global_basis.x) > 0.0
	var c := Vector2(size.x - edge - beat * 6 * s if right else edge + beat * 6 * s, size.y * 0.46)
	var d := 1.0 if right else -1.0
	draw_colored_polygon(PackedVector2Array([c + Vector2(15 * d, 0) * s, c + Vector2(-9 * d, -18) * s, c + Vector2(-9 * d, 18) * s]), RED)


func _glyph(c: Vector2, id: String, r: float) -> void:
	var w := maxf(2.5, r * 0.15)
	match id:
		"chave":
			# Chave de torneio: dois pares que viram um.
			for k: float in [-1.0, 1.0]:
				var y := r * 0.5 * k
				draw_polyline(PackedVector2Array([c + Vector2(-r, y - r * 0.32), c + Vector2(-r * 0.2, y - r * 0.32), c + Vector2(-r * 0.2, y + r * 0.32), c + Vector2(-r, y + r * 0.32)]), Color.WHITE, w * 1.1)
				draw_line(c + Vector2(-r * 0.2, y), c + Vector2(r * 0.4, y), Color.WHITE, w * 1.1)
			draw_line(c + Vector2(r * 0.4, -r * 0.5), c + Vector2(r * 0.4, r * 0.5), Color.WHITE, w * 1.1)
			draw_line(c + Vector2(r * 0.4, 0), c + Vector2(r, 0), Color.WHITE, w * 1.1)
		"gelo":
			for i in 3:
				var d := Vector2.from_angle(PI * i / 3.0 + PI * 0.5) * r
				draw_line(c - d, c + d, Color.WHITE, w, true)
				for k: float in [-1.0, 1.0]:
					var tip := c + d * k * 0.62
					for a: float in [-0.7, 0.7]:
						draw_line(tip, tip + (d * k).normalized().rotated(a) * r * 0.34, Color.WHITE, w * 0.8, true)
		"deita":
			draw_circle(c + Vector2(-r * 0.72, -r * 0.05), r * 0.24, Color.WHITE, true, -1.0, true)
			draw_line(c + Vector2(-r * 0.42, r * 0.10), c + Vector2(r, r * 0.10), Color.WHITE, w * 2.0)
			draw_line(c + Vector2(-r, r * 0.52), c + Vector2(r, r * 0.52), Color.WHITE, w)
		"come":
			# Banana.
			var out := PackedVector2Array()
			for i in 13:
				out.append(c + Vector2(0, -r * 0.55) + Vector2.from_angle(lerpf(0.12, PI - 0.12, i / 12.0)) * r * 1.05)
			for i in 13:
				out.append(c + Vector2(0, -r * 0.75) + Vector2.from_angle(lerpf(PI - 0.16, 0.16, i / 12.0)) * r * 0.82)
			draw_colored_polygon(out, Color.WHITE)
		"familia":
			for k: float in [-0.52, 0.52]:
				draw_circle(c + Vector2(r * k, -r * 0.42), r * 0.30, Color.WHITE, true, -1.0, true)
				draw_rect(Rect2(c + Vector2(r * k - r * 0.40, 0), Vector2(r * 0.80, r * 0.75)), Color.WHITE)
		"jaula":
			super._glyph(c, "sparring", r)
		"podio":
			draw_rect(Rect2(c + Vector2(-r * 0.32, -r * 0.55), Vector2(r * 0.64, r * 1.25)), Color.WHITE)
			draw_rect(Rect2(c + Vector2(-r, -r * 0.05), Vector2(r * 0.62, r * 0.75)), Color.WHITE)
			draw_rect(Rect2(c + Vector2(r * 0.38, r * 0.15), Vector2(r * 0.62, r * 0.55)), Color.WHITE)
		_:
			super._glyph(c, id, r)
