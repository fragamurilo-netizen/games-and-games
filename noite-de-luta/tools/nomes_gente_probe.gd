extends SceneTree
## Nomes de gente (data/names/gente.json): todo país tem lista, ninguém sai com nome vazio, repetido
## ou de lutador conhecido, o povo e a década batem, e carreira antiga continua com os nomes que o
## jogo calcula na hora.
## godot --headless --path . --script res://tools/nomes_gente_probe.gd
##   -- --so-saves            só os saves (roda também no código antigo)
##   -- --gravar              grava tests/nomes_antigos.txt (só no código de antes de gente.json)

const SAVES := ["1.23.1-presidente", "1.38.0-empresario", "1.55.0-presidente", "3.48.0-presidente", "4.3.0-empresario", "4.62.0-empresario", "4.62.0-presidente"]
const BOOK := "res://tests/nomes_antigos.txt"
const Gym := preload("res://scripts/systems/gym_day.gd")
const PER_NATION := 60
var fails := 0


func _ok(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		if fails < 30:
			printerr("FALHA ", what)


func _initialize() -> void:
	NameGenerator.reference = false
	var args := OS.get_cmdline_user_args()
	_saves("--gravar" in args)
	if not "--so-saves" in args and not "--gravar" in args:
		_people()
	print("nomes de gente: %d falhas" % fails)
	quit(mini(1, fails))


# --- Carreiras antigas ------------------------------------------------------------------------

## Treinadores das academias, marcas antigas do quadro e rivais do começo da carreira: nada disso
## fica no save, e tudo sai do gerador de nomes.
func _computed(w: GameWorld) -> String:
	var lines := PackedStringArray()
	for t: Team in w.teams.values():
		lines.append(Vida.head_coach(w, t))
	for id: String in Gym.BOARDS:
		for m: Array in Gym._old_marks(w, id, 4):
			lines.append(String(m[0]))
	var ids: Array = w.fighters.keys()
	ids.sort()
	for i in range(0, ids.size(), maxi(1, ids.size() / 250)):
		for h: Dictionary in PastFights.of(w, w.fighters[ids[i]]):
			lines.append(String(h.get("opp_name", "")))
	return "%s %d" % ["\n".join(lines).md5_text(), lines.size()]


func _saves(write: bool) -> void:
	var out := PackedStringArray()
	for name: String in SAVES:
		var raw := FileAccess.get_file_as_bytes("res://tests/saves/%s-26sem.json.gz" % name)
		var text := raw.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
		# O formato do aparelho traz um cabeçalho na primeira linha.
		if text.begins_with("{\"team\""):
			text = text.substr(text.find("\n") + 1)
		var w := GameWorld.from_dict(JSON.parse_string(text))
		out.append(name + " " + _computed(w))
	if write:
		var f := FileAccess.open(BOOK, FileAccess.WRITE)
		f.store_string("\n".join(out) + "\n")
		print("gravado")
		return
	var book := FileAccess.get_file_as_string(BOOK).strip_edges().split("\n")
	for i in out.size():
		print("save ", out[i])
		_ok(i < book.size() and book[i] == out[i], "nomes calculados na carreira " + SAVES[i])


# --- Listas novas -----------------------------------------------------------------------------

func _people() -> void:
	var Lists: GDScript = load("res://scripts/generation/name_people.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 463
	var used := {}
	var firsts := {}
	var total := 0
	var nations: Array = DataDB.nations_doc().nations.keys()
	for nation: String in nations:
		for o: Dictionary in DataDB.origins(nation):
			_ok(Lists.key_of(nation, String(o.c)) != "", "%s sem lista para %s" % [nation, o.c])
		for i in PER_NATION:
			var fem := i % 3 == 2
			var o := NameGenerator.pick_origin(rng, nation, fem)
			var n := NameGenerator.generate(rng, String(o.c), used, fem, null, nation, {"eth": o.eth, "born": rng.randi_range(1980, 2012)})
			total += 1
			_ok(String(n.first).length() > 1 and String(n.last) != "", "nome vazio em " + nation)
			_ok(not (String(n.first) + String(n.last)).contains(":") and not (String(n.first) + String(n.last)).contains("*"), "peso dentro do nome em " + nation)
			_ok(NameGenerator._key(n.first) != NameGenerator._key(n.main), "eco em %s: %s %s" % [nation, n.first, n.last])
			_ok(not NameGenerator._is_famous(n.first, n.main, n.last), "lutador conhecido em %s: %s %s" % [nation, n.first, n.last])
			if nation in ["USA", "AUS", "NZL"]:
				# O acento agudo fica: é o dos irlandeses (Róisín, Seán).
				var plain := String(n.first) + String(n.last)
				for ch: String in ["á", "é", "í", "ó", "ú", "Á", "É", "Ó"]:
					plain = plain.replace(ch, "")
				_ok(plain.to_utf8_buffer().size() == plain.length(), "acento em %s: %s %s" % [nation, n.first, n.last])
			var key := nation + String(n.first)
			firsts[key] = int(firsts.get(key, 0)) + 1
			_ok(int(firsts[key]) <= PER_NATION / 5, "%s repete %s demais" % [nation, n.first])
	print("nomes: %d em %d países" % [total, nations.size()])
	_era(Lists)
	_groups(Lists)
	_forms()
	# A semente é uma só: a lista pode crescer sem mexer no resto do mundo.
	rng.seed = 9
	NameGenerator.generate(rng, "br", {}, false, null, "BRA")
	var a := rng.state
	rng.seed = 9
	NameGenerator.generate(rng, "ng", used, true, {}, "NGA", {"born": 1971})
	_ok(a == rng.state, "o nome gasta um sorteio só")


## Quem nasceu em 1972 não pode ter a mesma cara de nome de quem nasceu em 2010.
func _era(_lists: GDScript) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for pair: Array in [["BRA", "br", ["Enzo", "Davi", "Arthur", "Heitor", "Miguel"]], ["USA", "us", ["Jayden", "Aiden", "Mason", "Logan", "Noah"]]]:
		var hits := [0, 0]
		for k in 2:
			for i in 1500:
				var n := NameGenerator.generate(rng, pair[1], {}, false, null, pair[0], {"born": [1972, 2011][k]})
				hits[k] += int(String(n.first) in pair[2])
		print("nomes de 2010 em %s: %d de quem nasceu em 1972, %d de quem nasceu em 2011" % [pair[0], hits[0], hits[1]])
		_ok(hits[1] > 35 and hits[0] * 6 < hits[1], "década em " + pair[0])


## Nome e sobrenome do mesmo povo.
func _groups(lists: GDScript) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for key: String in ["ng", "cm", "rsa", "zw", "horn", "IDN:*", "MAS:*", "sas", "gh"]:
		var groups: Array = lists.data()[key]
		var nation: String = key.get_slice(":", 0) if key.contains(":") else {"ng": "NGA", "cm": "CMR", "rsa": "RSA", "zw": "ZIM", "horn": "ERI", "sas": "IND", "gh": "GHA"}[key]
		var own := []
		for g: Dictionary in groups:
			var names := {}
			for field: String in g:
				if g[field] is String and field != "como":
					for item: String in String(g[field]).split(","):
						names[item.left(item.rfind(":"))] = true
			own.append(names)
		for i in 200:
			var n := NameGenerator.generate(rng, key.get_slice(":", 0) if not key.contains(":") else "molucca", {}, i % 2 == 1, null, nation)
			_ok(own.any(func(o: Dictionary) -> bool: return o.has(n.first) and o.has(n.main)) or nation == "ERI", "%s mistura povos: %s %s" % [nation, n.first, n.last])


func _forms() -> void:
	for row: Array in [["by", "Kavaliou", "Kavaliova"], ["by", "Ivanou", "Ivanova"], ["lv", "Bērziņš", "Bērziņa"], ["lv", "Balodis", "Balode"], ["lv", "Jansons", "Jansone"]]:
		_ok(NameGenerator.feminine_surname(row[1], row[0]) == row[2], row[2])
	_ok(NameGenerator.kin("Sokolova", "ru", false) == "Sokolov" and NameGenerator.kin("Kowalski", "pl", true) == "Kowalska" and NameGenerator.kin("Silva", "br", true) == "Silva", "sobrenome da família")
