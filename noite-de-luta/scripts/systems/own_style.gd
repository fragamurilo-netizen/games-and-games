class_name OwnStyle
extends RefCounted
## Estilo próprio (4.33): o jeito de lutar que é só daquele atleta. A escola diz o que a turma aprende, o
## estilo de jogo diz onde ele quer a luta, e isto diz como ele faz: as armas que mais solta (golpe por
## golpe, não por grupo), as combinações dele, a queda e a finalização que procura e a guarda de cada um.
##
## Três camadas, da mais fraca para a mais forte:
## 1. Sorteio fixo do atleta, pesado pela escola, pelos atributos, pelo corpo e pelo estilo de jogo.
## 2. O que os números e o cartel mostram: repertório do UFC (`RealRep`), golpes marcantes e os
##    desfechos da carreira (`history`).
## 3. A ficha escrita à mão em data/world/estilos_proprios.json, para quem todo mundo reconhece.
##
## Nada é salvo: o cartão sai da ficha e acompanha a carreira. A chave é a do atleta de origem, então o
## personagem do mundo fictício e o da edição da loja lutam igual ao atleta em que se baseiam.
## O motor lê por `Archetype.profile` (combinações, quedas, finalizações, marcas) e por
## `Persona.strike_k` (peso de cada golpe). A luta 3D lê a guarda por `Rig2D.capture_style`.

const PATH := "res://data/world/estilos_proprios.json"
const CAPTURE := "res://scripts/ui/fight2d/capture_layer.gd"
## Peso mínimo da primeira à quarta arma e o lugar que cada uma passa a ocupar no repertório geral
## (o jab vale 4,4 de longe e o direto 2,0 na média distância). Golpe arriscado (giro, salto, chute na
## cabeça) fica com `RISKY` disso: aparece umas vezes por luta, não a cada troca.
const RANK_K := [2.0, 1.65, 1.4, 1.25]
const RANK_W := [6.0, 4.2, 3.0, 2.2]
const RISKY := 0.4
const K_MAX := 30.0
## Peso das duas combinações próprias (as da escola vão de 0,5 a 1,6).
const COMBO_W := [1.7, 1.25]
## Peso da primeira e da segunda arma como golpe que abre a troca.
const LEAD_W := [1.5, 1.0]
## Peso da emenda de queda de quem derruba.
const ENTRY_W := 2.4

