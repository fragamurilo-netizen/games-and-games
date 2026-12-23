extends Node
## Progresso e ajustes salvos do jogador (user://swellborn.json).

const ARQ := "user://swellborn.json"
const PADRAO := {
	"versao": 1, "controle": 0, "volta_auto": true, "aula": {}, "escola": false, "caderno": {}, "conchas": 0, "assistencia": 0.95, "dificuldade": 1, "dano": true, "tubarao": true, "lenta_auto": true, "camera": 0, "ondas": 0, "vibra": true, "sensibilidade": 1.0, "inverte_y": false,
	"vol_geral": 0.9, "vol_mar": 0.9, "vol_musica": 0.6, "vol_voz": 0.8, "qualidade": 2, "escala": 1.0, "auto": true, "tela_cheia": true, "vsync": true,
	"dinheiro": 3000, "surfista": "medina", "criados": [], "pranchas": [], "prancha": -1, "recordes": {}, "desafios": {}, "titulos": [], "temporada": {}, "pico": "pipeline", "tutorial": false,
}
var d := PADRAO.duplicate(true)
var _sujo := false
var salvar_ligado := true


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tool="):
			salvar_ligado = false          # teste não mexe no progresso de ninguém
			return
	if FileAccess.file_exists(ARQ):
		var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARQ))
		if j is Dictionary:
			for k: String in j:
				d[k] = j[k]
	elif DisplayServer.get_name() != "headless":
		var ini := partida(RenderingServer.get_video_adapter_type(), DisplayServer.screen_get_size())
		d["qualidade"] = ini[0]
		d["escala"] = ini[1]
	aplicar_tela()


func salvar() -> void:
	if not salvar_ligado:
		return
	# grava ao lado e troca: queda de luz no meio não apaga o progresso
	var f := FileAccess.open(ARQ + ".novo", FileAccess.WRITE)
	if f == null:
		push_warning("não deu para salvar o progresso")
		return
	f.store_string(JSON.stringify(d))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(ARQ + ".novo"), ProjectSettings.globalize_path(ARQ))


func aplicar_tela() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if d["tela_cheia"] else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if d["vsync"] else DisplayServer.VSYNC_DISABLED)
	aplicar_qualidade()


func aplicar_qualidade() -> void:
	var v := get_viewport()
	var q := int(d["qualidade"])                # 0 leve, 1 média, 2 alta, 3 máxima
	v.scaling_3d_scale = clampf(float(d["escala"]), 0.5, 1.0)
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if float(d["escala"]) < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	v.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X][q]
	v.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q < 2 else Viewport.SCREEN_SPACE_AA_DISABLED
	RenderingServer.directional_shadow_atlas_set_size([1024, 2048, 4096, 8192][q], q < 2)
	v.anisotropic_filtering_level = [Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X, Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X][q]


const DEGRAUS := [[2, 1.0], [2, 0.75], [1, 0.75], [1, 0.6], [0, 0.6], [0, 0.5]]

## Qualidade da primeira abertura: placa integrada começa leve, tela 4K começa com a resolução interna menor.
static func partida(tipo: int, tela: Vector2i) -> Array:
	if tipo == RenderingDevice.DEVICE_TYPE_CPU:
		return [0, 0.5]
	var alvo := 1.3e6 if tipo == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU else 3.8e6
	return [1 if tipo == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU else 2, clampf(snappedf(sqrt(alvo / maxf(float(tela.x) * tela.y, 1.0)), 0.05), 0.5, 1.0)]


static func degraus_a_descer(fps: float) -> int:
	return 3 if fps < 16.0 else 2 if fps < 28.0 else 1


## Próximo degrau mais leve do ajuste automático.
func descer_qualidade() -> void:
	for g: Array in DEGRAUS:
		if int(g[0]) < int(d["qualidade"]) or (int(g[0]) == int(d["qualidade"]) and float(g[1]) < float(d["escala"]) - 0.01):
			d["qualidade"] = g[0]
			d["escala"] = g[1]
			aplicar_qualidade()
			salvar()
			return


## Ficha do surfista escolhido (do circuito ou criado).
func ficha(id := "") -> Dictionary:
	if id == "":
		id = str(d["surfista"])
	for c: Dictionary in d["criados"]:
		if c["id"] == id:
			return c
	return Dados.surfista(id)


## Prancha em uso: -1 é a do próprio surfista.
func prancha() -> Dictionary:
	var i := int(d["prancha"])
	var l: Array = d["pranchas"]
	if i >= 0 and i < l.size():
		return l[i]
	return ficha().get("prancha", {})


func ganhar(q: int) -> void:
	d["dinheiro"] = maxi(int(d["dinheiro"]) + q, 0)
	salvar()


func recorde(pico: String, k: String, v: float) -> bool:
	var r: Dictionary = d["recordes"].get(pico, {})
	if v > float(r.get(k, 0.0)):
		r[k] = snappedf(v, 0.01)
		d["recordes"][pico] = r
		return true
	return false
