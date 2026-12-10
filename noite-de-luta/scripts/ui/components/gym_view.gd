class_name GymView
extends Control
## A academia do jogador em corte, como uma maquete: o salão cresce com a estrutura (de uma sala
## com um saco de pancada a um galpão com octógono oficial), o andar de cima aparece com o
## alojamento e a obra em andamento ganha andaime e fita. Com animação, os sacos balançam.

var team: Team = null:
	set(v):
		team = v
		queue_redraw()
var _t := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, 230)


func _ready() -> void:
	set_process(Anim.on())
	visibility_changed.connect(func(): set_process(Anim.on() and is_visible_in_tree()))


func _process(delta: float) -> void:
	_t += minf(delta, 0.1)
	queue_redraw()


func _lv(key: String) -> int:
	return Facilities.level(team, key)


func _draw() -> void:
	if team == null or size.x < 40.0:
		return
	var W := size.x
	var H := size.y
	var gold := UIColors.D_GOLD
	var c1 := team.color1
	var tot := Facilities.total(team)
	var aloja := _lv("aloja")
	# Céu da noite e a calçada.
	draw_rect(Rect2(0, 0, W, H), Color("#0B0B0C"))
	var ground := H * 0.9
	draw_rect(Rect2(0, ground, W, H - ground), Color("#1A1816"))
	draw_line(Vector2(0, ground), Vector2(W, ground), Color("#3D3935"), 2.0)
	# O prédio cresce para os lados com a estrutura e ganha um andar com o alojamento.
	var bw := W * (0.5 + 0.3 * float(tot) / float(Facilities.MAX_TOTAL))
	var bx := (W - bw) * 0.5
	var floor_h := H * 0.5
	var hall_top := ground - floor_h
	var top := hall_top - (H * 0.26 if aloja > 0 else 0.0)
	var wall := Color("#211F1D").lerp(c1, 0.08)
	draw_rect(Rect2(bx, top, bw, ground - top), wall)
	# Fachada: o nome da casa no letreiro (luminoso a partir do centro de treinamento).
	var sign_h := H * 0.09
	var sign_y := top - sign_h - 4.0
	var lit := tot >= 6
	draw_rect(Rect2(bx + bw * 0.12, sign_y, bw * 0.76, sign_h), Color("#141312") if not lit else c1.darkened(0.35))
	var font := get_theme_font(&"font", &"Title")
	var fs := int(clampf(sign_h * 0.62, 10.0, 26.0))
	var nm := I18n.t(team.name).to_upper()
	draw_string(font, Vector2(bx + bw * 0.12, sign_y + sign_h * 0.5 + fs * 0.36), nm, HORIZONTAL_ALIGNMENT_CENTER, bw * 0.76, fs,
		gold if lit else UIColors.D_MUTED)
	if lit:
		draw_rect(Rect2(bx + bw * 0.12, sign_y, bw * 0.76, sign_h), Color(gold, 0.55), false, 2.0)
	# O logo da casa pendurado na fachada, ao lado do letreiro (1.50).
	var lg_s := sign_h * 1.9
	var lg := GymLogo.texture(team, int(clampf(lg_s * 2.0, 32.0, 256.0)), 1)
	if lg != null:
		draw_texture_rect(lg, Rect2(bx + bw * 0.12 - lg_s * 0.55, sign_y + sign_h * 0.5 - lg_s * 0.5, lg_s, lg_s), false)
	# Anexos (1.50): estúdio de mídia à esquerda, cozinha da nutrição à direita.
	var aw := W * 0.12
	var ah := floor_h * 0.62
	var mid := _lv("midia")
	var nut := _lv("nutri")
	if mid > 0 or _works("midia"):
		var ar := Rect2(bx - aw, ground - ah, aw, ah)
		_annex(ar, "ESTÚDIO", mid, true)
		if _works("midia"):
			_obra(ar, ar.position.y, ground)
	if nut > 0 or _works("nutri"):
		var ar2 := Rect2(bx + bw, ground - ah, aw, ah)
		_annex(ar2, "NUTRIÇÃO", nut, false)
		if _works("nutri"):
			_obra(ar2, ar2.position.y, ground)
	# Andar de cima: alojamento (janelas acesas, beliches, o refeitório no último nível).
	if aloja > 0:
		draw_line(Vector2(bx, hall_top), Vector2(bx + bw, hall_top), Color("#3D3935"), 3.0)
		var nwin := 2 + aloja * 2
		var ww := bw / float(nwin)
		for i in nwin:
			var wx := bx + ww * float(i) + ww * 0.18
			var wy := top + (hall_top - top) * 0.22
			var wr := Rect2(wx, wy, ww * 0.64, (hall_top - top) * 0.5)
			var warm := (i + aloja) % 3 != 0
			draw_rect(wr, Color("#F2C14E", 0.75) if warm else Color("#2A2724"))
			draw_rect(wr, Color("#0B0B0C"), false, 2.0)
			if warm and i % 2 == 0:
				# Beliche na janela.
				draw_line(wr.position + Vector2(wr.size.x * 0.15, wr.size.y * 0.45), wr.position + Vector2(wr.size.x * 0.85, wr.size.y * 0.45), Color("#5A3A1A"), 2.0)
				draw_line(wr.position + Vector2(wr.size.x * 0.15, wr.size.y * 0.8), wr.position + Vector2(wr.size.x * 0.85, wr.size.y * 0.8), Color("#5A3A1A"), 2.0)
		if aloja >= 3:
			draw_string(get_theme_font(&"font", &"Label"), Vector2(bx + 6.0, top + 14.0), I18n.t("REFEITÓRIO"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(gold, 0.85))
	# Salão: piso, luz do teto e as áreas da esquerda para a direita.
	var fl := ground - floor_h * 0.16
	draw_rect(Rect2(bx, fl, bw, ground - fl), Color("#2F2C29"))
	var nl := 2 + tot / 3
	for i in nl:
		var lx := bx + bw * (float(i) + 0.5) / float(nl)
		draw_line(Vector2(lx, hall_top + 2.0), Vector2(lx, hall_top + 8.0), Color("#8A837A"), 2.0)
		draw_rect(Rect2(lx - 10.0, hall_top + 8.0, 20.0, 4.0), Color("#F3EEE4", 0.85))
		var cone := PackedVector2Array([Vector2(lx - 9.0, hall_top + 12.0), Vector2(lx + 9.0, hall_top + 12.0), Vector2(lx + 46.0, fl), Vector2(lx - 46.0, fl)])
		draw_colored_polygon(cone, Color(1.0, 0.97, 0.88, 0.035))
	var tat := _lv("tatame")
	var rng := _lv("ringue")
	var fis := _lv("fisico")
	var rec := _lv("recup")
	# Fatias do salão para cada área (o tatame sempre existe; as outras só com nível).
	var parts: Array = [["tatame", 1.0 + 0.5 * tat]]
	if rng > 0 or _works("ringue"):
		parts.append(["ringue", 1.0 + 0.4 * rng])
	if fis > 0 or _works("fisico"):
		parts.append(["fisico", 0.6 + 0.25 * fis])
	if rec > 0 or _works("recup"):
		parts.append(["recup", 0.5 + 0.2 * rec])
	var sum := 0.0
	for p: Array in parts:
		sum += float(p[1])
	var x := bx + 8.0
	var span := bw - 16.0
	for p: Array in parts:
		var pw := span * float(p[1]) / sum
		var r := Rect2(x, hall_top, pw, ground - hall_top)
		match String(p[0]):
			"tatame":
				_tatame(r, fl, ground, tat, c1)
			"ringue":
				_ringue(r, fl, ground, rng)
			"fisico":
				_fisico(r, fl, ground, fis)
			"recup":
				_recup(r, fl, ground, rec)
		if _works(String(p[0])):
			_obra(r, hall_top, ground)
		x += pw
	# Sala de vídeo: telas na parede do salão com a luta do adversário rodando.
	var vid := _lv("video")
	for i in vid:
		var sr := Rect2(bx + 10.0 + i * 44.0, hall_top + 16.0, 38.0, 22.0)
		draw_rect(sr, Color("#0E141C"))
		var ph := fmod(_t * 0.8 + i, 2.0)
		draw_rect(Rect2(sr.position.x + 8.0 + ph * 4.0, sr.position.y + 6.0, 5.0, 13.0), Color("#D7263D", 0.9))
		draw_rect(Rect2(sr.position.x + 24.0 - ph * 3.0, sr.position.y + 6.0, 5.0, 13.0), Color("#5B9BF0", 0.9))
		draw_rect(sr, Color("#3D3935"), false, 1.5)
	if _works("video"):
		_obra(Rect2(bx, hall_top, minf(bw, 140.0), floor_h * 0.4), hall_top, hall_top + floor_h * 0.4)
	if _works("aloja"):
		_obra(Rect2(bx, top - (H * 0.26 if aloja == 0 else 0.0), bw, H * 0.26), top, hall_top)
	# Paredes do prédio por cima de tudo.
	draw_rect(Rect2(bx, top, bw, ground - top), Color("#0B0B0C"), false, 3.0)


## Anexo do prédio: estúdio (câmera no tripé e luz de anel) ou cozinha (geladeira, bancada).
func _annex(r: Rect2, word: String, lv: int, studio: bool) -> void:
	draw_rect(r, Color("#1C1A18").lerp(team.color1, 0.06))
	draw_rect(r, Color("#0B0B0C"), false, 3.0)
	var small := get_theme_font(&"font", &"Label")
	draw_string(small, Vector2(r.position.x, r.position.y - 4.0), I18n.t(word), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 10, Color(UIColors.D_GOLD, 0.85))
	var fl := r.end.y - 4.0
	var cx := r.position.x + r.size.x * 0.5
	if studio:
		draw_arc(Vector2(cx - r.size.x * 0.15, r.position.y + r.size.y * 0.32), r.size.x * 0.16, 0.0, TAU, 20, Color("#F3EEE4", 0.9), 2.0)
		draw_line(Vector2(cx + r.size.x * 0.12, fl), Vector2(cx + r.size.x * 0.2, r.position.y + r.size.y * 0.5), Color("#8A837A"), 2.0)
		draw_line(Vector2(cx + r.size.x * 0.28, fl), Vector2(cx + r.size.x * 0.2, r.position.y + r.size.y * 0.5), Color("#8A837A"), 2.0)
		draw_rect(Rect2(cx + r.size.x * 0.08, r.position.y + r.size.y * 0.4, r.size.x * 0.24, r.size.y * 0.12), Color("#111111"))
		if lv >= 2:
			draw_circle(Vector2(cx + r.size.x * 0.33, r.position.y + r.size.y * 0.46), 2.5, Color("#D7263D"))
	else:
		draw_rect(Rect2(r.position.x + 5.0, r.position.y + r.size.y * 0.3, r.size.x * 0.3, fl - r.position.y - r.size.y * 0.3), Color("#D8D4CC"))
		draw_rect(Rect2(cx - 2.0, fl - r.size.y * 0.28, r.size.x * 0.42, r.size.y * 0.28), Color("#5A3A1A"))
		for k in mini(lv, 3):
			draw_circle(Vector2(cx + 4.0 + k * 7.0, fl - r.size.y * 0.32), 3.0, [Color("#7CB342"), Color("#E07A1F"), Color("#D7263D")][k])


func _works(key: String) -> bool:
	return team != null and String(team.works.get("key", "")) == key


## Tatame na cor da casa, sacos de pancada pendurados; com mais nível, paredes dividindo salas.
func _tatame(r: Rect2, fl: float, _ground: float, lv: int, c1: Color) -> void:
	var mat := c1.darkened(0.25)
	var areas := maxi(1, lv)
	var aw := r.size.x / float(areas)
	for a in areas:
		var ar := Rect2(r.position.x + aw * float(a) + 3.0, fl - 2.0, aw - 6.0, 7.0)
		draw_rect(ar, mat)
		draw_rect(Rect2(ar.position, Vector2(ar.size.x, 2.0)), mat.lightened(0.25))
		if a > 0:
			draw_line(Vector2(r.position.x + aw * float(a), r.position.y + 10.0), Vector2(r.position.x + aw * float(a), fl - 4.0), Color("#3D3935"), 3.0)
	var bags := 1 + lv + (1 if lv >= 2 else 0)
	for i in bags:
		var bx := r.position.x + r.size.x * (float(i) + 0.5) / float(bags)
		var sway := sin(_t * 1.6 + float(i) * 1.3) * 3.0 if Anim.on() else 0.0
		var top := r.position.y + 6.0
		var bl := (fl - top) * 0.42
		draw_line(Vector2(bx, top), Vector2(bx + sway * 0.4, top + bl * 0.35), Color("#8A837A"), 1.5)
		var body := Rect2(bx + sway * 0.6 - 7.0, top + bl * 0.35, 14.0, bl * 0.65)
		draw_rect(body, Color("#7A1C1C") if i % 2 == 0 else Color("#1E1C1A"))
		draw_rect(Rect2(body.position.x, body.position.y + body.size.y * 0.15, body.size.x, 2.0), Color("#F3EEE4", 0.3))


## Ringue de boxe (cordas e corners) e, nos níveis de cima, o octógono com grade e luz de evento.
func _ringue(r: Rect2, fl: float, _ground: float, lv: int) -> void:
	if lv <= 0:
		return
	var cx := r.position.x + r.size.x * 0.5
	if lv == 1 or (lv == 2 and r.size.x < 120.0):
		var w := minf(r.size.x * 0.86, 150.0)
		var plat := Rect2(cx - w * 0.5, fl - 12.0, w, 12.0)
		draw_rect(plat, Color("#3A3632"))
		var ph := (fl - r.position.y) * 0.42
		for side: float in [-1.0, 1.0]:
			var px := cx + side * w * 0.46
			draw_line(Vector2(px, fl - 12.0), Vector2(px, fl - 12.0 - ph), UIColors.CORNER_RED if side < 0.0 else UIColors.CORNER_BLUE, 4.0)
		for k in 3:
			var ry := fl - 12.0 - ph * (0.35 + 0.3 * float(k))
			draw_line(Vector2(cx - w * 0.46, ry), Vector2(cx + w * 0.46, ry), Color("#F3EEE4", 0.8), 1.5)
		if lv == 1:
			return
	# Octógono de lado: plataforma, grade em losangos, postes pretos e o refletor.
	var ow := minf(r.size.x * (0.7 if lv == 2 else 0.9), 220.0)
	var ox := cx + (r.size.x * 0.12 if lv == 2 and r.size.x >= 120.0 else 0.0)
	var oh := (fl - r.position.y) * (0.5 if lv == 2 else 0.6)
	var base := fl - 10.0
	draw_rect(Rect2(ox - ow * 0.5, base, ow, 10.0), Color("#3A3632"))
	var fence := Rect2(ox - ow * 0.5, base - oh, ow, oh)
	draw_rect(fence, Color(0.8, 0.8, 0.82, 0.06))
	var step := 9.0
	var nx := int(fence.size.x / step)
	for i in nx + 1:
		var fx := fence.position.x + float(i) * step
		draw_line(Vector2(fx, fence.position.y), Vector2(minf(fx + oh * 0.35, fence.end.x), fence.end.y), Color(0.85, 0.85, 0.88, 0.18), 1.0)
		draw_line(Vector2(fx, fence.end.y), Vector2(minf(fx + oh * 0.35, fence.end.x), fence.position.y), Color(0.85, 0.85, 0.88, 0.18), 1.0)
	for k in 4:
		var px := fence.position.x + fence.size.x * float(k) / 3.0
		draw_line(Vector2(px, fence.position.y - 2.0), Vector2(px, base), Color("#111111"), 4.0)
	draw_line(fence.position, Vector2(fence.end.x, fence.position.y), Color("#111111"), 3.0)
	draw_rect(Rect2(fence.position.x, base - 8.0, fence.size.x, 8.0), Color("#111111"))
	if lv >= 3:
		var gold := UIColors.D_GOLD
		var lamp := Vector2(ox, r.position.y + 6.0)
		draw_rect(Rect2(lamp.x - 22.0, lamp.y, 44.0, 6.0), Color("#2F2C29"))
		draw_colored_polygon(PackedVector2Array([lamp + Vector2(-18, 6), lamp + Vector2(18, 6), Vector2(fence.end.x, base), Vector2(fence.position.x, base)]), Color(gold, 0.08))
		draw_rect(Rect2(fence.position.x + 6.0, base - 7.0, 18.0, 5.0), Color(gold, 0.9))


## Preparação física: suporte de anilhas e banco; esteira; no topo, telas com gráfico.
func _fisico(r: Rect2, fl: float, _ground: float, lv: int) -> void:
	if lv <= 0:
		return
	var x0 := r.position.x + 6.0
	var h := fl - r.position.y
	# Rack com barra e anilhas.
	var rx := x0 + r.size.x * 0.08
	draw_line(Vector2(rx, fl - 2.0), Vector2(rx, fl - h * 0.45), Color("#8A837A"), 3.0)
	draw_line(Vector2(rx + 30.0, fl - 2.0), Vector2(rx + 30.0, fl - h * 0.45), Color("#8A837A"), 3.0)
	draw_line(Vector2(rx - 10.0, fl - h * 0.36), Vector2(rx + 40.0, fl - h * 0.36), Color("#B9B2A6"), 2.0)
	for side: float in [-1.0, 1.0]:
		var px := rx + 15.0 + side * 22.0
		draw_rect(Rect2(px - 2.5, fl - h * 0.36 - 10.0, 5.0, 20.0), Color("#1E1C1A"))
	draw_rect(Rect2(rx - 2.0, fl - 14.0, 34.0, 5.0), Color("#5A3A1A"))
	if lv >= 2:
		# Esteira.
		var tx := x0 + r.size.x * 0.5
		draw_rect(Rect2(tx, fl - 8.0, 34.0, 6.0), Color("#1E1C1A"))
		draw_line(Vector2(tx + 30.0, fl - 8.0), Vector2(tx + 34.0, fl - h * 0.32), Color("#8A837A"), 2.0)
		draw_rect(Rect2(tx + 26.0, fl - h * 0.36, 14.0, 6.0), Color("#3D3935"))
	if lv >= 3:
		# Laboratório: telas com a curva de desempenho.
		var sx := x0 + r.size.x * 0.12
		var sr := Rect2(sx, r.position.y + h * 0.12, r.size.x * 0.7, h * 0.22)
		draw_rect(sr, Color("#0E1A14"))
		var pts := PackedVector2Array()
		for i in 9:
			pts.append(Vector2(sr.position.x + sr.size.x * float(i) / 8.0, sr.end.y - sr.size.y * (0.2 + 0.6 * (0.5 + 0.5 * sin(float(i) * 1.1 + _t)))))
		draw_polyline(pts, UIColors.D_GREEN, 1.5)
		draw_rect(sr, Color("#3D3935"), false, 1.5)


## Recuperação: maca de fisioterapia, banheira de gelo, sauna de madeira.
func _recup(r: Rect2, fl: float, _ground: float, lv: int) -> void:
	if lv <= 0:
		return
	var x0 := r.position.x + 6.0
	var h := fl - r.position.y
	draw_rect(Rect2(x0, fl - h * 0.2, r.size.x * 0.6, 6.0), Color("#F3EEE4", 0.85))
	draw_line(Vector2(x0 + 4.0, fl - h * 0.2 + 6.0), Vector2(x0 + 4.0, fl - 2.0), Color("#8A837A"), 2.0)
	draw_line(Vector2(x0 + r.size.x * 0.6 - 4.0, fl - h * 0.2 + 6.0), Vector2(x0 + r.size.x * 0.6 - 4.0, fl - 2.0), Color("#8A837A"), 2.0)
	if lv >= 2:
		var tub := Rect2(x0 + r.size.x * 0.1, fl - h * 0.14 - 18.0, r.size.x * 0.5, 14.0)
		draw_rect(tub, Color("#5B9BF0", 0.55))
		draw_rect(tub, Color("#B9B2A6"), false, 1.5)
	if lv >= 3:
		var sr := Rect2(x0 + r.size.x * 0.05, r.position.y + h * 0.18, r.size.x * 0.75, h * 0.34)
		draw_rect(sr, Color("#7A5230"))
		for k in 4:
			draw_line(Vector2(sr.position.x, sr.position.y + sr.size.y * float(k + 1) / 5.0), Vector2(sr.end.x, sr.position.y + sr.size.y * float(k + 1) / 5.0), Color("#5A3A1A"), 1.0)
		draw_rect(Rect2(sr.position.x + sr.size.x * 0.35, sr.position.y + sr.size.y * 0.2, sr.size.x * 0.3, sr.size.y * 0.5), Color("#F2C14E", 0.5))


## Obra: andaime e fita listrada.
func _obra(r: Rect2, top: float, bottom: float) -> void:
	var gold := UIColors.D_GOLD
	draw_rect(Rect2(r.position.x, top, r.size.x, bottom - top), Color(0, 0, 0, 0.35))
	var n := maxi(2, int(r.size.x / 34.0))
	for i in n + 1:
		var x := r.position.x + r.size.x * float(i) / float(n)
		draw_line(Vector2(x, top + 4.0), Vector2(x, bottom - 2.0), Color("#8A837A"), 2.0)
	for k in 3:
		var y := top + (bottom - top) * (0.25 + 0.3 * float(k))
		draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color("#8A837A"), 2.0)
	var ty := top + (bottom - top) * 0.55
	var tape := Rect2(r.position.x, ty, r.size.x, 12.0)
	draw_rect(tape, gold)
	var sx := r.position.x - 12.0
	while sx < r.end.x:
		var a := maxf(sx, r.position.x)
		var b := minf(sx + 8.0, r.end.x)
		if b > a:
			draw_colored_polygon(PackedVector2Array([Vector2(a, ty), Vector2(b, ty), Vector2(minf(b + 6.0, r.end.x), ty + 12.0), Vector2(minf(a + 6.0, r.end.x), ty + 12.0)]), Color("#111111"))
		sx += 16.0
	# O letreiro cabe na fatia da obra: a letra encolhe e ganha uma placa escura por trás.
	var font := get_theme_font(&"font", &"Title")
	var small := get_theme_font(&"font", &"Label")
	var word := I18n.t("EM OBRA")
	var left := int(team.works.get("left", 0))
	var weeks_txt := Fmt.plural(left, "semana", "semanas") if left > 0 else ""
	var room := r.size.x - 8.0
	var fs := 14
	while fs > 9 and font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	var ws := 12
	while ws > 9 and weeks_txt != "" and small.get_string_size(weeks_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, ws).x > room:
		ws -= 1
	var plate_w := minf(r.size.x - 2.0, maxf(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, small.get_string_size(weeks_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, ws).x) + 10.0)
	var plate := Rect2(r.position.x + (r.size.x - plate_w) * 0.5, ty - fs - 10.0, plate_w, fs + 8.0)
	draw_rect(plate, Color(0, 0, 0, 0.8))
	draw_string(font, Vector2(r.position.x, ty - 6.0), word, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, gold)
	if weeks_txt != "":
		var wy := ty + 14.0
		draw_rect(Rect2(r.position.x + (r.size.x - plate_w) * 0.5, wy, plate_w, ws + 8.0), Color(0, 0, 0, 0.8))
		draw_string(small, Vector2(r.position.x, wy + ws + 2.0), weeks_txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, ws, Color("#F3EEE4"))
