extends Control

const Season := preload("res://scripts/reality/sim/season.gd")
const Stage := preload("res://scripts/reality/stage.gd")
const D := preload("res://scripts/reality/sim/defs.gd")
const Appearance := preload("res://scripts/reality/sim/presentation.gd")
const Screen := preload("res://scripts/reality/view/avatar_screen.gd")
const Avatar := preload("res://scripts/reality/view/avatar.gd")
const Wardrobe := preload("res://scripts/reality/view/avatar_wardrobe.gd")
const Garden := preload("res://scripts/reality/sim/garden.gd")
const Player := preload("res://scripts/reality/ui/player_ui.gd")
const Kit := preload("res://scripts/reality/ui/kit.gd")
var s: RefCounted
var checks := 0
var failures := 0
var house := {}
var g: Node = self
var audio: Node = self
var panels := {"open_id": ""}
var cer := {"visible": false}
var hold := false
var speed := 1


class Focus extends Node3D:
	func head_pos() -> Vector3:
		return position + Vector3.UP * 1.7


func check(ok: bool, what: String) -> void:
	checks += 1
	if ok: return
	failures += 1
	if failures < 20: print("FALHA ", what)


func notice(text: String, _color: Color) -> void:
	print(text)


func play(_action: String) -> void:
	pass


func _nearby(_actor: int, _point: Vector3) -> PackedVector3Array:
	return PackedVector3Array()


func setup() -> void:
	s = Season.new()
	s.create({"modo": "participante", "participantes": 12, "dias": 40, "adulto": true}, 75213, [], 0)
	house.layout = s.space.layout
	s._weather_day(0)
	s._wx.forca = 0.0
	s._wx.nuvem = 0.0
	for i in 2:
		var p: RefCounted = s.cast[i]
		p.orientacao = "b"
		p.idade = 33
		p.drunk = 0.0
		p.taken = false
		p.emo.fill(0.0)
		p.needs.fill(0.92)
		for k: int in [D.ATRA, D.CONF, D.INTI, D.RECI, D.ADMI, D.AFIN, D.LEAL]: p.rel[1 - i][k] = 0.81


func _ready() -> void:
	_appearance()
	_garden()
	await _button()
	await _model()
	await get_tree().process_frame
	await get_tree().process_frame
	print("%d verificações, %d falhas" % [checks, failures])
	get_tree().quit(1 if failures else 0)


func _appearance() -> void:
	setup()
	var p: RefCounted = s.cast[0]
	p.looks.cabelo = "longo"
	p.thermal.heat_gain = 1.1
	var initial: Dictionary = p.looks.duplicate(true)
	var rng: int = s.rng.state
	s.now = 865.0
	Appearance.review(s, p, true)
	var h: Dictionary = p.habits
	var hot: Dictionary = h.visual
	check(hot.motivo == "quente" and hot.cabelo in Appearance.catalog().presos, "cabelo preso e roupa leve")
	var dressed := Wardrobe.outfit(p.looks, 1, p.outfit)
	Appearance.apply_style(dressed, hot, p.outfit)
	check(dressed.blusa == hot.pecas[0] and dressed.cabelo == hot.cabelo and initial == p.looks, "cadastro preservado")
	h.penteado_fixo = true
	Appearance.review(s, p, true)
	check(h.visual.cabelo == "longo" and h.visual.ajuste.is_empty(), "trava manual")
	h.penteado_fixo = false
	p.thermal.heat_gain = 0.86
	s.now = 1425
	s._wx.nuvem = 1.0
	Appearance.review(s, p)
	check(h.visual.motivo == "fresco" and h.visual.cabelo == "longo", "frio traz manga longa")
	p.outfit = "treino"
	for hair: String in ["cacheado", "box_braids_longa", "careca", "raspado", "curto"]:
		p.looks.cabelo = hair
		Appearance.review(s, p)
		check(h.visual.cabelo == {"cacheado": "rabo_cacheado", "box_braids_longa": "box_braids_rabo"}.get(hair, hair), "respeitar " + hair)
	p.outfit = "casual"
	p.looks.armario = {"casual": [{"titulo": "Meu conjunto"}]}
	Appearance.review(s, p, true)
	check(h.visual.pecas.is_empty() and h.visual.motivo == "atelie", "reserva do ateliê")
	check(s.Routine.choose(p, s, 0) and h.visual.motivo == "manual", "escolha pessoal")
	check(rng == s.rng.state, "sem sorteios de comportamento")
	var copy := Season.new()
	copy.from_dict(s.to_dict())
	check(copy.cast[0].habits.visual == h.visual, "projeção persiste")
	var legacy: Dictionary = s.to_dict().duplicate(true)
	legacy.cast[0].habits.erase("visual")
	copy.from_dict(legacy)
	check(copy.cast[0].habits.has("visual"), "migração do figurino anterior")


