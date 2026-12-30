extends "res://tools/modos_fotos_runner.gd"
## Trechos de tela em movimento para os vídeos: guarda PASTA/TRECHO/NNNNN.jpg, já rolando.
## --parte=carreira --save=ARQ | anos --saves=PASTA --anos=2027,2028 --div=M66 --atletas=1,2 | modos | mods   --lang=pt|en


func _arg(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


## Rótulos que o jogo ainda mostra em português no inglês (letra maiúscula antes de traduzir).
const SOLTOS := {"LEVE": "LIGHTWEIGHT", "Leve": "Lightweight", "VANTA NUMERADO": "VANTA NUMBERED", "MEIO-MÉDIO": "WELTERWEIGHT",
	"Meio-pesado": "Light heavyweight", "Meio-médio": "Welterweight", "Mosca (F)": "Flyweight (F)", "Palha (F)": "Strawweight (F)", "Boxe": "Boxing"}


const PEDACOS := {"Light · ": "Lightweight · ", "Leve · ": "Lightweight · ", "Sem ranking": "Unranked", "· Campeão": "· Champion", "· Campeã": "· Champion", "peso by weight": "pound for pound", "no evento": "booked", "peso por peso": "pound for pound",
	"CIRCUITO MUNDIAL": "WORLD CIRCUIT", "Mosca feminino": "Women's flyweight", "COMPLETO": "ALL-ROUND", "PRESSÃO": "PRESSURE", "Completo": "All-round", "Pressão": "Pressure", "DISPLAY": "EXHIBITION", "Display": "Exhibition"}


func _polish() -> void:
	if _arg("lang", "pt") != "en":
		return
	for n: Node in Engine.get_main_loop().root.find_children("*", "", true, false):
		if n is Label or n is Button:
			var t := String(n.text)
			for k: String in SOLTOS:
				if t == k or t.ends_with("· " + k) or t.begins_with(k + " ·") or ("· " + k + " ·") in t or t.ends_with("  " + k):
					n.text = t.replace(k, SOLTOS[k])
			for k: String in PEDACOS:
				if k in String(n.text):
					n.text = String(n.text).replace(k, PEDACOS[k])


func _ready_to_film(full := true) -> void:
	RenderingServer.render_loop_enabled = false
	_polish()
	await _frames(6)
	var g := 0
	while Portraits.pending() > 0 and g < 1500:
		await get_tree().process_frame
		g += 1
	# As figuras de corpo inteiro só nascem com a tela desenhando, e entram com um degradê.
	RenderingServer.render_loop_enabled = true
	for turn in 3 if full else 1:
		await _frames(12 if full else 3)
		while Portraits.pending() > 0 and g < 3000:
			await get_tree().process_frame
			g += 1
	if full:
		await _frames(14)


func _grab(dir: String, n: int) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s/%05d.jpg" % [out_dir, dir, n], 0.93)


## `still` quadros parado, depois rola até `to` em `frames`. Quadro parado é copiado, não redesenhado.
func _clip(name: String, still := 1, to := 0, frames := 0, from := 0) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir + "/" + name)
	await _ready_to_film()
	var sc: ScrollContainer = UIManager.current().scroll()
	if sc != null and frames > 0:
		# Passa antes pelo caminho todo, para os rostos já estarem prontos na rolagem.
		for at in range(from, to + 1, 200):
			sc.scroll_vertical = at
			await _ready_to_film(false)
		sc.scroll_vertical = from
		await _ready_to_film()
	if sc != null and from > 0:
		sc.scroll_vertical = from
		await _ready_to_film()
	await _grab(name, 0)
	for i in range(1, still):
		DirAccess.copy_absolute("%s/%s/00000.jpg" % [out_dir, name], "%s/%s/%05d.jpg" % [out_dir, name, i])
	if sc != null:
		for i in frames:
			var t := float(i + 1) / float(frames)
			t = t * t * (3.0 - 2.0 * t)
			sc.scroll_vertical = int(lerpf(float(from), float(to), t))
			await get_tree().process_frame
			await _grab(name, still + i)
	RenderingServer.render_loop_enabled = false
	print("[trecho] %s %d" % [name, still + frames])


