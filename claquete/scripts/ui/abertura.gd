class_name Abertura
extends Control
## A vinheta animada do estúdio: o logotipo aparece dentro de uma cena desenhada quadro a quadro, com assinatura sonora.
## Tudo depende só do tempo t, então a mesma abertura pode tocar ao vivo, parar num quadro ou sair em vídeo.
## As cenas são desenhadas numa folha de 1920 por 1080 e cabem em qualquer tela.

const W := 1920.0
const H := 1080.0
const LISTA := {   # id: [nome, descrição, duração]
	"nascer": ["Nascer do sol", "O sol sobe atrás do símbolo e o mar acende.", 7.0], "projecao": ["Projeção", "Contagem de película, feixe de luz e poeira.", 7.0], "bobina": ["Giro de bobina", "A fita corre entre dois rolos e para no seu quadro.", 6.8],
	"holofotes": ["Noite de estreia", "Holofotes varrem o céu sobre a cidade.", 7.0], "cortina": ["Cortina de veludo", "A cortina abre e o refletor acha o logotipo.", 6.8], "neon": ["Neon na chuva", "Os tubos piscam até firmar numa parede molhada.", 6.8],
	"constelacao": ["Constelação", "As estrelas se ligam por linhas de luz.", 7.2], "farol": ["Farol na tempestade", "O facho passa e revela o nome entre as ondas.", 7.2], "forja": ["Forja", "Metal em brasa esfria debaixo de faíscas.", 7.0],
	"tinta": ["Tinta no papel", "Gotas de tinta se abrem e formam o desenho.", 6.8], "lacre": ["Carta lacrada", "O carimbo desce sobre a cera quente.", 6.4], "recortes": ["Livro de recortes", "Morros de papel se levantam em camadas.", 6.8],
	"fliperama": ["Fliperama", "Quadradinhos caem e montam o logotipo.", 6.6], "fita": ["Fita de vídeo", "Chuvisco, listras e uma imagem que se acerta.", 6.4], "vitral": ["Vitral", "Cacos coloridos se encaixam contra a luz.", 7.0], "relampago": ["Relâmpago", "Cada clarão mostra um pedaço da montanha.", 6.8],
	"livre": ["Monte a sua", "Você escolhe o fundo, a entrada do logotipo e até quatro efeitos.", 6.2]}
const SONS := {"fanfarra": "Fanfarra", "cordas": "Orquestra", "piano": "Piano solo", "sino": "Coro e sinos", "caixinha": "Caixinha de música", "orgao": "Órgão de cinema", "sinte": "Sintetizador", "tambor": "Tambores", "impacto": "Impacto", "suspense": "Cordas em suspense", "coro": "Coro", "trovao": "Trovão", "projetor": "Só o projetor", "silencio": "Silêncio"}
## Assinatura sonora: [segundo, instrumento, semitons, volume]. O acorde grande cai junto com o nome.
const NOTAS := {
	"fanfarra": [[0.0, "tarola", 0, 0.25], [0.12, "tarola", 0, 0.28], [0.24, "tarola", 0, 0.32], [0.36, "tarola", 0, 0.36], [0.5, "metais", 0, 0.5], [0.5, "bumbo", 0, 0.6], [0.95, "metais", 0, 0.45], [1.15, "metais", 4, 0.5], [1.4, "metais", 7, 0.55], [1.9, "metais", 5, 0.5], [2.4, "metais", 12, 0.75], [2.4, "metais", 7, 0.6], [2.4, "metais", 4, 0.6], [2.4, "metais", -12, 0.7], [2.4, "prato", 0, 0.5], [2.4, "bumbo", 0, 0.9], [2.4, "cordas", 0, 0.5], [3.4, "metais", 12, 0.6], [3.4, "metais", 16, 0.6], [3.4, "metais", 7, 0.55], [3.4, "metais", 0, 0.55], [3.4, "prato", 0, 0.6], [3.4, "boom", 0, 0.5], [3.4, "cordas", 12, 0.5], [3.4, "cordas", 4, 0.5]],
	"cordas": [[0.2, "cordas", -12, 0.45], [0.2, "cordas", -5, 0.4], [1.1, "pizzicato", 0, 0.4], [1.3, "pizzicato", 4, 0.4], [1.5, "pizzicato", 7, 0.42], [1.7, "pizzicato", 12, 0.45], [2.4, "cordas", 0, 0.6], [2.4, "cordas", 5, 0.55], [2.4, "cordas", 9, 0.55], [2.4, "bumbo", 0, 0.5], [3.4, "cordas", 0, 0.65], [3.4, "cordas", 4, 0.6], [3.4, "cordas", 7, 0.6], [3.4, "cordas", 12, 0.6], [3.4, "coro", 12, 0.4], [3.4, "prato", 0, 0.35]],
	"piano": [[0.4, "piano", 0, 0.5], [0.8, "piano", 7, 0.45], [1.2, "piano", 12, 0.5], [1.6, "piano", 14, 0.5], [2.0, "piano", 7, 0.4], [2.4, "piano", 16, 0.65], [2.4, "piano", 9, 0.5], [2.4, "piano", -3, 0.55], [3.4, "piano", 12, 0.6], [3.4, "piano", 7, 0.5], [3.4, "piano", 4, 0.5], [3.4, "piano", -12, 0.6], [4.2, "piano", 24, 0.3]],
	"sino": [[0.2, "coro", 0, 0.4], [0.2, "coro", 7, 0.35], [1.0, "sino", 0, 0.35], [1.5, "sino", 4, 0.35], [2.0, "sino", 7, 0.38], [2.4, "coro", 5, 0.5], [2.4, "coro", 9, 0.45], [2.4, "sino", 12, 0.5], [3.4, "coro", 7, 0.5], [3.4, "coro", 12, 0.55], [3.4, "coro", 16, 0.45], [3.4, "sino", 0, 0.5], [3.4, "sino", 7, 0.4], [4.1, "sino", 19, 0.2]],
	"caixinha": [[0.3, "pizzicato", 12, 0.5], [0.6, "pizzicato", 16, 0.5], [0.9, "pizzicato", 19, 0.5], [1.2, "pizzicato", 24, 0.55], [1.5, "pizzicato", 19, 0.45], [1.8, "pizzicato", 16, 0.45], [2.1, "pizzicato", 17, 0.5], [2.4, "sino", 12, 0.4], [2.4, "pizzicato", 21, 0.55], [2.7, "pizzicato", 23, 0.5], [3.0, "pizzicato", 26, 0.5], [3.4, "sino", 12, 0.45], [3.4, "pizzicato", 24, 0.6], [3.4, "pizzicato", 16, 0.5], [3.4, "piano", 0, 0.35]],
	"orgao": [[0.3, "orgao", 0, 0.45], [0.3, "orgao", 7, 0.4], [1.3, "orgao", 5, 0.45], [1.3, "orgao", 9, 0.4], [2.4, "orgao", 7, 0.5], [2.4, "orgao", 11, 0.45], [2.4, "orgao", 14, 0.45], [3.4, "orgao", 0, 0.55], [3.4, "orgao", 12, 0.5], [3.4, "orgao", 16, 0.5], [3.4, "orgao", 19, 0.45], [3.4, "orgao", -12, 0.6], [3.4, "prato", 0, 0.25]],
	"sinte": [[0.0, "drone", 0, 0.35], [0.4, "sinte", 0, 0.4], [0.6, "sinte", 7, 0.4], [0.8, "sinte", 12, 0.4], [1.0, "sinte", 15, 0.4], [1.2, "sinte", 12, 0.4], [1.4, "sinte", 19, 0.42], [1.6, "sinte", 15, 0.42], [1.8, "sinte", 24, 0.45], [2.0, "sinte", 19, 0.45], [2.4, "sinte", -4, 0.6], [2.4, "sinte", 3, 0.5], [2.4, "sinte", 8, 0.5], [2.4, "bumbo", 0, 0.8], [2.4, "baixo", -4, 0.8], [3.4, "sinte", 0, 0.6], [3.4, "sinte", 7, 0.5], [3.4, "sinte", 16, 0.5], [3.4, "baixo", 0, 0.9], [3.4, "bumbo", 0, 0.9], [3.4, "coro", 12, 0.35], [3.4, "prato", 0, 0.35]],
	"tambor": [[0.2, "bumbo", -5, 0.6], [0.5, "bumbo", -5, 0.5], [0.7, "tarola", -8, 0.3], [0.9, "bumbo", -5, 0.7], [1.2, "bumbo", 0, 0.5], [1.35, "bumbo", 0, 0.5], [1.5, "tarola", -8, 0.4], [1.7, "bumbo", -5, 0.8], [1.95, "tarola", -5, 0.4], [2.1, "tarola", -5, 0.5], [2.25, "tarola", -3, 0.6], [2.4, "boom", 5, 0.9], [2.4, "metais", -12, 0.5], [2.9, "bumbo", -5, 0.6], [3.1, "tarola", -5, 0.5], [3.4, "boom", 0, 1.0], [3.4, "prato", 0, 0.5], [3.4, "coro", 0, 0.4]],
	"impacto": [[0.0, "drone", 0, 0.5], [0.0, "subida", 0, 0.7], [2.4, "braam", 0, 0.75], [2.4, "boom", 0, 1.0], [3.4, "braam", -4, 0.6], [3.4, "boom", -4, 0.8], [3.4, "coro", 3, 0.35], [4.4, "tique", 0, 0.3]],
	"projetor": [[0.0, "projetor", 0, 0.5], [1.0, "projetor", 0, 0.5], [2.0, "projetor", 0, 0.5], [3.0, "projetor", 0, 0.45], [4.0, "projetor", 0, 0.4], [5.0, "projetor", 0, 0.3], [2.4, "tique", 0, 0.4], [3.4, "piano", 0, 0.35]],
	"suspense": [[0.2, "cordas", 0, 0.4], [0.9, "cordas", 1, 0.42], [1.6, "cordas", 6, 0.5], [2.4, "cordas", 7, 0.55], [2.4, "bumbo", -5, 0.6], [2.9, "pizzicato", 12, 0.5], [3.1, "pizzicato", 0, 0.55], [3.4, "cordas", -5, 0.5], [3.4, "piano", -12, 0.5]],
	"coro": [[0.2, "coro", 0, 0.4], [0.2, "coro", -5, 0.35], [1.3, "coro", 4, 0.45], [2.4, "coro", 7, 0.55], [2.4, "coro", 0, 0.5], [2.4, "bumbo", 0, 0.45], [3.4, "coro", 12, 0.55], [3.4, "coro", 4, 0.45], [3.4, "orgao", 0, 0.3]],
	"trovao": [[0.0, "drone", 0, 0.45], [0.5, "estatica", 0, 0.3], [0.7, "boom", -5, 0.9], [0.9, "prato", -12, 0.4], [2.4, "boom", 0, 0.8], [2.4, "braam", -5, 0.5], [3.4, "cordas", -12, 0.4], [3.4, "cordas", -11, 0.3]],
	"silencio": []}

