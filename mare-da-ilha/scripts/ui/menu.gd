class_name Menu
extends Control
## Menus do jogo sobre a cena viva. Cada tela é uma lista de itens navegável por teclado, mouse ou
## controle, com um painel desenhado à direita. As telas moram em telas.gd.

signal som(qual: String)

var pilha: Array = []                 # {id, titulo, sub, itens, sel, painel, fundo, voltar, largura}
var _rot: Dictionary = {}             # animação por item
var _entra := 0.0
var _seg := Vector2i.ZERO              # direção que está sendo segurada
var _seg_t := 0.0                     # há quanto tempo
var _rep := 0.0                       # quanto falta para repetir
var _repete := false                  # só repete a direção que começou nesta tela
var _alav := {}                       # aparelho -> posição do analógico esquerdo
var _alav_d := Vector2i.ZERO
var _cruz := {}                       # aparelho -> {botão do direcional: true}
var _rol := 0.0
var _t := 0.0
var _ret: Array = []                  # retângulos clicáveis [Rect2, indice, parte]
var _logo: Texture2D
var _fotos := {}
var _fundo_de: Texture2D
var _fundo_para: Texture2D
var _fundo_k := 1.0
var _aviso := ""
var _aviso_t := 9.0
var _pergunta := {}
var texto_edit: LineEdit
var preto := 0.0
var carregando := {}                  # {titulo, sub, foto, f}
var _arrasta := -1
var ativo := true
var dicas_extra: Array = []

const X := 84.0
# Repetição ao segurar uma direção, em segundos
const ESPERA := 0.45                  # antes da primeira repetição
const PASSO_LISTA := 0.17
const PASSO_ESCOLHA := 0.32           # opções que dão a volta
const PASSO_BARRA := 0.10
# Analógico: só conta depois de LIGA e só solta abaixo de SOLTA, para o tremor não virar toque
const LIGA := 0.55
const SOLTA := 0.35
const CRUZ := {JOY_BUTTON_DPAD_UP: Vector2i.UP, JOY_BUTTON_DPAD_DOWN: Vector2i.DOWN, JOY_BUTTON_DPAD_LEFT: Vector2i.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2i.RIGHT}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_logo = Texturas.de("res://assets/marca/logo.png")
	Input.joy_connection_changed.connect(func(ap: int, _ligou: bool) -> void:
		_alav.erase(ap)
		_cruz.erase(ap))


func foto(n: String) -> Texture2D:
	if not _fotos.has(n):
		var c := "res://assets/telas/%s.jpg" % n
		_fotos[n] = Texturas.de(c) if FileAccess.file_exists(c) else null
	return _fotos[n]


# ------------------------------------------------------------------ pilha de telas

func abrir(t: Dictionary) -> void:
	t["sel"] = int(t.get("sel", 0))
	pilha.append(t)
	_chegou()


func trocar(t: Dictionary) -> void:
	pilha.clear()
	abrir(t)


func voltar() -> void:
	if pilha.is_empty():
		return
	var t: Dictionary = pilha.back()
	if t.has("voltar"):
		(t["voltar"] as Callable).call()
		return
	if pilha.size() > 1:
		pilha.pop_back()
		som.emit("volta")
		_chegou()
		if (pilha.back() as Dictionary).has("ao_voltar"):
			(pilha.back()["ao_voltar"] as Callable).call()


func fechar() -> void:
	pilha.clear()


func tela() -> Dictionary:
	return pilha.back() if not pilha.is_empty() else {}


func refazer(itens: Array) -> void:
	if pilha.is_empty():
		return
	var t := tela()
	t["itens"] = itens
	t["sel"] = clampi(int(t["sel"]), 0, itens.size() - 1)
	if itens[t["sel"]].get("k", "b") == "s":
		_anda(1)


func _chegou() -> void:
	_entra = 0.0
	_rol = 0.0
	_repete = false
	_rot.clear()
	var t := tela()
	if t["itens"].size() > 0 and t["itens"][t["sel"]].get("k", "b") == "s":
		_anda(1)
	_mudou_sel()


