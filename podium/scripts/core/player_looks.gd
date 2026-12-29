class_name PlayerLooks
extends RefCounted
## Um titular opcional por categoria. Só o atleta controlado pelo jogador recebe
## o visual. O elenco, a força, o país e a semente da competição vêm da prova.
const SLOTS := ["f1", "m1", "f2", "m2", "f3", "m3", "f4", "m4", "f5", "m5"]
const FIELDS := ["nome", "sobrenome", "traco", "spec", "visual", "mao", "pe", "festa"]


static func read(slot: String) -> Dictionary:
	return Save.d["atletas"].get(slot, {})


static func active(sex: String) -> String:
	return str(Save.d["atletas"].get(sex, ""))


static func store(slot: String, p: Dictionary) -> void:
	var card := {}
	for field: String in FIELDS:
		if p.has(field):
			card[field] = p[field]
	Save.d["atletas"][slot] = card.duplicate(true)
	select(slot)


static func select(slot: String, enabled := true) -> void:
	var sex := slot.left(1)
	Save.d["atletas"][sex] = slot if enabled else ""
	Save.write()


static func apply_to(p: Dictionary) -> void:
	var saved := read(active(p["sexo"]))
	if not saved.is_empty():
		p.merge(saved.duplicate(true), true)
		# Só os campos editados explicitamente para a prova têm precedência.
		if p.has("prova_id") and p.has("semente") and p.has("pais"):
			Roster.Changes.apply(p)