signal acabou
var marca := {}
var id := "nascer"
var t := 0.0
var dur := 7.0
var ritmo := 1.0
var tocando := true
var com_som := true
var fim_preto := true      ## escurece no fim, como numa cópia de cinema
var emb: Emblema
var _ref: Emblema          ## o mesmo logotipo refletido no piso, só quando pedem
var _camadas := []
var _vozes: Array[AudioStreamPlayer] = []
var _ja := 0
var _ordem := []
var _c1: Color
var _c2: Color
var _c0: Color


static func nova(d: Dictionary, som := true) -> Abertura:
	var a := Abertura.new()
	a.marca = Marca.completa(d)
	a.com_som = som
	a.clip_contents = true
	a.mouse_filter = MOUSE_FILTER_IGNORE
	return a


func _ready() -> void:
	for i in 5:
		if i == 2:
			emb = Emblema.novo(marca)
			add_child(emb)
			continue
		var c := Control.new()
		c.mouse_filter = MOUSE_FILTER_IGNORE
		c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		if i in [1, 4]:
			var m := CanvasItemMaterial.new()
			m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			c.material = m
		c.draw.connect(_desenha.bind(c, i))
		add_child(c)
		_camadas.append(c)
	resized.connect(_ajusta)
	veste(marca)
	_ajusta()


func veste(d: Dictionary) -> void:
	marca = Marca.completa(d)
	id = marca.abertura if LISTA.has(marca.abertura) else "nascer"
	dur = LISTA[id][2]
	var m := marca.duplicate(true)
	if id == "neon": m.material = "neon"
	if id == "tinta" or id == "lacre" or id == "recortes": m.efeito = "sombra" if id == "recortes" else ""
	if id in ["tinta"]:
		m.material = "papel"
		if Ui.luz(Color(m.cores[0])) < Ui.luz(Color(m.cores[1])): m.cores = ["f3ead8", m.cores[0], Color(m.cores[2]).darkened(0.25).to_html(false)]
	if id == "lacre":
		m.material = "relevo"
		m.cores = ["8f1420", "c22a34", "e2525a"]
	if id == "forja" and m.material not in ["ouro", "prata", "cobre"]: m.material = "ouro"
	if id == "relampago" and m.material in ["chapado", "papel", "giz"]: m.material = "prata"
	_c0 = Color(marca.cores[0]); _c1 = Color(marca.cores[1]); _c2 = Color(marca.cores[2])
	if emb: emb.veste(m)
	if emb: _piso(m)
	quadro(t)


func repetir() -> void:
	t = 0.0
	_ja = 0
	tocando = true
	set_process(true)
	for v in _vozes: v.stop()


func _piso(m: Dictionary) -> void:
	var quer: bool = id == "livre" and "reflexo" in marca.enfeites
	if not quer:
		if _ref: _ref.queue_free()
		_ref = null
		return
	if _ref == null:
		_ref = Emblema.novo(m)
		add_child(_ref)
		move_child(_ref, emb.get_index())
	else: _ref.veste(m)
	_ajusta()


## O reflexo copia a posição e o estado de cada parte e vira de cabeça para baixo no pé do logotipo.
func _espelha() -> void:
	if _ref == null or not is_instance_valid(_ref): return
	var pe := 0.0
	for p in emb.partes: pe = maxf(pe, emb.base[p].y + emb.partes[p].size.y * (0.76 if p != "simbolo" else 0.93))
	_ref.pivot_offset = emb.pivot_offset
	_ref.scale = Vector2(emb.scale.x, -emb.scale.y)
	_ref.position = emb.position + Vector2(0, 2.0 * pe - emb.size.y)
	for p in _ref.partes:
		if not emb.partes.has(p): continue
		var a: TextureRect = emb.partes[p]
		var b: TextureRect = _ref.partes[p]
		b.scale = a.scale; b.rotation = a.rotation; b.position = a.position
		for k in ["aparece", "modo", "tempo", "alfa", "treme", "foco", "brilho", "acende"]: _ref.poe(p, k, (a.material as ShaderMaterial).get_shader_parameter(k))
		_ref.poe(p, "chao", {"nome": 0.34, "lema": 0.4}.get(p, 0.16 if emb.partes.has("nome") else 0.34))


## Onde o logotipo fica em cada cena: sempre fora do que atrapalha a leitura (sol, prédios, furos da fita).
func _lugar() -> Rect2:
	match id:
		"nascer": return Rect2(W * 0.5 - 560, 84, 1120, 520)
		"holofotes", "recortes": return Rect2(W * 0.5 - 560, 110, 1120, 590)
		"bobina": return Rect2(W * 0.5 - 520, 238, 1040, 544)
		"vitral": return Rect2(W * 0.5 - 430, 268, 860, 468)
		"lacre": return Rect2(W * 0.5 - 190, 330, 380, 380)
		"relampago", "farol": return Rect2(W * 0.5 - 560, 150, 1120, 600)
		"livre": return Rect2(W * 0.5 - 560, 170 if "reflexo" in marca.enfeites else 215, 1120, 620)
	return Rect2(W * 0.5 - 560, 200, 1120, 620)


## Escala da folha de 1920 por 1080 para este tamanho, cobrindo a área toda.
func _escala() -> float:
	return maxf(size.x / W, size.y / H)


func _ajusta() -> void:
	if emb == null or size.x < 4: return
	var k := _escala()
	var o := (size - Vector2(W, H) * k) * 0.5
	var r := _lugar()
	emb.so = "simbolo" if id == "lacre" and Marca.medidas(marca).simbolo.has_area() else ""
	emb.position = o + r.position * k
	emb.size = r.size * k
	if emb.size.x > size.x - 28.0:   # celular em pé: a cena cobre a tela e o logotipo inteiro cabe na largura
		emb.size.x = size.x - 28.0
		emb.position.x = o.x + (r.position.x + r.size.x * 0.5) * k - emb.size.x * 0.5
	emb.pivot_offset = emb.size * 0.5
	emb._arruma()
	if _ref:
		_ref.size = emb.size
		_ref._arruma()
	quadro(t)


func _process(dt: float) -> void:
	if not tocando: return
	var antes := t
	t += dt * ritmo
	if com_som: _toca(antes)
	if t >= dur:
		t = dur
		tocando = false
		quadro(t)
		Trilha.deixa(self)
		acabou.emit()
		return
	quadro(t)


## A assinatura sonora desta casa: cada nome tem o seu tom. [segundo, instrumento, semitons, volume]
static func partitura(d: Dictionary) -> Array:
	var tom := int(hash(d.nome) % 7) - 3
	var v: Array = NOTAS.get(d.som, []).map(func(n): return [n[0], n[1], n[2] + (tom if n[1] not in ["tarola", "prato", "bumbo", "boom", "tique", "projetor", "subida", "estatica"] else 0), n[3]])
	v.sort_custom(func(a, b): return a[0] < b[0])
	return v


func _toca(_antes: float) -> void:
	if _ja == 0:
		_ordem = partitura(marca)
		if _ordem: Trilha.cala(self)
	while _ja < _ordem.size() and float(_ordem[_ja][0]) <= t:
		var n: Array = _ordem[_ja]
		_ja += 1
		if t - float(n[0]) > 0.25: continue
		Sons.nota(self, _vozes, n[1], n[2], n[3])


## Mostra a abertura parada num instante.
func quadro(q: float) -> void:
	t = q
	if emb == null: return
	_coreografa()
	for c in _camadas: c.queue_redraw()


# ---------------------------------------------------------------- o logotipo no tempo

static func _u(x: float, a: float, b: float) -> float:
	return smoothstep(0.0, 1.0, clampf((x - a) / (b - a), 0.0, 1.0))


static func _pula(x: float) -> float:
	var s := 1.70158
	x = clampf(x, 0.0, 1.0) - 1.0
	return x * x * ((s + 1.0) * x + s) + 1.0


static func _s(i: int, k: float) -> float:
	return fposmod(sin(i * 127.1 + k * 311.7) * 43758.5453, 1.0)


