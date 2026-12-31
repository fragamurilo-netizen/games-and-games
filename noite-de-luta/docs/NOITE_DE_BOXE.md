# Noite de boxe e chegada ao ringue (4.40.0)

Pedido do dono em 31/12/2026: "melhorar muito [...] entradas no ring, apresentação, e também deixar o modo box
extremamente mais completo". Esta é a primeira leva: a noite de boxe passa a ter começo e fim, e a entrada de
qualquer luta 3D (boxe e MMA) termina dentro do ringue ou do octógono em vez de cortar no fim do corredor.

## O que o jogador vê

- **Boxe.** A luta abria direto no primeiro round e fechava numa tela de números. Agora o round 1 abre com a
  entrada dos dois (roupão com as cores do calção, luvas calçadas), o locutor e a apresentação, com os rounds
  certos da luta (antes ele dizia "3 rounds" em qualquer uma). No fim, o locutor anuncia o vencedor, o árbitro
  ergue o braço, o cinturão vai para a cintura nas disputas de título ("E AINDA CAMPEÃO" ou "E O NOVO
  CAMPEÃO") e o repórter sobe para a entrevista. Depois vem a tela de resultado de sempre.
- **Chegada (boxe e MMA, vista 3D).** No fim do corredor o atleta sobe a escada, passa entre as cordas que um
  auxiliar abre (no octógono, pelo portão), vai ao centro, saúda a casa do jeito da entrada dele e segue para
  o canto. Quem entrou primeiro espera no canto dele enquanto o outro chega. São quatro planos de câmera: de
  trás na escada, de dentro na passagem, a volta baixa na saudação e a grua aberta até o canto. A chegada
  leva cerca de 15 s por atleta, em passo de gente (a entrada inteira dos dois fica perto de 50 s).
- **Pular.** O botão de pular da tela de boxe corta a entrada e a apresentação e vai para o gongo; no fim da
  luta ele (ou "Ver o resultado") corta a cerimônia. Com "reduzir movimento" ligado não há chegada nem
  cerimônia no boxe, como antes.
- **Entrevista.** Perguntas próprias do boxe (contagem, cordas, cartões), respostas de quem defendeu o
  cinturão separadas das de quem acabou de ganhar, e a fala fica acima da placa do nome em vez de cobrir a
  aba do canal. Vale também para o MMA.

## Como funciona

| Peça | Arquivo | Papel |
|---|---|---|
| Tempos e poses da chegada | `scripts/ui/fight2d/ring_entry.gd` (`RingEntry`) | `marks(ropes)` dá os instantes; `solve()` devolve raiz, pose e fase ("escada", "passagem", "centro", "saudacao", "canto"). A subida é procedural: pé de apoio por degrau, o quadril sobe antes do pé que balança. |
| Cena 3D da chegada | `scripts/ui/fight2d/ring_entry_3d.gd` (`RingEntry3D`) | Abre as duas cordas do meio em V (cada corda vira duas metades) ou esconde o portão, põe a equipe (treinador ao pé da escada, auxiliar no avental, segurança), o canhão de luz e os quatro planos (`shot`). |
| Duração | `walkout.gd` | `seg_s = WALK_S + arrive_s` por atleta; `arrive_t()` devolve o tempo dentro da chegada ou -1. Só existe na vista 3D e sem "reduzir movimento": o 2D segue com os 10,4 s de sempre. |
| Ligação na vista | `fight_view_3d.gd` | Três ganchos: em `_stage_cast` (cena "chegada"), em `_direct` (câmera) e depois do laço da grade (`after_fence`). |
| Escada do ringue | `arena_bowl.gd` | O ringue ganhou escada do lado do corredor (o octógono já tinha as duas). |
| Cartaz do boxe | `fight_stage_2d.gd` | `boxing_card(row, campeão)` preenche `bout_info` (evento, cidade, rounds, título); `style_name(i)` dá o estilo de boxe na placa; `skip_ceremony()` corta entrada e apresentação sem perder os lances. |
| Tela da luta | `boxing_fight_screen.gd` | Estado novo "ceremony" entre o último round e o resultado: `_begin_ceremony` monta `result_info` e chama `announce`; termina quando a entrevista acaba (`CageInterview.over()`), no botão ou em 75 s. |

Quem usa `Walkout.WALK_S` como "fatia de cada atleta" tem de usar `stage._wk.seg_s` (ver
`tools/walkout_sheet.gd` e `tools/scan_tv_shots_runner.gd`).

## Ferramentas

- `tools/chegada_sheet.gd`: folha com os quadros da chegada (`--boxe`, `--quem=0|1`, `--at=...`).
- `tools/noite_filme.gd`: filma a noite inteira na vista 3D, quadro a quadro, para comparar antes e depois
  (`--boxe --titulo --de --ate --cada`).
- `tools/boxe_noite_runner.gd` (pelo `design_shots.gd`, com `--fixed-fps 30`): filma a tela de verdade do
  boxe, `--parte=entrada` ou `--parte=fim` (corre os rounds sem desenhar e filma o fim, o anúncio e a
  entrevista).

## O que não foi testado e o que ficou

- Só computador com vídeo por software (GL). **Sem teste em celular, sem APK e sem o Forward+ do PC**: no
  Forward+ a chegada usa a luz do corredor mais o sol que sobe; os refletores de `ArenaRender` seguem
  apagados até o locutor e isso não foi visto numa placa de verdade.
- O roupão é a blusa de manga comprida do traje de entrada com as cores do calção, não uma peça própria.
- A vista 2D não tem chegada (o corredor 2D termina como antes).
- A luta de boxe continua assistida, com o jogador no canto. Jogar o boxe no controle pede um motor de
  controle direto próprio (o do MMA é do `FightEngine`) e não entrou.

## Provas

- `tools/chegada_probe.gd` (na verificação): em quatro portes, no ringue e no octógono, nos dois cantos, a bacia
  não salta mais de 0,3 unidade num quadro, ninguém passa de 8,5 unidades por segundo (1,8 m/s), os pés não
  entram no piso, as fases vêm em ordem e cada um termina no canto dele. Foi ela que mostrou que a primeira
  versão atravessava o ringue correndo; os tempos de `RingEntry` saíram daí.
- `tools/boxe_cerimonia_runner.gd` (na verificação): na tela de verdade, uma disputa de título e uma luta de
  quatro rounds que vai aos cartões. Confere a entrada, o pular, os lances preservados, o anúncio, os cartões
  dos juízes só na decisão e o fim da cerimônia pela entrevista.
- `tools/boxing_kit_3d_probe.gd` passou a exigir as luvas também no traje de entrada.