func _garden() -> void:
	for kind: String in Garden.LABELS:
		setup()
		var a: RefCounted = s.cast[0]
		var b: RefCounted = s.cast[1]
		var spot := Garden.find(s, a, b, kind)
		check(not spot.is_empty(), "piso de " + kind)
		if spot.is_empty(): continue
		print(kind, " ", spot.pos, " ", spot.room)
		check(spot.a.distance_to(spot.b) > 1.0 and not house.layout.nav.is_point_solid(house.layout.to_cell(spot.a)), "piso livre")
		var d: Dictionary = D.db().inter_by.beijar
		var c: Dictionary = s.social.start(a, b, d, {}, {"ok": true, "jardim": kind})
		check(c.get("local") == kind and c.ok, "encontro em " + kind)
		if c.is_empty(): continue
		check(c.t0 > s.now and a.slot < 0 and b.slot < 0 and not a.trip.is_empty() and not b.trip.is_empty(), "os dois caminham")
		var stage := Stage.new()
		stage.setup(s)
		s.now = c.t0 + 0.6 * (c.t1 - c.t0)
		var avatars := {0: Focus.new(), 1: Focus.new()}
		for p: RefCounted in [a, b]:
			var st := stage.state(p, avatars)
			check(st.pair.get("kind", "") == "beijo" and st.pair.partner == avatars[1 - p.id], "contato recíproco")
		for actor: Node in avatars.values(): actor.free()
		check(s.social.withdraw(b) and a.conv < 0 and b.conv < 0 and a.st.beijos == 0 and b.st.beijos == 0, "interrupção sem crédito")
		check(s.social.start(a, b, d, {}, {"ok": true, "jardim": kind}).is_empty(), "limite respeitado")
	setup()
	var p: RefCounted = s.cast[0]
	var peer: RefCounted = s.cast[1]
	var refused: Dictionary = s.social.start(p, peer, D.db().inter_by.beijar, {}, {"ok": false, "jardim": "rede"})
	check(not refused.has("local") and not refused.ok, "recusa não inicia encontro")
	setup()
	p = s.cast[0]
	peer = s.cast[1]
	p.drunk = 0.6
	check(s.social.start(p, peer, D.db().inter_by.beijar, {}, {"ok": true, "jardim": "deque"}).is_empty(), "limite de sobriedade")


func _button() -> void:
	setup()
	var ui := Player.new()
	theme = Kit.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(ui)
	ui.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	ui.setup(self)
	ui.target = 1
	ui._choose("beijar")
	await get_tree().process_frame
	for kind: String in Garden.LABELS:
		var found := false
		for button: Button in ui._menu.find_children("*", "Button", true, false):
			if button.text == Garden.LABELS[kind] and not button.disabled: found = true
		check(found, "menu do jardim " + kind)
	for button: Button in ui._menu.find_children("*", "Button", true, false):
		if button.text != Garden.LABELS.rede: continue
		button.pressed.emit()
		var c: Dictionary = s.convs.get(s.cast[0].conv, {})
		check(not c.is_empty() and c.get("local", "") == "rede" and c.ok, "destino escolhido no botão")
		break
	ui.close()
	ui.queue_free()


