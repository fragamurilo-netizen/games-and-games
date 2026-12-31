class_name Opcoes
extends RefCounted
## Preferências de quem joga. Valem para todas as partidas e ficam em user://preferencias.cfg. A tela é a Cabine.

## chave: valor de fábrica
const PADRAO := {"volume": 100, "musica": 45, "interface": 60, "cena": 100, "banda": "", "cheia": false, "escala": 100, "claro": false, "pausar": true, "quadros": 60, "calmo": false, "menu": "carretel", "epoca": true,
	"ritmo": 100, "pausa_fase": false, "viagem_fase": false, "pausa_vermelho": true, "pausa_foco": false, "seguir": false, "noites": "todas", "ate": 12,
	"confirmar": true, "limite": 10, "estilo_elenco": "equilibrio", "salvar": 2, "copias": true, "mudo_foco": false}
const ABAS := [["tela", "Tela", "tv", "Como o jogo aparece para você."], ["som", "Som", "nota", "Um tema só, tocado por dez bandas."], ["tempo", "Tempo", "relogio", "O ritmo da partida e o que faz o relógio parar."],
	["ajuda", "Ajuda", "aperto", "O quanto o jogo resolve por você."], ["salvar", "Salvamento", "salvar", "Suas partidas, as cópias e a volta no tempo."], ["teclas", "Teclas", "teclado", "Tudo o que dá para fazer sem o mouse."]]
const TECLAS := [["Espaço", "Pausar ou soltar o tempo"], ["1  2  3", "Velocidade do tempo"], ["4", "Avançar até algo importante"], ["5", "Agenda: ir até uma data ou voltar no tempo"], ["M", "Central: todos os lugares do estúdio"], ["L", "Abrir a Lia"], ["T", "Contratar todo mundo do filme em preparação"],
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
	m.salvar(m.lata_de("semana"))
	if m.semana % 13 == 0: m.salvar(m.lata_de("copia%d" % (m.semana / 13 % 4)))


## Só as cópias desta partida, e só as que ficaram para trás: outra carreira não aparece na lista.
static func copias(m: Mundo) -> Array:
	var v := ["semana", "copia0", "copia1", "copia2", "copia3"].map(func(x): return _lata(m.lata_de(x), m)).filter(func(x): return x and x.semana <= m.semana)
	v.sort_custom(func(a, b): return a.semana > b.semana)
	return v


## O presente que ficou guardado na última volta no tempo. Vazio se não há ou se a partida já passou dele.
static func adiante(m: Mundo) -> Dictionary:
	var x := _lata(m.lata_de("depois"), m)
	return x if x and x.semana > m.semana else {}


static func _lata(vaga: String, m: Mundo) -> Dictionary:
	var f := Mundo.ficha_vaga(vaga)
	if f.is_empty() or f.has("ruim") or f.semente != m.rng.seed or f.estudio != m.estudio.nome: return {}
	return {"vaga": vaga, "semana": int(f.semana), "nome": {"semana": "Semana anterior", "depois": "De onde você voltou"}.get(vaga.trim_prefix("c_"), "Começo do trimestre"),
		"txt": "%s, %s em caixa, %s" % [f.data, f.caixa, Pulso._n(int(f.filmes), "filme lançado", "filmes lançados")]}


static var _pousou := -1        ## semana em que a última volta deixou a partida


## Ao voltar, o presente vai para uma lata à parte, que a Agenda mostra em azul. Duas voltas seguidas guardam o presente da primeira.
static func voltar(j, vaga: String) -> void:
	var m := Mundo.abrir(vaga)
	if m == null:
		j.avisar("Essa cópia não abriu. A partida continua como estava.")
		return
	var de: Mundo = j.m
	var tras: bool = de != null and m.semana < de.semana
	if tras and de.fim == "" and not (de.semana == _pousou and adiante(de)): de.salvar(de.lata_de("depois"))
	j.iniciar(m)
	m.salvar()
	_pousou = m.semana
	j.avisar("De volta a %s.%s" % [m.data_txt(m.semana), " O presente ficou guardado na Agenda (5)." if tras and adiante(m) else ""])