func _mudou_sel() -> void:
	var t := tela()
	if t.has("ao_mudar"):
		(t["ao_mudar"] as Callable).call(int(t["sel"]))


func fundo(tx: Texture2D) -> void:
	if tx == _fundo_para:
		return
	_fundo_de = _fundo_para
	_fundo_para = tx
	_fundo_k = 0.0


func avisar(s: String) -> void:
	_aviso = s
	_aviso_t = 0.0


func perguntar(titulo: String, texto: String, sim: String, f: Callable, nao := "Cancelar") -> void:
	_pergunta = {"t": titulo, "x": texto, "sim": sim, "nao": nao, "f": f, "i": 1}
	som.emit("abre")


# ------------------------------------------------------------------ entrada

func _anda(d: int) -> void:
	var t := tela()
	var n: int = t["itens"].size()
	if n == 0:
		return
	var i := int(t["sel"])
	for k in n:
		i = posmod(i + d, n)
		if t["itens"][i].get("k", "b") != "s" and not t["itens"][i].get("off", false):
			break
	if i != int(t["sel"]):
		t["sel"] = i
		som.emit("anda")
		_mudou_sel()


func _ajusta(d: int, rapido := false) -> void:
	var t := tela()
	if t["itens"].is_empty():
		return
	var it: Dictionary = t["itens"][t["sel"]]
	match str(it.get("k", "b")):
		"e", "c":
			var n: int = (it["op"] as Array).size()
			it["i"] = posmod(int(it["i"]) + d, n)
			som.emit("ajusta")
			(it["f"] as Callable).call(it["i"])
		"r":
			var v := clampf(float(it["v"]) + d * float(it["passo"]) * (3.0 if rapido else 1.0), it["min"], it["max"])
			if v != float(it["v"]):
				it["v"] = v
				som.emit("ajusta")
				(it["f"] as Callable).call(v)


func _aceita() -> void:
	var t := tela()
	if t["itens"].is_empty():
		return
	var it: Dictionary = t["itens"][t["sel"]]
	if it.get("off", false):
		som.emit("nega")
		return
	match str(it.get("k", "b")):
		"b":
			som.emit("ok")
			(it["f"] as Callable).call()
		"t":
			_editar(it)
		"e", "c":
			_ajusta(1)


func _editar(it: Dictionary) -> void:
	if texto_edit != null:
		return
	texto_edit = LineEdit.new()
	texto_edit.text = str(it["v"])
	texto_edit.max_length = 22
	texto_edit.add_theme_font_override("font", Tema.fonte("cond_b"))
	texto_edit.add_theme_font_size_override("font_size", 30)
	texto_edit.position = Vector2(X + 250, size.y * 0.5 - 30)
	texto_edit.size = Vector2(420, 60)
	add_child(texto_edit)
	texto_edit.grab_focus()
	texto_edit.select_all()
	texto_edit.text_submitted.connect(func(s: String) -> void:
		if s.strip_edges() != "":
			it["v"] = s.strip_edges()
			(it["f"] as Callable).call(it["v"])
		texto_edit.queue_free()
		texto_edit = null)


func _ouvindo() -> bool:
	return ativo and not pilha.is_empty() and carregando.is_empty() and preto <= 0.5


## Guarda analógico e direcional de cada aparelho. Devolve true se o evento era de um deles.
func _le_controle(e: InputEvent) -> bool:
	if e is InputEventJoypadMotion:
		var m := e as InputEventJoypadMotion
		if m.axis != JOY_AXIS_LEFT_X and m.axis != JOY_AXIS_LEFT_Y:
			return false
		var v: Vector2 = _alav.get(m.device, Vector2.ZERO)
		if m.axis == JOY_AXIS_LEFT_X:
			v.x = m.axis_value
		else:
			v.y = m.axis_value
		_alav[m.device] = v
		return true
	if e is InputEventJoypadButton and CRUZ.has((e as InputEventJoypadButton).button_index):
		var b := e as InputEventJoypadButton
		var c: Dictionary = _cruz.get_or_add(b.device, {})
		if b.pressed:
			c[b.button_index] = true
		else:
			c.erase(b.button_index)
		return true
	return false


