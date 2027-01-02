class_name Portrait
extends Control
## Retrato leve: a imagem guardada pelo PortraitCache (autoload `Portraits`) sobre um fundo em
## degradê com cantos arredondados, tudo num quadrilátero só. Enquanto a imagem não chega aparece
## a silhueta; quando chega, ela surge por cima.
##
## `tone` é a cor do fundo (a do corner na luta, a da equipe, dourado para o campeão). Com
## `cutout` não há fundo: só o lutador recortado, sumindo na base (cartazes e cabeçalhos).

## O cache compartilha a mesma foto entre carreiras. Só a ficha ampliada
## pede a pose opcional. Uma substituição não altera a escolha de desenho.
static func request_photos(tree: SceneTree, f: Fighter = null, key := "") -> void:
	if RealPhotoFetcher.running():
		PhotoProgress.open(RealPhotoFetcher.current)
		return
	if f == null and key == "":
		var pending := 0
		for row: Array in RealPhotos.wanted():
			if not FileAccess.file_exists(RealPhotos.path_for(row[0], row[1])):
				pending += 1
		if pending == 0:
			UIManager.toast(I18n.t("Todas as fotos já estão no aparelho."))
			return
		UIManager.confirm(I18n.t("Baixar %d retratos?") % pending,
			I18n.t("A busca usa internet e continua ao sair da tela. Fotos salvas são mantidas."),
			I18n.t("Baixar"), _download.bind(tree, []))
		return
	var record := []
	if f != null:
		if not RealPhotos.eligible(f, GameManager.world):
			return
		key = RealPhotos.slug(f.first, f.last)
		record = [f.first, f.last, String(RealWorld.entry_of(f).get("ufc", key))]
	else:
		for row: Array in RealPhotos.wanted():
			if RealPhotos.slug(row[0], row[1]) == key:
				record = row
				break
		if record.is_empty() and RealPhotos.official_source(key) != "":
			record = [key, "", key]
	if key == "" or record.is_empty():
		UIManager.toast(I18n.t("Atleta sem ficha de origem."))
		return
	if FileAccess.file_exists(RealPhotos.path_for(key, "")):
		UIManager.confirm(I18n.t("Substituir o retrato salvo?"), I18n.t("A foto atual só será trocada se a busca encontrar outra imagem."),
			I18n.t("Substituir"), _download.bind(tree, [record]))
	else:
		_download(tree, [record])


## Busca só os atletas da seleção, mesmo quando a lista tem várias páginas.
static func add_group_button(row: Container, w: GameWorld, fighters: Array) -> void:
	if not fighters.any(func(f: Fighter): return RealPhotos.eligible(f, w)):
		return
	var btn := UIKit.button("Fotos", "TextButton", _ask_group.bind(row, w, fighters), "down")
	btn.accessibility_name = I18n.t("Baixar fotos que faltam nesta seleção")
	row.add_child(btn)


static func missing_group(w: GameWorld, fighters: Array) -> Array:
	var missing := {}
	for f: Fighter in fighters:
		if not RealPhotos.eligible(f, w):
			continue
		var key := RealPhotos.slug(f.first, f.last)
		if key.is_empty() or missing.has(key) or FileAccess.file_exists(RealPhotos.path_for(f.first, f.last)):
			continue
		missing[key] = [f.first, f.last, String(RealWorld.entry_of(f).get("ufc", key))]
	return missing.values()


static func _ask_group(row: Container, w: GameWorld, fighters: Array) -> void:
	if RealPhotoFetcher.running():
		PhotoProgress.open(RealPhotoFetcher.current)
		return
	var missing := missing_group(w, fighters)
	if missing.is_empty():
		UIManager.toast(I18n.t("Todas as fotos disponíveis já estão no aparelho."))
		return
	UIManager.confirm(I18n.t("Baixar %d retratos?") % missing.size(),
		I18n.t("A busca usa internet e mantém as fotos salvas."),
		I18n.t("Baixar"), _download.bind(row.get_tree(), missing))


