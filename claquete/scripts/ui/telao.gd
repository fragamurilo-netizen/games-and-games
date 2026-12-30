class_name Telao
extends ColorRect
## O cenário pintado atrás de cada lugar. Nítido no alto, onde fica o nome do lugar, e desfocado sob os painéis, que são de
## vidro e deixam passar a luz dele. As pinturas nascem em tools/telao e moram em assets/telao: <nome>.cena é a imagem
## inteira, carregada em segundo plano, e <nome>.fosco é a versão miúda e desfocada, que aparece na hora.
## A película de cada década muda a cor de tudo: prateada nos anos 20, colorida demais nos 50, desbotada nos 70.

const PASTA := "res://assets/telao/"
## Ano em que a película começa: [saturação, tom, grão]
const EPOCAS := [[0, 0.30, Color(1.06, 0.97, 0.80), 0.085], [1930, 0.38, Color(1.0, 0.99, 0.95), 0.070], [1940, 0.62, Color(1.02, 0.97, 0.90), 0.060], [1953, 1.22, Color(1.04, 0.99, 0.94), 0.045],
	[1964, 1.10, Color(1.03, 1.0, 0.93), 0.040], [1972, 0.80, Color(1.08, 0.97, 0.80), 0.055], [1981, 1.20, Color(1.03, 0.94, 1.07), 0.040], [1991, 0.96, Color(0.98, 1.0, 1.0), 0.035],
	[2001, 1.02, Color(1.02, 1.0, 0.96), 0.028], [2010, 1.0, Color(1, 1, 1), 0.020]]
const COMUM := """
uniform sampler2D fosco : repeat_disable, filter_linear;
uniform sampler2D antes : repeat_disable, filter_linear;
uniform float troca = 1.0;
uniform vec2 razao = vec2(1.0);
uniform vec2 olho = vec2(0.0);
uniform float zoom = 1.0;
uniform float sat = 1.0;
uniform vec3 tom = vec3(1.0);
uniform float claro = 0.0;
vec2 mira(vec2 p) { return (p - 0.5) * razao / zoom + 0.5 + olho; }
vec3 pelicula(vec3 c) { return mix(vec3(dot(c, vec3(0.299, 0.587, 0.114))), c, sat) * tom; }
vec3 longe(vec2 p) { return mix(texture(antes, p).rgb, texture(fosco, p).rgb, troca); }
"""
const CENARIO := """
uniform sampler2D cena : repeat_disable, filter_linear;
uniform float chegou = 0.0;
uniform float topo = 0.2;
uniform float inteiro = 0.0;
uniform float grao = 0.02;
uniform float poeira = 1.0;
uniform vec4 cor_claro : source_color = vec4(0.965, 0.937, 0.886, 1.0);
float sorte(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 p = mira(UV);
	float baixo = smoothstep(topo - 0.015, topo + 0.075, UV.y) * (1.0 - inteiro);
	vec3 c = mix(longe(p), texture(cena, p).rgb, chegou * (1.0 - baixo));
	c = pelicula(c);
	// poeira que flutua na luz
	vec2 tela = 1.0 / SCREEN_PIXEL_SIZE;
	for (int i = 0; i < 2; i++) {
		float cel = i == 0 ? 74.0 : 128.0;
		vec2 q = (UV * tela + vec2(TIME * (i == 0 ? 5.0 : 9.0), TIME * -7.0)) / cel;
		vec2 id = floor(q);
		float s = sorte(id + float(i) * 17.0);
		if (s > 0.62) {
			vec2 onde = vec2(sorte(id + 3.1), sorte(id + 7.7)) * 0.7 + 0.15;
			float d = length(fract(q) - onde) * cel;
			float r = 0.8 + s * (i == 0 ? 1.0 : 1.9);
			c += c * (1.0 - smoothstep(r * 0.4, r * 1.7, d)) * (0.5 + 0.5 * sin(TIME * (0.6 + s) + s * 40.0)) * 0.9 * poeira;
		}
	}
	float canto = length((UV - 0.5) * vec2(1.05, 0.95));
	float lado = (1.0 - smoothstep(0.20, 0.80, UV.x)) * (1.0 - baixo) * (1.0 - inteiro);
	vec3 noite = c * mix(0.86, 0.44, baixo) * (1.0 - 0.38 * smoothstep(0.42, 0.86, canto)) * (1.0 - 0.60 * lado);
	vec3 papel = cor_claro.rgb * mix(vec3(1.0), 0.70 + c * 0.62, 0.62);
	vec3 dia = mix(papel, c * 1.12, mix(0.52, 0.12, lado) * (1.0 - baixo));
	c = mix(noite, dia, claro * (1.0 - inteiro));
	c += (sorte(floor(UV * tela) + fract(TIME) * poeira) - 0.5) * grao;
	COLOR = vec4(c, 1.0);
}
"""
## O vidro dos painéis: a cor do painel com a luz do cenário por trás, um fio de brilho no alto e um leve sombreado.
const VIDRO := """
uniform float forca = 0.0;
void fragment() {
	vec4 base = COLOR;
	vec3 v = pelicula(longe(mira(SCREEN_UV)));
	float alto = UV.y / max(abs(dFdy(UV.y)), 0.00001);
	float lum = dot(base.rgb, vec3(0.299, 0.587, 0.114));
	vec3 noite = mix(base.rgb, base.rgb * 0.70 + v * (0.22 + lum * 0.35), forca);
	vec3 dia = mix(base.rgb, mix(base.rgb, v * 1.1 + 0.1, 0.10), forca);
	vec3 c = mix(noite, dia, claro);
	c *= mix(mix(1.10, 0.93, smoothstep(0.0, 1.0, UV.y)), 1.0, claro * 0.8);
	c += (1.0 - smoothstep(0.6, 1.8, alto)) * mix(0.085, 0.0, claro);
	COLOR = vec4(c, base.a);
}
"""

