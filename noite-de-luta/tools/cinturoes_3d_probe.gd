extends SceneTree
## Cinturões 3D sem placa de vídeo: cada casa tem o seu desenho nas duas edições, os arquivos estão inteiros e dentro
## do que o celular aguenta, o couro guarda o comprimento em todos os jeitos de segurar e a ficha editada manda.
## godot --headless --path . --script res://tools/cinturoes_3d_probe.gd [-- --pc]

const PHONE := {"tri": 13000, "atlas": 1536, "mb": 20.0}
## Desenhos que lembram cinturões de verdade: nunca na edição da loja.
const PERSONAL := ["legado", "pesado", "real"]
var checks := 0
var failures := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FALHOU ", what)


func _initialize() -> void:
	_houses()
	_files()
	_lines()
	_sheet()
	_studio()
	print("CINTURÕES 3D · %d verificações · %d falhas" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _look(org: String) -> Dictionary:
	return OrgLook.of(Promotions.ident_of_name(null, org + " 1"))


## A casa pelo código, com o nome que ela tem no mundo ativo.
func _house(code: String) -> Dictionary:
	var orgs: Dictionary = RealOrgs.doc().orgs
	for nm: String in orgs:
		if orgs[nm].id == code:
			return _look(MirrorBrands.name_of(nm) if MirrorWorld.active() else nm)
	return {}


func _style(st: Dictionary, who: String) -> void:
	check(BeltForge.has(String(st.id)), "%s: desenho %s existe" % [who, st.id])
	for k: String in ["a", "b"]:
		var m: Vector4 = st[k]
		check(m.is_finite() and m.x + m.y + m.z > .2 and m.w > .1 and m.w < .4, "%s: metal %s" % [who, k])
	check((st.strap as Color).a == 1.0, who + ": couro")


## A edição da loja só tem o mundo fictício.
func _worlds() -> Array:
	return [true] if Edition.store else [false, true]


func _houses() -> void:
	for mirror: bool in _worlds():
		RealWorld.activate(true, mirror)
		var used := {}
		for nm: String in RealOrgs.doc().orgs:
			var shown := MirrorBrands.name_of(nm) if mirror else nm
			var look := _look(shown)
			var st := BeltDesigns.of(look)
			_style(st, shown)
			check(not (mirror and st.id in PERSONAL), "%s: desenho %s fora da loja" % [shown, st.id])
			check(OrgLook.mark(look, 128, true) != null or not String(look.get("word", "")).is_empty(), shown + ": marca para gravar")
			used[st.id] = int(used.get(st.id, 0)) + 1
		check(used.size() >= 12, "desenhos diferentes em uso: %d" % used.size())
		check(int(used.values().max()) <= 6, "nenhum desenho serve a casas demais")
		var top := _house("ufc")
		var tough := BeltDesigns.of(top, "duro")
		_style(tough, "o mais duro")
		check(tough.word == ("BRV" if mirror else "BMF"), "sigla do mais duro: " + String(tough.word))
		check(not (mirror and tough.id in PERSONAL), "o mais duro fora da loja")
		var seen := {}
		for k in 4:
			var st := BeltDesigns.of(BeltDesigns.boxing(k), "boxe%d" % k)
			_style(st, "boxe %d" % k)
			seen[st.id] = true
		check(seen.size() == 4, "cada entidade do boxe tem um desenho")
	# Casa sem linha escrita (a organização do jogador): sempre sai um cinturão.
	for shape: String in ["redonda", "octogono", "escudo", "losango", "hexagono", "estrela", "inventada"]:
		_style(BeltDesigns.of({"name": "Casa " + shape, "belt": {"plate": shape, "metal": Color.SILVER, "gem": Color.BLUE}}), "casa " + shape)


func _files() -> void:
	var total := 0
	var worst := [0, 0.0, 0]
	for m: Dictionary in BeltDesigns.models() + [{"id": "comum"}]:
		var id: String = m.id
		var size := FileAccess.get_file_as_bytes(BeltForge.DIR + id + ".bin").size()
		total += size
		if id == "comum":
			for t: String in ["estudio", "arena", "couro", "riscos"]:
				check(BeltForge.common(t) != null, "comum: " + t)
			continue
		var t0 := Time.get_ticks_msec()
		var raw := BeltForge.read(id)
		var ms := Time.get_ticks_msec() - t0
		check(not raw.is_empty(), id + ": abre")
		if raw.is_empty():
			continue
		var v: PackedVector3Array = raw.arrays[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = raw.arrays[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = raw.arrays[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = raw.arrays[Mesh.ARRAY_INDEX]
		var ok := v.size() == n.size() and v.size() == uv.size() and idx.size() % 3 == 0 and idx.size() > 9000
		for i in idx:
			ok = ok and i >= 0 and i < v.size()
		for i in v.size():
			ok = ok and v[i].is_finite() and absf(n[i].length() - 1.0) < .05 and uv[i].is_finite()
		check(ok, id + ": malha inteira")
		check((raw.layers as Array).size() == 6, id + ": seis camadas de relevo")
		var side: int = (raw.layers[0] as Image).get_width()
		var mem := float(side * (raw.layers[0] as Image).get_height() * 6) * 4.0 / 3.0 / 1e6
		for k: String in ["placa"]:
			check((raw.meta.campos as Dictionary).has(k), id + ": campo " + k)
		if not PcAssets.on():
			check(idx.size() / 3 <= PHONE.tri, "%s: %d triângulos" % [id, idx.size() / 3])
			check(side <= PHONE.atlas and mem <= PHONE.mb, "%s: atlas de %d (%.1f MB)" % [id, side, mem])
		worst = [maxi(worst[0], idx.size() / 3), maxf(worst[1], mem), maxi(worst[2], ms)]
		BeltForge.keep(raw)
	print("arquivos %.1f MB · o maior: %d triângulos, %.1f MB de textura, %d ms para abrir%s" % [total / 1e6, worst[0], worst[1], worst[2], " (conjunto do PC)" if PcAssets.on() else ""])
	BeltForge.rest()
	check(not BeltForge.ready("jaula"), "rest solta os desenhos")


func _lines() -> void:
	for m: Dictionary in BeltDesigns.models():
		var b := Belt3D.make(m.id, true)
		check(b != null, m.id + ": cinturão")
		if b == null:
			continue
		var all := {"foto": b.showcase(), "em pé": b.standing(), "cintura": b.standing(.001, 840.0), "ombro": b.hanging(), "ombro direito": b.hanging(true)}
		for who: String in all:
			var l: Belt3D.Line = all[who]
			var long := 0.0
			var ok := true
			for i in Belt3D.N:
				ok = ok and l.path[i].is_finite() and absf(l.front[i].length() - 1.0) < .02 and absf(l.up[i].length() - 1.0) < .02 and absf(l.front[i].dot(l.up[i])) < .1
				if i > 0:
					long += l.path[i].distance_to(l.path[i - 1])
			check(ok, "%s: linha de %s" % [m.id, who])
			check(absf(long / (b.half * .002) - 1.0) < .03, "%s: comprimento do couro em %s (%.3f m de %.3f)" % [m.id, who, long, b.half * .002])
		b.free()


func _sheet() -> void:
	RealWorld.activate(true, true)
	var look := _house("pfl").duplicate(true)
	var before := BeltDesigns.of(look)
	var sheet: Dictionary = (look.real as Dictionary).duplicate(true)
	sheet.merge({"cinturao_modelo": "asas", "cinturao": ["#402010", "#C9CCD2", "#1E7BFF", "redonda"], "cinturao_metal2": "#B87333"}, true)
	RealOrgs.look(look, sheet)
	var after := BeltDesigns.of(look)
	check(after.id == "asas" and before.id != "asas", "cinturao_modelo troca o desenho")
	check((after.strap as Color).is_equal_approx(Color("#402010")) and (after.stone as Color).is_equal_approx(Color("#1E7BFF")), "couro e pedra da ficha")
	check(after.a == BeltDesigns.metal(Color("#C9CCD2")) and after.b == BeltDesigns.metal(Color("#B87333")), "metais da ficha")
	sheet.cinturao_modelo = "nao-existe"
	RealOrgs.look(look, sheet)
	_style(BeltDesigns.of(look), "modelo desconhecido")
	for m: Dictionary in BeltDesigns.models():
		check(BeltForge.has(m.id) and not String(m.name).is_empty(), "modelo " + String(m.id))


func _studio() -> void:
	var look := _house("ufc")
	check(not BeltStudio.available() and BeltStudio.photo(look) == null and not BeltStudio.busy() and not BeltStudio.coming(look), "sem placa de vídeo ninguém espera foto")
	check(BeltStudio.key_of(look, {}) != BeltStudio.key_of(look, {"vacant": true}), "vago é outra foto")
