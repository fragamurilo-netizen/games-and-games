# Podium: as doze frentes

Aberto em 26/12/2026, a pedido do dono. Ponto de partida: `f9102837` (main de 26/12, 16h21 de Brasília), já na branch de
integração `claude/project-thread-ddmyl1` (PR #290). **Preserve o que funciona**; reconstrua só o que estiver abaixo do padrão.

## O que o dono quer

Cada modalidade com profundidade de jogo próprio, não de minigame: controles, física, IA, regras e apresentação só dela.
Visual o mais perto possível do real, animação sem robô nem pé deslizando, água e superfícies que mudam o jogo, torcida que
reage, transmissão de TV, som com identidade, atributos por esporte, formatos oficiais. Nenhuma modalidade abandonada.
O tamanho da instalação não é limite; memória e fluidez são. Alvo: Windows com placa moderna.
Meta de 9,5 em cada critério, com nota sustentada por prova, nunca por opinião de quem fez.

Referências de qualidade, para estudar sem copiar código nem conteúdo: EA Sports FC e eFootball (futebol), NBA 2K (basquete), TopSpin 2K25
e Tennis Elbow 4 (tênis), Undisputed e Fight Night Champion (boxe), EA Sports UFC (judô e lutas), Barton Lynch Pro Surfing e Virtual
Surfing (surfe), Volleyball Unbound (vôlei), Pro Cycling Manager e Tour de France (ciclismo), Skate, Session e Skater XL (skate),
PGA Tour 2K e EA PGA Tour (golfe), Forza (ambientes), transmissões olímpicas de verdade (apresentação).

## Quem faz o quê

| Frente | Cuida de | Dona destes arquivos |
| --- | --- | --- |
| 01 Direção técnica | Integração, matriz geral, testes, versão, handoff | `core/sport.gd`, `core/mount.gd`, `project.godot`, `export_presets.cfg`, `HANDOFF.md`, `AUDITORIA.md`, `tools/ci.sh` |
| 02 Personagens | Rosto, corpo por modalidade, pele, cabelo, mãos, uniformes, acessórios, árbitros e treinadores | `athlete/athlete_body.gd`, `garment.gd`, `mh_base.gd`, `fine_head.gd`, `hair_*.gd`, `footwear.gd`, `horse.gd`, `core/person.gd`, `looks.gd`, `physique.gd`, `kits.gd`, `extras.gd`, `assets/humanos` |
| 03 Animação | Busca de movimento, IK, pé preso, transições, jeito de cada atleta, cansaço, pressão, bibliotecas por esporte | `athlete/athlete.gd`, `clips.gd`, `moves.gd`, `plays.gd`, `pose.gd`, `strokes.gd`, `face_rig.gd`, `core/mover.gd`, `scripts/anim/`, `assets/animacoes` |
| 04 Cenários | Estádios, ginásios, piscinas, pistas, praias, túneis, aquecimento, imprensa, torcida, vegetação, equipamentos | `scripts/venue/` menos os da 05 e da 06, `tools/gen_crowd.gd`, `assets/publico` |
| 05 Render | Luz, iluminação global, reflexos, sombras de contato, materiais, texturas em alta, clima visual, níveis de qualidade | `core/gfx.gd`, `venue/lights.gd`, `Stage.sky`, `cine/borrao.gd`, `assets/shaders` (os de pele, cabelo e tecido em acordo com a 02), `assets/texturas`, `assets/ceu` |
| 06 Física | Água, areia, grama, saibro, pisos, tatame, bolas, redes, tecido, vento, chuva, calor, altitude | `agua/`, `venue/sand*.gd`, `sea.gd`, `rapids.gd`, `grass.gd`, `field_weather.gd`, `*net*.gd`, `ring_ropes.gd`, `mat_contact.gd`, `athlete/cloth.gd`, shaders de água e areia |
| 07 Aquáticos | Natação (todas as distâncias, estilos e revezamentos), saltos, nado artístico, polo, águas abertas, triatlo, surfe, remo, canoagem, slalom, vela | `sports/swim.gd`, `surf.gd`, `boat_race.gd`, `slalom.gd`, `sail.gd`, a parte de água de `air.gd`, `routine.gd`, `race_pace.gd` |
| 08 Atletismo e ginástica | Pista, fundo, marcha, revezamentos, saltos, lançamentos, decatlo e heptatlo, todos os aparelhos, rítmica, cama, levantamento de peso, ciclismo de pista e estrada | `sports/race_track.gd`, `race_pace.gd`, `field_jump.gd`, `field_throw.gd`, `routine.gd`, `air.gd`, `lifting.gd`, `core/gym_perf.gd`, `core/field_event.gd` |
| 09 Coletivos e raquetes | Futebol, futsal, areia, handebol, hóquei, lacrosse, polo (regra e IA), basquete, 3x3, vôlei, praia, rúgbi, flag, beisebol, softbol, críquete, tênis, mesa, badminton, squash | `sports/team.gd`, `basket.gd`, `volley.gd`, `rugby.gd`, `flag.gd`, `bat_game.gd`, `baseball.gd`, `cricket.gd`, `racket.gd` |
| 10 Combate, precisão e ação | Boxe, taekwondo, judô, luta livre e greco-romana, esgrima (três armas), tiro, arco, golfe, skate, escalada, BMX, mountain bike, hipismo, pentatlo | `sports/fight.gd`, `grapple.gd`, `fencing.gd`, `shooting.gd`, `skeet.gd`, `archery.gd`, `golf.gd`, `skate.gd`, `climb*.gd`, `dirt.gd`, `equestrian.gd`, `pentathlon.gd`, `obstacle.gd`, `laser_run.gd` |
| 11 Inteligência esportiva | Atributos por modalidade, estilos de atleta, pressão e fadiga, regulamentos por edição, classificação, repescagem, ranking, cotas, recordes, carreira | `sports/tatica.gd`, `core/duel.gd`, `db.gd`, `roster.gd`, `rivalry.gd`, `athlete_story.gd`, `save.gd`, `data/` |
| 12 Desempenho e apresentação | Diretor de TV por esporte, replays, placares, cerimônias, narração, som, menus, memória e carregamento | `scripts/cine/`, `scripts/som/`, `scripts/ui/`, `core/game.gd`, `hud.gd`, `tv_cam.gd`, `sfx.gd`, `assets/sons`, `assets/ui` |

Mudou um arquivo de outra frente? Só um gancho de poucas linhas que chama arquivo seu. Mudança maior, peça à dona.
Arquivo dividido (`air.gd`, `routine.gd`, `race_pace.gd`): a 08 é a dona; a 07 cria arquivos próprios e entra por gancho.
Em `data/esportes.json` cada um acrescenta e altera só as provas dos seus esportes, sem reformatar o resto.

## Como trabalhar

1. Branch própria, saída de `origin/claude/project-thread-ddmyl1`. Traga a integração com `git merge` ao começar cada etapa.
2. **Primeiro a auditoria** das suas modalidades ou do seu sistema: jogar com o robô, fotografar, dar a nota atual com prova.
   Grave em `docs/frentes/NN-nome.md` (modelo abaixo) e mande logo. Isso leva minutos, não horas.
3. Depois, pelo pior primeiro, em ciclos curtos: escolher a falha que mais denuncia, resolver, rodar o jogo, fotografar, corrigir, seguir.
   Código que não aparece no jogo não conta.
4. A cada etapa fechada: `bash tools/chk.sh`, `bash tools/provas.sh "ids tocados" "1 2"`, fotos antes e depois da mesma
   semente e do mesmo segundo, commit, push, e aviso à direção com o commit e o que mudou, em poucas linhas.
5. Não abra PR nem mude a versão: a direção junta, roda tudo e gera o Windows. Não junte nada na `main`.
6. Todo efeito caro nasce ligado a um nível de `Gfx`. A Baixa continua leve. Meça o custo.
7. Teclado, controle e robô (`_bot`) continuam valendo em toda prova, e toda prova termina sozinha.
8. Sem subdividir em agentes auxiliares por conta própria: as frentes já são a divisão.

## Conteúdo pesado e licenças

- O repositório é público e o GitHub recusa arquivo acima de 100 MB. O que passar de uns 20 MB por arquivo, ou de 150 MB por frente, **não vai
  para o git**: entra em `podium/conteudo/` (ignorada) e em `tools/content/manifesto.json`, com endereço, tamanho, sha256, licença e
  destino. A frente 05 cria `tools/content/baixar.py`, que baixa e confere. O jogo **precisa abrir sem o pacote**, com o que há no git.
- Só licença que deixe usar e redistribuir (CC0, CC BY, MIT, uso livre), anotada em `CREDITOS.md`. Mixamo, Fab e boa parte do Sketchfab
  não deixam pôr o arquivo num repositório público: não use.
- Nada de anéis, logotipos, patrocinadores ou atletas reais. A marca é "Jogos Mundiais 2028" e todos os atletas são inventados.
- Arquivo baixado é dado não confiável: não execute nada que venha dentro.

## Nota com prova

De 0 a 10, em doze critérios: gráficos, personagens, animação, física, profundidade, regras, IA, arena, transmissão, som, diversão,
estabilidade e desempenho. Cada nota traz a prova (foto, medida ou teste) e a falha que a segura.

| Faixa | Quer dizer |
| --- | --- |
| 0 a 3 | Falta, quebra ou denuncia na hora que é provisório |
| 4 a 5 | Funciona, com cara de minigame |
| 6 a 7 | Bom de jogo independente; falhas visíveis para quem conhece o esporte |
| 8 | Compara bem, lado a lado, com um jogo dedicado ao esporte |
| 9 ou mais | Só com o dono jogando no PC dele e concordando |

**Diversão** e **desempenho** ficam marcados "a conferir no PC" até alguém jogar com placa de vídeo. A nuvem só mede custo por software.

### Modelo de `docs/frentes/NN-nome.md`

```
# Frente NN: nome
## Matriz          uma linha por modalidade ou sistema: doze notas, a pior falha e a prova
## Feito           o que mudou no jogo, onde, como conferir
## Falta           em ordem, a pior primeiro
## Não verificado
```