## Jeitos em pé. arms: de onde saem as armas; combos: [golpes, depois]; less: o que ele quase não usa;
## guard: o que muda na guarda da escola (inclinação e perfil em graus, mãos em alturas de cabeça).
const STAND := {
	"jab_longo": {"name": "Jab e distância", "line": "Mede com o jab, anda de lado e só solta a mão de trás quando acerta a distância.",
		"arms": ["jab_passo", "jab_angulo", "direto_recuo", "direto_passo", "jab_encontro", "chute_frontal_passo", "jab_plexo"],
		"combos": [[["jab", "jab", "direto"], ""], [["jab@body", "direto"], ""], [["jab_passo", "direto_recuo"], ""]],
		"less": {"overhand": 0.7, "gancho_tras": 0.75}, "t": {"counter": 0.1},
		"guard": {"lean": -1.0, "blade": 6.0, "lead": Vector3(0.22, -0.06, 0.0), "rear": Vector3(0.0, 0.04, 0.0), "speed": 1.04, "idle": ["boxe_c", "solto_a"]}},
	"pressao_boxe": {"name": "Boxe de pressão", "line": "Entra de guarda fechada, trabalha o corpo e sobe o gancho quando a mão do outro desce.",
		"arms": ["gancho_figado", "gancho_interno", "uppercut_curto", "cruzado_corpo", "direto_corpo", "gancho_costela", "gancho_pivo"],
		"combos": [[["jab", "gancho@body", "gancho"], ""], [["direto_corpo", "gancho"], ""], [["gancho_figado", "gancho_tras"], ""]],
		"less": {"chute_alto": 0.7, "jab_recuo": 0.7}, "t": {"body": 0.3, "head_movement": 0.1},
		"guard": {"lean": 4.0, "blade": -2.0, "lead": Vector3(-0.06, 0.16, -0.04), "rear": Vector3(-0.04, 0.14, -0.04), "speed": 1.0, "idle": ["boxe_a", "boxe_c"]}},
	"contragolpe": {"name": "Contragolpe", "line": "Deixa o outro vir, tira a cabeça da linha e responde no mesmo tempo.",
		"arms": ["direto_esquiva", "gancho_retorno", "direto_recuo", "uppercut_intercepta", "jab_encontro", "gancho_pivo", "chute_baixo_resposta"],
		"combos": [[["direto_esquiva", "gancho"], ""], [["gancho_retorno", "direto"], ""], [["jab_recuo", "direto"], ""]],
		"less": {"overhand_passo": 0.7, "cruzado_salto": 0.6}, "t": {"counter": 0.3, "head_movement": 0.2},
		"guard": {"lean": -4.0, "blade": 9.0, "lead": Vector3(0.14, -0.38, 0.02), "rear": Vector3(0.02, -0.06, 0.0), "speed": 0.96, "idle": ["solto_a", "solto_b"]}},
	"mao_pesada": {"name": "Mão pesada", "line": "Poucos golpes e todos para acabar: carrega a mão de trás e procura o queixo.",
		"arms": ["overhand", "overhand_passo", "gancho_tras", "gancho_ombro", "direto_cruzado", "direto_alto", "cruzado_pivo"],
		"combos": [[["jab", "overhand"], ""], [["gancho", "gancho_tras"], ""], [["direto", "gancho_longo"], ""]],
		"less": {"jab_peito": 0.7, "jab_recuo": 0.7}, "t": {"power": 0.2},
		"guard": {"lean": 3.0, "blade": -4.0, "lead": Vector3(0.08, -0.08, 0.0), "rear": Vector3(0.02, -0.06, 0.02), "speed": 0.9, "idle": ["firme_a", "boxe_b"]}},
	"chute_baixo": {"name": "Castigo na perna", "line": "Chuta a panturrilha e a coxa até a base do outro ceder, e só então sobe.",
		"arms": ["chute_panturrilha", "chute_panturrilha_troca", "chute_baixo_externo", "chute_baixo_passo", "chute_baixo_dentro", "chute_panturrilha_interno", "chute_baixo_troca"],
		"combos": [[["jab", "direto", "chute_baixo"], ""], [["direto", "chute_panturrilha"], ""], [["gancho", "chute_baixo"], ""], [["chute_interno", "chute_baixo"], ""]],
		"less": {"chute_alto": 0.8}, "t": {"low_kicks": 0.35},
		"guard": {"lean": 0.0, "blade": -8.0, "lead": Vector3(0.06, 0.08, 0.0), "rear": Vector3(0.0, 0.08, 0.0), "speed": 0.98, "idle": ["firme_b", "boxe_c"]}},
	"chutador": {"name": "Chute de canela", "line": "Troca a base, chuta a costela e o braço e termina por cima quando a guarda desce.",
		"arms": ["chute_medio_troca", "chute_costela", "chute_alto_troca", "chute_frontal_tras", "chute_medio_pivo", "chute_alto_frente", "chute_troca"],
		"combos": [[["jab", "direto", "chute_corpo"], ""], [["chute_corpo", "chute_alto"], ""], [["chute_troca", "direto"], ""]],
		"less": {"uppercut": 0.75, "overhand": 0.75}, "t": {"teep": 0.2},
		"guard": {"lean": -4.0, "blade": -8.0, "lead": Vector3(0.14, 0.14, 0.02), "rear": Vector3(0.08, 0.12, 0.04), "speed": 0.95, "idle": ["firme_a", "solto_a"]}},
	"lateral": {"name": "Entra e sai de lado", "line": "De perfil e de mãos baixas, entra num pulo, toca e some antes da resposta.",
		"arms": ["chute_lateral", "chute_lateral_passo", "direto_passo", "chute_gancho", "chute_giratorio", "superman", "chute_lateral_perna"],
		"combos": [[["chute_lateral", "direto"], ""], [["direto_passo", "jab_recuo"], ""], [["chute_lateral_perna", "direto_corpo"], ""]],
		"less": {"gancho_interno": 0.6, "uppercut_curto": 0.6}, "t": {"blitz": 0.35},
		"guard": {"lean": -4.0, "blade": 15.0, "lead": Vector3(0.30, -0.46, 0.02), "rear": Vector3(0.10, -0.26, 0.0), "speed": 1.2, "idle": ["solto_a"]}},
	"giros": {"name": "Giros e surpresas", "line": "Gira, salta e muda de base: o golpe que acaba a luta é o que ninguém esperava.",
		"arms": ["backfist", "chute_giratorio", "chute_rodado", "cotovelada_giratoria", "chute_pergunta", "joelhada_voadora", "chute_gancho"],
		"combos": [[["jab", "backfist"], ""], [["chute_corpo", "chute_pergunta"], ""], [["jab", "chute_pergunta"], ""], [["chute_troca", "chute_rodado"], ""]],
		"less": {"jab_peito": 0.7}, "t": {"spin": 0.4},
		"guard": {"lean": -2.0, "blade": 8.0, "lead": Vector3(0.20, -0.34, 0.04), "rear": Vector3(0.08, -0.20, 0.02), "speed": 1.14, "idle": ["solto_a", "solto_b"]}},
	"clinch_thai": {"name": "Joelho e cotovelo", "line": "Fecha a distância, prende pela nuca e trabalha joelho e cotovelo de perto.",
		"arms": ["joelhada_puxada", "joelhada_curva", "cotovelada_corte", "cotovelada_horizontal", "cotovelada_ascendente", "joelhada_longa", "cotovelada_cruzada"],
		"combos": [[["joelhada", "cotovelada"], ""], [["joelhada_diagonal", "cotovelada_volta"], "clinch"], [["direto", "cotovelada"], ""]],
		"less": {"jab_recuo": 0.7}, "t": {"plum": 0.3, "elbows": 0.3},
		"guard": {"lean": -5.0, "blade": -12.0, "lead": Vector3(0.20, 0.24, 0.04), "rear": Vector3(0.14, 0.20, 0.06), "speed": 0.92, "idle": ["firme_a", "firme_b"]}},
	"dirty": {"name": "Briga de perto", "line": "Encosta, prende um braço e bate curto com a mão livre até o outro ceder.",
		"arms": ["uppercut_curto", "soco_curto", "cotovelada_curta", "gancho_interno", "joelhada_coxa", "uppercut_frente", "cruzado_corpo"],
		"combos": [[["uppercut_frente", "soco_curto"], "clinch"], [["overhand", "gancho"], "clinch"], [["soco_curto", "gancho"], "clinch"]],
		"less": {"chute_alto": 0.7, "chute_frontal": 0.8}, "t": {"dirty": 0.35, "cage": 0.15},
		"guard": {"lean": 5.0, "blade": -6.0, "lead": Vector3(0.10, 0.02, -0.02), "rear": Vector3(0.04, 0.04, -0.02), "speed": 0.98, "idle": ["boxe_b", "baixo_b"]}},
	"volume": {"name": "Volume", "line": "Não para: jab, direto, chute baixo e de novo, até o outro não aguentar o ritmo.",
		"arms": ["jab_vertical", "direto", "gancho_retorno", "chute_baixo_frente", "jab_peito", "direto_baixo", "jab_passo"],
		"combos": [[["jab", "direto", "gancho"], ""], [["jab", "jab", "direto"], ""], [["direto", "gancho", "direto"], ""], [["jab", "direto", "chute_baixo"], ""]],
		"less": {"overhand": 0.75}, "t": {"volume": 0.25},
		"guard": {"lean": 1.0, "blade": 2.0, "lead": Vector3(0.12, -0.14, 0.0), "rear": Vector3(0.02, -0.02, 0.0), "speed": 1.18, "idle": ["solto_b", "boxe_c"]}},
}

## Como leva para o chão. td: pesos somados às quedas da escola; combos com "shot" emendam a entrada.
const ENTRY := {
	"duplo": {"name": "Entrada nas duas pernas", "td": {"duas_pernas": 3.0, "baiana": 2.0},
		"combos": [[["jab"], "shot"], [["jab", "overhand"], "shot"]], "t": {}},
	"single": {"name": "Uma perna e corrente", "td": {"single": 3.0, "single_baixa": 1.5, "ankle_pick": 1.0},
		"combos": [[["jab_passo", "direto"], "shot"], [["jab"], "shot"]], "t": {"chain": 0.2}},
	"cintura": {"name": "Cintura na grade", "td": {"corpo": 3.0, "trip": 2.0, "levantamento": 1.5},
		"combos": [[["jab", "overhand"], "clinch"], [["direto", "gancho_longo"], "clinch"]], "t": {"cage": 0.25}},
	"arremesso": {"name": "Arremessos", "td": {"quadril": 2.5, "uchi_mata": 2.0, "harai": 1.5, "seoi": 1.0, "suplex": 1.0},
		"combos": [[["jab", "overhand"], "clinch"], [["direto", "gancho_longo"], "clinch"]], "t": {"throws": 0.3}},
}
const THROW_SCHOOLS := ["judo", "sambo", "combat_sambo", "greco", "kurash", "shuai_jiao", "bokh", "sumo", "laamb", "kushti"]

