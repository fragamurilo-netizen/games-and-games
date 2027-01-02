class_name SongPicker
extends VBoxContainer
## Folha da música de entrada: ouvir a atual, procurar outra, usar um MP3 do aparelho ou voltar à
## original. Vale para o atleta em todas as carreiras.

var _f: Fighter
## Sem atleta (a noite da Oficina): a música da vez, e `done` recebe a escolhida.
var _now: Array = []
var _done: Callable
var _edit: LineEdit
var _rows: VBoxContainer
var _note: Label
var _want := {}


static func open(f: Fighter, done: Callable) -> void:
	_show(f, [], done)


## Escolhe uma música sem gravar nada: `done` recebe [música, artista, faixa, bpm], ou [] para deixar a do atleta.
static func ask(now: Array, done: Callable) -> void:
	_show(null, now, done)


static func _show(f: Fighter, now: Array, done: Callable) -> void:
	var s := SongPicker.new()
	s._f = f
	s._now = now
	s._done = done
	s.custom_minimum_size.x = 540
	s.add_theme_constant_override(&"separation", UITokens.S3)
	s._build()
	UIManager.show_modal(s, true)


func _build() -> void:
	UIKit.clear(self)
	add_child(UIKit.label("Música de entrada", "Section"))
	if _f != null:
		var now: Dictionary = Signature.night(_f)["music"]
		add_child(_row([now["song"], now["artist"], now["id"], now["bpm"], now["file"]], false))
	elif not _now.is_empty():
		add_child(_row(_now, false))
	var bar := UIKit.hbox(UITokens.S2)
	_edit = LineEdit.new()
	_edit.placeholder_text = I18n.t("Música ou artista")
	_edit.custom_minimum_size.y = UITokens.H_BUTTON
	_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_edit.text_submitted.connect(func(_t: String): _search())
	bar.add_child(_edit)
	bar.add_child(UIKit.icon_button("search", _search, I18n.t("Procurar")))
	bar.visible = not Edition.store
	add_child(bar)
	_note = UIKit.label("", "Muted", true)
	_note.visible = false
	add_child(_note)
	_rows = UIKit.vbox(UITokens.S2)
	add_child(_rows)
	if _f == null:
		if not _now.is_empty():
			add_child(UIKit.button("Deixar a do atleta", "", func(): _apply([])))
		return
	add_child(UIKit.button("Usar MP3 do aparelho", "", _open_file))
	if EntranceMusic.chosen(_f) or NightDesign.of(_f).has("musica"):
		add_child(UIKit.button("Voltar à música original", "", func(): _apply([])))


func _row(item: Array, pick: bool) -> Control:
	var h := UIKit.hbox(UITokens.S2)
	h.add_child(UIKit.icon_button("play", func(): _listen(item), I18n.t("Ouvir")))
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for line: Array in [[item[0], "H3"], [item[1], "Muted"]]:
		if String(line[0]) != "":
			var l := UIKit.label(String(line[0]), String(line[1]))
			l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			l.clip_text = true
			v.add_child(l)
	h.add_child(v)
	if pick:
		h.add_child(UIKit.icon_button("check", func(): _apply(item), I18n.t("Usar esta")))
	return h


func _say(text: String) -> void:
	_note.text = I18n.t(text)
	_note.visible = text != ""


func _search() -> void:
	var text := _edit.text.strip_edges()
	if text.length() < 2:
		return
	UIKit.clear(_rows)
	_say("Procurando…")
	EntranceMusic.search(text, func(found: Array):
		if not is_inside_tree():
			return
		_say("" if not found.is_empty() else "Nada encontrado. Confira o nome ou a internet.")
		UIKit.clear(_rows)
		for it: Array in found.slice(0, 6):
			_rows.add_child(_row(it, true)))


func _listen(item: Array) -> void:
	_want = {"song": item[0], "id": int(item[2]), "file": String(item[4]) if item.size() > 4 else ""}
	if int(_want["id"]) == 0 and String(_want["file"]) == "":
		_say("Esta música não tem trecho disponível. Na entrada toca a faixa do jogo.")
		return
	EntranceMusic.prepare(_want)
	set_process(true)


func _process(_dt: float) -> void:
	if _want.is_empty():
		return
	var clip := EntranceMusic.clip(_want)
	if clip != null:
		Sfx.music_stream(clip, "ouvir:%s" % str(_want), 0.2)
		_want = {}


func _exit_tree() -> void:
	Sfx.music("tema")


func _apply(item: Array) -> void:
	if _f == null:
		UIManager.close_modal()
		_done.call(item.slice(0, 4))
		return
	NightDesign.forget(_f, "musica")
	EntranceMusic.choose(_f, item)
	_finish()


func _finish() -> void:
	UIManager.close_modal()
	if _done.is_valid():
		_done.call()


func _picked(path: String) -> void:
	NightDesign.forget(_f, "musica")
	var err := EntranceMusic.import_file(_f, path)
	if err == "":
		_finish()
	else:
		_say(err)


func _open_file() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var rc := DisplayServer.file_dialog_show(I18n.t("Música de entrada"), "", "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
			PackedStringArray(["*.mp3;MP3;audio/mpeg"]), func(ok: bool, paths: PackedStringArray, _index: int):
				if ok and not paths.is_empty():
					_picked.call_deferred(paths[0]))
		if rc == OK:
			return
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = PackedStringArray(["*.mp3 ; MP3"])
	dialog.file_selected.connect(_picked)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free())
	add_child(dialog)
	dialog.popup_centered_ratio(0.9)
