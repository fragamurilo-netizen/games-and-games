class_name TocaTrailer
extends Control
## Projetor do trailer: carrega os quadros atrás da contagem de película, corta na batida, move a câmera em três
## camadas e toca a trilha. Serve em tela cheia e dentro da sala de montagem.

signal acabou
signal fechar
signal mudou_corte(k: int)

const Ambiente := preload("res://scripts/arte/atuacao_som.gd")
const VOZES := 26
const LARGURA := 1360
const OLHAR := {   ## como a cópia envelheceu em cada época
	"mudo": {"grao": 0.16, "riscos": 1.0, "pisca": 1.0, "pb": 1.0, "tinta": Vector3(1.05, 0.98, 0.84), "treme": 1.0, "vinheta": 0.85, "brilho": 0.55}, "classico": {"grao": 0.1, "riscos": 0.45, "pisca": 0.3, "treme": 0.4, "satura": 1.12, "vinheta": 0.6, "brilho": 0.62},
	"moderno": {"grao": 0.11, "riscos": 0.25, "satura": 0.92, "tinta": Vector3(1.05, 1.0, 0.9), "treme": 0.25, "lente": 1.0, "brilho": 0.58}, "video": {"grao": 0.07, "satura": 1.08, "fulgor": 0.06, "lente": 1.4, "brilho": 0.4}, "atual": {"grao": 0.05, "satura": 0.98, "vinheta": 0.5, "fulgor": 0.05, "lente": 1.0, "brilho": 0.5}}
## Um risco de luz que atravessa o título. Só acende o que já é claro.
const BRILHO := """
shader_type canvas_item;
uniform float faixa = -1.0;
void fragment(){
	float l = max(COLOR.r, max(COLOR.g, COLOR.b));
	COLOR.rgb += smoothstep(0.07, 0.0, abs(UV.x - UV.y * 0.2 - faixa)) * l * l * 0.75;
}
"""
const PELICULA := """
shader_type canvas_item;
uniform sampler2D tela : hint_screen_texture, repeat_disable, filter_linear;
uniform float t = 0.0; uniform float grao = 0.06; uniform float riscos = 0.0; uniform float pisca = 0.0;
uniform float pb = 0.0; uniform vec3 tinta = vec3(1.0); uniform float satura = 1.0; uniform float treme = 0.0; uniform float vinheta = 0.55; uniform float fulgor = 0.0;
uniform vec3 sombra = vec3(0.0); uniform vec3 alta = vec3(0.0); uniform float borra = 0.0; uniform float falha = 0.0; uniform float soco = 0.0; uniform float lente = 0.0; uniform float brilho = 0.5;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment(){
	float q = floor(t * 24.0);
	vec2 d = vec2(h(vec2(q, 1.0)) - 0.5, h(vec2(q, 2.0)) - 0.5) * treme * SCREEN_PIXEL_SIZE * 3.0;
	vec2 sv = SCREEN_UV + d;
	if (falha > 0.0){
		float fx = floor(UV.y * 26.0);
		sv.x += (h(vec2(fx, floor(t * 30.0))) - 0.5) * 0.11 * falha * step(0.55, h(vec2(fx, floor(t * 22.0) + 3.0)));
	}
	vec3 c = texture(tela, sv).rgb;
	if (borra != 0.0){
		c = vec3(0.0);
		for (int i = 0; i < 13; i++) c += texture(tela, sv + vec2((float(i) - 6.0) * 0.011 * borra, 0.0)).rgb;
		c /= 13.0;
	}
	float ca = soco * 0.006 + falha * 0.009 + lente * 0.0011;
	if (ca > 0.0){
		vec2 rr = (UV - 0.5) * ca * 2.0 + vec2(falha * 0.004, 0.0);
		c.r = texture(tela, sv + rr).r;
		c.b = texture(tela, sv - rr).b;
	}
	// O claro transborda na lente e volta avermelhado na película: doze toques numa espiral, só do que passa do limiar.
	if (brilho > 0.0){
		vec3 b = vec3(0.0);
		float asp = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
		float gira = h(FRAGCOORD.xy) * 6.283;
		for (int i = 0; i < 14; i++){
			float r = sqrt((float(i) + 0.5) / 14.0);
			float a = float(i) * 2.39996 + gira;
			vec3 x = texture(tela, sv + vec2(cos(a) / asp, sin(a)) * r * r * 0.085).rgb;
			float lx = max(x.r, max(x.g, x.b));
			b += x * smoothstep(0.5, 0.95, lx) * (1.0 - 0.55 * r);
		}
		b /= 14.0;
		c = 1.0 - (1.0 - c) * (1.0 - min(b * vec3(1.12, 0.95, 0.84) * brilho, vec3(0.8)));
	}
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, satura * (1.0 - pb));
	c = mix(c, c * tinta * 1.06, step(0.01, abs(tinta.r - tinta.b)));
	c += sombra * (1.0 - smoothstep(0.0, 0.55, l)) * smoothstep(0.0, 0.09, l) + alta * smoothstep(0.35, 1.0, l);
	c = mix(c, smoothstep(0.0, 1.0, c), 0.28);
	c += c * c * fulgor;
	vec2 u = UV - 0.5;
	c *= 1.0 - vinheta * smoothstep(0.32, 0.86, length(u * vec2(1.15, 1.0)));
	// Grão de prata: três tamanhos somados, mais forte no meio-tom do que no preto e no branco.
	vec2 fg = FRAGCOORD.xy;
	float gr = (h(fg + q * 7.0) + h(floor(fg / 1.7) + q * 11.0) + h(floor(fg / 2.9) + q * 5.0)) / 3.0 - 0.5;
	c += gr * grao * 1.7 * (0.35 + 1.3 * sqrt(clamp(l, 0.0, 1.0)) * (1.0 - l));
	float x = h(vec2(floor(q / 3.0), 5.0));
	c += riscos * 0.35 * smoothstep(0.0012, 0.0, abs(UV.x - x)) * step(0.45, h(vec2(q, 9.0)));
	c += riscos * step(0.9992, h(floor(UV * vec2(170.0, 95.0)) + q)) * 0.6;
	c *= 1.0 - pisca * 0.12 * h(vec2(q, 3.0));
	COLOR = vec4(c, 1.0);
}
"""

## Cor das sombras e das luzes por gênero, como um colorista faria. Só na película colorida.
const GRADE := {"acao": [[-0.012, 0.022, 0.034], [0.05, 0.014, -0.045]], "aventura": [[-0.01, 0.018, 0.02], [0.045, 0.02, -0.03]], "comedia": [[0.018, 0.012, 0.0], [0.03, 0.022, -0.012]], "drama": [[0.0, 0.01, 0.022], [0.03, 0.01, -0.02]],
	"romance": [[0.026, 0.004, 0.018], [0.05, 0.016, -0.012]], "suspense": [[-0.012, 0.018, 0.016], [0.0, 0.016, -0.02]], "terror": [[-0.016, 0.012, 0.02], [-0.02, 0.016, 0.0]], "ficcao": [[-0.02, 0.012, 0.046], [-0.012, 0.02, 0.03]],
	"fantasia": [[0.014, 0.0, 0.042], [0.036, 0.018, 0.0]], "musical": [[0.034, 0.0, 0.034], [0.046, 0.01, 0.01]], "policial": [[0.012, 0.012, -0.004], [0.036, 0.022, -0.034]], "historico": [[0.018, 0.009, -0.006], [0.04, 0.018, -0.034]]}