static var _vidro: ShaderMaterial
static var _foscos := {}
static var _sombra: Shader
var nome := ""
var ano := 2027
var topo := 0.21
var _mat := ShaderMaterial.new()
var _chegou := 0.0
var _troca := 1.0
var _zoom := 1.0
var _olho := Vector2.ZERO
var _inteiro := 0.0
var _razao := Vector2.ONE
var inteiro := false          ## a pessoa pediu para ver só o cenário
var fixo := false             ## a pintura não acompanha o ponteiro: há chaves presas a ela
var com_epoca := true         ## a cor segue a película da década


static func novo() -> Telao:
	var t := Telao.new()
	t.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	t.mouse_filter = MOUSE_FILTER_IGNORE
	return t


## O material dos painéis é um só para o jogo todo: quando o lugar muda, todos os vidros mudam juntos.
static func vidro() -> ShaderMaterial:
	if _vidro == null:
		_vidro = ShaderMaterial.new()
		_vidro.shader = Shader.new()
		_vidro.shader.code = "shader_type canvas_item;" + COMUM + VIDRO
	return _vidro


static func tem(n: String) -> bool:
	return FileAccess.file_exists(PASTA + n + ".cena")


static func fosco(n: String) -> Texture2D:
	if not _foscos.has(n):
		var im := Image.new()
		if im.load_webp_from_buffer(FileAccess.get_file_as_bytes(PASTA + n + ".fosco")) != OK: im = Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
		_foscos[n] = ImageTexture.create_from_image(im)
	return _foscos[n]


## Pintura inteira. Vem transparente e se preenche quando o arquivo termina de abrir.
static func pintura(n: String, ja := false) -> ImageTexture:
	var arq := Fala.pintura(PASTA + n)
	return Fabrica.textura("telao|" + n, func():
		var im := Image.new()
		if im.load_webp_from_buffer(FileAccess.get_file_as_bytes(arq)) != OK: return Image.create_empty(4, 4, false, Image.FORMAT_RGB8)
		if im.detect_alpha() == Image.ALPHA_NONE: im.convert(Image.FORMAT_RGB8)
		return im, ja)


## O quadrinho do lugar: um recorte da pintura que conta o que é aquilo num relance.
static func mini(n: String, ja := false) -> ImageTexture:
	var arq := PASTA + n + ".mini"
	return Fabrica.textura("mini|" + n, func():
		var im := Image.new()
		if im.load_webp_from_buffer(FileAccess.get_file_as_bytes(arq)) != OK: return Image.create_empty(16, 9, false, Image.FORMAT_RGB8)
		im.convert(Image.FORMAT_RGB8)
		im.generate_mipmaps()
		return im, ja)


static func pronta(n: String) -> bool:
	return Fabrica._tex.has("telao|" + n) and not Fabrica._espera.has("telao|" + n)


static func epoca(ano_: int) -> Array:
	var r: Array = EPOCAS[0]
	for e in EPOCAS: if ano_ >= e[0]: r = e
	return r


static func limpa() -> void:
	_vidro = null
	_sombra = null
	_foscos.clear()