func _coreografa() -> void:
	var quando := {"simbolo": [0.9, 2.1], "nome": [2.0, 3.0], "lema": [3.2, 4.0]}
	var modo := {"simbolo": "some", "nome": "varre", "lema": "some"}
	match id:
		"projecao": quando = {"simbolo": [2.1, 2.5], "nome": [2.4, 3.1], "lema": [3.4, 4.0]}; modo = {"simbolo": "raio", "nome": "linhas", "lema": "some"}
		"bobina": quando = {"simbolo": [2.0, 2.7], "nome": [2.4, 3.3], "lema": [3.4, 4.0]}; modo.nome = "faixas"
		"holofotes": quando = {"simbolo": [1.3, 2.3], "nome": [2.0, 3.0], "lema": [3.3, 4.0]}
		"cortina": quando = {"simbolo": [1.5, 2.4], "nome": [2.2, 3.0], "lema": [3.3, 4.0]}; modo.simbolo = "raio"
		"neon": quando = {"simbolo": [0.0, 0.1], "nome": [0.0, 0.1], "lema": [0.0, 0.1]}; modo = {"simbolo": "some", "nome": "some", "lema": "some"}
		"constelacao": quando = {"simbolo": [1.6, 3.0], "nome": [2.4, 3.6], "lema": [3.6, 4.3]}; modo = {"simbolo": "dissolve", "nome": "dissolve", "lema": "some"}
		"farol": quando = {"simbolo": [1.2, 2.2], "nome": [2.3, 3.2], "lema": [3.5, 4.2]}
		"forja": quando = {"simbolo": [0.4, 1.6], "nome": [1.0, 2.4], "lema": [3.4, 4.1]}; modo = {"simbolo": "dissolve", "nome": "varre", "lema": "some"}
		"tinta": quando = {"simbolo": [0.7, 2.3], "nome": [1.8, 3.1], "lema": [3.1, 4.0]}; modo = {"simbolo": "raio", "nome": "dissolve", "lema": "dissolve"}
		"lacre": quando = {"simbolo": [1.9, 1.95], "nome": [1.9, 1.95], "lema": [2.0, 2.1]}
		"recortes": quando = {"simbolo": [1.7, 1.75], "nome": [2.3, 2.35], "lema": [3.2, 3.8]}; modo.nome = "some"
		"fliperama": quando = {"simbolo": [0.8, 2.3], "nome": [2.0, 3.0], "lema": [3.2, 3.6]}; modo = {"simbolo": "linhas", "nome": "faixas", "lema": "varre"}
		"fita": quando = {"simbolo": [1.2, 1.4], "nome": [1.2, 1.4], "lema": [1.4, 1.6]}; modo = {"simbolo": "some", "nome": "some", "lema": "some"}
		"vitral": quando = {"simbolo": [1.9, 3.0], "nome": [2.4, 3.3], "lema": [3.4, 4.1]}; modo.simbolo = "raio"
		"livre":
			quando = {"simbolo": [0.45, 1.85], "nome": [1.15, 2.55], "lema": [2.7, 3.5]}
			var mo: String = {"projecao": "raio", "letras": "faixas", "varre": "varre", "cortina": "meio", "persiana": "persiana"}.get(marca.entrada, "some")
			modo = {"simbolo": mo, "nome": mo, "lema": "some"}
	var some := 1.0 - (_u(t, dur - 0.55, dur) if fim_preto else 0.0)
	emb.modulate = Color(1, 1, 1, 1)
	emb.scale = Vector2.ONE * (0.965 + 0.05 * _u(t, 0.5, dur))
	emb.rotation = 0.0
	for p in Emblema.PARTES:
		if not emb.partes.has(p): continue
		var q: Array = quando[p]
		emb.poe(p, "aparece", _u(t, q[0], q[1]))
		emb.poe(p, "modo", Lustro.REVELAR[modo[p]])
		emb.poe(p, "tempo", t)
		emb.poe(p, "alfa", some)
		var no: Control = emb.partes[p]
		no.scale = Vector2.ONE
		no.rotation = 0.0
		no.position = emb.base.get(p, no.position)
	var passa := (t - 3.7) / 1.1
	emb.todos("passa", passa * 1.5 - 0.25 if passa > 0.0 and passa < 1.0 else -1.0)
	emb.todos("quente", 0.0)
	emb.todos("acende", 1.0)
	emb.todos("pixel", 0.0)
	emb.todos("treme", 0.0)
	emb.todos("brilho", 1.0)
	emb.todos("foco", 0.0)
	var k := _escala()
	match id:
		"livre":
			if "brilho" not in marca.enfeites: emb.todos("passa", -1.0)
			for p in ["simbolo", "nome"]: if emb.partes.has(p): _entra(p, clampf((t - quando[p][0]) / (quando[p][1] - quando[p][0]), 0.0, 1.0))
			_espelha()
		"nascer":
			if emb.partes.has("simbolo"): emb.partes.simbolo.position.y += 0.0
			emb.modulate.a = 1.0
		"projecao":
			var pisca := 1.0 - 0.10 * _s(int(t * 24.0), 2.0) * (1.0 - _u(t, 4.0, 5.2))
			emb.todos("brilho", pisca)
		"holofotes", "cortina":
			for p in ["nome"]: if emb.partes.has(p): emb.partes[p].scale = Vector2.ONE * lerpf(0.86, 1.0, _pula((t - quando[p][0]) / 0.9))
		"neon":
			for p in Emblema.PARTES:
				var ini: float = {"simbolo": 0.8, "nome": 1.7, "lema": 3.0}[p]
				var liga := 0.0
				if t > ini:
					var x := t - ini
					liga = 1.0 if x > 1.05 else (1.0 if _s(int(x * 19.0), 5.0 + ini) > 0.55 else 0.10)
					if x > 1.05 and _s(int(t * 9.0), ini) > 0.965: liga = 0.55
				emb.poe(p, "acende", maxf(liga, 0.02))
		"farol":
			emb.todos("brilho", 0.34 + 0.66 * maxf(_u(t, 2.6, 3.4), pow(maxf(0.0, cos((t - 1.7) * 2.1)), 6.0)))
		"forja":
			emb.todos("quente", 1.0 - _u(t, 2.4, 4.6))
			var bate := 0.0
			for h: float in [1.35, 1.9, 2.4]: if t > h: bate = maxf(bate, exp(-(t - h) * 11.0))
			emb.position.y = ((size.y - H * k) * 0.5 + _lugar().position.y * k) + bate * 9.0 * k
		"lacre":
			var des := _pula((t - 1.9) / 0.5)
			emb.scale = Vector2.ONE * lerpf(1.10, 1.0, clampf(des, 0.0, 1.0))
		"recortes":
			for p in ["simbolo", "nome"]:
				if not emb.partes.has(p): continue
				var x: float = (t - quando[p][0]) / 0.75
				emb.partes[p].scale = Vector2(1.0, maxf(0.02, _pula(x)) if x > 0.0 else 0.02)
				emb.partes[p].pivot_offset = Vector2(emb.partes[p].size.x * 0.5, emb.partes[p].size.y)
		"fliperama":
			var pix := lerpf(26.0, 1.0, _u(t, 1.2, 3.1))
			emb.todos("pixel", floorf(pix) if pix > 1.5 else 0.0)
		"fita":
			emb.todos("treme", 0.30 * (1.0 - _u(t, 1.4, 3.3)) + (0.05 if _s(int(t * 3.0), 8.0) > 0.86 else 0.0))
		"relampago":
			var cl := _clarao()
			emb.todos("brilho", lerpf(0.10 + cl * 1.2, 1.0, _u(t, 3.0, 3.6)))


## Uma parte do logotipo entrando na abertura montada à mão. u vai de 0 a 1; em 1 ela descansa no lugar.
func _entra(p: String, u: float) -> void:
	var no: TextureRect = emb.partes[p]
	var e := 1.0 - pow(1.0 - u, 3.0)
	if u >= 1.0: return
	match marca.entrada:
		"nasce":
			no.position.y += no.size.y * 0.6 * (1.0 - e)
			emb.poe(p, "aparece", e)
		"zoom":
			no.scale = Vector2.ONE * maxf(0.05, lerpf(0.35, 1.0, _pula(u)))
			emb.poe(p, "aparece", smoothstep(0.0, 0.5, u))
		"chega":
			no.scale = Vector2.ONE * lerpf(3.2, 1.0, e)
			emb.poe(p, "aparece", smoothstep(0.0, 0.5, u))
		"giro":
			no.rotation = (e - 1.0) * TAU * (1.0 if p == "simbolo" else 0.06)
			no.scale = Vector2.ONE * lerpf(0.5, 1.0, e)
			emb.poe(p, "aparece", smoothstep(0.0, 0.4, u))
		"moeda":
			var x := maxf(0.03, absf(cos((1.0 - e) * PI * (3.0 if p == "simbolo" else 1.0))))
			no.scale.x = x
			emb.poe(p, "brilho", lerpf(0.6, 1.0, x))
			emb.poe(p, "aparece", smoothstep(0.0, 0.25, u))
		"projecao": emb.poe(p, "brilho", 0.85 + 0.15 * sin(t * 47.0))
		"pousa":
			no.position.y -= absf(cos(u * PI * 2.5)) * pow(1.0 - u, 1.6) * no.size.y * 1.7
			emb.poe(p, "aparece", smoothstep(0.0, 0.12, u))
		"falha":
			emb.poe(p, "treme", 0.34 * pow(1.0 - u, 0.8))
			emb.poe(p, "aparece", 1.0 if _s(int(t * 22.0), 3.0) < 0.35 + u else 0.15)
			emb.poe(p, "brilho", 0.8 + 0.5 * _s(int(t * 22.0), 5.0))
		"foco":
			emb.poe(p, "foco", (1.0 - e) * 3.6)
			emb.poe(p, "aparece", smoothstep(0.0, 0.5, u))


func _clarao() -> float:
	var v := 0.0
	for h: float in [0.7, 0.86, 1.7, 2.4, 2.52, 3.0]: if t > h: v = maxf(v, exp(-(t - h) * 7.0))
	return v


# ---------------------------------------------------------------- pincel

static func _bola() -> Texture2D:
	return Fabrica.textura("abertura|luz", func():
		var im := Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 128:
				var d := clampf(1.0 - Vector2(x - 63.5, y - 63.5).length() / 63.5, 0.0, 1.0)
				im.set_pixel(x, y, Color(1, 1, 1, d * d * (3.0 - 2.0 * d) * d))
		return im, true)


func _luz(c: Control, p: Vector2, r: float, cor: Color, a := 1.0, achata := 1.0) -> void:
	c.draw_texture_rect(_bola(), Rect2(p - Vector2(r, r * achata), Vector2(r, r * achata) * 2.0), false, Color(cor, cor.a * a))


## Degradê vertical. paradas: [[y, cor], ...]
func _grad(c: Control, x: float, w: float, paradas: Array) -> void:
	for i in paradas.size() - 1:
		var a: Array = paradas[i]
		var b: Array = paradas[i + 1]
		c.draw_polygon(PackedVector2Array([Vector2(x, a[0]), Vector2(x + w, a[0]), Vector2(x + w, b[0]), Vector2(x, b[0])]), PackedColorArray([a[1], a[1], b[1], b[1]]))


func _feixe(c: Control, o: Vector2, ang: float, abre: float, comp: float, cor: Color, a: float, base := 6.0) -> void:
	var d := Vector2.from_angle(ang)
	var n := Vector2(-d.y, d.x)
	for i in 3:
		var g := abre * (1.0 - i * 0.28)
		var l := Color(cor, a * 0.5)
		var z := Color(cor, 0.0)
		c.draw_polygon(PackedVector2Array([o - n * base, o + n * base, o + d * comp + n * comp * g, o + d * comp - n * comp * g]), PackedColorArray([l, l, z, z]))


func _onda(y: float, alt: float, comp: float, vel: float, fase: float, base := H + 20.0) -> PackedVector2Array:
	var p := PackedVector2Array([Vector2(-20, base)])
	for i in 65:
		var x := -20.0 + 1960.0 * i / 64.0
		p.append(Vector2(x, y + sin(x / comp + t * vel + fase) * alt + sin(x / comp * 2.3 - t * vel * 0.7 + fase) * alt * 0.35))
	p.append(Vector2(W + 20, base))
	return p


