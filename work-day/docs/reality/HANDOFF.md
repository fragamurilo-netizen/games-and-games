# VIGIADOS: passagem para quem continua

Escrito em 26/12/2026. O Work Day virou um simulador de reality show de confinamento. Dono do pedido: Eduardo.
Este texto nasceu na branch `claude/work-day-reality`. O trabalho mais novo é a seção "Reconstrução gráfica" logo abaixo.


## 0.15.0 (27/12): versão única

Junta três linhas: os gráficos da 0.4.0 (abaixo), a **Compacta 0.14.0** (feita fora do GitHub; o código foi recuperado do pacote
entregue ao Eduardo e está no commit `64a0f4b`) e a **Estúdio 0.4.1**, a de 10 GB, que é o mesmo jogo com arquivos extras.

- **Vence o visual da 0.4.0:** corpo, rosto, cabelo, roupa, luz, câmeras. **Vieram da 0.14.0:** cozinha e objetos usáveis, piscina e
  rotina, climas, ateliê, reprises, carreira, cenários, trilha, 26 cortes de cabelo e o conversador local.
- **Ateliê:** `atelier.gd` `cut()` muda o molde antes da costura; o recorte vira `tipo` em `reality_pano_detalhe.gdshaderinc`.
- **Cabelo sorteado:** `Persona.hair` escolhe por idade, fio e profissão; `Wardrobe.CUTS` entra em parte do elenco, por sexo.
- **Saíram:** nudez artística e escultura sem roupa (o banho é sempre com traje), e controles do editor que a malha nova não lê.
- **Extras:** `scripts/reality/pack.gd` procura `Estudio/` ao lado do executável. Para testar no editor, `VIGIADOS_ESTUDIO=PASTA`.
  `tools/reality/estudio/` guarda o baixador, a lista com SHA-256 e as origens. `offline_test` só passa com o modelo de 8 GB na pasta.
- **Não medido:** Windows e placa de vídeo reais.

## 0.4.0 (27/12): personagens novos

- **Cabeça, cabelo e barba:** malha fina com 16 expressões, dentes, penteados em fitas (`avatar_fitas.gd`) e pelos fio a fio.
- **Roupa:** molde próprio (`avatar_tecido.gd`) com superfícies `pano:cima` e `pano:baixo`; bolsos, costuras e estampas em
  `reality_pano_detalhe.gdshaderinc`; física na placa de vídeo em `avatar_pano.gd`, limitada por `Pano.quality()` em cada nível
  (no Baixo fica desligada). `camadas_test` mede se a calça aparece por cima da blusa. Roupa não tem malha simplificada.
- **Tênis** em `avatar_tenis.gd`; **pele** com mapas de relevo, zonas, músculo e poros (origem em `assets/humanos/makehuman/LEIAME.md`).
- **Reações** (`avatar_react.gd`, `reactions.gd`): cinco novas, uma segunda onda depois da primeira e riso que contagia.
- `game_shot --mem=1` mostra a memória a cada 5 s. O jogo inteiro usa cerca de 7 GB na nuvem no Baixo e 13 GB no Alto, porque
  lá o processador faz o papel da placa; os números da tela dentro do jogo ficam perto de 660 MB. Não rode testes junto.
- **Não medido:** quadros por segundo da física e da pele numa placa de vídeo real.
- **Falta melhorar:** raiz e ponta do cabelo de perto, estampa um pouco baixa em alguns corpos, sentado a barra da blusa pode
  encostar na calça (até 2,7% dos pontos em `camadas_test`).

## Antes de tocar em qualquer coisa

1. **Não abra o jogo, o Godot nem as ferramentas no PC do Eduardo**, nem escondido, nem sem janela. Janelas de teste
   abriram enquanto a máquina estava em uso e a ordem foi: "Teste na nuvem nao no meu pc por favor". Todo teste roda no
   GitHub Actions.
2. Não mexa nos outros jogos do repositório.
3. Limite que já foi explicado ao Eduardo: **a noite do casal não tem cena**. Foi pedido o estilo The Sims (os dois
   parados e a coberta se mexendo) e a resposta foi que a coberta se mexendo não entra. O que existe: deitam abraçados
   debaixo do edredom, parados, a luz apaga, a câmera corta e a casa comenta de manhã.
4. Nada de marca, vinheta, bordão ou pessoa do BBB.

## Reconstrução gráfica, 26 e 27/12 (branch `claude/project-thread-1meqmn`), versão 0.3.0

Seis frentes na mesma cópia. Onde está cada coisa nova:

