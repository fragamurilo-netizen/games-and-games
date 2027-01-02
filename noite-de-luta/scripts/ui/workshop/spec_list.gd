class_name SpecList
extends OptionList
## As linhas de um grupo da ficha (DesignSpec). Cada mudança avisa `changed`; campo que pede mais espaço (cor,
## grade de opções, imagem, texto) avisa `opened` e quem mostra a lista abre a página dele. Lista de peças
## aparece inteira aqui: `entered` abre uma delas e `adding` pede uma nova.

signal changed(k: String, v: Variant)
signal opened(field: Dictionary)
signal entered(field: Dictionary, index: int)
signal adding(field: Dictionary)

## Acima disto, trocar de uma em uma com as setas cansa: a linha abre a grade.
const MANY := 9

var _rows := {}
var _fields: Array = []


static func make(fields: Array, group: String, data: Dictionary) -> SpecList:
	var list := SpecList.new()
	for f: Dictionary in fields:
		if f.grupo == group and not bool(f.get("fixo", false)):
			list._add(f, data.get(f.k, f.ini), data)
	list.sync(data)
	return list


## Esta escolha tem opções demais para as setas, ou desenhos para mostrar.
static func wide(f: Dictionary) -> bool:
	return f.tipo == "lista" and ((f.ops as Array).size() > MANY or f.has("mini") or f.has("retrato"))


func _add(f: Dictionary, v: Variant, data: Dictionary) -> void:
	var k := String(f.k)
	if f.tipo == "itens":
		_items(f, v, data)
		return
	var name_ := DesignSpec.word(String(f.nome))
	var note := I18n.t(String(f.dica)) if String(f.dica) != "" else ""
	var say := func(now: Variant) -> void: changed.emit(k, now)
	var row: OptionRow
	match String(f.tipo):
		"num":
			row = SlideRow.make(f, v, say)
		"lista" when not wide(f):
			row = OptionRow.pick(name_, (f.ops as Array).map(func(op: Array) -> Array: return [op[0], DesignSpec.word(String(op[1]))]), v, say, note)
		"chave":
			row = OptionRow.toggle(name_, v, say, note)
		"cor":
			row = TintRow.make(name_, v, opened.emit.bind(f), note)
		"gente":
			row = PersonRow.make(f, v, opened.emit.bind(f), note)
		_:
			row = OptionRow.go(name_, opened.emit.bind(f), note, DesignSpec.shown(f, v))
	_fields.append(f)
	_rows[k] = row
	add(row)


## As peças, da que está por cima para a que está por baixo.
func _items(f: Dictionary, list: Array, data: Dictionary) -> void:
	_has_items = true
	var fresh := OptionRow.go(I18n.t("Criar") + ": " + DesignSpec.word(String(f.nome)).to_lower(), adding.emit.bind(f), "", DesignSpec.shown(f, list) if not list.is_empty() else "")
	fresh.name = "Nova"
	add(fresh)
	for n in list.size():
		var i := list.size() - 1 - n
		var it: Dictionary = list[i]
		var row := LibraryRow.make({"id": str(i), "nome": (f.rotulo as Callable).call(it), "origem": "", "autor": ""}, I18n.t("Escondida") if bool(it.get("oculta", false)) else ((f.onde as Callable).call(it) if f.has("onde") else ""), entered.emit.bind(f, i))
		row.name = "Peca%d" % i
		if f.has("mini"):
			row.thumb = (f.mini as Callable).call(it, data)
		add(row)


var _has_items := false


func holds_items() -> bool:
	return _has_items


func row_of(k: String) -> OptionRow:
	return _rows.get(k)


## Mostra só as linhas que fazem sentido com o resto da ficha.
func sync(data: Dictionary) -> void:
	for f: Dictionary in _fields:
		if f.has("so") or f.has("mostra"):
			(_rows[f.k] as OptionRow).visible = DesignSpec.visible(f, data)


## Desfazer, sortear e comparar mexem na ficha por fora: as linhas acompanham sem perder o foco.
func show_data(data: Dictionary) -> void:
	for f: Dictionary in _fields:
		var row: OptionRow = _rows[f.k]
		var v: Variant = data.get(f.k, f.ini)
		if row.kind == OptionRow.Kind.GO and not row is TintRow and not row is PersonRow:
			row.values = [[0, DesignSpec.shown(f, v)]]
			row._tell()
		else:
			row.set_value(v)
	sync(data)