func _predios(c: Control, base: float, alto: float, cor: Color, sem: int, janela := Color.TRANSPARENT) -> void:
	var x := -30.0
	var i := 0
	while x < W + 30:
		var w := 60.0 + _s(i, sem + 1.0) * 110.0
		var h := alto * (0.35 + 0.65 * _s(i, sem + 2.0))
		c.draw_rect(Rect2(x, base - h, w + 1, h + 200), cor)
		if _s(i, sem + 4.0) > 0.6: c.draw_rect(Rect2(x + w * 0.45, base - h - 46, 5, 48), cor)
		if janela.a > 0.0:
			for a in int(w / 22.0): for b in int(h / 30.0):
				if _s(a * 7 + b * 13 + i * 31, sem + 5.0) > 0.52: c.draw_rect(Rect2(x + 8 + a * 22, base - h + 12 + b * 30, 9, 13), Color(janela, janela.a * (0.45 + 0.55 * _s(a + b + i, 9.0))))
		x += w + (12.0 if _s(i, 3.0) > 0.7 else 0.0)
		i += 1


func _desenha(c: Control, k: int) -> void:
	var e := _escala()
	c.draw_set_transform((size - Vector2(W, H) * e) * 0.5, 0.0, Vector2(e, e))
	call("_c_" + id, c, k)
	if k == 3:   # vinheta e escurecimento valem para todas
		for q in (0 if id == "livre" and marca.fundo in ["liso", "papel", "raios"] else 4):
			var pr := Color(0, 0, 0, 0.42)
			var z := Color(0, 0, 0, 0)
			match q:
				0: c.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(W, 0), Vector2(W, 190), Vector2(0, 190)]), PackedColorArray([pr, pr, z, z]))
				1: c.draw_polygon(PackedVector2Array([Vector2(0, H), Vector2(W, H), Vector2(W, H - 190), Vector2(0, H - 190)]), PackedColorArray([pr, pr, z, z]))
				2: c.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(0, H), Vector2(260, H), Vector2(260, 0)]), PackedColorArray([pr, pr, z, z]))
				3: c.draw_polygon(PackedVector2Array([Vector2(W, 0), Vector2(W, H), Vector2(W - 260, H), Vector2(W - 260, 0)]), PackedColorArray([pr, pr, z, z]))
		var preto := maxf(1.0 - _u(t, 0.0, 0.5), _u(t, dur - 0.5, dur - 0.05) if fim_preto else 0.0)
		if preto > 0.0: c.draw_rect(Rect2(-40, -40, W + 80, H + 80), Color(0, 0, 0, preto))


# ---------------------------------------------------------------- cenas. k: 0 fundo, 1 luz de trás, 3 frente, 4 luz da frente

func _c_nascer(c: Control, k: int) -> void:
	var u := _u(t, 0.2, 4.2)
	var sol := Vector2(W * 0.5, lerpf(960.0, 772.0, u))
	match k:
		0:
			var alto := Color("120c24").lerp(_c0.lerp(Color("2b3f74"), 0.45), u)
			_grad(c, 0, W, [[0, alto], [420, alto.lerp(Color("b0476a"), 0.25 + 0.35 * u)], [740, Color("5a1f3d").lerp(Color("ffb469"), u)], [760, Color("3a1430").lerp(Color("ff9a56"), u)]])
			for i in 60: if _s(i, 1.0) > 0.2: c.draw_circle(Vector2(_s(i, 2.0) * W, _s(i, 3.0) * 480.0), 1.0 + _s(i, 4.0) * 1.6, Color(1, 1, 1, (1.0 - u) * (0.4 + 0.5 * sin(t * 3.0 + i))))
			for i in 9:
				var y := 250.0 + i * 52.0
				var x := fposmod(_s(i, 6.0) * 2400.0 + t * (14.0 + i * 5.0), 2500.0) - 380.0
				_luz(c, Vector2(x, y), 420.0, Color("ffd2a0").lerp(Color("5a3560"), 1.0 - u), 0.20 + 0.10 * u, 0.09)
		1:
			_luz(c, sol, 760, Color("ff8a3c"), 0.55 * u)
			_luz(c, sol, 330, Color("ffe2a0"), 0.80 * _u(t, 0.4, 2.2))
			for i in 18: _feixe(c, sol, i * TAU / 18.0 + t * 0.07, 0.055, 1300.0, Color("ffcf88"), (0.17 - 0.07 * _u(t, 2.2, 3.4)) * u, 10.0)
			c.draw_circle(sol, 172, Color(1.0, 0.86, 0.56, 0.72 * _u(t, 0.4, 1.8)), true, -1.0, true)
		3:
			var mar := Color("2a1030").lerp(Color("b2434f"), u * 0.8)
			for i in 4: c.draw_colored_polygon(_onda(770.0 + i * 62.0, 7.0 + i * 4.0, 120.0 + i * 46.0, 0.9 + i * 0.2, i * 1.7), mar.darkened(0.10 + i * 0.17))
			for i in 3:
				var p := Vector2(420.0 + i * 74.0 + t * 38.0, 236.0 - i * 26.0 + sin(t * 1.4 + i) * 10.0)
				var asa := 9.0 * sin(t * 8.0 + i * 2.0)
				c.draw_polyline(PackedVector2Array([p + Vector2(-20, asa - 6), p, p + Vector2(20, asa - 6)]), Color(0.10, 0.04, 0.10, 0.8 * _u(t, 1.0, 2.0)), 3.0, true)
		4:
			for i in 60:
				var y := 772.0 + _s(i, 11.0) * 290.0
				var larg := 14.0 + _s(i, 12.0) * 74.0
				var x := W * 0.5 + (_s(i, 13.0) - 0.5) * (240.0 + (y - 770.0) * 2.5) + sin(t * 1.7 + i) * 14.0
				c.draw_rect(Rect2(x - larg * 0.5, y, larg, 2.6), Color(1.0, 0.80, 0.5, (0.18 + 0.34 * absf(sin(t * 2.6 + i * 1.9))) * u))


func _c_projecao(c: Control, k: int) -> void:
	var u := _u(t, 2.1, 2.9)
	var foco := Vector2(W * 0.5, -160)
	match k:
		0:
			_grad(c, 0, W, [[0, Color("060407")], [H * 0.55, _c0.darkened(0.45)], [H, Color("050305")]])
			if t < 2.15:   # contagem de película: 3, 2, 1
				var n := 3 - int(t / 0.72)
				var fr := fmod(t, 0.72) / 0.72
				c.draw_rect(Rect2(0, 0, W, H), Color("cdbf9f") * (0.92 + 0.08 * _s(int(t * 24.0), 1.0)))
				var o := Vector2(W * 0.5, H * 0.5)
				var p := PackedVector2Array([o])
				for i in 41: p.append(o + Vector2.from_angle(-PI * 0.5 + TAU * fr * i / 40.0) * 1300.0)
				if fr > 0.02: c.draw_colored_polygon(p, Color(0.20, 0.15, 0.11, 0.34))
				c.draw_line(Vector2(0, o.y), Vector2(W, o.y), Color("3a2c20"), 4.0); c.draw_line(Vector2(o.x, 0), Vector2(o.x, H), Color("3a2c20"), 4.0)
				c.draw_arc(o, 400, 0, TAU, 90, Color("2c2118"), 9.0, true); c.draw_arc(o, 350, 0, TAU, 90, Color("2c2118"), 5.0, true)
				c.draw_string(Ui.titulo, o + Vector2(-300, 200), str(maxi(n, 1)), HORIZONTAL_ALIGNMENT_CENTER, 600, 560, Color("2a1f17"))
		1:
			if t >= 2.1:
				for i in 5: _feixe(c, foco, PI * 0.5 + (i - 2) * 0.17 + sin(t * 0.8 + i) * 0.012, 0.11, 1500, _c1, 0.30 * u * (0.86 + 0.14 * _s(int(t * 24.0), i)), 26.0)
				_luz(c, Vector2(W * 0.5, 500), 900, _c2, 0.34 * u, 0.66)
		3:
			for i in 5:
				if _s(int(t * 12.0) * 3 + i, 4.0) > 0.72:
					var x := _s(int(t * 12.0) + i, 6.0) * W
					c.draw_line(Vector2(x, 0), Vector2(x + 6, H), Color(1, 1, 1, 0.10), 1.6)
			for i in 6:
				if _s(int(t * 12.0) * 5 + i, 9.0) > 0.7: c.draw_circle(Vector2(_s(int(t * 12.0) + i * 3, 7.0) * W, _s(int(t * 12.0) + i * 5, 8.0) * H), 3.0 + _s(i, 2.0) * 7.0, Color(0, 0, 0, 0.45))
		4:
			if t >= 2.05:
				var cl := exp(-maxf(0.0, t - 2.1) * 5.0)
				c.draw_rect(Rect2(0, 0, W, H), Color(1.0, 0.94, 0.82, 0.8 * cl))
				for i in 90:
					var p := Vector2(_s(i, 1.0) * W + sin(t * 0.5 + i) * 60.0, fposmod(_s(i, 2.0) * H - t * (9.0 + _s(i, 3.0) * 26.0), H))
					_luz(c, p, 3.0 + _s(i, 4.0) * 8.0, _c1, 0.55 * u * (0.5 + 0.5 * sin(t * 2.0 + i)) * clampf(1.0 - absf(p.x - W * 0.5) / 900.0, 0.0, 1.0))


