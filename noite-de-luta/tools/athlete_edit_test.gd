extends SceneTree
## A edição rápida do atleta (`AthleteEdit`): nome, apelido, foto, números e visual no mundo fictício (com o pacote do
## jogador), numa carreira nova e no Mundo real; Desfazer e Voltar ao original. Use um XDG_DATA_HOME vazio.
## godot --headless --path . --script res://tools/athlete_edit_test.gd

var checks := 0
var _arms := 0
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("FALHA " + what)


func _image(px: int) -> Image:
	var img := Image.create(px, px, false, Image.FORMAT_RGB8)
	img.fill(Color("#8a97a6"))
	img.fill_rect(Rect2i(px / 3, px / 4, px / 3, px / 2), Color("#b0764f"))
	return img


func _row(key: String) -> Dictionary:
	for p: Dictionary in ModBuilder.mine():
		if (p.atletas as Dictionary).has(key):
			return p.atletas[key]
	return {}


func _same(w: GameWorld, f: Fighter) -> Fighter:
	for o: Fighter in w.fighters.values():
		if o.root_name() == f.root_name() and o.sex == f.sex and o.division == f.division:
			return o
	return null


func _world(real: bool) -> GameWorld:
	AppSettings.world_real = real
	return WorldEditorBase.build_now()


func _run() -> void:
	AppSettings.edit_everywhere = true
	# `--so=ficha|outra|real`: um pedaço por processo, para rodarem juntos.
	var only := ""
	for a in OS.get_cmdline_user_args():
		only = a.trim_prefix("--so=") if a.begins_with("--so=") else only
	if only == "real":
		_real()
		_end()
		return
	var w := _world(false)
	var people: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return not f.retired and AthleteEdit.of(w, f).travels())
	_check(people.size() > 50, "o mundo fictício tem atletas que viajam entre carreiras (%d)" % people.size())
	for f: Fighter in [] if only == "outra" else [people.filter(func(f: Fighter) -> bool: return not f.is_female() and f.nickname != "")[0], people.filter(func(f: Fighter) -> bool: return f.is_female())[0]]:
		_one(w, f)
	_files(w, people)
	if only != "ficha":
		_text(w, people[20])
		_next(people)
	if only == "":
		_real()
	_end()


func _end() -> void:
	print("athlete_edit: %d conferências, %d falhas" % [checks, errors])
	quit(mini(errors, 1))


func _one(w: GameWorld, f: Fighter) -> void:
	var e := AthleteEdit.of(w, f)
	var key := e.key()
	var root := f.root_name()
	var plain := e.shown()
	var nick := f.nickname
	var look := ModPacks._look_mark(f.look)
	_check(not e.touched(), plain + " começa sem nada escrito")
	_check(e.rename("  Zeca   Trovoada da Silva ", "Martelo") == "", "aceita o nome")
	_check(e.shown() == "Zeca Trovoada da Silva" and f.nickname == "Martelo", "nome e apelido novos: " + e.shown())
	_check(f.root_name() == root and e.key() == key and ModPacks._look_mark(f.look) == look, "corpo, rosto e chave não mudam com o nome")
	_check(String(_row(key).get("nome", "")) == "Zeca Trovoada da Silva", "o nome está no pacote")
	_check(e.rename("Zeca Trovoada da Silva", "") == "" and f.nickname == "", "apelido apagado")
	_check(e.rename("x".repeat(60), "") != "" and e.shown() == "Zeca Trovoada da Silva", "nome comprido recusado")
	var other: Fighter = w.fighters.values().filter(func(o: Fighter) -> bool: return o != f)[3]
	_check(e.rename(other.display_name(), "") != "", "nome repetido recusado")
	_check(e.trail.size() == 2, "recusas não entram no Desfazer (%d)" % e.trail.size())
	AthleteEdit.undo(e.trail)
	_check(f.nickname == "Martelo", "Desfazer devolve o apelido")
	AthleteEdit.undo(e.trail)
	_check(e.shown() == plain and f.nickname == nick and _row(key).is_empty() and not e.touched(), "Desfazer devolve tudo: %s “%s” %s" % [e.shown(), f.nickname, _row(key)])

	_check(e.photo(null) != "" and e.trail.is_empty(), "sem imagem")
	_check(e.photo(_image(900)) == "" and e.has_photo(), "foto aceita")
	_check(_row(key).has("foto"), "foto no pacote")
	_check(e.photo(_image(700), Rect2i(100, 100, 400, 400)) == "" and e.has_photo(), "foto recortada")
	e.drop_photo()
	_check(not e.has_photo(), "foto retirada")
	AthleteEdit.undo(e.trail)
	_check(e.has_photo(), "Desfazer devolve a foto")
	AthleteEdit.undo(e.trail)
	_check(e.has_photo(), "Desfazer devolve a primeira foto")
	AthleteEdit.undo(e.trail)
	_check(not e.has_photo() and not _row(key).has("foto"), "Desfazer tira a foto")

	var tall := f.height_cm
	var arms := f.reach_cm
	for i in 5:
		_check(e.set_values({"height_cm": 170 + i, "reach_cm": 175 + i}) == "", "altura")
	_check(e.trail.size() == 1, "a régua arrastada é uma mudança só (%d)" % e.trail.size())
	_check(e.set_values({"maos": 91}) == "" and f.a("maos") == 91.0, "atributo")
	_check(e.set_values({"nation": "ATLANTIDA"}) != "", "país inventado recusado")
	e.flush()
	var sheet: Dictionary = _row(key).get("ficha", {})
	_check(int(sheet.get("height_cm", 0)) == 174 and int(sheet.get("maos", 0)) == 91, "números no pacote %s" % sheet)
	AthleteEdit.undo(e.trail)
	AthleteEdit.undo(e.trail)
	_check(f.height_cm == tall and f.reach_cm == arms and (_row(key).get("ficha", {}) as Dictionary).is_empty(), "Desfazer devolve a altura")

	var was := e.snap()
	var data := FaceDesign.taken_from(f, w)
	data["hs"] = (int(data.get("hs", 0)) + 7) % 60
	FaceDesign.put_on(f, data)
	_check(e.carry(was) == "" and e.trail.size() == 1, "o visual feito em outro editor entra aqui")
	_check(not _row(key).is_empty(), "visual no pacote")
	_check(e.rename("Nome Passageiro", "Ventania") == "" and e.set_values({"age": 25}) == "", "mais mudanças")
	e.reset()
	_check(e.shown() == plain and f.nickname == nick and not e.touched() and _row(key).is_empty(), "Voltar ao original: %s “%s” %s" % [e.shown(), f.nickname, _row(key)])
	_check(ModPacks._look_mark(f.look) == look, "o visual de nascença volta")
	AthleteEdit.undo(e.trail)
	_check(e.shown() == "Nome Passageiro", "e dá para desfazer o original")
	e.reset()


