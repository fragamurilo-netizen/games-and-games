extends RefCounted
## A mesma ficha visual no elenco publicado e nos perfis das ligas.


static func make(r: Dictionary, px: int, zoom: float, year: int) -> Control:
	var e: Dictionary = r.entry
	if e.is_empty():
		var initial := UIKit.label(String(r.title).left(1))
		initial.add_theme_font_size_override(&"font_size", int(px * 0.51))
		initial.add_theme_color_override(&"font_color", UIColors.D_MUTED)
		initial.custom_minimum_size = Vector2(px, px)
		initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return Portrait.for_slug(String(r.key), px, zoom, initial, px >= 200)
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
	local.seed = hash(["fundamentos", f.first, f.last, f.division])
	GenReal.body(f, local, f.division, int(e.get("altura", 0)))
	f.reach_cm = int(e.get("envergadura", f.reach_cm))
	RealWorld._profile(f,e,75.0)
	RosterLook.apply(e,f)
	return f