## Tela dividida: retângulos em fração do quadro para duas, três e quatro imagens.
const DIVISAO := {2: [[0, 0, 0.5, 1], [0.5, 0, 0.5, 1]], 3: [[0, 0, 0.3333, 1], [0.3333, 0, 0.3334, 1], [0.6667, 0, 0.3333, 1]], 4: [[0, 0, 0.5, 0.5], [0.5, 0, 0.5, 0.5], [0, 0.5, 0.5, 0.5], [0.5, 0.5, 0.5, 0.5]]}
const COM_TEXTO := ["cartela", "credito", "titulo", "data", "estudio", "louros", "classifica"]

var m: Mundo
var f: Dictionary
var tr: Dictionary
var marca := {}
var cheio := false
var t := 0.0
var tocando := false
var pronto := false
var era := "atual"
var formato := 2.2
var cortes := []
var ini := PackedFloat32Array()
var total := 0.0

var _quadro: Control
var _fatias := []         ## recortes da tela dividida, quatro por plano
var _a: Control            ## plano que sai
var _b: Control            ## plano que entra
var _casa: Abertura        ## a abertura do estúdio, por cima do plano dela
var _pelicula: ColorRect
var _guia: Control
var _barra: Control
var _linha: Control
static var _guarda := {}       ## texturas do último filme projetado, para a sala de montagem não revelar tudo de novo
static var _guarda_de := ""
var _parado := false
var _visto := -1
var _tex := {}             ## chave -> textura ou {fundo, gente, frente}
var _pedidos := {}         ## chave -> Callable que desenha
var _tarefas := []
var _feito := {}
var _trava := Mutex.new()
var _notas := []
var _n := 0
var _vozes := []
var _projetor: AudioStreamPlayer
var _espera := 0.0
var _atual := -1
var _ruido := FastNoiseLite.new()
var _volume := 1.0
var _paleta := []
var _titulo := ""
var _legenda: Label
var _tempo: Label
var _capitulos: OptionButton
var _reduz := false
var _legendas := true
var _tela_larg := 0
var _sala: AudioStreamPlayer
var _ambiente := ""
var _genero := ""
var _estudio := ""
var _formato := ""
var pico_db := -200.0
var _catalogo := {}
var _pedidos_iniciados := {}
var _cancelado := false
var ocultar_fortes := false
var _copia_cortada := false
var _desde := 0
var tudo := false          ## fotos e gravações esperam a sessão inteira antes de começar


static func novo(mundo: Mundo, filme: Dictionary, trailer: Dictionary, op := {}) -> TocaTrailer:
	var x := TocaTrailer.new()
	x.m = mundo
	x.f = filme
	var censura:Dictionary=filme.get("adulto",{})
	x._copia_cortada=censura.get("versao","")=="cortada" and int(censura.get("diretor",-1))<0
	x._genero = trailer.genero if trailer.has("genero") else Trailer.genero(filme, trailer.promessa)
	x._formato = trailer.get("formato", filme.formato)
	x.marca = trailer.marca if trailer.has("marca") else Trailer.marca_de(mundo, filme)
	x._estudio = x.marca.get("nome", mundo.estudio.nome)
	x.tr = trailer
	x.cheio = op.get("cheio", false)
	x._parado = op.get("parado", false)
	return x


## Abre em tela cheia por cima do jogo.
static func abre(jogo: Node, filme: Dictionary, trailer: Dictionary) -> TocaTrailer:
	var x := novo(jogo.m, filme, trailer, {"cheio": true})
	jogo.define_veloc(0)
	jogo.add_child(x)
	x.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	x.fechar.connect(x.queue_free)
	x.grab_focus()
	return x


func _ready() -> void:
	focus_mode = FOCUS_ALL
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true
	era = Trailer.era(int(tr.get("ano", m.ano())))
	formato = Trailer.formato(int(tr.get("ano", m.ano())))
	_tela_larg = LARGURA if cheio else 560
	cortes = tr.cortes
	total = Trailer.duracao(cortes)
	var s := 0.0
	for c in cortes:
		ini.append(s)
		s += c.dur
	_quadro = Control.new()
	_quadro.clip_contents = true
	_quadro.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_quadro)
	for i in 2:
		var q := Control.new()
		q.clip_contents = true
		q.mouse_filter = MOUSE_FILTER_IGNORE
		_quadro.add_child(q)
		if i == 0: _a = q
		else: _b = q
		for j in 4:
			var fatia := Control.new()
			fatia.clip_contents = true
			fatia.mouse_filter = MOUSE_FILTER_IGNORE
			fatia.visible = false
			fatia.draw.connect(_pinta_fatia.bind(fatia, i, j))
			q.add_child(fatia)
			_fatias.append(fatia)
	var br := Shader.new()
	br.code = BRILHO
	_b.material = ShaderMaterial.new()
	(_b.material as ShaderMaterial).shader = br
	_a.draw.connect(func(): _pinta(_a, _atual - 1))
	_b.draw.connect(func(): _pinta(_b, _atual))
	if marca.has("simbolo") and cortes.any(func(c): return c.t == "estudio"):   # a casa abre a sessão com a cena dela
		_casa = Abertura.nova(marca, false)
		_casa.fim_preto = false
		_casa.tocando = false
		_casa.visible = false
		_quadro.add_child(_casa)
	_guia = Control.new()
	_guia.mouse_filter = MOUSE_FILTER_IGNORE
	_guia.draw.connect(_contagem)
	_quadro.add_child(_guia)
	_pelicula = ColorRect.new()
	_pelicula.mouse_filter = MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = PELICULA
	var mat := ShaderMaterial.new()
	mat.shader = sh
	for q in OLHAR[era]: mat.set_shader_parameter(q, OLHAR[era][q])
	if _formato not in ["pb", "mudo"] and era in ["moderno", "video", "atual"] and GRADE.has(_genero):
		var g: Array = GRADE[_genero]
		var forca := 1.0 if era == "atual" else 0.6
		mat.set_shader_parameter("sombra", Vector3(g[0][0], g[0][1], g[0][2]) * forca)
		mat.set_shader_parameter("alta", Vector3(g[1][0], g[1][1], g[1][2]) * forca)
	if _formato in ["pb", "mudo"]: mat.set_shader_parameter("pb", 1.0)
	_pelicula.material = mat
	_quadro.add_child(_pelicula)
	_legenda = Ui.rot("", 22, Color.WHITE, true, true)
	_legenda.mouse_filter = MOUSE_FILTER_IGNORE
	_legenda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_legenda.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_legenda.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_legenda.add_theme_constant_override("outline_size", 7)
	_quadro.add_child(_legenda)
	_barra = _comandos()
	add_child(_barra)
	resized.connect(_arruma)
	_arruma()
	_som()
	_prepara()


func _exit_tree() -> void:
	_trava.lock()
	_cancelado = true
	_trava.unlock()
	for x in _tarefas: WorkerThreadPool.wait_for_task_completion(x)
	_tarefas.clear()


func _arruma() -> void:
	var pe := 0.0 if cheio else 40.0
	var area := size - Vector2(0, pe)
	var w := minf(area.x, area.y * formato)
	var q := Vector2(w, w / formato).floor()
	_quadro.position = ((area - q) * 0.5).floor()
	_quadro.size = q
	for x in [_a, _b, _casa, _guia, _pelicula]:
		if x == null: continue
		x.position = Vector2.ZERO
		x.size = q
	_legenda.position = Vector2(q.x * 0.1, q.y * 0.54)
	_legenda.size = Vector2(q.x * 0.8, q.y * 0.36)
	_legenda.add_theme_font_size_override("font_size", clampi(int(q.x / 54), 16, 32))
	_barra.position = Vector2(0, size.y - 40)
	_barra.size = Vector2(size.x, 40)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)