func _files(w: GameWorld, people: Array) -> void:
	var a: Fighter = people[5]
	var b: Fighter = people[9]
	var hits := AthleteEdit.by_file(w, PackedStringArray(["/x/%s.jpg" % a.display_name(), "/x/%s (2).PNG" % b.display_name().replace(" ", "_"), "/x/ninguem.png"]))
	_check(hits.size() == 2 and hits.values() == [a, b], "fotos achadas pelo nome do arquivo %s" % [hits])


## O nome novo aparece no que já estava escrito, e um save fechado no meio termina ao abrir.
func _text(w: GameWorld, f: Fighter) -> void:
	var old := f.display_name()
	w.news.push_front({"week": 0, "text": old + " venceu por nocaute.", "kind": "luta"})
	var e := AthleteEdit.of(w, f)
	e.rename("Bira Relâmpago", f.nickname)
	var d := w.to_dict()
	AthleteEdit.settle(d)
	_check(JSON.stringify(d.news[0]).contains("Bira Relâmpago"), "o save fecha com o nome novo na notícia")
	AthleteEdit.finish(w)
	_check(String(w.news[0].text).begins_with("Bira Relâmpago"), "a notícia usa o nome novo: " + String(w.news[0].text))
	_arms = f.reach_cm
	_check(e.set_values({"reach_cm": _arms + 3, "base": "judo"}) == "", "envergadura e estilo")
	e.photo(_image(600))
	e.close()


## Outra carreira do mundo fictício já nasce com o que foi escrito.
func _next(people: Array) -> void:
	var f: Fighter = people[20]
	WorldEditorBase.invalidate()
	var w := _world(false)
	var g := _same(w, f)
	_check(g != null, "o atleta existe na outra carreira")
	if g == null:
		return
	var e := AthleteEdit.of(w, g)
	_check(e.shown() == "Bira Relâmpago" and g.reach_cm == _arms + 3 and g.base == "judo" and e.has_photo(), "nasce editado: %s %d %s foto %s" % [e.shown(), g.reach_cm, g.base, e.has_photo()])
	_check(e.touched(), "e dá para voltar ao original")
	# Uma edição antiga do Editor não passa por cima do pacote.
	var old := preload("res://scripts/systems/world_editor_index.gd")._past_pack(g, {"edit": {"first": "Velho", "reach_cm": 150, "maos": 12.0}})
	_check(old.edit == {"maos": 12.0}, "a edição antiga cede ao pacote %s" % old)
	e.reset()
	_check(not e.touched() and g.reach_cm == _arms and not e.has_photo(), "original na outra carreira: %s %d" % [e.shown(), g.reach_cm])
	# Só nesta carreira: nada vai para o pacote.
	AppSettings.edit_everywhere = false
	_check(e.rename("Só Aqui", "") == "" and e.photo(_image(500)) == "" and _row(e.key()).is_empty() and e.has_photo(), "ligado só nesta carreira")
	AppSettings.edit_everywhere = true
	_check(e.share() == "" and String(_row(e.key()).get("nome", "")) == "Só Aqui" and _row(e.key()).has("foto") and e.has_photo(), "ligar depois leva tudo ao pacote")
	e.reset()


func _real() -> void:
	WorldEditorBase.invalidate()
	var w := _world(true)
	var f: Fighter = w.fighters.values().filter(func(o: Fighter) -> bool: return not o.retired and RealPhotos.eligible(o, w))[0]
	var e := AthleteEdit.of(w, f)
	var plain := e.shown()
	_check(not e.travels(), "no Mundo real vale só na carreira")
	_check(e.rename("Fulano de Tal", "Teste") == "" and e.photo(_image(640)) == "" and e.has_photo(), "nome e foto no Mundo real")
	_check(e.set_values({"cardio": 33}) == "", "atributo no Mundo real")
	while not e.trail.is_empty():
		AthleteEdit.undo(e.trail)
	_check(e.shown() == plain and not e.has_photo() and not e.touched(), "Desfazer no Mundo real: %s foto %s" % [e.shown(), e.has_photo()])
	e.rename("Fulano de Tal", "Teste")
	e.photo(_image(640))
	e.reset()
	_check(e.shown() == plain and not e.touched(), "original no Mundo real")
