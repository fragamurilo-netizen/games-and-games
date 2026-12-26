class_name HudCrosshair
extends Control
## Mira na tela, no lugar da setinha do mouse, enquanto há arma de fogo ou de arremesso na mão.
##   · arma de fogo: quatro traços em volta de um ponto. A abertura entre eles é a dispersão de
##     verdade da arma agora (andando abre, correndo abre mais, mirando com o botão direito fecha,
##     o coice de cada tiro abre e volta), medida na distância do alvo. Espingarda mostra um anel.
##   · com alguém sob a mira os traços ficam vermelhos e cantoneiras marcam a pessoa; criança
##     fica em cinza (não dá para atacar criança).
##   · mirando (botão direito): fica mais nítida, aparece a linha do cano até o alvo e a
##     distância em metros.
##   · algo entre o cano e o alvo: um X âmbar onde a bala para de verdade (parede, motor, poste)
##     e um anel pequeno onde ela só atravessa (vidro, cerca, lataria), pela mesma penetração do
##     tiro (`Ballistics.preview`).
##   · recarregando, um arco em volta da mira mostra quanto falta; travada ou vazia, um aviso
##     curto embaixo.
##   · arremesso: o arco da granada no mundo (a parábola que ela faz de verdade) e um círculo no
##     chão onde ela cai; com o cursor além do alcance ele para no alcance máximo e fica
##     vermelho; se o arco bate numa parede antes, um X âmbar marca onde.
## Lê tudo de `Player.aim_info()`. Tamanho, cor e linha do cano vêm das Opções (`TitleScreen`).

const WHITE := Color(0.97, 0.97, 0.95)
const HOT := Color("ff4d5a")
const GREY := Color(0.62, 0.64, 0.66)
const AMBER := Color("f5b041")
const SHADOW := Color(0, 0, 0, 0.7)
## Cores que dá para escolher nas Opções (a cor de "preso numa pessoa" continua vermelha).
const COLORS := {
	"branco": Color(0.97, 0.97, 0.95),
	"verde": Color("5cf08a"),
	"amarelo": Color("ffe14d"),
	"ciano": Color("4de3ff"),
	"rosa": Color("ff7ad9"),
}

var game: Node
var font: Font
var _gap := 14.0          # abertura atual em pixels (suavizada)
var _pos := Vector2.ZERO  # centro atual (suavizado quando prende numa pessoa)
var _lock := 0.0          # 0..1, quanto está preso numa pessoa
var _info: Dictionary = {}
var _hid_mouse := false
var base_col := WHITE     # cor da mira sem ninguém na mira (Opções: mira_cor)
var scale_k := 1.0        # tamanho da mira (Opções: mira_tamanho)
var barrel_line := true   # linha do cano ao mirar (Opções: mira_linha)


func setup(g: Node, f: Font) -> void:
	game = g
	font = f
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	apply_options(TitleScreen.load_options())


## Lê tamanho, cor e linha do cano das opções salvas.
func apply_options(o: Dictionary) -> void:
	base_col = COLORS.get(String(o.get("mira_cor", "branco")), WHITE)
	scale_k = clampf(float(o.get("mira_tamanho", 1.0)), 0.5, 2.0)
	barrel_line = bool(o.get("mira_linha", true))


func _process(delta: float) -> void:
	var p: Node = game.player if game else null
	var show := p != null and p.has_method("aim_info") and not get_tree().paused
	if show and game.hud and game.hud.wheel and game.hud.wheel.visible:
		show = false
	_info = (p.call("aim_info") as Dictionary) if show else {}
	show = show and String(_info.get("tipo", "")) != ""
	visible = show
	_set_mouse_hidden(show)
	if not show:
		return
	var cam: Camera3D = game.camera.cam
	# o ponto de mira no chão (vem do mouse, do analógico do controle ou das ferramentas de foto)
	var ground: Vector3 = _info.get("chao", _info["alvo"])
	if cam.is_position_behind(ground):
		visible = false
		return
	var target := cam.unproject_position(ground)
	var locked := _info.get("pessoa") != null
	if locked and not cam.is_position_behind(_info["alvo"]):
		target = cam.unproject_position(_info["alvo"])
	var k := clampf(delta * 22.0, 0.0, 1.0)
	if game.camera.is_perspective():
		# em 1ª e 3ª pessoa a mira fica parada no centro; quem anda é a vista
		target = get_viewport_rect().size * 0.5
		k = 1.0
	_pos = target if _pos == Vector2.ZERO else _pos.lerp(target, k)
	_lock = move_toward(_lock, 1.0 if locked else 0.0, delta * 8.0)
	if String(_info["tipo"]) == "fogo":
		var gap := _spread_px(cam)
		_gap = lerpf(_gap, gap, clampf(delta * 16.0, 0.0, 1.0))
	queue_redraw()