## Uma direção por vez, juntando analógico, direcional e teclado.
func _rumo() -> Vector2i:
	var v := Vector2.ZERO
	for q: Vector2 in _alav.values():
		if q.length() > v.length():
			v = q
	var preso := v.dot(Vector2(_alav_d))
	var solto := absf(v.y) if _alav_d.x != 0 else absf(v.x)
	if _alav_d == Vector2i.ZERO or preso < SOLTA or solto > preso + 0.2:
		_alav_d = Vector2i.ZERO
		if maxf(absf(v.x), absf(v.y)) > LIGA:
			_alav_d = Vector2i(int(signf(v.x)), 0) if absf(v.x) > absf(v.y) else Vector2i(0, int(signf(v.y)))
	if _alav_d != Vector2i.ZERO:
		return _alav_d
	var d := Vector2i.ZERO
	for c: Dictionary in _cruz.values():
		for b: int in c:
			d += CRUZ[b]
	for q: Array in [["esq", Vector2i.LEFT], ["dir", Vector2i.RIGHT], ["cima", Vector2i.UP], ["baixo", Vector2i.DOWN]]:
		for k: int in Controle.ACOES[q[0]]:
			if Input.is_physical_key_pressed(k):
				d += q[1]
				break
	d = d.sign()
	return Vector2i(0, d.y) if d.y != 0 else d


func _move(d: Vector2i, rapido := false) -> void:
	if not _pergunta.is_empty():
		if d.x != 0:
			_pergunta["i"] = 1 - int(_pergunta["i"])
			som.emit("anda")
	elif d.y != 0:
		_anda(d.y)
	else:
		_ajusta(d.x, rapido)


func _input(e: InputEvent) -> void:
	Controle.observar(e)
	var do_controle := _le_controle(e)
	var ouve := _ouvindo() and texto_edit == null
	if do_controle or e is InputEventKey:
		var d := _rumo()
		if d != _seg:
			_seg = d
			_seg_t = 0.0
			_rep = ESPERA
			_repete = ouve and d != Vector2i.ZERO
			if _repete:
				_move(d)
				get_viewport().set_input_as_handled()
				return
		if do_controle and ouve:
			get_viewport().set_input_as_handled()
			return
	if not _ouvindo():
		return
	if texto_edit != null:
		if e.is_action_pressed("pausa"):
			texto_edit.queue_free()
			texto_edit = null
			get_viewport().set_input_as_handled()
		return
	var ok: bool = e.is_action_pressed("levanta") or (e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER])
	var nao: bool = e.is_action_pressed("pausa") or e.is_action_pressed("fura") and not e is InputEventKey or (e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_BACKSPACE)
	if not _pergunta.is_empty():
		if ok:
			var p := _pergunta
			_pergunta = {}
			som.emit("ok" if p["i"] == 0 else "volta")
			if p["i"] == 0:
				(p["f"] as Callable).call()
		elif nao:
			_pergunta = {}
			som.emit("volta")
		elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			for r: Array in _ret:
				if (r[0] as Rect2).has_point(e.position):
					var p := _pergunta
					_pergunta = {}
					if r[1] == 0:
						(p["f"] as Callable).call()
					break
		get_viewport().set_input_as_handled()
		return
	if ok:
		_aceita()
	elif nao:
		voltar()
	elif e is InputEventMouseMotion:
		if _arrasta >= 0:
			_arrastar(e.position)
		else:
			for r: Array in _ret:
				if (r[0] as Rect2).has_point(e.position) and r[1] != int(tela()["sel"]) and r[1] >= 0:
					tela()["sel"] = r[1]
					som.emit("anda")
					_mudou_sel()
					break
		return
	elif e is InputEventMouseButton:
		var m := e as InputEventMouseButton
		if m.button_index == MOUSE_BUTTON_LEFT:
			if not m.pressed:
				_arrasta = -1
				return
			for r: Array in _ret:
				if (r[0] as Rect2).has_point(m.position):
					tela()["sel"] = r[1]
					_mudou_sel()
					match str(r[2]):
						"menos": _ajusta(-1)
						"mais": _ajusta(1)
						"barra":
							_arrasta = r[1]
							_arrastar(m.position)
						_: _aceita()
					break
		elif m.pressed and m.button_index == MOUSE_BUTTON_WHEEL_UP:
			_anda(-1)
		elif m.pressed and m.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_anda(1)
		elif m.pressed and m.button_index == MOUSE_BUTTON_RIGHT:
			voltar()
	else:
		var t := tela()
		for q: Array in t.get("atalhos", []):
			if Controle.apertou(e, q[0]):
				(q[2] as Callable).call()
				som.emit("ok")
				break
		return
	if not e is InputEventMouse:
		get_viewport().set_input_as_handled()


