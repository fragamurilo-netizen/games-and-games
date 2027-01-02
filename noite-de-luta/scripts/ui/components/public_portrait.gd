extends RefCounted
## A mesma ficha visual no elenco publicado e nos perfis das ligas.


static func make(r: Dictionary, px: int, zoom: float, year: int) -> Control:
	var e: Dictionary = r.entry
	if e.is_empty():
		return Portrait.for_slug(String(r.key), px, zoom, px >= 200)
	var f := model(r)
	var spec := Portraits.spec_of(null,f)
	spec.age = clampi(year - f.birth_year, 18, 60)
	var p := Portrait.new().setup(spec, px)
	p.cutout = true
	p.bust = px >= 200
	p.zoom = zoom
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if r.rank == 0:
		p.belt = true
		p.set_belt_look(OrgLook.of(Promotions.ident_of_name(null, "UFC 1")))
		p.set_belt_logo(OrgMarks.ufc(true))
	return p



static func model(r: Dictionary) -> Fighter:
	var e: Dictionary = r.entry
	var f := Fighter.new()
	f.first = e.nome
	f.last = e.sobrenome
	f.face_seed = hash(["perfil", r.key])
	f.nation = r.nation
	f.vida.real = 1
	f.division = r.div
	f.sex = "f" if String(r.div).begins_with("F") else "m"
	if f.is_female():
		f.look.fem = 1
	f.base = e.get("estilo", "mma")
	f.birth_year = int(e.get("nascimento", 1998))
	f.base2 = e.get("estilo2", "")
	f.birth_month = int(e.get("mes", 1))
	f.southpaw = bool(e.get("canhoto", false))
	var local := RandomNumberGenerator.new()
	local.seed = hash(["fundamentos", f.root_name()[0], f.root_name()[1], f.division])
	GenReal.body(f, local, f.division, int(e.get("altura", 0)))
	f.reach_cm = int(e.get("envergadura", f.reach_cm))
	RealWorld._profile(f,e,75.0)
	RosterLook.apply(e,f)
	return f
