class_name Controle
extends RefCounted
## Teclado, mouse e controle (Xbox, PlayStation e genéricos) viram o mesmo Comando.

static var com_controle := false      # último aparelho usado, para os desenhos dos botões
static var marca := "xbox"            # xbox, ps, switch
var s: Surfista
var cam: Cinegrafista
var ativo := true
var _sinal := 1.0
var _pulo := 0.0
var _rm := Vector2.ZERO
var _ent := {}
var _fura := false
var facil: Facil = null       # controle fácil ligado (Ajustes > Controles)

const ACOES := {
	"esq": [KEY_A, KEY_LEFT], "dir": [KEY_D, KEY_RIGHT], "cima": [KEY_W, KEY_UP], "baixo": [KEY_S, KEY_DOWN],
	"levanta": [KEY_SPACE], "tubo": [KEY_SHIFT], "fura": [KEY_C, KEY_CTRL], "usa": [KEY_E], "festa": [KEY_F],
	"camera": [KEY_V], "replay": [KEY_R], "gira_e": [KEY_Q], "gira_d": [KEY_X], "pausa": [KEY_ESCAPE], "foto": [KEY_P], "senta": [KEY_Z],
}
const BOTOES := {
	"levanta": JOY_BUTTON_A, "tubo": JOY_BUTTON_X, "fura": JOY_BUTTON_B, "usa": JOY_BUTTON_Y, "gira_e": JOY_BUTTON_LEFT_SHOULDER, "gira_d": JOY_BUTTON_RIGHT_SHOULDER,
	"camera": JOY_BUTTON_RIGHT_STICK, "festa": JOY_BUTTON_DPAD_UP, "replay": JOY_BUTTON_DPAD_DOWN, "pausa": JOY_BUTTON_START, "foto": JOY_BUTTON_BACK, "senta": JOY_BUTTON_LEFT_STICK,
}
const DESENHO := {
	"xbox": {"cima": "L ↑", "baixo": "L ↓", "esq": "L ←", "dir": "L →", "levanta": "A", "tubo": "X", "fura": "B", "usa": "Y", "gira_e": "LB", "gira_d": "RB", "camera": "R3", "festa": "▲", "replay": "▼", "pausa": "≡", "foto": "⧉", "senta": "L3"},
	"ps": {"cima": "L ↑", "baixo": "L ↓", "esq": "L ←", "dir": "L →", "levanta": "✕", "tubo": "□", "fura": "○", "usa": "△", "gira_e": "L1", "gira_d": "R1", "camera": "R3", "festa": "▲", "replay": "▼", "pausa": "≡", "foto": "⧉", "senta": "L3"},
	"teclado": {"cima": "W", "baixo": "S", "esq": "A", "dir": "D", "levanta": "ESPAÇO", "tubo": "SHIFT", "fura": "C", "usa": "E", "gira_e": "Q", "gira_d": "X", "camera": "V", "festa": "F", "replay": "R", "pausa": "ESC", "foto": "P", "senta": "Z"},
}


static func registrar() -> void:
	for a: String in ACOES:
		if InputMap.has_action(a):
			continue
		InputMap.add_action(a, 0.3)
		for k: int in ACOES[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
		if BOTOES.has(a):
			var b := InputEventJoypadButton.new()
			b.button_index = BOTOES[a]
			b.device = -1
			InputMap.action_add_event(a, b)
	for q: Array in [["esq", JOY_AXIS_LEFT_X, -1.0], ["dir", JOY_AXIS_LEFT_X, 1.0], ["cima", JOY_AXIS_LEFT_Y, -1.0], ["baixo", JOY_AXIS_LEFT_Y, 1.0], ["tubo", JOY_AXIS_TRIGGER_RIGHT, 1.0]]:
		var m := InputEventJoypadMotion.new()
		m.axis = q[1]
		m.axis_value = q[2]
		m.device = -1
		InputMap.action_add_event(q[0], m)


## Chame no _input da cena: descobre o aparelho em uso.
static func observar(e: InputEvent) -> void:
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.5):
		com_controle = true
		var n := Input.get_joy_name(e.device).to_lower()
		marca = "ps" if n.contains("dualsense") or n.contains("dualshock") or n.contains("ps4") or n.contains("ps5") or n.contains("sony") else "xbox"
	elif e is InputEventKey or e is InputEventMouseButton:
		com_controle = false


## Apertou agora? No gatilho e no analógico, `is_action_pressed` do evento responde sim a cada tremor.
static func apertou(e: InputEvent, a: String) -> bool:
	return e.is_action_pressed(a) and (not e is InputEventJoypadMotion or Input.is_action_just_pressed_by_event(a, e))


static func tecla(a: String) -> String:
	return str((DESENHO[marca if com_controle else "teclado"] as Dictionary).get(a, a))


static func vibrar(fraco: float, forte: float, t: float) -> void:
	if com_controle and bool(Perfil.d.get("vibra", true)):
		for j in Input.get_connected_joypads():
			Input.start_joy_vibration(j, fraco, forte, t)


