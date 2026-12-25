extends RefCounted
## Carrega a planta da casa (data/reality/casa.json) com as receitas de móveis próprias.

const HOUSE := "res://data/reality/casa.json"
const FURN := "res://data/reality/moveis.json"


static func load_layout() -> OfficeLayout:
	if FileAccess.file_exists(FURN):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(FURN))
		if d is Dictionary:
			d.erase("_doc")
			DB.furniture.merge(d, true)
	return OfficeLayout.load_file(HOUSE)