static func _download(tree: SceneTree, selected: Array) -> void:
	if RealPhotoFetcher.running():
		UIManager.toast(I18n.t("Já há fotos baixando. Espere terminar."))
		return
	var job := RealPhotoFetcher.start(tree, false, selected)
	if selected.size() != 1:
		PhotoProgress.open(job)
		return
	UIManager.toast(I18n.t("Baixando a foto..."))
	job.finished.connect(func(ok: int, _total: int, _missing: Array):
		var result := I18n.t("Retrato salvo no aparelho.") if ok > 0 else I18n.t("Não foi possível baixar a foto.")
		UIManager.toast(result, UIColors.GREEN if ok > 0 else UIColors.MUTED))


## Convidado do diretório sem Fighter na carreira. Nunca gera uma
## identidade fictícia para preencher uma foto ausente ou ilegível.
static func for_slug(key: String, px: int, scale_k: float, full := false) -> Portrait:
	var out := Portrait.new()
	out.cutout = true
	out.zoom = scale_k
	out.bust = full
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return out.setup({"photo_path":RealPhotos.path_for(key, ""), "photo_only":true, "studio":true}, px)


## O retrato fotográfico já vem iluminado. Microcontraste só no interior
## opaco, sem halo nos fios nem ganho de saturação nos tons de pele.
const PHOTO_SHADER := "
uniform bool photograph = false;
uniform bool studio = false;
uniform float list_focus = 0.0;
// Trabalha com alfa pré-multiplicado. O contraste adicional se limita à
// luminância e ao interior opaco, sem acender as bordas do cabelo.
vec3 develop(vec2 uv, vec4 pixel, vec4 avg) {
	vec3 c = pixel.rgb / max(pixel.a, 0.004);
	vec3 detail = c - avg.rgb / max(0.004, avg.a);
	float delta = dot(detail, vec3(0.299, 0.587, 0.114));
	float high = clamp(delta, -0.084, 0.084) * (1.0 - smoothstep(0.115, 0.38, abs(delta)));
	c += high * 0.38 * smoothstep(0.76, 0.99, min(avg.a, pixel.a));
	if (photograph) {
		c *= 1.0 - 0.064 * smoothstep(0.68, 1.0, uv.y);
	}
	return clamp(c, 0.0, 1.0) * pixel.a;
}

varying vec4 tint;
// Acabamento de foto de estúdio (1.24): curva em S (sombra mais funda, luz mais limpa) e um
// pouco mais de cor, sobre a cor sem a opacidade.
// Luz de estúdio sobre o quadro: a principal vem do alto à esquerda e cai no peito, que fica
// mais escuro que o rosto (como nas fotos oficiais, o olho vai direto para a cara).
float falloff(vec2 uv) {
	float k = 1.0 - 0.32 * smoothstep(0.5, 1.0, uv.y) - 0.08 * (uv.x - 0.5);
	return k + 0.06 * max(0.0, 1.0 - length((uv - vec2(0.42, 0.3)) * vec2(1.6, 1.8)));
}
vec3 grade(vec3 c) {
	vec3 s = c * c * (3.0 - 2.0 * c);
	c = mix(c, s, 0.42);
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	return clamp(mix(vec3(l), c, 1.1), 0.0, 1.0);
}
void vertex() {
	tint = COLOR;
}"


