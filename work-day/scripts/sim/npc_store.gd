class_name NpcStore
extends RefCounted
## O elenco de cada empresa e o que o jogador mudou nele pelo criador de NPCs. O elenco base
## (escrito à mão + gerado) sai sempre igual para a mesma empresa, então uma edição salva por id
## volta a valer na próxima partida. As mudanças ficam em user://work_day_npcs.json:
## {empresa: {"editados": {id: ficha}, "novos": [ficha], "removidos": [id]}}.

const PATH := "user://work_day_npcs.json"


static func load_all() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return {}
	var d: Variant = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}


static func save_all(d: Dictionary) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d, "\t"))


static func changes(cid: String) -> Dictionary:
	var all := load_all()
	var c: Dictionary = all.get(cid, {})
	for k: String in ["editados", "removidos"]:
		if not c.has(k):
			c[k] = {} if k == "editados" else []
	if not c.has("novos"):
		c["novos"] = []
	return c


static func put_changes(cid: String, c: Dictionary) -> void:
	var all := load_all()
	all[cid] = c
	save_all(all)


static func save_npc(cid: String, data: Dictionary) -> void:
	## Guarda uma ficha: se é gente da base, vira edição; se é nova, entra ou se atualiza em "novos".
	var c := changes(cid)
	data = data.duplicate(true)
	data["editado"] = true
	if bool(data.get("novo", false)):
		var lst: Array = c["novos"]
		for i in lst.size():
			if str(lst[i].get("id", "")) == str(data["id"]):
				lst[i] = data
				put_changes(cid, c)
				return
		lst.append(data)
	else:
		c["editados"][str(data["id"])] = data
	put_changes(cid, c)


static func remove_npc(cid: String, id: String) -> void:
	var c := changes(cid)
	var lst: Array = c["novos"]
	for i in range(lst.size() - 1, -1, -1):
		if str(lst[i].get("id", "")) == id:
			lst.remove_at(i)
			put_changes(cid, c)
			return
	if not id in c["removidos"]:
		c["removidos"].append(id)
	put_changes(cid, c)


static func restore_npc(cid: String, id: String) -> void:
	## Volta à ficha original: tira a edição e a remoção.
	var c := changes(cid)
	c["editados"].erase(id)
	c["removidos"].erase(id)
	put_changes(cid, c)


static func reset_company(cid: String) -> void:
	var all := load_all()
	all.erase(cid)
	save_all(all)


static func free_desks(layout: OfficeLayout, used: Array) -> Array:
	## Mesas livres, as de funcionário primeiro (sala do chefe, sócio e recepção por último).
	var desks: Array = layout.desk_ids()
	var free: Array = []
	for d: String in desks:
		if not d in used and d != "mesa_chefe" and not d.begins_with("mesa_socio") and d != "recepcao":
			free.append(d)
	for d: String in desks:
		if not d in used and not d in free and d != "mesa_chefe":
			free.append(d)
	return free


static func base_cast(company: Dictionary, layout: OfficeLayout) -> Array:
	## Elenco original da empresa (já com DB.use_company feito): escrito à mão + gerado, sempre igual.
	var cid := str(company.get("id", ""))
	var out: Array = []
	var used: Array = []
	var gen := StaffGen.new()
	for d0: Dictionary in DB.staff:
		var d := d0.duplicate(true)
		gen.rng.seed = hash(cid + ":" + str(d.get("id", "")))
		gen.fill_life(d, StaffGen.estilo_of(company, str(d.get("cargo", ""))), cid)
		out.append(d)
		used.append(str(d.get("mesa", "")))
	gen.rng.seed = hash("elenco:" + cid)
	var free := free_desks(layout, used)
	var want := int(company.get("total_funcionarios", out.size())) - out.size()
	for d: Dictionary in gen.generate(company, maxi(0, mini(want, free.size())), free, out):
		out.append(d)
	return out


static func cast(company: Dictionary, layout: OfficeLayout) -> Array:
	## Elenco que entra no jogo: o base com as edições, sem os removidos, mais os novos que
	## ainda cabem numa mesa livre.
	var cid := str(company.get("id", ""))
	var c := changes(cid)
	var out: Array = []
	var used: Array = []
	for d: Dictionary in base_cast(company, layout):
		var id := str(d.get("id", ""))
		if id in c["removidos"]:
			continue
		var ed: Dictionary = c["editados"].get(id, {})
		if not ed.is_empty():
			var keep_desk := str(d.get("mesa", ""))
			d = ed.duplicate(true)
			if str(d.get("mesa", "")) == "":
				d["mesa"] = keep_desk
		out.append(d)
		used.append(str(d.get("mesa", "")))
	for n: Dictionary in c["novos"]:
		var d := n.duplicate(true)
		var m := str(d.get("mesa", ""))
		if m == "" or m in used or not m in layout.desk_ids():
			var free := free_desks(layout, used)
			if free.is_empty():
				continue
			d["mesa"] = free[0]
		used.append(str(d["mesa"]))
		out.append(d)
	return out
