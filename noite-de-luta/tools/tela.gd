extends RefCounted
## O que se lê e se toca numa tela, para os testes. Boa parte da interface é desenhada (linhas do programa, cartazes,
## folhas): o texto dela está no nome acessível e nos campos da peça, não em rótulos.


## Tudo que está escrito nos nós visíveis, na ordem da árvore.
static func texts(node: Node, into := PackedStringArray()) -> PackedStringArray:
	var c := node as Control
	if c != null:
		if not c.is_visible_in_tree():
			return into
		for field: StringName in [&"text", &"title", &"value", &"note", &"under", &"side", &"low", &"foot", &"headline", &"date", &"place"]:
			if field in c:
				var v: Variant = c.get(field)
				if v is String and v != "":
					into.append(v)
				elif v is Array:
					for one: Variant in v:
						if one is String and one != "":
							into.append(one)
		for words: String in [c.accessibility_name, c.accessibility_description]:
			if words != "":
				into.append(words)
	for child in node.get_children():
		texts(child, into)
	return into


static func has(node: Node, piece: String) -> bool:
	for line in texts(node):
		if line.to_lower().contains(piece.to_lower()):
			return true
	return false


## O primeiro botão visível e solto cujo texto (ou nome acessível) começa com `label`.
static func button(node: Node, label: String) -> BaseButton:
	var want := label.to_lower()
	for b: BaseButton in node.find_children("*", "BaseButton", true, false):
		if not b.is_visible_in_tree() or b.disabled:
			continue
		if b.accessibility_name.to_lower().begins_with(want) or (b is Button and (b as Button).text.to_lower().begins_with(want)):
			return b
	return null


## Aperta o botão, se ele existe. Devolve se apertou.
static func tap(node: Node, label: String) -> bool:
	var b := button(node, label)
	if b == null:
		return false
	b.pressed.emit()
	return true