## TEXTURE é um parâmetro interno do fragmento. O renderizador sem janela não
## o aceita como argumento de sampler2D, então ambos os recortes leem aqui.
const PHOTO_PIXEL := "
	vec2 pixel_size = fwidth(UV);
	// Só no quadro pequeno de lista. Preservar a folga sobre o cabelo
	// e deixar a moldura no UV original, inclusive nas laterais.
	float inset = list_focus * smoothstep(0.007, 0.018, pixel_size.y);
	vec2 anchor = vec2(0.5, 0.017);
	vec2 sample_uv = anchor + (UV - anchor) * (1.0 - 0.202 * inset);
	pixel_size *= 1.0 - 0.202 * inset;
	vec2 scale = pixel_size / TEXTURE_PIXEL_SIZE;
	vec4 t;
	// Quatro amostras bilineares ao reduzir o busto para ícones pequenos.
	if (max(scale.x, scale.y) < 1.17) {
		t = texture(TEXTURE, sample_uv);
	} else {
		vec2 offset = TEXTURE_PIXEL_SIZE * 0.253 * sqrt(max(scale * scale - 1.0, vec2(0.0)));
		vec2 cross_axis = vec2(offset.x, -offset.y);
		t = 0.25 * (texture(TEXTURE, sample_uv + offset) + texture(TEXTURE, sample_uv - offset)
			+ texture(TEXTURE, sample_uv + cross_axis) + texture(TEXTURE, sample_uv - cross_axis));
	}
	t.rgb = min(t.rgb, vec3(t.a));
	if (t.a > 0.004) {
		if (photograph || studio) {
			vec2 kernel = max(TEXTURE_PIXEL_SIZE, pixel_size * 0.92);
			vec2 dx = vec2(kernel.x, 0.0);
			vec2 dy = vec2(0.0, kernel.y);
			vec4 avg = 0.25 * (texture(TEXTURE, sample_uv + dx) + texture(TEXTURE, sample_uv - dx)
				+ texture(TEXTURE, sample_uv + dy) + texture(TEXTURE, sample_uv - dy));
			t.rgb = develop(sample_uv, t, avg);
		} else {
			t.rgb = grade(t.rgb / t.a * falloff(sample_uv)) * t.a;
		}
	}
"


## A cor do vértice traz o tom do fundo multiplicado pelo `modulate` do nó (no Godot 4 o modulate
## chega pelo vértice): o alfa é a opacidade do conjunto, como em qualquer outro item.
const SHADER_TILE := "
shader_type canvas_item;
uniform float radius = 0.13;
uniform float empty = 0.0;
" + PHOTO_SHADER + "
void fragment() {
" + PHOTO_PIXEL + "
	t *= 1.0 - empty;
	vec3 base = tint.rgb;
	// Fundo de estúdio: a luz bate atrás da cabeça e cai para as bordas e para baixo, onde o
	// busto assenta numa faixa mais escura.
	float r = length((UV - vec2(0.5, 0.36)) * vec2(1.1, 1.0));
	float spot = 1.0 - smoothstep(0.0, 0.78, r);
	vec3 bg = base * mix(0.36, 1.32, spot);
	bg *= mix(1.0, 0.68, smoothstep(0.55, 1.0, UV.y));
	bg += vec3(0.1) * spot * spot;
	if (studio) {
		// Fundo das fotos oficiais: cinza-grafite quase liso, um pouco mais claro atrás da cabeça.
		bg = mix(vec3(0.081, 0.088, 0.105), vec3(0.265, 0.274, 0.292), spot);
		bg *= mix(1.0, 0.80, smoothstep(0.62, 1.0, UV.y));
	}
	if (empty > 0.5) {
		vec2 hp = (UV - vec2(0.5, 0.42)) * vec2(1.0, 0.86);
		float head = 1.0 - smoothstep(0.17, 0.19, length(hp));
		vec2 sp = (UV - vec2(0.5, 1.02)) * vec2(0.62, 1.0);
		float body = 1.0 - smoothstep(0.27, 0.29, length(sp));
		bg = mix(bg, bg * 0.62, max(head, body));
	}
	vec3 rgb = bg * (1.0 - t.a) + t.rgb;
	// Cantos cortados em diagonal (o octógono), não arredondados.
	vec2 q = abs(UV - 0.5);
	float d = max(max(q.x, q.y) - 0.5, (q.x + q.y - (1.0 - radius)) * 0.7071);
	float aa = fwidth(d) + 0.0005;
	// Moldura de chapa: filete de luz nas bordas de cima, sombra nas de baixo.
	float bevel = clamp(aa * 1.26, 0.006, 0.021);
	float band = smoothstep(-bevel, 0.0, d);
	rgb += vec3(0.16) * band * (1.0 - smoothstep(0.2, 0.6, UV.y));
	rgb *= 1.0 - 0.35 * band * smoothstep(0.4, 1.0, UV.y);
	COLOR = vec4(rgb, (1.0 - smoothstep(-aa, aa, d)) * tint.a);
}
"
const SHADER_CUT := "
shader_type canvas_item;
render_mode blend_premul_alpha;
" + PHOTO_SHADER + "
void fragment() {
" + PHOTO_PIXEL + "
	t.rgb *= tint.rgb;
	float bottom = 1.0 - smoothstep(0.955, 1.0, UV.y);
	float sides = 1.0 - smoothstep(0.465, 0.505, abs(UV.x - 0.5)) * smoothstep(0.73, 0.88, UV.y);
	COLOR = t * (bottom * sides * tint.a);
}
"

