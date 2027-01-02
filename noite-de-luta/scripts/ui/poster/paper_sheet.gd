class_name PaperSheet
extends PanelContainer
## Uma folha do mesmo papel dos cartazes, com um bloco impresso dentro: o card da noite, a chave do torneio, a tabela, o
## placar. Quem escreve nela usa a tinta preta do cartaz (`FightPoster.INK`) e a segunda tinta da liga.

## O rasgo do papel: esquerda, alto, direita, pé. Colada embaixo do cartaz, a folha não tem rasgo no alto.
var torn := Vector4(0, 7, 0, 9)
var _paper: Control
var _rows: VBoxContainer


## `content` entra com `side` px de margem dos lados.
static func of(content: Control, side := 18, paper := FightPoster.PAPER) -> PaperSheet:
	var p := PaperSheet.new()
	p._lay(side, paper)
	p._rows.add_child(content)
	return p


## Uma lista impressa: o título em letra de cartaz, na segunda tinta, e as linhas embaixo.
static func list(title: String, rows: Array, second := UIColors.L_RED) -> PaperSheet:
	var v := UIKit.vbox(0)
	if title != "":
		v.add_child(PosterLabel.make(title.to_upper(), 34, second, 104.0))
		v.add_child(UIKit.gap(6))
	for row: Control in rows:
		v.add_child(row)
	return of(v)


func _lay(side := 0, paper := FightPoster.PAPER) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	_paper = Control.new()
	_paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = FightPoster.SHEET
	m.set_shader_parameter(&"paper", paper)
	m.set_shader_parameter(&"torn", torn)
	_paper.material = m
	_paper.draw.connect(func():
		m.set_shader_parameter(&"extent", _paper.size)
		_paper.draw_rect(Rect2(Vector2.ZERO, _paper.size), Color.WHITE))
	_paper.resized.connect(_paper.queue_redraw)
	add_child(_paper)
	_rows = UIKit.vbox(0)
	add_child(UIKit.margin(_rows, side, 14 if torn.y > 0.0 else 2, side, 20))
