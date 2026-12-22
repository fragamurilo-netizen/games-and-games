class_name PortraitStandard
extends RefCounted
## O padrão único do retrato (3.35.0). Toda foto passa por aqui antes de virar retrato, venha
## de onde vier: UFC, PFL, ONE, ESPN, Sherdog, Wikipédia, banco de imagens ou galeria do celular.
## Os retratos desenhados pelo jogo seguem as mesmas medidas (constantes abaixo).
##
## O modelo é o retrato do Carlos Ulberg escolhido pelo Murilo (17/12/2026): cabeça grande,
## cabelo quase encostando no alto, ombros só no pé do quadro. A régua é o rosto, não a
## silhueta nem o tamanho da foto. Em fração do lado do quadro:
##   - topo do cabelo perto de 0,05;
##   - linha dos olhos em 0,37 (EYE_Y);
##   - queixo em 0,72 (CHIN_Y);
##   - centro do rosto no meio (FACE_CX);
##   - abaixo do queixo, pescoço e o começo dos ombros.
## Por dentro, a medida é a caixa do rosto (testa ao queixo, de orelha a orelha), FACE_H do lado,
## com o topo em FACE_TOP. Os olhos ficam a 0,39 da caixa e o queixo a 1,09.
## Quadrado de SIDE px. Fundo: recorte transparente fica transparente; fundo liso (estúdio claro
## ou escuro) é removido; fundo de cena (foto comum) fica, com a mesma borda esfumada em todas.
## Se a foto original não cobre o quadro todo, a sobra fica transparente e esfumada, sem
## esticar nem cortar a cabeça.

const SIDE := 512
## Altura do rosto em fração do lado do quadro.
const FACE_H := 0.5
## Topo da caixa do rosto em fração do lado do quadro.
const FACE_TOP := 0.175
## Centro horizontal do rosto.
const FACE_CX := 0.5
## Onde ficam os olhos e o queixo (consequência das duas medidas acima; para o retrato desenhado).
const EYE_Y := 0.37
const CHIN_Y := 0.72
## Sobe quando a régua muda. Fotos guardadas no aparelho com versão menor são refeitas.
const VERSION := 2
## Quanto o quadro pode andar para não sair da foto (fração do lado).
const SHIFT := 0.03
## Foto com fundo que não cobre o quadro pode aproximar até isto, para não abrir faixa vazia.
const ZOOM := 0.8
## Abaixo disso a foto já está no padrão e não é reamostrada.
const TOLERANCE := 0.03
## Esfumado da foto com fundo: pé do quadro e laterais (fração do lado).
const FADE_BOTTOM := 0.22
const FADE_SIDE := 0.05


## Onde fica o rosto, na posição e no tamanho em que o padrão o coloca, para um quadro de `side`.
static func face_box(side: float = SIDE) -> Rect2:
	var fh := side * FACE_H
	return Rect2(side * FACE_CX - fh * 0.5, side * FACE_TOP, fh, fh)


## O rosto principal da foto, ou Rect2() se não achar. Recorte transparente é medido sobre
## cinza e só no alto da silhueta (corpo inteiro tem o rosto pequeno demais para o detector).
## Sem rosto de frente, a silhueta estima a cabeça.
static func measure(img: Image) -> Dictionary:
	if img == null or img.is_empty():
		return {}
	var work := img
	if work.is_compressed():
		work = img.duplicate()
		work.decompress()
	if work.get_format() != Image.FORMAT_RGBA8:
		work = work.duplicate()
		work.convert(Image.FORMAT_RGBA8)
	var alpha := work.detect_alpha() != Image.ALPHA_NONE
	var region := Rect2i(Vector2i.ZERO, work.get_size())
	if alpha:
		var used := work.get_used_rect()
		if used.size.x < 16 or used.size.y < 16:
			return {}
		region = Rect2i(used.position, Vector2i(used.size.x, mini(used.size.y, roundi(used.size.x * 1.3))))
	var probe := work.get_region(region)
	if alpha:
		var gray := Image.create(probe.get_width(), probe.get_height(), false, Image.FORMAT_RGBA8)
		gray.fill(Color(0.5, 0.5, 0.5, 1.0))
		gray.blend_rect(probe, Rect2i(Vector2i.ZERO, probe.get_size()), Vector2i.ZERO)
		probe = gray
	# 3.45: retrato tem rosto grande; procurar primeiro só janelas grandes é ~3x mais rápido (as
	# janelas pequenas são quase todo o custo). Sem rosto grande, procura os pequenos.
	var faces := FaceFinder.find(probe, 0.2)
	if faces.is_empty():
		faces = FaceFinder.find(probe, 0.1)
	for f: Dictionary in faces:
		var r: Rect2 = f.rect
		# Num recorte, o rosto está no alto da silhueta. Rosto no meio do peito é estampa.
		if alpha and r.position.y > probe.get_height() * 0.6:
			continue
		r = _refine(probe, r)
		return {"face": Rect2(r.position + Vector2(region.position), r.size), "how": "rosto"}
	if alpha:
		var head := _head(work)
		if head.size.x > 0.0:
			return {"face": head, "how": "silhueta"}
	return {}


