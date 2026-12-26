class_name AguaTexturas
extends RefCounted
## Carrega PNGs direto do pacote com mipmaps (as texturas do mar não passam pela compressão de vídeo).

static var _c := {}


static func mar(nome: String) -> Texture2D:
	return de("res://agua/dados/%s.png.bin" % nome)


static func de(caminho: String, normal := false) -> Texture2D:
	if _c.has(caminho):
		return _c[caminho]
	var im := Image.new()
	var b := FileAccess.get_file_as_bytes(caminho)
	var er := im.load_jpg_from_buffer(b) if caminho.contains(".jpg") else im.load_png_from_buffer(b)
	if er != OK:
		push_error("textura " + caminho)
		return null
	im.generate_mipmaps(normal)
	var t := ImageTexture.create_from_image(im)
	_c[caminho] = t
	return t


## PNG com fatias quadradas empilhadas -> textura 3D com mipmaps.
static func volume(nome: String) -> Texture3D:
	var chave := "3d:" + nome
	if _c.has(chave):
		return _c[chave]
	var im := Image.new()
	if im.load_png_from_buffer(FileAccess.get_file_as_bytes("res://agua/dados/%s.png.bin" % nome)) != OK:
		push_error("volume " + nome)
		return null
	var n := im.get_width()
	var fat: Array[Image] = []
	for z in im.get_height() / n:
		fat.append(im.get_region(Rect2i(0, z * n, n, n)))
	var todas: Array[Image] = fat.duplicate()
	var atual := fat
	var lado := n
	while lado > 1:
		# média de duas fatias por nível: mipmap de verdade nas três direções
		lado = maxi(lado / 2, 1)
		var prox: Array[Image] = []
		for z in maxi(atual.size() / 2, 1):
			var a := atual[mini(z * 2, atual.size() - 1)].duplicate() as Image
			var b := atual[mini(z * 2 + 1, atual.size() - 1)].duplicate() as Image
			a.resize(lado, lado, Image.INTERPOLATE_BILINEAR)
			b.resize(lado, lado, Image.INTERPOLATE_BILINEAR)
			var da := a.get_data(); var db := b.get_data()
			for i in da.size():
				da[i] = (da[i] + db[i]) >> 1
			prox.append(Image.create_from_data(lado, lado, false, a.get_format(), da))
		todas.append_array(prox)
		atual = prox
	var t := ImageTexture3D.new()
	t.create(fat[0].get_format(), n, n, fat.size(), true, todas)
	_c[chave] = t
	return t