# ---------------------------------------------------------------- preparação

func _cores() -> Array:
	if _paleta.is_empty(): _paleta = Quadro.cores({"genero": _genero, "noite": true, "ext": false, "pb": _formato in ["mudo", "pb"]})
	return _paleta


## Um pedido por imagem diferente; quem repete usa a mesma.
func _prepara() -> void:
	var capa: Dictionary = tr.capa if tr.has("capa") else Cartaz.de(m, f)
	var largura := _tela_larg
	# Carrega os recursos antes de enfileirar os contornos vetoriais.
	Letras.fonte(capa.fonte)
	Letras.fonte(Cartela.letra(era, _genero))
	for nome in ["Cinzel:wght=700", "Limelight", "LeagueGothic", "PlayfairDisplay:wght=700", "LibreFranklin:wght=500"]:
		Letras.fonte(nome)
	# Uma sessão possui apenas o seu próprio lote de texturas. Chaves incluem a tomada e a cópia,
	# evitando que ensaiar um novo plano altere o teaser já lançado.
	var chave_lote := "%s|%d|%x" % [f.id, largura, hash([tr.get("imagens", {}), capa, _estudio, _genero, era, tr.get("plateia", -1)])]
	if _guarda_de != chave_lote:
		_guarda = {}
		_guarda_de = chave_lote
	_tex = _guarda
	_titulo = "t|titulo||%x" % hash(capa)
	var imagens := []
	for c in cortes: imagens.append_array([c] + _juntos(c).slice(1))
	for c in imagens:
		var k := chave(c)
		if c.t == "quadro" and c.cena >= 0 and not _pedidos.has(k):
			var d: Dictionary
			if tr.get("imagens", {}).has(c.get("fonte", "")):
				d = Quadro.enquadrar(tr.imagens[c.fonte], c)
			else:
				d = Quadro.dados(m, f, c.cena, {"plano": c.plano, "foco": c.foco, "semente": c.sem})
				if d.adereco == "": d.adereco = Banco.trailers.adereco.get(d.set, "chave")
			d.vivo = true
			_pedidos[k] = func(): return Quadro.camadas(d, largura)
		if c.t in COM_TEXTO or (c.t == "quadro" and c.txt != ""):
			var kt := chave_txt(c)
			if not _pedidos.has(kt):
				var d := {"t": c.t, "txt": c.txt, "sub": c.sub, "era": era, "genero": _genero, "cores": _cores(), "capa": capa, "estudio": _estudio, "sobre": c.t == "quadro", "pb": _formato in ["mudo", "pb"]}
				var fo := formato
				_pedidos[kt] = func(): return Cartela.desenha(d, largura, fo)
	for n in Som.NOTAS: _pedidos["som|" + n] = func(): return Som.amostra(n)
	if tr.get("filme", false):
		var sem := hash(f.id)
		var nota := float(tr.get("plateia", -1.0))
		for n in ["sala", "vento", "plateia"]:
			if n == "plateia" and nota < 0: continue
			_pedidos["som|" + n] = func(): return Ambiente.ambiente(n, sem, nota)
	_cores()
	# O monitor pede só o plano selecionado. A sessão completa carrega o restante ao dar play.
	_catalogo = _pedidos
	_pedidos = {}
	for k in _tex.keys():
		if not _catalogo.has(k): _tex.erase(k)
	_pedir()


func _pedir() -> void:
	if _parado:
		var i := 0
		while i + 1 < ini.size() and ini[i + 1] <= t: i += 1
		for k in _juntos(cortes[i]).map(chave) + [chave_txt(cortes[i])]:
			if _catalogo.has(k): _pedidos[k] = true
	else:
		for k in _catalogo: _pedidos[k] = true
	# Som e letreiro primeiro, que são leves; os planos vêm na ordem da fita.
	var fila := _pedidos.keys()
	var ordem := []
	for letra in ["s", "t", "q"]: ordem.append_array(fila.filter(func(k): return k[0] == letra))
	if _desde == 0: _desde = Time.get_ticks_msec()
	for k in ordem:
		if _tex.has(k) or _pedidos_iniciados.has(k): continue
		_pedidos_iniciados[k] = true
		var funcao: Callable = _catalogo[k]
		_tarefas.append(WorkerThreadPool.add_task(func():
			_trava.lock()
			var parar := _cancelado
			_trava.unlock()
			if parar: return
			var r = funcao.call()
			_trava.lock()
			_feito[k] = r
			_trava.unlock()))


## As imagens que dividem a tela neste corte. O próprio corte vem primeiro.
func _juntos(c: Dictionary) -> Array:
	var v := [c]
	for x in c.get("junto", []): v.append(c.merged({"txt": "", "fx": {}, "junto": []}, true).merged(x, true))
	return v


func _falta() -> int:
	var n := 0
	for k in _pedidos: if not _tex.has(k): n += 1
	return n


## As imagens deste corte já chegaram?
func _chegou(k: int) -> bool:
	for c in _juntos(cortes[k]):
		if c.t == "quadro" and c.cena >= 0 and not _tex.has(chave(c)): return false
	return not _catalogo.has(chave_txt(cortes[k])) or _tex.has(chave_txt(cortes[k]))


## Dá para começar antes de tudo estar pronto? Só com o som inteiro e com cada plano que falta chegando antes da vez dele, com folga.
func _com_folga() -> bool:
	var prontas := 0
	for k in _pedidos:
		if _tex.has(k): prontas += int(k[0] == "q")
		elif k.begins_with("som|"): return false
	if tudo or prontas < 4: return false
	var cada := (Time.get_ticks_msec() - _desde) / 1000.0 / prontas * 1.35
	var vistas := {}
	for i in cortes.size():
		if ini[i] + cortes[i].dur < t: continue
		for c in _juntos(cortes[i]):
			for k in [chave(c), chave_txt(c)]:
				if not _pedidos.has(k) or _tex.has(k) or vistas.has(k): continue
				vistas[k] = true
				if vistas.size() * cada + 1.5 > ini[i] - t: return false
	return true


func chave(c: Dictionary) -> String:
	var fonte: String = c.get("fonte", "")
	if fonte == "" and c.t == "quadro" and c.cena >= 0:
		fonte = Producao.Negativo.tomada(f.cenas[c.cena]).get("id", "")
	return "q|%s|%d|%s|%d|%d" % [fonte, c.cena, c.plano, c.foco, c.sem]


func chave_txt(c: Dictionary) -> String:
	return "t|%s|%s|%s" % [c.t, c.txt, c.sub] if c.t != "titulo" or _titulo == "" else _titulo


func _recolhe() -> void:
	_trava.lock()
	var v := _feito
	_feito = {}
	if tocando and v.size() > 1:      # com a fita rodando, uma imagem por quadro, para não engasgar
		for k in v.keys().slice(1): _feito[k] = v[k]
		v = {v.keys()[0]: v.values()[0]}
	_trava.unlock()
	for k in v:
		var r = v[k]
		if r is Dictionary:
			para_tela(r)
			_tex[k] = r
		elif r is Image: _tex[k] = ImageTexture.create_from_image(r)
		else: _tex[k] = r


