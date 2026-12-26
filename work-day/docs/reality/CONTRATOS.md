# Work Day: VIGIADOS — contratos entre as frentes

Simulador de reality show de confinamento, feito sobre a base técnica do Work Day (Godot 4.7.2).
Nome do programa no jogo: **VIGIADOS** (fica em `data/reality/regras.json`, chave `programa`). Identidade
original: nada de marca, vinheta, bordão, pessoa real ou nome de quadro do Big Brother Brasil.

## Regras para todo mundo
- Só adultos (21+), jogo +18: palavrão, briga pesada, beijo longo e casal vestido entram. Romance sempre com consentimento.
  A noite do casal é corte de câmera, nunca cena. Banho em biquíni ou sunga; vaso sem câmera. Bebida e cigarro têm efeito e custo.
- Textos do jogo em pt-BR natural. Identificadores de código em inglês ou pt curtos, como no resto do projeto.
- **Não use `class_name` em arquivo novo** (várias frentes rodam o Godot na mesma pasta e o cache de classes
  conflita). Use `const X = preload("res://...")`. As classes antigas (HumanBuilder, MeshBatch, Mats...) podem ser usadas.
- Conteúdo em JSON em `data/reality/`. Simulação (`scripts/reality/sim/`) não conhece tela.
- Cada frente só mexe nos seus arquivos. Não edite arquivo de outra frente nem os scripts antigos; se precisar
  mudar algo antigo, faça uma subclasse/cópia em `scripts/reality/`, ou diga no relatório o que precisa.
- **Não rode o Godot no PC do Eduardo.** Os testes e as fotos rodam na nuvem a cada push: ver `HANDOFF.md`.
- Só vale "pronto" o que foi rodado: teste na nuvem e, se for visual, foto que você abriu e olhou.
- Nada baixado da internet sem licença CC0/MIT/OFL clara; prefira gerar por código. Não baixe executáveis.

## Mapa de arquivos e donos
| Frente | Arquivos |
|---|---|
| Núcleo/simulação (integrador) | `scripts/reality/sim/*`, `data/reality/{regras,tracos,interacoes,atividades,elenco,publico}.json`, `scripts/reality/{game,main}*.gd` |
| Casa | `scripts/reality/view/house*.gd`, `data/reality/casa.json`, `data/reality/moveis.json`, `assets/reality/casa/*`, shaders `assets/shaders/reality_*.gdshader`, `tools/reality/house_*` |
| Corpos | `scripts/reality/view/avatar*.gd`, `scripts/reality/view/pair_*.gd`, `scripts/reality/view/dance*.gd`, `scripts/reality/view/portrait*.gd`, `data/reality/roupas.json`, `tools/reality/avatar_*` |
| Fala | `scripts/reality/talk/*`, `data/reality/falas/*.json`, `tools/reality/talk_*` |
| Provas e som | `scripts/reality/trials/*`, `scripts/reality/audio/*`, `data/reality/provas.json`, `tools/reality/{trial,audio}_*` |
| Interface | `scripts/reality/ui/*`, `tools/reality/ui_*` |

## Tempo
`dia` começa em 1; `min` é minuto do dia (0..1439, float). Tempo absoluto `abs = (dia-1)*1440+min`.
Em 1x, 1 minuto de jogo dura 1,5 s.

## Pessoa (`scripts/reality/sim/housemate.gd`, RefCounted) — campos que as outras frentes leem
`id:int` (índice no elenco), `nome`, `apelido`, `sexo` ("f"/"m"), `idade`, `cidade`, `uf`, `profissao`,
`bio: Dictionary` (`origem, familia, escolaridade, classe, sonho, medo, inseguranca, conquista, frustracao,
hobbies:[], musica, comida, time, motivo, segredo, bordao`), `traits: Dictionary` nome->0..1 (nomes abaixo),
`voz: Dictionary` (`regiao, formal 0..1, giria 0..1, verboso 0..1, humor 0..1, palavrao 0..1, bordao, vicio, tom, ritmo`),
`looks: Dictionary` (aparência no formato do HumanBuilder), `emo` (vetor de emoções), `emotion() -> String`,
`emo_v(nome) -> float 0..1`, `status` ("casa","eliminado","secreto","desistiu").