## A caixa do detector varia uns 8% de foto para foto. Os pontos do rosto (FacePoints) dão
## réguas mais firmes: distância entre os cantos dos olhos, olhos ao queixo e testa ao queixo.
## O tamanho é a mediana das quatro (caixa incluída) e a altura vem da linha dos olhos.
## Proporções médias da caixa, medidas nas fotos de teste: olhos a 0,39, cantos dos olhos a
## 0,49 de distância, olhos ao queixo 0,70, testa ao queixo 0,99.
static func _refine(img: Image, box: Rect2) -> Rect2:
	var p := FacePoints.fit(img, box)
	if p.size() < FacePoints.COUNT:
		return box
	var eye := (p[FacePoints.I[468]] + p[FacePoints.I[473]]) * 0.5
	if not box.grow(box.size.x * 0.1).has_point(eye):
		return box
	var chin := p[FacePoints.I[152]]
	var top := p[FacePoints.I[10]]
	var sizes: Array[float] = [box.size.y, p[FacePoints.I[33]].distance_to(p[FacePoints.I[263]]) / 0.49,
		(chin.y - eye.y) / 0.70, (chin.y - top.y) / 0.99]
	sizes.sort()
	var size := (sizes[1] + sizes[2]) * 0.5
	if size < box.size.y * 0.75 or size > box.size.y * 1.3:
		return box
	return Rect2(eye.x - size * 0.5, eye.y - size * 0.39, size, size)


## Estimativa do rosto pela silhueta de um recorte: largura da cabeça no alto e o topo do cabelo.
## A proporção (rosto 1,14 da largura medida no alto da cabeça, topo do rosto 0,27 dela abaixo do
## cabelo) foi medida
## nos recortes em que o detector acha o rosto.
static func _head(img: Image) -> Rect2:
	var used := img.get_used_rect()
	var ref := mini(used.size.y, used.size.x * 3)
	var centers: Array[int] = []
	var widths: Array[int] = []
	for pct: int in [6, 8, 10, 12, 14]:
		var span := RealPhotos._span(img, used, used.position.y + ref * pct / 100)
		if span.y >= used.size.x / 12:
			centers.append(span.x)
			widths.append(span.y)
	if centers.size() < 3:
		return Rect2()
	centers.sort()
	widths.sort()
	var hw := float(widths[widths.size() / 2])
	var cx := float(centers[centers.size() / 2])
	var fw := hw * HEAD_FACE
	return Rect2(cx - fw * 0.5, used.position.y + hw * HEAD_TOP, fw, fw)

const HEAD_FACE := 1.14
const HEAD_TOP := 0.27