## Troca as imagens de um plano pronto por texturas.
static func para_tela(r: Dictionary) -> void:
	for q in r: if r[q] is Image: r[q] = ImageTexture.create_from_image(r[q])
	for ator in r.get("atores", []):
		for parte in ator.get("partes", {}).values(): parte.img = ImageTexture.create_from_image(parte.img)
		for modo in Interpretacao.ROSTOS:
			if ator.has(modo): ator[modo].img = ImageTexture.create_from_image(ator[modo].img)


func _som() -> void:
	if AudioServer.get_bus_index("Trailer") < 0:
		Sons.canal("Cena")       # precisa existir antes, para o volume das cenas valer aqui
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "Trailer")
		AudioServer.set_bus_send(i, "Cena")
		var ec := AudioEffectReverb.new()
		ec.room_size = 0.72
		ec.wet = 0.2
		ec.damping = 0.5
		AudioServer.add_bus_effect(i, ec)
		AudioServer.add_bus_effect(i, AudioEffectHardLimiter.new())
	for i in VOZES:
		var p := AudioStreamPlayer.new()
		p.bus = "Trailer"
		add_child(p)
		_vozes.append(p)
	_projetor = AudioStreamPlayer.new()
	_projetor.bus = "Trailer"
	add_child(_projetor)
	_sala = AudioStreamPlayer.new()
	_sala.bus = "Trailer"
	add_child(_sala)
	var mapa := cortes
	if tr.get("filme", false):
		mapa = cortes.duplicate(true)
		for c in mapa:
			# O título da cópia abre a sessão. O do trailer encerra a subida da trilha.
			if c.t == "titulo": c.t = "cartela"
	_notas = Som.partitura(mapa, Trailer.musica(f, tr), era)
	if _casa and era != "mudo" and cortes[0].t == "estudio" and marca.get("som", "fanfarra") != "silencio":   # a assinatura da casa toca por cima do começo da trilha
		var d: float = cortes[0].dur
		var abre := []
		for x in Abertura.partitura(_casa.marca):
			var s := (float(x[0]) - _da_casa(0.0, d)) / maxf(0.01, _da_casa(d, d) - _da_casa(0.0, d)) * d
			if s >= 0.0 and s < d - 0.2 and x[1] not in ["projetor", "drone"]: abre.append([s, x[1], x[2], x[3] * 0.8])
		if abre:
			_notas = abre + _notas.filter(func(q): return q[0] > d * 0.8)
			_notas.sort_custom(func(a, b): return a[0] < b[0])
	if tr.get("filme", false):
		var notas := []
		var i := 0
		for q in _notas:
			while i + 1 < ini.size() and ini[i + 1] <= q[0]: i += 1
			var p: Dictionary = cortes[i]
			var fim: float = ini[i] + p.dur
			if p.get("som", "") == "pausa" and q[0] > fim - 1.5: continue
			q[3] *= 0.35 if p.t == "quadro" else 0.56
			notas.append(q)
		_notas = notas


## O corte da marca é mais curto que a abertura inteira: a cena anda um pouco mais depressa e termina com o nome aceso.
func _da_casa(s: float, dura: float) -> float:
	var ate := minf(_casa.dur - 0.7, maxf(4.4, dura))
	return lerpf(maxf(0.0, ate - dura * 1.5), ate, clampf(s / maxf(dura, 0.01), 0.0, 1.0))


func _mostra_casa() -> void:
	if _casa == null: return
	var c: Dictionary = cortes[_atual]
	_casa.visible = c.t == "estudio"
	if not _casa.visible: return
	var s := t - ini[_atual]
	_casa.modulate.a = _b.modulate.a * (1.0 if _parado else clampf((c.dur - s) / 0.3, 0.0, 1.0))
	_casa.quadro(_da_casa(c.dur * 0.92 if _reduz or _parado else s, c.dur))


func _nota(q: Array) -> void:
	if _volume <= 0.0: return
	var a: AudioStream = _tex.get("som|" + q[1])
	if a == null: return
	var v: AudioStreamPlayer = _vozes[0]
	for x in _vozes:
		if not x.playing:
			v = x
			break
		if x.get_playback_position() / maxf(x.stream.get_length(), 0.01) > v.get_playback_position() / maxf(v.stream.get_length(), 0.01) if v.stream else false: v = x
	v.stream = a
	v.pitch_scale = clampf(pow(2.0, float(q[2]) / 12.0), 0.1, 4.0)
	v.volume_db = linear_to_db(maxf(0.001, float(q[3]) * 0.8 * _volume))
	v.play()


# ---------------------------------------------------------------- andamento

func toca() -> void:
	if _parado:
		_parado = false
		_pedir()
		if _falta():
			pronto = false
			_guia.visible = true
			return
	if t >= total: volta(0.0)
	tocando = true
	if _volume > 0.0: Trilha.cala(self)
	if pronto: _ambiencia()


func pausa() -> void:
	tocando = false
	Trilha.deixa(self)
	_projetor.stream_paused = true
	_sala.stream_paused = true
	for v in _vozes: v.stop()


func volta(para: float) -> void:
	t = clampf(para, 0.0, total)
	if _parado:
		_pedir()
		if _falta():
			pronto = false
			_guia.visible = true
	_n = 0
	while _n < _notas.size() and _notas[_n][0] < t - 0.001: _n += 1
	for v in _vozes: v.stop()
	_sala.stop()
	_ambiente = ""
	_atual = -1


func _process(dt: float) -> void:
	_recolhe()
	if not pronto:
		_espera += dt
		_guia.queue_redraw()
		if (_falta() > 0 and not _com_folga()) or (_espera < 2.0 and not _parado): return
		pronto = true
		_guia.visible = false
		volta(t)
		tocando = not _parado
		return
	if tr.get("prova_fx",false) and _parado and not _reduz: t=fposmod(t+dt,total)
	if tocando:
		var alvo := t + minf(dt, 0.1)
		var i := maxi(_atual, 0)
		while i < cortes.size() - 1 and ini[i + 1] <= alvo: i += 1
		var chegou := _chegou(i)
		if chegou: t = alvo      # a fita espera o plano que ainda está na revelação
		_guia.visible = not chegou and i == _atual
		if _guia.visible: _guia.queue_redraw()
		while _n < _notas.size() and _notas[_n][0] <= t:
			if _notas[_n][0] > t - 0.25: _nota(_notas[_n])
			_n += 1
		if t >= total:
			t = total
			tocando = false
			_projetor.stop()
			_sala.stop()
			for voz in _vozes: voz.stop()
			Trilha.deixa(self)
			acabou.emit()
	var k := 0
	while k < cortes.size() - 1 and ini[k + 1] <= t: k += 1
	_atual = k
	if k != _visto:
		_visto = k
		mudou_corte.emit(k)
		if _capitulos:
			for i in tr.capitulos.size():
				if tr.capitulos[i][0] <= k: _capitulos.select(i)
	if _tempo: _tempo.text = "%d:%02d  /  %d:%02d" % [int(t) / 60, int(t) % 60, int(total) / 60, int(total) % 60]
	if tocando:
		_ambiencia()
		var id := AudioServer.get_bus_index("Trailer")
		if id >= 0: pico_db = maxf(pico_db, AudioServer.get_bus_peak_volume_left_db(id, 0))
	_transita()
	(_pelicula.material as ShaderMaterial).set_shader_parameter("t", 0.0 if _reduz else t)
	var c: Dictionary = cortes[_atual]
	var letra := str(c.get("legenda", ""))
	if c.has("resposta") and (letra == "" or (c.resposta != "" and t - ini[k] >= float(c.dur) * 0.47)): letra = c.resposta
	_legenda.text = letra if _legendas else ""
	_efeitos_de_lente(c, t - ini[k])
	(_b.material as ShaderMaterial).set_shader_parameter("faixa", ((t - ini[_atual]) / c.dur * 1.9 - 0.45) if (c.t == "titulo" or c.t == "estudio" and _casa == null) and era != "mudo" and not _reduz else -1.0)
	_mostra_casa()
	_a.queue_redraw()
	_b.queue_redraw()
	if _barra.visible: _linha.queue_redraw()