func _c_bobina(c: Control, k: int) -> void:
	var vel := 1.0 - _u(t, 0.9, 2.6)
	var ang := -t * 5.5 * (0.35 + vel) if t < 2.6 else -2.6 * 1.9 - (t - 2.6) * 0.5
	var entra := _u(t, 0.0, 0.8)
	match k:
		0:
			_grad(c, 0, W, [[0, _c0.darkened(0.35)], [H * 0.5, _c0.lightened(0.10)], [H, _c0.darkened(0.55)]])
			# a fita passa por trás do nome, de rolo a rolo
			var y := 178.0
			var corre := fposmod(-(t * 900.0 * (0.12 + vel)), 236.0)
			c.draw_rect(Rect2(-20, y - 38, W + 40, 740), Color("0c090a"))
			var x := -260.0 + corre
			while x < W + 260:
				c.draw_rect(Rect2(x, y + 30, 224, 604), Color(_c0.lerp(_c2, 0.10 + 0.08 * _s(int((x - corre) / 236.0) + 40, 2.0)), 1.0))
				x += 236.0
			x = -60.0 + fposmod(corre, 47.2)
			while x < W + 60:
				for q in [y - 24.0, y + 652.0]: c.draw_rect(Rect2(x, q, 26, 34), Color("e9dfca"))
				x += 47.2
			c.draw_rect(Rect2(W * 0.5 - 640, y + 30, 1280, 604), Color(_c0.darkened(0.12), _u(t, 1.7, 2.5)))
		1: _luz(c, Vector2(W * 0.5, 500), 760, _c2, 0.42 * _u(t, 1.8, 2.8), 0.62)
		3:
			for q in [-1.0, 1.0]:
				var o := Vector2(W * 0.5 + q * lerpf(1250.0, 880.0, entra), 860)
				var r := 330.0
				c.draw_circle(o + Vector2(0, 16), r, Color(0, 0, 0, 0.4), true, -1.0, true)
				c.draw_circle(o, r, Color("2a2224"), true, -1.0, true)
				c.draw_circle(o, r * 0.96, Color("d9cdb6"), true, -1.0, true)
				c.draw_circle(o, r * 0.90, Color("b7aa93"), true, -1.0, true)
				for i in 5: c.draw_circle(o + Vector2.from_angle(ang * q + i * TAU / 5.0) * r * 0.56, r * 0.245, Color("17110f"), true, -1.0, true)
				c.draw_circle(o, r * 0.13, Color("4a3f3a"), true, -1.0, true); c.draw_circle(o, r * 0.05, Color("e7dcc6"), true, -1.0, true)
				c.draw_arc(o, r * 0.93, -2.4, -1.2, 40, Color(1, 1, 1, 0.55), 5.0, true)
		4:
			var cl := exp(-maxf(0.0, t - 2.4) * 4.0) if t > 2.4 else 0.0
			_luz(c, Vector2(W * 0.5, 480), 1100, _c1, 0.5 * cl)


func _c_holofotes(c: Control, k: int) -> void:
	var u := _u(t, 0.3, 1.6)
	match k:
		0:
			_grad(c, 0, W, [[0, Color("070614")], [520, _c0.lerp(Color("1c1444"), 0.55)], [860, Color("5a2350")], [H, Color("1a0a1c")]])
			for i in 110: c.draw_circle(Vector2(_s(i, 1.0) * W, _s(i, 2.0) * 620.0), 0.8 + _s(i, 3.0) * 1.5, Color(1, 1, 1, 0.25 + 0.45 * absf(sin(t * 1.5 + i * 2.1))))
			_predios(c, 930, 250, Color("2b153a"), 3)
		1:
			for i in 6:
				var o := Vector2(180.0 + i * 312.0, 1010)
				var a := -PI * 0.5 + sin(t * (0.55 + 0.09 * i) + i * 1.4) * 0.52
				_feixe(c, o, a, 0.050, 1500, Color("fff1cf") if i % 2 == 0 else _c2.lightened(0.25), 0.62 * u, 12.0)
				_luz(c, o, 120, Color("fff3d6"), 0.8 * u)
			_luz(c, Vector2(W * 0.5, 480), 800, _c2, 0.26 * _u(t, 2.0, 3.0), 0.6)
		3:
			_predios(c, 1090, 250, Color("0d0714"), 11, Color(1.0, 0.80, 0.42, 0.75 * u))
		4:
			for i in 26:
				var f := fposmod(t * 0.4 + _s(i, 5.0), 1.0)
				if t > 2.3: _estrelinha(c, Vector2(W * 0.5 + (_s(i, 6.0) - 0.5) * 1250.0, 220.0 + _s(i, 7.0) * 560.0), 26.0 * sin(PI * f), Color(1.0, 0.95, 0.8, sin(PI * f) * 0.8))


func _estrelinha(c: Control, p: Vector2, r: float, cor: Color) -> void:
	if r < 1.0: return
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r), p + Vector2(r * 0.12, -r * 0.12), p + Vector2(r, 0), p + Vector2(r * 0.12, r * 0.12), p + Vector2(0, r), p + Vector2(-r * 0.12, r * 0.12), p + Vector2(-r, 0), p + Vector2(-r * 0.12, -r * 0.12)]), cor)
	_luz(c, p, r * 0.7, cor, 0.6)


func _c_cortina(c: Control, k: int) -> void:
	var abre := _u(t, 0.5, 2.6)
	match k:
		0:
			_grad(c, 0, W, [[0, Color("0b0608")], [700, _c0.darkened(0.25)], [860, _c0.darkened(0.45)]])
			_grad(c, 0, W, [[860, Color("5b3018")], [H, Color("21100a")]])
			for i in 15: c.draw_line(Vector2(W * 0.5 + (i - 7) * 90.0, 860), Vector2(W * 0.5 + (i - 7) * 210.0, H), Color(0, 0, 0, 0.35), 3.0)
		1:
			var a := _u(t, 1.3, 2.3)
			_feixe(c, Vector2(260, -80), 0.60, 0.17, 1500, Color("ffeccb"), 0.42 * a, 16.0)
			_feixe(c, Vector2(W - 260, -80), PI - 0.60, 0.17, 1500, Color("ffeccb"), 0.42 * a, 16.0)
			_luz(c, Vector2(W * 0.5, 500), 780, _c2.lerp(Color("ffe6b8"), 0.5), 0.52 * a, 0.72)
			_luz(c, Vector2(W * 0.5, 915), 780, Color("ffd9a0"), 0.55 * a, 0.13)
		3:
			var larg := lerpf(W * 0.5 + 30.0, 170.0, abre)
			for lado in [0, 1]:
				var n := 15
				for i in n:
					var a0 := float(i) / n
					var a1 := float(i + 1) / n
					var bal := sin(t * 2.2 + i * 0.8) * 7.0 * (1.0 - absf(abre - 0.5) * 1.2)
					var x0 := larg * a0 + bal * a0
					var x1 := larg * a1 + bal * a1
					var cur := 40.0 * abre * sin(a1 * PI)
					var esc := Color("4a0710")
					var clr := Color("c3202f")
					var meio := (x0 + x1) * 0.5
					var pts := [Vector2(x0, -10), Vector2(meio, -10), Vector2(meio + cur, 1000), Vector2(x0 + cur, 1000)]
					var pts2 := [Vector2(meio, -10), Vector2(x1, -10), Vector2(x1 + cur, 1000), Vector2(meio + cur, 1000)]
					if lado == 1:
						for q in 4:
							pts[q].x = W - pts[q].x
							pts2[q].x = W - pts2[q].x
					c.draw_polygon(PackedVector2Array(pts), PackedColorArray([esc, clr, clr.darkened(0.35), esc.darkened(0.3)]))
					c.draw_polygon(PackedVector2Array(pts2), PackedColorArray([clr, esc, esc.darkened(0.3), clr.darkened(0.35)]))
			for i in 13:   # sanefa com franja dourada
				var x := i * W / 12.0
				var p := PackedVector2Array()
				for q in 17: p.append(Vector2(x - W / 24.0 + W / 12.0 * q / 16.0, 72.0 + 72.0 * sin(PI * q / 16.0)))
				p.append(Vector2(x + W / 24.0, -10)); p.append(Vector2(x - W / 24.0, -10))
				c.draw_colored_polygon(p, Color("8f1420") if i % 2 == 0 else Color("7a0f1a"))
				c.draw_polyline(p.slice(0, 17), Color("e3b04b"), 8.0, true)
		4:
			for i in 70:
				var f := t - 2.4 - _s(i, 1.0) * 1.1
				if f < 0.0: continue
				var p := Vector2(_s(i, 2.0) * W, -30.0 + f * (170.0 + _s(i, 3.0) * 160.0))
				var g := absf(sin(t * 5.0 + i))
				c.draw_rect(Rect2(p.x + sin(t * 2.0 + i) * 24.0, p.y, 9.0 * g + 1.0, 13.0), Color([Color("ffd86a"), _c1, _c2][i % 3], 0.8))


func _c_neon(c: Control, k: int) -> void:
	var acesa := 0.0
	for x: float in [0.8, 1.7]: acesa += 0.5 * _u(t, x, x + 1.1)
	match k:
		0:
			c.draw_rect(Rect2(0, 0, W, H), Color("150d14"))
			for y in 23:
				for x in 18:
					var ox := (55.0 if y % 2 else 0.0) - 60.0
					var v := _s(x * 13 + y * 7, 3.0)
					c.draw_rect(Rect2(ox + x * 113.0, y * 41.0, 106, 35), Color(0.20 + 0.06 * v, 0.105 + 0.035 * v, 0.12 + 0.03 * v))
			_grad(c, 0, W, [[880, Color(0.02, 0.01, 0.03, 0.0)], [930, Color("0b0710")], [H, Color("120b18")]])
		1:
			_luz(c, Vector2(W * 0.5, 480), 980, _c1, 0.34 * acesa, 0.66)
			_luz(c, Vector2(W * 0.5, 600), 760, _c2, 0.30 * acesa, 0.5)
			for i in 26: _luz(c, Vector2(W * 0.5 + (_s(i, 1.0) - 0.5) * 1300.0, 955.0 + _s(i, 2.0) * 100.0), 60.0 + _s(i, 3.0) * 170.0, _c1 if i % 2 else _c2, 0.30 * acesa * (0.7 + 0.3 * sin(t * 4.0 + i)), 0.07)
		3:
			for i in 130:
				var v := 1100.0 + _s(i, 4.0) * 700.0
				var p := Vector2(_s(i, 5.0) * (W + 200.0) - 100.0, fposmod(_s(i, 6.0) * 1300.0 + t * v, 1300.0) - 120.0)
				c.draw_line(p, p + Vector2(-7, 46 + _s(i, 7.0) * 40.0), Color(0.75, 0.82, 1.0, 0.13 + 0.12 * _s(i, 8.0)), 1.6)
		4:
			for i in 34:
				var f := fposmod(t * 1.9 + _s(i, 9.0), 1.0)
				c.draw_set_transform_matrix(Transform2D(0.0, Vector2(_escala(), _escala() * 0.28), 0.0, (size - Vector2(W, H) * _escala()) * 0.5 + Vector2(_s(i, 10.0) * W, 940.0 + _s(i, 11.0) * 120.0) * _escala()))
				c.draw_arc(Vector2.ZERO, 6.0 + f * 40.0, 0, TAU, 20, Color(_c1.lerp(_c2, 0.5), 0.30 * (1.0 - f) * (0.25 + acesa)), 2.4, true)