## O que procura no chão.
const MAT := {
	"costas": {"name": "Caça as costas", "subs": {"mata_leao": 3.0}, "t": {"back": 0.35}},
	"pescoco": {"name": "Ataca o pescoço", "subs": {"guilhotina": 2.5, "darce": 1.5, "anaconda": 1.0}, "t": {"guillotine": 0.3}},
	"guarda": {"name": "Guarda que finaliza", "subs": {"triangulo": 2.5, "chave_braco": 2.5, "omoplata": 0.8}, "t": {"guard": 0.3}},
	"cem_quilos": {"name": "Finaliza por cima", "subs": {"katagatame": 2.5, "kimura": 2.0, "americana": 1.5}, "t": {"ride": 0.15}},
	"pernas": {"name": "Chaves de perna", "subs": {"chave_calcanhar": 2.5, "chave_joelho": 1.5, "botinha": 1.2}, "t": {"legs": 0.4}},
	"castigo": {"name": "Castigo por cima", "subs": {}, "t": {"gnp": 0.35, "ride": 0.2}},
}
const LEG_SCHOOLS := ["bjj", "nogi", "sambo", "combat_sambo", "catch", "luta_livre", "shootfighting"]

## Peso de cada jeito em pé por escola. Quem não está aqui usa "mma".
const SCHOOL_STAND := {
	"mma": {"jab_longo": 1.5, "pressao_boxe": 1.5, "contragolpe": 1.5, "mao_pesada": 1.5, "chute_baixo": 1.5, "chutador": 1.2, "lateral": 0.4, "giros": 0.4, "clinch_thai": 0.8, "dirty": 1.2, "volume": 1.5},
	"boxe": {"jab_longo": 3.0, "pressao_boxe": 3.0, "contragolpe": 2.5, "mao_pesada": 2.0, "volume": 2.0, "dirty": 0.6},
	"muay_thai": {"chutador": 3.0, "clinch_thai": 3.0, "chute_baixo": 2.0, "mao_pesada": 1.0, "contragolpe": 0.8},
	"lethwei": {"clinch_thai": 3.0, "mao_pesada": 2.5, "dirty": 2.0, "chutador": 1.5},
	"kickboxing": {"chutador": 3.0, "chute_baixo": 2.0, "jab_longo": 1.5, "contragolpe": 1.2, "giros": 1.0, "volume": 1.2, "mao_pesada": 1.0},
	"dutch_kb": {"chute_baixo": 3.5, "pressao_boxe": 3.0, "volume": 1.5, "mao_pesada": 1.2},
	"sanda": {"lateral": 2.5, "chutador": 2.5, "contragolpe": 1.5, "jab_longo": 1.2, "giros": 1.0},
	"savate": {"lateral": 3.0, "chutador": 2.0, "jab_longo": 1.5, "contragolpe": 1.5},
	"karate": {"lateral": 3.5, "contragolpe": 2.5, "giros": 1.5, "chutador": 1.0},
	"kenpo": {"lateral": 2.5, "contragolpe": 2.0, "giros": 2.0, "volume": 1.0},
	"kyokushin": {"chute_baixo": 3.0, "pressao_boxe": 2.5, "chutador": 1.5, "giros": 1.0},
	"kudo": {"chute_baixo": 2.0, "pressao_boxe": 2.0, "clinch_thai": 1.5, "mao_pesada": 1.5, "chutador": 1.2},
	"taekwondo": {"lateral": 3.0, "giros": 3.0, "chutador": 1.5},
	"capoeira": {"giros": 4.0, "lateral": 1.5, "chutador": 1.0},
	"agarrada": {"mao_pesada": 2.5, "dirty": 2.0, "jab_longo": 1.5, "pressao_boxe": 1.5, "volume": 1.2, "chute_baixo": 0.8, "contragolpe": 0.6},
	"chao": {"jab_longo": 2.0, "chute_baixo": 2.0, "volume": 1.2, "mao_pesada": 1.2, "contragolpe": 1.0, "chutador": 1.0, "dirty": 0.8},
}
const FLOOR_SCHOOLS := ["bjj", "nogi", "luta_livre"]
const KICK_STANDS := ["chute_baixo", "chutador", "lateral", "giros"]

## Estilo de jogo que puxa um jeito em pé.
const ARCH_STAND := {
	"pressao": {"pressao_boxe": 1.8, "volume": 1.6, "dirty": 1.2},
	"contragolpe": {"contragolpe": 2.4, "jab_longo": 1.3},
	"nocauteador": {"mao_pesada": 2.4},
	"distancia": {"chutador": 1.6, "lateral": 1.5, "jab_longo": 1.4, "chute_baixo": 1.2},
	"sprawl": {"jab_longo": 1.3, "contragolpe": 1.2, "mao_pesada": 1.2},
	"wrestleboxe": {"mao_pesada": 1.4, "dirty": 1.4, "jab_longo": 1.2},
	"grade": {"clinch_thai": 2.0, "dirty": 2.0},
	"brigador": {"mao_pesada": 1.6, "pressao_boxe": 1.4, "volume": 1.2},
}
## Golpe marcante (chave de escola) que aponta um jeito.
const GOL_STAND := {
	"jab": {"jab_longo": 3.0, "volume": 1.5}, "direto": {"jab_longo": 1.6, "contragolpe": 1.6, "mao_pesada": 1.2},
	"gancho": {"pressao_boxe": 2.2, "mao_pesada": 1.8, "contragolpe": 1.2}, "uppercut": {"pressao_boxe": 2.0, "dirty": 1.8},
	"overhand": {"mao_pesada": 3.2}, "gancho_tras": {"mao_pesada": 3.0},
	"chute_baixo": {"chute_baixo": 3.2}, "chute_panturrilha": {"chute_baixo": 3.4}, "chute_interno": {"chute_baixo": 2.5},
	"chute_corpo": {"chutador": 3.0}, "chute_alto": {"chutador": 2.6, "giros": 1.2}, "chute_frontal": {"chutador": 2.0, "jab_longo": 1.6},
	"chute_troca": {"chutador": 2.8}, "chute_lateral": {"lateral": 3.2}, "superman": {"lateral": 2.0},
	"joelhada": {"clinch_thai": 2.6}, "cotovelada": {"clinch_thai": 2.4, "dirty": 1.6}, "cotovelada_ascendente": {"clinch_thai": 2.4},
	"chute_giratorio": {"giros": 3.0, "lateral": 1.5}, "chute_rodado": {"giros": 3.2}, "backfist": {"giros": 3.0},
	"cotovelada_giratoria": {"giros": 2.6}, "chute_pergunta": {"giros": 2.6}, "joelhada_voadora": {"giros": 2.4}, "chute_gancho": {"giros": 2.4, "lateral": 1.6},
}
## Trecho do desfecho no cartel e a arma que ele mostra. Os raros valem com uma vez só.
const FINISH := [["joelhada voadora", "joelhada_voadora", 1], ["backfist", "backfist", 1], ["cotovelada giratória", "cotovelada_giratoria", 1],
	["chute giratório", "chute_giratorio", 1], ["chute rodado", "chute_rodado", 1], ["chute alto", "chute_alto", 1],
	["chute brasileiro", "chute_pergunta", 1], ["chute frontal no rosto", "chute_frontal_rosto", 1],
	["socos no corpo", "gancho_figado", 1], ["chute no corpo", "chute_costela", 1], ["chutes nas pernas", "chute_panturrilha", 1],
	["chute na panturrilha", "chute_panturrilha", 2], ["chute baixo", "chute_baixo_externo", 2],
	["cotoveladas no chão", "", 9], ["socos no chão", "", 9], ["joelhada no chão", "", 9],
	["cotovelada", "cotovelada_corte", 2], ["joelhada", "joelhada_longa", 2], ["overhand", "overhand", 2], ["uppercut", "uppercut", 2],
	["cruzado de direita", "gancho_tras", 2], ["gancho", "gancho", 2], ["direto", "direto_cruzado", 2]]
