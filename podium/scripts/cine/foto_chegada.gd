class_name FotoChegada
extends Node
## Foto de chegada de verdade, como a da cronometragem: uma câmera parada na linha vê só uma fresta, e cada quadro da prova grava a
## fresta ao lado da anterior. O eixo horizontal da imagem é o tempo, não o espaço: quem cruza primeiro sai à direita, e a distância
## entre dois corpos é a diferença deles no cronômetro. Só imagem: não muda tempo, ordem nem sorteio.
## Uso: FotoChegada.nova(prova, ponto da linha no meio da pista, sentido da corrida, meia largura); arma(v) quando o líder se aproxima;
## passo(dt) a cada passo da prova; desenha(hud, linhas) depois da chegada.

const ALTO := 420                     # pixels de altura
const FRESTA := 48                    # pixels de largura da câmera (sobra para quadros lentos)
const VISTA := 4.5                    # metros de altura na imagem
const DURA := 1.15                    # segundos de cronômetro que cabem na fita

var gravando := false
var pronta := false
var t := 0.0                          # cronômetro da fita
var v := 10.0                         # m/s de quem cruza: dá a proporção certa dos corpos
var _soma := 0.0
var _x := 0.0
var _larg := 0
var _fenda: SubViewport
var _fita: SubViewport
var _peca: TextureRect
var _recorte: AtlasTexture


static func nova(s: Sport, linha: Vector3, sentido: Vector3, meia: float) -> FotoChegada:
	# a segunda câmera refaz as sombras: só do nível Alto para cima, e só com imagem
	if not Sport.draw_anim or not Gfx.at(Gfx.ALTA) or DisplayServer.get_name() == "headless":
		return null
	var f := FotoChegada.new()
	f.name = "FotoChegada"
	f._fenda = SubViewport.new()
	f._fenda.size = Vector2i(FRESTA, ALTO)
	f._fenda.msaa_3d = Viewport.MSAA_4X
	f._fenda.positional_shadow_atlas_size = 0
	f._fenda.render_target_update_mode = SubViewport.UPDATE_DISABLED
	f.add_child(f._fenda)
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = VISTA
	c.near = 0.05
	c.far = meia * 2.0 + 3.0
	# de fora da pista e um pouco do alto: as raias se empilham na imagem em vez de se tapar
	var fora := sentido.cross(Vector3.UP).normalized()
	var alto := deg_to_rad(14.0)
	var d := (fora * cos(alto) + Vector3.UP * sin(alto)).normalized()
	var alvo := linha + Vector3.UP * 0.92
	c.transform = Transform3D(Basis.looking_at(-d, Vector3.UP), alvo + d * (meia + 0.7) / cos(alto))
	f._fenda.add_child(c)
	c.current = true
	s.add_child(f)
	return f


func arma(vel: float) -> void:
	if gravando or pronta or not is_inside_tree():
		return
	v = clampf(vel, 4.0, 22.0)
	t = 0.0
	_larg = int(DURA * v * ALTO / VISTA)
	_fita = SubViewport.new()
	_fita.size = Vector2i(_larg, ALTO)
	_fita.disable_3d = true
	_fita.transparent_bg = false
	_fita.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	_fita.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_fita)
	_recorte = AtlasTexture.new()
	_recorte.atlas = _fenda.get_texture()
	_peca = TextureRect.new()
	_peca.texture = _recorte
	_peca.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_peca.stretch_mode = TextureRect.STRETCH_SCALE
	_peca.visible = false
	_fita.add_child(_peca)
	_fenda.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_x = float(_larg)
	_soma = 0.0
	gravando = true


func passo(dt: float) -> void:
	if gravando:
		_soma += dt


func _process(_dt: float) -> void:
	if not gravando or _soma <= 0.0:
		if _peca != null:
			_peca.visible = false
		return
	var w := minf(_soma * v * ALTO / VISTA, float(FRESTA))
	_x -= w
	t += _soma
	_soma = 0.0
	_recorte.region = Rect2((FRESTA - w) * 0.5, 0, w, ALTO)
	_peca.position = Vector2(_x, 0)
	_peca.size = Vector2(w + 0.6, ALTO)      # um fio de sobra para não abrir fresta entre duas tiras
	_peca.visible = true
	if _x <= 0.0:
		gravando = false
		pronta = true
		_fecha.call_deferred()


## A fita está completa: solta a câmera e guarda só a imagem.
func _fecha() -> void:
	await get_tree().process_frame
	if is_instance_valid(_fenda):
		_fenda.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if is_instance_valid(_fita):
		_fita.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_peca.visible = false


## Encerra antes do fim da fita (a prova acabou): o que falta fica fora do recorte.
func encerra() -> void:
	if gravando:
		gravando = false
		pronta = true
		_fecha.call_deferred()


## linhas: [segundos na fita, "1º", "BRA", "9,79", é do jogador] por atleta, na ordem de chegada.
func desenha(h: Hud, linhas: Array, titulo := "FOTO DE CHEGADA") -> void:
	if not pronta or _fita == null:
		return
	var ate := 0.0
	for l: Array in linhas:
		ate = maxf(ate, minf(float(l[0]) + 0.09, DURA))
	var util := clampf(ate * v * ALTO / VISTA, 300.0, float(_larg) - _x)
	var k := minf(1120.0 / util, 0.86)
	var q := Rect2(h.W - 48.0 - util * k, h.H - 88.0 - ALTO * k, util * k, ALTO * k)
	h.draw_rect(Rect2(q.position - Vector2(10, 46), q.size + Vector2(20, 88)), Color(Hud.NAVY, 0.94 * h.al))
	h.text(q.position + Vector2(4, -24), titulo, 22, Hud.GOLD, "destaque", -1)
	h.draw_texture_rect_region(_fita.get_texture(), q, Rect2(_larg - util, 0, util, ALTO), Color(1, 1, 1, h.al))
	var ultimo := INF
	for l: Array in linhas:
		var x := q.end.x - float(l[0]) * v * ALTO / VISTA * k
		if x < q.position.x + 2.0:
			continue
		h.draw_line(Vector2(x, q.position.y), Vector2(x, q.end.y), Color(Hud.GOLD if l.size() > 4 and bool(l[4]) else Hud.WHITE, 0.85 * h.al), 1.5)
		if ultimo - x > 78.0:
			h.text(Vector2(x, q.end.y + 14), "%s %s" % [l[1], l[2]], 17, Hud.WHITE, "texto_forte")
			h.text(Vector2(x, q.end.y + 32), str(l[3]), 16, Hud.GOLD, "texto_forte")
			ultimo = x
