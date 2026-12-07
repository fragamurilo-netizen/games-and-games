class_name ScoreBars
extends Control
## Barras das notas das lutas (0 a 100), da mais velha para a mais nova: verde na vitória,
## vermelho na derrota, cinza no resto; a linha da média por cima.

var scores: Array = []
var results: Array = []


func _draw() -> void:
	if scores.is_empty():
		return
	var n := scores.size()
	var gap := 6.0
	var bw := (size.x - gap * float(n - 1)) / float(n)
	var font := get_theme_default_font()
	var fs := 15
	var h := size.y - fs - 4.0
	var tot := 0.0
	for i in n:
		var v := clampf(float(scores[i]), 0.0, 100.0)
		tot += v
		var r := String(results[i]) if i < results.size() else ""
		var col := UIColors.GREEN if r == "V" else (UIColors.RED if r == "D" else UIColors.MUTED)
		var bh := maxf(3.0, h * v / 100.0)
		var x := float(i) * (bw + gap)
		draw_rect(Rect2(x, h - bh, bw, bh), col)
		var t := str(int(v))
		var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if tw < bw + gap:
			draw_string(font, Vector2(x + (bw - tw) * 0.5, size.y - 2.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIColors.MUTED)
	var avg := tot / float(n)
	var ay := h - h * avg / 100.0
	draw_line(Vector2(0, ay), Vector2(size.x, ay), Color(UIColors.GOLD, 0.8), 2.0)