const SUB_MAT := {"mata_leao": "costas", "guilhotina": "pescoco", "darce": "pescoco", "anaconda": "pescoco", "norte_sul": "pescoco", "ezekiel": "pescoco",
	"triangulo": "guarda", "chave_braco": "guarda", "omoplata": "guarda", "katagatame": "cem_quilos", "kimura": "cem_quilos", "americana": "cem_quilos",
	"neck_crank": "costas", "twister": "costas", "chave_calcanhar": "pernas", "chave_joelho": "pernas", "botinha": "pernas"}

## Desliga o estilo próprio para comparar o antes e o depois nas sondas e nos filmes (NDL_SEM_ESTILO_PROPRIO=1).
static var off := OS.get_environment("NDL_SEM_ESTILO_PROPRIO") == "1"
## Só para sondas: mantém as armas e desliga a guarda própria (`NDL_SEM_GUARDA_PROPRIA=1`), para separar o que é da pose.
static var no_guard := OS.get_environment("NDL_SEM_GUARDA_PROPRIA") == "1"
static var _doc := {}
static var _cards := {}
static var _lock := Mutex.new()
static var _pool_w := {}
## Tabelas de guarda da luta 3D, lidas só quando um boneco é montado (a simulação não carrega o palco).
static var _capture: GDScript


static func _rows() -> Dictionary:
	if _doc.is_empty():
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		_doc = (raw as Dictionary).get("atletas", {}) if raw is Dictionary else {}
		if _doc.is_empty():
			_doc = {"": {}}
	return _doc


## Chave do atleta de origem ("" para o gerado). No mundo fictício do app pessoal o nome volta ao de
## origem; na edição da loja o arquivo já sai com a chave do personagem.
static func key(f: Fighter) -> String:
	if f == null or not f.vida.has("real"):
		return ""
	var full := (f.first + " " + f.last).strip_edges()
	if f.vida.has("espelho") and not Edition.store:
		full = MirrorWorld.original(full)
	return RealPhotos.slug(full, "")


## O cartão do atleta. Chaves: pe, entrada, chao (jeitos), armas (golpes em ordem), k (peso por golpe),
## combos (formato de styles.json), td, subs, t (marcas), guarda (mudanças na guarda), mao (escrito à mão).
static func card(f: Fighter) -> Dictionary:
	if f == null:
		return {}
	var id := f.face_seed ^ (f.id * 7919) ^ (f.history.size() * 104729) ^ f.base.hash() ^ (f.base2.hash() << 1) ^ f.last.hash()
	if f.vida.has(StrikesDesign.KEY):
		id ^= hash(f.vida[StrikesDesign.KEY])
	_lock.lock()
	var c: Variant = _cards.get(id)
	if c == null:
		if _cards.size() > 6000:
			_cards.clear()
		c = _build(f)
		_cards[id] = c
	_lock.unlock()
	return c


static func reset() -> void:
	_lock.lock()
	_cards.clear()
	_lock.unlock()


## Peso do golpe `kind` na escolha dele (1.0 quando não é arma nem ponto fraco).
static func strike_k(f: Fighter, kind: String) -> float:
	if off:
		return 1.0
	return float((card(f)["k"] as Dictionary).get(kind, 1.0))


## Soma o cartão ao perfil que o motor lê (cópia feita em `Archetype.profile`).
static func blend(f: Fighter, p: Dictionary) -> void:
	if off:
		return
	var c := card(f)
	var tr: Dictionary = p["traits"]
	for t: String in (c["t"] as Dictionary):
		tr[t] = clampf(float(tr.get(t, 0.0)) + float(c["t"][t]), 0.0, 1.0)
	var td: Dictionary = p["td"]
	for t: String in (c["td"] as Dictionary):
		td[t] = float(td.get(t, 0.0)) + float(c["td"][t])
	var subs: Dictionary = p["subs"]
	for t: String in (c["subs"] as Dictionary):
		subs[t] = float(subs.get(t, 0.0)) + float(c["subs"][t])
	var list: Array = p["combos"]
	for combo: Dictionary in (c["combos"] as Array):
		# A mesma sequência da escola fica uma vez só, com o peso maior.
		var same := false
		for other: Dictionary in list:
			if other["s"] == combo["s"] and String(other.get("after", "")) == String(combo.get("after", "")):
				other["w"] = maxf(float(other["w"]), float(combo["w"]))
				same = true
				break
		if not same:
			list.append(combo.duplicate())


## Guarda da luta 3D para `Rig2D.capture_style`. Vazio: vale a da escola.
static func guard(f: Fighter, family: String) -> Dictionary:
	var g := _guard(f, family)
	var mine := MovesDesign.of(f)
	if g.is_empty() and mine.is_empty():
		return g
	g = g.duplicate()
	g["speed"] = pace(float(g.get("speed", 1.0)))
	if not mine.is_empty() and not no_guard:
		if _capture == null:
			_capture = load(CAPTURE)
		var styles: Dictionary = _capture.get_script_constant_map()["STYLES"]
		if not g.has("idle"):
			g = (styles.get(family, styles["mma"]) as Dictionary).duplicate()
		g = MovesDesign.guard(g, mine, styles)
	return g


## Quanto do ritmo próprio vale e entre que limites: acima de 1,15 a passada gravada vira tremedeira nas pernas.
const PACE_K := 0.5
const PACE_MIN := 0.86
const PACE_MAX := 1.14