func _arrastar(p: Vector2) -> void:
	for r: Array in _ret:
		if r[1] == _arrasta and str(r[2]) == "barra":
			var it: Dictionary = tela()["itens"][_arrasta]
			var q := r[0] as Rect2
			var v := lerpf(it["min"], it["max"], clampf((p.x - q.position.x - 8.0) / (q.size.x - 16.0), 0.0, 1.0))
			v = snappedf(v, it["passo"])
			if v != float(it["v"]):
				it["v"] = v
				(it["f"] as Callable).call(v)
			return


func _process(_d: float) -> void:
	var dt := minf(get_process_delta_time() / maxf(Engine.time_scale, 0.05), 0.1)
	_t += dt
	_aviso_t += dt
	_fundo_k = minf(_fundo_k + dt * 2.6, 1.0)
	_entra = minf(_entra + dt * 3.2, 1.0)
	# segura a direção: repete
	if _repete and _ouvindo() and texto_edit == null and _pergunta.is_empty():
		if _rumo() != _seg:
			_repete = false                   # soltou sem aviso (a janela perdeu o foco)
			_seg = Vector2i.ZERO
		else:
			_seg_t += dt
			_rep -= dt
			if _rep <= 0.0:
				var barra := _seg.x != 0 and str(tela()["itens"][tela()["sel"]].get("k", "b")) == "r"
				_rep = PASSO_LISTA if _seg.y != 0 else PASSO_BARRA if barra else PASSO_ESCOLHA
				_move(_seg, _seg_t > 1.5)
	queue_redraw()


# ------------------------------------------------------------------ desenho

func _draw() -> void:
	var W := size
	_ret.clear()
	if not carregando.is_empty():
		_carrega(W)
		return
	if pilha.is_empty():
		if preto > 0.0:
			draw_rect(Rect2(Vector2.ZERO, W), Color(0.01, 0.03, 0.045, preto))
		return
	var t := tela()
	if _fundo_para != null or _fundo_de != null:
		if _fundo_de != null and _fundo_k < 1.0:
			_cobre(_fundo_de, W, 1.0)
		if _fundo_para != null:
			_cobre(_fundo_para, W, Tema.sai(_fundo_k))
	# véu da esquerda: a cena continua à mostra
	var f := float(t.get("veu", 0.86))
	_degrade(Rect2(0, 0, W.x * 0.62, W.y), Color(0.015, 0.055, 0.08, f), Color(0.015, 0.055, 0.08, 0.0), true)
	_degrade(Rect2(0, W.y - 170, W.x, 170), Color(0.015, 0.05, 0.07, 0.0), Color(0.015, 0.05, 0.07, 0.72), false)
	var e := Tema.sai(_entra)
	draw_set_transform(Vector2(-26.0 * (1.0 - e), 0))
	if t.get("inicio", false):
		_inicio(t, W, e)
	else:
		_cabeca(t, W, e)
		_lista(t, W, e)
	draw_set_transform(Vector2.ZERO)
	if t.has("painel"):
		(t["painel"] as Callable).call(self, Rect2(W.x * 0.50, 84, W.x * 0.50 - 72, W.y - 84 - 116), e)
	_rodape(t, W)
	if _aviso_t < 3.4:
		var a := clampf(minf(_aviso_t * 5.0, (3.4 - _aviso_t) * 2.0), 0.0, 1.0)
		var w := Tema.largura(_aviso, "cond_b", 24) + 56
		Tema.caixa(self, Rect2(W.x * 0.5 - w * 0.5, 40 - 14 * (1.0 - a), w, 52), Color(Tema.TINTA, 0.94 * a), 6)
		draw_rect(Rect2(W.x * 0.5 - w * 0.5, 40 - 14 * (1.0 - a), 6, 52), Color(Tema.CORAL, a))
		Tema.texto(self, Vector2(W.x * 0.5 + 3, 74 - 14 * (1.0 - a)), _aviso, "cond_b", 24, Color(Tema.ESPUMA, a), 0.5)
	if not _pergunta.is_empty():
		_caixa_pergunta(W)
	if preto > 0.0:
		draw_rect(Rect2(Vector2.ZERO, W), Color(0.01, 0.03, 0.045, preto))


