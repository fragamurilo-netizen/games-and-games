class_name Figurante
extends Sprite2D
## Uma pessoa no palco. Anda por uma lista de pontos no chão (metros), para, conversa, aplaude. A folha de quadros vem da Fabrica.

const DIRS := [0, 45, 90, 135, 180, 225, 270, 315]
const RET := [0, 90, 180, 270]

var ficha := {}
var op := {}
var gx := 0.0
var gy := 0.0
var gz := 0.0                ## altura do piso onde está, em metros
var olha := 45.0
var pose := "parado"
var fases := 1
var veloc := 1.35
var rota: Array[Vector2] = []
var ao_chegar := Callable()
var tempo := 0.0
var ritmo := 1.6
var nome := ""
var w := 48
var h := 72
var dirs: Array = RET
var _chave := ""
var _cena: CenaIso           ## palco com luz calculada: a pessoa recebe o sol, entra na sombra dos prédios e tem a sua
var _sombra: Sprite2D
var _sol := 1.0
var _confere := 0.0


static func novo(ficha_: Dictionary, op_: Dictionary, x: float, y: float, esc := 30.0) -> Figurante:
	var f := Figurante.new()
	f.ficha = ficha_
	f.op = op_.duplicate()
	f.op.esc = esc
	f.w = int(esc * 1.7)
	f.h = int(esc * 2.6)
	f.gx = x
	f.gy = y
	f.centered = false
	f.tempo = randf()
	f.faz("parado")
	return f


## Boneco para ver de perto: desenhado com `esc` pontos por metro e mostrado no mesmo tamanho dos outros.
static func fino(ficha_: Dictionary, op_: Dictionary, x: float, y: float, esc := 84.0) -> Figurante:
	var f := novo(ficha_, op_, x, y, esc)
	f.scale = Vector2.ONE * (30.0 / esc)
	f.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return f


## Muda de pose. Direções de quem anda são só quatro; parado aceita oito.
func faz(p: String, graus := -1.0, n := -1) -> Figurante:
	pose = p
	if graus >= 0.0:
		olha = graus
	fases = n if n > 0 else {"anda": 8, "corre": 8, "carrega": 8, "aplaude": 4, "aplaude_s": 4, "fala": 6, "acena": 6, "danca": 8, "celebra": 6, "trofeu": 4, "luta": 6, "claquete": 4, "microfone": 6, "escreve": 4}.get(p, 1)
	dirs = RET if p in ["anda", "corre", "carrega"] else [int(round(olha / 45.0)) * 45 % 360]
	var k := "%s|%d|%s" % [p, fases, str(dirs)]
	if k != _chave:
		_chave = k
		texture = Fabrica.boneco(ficha, op, p, fases, dirs, w, h)
		hframes = 1
		region_enabled = true
	_quadro()
	return self


const SOMBRA := """
shader_type canvas_item;
render_mode unshaded;
uniform float forca = 0.5;
varying vec4 q;
void vertex(){ q = vec4(0.0); }
void fragment(){
	float a = 0.0;
	vec2 r = TEXTURE_PIXEL_SIZE * 0.9;
	for (int i = 0; i < 9; i++) a += texture(TEXTURE, UV + r * vec2(float(i % 3) - 1.0, float(i / 3) - 1.0)).a;
	COLOR = vec4(0.03, 0.035, 0.08, a / 9.0 * forca);
}
"""
static var _mat_sombra: Shader


func recebe_luz(c: CenaIso) -> void:
	_cena = c
	if _mat_sombra == null:
		_mat_sombra = Shader.new()
		_mat_sombra.code = SOMBRA
	_sombra = Sprite2D.new()
	_sombra.centered = false
	_sombra.region_enabled = true
	_sombra.material = ShaderMaterial.new()
	_sombra.material.shader = _mat_sombra
	c.chao.add_child(_sombra)
	tree_exiting.connect(func(): if is_instance_valid(_sombra): _sombra.queue_free())


## A silhueta deitada no chão, para o lado contrário do sol.
func _projeta(dt: float) -> void:
	if _cena.luz.is_empty(): return
	_confere -= dt
	if _confere <= 0.0:
		_confere = 0.09
		_sol = _cena.ensolarado(gx, gy, 0.9 + gz)
		var c := _cena.luz_em(gx, gy, _sol)
		self_modulate = self_modulate.lerp(c, 1.0 if self_modulate == Color.WHITE else 0.5)
	var s: Vector3 = _cena.luz.sol
	var cai := Vector2(-s.x, -s.y) / maxf(s.z, 0.3)
	var l := Iso.proj(cai.x, cai.y, 0.0, 1.0)      # para onde vai um metro de altura
	_sombra.texture = texture
	_sombra.region_rect = region_rect
	_sombra.offset = Vector2(-w * 0.5, -h * 0.9)
	_sombra.transform = Transform2D(Vector2(scale.x, 0.0), -l * scale.y, position + Vector2(0, 0.5 - gz * CenaIso.ESC))
	var brilho: float = _cena.luz.cor.get_luminance()
	_sombra.material.set_shader_parameter("forca", clampf(brilho * 0.5, 0.0, 0.6) * (0.12 + 0.88 * _sol))
	_sombra.visible = visible


func vai(pontos: Array[Vector2], modo := "anda", chegou := Callable()) -> Figurante:
	rota = pontos
	ao_chegar = chegou
	faz(modo)
	return self


func _process(dt: float) -> void:
	tempo += dt * ritmo
	if not rota.is_empty():
		var a: Vector2 = rota[0]
		var d := a - Vector2(gx, gy)
		var passo := veloc * dt * (2.6 if pose == "corre" else 1.0)
		if d.length() <= passo:
			gx = a.x
			gy = a.y
			rota.remove_at(0)
			if rota.is_empty():
				if ao_chegar.is_valid():
					ao_chegar.call()
				else:
					faz("parado")
		else:
			gx += d.normalized().x * passo
			gy += d.normalized().y * passo
			olha = rad_to_deg(d.angle())
	_quadro()


func _quadro() -> void:
	position = CenaIso.tela(gx, gy)
	var linha := 0
	if dirs.size() > 1:
		linha = posmod(int(round(olha / 90.0)), 4)
	region_rect = Rect2(int(fposmod(tempo, 1.0) * fases) % fases * w, linha * h, w, h)
	offset = Vector2(-w * 0.5, -h * 0.9 - gz * CenaIso.ESC / scale.y)
	if _cena: _projeta(get_process_delta_time())
