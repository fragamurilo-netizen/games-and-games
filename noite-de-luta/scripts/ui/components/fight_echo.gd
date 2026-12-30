extends HBoxContainer
## A faixa em cima dos gritos (4.23): diz se o atleta obedeceu, ignorou ou se irritou e, segundos
## depois, o que mudou na luta. Sem ordem nenhuma ela mostra onde a luta está, porque os quatro
## gritos mudam com a posição. A altura é fixa: o octógono não pula quando o texto troca.

const H := 34
## Tempo de tela de cada recado, em segundos de verdade.
const STAY := 7.0

## Na tela cheia a faixa só existe enquanto tem recado.
var solo := false
## De quem é este córner. Aparece quando não há recado, para ninguém torcer pelo lado errado.
var who := ""
var who_ink := Color.WHITE

var _tag: Label
var _text: Label
var _idle := ""
var _left := 0.0


func _init() -> void:
	add_theme_constant_override(&"separation", UITokens.S1 + 2)
	custom_minimum_size.y = H
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag = UIKit.label("", "Caps")
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tag.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_tag)
	_text = UIKit.label("", "Small")
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(UIKit.fit_font(_text, 15))


## Onde a luta está agora ("Em pé", "Por cima, na meia-guarda").
func rest(text: String) -> void:
	_idle = text
	if _left <= 0.0:
		_show(who.to_upper(), text, who_ink, UIColors.MUTED)


## `tone`: 1 bom, 0 neutro, -1 ruim.
func say(tag: String, text: String, tone: int, stay := STAY) -> void:
	_left = stay
	var ink: Color = [UIColors.RED, UIColors.TEXT, UIColors.GREEN][clampi(tone, -1, 1) + 1]
	_show(tag.to_upper(), text, ink, UIColors.TEXT)
	Anim.flash(_text, ink, UIColors.TEXT, 0.5)


func busy() -> bool:
	return _left > 0.0


func text() -> String:
	return (_tag.text + " " + _text.text).strip_edges()


func _show(tag: String, text: String, tag_ink: Color, ink: Color) -> void:
	_tag.text = tag
	_tag.visible = tag != ""
	_tag.add_theme_color_override(&"font_color", tag_ink)
	_text.text = text
	_text.add_theme_color_override(&"font_color", ink)
	# A letra se ajusta quando a largura muda; aqui quem mudou foi o texto.
	_text.resized.emit()
	if solo and get_parent() is Control:
		(get_parent() as Control).visible = _left > 0.0


func _process(delta: float) -> void:
	if _left <= 0.0:
		return
	_left -= delta
	if _left <= 0.0:
		rest(_idle)