func _cobre(tx: Texture2D, W: Vector2, a: float) -> void:
	var s := tx.get_size()
	var k := maxf(W.x / s.x, W.y / s.y) * (1.02 + 0.015 * sin(_t * 0.12))
	draw_texture_rect(tx, Rect2((W - s * k) * 0.5, s * k), false, Color(1, 1, 1, a))


func _degrade(r: Rect2, a: Color, b: Color, deitado: bool) -> void:
	var p := PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)])
	draw_polygon(p, PackedColorArray([a, b, b, a] if deitado else [a, a, b, b]))


func _inicio(t: Dictionary, W: Vector2, e: float) -> void:
	var lw := 470.0
	draw_texture_rect(_logo, Rect2(X - 14, 76, lw, lw * _logo.get_height() / _logo.get_width()), false, Color(1, 1, 1, e))
	var y := W.y * 0.34
	# cabe tudo entre o logo e o rodapé, com qualquer número de opções
	var h := minf(62.0, (W.y - 128.0 - y) / maxf(t["itens"].size() - 1.0, 1.0))
	for i in t["itens"].size():
		var it: Dictionary = t["itens"][i]
		var s: bool = i == int(t["sel"])
		var k := _anima(i, s)
		draw_rect(Rect2(X - 24, y - 45, 7, 50), Color(Tema.CORAL, k * e))
		var cor := Tema.ESPUMA if s else Color(Tema.ESPUMA, 0.70)
		cor.a *= e
		Tema.texto(self, Vector2(X + 10.0 * k, y), str(it["t"]).to_upper(), "tit", int(46 + 6 * k), cor)
		if s and it.has("sub"):
			Tema.texto(self, Vector2(X + 22 + Tema.largura(str(it["t"]).to_upper(), "tit", 52) + 14, y - 5), str(it["sub"]), "txt", 19, Color(Tema.ESPUMA, 0.85 * e * k))
		_ret.append([Rect2(X - 24, y - 48, 560, h), i, "b"])
		y += h


func _cabeca(t: Dictionary, _W: Vector2, e: float) -> void:
	var y := 126.0
	Tema.texto(self, Vector2(X, y), str(t["titulo"]).to_upper(), "tit", 70, Color(Tema.ESPUMA, e))
	if str(t.get("sub", "")) != "":
		Tema.texto(self, Vector2(X + 2, y + 36), str(t["sub"]), "txt", 20, Color(Tema.CINZA, e))