func _c_constelacao(c: Control, k: int) -> void:
	match k:
		0:
			_grad(c, 0, W, [[0, Color("04040f")], [H * 0.55, _c0.lerp(Color("0b0f33"), 0.6)], [H, Color("0b0718")]])
			for i in 14: _luz(c, Vector2(_s(i, 1.0) * W, 200.0 + _s(i, 2.0) * 700.0), 380.0 + _s(i, 3.0) * 260.0, [_c2, Color("4a3fb0"), Color("a83a7c")][i % 3], 0.13, 0.7)
			for i in 260:
				var p := Vector2(_s(i, 4.0) * W, _s(i, 5.0) * H)
				c.draw_circle(p, 0.7 + pow(_s(i, 6.0), 4.0) * 2.8, Color(1, 1, 1, _u(t, 0.0, 1.0) * (0.35 + 0.5 * absf(sin(t * 1.3 + i * 1.7)))))
		1:
			# pontos do contorno e linhas que os ligam, um por vez
			var n := 14
			var ant := Vector2.ZERO
			for i in n + 1:
				var j := i % n
				var a := -PI * 0.5 + TAU * j / n
				var p := Vector2(W * 0.5, 470) + Vector2(cos(a) * (680.0 + 170.0 * _s(j, 7.0)), 30.0 + sin(a) * (396.0 + 60.0 * _s(j, 8.0)))
				var u := clampf((t - 0.4 - i * 0.12) / 0.32, 0.0, 1.0)
				if i > 0 and u > 0.0: c.draw_line(ant, ant.lerp(p, u), Color(_c1.lerp(Color("bcd4ff"), 0.5), 0.55 * (1.0 - _u(t, 3.2, 4.8) * 0.7)), 2.4, true)
				if u > 0.0 and i < n:
					_luz(c, p, 40.0, _c1, 0.9 * u)
					c.draw_circle(p, 5.0, Color(1, 1, 1, u), true, -1.0, true)
				ant = p
			_luz(c, Vector2(W * 0.5, 480), 760, _c2, 0.24 * _u(t, 2.0, 3.4), 0.66)
		4:
			for q: float in [1.2, 3.9]:
				var f := (t - q) / 0.9
				if f > 0.0 and f < 1.0:
					var p := Vector2(300.0 + q * 90.0, 90).lerp(Vector2(1250.0 + q * 60.0, 420), f)
					for i in 14: _luz(c, p - Vector2(32, 11) * i * 0.6, 15.0 - i, Color(1, 1, 1), (1.0 - f) * (1.0 - i / 14.0) * 0.9)
			for i in 30:
				var f := fposmod(t * 0.35 + _s(i, 9.0), 1.0)
				if t > 2.2: _estrelinha(c, Vector2(W * 0.5 + (_s(i, 10.0) - 0.5) * 1200.0, 220.0 + _s(i, 11.0) * 560.0), 20.0 * sin(PI * f), Color(1, 1, 1, sin(PI * f) * 0.7))


func _c_farol(c: Control, k: int) -> void:
	var o := Vector2(1565, 330)
	var g := (t - 1.7) * 2.1
	match k:
		0:
			_grad(c, 0, W, [[0, Color("0a1018")], [560, _c0.lerp(Color("1d2f3d"), 0.6)], [780, Color("33485a")]])
			for i in 16:
				var x := fposmod(_s(i, 1.0) * 2600.0 + t * (26.0 + 20.0 * _s(i, 2.0)), 2700.0) - 400.0
				_luz(c, Vector2(x, 70.0 + _s(i, 3.0) * 330.0), 430, Color("05080c") if i % 2 else Color("40566a"), 0.5, 0.26)
			for i in 3: c.draw_colored_polygon(_onda(700.0 + i * 46.0, 20.0 + i * 6.0, 190.0 - i * 20.0, 1.2 + i * 0.3, i * 2.0), Color("16242f").lightened(0.04 * i))
			# rochedo e torre
			c.draw_colored_polygon(PackedVector2Array([Vector2(1280, 1080), Vector2(1350, 860), Vector2(1430, 806), Vector2(1500, 770), Vector2(1660, 764), Vector2(1760, 850), Vector2(1960, 900), Vector2(1960, 1080)]), Color("0c1218"))
			for i in 6:
				var y0 := 380.0 + i * 68.0
				var w0 := 40.0 + i * 5.6
				c.draw_colored_polygon(PackedVector2Array([Vector2(o.x - w0, y0), Vector2(o.x + w0, y0), Vector2(o.x + w0 + 5.6, y0 + 68), Vector2(o.x - w0 - 5.6, y0 + 68)]), Color("d8d2c4") if i % 2 == 0 else Color("8f2430"))
				c.draw_colored_polygon(PackedVector2Array([Vector2(o.x + w0 * 0.2, y0), Vector2(o.x + w0, y0), Vector2(o.x + w0 + 5.6, y0 + 68), Vector2(o.x + w0 * 0.2, y0 + 68)]), Color(0, 0, 0, 0.35))
			c.draw_rect(Rect2(o.x - 56, 366, 112, 16), Color("1b2228")); c.draw_rect(Rect2(o.x - 34, 294, 68, 74), Color("f6d98a"))
			for i in 3: c.draw_rect(Rect2(o.x - 34 + i * 32, 294, 4, 74), Color("1b2228"))
			c.draw_colored_polygon(PackedVector2Array([Vector2(o.x - 48, 296), Vector2(o.x, 232), Vector2(o.x + 48, 296)]), Color("8f2430"))
		1:
			_luz(c, o, 260, Color("ffe9b0"), 0.8)
			var a := PI + sin(g) * 0.42
			var forca := 0.45 + 0.55 * pow(absf(cos(g)), 3.0)
			_feixe(c, o, a, 0.10, 2100, Color("ffedc0"), 0.85 * forca, 14.0)
			_feixe(c, o, a + PI, 0.10, 900, Color("ffedc0"), 0.5 * forca, 14.0)
		3:
			for i in 4: c.draw_colored_polygon(_onda(836.0 + i * 62.0, 26.0 + i * 7.0, 170.0 + i * 34.0, 1.5 + i * 0.3, 1.0 + i * 1.9), Color(0.055, 0.10, 0.14).lightened(0.05 * (3 - i)))
			for i in 90:
				var p := Vector2(fposmod(_s(i, 5.0) * 2200.0 - t * 520.0, 2200.0) - 140.0, fposmod(_s(i, 6.0) * 1200.0 + t * 1150.0, 1200.0) - 60.0)
				c.draw_line(p, p + Vector2(-17, 40), Color(0.8, 0.88, 1.0, 0.15), 1.5)
		4:
			for i in 40:
				var f := fposmod(t * 0.8 + _s(i, 7.0), 1.0)
				c.draw_circle(Vector2(1290.0 + _s(i, 8.0) * 420.0 + f * 40.0, 870.0 - sin(PI * f) * (60.0 + 130.0 * _s(i, 9.0))), 2.0 + 2.0 * _s(i, 1.0), Color(0.85, 0.93, 1.0, 0.35 * (1.0 - f)))


func _c_forja(c: Control, k: int) -> void:
	var q := 1.0 - _u(t, 2.6, 4.8)
	match k:
		0:
			_grad(c, 0, W, [[0, Color("090506")], [H * 0.6, Color("26100b").lerp(_c0.darkened(0.4), 1.0 - q)], [H, Color("0a0504")]])
			for i in 7: c.draw_rect(Rect2(90.0 + i * 280.0, 0, 34, H), Color(0, 0, 0, 0.30))
			c.draw_rect(Rect2(0, 126, W, 40), Color(0, 0, 0, 0.36))
		1:
			_luz(c, Vector2(W * 0.5, 520), 1000, Color("ff5a14"), 0.62 * q + 0.10, 0.70)
			for i in 12: _luz(c, Vector2(W * 0.5 + (_s(i, 1.0) - 0.5) * 1700.0, 900.0 - fposmod(t * 60.0 + _s(i, 2.0) * 600.0, 600.0)), 260, Color("7a3a22"), 0.12, 0.8)
		3:
			_grad(c, 0, W, [[930, Color(0.02, 0.01, 0.01, 0.0)], [H, Color(0.02, 0.01, 0.01, 0.85)]])
		4:
			for h: float in [1.35, 1.9, 2.4, 3.4]:
				var f := t - h
				if f < 0.0 or f > 1.5: continue
				_luz(c, Vector2(W * 0.5, 500), 900, Color("ffd9a0"), 0.75 * exp(-f * 9.0))
				for i in 60:
					var a := _s(i, h) * TAU
					var v := 260.0 + _s(i, h + 1.0) * 760.0
					var o := Vector2(W * 0.5 + (_s(i, h + 2.0) - 0.5) * 700.0, 500.0 + (_s(i, h + 3.0) - 0.5) * 240.0)
					var p := o + Vector2(cos(a), sin(a) * 0.8 - 0.35) * v * f + Vector2(0, 620.0 * f * f)
					var z := o + Vector2(cos(a), sin(a) * 0.8 - 0.35) * v * maxf(0.0, f - 0.03) + Vector2(0, 620.0 * maxf(0.0, f - 0.03) * maxf(0.0, f - 0.03))
					c.draw_line(z, p, Color(1.0, 0.62 + 0.3 * _s(i, 4.0), 0.25, 1.0 - f / 1.5), 3.0, true)
			for i in 50:
				var p := Vector2(_s(i, 5.0) * W + sin(t + i) * 40.0, H - fposmod(t * (60.0 + 90.0 * _s(i, 6.0)) + _s(i, 7.0) * H, H))
				c.draw_circle(p, 1.4 + _s(i, 8.0) * 2.0, Color(1.0, 0.5, 0.15, 0.55 * (0.25 + q)))