Traços (0..1): extroversao, empatia, ambicao, competitividade, autoconfianca, inseguranca, impulsividade,
paciencia, int_social, int_estrategica, persuasao, carisma, sensibilidade, orgulho, honestidade, lealdade, vaidade,
humor, tol_frustracao, nec_aprovacao, nec_atencao, ciume, apego, flexibilidade, adaptacao, autocontrole,
sinceridade, fofoca, guarda_segredo, perdao, reconhece_erro, evita_conflito, agressividade, lideranca,
vulnerabilidade, trabalho_grupo, res_pressao, consistencia_moral, leitura_social, medo_rejeicao, risco,
romantismo, organizacao, preguica, matinal.

Habilidades (0..1): forca, equilibrio, coordenacao, resistencia, memoria, concentracao, raciocinio, agilidade, natacao, cozinha.

Emoções: felicidade, tristeza, ansiedade, raiva, medo, vergonha, culpa, orgulho, esperanca, frustracao, solidao,
saudade, tedio, entusiasmo, desconfianca, alivio, estresse, euforia, exaustao.

Relações (assimétricas, a->b; 0..1, menos `afinidade` que vai de -1 a 1): afinidade, confianca, respeito, admiracao,
intimidade, atracao, lealdade, ressentimento, rivalidade, ciume, medo, dependencia, compatibilidade, interesse,
conflitos, credibilidade, reciprocidade.

## Memória e acontecimento
Memória (Dictionary): `{abs, tipo, quem:[ids], sala, val:-1..1, forca:0..1, interp:String, cert:0..1, fonte:int (-1 = viu),
estr:0..1, d:Dictionary}`. Acontecimento da casa: `{id, abs, tipo, quem:[ids], sala, forca:0..1, tags:{tag:0..1},
privado:bool, d:Dictionary, exib:0..1}`. Tags: humor, conflito, romance, estrategia, autenticidade, carinho,
traicao, vitoria, vulnerabilidade, falsidade, fofoca, festa, lideranca, injustica.

Tipos: conversa, piada, desabafo, consolo, elogio, critica, provocacao, briga, pazes, desculpa, perdao, abraco,
flerte, beijo, fora, casal, termino, danca, segredo, fofoca, mentira, mentira_descoberta, promessa, promessa_quebrada,
alianca, rompimento, defesa, acusacao, exclusao, choro, cozinhou, louca_suja, combinou_voto, voto, voto_contra, indicacao,
paredao, salvo, eliminacao, lider, imune, castigo, poder, prova_venceu, prova_perdeu, festa, confessionario, desistencia,
quarto_secreto, volta, roda_verdade, telefone, comida_pouca, bebedeira, saudade, chegada, final, campeao.

## Casa (Casa → todos)
`data/reality/casa.json` no formato de `OfficeLayout` (ver `scripts/office/layout.gd`; 1 letra = 1 m²), lido por
`OfficeLayout.load_file`. Letras fixas de sala (a simulação usa): `S` sala, `K` cozinha, `J` jantar, `A` quarto Areia,
`B` quarto Mata, `L` quarto do líder, `W` banheiro, `C` confessionário, `D` despensa, `V` área de serviço, `G` jardim,
`P` piscina, `M` academia, `F` área de festas, `R` área de provas, `X` quarto secreto, `H` corredor, `E` varanda/convivência.
Áreas externas (G, P, F, R, E) têm chave `"ext": true` na sala. Móveis em `data/reality/moveis.json` (mesmo formato de
receitas de `data/moveis.json`; o carregador junta em `DB.furniture` antes de montar a planta).
Tags de vaga que precisam existir, com quantidade mínima: `dormir` (20 em A+B), `dormir_lider` (2 em L), `dormir_secreto` (2 em X),
`sentar` (sala 22; e mais em E, G, F), `comer` (16), `cozinhar` (3), `geladeira` (1), `louca` (2), `banho` (3), `pia` (3),
`vaso` (2), `espelho` (3), `lavar_roupa` (2), `treinar` (4), `esteira` (2), `nadar` (6), `sol` (6), `piscina_borda` (4),
`dancar` (24, F), `bar` (3, F), `dj` (1, F), `prova` (30, R), `confessar` (1), `despensa` (2), `conversar` (pontos em pé, grupos
de 2 a 5 espalhados por todas as salas, 40+), `limpar` (4), `jogo` (4, mesa de jogos), `fumar_nao` não existe.

