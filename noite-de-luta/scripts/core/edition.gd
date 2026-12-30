class_name Edition
extends RefCounted
## Edição do jogo. A da loja sai de tools/edicao_loja.sh com um conteúdo só fictício: os nomes de
## origem, os logos e as fotos não existem no pacote, e este arquivo marca a troca.
const MARK := "res://data/edicao_loja.json"
static var store := FileAccess.file_exists(MARK)
## Montagem com --com-rostos: os atletas fictícios usam os rostos medidos do jogo. Por padrão não usam.
static var faces := store and _flag("rostos")


static func _flag(key: String) -> bool:
	var mark: Variant = JSON.parse_string(FileAccess.get_file_as_string(MARK))
	return mark is Dictionary and mark.get(key, false) == true