func _c_tinta(c: Control, k: int) -> void:
	match k:
		0:
			_grad(c, 0, W, [[0, Color("f7efe0")], [H, Color("e6d9c0")]])
			for i in 240: c.draw_rect(Rect2(_s(i, 1.0) * W, _s(i, 2.0) * H, 2.0 + _s(i, 3.0) * 22.0, 1.2), Color(0.45, 0.34, 0.22, 0.10))
			var tinta := _c0 if Ui.luz(_c0) < Ui.luz(_c1) else _c1
			for i in 11:   # manchas que se abrem
				var ini := 0.15 + _s(i, 4.0) * 1.7
				var f := clampf((t - ini) / 1.5, 0.0, 1.0)
				if f <= 0.0: continue
				var o := Vector2(W * 0.5 + (_s(i, 5.0) - 0.5) * 1500.0, 480.0 + (_s(i, 6.0) - 0.5) * 720.0)
				if i < 2: o = Vector2(W * 0.5 + (i - 0.5) * 420.0, 450)
				var r := (90.0 + _s(i, 7.0) * 210.0) * (1.0 - pow(1.0 - f, 3.0))
				var p := PackedVector2Array()
				for q in 90:
					var a := TAU * q / 90.0
					p.append(o + Vector2(cos(a), sin(a)) * r * (0.90 + 0.10 * sin(a * 2.0 + i) + 0.05 * sin(a * 5.0 + i * 2.0) + 0.018 * sin(a * 11.0 + i * 5.0)))
				var cor: Color = [tinta, _c2, tinta.lerp(_c2, 0.4)][i % 3]
				for camada in 4:   # aquarela: bordas que se somam até o miolo
					var dentro := PackedVector2Array()
					for q in p: dentro.append(o + (q - o) * (1.0 - camada * 0.16))
					c.draw_colored_polygon(dentro, Color(cor, 0.055 + 0.05 * (1.0 - f)))
				p.append(p[0])
				c.draw_polyline(p, Color(cor, 0.13), 2.0, true)
			_luz(c, Vector2(W * 0.5, 500), 780, Color("fbf5e8"), 0.9 * _u(t, 1.2, 2.6), 0.62)
		3:
			for i in 26:   # respingos
				var ini := 0.4 + _s(i, 8.0) * 2.0
				if t < ini: continue
				c.draw_circle(Vector2(_s(i, 9.0) * W, _s(i, 10.0) * H), 2.0 + _s(i, 11.0) * 9.0 * _u(t, ini, ini + 0.2), Color((_c0 if i % 2 else _c2), 0.62), true, -1.0, true)


func _c_lacre(c: Control, k: int) -> void:
	var o := Vector2(W * 0.5, 520)
	var cai := clampf((t - 1.35) / 0.42, 0.0, 1.0)
	match k:
		0:
			_grad(c, 0, W, [[0, Color("3a2416")], [H, Color("21130b")]])
			for i in 12: c.draw_line(Vector2(0, 60.0 + i * 92.0 + 8.0 * _s(i, 1.0)), Vector2(W, 66.0 + i * 92.0), Color(0, 0, 0, 0.22), 3.0)
			var env := Rect2(330, 150, 1260, 760)
			c.draw_rect(Rect2(env.position + Vector2(18, 26), env.size), Color(0, 0, 0, 0.38))
			c.draw_rect(env, Color("ecdfc4"))
			for q in [[env.position, Vector2(env.end.x, env.position.y), o + Vector2(0, 40)], [Vector2(env.position.x, env.end.y), env.end, o + Vector2(0, -30)]]: c.draw_colored_polygon(PackedVector2Array(q), Color("e2d2b2") if q[0].y > 400 else Color("f4ead4"))
			c.draw_polyline(PackedVector2Array([env.position, o + Vector2(0, 40), Vector2(env.end.x, env.position.y)]), Color(0.45, 0.32, 0.18, 0.55), 3.0, true)
			for i in 30: c.draw_colored_polygon(PackedVector2Array([Vector2(330 + i * 42, 150), Vector2(330 + i * 42 + 21, 150), Vector2(330 + i * 42 + 7, 164), Vector2(330 + i * 42 - 14, 164)]), _c2 if i % 2 else _c0)
			c.draw_string(Ui.titulo, Vector2(330, 868), Fala.t(String(marca.nome).to_upper()), HORIZONTAL_ALIGNMENT_CENTER, 1260, 62, Color(0.30, 0.17, 0.09, _u(t, 2.4, 3.2)))
			if String(marca.lema) != "": c.draw_string(Ui.forte, Vector2(330, 234), Fala.t(marca.lema), HORIZONTAL_ALIGNMENT_CENTER, 1260, 30, Color(0.42, 0.26, 0.15, _u(t, 3.2, 4.0)))
			var cera := _u(t, 0.4, 1.3)
			if cera > 0.0:
				var esp := 1.0 + 0.10 * _pula((t - 1.75) / 0.4) if t > 1.75 else 1.0
				var p := PackedVector2Array()
				for i in 64:
					var a := TAU * i / 64.0
					p.append(o + Vector2(cos(a), sin(a)) * 232.0 * cera * esp * (1.0 + 0.045 * sin(a * 5.0 + 1.0) + 0.030 * sin(a * 9.0) + 0.018 * sin(a * 15.0)))
				var s := PackedVector2Array()
				for q in p: s.append(q + Vector2(7, 12))
				c.draw_colored_polygon(s, Color(0, 0, 0, 0.35)); c.draw_colored_polygon(p, Color("9c1622"))
				if t > 1.75: c.draw_circle(o, 196, Color("7d0f1a"), true, -1.0, true)
				c.draw_arc(o, 212.0 * cera * esp, PI * 1.05, PI * 1.62, 40, Color(1.0, 0.62, 0.60, 0.55), 9.0, true)
				if t > 1.75: c.draw_arc(o, 197, 0.1, PI * 0.72, 40, Color(1.0, 0.6, 0.6, 0.35), 5.0, true)
		3:
			var y := lerpf(-620.0, 0.0, cai * cai) if t < 2.35 else lerpf(0.0, -900.0, _u(t, 2.35, 3.0))
			if t > 1.3 and t < 3.05:
				var b := o + Vector2(0, y)
				c.draw_circle(b, 200, Color("b5863a"), true, -1.0, true); c.draw_circle(b + Vector2(-8, -12), 184, Color("e3b75f"), true, -1.0, true)
				c.draw_colored_polygon(PackedVector2Array([b + Vector2(-66, -90), b + Vector2(66, -90), b + Vector2(48, -420), b + Vector2(-48, -420)]), Color("4a2614"))
				c.draw_colored_polygon(PackedVector2Array([b + Vector2(-50, -92), b + Vector2(-20, -92), b + Vector2(-18, -418), b + Vector2(-38, -418)]), Color("8a4f2c"))
				c.draw_circle(b + Vector2(0, -440), 74, Color("5a2f19"), true, -1.0, true); c.draw_circle(b + Vector2(-18, -462), 30, Color("96603c"), true, -1.0, true)
		4:
			if t > 1.77: _luz(c, o, 620, Color("ffcf9a"), 0.5 * exp(-(t - 1.77) * 6.0))


func _c_recortes(c: Control, k: int) -> void:
	var base := _c0 if Ui.luz(_c0) > 0.03 else _c0.lightened(0.2)
	match k:
		0:
			_grad(c, 0, W, [[0, base.lerp(Color("ffe9c4"), 0.72)], [H, base.lerp(Color("ffd49a"), 0.52)]])
			var sobe := _pula((t - 0.3) / 0.8)
			var sol := Vector2(W * 0.5, lerpf(1200.0, 420.0, sobe))
			for i in 3: c.draw_circle(sol + Vector2(6, 9), 420.0 - i * 70.0, Color(0, 0, 0, 0.10), true, -1.0, true); c.draw_circle(sol, 414.0 - i * 70.0, _c2.lerp(Color("fff2d0"), 0.62 - i * 0.16), true, -1.0, true)
			for i in 3:
				var u := _pula((t - 0.6 - i * 0.24) / 0.8)
				_morro(c, 700.0 + i * 74.0 + (1.0 - u) * 520.0, 92.0, 420.0 - i * 60.0, i * 2.1, base.lerp(Color("fff0d6"), 0.42 - i * 0.16))
		3:
			for i in 2:
				var u := _pula((t - 1.2 - i * 0.26) / 0.8)
				_morro(c, 914.0 + i * 70.0 + (1.0 - u) * 420.0, 60.0, 300.0, 4.0 + i * 1.8, base.darkened(0.08 + i * 0.22))
			for i in 7:   # estrelas de papelão penduradas
				var x := 190.0 + i * 258.0
				var comp := (120.0 + 150.0 * _s(i, 1.0)) * _pula((t - 0.8 - i * 0.1) / 0.8)
				var a := sin(t * 1.7 + i) * 0.10
				var p := Vector2(x, 0) + Vector2(sin(a), cos(a)) * comp
				c.draw_line(Vector2(x, -10), p, Color(0.25, 0.15, 0.10, 0.5), 2.0, true)
				_estrela5(c, p + Vector2(5, 7), 38, a + t * 0.3, Color(0, 0, 0, 0.18)); _estrela5(c, p, 38, a + t * 0.3, [_c2, Color("fff4dc"), _c1.lerp(_c2, 0.5)][i % 3])


func _morro(c: Control, y: float, alt: float, comp: float, fase: float, cor: Color) -> void:
	var p := PackedVector2Array([Vector2(-20, H + 500)])
	for i in 65:
		var x := -20.0 + 1960.0 * i / 64.0
		p.append(Vector2(x, y + sin(x / comp + fase) * alt + sin(x / comp * 2.1 + fase * 1.3) * alt * 0.3))
	p.append(Vector2(W + 20, H + 500))
	var s := PackedVector2Array()
	for q in p: s.append(q - Vector2(0, 9))
	c.draw_colored_polygon(s, Color(0, 0, 0, 0.13)); c.draw_colored_polygon(p, cor)
	c.draw_polyline(p.slice(1, 66), cor.lightened(0.22), 3.0, true)


func _estrela5(c: Control, o: Vector2, r: float, g: float, cor: Color) -> void:
	var p := PackedVector2Array()
	for i in 10: p.append(o + Vector2.from_angle(g - PI * 0.5 + i * PI / 5.0) * r * (1.0 if i % 2 == 0 else 0.44))
	c.draw_colored_polygon(p, cor)


func _c_fliperama(c: Control, k: int) -> void:
	match k:
		0:
			c.draw_rect(Rect2(0, 0, W, H), Color("07060f"))
			for i in 110:
				var v := 40.0 + 130.0 * _s(i, 1.0)
				var p := Vector2(fposmod(_s(i, 2.0) * W - t * v, W), _s(i, 3.0) * 760.0)
				var l := 4.0 + floorf(_s(i, 4.0) * 2.0) * 4.0
				c.draw_rect(Rect2((p / 4.0).floor() * 4.0, Vector2(l, l)), Color([Color.WHITE, _c1, _c2][i % 3], 0.35 + 0.5 * _s(int(t * 6.0) + i, 5.0)))
			for i in 13:   # chão em grade que corre para perto
				var z := fposmod(i / 13.0 + t * 0.35, 1.0)
				var y := 790.0 + pow(z, 2.4) * 300.0
				c.draw_line(Vector2(0, y), Vector2(W, y), Color(_c2, 0.25 + 0.6 * z), 3.0)
			for i in 25: c.draw_line(Vector2(W * 0.5 + (i - 12) * 70.0, 790), Vector2(W * 0.5 + (i - 12) * 330.0, H + 10), Color(_c2, 0.5), 3.0)
			_grad(c, 0, W, [[700, Color(_c2, 0.0)], [790, Color(_c2, 0.28)]])
		1: _luz(c, Vector2(W * 0.5, 480), 760, _c1, 0.20 * _u(t, 1.6, 2.6), 0.6)
		3:
			for i in 46:   # quadradinhos que caem até montar o nome
				var ini := 0.3 + _s(i, 6.0) * 1.7
				var f := (t - ini) / 0.7
				if f < 0.0 or f > 1.0: continue
				var x := floorf((W * 0.5 + (_s(i, 7.0) - 0.5) * 1000.0) / 24.0) * 24.0
				var y := lerpf(-60.0, 300.0 + _s(i, 8.0) * 420.0, f * f)
				c.draw_rect(Rect2(x, floorf(y / 24.0) * 24.0, 24, 24), [_c1, _c2, Color.WHITE][i % 3])
			if t > 3.3 and fmod(t, 0.8) < 0.5: c.draw_string(Letras.fonte("PressStart2P"), Vector2(0, 962), Fala.t("APERTE START"), HORIZONTAL_ALIGNMENT_CENTER, W, 30, Color.WHITE)
			for y in range(0, int(H), 6): c.draw_rect(Rect2(0, y, W, 2), Color(0, 0, 0, 0.24))


