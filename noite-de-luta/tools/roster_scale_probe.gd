extends SceneTree
## godot --headless --path . --script res://tools/roster_scale_probe.gd -- --n=50000 --seed=2027 --samples=120 --limit-mb=4000
## Um só GameWorld descartável. Mede fichas, busca, consulta e restauração
## individual. Não simula semanas, não desenha retratos nem grava carreira.
const Market := preload("res://scripts/systems/division_market.gd")
const Cast := preload("res://scripts/generation/portrait_cast.gd")
var count := 50000
var seed_value := 2027
var samples := 120
var limit_mb := 4000
var failures := 0
var checks := 0
var peak := 0
var metric := "alocações do Godot"
var started := 0
var distribution := {}


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var num := arg.get_slice("=", 1)
		var key := arg.get_slice("=", 0)
		if key not in ["--n", "--seed", "--samples", "--limit-mb"] or not num.is_valid_int():
			printerr("Parâmetro inválido · ", arg)
			quit(2)
			return
		match key:
			"--n": count = int(num)
			"--seed": seed_value = int(num)
			"--samples": samples = int(num)
			"--limit-mb": limit_mb = int(num)
	if mini(count, mini(samples, limit_mb)) <= 0:
		printerr("Use quantidades positivas para atletas, amostras e memória.")
		quit(2)
		return
	samples = mini(count, samples)
	call_deferred("_run")


func _check(ok: bool, label: String, id := -1) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 12:
			printerr("Falha · ", label, " · id ", id)


## O pico de RSS inclui o processo inteiro no Linux. Em outras plataformas
## as alocações acompanhadas pelo Godot são uma medição parcial.
func _memory() -> int:
	if OS.has_feature("linux"):
		var source := FileAccess.open("/proc/self/status", FileAccess.READ)
		if source != null:
			var rss := 0
			while not source.eof_reached():
				var line := source.get_line()
				if line.begins_with("VmHWM:"):
					peak = maxi(peak, line.get_slice(":", 1).strip_edges().to_int() * 1024)
				elif line.begins_with("VmRSS:"):
					rss = line.get_slice(":", 1).strip_edges().to_int() * 1024
					break
			if rss > 0:
				metric = "RSS do processo"
				peak = maxi(peak, rss)
				return rss
	peak = maxi(peak, OS.get_static_memory_peak_usage())
	return OS.get_static_memory_usage()


func _budget(done: int, verbose: bool) -> bool:
	var used := _memory()
	if verbose:
		print("%d/%d fichas · %.2f s · %s %.1f MB · pico %.1f MB · Godot %.1f MB" % [done, count,
			(Time.get_ticks_usec() - started) / 1e6, metric, used / 1e6, peak / 1e6, OS.get_static_memory_usage() / 1e6])
	if peak > limit_mb * 1000000:
		printerr("Limite de %d MB ultrapassado em %d fichas · pico %.1f MB" % [limit_mb, done, peak / 1e6])
		return false
	return true


func _attributes(f: Fighter) -> bool:
	if f.attrs.size() != Fighter.ATTRS.size():
		return false
	for k: String in Fighter.ATTRS:
		var value := float(f.attrs.get(k, -1))
		if not is_finite(value) or value < FighterGenerator.ATTR_MIN or value > FighterGenerator.ATTR_MAX:
			return false
	return true


func _appearance(f: Fighter) -> bool:
	if int(f.look.get("body_h", -1)) != f.height_cm or not is_equal_approx(float(f.look.get("body_kg", -1)), f.natural_kg):
		return false
	if Cast.Studio.stored_parts(f.look, f.is_female()).x < 0:
		return false
	var dna: Dictionary = f.look.get("dna", {})
	for k: String in VisualIdentity.AXES:
		var value := float(dna.get(k, INF))
		if not is_finite(value) or absf(value) > 1.0:
			return false
	return true


func _generate(w: GameWorld) -> bool:
	var divs := DataDB.divisions()
	for i in count:
		var d: Dictionary = divs[i % divs.size()]
		var f := FighterGenerator.make(w, d.id, w.rng.randf_range(42, 88), 0, i % 7 == 0)
		_check(f.id > 0 and not w.fighters.has(f.id) and not w.teams.has(f.id), "id repetido ou inválido", f.id)
		_check(not RealWorld.is_real_fighter(f) and f.division == d.id and f.sex == d.sex and w.age_of(f) >= 18, "identidade fictícia", f.id)
		_check(not f.display_name().strip_edges().is_empty() and _attributes(f), "nome e atributos", f.id)
		_check(_appearance(f), "genoma, porte e retrato", f.id)
		w.fighters[f.id] = f
		distribution[d.id] = int(distribution.get(d.id, 0)) + 1
		if (i + 1) % 250 == 0 and not _budget(i + 1, (i + 1) % 2500 == 0):
			return false
	_check(w.fighters.size() == count, "tamanho do elenco")
	var index := Cast.index_of(w)
	_check(index.people.size() == count, "sementes de aparência únicas")
	print("Aparência · %d identidades e %d combinações de estúdio" % [index.people.size(), index.used.size()])
	return _budget(count, true)