## O quadro do padrão em volta do rosto, em coordenadas da foto. Pode passar das bordas.
## Recorte transparente fica sempre na régua (sobra transparente não aparece). Foto com fundo
## aproxima um pouco e anda um pouco para não abrir faixa vazia; além disso, a sobra é esfumada.
static func frame_for(face: Rect2, size: Vector2i, opaque := false) -> Rect2:
	var side := face.size.y / FACE_H
	if opaque:
		var fit := float(mini(size.x, size.y))
		if side > fit:
			side = maxf(fit, side * ZOOM)
	var x := face.get_center().x - side * FACE_CX
	var y := face.position.y - side * FACE_TOP
	if opaque:
		var room := side * SHIFT
		if x < 0.0 and x > -room:
			x = 0.0
		elif x + side > size.x and x + side - size.x < room:
			x = maxf(0.0, size.x - side)
		if y < 0.0 and y > -room:
			y = 0.0
		elif y + side > size.y and y + side - size.y < room:
			y = maxf(0.0, size.y - side)
	return Rect2(x, y, side, side)


## Quadro do padrão que cabe inteiro na foto (para a tela de ajuste manual começar nele).
static func square_in(img: Image) -> Rect2i:
	var w := img.get_width()
	var h := img.get_height()
	var m := measure(img)
	if m.is_empty():
		return RealPhotos.framing(img)
	var box := frame_for(m.face, img.get_size(), img.detect_alpha() == Image.ALPHA_NONE)
	var side := mini(roundi(box.size.x), mini(w, h))
	var c := box.get_center()
	var x := clampi(roundi(c.x - side * 0.5), 0, w - side)
	var y := clampi(roundi(box.position.y + (box.size.y - side) * FACE_TOP), 0, h - side)
	return Rect2i(x, y, side, side)


## A foto no padrão: quadrado SIDE, rosto no lugar, fundo tratado. Sem rosto nem silhueta,
## cai no enquadramento antigo (quadrado no alto da foto).
static func apply(src: Image) -> Image:
	if src == null or src.is_empty():
		return src
	# Imagem que acabou de sair daqui (a tela normaliza e depois grava) não é refeita.
	_lock.lock()
	var known := _made.has(src.get_instance_id())
	_lock.unlock()
	if known:
		return src
	var out := _apply(src)
	_lock.lock()
	_made.append(out.get_instance_id())
	if _made.size() > 32:
		_made.pop_front()
	_lock.unlock()
	return out

## Tirar o fundo de cena (AppSettings.photo_cutout). Lido sem trava: só muda nas Opções.
static var cut_scenes := true
## Roda na thread dos retratos e na principal.
static var _made: Array[int] = []
static var _lock := Mutex.new()


static func _apply(src: Image) -> Image:
	var img := src
	if img.get_format() != Image.FORMAT_RGBA8:
		img = src.duplicate()
		img.convert(Image.FORMAT_RGBA8)
	if img.detect_alpha() == Image.ALPHA_NONE:
		img = plain_cutout(img)
	var m := measure(img)
	# 3.45: foto de cena (fundo que não é liso) perde o fundo, com o rosto achado como semente.
	if cut_scenes and not m.is_empty() and m.how == "rosto" and img.detect_alpha() == Image.ALPHA_NONE:
		img = BackgroundCut.cut(img, m.face)
	if m.is_empty():
		if src.get_width() == SIDE and src.get_height() == SIDE:
			return src
		return RealPhotos.crop(img)
	var box := frame_for(m.face, img.get_size(), img.detect_alpha() == Image.ALPHA_NONE)
	var k := float(SIDE) / box.size.x
	if img.get_width() == SIDE and img.get_height() == SIDE and absf(k - 1.0) < TOLERANCE \
			and absf(box.position.x) < SIDE * TOLERANCE and absf(box.position.y) < SIDE * TOLERANCE:
		return img
	var inside := Rect2i(box.intersection(Rect2(Vector2.ZERO, img.get_size())))
	if inside.size.x < 4 or inside.size.y < 4:
		return RealPhotos.crop(img)
	var cut := img.get_region(inside)
	if cut.detect_alpha() != Image.ALPHA_NONE:
		cut.fix_alpha_edges()
	var dw := maxi(1, roundi(inside.size.x * k))
	var dh := maxi(1, roundi(inside.size.y * k))
	cut.resize(dw, dh, Image.INTERPOLATE_LANCZOS)
	var at := Vector2i(roundi((inside.position.x - box.position.x) * k), roundi((inside.position.y - box.position.y) * k))
	var out := Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	out.blit_rect(cut, Rect2i(Vector2i.ZERO, cut.get_size()), at)
	_fade(out, Rect2i(at, cut.get_size()), cut.detect_alpha() == Image.ALPHA_NONE)
	return out


