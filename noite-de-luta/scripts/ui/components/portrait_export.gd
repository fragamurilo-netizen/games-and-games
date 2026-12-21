extends RefCounted
## No Android, a imagem entra na galeria antes de trocar de app. Só o jogador a anexa
## no Gemini. O jogo não envia o arquivo nem dados da carreira a terceiros.
const URL := "https://gemini.google.com/app"
const PROMPT := """Use a imagem anexada como referência de identidade. Produza um único retrato fotográfico de estúdio para o perfil de um atleta de MMA, com o enquadramento das fichas do UFC. Se a referência for um desenho, traduza os traços para anatomia humana plausível. Preserve o formato do rosto, distância entre os olhos, nariz, mandíbula, idade aparente, tom de pele, cabelo, barba, assimetrias e tatuagens visíveis. Não embeleze nem invente marcas.

Câmera na altura dos olhos, lente de retrato de 85 mm, atleta de frente, olhar direto, expressão neutra, boca fechada. Cabeça inteira com 6% de margem acima do cabelo, olhos no terço superior, pescoço, ombros e parte superior do peito com traje esportivo neutro. Luz principal suave ligeiramente acima da câmera, preenchimento discreto e recorte lateral sutil. Pele com poros e pequenas variações naturais, fios individuais, sombras reais e reflexos discretos nos olhos. Cor neutra, sem filtro de beleza, pele de plástico, HDR exagerado, ilustração, letras, logos ou cinturão. Entregue uma foto quadrada em alta resolução, fundo transparente se possível ou cinza claro uniforme, sem moldura."""


static func copy_prompt() -> void:
	DisplayServer.clipboard_set(PROMPT)
	UIManager.toast(I18n.t("Prompt copiado."))


static func open() -> void:
	if OS.shell_open(URL) != OK:
		UIManager.toast(I18n.t("Abra gemini.google.com no navegador."))


static func menu(w: GameWorld, f: Fighter) -> void:
	var opts := [{"text":"Copiar prompt", "style":"GhostButton", "cb":copy_prompt}]
	var spec := Portraits.spec_of(w, f)
	var available := not bool(spec.get("photo_only", false)) or spec.has("photo")
	var hint := "Anexe o PNG no Gemini e cole o prompt. Depois, volte a Foto e escolha o resultado na galeria."
	if available:
		opts.push_front({"text":"Salvar retrato em PNG", "style":"GhostButton", "cb":save.bind(f,spec,false)})
		opts.push_front({"text":"Abrir Gemini", "style":"PrimaryButton", "cb":save.bind(f,spec,true)})
		hint = "Abrir o Gemini salva o retrato e copia o prompt. Anexe o PNG, cole o texto e depois escolha a nova foto na galeria."
	else:
		hint = "Sem retrato disponível. Escolha uma foto na galeria antes de exportar."
		opts.push_front({"text":"Abrir Gemini sem foto", "style":"GhostButton", "cb":open})
	opts.append({"text":"Voltar"})
	UIManager.dialog("Gemini · " + f.short_name(), hint, opts)


static func png(spec: Dictionary) -> PackedByteArray:
	var key := Portraits.want(spec, 512)
	if key == Portraits.SILHOUETTE_KEY:
		return PackedByteArray()
	var tree := Engine.get_main_loop() as SceneTree
	var deadline := Time.get_ticks_msec() + 15000
	while Portraits.texture(key) == null and Time.get_ticks_msec() < deadline:
		await tree.process_frame
	var texture := Portraits.texture(key)
	if texture == null or texture == Portraits.SILHOUETTE:
		return PackedByteArray()
	var image := texture.get_image()
	if image == null or image.is_empty():
		return PackedByteArray()
	return image.save_png_to_buffer()


## Android 10+ permite publicar mídia criada pelo próprio app sem acesso
## amplo ao armazenamento. Uma gravação incompleta nunca entra na galeria.
static func _gallery(file: String, data: PackedByteArray) -> bool:
	if not Engine.has_singleton("AndroidRuntime") or not Engine.has_singleton("JavaClassWrapper"):
		return false
	var runtime = Engine.get_singleton("AndroidRuntime")
	var java = Engine.get_singleton("JavaClassWrapper")
	var version = java.wrap("android.os.Build$VERSION")
	if version == null or int(version.SDK_INT) < 29:
		return false
	var activity = runtime.getActivity()
	if activity == null:
		return false
	var resolver = activity.getContentResolver()
	var images = java.wrap("android.provider.MediaStore$Images$Media")
	var values = java.wrap("android.content.ContentValues")
	if resolver == null or images == null or values == null:
		return false
	var row = values.ContentValues()
	row.put("_display_name", file)
	row.put("mime_type", "image/png")
	row.put("relative_path", "Pictures/CagePulse")
	row.put("is_pending", "1")
	var collection = images.getContentUri("external_primary")
	if collection == null:
		return false
	var uri = resolver.insert(collection, row)
	if uri == null:
		return false
	var stream = resolver.openOutputStream(uri)
	var written := false
	if stream != null:
		stream.write(data)
		written = java.get_exception() == null
		stream.close()
		written = written and java.get_exception() == null
	if written:
		row.clear()
		row.put("is_pending", "0")
		var changed = resolver.update(uri, row, "", PackedStringArray())
		if changed == 1:
			return true
	resolver.delete(uri, "", PackedStringArray())
	return false


static func save(f: Fighter, spec: Dictionary, launch: bool) -> void:
	UIManager.toast(I18n.t("Preparando retrato…"))
	var data := await png(spec)
	if data.is_empty():
		UIManager.toast(I18n.t("Retrato indisponível. Tente novamente."), UIColors.RED)
		return
	var file := "CagePulse-%s-%d.png" % [f.display_name().validate_filename().replace(" ","-"),Time.get_unix_time_from_system()]
	if OS.get_name() == "Android" and _gallery(file, data):
		_saved("Imagens/CagePulse/" + file, launch)
		return
	# Android antigo ou galeria indisponível. O seletor nativo mantém a
	# escolha do local e só abre o navegador depois de confirmar o PNG.
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var err := DisplayServer.file_dialog_show(I18n.t("Salvar retrato"),Moment.fallback_dir(),file,false,
			DisplayServer.FILE_DIALOG_MODE_SAVE_FILE, PackedStringArray(["*.png ; PNG"]),
			func(ok: bool, paths: PackedStringArray, _filter: int):
				if ok and not paths.is_empty():
					finish.call_deferred(paths[0],data,launch))
		if err == OK:
			return
	DirAccess.make_dir_recursive_absolute(Moment.fallback_dir())
	finish(Moment.fallback_dir().path_join(file),data,launch)


static func finish(path: String, data: PackedByteArray, launch: bool) -> void:
	if not Moment._write(path,data):
		UIManager.toast(I18n.t("Não foi possível salvar o PNG."),UIColors.RED)
		return
	_saved(path, launch)


static func _saved(path: String, launch: bool) -> void:
	if launch:
		copy_prompt()
		open()
	else:
		UIManager.toast(I18n.t("Retrato salvo · %s") % path, UIColors.GREEN)