## O recorte impresso em preto sobre o papel do cartaz (FightPoster): a pele vira papel e a sombra, tinta. A exposição
## é medida no rosto (testa, nariz e maçãs), como na câmera: pele muito clara não some no papel e pele escura não fecha.
const SHADER_INK := "
shader_type canvas_item;
render_mode blend_premul_alpha;
uniform vec3 paper : source_color = vec3(0.925, 0.900, 0.840);
" + PHOTO_SHADER + "
// Curva de fotocópia: a luz do rosto chega ao papel e a sombra fecha no preto.
float copy_curve(vec3 c) {
	return (pow(dot(c, vec3(0.45, 0.42, 0.13)), 0.62) - 0.46) * 1.62 + 0.46;
}
void fragment() {
" + PHOTO_PIXEL + "
	vec4 skin = texture(TEXTURE, vec2(0.5, 0.31)) + texture(TEXTURE, vec2(0.5, 0.47))
		+ texture(TEXTURE, vec2(0.43, 0.50)) + texture(TEXTURE, vec2(0.57, 0.50));
	float face = copy_curve(min(skin.rgb / max(skin.a, 0.004), vec3(1.0)));
	float want = mix(0.36, 0.77, smoothstep(0.12, 1.0, face));
	float l = clamp(copy_curve(t.rgb / max(t.a, 0.004)) + (want - face) * 0.9 * step(0.5, skin.a), 0.0, 1.0);
	// Quem não tem foto sai em meio-tom: vê-se no papel e na tinta escura.
	l = max(l, 1.0 - tint.r);
	float bottom = 1.0 - smoothstep(0.955, 1.0, UV.y);
	COLOR = vec4(mix(vec3(0.055, 0.053, 0.052), paper, l) * t.a, t.a) * (bottom * tint.a);
}
"

static var _mat_ink: ShaderMaterial
static var _studio_ink: ShaderMaterial
static var _pose_ink: ShaderMaterial
static var _mat_tile: ShaderMaterial
static var _mat_empty: ShaderMaterial
static var _mat_photo: ShaderMaterial
static var _mat_pose: ShaderMaterial
static var _mat_cut: ShaderMaterial
static var _studio_cut: ShaderMaterial
static var _studio_tile: ShaderMaterial
static var _list_tile: ShaderMaterial
static var _blank: Texture2D

## Cor do fundo. Transparente = o tom neutro do tema.
var tone := Color(0, 0, 0, 0):
	set(v):
		tone = v
		queue_redraw()
var cutout := false:
	set(v):
		if cutout == v:
			return
		cutout = v
		if _asked and _fiction():
			_ask()
		_pick_material()
		queue_redraw()
## Impresso em preto no papel do cartaz, em vez da foto em cores. Só vale no recorte.
var inked := false:
	set(v):
		inked = v
		_pick_material()