func _exit_tree() -> void:
	_set_mouse_hidden(false)


func _set_mouse_hidden(h: bool) -> void:
	if h == _hid_mouse:
		return
	_hid_mouse = h
	Pad.hide_for_reticle(h)


## Raio da dispersão na distância do alvo, em pixels da tela.
func _spread_px(cam: Camera3D) -> float:
	var alvo: Vector3 = _info["alvo"]
	var dist := maxf((_info["de"] as Vector3).distance_to(alvo), 1.0)
	var r := dist * tan(deg_to_rad(float(_info["dispersao"])))
	var side := cam.global_transform.basis.x
	var px := cam.unproject_position(alvo).distance_to(cam.unproject_position(alvo + side * r))
	return clampf(px, 7.0 * scale_k, 220.0)


func _draw() -> void:
	if _info.is_empty():
		return
	if String(_info["tipo"]) == "arremesso":
		_draw_throw()
	else:
		_draw_gun()


func _col() -> Color:
	if bool(_info.get("crianca", false)):
		return GREY
	return base_col.lerp(HOT, _lock)


func _line(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	draw_line(a, b, SHADOW, w + 2.0, true)
	draw_line(a, b, col, w, true)


func _draw_gun() -> void:
	var c := _pos
	var aiming := bool(_info["mirando"])
	var col := _col()
	col.a = 1.0 if aiming else 0.85
	var w := (2.4 if aiming else 2.0) * scale_k
	var tick := (11.0 if aiming else 9.0) * scale_k
	var cam: Camera3D = game.camera.cam
	# linha do cano até o alvo, só mirando com calma (dá para desligar nas Opções)
	if aiming and barrel_line and not game.camera.is_perspective():
		var from: Vector3 = _info["de"]
		if not cam.is_position_behind(from):
			var a := cam.unproject_position(from)
			var dir := (c - a)
			var n := dir.length()
			if n > _gap + 12.0:
				dir /= n
				var seg := 7.0
				var t := 0.0
				var lc := Color(col.r, col.g, col.b, 0.35)
				while t < n - _gap - 6.0:
					draw_line(a + dir * t, a + dir * minf(t + seg, n - _gap - 6.0), lc, 1.2, true)
					t += seg * 2.0
	if bool(_info["chumbo"]):
		# espingarda: anel do tamanho do chumbo espalhado
		draw_arc(c, _gap, 0.0, TAU, 48, SHADOW, w + 2.0, true)
		draw_arc(c, _gap, 0.0, TAU, 48, col, w, true)
	else:
		for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
			_line(c + d * _gap, c + d * (_gap + tick), col, w)
	draw_circle(c, 2.6 * scale_k, SHADOW)
	draw_circle(c, 1.6 * scale_k, col)
	# cantoneiras em volta de quem está na mira
	if _lock > 0.01:
		var nb: Node3D = _info.get("pessoa")
		if nb and is_instance_valid(nb) and not cam.is_position_behind(nb.global_position):
			var h := float(nb.get("head_h"))
			var top := cam.unproject_position(nb.global_position + Vector3(0, h + 0.15, 0))
			var bot := cam.unproject_position(nb.global_position)
			var hh := absf(bot.y - top.y)
			var r := Rect2(Vector2(top.x - hh * 0.28, top.y), Vector2(hh * 0.56, hh))
			var bc := Color(col.r, col.g, col.b, 0.75 * _lock)
			var l := clampf(hh * 0.16, 6.0, 18.0)
			for corner: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
				var sx := 1.0 if corner.x < r.get_center().x else -1.0
				var sy := 1.0 if corner.y < r.get_center().y else -1.0
				_line(corner, corner + Vector2(l * sx, 0), bc, 1.6)
				_line(corner, corner + Vector2(0, l * sy), bc, 1.6)
	# o que está no caminho do cano: anel pequeno onde a bala atravessa, X onde ela para
	for tp: Vector3 in _info.get("atravessa", []):
		if not cam.is_position_behind(tp):
			var a2 := cam.unproject_position(tp)
			if a2.distance_to(c) > 6.0:
				draw_arc(a2, 4.5, 0.0, TAU, 16, SHADOW, 3.2, true)
				draw_arc(a2, 4.5, 0.0, TAU, 16, Color(AMBER.r, AMBER.g, AMBER.b, 0.75), 1.4, true)
	var blk: Vector3 = _info.get("bloqueio", Vector3.INF)
	if blk != Vector3.INF and not cam.is_position_behind(blk):
		var b := cam.unproject_position(blk)
		if b.distance_to(c) > 6.0:
			_x(b, 6.0, AMBER, 2.2)
	# recarga: arco que se completa
	var rl := float(_info["recarga"])
	var ring := _gap + tick + 7.0 * scale_k
	if rl >= 0.0:
		draw_arc(c, ring, 0.0, TAU, 48, Color(1, 1, 1, 0.18), 3.0 * scale_k, true)
		draw_arc(c, ring, -PI * 0.5, -PI * 0.5 + TAU * rl, 48, AMBER, 3.0 * scale_k, true)
	elif bool(_info["travada"]):
		_tag(c + Vector2(0, ring + 14.0), "TRAVADA  ·  X", AMBER)
	elif bool(_info["vazia"]):
		_tag(c + Vector2(0, ring + 14.0), "VAZIA  ·  X", AMBER)
	elif aiming:
		var dist := (_info["de"] as Vector3).distance_to(_info["alvo"])
		_tag(c + Vector2(ring + 6.0, 5.0), "%d m" % int(round(dist)), Color(col.r, col.g, col.b, 0.9), false)


func _draw_throw() -> void:
	var cam: Camera3D = game.camera.cam
	var alvo: Vector3 = _info["alvo"]
	var far := bool(_info["longe"])
	var col := HOT if far else base_col
	# o arco no mundo: a parábola que o objeto faz, tracejada, mais forte perto de onde cai
	var arc: PackedVector3Array = _info.get("arco", PackedVector3Array())
	var sp := PackedVector2Array()
	for q3 in arc:
		if cam.is_position_behind(q3):
			sp.clear()
			break
		sp.append(cam.unproject_position(q3))
	for i in range(0, sp.size() - 1, 2):
		var k := float(i) / maxf(sp.size() - 1.0, 1.0)
		var ac := Color(col.r, col.g, col.b, 0.35 + 0.5 * k)
		draw_line(sp[i], sp[i + 1], SHADOW, 3.4 * scale_k, true)
		draw_line(sp[i], sp[i + 1], ac, 1.6 * scale_k, true)
	if bool(_info.get("parede", false)):
		# bate numa parede antes de chegar ao chão: um X onde bate, sem círculo
		if not cam.is_position_behind(alvo):
			_x(cam.unproject_position(alvo), 7.0, AMBER, 2.2)
		return
	# elipse no chão: projeta um círculo de 1,8 m (o raio de estilhaço perto)
	var pts := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		var q := alvo + Vector3(cos(a), 0.0, sin(a)) * 1.8
		if cam.is_position_behind(q):
			return
		pts.append(cam.unproject_position(q))
	draw_polyline(pts, SHADOW, 3.6 * scale_k, true)
	draw_polyline(pts, Color(col.r, col.g, col.b, 0.85), 1.8 * scale_k, true)
	var c := cam.unproject_position(alvo)
	var t6 := 6.0 * scale_k
	_line(c + Vector2(-t6, 0), c + Vector2(t6, 0), col, 1.6 * scale_k)
	_line(c + Vector2(0, -t6), c + Vector2(0, t6), col, 1.6 * scale_k)
	if far:
		_tag(c + Vector2(0, 26.0), "ALCANCE MÁXIMO", HOT)


func _x(at: Vector2, r: float, col: Color, w: float) -> void:
	_line(at + Vector2(-r, -r), at + Vector2(r, r), col, w)
	_line(at + Vector2(-r, r), at + Vector2(r, -r), col, w)


func _tag(at: Vector2, text: String, col: Color, centered := true) -> void:
	if font == null:
		return
	var sz := 15
	var wdt := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var p := at + Vector2(-wdt * 0.5 if centered else 0.0, 0)
	draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, SHADOW)
	draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