func _lista(t: Dictionary, W: Vector2, e: float) -> void:
	var y0 := float(t.get("y", 210.0))
	var fim := W.y - 112.0
	var larg := float(t.get("largura", 590.0))
	var alt := float(t.get("alt", 54.0))
	var tot := 0.0
	var ys := []
	for it: Dictionary in t["itens"]:
		ys.append(tot)
		tot += 46.0 if it.get("k", "b") == "s" else alt
	var vis := fim - y0
	var alvo := 0.0
	if tot > vis:
		alvo = clampf(float(ys[t["sel"]]) - vis * 0.45, 0.0, tot - vis)
	_rol = lerpf(_rol, alvo, 0.22)
	for i in t["itens"].size():
		var it: Dictionary = t["itens"][i]
		var y: float = y0 + float(ys[i]) - _rol
		if y < y0 - 4.0 or y + alt > fim + 6.0:
			continue
		var bor := clampf(minf((y - y0 + 40.0) / 40.0, (fim - y) / 40.0), 0.0, 1.0) if tot > vis else 1.0
		var a := e * bor
		if it.get("k", "b") == "s":
			Tema.texto(self, Vector2(X, y + 34), str(it["t"]).to_upper(), "cond_b", 17, Color(Tema.LAGOA, a), 0.0, 1.6)
			continue
		var s: bool = i == int(t["sel"])
		var k := _anima(i, s)
		var off: bool = it.get("off", false)
		var r := Rect2(X - 16, y, larg, alt - 6)
		if k > 0.01:
			Tema.caixa(self, r, Color(Tema.ESPUMA, snappedf(0.97 * k * a, 0.05)), 4)
		var cor := Tema.ESPUMA.lerp(Tema.TINTA, k)
		cor.a = a * (0.38 if off else 0.92)
		var by := y + alt * 0.5 + 6.0
		var x := X + 4.0
		if it.has("cor"):
			draw_rect(Rect2(X - 16, y, 6, alt - 6), Color(it["cor"], a))
		if it.has("num"):
			Tema.texto(self, Vector2(x + 14, by), str(it["num"]), "num_m", 26, Color(cor, cor.a * 0.65), 0.5)
			x += 42.0
		Tema.texto(self, Vector2(x, by), str(it["t"]), "cond", 26, cor)
		var xr := r.end.x - 16.0
		match str(it.get("k", "b")):
			"b":
				if it.has("dir"):
					Tema.texto(self, Vector2(xr, by), str(it["dir"]), str(it.get("dir_f", "cond_m")), 23, Color(it["dir_cor"] if it.has("dir_cor") and k < 0.5 else cor, cor.a), 1.0)
				if it.has("estrelas"):
					for q in 3:
						_estrela(Vector2(xr - 12 - (2 - q) * 26.0, by - 8.0), 9.0, Color(Tema.SOL if q < int(it["estrelas"]) else cor, a if q < int(it["estrelas"]) else 0.20 * a), q < int(it["estrelas"]))
				_ret.append([r, i, "b"])
			"t":
				Tema.texto(self, Vector2(xr, by), str(it["v"]), "cond_b", 25, cor, 1.0)
				_ret.append([r, i, "b"])
			"e":
				var v := str(it["op"][it["i"]])
				var cw := maxf(200.0, Tema.largura(v, "cond_b", 25) + 60.0)
				Tema.texto(self, Vector2(xr - cw * 0.5, by), v, "cond_b", 25, cor, 0.5)
				_seta(Vector2(xr - cw + 8, y + alt * 0.5 - 3), -1, cor)
				_seta(Vector2(xr - 8, y + alt * 0.5 - 3), 1, cor)
				_ret.append([Rect2(xr - cw - 10, y, 40, alt), i, "menos"])
				_ret.append([Rect2(xr - 30, y, 46, alt), i, "mais"])
				_ret.append([r, i, "b"])
			"r":
				var bw := 190.0
				var q := (float(it["v"]) - float(it["min"])) / (float(it["max"]) - float(it["min"]))
				var o := Vector2(xr - bw, y + alt * 0.5 - 3)
				draw_rect(Rect2(o - Vector2(0, 2), Vector2(bw, 4)), Color(cor, cor.a * 0.28))
				if float(it["min"]) < 0.0 and float(it["max"]) > 0.0:
					var z := -float(it["min"]) / (float(it["max"]) - float(it["min"]))
					draw_rect(Rect2(o + Vector2(bw * minf(z, q), -2), Vector2(bw * absf(q - z), 4)), Color(Tema.CORAL, a))
				else:
					draw_rect(Rect2(o - Vector2(0, 2), Vector2(bw * q, 4)), Color(Tema.CORAL, a))
				draw_circle(o + Vector2(bw * q, 0), 8.0, Color(cor, a), true, -1.0, true)
				Tema.texto(self, Vector2(xr - bw - 18, by), (it["fmt"] as Callable).call(it["v"]) if it.has("fmt") else "%d" % roundi(q * 100.0), "num_m", 26, cor, 1.0)
				_ret.append([Rect2(o.x - 8, y, bw + 16, alt), i, "barra"])
				_ret.append([r, i, "b"])
			"c":
				var n: int = (it["op"] as Array).size()
				var pw := minf(26.0, 330.0 / n)
				for j in n:
					var c := Vector2(xr - (n - 1 - j) * pw - pw * 0.5, y + alt * 0.5 - 3)
					if j == int(it["i"]):
						draw_circle(c, pw * 0.5 + 2.5, Color(cor, a), true, -1.0, true)
						draw_circle(c, pw * 0.5, Color(Tema.TINTA if k < 0.5 else Tema.ESPUMA, a), true, -1.0, true)
					draw_circle(c, pw * 0.40, Color(Color.html(str(it["op"][j])), a), true, -1.0, true)
				_ret.append([r, i, "b"])
	if tot > vis:
		var h := vis * vis / tot
		draw_rect(Rect2(X - 34, y0, 3, vis), Color(Tema.ESPUMA, 0.10 * e))
		draw_rect(Rect2(X - 34, y0 + (vis - h) * _rol / (tot - vis), 3, h), Color(Tema.ESPUMA, 0.55 * e))


