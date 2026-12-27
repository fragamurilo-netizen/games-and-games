extends Node

const Series = preload("res://scripts/reality/sim/lineup.gd")
const Legacy = preload("res://scripts/reality/sim/legacy.gd")
const Season = preload("res://scripts/reality/sim/season.gd")
const Archive = preload("res://scripts/reality/archive.gd")
const Talk = preload("res://scripts/reality/talk/talk.gd")
var s: RefCounted
var programa := "Mar aberto"
var mode := "espectador"
var errors := 0
var checks := 0
var root := "user://teste_edicoes/"


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		print("FALHA ", label)
		errors += 1


func edition() -> RefCounted:
	var sim := Season.new()
	sim.text_on = true
	sim.rich = true
	sim.talk = Talk.new()
	sim.create({"participantes": 12, "dias": 21, "modo": mode, "programa": programa}, 5206)
	sim.talk.set_cast(sim.cast)
	return sim


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): root = arg.trim_prefix("--out=").path_join("edicoes_teste") + "/"
	DirAccess.make_dir_recursive_absolute(root)
	s = edition()
	var names := {}
	for i in 100:
		var d := Series.choose(s)
		check(not names.has(d.nome) and d.lista.size() == 3, "programação " + d.nome)
		names[d.nome] = true
	s.cer.begin({"etapa": "festa", "k": -1})
	s.do_activity(s.cast[1], "dancar")
	var start: float = s.now
	var length: float = s.party_until - s.now
	for i in 12:
		s.now += 2.0
		Series.step(s)
	check(s.party_def.ato == 0 and s.party_def.pista.has("1"), "abertura")
	s.now = start + 0.36 * length
	Series.step(s)
	check(s.party_def.ato == 1 and s.party_def.musica == s.party_def.lista[1], "show")
	check(s.save_file(root + "festa.sav"), "gravar festa")
	var loaded := Season.new()
	check(loaded.load_file(root + "festa.sav"), "retomar festa")
	check(loaded.party_def.size() == s.party_def.size(), "estrutura da festa")
	for key in s.party_def:
		check(s.party_def[key] == loaded.party_def.get(key), "festa após salvar " + key)
	var example: Dictionary = s.to_dict().duplicate(true)
	example.erase("pista64")
	var old := Season.new()
	old.from_dict(example)
	check(old.party_def.pista == s.party_def.pista, "pista sem cópia binária")
	var scores := [14.182677920020213, 14.182677920020213]
	for score: float in scores:
		old.party_def.pista["1"] = score
		check(old.save_file(root + "empate.sav"), "salvar o desempate")
		var exact := Season.new()
		check(exact.load_file(root + "empate.sav") and exact.party_def.pista["1"] == score, "tempo exato na pista")
	loaded.now = start + 0.88 * length
	Series.step(loaded)
	check(loaded.party_def.ato == 2 and loaded.party_def.musica == loaded.party_def.lista[2], "bis")
	Series.close(loaded)
	check(loaded.freq.get("noites", 0) == 1, "destaque da festa")
	s = edition()
	s.run_until(22 * 1440)
	check(s.finished and s.champion >= 0, "final da primeira edição")
	if not s.finished: get_tree().quit(1); return
	Archive.store(self, root)
	var h: Array = Archive.history(root)
	check(not h.is_empty() and h[0].pessoas.size() == 12, "registro no Salão")
	var moments: Array = h[0].momentos
	check(not moments.is_empty() and moments.size() <= 14, "seleção de destaques")
	for m: String in moments: check(moments.count(m) == 1, "sem repetição no resumo")
	var last := Season.new()
	check(last.load_file(root + h[0].partida) and last.finished and last.champion == s.champion, "reabrir histórico")
	for player: int in [last.champion, -1]:
		var cfg := Legacy.return_cast(last, player, 5206)
		check(cfg.seed != last.seed_v and cfg.regras.edicao == 2, "nova semente")
		var next := Season.new()
		cfg.regras.modo = cfg.modo
		next.create(cfg.regras, cfg.seed, cfg.elenco, cfg.jogador)
		check(next.player == player and not next.cfg.has("legado"), "posição e descarte de dados transitórios")
		check(next.cast[last.champion].bio.carreira.titulos == 1, "título")
		for p: RefCounted in next.cast:
			check(p.nome == last.cast[p.id].nome and p.kissed.is_empty() and p.ties.is_empty(), "pessoa e novos limites")
			check(p.st.seguidores >= mini(5000000, int(last.cast[p.id].st.seguidores * 0.64)), "seguidores")
		check(next.save_file(root + "volta.sav") and loaded.load_file(root + "volta.sav"), "salvar carreira")
		check(loaded.cast[last.champion].bio.carreira.titulos == 1, "retomar carreira")
		if player == -1:
			next.run_until(22 * 1440)
			check(next.finished and next.champion >= 0, "segunda final")
			print("Finalistas vencedores ", last.champion, " / ", next.champion, ". Noites com destaques ", s.freq.get("noites", 0), " / ", next.freq.get("noites", 0))
	print("Edições e turnê. ", checks, " verificações, ", errors, " falhas")
	get_tree().quit(int(errors > 0))