`scripts/reality/view/house.gd` (extends Node3D): `build(layout)`, `set_daylight(hora_float)`, `set_party(tema:Dictionary, ligado:bool)`,
`set_event_light(tipo)` ("normal","eliminacao","prova","confessionario"), `set_screen(texto, ids)` (telão da sala),
`camera_points() -> Array` de `{id, nome, sala, pos:Vector3, look:Vector3, fov}` (câmeras fixas por ambiente, 2+ por sala),
`apply_quality(q)`, `set_cutaway(bool)`.

## Corpo (Corpos → integrador)
`scripts/reality/view/avatar.gd` (extends Node3D): `setup(looks:Dictionary, seed:int)`, `ready_body()->bool`,
`tick(st:Dictionary, dt_jogo:float, dt_real:float)`, `set_outfit(id)` (casual, festa, pijama, banho, treino, prova; monta em segundo plano),
`head_pos()->Vector3`. `st`: `{pos:Vector3, yaw, pose:String, moving:bool, visible:bool, talking:bool, emotion:String, emo_w:0..1,
energy, stress, seat:float, prop:String, look_at:Vector3 (ou INF), sweat:0..1, drunk:0..1, warp:bool (teleporta),
pair:{kind, role:"a"|"b", partner:Node3D, t:0..1} ou {}}`.
Poses que a simulação manda: em_pe, conversar, ouvir, discutir, chorar, rir, andar, sentado, sentado_falando, sentado_triste,
comer, beber, cozinhar, lavar_louca, escovar, espelho, banho, dormir, deitado, sol, nadar, boiar, treinar, esteira, dancar, dj,
limpar, lavar_roupa, relaxar, celebrar, prova_equilibrio, prova_segurar, sentado_borda, jogar_cartas, apontar.
Pares: abraco, beijo, aperto_mao, danca_junto, consolar, discussao, high_five, maos_dadas, sussurrar.
`scripts/reality/view/portrait.gd`: `request(looks, seed, size:Vector2i, cb:Callable)` devolve `Texture2D` do rosto (cache em memória).

Poses novas (26/12): as de `avatar_acts.gd` (ações livres: chao, meditar, flexao, bananeira, careta, dedo, regar, escutar_porta…, lista em
`POSES`) e as de `avatar_use.gd` (uso das coisas: cozinhar em etapas, petiscar, prateleira, cafe, cabide, sinuca, respirar). Outros campos de `st`:
`act` (id da ação livre, escolhe o objeto na mão), `door` (ponto onde a mão empurra a porta) e `rain`.
`avatar_gaze.gd` decide olho e cabeça: `look_at` é o alvo; o olho salta primeiro e a cabeça vai atrás.

## Ações livres e situações
- `scripts/reality/sim/acts.gd` (`season.acts`): `do(p, id, {alvo, txt…}) -> ""` ou o motivo da recusa; `order(p, pedido)` executa o que
  `talk/command.gd` entendeu de um texto; `drop(p)` larga; sinais `acted(info)`, `spoke(info)`, `refused(txt)`. Estado que a tela lê: `luz`
  (cômodos no escuro), `apagao`, `marcas` (o que ficou pelo chão, desenhado por `house_marks.gd`), `fumaca`.
  Catálogo em `data/reality/livre.json` ← `tools/reality/gerar_livre.py`.
- `scripts/reality/sim/situations.gd` (`season.acts.cenas`): cenas com elenco, falas e desvios; `start(cena, forçar)`, `focus()` devolve a cena
  mais forte no ar (o diretor de câmera segue `agora` e `quem`). Catálogo em `data/reality/situacoes.json` ← `gerar_situacoes.py`.
- Teclas do jogador: `T` escreve qualquer coisa, `G` abre o menu de ações.

