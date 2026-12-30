class_name Opcoes
extends RefCounted
## Preferências de quem joga. Valem para todas as partidas e ficam em user://preferencias.cfg. A tela é a Cabine.

## chave: valor de fábrica
const PADRAO := {"volume": 100, "musica": 45, "interface": 60, "cena": 100, "banda": "", "cheia": false, "escala": 100, "claro": false, "pausar": true, "quadros": 60, "calmo": false, "menu": "carretel", "epoca": true,
	"ritmo": 100, "pausa_fase": false, "pausa_vermelho": true, "pausa_foco": false, "seguir": false, "noites": "todas", "ate": 12,
	"confirmar": true, "limite": 10, "estilo_elenco": "equilibrio", "salvar": 2, "copias": true, "mudo_foco": false}
const ABAS := [["tela", "Tela", "tv", "Como o jogo aparece para você."], ["som", "Som", "nota", "Um tema só, tocado por dez bandas."], ["tempo", "Tempo", "relogio", "O ritmo da partida e o que faz o relógio parar."],
	["ajuda", "Ajuda", "aperto", "O quanto o jogo resolve por você."], ["salvar", "Salvamento", "salvar", "Suas partidas, as cópias e a volta no tempo."], ["teclas", "Teclas", "teclado", "Tudo o que dá para fazer sem o mouse."]]
const TECLAS := [["Espaço", "Pausar ou soltar o tempo"], ["1  2  3", "Velocidade do tempo"], ["4", "Avançar até algo importante"], ["M", "Central: todos os lugares do estúdio"], ["L", "Abrir a Lia"], ["T", "Contratar todo mundo do filme em preparação"],
	["Ctrl + K", "Procurar pessoa, filme, lugar ou comando"], ["Ctrl + S", "Salvar agora"], ["Ctrl + Z", "Voltar à cópia da semana anterior"], ["Esc", "Voltar, fechar ou abrir a pausa"],
	["F1", "Guia da semana"], ["F2", "Cinemateca"], ["F3", "Camarim"], ["F11", "Tela cheia"]]


static func ler(j, k: String) -> Variant:
	if k == "menu" and not j.prefs.has_section_key("geral", "menu") and j.prefs.get_value("geral", "menu_curto", false): return "icones"   # escolha de antes da 1.5
	return j.prefs.get_value("geral", k, PADRAO[k])


## A cabine de projeção, com todas as chaves.
static func abre(j, aba := "tela") -> void:
	Cabine.abrir(j, aba)


# ---------------------------------------------------------------- cópias no tempo

## Antes de cada semana guarda a anterior; no começo do trimestre, uma cópia que fica por um ano.
static func guarda(j) -> void:
	if not ler(j, "copias"): return
	var m: Mundo = j.m
	m.salvar("semana")
	if m.semana % 13 == 0: m.salvar("copia%d" % (m.semana / 13 % 4))


## Só as cópias desta partida: outra carreira não aparece na lista.
static func copias(m: Mundo) -> Array:
	var v := []
	for k in ["semana", "copia0", "copia1", "copia2", "copia3"]:
		if not Mundo.existe(k): continue
		var r := Mundo.resumo(k)
		if r.is_empty() or r.semente != m.rng.seed or r.estudio != m.estudio.nome: continue
		r.vaga = k
		r.nome = "Semana anterior" if k == "semana" else "Começo do trimestre"
		v.append(r)
	v.sort_custom(func(a, b): return a.semana > b.semana)
	return v


static func voltar(j, vaga: String) -> void:
	var m := Mundo.abrir(vaga)
	if m == null:
		j.avisar("Essa cópia não abriu. A partida continua como estava.")
		return
	j.iniciar(m)
	m.salvar()
	j.avisar("De volta a %s." % m.data_txt(m.semana))

