extends RefCounted
## O fundo do palco: painel de LED com a arte da noite, ou a lona de marcas do ginásio. É pintado uma vez, fora da tela, e vira
## textura da cena 3D.
const NightArt := preload("res://scripts/ui/night_art/night_art.gd")
const Type := preload("res://scripts/ui/night_art/night_type.gd")
const Editorial := preload("res://scripts/ui/event_type_kit.gd")


## `n`: tamanho do evento; `ratio`: largura sobre altura. Devolve {"tex", "logo", "left", "right", "accent"}.
static func make(host: Node, w: GameWorld, ev: FightEvent, b: Bout, n: int, ratio: float) -> Dictionary:
	var plan := NightArt.of(w, ev, b)
	var ident := Promotions.identity(w, ev)
	var logo := OrgMarks.logo(ident, true)
	if logo == null:
		logo = OrgLook.mark(OrgLook.of(ident), 256)
	var wide := 1792.0 if n > 0 else 1024.0
	if OS.has_feature("mobile") or AppSettings.fight_quality <= 1:
		wide *= 0.72
	var px := Vector2(wide, roundf(wide / ratio))
	var vp := SubViewport.new()
	vp.size = Vector2i(px)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.disable_3d = true
	host.add_child(vp)
	var hold := Control.new()
	hold.size = px
	vp.add_child(hold)
	var face := Editorial.font("headline", ident)
	var title := RealOrgs.title_of(w, ev, false)
	var names := [w.fighter(b.a).short_name(), w.fighter(b.b).short_name()]
	if n == 0:
		_banner(hold, px, plan, logo, face, title)
	else:
		_led(hold, px, w, ev, b, logo, face, title, names)
	return {"tex": vp.get_texture(), "logo": logo, "left": plan.left, "right": plan.right, "accent": plan.accent, "title": title, "ident": ident}


static func _led(hold: Control, px: Vector2, w: GameWorld, ev: FightEvent, b: Bout, logo: Texture2D, face: Font, title: String, names: Array) -> void:
	var plan := NightArt.mount(hold, w, ev, b)
	# A silhueta da cidade e o número apagariam o painel atrás de quem está no palco.
	plan.skyline = false
	plan.number = ""
	plan.belt = false
	if logo != null:
		for row in 5:
			for i in 9:
				if row in [1, 2, 3] and i in [2, 3, 4, 5, 6]:
					continue
				_mark(hold, logo, Rect2(px.x * (0.016 + 0.1095 * i), px.y * (0.035 + 0.196 * row), px.x * 0.082, px.y * 0.11), 0.80)
	hold.add_child(Type.make(title, face, Rect2(px.x * 0.235, px.y * 0.225, px.x * 0.53, px.y * 0.15), plan.accent))
	for i in 2:
		hold.add_child(Type.make(names[i], face, Rect2(px.x * (0.235 if i == 0 else 0.53), px.y * 0.42, px.x * 0.235, px.y * 0.20), Color(1, 1, 1, 0.97)))
	hold.add_child(Type.make("X", face, Rect2(px.x * 0.476, px.y * 0.455, px.x * 0.048, px.y * 0.13), plan.accent))


## Lona impressa: fundo liso, a marca em xadrez e o nome da noite na faixa do meio.
static func _banner(hold: Control, px: Vector2, plan: Dictionary, logo: Texture2D, face: Font, title: String) -> void:
	var back := ColorRect.new()
	back.color = (plan.left as Color).darkened(0.72)
	back.size = px
	hold.add_child(back)
	if logo != null:
		for row in 5:
			for i in 5:
				if row == 2:
					continue
				_mark(hold, logo, Rect2(px.x * (0.05 + 0.20 * i - (0.10 if row % 2 == 1 else 0.0)), px.y * (0.04 + 0.195 * row), px.x * 0.13, px.y * 0.15), 0.9)
	var band := ColorRect.new()
	band.color = plan.left
	band.position = Vector2(0, px.y * 0.415)
	band.size = Vector2(px.x, px.y * 0.185)
	hold.add_child(band)
	hold.add_child(Type.make(title, face, Rect2(px.x * 0.06, px.y * 0.435, px.x * 0.88, px.y * 0.145), Color.WHITE))


static func _mark(hold: Control, logo: Texture2D, box: Rect2, a: float) -> void:
	var mark := TextureRect.new()
	mark.texture = logo
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.position = box.position
	mark.size = box.size
	mark.modulate.a = a
	hold.add_child(mark)