## Câmera
`tv_camera.gd` escolhe entre planos com nota (`_shot`, `_options`, `_solo_options`, `_robots`) e só aceita o que `sight.gd` diz que está à vista:
`open_to(a, b)` fração livre do caminho, `sees(a, b, quem)`, `reach(de, até, raio)`. Os sólidos saem das malhas da casa, na camada 21.

## Luz calculada
`tools/reality/luz_exportar.gd` tira da casa montada os triângulos, as cores e as luminárias; `tools/reality/luz_assar.py` solta raios e grava
`data/reality/luz/`; `house_light.gd` carrega; `assets/shaders/reality_luz.gdshaderinc` aplica (`LUZ_DA_CASA` na última linha do `fragment()`).
Todo shader novo que apareça dentro da casa precisa dessa linha, senão fica com a luz de fora. Câmera de estúdio (retrato, editor, palco) usa
`cull_mask = 0x7FFFF`, que desliga a luz da casa. **Mudou planta, móvel fixo, cor de parede ou luminária: refaça o cálculo** (uns 15 min em 4 núcleos).

## Fala (Fala → integrador)
`scripts/reality/talk/talk.gd` (extends RefCounted):
- `line(move:String, ctx:Dictionary, rng) -> String`. `ctx`: `{a:pessoa que fala, b:ouvinte ou null, c:terceiro ou null, topic:String,
  mem:memória ou {}, tone:String, d:Dictionary, first:bool, group:bool}`. Nunca repete a mesma fala recente (memória de uso por temporada).
  Moves: saudacao, papo, resposta, pergunta, historia, piada, riso, desabafo, consolo, conselho, elogio, agradece, critica, rebate,
  provocacao, ameaca, grito, acusacao, defesa_propria, defende_terceiro, flerte, flerte_aceita, flerte_recusa, convite_danca, pede_desculpa,
  aceita_desculpa, recusa_desculpa, fofoca, reage_fofoca, segredo, reage_segredo, estrategia, propoe_alianca, aceita_alianca, recusa_alianca,
  rompe_alianca, combina_voto, aceita_voto, desconversa, promete, duvida, mente, confronta_mentira, interrompe, muda_assunto, silencio,
  concorda, discorda, ironia, despedida, comemora, lamenta, declara_voto, recorda, pergunta_publico, discurso_lider, indica.
  Topics: familia, trabalho, passado, musica, futebol, comida, sonho, medo, infancia, relacionamento, viagem, casa, prova, votacao, jogo, pessoa,
  publico, fofoca, festa, saudade, dinheiro, sono, tarefas.
- `confession(p, facts:Array, rng) -> Array[String]` (facts = memórias recentes com `txt` de quem/o quê), `question(p, facts, rng) -> String`.
- `parse(text:String, names:Array) -> {inter:String, about:int, tone:String, conf:0..1}` (texto livre do jogador → id de interação do catálogo).
- `post(ev:Dictionary, profile:Dictionary, names:Array, rng) -> String` (post de rede social sobre um acontecimento),
  `headline(ev, names, rng) -> String`, `recap(ev, names, rng) -> String` (narração de resumo), `presenter(kind, d, rng) -> String` (apresentador).

## Provas (Provas → integrador)
`data/reality/provas.json`: lista `{id, nome, tipo (resistencia|habilidade|sorte|memoria|raciocinio|equipe|dupla), uso:["lider","imunidade","castigo","bate_volta"],
pesos:{habilidade:peso}, traits:{}, emo:{}, duracao_min, texto, minigame, dificuldade}`.
`scripts/reality/trials/trial_sim.gd`: `static run(def, entrants:Array[pessoas], rng, player_score:=-1.0) -> {ordem:[ids], placar:{id:float}, momentos:[{t,id,txt}]}`.
`scripts/reality/trials/minigame.gd` (Control): `start(def, dificuldade:0..1, bonus:0..1)`, sinal `finished(score:0..1)`.
`scripts/reality/audio/audio.gd` (Node): `play(id)`, `music(id, fade)` , `ambience(sala, hora)`, `say(texto, voz:Dictionary, emocao, pos:Vector3)`, `stop_voices()`, `set_volume(bus, 0..1)`.
