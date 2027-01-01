class_name OptionList
extends VBoxContainer
## Uma página de ajustes: linhas (OptionRow) separadas por assunto. Só uma fica escolhida por vez, e a frase
## dela vai para quem mostra a página (`hinted`), num lugar que não se mexe.

signal hinted(words: String)

var current: OptionRow


func _init() -> void:
	add_theme_constant_override(&"separation", 0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


func add(row: OptionRow) -> OptionRow:
	row.selected.connect(_choose)
	add_child(row)
	return row


## Uma linha fora da ordem de criação: `at` conta os filhos da página.
func insert(row: OptionRow, at: int) -> OptionRow:
	add(row)
	move_child(row, at)
	return row


## O assunto das linhas seguintes.
func head(words: String) -> void:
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