func _c_fita(c: Control, k: int) -> void:
	var ruim := 1.0 - _u(t, 1.2, 3.0)
	match k:
		0:
			c.draw_rect(Rect2(0, 0, W, H), Color("1a2bd0") if t < 1.15 else _c0.darkened(0.15))
			if t >= 1.15: _grad(c, 0, W, [[0, _c0.darkened(0.3)], [560, _c0.lightened(0.10)], [H, _c0.darkened(0.45)]])
			if t >= 1.15:
				for i in 9: c.draw_rect(Rect2(0, 730.0 + i * 26.0, W, 17.0 - i * 1.6), Color(_c2.lerp(_c1, i / 9.0), 0.55))
		1: _luz(c, Vector2(W * 0.5, 480), 760, _c1, 0.20 * _u(t, 1.6, 2.6), 0.6)
		3:
			var fr := int(t * 24.0)
			if t < 1.15 or ruim > 0.03:
				var n := 520 if t > 0.75 and t < 1.35 else int(260 * ruim)
				for i in n: c.draw_rect(Rect2(_s(i + fr * 7, 1.0) * W, _s(i + fr * 13, 2.0) * H, 8.0 + 46.0 * _s(i, 3.0), 4), Color(1, 1, 1, 0.55) if _s(i + fr, 4.0) > 0.4 else Color(0, 0, 0, 0.5))
			for i in 3:
				var y := fposmod(_s(i, 5.0) * H + t * (120.0 + 80.0 * i), H + 160.0) - 80.0
				c.draw_rect(Rect2(0, y, W, 30.0 + 34.0 * _s(i + fr / 6, 6.0)), Color(1, 1, 1, 0.035 + 0.12 * ruim))
			var txt := Letras.fonte("VT323")
			if t < 4.6:
				c.draw_string(txt, Vector2(96, 150), Fala.t("PLAY ►"), HORIZONTAL_ALIGNMENT_LEFT, -1, 84, Color.WHITE)
				c.draw_string(txt, Vector2(96, 1000), Fala.t("SP  0:00:%02d" % int(t)), HORIZONTAL_ALIGNMENT_LEFT, -1, 84, Color.WHITE)
			for y in range(0, int(H), 4): c.draw_rect(Rect2(0, y, W, 1.4), Color(0, 0, 0, 0.20))


func _c_vitral(c: Control, k: int) -> void:
	var o := Vector2(W * 0.5, 500)
	match k:
		0:
			c.draw_rect(Rect2(0, 0, W, H), Color("0a070d"))
			var cores := [_c2, Color("2f6fb5"), Color("c8324a"), Color("e8a63a"), Color("3f9a6a"), Color("7a4bb0"), _c1.lerp(_c2, 0.5)]
			for anel in 4:
				var n := 12 + anel * 6
				var r0 := 330.0 + anel * 170.0
				var r1 := r0 + 162.0
				for i in n:
					var u := _pula((t - 0.2 - _s(i * 7 + anel * 31, 1.0) * 1.3) / 0.8)
					if u <= 0.0: continue
					var a0 := TAU * (i + 0.03) / n + anel * 0.13
					var a1 := TAU * (i + 0.97) / n + anel * 0.13
					var am := (a0 + a1) * 0.5
					var longe := Vector2.from_angle(am) * (1.0 - u) * 900.0
					var p := PackedVector2Array()
					for q in 7: p.append(o + longe + Vector2.from_angle(lerpf(a0, a1, q / 6.0)) * r0 * Vector2(1.46, 0.94))
					for q in 7: p.append(o + longe + Vector2.from_angle(lerpf(a1, a0, q / 6.0)) * r1 * Vector2(1.46, 0.94))
					var luz_ := 0.42 + 0.30 * _u(t, 1.4, 3.2) + 0.12 * sin(t * 0.9 + am * 3.0)
					c.draw_colored_polygon(p, Color(cores[(i * 3 + anel * 2) % cores.size()].lerp(Color.BLACK, 1.0 - luz_), 1.0))
					p.append(p[0])
					c.draw_polyline(p, Color("0a070d"), 9.0, true)
			var oval := PackedVector2Array()
			for q in 72: oval.append(o + Vector2.from_angle(TAU * q / 72.0) * Vector2(476, 308))
			c.draw_colored_polygon(oval, _c0.darkened(0.42) if Ui.luz(_c0) < 0.4 else Color("1a1220"))
			oval.append(oval[0])
			c.draw_polyline(oval, Color("0a070d"), 14.0, true); c.draw_polyline(oval, Color("c99a45", 0.7), 3.0, true)
		1:
			var u := _u(t, 1.4, 3.2)
			_luz(c, o, 900, Color("fff0cc"), 0.30 * u)
			for i in 10: _feixe(c, o, i * TAU / 10.0 + t * 0.10, 0.09, 1300, Color("ffe7b5"), 0.20 * u, 40.0)
		4:
			for i in 40:
				var p := Vector2(_s(i, 2.0) * W + sin(t * 0.7 + i) * 30.0, fposmod(_s(i, 3.0) * H - t * 22.0, H))
				_luz(c, p, 4.0 + _s(i, 4.0) * 9.0, Color("ffe9bf"), 0.35 * _u(t, 1.6, 2.8))


func _c_relampago(c: Control, k: int) -> void:
	var cl := _clarao()
	match k:
		0:
			_grad(c, 0, W, [[0, Color("0a0c16").lerp(Color("9fb3e8"), cl * 0.55)], [640, _c0.darkened(0.3).lerp(Color("cfdcff"), cl * 0.6)], [H, Color("07070c")]])
			for i in 16: _luz(c, Vector2(fposmod(_s(i, 1.0) * 2500.0 + t * 22.0, 2600.0) - 340.0, 40.0 + _s(i, 2.0) * 300.0), 430, Color("05060b") if i % 2 else Color("39425e"), 0.55, 0.32)
			for i in 3:
				var p := PackedVector2Array([Vector2(-20, H)])
				for q in 25: p.append(Vector2(-20.0 + 1960.0 * q / 24.0, 820.0 - i * -70.0 - (0.35 + 0.65 * _s(q + i * 40, 3.0)) * (330.0 - i * 90.0) * (0.45 + 0.55 * sin(PI * q / 24.0))))
				p.append(Vector2(W + 20, H))
				c.draw_colored_polygon(p, Color("1b2032").darkened(0.25 * i).lerp(Color("8ea0cf"), cl * (0.36 - 0.1 * i)))
		1:
			for q: float in [0.7, 1.7, 2.4, 3.0]:
				var f := t - q
				if f < 0.0 or f > 0.34: continue
				var x := 260.0 + _s(int(q * 10.0), 4.0) * 1400.0
				var p := PackedVector2Array([Vector2(x, -10)])
				for i in 11: p.append(Vector2(x + (_s(i + int(q * 10.0) * 5, 5.0) - 0.5) * 230.0 + (i * 9.0), 72.0 * (i + 1)))
				c.draw_polyline(p, Color(0.75, 0.84, 1.0, 1.0 - f / 0.34), 16.0, true); c.draw_polyline(p, Color(1, 1, 1, 1.0 - f / 0.34), 6.0, true)
				var g := p.slice(4, 8)
				for i in g.size(): g[i] += Vector2(i * 70.0, 20.0 * i)
				c.draw_polyline(g, Color(0.85, 0.9, 1.0, 0.8 * (1.0 - f / 0.34)), 5.0, true)
				_luz(c, Vector2(x, 200), 900, Color("bcd0ff"), 0.8 * (1.0 - f / 0.34))
			_luz(c, Vector2(W * 0.5, 480), 780, _c2, 0.26 * _u(t, 3.0, 3.8), 0.62)
		3:
			for i in 120:
				var p := Vector2(_s(i, 6.0) * (W + 300.0), fposmod(_s(i, 7.0) * 1300.0 + t * (1300.0 + 500.0 * _s(i, 8.0)), 1300.0) - 100.0)
				c.draw_line(p, p + Vector2(-16, 58), Color(0.78, 0.86, 1.0, 0.12 + 0.20 * cl), 1.6)
		4: c.draw_rect(Rect2(0, 0, W, H), Color(0.85, 0.90, 1.0, 0.24 * cl))


# ---------------------------------------------------------------- montada à mão

const SOMAM := ["flare", "faiscas", "estrelas", "brasas", "anel", "relampago", "chuva"]   ## efeitos feitos de luz

func _c_livre(c: Control, k: int) -> void:
	var a := Rect2(0, 0, W, H)
	var cores := [_c0, _c1, _c2]
	var ef: Array = marca.enfeites
	match k:
		0: Logotipo.fundo(c, marca.fundo, cores, a, t)
		1: if "feixes" in ef: Logotipo.feixes(c, cores, a, t)
		3, 4:
			var r := {}
			var e := _escala()
			var o := (size - Vector2(W, H) * e) * 0.5
			for p in emb.partes: r[p] = Rect2((emb.position + emb.base.get(p, Vector2.ZERO) - o) / e, emb.partes[p].size / e)
			var nome: Rect2 = r.get("nome", r.get("simbolo", _lugar()))
			for x in ef:
				if (x in SOMAM) == (k == 4) and x not in ["brilho", "feixes", "reflexo"]: Logotipo.efeito(c, x, cores, a, t * 0.72, nome, r.get("simbolo", nome))
