extends "res://scripts/ferramentas/promo.gd"
## O trailer em inglês: a mesma máquina de gravar, outro roteiro. Cada promessa épica leva uma resposta sem glamour.
## Só letra grande e curta na tela, nada de texto miúdo; por isso nenhuma tela com menu aparece aqui.
##   --tool=cena --o=promo --en --cena=corpo --saida=pasta [--passo=30]

const ROTEIRO := {
	"abre": [7.0, []], "visao": [6.0, []], "corpo": [8.0, []], "marca": [4.0, []], "lote": [6.0, []], "elenco": [8.0, []],
	"set": [3.0, []], "tomadas": [7.0, []], "seculo": [8.0, []], "capas": [8.0, []], "estreia": [4.0, []], "mae": [4.0, []],
	"premio": [9.0, []], "fim": [9.0, []]}
const EPOCAS := [[1926, "mudo", "NO SOUND"], [1947, "pb", "NO COLOR"], [1968, "cor", "ALL THE COLOR"], [1987, "cor", "ALL THE HAIR"]]
const TITULOS := "MIDNIGHT TAXES|LOVE ON HOLD|THE GOOD DENTIST|ZOMBIE PROM NIGHT|MY OTHER HUSBAND|MOON OVER OHIO|THE LONG LUNCH|DEAD SERIOUS|KISS ME, KAREN|THE SEVENTH ALIBI|GHOST ON MUTE|SPACE LAWYERS|A SONG FOR RITA|THE HAUNTED CONDO|RUN, GERALD|NO REFUNDS|THE QUIET TUBA|DRAGON SEASON|LAST BUS TO MARS|HEARTS & PARKING|THE BUTLER DID NOTHING|COLD SOUP|DANCE, MARGARET|THE IRON DUCHESS|TWELVE ANGRY CATS|SHARK WEEKEND|THE OTHER TWIN|SWORDS AT DAWN|GRANDMA IS OUT|THE VAULT|BLUE TANGO|WRONG CASTLE|THE LOST SOCK|ROBOT IN LOVE|PARIS, AGAIN|THE WIDOW'S MAP|NIGHT SHIFT|BAD KNIGHT|SUNDAY VILLAIN|TOO MANY SPIES|THE FOG RETURNS|HONEY, I'M A SPY|LUNAR DINER|THE FINAL FERRY|MISTER THUNDER|SMALL TOWN KAIJU|THE RED TELEGRAM|OOPS, A CURSE|WEDDING CRISIS|THE LAST TYPIST"
const PLACAS := {"PALÁCIO": "PALACE", "MONTAGEM": "EDITING", "ATELIÊ": "POSTERS", "ESTÚDIO": "STAGE", "ESCRITÓRIO": "OFFICE", "ELENCO": "CASTING", "ROTEIROS": "SCRIPTS", "TALENTOS": "TALENT", "REFLETOR": "SPOTLIGHT", "EM CARTAZ": "NOW SHOWING", "ESTREIA HOJE": "TONIGHT",
	"PRÊMIOS": "AWARDS", "JORNAIS": "NEWS", "SÉRIES": "SERIES", "ESTATÍSTICAS": "NUMBERS", "VIAGENS": "TRAVEL", "BANCO": "BANK", "EM OBRA": "SOON", "DISPONÍVEL": "FOR SALE", "PRODUÇÃO": "FILMING"}
static var mudo := false    ## --mudo grava sem as letras, para os cortes verticais
const ALTO := 20.6          ## unidades do corpo que cabem no quadro, com lugar em cima para o braço erguido
const TOPO := -4.7
const CREME := Color("fff4dc")
const AMARELO := Color("ffc93f")


func _cenas() -> Dictionary:
	mudo = OS.get_cmdline_user_args().has("--mudo")
	return ROTEIRO


func _partida(ano := 2027) -> void:
	await super._partida(ano)
	Iso.troca_letreiro = PLACAS
	var ts := TITULOS.split("|")
	var i := 0
	for f in m.filmes.values():
		f.titulo = ts[(i * 7) % ts.size()]
		i += 1


# ---------------------------------------------------------------- elenco fixo da peça, todo inventado

func _gente(quem: String) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = {"ela": 14, "ator": 33, "mae": 8, "diretor": 71, "banco": 5}.get(quem, hash(quem))
	match quem:
		"ela": return Fisico.sortear(r, {"fem": 1.0, "regiao": "america_latina"}).merged({"cabelo": "cachos_curtos", "cor": "castanho_escuro", "pele": 0.42, "oculos": "", "sardas": 0.0, "peso": 62.0, "altura": 168.0, "batom": 0.4, "gris_ini": 70.0, "chapeu": ""}, true)
		"ator": return Fisico.sortear(r, {"fem": 0.0, "regiao": "sul_europa"}).merged({"cabelo": "pompadour", "cor": "castanho", "barba": "bigode", "oculos": "", "musculo": 0.55, "peso": 80.0, "altura": 182.0, "calv_ini": 99.0, "calv_vel": 0.0, "gris_ini": 70.0, "chapeu": ""}, true)
		"mae": return Fisico.sortear(r, {"fem": 1.0, "regiao": "america_latina"}).merged({"cabelo": "cachos_curtos", "cor": "castanho_escuro", "pele": 0.36, "oculos": "redondo", "peso": 72.0, "altura": 158.0, "batom": 0.8, "gris_ini": 30.0, "gris_vel": 1.6, "brinco": 1, "chapeu": "", "mandibula": -0.45, "queixo_larg": -0.4, "sob_alt": 1.0, "sob_esp": -0.6, "sob_arco": 0.7, "labio_sup": 0.4, "labio_inf": 0.4}, true)
		"diretor": return Fisico.sortear(r, {"fem": 0.0, "regiao": "norte_europa"}).merged({"cabelo": "calvo", "cor": "ruivo", "barba": "cheia", "oculos": "redondo", "peso": 96.0, "altura": 176.0, "musculo": 0.1, "gris_ini": 60.0, "chapeu": ""}, true)
	return Fisico.sortear(r, {"fem": 0.0, "regiao": "leste_asia"}).merged({"cabelo": "lambido", "cor": "preto", "barba": "", "oculos": "hexagonal", "peso": 66.0, "altura": 188.0, "calv_ini": 99.0, "calv_vel": 0.0, "gris_ini": 40.0, "chapeu": ""}, true)