| Frente | Onde |
|---|---|
| Personagens | rosto e boca em `view/avatar_body.gd`, fios em `view/avatar_groom.gd` e `reality_fios.gdshader`, roupa em `reality_wear*.gdshader` |
| Animação | pés em `view/avatar_feet.gd`, jeito de cada um em `view/avatar_persona.gd`, emoção em `view/avatar_emotion.gd`, pares em `view/pair_motion.gd` |
| Casa | `view/house_props.gd`, `view/house_kit.gd`, espelhos em `view/house_mirrors.gd`, marcas de uso em `view/house_marks.gd` |
| Luz | `data/reality/luz/`, lida por `view/house_light.gd` e `reality_luz.gdshaderinc` |
| Câmeras e cerimônias | `view/tv_director.gd`, `view/tv_camera.gd`, `view/sight.gd`, `ui/ceremony_view.gd` |
| Desempenho | `ui/desempenho.gd` (F3 e F9), níveis em `data/graficos.json`, medidas em `tools/reality/medir_test.gd` |

**Recalcular a luz** quando mudar parede, móvel grande, cor de superfície ou luminária:
`godot --headless --path . -- --tool=reality/luz_exportar --out=/tmp/luz` e depois `python3 tools/reality/luz_assar.py /tmp/luz`
(numpy, numba e embreex). Prova curta, sem tocar no jogo: `--raios=24 --voltas=2 --saida=/tmp/luz_prova`.

**Regras de desempenho que a casa segue agora:**
- As imagens da cena entram comprimidas (BC7, com mipmaps) pelos `.import` versionados. Imagem 3D nova precisa do seu
  `.import` igual e de uma linha no `.gitignore`. O código usa a imagem direto se `Mats.pronta()` disser que sim.
- Parede e móvel não fazem sombra pela malha visível: `house.gd` monta `SombraMoveis_X` e `SombraParedes_X`, uma malha só
  por cômodo. Material novo que fura ou balança tem de cair no tipo 3 de `_tipo_de_sombra`.
- Cômodo sem vidro para fora está em `SEM_SOL`: o móvel dele não entra na sombra do sol. Abriu janela, tire a letra dali.
- A grama vem em canteiros, com folha simples depois de 13 m.
- `sight.gd` testa a visão contra `house.vista`, uma versão com até 5 cm de erro.

**Sem placa de vídeo, a memória engana.** Cada programa de desenho ocupa uns 20 MB no processador, e 20 pessoas pedem de
300 a 500. O jogo em si ocupa menos de 1 GB de memória de vídeo. Para contar chamadas sem estourar:
`medir_test --parte=cameras --part=20 --niveis=alta --efeitos=0`. Não existe FPS que valha na nuvem.

**Falta:** medir no PC do Eduardo (F9), abrir o `.exe` num Windows de verdade (o wine 9 da nuvem quebra até com o modelo
vazio do Godot) e ver em foto os níveis Ultra e Cinematográfico com a casa cheia. Um teste ainda falha: `pes_test`
na cena de sentar (junta salta 7,1 vezes por minuto; o limite é 6). O "preso em dormir" do `controle_test` era do teste: cada tecla
saía de uma cama diferente e a que apontava para a parede contava como preso. Agora as quatro teclas saem da mesma vaga e basta
que uma direção solte o personagem.

## O que o Eduardo pediu, nas palavras dele

- "Preciso que o grafico seja fotorealista e os npcs reajam de maneira extremamente realista. O jogo é +18".
- Criador de personagem "EXTREMAMENTE AMPLO E VARIADO": cabelo, corpo, rosto, sliders, roupas.
- "diversos tipos de corpo, suor, molhado, bronzeado, piscina realista, pessoas vão tomar banho de sol, flerte, romance,
  academia funcional, provas, apresentador engraçado e realista".
- "pés e mãos bem feitos + danças bem feitas + bebidas alcoolicas causam efeito + cigarro + sistema realista de movimentos
  e musculos + grama realista + texturas/sombras volumetricas melhores, nevoa, sol, chuva + realistic food + fisica nos cabelos".
- "vomitos, uso de banheiro, banhos realistas, banho compartilhado (com espuma, molhados) e biquini/sunga igual é no BBB,
  mais provas, realismo nas falas e interações".
- A especificação inicial, de 38 seções, está na conversa do projeto (25/12). Resumo: modos Participante, Diretor,
  Espectador e Sandbox; 12 a 30 pessoas; IA com memória, relações e estratégia; público, redes, votação, vida depois do
  programa; temporadas sem fim.

## Como testar

Cada push na branch `claude/work-day-reality` (só nela; nas outras, dispare à mão) que mexa em `work-day/**` ou nos arquivos `vigiados*.yml` dispara
`.github/workflows/vigiados.yml`. **Um push novo cancela a rodada anterior.** Os resultados voltam em branches sem código,
sempre reescritos:

| Branch | O que traz | Tempo visto |
|---|---|---|
| `vigiados-resultados-logica` | temporadas em massa, falas, provas, planta, sons, corpos | uns 3 min |
| `vigiados-resultados-gente` | rostos, cortes, chapéus, poses, pares, danças, pele, roupas, mãos | uns 5 min |
| `vigiados-resultados-casa` | casa de dia e de noite, chuva, neblina, ducha | uns 13 min |
| `vigiados-resultados-telas` | menus, editor, minijogos | uns 18 min |
| `vigiados-resultados-jogo` | cenas do jogo (roteiros a, b, c, d, p) | mais de 20 min |

```powershell
git fetch origin vigiados-resultados-logica; git show FETCH_HEAD:resumo.txt
```

`resumo.txt` começa com o commit testado e junta os erros de cada log. As folhas de foto ficam ao lado, em JPG. Se a
compilação falhar, só `logica` volta, com o item `compilar`. Para montar a versão de Windows, ponha `[windows]` na
mensagem do commit ou dispare o workflow à mão; sai como artefato `Vigiados-Windows`. **Esse trabalho nunca rodou.**

Antes do push: `python tools/reality/lint.py` (não abre o Godot, leva 1 s). Um aviso é conhecido e falso: `logo.gd:69`.
O lint pega `:=` com valor sem tipo, a causa de quase todo erro de compilação daqui.

## Onde está cada coisa

| Parte | Lugar |
|---|---|
| Simulação, sem tela | `scripts/reality/sim/` (`season.gd` é o relógio, `social.gd` as interações, `ceremony.gd` as noites do programa) |
| Cola do jogo | `scripts/reality/game.gd`, `stage.gd` (simulação para pose), `reactions.gd` (reações e olhar) |
| Corpos | `scripts/reality/view/avatar*.gd`, `pair_motion.gd` (abraço, beijo, briga), `dance.gd` |
| Apresentador | `scripts/reality/view/presenter.gd`, falas em `data/reality/falas/apresentador*.json` |
| Casa, clima, piscina, chuveiros | `scripts/reality/view/house*.gd` e `assets/shaders/reality_*` |
| Falas | `scripts/reality/talk/`, `data/reality/falas/*.json` |
| Provas, som, telas | `scripts/reality/trials/`, `audio/`, `ui/` (o criador é `ui/editor.gd`) |
| Contratos entre as partes | `docs/reality/CONTRATOS.md` |

Vários JSON são gerados: `interacoes.json` por `tools/reality/gerar_interacoes.py`; `regras.json`, `atividades.json` e
`publico.json` por `gerar_regras.py`; `moveis.json` e `casa.json` por `house_gerar.py`. Mude o gerador e rode de novo.
Os ajustes de câmera e cor que antes só existiam no `casa.json` já estão no gerador: rodar não desfaz mais nada.

## Continuação na nuvem, 26/12 (branch `claude/project-thread-cqwb5v`, PR #304)

Pedidos novos do dono nesta etapa, nas palavras dele: "Busque ao maximo, em tudo, o fotorealismo"; "Melhorar tbm, comportamento, jeito de andar e
interagir com as coisas + liberdade de fazer o que quiser ( DE VERDADE, TUDO QUE QUISER ) com um personagem controlado + aleatoridade e realismo das
situaçoes assistindo + olhares, expressoes, comportamentos mais realistas"; "fotorealista tbm é saber combinação de cabelo, cor de pele, etnia e
estilo de cada personagem pra n ficar irreal né...".

| O que entrou | Onde |
|---|---|
| Elenco coerente: ascendência decide pele, cabelo, barba, traço e nome combinam com a pessoa | `data/reality/coerencia.json`, `view/avatar_persona.gd` |
| Jogador escreve qualquer coisa e a pessoa faz; 99 ações com consequência | `sim/acts.gd`, `talk/command.gd`, `data/reality/livre.json` |
| 45 situações da casa com 81 desfechos | `sim/situations.gd`, `data/reality/situacoes.json` |
| Andar com o humor, desvio de gente, mão na porta, olhar natural | `view/avatar.gd`, `avatar_gaze.gd`, `avatar_animator.gd` |
| Uso das coisas da casa em etapas, supino no banco | `view/avatar_use.gd`, `avatar_poses.gd` |
| Saia e vestido como pano: quatro ossos soltos | `_skirt` em `avatar_body.gd`, `_skirt_step` em `avatar_animator.gd` |
| Trajeto medido pelo caminho a pé, e o corpo atrasado segue o caminho em vez de cortar pela mesa | `way` e `walk_min` em `sim/space.gd`, `_follow` em `stage.gd` |
| Cama, espreguiçadeira, supino e bicicleta se usam pela beirada: senta, apoia as mãos, gira as pernas | `_bedsides` em `sim/plan.gd`, `_rebase` em `view/avatar.gd`, `_bed_transition` em `avatar_animator.gd` |
| Produtos com rótulo, sem marca | `tools/reality/rotulos.py`, `_label_*` em `view/house_props.gd` |
| Cartões de modo com fotos do jogo | `tools/reality/cartoes.py` |
| Câmera que nunca atravessa parede e segue as situações | `view/tv_camera.gd`, `view/sight.gd` |
| Luz que rebate, calculada por raios | `tools/reality/luz_*.{gd,py}`, `view/house_light.gd`, `assets/shaders/reality_luz.gdshaderinc` |