## Bordas: foto com fundo some aos poucos no pé e nos lados; qualquer foto que termina dentro do
## quadro (a original não cobria tudo) some aos poucos nessa borda, em vez de um corte seco.
static func _fade(img: Image, content: Rect2i, scene: bool) -> void:
	var s := float(SIDE)
	var edge := s * FADE_SIDE
	var foot := s * FADE_BOTTOM
	var left := float(content.position.x)
	var right := float(content.end.x)
	var top := float(content.position.y)
	var bottom := float(content.end.y)
	var open_left := left > 0.5
	var open_right := right < s - 0.5
	var open_top := top > 0.5
	var open_bottom := bottom < s - 0.5
	if not scene and not open_left and not open_right and not open_top and not open_bottom:
		return
	for y in range(maxi(0, content.position.y), mini(SIDE, content.end.y)):
		var fy := 1.0
		if scene or open_bottom:
			fy = clampf((bottom - float(y)) / foot, 0.0, 1.0)
		if open_top:
			fy = minf(fy, clampf((float(y) - top) / edge, 0.0, 1.0))
		for x in range(maxi(0, content.position.x), mini(SIDE, content.end.x)):
			var fx := 1.0
			if scene or open_left:
				fx = clampf((float(x) - left) / edge, 0.0, 1.0)
			if scene or open_right:
				fx = minf(fx, clampf((right - 1.0 - float(x)) / edge, 0.0, 1.0))
			var a := fx * fy
			if a < 1.0:
				var c := img.get_pixel(x, y)
				c.a *= a * a * (3.0 - 2.0 * a)
				img.set_pixel(x, y, c)


## Fundo liso de estúdio, claro ou escuro (ONE, ESPN, fotos de pesagem): some, e a foto vira
## recorte como as do UFC. Só quando os dois lados concordam no tom; percorre das bordas
## para dentro, o que preserva olhos, tinta e roupa. Fundo de cena volta igual.
static func plain_cutout(src: Image) -> Image:
	if src.detect_alpha() != Image.ALPHA_NONE or mini(src.get_width(), src.get_height()) < 96:
		return src
	var w := src.get_width()
	var h := src.get_height()
	var bg := src.get_pixel(1, int(h * 0.15))
	# Fundo colorido (parede, bandeira, octógono) não é estúdio.
	if bg.v - minf(bg.r, minf(bg.g, bg.b)) > 0.06:
		return src
	for edge: int in [1, w - 2]:
		for level: float in [0.02, 0.15, 0.27, 0.38]:
			if RealPhotos._difference(src.get_pixel(edge, int(h * level)), bg) > 0.037:
				return src
	var tol := 0.039
	var img := src.duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	var clear := Color(0, 0, 0, 0)
	for y in h:
		var left := 0
		var right := w - 1
		while left + 3 < w and RealPhotos._difference(img.get_pixel(left + 3, y), bg) < tol:
			left += 4
		while left < w and RealPhotos._difference(img.get_pixel(left, y), bg) < tol:
			left += 1
		if left > 0:
			img.fill_rect(Rect2i(0, y, left, 1), clear)
		if left >= w:
			continue
		while right - 3 > left and RealPhotos._difference(img.get_pixel(right - 3, y), bg) < tol:
			right -= 4
		while right > left and RealPhotos._difference(img.get_pixel(right, y), bg) < tol:
			right -= 1
		if right + 1 < w:
			img.fill_rect(Rect2i(right + 1, y, w - right - 1, 1), clear)
		if right - left > 6:
			for i in 3:
				for x: int in [left + i, right - i]:
					var c := img.get_pixel(x, y)
					c.a = maxf(smoothstep(0.037, 0.146, RealPhotos._difference(c, bg)), (i + 1) * 0.25)
					img.set_pixel(x, y, c)
	var used := img.get_used_rect()
	if used.size.y < h * 0.59 or used.size.x < w * 0.24:
		return src
	return img