## Corpo inteiro num quadro quadrado, com lugar para o braço aberto. Os pés ficam numa altura conhecida.
func _corpo_(f: Dictionary, op: Dictionary, alt := 1500) -> Dictionary:
	var g := f.duplicate()
	var o := {"idade": 32.0, "cena": "drama"}.merged(op, true)
	for k in ["chapeu", "chapeu_cor", "oculos", "cabelo"]:
		if op.has(k): g[k] = op[k]
		o.erase(k)
	var vb := Rect2(-ALTO * 0.5, TOPO, ALTO, ALTO)
	o.merge({"malha": 60.0, "malha_corpo": 30.0, "vista": vb}, true)
	var tx := Fabrica.textura("promo|%s|%s|%d" % [hash(g), str(o), alt], func():
		var s := Svg.new()
		Corpo.new(s, g, o).desenha()
		return s.imagem(alt, alt, vb))
	return {"tx": tx, "pe": (Corpo.solas(g.altura) - TOPO) / ALTO}


## Ator que se mexe, da cintura para cima: respira, fala, pisca e gesticula com o motor das cenas do jogo.
## x e topo: centro da cabeça na tela. un: pontos da tela por unidade do corpo.
func _vivo(f: Dictionary, op: Dictionary, tipo: String, pose: Variant, expr: Variant, x: float, topo: float, un: float, papel := 0) -> Dictionary:
	var g := f.duplicate()
	var o := {"idade": 32.0}.merged(op, true)
	for k in ["chapeu", "chapeu_cor", "oculos", "cabelo"]:
		if o.has(k): g[k] = o[k]
		o.erase(k)
	var vira: float = o.get("vira", 0.0)
	var d := {"cinema": false, "pista": false, "set": "bar", "tipo": tipo, "noite": false, "ext": false, "pers": [], "semente": 4, "genero": op.get("genero", "comedia"), "epoca": "atual", "pb": false, "plano": "medio", "foco": 0, "adereco": "", "pose_": pose, "expr_": expr}
	var k := un / 800.0
	var a := Interpretacao.montar(d, [{"f": g, "op": o, "mal": false}, x / 800.0, topo / 800.0 + Quadro.CAIXA.position.y, k, vira, true, false, papel], 0, 1920, Quadro.cores(d), op.get("luz_", "estudio"), op.get("lado", 1.0))
	TocaTrailer.para_tela({"atores": [a]})
	return a


func _atua(c: Control, a: Dictionary, s: float, fala := "", dur := 3.0) -> void:
	Interpretacao.desenhar(c, a, {"dur": dur, "foco": 0, "legenda": fala}, s, Rect2(Vector2.ZERO, BASE), false)


## Só a cabeça e os ombros inteiros, para os closes sobre fundo liso.
func _busto_(f: Dictionary, op: Dictionary) -> ImageTexture:
	var o := {"idade": 32.0, "malha": 72.0, "malha_corpo": 30.0, "vista": Rect2(-2.7, -1.75, 5.4, 4.05)}.merged(op, true)
	return Fabrica.textura("promo_b|%s|%s" % [hash(f), str(o)], func():
		var s := Svg.new()
		Corpo.new(s, f, o).busto()
		return s.imagem(1440, 1080, o.vista))


## Desenha o corpo com os pés em (x, y). h são os pixels de 17,8 unidades, da cabeça ao chão com folga. estica amassa e alonga sem tirar o pé do chão.
func _poe(c: Control, q: Dictionary, x: float, y: float, h: float, estica := 0.0, cor := Color.WHITE, sombra := 0.5) -> void:
	var a := h * (1.0 + estica) * ALTO / 17.8
	var w := h * (1.0 - estica * 0.7) * ALTO / 17.8
	if sombra > 0.0: for i in 5: c.draw_colored_polygon(_oval(Vector2(x, y - h * 0.008), h * (0.05 + i * 0.013), h * (0.008 + i * 0.0025)), Color(0, 0, 0, sombra * 0.24))
	c.draw_texture_rect(q.tx, Rect2(x - w * 0.5, y - a * float(q.pe), w, a), false, cor)


