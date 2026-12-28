extends Node
## godot --headless --path . -- --tool=atleta24_test
const Pad = preload("res://scripts/venue/mat_contact.gd")
var failures := 0
var checks := 0


func verify(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		push_error(message)
		failures += 1


func _ready() -> void:
	Save.dry = true
	AthleteBody.warm_up()
	var original := Gfx.level
	_maps()
	_people()
	_geometry()
	_footprint()
	Gfx.level = Gfx.ALTA
	var ev := Roster.event("solo")
	var a := Cast.make(Roster.person(ev, "BRA", 71), ev.kit)
	add_child(a)
	a.set_process(false)
	a.play("parado", {"blend": 0.0})
	for i in 24:
		a.advance(1.0 / 60.0)
	var skin: ShaderMaterial = a.body.skin
	verify(skin.get_shader_parameter("extremity_relief") == AthleteBody.extremity_map(), "Mapa de pele do atleta")
	for hz in [30,60,120]:
		_landing(a, hz)
	a.free()
	Gfx.level = original
	print("Atletas · %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(int(failures > 0))


func _maps() -> void:
	for level in [Gfx.BAIXA,Gfx.MEDIA,Gfx.ALTA]:
		Gfx.level = level
		var tex := AthleteBody.extremity_map()
		var side: int = [1024,2048,4096][level]
		verify(tex.get_width() == side and tex.get_height() == side, "Resolução %d" % side)
		verify(tex == AthleteBody.extremity_map(), "Reutilização do mapa %d" % side)
		var img := tex.get_image()
		if img != null:
			verify(img.get_format() == Image.FORMAT_R8 and img.has_mipmaps(), "Canal de relevo e níveis de detalhe")
			verify(img.get_mipmap_count() == 10 + level, "Cadeia de mipmaps completa")


func _people() -> void:
	var heights := {}
	var jaw := {}
	var arms := {}
	var hair := {}
	var beards := {}
	for id in ["100m","100m_f","solo"]:
		var ev := Roster.event(id)
		for i in range(128):
			var p := Roster.person(ev, "BRA", i)
			var sp: Dictionary = p.spec
			heights[roundi(sp.altura * 1000)] = true
			jaw[sp.retrato.eixo_maxilar] = true
			arms[sp.porte.pico_braco] = true
			hair[sp.cabelo] = true
			beards[sp.barba_tipo] = true
			verify(p == Roster.person(ev, "BRA", i), "Identidade determinística")
			verify(AthleteEditor.CUTS.has(sp.cabelo) and AthleteEditor.BEARDS.has(sp.barba_tipo), "Estilo disponível no editor")
	verify(heights.size() > 100 and arms.size() > 100 and jaw.size() > 100, "Variação anatômica")
	verify(hair.size() >= 12 and beards.size() >= 6, "Variedade de cabelo e barba")
	print("Em 384 fichas, %d alturas, %d cortes e %d combinações de barba" % [heights.size(),hair.size(),beards.size()])


func _geometry() -> void:
	var sp: Dictionary = Roster.person(Roster.event("100m"), "BRA", 18).spec
	sp.porte.contornos.braco = 0.10
	sp.porte.antebraco = 0.11
	for key in ["pico_braco","pico_antebraco"]:
		sp.porte.erase(key)
	for key in ["eixo_nariz","eixo_maxilar","desnivel_maca","lateral_face"]:
		sp.retrato.erase(key)
	var legacy := AthleteBody._shape(sp)
	sp.porte.pico_braco = 0.10
	sp.porte.pico_antebraco = 0.22
	var changed := AthleteBody._shape(sp)
	verify(changed[0] != legacy[0] and changed[1] == legacy[1], "Relevo dos braços com as mesmas articulações")
	sp.retrato.eixo_nariz = -0.71
	sp.retrato.desnivel_maca = 0.68
	var face := AthleteBody._shape(sp)
	verify(face[0] != changed[0] and face[1] == changed[1], "Assimetria da face com as mesmas articulações")


func _footprint() -> void:
	var pad := Pad.new()
	pad.extent = Vector2(4,4)
	pad.pads.resize(Pad.LIMIT)
	pad.press(1, 0, Vector3(0, Pad.CLEARANCE[0], 0), 1.0/60.0, 1.0, Vector2.RIGHT)
	var axial := pad.depth_at(Vector2(0,0.07))
	var lateral := pad.depth_at(Vector2(0.07,0))
	verify(axial > lateral and lateral > 0.0, "A depressão acompanha o eixo do apoio")
	verify(is_zero_approx(pad.depth_at(Vector2(0,0.3))), "Sem deformação fora da área carregada")


func _landing(a: Athlete, hz: int) -> void:
	var dt := 1.0/hz
	var pad := Pad.new()
	pad.extent = Vector2(4,4)
	pad._spring = true
	pad._delay = 10.0
	pad.pads.resize(Pad.LIMIT)
	var foot := Impacto.support(a, 0)
	var other := Impacto.support(a, 1)
	if other.y < foot.y:
		foot = other
	a.position.y -= foot.y
	var rest := a.position.y
	a.position.y += 4.0*dt
	pad.step([a], dt)
	a.position.y = rest
	var support := Impacto.support(a, 0)
	pad.step([a], dt)
	var mesh: MeshInstance3D = a.body.mesh
	var peak := -mesh.position.y
	verify(peak > 0.003 and peak <= 0.018, "Compressão do corpo a %d Hz" % hz)
	verify(a.body.get("mat_load",Vector4.ZERO).length() > 0.0, "Pressão no material de pele")
	verify(Impacto.support(a, 0).is_equal_approx(support), "Sem realimentação dos ossos")
	for frame in roundi(0.3 * hz):
		pad.step([a],dt)
	verify(-mesh.position.y < peak and mesh.position.y < 0.0, "Recuperação sob carga")
	a.position.y += 1.0
	pad.step([a],dt)
	verify(is_zero_approx(mesh.position.y) and a.body.get("mat_load",Vector4.ZERO) == Vector4.ZERO, "Sem pressão fora do tatame")
	a.position.y = rest
	pad.step([a], dt)
	a.hide()
	pad.step([a], dt)
	verify(is_zero_approx(mesh.position.y), "Atleta oculto sem deslocamento residual")
	a.show()
	print("Aterrissagem a %d Hz · corpo acompanha %.2f mm" % [hz,peak*1000.0])