## Espelha o retrato (o lutador do corner azul olha para a esquerda).
var flip := false:
	set(v):
		if flip == v:
			return
		flip = v
		if _asked and cutout and _fiction():
			_ask()
		if _belt != null:
			_belt.mirror = v != belt_right
		queue_redraw()
## O cinturão no outro ombro (o topo da ficha: o texto fica à esquerda do retrato).
var belt_right := false:
	set(v):
		belt_right = v
		if _belt != null:
			_belt.mirror = flip != v
## Campeão: o cinturão por cima do ombro (ChampBelt, num nó filho).
var belt := false:
	set(v):
		belt = v
		if v and _belt == null:
			_belt = ChampBelt.new()
			_belt.mirror = flip != belt_right
			_belt.zoom = zoom
			_belt.gem = OrgMarks.UFC_RED if Promotions.licensed() else UIColors.GOLD
			# Sem o retrato na tela, o cinturão sozinho ficava boiando no fundo: aparece com ele.
			_belt.visible = _tex != null and _tex != Portraits.SILHOUETTE and not _tex.has_meta(&"photograph")
			add_child(_belt)
		elif not v and _belt != null:
			_belt.queue_free()
			_belt = null
		_pick_material()
var _belt: ChampBelt = null


func set_profile_belt() -> void:
	if _belt != null:
		_belt.profile = true
		_belt.queue_redraw()


## De quem é o cinturão: o pacote da casa (OrgLook) e, nas entidades do boxe e no desafio do mais duro, o jeito dele.
func set_belt_look(look: Dictionary, kind := "") -> void:
	if _belt != null:
		_belt.kind = kind
		_belt.look = look


## Marca gravada na placa do desenho simples (o logo do UFC no campeão do UFC licenciado).
func set_belt_logo(tex: Texture2D) -> void:
	if _belt != null:
		_belt.logo = tex
		_belt.queue_redraw()
## Recorte mais fechado no busto (só no `cutout`): 1 é o quadro inteiro; 1,25 corta os lados e a
## barriga e deixa a cabeça e os ombros maiores, como nas fotos das páginas oficiais.
var zoom := 1.0:
	set(v):
		zoom = maxf(1.0, v)
		if _belt != null:
			_belt.zoom = zoom
		queue_redraw()

var ranking_pose := false
var bust := false:
	set(v):
		bust = v
		if is_inside_tree() and _spec.has("photo_path"):
			_ask()

## O tamanho menor que fica no lugar enquanto o pedido não chega, se já estiver na memória (o rosto da lista).
var draft := 0
var _spec: Dictionary = {}
var _px := 64
var _key := 0
var _tex: Texture2D
var _asked := false
## A textura do tamanho pedido já está na tela (até lá fica a silhueta: desde a 1.75 nada de rosto
## de outro tamanho ou de outra versão no lugar, que trocava de enquadramento quando o certo chegava).
var _real := false
## Duração do surgimento quando o retrato chega depois da silhueta (some a silhueta por cima).
const FADE := 0.16


static func _prepare() -> void:
	if _mat_tile != null:
		return
	var a := Shader.new()
	a.code = SHADER_TILE
	_mat_tile = ShaderMaterial.new()
	_mat_tile.shader = a
	_mat_empty = ShaderMaterial.new()
	_mat_empty.shader = a
	_mat_empty.set_shader_parameter(&"empty", 1.0)
	var b := Shader.new()
	b.code = SHADER_CUT
	_mat_cut = ShaderMaterial.new()
	_mat_cut.shader = b
	_studio_cut = _mat_cut.duplicate()
	_studio_tile = _mat_tile.duplicate()
	_studio_cut.set_shader_parameter(&"studio", true)
	_studio_tile.set_shader_parameter(&"studio", true)
	_list_tile = _studio_tile.duplicate()
	_list_tile.set_shader_parameter(&"list_focus", 1.0)
	_mat_photo = ShaderMaterial.new()
	_mat_photo.shader = a
	_mat_photo.set_shader_parameter(&"photograph", true)
	_mat_pose = ShaderMaterial.new()
	_mat_pose.shader = b
	_mat_pose.set_shader_parameter(&"photograph", true)
	var c := Shader.new()
	c.code = SHADER_INK
	_mat_ink = ShaderMaterial.new()
	_mat_ink.shader = c
	_studio_ink = _mat_ink.duplicate()
	_studio_ink.set_shader_parameter(&"studio", true)
	_pose_ink = _mat_ink.duplicate()
	_pose_ink.set_shader_parameter(&"photograph", true)
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_blank = ImageTexture.create_from_image(img)


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prepare()
	_pick_material()


