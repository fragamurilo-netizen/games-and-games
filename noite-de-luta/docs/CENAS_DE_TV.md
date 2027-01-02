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
| `tv_after_3d.gd` | Respeito entre os dois e locutor entrando |
| `tv_verdict.gd` (roteiro), `tv_verdict_3d.gd` | Anúncio do vencedor: notas lidas uma a uma, braço erguido, quem perdeu, cinturão |
| `tv_talk_3d.gd` | Entrevista |
| `tv_scene_3d.gd`, `tv_actor_3d.gd`, `tv_tape.gd` | Base comum: gente gravada, rosto, mãos, câmera |
| `essential_tv.gd` | O único gráfico por vez na tela limpa |

- `tv_cuts()` liga os cortes: 3D, produção 1 ou 2, cortes de câmera ligados, movimento normal e relógio abaixo de 2x. `tv_scenes()` é o mesmo sem boxe (fim de luta). Com isso desligado, valem as cerimônias calculadas de antes.
- Luta principal, co-principal e disputa de título têm a versão completa; o resto do card, a curta. Tudo pode ser pulado.
- As cenas só rodam ao vivo: nada delas entra na fita da reprise, no sorteio da carreira nem no save.
- Gente gravada: `data/corpo3d/cenas_tv.bin`, cortado da base de movimento da Carnegie Mellon por `tools/captura/cenas_tv.py`. As mãos, os rostos, o microfone e o que um faz no outro são calculados por cima.
- Um membro puxado por `slerp` precisa do vetor do osso medido antes de mover a junta anterior, senão estica.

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

Provas: `arena_voice_probe`, `vitoria_acrobatica_probe`, `direcao_cenas_probe`, `presenca_entrada_probe`, `luz_palco_probe`, `parada_probe`, `cabine_probe`.

## Limites

- Ninguém ouviu as vozes: foram conferidas por transcrição e medida.
- No celular o locutor não diz o nome nem o cartel: a placa mostra e a boca acompanha.
- Não testado em celular de verdade.
