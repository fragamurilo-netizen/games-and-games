# As cenas da transmissão (4.63)

Leia antes de mexer em entrada, apresentação, intervalo, fim de luta, anúncio do vencedor ou no locutor da arena.

Pedidos do dono (01/01/2027): "Melhorar apresentação do jogo, transmissão, entrada, comemorações, arbitro, ring girls, narração", "mais realista e mais jogo/luta de vdd e menos coisa na tela, só o que é crucial" e "pra versao de pc sem medo de limite de tamanho".

## Como funciona

`FightStage2D` continua dono do relógio e da ordem da noite. `FightView3D` pergunta a `tv_scenes_3d.gd` se há uma cena no ar (`_wanted()`); quando há, ela veste todos os corpos e a câmera daquele quadro, e o caminho antigo só roda no que sobra.

| Arquivo (`scripts/ui/fight2d/`) | Cena |
|---|---|
| `tv_walk_3d.gd`, `tv_backstage_3d.gd` | Entrada em 12 planos: vestiário, corredor, rampa, escada, corda ou portão |
| `tv_opening.gd` (roteiro), `tv_intro_3d.gd` | Locutor no centro, cada atleta no canto, árbitro, encarada e luvas |
| `tv_corner_3d.gd`, `corner_ring.gd` | Intervalo: banco, técnico, cutman, médico |
| `tv_card_3d.gd` | Ring girl com a placa do round |
| `tv_finish_3d.gd` | Comemoração gravada depois do nocaute, da finalização ou do resultado |
| `tv_after_3d.gd` | Respeito entre os dois e locutor entrando; em noite de Contender Series que acabou antes do gongo, o dirigente aplaudindo da mesa |
| `tv_release_3d.gd` | O árbitro tira o vencedor de cima e abre os braços |
| `tv_contact_3d.gd` | Passe de contato: mãos pousadas no corpo certo, ninguém atravessa ninguém |
| `tv_verdict.gd` (roteiro), `tv_verdict_3d.gd` | Anúncio do vencedor: notas lidas uma a uma, braço erguido, quem perdeu, cinturão |
| `tv_talk_3d.gd` | Entrevista |
| `tv_scene_3d.gd`, `tv_actor_3d.gd`, `tv_tape.gd` | Base comum: gente gravada, rosto, mãos, câmera |
| `essential_tv.gd` | O único gráfico por vez na tela limpa |

- `tv_cuts()` liga os cortes: 3D, produção 1 ou 2, cortes de câmera ligados, movimento normal e relógio abaixo de 2x. `tv_scenes()` é o mesmo sem boxe (fim de luta). Com isso desligado, valem as cerimônias calculadas de antes.
- Luta principal, co-principal e disputa de título têm a versão completa; o resto do card, a curta. Tudo pode ser pulado.
- As cenas só rodam ao vivo: nada delas entra na fita da reprise, no sorteio da carreira nem no save.
- Gente gravada: `data/corpo3d/cenas_tv.bin`, cortado da base de movimento da Carnegie Mellon por `tools/captura/cenas_tv.py`. As mãos, os rostos, o microfone e o que um faz no outro são calculados por cima.
- Um membro puxado por `slerp` precisa do vetor do osso medido antes de mover a junta anterior, senão estica.

## Regras que seguram o que já foi corrigido

- O corpo no chão se ancora em `brain.mat_spot`, o árbitro em `brain.ref_mark`, e a parada por socos espera `brain.mat_stop()`. Quem está deitado passa por `_rest_on_mat`, que encosta o corpo na lona (antes boiava um palmo acima em 15% do tempo; hoje 1%).
- Entre o último lance e a fita, a festa continua no ar. Sem isso a câmera voltava um instante para a jaula vazia.
- O árbitro some do replay quando ficaria entre a lente e a dupla (`_replay_lane`).
- Os planos usam nomes de `LIVE`; nome que não existe cai em "aberto" (`_pick_side`), nunca derruba a tela.
- Sorriso com a boca quase fechada: abertura abaixo de 0,1.
- **Nocaute com golpes por cima** (`tv_release_3d.gd`, `FightStage2D.top_stop`): quem bate só sai com as mãos do árbitro nele, um apoio de cada vez, e a festa começa de pé. A câmera da luta segue no ar. O árbitro escolhe a marca fora da frente da lente (`_mark_ref`).
- **Entrada da reprise**: enquanto a vinheta não cobre a tela (`on_tape()` falso) a cena no ar fica parada. A fita do nocaute acaba no último golpe, porque a saída com o árbitro não está gravada nela.
- **Ritmo depois da parada**: pedido do dono (02/01/2027), "a movimentação aqui ainda é muito acelerada, o agachamento do juiz também". O árbitro agacha em cerca de 1 s e sinaliza a 0,80 da velocidade; o vencedor levanta em 2,5 s, toma fôlego de pé e só então sai, ganhando ritmo aos poucos (`Take.warm`, `WARM`, `TIRED`).
- **Nem todo nocaute apaga** (`FightStage2D.awake_ko`): parte dos atletas cai de olho meio aberto, cobre o rosto se ainda apanha, rola e leva as mãos à cabeça, sem médico. Quem pergunta pelo médico usa `aid_called()`, nunca `CageAid.called` direto. `cenas_filme.gd -- --acordado` e `--apagado` forçam cada caso. O narrador só diz "Apagou!" quando o motor marcou `apaga`. Enquanto ele muda de pose, o tronco fica na lona (`_grounded`) e, de bruços, ele só sobe com joelho e mão apoiados (`_kneel_up`): misturar duas poses direto fazia o corpo flutuar. Prova: `parada_probe.gd -- --acordado`.
- **Cinturão** (`tv_verdict_3d.gd`): quem entrega fica atrás, as mãos correm pelo couro até as costas e ele sai para o lado. O quadro vai do cinturão ao alto da cabeça. A camiseta é presa embaixo do couro e um pouco além dele (`BeltProp.GATHER`).
- **Placa do round** (`tv_card_3d.gd`): octógono claro de 61 cm acima da cabeça, as mãos nas bordas da metade de baixo, na mesma altura, dedos na frente e polegar atrás (`Human3D.clasp`), braços quase esticados. A cada três rounds ela leva a placa numa mão só e acena com a outra (`Human3D.waves`). A placa sai do lugar das mãos, e não o contrário. Folha de perto das 19: `tools/placa_sheet.gd`; `--mao=1` ou `2` mostra o aceno e `--medir` confere o trajeto inteiro sem desenhar.