## Como o plano novo toma o lugar do velho.
func _transita() -> void:
	var c: Dictionary = cortes[_atual]
	var s := t - ini[_atual]
	var q := _quadro.size
	_b.modulate = Color.WHITE
	_b.position = Vector2.ZERO
	_b.size = q
	_a.visible = false
	match c.trans:
		"fade":
			if s < 0.4 and _atual > 0:
				_a.visible = true
				_b.modulate.a = s / 0.4
		"cortina":
			if s < 0.45 and _atual > 0:
				_a.visible = true
				_b.size.x = q.x * smoothstep(0.0, 1.0, s / 0.45)
		"chicote":   # a câmera vira depressa e já está em outro lugar
			if s < 0.26 and _atual > 0 and not _reduz:
				var e := 1.0 - pow(1.0 - s / 0.26, 3.0)
				var l := 1.0 if _atual % 2 == 0 else -1.0
				_a.visible = true
				_a.position.x = -q.x * e * l
				_b.position.x = q.x * (1.0 - e) * l
	if c.trans != "chicote" or s >= 0.26: _a.position = Vector2.ZERO
	# tela dividida: cada fatia entra na sua vez
	for i in 2:
		var k := _atual - 1 + i
		var v: Array = cortes[k].get("junto", []) if k >= 0 else []
		var n := v.size() + 1
		for j in 4:
			var x: Control = _fatias[i * 4 + j]
			x.visible = n > 1 and j < n
			if not x.visible: continue
			var d: Array = DIVISAO[n][j]
			var folga := maxf(2.0, q.y * 0.006)
			var chega := 1.0 if _reduz else 1.0 - pow(1.0 - clampf((t - ini[k] - j * 0.13) / 0.24, 0.0, 1.0), 3.0)
			x.size = (Vector2(d[2], d[3]) * q - Vector2(folga, folga)).max(Vector2.ONE)
			x.position = Vector2(d[0], d[1]) * q + Vector2(folga, folga) * 0.5 + Vector2(0, (1.0 - chega) * q.y * (1.0 if j % 2 == 0 else -1.0))
			x.queue_redraw()


## Borrão do chicote, imagem que falha e o soco do corte forte.
func _efeitos_de_lente(c: Dictionary, s: float) -> void:
	var mat := _pelicula.material as ShaderMaterial
	var borra := 0.0
	var falha := 0.0
	var soco := 0.0
	if not _reduz:
		if c.trans == "chicote" and s < 0.26: borra = sin(PI * s / 0.26)
		if c.trans == "falha" and s < 0.34: falha = 1.0 - s / 0.34
		if (c.trans == "zoom" or (c.t == "titulo" and era == "atual")) and s < 0.3: soco = pow(1.0 - s / 0.3, 2.0) * 2.0
		elif c.parte == "climax" and c.t == "quadro" and era == "atual" and s < 0.14: soco = 1.0 - s / 0.14
	mat.set_shader_parameter("borra", borra)
	mat.set_shader_parameter("falha", falha)
	mat.set_shader_parameter("soco", soco)


func _pinta_fatia(no: Control, i: int, j: int) -> void:
	var k := _atual - 1 + i
	if not pronto or k < 0 or not no.visible: return
	var v := _juntos(cortes[k])
	if j < v.size(): _imagem(no, v[j], k, clampf(t - ini[k], 0.0, v[j].dur + 0.45), clampf((t - ini[k]) / maxf(v[j].dur, 0.01), 0.0, 1.1), no.size)


func _pinta(no: Control, k: int) -> void:
	if k < 0 or not pronto: return
	var c: Dictionary = cortes[k]
	var q := _quadro.size
	var s := clampf(t - ini[k], 0.0, c.dur + 0.45)
	var u := clampf(s / maxf(c.dur, 0.01), 0.0, 1.1)
	no.draw_rect(Rect2(Vector2.ZERO, q), Color.BLACK)
	if c.t == "quadro" and c.cena >= 0:
		if c.get("junto", []).is_empty(): _imagem(no, c, k, s, u, q)
		if c.txt != "":
			var l: Texture2D = _tex.get(chave_txt(c))
			if l:
				var e := 1.0 + 0.7 * pow(1.0 - clampf(s / 0.22, 0.0, 1.0), 2.0)
				no.draw_texture_rect(l, _meio(q, e), false, Color(1, 1, 1, clampf(s / 0.12, 0, 1)))
	elif c.t != "preto" and not (c.t == "estudio" and _casa):
		if era != "mudo" and c.t not in ["estudio", "classifica"]: _atras(no, k, s, u, q)
		var l: Texture2D = _tex.get(chave_txt(c))
		if l:
			var some := clampf((c.dur - s) / 0.25, 0.0, 1.0) if era != "mudo" and c.t != "titulo" else 1.0
			match c.t:
				"estudio": no.draw_texture_rect(l, _meio(q, 1.0 + 0.06 * u), false, Color(1, 1, 1, clampf(s / 0.8, 0, 1) * some))
				"titulo":
					var soco := 1.0 + (0.5 * pow(1.0 - clampf(s / 0.18, 0.0, 1.0), 2.0) if era in ["atual", "video", "moderno"] and not _reduz else 0.0)
					no.draw_texture_rect(l, _meio(q, soco * (0.94 + 0.09 * u)), false, Color(1, 1, 1, clampf(s / 0.1, 0, 1)))
					if not _reduz and era in ["atual", "video"]: no.draw_rect(Rect2(Vector2.ZERO, q), Color(1, 1, 1, 0.75 * pow(1.0 - clampf(s / 0.3, 0.0, 1.0), 2.0)))
				_: no.draw_texture_rect(l, _meio(q, (0.96 + 0.07 * u) if era != "mudo" and c.t != "classifica" else 1.0), false, Color(1, 1, 1, clampf(s / (0.35 if era != "atual" else 0.18), 0, 1) * some))
	if _reduz: return
	match c.trans:
		"flash":
			if s < 0.22: no.draw_rect(Rect2(Vector2.ZERO, q), Color(1, 1, 1, 0.85 * (1.0 - s / 0.22)))
			if s < 0.7 and era in ["atual", "video"]:   # reflexo comprido da lente
				var a := pow(1.0 - s / 0.7, 2.0)
				var cor: Color = _cores()[3].lightened(0.4)
				var o := q * Vector2(0.3 + 0.4 * float(k % 2) + s * 0.1, 0.36)
				no.draw_texture_rect(_disco(), Rect2(o - Vector2(q.x * 0.9, q.y * 0.012), Vector2(q.x * 1.8, q.y * 0.024)), false, Color(cor, a))
				_mancha(no, o, q.y * 0.22, Color(cor, a * 0.8))
		"zoom":
			if s < 0.2: no.draw_rect(Rect2(Vector2.ZERO, q), Color(1, 1, 1, 0.3 * (1.0 - s / 0.2)))
		"queima":   # a película pega fogo e a imagem nova sai de dentro da mancha
			if s < 0.6:
				var a := 1.0 - s / 0.6
				for i in 7:
					var o := q * Vector2(float(hash([k, i]) % 100) / 100.0, float(hash([k, i, 1]) % 100) / 100.0)
					_mancha(no, o, q.y * (0.35 + 0.9 * a), Color(1.0, 0.5 + 0.09 * (i % 4), 0.16, a * 0.75))
				no.draw_rect(Rect2(Vector2.ZERO, q), Color(1.0, 0.93, 0.76, pow(a, 3.0)))
		"preto": if s < 0.3: no.draw_rect(Rect2(Vector2.ZERO, q), Color(0, 0, 0, 1.0 - s / 0.3))
		"iris":
			var fecha := clampf((c.dur - s) / 0.45, 0.0, 1.0)
			var raio := q.length() * 0.55 * minf(smoothstep(0.0, 0.55, s) * 1.02, fecha)
			if raio < q.length() * 0.54: _iris(no, q, raio)