Testes desta etapa, todos sem tela: `acts_test`, `cenas_test`, `avatar_test` (aceita `--poses=` e `--pares=`), `season_test`, `talk_test`,
`quadro_test` (tempo do programa por quadro com 20 pessoas: 7 ms na nuvem). `avatar_shot --pecas=vestido_midi,regata+saia_curta` veste as peças pedidas.
`passo_test` falha se alguém corre pela casa sem motivo e `movel_test` se alguém fica em pé dentro de móvel; os dois acompanham a casa em 1x.
`controle_test` aperta W, A, S e D de verdade com o personagem deitado, sentado, comendo e treinando, e falha se ele ficar preso.
Para fechar o programa use `scripts/reality/leave.gd`, nunca `get_tree().quit()` direto: com tarefa de fundo na fila o motor trava ao sair.
`sair_test --cru=1` mostra o defeito e `sair_test` mostra que a saída nova fecha.
`avatar_shot --folha=cama` (ou `bicicleta`) mostra quadro a quadro o deitar e o levantar.
Na nuvem, com tela, rode **um `game_shot` por vez**: o desenho por processador chega a 11 GB de memória.

## Estado na passagem anterior (commit `af58990`), sem enfeite

**Rodou na nuvem no commit `af58990`:** 12 temporadas de 90 dias sem erro (cerca de 20 s cada), falas, sons e corpos.
**Falharam nesse commit:** planta (a ducha nova tapava uma porta) e provas (três provas novas com traço que não existe).
As duas correções estão em `fb5e1e7`, mais novo.

**Visto em foto e bom:** pele, olhos, abraços, beijos, brigas, danças, roupa de banho, marca de bronzeado, dreads, puffs,
casa de dia e de noite, piscina, neblina, academia, minijogos.

**Programado e nunca visto rodando na tela com o código novo:** apresentador nas cerimônias, reações da sala, noite do
casal, clima dentro do jogo, ducha com espuma, passar mal, cigarro de perto, pratos e bebidas, cabelo com física, bíceps,
retorno de quem ouve ("aham") e interrupção em briga, voz mexendo a boca. Os testes de corpo passam pelas poses, mas isso
não diz se ficou bonito.

**Defeitos conhecidos:**
- Menus e editor saíram espremidos nas fotos. A causa provável é a tela entrar na árvore com tamanho zero; a correção
  (`set_anchors_and_offsets_preset`) está em `9c12489` e falta conferir.
- Cabelo escuro comprido fica com pedaços cinza e facetados atrás. Pus sombra na contraluz do estúdio; falta conferir.
- A raiz do cabelo, bem de perto, parece um pente. A sobrancelha e a boca em repouso ainda dão cara de bravo a muita gente.
- A chuva quase não aparecia na foto. Aumentei gotas e poças; falta conferir.
- `mouth_level` só existe para voz tocando perto da câmera; de longe a boca usa o movimento antigo.
- Na mistura de tempo rápido e corpo novo (treino), o corpo só troca quando a pessoa dorme, toma banho ou o tempo é pulado.
- (26/12) Menus, raiz do cabelo, chuva e cenas do jogo já foram conferidos em foto e corrigidos no PR #304.
- Desempenho num PC de verdade não foi medido depois das mudanças. Antes delas ficava entre 60 e 100 quadros por segundo.

**Números da simulação para vigiar** (média por temporada, faixa entre as três levas): mentiras 20 a 28, promessas
quebradas menos de 1, casais 1 a 1,3 (medido numa rodada anterior). O banho coletivo estava em mais de 200 e foi reduzido;
falta medir. Promessa quebrada continua rara para um jogo de estratégia.

## Por onde eu continuaria

1. Ler `resumo.txt` dos cinco grupos no commit mais novo e corrigir o que falhar.
2. Olhar as fotos de `jogo` e `telas`: são as que nunca foram vistas com o código atual.
3. Olhar `gente-maos` (mãos, pés, comida, bebida, cigarro, espuma, cabelo solto).
4. Rodar com `[windows]`, conferir se o pacote abre e entregar ao Eduardo.
5. Medir desempenho com 20 pessoas numa placa de vídeo real.