func _pick_material() -> void:
	var photo := _tex != null and _tex.has_meta(&"photograph")
	if _belt != null:
		_belt.visible = _tex != null and _tex != Portraits.SILHOUETTE and not photo
	if inked and cutout:
		material = _pose_ink if photo else (_studio_ink if _spec.get("studio", false) else _mat_ink)
	elif photo:
		material = _mat_pose if cutout else _mat_photo
	elif _tex != null and _spec.get("studio", false):
		material = _studio_cut if cutout else (_list_tile if _fiction() and not belt else _studio_tile)
	else:
		material = _mat_cut if cutout else (_mat_tile if _tex != null else _mat_empty)


## `spec` no formato do PortraitCache; `px` é o lado na tela (escolhe o tamanho guardado).
func setup(spec: Dictionary, px: int) -> Portrait:
	_spec = spec
	_px = px
	custom_minimum_size = Vector2(px, px)
	if is_inside_tree():
		_watch_photo()
		_ask()
	return self


## O lugar de quem ainda não foi escolhido: só a silhueta.
func nobody() -> Portrait:
	_tex = Portraits.SILHOUETTE
	_pick_material()
	queue_redraw()
	return self


func _photo_changed(path: String) -> void:
	if is_inside_tree() and _spec.has("photo_path") and (path.is_empty() or path == _spec.photo_path):
		RealPhotos.bind_photo(_spec)
		_ask()


func _watch_photo() -> void:
	var watching := RealPhotos.updates.changed.is_connected(_photo_changed)
	if _spec.has("photo_path"):
		if not watching:
			RealPhotos.updates.changed.connect(_photo_changed)
		RealPhotos.bind_photo(_spec)
	elif watching:
		RealPhotos.updates.changed.disconnect(_photo_changed)


func _enter_tree() -> void:
	_watch_photo()
	if not _spec.is_empty():
		_ask()


func _exit_tree() -> void:
	if RealPhotos.updates.changed.is_connected(_photo_changed):
		RealPhotos.updates.changed.disconnect(_photo_changed)
	if _asked and not _real:
		Portraits.release(_key, self)
	_asked = false


func _fiction(spec := _spec) -> bool:
	return spec.get("procedural", false) and not spec.get("roster", false) and not spec.has("photo") and not spec.has("scan")


func _ask() -> void:
	if _asked and not _real:
		Portraits.release(_key, self)
	_asked = true
	var spec := _posed(_spec)
	_key = Portraits.want(spec, _size_of(spec, _px), self)
	_tex = Portraits.texture(_key)
	_real = _tex != null
	if not _real and draft > 0:
		_tex = Portraits.texture(Portraits.key_of(_spec, Portraits.bucket_for(draft)))
	_pick_material()
	queue_redraw()


## Deixa pronta a foto de outro atleta, no mesmo quadro em que ela vai aparecer aqui.
func prepare(spec: Dictionary, px: int) -> void:
	if spec.has("photo_path"):
		RealPhotos.bind_photo(spec)
	Portraits.want(_posed(spec), _size_of(spec, px))