func open_save(path: String) -> void:
	GameManager.close_career()
	var err := GameManager.import_from(path)
	if err != "":
		print("ERRO save: ", err)
	GameManager.load_save()
	GameManager.world.tut = {"on": false, "skipped": true, "tips_on": false}
	GameManager.world.pops.clear()


func _open(key: String, p := {}) -> void:
	UIManager.goto("hub")
	if key != "hub":
		UIManager.push(key, p)


func _run() -> void:
	AppSettings.world_real = false
	AppSettings.lang = _arg("lang", "pt")
	AppSettings.fight_quality = 2
	RenderingServer.render_loop_enabled = false
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(8)
	await UIManager.screens_ready()
	I18n.apply(_arg("lang", "pt"))
	match _arg("parte"):
		"carreira":
			await _career()
		"anos":
			await _years()
		"modos":
			await _modes()
		"mods":
			await _mods()
	GameManager.close_career()
	RenderingServer.render_loop_enabled = true
	get_tree().quit()


func _career() -> void:
	open_save(_arg("save"))
	var w := GameManager.world
	_open("hub")
	await _clip("hub", 14, 620, 40)
	var ev: FightEvent = null
	for e: FightEvent in Org.upcoming_events(w):
		if e.week - w.week >= 3 and Org.event_bouts(w, e).size() < 3:
			ev = e
			break
	if ev != null:
		_open("org_event", {"id": ev.id})
		await _clip("card_vazio", 16)
		Org.auto_fill(w, ev)
		UIManager.current().refresh()
		await _clip("card_cheio", 8, 900, 46)
		UIManager.push("venue", {"id": ev.id})
		await _clip("sede", 8, 500, 40)
	_open("combate")
	await _clip("combate", 10, 420, 36)
	_open("legacy")
	await _clip("legado", 10, 420, 36)


func _years() -> void:
	for y in _arg("anos").split(","):
		open_save("%s/ano_%s.save" % [_arg("saves"), y])
		var w := GameManager.world
		for d in _arg("div").split(",", false):
			_open("rankings", {"div": d})
			await _clip("rank_%s_%s" % [d, y])
		for a in _arg("atletas").split(",", false):
			if w.fighter(int(a)) == null:
				continue
			_open("fighter", {"id": int(a)})
			await _clip("atleta_%s_%s" % [a, y])