## Ritmo da guarda. Ele toca a passada gravada (gente de verdade andando na guarda) mais depressa ou mais devagar.
## Só para sondas: `NDL_RITMO_GUARDA=x` força o ritmo de todo mundo.
static func pace(speed: float) -> float:
	var forced := OS.get_environment("NDL_RITMO_GUARDA")
	if forced != "":
		return float(forced)
	return clampf(1.0 + (speed - 1.0) * PACE_K, PACE_MIN, PACE_MAX)


## A guarda do atleta: a da escola e do jeito em pé dele, acertada pelo perfil de movimento (`Movimento`, 4.63).
static func _guard(f: Fighter, family: String) -> Dictionary:
	if off or no_guard:
		return {}
	if _capture == null:
		_capture = load(CAPTURE)
	var tables := _capture.get_script_constant_map()
	var school := _school_guard(f, family, tables)
	if school.is_empty():
		school = ((tables["STYLES"] as Dictionary).get(family, (tables["STYLES"] as Dictionary)["mma"]) as Dictionary).duplicate()
	return Movimento.guarda(f, family, school, {"BASES": tables["BASES"], "TASTE": (tables["GuardPlay"] as GDScript).get_script_constant_map()["TASTE"]})


static func _school_guard(f: Fighter, family: String, tables: Dictionary) -> Dictionary:
	var c := card(f)
	var change: Dictionary = c["guarda"]
	# Guarda inteira escrita na ficha: vale como está, também no mundo fictício e na edição da loja.
	if change.has("whole"):
		return change
	var own: Dictionary = (tables["OWN"] as Dictionary).get(key(f), {})
	if not own.is_empty():
		own = own.duplicate()
		own["whole"] = true
		return own
	if change.is_empty():
		return {}
	var styles: Dictionary = tables["STYLES"]
	var base: Dictionary = styles.get(family, styles["mma"])
	# Escola de postura muito própria (caratê, taekwondo, capoeira, sumô) guarda o desenho dela: o jeito só ajusta.
	var keep := family in ["karate", "tkd", "capoeira", "sumo", "greco", "kyokushin"]
	var k := 0.35 if keep else 1.0
	var out := base.duplicate()
	out["lean"] = float(base.lean) + k * float(change.lean)
	out["blade"] = float(base.blade) + k * float(change.blade)
	out["lead"] = (base.lead as Vector3) + k * (change.lead as Vector3)
	out["rear"] = (base.rear as Vector3) + k * (change.rear as Vector3)
	out["speed"] = float(base.speed) * lerpf(1.0, float(change.speed), k)
	if not keep and change.has("idle"):
		out["idle"] = change.idle
	return out


## Golpes que são a cara dele, por extenso, do mais usado para o menos.
static func weapon_names(f: Fighter, n: int = 4) -> Array:
	var out: Array = []
	for k: String in (card(f)["armas"] as Array).slice(0, n):
		var label := strike_label(k)
		if not out.has(label):
			out.append(label)
	return out


static func strike_label(k: String) -> String:
	if Signature.NAMES.has(k):
		return String(Signature.NAMES[k])
	var s := String(FightEngine.STRIKE_NAMES.get(k, k)).trim_prefix("uma ").trim_prefix("um ").trim_prefix("o ").replace("_", " ")
	return s.substr(0, 1).to_upper() + s.substr(1)


static func stand_name(f: Fighter) -> String:
	return String((STAND.get(String(card(f)["pe"]), {}) as Dictionary).get("name", ""))


## `general` pula a frase escrita à mão e devolve a do jeito de lutar, que tem tradução.
static func stand_line(f: Fighter, general: bool = false) -> String:
	var c := card(f)
	if not general and String(c.get("linha", "")) != "":
		return String(c["linha"])
	return String((STAND.get(String(c["pe"]), {}) as Dictionary).get("line", ""))


## "Entrada nas duas pernas · Caça as costas" ("" para quem não leva a luta para o chão).
static func mat_name(f: Fighter) -> String:
	var c := card(f)
	var parts: Array = []
	if ENTRY.has(String(c["entrada"])):
		parts.append(String(ENTRY[c["entrada"]].name))
	if MAT.has(String(c["chao"])):
		parts.append(String(MAT[c["chao"]].name))
	return " · ".join(PackedStringArray(parts))


# --- Montagem ------------------------------------------------------------------------------------