## Filmes da semana da luta

`scripts/ui/screens/film_screen.gd` (tela `film`) roda sozinha a coletiva, a pesagem, a encarada e o anúncio dos contratos, nos modos em que o jogador não é o atleta. Abre pela tela do evento. Toque adianta; "Pular" sai.

| Arquivo (`scripts/ui/promo/`) | Filme |
|---|---|
| `film_base.gd` | Tarja de nome, área livre do quadro, ponto de olhar |
| `film_press.gd` | Coletiva; as falas vêm de `Press.film`, sem gastar sorteio |
| `film_scale.gd` | Pesagem; os quilos são os de `Career.weigh_in` |
| `film_stare.gd` | Encarada; o gesto de cada um é o de `SemanaLuta` |
| `film_contracts.gd`, `contract_set.gd` | Contratos do Contender Series no estúdio com a jaula de 25 pés; quem passa é `ContenderSeries.nota_de` |

Nada é decidido no filme: ele mostra o que o mundo já resolveu. Usa o palco, o elenco e a câmera da semana da luta do modo atleta (`scripts/ui/fightweek/`). Não abre com "reduzir movimento" ligado nem com as cenas de cinema desligadas.

## O locutor da arena

`ring_voice.gd` emenda trechos gravados: a chamada, o cartel, o nome, as notas. `recite(palco, chaves)` devolve os segundos da frase, e o roteiro da cena (câmera, silêncio antes do nome, entrada de cada nota) sai desses segundos. Trecho que não existe é pulado e a cena continua certa.

| Banco | Conteúdo | Onde |
|---|---|---|
| `assets/audio/voz/arena/arena` | Chamadas, notas dos juízes, anúncio | Todas as edições (1,5 MB) |
| `pc/audio/locutor` | Cartel e nomes gerados | Só computador |
| `pc/audio/reais_locutor` | Nomes de atletas reais | Só computador e **nunca na edição da loja** |

A voz é sintética (Kokoro, Apache 2.0; mistura de duas vozes do modelo). Nenhum locutor real foi imitado e os bordões são nossos. Como gravar: `tools/audio/locucao/LEIAME.md`.

## Filmar e provar

```bash
xvfb-run -a godot --audio-driver Dummy --path . --resolution 960x540 --script res://tools/cenas_filme.gd -- --caso=anuncio --papeleta=dividida --dir=PASTA --de=0 --ate=30 --cada=1 --w=960 --h=540 --q=2
```

Casos: `entrada`, `cerimonia`, `intervalo`, `decisao`, `empate`, `anuncio`, `ko_*`, `fin`, `medica`. `--tv` filma com os gráficos (use 960 de largura: menor que isso o desenho é cortado), `--boxe`, `--fem`, `--cinturao`, `--ainda`, `--jeito=`, `--parte=0/4` para dividir em processos e `--diario` só para listar os planos.

A noite inteira: `tools/noite_filme.gd` (`--trechos=0:4,44:47` guarda só esses pedaços, `--diario` escreve o relógio, `--contrato` faz a noite do Contender Series). Os filmes da semana: `tools/design_shots.gd -- --runner=promo_filme_runner --cena=coletiva|pesagem|encarada|contratos`. Cada processo usa uns 2,5 GB: não rode mais de quatro juntos em 16 GB.

Provas: `arena_voice_probe`, `vitoria_acrobatica_probe`, `direcao_cenas_probe`, `presenca_entrada_probe`, `luz_palco_probe`, `parada_probe`, `cabine_probe`.

## Limites

- Ninguém ouviu as vozes: foram conferidas por transcrição e medida.
- No celular o locutor não diz o nome nem o cartel: a placa mostra e a boca acompanha.
- Não testado em celular de verdade.
