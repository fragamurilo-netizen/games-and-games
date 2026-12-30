class_name Contagem
extends Control
## Enquanto o tempo corre até uma data da Agenda: o bloco de folhas que se soltam, quanto falta e o comando de parar.
## Fica sob a barra e continua ali quando uma decisão interrompe a viagem, para retomar com um clique.

const TAM := Vector2(462, 70)
var jogo
var _semana := -1
var _botao: Button
var _nome: Label
var _falta: Label
var _solta := []             ## folhas no ar: [data, tempo de 0 a 1, giro]
var _corre := false


static func nova(j) -> Contagem:
	var c := Contagem.new()
	c.jogo = j
	return c


func _ready() -> void:
	custom_minimum_size = TAM
	size = TAM
	mouse_filter = MOUSE_FILTER_STOP
	visible = false
	_nome = Ui.corta(Ui.rot("", 17, Ui.TINTA, true))
	_falta = Ui.corta(Ui.rot("", 14, Ui.CINZA))
	_botao = Ui.bot("Parar", _troca)
	_botao.focus_mode = FOCUS_NONE
	var x := Ui.bot_ic("fechar", func(): jogo.desiste(), "Desistir desta data", 15)
	x.focus_mode = FOCUS_NONE
	for n in [_nome, _falta, _botao, x]: add_child(n)
	_nome.position = Vector2(82, 9); _nome.size = Vector2(222, 24)
	_falta.position = Vector2(82, 31); _falta.size = Vector2(222, 18)
	_botao.position = Vector2(314, 17); _botao.size = Vector2(92, 36)
	x.position = Vector2(414, 17); x.size = Vector2(36, 36)
	set_process(false)


func mostra() -> void:
	var d: Dictionary = jogo.destino
	var m: Mundo = jogo.m
	if d.is_empty() or m == null or int(d.ate) <= m.semana:
		_some()
		return
	if not visible:
		visible = true
		modulate.a = 1.0
		_semana = m.semana
		if not Ui.calmo:
			modulate.a = 0.0
			create_tween().tween_property(self, "modulate:a", 1.0, 0.18)
	elif m.semana != _semana:
		if not Ui.calmo:
			_solta.append([_semana, 0.0, 0.5 + 0.5 * sin(_semana * 2.4)])
			set_process(true)
		_semana = m.semana
	_corre = jogo.veloc > 0
	_nome.text = d.nome
	_nome.tooltip_text = "%s, %s" % [d.nome, m.data_txt(int(d.ate))]
	var n: int = int(d.ate) - m.semana
	_falta.text = "Falta 1 semana" if n == 1 else "Faltam %d semanas" % n
	if not _corre: _falta.text += ", parado"
	_botao.text = "Parar" if _corre else "Seguir"
	_botao.tooltip_text = "Pausar aqui (espaço)" if _corre else "Retomar o caminho (4)"
	queue_redraw()


func _some() -> void:
	if not visible: return
	if Ui.calmo or not is_inside_tree():
		visible = false
		return
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.25)
	t.tween_callback(func(): visible = false)


func _troca() -> void:
	if jogo.veloc > 0: jogo.define_veloc(0)
	else: jogo.pular()


func _process(dt: float) -> void:
	for x in _solta: x[1] += dt / 0.55
	_solta = _solta.filter(func(x): return x[1] < 1.0)
	queue_redraw()
	if _solta.is_empty(): set_process(false)


func _draw() -> void:
	if jogo.destino.is_empty(): return
	var m: Mundo = jogo.m
	var w := size.x
	var h := size.y
	draw_style_box(_chapa(), Rect2(0, 0, w, h))
	# película do caminho: os quadros já rodados ficam acesos
	var x0 := 82.0
	var larg := 222.0
	var d: Dictionary = jogo.destino
	var pct := clampf(float(m.semana - int(d.de)) / maxf(1.0, int(d.ate) - int(d.de)), 0.0, 1.0)
	draw_rect(Rect2(x0, 52, larg, 9), Color("120c10"))
	var q := 14
	for i in q:
		var r := Rect2(x0 + 2 + i * (larg - 2) / q, 54, (larg - 2) / q - 2, 5)
		var a := clampf(pct * q - i, 0.0, 1.0)
		draw_rect(r, Color("4a3d44").lerp(Color("f0b73f"), a))
	_folha(m.semana, Vector2(41, 34), -0.05, 1.0)
	for x in _solta:   # a folha arrancada sobe, gira e some
		var t: float = x[1]
		_folha(int(x[0]), Vector2(41 + 70.0 * t * (0.4 + x[2]), 34 - 96.0 * t + 40.0 * t * t), -0.05 + t * (1.0 + x[2]), 1.0 - t * t)


## Uma folha do bloco: tarja com o mês e o dia grande.
func _folha(s: int, c: Vector2, giro: float, a: float) -> void:
	var m: Mundo = jogo.m
	var p := m.data_curta(s).split(" ")
	draw_set_transform(c, giro)
	draw_rect(Rect2(-24, -26, 52, 58), Color(0, 0, 0, 0.35 * a))
	draw_rect(Rect2(-27, -29, 52, 58), Color(Color("fbf3df"), a))
	draw_rect(Rect2(-27, -29, 52, 16), Color(Color("b3261e"), a))
	draw_string(Ui.forte, Vector2(-27, -16.5), Fala.t(p[1].to_upper()), HORIZONTAL_ALIGNMENT_CENTER, 52, 12, Color(Color("fff6e4"), a))
	draw_string(Ui.titulo, Vector2(-27, 23), Fala.t(p[0]), HORIZONTAL_ALIGNMENT_CENTER, 52, 38, Color(Color("2a211a"), a))
	draw_set_transform(Vector2.ZERO)


static func _chapa() -> StyleBoxFlat:
	var s := Ui.caixa(Color(Ui.PAINEL, 0.97), 6, 0, Color(Ui.AMARELO, 0.55))
	s.shadow_color = Color(0, 0, 0, 0.45)
	s.shadow_size = 10
	s.shadow_offset = Vector2(0, 4)
	return s