## Um plano do filme, em camadas, no espaço de q.
func _imagem(no: Control, c: Dictionary, k: int, s: float, u: float, q: Vector2) -> void:
	no.draw_rect(Rect2(Vector2.ZERO, q), Color.BLACK)
	var x = _tex.get(chave(c))
	if x:
		_camada(no, x.fundo, c, s, u, 0.55, q)
		_luz_ambiente(no, x, q, s, u, c)
		if not _reduz and x.get("ar", "") == "luzes": _clima(no, "luzes", s, q, k)
		_camada(no, x.gente, c, s, u, 1.0, q)
		for ator in x.get("atores", []): _interpreta(no, ator, c, s, u, q)
		_camada(no, x.frente, c, s, u, 2.1, q)
		if x.get("feixe", 0.0) != 0.0 and not _reduz and era not in ["mudo"]: _feixes(no, q, s, float(x.feixe), k)
		if x.projetando and not _reduz:
			no.draw_rect(Rect2(Vector2.ZERO, q), Color(0.42, 0.26, 0.11, 0.09 + 0.053 * sin(17.0 * s)))
			for j in 3:
				var x1 := q.x * (0.18 + j * 0.26 + 0.002 * sin(13.1 * s + j))
				no.draw_line(Vector2(x1, 0), Vector2(x1 + 2, q.y), Color(1.0, 0.95, 0.79, 0.13), 1.5)
		if not _reduz and x.get("ar", "") not in ["", "luzes"]: _clima(no, x.ar, s, q, k)
		if not _reduz and era == "moderno" and k % 4 == 1: _mancha(no, q * Vector2(1.02 - 0.3 * u, 0.2 + 0.3 * u), q.y * 0.9, Color(1.0, 0.45, 0.12, 0.42 * sin(PI * minf(u, 1.0))))
	var efeito: Dictionary=c.get("fx",{})
	if efeito and not ((ocultar_fortes or _copia_cortada) and efeito.tipo in ["gore","sangue","nudez"]):
		EfeitosCena.projetar(no,q,efeito,s,u,c.sem,_reduz,_disco())


## Atrás do letreiro, um lugar do filme quase apagado e o ar se mexendo.
func _atras(no: Control, k: int, s: float, u: float, q: Vector2) -> void:
	var tx: Texture2D = null
	for d in range(1, cortes.size()):
		for j in [k - d, k + d]:
			if tx == null and j >= 0 and j < cortes.size() and cortes[j].t == "quadro" and cortes[j].cena >= 0 and cortes[j].plano in ["close", "dois", "ombro", "vazio", "olhos", "espelho"]:
				var x = _tex.get(chave(cortes[j]))
				if x: tx = x.fundo
		if tx: break
	if tx:
		var forca: float = {"classico": 0.42, "moderno": 0.3, "video": 0.3}.get(era, 0.24) * clampf(s / 0.4, 0.0, 1.0)
		var tam := Vector2(maxf(q.x, q.y * 16.0 / 9.0), maxf(q.x, q.y * 16.0 / 9.0) * 9.0 / 16.0) * (1.25 - 0.1 * u)
		no.draw_texture_rect(tx, Rect2(q * 0.5 - tam * 0.5, tam), false, Color(forca, forca, forca * 1.05))
	_clima(no, {"acao": "brasas", "terror": "nevoa", "suspense": "nevoa", "policial": "nevoa", "romance": "luzes", "musical": "luzes"}.get(_genero, "po"), s, q, k, 0.6)


## O relógio vem da película. Buscar o mesmo segundo produz a mesma piscada mesmo após salvar.
static func expressao(ator: Dictionary, c: Dictionary, s: float) -> String:
	var a := s + float(c.get("origem", 0.0))
	if fposmod(a + 4.2 * float(ator.ritmo), 2.6 + float(ator.ritmo)) < 0.12: return "pisca"
	var fala: bool = int(ator.papel) == int(c.get("locutor", c.foco))
	var comeca: float = float(c.dur) * 0.47 if c.get("resposta", "") != "" and c.get("legenda", "") != "" else 0.26
	if c.dur > 0.8 and fala and s > comeca and s < c.dur - 0.36 and fmod(a, 2.5) < 1.84:
		return "fala" if sin(a * 25.0) + 0.46 * cos(a * 9.0) > 0.0 else ""
	if not fala and fmod(a + float(ator.ritmo), 4.0) > 2.45: return "escuta"
	return ""


## Raios de luz que cruzam o quadro e um brilho que passeia pela lente.
func _feixes(no: Control, q: Vector2, s: float, lado: float, k: int) -> void:
	var cor: Color = _cores()[2].lerp(_cores()[3], 0.35).lightened(0.25)
	if _formato in ["mudo", "pb"]: cor = Luz._cinza(cor)
	var o := q * Vector2(0.5 - 0.46 * lado, -0.12)
	for i in 6:
		var a := PI * 0.5 - lado * (0.16 + i * 0.13 + 0.02 * sin(s * 0.5 + i * 1.7))
		var larg := 0.028 + 0.018 * float(hash([k, i]) % 7) / 7.0
		var forca := 0.085 + 0.05 * sin(s * 0.9 + i * 2.1)
		var l := q.length() * 1.2
		no.draw_polygon(PackedVector2Array([o, o + Vector2.from_angle(a - larg) * l, o + Vector2.from_angle(a + larg) * l]), PackedColorArray([Color(cor, forca), Color(cor, 0.0), Color(cor, 0.0)]))
	_mancha(no, o + Vector2(0, q.y * 0.1), q.y * 0.55, Color(cor, 0.16 + 0.03 * sin(s)))


func _luz_ambiente(no: Control, x: Dictionary, q: Vector2, s: float, u: float, c: Dictionary) -> void:
	var r := Rect2(Vector2.ZERO, q)
	if x.luz == "fria": no.draw_rect(r, Color(0.01, 0.18, 0.32, 0.24))
	if x.luz == "quente": no.draw_rect(r, Color(0.56, 0.2, 0.04, 0.12))
	if _reduz: return
	if x.luz == "projetor" and not x.projetando:
		var fonte := Vector2(0.50, 0.42) if x.cabine else Vector2(0.025, 0.24)
		var centro := _visor(c, s, u, 0.55, q)
		_mancha(no, centro.position + centro.size * fonte, q.y * 0.43, Color(0.7, 0.85, 1.0, 0.15 + 0.044 * sin(s * 19.0)))


