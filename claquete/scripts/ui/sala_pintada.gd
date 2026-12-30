class_name SalaPintada
extends Control
## Uma sala em tela cheia por cima da partida: o cenário pintado ao fundo e uma página que encolhe para caber.
## O que é preso com poe() acompanha a pintura; o que vai em painel() fica nas bordas da tela.

var jogo
var telao: Telao
var pagina: Control
var tecla := Callable()     ## recebe o evento e devolve se usou
var _cena := ""
var _presos := []


static func abrir(j, cena: String, fixa := false) -> SalaPintada:
	var s := SalaPintada.new()
	s.jogo = j
	s._cena = cena
	Ui.limpar(j.por_cima())
	j.camada.visible = true
	j.camada.set_meta("fecha", true)
	s.mouse_filter = MOUSE_FILTER_STOP
	s.telao = Telao.novo()
	s.telao.inteiro = true
	s.telao.fixo = fixa
	s.add_child(s.telao)
	s.pagina = Control.new()
	s.pagina.mouse_filter = MOUSE_FILTER_IGNORE
	s.add_child(s.pagina)
	j.camada.add_child(s)
	s.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	s.telao.mostra(cena, j.m.ano() if j.m else 0)
	s.resized.connect(s._encaixa)
	s._encaixa()
	return s


## Prende um nó a um retângulo da pintura de 1920 por 1080.
func poe(no: Control, r: Rect2) -> Control:
	pagina.add_child(no)
	_presos.append([no, r])
	_prende(no, r)
	return no


## Painel preso às bordas: valores negativos contam da direita ou de baixo.
func painel(p: Control, esq: float, alto: float, dir: float, baixo: float) -> Control:
	pagina.add_child(p)
	p.set_anchors_preset(PRESET_FULL_RECT)
	p.anchor_left = 0.0 if esq >= 0.0 else 1.0
	p.offset_left = esq
	p.anchor_top = 0.0 if alto >= 0.0 else 1.0
	p.offset_top = alto
	p.anchor_right = 1.0 if dir <= 0.0 else 0.0
	p.offset_right = dir
	p.anchor_bottom = 1.0 if baixo <= 0.0 else 0.0
	p.offset_bottom = baixo
	return p


## Faixa de comandos no pé da tela.
func pe(filhos: Array) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.caixa(Color(Ui.FUNDO, 0.86), 0, 0))
	p.add_child(Ui.margem(Ui.linha(filhos, 14), 22, 9, 22, 9))
	pagina.add_child(p)
	p.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	p.offset_top = -62
	return p


func _process(_dt: float) -> void:
	for x in _presos: if is_instance_valid(x[0]): _prende(x[0], x[1])


func _prende(no: Control, r: Rect2) -> void:
	var k := pagina.scale.x
	var a := telao.ponto(r.position / Vector2(1920, 1080)) / k
	var b := telao.ponto(r.end / Vector2(1920, 1080)) / k
	no.position = a
	if absf(no.size.x - (b.x - a.x)) > 0.5 or absf(no.size.y - (b.y - a.y)) > 0.5: no.size = b - a


func _encaixa() -> void:
	var k := minf(1.0, minf(size.x / 1600.0, size.y / 900.0))
	if k <= 0.0: return
	pagina.set_anchors_preset(PRESET_TOP_LEFT)
	pagina.scale = Vector2(k, k)
	pagina.size = size / k


## Só a descida da tecla conta: quem abre a sala com uma tecla ainda vai soltá-la. A sala pode sair da árvore no caminho.
func _unhandled_key_input(e: InputEvent) -> void:
	var v := get_viewport()
	if tecla.is_valid() and e.is_pressed() and not e.is_echo() and tecla.call(e): v.set_input_as_handled()
