extends Node
## Confere a vida dos NPCs e o elenco fixo por empresa.
## godot --headless --path . -- --tool=npc_test --empresa=agencia

func _ready() -> void:
	var emp := "agencia"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--empresa="):
			emp = a.get_slice("=", 1)
	var s1 := OfficeSim.new()
	s1.setup(emp, "m", 0)
	var s2 := OfficeSim.new()
	s2.setup(emp, "f", 0)
	var n1: Array = s1.staff.map(func(e: Employee) -> String: return e.nome + "@" + e.mesa)
	var n2: Array = s2.staff.map(func(e: Employee) -> String: return e.nome + "@" + e.mesa)
	print("elenco igual nas duas partidas: ", n1 == n2, " (", n1.size(), " pessoas)")
	for i in 4:
		var e: Employee = s1.staff[i * 5 % s1.staff.size()]
		print("\n", e.nome, " (", e.cargo, ", ", e.idade, ")  acessórios: ", e.aparencia.get("acessorios", []))
		for f: Array in e.life_facts(true):
			print("   ", f[1])
		print("   mesa: ", e.desk_items(), " estilo ", e.mesa_estilo(), " fuma ", e.fuma())
		for k in 3:
			print("   >> ", s1.reveal_life(e, true), " | fala: ", e.fala)
	var smokers := 0
	for e: Employee in s1.staff:
		if e.fuma():
			smokers += 1
	var cnt := {}
	for e: Employee in s1.staff:
		for m: String in e.vida.get("manias", []):
			cnt[m] = cnt.get(m, 0) + 1
	print("manias: ", cnt)
	print("\nfumantes: ", smokers, "/", s1.staff.size())
	get_tree().quit()