func _model() -> void:
	setup()
	var layout: OfficeLayout = house.layout
	var p: RefCounted = s.cast[0]
	var floor_pos := Vector3.INF
	for slot: Dictionary in s.space.by_tag.conversar:
		if Screen.fits(layout, slot.pos, []): floor_pos = slot.pos
	check(floor_pos.is_finite(), "espaço para biombo")
	if not floor_pos.is_finite(): return
	check(not Screen.fits(layout, floor_pos, [floor_pos + Vector3.LEFT]), "sem invadir vizinho")
	check(not Screen.fits(layout, s.space.by_tag.dormir[0].pos, []), "sem invadir cama")
	check(Screen.fabric().get_aabb().size.y > 2.2, "altura do biombo")
	var stage := Stage.new()
	stage.setup(s)
	p.loc = floor_pos
	var actor := Avatar.new()
	add_child(actor)
	actor.selected = true
	actor.wardrobe_start(p.habits.visual, p.look_rev)
	actor.setup(p.looks, hash(p.nome), p.outfit)
	for i in 800:
		actor.tick(stage.state(p, {}), 0.03, 0.03)
		if actor.ready_body(): break
		await get_tree().process_frame
	check(actor.ready_body(), "ator pronto")
	if not actor.ready_body(): return
	var gait: Vector3 = stage.state(p, {}).gait
	p.fatigue = 1.0
	p.needs[3] = 0.12
	var tired: Vector3 = stage.state(p, {}).gait
	check(tired.x < gait.x and tired.y > gait.y and tired.z < gait.z, "marcha cansada")
	s.do_activity(p, "banho")
	var st := stage.state(p, {})
	check(st.get("changing", false) and not st.shower and st.pos == floor_pos and s.pos_at(p) == floor_pos, "preparo antes do trajeto")
	var closed := false
	for i in 800:
		actor.sync_wardrobe(p, st, 0.03, self)
		actor.tick(st, 0.03, 0.03)
		if actor._curtain >= 1.0:
			closed = true
			check(actor._screen.scale.y == 1.0 and actor._screen.visible, "cobertura sempre acima da cabeça")
		if actor.outfit_id == "banho" and actor._curtain == 0.0: break
		await get_tree().process_frame
	check(closed and actor._curtain == 0.0 and actor.outfit_id == "banho", "biombo cobre a entrada do traje")
	s.now += 1.45
	check(stage.state(p, {}).moving and not stage.state(p, {}).shower, "só caminha depois de trocar")
	for i in 101:
		s.now = lerpf(p.act.ini, p.act.ate, i * 0.01)
		st = stage.state(p, {})
		st.warp = i == 0
		actor.tick(st, 0.04, 0.04)
		check(st.shower and absf(st.wash - i * 0.01) < 0.001 and actor.anim._cur_root.is_finite(), "etapa do banho")
		if i == 50: check(actor.anim.foam > 0.8, "espuma durante banho")
	check(actor.anim.foam < 0.01 and actor._foam < 0.01, "enxágue final")
	s.now = lerpf(p.act.ini, p.act.ate, 0.56)
	check(not stage.state(p, {}).has("gravura"), "gravura desligada por padrão")
	s.cfg.gravura = true
	var copy := Season.new()
	copy.from_dict(s.to_dict())
	check(copy.cfg.gravura, "gravura persistente")
	var saved: Dictionary = s.to_dict().duplicate(true)
	saved.cfg.erase("gravura")
	copy.from_dict(saved)
	check(not copy.cfg.get("gravura", false), "edição anterior começa com traje")
	var measured: int = p.idade
	p.idade = 21
	check(not stage.state(p, {}).has("gravura"), "somente no elenco de 22 anos ou mais")
	p.idade = measured
	p.act.dupla = 1
	p.act.juntos = s.now
	check(not stage.state(p, {}).has("gravura"), "apenas no banho individual")
	p.act.erase("dupla")
	p.act.erase("juntos")
	st = stage.state(p, {})
	st.warp = true
	check(st.get("gravura", false), "opção no box")
	for i in 1200:
		actor.tick(st, 0.03, 0.03)
		if not actor._mesh.visible: break
		await get_tree().process_frame
	check(not actor._mesh.visible and actor._ink and actor._ink._print, "substituição gráfica")
	if actor._ink and actor._ink._print:
		var ink: MeshInstance3D = actor._ink._print
		check(ink.visible and ink.skin == actor._mesh.skin, "esqueleto compartilhado")
		for j in ink.mesh.get_surface_count():
			check(ink.mesh.surface_get_material(j).shader == actor.ShowerPrint.Ink, "tinta em todas as superfícies")
			check((ink.mesh.surface_get_format(j) & (Mesh.ARRAY_FORMAT_TEX_UV | Mesh.ARRAY_FORMAT_NORMAL | Mesh.ARRAY_FORMAT_COLOR)) == 0, "sem texturas e detalhes de pele")
	s.cfg.adulto = false
	st = stage.state(p, {})
	actor.tick(st, 0.01, 0.01)
	check(not st.has("gravura") and actor._ink == null and actor._mesh.visible and actor.outfit_id == "banho", "volta imediata ao traje")
	s.cfg.adulto = true
	actor.tick(stage.state(p, {}), 0.02, 0.02)
	actor.tick({"moving": true}, 0.01, 0.01)
	check(actor._ink == null and actor._mesh.visible, "interrupção durante a montagem")
	s.now = p.act.ate
	check(not stage.state(p, {}).has("gravura"), "fim do banho")
	s._end_act(p)
	check(p.outfit != "banho", "sai com roupa seca")
	actor.queue_free()
