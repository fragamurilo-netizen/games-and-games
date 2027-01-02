class_name OptionList
extends VBoxContainer
## Uma página de ajustes: linhas (OptionRow) separadas por assunto. Só uma fica escolhida por vez, e a frase
## dela vai para quem mostra a página (`hinted`), num lugar que não se mexe.

signal hinted(words: String)
## Um assunto acabou de abrir ou fechar: quem mostra a página traz as linhas dele para a vista.
signal unfolded(row: OptionRow)

var current: OptionRow
## O que a página mostra parado no pé, acima da frase da linha (o peso dos ajustes). Quem hospeda a página encaixa.
var foot: Control
var _fold: OptionRow


func _init() -> void:
	add_theme_constant_override(&"separation", 0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(foot) and foot.get_parent() == null:
		foot.free()


func add(row: OptionRow) -> OptionRow:
	row.selected.connect(_choose)
	add_child(row)
	if row.kind == OptionRow.Kind.FOLD:
		_fold = row
		row.unfolded.connect(unfolded.emit)
	elif _fold != null:
		_fold.kids.append(row)
		row.visible = _fold.opened
	return row


## As linhas seguintes moram num assunto que abre e fecha no lugar.
func fold(words: String, open: bool, now := "") -> OptionRow:
	return add(OptionRow.fold(words, open, now))


## As linhas seguintes voltam a ficar sempre à vista.
func unfold_end() -> void:
	_fold = null


## Uma linha fora da ordem de criação: `at` conta os filhos da página.
func insert(row: OptionRow, at: int) -> OptionRow:
	var inside := _fold
	_fold = null
	add(row)
	_fold = inside
	move_child(row, at)
	return row


## O assunto das linhas seguintes.
func head(words: String) -> void:
	_fold = null
	if get_child_count() > 0:
		add_child(UIKit.gap(18))
	var l := UIKit.label(words, "Section")
	l.custom_minimum_size.y = 34
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(l)


func rows() -> Array[OptionRow]:
	var out: Array[OptionRow] = []
	for n in get_children():
		if n is OptionRow:
			out.append(n)
	return out


func first() -> OptionRow:
	var all := rows()
	return all[0] if not all.is_empty() else null


func _choose(row: OptionRow) -> void:
	if is_instance_valid(current) and current != row:
		current.chosen = false
	current = row
	hinted.emit(row.hint)