func _anima(i: int, s: bool) -> float:
	var k := float(_rot.get(i, 0.0))
	k = lerpf(k, 1.0 if s else 0.0, 0.30)
	if absf(k - (1.0 if s else 0.0)) < 0.01:
		k = 1.0 if s else 0.0
	_rot[i] = k
	return k


func _seta(c: Vector2, d: int, cor: Color) -> void:
	draw_polyline(PackedVector2Array([c + Vector2(-4 * d, -8), c + Vector2(4 * d, 0), c + Vector2(-4 * d, 8)]), cor, 2.6, true)


func _estrela(c: Vector2, r: float, cor: Color, cheia: bool) -> void:
	var p := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + TAU * i / 10.0
		p.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
	if cheia:
		draw_colored_polygon(p, cor)
	else:
		draw_colored_polygon(p, cor)


func _rodape(t: Dictionary, W: Vector2) -> void:
	var y := W.y - 48.0
	var x := X - 16.0
	var lst: Array = [["levanta", "Escolher"]]
	if pilha.size() > 1 or t.has("voltar"):
		lst.append(["pausa" if not Controle.com_controle else "fura", "Voltar"])
	for q: Array in t.get("atalhos", []):
		lst.append([q[0], q[1]])
	for q: Array in lst:
		var ac: String = q[0]
		x += Tema.tecla(self, Vector2(x, y), ac if not (ac == "levanta" and not Controle.com_controle) else ac, 30) + 10
		x += Tema.texto(self, Vector2(x, y + 7), q[1], "cond", 21, Color(Tema.ESPUMA, 0.9)) + 28
	if t.get("sem_carteira", false):
		return
	var f := Perfil.ficha()
	var din := "R$ " + milhar(int(Perfil.d["dinheiro"]))
	var xr := W.x - 72.0
	var w := Tema.texto(self, Vector2(xr, y + 9), din, "num_m", 30, Tema.SOL, 1.0)
	Tema.texto(self, Vector2(xr - w - 26, y + 7), str(f.get("nome", "")), "cond", 22, Tema.ESPUMA, 1.0)


static func milhar(n: int) -> String:
	var s := str(absi(n))
	var o := ""
	while s.length() > 3:
		o = "." + s.right(3) + o
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + o