static func _oval(o: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 32: p.append(o + Vector2(cos(TAU * i / 32) * rx, sin(TAU * i / 32) * ry))
	return p


## Um lugar do motor de cenas, vazio.
func _lugar(set_: String, genero: String, noite: bool, semente := 4, plano := "vazio", pers := [], ext := false) -> ImageTexture:
	var d := {"cinema": false, "pista": false, "set": set_, "tipo": "espetaculo", "noite": noite, "ext": ext, "pers": pers, "semente": semente, "genero": genero, "epoca": "atual", "pb": false, "iso": "US", "fundo": "montanhas", "plano": plano, "foco": 0, "adereco": ""}
	return ImageTexture.create_from_image(Quadro.desenha(d, 1920))


func _fundo(c: Control, tx: Texture2D, zoom := 1.0, foco := Vector2(800, 450), cor := Color.WHITE) -> void:
	c.draw_texture_rect(tx, Rect2(foco - foco * zoom, BASE * zoom), false, cor)


# ---------------------------------------------------------------- letras

static func _larg(txt: String, tam: int, esp: float) -> float:
	var f := Letras.fonte("LeagueGothic")
	var w := 0.0
	for l in txt: w += f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x + esp
	return w - esp


## Letra que chega com peso: entra grande, assenta e segue crescendo devagar. s é o tempo desde a entrada.
static func soco(c: Control, txt: String, s: float, o: Vector2, tam := 190, cor := CREME, sai := 99.0, giro := 0.0) -> void:
	if mudo: return
	if s < 0.0 or s > sai: return
	var u := clampf(s / 0.16, 0.0, 1.0)
	var e := lerpf(1.55, 1.0, 1.0 - pow(1.0 - u, 3.0)) + s * 0.012
	var esp := tam * 0.035
	while _larg(txt, tam, esp) > 1480.0: tam -= 6
	var f := Letras.fonte("LeagueGothic")
	var w := _larg(txt, tam, esp)
	c.draw_set_transform(o, giro, Vector2.ONE * e)
	for camada_ in 2:
		var x := -w * 0.5
		for l in txt:
			var p := Vector2(x, tam * 0.36)
			if camada_ == 0:
				c.draw_string_outline(f, p + Vector2(0, tam * 0.045), l, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, int(tam * 0.13), Color(0.03, 0.02, 0.05, 0.92 * u))
			else: c.draw_string(f, p, l, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(cor, u))
			x += f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x + esp
	c.draw_set_transform(Vector2.ZERO)


## A voz pomposa: letra larga que se afasta, para a piada ter de onde cair.
static func pompa(c: Control, txt: String, s: float, falta: float, y := 760.0, tam := 124) -> void:
	if mudo: return
	if s < 0.0 or falta < 0.0: return
	frase(c, txt, s, falta, y, tam, CREME)


func _preto(c: Control) -> void: c.draw_rect(Rect2(Vector2.ZERO, BASE), Color("07070b"))
func _flash(c: Control, s: float, forca := 0.8) -> void:
	if s >= 0.0 and s < 0.12: c.draw_rect(Rect2(Vector2.ZERO, BASE), Color(1, 1, 1, forca * (1.0 - s / 0.12)))


# ---------------------------------------------------------------- cenas

## A contagem nunca chega ao 1: a película enrosca, queima e a sala fica no escuro.
func _abre() -> void:
	var c := _tela(func(c: Control):
		_preto(c)
		if t < 1.0:
			var a := smoothstep(0.05, 0.7, t) * (0.9 + 0.1 * sin(t * 71.0))
			var o := Vector2(1690, -60)
			for i in 9: c.draw_polygon(PackedVector2Array([o, Vector2(-120, 150 + i * 14), Vector2(-120, 900 - i * 34)]), PackedColorArray([Color(1, 0.93, 0.78, 0.075 * a), Color(1, 0.93, 0.78, 0.0), Color(1, 0.93, 0.78, 0.0)]))
			_clarao(c, o + Vector2(-70, 60), 260, Color(1, 0.95, 0.82, 0.75 * a))
			for i in 150:
				var h := hash(i * 77)
				var k := fposmod((h % 1000) / 1000.0 + t * (0.01 + (h / 1000 % 10) * 0.004), 1.0)
				c.draw_circle(o.lerp(Vector2(-100, 200 + (h / 7 % 620) + sin(t * 1.3 + h) * 16), k), 1.0 + (h / 31 % 3) * 0.8, Color(1, 0.95, 0.85, 0.5 * a * sin(PI * k)))
			return
		if t < 3.0:
			var tr := Vector2((hash(int(t * 24)) % 7) - 3, (hash(int(t * 24) + 9) % 7) - 3)
			_guia(c, "3" if t < 2.0 else "2", fposmod(t, 1.0), tr)
			_flash(c, fposmod(t, 1.0) * 1.6, 0.5)
			return
		if t < 4.6:      # enrosca: o quadro escorrega na janela, depois a lâmpada fura o celuloide
			var s := t - 3.0
			var pulo := fposmod(floorf(s * 11.0) * 317.0 + s * 260.0, 900.0) if s < 0.62 else 340.0 + sin(s * 90.0) * 5.0
			c.draw_set_transform(Vector2(0, -pulo))
			_guia(c, "2", 0.98, Vector2(sin(s * 60) * 8, 0))
			c.draw_set_transform(Vector2(0, 900 - pulo))
			_guia(c, "2", 0.99, Vector2(sin(s * 60) * 8, 0))
			c.draw_set_transform(Vector2.ZERO)
			c.draw_rect(Rect2(0, 884 - pulo, 1600, 32), Color("0b0908"))
			if s > 0.6:
				var q := (s - 0.6) / 1.0
				var furos := [[Vector2(700, 470), 0.0, 1.0], [Vector2(1160, 250), 0.22, 0.7], [Vector2(330, 700), 0.34, 0.75], [Vector2(1010, 720), 0.45, 0.8]]
				for volta in [[1.32, Color(0.33, 0.16, 0.06, 0.55)], [1.14, Color("2a1108")], [1.04, Color("ff8b1e")], [0.98, Color("fff3c9")]]:
					for z in furos:
						var k := clampf((q - float(z[1])) / (1.0 - float(z[1])), 0.0, 1.0)
						if k <= 0.0: continue
						var raio: float = (40.0 + 900.0 * pow(k, 2.3)) * float(z[2]) * float(volta[0])
						var p := PackedVector2Array()
						for i in 60:
							var g := TAU * i / 60.0
							p.append(z[0] + Vector2(cos(g), sin(g)) * raio * (1.0 + 0.10 * sin(g * 5.0 + z[0].x) + 0.06 * sin(g * 11.0 + t * 9.0) + 0.03 * sin(g * 23.0 - t * 14.0)))
						c.draw_colored_polygon(p, volta[1])
			return
		soco(c, "WE'LL FIX IT", t - 5.25, Vector2(800, 350), 230)
		soco(c, "IN POST", t - 5.75, Vector2(800, 590), 230, AMARELO))
	await _espera()
	await _grava(func(_t): c.queue_redraw())


## A promessa épica e o gerente do banco.
func _visao() -> void:
	var ela := _gente("ela")
	var longe := _lugar("horizonte", "ficcao", false, 11, "longe", [{"f": ela, "op": {"idade": 32.0, "roupa": "heroina"}, "mal": false}], true)
	var banco := _lugar("escritorio", "comedia", false, 6)
	var eu := {"roupa": "urban", "vira": 18.0}
	var h := [_vivo(ela, eu, "dialogo", "mostra", "sorriso", 520, 250, 91.0), _vivo(ela, eu.merged({"vira": 9.0}, true), "dialogo", "mostra", {"sorriso": 1.0, "arregala": 0.75, "sobr": 0.8, "abre": 0.0}, 520, 250, 91.0, 2)]
	var ele := {"roupa": "terno_cinza", "idade": 48.0, "lado": -1.0}
	var b := [_vivo(_gente("banco"), ele.merged({"vira": -14.0}), "tensao_", "cruzados", "serio", 1110, 176, 91.0, 1), _vivo(_gente("banco"), ele.merged({"vira": -26.0}), "tensao_", "cruzados", {"cenho": 0.5, "sorriso": -0.3, "pisca": 0.45}, 1110, 176, 91.0, 1)]
	var c := _tela(func(c: Control):
		if t < 3.0:
			_fundo(c, longe, 1.02 + t * 0.05, Vector2(980, 600))
			pompa(c, "EVERY MASTERPIECE", t - 0.3, 1.55 - t, 770)
			pompa(c, "STARTS WITH A VISION", t - 1.6, 3.1 - t, 770)
			return
		var s := t - 3.0
		_fundo(c, banco, 1.12, Vector2(800, 500), Color(0.92, 0.9, 0.88))
		_atua(c, b[1 if s > 1.9 else 0], s + 0.4)
		_atua(c, h[1 if s > 1.9 else 0], s if s < 1.9 else s - 1.7, "It is a love story. About a haunted condo. In space.")
		soco(c, "YOURS STARTS", s - 0.5, Vector2(800, 640), 170)
		soco(c, "WITH A LOAN", s - 1.0, Vector2(800, 800), 170, AMARELO))
	await _espera()
	await _grava(func(_t): c.queue_redraw())


## Doze roupas no pulso da música, sempre a mesma pessoa.
func _corpo() -> void:
	var ela := _gente("ela")
	var l := []
	for x in [["urban", "parado", "sorriso", {}], ["gala_ouro", "uma_mao", "charme", {"cabelo": "coque_alto"}], ["cowboy", "cintura", "determinado", {"chapeu": "cowboy", "chapeu_cor": "8a5a34"}], ["heroina", "vitoria", "riso", {}], ["chef", "aponta", "furia", {}], ["espacial", "aceno", "sorriso", {}], ["rei", "sentinela", "serio", {"chapeu": "coroa"}], ["moto", "cruzados", "charme", {"oculos": "aviador"}], ["melindrosa", "danca", "riso", {"cabelo": "melindrosa"}], ["armadura", "guarda", "grito", {}], ["quimono", "mostra", "neutro", {"cabelo": "coque"}], ["detetive", "queixo", "serio", {"chapeu": "fedora", "chapeu_cor": "4a3b30"}], ["terno_cruzado", "cruzados", {"sorriso": 0.35, "torto": 1.0}, {"oculos": "aviador"}]]:
		l.append(_corpo_(ela, {"roupa": x[0], "pose": x[1], "expr": x[2], "cena": "estudio"}.merged(x[3], true), 2400 if l.size() == 12 else 1440))
	var tons := ["35506b", "7a4a1e", "7b5a35", "8c2430", "3c6a5a", "26406f", "5a2b62", "39404d", "7d2f5c", "4a5560", "2f6a66", "4b4136", "141824"]
	var c := _tela(func(c: Control):
		var i := mini(int(t / 0.5), 12)
		var s := t - i * 0.5
		var cor := Color(tons[i])
		c.draw_rect(Rect2(Vector2.ZERO, BASE), cor.darkened(0.45))
		for k in 24: c.draw_circle(Vector2(800, 430), 900.0 - k * 34, Color(cor.lightened(0.25), 0.07))
		var pisa := 0.10 * exp(-s * 11.0) * cos(s * 34.0)
		if i < 12:
			var f := Letras.fonte("LeagueGothic")
			for q in [["BE", 60.0 - t * 6.0, 0], ["ANYONE", 1000.0 + t * 3.0, 0]]:
				var tam := 430 if q[0] == "BE" else 235
				c.draw_string(f, Vector2(q[1] + (110.0 if q[0] == "BE" else 0.0), 590 if q[0] == "BE" else 545), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(CREME, smoothstep(0.0, 0.12, t if q[0] == "BE" else t - 0.5)))
			c.draw_colored_polygon(_oval(Vector2(800, 858), 330, 46), Color(cor.lightened(0.35), 0.45))
			_poe(c, l[i], 790, 872, 905, pisa)
			_flash(c, s, 0.35)
			return
		# corta a música: óculos escuros, braços cruzados
		var z := t - 6.0
		_poe(c, l[12], 800, 2033 + z * 14.0, 2253 + z * 16.0, 0.0, Color.WHITE, 0.0)
		soco(c, "EVEN A", z - 0.5, Vector2(320, 470), 190)
		soco(c, "PRODUCER", z - 0.5, Vector2(1235, 470), 190, AMARELO))
	await _espera()
	await _grava(func(_t): c.queue_redraw())


func _marca() -> void:
	var a := Abertura.nova(Logotipo.modelo("Era de ouro").merged({"nome": "Blackbird House", "lema": "", "abertura": "holofotes"}, true), false)
	a.fim_preto = false
	a.tocando = false
	jogo.add_child(a)
	a.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	a.pivot_offset = Vector2(800, 400)
	var c := _tela(func(c: Control):
		pompa(c, "EVERY STUDIO NEEDS A LOGO", t - 0.1, 2.05 - t, 800, 104)
		soco(c, "BIGGER", t - 2.0, Vector2(800, 815), 170, CREME, 0.98)
		soco(c, "BIGGER!", t - 3.0, Vector2(800, 760), 250, AMARELO)
		_flash(c, t - 2.0, 0.5)
		_flash(c, t - 3.0, 0.7))
	await _espera(20)
	await _grava(func(s: float):
		a.quadro(2.1 + s * 0.9)
		a.scale = Vector2.ONE * (1.0 if s < 2.0 else (1.7 if s < 3.0 else 3.1 + (s - 3.0) * 0.4))
		c.queue_redraw())


func _lote() -> void:
	await _partida()
	var l := Lote.new()
	jogo.add_child(l)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.monta(m)
	l.zoom_max = 3.0
	l.define_hora(10.0)
	var c := _tela(func(c: Control):
		pompa(c, "BUILD YOUR DREAM STUDIO", t - 0.3, 2.9 - t, 790, 120)
		pompa(c, "SLEEP IS OPTIONAL", t - 3.2, 6.1 - t, 790, 120))
	await _espera(60)
	await _grava(func(s: float):
		var u := smoothstep(0.0, 1.0, s / dur)
		l.define_hora(lerpf(13.0, 22.5, smoothstep(0.3, 0.75, s / dur)))
		l.centra(CenaIso.tela(lerpf(52, 66, u), lerpf(62, 46, u)), lerpf(1.7, 0.86, u), true)
		c.queue_redraw())


## A parede de desconhecidos, o escolhido sem jeito, e a vida inteira dele até ninguém conseguir tirá-lo do palco.
func _elenco() -> void:
	await _partida()
	var ids := Estrelato.inventados(m)
	ids.sort_custom(func(a, b): return hash(a) < hash(b))
	ids = ids.slice(0, 45)
	var tx := []
	for id in ids:
		var q := m.pessoa(id)
		tx.append(Fabrica.busto(Figurino.ficticia(q, 2027), {"idade": Elenco.idade(m, id), "roupa": ["camisa", "blazer", "vestido", "camiseta"][hash(id) % 4] if q.sexo == "F" else ["camisa", "blazer", "camiseta"][hash(id) % 3], "expr": ["sorriso", "neutro", "charme", "serio"][hash(id) % 4]}, 360, 440, "retrato"))
	var ator := _gente("ator")
	var cru := ator.merged({"cabelo": "tigela", "barba": "rala"}, true)
	var cara := {"arregala": 0.85, "sobr": 0.9, "sorriso": 1.0, "abre": 0.22}
	tx[22] = Fabrica.busto(cru, {"idade": 22.0, "roupa": "marinheiro", "expr": "neutro", "solto": true}, 360, 440, "retrato")
	var perto := _busto_(cru, {"idade": 22.0, "roupa": "marinheiro", "expr": cara, "cena": "estudio"})
	var vida := []
	for x in [[24, "camiseta", "sorriso", "tigela"], [30, "denim", "charme", "lado"], [36, "smoking", "charme", "pompadour"], [44, "smoking_branco", "riso", "pompadour"], [52, "terno_festa", "charme", "tras"], [60, "terno_moderno", "sorriso", "tras"], [70, "smoking", "riso", "tras"], [80, "smoking", "charme", "medio_m"], [92, "smoking", {"arregala": 0.7, "sobr": 0.9, "sorriso": 1.0, "abre": 0.6}, "medio_m"]]:
		vida.append(_busto_(ator.merged({"cabelo": x[3], "barba": "rala" if x[0] < 28 else "bigode", "gris_ini": 44.0, "gris_vel": 1.5}, true), {"idade": float(x[0]), "roupa": x[1], "expr": x[2], "cena": "drama"}))
	var c := _tela(func(c: Control):
		c.draw_rect(Rect2(Vector2.ZERO, BASE), Color("0b0d12"))
		if t < 2.5:
			var z := lerpf(0.92, 1.0, t / 2.0) if t < 2.0 else lerpf(1.0, 4.3, pow((t - 2.0) / 0.5, 2.0))
			var aceso := smoothstep(1.2, 1.7, t)
			for i in tx.size():
				var p := Vector2(i % 9 - 4, i / 9 - 2) * Vector2(192, 232)
				var r := Rect2(Vector2(800, 430) + (p - Vector2(90, 110)) * z, Vector2(180, 220) * z)
				var l := 1.0 if i == 22 else lerpf(0.78, 0.2, aceso)
				if i == 22: c.draw_rect(r.grow(5.0 * aceso * z), Color(AMARELO, aceso))
				c.draw_texture_rect(tx[i], r, false, Color(l, l, l))
			pompa(c, "DISCOVER UNKNOWN TALENT", t - 0.2, 2.2 - t, 800, 118)
			return
		if t < 4.5:
			var s := t - 2.5
			for k in 24: c.draw_circle(Vector2(560, 430), 950.0 - k * 36, Color(0.32, 0.38, 0.5, 0.06))
			c.draw_texture_rect(perto, Rect2(560 - 667 * (1.0 + s * 0.02), -90 - s * 10, 1334 * (1.0 + s * 0.02), 1000 * (1.0 + s * 0.02)), false)
			soco(c, "VERY", s - 0.7, Vector2(1220, 330), 230)
			soco(c, "UNKNOWN", s - 0.7, Vector2(1220, 560), 230, AMARELO)
			return
		var s := clampf((t - 4.5) / 2.25, 0.0, 1.0) * (vida.size() - 1)
		var k := int(s)
		for z in 24: c.draw_circle(Vector2(560, 430), 950.0 - z * 36, Color(0.62, 0.36, 0.16, 0.05))
		var g := 1.0 + (t - 4.5) * 0.015
		c.draw_texture_rect(vida[k], Rect2(560 - 667 * g, -90, 1334 * g, 1000 * g), false)
		soco(c, "MAKE", t - 4.7, Vector2(1220, 330), 210, CREME, 1.75)
		soco(c, "A LEGEND", t - 4.7, Vector2(1220, 540), 210, AMARELO, 1.75)
		soco(c, "HE WON'T", t - 6.75, Vector2(1220, 330), 210)
		soco(c, "RETIRE", t - 6.75, Vector2(1220, 550), 230, AMARELO))
	await _espera()
	await _grava(func(_t): c.queue_redraw())


func _filma() -> void:
	await _partida()
	var fs: Array = m.filmes.values().filter(func(x): return x.estudio == "jogador" and not x.cenas.is_empty() and x.papeis[0].ator != "")
	var f: Dictionary = fs[-1]
	f.fase = "filmagem"
	f.cenas[0].merge({"set": "bar", "ext": false, "noite": true, "filmada": -1, "abordagem": "grandioso"}, true)
	var i := SetIso.novo(jogo, f, 0)
	jogo.add_child(i)
	i.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	i._aviso.get_parent().get_parent().visible = false
	var c := _tela(func(c: Control):
		soco(c, "LIGHTS", t - 0.0, Vector2(800, 740), 240, CREME, 0.98)
		soco(c, "CAMERA", t - 1.0, Vector2(800, 740), 240, CREME, 0.98)
		soco(c, "ACTING", t - 2.0, Vector2(800, 740), 240, AMARELO)
		for k in 3: _flash(c, t - k, 0.45))
	await _espera(40)
	i._proximo() if i.estado < 0 else null
	while i.estado != 1: i._proximo()
	i.falta = 2.2
	i.zoom_max = 6.0
	await _grava(func(s: float):
		var k := int(s)
		var u := s - k
		i.centra(CenaIso.tela([12.5, 7.0, 9.6][k], [10.0, 11.0, 8.6][k], [2.6, 1.6, 1.5][k]), [3.4, 4.8, 6.0][k] * (1.0 + u * 0.05), true)
		c.queue_redraw())


## A mesma fala, quarenta e sete vezes.
func _tomadas() -> void:
	var ator := _gente("ator")
	var l := []
	for x in [["aponta", "determinado", -8.0, "confronto", -30], ["recua", "grito", 14.0, "susto", 60], ["danca", "riso", -16.0, "numero", -20], ["queixo", {"cenho": -0.9, "sorriso": -0.8, "pisca": 0.3}, 12.0, "emocao", 40], ["guarda", "furia", -3.0, "luta", 0], ["relaxado", {"pisca": 0.72, "sorriso": -0.25, "abre": 0.1}, 6.0, "dialogo", 20]]:
		l.append(_vivo(ator, {"roupa": "detetive", "vira": x[2], "idade": 38.0, "genero": "policial"}, x[3], x[0], x[1], 800.0 + x[4], 212, 121.0))
	var bar := _lugar("bar", "policial", true, 8)
	var dire := [_vivo(_gente("diretor"), {"roupa": "colete", "idade": 52.0, "vira": -4.0}, "dialogo", "cruzados", "serio", 800, 262, 121.0, 1), _vivo(_gente("diretor"), {"roupa": "colete", "idade": 52.0, "vira": 4.0}, "dialogo", "cruzados", {"sorriso": 0.8, "pisca": 0.25}, 800, 262, 121.0, 1)]
	var atras := _lugar("galpao", "drama", false, 3)
	var ini := [0.0, 1.0, 2.0, 2.5, 3.0, 3.5]
	var nome := ["TAKE 1", "TAKE 2", "TAKE 9", "TAKE 23", "TAKE 38", "TAKE 47"]
	var c := _tela(func(c: Control):
		if t < 4.5:
			var i := 0
			while i < 5 and t >= ini[i + 1]: i += 1
			var s: float = t - ini[i]
			_fundo(c, bar, 1.25 + s * 0.02, Vector2(800, 420), Color(0.8, 0.78, 0.78))
			_atua(c, l[i], s * 1.25 + 0.28, "To be or not to be, a detective", 1.9)
			soco(c, nome[i], s, Vector2(800, 775), 210, AMARELO if i == 5 else CREME)
			_flash(c, s, 0.6)
			return
		var s := t - 4.5
		_fundo(c, atras, 1.3, Vector2(800, 420), Color(0.62, 0.62, 0.66))
		_atua(c, dire[1 if s > 0.95 else 0], s + 0.5)
		soco(c, "PERFECT.", s - 0.95, Vector2(800, 775), 210, CREME, 0.6)
		soco(c, "ONE MORE.", s - 1.6, Vector2(800, 775), 230, AMARELO))
	await _espera()
	await _grava(func(_t): c.queue_redraw())


var _laque := []
var _boate: Texture2D


func _seculo(_eras := []) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 87
	_boate = _lugar("bar", "musical", true, 12)
	for x in [["mullet", 0.0, "norte_europa", "track", "aponta", "charme", "loiro", ""], ["farrah", 1.0, "america_norte", "cetim", "uma_mao", "riso", "loiro_escuro", ""], ["permanente", 1.0, "africa", "moto", "danca", "riso", "preto", ""], ["permanente", 0.0, "sul_europa", "denim", "cruzados", "serio", "castanho", "bigode"]]:
		_laque.append(_corpo_(Fisico.sortear(r, {"fem": x[1], "regiao": x[2]}).merged({"cabelo": x[0], "cor": x[6], "barba": x[7], "volume": 1.0, "calv_vel": 0.0, "calv_ini": 99.0, "gris_ini": 80.0, "chapeu": "", "altura": 170.0 + 8.0 * (1.0 - float(x[1]))}, true), {"roupa": x[3], "pose": x[4], "expr": x[5], "idade": 29.0}, 2000))
	await super._seculo(EPOCAS)


## Nos anos oitenta o cabelo tem agente próprio.
func _legenda(c: Control, txt: String, s: float) -> void:
	if txt == "ALL THE HAIR":
		_fundo(c, _boate, 1.2 + s * 0.02, Vector2(800, 430))
		for i in [0, 3, 2, 1]:
			var bate := fposmod(s * 2.0 + i * 0.25, 1.0)
			_poe(c, _laque[i], [250, 1030, 1350, 620][i], [1690, 1660, 1690, 1690][i], 1780 + s * 16, 0.012 * exp(-bate * 5.0), Color.WHITE, 0.0)
		for y in [0, 824]: c.draw_rect(Rect2(0, y, 1600, 76), Color.BLACK)
		if s < 0.1: c.draw_rect(Rect2(Vector2.ZERO, BASE), Color(1, 1, 1, 0.8 * (1.0 - s / 0.1)))
		c.draw_string(Letras.fonte("LeagueGothic"), Vector2(66, 843), "1987", HORIZONTAL_ALIGNMENT_LEFT, -1, 210, Color(0, 0, 0, 0.7))
		c.draw_string(Letras.fonte("LeagueGothic"), Vector2(60, 838), "1987", HORIZONTAL_ALIGNMENT_LEFT, -1, 210, Color(1, 0.79, 0.29))
	soco(c, txt, s - 0.35, Vector2(880, 770), 170)


## As continuações envelhecem o galã; depois, a parede inteira de cartazes.
func _capas() -> void:
	await _partida()
	var ator := _gente("ator")
	var serie := []
	for x in [["THE LAST GOODBYE", 34.0, 1986], ["THE LAST GOODBYE 2", 41.0, 1994], ["THE LAST GOODBYE 5", 58.0, 2009], ["THE LAST GOODBYE 11", 83.0, 2027]]:
		var d := Cartaz.avulsa(m, {"titulo": x[0], "genero": "acao", "ano": x[2], "iso": "US", "semente": 5})
		for p in d.pers: p.f = ator.merged({"gris_ini": 44.0, "gris_vel": 1.5}, true); p.op.merge({"idade": x[1], "roupa": "couro", "cores": {}}, true)
		var e := Cartaz.sugerir(d, 77, "solo")
		e.merge({"titulo": x[0], "nomes": [], "ficha": [], "estreia": "", "frase": "", "selos": [], "ty": 0.82, "tam": 1.25}, true)
		e.pers[0].op.merge({"idade": x[1]}, true)
		serie.append(Capa.textura(e, 900))
	var ts := TITULOS.split("|")
	var gs := ["terror", "comedia", "drama", "ficcao", "romance", "policial", "aventura", "fantasia", "suspense", "acao", "historico", "musical"]
	var tx := []
	for i in 98:
		var d := Cartaz.avulsa(m, {"titulo": ts[i % ts.size()], "genero": gs[(i * 5 + i / 50) % gs.size()], "ano": [1927, 1938, 1949, 1955, 1964, 1972, 1979, 1986, 1994, 2003, 2015, 2027][(i * 7) % 12], "iso": ["US", "BR", "KR", "FR", "JP", "IN"][i % 6], "semente": 400 + i})
		var e := Cartaz.sugerir(d, 400 + i)
		for k in 30:      # composição que traz letreiro próprio em português fica de fora
			if not CapaAutor.tem(e.comp) and e.comp not in ["taro", "selo"] and e.fundo != "": break
			e = Cartaz.sugerir(d, 1400 + i * 31 + k)
		e.merge({"titulo": ts[i % ts.size()], "nomes": [], "ficha": [], "estreia": "", "frase": "", "selos": []}, true)
		tx.append(Capa.textura(e, 300))
	var c := _tela(func(c: Control):
		c.draw_rect(Rect2(Vector2.ZERO, BASE), Color("0b0d12"))
		if t < 3.0:
			var i := mini(int(t / 0.75), 3)
			var s := t - i * 0.75
			for k in 24: c.draw_circle(Vector2(800, 450), 980.0 - k * 36, Color(0.45, 0.2, 0.2, 0.05))
			for k in i + 1:      # empilham como na parede do cinema
				var e := 1.0 if k < i else 1.0 + 0.5 * pow(1.0 - clampf(s / 0.16, 0, 1), 3.0)
				var h := 600.0 * e
				c.draw_set_transform(Vector2(236 + k * 376, 450 + (k % 2) * 18), [-0.05, 0.03, -0.025, 0.045][k], Vector2.ONE)
				c.draw_rect(Rect2(-h * 0.333 - 8, -h * 0.5 - 8, h * 0.667 + 16, h + 16), Color(0, 0, 0, 0.5))
				c.draw_texture_rect(serie[k], Rect2(-h * 0.333, -h * 0.5, h * 0.667, h), false)
			c.draw_set_transform(Vector2.ZERO)
			_flash(c, s, 0.4)
			return
		var u := 1.0 - pow(1.0 - clampf((t - 3.0) / 2.0, 0, 1), 3.0)
		var z := lerpf(5.2, 1.12, u) - (t - 3.0) * 0.015
		c.draw_set_transform(Vector2(800, 430), lerpf(-0.12, -0.055, u), Vector2.ONE * z)
		for i in tx.size():
			var p := Vector2(i % 14 - 6.5, i / 14 - 3) * Vector2(150, 220)
			p.y += (10.0 if (i % 14) % 2 else -10.0) * (t - 3.0)
			c.draw_texture_rect(tx[i], Rect2(p - Vector2(69, 102), Vector2(138, 204)), false)
		c.draw_set_transform(Vector2.ZERO)
		var esc := smoothstep(4.0, 4.5, t) * 0.5
		c.draw_rect(Rect2(Vector2.ZERO, BASE), Color(0, 0, 0, esc))
		soco(c, "MAKE EVERY KIND", t - 4.2, Vector2(800, 330), 230, CREME, 2.2)
		soco(c, "OF MOVIE", t - 4.2, Vector2(800, 580), 230, CREME, 2.2)
		soco(c, "EVEN GOOD ONES", t - 6.5, Vector2(800, 450), 260, AMARELO))
	await _espera()
	await _grava(func(_t): c.queue_redraw())


func _estreia() -> void:
	var x := func(c: Control): pompa(c, "OPENING NIGHT", t - 0.4, 3.9 - t, 790, 140)
	letreiro.draw.connect(func(): x.call(letreiro))
	await super._estreia()


## A sala vazia e a única pessoa que comprou ingresso.
func _mae() -> void:
	var s_ := Svg.new()
	Quadro.SalaCinema.sala(s_)
	var im := s_.imagem(1920, 1080, Quadro.CAIXA, false)
	im.convert(Image.FORMAT_RGBA8)
	Luz.vinheta(im, Color.BLACK, 0.5, Vector2(0.5, 0.5))
	var sala := ImageTexture.create_from_image(im)
	var mae := _gente("mae")
	var bate := {"be": [24, 130], "bd": [24, 130], "pe": [3, 0], "pd": [3, 0], "me": "palma", "md": "palma"}
	var a := _vivo(mae, {"roupa": "malha", "cores": {"c1": "b0536b"}, "idade": 62.0, "vira": 0.0, "genero": "romance"}, "palmas", bate, {"sorriso": 1.0, "abre": 0.35, "sobr": 0.9, "cenho": -0.9, "pisca": 0.12}, 800, 300, 122.0)
	var c := _tela(func(c: Control):
		_fundo(c, sala, 1.0 + t * 0.03, Vector2(800, 560))
		_atua(c, a, t, "Bravo! That is my baby! Bravo!", 4.0)
		soco(c, "THANKS, MOM", t - 1.75, Vector2(800, 775), 230, AMARELO))
	await _espera()
	await _grava(func(_t): c.queue_redraw())


## Quatro sorrisos, um envelope.
func _premio() -> void:
	await _partida()
	jogo.iniciar(m)
	var f: Dictionary = m.filmes.values().filter(func(x): return x.estudio == "jogador" and not x.get("semanas_bil", []).is_empty())[-1]
	var cat := {"cat": "filme", "nome": "Best Picture", "meu": true, "mudou": false, "no_lugar": "", "vence": f.id, "pessoa": "", "indicados": [{"obra": f.id, "pessoa": "", "titulo": f.titulo, "nota": 90.0, "meu": true, "real": false}]}
	var q := {"nome": "Golden Reel", "cerimonia": "promo", "ano": m.ano(), "festival": false, "cats": [cat]}
	m.premiacoes.push_front(q)
	m.pendencias = [{"tipo": "festa", "titulo": q.nome, "texto": "", "cerimonia": q.cerimonia, "ano": q.ano, "opcoes": [{"t": "", "det": "", "custo": 0.0, "r": ""}]}]
	jogo.atualizar()
	var n: NoiteGala = jogo.camada.get_child(0)
	_sem_painel(n)
	n.falta = 1e9
	n._indicados(cat)
	var g := RandomNumberGenerator.new()
	g.seed = 19
	var quem := [Fisico.sortear(g, {"fem": 0.0, "regiao": "africa"}).merged({"cabelo": "crespo_curto", "barba": "curta", "calv_vel": 0.0, "chapeu": ""}, true), Fisico.sortear(g, {"fem": 1.0, "regiao": "norte_europa"}).merged({"cabelo": "diva_40", "cor": "loiro", "batom": 0.9, "chapeu": ""}, true), _gente("ela").merged({"cabelo": "coque_alto"}, true), _gente("ator").merged({"cabelo": "tras"}, true)]
	var roupa := ["smoking", "gala", "gala_ouro", "smoking_branco"]
	var fixo := {"sorriso": 1.0, "sobr": 0.35, "arregala": 0.15}
	var raiva := {"sorriso": 0.95, "cenho": 0.95, "arregala": 0.55}
	var caras := []
	for i in 4:
		var v := []
		for e in ([fixo, "surpresa", "riso", "grito"] if i == 2 else [fixo, fixo, fixo.merged({"cenho": 0.35}, true), raiva]):
			v.append(Fabrica.busto(quem[i], {"idade": [44.0, 38.0, 32.0, 41.0][i], "roupa": roupa[i], "expr": e, "cena": "drama", "solto": true, "vira": [8.0, 4.0, -4.0, -8.0][i]}, 800, 1300, "retrato"))
		caras.append(v)
	var fundos := ["3a1d28", "1f2f47", "4b3516", "1d3a35"]
	var c := _tela(func(c: Control):
		var gala := t >= 3.0 and t < 5.0
		if not gala:
			var k := 0 if t < 3.0 else (1 if t < 5.0 else (2 if t < 6.6 else 3))
			var foco := 1.0 + (t * 0.03 if t < 3.0 else 0.09 + maxf(0.0, t - 6.6) * 0.07)
			c.draw_rect(Rect2(Vector2.ZERO, BASE), Color("0a0a0e"))
			for i in 4:
				var a := Rect2(6 + i * 398.5, 0, 392.5, 900)
				c.draw_rect(a, Color(fundos[i]))
				var tx: Texture2D = caras[i][k]
				var pula := absf(sin(t * TAU * 1.5)) * 22.0 if i == 2 and t >= 5.0 else 0.0
				var w := 392.5 / foco
				var alt := w * 900.0 / 392.5
				var ex: float = tx.get_width() / 554.0
				c.draw_texture_rect_region(tx, a, Rect2((277.0 - w * 0.5) * ex + tx.get_width() * 0.0, (30.0 + pula) * ex, w * ex, alt * ex))
				if i != 2 and t >= 5.0: c.draw_rect(a, Color(0, 0, 0, 0.18))
		pompa(c, "AND THE WINNER IS", t - 0.3, 2.9 - t, 800, 130)
		soco(c, "EVERYONE ELSE", t - 5.9, Vector2(800, 640), 170)
		soco(c, "IS THRILLED FOR YOU", t - 6.6, Vector2(800, 800), 170, AMARELO)
		_flash(c, t - 3.0, 0.8)
		_flash(c, t - 5.0, 0.6))
	await _espera(30)
	n._envelope(cat)
	var fez := [false]
	await _grava(func(s: float):
		var u := smoothstep(3.0, 5.0, s)
		n.cena.visible = s >= 3.0 and s < 5.0      # atrás dos retratos o palco só gastaria tempo
		n.cena.zoom_max = 3.0
		n.cena.centra(CenaIso.tela(15.6, lerpf(8.0, 6.6, u), 3.2), lerpf(2.1, 2.7, u), true)
		if not fez[0] and s >= 3.0:
			fez[0] = true
			n._vence(cat)
			n.brilho.confete(Vector2(800, 30), 200)
		c.queue_redraw())


## O nome, a frase, e o 1 que faltava na contagem.
func _fim() -> void:
	var logo: Texture2D = load("res://assets/marca/logo.png")
	var c := _tela(func(c: Control):
		_preto(c)
		if t < 6.0:
			c.draw_rect(Rect2(Vector2.ZERO, BASE), Color("11151f"))
			var a := smoothstep(0.0, 0.5, t)
			for k in 7:
				var ang := -PI / 2 + (k - 3) * 0.33 + sin(t * 0.55 + k * 1.7) * 0.2
				var o := Vector2(800 + (k - 3) * 150, 960)
				for j in 5:
					var w := 0.02 + j * 0.018
					c.draw_polygon(PackedVector2Array([o, o + Vector2(cos(ang - w), sin(ang - w)) * 1250, o + Vector2(cos(ang + w), sin(ang + w)) * 1250]), PackedColorArray([Color(1, 0.85, 0.55, 0.075 * a), Color(1, 0.85, 0.55, 0), Color(1, 0.85, 0.55, 0)]))
			_clarao(c, Vector2(1010, 330), 620, Color(1, 0.72, 0.3, 0.32 * a))
			for i in 70:
				var h := hash(i * 131)
				c.draw_circle(Vector2(h % 1600, fposmod(900 - (h / 1600 % 900) - t * (12 + h % 30), 900)), 1.0 + h % 3, Color(1, 0.86, 0.55, 0.4 * a * (0.5 + 0.5 * sin(t * 2 + h))))
			var e := 1.0 + 1.5 * pow(1.0 - clampf(t / 0.3, 0, 1), 3.0) + t * 0.006
			var parte := Rect2(0, 60, logo.get_width(), 462)      # só o nome: a faixa de baixo do logo é em português
			var w := 1180.0 * e
			var r := Rect2(800 - w / 2, 350 - w * 462.0 / logo.get_width() / 2, w, w * 462.0 / logo.get_width())
			c.draw_texture_rect_region(logo, r, parte, Color(1, 1, 1, smoothstep(0.0, 0.15, t)))
			if t < 0.55: c.draw_rect(Rect2(Vector2.ZERO, BASE), Color(1, 0.96, 0.86, 0.85 * smoothstep(0.55, 0.22, t) * smoothstep(0.1, 0.2, t)))
			soco(c, "MAKE MOVIES.", t - 1.5, Vector2(440, 700), 130)
			soco(c, "MAKE MISTAKES.", t - 2.5, Vector2(1130, 700), 130, AMARELO)
			soco(c, "SOON ON ANDROID  ·  FREE TO START", t - 3.1, Vector2(800, 832), 78)
			if t > 5.4: c.draw_rect(Rect2(Vector2.ZERO, BASE), Color(0, 0, 0, smoothstep(5.4, 5.9, t)))
			return
		if t >= 6.75 and t < 8.55:
			var tr := Vector2((hash(int(t * 24)) % 7) - 3, (hash(int(t * 24) + 9) % 7) - 3)
			var torto := 0.0 if t < 7.6 else 0.13 * (1.0 - exp(-(t - 7.6) * 9.0) * cos((t - 7.6) * 22.0))
			c.draw_set_transform(BASE * 0.5, torto, Vector2.ONE * (1.0 + absf(torto)))
			c.draw_set_transform_matrix(Transform2D(torto, Vector2.ONE * (1.0 + absf(torto) * 1.2), 0.0, BASE * 0.5) * Transform2D(0.0, -BASE * 0.5))
			_guia(c, "1", minf(t - 6.75, 0.98), tr)
			c.draw_set_transform(Vector2.ZERO)
			_flash(c, t - 6.75, 0.5)
			soco(c, "FIXED IT", t - 7.6, Vector2(800, 760), 220, AMARELO))
	await _espera()
	await _grava(func(_t): c.queue_redraw())