static func _build(f: Fighter) -> Dictionary:
	var slug := key(f)
	var row: Dictionary = _rows().get(slug, {}) if slug != "" else {}
	# O que o jogador escreveu na Oficina vale por cima de tudo.
	var mine := StrikesDesign.of(f)
	if not mine.is_empty():
		row = StrikesDesign.over(row, mine)
	# O sorteio do atleta real sai do nome do personagem fictício dele, que é o mesmo no Mundo real, no mundo
	# fictício e na edição da loja: os três caem no mesmo jeito. O gerado usa o rosto e o nascimento.
	var seed_v := hash([f.face_seed, f.birth_year, f.birth_month, "estilo proprio"])
	if slug != "":
		var full := (f.first + " " + f.last).strip_edges()
		seed_v = hash([full if f.vida.has("espelho") else MirrorWorld.athlete(full), "estilo proprio"])
	var rep := RealRep.of(f)
	var mean := 0.0
	for a: String in Fighter.ATTRS:
		mean += f.a(a)
	mean /= float(Fighter.ATTRS.size())
	var arch := Archetype.of(f)
	var seen := _finishes(f)
	var pe := String(row.get("pe", ""))
	if not STAND.has(pe):
		pe = _pick(_stand_weights(f, rep, mean, arch, seen), seed_v, "pe")
	var grappler := _grapples(f, rep, mean)
	var entrada := String(row.get("queda", ""))
	if not ENTRY.has(entrada) and not row.has("queda") and grappler:
		entrada = _pick(_entry_weights(f, mean), seed_v, "queda")
	var chao := String(row.get("chao", ""))
	if not MAT.has(chao) and not row.has("chao") and (grappler or not (seen["subs"] as Dictionary).is_empty()):
		chao = _pick(_mat_weights(f, rep, mean, seen), seed_v, "chao")
	var stand: Dictionary = STAND[pe]
	# Armas: as escritas à mão, depois as que o cartel mostra, depois as do jeito.
	var armas: Array = []
	for k: Variant in row.get("armas", []):
		if FightEngine.STRIKES.has(String(k)) and not armas.has(String(k)):
			armas.append(String(k))
	var gol: Array = rep.get("gol", [])
	if armas.is_empty():
		for k: Variant in gol:
			if FightEngine.STRIKES.has(String(k)) and not armas.has(String(k)) and armas.size() < 2:
				armas.append(String(k))
		for k: String in (seen["arms"] as Array):
			if not armas.has(k) and armas.size() < 2:
				armas.append(k)
	var pool: Array = (stand.arms as Array).duplicate()
	pool.sort_custom(func(x: String, y: String) -> bool: return _noise(seed_v, "arma " + x) > _noise(seed_v, "arma " + y))
	for k: String in pool:
		if armas.size() >= 4:
			break
		if not armas.has(k) and not _same_move(k, armas):
			armas.append(k)
	var k_of := {}
	for i in armas.size():
		var k: String = armas[i]
		var rank := mini(i, RANK_K.size() - 1)
		var spec: Dictionary = FightEngine.STRIKES[k]
		var want: float = RANK_W[rank] * (RISKY if float(spec.pow) >= 1.2 or float(spec.acc) <= 0.3 else 1.0)
		var m := clampf(want / maxf(0.02, _pool_weight(k)), RANK_K[rank], K_MAX)
		# O golpe marcante do repertório real já pesa em `RealRep.blend`.
		if gol.has(k) or String(rep.get("sig", "")) == k:
			m = 1.0 + (m - 1.0) * 0.25
		k_of[k] = m
	for k: String in (stand.less as Dictionary):
		if not k_of.has(k):
			k_of[k] = float(stand.less[k])
	# Combinações: as escritas à mão, depois as do jeito e a da entrada de queda.
	var combos: Array = []
	for steps: Variant in row.get("combos", []):
		var made := {}
		if steps is Array and combos.size() < 2:
			made = _combo(steps, "", COMBO_W[combos.size()])
		elif steps is Dictionary:
			made = _combo(steps.s, steps.after, steps.w)
		if not made.is_empty():
			combos.append(made)
	var options: Array = (stand.combos as Array).duplicate()
	options.sort_custom(func(x: Array, y: Array) -> bool: return _noise(seed_v, "serie " + str(x[0])) > _noise(seed_v, "serie " + str(y[0])))
	for option: Array in options:
		if combos.size() >= 2:
			break
		var made := _combo(option[0], String(option[1]), COMBO_W[combos.size()])
		if not made.is_empty() and not combos.any(func(other: Dictionary) -> bool: return other["s"] == made["s"]):
			combos.append(made)
	# As duas primeiras armas também abrem a troca: sozinhas e depois do jab. É o que faz a arma aparecer
	# na luta, porque quase metade dos golpes sai de sequência treinada.
	for i in mini(2, armas.size()):
		var arm: String = armas[i]
		var spec: Dictionary = FightEngine.STRIKES[arm]
		var care := RISKY if float(spec.pow) >= 1.2 or float(spec.acc) <= 0.3 else 1.0
		var leads: Array = [[arm]]
		if i == 0:
			leads.append([arm, "direto"] if arm.begins_with("jab") else ["jab", arm])
		for n in leads.size():
			var made := _combo(leads[n], "", LEAD_W[i] * care * (1.0 if n == 0 else 0.8))
			if not made.is_empty() and not combos.any(func(other: Dictionary) -> bool: return other["s"] == made["s"]):
				combos.append(made)
	var marks: Dictionary = (stand.t as Dictionary).duplicate()
	var td := {}
	var subs := {}
	if ENTRY.has(entrada):
		var entry: Dictionary = ENTRY[entrada]
		var known: Dictionary = Styles.profile(f)["td"]
		for t: String in (entry.td as Dictionary):
			# Arremesso que a escola não ensina entra pela metade.
			td[t] = float(entry.td[t]) * (1.0 if known.has(t) or entrada != "arremesso" else 0.5)
		var links: Array = entry.combos
		var link: Array = links[int(_noise(seed_v, "emenda") * 97.0) % links.size()]
		# Pesa mais que as outras: sem isso as combinações próprias tiravam a vez das emendas de queda da escola,
		# e o wrestler passava menos tempo no chão.
		var made := _combo(link[0], String(link[1]), ENTRY_W)
		if not made.is_empty() and not combos.any(func(other: Dictionary) -> bool: return other["s"] == made["s"]):
			combos.append(made)
		_add(marks, entry.t)
	if MAT.has(chao):
		var mat: Dictionary = MAT[chao]
		for t: String in (mat.subs as Dictionary):
			subs[t] = float(mat.subs[t])
		_add(marks, mat.t)
	# A finalização que mais deu certo no cartel pesa por cima do jeito.
	var got: Dictionary = seen["subs"]
	for t: String in got:
		if int(got[t]) >= 2 and not rep.has("s"):
			subs[t] = float(subs.get(t, 0.0)) + minf(3.0, 0.8 * float(got[t]))
	var change: Dictionary = (stand.guard as Dictionary).duplicate()
	if row.get("guarda") is Dictionary:
		var hand: Dictionary = row["guarda"]
		if hand.has_all(["idle", "lean", "blade", "lead", "rear", "speed"]):
			change = {"whole": true}
		for field: String in ["lean", "blade", "speed"]:
			change[field] = float(hand.get(field, change.get(field, 0.0)))
		for side: String in ["lead", "rear"]:
			if hand.get(side) is Array and (hand[side] as Array).size() == 3:
				change[side] = Vector3(float(hand[side][0]), float(hand[side][1]), float(hand[side][2]))
		if hand.get("idle") is Array:
			change["idle"] = hand["idle"]
	else:
		# Ninguém repete a guarda do colega de escola: uns graus e uns centímetros que são só dele.
		change["lean"] = float(change.lean) + lerpf(-2.5, 2.5, _noise(seed_v, "tronco"))
		change["blade"] = float(change.blade) + lerpf(-5.0, 5.0, _noise(seed_v, "perfil"))
		change["lead"] = (change.lead as Vector3) + Vector3(lerpf(-0.06, 0.06, _noise(seed_v, "frente x")), lerpf(-0.09, 0.09, _noise(seed_v, "frente y")), 0.0)
		change["rear"] = (change.rear as Vector3) + Vector3(0.0, lerpf(-0.06, 0.06, _noise(seed_v, "tras y")), 0.0)
		change["speed"] = float(change.speed) * lerpf(0.94, 1.07, _noise(seed_v, "ritmo"))
	var out := {"pe": pe, "entrada": entrada, "chao": chao, "armas": armas, "k": k_of, "combos": combos, "td": td, "subs": subs, "t": marks,
		"guarda": change, "linha": String(row.get("linha", "")), "mao": not row.is_empty()}
	if not mine.is_empty():
		StrikesDesign.finish(out, mine)
	return out


static func _add(into: Dictionary, more: Dictionary) -> void:
	for t: String in more:
		into[t] = minf(1.0, float(into.get(t, 0.0)) + float(more[t]))


## Sorteio fixo por opção (truque de Gumbel): o peso muda com a carreira, o acaso de cada opção não,
## então o jeito só troca quando a ficha muda de verdade.
static func _pick(weights: Dictionary, seed_v: int, salt: String) -> String:
	var best := ""
	var top := -INF
	for id: String in weights:
		var w := float(weights[id])
		if w <= 0.0:
			continue
		var v := log(w) - log(-log(_noise(seed_v, salt + id)))
		if v > top:
			top = v
			best = id
	return best