func _caixa_pergunta(W: Vector2) -> void:
	_ret.clear()
	draw_rect(Rect2(Vector2.ZERO, W), Color(0.01, 0.03, 0.045, 0.66))
	var w := 640.0
	var r := Rect2(W.x * 0.5 - w * 0.5, W.y * 0.5 - 130, w, 260)
	Tema.caixa(self, r, Color("#0b2530"), 8)
	draw_rect(Rect2(r.position, Vector2(w, 5)), Tema.CORAL)
	Tema.texto(self, r.position + Vector2(36, 66), str(_pergunta["t"]).to_upper(), "tit", 40)
	draw_multiline_string(Tema.fonte("txt"), r.position + Vector2(36, 104), str(_pergunta["x"]), HORIZONTAL_ALIGNMENT_LEFT, w - 72, 20, 3, Tema.CINZA)
	for i in 2:
		var b := Rect2(r.position.x + 36 + i * (w - 72 + 16) * 0.5, r.end.y - 76, (w - 72 - 16) * 0.5, 48)
		var s: bool = int(_pergunta["i"]) == i
		Tema.caixa(self, b, Tema.ESPUMA if s else Color(1, 1, 1, 0.08), 5)
		Tema.texto(self, b.get_center() + Vector2(0, 9), str(_pergunta["sim" if i == 0 else "nao"]), "cond_b", 24, Tema.TINTA if s else Tema.ESPUMA, 0.5)
		_ret.append([b, i, "b"])


func _carrega(W: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, W), Color("#041219"))
	var tx: Texture2D = carregando.get("foto")
	if tx != null:
		_cobre(tx, W, 1.0)
	_degrade(Rect2(0, W.y * 0.45, W.x, W.y * 0.55), Color(0.01, 0.045, 0.065, 0.0), Color(0.01, 0.045, 0.065, 0.95), false)
	Tema.texto(self, Vector2(X, W.y - 168), str(carregando.get("titulo", "")).to_upper(), "tit", 92)
	Tema.texto(self, Vector2(X + 3, W.y - 126), str(carregando.get("sub", "")), "txt", 23, Color(Tema.ESPUMA, 0.85))
	var f := float(carregando.get("f", 0.0))
	draw_rect(Rect2(X, W.y - 84, W.x - X * 2, 4), Color(Tema.ESPUMA, 0.18))
	draw_rect(Rect2(X, W.y - 84, (W.x - X * 2) * f, 4), Tema.CORAL)
	Tema.texto(self, Vector2(X, W.y - 48), str(carregando.get("dica", "")), "txt", 19, Tema.CINZA)
	draw_texture_rect(_logo, Rect2(W.x - 72 - 210, 56, 210, 210.0 * _logo.get_height() / _logo.get_width()), false)


# ------------------------------------------------------------------ peças para os painéis

func rotulo(p: Vector2, s: String, cor := Tema.CINZA) -> void:
	Tema.texto(self, p, s.to_upper(), "cond_b", 16, cor, 0.0, 1.2)


func dado(p: Vector2, nome: String, valor: String, un := "", a := 1.0) -> void:
	rotulo(p, nome, Color(Tema.CINZA, a))
	var w := Tema.texto(self, p + Vector2(0, 42), valor, "num", 44, Color(Tema.ESPUMA, a))
	if un != "":
		Tema.texto(self, p + Vector2(w + 6, 42), un, "cond_m", 22, Color(Tema.CINZA, a))


func barra(p: Vector2, w: float, nome: String, v: float, cor := Tema.CORAL, a := 1.0, alvo := -1.0) -> void:
	Tema.texto(self, p, nome, "cond", 21, Color(Tema.ESPUMA, a))
	Tema.texto(self, p + Vector2(w, 0), "%d" % roundi(v * 100.0), "num_m", 24, Color(Tema.ESPUMA, a), 1.0)
	draw_rect(Rect2(p + Vector2(0, 10), Vector2(w, 5)), Color(Tema.ESPUMA, 0.14 * a))
	draw_rect(Rect2(p + Vector2(0, 10), Vector2(w * clampf(v, 0, 1), 5)), Color(cor, a))
	if alvo >= 0.0:
		draw_rect(Rect2(p + Vector2(w * clampf(alvo, 0, 1) - 1, 6), Vector2(3, 13)), Color(Tema.ESPUMA, a))


func paragrafo(p: Vector2, w: float, s: String, tam := 20, cor := Tema.ESPUMA, linhas := 6) -> float:
	var f := Tema.fonte("txt")
	draw_multiline_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, w, tam, linhas, cor)
	return f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, w, tam, linhas).y