func mouse(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_rm += (e as InputEventMouseMotion).relative


## Troca entre controle fácil (0), normal (1) e simulação (2), também no meio da sessão.
func usar(modo: int) -> void:
	s.assist = [0.95, 0.6, 0.2][modo]
	s.facil = modo == 0
	if modo != 0:
		facil = null
	elif facil == null:
		facil = Facil.new()
		facil.ligar(s)


func passo(dt: float) -> void:
	var c := s.cmd
	c.largar = false
	_ent = {}
	c.vertical = 0.0
	if not ativo:
		c.lado = 0.0; c.peso = 0.0; c.remar = 0.0; c.andar = Vector2.ZERO
		c.levantar = false; c.tubo = false; c.furar = false; c.agarrar = false; c.girar = 0.0; c.sentar = false; c.mergulhar = false; c.subir = false; c.correr = false
		return
	var v := Input.get_vector("esq", "dir", "baixo", "cima", 0.12)
	# a borda que o jogador quer enterrar depende de onde a câmera olha
	if cam != null and cam.modo != Cinegrafista.PRIMEIRA:
		var d := cam.global_transform.basis.x.dot(s.direita())
		if absf(d) > 0.25:
			_sinal = signf(d)
	else:
		_sinal = 1.0
	c.tela = v
	c.lado = v.x * _sinal
	c.peso = v.y
	c.remar = maxf(v.y, 0.0)
	c.levantar = Input.is_action_pressed("levanta") if s.estado in [Surfista.SURFANDO, Surfista.VOANDO] else Input.is_action_just_pressed("levanta") or _pulo > 0.0
	# apertou um pouco cedo: vale por 0,25 s
	if Input.is_action_just_pressed("levanta") and s.estado == Surfista.REMANDO:
		_pulo = 0.25
	_pulo = maxf(_pulo - dt, 0.0)
	if s.estado != Surfista.REMANDO:
		_pulo = 0.0
	c.tubo = Input.is_action_pressed("tubo")
	c.agarrar = c.tubo
	c.furar = Input.is_action_just_pressed("fura")
	c.mergulhar = Input.is_action_pressed("fura")
	c.subir = Input.is_action_pressed("levanta")
	c.correr = Input.is_action_pressed("tubo")
	c.sentar = Input.is_action_just_pressed("senta") or (v.y < -0.6 and s.estado == Surfista.REMANDO)
	c.girar = Input.get_axis("gira_e", "gira_d") * _sinal
	# sentado na prancha, o botão de furar vira mergulho livre; remando, só com o mar calmo em volta
	if Input.is_action_just_pressed("fura") and (s.estado == Surfista.SENTADO or (s.estado == Surfista.REMANDO and mar_calmo())):
		c.furar = false
		c.largar = true
	if facil != null and s.estado in [Surfista.SENTADO, Surfista.REMANDO, Surfista.SURFANDO, Surfista.VOANDO] and not c.largar:
		_fura = c.furar and s.estado == Surfista.REMANDO
		_ent = {"v": v, "acao": Input.is_action_pressed("levanta"), "acao_ja": Input.is_action_just_pressed("levanta"), "tubo": Input.is_action_pressed("tubo"),
			"girar": Input.get_axis("gira_e", "gira_d") * _sinal, "mira": cam.mira() if cam != null else s.frente, "lado_tela": cam.global_transform.basis.x if cam != null else s.direita()}
	else:
		_ent = {}
	if cam != null and s.estado in [Surfista.TERRA, Surfista.NADANDO, Surfista.MERGULHO]:
		var b := cam.global_transform.basis
		var fr := Vector3(-b.z.x, 0, -b.z.z).normalized()
		var di := Vector3(b.x.x, 0, b.x.z).normalized()
		var w := di * v.x + fr * v.y
		c.andar = Vector2(w.x, w.z).limit_length(1.0)
		if s.estado == Surfista.MERGULHO:
			var mi := cam.mira()
			c.vertical = mi.y * v.y
			c.andar = Vector2(w.x, w.z) - Vector2(fr.x, fr.z) * v.y * (1.0 - sqrt(maxf(1.0 - mi.y * mi.y, 0.0)))
		c.lado = 0.0
	if cam != null:
		var r := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		if r.length() < 0.15:
			r = Vector2.ZERO
		var sens := float(Perfil.d.get("sensibilidade", 1.0))
		var ru := dt / maxf(Engine.time_scale, 0.05)
		cam.giro += (-r * 2.4 * ru + -_rm * 0.0028) * Vector2(1, -1 if bool(Perfil.d.get("inverte_y", false)) else 1) * sens
		_rm = Vector2.ZERO
		cam.giro.y = clampf(cam.giro.y, -0.6, 0.9)
		# solto na onda, a câmera volta para trás do surfista
		if not cam.orbita() and s.estado in [Surfista.SURFANDO, Surfista.SUBINDO, Surfista.REMANDO] and r == Vector2.ZERO:
			cam.giro = cam.giro.lerp(Vector2.ZERO, 1.0 - exp(-dt * 1.6))


## Um passo de física do controle fácil: decide de novo a cada passo, não só a cada quadro.
func fino(dt: float) -> void:
	if facil == null or _ent.is_empty() or not s.estado in [Surfista.SENTADO, Surfista.REMANDO, Surfista.SURFANDO, Surfista.VOANDO]:
		return
	facil.passo(dt, _ent)
	s.cmd.furar = s.cmd.furar or (_fura and s.estado == Surfista.REMANDO)
	_ent["acao_ja"] = false
	_fura = false


## Nenhuma onda chegando nos próximos segundos: dá para largar a prancha.
func mar_calmo() -> bool:
	for o in s.mar.ondas:
		var d := s.pos.z - o.zc
		if d > -4.0 and d < 14.0 and s.mar.estado(o, s.pos.x).p > -0.5:
			return false
	return true