func _modes() -> void:
	for path: String in [Cup.file(), Arcade.file(), Arcade.file(Arcade.SCORES), Builder.path(), Night.FILE, Select.PREFS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	UIManager.goto("menu")
	await _clip("menu", 1)
	UIManager.push("quick_fight")
	var s := UIManager.current() as Select
	await _wait_ready(s)
	await _clip("luta_rapida", 1)
	for i in 4:
		s._wheels[0].go(4 + i * 3)
		s._wheels[1].go(6 + i * 2)
		await _settle()
		await _clip("luta_rapida_%d" % i, 1)
	UIManager.goto("menu")
	await _frames(3)
	UIManager.push("cup")
	var c: Variant = UIManager.current()
	await _loaded(c)
	c._mine = Roster.fighters("ufc", c._division)[5]
	c.refresh()
	for b: Node in c.find_children("*", "Button", true, false):
		if (b as Button).text.to_lower() in [tr("Começar competição").to_lower(), "começar competição"]:
			(b as Button).pressed.emit()
			break
	await _clip("copa", 1)
	c._simulate_others()
	for guard in 12:
		if c._run.finished():
			break
		c._run.simulate(c._pick)
		c._after()
	c.refresh()
	await _clip("copa_fim", 1)
	c._quit()
	UIManager.goto("menu")
	await _frames(3)
	UIManager.push("card_builder")
	var b := UIManager.current() as Builder
	await _loaded(b)
	b._complete(5)
	await _clip("noite_card", 1)
	b._begin()
	await _frames(4)
	await _clip("noite", 1)
	UIManager.goto("menu")
	await _frames(3)
	UIManager.push("arcade")
	var a: Variant = UIManager.current()
	await _loaded(a)
	a._run = Arcade.create(Roster.fighters("ufc", "M70")[12], "normal", 11)
	a.refresh()
	await _clip("arcade", 1)
	a._quit()
	UIManager.goto("menu")
	await _frames(3)
	UIManager.push("new_career")
	await _clip("nova_carreira", 1)
	UIManager.goto("menu")
	var file := ProjectSettings.globalize_path("user://boxe_video.save")
	DirAccess.remove_absolute(file)
	UIManager.push("boxing", {"path": "user://boxe_video.save", "seed": 78})
	var home: Variant = UIManager.current()
	await _clip("boxe_escolha", 1)
	home._navigate("quick")
	home.group = 6
	home.refresh()
	await _ready_to_film()
	await get_tree().create_timer(3.0).timeout
	await _clip("boxe", 1)


## Um pacote de brincadeira feito na hora: os primeiros de uma categoria viram lutadores mascarados.
func _mods() -> void:
	var pt := _arg("lang", "pt") == "pt"
	var names: Array = ["Tigre Rubro", "Capitão Estrela", "Zé Trovão", "Rei do Bairro", "Sombra Negra", "Astro Laranja", "Raio de Prata", "Príncipe Real"] if pt else ["Red Tiger", "Captain Star", "Johnny Thunder", "King of Queens", "Black Shadow", "Orange Comet", "Silver Bolt", "Royal Prince"]
	open_save(_arg("save"))
	var w := GameManager.world
	var div := _arg("div", "M70")
	var ids: Array = [int(w.champions.get(div, -1))] + (w.rankings[div] as Array).filter(func(id: Variant) -> bool: return int(id) != int(w.champions.get(div, -1)))
	_open("fighter", {"id": int(ids[0])})
	await _clip("mod_antes", 1)
	_open("rankings", {"div": div})
	await _clip("mod_rank_antes", 1)
	var zip := ZIPPacker.new()
	zip.open("user://mascarados.cagemod")
	var people := {}
	for i in names.size():
		people[w.fighter(int(ids[i])).display_name()] = {"nome": names[i], "foto": "m%d.png" % i}
		zip.start_file("m%d.png" % i)
		zip.write_file(FileAccess.get_file_as_bytes("%s/m%d.png" % [_arg("fotos", "/tmp/mascaras"), i]))
		zip.close_file()
	zip.start_file("manifesto.json")
	zip.write_file(JSON.stringify({"formato": ModPacks.FORMAT, "id": "mascarados", "revisao": 1, "nome": "Liga dos Mascarados" if pt else "Masked League", "autor": "CagePulse", "licenca": "Demo", "resumo": "Nomes e fotos do seu jeito." if pt else "Names and photos, your way.", "atletas": people, "ligas": {"VANTA": {"nome": "Liga dos Mascarados" if pt else "Masked League", "sigla": "LUCHA"}}}).to_utf8_buffer())
	zip.close_file()
	zip.close()
	UIManager.goto("mods")
	await _clip("mods_vazio", 1)
	UIManager.current()._picked(ProjectSettings.globalize_path("user://mascarados.cagemod"))
	await _frames(12)
	print("pacotes ", ModPacks.library().size(), " ", ModPacks.error)
	await _clip("mods", 1)
	await _clip("mods_rola", 4, 700, 30)
	_open("fighter", {"id": int(ids[0])})
	await _clip("mod_depois", 1)
	_open("rankings", {"div": div})
	await _clip("mod_rank_depois", 1)
	for id: Variant in ids.slice(1, 4):
		_open("fighter", {"id": int(id)})
		await _clip("mod_depois_%d" % ids.find(id), 1)