static func _noise(seed_v: int, salt: String) -> float:
	return (float(hash([seed_v, salt]) & 0xFFFFFF) + 1.0) / 16777218.0


static func _stand_weights(f: Fighter, rep: Dictionary, mean: float, arch: String, seen: Dictionary) -> Dictionary:
	var w := _school_stand(f.base).duplicate()
	if f.base2 != "" and f.base2 != f.base:
		var second := _school_stand(f.base2)
		for id: String in second:
			w[id] = float(w.get(id, 0.0)) + 0.5 * float(second[id])
	var r := func(a: String) -> float: return f.a(a) - mean
	var span := clampf((float(f.reach_cm) - float(f.height_cm) - 4.0) / 8.0, -1.5, 1.5)
	var fit := {
		"jab_longo": 0.5 * r.call("movimentacao") + 0.4 * r.call("defesa") + 0.3 * r.call("maos") + 4.0 * span,
		"pressao_boxe": 0.5 * r.call("cardio") + 0.5 * r.call("maos") + 0.3 * r.call("coracao") - 2.5 * span,
		"contragolpe": 0.6 * r.call("defesa") + 0.5 * r.call("qi") + 0.4 * r.call("velocidade"),
		"mao_pesada": 0.9 * r.call("potencia") + 0.2 * r.call("maos") - 0.2 * r.call("cardio"),
		"chute_baixo": 0.6 * r.call("chutes") + 0.2 * r.call("qi"),
		"chutador": 0.8 * r.call("chutes") + 0.2 * r.call("movimentacao"),
		"lateral": 0.5 * r.call("movimentacao") + 0.5 * r.call("velocidade") + 0.3 * r.call("chutes"),
		"giros": 0.5 * r.call("chutes") + 0.4 * r.call("velocidade") - 0.3 * r.call("qi"),
		"clinch_thai": 0.9 * r.call("clinch") + 0.2 * r.call("forca"),
		"dirty": 0.6 * r.call("clinch") + 0.5 * r.call("forca") - 0.3 * r.call("movimentacao"),
		"volume": 0.7 * r.call("cardio") + 0.3 * r.call("velocidade") - 0.3 * r.call("potencia"),
	}
	var pull: Dictionary = ARCH_STAND.get(arch, {})
	var marks: Dictionary = rep.get("t", {})
	var m := func(t: String) -> float: return float(marks.get(t, 0.0))
	var by_mark := {"contragolpe": 1.5 * m.call("counter") + 0.6 * m.call("head_movement"), "lateral": 1.5 * m.call("blitz"),
		"giros": 2.0 * m.call("spin"), "mao_pesada": 1.2 * m.call("power"), "volume": 1.0 * m.call("volume"),
		"pressao_boxe": 0.5 * m.call("volume") + 0.8 * m.call("body") + 0.5 * m.call("head_movement"),
		"chute_baixo": 1.6 * m.call("low_kicks"), "clinch_thai": 1.2 * m.call("plum") + 1.0 * m.call("elbows"), "dirty": 1.5 * m.call("dirty") + 0.5 * m.call("cage")}
	var z: Array = rep.get("z", [])
	var p: Array = rep.get("p", [])
	var g: Dictionary = rep.get("g", {})
	var kick_ratio := float(g.get("chute_corpo", 1.0)) / maxf(0.2, float(g.get("direto", 1.0)))
	for id: String in w:
		var v := float(w[id]) * exp(clampf(float(fit.get(id, 0.0)), -14.0, 14.0) / 7.0) * float(pull.get(id, 1.0)) * (1.0 + float(by_mark.get(id, 0.0)))
		if id in KICK_STANDS and not g.is_empty():
			v *= clampf(pow(kick_ratio, 1.6), 0.3, 2.4)
		w[id] = v
	if z.size() == 3:
		w["chute_baixo"] = float(w.get("chute_baixo", 0.0)) * clampf(1.0 + (float(z[2]) - 0.10) * 12.0, 0.4, 3.2)
		w["pressao_boxe"] = float(w.get("pressao_boxe", 0.0)) * clampf(1.0 + (float(z[1]) - 0.14) * 7.0, 0.6, 2.2)
	if p.size() == 3:
		var close := clampf(1.0 + (float(p[1]) - 0.10) * 9.0, 0.5, 3.0)
		w["clinch_thai"] = float(w.get("clinch_thai", 0.0)) * close
		w["dirty"] = float(w.get("dirty", 0.0)) * close
	var gol: Array = rep.get("gol", [])
	for i in mini(2, gol.size()):
		var push: Dictionary = GOL_STAND.get(String(gol[i]), {})
		for id: String in push:
			w[id] = maxf(float(w.get(id, 0.0)), 0.6) * lerpf(1.0, float(push[id]), 1.0 if i == 0 else 0.5)
	# A arma que encerrou lutas dele puxa o jeito de quem a usa.
	for k: String in (seen["arms"] as Array):
		var push: Dictionary = GOL_STAND.get(FightEngine.SCHOOL_MOVE.get(k, k), {})
		for id: String in push:
			w[id] = maxf(float(w.get(id, 0.0)), 0.4) * lerpf(1.0, float(push[id]), 0.6)
	if Persona.has(f, "showman"):
		w["giros"] = float(w.get("giros", 0.0)) * 1.8
	if Persona.has(f, "cauteloso"):
		w["jab_longo"] = float(w.get("jab_longo", 0.0)) * 1.4
		w["contragolpe"] = float(w.get("contragolpe", 0.0)) * 1.3
	return w


static func _school_stand(base: String) -> Dictionary:
	if SCHOOL_STAND.has(base):
		return SCHOOL_STAND[base]
	if base in FLOOR_SCHOOLS:
		return SCHOOL_STAND.chao
	return SCHOOL_STAND.agarrada if Styles.family(base) == "agarrada" else SCHOOL_STAND.mma


## Leva a luta para o chão com frequência: escola de agarrada, números de queda ou atributos de chão.
static func _grapples(f: Fighter, rep: Dictionary, mean: float) -> bool:
	if Styles.family(f.base) == "agarrada" or (f.base2 != "" and Styles.family(f.base2) == "agarrada" and f.a("queda") >= mean - 4.0):
		return true
	if not (rep.get("s", {}) as Dictionary).is_empty():
		return true
	return maxf(f.a("queda"), f.a("finalizacao")) >= mean + 4.0