## Com o corte fechado, pede o retrato guardado maior (senão o rosto ampliado fica borrado).
func _size_of(spec: Dictionary, px: int) -> int:
	return int(px * zoom) if cutout and not spec.get("studio", false) else px


func _posed(spec: Dictionary) -> Dictionary:
	if cutout and _fiction(spec) and _px >= 96 and not spec.has("press_side"):
		spec = spec.duplicate()
		spec["press_side"] = -1 if flip else 1
	if bust and cutout and spec.has("photo"):
		spec = spec.duplicate()
		spec.photo = String(spec.photo) + ("#pose" if ranking_pose else "#bust")
		spec["ranking_pose"] = ranking_pose
		spec["bust"] = true
	return spec


## O pedido foi descartado quando ninguém olhava e alguém voltou a olhar: pede de novo.
func _retry() -> void:
	_asked = false
	if is_inside_tree():
		_ask()


func _on_texture(tex: Texture2D) -> void:
	var was_empty := _tex == null
	_tex = tex
	_real = true
	_pick_material()
	queue_redraw()
	if was_empty and is_visible_in_tree():
		_reveal()


## O retrato chega por cima da silhueta num esmaecer curto, em vez de pular de uma vez.
func _reveal() -> void:
	if _belt != null:
		_belt.modulate.a = 0.0
		create_tween().tween_property(_belt, ^"modulate:a", 1.0, FADE)
	var tw := create_tween()
	if cutout:
		self_modulate.a = 0.0
		tw.tween_property(self, ^"self_modulate:a", 1.0, FADE)
		return
	var veil := Veil.new()
	veil.tone = tone
	veil.flip = flip
	veil.material = _mat_empty
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	move_child(veil, 0)
	tw.tween_property(veil, ^"modulate:a", 0.0, FADE)
	tw.tween_callback(veil.queue_free)


## A silhueta de espera desenhada por cima durante o surgimento (mesmo quadro e mesmo tom).
class Veil extends Control:
	var tone := Color(0, 0, 0, 0)
	var flip := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var s := minf(size.x, size.y)
		if s <= 2.0:
			return
		var r := Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s))
		if flip:
			r = Rect2(r.position, Vector2(-s, s))
		var base := tone if tone.a > 0.0 else UIColors.PORTRAIT
		draw_texture_rect(Portrait._blank, r, false, Color(base.r, base.g, base.b, 1.0))


func _draw() -> void:
	var s := minf(size.x, size.y)
	if s <= 2.0:
		return
	var r := Rect2((size - Vector2(s, s)) * 0.5, Vector2(s, s))
	# O elenco fictício vira a cabeça na malha. A tatuagem, o lado da
	# cicatriz e a inscrição do uniforme permanecem na posição original.
	if flip and not _fiction():
		r = Rect2(r.position, Vector2(-s, s))
	if cutout:
		if _tex != null:
			# No papel do cartaz, a silhueta sai em meio-tom.
			var ink := Color(0.58, 0.58, 0.58) if inked and _tex == Portraits.SILHOUETTE else Color.WHITE
			# Foto e retrato de estúdio já saem no quadro das fotos oficiais: entram inteiros,
			# para o desenho ficar do mesmo tamanho da foto ao lado.
			if zoom > 1.0 and not _tex.has_meta(&"photograph") and not _spec.get("studio", false):
				var ts := _tex.get_size()
				var cw := ts / zoom
				# Mantém o alto da cabeça no quadro: o corte sai dos lados e de baixo.
				var src := Rect2(Vector2((ts.x - cw.x) * 0.5, minf(ts.y * 0.012, ts.y - cw.y)), cw)
				draw_texture_rect_region(_tex, r, src, ink)
			else:
				draw_texture_rect(_tex, r, false, ink)
		return
	var base := tone if tone.a > 0.0 else UIColors.PORTRAIT
	draw_texture_rect(_tex if _tex != null else _blank, r, false, Color(base.r, base.g, base.b, 1.0))
