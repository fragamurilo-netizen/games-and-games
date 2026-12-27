extends Node

const Season := preload("res://scripts/reality/sim/season.gd")
const Stage := preload("res://scripts/reality/stage.gd")
const D := preload("res://scripts/reality/sim/defs.gd")
var s := Season.new()
var stage := Stage.new()
var checks := 0
var failures := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FALHA ", what)


func complete(p: RefCounted, id: String, variant := -1) -> void:
	s.do_activity(p, id, -1, variant)
	check(p.act.get("id") == id, id + " " + s.objects.blocked(p, id))
	if p.act.is_empty(): return
	s.now = p.act.ate
	p.trip = {}
	var st := stage.state(p, {})
	if id != "lavar_roupa":
		check(st.prop == id and st.pose == D.db().ativ_by[id].pose, "encenação " + id)
	s._end_act(p)
	s.space.leave(p)


func _ready() -> void:
	s.create({"modo": "participante", "participantes": 12, "dias": 40}, 326, [], 0)
	stage.setup(s)
	s.now = 500
	s._weather_day(0)
	s._wx.forca = 0.0
	var a: RefCounted = s.cast[0]
	var b: RefCounted = s.cast[1]
	var h: RefCounted = s.objects
	var v: Dictionary = h.ensure()
	var layout: Object = s.space.layout
	for id: String in h.USE:
		check(h.free_place(a, id) >= 0, "vaga " + id)
		for i: int in h.seats[id]:
			var sl: Dictionary = s.space.slots[i]
			var cell: Vector2i = layout.to_cell(sl.approach)
			if id in ["fornada", "secar_roupa", "regar", "sinuca"]:
				print(id, " ", sl.pos, " ", sl.room, " vaga livre ", layout.free_cell_near(cell) == cell)
				check(cell == layout.free_cell_near(cell), "acesso " + id + " " + str(sl.pos))
			check(h.nearby[i].has(id) and not sl.room.is_empty(), "tecla e ambiente " + id)
	check(h.blocked(a, "comer_bolo") != "", "mesa vazia")
	s.do_activity(a, "fornada")
	check(v.despensa == 3 and h.blocked(b, "fornada") != "", "reserva")
	s._end_act(a)
	s.space.leave(a)
	check(v.despensa == 5 and v.ocupado.is_empty(), "cancelamento antes da chegada")
	complete(a, "fornada", 2)
	check(v.receita == 2 and v.forno > s.now and h.blocked(b, "servir_bolo") != "", "assando")
	check(h.feedback(a).contains("chocolate"), "aviso com escolha")
	s.now = v.forno
	complete(b, "servir_bolo")
	check(v.mesa == 6 and v.forno == 0, "compartilhar")
	var affinity: float = b.rel[0][D.AFIN]
	complete(b, "comer_bolo")
	check(v.mesa == 5 and b.rel[0][D.AFIN] > affinity, "agradecer a quem fez")
	complete(a, "cafe_passado", 1)
	check(h.blocked(b, "pegar_cafe") != "" and v.cups == 4, "coando")
	s.now += 5.5
	var energy: float = b.needs[3]
	complete(b, "pegar_cafe")
	check(v.cups == 3 and b.needs[3] == energy, "descafeinado")
	complete(a, "repor")
	check(v.despensa == 6, "ingredientes")
	complete(a, "lavar_roupa")
	complete(b, "secar_roupa")
	check(v.roupas == 1 and v.pronto > s.now and h.blocked(a, "recolher_roupa") != "", "varal")
	var due: float = v.pronto
	s._wx.merge({"forca": 1.0, "ini": 0.0, "fim": 1420.0}, true)
	h.tick()
	check(v.pronto > due and h.blocked(a, "descanso_rede") != "", "chuva")
	s._wx.forca = 0.0
	s.now = v.pronto
	complete(b, "recolher_roupa")
	check(v.roupas == 0 and v.varal.is_empty(), "roupa entregue")
	complete(a, "arrumar_mala", 1)
	check(a.outfit == "treino", "troca de roupa")
	a.looks.armario = {"casual": [{"linha": "solar"}, {"titulo": "Vestido da sorte", "linha": "solar", "cor_blusa": "ec9133"}], "pijama": [{}]}
	check(h.choices(a, "arrumar_mala").size() == 7 and h.choices(b, "arrumar_mala").size() == 4, "armário individual")
	check(h.choices(a, "arrumar_mala")[4].contains("Solar") and h.choices(a, "arrumar_mala")[6].contains("Pijama 1"), "coleção e ocasião")
	complete(a, "arrumar_mala", 5)
	check(a.outfit == "casual:1" and h.feedback(a).contains("Vestido da sorte"), "aplicar apelido e conjunto do ateliê")
	var look: Dictionary = preload("res://scripts/reality/view/avatar_wardrobe.gd").outfit(a.looks, 32, a.outfit)
	check(look.cor_blusa == "ec9133", "cor do conjunto aplicada ao corpo")
	complete(a, "regar")
	check(h.blocked(b, "regar") != "", "terra úmida")
	complete(a, "descanso_rede")
	var memory: float = a.skills.memoria
	complete(a, "sessao", 1)
	check(a.skills.memoria > memory or is_equal_approx(a.skills.memoria, 0.98), "exercício no telão")
	complete(a, "sinuca", 2)
	check(s.encounters.pair(a, b, "sinuca"), "duelo")
	if not a.act.is_empty():
		s.now = a.act.ate
		s._end_act(a)
		s._end_act(b)
		s.space.leave(a)
		s.space.leave(b)
	check(v.jogos.size() == 1 and s.freq.get("sinuca_dupla") == 1, "placar único")
	s.now = 1175.0
	complete(a, "roda_fogo")
	check(v.fogo > s.now, "chama acesa")
	h.tick()
	check(v.mesa == 0 and v.cafe == 0.0, "sobras vencidas")
	s.do_activity(a, "fornada", -1, 1)
	var path := "user://teste-objetos-%d.save" % OS.get_process_id()
	var copy := Season.new()
	check(s.save_file(path) and copy.load_file(path), "gravação")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	check(copy.objects.blocked(copy.cast[1], "fornada") != "" and copy.cast[0].act.get("escolha") == 1, "restaurar forno ocupado")
	var data := s.to_dict()
	data.flags.erase("casa_viva")
	data.occ.resize(h.seats.fornada[0])
	var old := Season.new()
	old.from_dict(data)
	check(old.space.occ.size() == old.space.slots.size() and old.flags.casa_viva.despensa == 5, "migração")
	print("Uso direto da casa  ", checks, " verificações, ", failures, " falhas")
	var auto := Season.new()
	auto.create({"modo": "espectador", "participantes": 12, "dias": 40}, 326)
	auto.run_until(1440.0 * 42)
	var hits := {}
	for id: String in h.USE: hits[id] = auto.freq.get(id, 0)
	print("Elenco autônomo  ", hits)
	check(auto.finished, "final")
	print(checks, " verificações, ", failures, " falhas")
	get_tree().quit(1 if failures > 0 else 0)