func _interpreta(no: Control, ator: Dictionary, c: Dictionary, s: float, u: float, q: Vector2) -> void:
	if ator.has("partes"):
		Interpretacao.desenhar(no, ator, c, s, _visor(c, s, u, 1.0, q), _reduz)
		return
	var modo := expressao(ator, c, s) if not _reduz else ""
	var folha: Dictionary = ator.get(modo, ator[""])
	var respira := sin(s * (1.4 + float(ator.ritmo)) + 7.0 * float(ator.ritmo))
	if c.plano in ["geral", "contra"] or _reduz: respira = 0.0
	var r: Rect2 = folha.rect
	r.position.y += respira * 1.6
	_camada(no, folha.img, c, s, u, 1.0, q, r)


func _ambiencia() -> void:
	if era in ["mudo", "classico"]:
		if not _projetor.playing:
			_projetor.stream = _tex["som|projetor"]
			_projetor.play()
		_projetor.volume_db = linear_to_db(maxf(0.00001, _volume * (0.09 if era == "mudo" else 0.03)))
		_projetor.stream_paused = false
	if not tr.get("filme", false) or _atual < 0 or _formato == "mudo": return
	var p: Dictionary = cortes[_atual]
	var q: Dictionary = tr.imagens.get(p.get("fonte", ""), {})
	var tipo := "projetor" if q.get("luz", "") == "projetor" else ("vento" if q.get("ext", false) else "sala")
	if p.t == "preto": tipo = ""
	if p.t == "credito" and _tex.has("som|plateia"): tipo = "plateia"
	if _atual > 0 and t - ini[_atual] < 0.9 and cortes[_atual - 1].get("som", "") == "ponte" and _ambiente != "": tipo = _ambiente
	if tipo != _ambiente:
		_ambiente = tipo
		_sala.stop()
		if tipo != "":
			_sala.stream = _tex["som|" + tipo]
			_sala.pitch_scale = 0.93 if era == "classico" else 1.0
			_sala.play()
	_sala.stream_paused = false
	var silencio := smoothstep(0.14, 1.15, ini[_atual] + float(p.dur) - t) if p.get("som", "") == "pausa" else 1.0
	_sala.volume_db = linear_to_db(maxf(0.00001, _volume * (0.095 if tipo == "projetor" else (0.22 if tipo == "plateia" else 0.12)) * silencio))


static var _bola: GradientTexture2D


static func _disco() -> Texture2D:
	if _bola == null:
		_bola = GradientTexture2D.new()
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.42), Color(1, 1, 1, 0)])
		_bola.gradient = g
		_bola.fill = GradientTexture2D.FILL_RADIAL
		_bola.fill_from = Vector2(0.5, 0.5)
		_bola.fill_to = Vector2(1.0, 0.5)
		_bola.width = 128
		_bola.height = 128
	return _bola


func _mancha(no: Control, o: Vector2, r: float, cor: Color) -> void:
	no.draw_texture_rect(_disco(), Rect2(o - Vector2(r, r), Vector2(r, r) * 2.0), false, cor)


## Poeira, brasas, neve, chuva, névoa e luzes desfocadas, em movimento.
func _clima(no: Control, nome: String, s: float, q: Vector2, k: int, forca := 1.0) -> void:
	var c := _cores()
	var pb: bool = _formato in ["mudo", "pb"]
	var al := func(i: int, j: int) -> float: return float(hash([k, i, j]) % 9973) / 9973.0
	var vento := 1.0 if k % 2 == 0 else -1.0
	for i in {"po": 46, "brasas": 54, "neve": 110, "chuva": 120, "nevoa": 11, "luzes": 15}[nome]:
		var a: float = al.call(i, 0)
		var b: float = al.call(i, 1)
		var z: float = al.call(i, 2)   # perto ou longe
		match nome:
			"po":
				var p := Vector2(fposmod(a + s * 0.02 * vento * (0.5 + z), 1.0), fposmod(b + 0.012 * sin(s * 0.8 + i), 1.0)) * q
				_mancha(no, p, q.y * (0.003 + 0.009 * z * z), Color(c[2], forca * (0.25 + 0.55 * absf(sin(s * 1.3 + i)))))
			"brasas":
				var y := fposmod(b - s * (0.12 + 0.28 * z), 1.0)
				var p := Vector2(fposmod(a + 0.03 * sin(s * 2.2 + i) + s * 0.05 * vento, 1.0), y) * q
				var cor: Color = Luz._cinza(c[2]) if pb else Color(1.0, 0.55 + 0.3 * z, 0.2)
				_mancha(no, p, q.y * (0.006 + 0.012 * z), Color(cor, forca * y * 0.5))
				no.draw_circle(p, q.y * (0.0012 + 0.0022 * z), Color(cor.lightened(0.4), forca * y))
			"neve": _mancha(no, Vector2(fposmod(a + 0.02 * sin(s + i) + s * 0.05 * vento, 1.0), fposmod(b + s * (0.1 + 0.2 * z), 1.1) - 0.05) * q, q.y * (0.004 + 0.016 * z * z * z), Color(1, 1, 1, forca * 0.85))
			"chuva":
				var p := Vector2(a * 1.2 - 0.1, fposmod(b + s * (1.6 + 1.4 * z), 1.2) - 0.1) * q
				no.draw_line(p, p + Vector2(-0.02 * vento, 0.1) * q.y * (0.6 + z), Color(c[2].lightened(0.3), forca * (0.12 + 0.24 * z)), maxf(1.0, q.y * 0.0018), true)
			"nevoa":
				var r := q.x * (0.16 + 0.2 * z)
				var p := Vector2(fposmod(a + s * 0.018 * vento * (0.4 + z), 1.0) * 1.4 - 0.2, 0.62 + 0.4 * b) * q
				no.draw_texture_rect(_disco(), Rect2(p - Vector2(r, r * 0.34), Vector2(r, r * 0.34) * 2.0), false, Color(c[1].lerp(c[2], 0.4), forca * 0.17))
			"luzes":
				var p := Vector2(a + 0.02 * sin(s * 0.5 + i), b * 0.7 + 0.015 * cos(s * 0.4 + i)) * q
				no.draw_circle(p, q.y * (0.02 + 0.05 * z), Color(c[3].lerp(c[2], b), forca * (0.08 + 0.12 * absf(sin(s * 0.7 + i * 2.0)))), true, -1, true)


func _meio(q: Vector2, e: float) -> Rect2:
	return Rect2(q * 0.5 - q * e * 0.5, q * e)


static func _suaviza(u: float) -> float:
	return u * u * (3.0 - 2.0 * u) * 0.55 + u * 0.45


func _camada(no: Control, tx: Texture2D, c: Dictionary, s: float, u: float, fundo: float, q: Vector2, recorte := Rect2()) -> void:
	var rect := _visor(c, s, u, fundo, q)
	if recorte.has_area():
		var escala := rect.size / Vector2(_tela_larg, roundf(_tela_larg * 9.0 / 16.0))
		rect = Rect2(rect.position + recorte.position * escala, recorte.size * escala)
	no.draw_texture_rect(tx, rect, false)


