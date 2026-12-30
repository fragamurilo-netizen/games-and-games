# CagePulse MMA 4.19.0 — Replay fiel, golpes no alvo e corpo medido na fonte

Base `6dbf4cdb` da 4.18.0. Os cinco trabalhos da Action reprovavam nela, e cada um parava no primeiro erro.

## Defeitos corrigidos

- **Replay 3D:** o joelho que cede no ritmo da guarda (4.18) não ia para a fita. Mão, joelho e pé saíam até 0,16 da altura do corpo fora do lugar. `CaptureLayer.tape` guarda `give` no campo 8; fita antiga vale zero.
- **Chute no rival 19 cm mais alto:** três chutes paravam no peito. `FightStage2D._step_under` leva o quadril por baixo antes de subir a perna. 480 contatos, 0 longe (eram 3).
- **Uppercut 2D:** a luva começava a subir antes da hora. Agora afunda até perto do quadril (`CombatMotion.planar`).
- **Canela na defesa:** o joelho sobe mais (`CombatMotion.shield`).
- **Patela:** o alisamento da pele apagava o relevo do joelho. `contorno-membros` passou, depois de reprovar desde a 4.16.
- **A Casa da Luta:** sem técnico livre no prazo, a temporada era cancelada. Agora procura por mais quatro semanas, entre os oito primeiros do ranking.
- **Finta de joelho:** a prova dependia do sorteio do jeito do atleta. Agora percorre as três fintas e exige uma de joelho.

## Corpo

`HumanFit.ADULT` estava escrita de memória. As médias conferem com a [ANSUR II](https://www.openlab.psu.edu/ansur2/), mas as inclinações não: com o mesmo peso, o mais alto tem braço, coxa e ombro mais finos. Regressão feita nos dados públicos (4.082 homens e 1.986 mulheres).

Médias de três atletas por divisão, em cm (`tools/corpo_real_probe.gd`):

| Divisão | Antebraço 4.18 | Agora | Tabela | Ombros 4.18 | Agora | Tabela |
|---|---|---|---|---|---|---|
| M61 | 26,0 | 28,1 | 28,9 | 50,3 | 49,9 | 47,7 |
| M77 | 28,8 | 31,2 | 30,9 | 54,1 | 53,6 | 50,7 |
| M120 | 32,6 | 33,6 | 33,8 | 61,0 | 59,7 | 55,4 |

A coluna 4.18 é a média de quatro atletas por divisão, então a comparação é aproximada.

## Rosto (`HumanPortrait.VERSION` 3: o aparelho refaz a leitura)

- Barba ruiva cheia: Merab e Gaethje. Na barba ruiva a cor não separa fio de pele, e quem decide é o escuro.
- Pele escura: saiu a faixa vertical de sombra na testa (Adesanya, Jon Jones).
- Weili Zhang com cabelo liso curto no lugar dos cachos.