func _queries(w: GameWorld) -> void:
	var target := w.fighter(w.next_id - count / 2)
	var query := target.last.to_lower()
	var matches := 0
	var found := false
	var t := Time.get_ticks_usec()
	for f: Fighter in w.fighters.values():
		if f.display_name().to_lower().contains(query):
			matches += 1
			found = found or f == target
	_check(found and not query.is_empty(), "busca por sobrenome")
	print("Busca por '%s' · %d resultados em %.2f ms" % [query, matches, (Time.get_ticks_usec() - t) / 1000.0])
	t = Time.get_ticks_usec()
	var total := 0
	for d: Dictionary in DataDB.divisions():
		var pool := w.in_division(d.id)
		_check(pool.size() == int(distribution.get(d.id, 0)), "tamanho de " + String(d.id))
		total += pool.size()
		for f: Fighter in pool:
			_check(f.division == d.id and w.fighter(f.id) == f, "divisão e busca por id", f.id)
	_check(total == count, "soma das divisões")
	print("Divisões e busca por id · %.2f ms · %s" % [(Time.get_ticks_usec() - t) / 1000.0, distribution])
	t = Time.get_ticks_usec()
	var report := Market.snapshot(w)
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	var options := 0
	for row: Dictionary in report.values():
		_check(row.active == int(distribution.get(row.div, 0)), "elenco no relatório " + String(row.div))
		options += row.targets.size()
	_check(options == count, "candidatos sem equipe")
	print("Relatório de mercado · %d candidatos em %.2f ms" % [options, ms])


func _restore(w: GameWorld) -> void:
	var t := Time.get_ticks_usec()
	for i in samples:
		var id := w.next_id - (count - 1) * i / maxi(1, samples - 1)
		var f := w.fighter(id)
		var encoded := JSON.stringify(f.to_dict())
		var parsed: Variant = JSON.parse_string(encoded)
		if not parsed is Dictionary:
			_check(false, "JSON inválido", id)
			continue
		var copy := Fighter.from_dict(parsed)
		# O leitor JSON descompacta também os contadores inteiros como float.
		var record_ok := copy.record.size() == f.record.size()
		for key: String in f.record:
			record_ok = record_ok and float(copy.record.get(key, -1)) == float(f.record[key])
		_check(copy.id == id and copy.display_name() == f.display_name() and copy.division == f.division and record_ok, "identidade e cartel restaurados", id)
		_check(copy.face_seed == f.face_seed and int(copy.look.get("semente", copy.face_seed)) == int(f.look.get("semente", f.face_seed))
			and int(copy.look.get(Cast.FIELD, -1)) == int(f.look[Cast.FIELD]) and _appearance(copy), "aparência restaurada", id)
		var same := _attributes(copy)
		for key: String in Fighter.ATTRS:
			same = same and absf(f.a(key) - copy.a(key)) <= 0.001
		for key: String in VisualIdentity.AXES:
			same = same and is_equal_approx(float(f.look.dna[key]), float(copy.look.dna[key]))
		_check(same, "atributos e genoma restaurados", id)
	print("Restauração JSON · %d fichas em %.2f ms" % [samples, (Time.get_ticks_usec() - t) / 1000.0])


func _run() -> void:
	var w := GameWorld.new()
	w.seed = seed_value
	w.rng.seed = seed_value
	var team := Team.new()
	team.id = w.new_id()
	w.user_team_id = team.id
	w.teams[team.id] = team
	started = Time.get_ticks_usec()
	print("Elenco fictício isolado · semente %d · limite %d MB" % [seed_value, limit_mb])
	if not _budget(0, true) or not _generate(w):
		quit(1)
		return
	var state := w.rng.state
	_queries(w)
	_restore(w)
	_check(w.rng.state == state and w.fighters.size() == count, "consultas sem alterar elenco ou sorteio")
	_check(_budget(count, true), "orçamento de memória")
	print("Escala · %d atletas · %d verificações · %d falhas" % [count, checks, failures])
	quit(int(failures != 0))
