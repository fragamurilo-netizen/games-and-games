class_name PlacasVivas
extends Node
## O que as placas de LED de volta da disputa mostram ao vivo: a prova e as bandeiras de quem compete, o gol, o ponto de
## placar e o pódio. É uma imagem só, desenhada quando o texto muda e dividida por todas as placas do cenário.
const LARGO := 3072
var tempo := 0.0                      # quanto falta do aviso que toma as placas
var entra := 0.0
var _vp: SubViewport
var _tela: PainelLed.Tela
var _dono := PainelLed.new()


static func nova(pai: Node) -> PlacasVivas:
	var p := PlacasVivas.new()
	pai.add_child(p)
	return p


func _ready() -> void:
	set_process(false)
	_dono.pinta = PainelLed.faixa
	if DisplayServer.get_name() == "headless":
		return
	_vp = SubViewport.new()
	_vp.size = Vector2i(LARGO, LARGO / 16)
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_tela = PainelLed.Tela.new()
	_tela.dono = _dono
	_tela.size = Vector2(_vp.size)
	_vp.add_child(_tela)


## partes: textos ou {cod, txt}. aviso: segundos em que o recado toma metade das placas (0 = só entra no rodízio).
func mostra(partes: Array, fundo := Brand.INK, letra := PainelLed.LETRA, aviso := 0.0) -> void:
	_dono.dados = {"partes": partes, "fundo": fundo, "letra": letra}
	tempo = aviso
	entra = 0.0
	if _vp == null:
		return
	_tela.queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var m := Stage.board_mat()
	m.set_shader_parameter("vivo", _vp.get_texture())
	m.set_shader_parameter("vivo_on", 1.0)
	m.set_shader_parameter("aviso", 0.0)
	set_process(aviso > 0.0)


func _process(dt: float) -> void:
	tempo -= dt
	entra = move_toward(entra, 1.0 if tempo > 0.0 else 0.0, dt * 1.6)
	Stage.board_mat().set_shader_parameter("aviso", entra)
	if tempo <= 0.0 and entra <= 0.0:
		set_process(false)


func _exit_tree() -> void:
	if _vp != null and Stage._board_mat != null:
		# a imagem morre com a prova: a próxima não pode mostrar uma tela vazia
		Stage._board_mat.set_shader_parameter("vivo_on", 0.0)
		Stage._board_mat.set_shader_parameter("aviso", 0.0)
		Stage._board_mat.set_shader_parameter("vivo", null)


func _notification(o_que: int) -> void:
	if o_que == NOTIFICATION_PREDELETE and is_instance_valid(_dono):
		_dono.free()


## A chamada da prova: nome, fase e as bandeiras de quem disputa.
func chamada(s: Sport) -> void:
	var ps: Array = [str(s.ev.get("prova", "")).to_upper(), s.fase_txt("FINAL")]
	var paises: Array = []
	for p: Dictionary in s.people:
		if not paises.has(p["pais"]):
			paises.append(p["pais"])
	for c: String in paises.slice(0, 8):
		ps.append({"cod": c, "txt": c})
	mostra(ps)


## O pódio da prova nas placas, assim que ela acaba.
func podio(rows: Array) -> void:
	var ps: Array = []
	for k in mini(3, rows.size()):
		var p: Dictionary = rows[k]["p"]
		ps.append({"cod": str(p["pais"]), "txt": "%dº %s  %s" % [k + 1, str(p.get("sobrenome", "")).to_upper(), str(rows[k].get("txt", ""))]})
	if not ps.is_empty():
		mostra(ps, Brand.GOLD, Brand.INK, 14.0)