static func _entry_weights(f: Fighter, mean: float) -> Dictionary:
	var throws := f.base in THROW_SCHOOLS or f.base2 in THROW_SCHOOLS
	var legs := f.base in ["wrestling", "folkstyle", "sambo", "luta_livre", "nogi", "catch", "kushti"]
	return {
		"duplo": (3.0 if legs else 1.5) * exp(clampf(f.a("velocidade") - mean, -10.0, 10.0) / 9.0),
		"single": (2.5 if legs else 1.2) * exp(clampf(f.a("movimentacao") - mean, -10.0, 10.0) / 9.0),
		"cintura": (2.5 if f.base in ["greco", "combat_sambo", "sambo", "bjj", "muay_thai"] else 1.2) * exp(clampf(0.5 * (f.a("clinch") + f.a("forca")) - mean, -10.0, 10.0) / 7.0),
		"arremesso": 3.0 * exp(clampf(f.a("clinch") - mean, -10.0, 10.0) / 9.0) if throws else 0.0,
	}


static func _mat_weights(f: Fighter, rep: Dictionary, mean: float, seen: Dictionary) -> Dictionary:
	var top := f.a("por_cima") - mean
	var bottom := f.a("por_baixo") - mean
	var fin := f.a("finalizacao") - mean
	var w := {
		"costas": 2.0 * exp(clampf(fin + 0.3 * top, -10.0, 10.0) / 9.0),
		"pescoco": 1.3 * exp(clampf(fin, -10.0, 10.0) / 9.0),
		# Quem é melhor por cima não escolhe lutar de costas.
		"guarda": (1.3 if bottom >= top - 3.0 else 0.3) * exp(clampf(0.6 * bottom + 0.6 * fin - 0.4 * top, -12.0, 12.0) / 7.0),
		"cem_quilos": 1.2 * exp(clampf(0.7 * top + 0.4 * fin, -12.0, 12.0) / 8.0),
		"pernas": (1.2 if f.base in LEG_SCHOOLS or f.base2 in LEG_SCHOOLS else 0.0) * exp(clampf(fin, -10.0, 10.0) / 9.0),
		"castigo": 1.8 * exp(clampf(top + 0.5 * (f.a("potencia") - mean) - 0.8 * fin, -14.0, 14.0) / 7.0),
	}
	var subs: Dictionary = rep.get("s", {})
	for t: String in subs:
		var id := String(SUB_MAT.get(t, ""))
		if id != "":
			w[id] = float(w[id]) * (1.0 + 1.2 * float(subs[t]))
	var got: Dictionary = seen["subs"]
	for t: String in got:
		var id := String(SUB_MAT.get(t, ""))
		if id != "":
			w[id] = float(w[id]) * (1.0 + 1.0 * float(got[t]))
	w["castigo"] = float(w["castigo"]) * (1.0 + 0.8 * float(seen["gnp"]))
	return w


## O que o cartel mostra: armas que encerraram lutas dele, finalizações e vitórias batendo por cima.
static func _finishes(f: Fighter) -> Dictionary:
	var count := {}
	var subs := {}
	var gnp := 0
	var names: Dictionary = Styles.doc().get("subs", {})
	for h: Variant in f.history:
		if not h is Dictionary or String(h.get("res", "")) != "V":
			continue
		var method := String(h.get("method", ""))
		var detail := String(h.get("detail", "")).to_lower()
		if detail == "":
			continue
		if method == "FIN":
			for t: String in names:
				if detail.contains(String(names[t].get("name", "")).to_lower()):
					subs[t] = int(subs.get(t, 0)) + 1
					break
		elif method in ["KO", "TKO"]:
			for rule: Array in FINISH:
				if detail.contains(String(rule[0])):
					if String(rule[1]) == "":
						gnp += 1
					else:
						count[rule[1]] = int(count.get(rule[1], 0)) + 1
					break
	var arms: Array = []
	for rule: Array in FINISH:
		var k := String(rule[1])
		if k != "" and int(count.get(k, 0)) >= int(rule[2]) and not arms.has(k):
			arms.append(k)
	arms.sort_custom(func(x: String, y: String) -> bool: return int(count[x]) > int(count[y]))
	return {"arms": arms, "subs": subs, "gnp": gnp}


## Duas variações do mesmo golpe não ocupam duas vagas ("chute_baixo_passo" e "chute_baixo_externo").
static func _same_move(k: String, armas: Array) -> bool:
	var root := String(FightEngine.SCHOOL_MOVE.get(k, k))
	var n := 0
	for other: String in armas:
		if String(FightEngine.SCHOOL_MOVE.get(other, other)) == root:
			n += 1
	return n >= 2


## Maior peso do golpe no repertório geral (as três distâncias).
static func _pool_weight(k: String) -> float:
	if _pool_w.is_empty():
		for pool: Dictionary in FightEngine.POOL:
			for name: String in pool:
				_pool_w[name] = maxf(float(_pool_w.get(name, 0.0)), float(pool[name]))
	return float(_pool_w.get(k, 0.0))


## Combinação no formato que o motor lê, com as distâncias em que todos os golpes existem.
static func _combo(steps: Array, after: String, weight: float) -> Dictionary:
	var parts: Array = []
	var words: Array = []
	var s: Array = []
	var elbows := false
	var kicks := 0
	var mask := 7
	for step: Variant in steps:
		var pair := String(step).split("@")
		var k := pair[0]
		if not FightEngine.STRIKES.has(k):
			return {}
		var zone := pair[1] if pair.size() > 1 else ""
		parts.append([k, zone])
		s.append(String(step))
		elbows = elbows or k in FightEngine.ELBOWS
		kicks += int(k.begins_with("chute"))
		var here := 0
		for d in 3:
			if (FightEngine.POOL[d] as Dictionary).has(k):
				here |= 1 << d
		mask &= here
		var word := String(FightEngine.STRIKE_NAMES.get(k, "um " + k.replace("_", " ")))
		var fem := word.begins_with("uma ") or word.begins_with("a ")
		word = ("a " if fem else "o ") + word.trim_prefix("uma ").trim_prefix("um ").trim_prefix("o ").trim_prefix("a ")
		words.append(word + (" no corpo" if zone == "body" else ""))
	if parts.is_empty():
		return {}
	if mask == 0:
		mask = 2
	# Sequência de três golpes não sai de longe nem colado.
	if parts.size() >= 3:
		mask = mask & 3 if mask & 3 != 0 else mask
	var d_list: Array = []
	for d in 3:
		if mask & (1 << d):
			d_list.append(d)
	var name := String(words[0])
	if words.size() == 2:
		name = "%s e %s" % [words[0], words[1]]
	elif words.size() > 2:
		name = ", ".join(PackedStringArray(words.slice(0, words.size() - 1))) + " e " + String(words[words.size() - 1])
	var c := {"name": name, "s": s, "w": weight, "d": d_list, "range_mask": mask, "parts": parts, "elbows": elbows, "kicks": kicks, "own": true}
	if after != "":
		c["after"] = after
	return c