func _visor(c: Dictionary, s: float, u: float, fundo: float, q: Vector2) -> Rect2:
	var k := _suaviza(clampf(u, 0.0, 1.1))
	var z := 1.05
	var d := Vector2.ZERO
	var anda := clampf(c.dur / 3.0, 0.35, 1.0)
	match c.mov:
		"aprox": z = 1.04 + 0.13 * k * anda * fundo
		"afasta": z = 1.04 + 0.13 * (1.0 - k * anda) * fundo
		"dir": d.x = (0.5 - k) * 0.07 * fundo * anda
		"esq": d.x = (k - 0.5) * 0.07 * fundo * anda
		"sobe": d.y = (k - 0.5) * 0.07 * fundo * anda
		"desce": d.y = (0.5 - k) * 0.07 * fundo * anda
		"treme":
			z = 1.09 + 0.05 * k * fundo
			d = Vector2(_ruido.get_noise_2d(s * 420.0, 3.0), _ruido.get_noise_2d(7.0, s * 420.0)) * 0.028 * (0.6 + 0.4 * fundo)
	if c.mov in ["dir", "esq", "sobe", "desce"]: z = 1.03 + 0.1 * fundo
	# Câmera de verdade nunca está parada: respira no ombro do operador, e mais de perto do que de longe.
	if c.mov != "treme" and era not in ["mudo", "classico"]:
		var nervo: float = {"acao": 1.9, "terror": 1.5, "suspense": 1.3, "policial": 1.3}.get(_genero, 0.8)
		var x := s * 62.0 + float(c.get("sem", 0) % 97) * 31.0
		d += Vector2(_ruido.get_noise_2d(x, 11.0), _ruido.get_noise_2d(23.0, x * 1.13) * 0.8) * 0.0052 * nervo * (0.45 + 0.55 * fundo)
	# o quadro é 16:9 e cobre a tela inteira, seja ela larga ou quadrada
	if c.mov == "fixo" and fundo > 0.8: z += 0.018 * k
	if c.trans == "zoom" and s < 0.3: z += 0.55 * pow(1.0 - s / 0.3, 3.0)
	if _reduz:
		z = 1.0
		d = Vector2.ZERO
	var base := maxf(q.x, q.y * 16.0 / 9.0)
	var tam := Vector2(base, base * 9.0 / 16.0) * z
	return Rect2(q * 0.5 - tam * 0.5 + d * base, tam)


func _iris(no: Control, q: Vector2, raio: float) -> void:
	var o := q * 0.5
	var fora := q.length()
	for i in 48:
		var a := TAU * i / 48.0
		var b := TAU * (i + 1) / 48.0
		no.draw_colored_polygon(PackedVector2Array([o + Vector2.from_angle(a) * raio, o + Vector2.from_angle(b) * raio, o + Vector2.from_angle(b) * fora, o + Vector2.from_angle(a) * fora]), Color.BLACK)


## Contagem de película enquanto os quadros são revelados.
func _contagem() -> void:
	var q := _guia.size
	if q.x < 1 or q.y < 1: return
	var o := q * 0.5
	var r := q.y * 0.36
	_guia.draw_rect(Rect2(Vector2.ZERO, q), Color("b9b4a6"))
	var volta_ := fmod(_espera, 1.0)
	var p := PackedVector2Array([o])
	for i in 41: p.append(o + Vector2.from_angle(-PI / 2 + TAU * volta_ * i / 40.0) * q.length())
	if volta_ > 0.02 and not Geometry2D.triangulate_polygon(p).is_empty():
		_guia.draw_colored_polygon(p, Color("8d897d"))
	_guia.draw_line(Vector2(0, o.y), Vector2(q.x, o.y), Color("2a2824"), 2.0)
	_guia.draw_line(Vector2(o.x, 0), Vector2(o.x, q.y), Color("2a2824"), 2.0)
	for k in [1.0, 0.88]: _guia.draw_arc(o, r * k, 0, TAU, 64, Color("f4f1e6"), 5.0, true)
	var falta := 1.0 - float(_pedidos.size() - _falta()) / maxf(_pedidos.size(), 1.0)
	var n := clampi(int(ceil(falta * 5.0)), 1, 5)
	var tam := int(r * 1.25)
	var ft := Letras.fonte("LeagueGothic")
	var larg := ft.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	_guia.draw_string(ft, o + Vector2(-larg * 0.5, tam * 0.37), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color("1c1a17"))


# ---------------------------------------------------------------- comandos

func _comandos() -> Control:
	var linha := Control.new()
	_linha = linha
	linha.custom_minimum_size = Vector2(100, 24)
	Ui.cresce(linha)
	linha.size_flags_vertical = SIZE_SHRINK_CENTER
	linha.draw.connect(func():
		var w := linha.size.x
		var y := 12.0
		linha.draw_rect(Rect2(0, y - 3, w, 6), Color(1, 1, 1, 0.16))
		linha.draw_rect(Rect2(0, y - 3, w * t / maxf(total, 0.01), 6), Ui.AMARELO)
		for i in range(1, cortes.size()): linha.draw_rect(Rect2(w * ini[i] / total, y - 5, 1, 10), Color(0, 0, 0, 0.7) if ini[i] < t else Color(1, 1, 1, 0.35))
		linha.draw_circle(Vector2(w * t / maxf(total, 0.01), y), 7, Color.WHITE, true, -1, true))
	linha.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT): volta(total * clampf(e.position.x / linha.size.x, 0, 1)))
	var l := Ui.linha([Ui.bot_ic("play", func(): pausa() if tocando else toca(), "Tocar e parar"), Ui.bot_ic("repetir", func(): volta(0.0); toca(), "Do começo"), linha], 8)
	if not _copia_cortada and cortes.any(func(p):return p.get("fx",{}).get("tipo","") in ["sangue","nudez","gore"]):
		var ocultar:=CheckButton.new()
		ocultar.text="Suavizar"
		ocultar.tooltip_text="Ocultar sangue, gore e nudez nesta sessão."
		ocultar.toggled.connect(func(v):ocultar_fortes=v; _a.queue_redraw(); _b.queue_redraw())
		l.add_child(ocultar)
	var som := HSlider.new()
	som.min_value = 0.0
	som.max_value = 1.0
	som.step = 0.05
	som.value = _volume
	som.custom_minimum_size.x = 90
	som.size_flags_vertical = SIZE_SHRINK_CENTER
	som.tooltip_text = "Volume"
	som.value_changed.connect(func(v):
		for voz in _vozes:
			if voz.playing: voz.stop()
		_volume = v)
	if cheio:
		_tempo = Ui.rot("", 14, Ui.CINZA)
		l.add_child(_tempo)
		if tr.get("capitulos", []):
			_capitulos = Ui.opcoes(tr.capitulos.map(func(x): return x[1]), 0, func(i): volta(ini[tr.capitulos[i][0]]))
			_capitulos.clip_text = true
			_capitulos.custom_minimum_size.x = 178
			l.add_child(_capitulos)
			var sub := Ui.bot("Legendas", func(): _legendas = not _legendas)
			sub.toggle_mode = true
			sub.button_pressed = true
			l.add_child(sub)
		var mov := Ui.bot("Reduzir movimento", func(): _reduz = not _reduz)
		mov.toggle_mode = true
		l.add_child(mov)
	l.add_child(som)
	if cheio: l.add_child(Ui.bot("Fechar", func(): fechar.emit()))
	return Ui.margem(l, 12, 2, 12, 4)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and pronto: pausa() if tocando else toca()


func _unhandled_key_input(e: InputEvent) -> void:
	if not cheio or not e.is_pressed(): return
	var v := get_viewport()    # Esc tira a sala da árvore
	if e.keycode == KEY_ESCAPE: fechar.emit()
	elif e.keycode == KEY_SPACE and pronto: pausa() if tocando else toca()
	elif e.keycode == KEY_LEFT: volta(t - 5.0)
	elif e.keycode == KEY_RIGHT: volta(t + 5.0)
	elif e.keycode == KEY_HOME: volta(0.0)
	v.set_input_as_handled()