func _init() -> void:
	if _sombra == null:
		_sombra = Shader.new()
		_sombra.code = "shader_type canvas_item;" + COMUM + CENARIO
	_mat.shader = _sombra
	material = _mat


func _ready() -> void:
	resized.connect(_ajusta)
	_ajusta()


func _exit_tree() -> void:
	vidro().set_shader_parameter("forca", 0.0)


## Põe o cenário do lugar. A troca é uma fusão entre o desfocado de antes e o de agora.
func mostra(n: String, ano_ := 2027) -> void:
	ano = ano_
	if not tem(n):
		visible = false
		vidro().set_shader_parameter("forca", 0.0)
		return
	var novo_ := n != nome
	if novo_:
		var velho := fosco(nome) if nome != "" else fosco(n)
		nome = n
		_poe("antes", velho)
		_poe("fosco", fosco(n))
		_mat.set_shader_parameter("cena", pintura(n))
		_troca = 1.0 if Ui.calmo else 0.0
		_chegou = 1.0 if Ui.calmo and pronta(n) else 0.0
		_zoom = 1.0 if fixo else (1.035 if Ui.calmo else 1.085)
	visible = true
	if inteiro: _inteiro = 1.0
	acorda()


## Volta a valer depois de o lote ter tomado a tela, e quando o modo ou a época mudam.
func acorda() -> void:
	var e: Array = epoca(ano) if com_epoca else EPOCAS[-1]
	_poe("sat", e[1])
	_poe("tom", Vector3(e[2].r, e[2].g, e[2].b))
	_mat.set_shader_parameter("grao", e[3])
	_mat.set_shader_parameter("poeira", 0.0 if Ui.calmo else 1.0)
	_poe("claro", 1.0 if Ui.claro else 0.0)
	vidro().set_shader_parameter("forca", 1.0)
	_aplica()


func esconde() -> void:
	visible = false
	vidro().set_shader_parameter("forca", 0.0)


func _poe(k: String, v: Variant) -> void:
	_mat.set_shader_parameter(k, v)
	vidro().set_shader_parameter(k, v)


func _ajusta() -> void:
	if size.x < 2.0 or size.y < 2.0: return
	var a := size.x / size.y / (16.0 / 9.0)
	_razao = Vector2(1.0, 1.0 / a) if a > 1.0 else Vector2(a, 1.0)
	_poe("razao", _razao)


## Onde cai na tela um ponto da pintura, de 0 a 1. Serve para prender peças ao cenário: a tela do cinema, a placa do portão.
func ponto(u: Vector2) -> Vector2:
	return ((u - Vector2(0.5, 0.5) - _olho) * _zoom / _razao + Vector2(0.5, 0.5)) * size


func define_topo(px: float) -> void:
	topo = px / maxf(1.0, size.y)
	_mat.set_shader_parameter("topo", topo)


func _aplica() -> void:
	_mat.set_shader_parameter("chegou", smoothstep(0.0, 1.0, _chegou))
	_mat.set_shader_parameter("inteiro", smoothstep(0.0, 1.0, _inteiro))
	_poe("troca", smoothstep(0.0, 1.0, _troca))
	_poe("zoom", _zoom)
	_poe("olho", _olho)


func _process(dt: float) -> void:
	if not visible: return
	var muda := false
	if _troca < 1.0:
		_troca = minf(1.0, _troca + dt / 0.35)
		muda = true
	if _chegou < 1.0 and pronta(nome):
		_chegou = 1.0 if Ui.calmo else minf(1.0, _chegou + dt / 0.45)
		muda = true
	var alvo_i := 1.0 if inteiro else 0.0
	if _inteiro != alvo_i:
		_inteiro = alvo_i if Ui.calmo else move_toward(_inteiro, alvo_i, dt / 0.4)
		muda = true
	if not Ui.calmo and not fixo:
		var z := lerpf(_zoom, 1.035, 1.0 - exp(-dt * 2.6))
		if absf(z - _zoom) > 0.00004:
			_zoom = z
			muda = true
		var rato := (get_local_mouse_position() / size.max(Vector2.ONE) - Vector2(0.5, 0.5)).clampf(-0.5, 0.5) if DisplayServer.get_name() != "headless" else Vector2.ZERO
		var o := _olho.lerp(rato * Vector2(0.016, 0.012), 1.0 - exp(-dt * 3.0))
		if o.distance_to(_olho) > 0.00004:
			_olho = o
			muda = true
	if muda: _aplica()
