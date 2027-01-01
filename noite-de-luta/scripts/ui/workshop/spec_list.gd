class_name SpecList
extends OptionList
## As linhas de um grupo da ficha (DesignSpec). Cada mudança avisa `changed`; campo que pede mais espaço (cor,
## várias opções, texto) avisa `opened` e quem mostra a lista abre a página dele.

signal changed(k: String, v: Variant)
signal opened(field: Dictionary)

var _rows := {}
var _fields: Array = []


static func make(fields: Array, group: String, data: Dictionary) -> SpecList:
	var list := SpecList.new()
	for f: Dictionary in fields:
		if f.grupo == group:
			list._add(f, data.get(f.k, f.ini))
	return list


func _add(f: Dictionary, v: Variant) -> void:
	var k := String(f.k)
	var name_ := I18n.t(String(f.nome))
	var note := I18n.t(String(f.dica)) if String(f.dica) != "" else ""
	var say := func(now: Variant) -> void: changed.emit(k, now)
	var row: OptionRow
	match String(f.tipo):
		"num":
			row = SlideRow.make(f, v, say)
		"lista":
			row = OptionRow.pick(name_, (f.ops as Array).map(func(op: Array) -> Array: return [op[0], I18n.t(String(op[1]))]), v, say, note)
		"chave":
			row = OptionRow.toggle(name_, v, say, note)
		"cor":
			row = TintRow.make(name_, v, opened.emit.bind(f), note)
		_:
			row = OptionRow.go(name_, opened.emit.bind(f), note, DesignSpec.shown(f, v))
	_fields.append(f)
	_rows[k] = row
	add(row)


func row_of(k: String) -> OptionRow:
	return _rows.get(k)


## Desfazer, sortear e comparar mexem na ficha por fora: as linhas acompanham sem perder o foco.
func show_data(data: Dictionary) -> void:
	for f: Dictionary in _fields:
		var row: OptionRow = _rows[f.k]
		var v: Variant = data.get(f.k, f.ini)
		if row.kind == OptionRow.Kind.GO and not row is TintRow:
			row.values = [[0, DesignSpec.shown(f, v)]]
			row._tell()
		else:
			row.set_value(v)
